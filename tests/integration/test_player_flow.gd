extends TestCase
## Criterio de salida de la Fase 5: extraer, llevar, depositar y compactar desde el
## personaje, usando las mismas acciones de entrada que el jugador.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")

var _session: SpikeSession


## El tronco del camino no se pasa andando, pero sí saltando.
func test_jump_over_a_trunk() -> void:
	await _start()
	await _tap("interact")
	var trunk: Vector4 = _session.terrain.fallen_trunks[0]
	for jumping: bool in [false, true]:
		var from := Vector3(trunk.x, 0.0, trunk.y + 2.2)
		from.y = _height(from)
		_session.player.place(from, 0.0)
		await _wait(20)
		Input.action_press("move_forward")
		var top: float = 0.0
		for i: int in 130:
			if jumping and i == 12:
				await _tap("jump")
			await _wait(1)
			top = maxf(top, _session.player.global_position.y - from.y)
		Input.action_release("move_forward")
		await _wait(20)
		var passed: bool = _session.player.global_position.z < trunk.y - 0.5
		check(passed == jumping, "%s: z %.2f, sube %.2f m" % ["saltando" if jumping else "andando",
				_session.player.global_position.z - trunk.y, top])
	check(_session.player.is_on_floor(), "termina en el suelo")
	await _finish()


## Saltando contra el límite no se sale del mundo.
func test_jumping_does_not_leave_the_world() -> void:
	await _start()
	await _tap("interact")
	var bounds: Rect2 = _session.terrain._get_bounds()
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var from: Vector2 = bounds.get_center() + way * (bounds.size * 0.5 - Vector2.ONE * 2.5)
		_session.player.place(Vector3(from.x, _height(Vector3(from.x, 0.0, from.y)), from.y), atan2(-way.x, -way.y))
		await _wait(5)
		Input.action_press("move_forward")
		for i: int in 120:
			_session.player.jump()
			await _wait(1)
		Input.action_release("move_forward")
		await _wait(70)
		var at: Vector3 = _session.player.global_position
		check(bounds.has_point(Vector2(at.x, at.z)) and _session.player.is_on_floor(), "%s: %s" % [way, at])
	await _finish()


## Un solo salto cada vez, y ninguno al volante, donde la misma tecla frena.
func test_jump_only_from_the_ground() -> void:
	await _start()
	check(not _session.player.jump(), "al volante no")
	await _tap("interact")
	await _wait(20)
	var ground: float = _session.player.global_position.y
	check(_session.player.jump(), "en el suelo sí")
	var top: float = 0.0
	for i: int in 70:
		await _wait(1)
		if i == 10:
			check(not _session.player.jump(), "en el aire no")
		top = maxf(top, _session.player.global_position.y - ground)
	check(top > 0.95 and top < 1.25, "sube %.2f m" % top)
	check_near(_session.player.global_position.y, ground, 0.05, "vuelve al suelo")
	_session.player.speed_factor = 0.5
	check(not _session.player.jump(), "arrastrando un tronco no")
	await _finish()


## El material frena a quien lo lleva: desde 40 kg corre menos y desde 60 ya no corre.
func test_weight_slows_the_player() -> void:
	await _start()
	await _tap("interact")
	await _wait(20)
	var player: PlayerController = _session.player
	var walks: Array[float] = []
	var runs: Array[float] = []
	for mass: float in [0.0, 40.0, 50.0, 60.0, 120.0]:
		if not _session.pack.is_empty():
			_session.pack.remove(1, _session.pack.get_total_mass())
		if mass > 0.0:
			_session.pack.add(1, mass, 0.2)
		await _wait(2)
		check_near(player.load_kg, mass, 0.01, "nota el peso")
		player.running = false
		walks.append(player.get_speed())
		player.running = true
		runs.append(player.get_speed())
	check(walks[0] == player.walk_speed and runs[0] == player.run_speed, "sin peso, como siempre")
	for i: int in range(1, walks.size()):
		check(walks[i] < walks[i - 1] and runs[i] < runs[i - 1], "más peso, más lento: %s y %s" % [walks, runs])
	check(runs[1] > walks[1] * 1.5 and runs[2] > walks[2] * 1.2, "con 40 y 50 kg aún corre")
	check(runs[3] == walks[3] and runs[4] == walks[4], "desde 60 kg no corre")
	# Andando de verdad con la mochila llena.
	Input.action_press("run")
	Input.action_press("move_forward")
	await _wait(40)
	check(Vector2(player.velocity.x, player.velocity.z).length() < player.walk_speed * 0.6, "con 120 kg va a %.1f m/s" % player.velocity.length())
	check(player.state == PlayerController.State.WALKING, "y anda aunque se pulse correr")
	Input.action_release("run")
	Input.action_release("move_forward")
	await _finish()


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
	check(_session.player.state == PlayerController.State.WALKING, "con 60 kg no corre")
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
	for i: int in 3:
		await _deposit_once()
	check_near(_session.pack.get_total_mass(), 0.0, 1e-6, "mochila vacía")
	var filled: float = _height(fill)
	check(filled > before + 0.05, "montículo: %.3f m" % (filled - before))
	_session.tools.start_deposit()
	check(not _session.tools.is_using(), "sin material no deposita")

	# Compactar
	await _tap("tool_4")
	var loose: float = _session.terrain.service.get_surface_sample(fill).loose_depth
	await _use_tool(4)
	check(_height(fill) < filled - 0.01, "compactado baja")
	check(_session.terrain.service.get_surface_sample(fill).loose_depth < loose * 0.2, "asentado")
	check_near(_session.terrain.materials.get_total_mass(), total, 1e-6, "masa del sistema")
	await _finish()


