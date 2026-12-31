extends TestCase
## Mapa, brújula, minimapa, pantalla de inicio, opciones, teclas, mando, consejos y pintura.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const SETTINGS: String = "user://test_interface.cfg"

var _session: SpikeSession


func test_map_and_marker() -> void:
	await _open()
	var map: RegionMap = _session.region_map
	check(map.area.size == Vector2(80.0, 320.0), "abarca el valle: %s" % map.area)
	var screen: ExpeditionMap = _session.expedition_map
	await screen.open()
	check(tree.paused and map.is_complete and not _session.hud.visible, "se abre entero y para el juego")
	var spot := Vector2(3.0, -100.0)
	check(screen.view.to_world(screen.view.to_screen(spot)).is_equal_approx(spot), "ida y vuelta")
	screen.toggle_marker(screen.view.to_screen(spot))
	check(map.marker.distance_to(spot) < 0.1, "pone la marca")
	var before: Vector2 = screen.view.to_world(Vector2(200.0, 100.0))
	screen.zoom_at(Vector2(200.0, 100.0), 2.0)
	check(screen.view.to_world(Vector2(200.0, 100.0)).distance_to(before) < 0.01, "se acerca a lo señalado")
	screen.toggle_marker(screen.view.to_screen(spot))
	check(not map.marker.is_finite(), "y la quita")
	for kind: RegionMap.Mark in [RegionMap.Mark.MUD, RegionMap.Mark.DANGER]:
		screen.pen = kind
		screen.toggle_marker(screen.view.to_screen(Vector2(3.0 + kind * 10.0, -100.0)))
	check(map.marks.size() == 2 and int(map.marks[1].z) == RegionMap.Mark.DANGER and not map.marker.is_finite(), "varias, cada una de su clase")
	screen.toggle_marker(screen.view.to_screen(Vector2(13.0, -100.0)))
	check(map.marks.size() == 1 and int(map.marks[0].z) == RegionMap.Mark.DANGER, "un clic encima la quita")
	screen.close()
	check(not tree.paused, "sigue el juego")
	await _close()


## Empieza en blanco, se dibuja por donde se pasa y se guarda con la partida.
func test_map_is_drawn_while_exploring() -> void:
	await _open()
	var map: RegionMap = _session.region_map
	map.finish()
	var car: Vector3 = _session.vehicle.global_position
	check(map.is_seen(Vector2(car.x, car.z)) and not map.is_seen(Vector2(0.0, -150.0)), "solo lo de alrededor")
	var share: float = map.get_seen_share()
	check(share > 0.02 and share < 0.2, "al empezar, %.2f" % share)
	check(map._draw_seen().get_pixel(2, 50).r == 0.0, "lo demás, sin ver")
	var blank: Color = map.paper.get_image().get_pixel(5, 100)
	check(blank.is_equal_approx(Color8(roundi(Paper.SHEET.r8), roundi(Paper.SHEET.g8), roundi(Paper.SHEET.b8))), "y ahí se ve el papel: %s" % blank)
	check(map._image.get_size() == Vector2i(80, 320) * RegionMap.DETAIL, "cuatro puntos por metro")
	while map._next < map._pending.size():
		map._refine(50.0)
	map._show()
	check(map._pending.is_empty() and map._image.get_size() == Vector2i(map.texture.get_size()), "lo visto, con detalle")
	map.reveal(Vector2(0.0, -150.0), 20.0)
	check(map.is_seen(Vector2(0.0, -150.0)) and map.is_seen(Vector2(17.0, -150.0)) and not map.is_seen(Vector2(0.0, -174.0)), "se apunta un círculo")
	map.add_mark(Vector2(4.0, -40.0), RegionMap.Mark.MUD)
	map.marker = Vector2(1.0, -9.0)
	var state: Dictionary = WorldSnapshot.capture(_session)
	var before: PackedByteArray = map._draw_seen().get_data()
	map.restore({"all": true})
	check(is_equal_approx(map.get_seen_share(), 1.0) and map.marks.is_empty(), "una partida anterior lo tiene entero")
	check(WorldSnapshot.restore(_session, state).is_empty(), "se recupera")
	check(map._draw_seen().get_data() == before and map.marks.size() == 1 and map.marker == Vector2(1.0, -9.0), "igual que estaba")
	check(not RegionMap.is_valid({"seen": PackedByteArray(), "marks": PackedVector3Array([Vector3(0.0, 0.0, 9.0)]), "marker": Vector2.INF}), "una marca desconocida no vale")
	_session.portfolio.open()
	_session.portfolio.open_map()
	check(_session.expedition_map.visible and not _session.portfolio.visible and tree.paused, "se abre desde el portafolios")
	_session.expedition_map.close()
	await _close()


