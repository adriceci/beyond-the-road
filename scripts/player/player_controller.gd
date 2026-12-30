class_name PlayerController
extends CharacterBody3D
## Personaje a pie en tercera persona. La sesión fija move_input y running; la
## cámara responde al ratón mientras el personaje está activo.

enum State { INACTIVE, IDLE, WALKING, RUNNING, USING_TOOL }

const MOUSE_SENSITIVITY: float = 0.003
const MIN_PITCH: float = -1.3
const MAX_PITCH: float = 0.5
const TURN_SPEED: float = 12.0
## Dónde lleva una piedra, respecto a los pies.
const STONE_PLACE := Vector3(0.0, 0.95, -0.5)

@export_range(0.5, 10.0, 0.1, "suffix:m/s") var walk_speed: float = 2.2
@export_range(0.5, 15.0, 0.1, "suffix:m/s") var run_speed: float = 4.5
## Lo que suben los pies. Un tronco caído del camino mide unos 0,75 m.
@export_range(0.1, 3.0, 0.05, "suffix:m") var jump_height: float = 1.15
@export_range(1.0, 60.0, 1.0, "suffix:m/s²") var acceleration: float = 14.0

## Dirección deseada respecto a la cámara (x: derecha, y: atrás), de longitud 0 a 1.
var move_input: Vector2 = Vector2.ZERO
var running: bool = false
## Mientras usa una herramienta no camina.
var using_tool: bool = false
## Parte de la velocidad normal, menor que 1 al arrastrar algo. Entonces no se corre.
var speed_factor: float = 1.0
var state: State = State.INACTIVE
var terrain: TerrainService

var _stone: MeshInstance3D

@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm/Camera
@onready var _yaw: Node3D = $CameraYaw
@onready var _pitch: Node3D = $CameraYaw/CameraPitch
@onready var _model: Node3D = $Model
@onready var _shovel: Node3D = $Model/Shovel
@onready var _shovel_load: MeshInstance3D = $Model/Shovel/Load
@onready var _saw: Node3D = $Model/Saw
@onready var _pick: Node3D = $Model/Pick
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	($CameraYaw/CameraPitch/SpringArm as SpringArm3D).add_excluded_object(get_rid())
	# Un tronco no lo lleva encima como una plataforma. Si no, al andar lo hace rodar, el
	# tronco lo acelera a él, y así cada vez más deprisa.
	platform_floor_layers &= ~TestVehicleController.WOOD_LAYER
	set_active(false)


func set_active(active: bool) -> void:
	state = State.IDLE if active else State.INACTIVE
	visible = active
	_collision.disabled = not active
	set_physics_process(active)
	set_process_unhandled_input(active)
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO


## Coloca al personaje con los pies en ground, mirando hacia yaw.
func place(ground: Vector3, yaw: float) -> void:
	global_position = ground + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	_teleport_body()
	set_view(yaw, -0.45)
	_model.rotation.y = yaw


## Devuelve false si no puede: en el aire, trabajando o arrastrando un tronco.
func jump() -> bool:
	if state == State.INACTIVE or using_tool or speed_factor < 1.0 or not is_on_floor():
		return false
	velocity.y = sqrt(2.0 * get_gravity().length() * jump_height)
	return true


## Lleva el cuerpo físico a su sitio de golpe. Si no, el motor recorre el salto en un solo
## paso, a cientos de m/s, y lanza lo que toque, como el vehículo del que se acaba de bajar.
func _teleport_body() -> void:
	var body: RID = get_rid()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_KINEMATIC)
	reset_physics_interpolation()


func set_view(yaw: float, pitch: float) -> void:
	_yaw.rotation.y = yaw
	_pitch.rotation.x = clampf(pitch, MIN_PITCH, MAX_PITCH)


## Hacia dónde se intenta andar, en el mundo. Cero si está quieto o no puede.
func get_wanted_direction() -> Vector3:
	var input: Vector2 = Vector2.ZERO if state == State.INACTIVE else _get_input()
	return (_yaw.global_basis * Vector3(input.x, 0.0, input.y)).normalized()


func _get_input() -> Vector2:
	return Vector2.ZERO if using_tool else move_input.limit_length()


func get_view_yaw() -> float:
	return _yaw.rotation.y


## Muestra la pala en las manos y el material que lleva, de 0 (vacía) a 1 (llena).
func show_shovel(held: bool, fill: float, color: Color) -> void:
	_shovel.visible = held
	_shovel_load.visible = fill > 0.0
	var load_material: StandardMaterial3D = _shovel_load.mesh.surface_get_material(0)
	load_material.albedo_color = color
	_shovel_load.scale = Vector3.ONE * maxf(pow(fill, 1.0 / 3.0), 0.01)


## Muestra en las manos la motosierra o el pico, si action es una de ellas.
func show_tool(action: ToolDefinition.Action) -> void:
	_saw.visible = action == ToolDefinition.Action.SAW
	_pick.visible = action == ToolDefinition.Action.BREAK


## Lleva una piedra delante del pecho, o ninguna si es null.
func show_stone(stone: Stone) -> void:
	if is_instance_valid(_stone):
		_stone.queue_free()
	_stone = null
	if stone != null:
		_stone = MeshInstance3D.new()
		_stone.mesh = stone.model.mesh
		_stone.material_override = stone.model.material_override
		_stone.scale = stone.model.scale
		_stone.position = STONE_PLACE
		_model.add_child(_stone)


func get_shape() -> Shape3D:
	return _collision.shape


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		set_view(_yaw.rotation.y - motion.relative.x * MOUSE_SENSITIVITY,
				_pitch.rotation.x - motion.relative.y * MOUSE_SENSITIVITY)


func _physics_process(delta: float) -> void:
	var input: Vector2 = _get_input()
	var direction: Vector3 = _yaw.global_basis * Vector3(input.x, 0.0, input.y)
	var target: Vector3 = direction * (run_speed if running and speed_factor >= 1.0 else walk_speed * speed_factor)
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity = Vector3(horizontal.x, velocity.y, horizontal.z)
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_stay_above_terrain()
	_update_state(input)
	var facing: float = _yaw.rotation.y if using_tool else atan2(-direction.x, -direction.z)
	if using_tool or direction.length() > 0.1:
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, 1.0 - exp(-TURN_SPEED * delta))


## El terreno puede subir bajo los pies al depositar material.
func _stay_above_terrain() -> void:
	if terrain == null:
		return
	var surface: SurfaceSample = terrain.get_surface_sample(global_position)
	if surface != null and global_position.y < surface.height - 0.05:
		global_position.y = surface.height
		velocity.y = 0.0


func _update_state(input: Vector2) -> void:
	if using_tool:
		state = State.USING_TOOL
	elif input.length() < 0.1:
		state = State.IDLE
	else:
		state = State.RUNNING if running else State.WALKING
