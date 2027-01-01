extends TestCase
## Recorrido de la fase A con las acciones del jugador: cargar grava en el derrumbe,
## volcarla sobre el barro y compactarla.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const EARTH_ID: int = 1
const GRAVEL_ID: int = 2

var _session: SpikeSession


func test_scenario_has_gravel_and_mud() -> void:
	await _start()
	var service: TerrainService = _session.terrain.service
	var gravel: SurfaceSample = service.get_surface_sample(Vector3(-17, 0, -10))
	check(gravel.material == TerrainFixture.GRAVEL and gravel.loose_depth > 0.8, "derrumbe")
	check(service.get_total_mass(GRAVEL_ID) > 50000.0, "mucha grava: %.0f kg" % service.get_total_mass(GRAVEL_ID))
	for z: float in [0.0, -14.0]:
		check(service.get_surface_sample(Vector3(0, 0, z)).support_kpa < 20.0, "barro en z = %.0f" % z)
	check(service.get_surface_sample(Vector3(0, 0, 8)).support_kpa > 43.0, "camino firme")
	await _finish()


func test_dig_gravel_and_repair_mud() -> void:
	await _start()
	var total: float = _session.terrain.materials.get_total_mass(GRAVEL_ID)
	var earth: float = _session.terrain.materials.get_total_mass(EARTH_ID)
	# Vehículo al pie del derrumbe, con la caja hacia la grava.
	await _park(Vector2(-9.0, -10.0), -PI * 0.5)
	await _tap("interact")
	check(_session.mode == SpikeSession.Mode.WALKING, "baja")
	_session.tools.select(1)
	var foot := Vector3(-11.6, 0, -10)
	foot.y = _session.terrain.service.get_surface_sample(foot).height
	_session.player.place(foot, PI * 0.5)
	_session.player.set_view(PI * 0.5, -0.5)
	await _wait(20)
	Input.action_press("use_tool")
	await _wait_until(func() -> bool: return _session.pack.get_total_mass() >= 119.9, 900)
	Input.action_release("use_tool")
	check_near(_session.pack.get_mass(GRAVEL_ID), 120.0, 0.1, "mochila de grava")
	check(_session.pack.get_mass(EARTH_ID) == 0.0, "solo grava")
	check(_session.is_near_vehicle(), "el vehículo queda a mano")
	for i: int in 3:
		await _tap("load_cargo")
	check_near(_session.cargo.get_mass(GRAVEL_ID), 120.0, 20.1, "cargada en el vehículo")
	check((_session.get_node("TestVehicle/Cargo") as Node3D).get_child_count() == 1, "se ve en la caja")

	# De vuelta en el barro, con la caja sobre el tramo malo.
	await _park(Vector2(0.0, -3.5), 0.0)
	_session.player.place(_session.vehicle.global_position + Vector3(-1.7, 0, 0.5), 0.0)
	await _wait(20)
	var spot := Vector3(0, 0, -3.5 + SpikeSession.DUMP_DISTANCE_M)
	var before: float = _session.terrain.service.get_surface_sample(spot).height
	var loaded: float = _session.cargo.get_mass(GRAVEL_ID)
	await _tap("dump_cargo")
	check_near(_session.cargo.get_mass(GRAVEL_ID), loaded - 100.0, 1e-6, "100 kg menos")
	var surface: SurfaceSample = _session.terrain.service.get_surface_sample(spot)
	check(surface.material == TerrainFixture.GRAVEL and surface.height > before + 0.03, "grava en el suelo")
	check_near(_session.terrain.materials.get_total_mass(GRAVEL_ID), total, 1e-6, "masa de grava")
	check_near(_session.terrain.materials.get_total_mass(EARTH_ID), earth, 1e-6, "masa de tierra")
	await _finish()


func test_choose_material() -> void:
	await _start()
	await _tap("interact")
	_session.pack.add(EARTH_ID, 40.0, 0.2)
	_session.pack.add(GRAVEL_ID, 40.0, 0.1)
	check(_session.get_selected_material() == EARTH_ID, "empieza por la tierra")
	await _tap("next_material")
	check(_session.get_selected_material() == GRAVEL_ID, "Q cambia a grava")
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(10)
	Input.action_press("deposit")
	await _wait(3)
	await _wait_until(func() -> bool: return not _session.tools.is_using(), 200)
	Input.action_release("deposit")
	await _wait(2)
	check_near(_session.pack.get_mass(GRAVEL_ID), 20.0, 1e-6, "deposita grava")
	check_near(_session.pack.get_mass(EARTH_ID), 40.0, 1e-6, "la tierra no")
	# No vuelca otro material distinto del elegido.
	_session.cargo.add(EARTH_ID, 200.0, 0.2)
	check(not _session.dump_cargo(), "la grava elegida no está en el vehículo")
	await _tap("next_material")
	check(_session.dump_cargo(), "vuelca la tierra")
	check_near(_session.cargo.get_mass(EARTH_ID), 100.0, 1e-6, "quedan 100 kg")
	await _finish()


func test_dump_needs_to_be_near() -> void:
	await _start()
	await _tap("interact")
	_session.cargo.add(GRAVEL_ID, 200.0, 0.1)
	_session.player.place(_session.vehicle.global_position + Vector3(6, 0, 0), 0.0)
	await _wait(5)
	check(not _session.dump_cargo(), "lejos no se puede")
	check(_session.cargo.get_mass(GRAVEL_ID) == 200.0, "la carga no cambia")
	await _finish()


func _park(point: Vector2, yaw: float) -> void:
	var ground := Vector3(point.x, 0, point.y)
	ground.y = _session.terrain.service.get_surface_sample(ground).height
	_session.vehicle.reset_to(ground, yaw)
	_session.wheel_deformation.clear()
	await _wait(60)


func _wait_until(condition: Callable, limit: int) -> void:
	for i: int in limit:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "se agota la espera")


func _start() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await _wait(60)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await tree.process_frame
	await _wait(2)
	await TerrainFixture.wait_free(tree, _session)
