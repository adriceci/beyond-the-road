class_name SupplyVan
extends TestVehicleController
## La furgoneta de suministros: el mismo vehículo que el del jugador, pero conducido por el juego.
## Sigue un recorrido y pisa el suelo de verdad, así que en una mala reparación se atasca.

signal arrived
signal got_stuck
## Lleva un rato parada porque algo le corta el paso.
signal got_blocked

enum State { DRIVING, STUCK, PARKED }

const MODEL: String = "utility"
const COLOR: String = "white"
const CARGO_KG: float = 250.0
const CARGO_ID: int = 100
## Ruedas anchas: apretando lo mismo que el vehículo que mide las reparaciones, pasa por donde
## una reparación es buena.
const PRESSURE_KPA: float = RoadCheck.VEHICLE_KPA
const SPEED: float = 3.6
const THROTTLE: float = 0.9
const STEER_GAIN: float = 1.8
## A qué distancia mira para girar y para parar.
const LOOK_M: float = 4.5
const SEE_M: float = 3.2
const SEE_TICKS: int = 6
const SEE_MASK: int = 2 | 4 | Forest.OBSTACLE_LAYER | WOOD_LAYER
## Un tronco más fino que esto lo pasa por encima.
const LOW_LOG_M: float = 0.13
## Sin avanzar por el recorrido en este tiempo, da marcha atrás y lo vuelve a intentar.
const STILL_SECONDS: float = 5.0
const BACK_SECONDS: float = 1.6
const TRIES: int = 3
## Puntos del recorrido que tiene que avanzar para dar por superado un mal sitio.
const OUT_POINTS: int = 8
const BLOCKED_SECONDS: float = 12.0
## Atascada, lo intenta otra vez si el suelo ha cambiado o la han movido, pero no más a menudo.
const RETRY_SECONDS: float = 8.0
const MOVED_M: float = 0.8
const TOWED_SECONDS: float = 0.3
## Hasta el parachoques, para enganchar el cable.
const HOOK := Vector3(0.0, 0.1, 1.6)

var state: State = State.DRIVING
## Recorrido por el que va, en planta (X, Z).
var path := PackedVector2Array()
var at: int = 0
## Se ha atascado alguna vez en este viaje.
var was_stuck: bool = false

var _world: TerrainWorld
## Dónde se quedó atascada.
var _anchor := Vector2.INF
## Lo más lejos que ha llegado, y dónde falló la última vez.
var _best: int = 0
var _failed_at: int = 0
var _still: float = 0.0
var _back: float = 0.0
var _tries: int = 0
var _is_blocked: bool = false
var _blocked: float = 0.0
var _retry: float = 0.0
var _seen_changes: int = 0
var _towed_left: float = 0.0


func start(world: TerrainWorld, road: PackedVector2Array) -> void:
	_world = world
	terrain = world.service
	path = road
	use(Fleet.find(MODEL))
	setup.paint(COLOR)
	# Solo empujan las de atrás: con las cuatro pasaría también por el barro sin arreglar.
	drivetrain.drive = Drivetrain.Drive.REAR
	set_cargo_mass(CARGO_KG, adapt(CARGO_CENTER))
	# La presión que marca el suelo depende de la huella: se ajusta su largo.
	contact_length = mass * GRAVITY / wheels.size() / tire_width / (PRESSURE_KPA * 1000.0)
	var load_view := MaterialInventory.new("van", CARGO_KG)
	load_view.add(CARGO_ID, CARGO_KG, 0.0)
	($Cargo as Node3D).position = adapt(($Cargo as Node3D).position)
	($Cargo as CargoView).show_cargo(load_view, world.palette)
	animator.set_occupied(true)
	var ahead: Vector2 = path[0].direction_to(path[2])
	var ground: SurfaceSample = terrain.get_surface_sample(Vector3(path[0].x, 0.0, path[0].y))
	reset_to(Vector3(path[0].x, ground.height, path[0].y), atan2(-ahead.x, -ahead.y))


func get_flat_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## Lo llama el cabrestante mientras tira.
func wake() -> void:
	_towed_left = TOWED_SECONDS


func get_hook(point: Vector3) -> Vector3:
	var front: Vector3 = to_global(HOOK * Vector3(1.0, 1.0, -1.0))
	var back: Vector3 = to_global(HOOK)
	return front if front.distance_to(point) < back.distance_to(point) else back


