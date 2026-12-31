extends TestCase
## Reputación, rescates, pasos provisionales, leña y material con procedencia.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const FOLDER: String = "user://test_missions"

var _session: SpikeSession


func test_reputation_opens_contracts_and_upgrades() -> void:
	await _open()
	var book: ContractBook = _session.contracts
	check(book.get_offered().size() == 4 and book.get_level() == 0, "al principio, cuatro")
	check(not book.accept(_find("rescue")), "el rescate aún no se ofrece")
	for id: String in ["scout", "road"]:
		book.accept(_find(id))
		check(book.collect(_find(id)) > 0, "cobra %s" % id)
	check(book.reputation == 3 and book.get_level() == 1, "sube: %d" % book.reputation)
	check(book.get_offered().size() == 11 and book.has_new("cabin"), "llegan más: %d" % book.get_offered().size())
	check(ContractBook.get_level_for(100) == 4, "hay un tope")
	book.money = 2000
	_session.vehicle.reset_to(_session.vehicle_spawn.global_position, 0.0)
	await _stand_at(_session.places[0].bench.global_position)
	check(_session.buy_upgrade("tires_mud"), "ya le venden los de barro")
	check(not _session.buy_upgrade("tires_rock"), "los de roca todavía no")
	await _close()


func test_rescue_with_the_winch() -> void:
	await _open(5)
	var contract: ContractDefinition = _find("rescue")
	check(_session.contracts.accept(contract), "se acepta")
	var car: StrandedCar = _session.terrain.cars["rescue"]
	check(not _session.is_car_out(contract) and _session.get_road_work() == contract, "está atascado")
	await _wait(60)
	check(car.get_moved() < 0.1, "y no se mueve solo")
	var road: RegionGenerator = _session.terrain.generator
	var at: Vector2 = road.get_road_point(-164.0)
	var spot := Vector3(at.x, 0.0, at.y)
	spot.y = _session.terrain.service.get_surface_sample(spot).height
	_session.vehicle.reset_to(spot + Vector3.UP * 0.4, PI)
	_session.vehicle.brake = 1.0
	_session.set_mode(SpikeSession.Mode.WALKING)
	await _wait(60)
	var winch: Winch = _session.winch
	var problem: String = winch.attach(null, car, car.get_hook(_session.vehicle.global_position))
	check(problem.is_empty(), "se engancha: %s" % problem)
	check(winch.is_pulling_log(), "tira del coche")
	Input.action_press("winch")
	for i: int in 30:
		await _wait(60)
		if car.is_out():
			break
	Input.action_release("winch")
	check(_session.is_car_out(contract), "sale: %.1f m" % car.get_moved())
	winch.release()
	await _wait(120)
	check(car.freeze and car.global_basis.y.y > 0.8, "se queda parado y derecho: %s %s %.2f" % [car.freeze, car.linear_velocity, car.global_basis.y.y])
	check(_session.save_game("prueba").ok, "guarda")
	var place: Vector3 = car.global_position
	_session.terrain.remove_car("rescue")
	check(_session.load_game("prueba").ok, "carga")
	check(_session.terrain.cars.has("rescue") and _session.terrain.cars["rescue"].global_position.distance_to(place) < 0.1, "sigue donde estaba")
	await _park(_session.find_place("refuge"))
	check(_session.collect_payment(contract), "se cobra")
	check(_session.terrain.cars.is_empty() and _session.vehicle.setup.owned.has("skid_plates"), "se lo llevan y regalan una mejora")
	await _close()


func test_temporary_crossing_accepts_planks_and_logs() -> void:
	await _open(10)
	var contract: ContractDefinition = _find("crossing")
	_session.contracts.accept(contract)
	var start: float = _session.get_road_share(contract)
	check(start < contract.required_share, "el barro no aguanta: %.2f" % start)
	var road: RegionGenerator = _session.terrain.generator
	for side: float in [-0.7, 0.7]:
		var at: Vector2 = road.get_road_point(-177.0) + Vector2(side, 0.0)
		_session.terrain.planks.put_down(at, 0.0)
	await _wait(40)
	check(_session.get_road_share(contract) > start + 0.2, "con planchas mejora: %.2f" % _session.get_road_share(contract))
	var permanent := RoadCheck.new(_session.terrain, contract.road_stretch)
	check(permanent.get_share() < _session.get_road_share(contract), "para un arreglo de verdad no cuentan")
	await _close()