func test_compass_and_minimap() -> void:
	check(is_zero_approx(Compass.get_bearing(Vector2(0.0, -1.0))) and is_equal_approx(Compass.get_bearing(Vector2(1.0, 0.0)), PI * 0.5), "norte y este")
	await _open()
	_session.region_map.finish()
	await _wait(5)
	var compass: Compass = _session.hud.get_node("%Compass")
	var minimap: Minimap = _session.hud.get_node("%Minimap")
	check(compass.visible and compass.marks.size() == _session.places.size(), "una marca por sitio")
	compass.heading = 0.1
	check(absf(compass.get_x(0.1) - compass.size.x * 0.5) < 0.01 and is_nan(compass.get_x(PI)), "lo de delante, en el centro")
	check(minimap.visible, "conduciendo hay minimapa")
	var ahead: Vector3 = _session.vehicle.global_position - _session.vehicle.global_basis.z * 10.0
	var at: Vector2 = minimap.view.to_screen(Vector2(ahead.x, ahead.z))
	check(at.y < minimap.view.size.y * 0.5 - 5.0 and absf(at.x - minimap.view.size.x * 0.5) < 3.0, "el frente, arriba: %s" % at)
	_session.set_mode(SpikeSession.Mode.WALKING)
	await _wait(3)
	check(not minimap.visible and compass.visible, "a pie, solo la brújula")
	GameSettings.set_value("compass", false)
	await _wait(3)
	check(not compass.visible, "se puede quitar")
	await _close()


func test_title_screen() -> void:
	var saves := SaveGameService.new("user://test_title")
	for slot: String in SaveSlots.NAMES:
		DirAccess.remove_absolute(saves.get_path(slot))
	check(TitleScreen.find_free_slot(saves) == "valley", "la primera, libre")
	await tree.process_frame
	var title := TitleScreen.new()
	title.saves = saves
	tree.root.add_child(title)
	check(_get_texts(title).has("Nueva partida") and not _get_texts(title).has("Continuar"), "sin partidas no hay qué seguir")
	var picked: Array = []
	title.chosen.connect(func(slot: String, is_new: bool) -> void: picked.append([slot, is_new]))
	_press(title, "Nueva partida")
	check(picked == [["valley", true]], "empieza: %s" % [picked])
	saves.save("valley", {"a": 1})
	check(TitleScreen.find_free_slot(saves) == "valley_2", "no pisa la que hay")
	title._fill_menu()
	_press(title, "Continuar")
	check(picked[-1] == ["valley", false], "sigue la última")
	for slot: String in ["valley_2", "valley_3"]:
		saves.save(slot, {"a": 1})
	_press(title, "Nueva partida")
	check(picked.size() == 2 and _get_texts(title).has("Empezar de todas formas"), "llenas, pregunta")
	await TerrainFixture.free_nodes(tree, [title])


func test_options_are_kept() -> void:
	_use_test_settings()
	GameSettings.set_value("quality", GameSettings.Quality.LOW)
	GameSettings.set_value("scale", 0.7)
	check(GameSettings.save() == OK, "guarda")
	AudioSettings.save()
	GameSettings.load_saved()
	check(GameSettings.get_value("quality") == GameSettings.Quality.LOW and is_equal_approx(GameSettings.get_value("scale"), 0.7), "las recuerda")
	await _open(false)
	var sun: DirectionalLight3D = _session.get_node("Sun")
	check(is_equal_approx(sun.directional_shadow_max_distance, 25.0), "sombras cortas")
	_session.menu.open(false)
	var panel: OptionsPanel = _session.menu.get_node("%Settings")
	_session.menu._show_page(panel)
	check(panel.visible and panel.get_rows().size() == 7, "página de imagen")
	(panel.get_rows()[2].get_child(1) as Button).pressed.emit()
	check(GameSettings.get_value("quality") == GameSettings.Quality.HIGH and is_equal_approx(sun.directional_shadow_max_distance, 60.0), "cambia al momento")
	_session.menu.close()
	await _close()


