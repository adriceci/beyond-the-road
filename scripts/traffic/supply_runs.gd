class_name SupplyRuns
extends Node3D
## Los viajes de la furgoneta. Después de cobrar un arreglo de camino sale una a recorrerlo: si
## llega, se cobra un extra; si se atasca, la reparación no valía. Luego pasa una cada mañana.

## Sale, llega, se atasca o se va.
signal changed

const SCENE: PackedScene = preload("res://scenes/vehicle/supply_van.tscn")
const BONUS: int = 120
const LATE_BONUS: int = 50
const DAILY_BONUS: int = 40
const DAILY_HOUR: float = 9.0
## No aparece a la vista del jugador, y no se va hasta que se aleja.
const HIDDEN_M: float = 34.0
const GONE_M: float = 55.0
## Espera a que el jugador ande cerca para que pueda verla, pero no para siempre.
const NEAR_M: float = 75.0
const MAX_WAIT: float = 150.0
## Atascada y sin nadie cerca, vienen a por ella.
const TOW_SECONDS: float = 300.0
const STEP_M: float = 0.5
const START_M: float = 9.0
const END_M: float = 9.0
const SIDE_M: float = 2.0
## Metros de recorrido en los que se aparta al llegar.
const ASIDE_M: float = 8.0
const MARGIN_M: float = 5.0

var session: SpikeSession
## Null si no hay ninguna de camino.
var van: SupplyVan
var contract: ContractDefinition
var is_daily: bool = false

## Arreglos cuyo primer viaje no ha salido todavía.
var _queue: Array[ContractDefinition] = []
var _waited: float = 0.0
var _alone: float = 0.0
var _last_day: int = -1
var _wheels: WheelDeformationSystem
var _engine: SoundLoop


func setup(owner_session: SpikeSession) -> void:
	session = owner_session
	name = "SupplyRuns"
	_engine = SoundLoop.create(&"vehicle_engine_low", &"Vehiculo", -14.0)
	add_child(_engine)


## Se acaba de cobrar un arreglo.
func order(road: ContractDefinition) -> void:
	if road.is_road_work() and not road.temporary and not _queue.has(road) and not get_road(road).is_empty():
		_queue.append(road)
		_waited = 0.0
		changed.emit()


## Del sitio de antes del tramo al de después, por el camino, y al final se aparta. Vacío si el
## tramo no tiene un sitio a cada lado.
func get_road(road: ContractDefinition) -> PackedVector2Array:
	var from: float = INF
	var to: float = -INF
	for place: Place in session.places:
		var z: float = place.zone.global_position.z
		if z > road.road_stretch.x + MARGIN_M:
			from = minf(from, z)
		elif z < road.road_stretch.y - MARGIN_M:
			to = maxf(to, z)
	var result := PackedVector2Array()
	if not is_finite(from) or not is_finite(to):
		return result
	from = minf(from - START_M, -1.0)
	to -= END_M
	var generator: RegionGenerator = session.terrain.generator
	var z: float = from
	while z >= to:
		var aside: float = smoothstep(ASIDE_M, 0.0, z - to) * SIDE_M
		result.append(generator.get_road_point(z) + Vector2(aside, 0.0))
		z -= STEP_M
	return result


func _physics_process(delta: float) -> void:
	if session == null or session.is_opening():
		return
	_update_sound(delta)
	if van != null:
		_watch(delta)
		return
	_plan_daily()
	if _queue.is_empty():
		return
	_waited += delta
	var road: PackedVector2Array = get_road(_queue[0])
	var away: float = _get_distance(road[0])
	var middle: float = _get_distance(session.get_road_check(_queue[0]).center)
	if away > HIDDEN_M and (middle < NEAR_M or _waited > MAX_WAIT):
		contract = _queue.pop_front()
		_send(road)
		session.hud.show_message("Sale una furgoneta: va a probar el camino que has arreglado"
				if not is_daily else "Pasa la furgoneta de los suministros")


## Cada mañana, por uno de los caminos ya arreglados.
func _plan_daily() -> void:
	var day: int = session.weather.day
	if _last_day < 0:
		_last_day = day if session.weather.hour >= DAILY_HOUR else day - 1
	if day <= _last_day or session.weather.hour < DAILY_HOUR or not _queue.is_empty():
		return
	_last_day = day
	var roads: Array[ContractDefinition] = session.contract_list.filter(func(road: ContractDefinition) -> bool:
		return road.is_road_work() and not road.temporary and session.contracts.is_done(road) and not get_road(road).is_empty())
	if not roads.is_empty():
		_queue.append(roads[day % roads.size()])
		is_daily = true
		_waited = 0.0


