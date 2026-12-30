class_name VehicleAnimator
extends Node3D
## Lo que se ve del vehículo: ruedas, volante, puertas, portón y quien conduce. La física no
## depende de nada de esto.

## Ha terminado de bajar, o se ha interrumpido.
signal exited

## Eje del volante, hacia quien conduce, y lo que gira a cada lado.
const STEERING_AXIS := Vector3(0.0, 0.6, 0.8)
const STEERING_TURN: float = PI * 0.5
## A esta velocidad ya no se espera a que termine de sentarse.
const MOVING_SPEED: float = 0.6

@export var vehicle: TestVehicleController
@export var driver: DriverAnimator

## vehicle_enter o vehicle_exit mientras dura; vacío si no.
var climbing: StringName = &""

var _climb_left: float = 0.0
@onready var _player: AnimationPlayer = $AnimationPlayer
@onready var _steering_wheel: Node3D = find_child("SteeringWheel")


func _ready() -> void:
	# Cada rueda del modelo pasa a colgar de la que mueve la física.
	for wheel: Node3D in vehicle.get_node("Wheels").get_children():
		var mesh: Node3D = find_child("%sMesh" % wheel.name, true, false)
		mesh.reparent(wheel.get_node("Visual"), false)
	driver.sit()


func _process(delta: float) -> void:
	if climbing == &"":
		if driver.visible:
			driver.drive(vehicle, delta)
			_steering_wheel.basis = Basis(STEERING_AXIS, -driver.steering * STEERING_TURN)
		return
	_climb_left -= delta
	var hurried: bool = climbing == &"vehicle_enter" \
			and (not is_zero_approx(vehicle.throttle) or vehicle.linear_velocity.length() > MOVING_SPEED)
	if _climb_left <= 0.0 or hurried:
		finish()


## Enseña o quita a quien conduce, sin animación.
func set_occupied(occupied: bool) -> void:
	finish()
	driver.visible = occupied
	if occupied:
		driver.sit()


func enter() -> void:
	_climb(&"vehicle_enter")


func exit() -> void:
	_climb(&"vehicle_exit")


## Termina de subir o de bajar de golpe.
func finish() -> void:
	if climbing == &"":
		return
	var leaving: bool = climbing == &"vehicle_exit"
	climbing = &""
	_player.seek(_player.current_animation_length, true)
	_player.stop(true)
	driver.visible = not leaving
	if leaving:
		exited.emit()
	else:
		driver.sit()


func open_tailgate() -> void:
	finish()
	_player.stop()
	_player.play(&"tailgate_dump")


func _climb(clip: StringName) -> void:
	finish()
	if _player.is_playing():
		# El portón no se queda a medias.
		_player.seek(_player.current_animation_length, true)
	climbing = clip
	_climb_left = _player.get_animation(clip).length
	driver.visible = true
	driver.climb(clip)
	_player.play(clip)
