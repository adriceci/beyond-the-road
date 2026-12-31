class_name Winch
extends Node3D
## Cabrestante del vehículo: un cable que se engancha a un árbol, una roca, un tronco o un coche
## atascado y tira.
## Contra algo fijo se mueve el vehículo; contra un tronco suelto se mueve el que pese menos.
## Mientras no recoge, el cable corre libre.

signal message_changed(text: String)

const MAX_LENGTH_M: float = 20.0
## Más cerca que esto deja de recoger.
const MIN_LENGTH_M: float = 1.6
const MAX_FORCE_N: float = 15000.0
## Velocidad a la que recoge, en m/s.
const SPEED: float = 0.7
## Cuánto responde a la diferencia de velocidad, por kilo de lo que se mueve: al momento y
## por cada segundo que dura.
const QUICK_GAIN: float = 8.0
const SLOW_GAIN: float = 40.0
## Una roca menor cedería.
const MIN_ROCK_SCALE: float = 0.7
## Lo que puede estorbar cerca del punto de enganche sin contar como obstáculo.
const CLEAR_M: float = 0.7
## Medida de un coche, para lo mismo.
const CAR_M: float = 1.2
## Obstáculos, madera suelta y construcciones.
const BLOCKING_MASK: int = 8 | 16 | 32
const POINTS: int = 16
const WIDTH_M: float = 0.03
const COLOR := Color(0.13, 0.13, 0.14)

@export var vehicle: TestVehicleController
@export var terrain: TerrainWorld

## Recoger cable. Lo fija la sesión en cada paso.
var reeling: bool = false
## Lo que tira de más con el cabrestante de un vehículo pesado.
var strength: float = 1.0
## Tensión del cable, en N. Cero si no está recogiendo.
var tension: float = 0.0
## Metros por segundo que se están recogiendo.
var reel_speed: float = 0.0

var _obstacle: Obstacle
var _state: Obstacle.State
## Tronco o coche al que está enganchado.
var _log: RigidBody3D
## Punto de enganche: en el mundo o, si es un tronco, en sus ejes.
var _point: Vector3
var _hook: Node3D
var _mesh := ImmediateMesh.new()

var _front: Node3D
var _rear: Node3D
@onready var _model: Node3D = preload("res://resources/models/winch.glb").instantiate()


func _ready() -> void:
	# Antes que el vehículo, para que sepa en este mismo paso si tiran de él.
	process_physics_priority = -10
	_model.visible = false
	_hang()
	vehicle.replacing.connect(_unhang)
	vehicle.replaced.connect(_hang)
	var view := MeshInstance3D.new()
	view.mesh = _mesh
	view.top_level = true
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.6
	view.material_override = material
	add_child(view)


## Los enganches son del modelo, que cambia con el vehículo.
func _hang() -> void:
	_front = vehicle.animator.find_child("TowFront", true, false)
	_rear = vehicle.animator.find_child("TowRear", true, false)
	_front.add_child(_model)


func _unhang() -> void:
	release()
	_front.remove_child(_model)


## Se ve en el morro del vehículo cuando ya es del jugador.
func set_installed(value: bool) -> void:
	_model.visible = value


func is_attached() -> bool:
	return _hook != null


## El otro extremo es un tronco suelto, y no algo fijo.
func is_pulling_log() -> bool:
	return is_attached() and _has_log() and not (_log is WoodLog and (_log as WoodLog).stuck)


## Engancha el cable a un punto. Devuelve el motivo si no se puede.
func attach(obstacle: Obstacle, wood: RigidBody3D, point: Vector3) -> String:
	var problem: String = get_attach_problem(obstacle, wood, point)
	if not problem.is_empty():
		return problem
	_hook = _get_nearest_hook(point)
	_obstacle = obstacle
	_log = wood
	if wood != null:
		_point = wood.global_transform.affine_inverse() * point
	else:
		_state = obstacle.state
		_point = point
	tension = 0.0
	return ""


func get_attach_problem(obstacle: Obstacle, wood: RigidBody3D, point: Vector3) -> String:
	if obstacle == null and wood == null:
		return "Apunta a un árbol, a una roca o a un tronco"
	if obstacle != null and not obstacle.is_tree() and obstacle.scale < MIN_ROCK_SCALE:
		return "Esta roca no aguantaría el tirón"
	var hook: Vector3 = _get_nearest_hook(point).global_position
	if hook.distance_to(point) > MAX_LENGTH_M:
		return "El cable solo llega a %.0f m del vehículo" % MAX_LENGTH_M
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(hook, point, BLOCKING_MASK))
	var size: float = obstacle.radius if obstacle != null else (wood as WoodLog).radius if wood is WoodLog else CAR_M
	var clear: float = CLEAR_M + size * 2.0
	if not hit.is_empty() and point.distance_to(hit["position"]) > clear:
		return "Algo se interpone entre el vehículo y este punto"
	return ""


