class_name ObservationCamera
extends Camera3D
## Cámara de debug. Botón derecho: orbitar. Botón central: desplazar. Rueda: zoom.

@export var target: Vector3 = Vector3.ZERO
@export_range(2.0, 100.0, 0.5, "suffix:m") var distance: float = 32.0
@export var yaw_degrees: float = 30.0
@export var pitch_degrees: float = 32.0

const ORBIT_SPEED: float = 0.3
const PAN_SPEED: float = 0.0015
const ZOOM_FACTOR: float = 1.1


func _ready() -> void:
	_update_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw_degrees -= motion.relative.x * ORBIT_SPEED
			pitch_degrees = clampf(pitch_degrees + motion.relative.y * ORBIT_SPEED, 3.0, 89.0)
			_update_transform()
		elif motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var right: Vector3 = basis.x
			var forward: Vector3 = Vector3.UP.cross(right)
			target += (forward * -motion.relative.y - right * motion.relative.x) \
					* distance * PAN_SPEED
			_update_transform()
	elif event is InputEventMouseButton and event.is_pressed():
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance / ZOOM_FACTOR, 2.0)
			_update_transform()
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance * ZOOM_FACTOR, 100.0)
			_update_transform()


func _update_transform() -> void:
	basis = Basis.from_euler(Vector3(deg_to_rad(-pitch_degrees), deg_to_rad(yaw_degrees), 0.0))
	position = target + basis.z * distance
