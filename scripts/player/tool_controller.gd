class_name ToolController
extends Node3D
## Selección y uso de herramientas a pie. Elige la zona, la muestra en el suelo y
## pide la operación a los servicios; nunca modifica el terreno directamente.

## Cambia el mensaje para el jugador. Vacío si todo va bien.
signal message_changed(text: String)

const MIN_DISTANCE_M: float = 0.9
const MAX_DISTANCE_M: float = 2.5
const AIM_RAY_LENGTH: float = 30.0
const TERRAIN_MASK: int = 1
const VEHICLE_MASK: int = 2
## Árboles, rocas y madera suelta.
const OBJECT_MASK: int = 24
## Alcance hasta un árbol, un tronco o una roca.
const OBJECT_REACH_M: float = 2.2
## Si no se apunta a ninguno, se elige el que esté así de cerca del punto señalado.
const OBJECT_SNAP_M: float = 0.8
const RING_POINTS: int = 32
## Menos que esto no cuenta como sitio libre, para no dar paladas vacías.
const MIN_FREE_KG: float = 0.01
const FULL_MESSAGE: String = "Mochila y pala llenas. Deposita con el botón derecho"
const NO_TREE_MESSAGE: String = "Apunta a un árbol o a un tronco caído"
const NO_ROCK_MESSAGE: String = "Apunta a una roca"
## Material en que se convierte una roca.
const RUBBLE_ID: int = 2
const SHORT_LOG_MESSAGE: String = "Este trozo ya es pequeño. Pulsa X para arrastrarlo"
## Tiempo de cortar un tronco caído respecto a talar un árbol.
const LOG_CUT_TIME: float = 0.5
const VALID_COLOR: Color = Color(0.4, 1.0, 0.5)
const BLOCKED_COLOR: Color = Color(1.0, 0.35, 0.3)

@export var tools: Array[ToolDefinition] = []
@export var player: PlayerController
@export var terrain: TerrainWorld

## Mochila.
var inventory: MaterialInventory
## Palada que se lleva en las manos cuando no cabe en la mochila.
var shovel: MaterialInventory
var current: ToolDefinition
## Centro de la zona elegida. Solo es válido si has_target.
var target: Vector3
var has_target: bool = false
## Árbol o roca elegidos, si la herramienta actúa sobre ellos.
var aimed_obstacle: Obstacle
var aimed_log: WoodLog
## Punto donde se cortaría.
var aimed_point: Vector3
## Avance del uso en curso, de 0 a 1.
var progress: float = 0.0
var last_result: MutationResult
## Material que se deposita. Si no se lleva, se usa otro que sí.
var material_id: int = 1

var _active: bool = false
var _using: bool = false
var _use_target: Vector3
## Herramienta del uso en curso. El botón derecho deposita sin cambiar la elegida.
var _used: ToolDefinition
var _use_obstacle: Obstacle
var _use_log: WoodLog
var _use_duration: float = 1.0
var _message: String = ""

@onready var _ring: MeshInstance3D = $Ring


func _ready() -> void:
	current = tools[0]
	_used = current
	_ring.mesh = ImmediateMesh.new()
	set_active(false)


func set_active(active: bool) -> void:
	_active = active
	visible = active
	set_physics_process(active)
	_cancel()


func select(index: int) -> void:
	if index >= 0 and index < tools.size() and not _using:
		current = tools[index]
		_set_message("")


func find_tool(action: ToolDefinition.Action) -> ToolDefinition:
	for tool: ToolDefinition in tools:
		if tool.action == action:
			return tool
	return null


## Empieza a usar la herramienta elegida. Se completa al pasar su duración.
func start_use() -> void:
	_start(current)


## Deposita material sin cambiar de herramienta.
func start_deposit() -> void:
	_start(find_tool(ToolDefinition.Action.DEPOSIT))


func _start(tool: ToolDefinition) -> void:
	if not _active or _using or not (has_target or tool.needs_object()):
		return
	var problem: String = _get_problem(tool)
	if problem.is_empty() and not tool.needs_object():
		problem = terrain.deformation.get_place_problem(Vector2(target.x, target.z), tool.radius)
	if not problem.is_empty():
		last_result = MutationResult.failure(problem)
		_set_message(problem)
		return
	_used = tool
	_using = true
	_use_target = aimed_point if tool.needs_object() else target
	_use_obstacle = aimed_obstacle
	_use_log = aimed_log
	_use_duration = tool.duration * (LOG_CUT_TIME if aimed_log != null and tool.needs_object() else 1.0)
	progress = 0.0
	player.using_tool = true


