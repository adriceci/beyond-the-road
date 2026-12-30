class_name FollowCamera
extends Camera3D
## Cámara de conducción: sigue al vehículo por detrás y se gira con el ratón. Si se
## deja de mover el ratón en marcha, vuelve sola detrás del vehículo.

const MOUSE_SENSITIVITY: float = 0.003
const DEFAULT_PITCH: float = 0.29
const MIN_PITCH: float = 0.05
const MAX_PITCH: float = 1.3
## Segundos sin mover el ratón antes de volver detrás del vehículo.
const RECENTER_DELAY: float = 1.5
const RECENTER_SPEED: float = 2.5
## Por debajo de esta velocidad (m/s) no vuelve, para poder mirar alrededor parado.
const RECENTER_MIN_SPEED: float = 1.0
const GROUND_CLEARANCE_M: float = 0.4

@export var target: RigidBody3D
@export var terrain: TerrainWorld
@export_range(1.0, 20.0, 0.1, "suffix:m") var distance: float = 6.3
@export_range(0.5, 20.0, 0.1) var smoothing: float = 5.0

var _heading: Vector3 = Vector3.FORWARD
## Giro respecto a la parte trasera del vehículo, en radianes.
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = DEFAULT_PITCH
var _idle_seconds: float = 0.0


func _ready() -> void:
	snap()


## Se coloca detrás del objetivo sin transición.
func snap() -> void:
	_heading = _get_target_heading()
	_orbit_yaw = 0.0
	_orbit_pitch = DEFAULT_PITCH
	_place()


## Gira alrededor del vehículo. relative es el movimiento del ratón, en píxeles.
func orbit(relative: Vector2) -> void:
	_orbit_yaw = wrapf(_orbit_yaw - relative.x * MOUSE_SENSITIVITY, -PI, PI)
	_orbit_pitch = clampf(_orbit_pitch + relative.y * MOUSE_SENSITIVITY, MIN_PITCH, MAX_PITCH)
	_idle_seconds = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if current and event is InputEventMouseMotion \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		orbit((event as InputEventMouseMotion).relative)


func _process(delta: float) -> void:
	_heading = _heading.slerp(_get_target_heading(), 1.0 - exp(-smoothing * delta)).normalized()
	_idle_seconds += delta
	if _idle_seconds > RECENTER_DELAY and target.linear_velocity.length() > RECENTER_MIN_SPEED:
		var weight: float = 1.0 - exp(-RECENTER_SPEED * delta)
		_orbit_yaw = lerpf(_orbit_yaw, 0.0, weight)
		_orbit_pitch = lerpf(_orbit_pitch, DEFAULT_PITCH, weight)
	_place()


func _get_target_heading() -> Vector3:
	var flat: Vector3 = (-target.global_basis.z).slide(Vector3.UP)
	return flat.normalized() if flat.length() > 0.1 else _heading


func _place() -> void:
	var focus: Vector3 = target.global_position + Vector3.UP * 0.8
	var behind: Vector3 = -_heading.rotated(Vector3.UP, _orbit_yaw)
	var place: Vector3 = focus + (behind * cos(_orbit_pitch) + Vector3.UP * sin(_orbit_pitch)) * distance
	# No se mete bajo el suelo en cuestas o junto a montículos.
	if terrain != null and terrain.service != null:
		var surface: SurfaceSample = terrain.service.get_surface_sample(place)
		if surface != null:
			place.y = maxf(place.y, surface.height + GROUND_CLEARANCE_M)
	global_position = place
	look_at(focus, Vector3.UP)
