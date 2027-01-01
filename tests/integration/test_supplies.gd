extends TestCase
## La furgoneta que recorre los caminos arreglados.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession


## Con el barro reparado llega y paga; por el camino se guarda y se recupera.
func test_van_crosses_a_good_repair() -> void:
	await _open()
	var road: ContractDefinition = _find("road")
	await _repair(road)
	check(_session.get_road_check(road).get_share() >= road.required_share, "reparado")
	var path: PackedVector2Array = _session.supplies.get_road(road)
	check(path[0].y > road.road_stretch.x + 20.0 and path[-1].y < road.road_stretch.y - 40.0, "de un sitio a otro")
	await _send(road)
	var van: SupplyVan = _session.supplies.van
	check(van != null and van.state == SupplyVan.State.DRIVING, "sale")
	if van == null:
		await _close()
		return
	await _until(func() -> bool: return van.get_flat_position().y < road.road_stretch.x, 1800)
	check_near(_get_pressure(van), SupplyVan.PRESSURE_KPA, 1.5, "aprieta lo que mide la reparación")
	var state: Dictionary = WorldSnapshot.capture(_session)
	var place: Vector2 = van.get_flat_position()
	check(WorldSnapshot.restore(_session, state).is_empty(), "se recupera")
	van = _session.supplies.van
	check(van != null and van.get_flat_position().distance_to(place) < 0.5, "sigue por donde iba")
	var money: int = _session.contracts.money
	await _until(func() -> bool: return van.state != SupplyVan.State.DRIVING, 3600)
	check(van.state == SupplyVan.State.PARKED and not van.was_stuck, "llega: %s en %s" % [van.state, van.get_flat_position()])
	check(_session.contracts.money == money + SupplyRuns.BONUS, "y paga")
	await _wait(5)
	check(_session.supplies.van == null, "sin nadie delante, se va")
	check(_session.terrain.zones.followed.size() == 2, "sin dejar rastro")
	_session.weather.day += 1
	_session.weather.hour = 10.0
	await _wait(5)
	check(_session.supplies._queue.is_empty(), "sin caminos cobrados no hay viaje diario")
	_session.contracts._done["road"] = true
	_session.weather.day += 1
	await _wait(5)
	check(_session.supplies._queue.size() == 1 and _session.supplies.is_daily, "con ellos, cada mañana")
	await _close()


## Sin reparar se atasca, y sale cuando se arregla.
func test_van_gets_stuck_in_bad_mud() -> void:
	await _open()
	var road: ContractDefinition = _find("road")
	await _send(road)
	var van: SupplyVan = _session.supplies.van
	if van == null:
		check(false, "sale")
		await _close()
		return
	# Directa al barro, para no esperar.
	var from: Vector2 = _session.terrain.generator.get_road_point(road.road_stretch.x + 5.0)
	van.reset_to(Vector3(from.x, _session.terrain.service.get_surface_sample(Vector3(from.x, 0.0, from.y)).height, from.y), 0.0)
	await _until(func() -> bool: return van.state == SupplyVan.State.STUCK, 3000)
	var place: Vector2 = van.get_flat_position()
	check(van.state == SupplyVan.State.STUCK and place.y < road.road_stretch.x + 2.0 and place.y > road.road_stretch.y - 2.0,
			"se atasca en el barro: %s, %d, parada %s, punto %d" % [place, van.state, van._is_blocked, van.at])
	check(_session.hud.get_message().contains("atascado"), "avisa")
	var hook: Vector3 = van.get_hook(van.global_position + Vector3(0.0, 0.0, 5.0))
	check(hook.z > van.global_position.z + 1.0, "se engancha por detrás")
	await _repair(road)
	# Un tirón como el del cabrestante, para sacarla del hoyo que ha hecho.
	await _until(func() -> bool:
		van.wake()
		van.apply_central_force(Vector3(0.0, 1500.0, -9000.0))
		return van.get_flat_position().distance_to(place) > 2.0, 600)
	check(van.get_flat_position().distance_to(place) > 2.0, "sale con un tirón")
	await _until(func() -> bool: return van.get_flat_position().y < road.road_stretch.y - 4.0, 2400)
	check(van.get_flat_position().y < road.road_stretch.y - 4.0, "y sigue sola: %s" % van.get_flat_position())
	await _close()


## Grava compactada por todo el ancho de las rodadas.
func _repair(road: ContractDefinition) -> void:
	var service: TerrainService = _session.terrain.service
	var supply: MaterialInventory = MaterialInventory.new("prueba", 1.0e6)
	supply.add(2, 1.0e6, 0.0)
	for turn: int in 3:
		var z: float = road.road_stretch.x + 1.5
		while z > road.road_stretch.y - 1.5:
			for side: float in [-1.0, -0.6, 0.6, 1.0]:
				var point: Vector2 = _session.terrain.generator.get_road_point(z) + Vector2(side, 0.0)
				_session.terrain.materials.deposit(point, 0.4, 12.0, 2, supply)
				for i: int in 2:
					_session.terrain.deformation.compact(point, 0.55, 0.7)
			z -= 0.45
	await _wait(35)


func _get_pressure(van: SupplyVan) -> float:
	return van.mass * TestVehicleController.GRAVITY / 4.0 / (van.tire_width * van.contact_length) / 1000.0


## El jugador mira desde el bosque, lejos de la salida.
func _send(road: ContractDefinition) -> void:
	_session.set_mode(SpikeSession.Mode.WALKING)
	var far: Vector2 = _session.terrain.generator.get_road_point(-200.0)
	_session.vehicle.reset_to(Vector3(far.x, _session.terrain.generator.get_height(far), far.y), 0.0)
	_session.player.place(Vector3(far.x + 2.5, _session.terrain.generator.get_height(far), far.y), 0.0)
	_session.supplies.order(road)
	_session.supplies._waited = SupplyRuns.MAX_WAIT
	await _wait(5)


func _find(id: String) -> ContractDefinition:
	for contract: ContractDefinition in _session.contract_list:
		if contract.contract_id == id:
			return contract
	return null


func _until(done: Callable, ticks: int) -> void:
	for i: int in ticks:
		if done.call():
			return
		await tree.physics_frame


func _open() -> void:
	_session = VALLEY.instantiate()
	_session.saves = SaveGameService.new("user://test_supplies_%d" % OS.get_process_id())
	tree.root.add_child(_session)
	await _wait(5)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _close() -> void:
	await TerrainFixture.free_nodes(tree, [_session])
