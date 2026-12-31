extends TestCase
## HUD, menú de pausa y cambio de herramienta (docs/hud.md).

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const FOLDER: String = "user://test_hud"

var _session: SpikeSession


func test_bar_has_nine_slots_and_the_wheel_skips_empty_ones() -> void:
	await _start()
	await _tap("interact")
	var tools: ToolController = _session.tools
	for i: int in range(6, 9):
		tools.tools[i] = null
	check((_session.hud.get_node("%ToolBar") as ToolBar).get_child_count() == 9, "nueve huecos")
	await _tap("next_tool")
	check(tools.current == tools.tools[1], "hacia arriba, la siguiente")
	await _tap("previous_tool")
	await _tap("previous_tool")
	check(tools.current == tools.tools[5], "hacia abajo desde la primera, la última")
	await _tap("next_tool")
	check(tools.current == tools.tools[0], "da la vuelta sin parar en los huecos vacíos")
	tools.tools = tools.tools.duplicate()
	tools.tools[1] = null
	await _tap("next_tool")
	check(tools.current == tools.tools[2], "se salta un hueco vacío en medio")
	for action: String in ["tool_2", "tool_7", "tool_9"]:
		await _tap(action)
		check(tools.current == tools.tools[2], "%s no elige un hueco vacío" % action)
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(10)
	tools.select(3)
	tools.start_use()
	check(tools.is_using(), "empieza a trabajar")
	tools.cycle(1)
	check(tools.current == tools.tools[3], "no cambia mientras trabaja")
	tools.cancel_use()
	await _finish()


func test_wheel_buttons() -> void:
	for pair: Array in [["next_tool", MOUSE_BUTTON_WHEEL_UP], ["previous_tool", MOUSE_BUTTON_WHEEL_DOWN]]:
		var event: InputEventMouseButton = InputMap.action_get_events(pair[0])[0]
		check(event.button_index == pair[1], "%s" % pair[0])


func test_actions_and_loads_only_when_useful() -> void:
	await _start()
	check(_texts() == PackedStringArray(["Bajar"]), "parado: %s" % _texts())
	check(not _shown("%Loads"), "vacío, sin carga")
	check(_shown("%Drive") and not _shown("%Tool"), "HUD de conducción")
	_session.vehicle.linear_velocity = -_session.vehicle.global_basis.z * 5.0
	await _wait(2)
	check(_texts().is_empty(), "en marcha no se puede bajar")
	_session.vehicle.linear_velocity = Vector3.ZERO
	await _wait(60)
	await _tap("interact")
	check(_shown("%Tool") and not _shown("%Drive"), "HUD a pie")
	check(_texts() == PackedStringArray(["Subir"]), "sin material: %s" % _texts())
	_session.pack.add(1, 40.0, 0.2)
	_session.pack.add(2, 40.0, 0.1)
	_session.cargo.add(2, 100.0, 0.1)
	await _wait(3)
	check(_texts() == PackedStringArray(["Depositar tierra", "Cambiar a grava", "Dejar en el vehículo",
			"Coger del vehículo", "Volcar detrás", "Subir"]), "con material: %s" % _texts())
	check(_shown("%Loads"), "se ve la carga")
	_session.player.global_position += Vector3(0.0, 0.5, 6.0)
	await _wait(3)
	check(_texts() == PackedStringArray(["Depositar tierra", "Cambiar a grava"]), "lejos: %s" % _texts())
	await _finish()


func test_wheel_states() -> void:
	check(WheelGrip.classify(true, 0.015, 0.0) == WheelGrip.Grip.FIRM, "firme")
	check(WheelGrip.classify(true, 0.06, 0.0) == WheelGrip.Grip.SOFT, "blando")
	check(WheelGrip.classify(true, 0.215, 0.0) == WheelGrip.Grip.SINKING, "se hunde")
	check(WheelGrip.classify(true, 0.015, 3.0) == WheelGrip.Grip.SLIPPING, "patina")
	check(WheelGrip.classify(false, 0.0, 0.0) == WheelGrip.Grip.AIRBORNE, "en el aire")


func test_gear_names() -> void:
	check(SpeedDial.get_gear_name(0.0, 0.0, 0) == "N", "parado")
	check(SpeedDial.get_gear_name(0.0, 1.0, 0) == "1", "al arrancar")
	check(SpeedDial.get_gear_name(8.0, 0.0, 1) == "2", "rodando sin acelerar")
	check(SpeedDial.get_gear_name(0.0, -1.0, 0) == "R" and SpeedDial.get_gear_name(-3.0, 1.0, 0) == "R", "marcha atrás")


