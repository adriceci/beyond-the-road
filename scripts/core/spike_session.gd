class_name SpikeSession
extends Node3D
## Controla la escena de prueba: reparte la entrada entre conducir y observar.

enum Mode { DRIVING, OBSERVING }

## Por debajo de esta altura se considera que el vehículo ha caído del terreno.
const FALL_LIMIT_M: float = -10.0

var mode: Mode = Mode.DRIVING

@onready var terrain: TerrainWorld = $Terrain
@onready var vehicle: TestVehicleController = $TestVehicle
@onready var vehicle_spawn: Marker3D = $VehicleSpawn
@onready var wheel_deformation: WheelDeformationSystem = $WheelDeformation
@onready var _follow_camera: FollowCamera = $FollowCamera
@onready var _observer_camera: ObservationCamera = $ObservationCamera
@onready var _inspector: TerrainInspector = $TerrainInspector


func _ready() -> void:
	vehicle.terrain = terrain.service
	respawn_vehicle()
	set_mode(Mode.DRIVING)


func _physics_process(_delta: float) -> void:
	if mode == Mode.DRIVING:
		vehicle.throttle = Input.get_axis("move_back", "move_forward")
		vehicle.steering = Input.get_axis("move_left", "move_right")
		vehicle.brake = Input.get_action_strength("brake")
	if vehicle.global_position.y < FALL_LIMIT_M:
		respawn_vehicle()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_observer"):
		set_mode(Mode.OBSERVING if mode == Mode.DRIVING else Mode.DRIVING)
	elif event.is_action_pressed("reset_vehicle"):
		respawn_vehicle()


func set_mode(value: Mode) -> void:
	mode = value
	vehicle.throttle = 0.0
	vehicle.steering = 0.0
	vehicle.brake = 0.0 if mode == Mode.DRIVING else 1.0
	var observing: bool = mode == Mode.OBSERVING
	_inspector.set_active(observing)
	_observer_camera.set_process_unhandled_input(observing)
	if observing:
		_observer_camera.make_current()
	else:
		_follow_camera.make_current()


func respawn_vehicle() -> void:
	var spawn: Vector3 = vehicle_spawn.global_position
	spawn.y = terrain.service.get_surface_sample(spawn).height
	vehicle.reset_to(spawn, vehicle_spawn.global_rotation.y)
	wheel_deformation.clear()
	_follow_camera.snap()
