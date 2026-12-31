class_name TerrainWorld
extends Node3D
## Crea los chunks y mantiene su malla y su colisión al día con TerrainService.
## El nodo debe estar en el origen del mundo, sin rotación ni escala.

## Una roca o una piedra ha dejado de existir.
signal rock_broken(at: Vector3)

## La grava de una piedra rota ocupa algo más que ella.
const RUBBLE_MARGIN_M: float = 0.25
const RUBBLE_MOISTURE: float = 0.1
## Lo que se hunden los troncos que ya estaban caídos.
const TRUNK_SINK_M: float = 0.03
## Separación entre el borde del mundo y las paredes que lo cierran.
const BORDER_M: float = 1.0
## Grosor y altura de esas paredes.
const BORDER_WALL_M := Vector2(4.0, 200.0)
## A partir de tantos chunks a la vez compensa repartir su cálculo entre los núcleos.
const PARALLEL_CHUNKS: int = 8

## Identifica el mundo en las partidas. Cambia si el terreno inicial deja de ser compatible.
@export var world_id: String = "terrain-spike-1"
@export var chunk_scene: PackedScene
@export var palette: MaterialPalette
@export var generator: SpikeTerrainGenerator
## Árboles y rocas. Sin él no hay ninguno.
@export var forest_generator: ForestGenerator
## Muestras por eje de cada chunk.
@export_range(3, 513) var resolution: int = 129
## Metros entre muestras.
@export_range(0.05, 2.0, 0.005, "suffix:m") var sample_spacing: float = 0.25
@export var chunk_ids: Array[Vector2i] = [Vector2i.ZERO]
## Si tiene tamaño, los chunks son todos los de este rectángulo y chunk_ids no cuenta.
@export var chunk_area: Rect2i
## Cierra el borde del mundo con paredes que no se ven. Deben quedar detrás de una ladera.
@export var closed_border: bool = false
## Matas de hierba por celda. Es lo que más cuesta dibujar: bajarlo alivia un equipo
## modesto. Con 0 no se dibuja hierba, aunque sus datos sigan ahí.
@export_range(0, 12) var grass_per_cell: int = 6

## Troncos que ya están caídos al empezar, cruzados de lado a lado y encajados en el
## suelo: X, Z, largo y radio.
@export var fallen_trunks: Array[Vector4] = []
## Piedras pequeñas por el camino de una región. Cada tramo: Z en que empieza, Z en que
## acaba, cuántas y tamaño de la mayor respecto a una roca.
@export var stone_stretches: Array[Vector4] = []
## Vallas junto al camino: Z inicial, Z final y metros a la derecha de su centro.
@export var fences: Array[Vector3] = []
## Señales: X, Z y hacia dónde apunta cada flecha, en grados. 0 es -Z.
@export var signs: Array[Vector4] = []
## Ramas bajas que invaden el camino: Z y lado del que salen, 1 la derecha y -1 la izquierda.
@export var branches: Array[Vector2] = []

var service: TerrainService
var deformation: DeformationService
var materials: MaterialService
var obstacles := ObstacleMap.new()
## Troncos caídos. Null si no hay bosque.
var timber: Timber
## Piedras pequeñas. Null si no hay bosque.
var stones: Stones
## Planchas de tracción puestas.
var planks: Planks
## Varillas clavadas para sondear el suelo.
var probes: GroundProbes
## Vallas y señales.
var roadside: Roadside
## Vacía los charcos a los que se les cava una salida.
var drainage: Drainage
## Coches atascados, por encargo.
var cars: Dictionary[String, StrandedCar] = {}
## La furgoneta de suministros, o null si no hay ninguna de camino.
var van: SupplyVan
## Qué partes tienen colisión y detalle.
var zones: ZoneLoader
## Hunde lo que pisan las ruedas.
var press: GroundPress

## Duración de la última actualización de malla y colisión, en ms.
var last_refresh_ms: float = 0.0
## Chunks actualizados la última vez.
var last_refresh_ids: Array[Vector2i] = []
var refresh_count: int = 0