## Trozos puestos en fila sobre el barro: valen para los encargos y aguantan el vehículo.
func test_log_road_makes_mud_firm() -> void:
	await _open(3)
	var contract: ContractDefinition = _find("road")
	var road: RegionGenerator = _session.terrain.generator
	var check_road := RoadCheck.new(_session.terrain, contract.road_stretch)
	var before: float = check_road.get_share()
	var forest: Timber = _session.terrain.timber
	var laid: Array[WoodLog] = []
	var z: float = contract.road_stretch.x + 0.2
	while z > contract.road_stretch.y - 0.4:
		var at: Vector2 = road.get_road_point(z)
		var wood: WoodLog = forest.add_log(Obstacle.Kind.WIDE_FIR, 1.0, 2.2, false, Transform3D(Basis(), Vector3(60.0, 20.0, 0.0)))
		wood.stuck = true
		var place: Variant = LogRoad.find_place(wood, at, Vector2.UP, _session.terrain)
		if not place is Transform3D:
			check(false, "en %.1f: %s" % [z, place])
			break
		LogRoad.lay(wood, place, _session.terrain)
		laid.append(wood)
		await _wait(1)
		z = wood.global_position.z - wood.radius * 2.0
	await _wait(RoadCheck.WAIT_TICKS)
	check(before < contract.required_share and check_road.get_share() >= contract.required_share,
			"firme con %d troncos: de %.2f a %.2f" % [laid.size(), before, check_road.get_share()])
	var gap: float = 0.0
	for i: int in range(1, laid.size()):
		gap = maxf(gap, laid[i].get_flat_distance(Vector2(laid[i - 1].global_position.x, laid[i - 1].global_position.z)) - laid[i].radius)
	check(gap < 0.05, "pegados: %.2f" % gap)
	var heights := PackedFloat32Array()
	for wood: WoodLog in laid:
		heights.append(wood.global_position.y)
	# Pasa el vehículo por encima.
	var start: Vector2 = road.get_road_point(contract.road_stretch.x + 5.0)
	_session.vehicle.reset_to(Vector3(start.x, road.get_height(start), start.y), 0.0)
	_session.set_mode(SpikeSession.Mode.DRIVING)
	_session.set_physics_process(false)
	for i: int in 900:
		var ahead: Vector3 = _session.vehicle.global_position
		var target: Vector2 = road.get_road_point(ahead.z - 5.0)
		var local: Vector3 = _session.vehicle.to_local(Vector3(target.x, ahead.y, target.y))
		_session.vehicle.steering = clampf(atan2(local.x, -local.z) * 1.8, -1.0, 1.0)
		_session.vehicle.throttle = 0.9 if _session.vehicle.get_forward_speed() < 3.0 else 0.0
		await tree.physics_frame
		if ahead.z < contract.road_stretch.y - 3.0:
			break
	check(_session.vehicle.global_position.z < contract.road_stretch.y - 3.0, "cruza: %.1f" % _session.vehicle.global_position.z)
	_session.set_physics_process(true)
	_session.vehicle.throttle = 0.0
	var sunk: float = 0.0
	for i: int in laid.size():
		sunk = maxf(sunk, heights[i] - laid[i].global_position.y)
	check(sunk < 0.12, "se hunden poco: %.2f" % sunk)
	# Se guardan puestos, y se pueden sacar.
	var state: Dictionary = ForestSerializer.capture(_session.terrain)
	check(ForestSerializer.is_valid(state), "vale para guardar")
	ForestSerializer.restore(_session.terrain, state)
	var kept: Array[WoodLog] = LogRoad.get_near(check_road.center, 30.0, _session.terrain)
	check(kept.size() == laid.size(), "siguen puestos %d" % kept.size())
	_session.set_mode(SpikeSession.Mode.WALKING)
	_session.player.place(kept[0].global_position + Vector3(0.0, 0.3, 0.9), 0.0)
	await _wait(5)
	check(_session.carrier.grab() and not _session.carrier.held.bedded, "se saca otra vez")
	await _wait(20)
	var count: int = LogRoad.get_near(check_road.center, 30.0, _session.terrain).size()
	check(_session.carrier.find_bed() is Transform3D, "hay sitio: %s" % _session.carrier.find_bed())
	check(_session.lay_log() and LogRoad.get_near(check_road.center, 30.0, _session.terrain).size() == count + 1, "y se asienta a mano")
	await _close()