## Al soltar el botón a medias se lleva solo la parte ya cavada, y al revés al depositar.
func test_releasing_the_button_leaves_half_a_load() -> void:
	await _start()
	await _tap("interact")
	await _aim(-0.6)
	var service: MaterialService = _session.terrain.materials
	var total: float = service.get_total_mass()
	await _hold("use_tool", 15)
	var load_kg: float = _session.pack.get_total_mass()
	check(load_kg > 8.0 and load_kg < 12.0, "media palada: %.1f kg" % load_kg)
	await _wait(60)
	check(not _session.tools.is_using(), "parada")
	check_near(_session.pack.get_total_mass(), load_kg, 1e-9, "no sigue sola")
	await _hold("deposit", 6)
	var left: float = _session.pack.get_total_mass()
	check(left > load_kg - 7.0 and left < load_kg - 3.0, "deposita una parte: quedan %.1f kg" % left)
	check_near(service.get_total_mass(), total, 1e-6, "masa del sistema")

	# Media palada en las manos: se puede completar, pero no pasar del máximo.
	_session.pack.add(1, _session.pack.get_free_capacity(), 0.2)
	await _hold("use_tool", 15)
	check(_session.shovel.get_total_mass() > 8.0 and _session.shovel.get_total_mass() < 12.0, "media en la pala")
	await _hold("use_tool", 60)
	check_near(_session.shovel.get_total_mass(), 20.0, 0.02, "pala llena")
	await _finish()


## Dos medias pasadas de rastrillo o compactador hacen lo mismo que una entera.
func test_half_strengths_add_up() -> void:
	await _start()
	await _tap("interact")
	var tools: ToolController = _session.tools
	tools._used = tools.find_tool(ToolDefinition.Action.COMPACT)
	var half: float = tools._get_strength(0.5)
	check_near(1.0 - (1.0 - half) * (1.0 - half), tools._used.strength, 1e-6, "compactador")
	check(half > 0.0 and half < tools._used.strength, "la mitad hace menos")
	await _finish()


func _hold(button: String, ticks: int) -> void:
	Input.action_press(button)
	await _wait(ticks)
	Input.action_release(button)
	await _wait(3)