var _chunks: Dictionary[Vector2i, TerrainChunk] = {}
var _forest: Forest
var _forest_map: ObstacleMap
var _generated: Array[TerrainChunkData] = []
## La malla con todas las muestras y las que se usan de lejos.
var _grids: Array[ArrayMesh] = []
var _clutter: MultiMesh
var _grass: MultiMesh
## Con la mitad de matas, para lo que no está al lado.
var _thin_grass: MultiMesh
## Trabajo repartido entre los núcleos que aún no ha terminado, o -1.
var _group: int = -1
var _dirty_ids: Array[Vector2i] = []
var _dirty_regions: Dictionary[Vector2i, Array] = {}


func _ready() -> void:
	# Se ejecuta después del resto de nodos y antes del paso de física: todos los
	# cambios de un tick llegan juntos a la malla y a la colisión.
	process_physics_priority = 100
	if _chunks.is_empty():
		_start_build()
		run_parallel(chunk_ids.size() + 1, _generate)
		for data: TerrainChunkData in _generated:
			_load_chunk(data)
	# Si no, el terreno inicial seguiría en memoria después de cargar una partida.
	_generated.clear()
	if forest_generator != null:
		plant(_forest_map)
	if closed_border:
		_close_border()
	planks = Planks.new()
	planks.name = "Planks"
	add_child(planks)
	planks.setup(self)
	probes = GroundProbes.new()
	probes.name = "Probes"
	add_child(probes)
	probes.setup(self)
	roadside = Roadside.new()
	roadside.name = "Roadside"
	add_child(roadside)
	roadside.setup(self, fences, signs, branches)
	refresh()


## Hace casi todo el trabajo de _ready repartido en muchos frames. Debe terminar antes de
## poner el nodo en el árbol. report recibe el avance, de 0 a 1.
func build_ahead(tree: SceneTree, report: Callable) -> void:
	_start_build()
	await _run_gradually(tree, chunk_ids.size() + 1, _generate,
			func(part: float) -> void: report.call(part * 0.7))
	var pause := FramePause.new(tree)
	for i: int in _generated.size():
		_load_chunk(_generated[i])
		report.call(0.7 + 0.1 * i / _generated.size())
		await pause.rest()
	await refresh_gradually(tree, func(part: float) -> void: report.call(0.8 + 0.2 * part))


func _start_build() -> void:
	if chunk_area.has_area():
		chunk_ids.clear()
		for z: int in range(chunk_area.position.y, chunk_area.end.y):
			for x: int in range(chunk_area.position.x, chunk_area.end.x):
				chunk_ids.append(Vector2i(x, z))
	service = TerrainService.new(resolution, sample_spacing, palette)
	deformation = DeformationService.new(service)
	materials = MaterialService.new(service, deformation)
	press = GroundPress.new(service, deformation)
	drainage = Drainage.new(self)
	_grids.clear()
	for step: int in [1, 2, 4, 8]:
		# Los mundos de prueba pueden ser muy pequeños.
		_grids.append(TerrainMeshBuilder.build_grid(resolution, sample_spacing, step if (resolution - 1) % 8 == 0 else 1))
	zones = ZoneLoader.new(self)
	_clutter = TerrainClutter.build(resolution)
	if grass_per_cell > 0 and generator.grass_cover > 0.0:
		_grass = TerrainGrass.build(resolution, grass_per_cell)
		_thin_grass = TerrainGrass.build(resolution, ceili(grass_per_cell * 0.5))
	_generated.resize(chunk_ids.size())
	generator.prepare()


## Genera un chunk. La última tarea reparte el bosque, que no depende de los chunks.
func _generate(i: int) -> void:
	if i < chunk_ids.size():
		_generated[i] = generator.generate(chunk_ids[i], resolution, sample_spacing)
	elif forest_generator != null:
		_forest_map = forest_generator.generate(generator, _get_bounds())


func _exit_tree() -> void:
	finish_work()


func _physics_process(delta: float) -> void:
	drainage.advance(delta)
	refresh()
	if not zones.followed.is_empty():
		zones.update()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and not zones.followed.is_empty():
		zones.update_detail(camera.global_position)


