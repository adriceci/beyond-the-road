extends TestCase
## Los modelos y las animaciones acompañan a lo que pasa en el juego, sin cambiarlo.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
## Los contratos solo están en el valle.
const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const TOOLS: Array[StringName] = [&"", &"shovel", &"chainsaw", &"tamper", &"rake", &"pickaxe"]

var _session: SpikeSession


func test_tool_in_the_hands_is_the_chosen_one() -> void:
	await _start_on_foot()
	for i: int in TOOLS.size():
		_session.tools.select(i)
		await _wait(40)
		var shown: Array[StringName] = []
		for tool: StringName in _animator()._models:
			if _animator()._models[tool].visible:
				shown.append(tool)
		var expected: Array[StringName] = []
		if TOOLS[i] != &"":
			expected.append(TOOLS[i])
		check(shown == expected, "herramienta %d: se ve %s" % [i + 1, shown])
	await _finish()


func test_clip_follows_the_movement() -> void:
	await _start_on_foot()
	check(_clip() == &"idle", "quieto: %s" % _clip())
	Input.action_press("move_forward")
	await _wait(25)
	check(_clip() == &"walk", "andando: %s" % _clip())
	Input.action_press("run")
	await _wait(30)
	check(_clip() == &"run", "corriendo: %s" % _clip())
	Input.action_release("run")
	Input.action_release("move_forward")
	await _wait(30)
	await _tap("jump")
	await _wait(5)
	check(_clip() == &"jump_rise", "saltando: %s" % _clip())
	await _wait(90)
	check(_clip() == &"idle", "tras caer: %s" % _clip())
	await _finish()


## Con las manos vacías los brazos se balancean y el codo no se queda doblado en ángulo recto.
func test_empty_arms_swing() -> void:
	await _start_on_foot()
	_session.tools.select(TOOLS.find(&""))
	await _wait(40)
	check(_get_elbow() < 25.0, "quieto, el codo se dobla %.0f°" % _get_elbow())
	Input.action_press("move_forward")
	for running: bool in [false, true]:
		if running:
			Input.action_press("run")
		await _wait(30)
		var elbow := Vector2(INF, -INF)
		var hand := Vector2(INF, -INF)
		for i: int in 60:
			await _wait(1)
			elbow = Vector2(minf(elbow.x, _get_elbow()), maxf(elbow.y, _get_elbow()))
			var ahead: float = -_get_bone("RightHand").z
			hand = Vector2(minf(hand.x, ahead), maxf(hand.y, ahead))
		check(elbow.x < (55.0 if running else 20.0) and elbow.y - elbow.x > 15.0, "%s: codo de %.0f a %.0f°" % [_clip(), elbow.x, elbow.y])
		check(hand.x < -0.05 and hand.y > 0.2, "%s: la mano va de %.2f a %.2f m" % [_clip(), hand.x, hand.y])
	Input.action_release("run")
	Input.action_release("move_forward")
	await _finish()


## Cada golpe de pico dura lo que su animación, que acaba cuando la roca cambia.
func test_pick_matches_its_hits() -> void:
	await _start()
	var pick: ToolDefinition = _session.tools.tools[TOOLS.find(&"pickaxe")]
	check_near(pick.duration * ToolController.PICK_STEP, _animator().get_clip_length(&"pickaxe_break"), 0.001, "duración del golpe")
	await _finish()


func test_work_moves_the_arms_and_ends() -> void:
	await _start_on_foot()
	_session.player.set_view(0.0, -0.55)
	await _wait(5)
	Input.action_press("use_tool")
	await _wait(12)
	check(_session.tools.is_using() and _clip() == &"shovel_dig", "cavando: %s" % _clip())
	check(_session.player.look_point.is_finite(), "mira a donde cava")
	Input.action_release("use_tool")
	await _wait(30)
	_session.tools.cancel_use()
	await _wait(20)
	check(_clip() == &"idle" and not _session.player.look_point.is_finite(), "al soltar: %s" % _clip())
	await _finish()


## Un gesto justo al caer no se pierde, y andar lo corta.
func test_cargo_gesture() -> void:
	await _start_on_foot()
	_session.pack.add(1, 80.0, 0.0)
	await _tap("load_cargo")
	await _wait(3)
	check(_session.cargo.get_total_mass() > 0.0 and _clip() == &"cargo_load", "cargando: %s" % _clip())
	Input.action_press("move_left")
	await _wait(15)
	check(_clip() == &"cargo_load", "andar no corta el gesto: %s" % _clip())
	await _wait(45)
	check(_clip() == &"walk", "al acabar anda: %s" % _clip())
	Input.action_release("move_left")
	await _finish()