func _send(road: PackedVector2Array) -> void:
	van = SCENE.instantiate()
	add_child(van)
	van.start(session.terrain, road)
	van.arrived.connect(_on_arrived)
	van.got_stuck.connect(_on_stuck)
	van.got_blocked.connect(func() -> void: session.hud.show_message("La furgoneta está parada: algo le corta el paso"))
	_wheels = WheelDeformationSystem.new()
	_wheels.vehicle = van
	_wheels.terrain = session.terrain
	add_child(_wheels)
	session.terrain.van = van
	session.terrain.zones.followed.append(van)
	# Sin suelo debajo se caería.
	session.terrain.zones.update()
	_alone = 0.0
	changed.emit()


func _on_arrived() -> void:
	var prize: int = LATE_BONUS if van.was_stuck and not is_daily else DAILY_BONUS if is_daily else BONUS
	if van.was_stuck and is_daily:
		prize = 0
	session.hud.show_message("La furgoneta ha pasado%s" % (": +%d €" % prize if prize > 0 else ", y eso que se atascó"))
	session.contracts.earn(prize)
	changed.emit()


func _on_stuck() -> void:
	session.hud.show_message("La furgoneta se ha atascado: el arreglo no aguanta. Repásalo y dale un tirón con el cabrestante")
	changed.emit()


## Parada, se va cuando no la ve nadie.
func _watch(delta: float) -> void:
	(van.get_node("Lights") as VehicleLights).is_on = session.weather.is_night() and van.state != SupplyVan.State.PARKED
	if _get_distance(van.get_flat_position()) < GONE_M:
		_alone = 0.0
		return
	_alone += delta
	if van.state == SupplyVan.State.PARKED:
		remove()
	elif _alone > TOW_SECONDS and (van.state == SupplyVan.State.STUCK or van.linear_velocity.length() < 0.2):
		session.hud.show_message("Han venido a por la furgoneta: no ha podido pasar")
		remove()


func remove() -> void:
	if van == null:
		return
	if session.winch.is_attached():
		session.winch.release()
	session.terrain.van = null
	session.terrain.zones.followed.erase(van)
	for node: Node in [van, _wheels]:
		remove_child(node)
		node.queue_free()
	van = null
	contract = null
	is_daily = false
	changed.emit()


## El jugador, vaya a pie o conduciendo.
func _get_distance(point: Vector2) -> float:
	var body: Node3D = session.player if session.is_on_foot() else session.vehicle
	return minf(Vector2(body.global_position.x, body.global_position.z).distance_to(point),
			Vector2(session.vehicle.global_position.x, session.vehicle.global_position.z).distance_to(point))


func _update_sound(delta: float) -> void:
	var runs: bool = van != null and van.state == SupplyVan.State.DRIVING
	if van != null:
		_engine.global_position = van.global_position
	_engine.follow(0.45 + 0.55 * absf(van.throttle) if runs else 0.0, delta, 0.6 + 0.6 * van.gearbox.rpm if runs else 1.0)


func to_dictionary() -> Dictionary:
	var ids := PackedStringArray()
	for road: ContractDefinition in _queue:
		ids.append(road.contract_id)
	return {"queue": ids, "day": _last_day, "daily": is_daily, "contract": contract.contract_id if van != null else "",
		"van": van.to_dictionary() if van != null else {}}


## Vacío vale: no hay ningún viaje.
static func is_valid(state: Variant) -> bool:
	return state is Dictionary and (state.is_empty() or state.get("queue") is PackedStringArray and state.get("day") is int
			and state.get("daily") is bool and state.get("contract") is String and state.get("van") is Dictionary
			and (state["van"].is_empty() or SupplyVan.is_valid(state["van"])))


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	remove()
	_queue.clear()
	_waited = 0.0
	is_daily = state.get("daily", false)
	_last_day = state.get("day", -1)
	for road: ContractDefinition in session.contract_list:
		if (state.get("queue", PackedStringArray()) as PackedStringArray).has(road.contract_id) and road.is_road_work():
			_queue.append(road)
		if road.contract_id == state.get("contract", "") and not state["van"].is_empty() and not get_road(road).is_empty():
			contract = road
			_send(get_road(road))
			van.restore(state["van"])