## Lleva los cambios pendientes a la malla, a la colisión y a la hierba.
func refresh() -> void:
	for id: Vector2i in service.take_dirty_grass():
		_chunks[id].refresh_grass(service.get_chunk_data(id))
	if not service.has_dirty_chunks():
		return
	var start: int = Time.get_ticks_usec()
	_take_dirty()
	if _dirty_ids.size() >= PARALLEL_CHUNKS:
		run_parallel(_dirty_ids.size(), _prepare_chunk)
	else:
		for i: int in _dirty_ids.size():
			_prepare_chunk(i)
	for id: Vector2i in _dirty_ids:
		_chunks[id].upload()
	_wake_timber()
	last_refresh_ms = (Time.get_ticks_usec() - start) / 1000.0
	refresh_count += 1


## Como refresh, repartido en muchos frames. El juego debe estar detenido.
func refresh_gradually(tree: SceneTree, report: Callable) -> void:
	var pause := FramePause.new(tree)
	for id: Vector2i in service.take_dirty_grass():
		_chunks[id].refresh_grass(service.get_chunk_data(id))
	_take_dirty()
	await _run_gradually(tree, _dirty_ids.size(), _prepare_chunk,
			func(part: float) -> void: report.call(part * 0.7))
	for i: int in _dirty_ids.size():
		_chunks[_dirty_ids[i]].upload()
		report.call(0.7 + 0.3 * i / _dirty_ids.size())
		await pause.rest()
	_wake_timber()
	refresh_count += 1


func _take_dirty() -> void:
	_dirty_regions = service.take_dirty_regions()
	_dirty_ids = _dirty_regions.keys()
	last_refresh_ids = _dirty_ids


func _prepare_chunk(i: int) -> void:
	var id: Vector2i = _dirty_ids[i]
	_chunks[id].prepare(service, service.get_chunk_data(id), _dirty_regions[id])


## Lo que está apoyado nota que su suelo ha cambiado: troncos, piedras, planchas y vallas.
func _wake_timber() -> void:
	var loose: bool = timber != null and not (timber.logs.is_empty() and stones.stones.is_empty())
	var bridged: bool = planks != null and not planks.planks.is_empty()
	var fenced: bool = roadside != null and not roadside.pieces.is_empty()
	var probed: bool = probes != null and probes.get_child_count() > 0
	if not (loose or bridged or fenced or probed or drainage.has_pools()):
		return
	for id: Vector2i in _dirty_ids:
		for region: Rect2i in _dirty_regions[id]:
			var from: Vector2 = service.grid_to_world(region.position)
			var area := Rect2(from, Vector2(region.size) * sample_spacing)
			drainage.wake(area)
			if loose:
				timber.wake(area)
				stones.settle(area)
			if bridged:
				planks.settle(area)
			if probed:
				probes.forget(area)
			if fenced:
				roadside.settle(area)


## Sustituye los datos de un chunk, por ejemplo por los de una partida. Después hay que
## llamar a refresh o a refresh_gradually.
func replace_chunk(data: TerrainChunkData) -> void:
	service.add_chunk(data)
	_chunks[data.chunk_id].replace_data(data)
	drainage.reset()


## Devuelve null si el chunk no está cargado.
func get_chunk(chunk_id: Vector2i) -> TerrainChunk:
	return _chunks.get(chunk_id)


## Pone el coche atascado de un encargo. at es X, Z y hacia dónde mira, en grados.
func add_car(id: String, at: Vector3, distance: float) -> StrandedCar:
	remove_car(id)
	var car: StrandedCar = StrandedCar.create(self, at, distance)
	cars[id] = car
	add_child(car)
	return car


func remove_car(id: String) -> void:
	if cars.has(id):
		cars[id].queue_free()
		remove_child(cars[id])
		cars.erase(id)