func _physics_process(delta: float) -> void:
	_towed_left = maxf(_towed_left - delta, 0.0)
	towed = _towed_left > 0.0
	drivetrain.fuel = maxf(drivetrain.fuel, 10.0)
	match state:
		State.DRIVING:
			_drive(delta)
		State.STUCK:
			_wait_for_help(delta)
		State.PARKED:
			_stop()
	super(delta)


func _stop() -> void:
	throttle = 0.0
	brake = 0.0 if towed else 1.0


func _drive(delta: float) -> void:
	var here: Vector2 = get_flat_position()
	# También salta adelante si la han sacado más allá con el cable.
	while at < path.size() - 1 and (path[at].distance_to(here) < LOOK_M
			or path[at + 1].distance_to(here) < path[at].distance_to(here)):
		at += 1
	if at == path.size() - 1 and path[at].distance_to(here) < LOOK_M * 0.5:
		state = State.PARKED
		_stop()
		arrived.emit()
		return
	if Engine.get_physics_frames() % SEE_TICKS == 0:
		_is_blocked = _back <= 0.0 and _sees_something()
	if _is_blocked:
		_stop()
		if _blocked < BLOCKED_SECONDS and _blocked + delta >= BLOCKED_SECONDS:
			got_blocked.emit()
		_blocked += delta
		return
	_blocked = 0.0
	brake = 0.0
	var local: Vector3 = to_local(Vector3(path[at].x, global_position.y, path[at].y))
	steering = clampf(atan2(local.x, -local.z) * STEER_GAIN, -1.0, 1.0)
	throttle = THROTTLE if get_forward_speed() < SPEED else 0.0
	if _back > 0.0:
		_back -= delta
		throttle = -THROTTLE
		steering = 0.0
		return
	_still += delta
	if at > _best:
		_best = at
		_still = 0.0
		# Si ha salido de donde se paró, vuelve a tener todos los intentos.
		if at >= _failed_at + OUT_POINTS:
			_tries = 0
	if _still >= STILL_SECONDS or global_basis.y.y < 0.4:
		_still = 0.0
		_failed_at = at
		_tries += 1
		_back = BACK_SECONDS
		if _tries > TRIES or global_basis.y.y < 0.4:
			_get_stuck()


func _get_stuck() -> void:
	state = State.STUCK
	was_stuck = true
	_back = 0.0
	_retry = RETRY_SECONDS
	_seen_changes = _world.refresh_count
	_anchor = get_flat_position()
	_stop()
	got_stuck.emit()


func _wait_for_help(delta: float) -> void:
	_stop()
	_retry -= delta
	if _retry > 0.0 or towed or global_basis.y.y < 0.4:
		return
	if _world.refresh_count != _seen_changes or get_flat_position().distance_to(_anchor) > MOVED_M:
		state = State.DRIVING
		_tries = TRIES - 1
		_still = 0.0


## Algo en el camino, a la altura del parachoques. Los troncos asentados y los finos no cuentan.
func _sees_something() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 0.5, SEE_M)
	query.shape = box
	query.transform = global_transform * Transform3D(Basis(), Vector3(0.0, 0.25, -1.7 - SEE_M * 0.5))
	query.collision_mask = SEE_MASK
	query.exclude = [get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var wood := hit["collider"] as WoodLog
		if wood == null or not wood.bedded and wood.radius > LOW_LOG_M:
			return true
	return false


func to_dictionary() -> Dictionary:
	return {"transform": global_transform, "at": at, "state": int(state), "was_stuck": was_stuck}


static func is_valid(data: Variant) -> bool:
	return data is Dictionary and data.get("transform") is Transform3D and data["transform"].is_finite() \
			and absf(data["transform"].basis.determinant() - 1.0) < 0.01 and data.get("at") is int and data["at"] >= 0 \
			and data.get("state") is int and State.values().has(data["state"]) and data.get("was_stuck") is bool


## data tiene que haber pasado por is_valid.
func restore(data: Dictionary) -> void:
	move_to(data["transform"], Vector3.ZERO, Vector3.ZERO)
	at = mini(data["at"], path.size() - 1)
	state = data["state"] as State
	was_stuck = data["was_stuck"]
	_best = at
	_anchor = get_flat_position()
	_seen_changes = _world.refresh_count
