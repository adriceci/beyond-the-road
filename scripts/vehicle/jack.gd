class_name Jack
extends RefCounted
## Gato hidráulico: una pata que sale del chasis junto a una rueda y la levanta del suelo,
## para rellenar la rodera o meter una plancha.

const LIFT_M: float = 0.3
const LIFT_SECONDS: float = 3.0
const STIFFNESS: float = 60000.0
const DAMPING: float = 6000.0
const MAX_FORCE: float = 14000.0
## Hasta dónde llega la pata y a qué distancia de la rueda se trabaja debajo.
const REACH_M: float = 1.6
const WORK_M: float = 0.9
const INSET_M: float = 0.32

var wheel: VehicleWheel
var _length: float = 0.0
var _raised: float = 0.0


func is_up() -> bool:
	return wheel != null


## Pone el gato junto a una rueda.
func place(at: VehicleWheel, vehicle: TestVehicleController) -> bool:
	var hit: Dictionary = _find_ground(at, vehicle)
	if hit.is_empty():
		return false
	wheel = at
	_raised = 0.0
	_length = _get_foot(vehicle).distance_to(hit["position"])
	return true


func remove() -> void:
	wheel = null


func covers(point: Vector3) -> bool:
	return is_up() and Vector2(point.x - wheel.global_position.x, point.z - wheel.global_position.z).length() < WORK_M


func advance(vehicle: TestVehicleController, delta: float) -> void:
	if not is_up():
		return
	var hit: Dictionary = _find_ground(wheel, vehicle)
	if hit.is_empty():
		return
	_raised = move_toward(_raised, LIFT_M, LIFT_M / LIFT_SECONDS * delta)
	var foot: Vector3 = _get_foot(vehicle)
	var arm: Vector3 = foot - vehicle.global_position
	var velocity: Vector3 = vehicle.linear_velocity + vehicle.angular_velocity.cross(foot - vehicle.to_global(vehicle.center_of_mass))
	var push: float = (_length + _raised - foot.distance_to(hit["position"])) * STIFFNESS - velocity.y * DAMPING
	vehicle.apply_force(Vector3.UP * clampf(push, 0.0, MAX_FORCE), arm)


func _get_foot(vehicle: TestVehicleController) -> Vector3:
	var at: Vector3 = wheel.position
	return vehicle.to_global(Vector3(at.x - signf(at.x) * INSET_M, 0.0, at.z * 0.72))


func _find_ground(at: VehicleWheel, vehicle: TestVehicleController) -> Dictionary:
	var before: VehicleWheel = wheel
	wheel = at
	var foot: Vector3 = _get_foot(vehicle)
	wheel = before
	return vehicle.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			foot, foot + Vector3.DOWN * REACH_M, 1, [vehicle.get_rid()]))
