class_name LogPusher
extends Node
## Mueve los troncos tumbados con los que choca el personaje. La fuerza va hacia donde anda
## y se aplica donde lo toca: por el centro lo desplaza y por un extremo lo hace girar. De
## costado rueda y cuesta menos que de punta. Al cambiar de rumbo sin pararse, el tronco gira
## con el personaje. Lo que está de pie sobre el corte se coge.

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
## Hasta esta distancia de los pies a su superficie se sigue teniendo entre las manos.
const REACH_M: float = 0.65
## Coseno del cambio de rumbo que ya es dar media vuelta, y velocidad hacia arriba de un salto.
const MIN_TURN_BACK: float = -0.5
const JUMP_SPEED: float = 2.0
## Giro máximo con uno muy ligero y con el más pesado, en rad/s.
const LIGHT_TURN: float = 3.0
const HEAVY_TURN: float = 1.8
## Lo más deprisa que se mueve su centro al girar, en m/s: uno largo de punta gira más despacio.
const SWING_SPEED: float = 1.8
## Parte de la velocidad que se pierde en una curva cerrada, rodando y de punta.
const ROLL_SLOWING: float = 0.2
const SLIDE_SLOWING: float = 0.6
## A menos de esto del centro no gira solo, y brazo con el que las manos lo hacen girar.
const HANDS_M: float = 0.2
const GRIP_M: float = 0.5
const CLOSING_FACTOR: float = 1.15
## Rapidez con la que recupera su postura, por segundo, y retraso máximo que se tiene en
## cuenta, en radianes o en metros.
const CATCH_UP: float = 7.0
const MAX_LATE: float = 0.5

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
## Hacia dónde van los dos. Sigue a la dirección pedida, pero no de golpe.
var _heading := Vector3.FORWARD
## Cómo se sujeta: ángulo del eje respecto a _heading, y cuánto queda el centro a la derecha.
var _angle: float = 0.0
var _side: float = 0.0
var _rolls: bool = false
var _blocked_by: WoodLog
var _blocked: float = 0.0
var _since_contact: float = 0.0


func _ready() -> void:
	process_physics_priority = 20


func _physics_process(delta: float) -> void:
	var wanted: Vector3 = player.get_wanted_direction()
	if wanted.is_zero_approx() or player.speed_factor < 1.0:
		_since_contact += delta
		if _since_contact > CONTACT_SECONDS:
			_blocked_by = null
			_let_go()
		return
	if is_pushing() and not _keeps_hold(wanted):
		_let_go()
	_look_for_contact(wanted, delta)
	if is_pushing():
		_push(_turn_toward(wanted, delta), delta)


## Mientras se empuja uno no cuentan los demás.
func _look_for_contact(wanted: Vector3, delta: float) -> void:
	_since_contact += delta
	for i: int in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		var wood: WoodLog = hit.get_collider() as WoodLog
		var way := Vector3(-hit.get_normal().x, 0.0, -hit.get_normal().z)
		# Pisarlo por encima no es chocar.
		if wood == null or way.length() < 0.5 or (is_pushing() and wood != _pushed):
			continue
		if is_pushing():
			_offset = hit.get_position() - wood.global_position
		elif way.normalized().dot(wanted) >= MIN_FACING:
			_touch(wood, wanted, hit.get_position(), delta)
			_heading = wanted
			if is_pushing():
				_angle = _get_angle()
				_side = _get_side()
		else:
			continue
		_since_contact = 0.0
		return
	if _since_contact > CONTACT_SECONDS:
		_blocked_by = null


## Sigue teniéndolo entre las manos aunque un paso no lo toque. Se suelta al parar, al saltar,
## al dar media vuelta o si el tronco se queda enganchado.
func _keeps_hold(wanted: Vector3) -> bool:
	if not can_push(_pushed) or wanted.dot(_heading) < MIN_TURN_BACK or player.velocity.y > JUMP_SPEED:
		return false
	var feet := Vector2(player.global_position.x, player.global_position.z)
	var gap: float = _pushed.get_flat_distance(feet)
	return gap > -0.1 and gap < REACH_M and _get_around().normalized().dot(_heading) > 0.2


func _let_go() -> void:
	_pushed = null
	player.guide = Vector3.ZERO