func test_driver_gets_in_and_out() -> void:
	await _start()
	var vehicle: VehicleAnimator = _session.vehicle.animator
	check(vehicle.driver.visible, "empieza al volante")
	await _tap("interact")
	check(_session.is_on_foot() and vehicle.climbing == &"vehicle_exit", "baja")
	check(not _session.player.get_node("Model").visible, "no se ven dos personajes")
	await _wait(200)
	check(not vehicle.driver.visible and _session.player.get_node("Model").visible, "ya está abajo")
	await _tap("interact")
	check(not _session.is_on_foot() and vehicle.climbing == &"vehicle_enter", "sube")
	Input.action_press("move_forward")
	await _wait(20)
	check(vehicle.climbing == &"vehicle_enter", "acelerar no corta la subida")
	check(is_zero_approx(_session.vehicle.throttle), "no conduce hasta sentarse")
	await _wait(90)
	check(vehicle.climbing == &"" and _session.vehicle.throttle > 0.5, "sentado ya conduce")
	Input.action_release("move_forward")
	await _finish()


## Pulsar E muchas veces seguidas no encadena subidas y bajadas, ni andar corta la bajada.
func test_boarding_cannot_be_interrupted() -> void:
	await _start()
	var vehicle: VehicleAnimator = _session.vehicle.animator
	await _tap("interact")
	var place: Vector3 = _session.player.global_position
	Input.action_press("move_left")
	for i: int in 8:
		await _tap("interact")
		await _tap("jump")
	check(_session.is_on_foot() and vehicle.climbing == &"vehicle_exit", "sigue bajando")
	check(not _session.player.get_node("Model").visible, "un solo personaje")
	check(_session.player.global_position.distance_to(place) < 0.1, "no anda todavía")
	Input.action_release("move_left")
	await _wait(100)
	check(not _session.is_busy() and _session.player.get_node("Model").visible, "ya puede moverse")
	Input.action_press("move_left")
	await _wait(20)
	Input.action_release("move_left")
	check(_session.player.global_position.distance_to(place) > 0.2, "y anda")
	await _finish()


func test_wheels_hang_from_the_ones_that_move() -> void:
	await _start()
	for wheel: Node3D in _session.vehicle.get_node("Wheels").get_children():
		check(wheel.get_node("Visual").get_child_count() == 1, "%s tiene su modelo" % wheel.name)
	await _finish()


## La cabina choca, pero el vehículo se conduce igual que sin ella.
func test_cabin_does_not_change_the_handling() -> void:
	await _start()
	var vehicle: TestVehicleController = _session.vehicle
	for load_mass: float in [0.0, 400.0]:
		vehicle.set_cargo_mass(load_mass, vehicle.center_of_mass_offset)
		await _wait(3)
		var expected: Vector3 = TestVehicleController.INERTIA_PER_KG * vehicle.mass
		check(vehicle.inertia.is_equal_approx(expected), "con %.0f kg: %s" % [load_mass, vehicle.inertia])
	await _finish()


func test_portfolio_is_read_while_paused() -> void:
	await _start_on_foot(VALLEY)
	await _tap("portfolio")
	for i: int in 5:
		await tree.process_frame
	check(tree.paused and _clip() == &"portfolio_read" and _animator()._portfolio.visible, "leyendo: %s" % _clip())
	_session.portfolio.close()
	await _wait(20)
	check(_clip() == &"idle" and not _animator()._portfolio.visible, "al cerrar: %s" % _clip())
	await _finish()


func _get_bone(bone: String) -> Vector3:
	var skeleton: Skeleton3D = _animator().skeleton
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## Lo que se dobla el codo derecho, en grados: 0 es el brazo estirado.
func _get_elbow() -> float:
	var elbow: Vector3 = _get_bone("RightLowerArm")
	return rad_to_deg((elbow - _get_bone("RightUpperArm")).angle_to(_get_bone("RightHand") - elbow))


func _animator() -> PlayerAnimator:
	return _session.player.animator


func _clip() -> StringName:
	return _animator().get_playing(&"base")


func _start_on_foot(scene: PackedScene = SCENE) -> void:
	await _start(scene)
	await _tap("interact")
	await _wait(180)


func _start(scene: PackedScene = SCENE) -> void:
	_session = scene.instantiate()
	tree.root.add_child(_session)
	await _wait(60)
	_session.tools.select(1)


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