## Con la reputación el refugio enciende luces, abre taller y ofrece encargos más difíciles.
func test_places_grow_with_reputation() -> void:
	await _open(0)
	var refuge: Place = _session.find_place("refuge")
	var cabin: Place = _session.find_place("cabin")
	_session.weather.hour = 23.0
	_session._update_places()
	check(cabin.is_lit and not refuge.is_lit and refuge.bench == null and not refuge.gives_contracts, "al principio, solo la cabaña")
	_session.contracts.reputation = 3
	_session._update_places()
	check(refuge.is_lit and refuge._glass != null and refuge.bench == null, "de confianza: luces")
	_session.weather.hour = 12.0
	_session._update_places()
	check(not refuge.is_lit, "de día, apagadas")
	_session.contracts.reputation = 7
	_session._update_places()
	check(refuge.bench != null, "experto: taller")
	await _stand_at(refuge.bench.global_position)
	check(_session.get_near_bench() == refuge, "se usa")
	check(refuge.get_board_distance(refuge.bench.global_position) > 2.0 and not refuge.is_in_zone(refuge.bench.global_position), "no estorba")
	var state: Dictionary = WorldSnapshot.capture(_session)
	_session.contracts.reputation = 12
	_session._update_places()
	var climb: ContractDefinition = _find("refuge_climb")
	check(refuge.gives_contracts and _session.contracts.get_offered().has(climb), "imprescindible: encargos propios")
	await _stand_at(cabin.board.global_position)
	check(not _session.accept_contract(climb), "no se aceptan en la cabaña")
	_session.board.open(cabin, _session)
	check(not _session.board._get_list().has(climb), "ni salen allí")
	_session.board.close()
	await _stand_at(refuge.board.global_position)
	_session.board.open(refuge, _session)
	check(_session.board._get_list().size() == 3, "tres en el refugio: %d" % _session.board._get_list().size())
	_session.board.close()
	check(_session.accept_contract(climb) and SiteWork.get_logs_in_way(climb, _session.terrain).size() == 3, "tres troncos en la subida")
	await _park(refuge)
	check(_session.accept_contract(_find("refuge_relay")) and _session.cargo.get_mass(100) >= 450.0, "cargan las cajas")
	check(_session.abandon_contract(_find("refuge_relay")) and _session.cargo.get_mass(100) == 0.0, "y se devuelven allí")
	check(WorldSnapshot.restore(_session, state).is_empty() and refuge.bench != null and not refuge.gives_contracts, "vuelve a lo guardado")
	_session.contracts.reputation = 0
	_session._update_places()
	check(refuge.bench == null, "sin reputación, sin taller")
	await _close()


func test_origin_and_firewood() -> void:
	await _open(5)
	var scree: ContractDefinition = _find("scree")
	var wood: ContractDefinition = _find("firewood")
	_session.contracts.accept(scree)
	_session.contracts.accept(wood)
	_session.cargo.add(2, 200.0, 0.1, {"el camino": 200.0})
	check(_session.get_deliverable(scree) == 0.0, "la grava del camino no vale")
	_session.cargo.add(2, 250.0, 0.1, {"el derrumbe": 250.0})
	check_near(_session.get_deliverable(scree), 250.0, 0.001, "la del derrumbe sí")
	await _park(_session.find_place("cabin"))
	check(_session.deliver(scree), "se entrega")
	check_near(_session.cargo.get_mass(2), 200.0, 0.001, "solo la suya")
	check_near(_session.cargo.get_mass_from(2, "el camino"), 200.0, 0.001, "la otra se queda")
	check(_session.get_deliverable(wood) == 0.0, "sin troncos")
	var zone: Vector3 = _session.find_place("cabin").zone.global_position
	for i: int in 2:
		var stick: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.2, 2.6, false,
				Transform3D(Basis(Vector3.BACK, PI * 0.5), zone + Vector3(0.0, 0.5, 2.5 + i * 0.6)))
		stick.rest_here()
	var before: float = _session.get_deliverable(wood)
	check(before > 100.0, "hay leña: %.0f kg" % before)
	check(_session.collect_payment(wood) and _session.get_logs_for(wood).is_empty(), "se entrega")
	await _close()


func test_fallen_trees_are_cleared() -> void:
	await _open(3)
	var trunks: ContractDefinition = _find("trunks")
	await _stand_at(_session.find_place("cabin").board.global_position)
	var before: int = _session.terrain.timber.logs.size()
	check(_session.accept_contract(trunks), "se acepta")
	check(_session.terrain.timber.logs.size() == before + 2, "caen dos árboles")
	check(SiteWork.get_logs_in_way(trunks, _session.terrain).size() == 3, "y sigue el de siempre")
	check(_session.get_road_work() == trunks and _session.get_road_place(trunks).z < -98.0, "se señala")
	_session.abandon_contract(trunks)
	_session.accept_contract(trunks)
	check(_session.terrain.timber.logs.size() == before + 2, "al volver a aceptarlo no caen más")
	await _park(_session.find_place("lookout"))
	check(not _session.can_deliver(trunks), "sin quitarlos no se cobra")
	for wood: WoodLog in SiteWork.get_logs_in_way(trunks, _session.terrain):
		wood.global_position.x += 9.0
	check(_session.can_deliver(trunks) and ContractStep.get_progress(trunks, _session) == 1.0, "apartados, sí")
	check(_session.collect_payment(trunks), "se cobra")
	await _close()


