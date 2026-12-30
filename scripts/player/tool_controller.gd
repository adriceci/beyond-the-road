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
const RING_POINTS: int = 32
## Menos que esto no cuenta como sitio libre, para no dar paladas vacías.
const MIN_FREE_KG: float = 0.01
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
## Avance del uso en curso, de 0 a 1.
var progress: float = 0.0
var last_result: MutationResult

var _active: bool = false
var _using: bool = false
var _use_target: Vector3
## Herramienta del uso en curso. El botón derecho deposita sin cambiar la elegida.
var _used: ToolDefinition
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
	if not _active or _using or not has_target:
		return
	var problem: String = _get_problem(tool)
	if not problem.is_empty():
		last_result = MutationResult.failure(problem)
		_set_message(problem)
		return
	_used = tool
	_using = true
	_use_target = target
	progress = 0.0
	player.using_tool = true


func is_using() -> bool:
	return _using


func _physics_process(delta: float) -> void:
	_update_target()
	if _using:
		progress += delta / _used.duration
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
	var material_id: int = terrain.generator.material.material_id
	# La carga pudo cambiar durante el uso.
	var problem: String = _get_problem(_used)
	if not problem.is_empty():
		return MutationResult.failure(problem)
	match _used.action:
		ToolDefinition.Action.EXTRACT:
			_stow_shovel()
			var into: MaterialInventory = inventory if _has_room(inventory) else shovel
			var mass: float = minf(_used.mass_per_use, into.get_free_capacity())
			return terrain.materials.extract(center, _used.radius, mass, into)
		ToolDefinition.Action.DEPOSIT:
			var from: MaterialInventory = shovel if shovel.get_mass(material_id) > 0.0 else inventory
			var mass: float = minf(_used.mass_per_use, from.get_mass(material_id))
			return terrain.materials.deposit(center, _used.radius, mass, material_id, from)
		ToolDefinition.Action.COMPACT:
			return terrain.deformation.compact(center, _used.radius, _used.strength)
		_:
			return terrain.deformation.level(center, _used.radius, _used.strength)


## Motivo por el que no se puede usar la herramienta, o una cadena vacía.
func _get_problem(tool: ToolDefinition) -> String:
	match tool.action:
		ToolDefinition.Action.EXTRACT:
			if not _has_room(inventory) and shovel.get_total_mass() > 0.0:
				return "Mochila y pala llenas. Deposita con el botón derecho"
		ToolDefinition.Action.DEPOSIT:
			if shovel.get_total_mass() + inventory.get_total_mass() <= 0.0:
				return "No llevas material"
	return ""


func _has_room(target_inventory: MaterialInventory) -> bool:
	return target_inventory.get_free_capacity() >= MIN_FREE_KG


## Si vuelve a haber sitio en la mochila, la palada en mano se guarda antes de
## excavar otra.
func _stow_shovel() -> void:
	var material_id: int = terrain.generator.material.material_id
	var mass: float = minf(shovel.get_mass(material_id), inventory.get_free_capacity())
	terrain.materials.transfer(shovel, inventory, material_id, mass)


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


func _draw_ring() -> void:
	var mesh: ImmediateMesh = _ring.mesh
	mesh.clear_surfaces()
	var center: Vector3 = _use_target if _using else target
	var radius: float = _used.radius if _using else current.radius
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in RING_POINTS + 1:
		var angle: float = TAU * i / RING_POINTS
		var point: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		var surface: SurfaceSample = terrain.service.get_surface_sample(point)
		point.y = (surface.height if surface != null else center.y) + 0.03
		mesh.surface_set_color(VALID_COLOR if has_target or _using else BLOCKED_COLOR)
		mesh.surface_add_vertex(point)
	mesh.surface_end()


func _set_message(text: String) -> void:
	# Un aviso se repite en cada intento, para que el jugador lo vuelva a ver.
	if text != _message or not text.is_empty():
		_message = text
		message_changed.emit(text)
