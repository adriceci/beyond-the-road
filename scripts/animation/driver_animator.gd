class_name DriverAnimator
extends CharacterRig
## Quien va al volante. Es otra copia del personaje, que solo se ve en el vehículo y mientras
## sube o baja: el personaje a pie se queda donde estaba.

## Lo que tarda en girar el volante de un lado al centro y en pisar un pedal del todo.
const STEER_SECONDS: float = 0.3
const PEDAL_SECONDS: float = 0.12
const LOOK_BACK_SECONDS: float = 0.5
const REVERSE_SPEED: float = 0.3

## Dónde empieza a subir y dónde se sienta, respecto al vehículo.
@export var door_mark: Node3D
@export var seat: Node3D

## De -1 (izquierda) a 1 (derecha), como gira el volante.
var steering: float = 0.0

var _throttle: float = 0.0
var _brake: float = 0.0
var _back: float = 0.0


func _build() -> StringName:
	(find_child("Backpack") as Node3D).visible = false
	var base: StringName = _add_switch(&"base", [&"drive_idle", &"vehicle_enter", &"vehicle_exit"])
	var hands: StringName = _add_layer(&"steer", base, _add_clip(&"drive_steer"), upper_body)
	var foot: PackedStringArray = _get_branch("RightUpperLeg")
	var gas: StringName = _add_layer(&"throttle", hands, _add_clip(&"drive_throttle"), foot)
	var stop: StringName = _add_layer(&"brake", gas, _add_clip(&"drive_brake"), foot)
	return _add_layer(&"reverse", stop, _add_clip(&"drive_reverse"), upper_body)


## Se coloca y empieza a subir o a bajar.
func climb(clip: StringName) -> void:
	_put_at(door_mark, -PI * 0.5)
	play(&"base", clip, 0.0)
	_set_controls(0.0)
	refresh()


func sit() -> void:
	_put_at(seat, 0.0)
	play(&"base", &"drive_idle", 0.0)
	_set_controls(1.0)
	refresh()


## Acerca las manos y los pies a los mandos.
func drive(vehicle: TestVehicleController, delta: float) -> void:
	var speed: float = vehicle.get_forward_speed()
	var opposes: bool = vehicle.throttle * speed < 0.0 and absf(speed) > 0.5
	var backwards: bool = vehicle.throttle < 0.0 and speed < -REVERSE_SPEED
	steering = move_toward(steering, vehicle.steering, delta / STEER_SECONDS)
	_throttle = move_toward(_throttle, 0.0 if opposes else absf(vehicle.throttle), delta / PEDAL_SECONDS)
	_brake = move_toward(_brake, 1.0 if opposes else vehicle.brake, delta / PEDAL_SECONDS)
	_back = move_toward(_back, 1.0 if backwards else 0.0, delta / LOOK_BACK_SECONDS)
	_set_controls(1.0)


func _set_controls(weight: float) -> void:
	set_weight(&"steer", weight)
	set_weight(&"throttle", weight if _throttle > 0.0 else 0.0)
	set_weight(&"brake", weight if _brake > 0.0 else 0.0)
	set_weight(&"reverse", weight * minf(_back * 4.0, 1.0))
	seek(&"drive_steer", (steering + 1.0) * 0.5 * get_clip_length(&"drive_steer"))
	seek(&"drive_throttle", _throttle * get_clip_length(&"drive_throttle"))
	seek(&"drive_brake", _brake * get_clip_length(&"drive_brake"))
	seek(&"drive_reverse", _back * get_clip_length(&"drive_reverse"))


func _put_at(mark: Node3D, turn: float) -> void:
	position = mark.position
	rotation.y = turn