func is_using() -> bool:
	return _using


func _physics_process(delta: float) -> void:
	_update_target()
	if not _using:
		_update_object()
	if _using:
		progress += delta / _use_duration
		if progress >= 1.0:
			_finish_use()
	_draw_ring()


func _cancel() -> void:
	_using = false
	progress = 0.0
	player.using_tool = false


func _finish_use() -> void:
	var center := Vector2(_use_target.x, _use_target.z)
	last_result = _execute(center)
	_set_message(last_result.error)
	_cancel()


func _execute(center: Vector2) -> MutationResult:
	if _used.needs_object():
		return _work_object()
	# La carga pudo cambiar durante el uso.
	var problem: String = _get_problem(_used)
	if not problem.is_empty():
		return MutationResult.failure(problem)
	match _used.action:
		ToolDefinition.Action.EXTRACT:
			_stow_shovel()
			var into: MaterialInventory = inventory if _has_room(inventory) else shovel
			# En la pala solo cabe un material.
			if into == shovel and not shovel.is_empty():
				return MutationResult.failure(FULL_MESSAGE)
			return terrain.materials.extract_up_to(center, _used.radius, _used.mass_per_use, into)
		ToolDefinition.Action.DEPOSIT:
			var id: int = get_deposit_material()
			var from: MaterialInventory = shovel if shovel.get_mass(id) > 0.0 else inventory
			var mass: float = minf(_used.mass_per_use, from.get_mass(id))
			return terrain.materials.deposit(center, _used.radius, mass, id, from)
		ToolDefinition.Action.COMPACT:
			return terrain.deformation.compact(center, _used.radius, _used.strength)
		_:
			return terrain.deformation.level(center, _used.radius, _used.strength)


## Usa la herramienta sobre el árbol, el tronco o la roca elegidos al empezar.
func _work_object() -> MutationResult:
	if _used.action == ToolDefinition.Action.BREAK:
		if _use_obstacle == null:
			return MutationResult.failure(NO_ROCK_MESSAGE)
		return terrain.hit_rock(_use_obstacle, _used.strength, RUBBLE_ID)
	if is_instance_valid(_use_log):
		if terrain.timber.cut(_use_log, _use_target).is_empty():
			return MutationResult.failure(SHORT_LOG_MESSAGE)
		return _succeed()
	if _use_obstacle == null or _use_obstacle.state != Obstacle.State.INTACT:
		return MutationResult.failure(NO_TREE_MESSAGE)
	var feet := Vector2(player.global_position.x, player.global_position.z)
	terrain.timber.fell(_use_obstacle, _use_obstacle.position - feet)
	return _succeed()


## Resultado de una acción que no cambia el suelo.
func _succeed() -> MutationResult:
	var result := MutationResult.new()
	result.ok = true
	return result


## Motivo por el que no se puede usar la herramienta, o una cadena vacía.
func _get_problem(tool: ToolDefinition) -> String:
	match tool.action:
		ToolDefinition.Action.EXTRACT:
			if not _has_room(inventory) and not shovel.is_empty():
				return FULL_MESSAGE
		ToolDefinition.Action.DEPOSIT:
			if get_deposit_material() == 0:
				return "No llevas material"
		ToolDefinition.Action.SAW:
			if not _using and is_instance_valid(aimed_log):
				return SHORT_LOG_MESSAGE if aimed_log.length < Timber.MIN_CUT_M else ""
			if not _using and aimed_obstacle == null:
				return NO_TREE_MESSAGE
		ToolDefinition.Action.BREAK:
			if not _using and aimed_obstacle == null:
				return NO_ROCK_MESSAGE
	return ""


## Material que se depositaría ahora, o 0 si no se lleva ninguno.
func get_deposit_material() -> int:
	var ids: Array[int] = shovel.get_material_ids() + inventory.get_material_ids()
	if ids.is_empty() or ids.has(material_id):
		return 0 if ids.is_empty() else material_id
	return ids[0]


func _has_room(target_inventory: MaterialInventory) -> bool:
	return target_inventory.get_free_capacity() >= MIN_FREE_KG


## Si vuelve a haber sitio en la mochila, la palada en mano se guarda antes de
## excavar otra.
func _stow_shovel() -> void:
	for id: int in shovel.get_material_ids():
		var mass: float = minf(shovel.get_mass(id), inventory.get_free_capacity())
		terrain.materials.transfer(shovel, inventory, id, mass)


