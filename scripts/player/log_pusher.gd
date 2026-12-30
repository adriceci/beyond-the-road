class_name LogPusher
extends Node
## Mueve los troncos tumbados con los que choca el personaje. La fuerza va hacia donde anda
## y se aplica donde lo toca: por el centro lo desplaza y por un extremo lo hace girar. De
## costado rueda y cuesta menos que de punta. Lo que está de pie sobre el corte se coge.

signal message_changed(text: String)

## Rodando se puede con un 10 % más que arrastrando.
const MAX_MASS_KG: float = LogCarrier.MAX_MASS_KG * 1.1
## Coseno del ángulo máximo entre hacia donde se anda y el tronco.
const MIN_FACING: float = 0.5
## Coseno del ángulo máximo entre el empujón y la dirección en la que rueda.
const MIN_ROLLING: float = 0.7
## Inclinación máxima del eje, como seno: con más, no está tumbado.
const MAX_TILT: float = 0.4
const MAX_FORCE_N: float = 420.0
## Parte de la velocidad al andar con la que se empuja uno muy ligero y el más pesado.
const LIGHT_FACTOR: float = 0.95
const HEAVY_FACTOR: float = 0.65
## Lo mismo, además, si se empuja de punta y no puede rodar.
const SLIDE_FACTOR: float = 0.6
## Rozamiento con el suelo mientras se empuja y cuando se deja.
const PUSHED_FRICTION: float = 0.25
## Tiempo empujando sin que se mueva tras el que se dice por qué.
const HINT_SECONDS: float = 0.5
## Entre dos contactos seguidos puede haber algún paso sin tocarlo.
const CONTACT_SECONDS: float = 0.2

@export var player: PlayerController

## Lo que se está empujando, y dónde se toca respecto a su centro.
var _pushed: WoodLog:
	set(value):
		if value == _pushed:
			return
		if is_instance_valid(_pushed):
			_pushed.physics_material_override.friction = WoodLog.FRICTION
		_pushed = value
		if value != null:
			value.physics_material_override.friction = PUSHED_FRICTION
var _offset := Vector3.ZERO
var _rolls: bool = false
var _blocked_by: WoodLog
var _blocked: float = 0.0
var _since_contact: float = 0.0


func _ready() -> void:
	process_physics_priority = 20


func _physics_process(delta: float) -> void:
	_since_contact += delta
	if _since_contact > CONTACT_SECONDS:
		_blocked_by = null
		_pushed = null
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
		_touch(wood, way.normalized(), hit.get_position(), delta)
		break
	if is_instance_valid(_pushed):
		_push(wanted, delta)


func is_pushing() -> bool:
	return is_instance_valid(_pushed)


## Solo se empuja lo que está suelto y tumbado.
static func can_push(wood: WoodLog) -> bool:
	return not wood.stuck and absf(wood.global_basis.y.y) <= MAX_TILT


## Dirección en la que rodaría al empujarlo hacia way, o cero si no puede rodar.
static func get_rolling_direction(wood: WoodLog, way: Vector3) -> Vector3:
	var axis: Vector3 = wood.global_basis.y
	if not can_push(wood):
		return Vector3.ZERO
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	var facing: float = side.dot(way)
	return side * signf(facing) if absf(facing) >= MIN_ROLLING else Vector3.ZERO


func _touch(wood: WoodLog, way: Vector3, point: Vector3, delta: float) -> void:
	_since_contact = 0.0
	_rolls = not get_rolling_direction(wood, way).is_zero_approx()
	if not can_push(wood) or wood.mass > (MAX_MASS_KG if _rolls else LogCarrier.MAX_MASS_KG):
		_pushed = null
		_explain(wood, delta)
		return
	_blocked_by = null
	_pushed = wood
	_offset = point - wood.global_position


## way es hacia donde anda el personaje.
func _push(way: Vector3, delta: float) -> void:
	var wood: WoodLog = _pushed
	var speed: float = player.walk_speed * lerpf(LIGHT_FACTOR, HEAVY_FACTOR, wood.mass / MAX_MASS_KG)
	if not _rolls:
		speed *= SLIDE_FACTOR
	# Reparto entre desplazar y girar de una barra a la que se empuja a esa distancia del
	# centro. El punto de contacto va siempre a la velocidad speed.
	var lever: float = _offset.cross(way).y
	var spread: float = (wood.length * wood.length / 12.0) + wood.radius * wood.radius * 0.25
	var advance: float = speed / (1.0 + lever * lever / spread)
	var spin: float = advance * lever / spread
	# Mientras se empuja no se va frenando solo.
	wood.wake()
	var missing: Vector3 = way * advance - wood.linear_velocity
	missing.y = 0.0
	wood.apply_central_force((missing * wood.mass / delta).limit_length(MAX_FORCE_N))
	var torque: float = wood.mass * spread * (spin - wood.angular_velocity.y) / delta
	var most: float = MAX_FORCE_N * absf(lever)
	wood.apply_torque(Vector3.UP * clampf(torque, -most, most))
	# El choque ha parado al personaje: sigue a la velocidad de lo que toca.
	var touched: Vector3 = wood.linear_velocity + Vector3.UP.cross(_offset) * wood.angular_velocity.y
	var follow: float = clampf(touched.dot(way), 0.0, speed)
	if player.velocity.dot(way) < follow:
		player.velocity += way * (follow - player.velocity.dot(way))


func _explain(wood: WoodLog, delta: float) -> void:
	if wood != _blocked_by:
		_blocked_by = wood
		_blocked = 0.0
	var before: float = _blocked
	_blocked += delta
	if before >= HINT_SECONDS or _blocked < HINT_SECONDS:
		return
	if wood.stuck or wood.mass > MAX_MASS_KG:
		message_changed.emit("Pesa demasiado para empujarlo. Córtalo con la motosierra")
	elif not can_push(wood):
		message_changed.emit("Así no rueda. Cógelo para moverlo" if wood.mass <= LogCarrier.MAX_MASS_KG
				else "Así no rueda. Córtalo con la motosierra")
	else:
		message_changed.emit("De punta pesa demasiado. Empújalo de costado")