## Devuelve false si no había nada enganchado.
func release(reason: String = "") -> bool:
	if not is_attached():
		return false
	_hook = null
	_obstacle = null
	_log = null
	reeling = false
	tension = 0.0
	reel_speed = 0.0
	vehicle.towed = false
	_mesh.clear_surfaces()
	if not reason.is_empty():
		message_changed.emit(reason)
	return true


## Metros de cable entre el vehículo y el enganche.
func get_length() -> float:
	return _hook.global_position.distance_to(get_anchor_point()) if is_attached() else 0.0


func get_anchor_point() -> Vector3:
	return _log.global_transform * _point if _has_log() else _point


## Un tronco que se acaba de cortar sigue existiendo un momento, pero ya no está en el mundo.
func _has_log() -> bool:
	return is_instance_valid(_log) and _log.is_inside_tree()


func _get_nearest_hook(point: Vector3) -> Node3D:
	return _front if _front.global_position.distance_to(point) \
			<= _rear.global_position.distance_to(point) else _rear


func _physics_process(delta: float) -> void:
	if not is_attached():
		return
	if (_obstacle != null and _obstacle.state != _state) or (_obstacle == null and not _has_log()):
		release("El cable se ha soltado")
		return
	var length: float = get_length()
	if length > MAX_LENGTH_M * 1.05:
		release("No queda más cable: se ha soltado")
		return
	var pulls: bool = reeling and length > MIN_LENGTH_M
	# Con el freno puesto no avanzaría, salvo que lo que tenga que moverse sea el tronco.
	vehicle.towed = pulls and not is_pulling_log()
	if pulls:
		_pull(delta)
	else:
		tension = 0.0
		reel_speed = 0.0


func _pull(delta: float) -> void:
	var from: Vector3 = _hook.global_position
	var to: Vector3 = get_anchor_point()
	var way: Vector3 = from.direction_to(to)
	var arm: Vector3 = from - vehicle.global_position
	var speed: Vector3 = vehicle.linear_velocity + vehicle.angular_velocity.cross(
			from - vehicle.to_global(vehicle.center_of_mass))
	var moved: float = vehicle.mass
	if is_pulling_log():
		moved = minf(moved, _log.mass)
		speed -= _log.linear_velocity + _log.angular_velocity.cross(to - _log.global_position)
	reel_speed = speed.dot(way)
	var missing: float = SPEED - reel_speed
	var limit: float = MAX_FORCE_N * strength
	tension = clampf(tension + missing * SLOW_GAIN * moved * delta, 0.0, limit)
	var force: float = clampf(tension + missing * QUICK_GAIN * moved, 0.0, limit)
	vehicle.apply_force(way * force, arm)
	if is_pulling_log():
		_log.call(&"wake")
		_log.apply_force(-way * force, to - _log.global_position)


func _process(_delta: float) -> void:
	if is_attached():
		_draw_cable()


## Una cinta que mira a la cámara. Suelta cuelga; tirando se tensa.
func _draw_cable() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var from: Vector3 = _hook.get_global_transform_interpolated().origin
	var to: Vector3 = _log.get_global_transform_interpolated() * _point if _has_log() else _point
	var sag: float = 0.0 if tension > 0.0 else minf(from.distance_to(to) * 0.05, 0.5)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in POINTS + 1:
		var part: float = float(i) / POINTS
		var point: Vector3 = from.lerp(to, part) + Vector3.DOWN * sag * 4.0 * part * (1.0 - part)
		if sag > 0.0:
			var surface: SurfaceSample = terrain.service.get_surface_sample(point)
			if surface != null:
				point.y = maxf(point.y, surface.height + 0.03)
		var side: Vector3 = (to - from).cross(camera.global_position - point).normalized() * WIDTH_M * 0.5
		_mesh.surface_set_normal(Vector3.UP)
		_mesh.surface_add_vertex(point - side)
		_mesh.surface_set_normal(Vector3.UP)
		_mesh.surface_add_vertex(point + side)
	_mesh.surface_end()