func test_full_pack_leaves_one_shovelful_in_hands() -> void:
	await _start()
	await _tap("interact")
	await _aim(-0.6)
	var service: MaterialService = _session.terrain.materials
	_session.pack.add(1, 110.0, 0.2)
	var total: float = service.get_total_mass()
	# La primera palada llena la mochila; la segunda se queda en la pala.
	await _use_tool(2)
	check_near(_session.pack.get_total_mass(), 120.0, 1e-6, "mochila llena")
	check_near(_session.shovel.get_total_mass(), 20.0, 1e-6, "palada en mano")

	# Con el botón mantenido ya no excava.
	var terrain_mass: float = _session.terrain.service.get_total_mass()
	Input.action_press("use_tool")
	for i: int in 60:
		await tree.physics_frame
		check(not _session.tools.is_using(), "no empieza otra palada")
	Input.action_release("use_tool")
	check_near(_session.terrain.service.get_total_mass(), terrain_mass, 1e-6, "el terreno no cambia")

	# Se lleva a otro sitio y se deposita con el botón derecho.
	Input.action_press("move_left")
	await _wait(60)
	Input.action_release("move_left")
	await _wait(20)
	check_near(_session.shovel.get_total_mass(), 20.0, 1e-6, "sigue en la pala al caminar")
	await _aim(-0.6)
	var before: float = _height(_session.tools.target)
	var place: Vector3 = _session.tools.target
	await _deposit_once()
	check(_height(place) > before + 0.01, "queda en el suelo")
	check_near(_session.shovel.get_total_mass(), 0.0, 1e-6, "pala vacía")
	check_near(_session.pack.get_total_mass(), 120.0, 1e-6, "la mochila no se toca")
	check(_session.tools.current.action == ToolDefinition.Action.EXTRACT, "sigue la pala elegida")
	await _deposit_once()
	check_near(_session.pack.get_total_mass(), 100.0, 1e-6, "después sale de la mochila")
	check_near(service.get_total_mass(), total, 1e-6, "masa del sistema")
	await _finish()


func test_shovelful_goes_to_vehicle_and_back_to_pack() -> void:
	await _start()
	await _tap("interact")
	_session.pack.add(1, 120.0, 0.2)
	_session.shovel.add(1, 20.0, 0.2)
	await _tap("load_cargo")
	check_near(_session.cargo.get_total_mass(), 40.0, 1e-6, "carga")
	check_near(_session.shovel.get_total_mass(), 0.0, 1e-6, "primero la pala")
	check_near(_session.pack.get_total_mass(), 100.0, 1e-6, "luego la mochila")
	# Con palada en mano y sitio en la mochila, al excavar se guarda sola.
	_session.shovel.add(1, 20.0, 0.2)
	await _aim(-0.6)
	await _use_tool(1)
	check_near(_session.pack.get_total_mass(), 120.0, 1e-6, "se guarda en la mochila")
	check_near(_session.shovel.get_total_mass(), 20.0, 1e-6, "la nueva queda en la pala")
	await _finish()


func test_rake_levels_a_mound() -> void:
	await _start()
	await _tap("interact")
	await _aim(-0.6)
	var point: Vector3 = _session.tools.target
	_session.pack.add(1, 60.0, 0.2)
	var before: float = _height(point)
	for i: int in 3:
		await _deposit_once()
	var mound: float = _height(point)
	await _tap("tool_5")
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


## Al bajar, el personaje salta de donde subió a la puerta. Ese salto no debe golpear el
## vehículo, aunque se haya subido pegado a una esquina.
func test_boarding_quickly_does_not_push_the_vehicle() -> void:
	await _start()
	var vehicle: TestVehicleController = _session.vehicle
	var start: Vector3 = vehicle.global_position
	for spot: Vector2 in [Vector2(-0.8, -1.65), Vector2(0.8, -1.65), Vector2(-0.8, 1.65), Vector2(0.8, 1.65),
			Vector2(0.0, -1.75), Vector2(0.0, 1.75), Vector2(-0.9, 0.0), Vector2(0.9, 0.0)]:
		_session.set_mode(SpikeSession.Mode.WALKING)
		var point: Vector3 = vehicle.global_transform * Vector3(spot.x, 0.0, spot.y)
		point.y = _height(point)
		_session.player.place(point, 0.0)
		await _wait(2)
		var peak: float = 0.0
		for i: int in 6:
			if _session.mode == SpikeSession.Mode.WALKING:
				check(_session.enter_vehicle(), "sube")
			else:
				check(_session.exit_vehicle(), "baja")
			for tick: int in 3:
				await tree.physics_frame
				peak = maxf(peak, vehicle.linear_velocity.length())
		check(peak < 0.3, "desde %s coge %.2f m/s" % [spot, peak])
	check(vehicle.global_position.distance_to(start) < 0.1, "no se mueve del sitio")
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
	_session.tools.select(1)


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


## Mantiene el botón derecho hasta que termina una palada.
func _deposit_once() -> void:
	Input.action_press("deposit")
	await tree.physics_frame
	await tree.physics_frame
	check(_session.tools.is_using(), "empieza a depositar")
	while _session.tools.is_using():
		await tree.physics_frame
	Input.action_release("deposit")
	await tree.physics_frame


func _height(point: Vector3) -> float:
	return _session.terrain.service.get_surface_sample(point).height