## Apoyado en el suelo y algo hundido.
func get_car_place(at: Vector3) -> Transform3D:
	var turn := Basis(Vector3.UP, deg_to_rad(at.z))
	var place := Vector3(at.x, 0.0, at.y)
	var front: Vector3 = place - turn.z * 1.1
	var back: Vector3 = place + turn.z * 1.1
	var left: Vector3 = place - turn.x * 0.62
	var right: Vector3 = place + turn.x * 0.62
	for point: Vector3 in [front, back, left, right]:
		if service.get_surface_sample(point) == null:
			return Transform3D(turn, place)
	front.y = _get_height(front.x, front.z)
	back.y = _get_height(back.x, back.z)
	left.y = _get_height(left.x, left.z)
	right.y = _get_height(right.x, right.z)
	place.y = (front.y + back.y) * 0.5
	var ahead: Vector3 = front.direction_to(back)
	var side: Vector3 = left.direction_to(right)
	var up: Vector3 = ahead.cross(side).normalized()
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), place + up * 0.02)


## Pone los árboles y las rocas de un mapa.
func plant(map: ObstacleMap) -> void:
	obstacles = map
	_forest = Forest.new()
	_forest.name = "Forest"
	add_child(_forest)
	_forest.setup(obstacles)
	if forest_generator != null:
		_forest.set_look(forest_generator)
	settle_forest()
	timber = Timber.new()
	timber.name = "Timber"
	add_child(timber)
	timber.setup(service, _forest, obstacles)
	deformation.obstacles = obstacles
	deformation.timber = timber
	_drop_trunks()
	stones = Stones.new()
	stones.name = "Stones"
	add_child(stones)
	stones.setup(service, _forest.log_material)
	_scatter_stones()


## Material de los troncos y las ramas sueltas.
func get_wood_material() -> Material:
	return _forest.log_material if _forest != null else null


## Deja el bosque como al empezar.
func reset_forest() -> void:
	if _forest == null:
		return
	for obstacle: Obstacle in obstacles.obstacles:
		obstacle.reset()
	settle_forest()
	timber.clear()
	_drop_trunks()
	_scatter_stones()


func _scatter_stones() -> void:
	stones.clear()
	if generator is RegionGenerator:
		stones.scatter(generator, stone_stretches)


func _drop_trunks() -> void:
	for trunk: Vector4 in fallen_trunks:
		drop_trunk(trunk)


## Deja un tronco atravesado y encajado en el suelo: X, Z, largo y radio.
func drop_trunk(trunk: Vector4) -> WoodLog:
	# Sigue la pendiente entre sus dos extremos y apoya en el punto más alto.
	var left: float = _get_height(trunk.x - trunk.z * 0.4, trunk.y)
	var slope: float = (_get_height(trunk.x + trunk.z * 0.4, trunk.y) - left) / (trunk.z * 0.8)
	var top: float = -INF
	for i: int in 17:
		var along: float = trunk.z * (i / 16.0 - 0.5)
		top = maxf(top, _get_height(trunk.x + along, trunk.y) - slope * along)
	var wood: WoodLog = timber.add_log(Obstacle.Kind.WIDE_FIR, trunk.w / ForestGenerator.TRUNK_RADIUS_M, trunk.z,
			false, Transform3D(Basis(Vector3.BACK, atan(slope) - PI * 0.5),
			Vector3(trunk.x, top + trunk.w - TRUNK_SINK_M, trunk.y)))
	wood.stuck = true
	return wood


func _close_border() -> void:
	var body := StaticBody3D.new()
	body.name = "Border"
	body.collision_layer = Forest.OBSTACLE_LAYER
	body.collision_mask = 0
	var inside: Rect2 = _get_bounds().grow(-BORDER_M)
	for side: int in 4:
		var normal: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][side]
		var node := CollisionShape3D.new()
		var wall := BoxShape3D.new()
		var length: float = maxf(inside.size.x, inside.size.y) + BORDER_WALL_M.x
		wall.size = Vector3(BORDER_WALL_M.x if normal.x != 0.0 else length, BORDER_WALL_M.y,
				BORDER_WALL_M.x if normal.y != 0.0 else length)
		var place: Vector2 = inside.get_center() + normal * (inside.size + Vector2.ONE * BORDER_WALL_M.x) * 0.5
		node.shape = wall
		node.position = Vector3(place.x, 0.0, place.y)
		body.add_child(node)
	add_child(body)


func _get_height(x: float, z: float) -> float:
	return service.get_surface_sample(Vector3(x, 0.0, z)).height