func test_keys_and_pad() -> void:
	_use_test_settings()
	InputSetup.install()
	check(InputSetup.get_key("traction") == KEY_Z, "de fábrica")
	check(InputSetup.rebind("traction", KEY_T) == "", "libre")
	check(InputSetup.rebind("diff_lock", KEY_T) == "Tracción y reductora" and InputSetup.get_key("traction") == KEY_B, "si está cogida, se cambian")
	check(InputSetup.rebind("run", KEY_B) == "", "a pie no molesta a lo de conducir")
	InputSetup.save()
	InputSetup.install()
	check(InputSetup.get_key("diff_lock") == KEY_T, "se recuerda")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	check(button.is_action_pressed("interact"), "la X del mando sube al vehículo")
	check(InputSetup.notice(button) and InputSetup.using_pad, "se nota el mando")
	var glyph := InputGlyph.create("interact") as Label
	check(glyph.text == "X", "y se dibuja su botón: %s" % glyph.text)
	glyph.free()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	check(InputSetup.notice(key) and not InputSetup.using_pad, "vuelve al teclado")
	Input.action_press("gas", 0.5)
	check_near(InputSetup.get_throttle(), 0.5, 0.01, "gatillo a medias")
	Input.action_release("gas")
	InputSetup.reset()
	check(InputSetup.get_key("traction") == KEY_Z, "vuelve a las de fábrica")
	AudioSettings.path = "user://settings.cfg"


## El primer encargo enseña lo básico, por orden y solo esa vez.
func test_first_steps_are_guided() -> void:
	_use_test_settings()
	await _open(false)
	var tips: Tips = _session.hud.get_node("%Tips")
	var wanted: Callable = func(id: String) -> bool:
		var tip: Array = tips._get_tips()[id]
		return tip[2] and not tip[3]
	_session.set_mode(SpikeSession.Mode.WALKING)
	_session.player.place(Vector3(2.0, 0.6, 14.0), 0.0)
	await _wait(5)
	check(wanted.call("walk") and not wanted.call("gas"), "a pie, cómo andar")
	_session.contracts.accept(_session.contract_list[0])
	_session.set_mode(SpikeSession.Mode.DRIVING)
	await _wait(5)
	check(wanted.call("gas") and not wanted.call("walk"), "al subir, cómo conducir")
	var road: RegionGenerator = _session.terrain.generator
	var before: Vector2 = road.get_road_point(-126.0)
	_session.vehicle.reset_to(Vector3(before.x, road.get_height(before), before.y), 0.0)
	await _wait(5)
	check(wanted.call("trunk"), "el tronco")
	before = road.get_road_point(-166.0)
	_session.vehicle.reset_to(Vector3(before.x, road.get_height(before), before.y), 0.0)
	_session.vehicle.linear_velocity = Vector3(0.0, 0.0, -4.0)
	await _wait(2)
	check(wanted.call("mud") and not wanted.call("trunk"), "el barro")
	_session.vehicle.reset_to(_session.find_place("refuge").zone.global_position, 0.0)
	await _wait(10)
	check(wanted.call("arrive"), "la llegada")
	_session.contracts.collect(_session.contract_list[0])
	check(wanted.call("paid") and not wanted.call("arrive"), "y qué hacer con lo ganado")
	await _close()


