class_name LogPusher
extends Node
## Hace rodar los troncos sueltos con los que el personaje choca de frente. Solo se mueve
## así lo que puede rodar, es decir, un tronco tumbado al que se empuja de costado. Lo que
## está de pie sobre el corte o se empuja por un extremo hay que cogerlo.

signal message_changed(text: String)

## Rodando se puede con un 10 % más que arrastrando.
const MAX_MASS_KG: float = LogCarrier.MAX_MASS_KG * 1.1
## Coseno del ángulo máximo entre hacia donde se anda y el tronco.
const MIN_FACING: float = 0.7
## Coseno del ángulo máximo entre el empujón y la dirección en la que rueda.
const MIN_ROLLING: float = 0.7
## Inclinación máxima del eje, como seno: con más, no está tumbado.
const MAX_TILT: float = 0.4
const MAX_FORCE_N: float = 420.0
## Parte de la velocidad al andar con la que se empuja uno muy ligero y el más pesado.
const LIGHT_FACTOR: float = 0.95
const HEAVY_FACTOR: float = 0.65
## Tiempo empujando sin que se mueva tras el que se dice por qué.
const HINT_SECONDS: float = 0.5
## Entre dos contactos seguidos puede haber algún paso sin tocarlo.
const CONTACT_SECONDS: float = 0.2

@export var player: PlayerController

## Lo que se está haciendo rodar, y hacia dónde.
var _rolling: WoodLog
var _side := Vector3.ZERO
var _blocked_by: WoodLog
var _blocked: float = 0.0
var _since_contact: float = 0.0


func _ready() -> void:
	process_physics_priority = 20


func _physics_process(delta: float) -> void:
	_since_contact += delta
	if _since_contact > CONTACT_SECONDS:
		_blocked_by = null
		_rolling = null
	var wanted: Vector3 = player.get_wanted_direction()
	if wanted.is_zero_approx() or player.speed_factor < 1.0:
		return
	for i: int in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		var wood: WoodLog = hit.get_collider() as WoodLog
		var way := Vector3(-hit.get_normal().x, 0.0, -hit.get_normal().z)
		# Pisarlo por encima no es chocar.
		if wood == null or way.length() < 0.5 or way.normalized().dot(wanted) < MIN_FACING:
			continue
		_touch(wood, way.normalized(), delta)
		break
	if is_instance_valid(_rolling) and wanted.dot(_side) > 0.5:
		_push(delta)


## Dirección en la que rodaría al empujarlo hacia way, o cero si no puede rodar.
static func get_rolling_direction(wood: WoodLog, way: Vector3) -> Vector3:
	var axis: Vector3 = wood.global_basis.y
	if wood.stuck or absf(axis.y) > MAX_TILT:
		return Vector3.ZERO
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	var facing: float = side.dot(way)
	return side * signf(facing) if absf(facing) >= MIN_ROLLING else Vector3.ZERO


func _touch(wood: WoodLog, way: Vector3, delta: float) -> void:
	_since_contact = 0.0
	_rolling = null
	var side: Vector3 = get_rolling_direction(wood, way)
	if side.is_zero_approx() or wood.mass > MAX_MASS_KG:
		_explain(wood, side, delta)
		return
	_blocked_by = null
	_rolling = wood
	_side = side


func _push(delta: float) -> void:
	var wood: WoodLog = _rolling
	var side: Vector3 = _side
	var speed: float = player.walk_speed * lerpf(LIGHT_FACTOR, HEAVY_FACTOR, wood.mass / MAX_MASS_KG)
	var current: float = wood.linear_velocity.dot(side)
	# Mientras se empuja no se va frenando solo.
	wood.wake()
	wood.apply_central_force(side * clampf(wood.mass * (speed - current) / delta, 0.0, MAX_FORCE_N))
	# El choque ha parado al personaje: sigue a la velocidad del tronco.
	var follow: float = clampf(current, 0.0, speed)
	if player.velocity.dot(side) < follow:
		player.velocity += side * (follow - player.velocity.dot(side))


func _explain(wood: WoodLog, side: Vector3, delta: float) -> void:
	if wood != _blocked_by:
		_blocked_by = wood
		_blocked = 0.0
	var before: float = _blocked
	_blocked += delta
	if before >= HINT_SECONDS or _blocked < HINT_SECONDS:
		return
	if wood.stuck or wood.mass > MAX_MASS_KG:
		message_changed.emit("Pesa demasiado para empujarlo. Córtalo con la motosierra")
	elif side.is_zero_approx():
		message_changed.emit("Así no rueda. Cógelo para moverlo" if wood.mass <= LogCarrier.MAX_MASS_KG
				else "Así no rueda. Empújalo de costado")