func test_ground_lamps() -> void:
	await _start()
	var dashboard: Dashboard = _session.hud.get_node("%Drive")
	check(dashboard.get_lamp(Dashboard.Lamp.BRAKE).is_lit(), "parado, freno puesto")
	check(not dashboard.get_lamp(Dashboard.Lamp.SLIP).is_lit(), "parado no patina")
	Input.action_press("move_forward")
	await _wait(40)
	check(not dashboard.get_lamp(Dashboard.Lamp.BRAKE).is_lit(), "en marcha se quita")
	check(dashboard.dial.speed_kmh > 1.0 and dashboard.dial.gear == "1", "%.1f km/h en %s" % [dashboard.dial.speed_kmh, dashboard.dial.gear])
	Input.action_release("move_forward")
	await _finish()


func test_menu_pauses_and_resumes() -> void:
	await _start()
	var menu: PauseMenu = _session.menu
	await _tap("pause_menu", false)
	check(menu.visible and tree.paused, "Esc abre y detiene")
	check(not _session.hud.visible, "el HUD se quita")
	check((menu.get_node("%Load") as Button).disabled, "sin partida no se puede cargar")
	var place: Vector3 = _session.vehicle.global_position
	Input.action_press("move_forward")
	await _wait(30)
	Input.action_release("move_forward")
	check(_session.vehicle.global_position == place, "el vehículo no se mueve")
	await _tap("pause_menu", false)
	check(not menu.visible and not tree.paused and _session.hud.visible, "Esc cierra y sigue")
	await _finish()


func test_every_control_is_listed() -> void:
	await _start()
	var listed: PackedStringArray = []
	for path: String in ["%DrivingControls", "%WalkingControls", "%GameControls", "%TestingControls"]:
		for line: Node in _session.menu.get_node(path).get_children().slice(1):
			check(line.get_child_count() >= 2, "%s: fila con texto y tecla" % path)
			if line.get_child_count() > 0:
				listed.append((line.get_child(0) as Label).text)
	check(listed.size() == 29, "%d controles" % listed.size())
	check(listed.has("Arrastrar tronco") and listed.has("Freno"), "controles: %s" % listed)
	_session.set_mode(SpikeSession.Mode.OBSERVING)
	await _wait(2)
	check(_texts().size() == 6 and _texts().has("Volver"), "al observar: %s" % _texts())
	await _finish()


func test_menu_saves_and_asks_before_loading() -> void:
	await _start()
	var menu: PauseMenu = _session.menu
	await _tap("pause_menu", false)
	(menu.get_node("%Save") as Button).pressed.emit()
	check(not tree.paused, "vuelve al juego")
	check((await _session.background_save_finished as SaveResult).ok and _session.saves.has_save("quick"), "guarda")
	_session.cargo.add(2, 100.0, 0.1)
	await _tap("pause_menu", false)
	(menu.get_node("%Load") as Button).pressed.emit()
	check(menu.visible and not _session.cargo.is_empty(), "antes de cargar pregunta")
	(menu.get_node("%Answers").get_child(0) as Button).pressed.emit()
	check(not menu.visible, "al confirmar se cierra")
	while _session.is_opening():
		await tree.process_frame
	check(not tree.paused and _session.cargo.is_empty(), "y carga")
	await _tap("pause_menu", false)
	(menu.get_node("%Quit") as Button).pressed.emit()
	check(menu.visible and menu.get_node("%Answers").get_child_count() == 3, "salir también pregunta")
	menu.close()
	await _finish()


func _texts() -> PackedStringArray:
	return (_session.hud.get_node("%Actions") as ActionList).get_texts()


func _shown(path: String) -> bool:
	return (_session.hud.get_node(path) as Control).visible


func _start() -> void:
	_clean()
	_session = SCENE.instantiate()
	# Nunca se toca la partida del jugador.
	_session.saves = SaveGameService.new(FOLDER)
	tree.root.add_child(_session)
	await _wait(60)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
	_clean()


func _clean() -> void:
	for file: String in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _tap(action: String, settle: bool = true) -> void:
	await TerrainFixture.wait_free(tree, _session)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await tree.process_frame
	if settle:
		await _wait(2)
	await TerrainFixture.wait_free(tree, _session)