func test_probe_tells_what_the_ground_holds() -> void:
	await _open()
	var probes: GroundProbes = _session.terrain.probes
	var road: RegionGenerator = _session.terrain.generator
	var loads: Vector3 = _session.get_ground_loads()
	check(absf(loads.x - RoadCheck.VEHICLE_KPA) < 5.0 and loads.y > loads.x * 1.3 and loads.z == 500.0, "lo que aprieta: %s" % loads)
	check(probes.probe(road.get_road_point(-20.0)).begins_with("Firme"), "el camino bueno aguanta")
	check(probes.probe(road.get_road_point(-177.0)).contains("ni el vehículo vacío"), "el barro largo, no")
	var verdicts: Array = probes.get_children().map(func(stake: Node) -> int: return stake.get_meta(&"verdict"))
	check(verdicts == [GroundProbes.Verdict.FIRM, GroundProbes.Verdict.SINKS], "dos varillas: %s" % [verdicts])
	check(probes.get_child(1).position.y < _session.terrain.service.get_surface_sample(probes.get_child(1).position).height - 0.3, "en lo blando entra más")
	var middle := SurfaceSample.new()
	middle.support_kpa = (loads.x + loads.y) * 0.5 / RoadCheck.TOLERANCE
	check(GroundProbes.describe(middle, loads).contains("200 kg") or GroundProbes.describe(middle, loads).contains("250 kg"), GroundProbes.describe(middle, loads))
	_session.terrain.deformation.compact(road.get_road_point(-20.0), 0.5, 1.0)
	await _wait(10)
	check(probes.get_child_count() == 1, "si el suelo cambia, se quita")
	_session.contracts.money = 60
	var tool: ToolDefinition = _session.tools.toolbox._find("probe")
	_session.tools.toolbox.add(tool)
	_session.set_mode(SpikeSession.Mode.WALKING)
	await _wait(5)
	_session.tools.select(_session.tools.tools.find(tool))
	_session.tools.start_use()
	check(_session.tools.last_result.ok and probes.get_child_count() == 2, "la herramienta clava una")
	await _close()


func test_fences_are_mended_with_wood() -> void:
	await _open(3)
	var fences: ContractDefinition = _find("fences")
	check(SiteWork.get_broken_fences(fences, _session.terrain).is_empty(), "al principio está entera")
	await _stand_at(_session.find_place("cabin").board.global_position)
	check(_session.accept_contract(fences), "se acepta")
	var broken: Array[Breakable] = SiteWork.get_broken_fences(fences, _session.terrain)
	check(broken.size() == 5, "rotas: %d" % broken.size())
	while not broken.is_empty():
		var at := Vector3(broken[0].place.x + 1.0, 0.0, broken[0].place.y)
		at.y = _session.terrain.service.get_surface_sample(at).height
		_session.player.place(at, 0.0)
		var wood: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 0.6, 1.6, false,
				Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(0.0, 0.3, 0.8)))
		var worth: int = floori(wood.mass / SiteWork.FENCE_KG)
		check(_session.carrier.grab() and _session.get_mendable() != null, "con el tronco se puede")
		check(_session.mend_fence() and wood.is_queued_for_deletion(), "gasta el tronco de %.0f kg" % wood.mass)
		var now: Array[Breakable] = SiteWork.get_broken_fences(fences, _session.terrain)
		check(now.size() < broken.size() and now.size() >= broken.size() - worth, "quedan %d" % now.size())
		broken = now
		await TerrainFixture.wait_free(tree, _session)
	await _park(_session.find_place("lookout"))
	check(_session.collect_payment(fences), "se cobra")
	await _close()


func _find(id: String) -> ContractDefinition:
	for contract: ContractDefinition in _session.contract_list:
		if contract.contract_id == id:
			return contract
	return null


func _park(place: Place) -> void:
	var zone: Vector3 = place.zone.global_position
	zone.y = _session.terrain.service.get_surface_sample(zone).height + 0.4
	_session.vehicle.reset_to(zone, place.zone.global_rotation.y)
	await _stand_at(place.board.global_position)


func _stand_at(point: Vector3) -> void:
	_session.set_mode(SpikeSession.Mode.WALKING)
	point.y = _session.terrain.service.get_surface_sample(point).height
	_session.player.place(point + Vector3(0.0, 0.0, 0.9), 0.0)
	await _wait(10)


func _open(reputation: int = 0) -> void:
	_session = VALLEY.instantiate()
	_session.saves = SaveGameService.new(FOLDER)
	tree.root.add_child(_session)
	_session.contracts.reputation = reputation
	await _wait(5)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _close() -> void:
	await TerrainFixture.free_nodes(tree, [_session])
