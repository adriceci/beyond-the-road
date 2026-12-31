extends TestCase
## Fase G: vallas y señales que se rompen, y el encargo de arreglar el camino.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession


## G-01: despacio, la valla aguanta; con velocidad se rompe y casi no frena ni daña.
func test_g01_fence_breaks_with_speed() -> void:
	await _start()
	_session.set_physics_process(false)
	var piece: Breakable = _find(Breakable.Kind.FENCE)
	var vehicle: TestVehicleController = _session.vehicle
	for speed: float in [0.8, 6.0]:
		await _drive_at(piece, speed)
		if speed < 1.0:
			check(not piece.is_broken, "despacio aguanta")
			continue
		check(piece.is_broken, "deprisa se rompe")
		check(vehicle.linear_velocity.length() > speed * 0.4, "y sigue: %.1f m/s" % vehicle.linear_velocity.length())
	check(vehicle.condition.engine == 1.0, "sin daños en el motor: %.2f" % vehicle.condition.engine)
	check((_session.get_node("Audio") as GameAudio).board.played.has(&"wood_fence"), "y se oye")
	await _finish()


## G-02: una señal cae hacia donde la empujan.
func test_g02_sign_falls() -> void:
	await _start()
	_session.set_physics_process(false)
	var piece: Breakable = _find(Breakable.Kind.SIGN)
	await _drive_at(piece, 6.0)
	check(piece.is_broken, "cae")
	await _wait(40)
	check(piece._model.global_basis.y.y < 0.3, "queda tumbada: %.2f" % piece._model.global_basis.y.y)
	await _finish()


## G-03: lo roto se guarda, y en una partida anterior está todo en pie.
func test_g03_saves() -> void:
	await _start()
	var roadside: Roadside = _session.terrain.roadside
	roadside.pieces[2].break_down(Vector2(1.0, 0.0))
	roadside.pieces[-1].break_down(Vector2(0.0, 1.0))
	await _wait(5)
	var state: Dictionary = WorldSnapshot.capture(_session)
	for piece: Breakable in roadside.pieces:
		piece.mend()
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(roadside.pieces[2].is_broken and roadside.pieces[-1].is_broken and _count_broken() == 2, "como estaba")
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == WorldSnapshot.get_digest(state), "igual")
	state.erase("roadside")
	check(SaveVersionMigrator.migrate(state, 14).is_empty() and WorldSnapshot.restore(_session, state).is_empty(), "versión 14")
	check(_count_broken() == 0, "todo en pie")
	state["roadside"] = {"x": 1}
	check(not WorldSnapshot.restore(_session, state).is_empty(), "lo dañado se rechaza")
	await _finish()


## G-04: ninguna estorba en el camino ni en los desvíos, ni toca un árbol.
func test_g04_nothing_in_the_way() -> void:
	await _start()
	var generator: RegionGenerator = _session.terrain.generator
	var paths: Array[PackedVector2Array] = generator.get_detour_paths()
	check(_session.terrain.roadside.pieces.size() > 25, "%d piezas" % _session.terrain.roadside.pieces.size())
	for piece: Breakable in _session.terrain.roadside.pieces:
		if piece.kind == Breakable.Kind.BRANCH:
			continue  # Las ramas salen de un árbol y se meten en el camino a propósito.
		var reach: float = 1.0 if piece.kind == Breakable.Kind.FENCE else 0.1
		check(absf(generator._locate(piece.place).x) > generator.lane_width * 0.5 + 0.2, "fuera del camino: %s" % piece.place)
		check(SpikeTerrainGenerator._get_path_distance(piece.place, paths, 6.0) > generator.detour_width * 0.5 + reach,
				"fuera del desvío: %s" % piece.place)
		check(_session.terrain.obstacles.find_nearest(piece.place, 0.1) == null, "sin árbol encima: %s" % piece.place)
	await _finish()


