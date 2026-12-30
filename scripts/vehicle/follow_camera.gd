class_name FollowCamera
extends Camera3D
## Cámara de conducción: sigue al vehículo por detrás con suavidad.

@export var target: Node3D
@export_range(1.0, 20.0, 0.1, "suffix:m") var distance: float = 6.0
@export_range(0.0, 10.0, 0.1, "suffix:m") var height: float = 2.6
@export_range(0.5, 20.0, 0.1) var smoothing: float = 5.0

var _heading: Vector3 = Vector3.FORWARD


func _ready() -> void:
	snap()


## Se coloca detrás del objetivo sin transición.
func snap() -> void:
	_heading = _get_target_heading()
	_place()


func _process(delta: float) -> void:
	_heading = _heading.slerp(_get_target_heading(), 1.0 - exp(-smoothing * delta)).normalized()
	_place()


func _get_target_heading() -> Vector3:
	var flat: Vector3 = (-target.global_basis.z).slide(Vector3.UP)
	return flat.normalized() if flat.length() > 0.1 else _heading


func _place() -> void:
	var focus: Vector3 = target.global_position + Vector3.UP * 0.8
	global_position = focus - _heading * distance + Vector3.UP * (height - 0.8)
	look_at(focus, Vector3.UP)