## La zona sigue al centro de la cámara, limitada al alcance del personaje.
func _update_target() -> void:
	var camera: Camera3D = player.camera
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + forward * AIM_RAY_LENGTH, TERRAIN_MASK))
	var feet: Vector3 = player.global_position
	var offset: Vector3 = forward.slide(Vector3.UP).normalized() * MAX_DISTANCE_M
	if not hit.is_empty():
		var point: Vector3 = hit["position"]
		var aimed: Vector3 = (point - feet).slide(Vector3.UP)
		# Un punto detrás del personaje, muy cerca de la cámara, no sirve.
		if aimed.dot(offset) > 0.0:
			offset = aimed.normalized() * clampf(aimed.length(), MIN_DISTANCE_M, MAX_DISTANCE_M)
		else:
			offset = offset.normalized() * MIN_DISTANCE_M
	target = feet + offset
	var surface: SurfaceSample = terrain.service.get_surface_sample(target)
	has_target = surface != null
	if not has_target:
		return
	target.y = surface.height
	# No se trabaja debajo del vehículo.
	var above: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			target + Vector3.UP * 3.0, target + Vector3.UP * 0.02, VEHICLE_MASK))
	has_target = above.is_empty()


## Busca lo que se quiere cortar: lo que está en el centro de la pantalla o, si no hay
## nada, lo más cercano al punto del suelo señalado.
func _update_object() -> void:
	aimed_obstacle = null
	aimed_log = null
	if not current.needs_object() or terrain.timber == null:
		return
	var feet: Vector3 = player.global_position
	var from: Vector3 = player.camera.global_position
	var forward: Vector3 = -player.camera.global_basis.z
	# Desde la altura del personaje: lo que queda entre él y la cámara no cuenta.
	from += forward * maxf((feet - from).dot(forward), 0.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + forward * AIM_RAY_LENGTH, OBJECT_MASK))
	var point: Vector3 = target
	var reach: float = OBJECT_SNAP_M
	if not hit.is_empty() and Vector2(hit["position"].x - feet.x, hit["position"].z - feet.z).length() <= OBJECT_REACH_M:
		point = hit["position"]
		reach = 0.3
	var place := Vector2(point.x, point.z)
	if current.action == ToolDefinition.Action.BREAK:
		aimed_obstacle = _find_obstacle(place, reach)
	elif not hit.is_empty() and reach < OBJECT_SNAP_M and hit["collider"] is WoodLog:
		aimed_log = hit["collider"]
	else:
		aimed_obstacle = _find_obstacle(place, reach)
		var near: float = reach if aimed_obstacle == null \
				else aimed_obstacle.position.distance_to(place) - aimed_obstacle.radius
		aimed_log = terrain.timber.find_nearest(place, near)
	if aimed_log != null:
		aimed_obstacle = null
		var ends: PackedVector3Array = aimed_log.get_ends()
		aimed_point = Geometry3D.get_closest_point_to_segment(point, ends[0], ends[1])
	if aimed_obstacle != null:
		aimed_point = Vector3(aimed_obstacle.position.x, 0.0, aimed_obstacle.position.y)
		aimed_point.y = terrain.service.get_surface_sample(aimed_point).height


func _find_obstacle(place: Vector2, reach: float) -> Obstacle:
	var found: Obstacle = terrain.obstacles.find_nearest(place, reach, true)
	var wants_tree: bool = current.action == ToolDefinition.Action.SAW
	return found if found != null and found.is_tree() == wants_tree else null


func _draw_ring() -> void:
	var mesh: ImmediateMesh = _ring.mesh
	mesh.clear_surfaces()
	var on_object: bool = current.needs_object()
	var found: bool = aimed_obstacle != null or aimed_log != null
	var center: Vector3 = _use_target if _using else (aimed_point if on_object and found else target)
	var radius: float = _used.radius if _using else current.radius
	var allowed: bool = _using or (on_object and found) or (not on_object and has_target and terrain.deformation.get_place_problem(
			Vector2(center.x, center.z), radius).is_empty())
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in RING_POINTS + 1:
		var angle: float = TAU * i / RING_POINTS
		var point: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		var surface: SurfaceSample = terrain.service.get_surface_sample(point)
		point.y = (surface.height if surface != null else center.y) + 0.03
		mesh.surface_set_color(VALID_COLOR if allowed else BLOCKED_COLOR)
		mesh.surface_add_vertex(point)
	mesh.surface_end()


func _set_message(text: String) -> void:
	# Un aviso se repite en cada intento, para que el jugador lo vuelva a ver.
	if text != _message or not text.is_empty():
		_message = text
		message_changed.emit(text)
