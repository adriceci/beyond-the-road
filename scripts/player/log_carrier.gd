class_name LogCarrier
extends Node
## Arrastra a mano un trozo de tronco. El trozo sigue siendo un cuerpo físico: puede
## chocar y engancharse.

signal message_changed(text: String)

## Más peso que esto no se puede arrastrar.
const MAX_MASS_KG: float = 110.0
## Distancia del personaje a la superficie del tronco para agarrarlo.
const GRAB_REACH_M: float = 1.4
## Separación entre el personaje y el extremo más cercano.
const GAP_M: float = 0.5
## Hacia la derecha, para que el personaje no lo tape.
const SIDE_M: float = 0.35
## Altura a la que se lleva sobre el suelo.
const LIFT_M: float = 0.12
const PULL: float = 8.0
const MAX_SPEED: float = 3.0
## Si se queda más atrás que esto, se suelta.
const LOST_M: float = 1.6
## Parte de la velocidad normal a la que se camina arrastrando.
const WALK_FACTOR: float = 0.55
## Rapidez al girar con él, en rad/s, y la de su centro, en m/s. Si la cámara gira más
## deprisa, el personaje y el tronco la siguen juntos.
const TURN_SPEED: float = 2.6
const SWING_SPEED: float = 2.2

## A qué distancia del personaje se asienta en un camino de troncos.
const BED_AHEAD_M: float = 1.1

@export var player: PlayerController
@export var terrain: TerrainWorld

## Null si no se arrastra nada.
var held: WoodLog

var _pulling: bool = false
## Hacia dónde está girado el personaje mientras arrastra.
var _yaw: float = 0.0


func _ready() -> void:
	process_physics_priority = 20


func toggle() -> void:
	if is_holding():
		release()
	else:
		grab()


func is_holding() -> bool:
	return is_instance_valid(held)


## Agarra el tronco más cercano. Devuelve false si no hay o pesa demasiado.
func grab() -> bool:
	var found: WoodLog = find_log()
	if found == null:
		message_changed.emit("No hay ningún tronco al alcance")
		return false
	if not can_grab(found):
		message_changed.emit("Pesa demasiado. Córtalo con la motosierra")
		return false
	if found.bedded:
		LogRoad.lift(found, terrain)
	held = found
	held.held = true
	held.gravity_scale = 0.0
	held.add_collision_exception_with(player)
	held.wake()
	player.speed_factor = WALK_FACTOR
	_yaw = player.get_view_yaw()
	player.held_yaw = _yaw
	_pulling = true
	return true


## Tronco al alcance de la mano, o null.
func find_log() -> WoodLog:
	var feet := Vector2(player.global_position.x, player.global_position.z)
	return null if terrain.timber == null else terrain.timber.find_nearest(feet, GRAB_REACH_M)


func can_grab(wood: WoodLog) -> bool:
	return wood != null and (wood.bedded or not wood.stuck) and wood.mass <= MAX_MASS_KG


## Dónde quedaría asentado el trozo que se lleva: un Transform3D, un texto con lo que lo impide,
## o null si ahí no hace falta.
func find_bed() -> Variant:
	if not is_holding():
		return null
	var forward: Vector3 = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var ahead: Vector3 = player.global_position + forward * BED_AHEAD_M
	var point := Vector2(ahead.x, ahead.z)
	if not LogRoad.is_useful(point, terrain):
		return null
	return LogRoad.find_place(held, point, Vector2(forward.x, forward.z), terrain)


## Lo asienta atravesado delante del personaje. Devuelve false si no puede.
func lay_down() -> bool:
	var place: Variant = find_bed()
	if not place is Transform3D:
		if place is String:
			message_changed.emit(place)
		return false
	var wood: WoodLog = held
	release()
	LogRoad.lay(wood, place, terrain)
	return true


func release() -> void:
	# El personaje también va más despacio con una piedra en las manos.
	if _pulling:
		player.speed_factor = 1.0
		player.held_yaw = NAN
	_pulling = false
	if is_holding():
		held.held = false
		held.gravity_scale = 1.0
		held.linear_velocity = held.linear_velocity.limit_length(0.5)
		held.remove_collision_exception_with(player)
		held.wake()
	held = null


func _physics_process(delta: float) -> void:
	if not is_holding():
		if _pulling:
			release()
		return
	var turn: float = minf(TURN_SPEED, SWING_SPEED / (GAP_M + held.length * 0.5))
	_yaw = rotate_toward(_yaw, player.get_view_yaw(), turn * delta)
	player.held_yaw = _yaw
	var forward: Vector3 = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var target: Vector3 = player.global_position + forward * (GAP_M + held.length * 0.5) \
			+ forward.cross(Vector3.UP) * SIDE_M
	var surface: SurfaceSample = terrain.service.get_surface_sample(target)
	if surface == null or held.global_position.distance_to(target) > LOST_M + held.length * 0.5:
		release()
		message_changed.emit("Se te ha escapado el tronco")
		return
	target.y = surface.height + held.radius + LIFT_M
	held.sleeping = false
	held.linear_velocity = ((target - held.global_position) * PULL).limit_length(MAX_SPEED)
	# El eje no tiene sentido: se gira hacia el extremo que menos cueste.
	var axis: Vector3 = held.global_basis.y
	if axis.dot(forward) < 0.0:
		axis = -axis
	held.angular_velocity = (axis.cross(forward) * PULL).limit_length(MAX_SPEED)
