extends TestCase
## Criterio de salida de la Fase 5: extraer, llevar, depositar y compactar desde el
## personaje, usando las mismas acciones de entrada que el jugador.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")

var _session: SpikeSession


func test_dig_carry_fill_and_compact() -> void:
	await _start()
	var total: float = _session.terrain.materials.get_total_mass()
	await _tap("interact")
	check(_session.mode == SpikeSession.Mode.WALKING, "baja del vehículo")
	await _wait(20)
	check(_session.player.is_on_floor(), "está de pie en el suelo")

	# Excavar
	await _aim(-0.6)
	var hole: Vector3 = _session.tools.target
	var before: float = _height(hole)
	await _use_tool(3)
	check_near(_session.pack.get_total_mass(), 60.0, 1e-6, "tres paladas en la mochila")
	check(_height(hole) < before - 0.05, "hueco: %.3f m" % (_height(hole) - before))

	# Caminar
	var start: Vector3 = _session.player.global_position
	Input.action_press("move_left")
	await _wait(90)
	check(_session.player.state == PlayerController.State.WALKING, "estado: caminando")
	Input.action_press("run")
	await _wait(5)
	check(_session.player.state == PlayerController.State.RUNNING, "estado: corriendo")
	Input.action_release("run")
	Input.action_release("move_left")
	await _wait(30)
	var walked: float = _session.player.global_position.distance_to(start)
	check(walked > 2.0 and walked < 5.0, "camina %.2f m" % walked)
	check(_session.player.state == PlayerController.State.IDLE, "estado: quieto")

	# Depositar
	await _aim(-0.6)
	var fill: Vector3 = _session.tools.target
	before = _height(fill)
	await _tap("tool_2")
	await _use_tool(3)
	check_near(_session.pack.get_total_mass(), 0.0, 1e-6, "mochila vacía")
	var filled: float = _height(fill)
	check(filled > before + 0.05, "montículo: %.3f m" % (filled - before))
	await _use_tool(1)
	check(not _session.tools.last_result.ok, "sin material no deposita")

	# Compactar
	await _tap("tool_3")
	var loose: float = _session.terrain.service.get_surface_sample(fill).loose_depth
	await _use_tool(4)
	check(_height(fill) < filled - 0.01, "compactado baja")
	check(_session.terrain.service.get_surface_sample(fill).loose_depth < loose * 0.2, "asentado")
	check_near(_session.terrain.materials.get_total_mass(), total, 1e-6, "masa del sistema")
	await _finish()


func test_rake_levels_a_mound() -> void:
	await _start()
	await _tap("interact")
	await _aim(-0.6)
	var point: Vector3 = _session.tools.target
	_session.pack.add(1, 60.0, 0.2)
	var before: float = _height(point)
	await _tap("tool_2")
	await _use_tool(3)
	var mound: float = _height(point)
	await _tap("tool_4")
	await _use_tool(5)
	check(_height(point) - before < (mound - before) * 0.6, "el montículo se reparte")
	await _finish()


func test_vehicle_boarding_rules() -> void:
	await _start()
	_session.vehicle.linear_velocity = Vector3(0, 0, -4)
	check(not _session.exit_vehicle(), "en marcha no se puede bajar")
	check(_session.mode == SpikeSession.Mode.DRIVING, "sigue conduciendo")
	Input.action_press("brake")
	await _wait(90)
	Input.action_release("brake")
	await _tap("interact")
	check(_session.mode == SpikeSession.Mode.WALKING, "detenido sí")
	_session.player.global_position += Vector3(-6, 0.5, 0)
	await _wait(5)
	await _tap("interact")
	check(_session.mode == SpikeSession.Mode.WALKING, "lejos no se puede subir")
	_session.player.place(_session.vehicle.global_position + Vector3(-1.6, 0, 0), 0.0)
	await _wait(5)
	await _tap("interact")
	check(_session.mode == SpikeSession.Mode.DRIVING, "cerca sí")
	await _finish()


func test_cargo_changes_vehicle_mass() -> void:
	await _start()
	var empty: float = _session.vehicle.mass
	_session.pack.add(1, 100.0, 0.2)
	await _tap("interact")
	await _tap("load_cargo")
	check_near(_session.cargo.get_total_mass(), 40.0, 1e-6, "carga")
	check_near(_session.vehicle.mass, empty + 40.0, 0.01, "masa del vehículo")
	await _tap("unload_cargo")
	check_near(_session.pack.get_total_mass(), 100.0, 1e-6, "vuelve a la mochila")
	check_near(_session.vehicle.mass, empty, 0.01, "vehículo vacío")
	await _finish()


func test_observer_returns_to_previous_mode() -> void:
	await _start()
	await _tap("interact")
	var place: Vector3 = _session.player.global_position
	await _tap("toggle_observer")
	check(_session.mode == SpikeSession.Mode.OBSERVING, "observando")
	await _tap("toggle_observer")
	check(_session.mode == SpikeSession.Mode.WALKING, "vuelve a caminar")
	await _wait(10)
	check(_session.player.global_position.distance_to(place) < 0.05, "en el mismo sitio")
	await _finish()


func test_deposit_lifts_the_player() -> void:
	await _start()
	await _tap("interact")
	await _wait(10)
	var feet: Vector3 = _session.player.global_position
	_session.terrain.deformation.deposit(Vector2(feet.x, feet.z), 1.0, 400.0, 1, 0.2)
	await _wait(30)
	var now: Vector3 = _session.player.global_position
	check(now.y > feet.y + 0.1, "el suelo lo levanta %.2f m" % (now.y - feet.y))
	check(now.y > _height(now) - 0.05, "no queda enterrado")
	await _finish()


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
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await tree.process_frame
	await _wait(2)


## Mira hacia abajo, en la dirección en que ya mira el personaje.
func _aim(pitch: float) -> void:
	_session.player.set_view(_session.player.get_view_yaw(), pitch)
	await _wait(10)
	check(_session.tools.has_target, "hay una zona válida delante")


func _use_tool(times: int) -> void:
	for i: int in times:
		_session.tools.start_use()
		check(_session.tools.is_using(), "empieza a trabajar")
		while _session.tools.is_using():
			await tree.physics_frame


func _height(point: Vector3) -> float:
	return _session.terrain.service.get_surface_sample(point).height