## Gira poco a poco hacia donde se quiere ir, más despacio cuanto más pesa. Devuelve el giro
## en rad/s.
func _turn_toward(wanted: Vector3, delta: float) -> float:
	var most: float = lerpf(LIGHT_TURN, HEAVY_TURN, _pushed.mass / MAX_MASS_KG)
	most = minf(most, SWING_SPEED / maxf(_get_around().length(), 0.1))
	var turn: float = clampf(_heading.signed_angle_to(wanted, Vector3.UP) / delta, -most, most)
	_heading = _heading.rotated(Vector3.UP, turn * delta).normalized()
	return turn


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
	_rolls = not get_rolling_direction(wood, way).is_zero_approx()
	if not can_push(wood) or wood.mass > (MAX_MASS_KG if _rolls else LogCarrier.MAX_MASS_KG):
		_let_go()
		_explain(wood, delta)
		return
	_blocked_by = null
	_pushed = wood
	_offset = point - wood.global_position


## El personaje y el tronco se mueven como una sola pieza: avanzan hacia _heading y giran
## alrededor del personaje a turn rad/s.
func _push(turn: float, delta: float) -> void:
	var wood: WoodLog = _pushed
	var speed: float = player.walk_speed * lerpf(LIGHT_FACTOR, HEAVY_FACTOR, wood.mass / MAX_MASS_KG)
	if not _rolls:
		speed *= SLIDE_FACTOR
	# En las curvas se afloja, para que el tronco dé la vuelta sin quedarse atrás.
	speed *= 1.0 - (ROLL_SLOWING if _rolls else SLIDE_SLOWING) * minf(absf(turn), 1.0)
	# Entre un contacto y el siguiente, el punto que se toca gira con el tronco.
	_offset = _offset.rotated(Vector3.UP, wood.angular_velocity.y * delta)
	# Reparto entre desplazar y girar de una barra a la que se empuja a esa distancia del
	# centro. El punto de contacto va siempre a la velocidad speed. Cerca del centro las dos
	# manos lo sujetan y no gira solo.
	var lever: float = -signf(_side) * maxf(absf(_side) - HANDS_M, 0.0)
	var spread: float = (wood.length * wood.length / 12.0) + wood.radius * wood.radius * 0.25
	var advance: float = speed / (1.0 + lever * lever / spread)
	var spin: float = advance * lever / spread
	# Lo que se haya quedado atrás en el giro se recupera, sin acumular más de la cuenta.
	var angle: float = _get_angle()
	var side: float = _get_side()
	var late: float = clampf(angle_difference(angle, _angle + spin * delta), -MAX_LATE, MAX_LATE)
	_angle = angle + late
	_side = side + clampf(_side - side, -MAX_LATE, MAX_LATE)
	spin += turn + late * CATCH_UP
	var around: Vector3 = _get_around()
	var right: Vector3 = _heading.cross(Vector3.UP)
	# Mientras se empuja no se va frenando solo.
	wood.wake()
	var missing: Vector3 = _heading * advance + Vector3.UP.cross(around) * turn \
			+ right * (_side - side) * CATCH_UP - wood.linear_velocity
	missing.y = 0.0
	wood.apply_central_force((missing * wood.mass / delta).limit_length(MAX_FORCE_N))
	var torque: float = wood.mass * spread * (spin - wood.angular_velocity.y) / delta
	var most: float = MAX_FORCE_N * (absf(lever) + GRIP_M)
	wood.apply_torque(Vector3.UP * clampf(torque, -most, most))
	# El choque ha parado al personaje: sigue a la velocidad de lo que toca.
	var touched: Vector3 = wood.linear_velocity + Vector3.UP.cross(_offset) * wood.angular_velocity.y
	var follow: float = clampf(touched.dot(_heading), 0.0, speed)
	if player.velocity.dot(_heading) < follow:
		player.velocity += _heading * (follow - player.velocity.dot(_heading))
	# Algo más deprisa que el tronco, para no separarse de él.
	player.guide = _heading * speed * CLOSING_FACTOR


func _get_around() -> Vector3:
	var around: Vector3 = _pushed.global_position - player.global_position
	return Vector3(around.x, 0.0, around.z)


func _get_side() -> float:
	return _get_around().dot(_heading.cross(Vector3.UP))


func _get_angle() -> float:
	var axis: Vector3 = _pushed.global_basis.y
	return _heading.signed_angle_to(Vector3(axis.x, 0.0, axis.z), Vector3.UP)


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