## Suelo original bajo un árbol o una roca.
func get_obstacle_ground(obstacle: Obstacle) -> Vector3:
	return _forest.get_ground(obstacle)


## Punto de una roca que encuentra un rayo: position y normal, o vacío.
func intersect_rock(rock: Obstacle, from: Vector3, direction: Vector3) -> Dictionary:
	return _forest.intersect_rock(rock, from, direction)


## Golpea una roca en point y le quita un hueco de radius metros. amount va de 0 a 1; al
## llegar a 1 desaparece. Todo lo que pierde queda alrededor como piedras pequeñas. Con
## grow no es un golpe nuevo: crece el hueco del último.
func hit_rock(rock: Obstacle, point: Vector3, radius: float, amount: float,
		grow: bool = false) -> MutationResult:
	if rock.is_tree() or rock.state != Obstacle.State.INTACT:
		return MutationResult.failure("Aquí no hay ninguna roca")
	rock.damage = minf(rock.damage + amount, 1.0)
	var local: Vector3 = _forest.get_rock_transform(rock).affine_inverse() * point
	var hit := Vector4(local.x, local.y, local.z, radius / rock.scale)
	if grow and not rock.hits.is_empty():
		rock.hits[-1] = hit
	else:
		rock.hits.append(hit)
	if rock.damage >= 0.999:
		rock.state = Obstacle.State.GONE
		rock_broken.emit(point)
	stones.chip(rock, point)
	_forest.refresh_obstacle(rock)
	var result := MutationResult.new()
	result.ok = true
	return result


## Convierte una piedra pequeña en su masa de material suelto.
func break_stone(stone: Stone, material_id: int) -> MutationResult:
	var result: MutationResult = deformation.deposit(Vector2(stone.position.x, stone.position.z),
			stone.radius + RUBBLE_MARGIN_M, stone.get_mass(), material_id, RUBBLE_MOISTURE, true)
	if result.ok:
		rock_broken.emit(stone.global_position)
		stones.remove(stone)
	return result


## Ajusta la altura de árboles y rocas al terreno cargado.
func settle_forest() -> void:
	if _forest != null:
		_forest.settle(service, generator.soil_depth)


## Despeja las ramas entre la cámara y lo que se mira, a esa distancia.
func set_clear_distance(distance: float) -> void:
	if _forest != null:
		_forest.set_clear_distance(distance)


## Zona del mundo que cubren los chunks.
func _get_bounds() -> Rect2:
	var size: float = service.get_chunk_size()
	var bounds := Rect2(Vector2(chunk_ids[0]) * size - Vector2.ONE * size * 0.5, Vector2.ONE * size)
	for id: Vector2i in chunk_ids:
		bounds = bounds.merge(Rect2(Vector2(id) * size - Vector2.ONE * size * 0.5, Vector2.ONE * size))
	return bounds


func set_grid_visible(value: bool) -> void:
	for chunk: TerrainChunk in _chunks.values():
		chunk.set_grid_visible(value)


## Reparte tareas independientes entre los núcleos y espera a que terminen todas.
static func run_parallel(count: int, task: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(task, count))


## Como run_parallel, sin detener el programa mientras tanto.
func _run_gradually(tree: SceneTree, count: int, task: Callable, report: Callable) -> void:
	if count == 0:
		return
	_group = WorkerThreadPool.add_group_task(task, count)
	while not WorkerThreadPool.is_group_task_completed(_group):
		report.call(float(WorkerThreadPool.get_group_processed_element_count(_group)) / count)
		await tree.process_frame
	finish_work()


## Espera al trabajo repartido que esté a medias. Hace falta antes de liberar el nodo.
func finish_work() -> void:
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
	_group = -1


func _load_chunk(data: TerrainChunkData) -> void:
	var id: Vector2i = data.chunk_id
	service.add_chunk(data)
	var chunk: TerrainChunk = chunk_scene.instantiate()
	chunk.name = "Chunk_%d_%d" % [id.x, id.y]
	chunk.position = service.get_chunk_origin(id)
	add_child(chunk)
	chunk.setup(data, _grids, _clutter, _grass, palette, generator.grass_tint)
	chunk.thin_grass = _thin_grass
	_chunks[id] = chunk
