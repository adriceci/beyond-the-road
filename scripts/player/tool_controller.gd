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
const VALID_COLOR: Color = Color(0.4, 1.0, 0.5)
const BLOCKED_COLOR: Color = Color(1.0, 0.35, 0.3)

@export var tools: Array[ToolDefinition] = []
@export var player: PlayerController
@export var terrain: TerrainWorld

var inventory: MaterialInventory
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
var _message: String = ""

@onready var _ring: MeshInstance3D = $Ring


func _ready() -> void:
	current = tools[0]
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


## Empieza a usar la herramienta. Se completa al pasar su duración.
func start_use() -> void:
	if not _active or _using or not has_target:
		return
	_using = true
	_use_target = target
	progress = 0.0
	player.using_tool = true


func is_using() -> bool:
	return _using


func _physics_process(delta: float) -> void:
	_update_target()
	if _using:
		progress += delta / current.duration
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
	match current.action:
		ToolDefinition.Action.EXTRACT:
			var mass: float = minf(current.mass_per_use, inventory.get_free_capacity())
			if mass <= 0.0:
				return MutationResult.failure("La mochila está llena")
			return terrain.materials.extract(center, current.radius, mass, inventory)
		ToolDefinition.Action.DEPOSIT:
			var mass: float = minf(current.mass_per_use, inventory.get_mass(material_id))
			if mass <= 0.0:
				return MutationResult.failure("No llevas material")
			return terrain.materials.deposit(center, current.radius, mass, material_id, inventory)
		ToolDefinition.Action.COMPACT:
			return terrain.deformation.compact(center, current.radius, current.strength)
		_:
			return terrain.deformation.level(center, current.radius, current.strength)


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
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in RING_POINTS + 1:
		var angle: float = TAU * i / RING_POINTS
		var point: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * current.radius
		var surface: SurfaceSample = terrain.service.get_surface_sample(point)
		point.y = (surface.height if surface != null else center.y) + 0.03
		mesh.surface_set_color(VALID_COLOR if has_target or _using else BLOCKED_COLOR)
		mesh.surface_add_vertex(point)
	mesh.surface_end()


func _set_message(text: String) -> void:
	if text != _message:
		_message = text
		message_changed.emit(text)