## G-05: el encargo se cobra solo con el tramo firme, y se puede hacer con las herramientas.
func test_g05_road_work() -> void:
	await _start()
	var road: ContractDefinition = _session.contract_list[3]
	var refuge: Place = _session.places[1]
	check(_session.get_road_share(road) < 0.25, "al principio no: %.2f" % _session.get_road_share(road))
	_session.contracts.accept(road)
	_session.exit_vehicle()
	_session.set_physics_process(false)
	_session.vehicle.reset_to(refuge.zone.global_position, 0.0)
	_session.player.place(refuge.board.global_position - refuge.board.global_basis.z * 1.2, 0.0)
	await _wait(40)
	check(_session.get_near_board() == refuge, "junto al tablón")
	check(not _session.can_deliver(road) and not _session.collect_payment(road), "sin arreglar no se cobra")
	var used: float = await _repair_tracks(road)
	print("  %.0f kg de grava, %.0f %% firme" % [used, _session.get_road_share(road) * 100.0])
	check(_session.is_road_ready(road), "arreglado: %.2f" % _session.get_road_share(road))
	check(used < 1000.0, "con pocos viajes: %.0f kg" % used)
	check(ContractStep.get_progress(road, _session) == 1.0, "progreso completo")
	check(_session.collect_payment(road) and _session.contracts.money == 500, "se cobra")
	await _finish()


## El HUD dice cuánto falta al acercarse al tramo.
func test_road_work_on_screen() -> void:
	await _start()
	var road: ContractDefinition = _session.contract_list[3]
	_session.contracts.accept(road)
	await _wait(5)
	var label: Label = _session.hud._objective
	check(label.text.begins_with("Barro · "), "de lejos, la distancia: %s" % label.text)
	_session.vehicle.reset_to(_session.get_road_place(road), 0.0)
	await _wait(10)
	check(label.text.begins_with("Tramo firme · ") and label.text.ends_with("de 70 %"), "de cerca, el avance: %s" % label.text)
	await _finish()


## Dos rodadas de grava compactada con las operaciones de la pala y el compactador.
## Devuelve los kilos que se han gastado.
func _repair_tracks(contract: ContractDefinition) -> float:
	var terrain: TerrainWorld = _session.terrain
	var supply: MaterialInventory = terrain.materials.create_inventory("test_supply", INF)
	supply.add(2, 5000.0, 0.1)
	var before: float = supply.get_mass(2)
	for turn: int in 3:
		var z: float = contract.road_stretch.x + 0.3
		while z > contract.road_stretch.y - 0.3:
			for side: float in [-0.7, 0.7]:
				var at: Vector2 = terrain.generator.get_road_point(z) + Vector2(side, 0.0)
				terrain.materials.deposit(at, 0.4, 12.0, 2, supply)
				for i: int in 2:
					terrain.deformation.compact(at, 0.55, 0.7)
			z -= 0.45
		await _wait(35)
		if _session.is_road_ready(contract):
			break
	return before - supply.get_mass(2)


func _drive_at(piece: Breakable, speed: float) -> void:
	var vehicle: TestVehicleController = _session.vehicle
	var way: Vector3 = piece.global_basis.z.slide(Vector3.UP).normalized()
	# Desde el lado del camino.
	var road: Vector2 = (_session.terrain.generator as RegionGenerator).get_road_point(piece.place.y)
	if way.dot(Vector3(piece.place.x - road.x, 0.0, piece.place.y - road.y)) < 0.0:
		way = -way
	var from: Vector3 = piece.global_position - way * 3.4
	from.y = _session.terrain.service.get_surface_sample(from).height
	vehicle.reset_to(from, atan2(-way.x, -way.z))
	vehicle.brake = 0.0
	vehicle.throttle = 0.0
	await _wait(40)
	vehicle.linear_velocity = way * speed
	for wheel: VehicleWheel in vehicle.wheels:
		wheel.spin_speed = speed / vehicle.wheel_radius
	# Mantiene la velocidad los tres metros que hay hasta pasar la valla.
	for i: int in int(3.0 / speed * 60.0):
		vehicle.throttle = clampf((speed - vehicle.get_forward_speed()) * 0.5, 0.0, 1.0)
		await tree.physics_frame
	vehicle.throttle = 0.0


func _find(kind: Breakable.Kind) -> Breakable:
	for piece: Breakable in _session.terrain.roadside.pieces:
		if piece.kind == kind:
			return piece
	return null


func _count_broken() -> int:
	return _session.terrain.roadside.to_dictionary().size()


func _start() -> void:
	_session = VALLEY.instantiate()
	_session.saves = SaveGameService.new("user://test_roadside")
	tree.root.add_child(_session)
	await _wait(60)


func _finish() -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
