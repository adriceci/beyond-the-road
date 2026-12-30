extends TestCase
## Fase D, etapas D1 y D2: el valle se puede recorrer, no tiene fallos y no se puede salir.

const SCENE: PackedScene = preload("res://scenes/region/valley.tscn")
const START_Z: float = 8.0
const END_Z: float = -276.0

var _session: SpikeSession
var _terrain: RegionGenerator


func test_d01_reach_the_end_avoiding_mud() -> void:
	await _drive_around(0.0, false)


func test_d01_come_back_avoiding_mud() -> void:
	await _drive_around(0.0, true)


func test_d02_reach_the_end_loaded() -> void:
	await _drive_around(500.0, false)


func test_d02_come_back_loaded() -> void:
	await _drive_around(500.0, true)


func test_d03_nothing_grows_on_the_way() -> void:
	await _open()
	var paths: Array[PackedVector2Array] = _terrain.get_detour_paths()
	var widths: Array[float] = [_terrain.detour_width, _terrain.detour_width, _terrain.lane_width]
	paths.append(_terrain.get_road_path())
	var placed: int = _session.terrain.forest_generator.placed_rocks.size()
	var found: int = 0
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		# Los primeros son las piedras puestas a mano en la subida y los desvíos.
		if obstacle.index < placed:
			continue
		for i: int in paths.size():
			for n: int in paths[i].size() - 1:
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(
						obstacle.position, paths[i][n], paths[i][n + 1])
				if near.distance_to(obstacle.position) - obstacle.radius < widths[i] * 0.5 - 0.05:
					found += 1
	check(found == 0, "%d obstáculos en el camino o los desvíos" % found)
	await _close()


## Cada barro tiene un único desvío, y el tronco corta el paso.
func test_d03_detours_and_trunk_matter() -> void:
	await _open()
	var from: Vector2 = _terrain.get_road_point(START_Z)
	var to: Vector2 = _terrain.get_road_point(END_Z)
	check(_find(from, to).is_empty(), "el tronco cierra el paso")
	_remove_trunk()
	check(not _find(from, to).is_empty(), "sin él se llega")
	for detour: PackedVector2Array in _terrain.get_detour_paths():
		check(_find(from, to, [detour]).is_empty(), "sin el desvío hay que pasar por el barro")
	await _close()


func test_d04_vehicle_cannot_leave() -> void:
	await _open()
	var vehicle: TestVehicleController = _session.vehicle
	_remove_trunk()
	# Sin árboles: solo cuentan las laderas.
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		obstacle.state = Obstacle.State.GONE
	_session.terrain.settle_forest()
	for place: Vector3 in _get_edge_places():
		var ground := Vector3(place.x, 0.0, place.y)
		ground.y = _height(ground)
		vehicle.reset_to(ground, place.z)
		Input.action_press("move_forward")
		await TerrainFixture.wait_ticks(tree, 420)
		Input.action_release("move_forward")
		check(_session.terrain.service.get_surface_sample(vehicle.global_position) != null
				and vehicle.global_position.y > _height(vehicle.global_position) - 0.5,
				"el vehículo sale por %s y acaba en %s" % [place, vehicle.global_position.round()])
	await _close()


func test_d04_player_cannot_leave() -> void:
	await _open()
	_session.set_mode(SpikeSession.Mode.WALKING)
	for place: Vector3 in _get_edge_places():
		var ground := Vector3(place.x, 0.0, place.y)
		ground.y = _height(ground)
		_session.player.place(ground, place.z)
		Input.action_press("move_forward")
		Input.action_press("run")
		await TerrainFixture.wait_ticks(tree, 420)
		Input.action_release("move_forward")
		Input.action_release("run")
		var end: Vector3 = _session.player.global_position
		var size := Rect2(-39.5, -295.5, 79.0, 319.0)
		check(size.has_point(Vector2(end.x, end.z)), "el personaje llega al borde por %s: %s" % [place, end])
	await _close()


func test_d05_chunks_fit_together() -> void:
	await _open()
	var service: TerrainService = _session.terrain.service
	var last: int = _session.terrain.resolution - 1
	var worst: float = 0.0
	for id: Vector2i in service.get_chunk_ids():
		var data: TerrainChunkData = service.get_chunk_data(id)
		var right: TerrainChunkData = service.get_chunk_data(id + Vector2i.RIGHT)
		var down: TerrainChunkData = service.get_chunk_data(id + Vector2i.DOWN)
		for i: int in last + 1:
			if right != null:
				worst = maxf(worst, _compare(data, Vector2i(last, i), right, Vector2i(0, i)))
			if down != null:
				worst = maxf(worst, _compare(data, Vector2i(i, last), down, Vector2i(i, 0)))
	check(worst == 0.0, "los bordes no coinciden: %f" % worst)
	await _close()