func test_measures_and_recommends() -> void:
	var quick: Dictionary[int, float] = {GameSettings.Quality.HIGH: 5.0, GameSettings.Quality.MEDIUM: 4.0, GameSettings.Quality.LOW: 3.0}
	check(PerformanceTest.recommend(quick) == Vector2(GameSettings.Quality.HIGH, 1.0), "si va bien, alta")
	quick[GameSettings.Quality.HIGH] = 15.0
	check(PerformanceTest.recommend(quick) == Vector2(GameSettings.Quality.MEDIUM, 1.0), "justa no vale: media")
	quick.assign({GameSettings.Quality.HIGH: 60.0, GameSettings.Quality.MEDIUM: 40.0, GameSettings.Quality.LOW: 25.0})
	var slow: Vector2 = PerformanceTest.recommend(quick)
	check(slow.x == GameSettings.Quality.LOW and slow.y >= 0.5 and slow.y < 0.75, "si ni la baja llega, menos resolución: %s" % slow)
	_use_test_settings()
	await _open()
	GameSettings.set_value("quality", GameSettings.Quality.MEDIUM)
	_session.menu.open(true)
	await _session.menu.measure(0.1)
	check(_session.menu.visible and tree.paused, "vuelve al menú, en pausa")
	check(GameSettings.get_value("quality") == GameSettings.Quality.MEDIUM and GameSettings.is_on("vsync"), "sin cambiar nada")
	var panel: OptionsPanel = _session.menu.get_node("%Settings")
	(panel.find_child("Recommended", true, false) as Button).pressed.emit()
	check(GameSettings.get_value("quality") != GameSettings.Quality.MEDIUM or GameSettings.get_value("scale") <= 1.0, "se pone con un botón")
	GameSettings.set_value("grass", 0)
	_session.apply_options()
	check(tree.get_nodes_in_group(GameSettings.GRASS_GROUP).all(func(view: Node) -> bool: return not (view as GeometryInstance3D).visible), "sin hierba")
	GameSettings.set_value("grass", 2)
	_session.apply_options()
	check((tree.get_first_node_in_group(GameSettings.GRASS_GROUP) as GeometryInstance3D).visible, "y vuelve")
	_session.menu.close()
	await _close()
	_use_test_settings()


## Cerrar la ventana no pierde nada: queda en el guardado automático.
func test_closing_the_window_saves() -> void:
	await _open()
	check(not tree.auto_accept_quit, "la sesión decide cuándo se sale")
	var slot: String = _session.get_autosave_slot()
	DirAccess.remove_absolute(_session.saves.get_path(slot))
	_session.leave()
	check(not FileAccess.file_exists(_session.saves.get_path(slot)), "las pruebas no guardan solas")
	_session.autosave_enabled = true
	_session.contracts.money = 432
	_session.leave()
	check(not _session.is_saving() and _session.saves.has_save(slot), "guardado y escrito")
	_session.autosave_enabled = false
	_session.contracts.money = 0
	check(_session.load_game(slot).ok and _session.contracts.money == 432, "se recupera")
	await _close()
	check(tree.auto_accept_quit, "sin sesión se cierra como siempre")


func test_tips_and_paint() -> void:
	_use_test_settings()
	await _open(false)
	var tips: Tips = _session.hud.get_node("%Tips")
	await _wait(60)
	check(tips.current == "exit" and tips.visible, "primero, bajar: %s" % tips.current)
	_session.set_mode(SpikeSession.Mode.WALKING)
	await _wait(60)
	check((GameSettings.get_value("tips_seen") as String).contains("exit"), "hecho, no vuelve")
	_session.set_mode(SpikeSession.Mode.DRIVING)
	_session.vehicle.reset_to(_session.places[0].zone.global_position, 0.0)
	_session.set_mode(SpikeSession.Mode.WALKING)
	_session.player.place(_session.places[0].bench.global_position + Vector3(0.0, 0.0, 0.9), 0.0)
	await _wait(20)
	_session.contracts.money = 100
	check(_session.buy_paint("green") and not _session.buy_paint("blue"), "una mano y no llega para dos")
	var state: Dictionary = _session.vehicle.setup.to_dictionary()
	check(_session.vehicle._paint_material.albedo_color == VehicleSetup.COLORS["green"][1], "se ve verde")
	_session.vehicle.setup.paint("red")
	_session.vehicle.setup.restore(state)
	check(_session.vehicle.setup.color == "green", "se guarda")
	await _close()


func _use_test_settings() -> void:
	AudioSettings.path = SETTINGS
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.load_saved()


func _get_texts(node: Node) -> PackedStringArray:
	var texts := PackedStringArray()
	for button: Node in node.find_children("*", "Button", true, false):
		if (button as Button).is_visible_in_tree():
			texts.append((button as Button).text)
	return texts


func _press(node: Node, text: String) -> void:
	for button: Node in node.find_children("*", "Button", true, false):
		if (button as Button).text == text:
			(button as Button).pressed.emit()
			return


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _open(clean: bool = true) -> void:
	if clean:
		_use_test_settings()
	_session = VALLEY.instantiate()
	_session.saves = SaveGameService.new("user://test_interface")
	tree.root.add_child(_session)
	await _wait(5)


func _close() -> void:
	await TerrainFixture.free_nodes(tree, [_session])
	AudioSettings.path = "user://settings.cfg"
	GameSettings._values.clear()