## El barro largo pide decidir: vacío se cruza, cargado no.
func test_long_mud_depends_on_the_load() -> void:
	await _open()
	_remove_trunk()
	var empty := PackedStringArray()
	check(is_finite(await _cross_long_mud(empty)), "vacío se cruza una vez: %s" % " ".join(empty))
	await _close()
	await _open()
	_session.cargo.add(1, 500.0, 0.2)
	check(not is_finite(await _cross_long_mud(PackedStringArray())), "con 500 kg se atasca")
	await _close()


## Los desvíos exigen cuidado: por el centro y deprisa, el vehículo acaba contra una piedra.
## Que con cuidado se pasa, también cargado, lo comprueban D-01 y D-02.
func test_detours_punish_careless_driving() -> void:
	await _open()
	_remove_trunk()
	for detour: PackedVector2Array in _terrain.get_detour_paths():
		var line := Curve2D.new()
		for point: Vector2 in detour:
			line.add_point(point)
		var path := PackedVector2Array()
		for i: int in int(line.get_baked_length() * 4.0):
			path.append(line.sample_baked(i * 0.25))
		var seconds: float = await RegionRoute.drive(_session, path, PackedStringArray())
		check(not is_finite(seconds), "el desvío de %s se pasa sin mirar en %.0f s" % [detour[0], seconds])
	await _close()


## Cada mundo tiene su partida.
func test_d10_saves_are_separate() -> void:
	await _open()
	check(_session.save_slot == "valley", "partida propia")
	var state: Dictionary = WorldSnapshot.capture(_session)
	check(WorldSnapshot.restore(_session, state).is_empty(), "se puede volver a cargar")
	state["world_id"] = "terrain-spike-1"
	check(WorldSnapshot.restore(_session, state) == "La partida es de otro mundo", "no admite la de otro")
	await _close()


## Quita el tronco que cierra el camino y deja los finos de los desvíos.
func _remove_trunk() -> void:
	var timber: Timber = _session.terrain.timber
	for wood: WoodLog in timber.logs.duplicate():
		if wood.radius > RegionRoute.THIN_LOG_M:
			timber.logs.erase(wood)
			wood.free()


func _drive_around(cargo: float, back: bool) -> void:
	await _open()
	# El tronco se corta jugando; aquí solo importa el camino.
	_remove_trunk()
	if cargo > 0.0:
		_session.cargo.add(1, cargo, 0.2)
	var path: PackedVector2Array = RegionRoute.find(_session.terrain, _terrain.get_road_point(START_Z),
			_terrain.get_road_point(END_Z), RegionRoute.SAFE_BODY_M, true)
	check(not path.is_empty(), "hay ruta")
	if not path.is_empty():
		if back:
			path.reverse()
		var notes := PackedStringArray()
		var seconds: float = await RegionRoute.drive(_session, path, notes)
		check(is_finite(seconds), "no llega: %s" % "; ".join(notes))
	await _close()


func _cross_long_mud(notes: PackedStringArray) -> float:
	var center: float = _terrain.mud_stretches[1].x
	var path := PackedVector2Array()
	for i: int in 113:
		path.append(_terrain.get_road_point(center + 14.0 - i * 0.25))
	return await RegionRoute.drive(_session, path, notes)


func _find(from: Vector2, to: Vector2, closed: Array[PackedVector2Array] = []) -> PackedVector2Array:
	return RegionRoute.find(_session.terrain, from, to, RegionRoute.HALF_BODY_M, true, closed)


## Puntos junto a las laderas (X, Z) y hacia dónde se intenta salir.
func _get_edge_places() -> Array[Vector3]:
	return [Vector3(-28, -20, PI * 0.5), Vector3(28, -70, -PI * 0.5), Vector3(-28, -150, PI * 0.5),
			Vector3(28, -230, -PI * 0.5), Vector3(0, 11, PI), Vector3(0, -282, 0.0)]


func _compare(a: TerrainChunkData, at: Vector2i, b: TerrainChunkData, other: Vector2i) -> float:
	var i: int = a.get_sample_index(at)
	var j: int = b.get_sample_index(other)
	var layer: int = TerrainColumn.MAX_LAYERS
	return absf(a.heights[i] - b.heights[j]) + absf(a.layer_mass[i * layer] - b.layer_mass[j * layer]) \
			+ absf(a.surface_moisture[i] - b.surface_moisture[j]) + absf(a.support[i] - b.support[j])


func _height(point: Vector3) -> float:
	var surface: SurfaceSample = _session.terrain.service.get_surface_sample(point)
	return surface.height if surface != null else -INF


func _open() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await TerrainFixture.wait_ticks(tree, 30)
	_terrain = _session.terrain.generator


func _close() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
