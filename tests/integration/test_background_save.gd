extends TestCase
## Fase D, etapa D3: guardar sin detener el juego y cargar con la pantalla de carga delante.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const SLOT: String = "game"

var _session: SpikeSession
var _folder: String = "user://test_background_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


## Lo que cambia mientras se escribe no entra en la partida.
func test_save_keeps_the_moment_it_was_asked() -> void:
	await _start()
	_dig(Vector2(3, 8))
	var before: String = _digest()
	_session.save_in_background(SLOT)
	check(_session.is_saving(), "no espera a terminar")
	_dig(Vector2(3, 5.5))
	check(_digest() != before, "el juego sigue y el mundo cambia")
	check((await _wait_for_save()).ok, "se guarda")
	check(_session.load_game(SLOT).ok and _digest() == before, "vuelve al momento en que se pidió")
	await _finish()


## Pedirlo dos veces seguidas guarda también lo último.
func test_second_save_waits_for_the_first() -> void:
	await _start()
	_session.save_in_background(SLOT)
	_dig(Vector2(3, 8))
	_session.save_in_background(SLOT)
	check((await _wait_for_save()).ok, "se guarda")
	var last: String = _digest()
	_dig(Vector2(3, 5.5))
	check(_session.load_game(SLOT).ok and _digest() == last, "queda la segunda")
	await _finish()


## D-11: cerrar a mitad deja una partida entera, y si no se puede escribir queda la anterior.
func test_d11_interrupted_save_leaves_a_good_one() -> void:
	await _start()
	_session.save_in_background(SLOT)
	await TerrainFixture.free_nodes(tree, [_session])
	check(SaveGameService.new(_folder).load_slot(SLOT).ok, "al cerrar termina de escribirse")
	await _start(false)
	var first: String = _digest()
	_dig(Vector2(3, 8))
	# Una carpeta con el nombre del archivo temporal impide escribirlo.
	var blocker: String = _folder.path_join(SLOT + ".tmp")
	DirAccess.make_dir_absolute(blocker)
	_session.save_in_background(SLOT)
	check(not (await _wait_for_save()).ok, "avisa de que no se ha podido")
	DirAccess.remove_absolute(blocker)
	check(_session.load_game(SLOT).ok and _digest() == first, "la anterior sigue bien")
	await _finish()


func test_open_game_restores_everything() -> void:
	await _start()
	_dig(Vector2(3, 8))
	_session.cargo.add(2, 100.0, 0.1)
	_session.exit_vehicle()
	await TerrainFixture.wait_ticks(tree, 5)
	var saved: String = _digest()
	var place: Vector3 = _session.player.global_position
	check(_session.save_game(SLOT).ok, "guardar")
	_dig(Vector2(3, 5.5))
	_session.cargo.restore({"mass": {}, "moisture": {}})
	_session.set_mode(SpikeSession.Mode.DRIVING)
	_session.open_game(SLOT)
	check(tree.paused and _session.is_opening(), "el juego se detiene")
	await _wait_for_open()
	check(not tree.paused, "el juego sigue")
	check(_digest() == saved, "mismo terreno, carga y bosque")
	check(_session.mode == SpikeSession.Mode.WALKING, "a pie")
	check(_session.player.global_position.distance_to(place) < 0.2, "en el mismo sitio")
	var problems: PackedStringArray = TerrainFixture.find_mismatches(_session.terrain, 200, 0.02)
	check(problems.is_empty(), "malla y colisión iguales: %s" % " ".join(problems))
	await _finish()


func test_open_game_failure_changes_nothing() -> void:
	await _start()
	_session.open_game(SLOT)
	check(not tree.paused and not _session.is_opening(), "sin partida no se detiene")
	check(_session.save_game(SLOT).ok, "guardar")
	var file: FileAccess = FileAccess.open(_session.saves.get_path(SLOT), FileAccess.WRITE)
	file.store_string("nada")
	file.close()
	_dig(Vector2(3, 8))
	var before: String = _digest()
	_session.open_game(SLOT)
	await _wait_for_open()
	check(not tree.paused and _digest() == before, "una partida dañada no cambia el mundo")
	await _finish()


## Construir el mundo por partes, como al arrancar, da lo mismo que de una vez.
func test_world_built_ahead_is_the_same() -> void:
	await _start()
	var expected: String = _digest()
	await TerrainFixture.free_nodes(tree, [_session])
	_session = SCENE.instantiate()
	var parts: Array[float] = [0.0]
	var backwards: Array[bool] = [false]
	await (_session.get_node("Terrain") as TerrainWorld).build_ahead(tree, func(part: float) -> void:
		backwards[0] = backwards[0] or part < parts[0] or part > 1.0
		parts[0] = part)
	check(not backwards[0] and parts[0] > 0.9, "el avance crece hasta el final: %.2f" % parts[0])
	tree.root.add_child(_session)
	# Los mismos que en _start: las ruedas asientan el suelo al empezar.
	await TerrainFixture.wait_ticks(tree, 30)
	check(_digest() == expected, "mismo mundo")
	check(_session.terrain._generated.is_empty(), "no se guarda dos veces en memoria")
	var problems: PackedStringArray = TerrainFixture.find_mismatches(_session.terrain, 200, 0.02)
	check(problems.is_empty(), "malla y colisión iguales: %s" % " ".join(problems))
	await _finish()


## Cerrar el juego a media carga no deja hilos trabajando sobre algo ya liberado.
func test_closing_while_loading() -> void:
	var start: GameStart = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	start.asks = false
	tree.root.add_child(start)
	for i: int in 8:
		await tree.process_frame
	await TerrainFixture.free_nodes(tree, [start])
	check(tree.root.find_children("*", "SpikeSession", true, false).is_empty(), "no queda nada")


func _dig(point: Vector2) -> void:
	check(_session.terrain.materials.extract(point, 0.6, 30.0, _session.cargo).ok, "excavar")


func _digest() -> String:
	return WorldSnapshot.get_digest(WorldSnapshot.capture(_session))


func _wait_for_save() -> SaveResult:
	return await _session.background_save_finished


func _wait_for_open() -> void:
	while _session.is_opening():
		await tree.process_frame


func _start(clean: bool = true) -> void:
	if clean:
		_clean()
	_session = SCENE.instantiate()
	# Nunca se toca la partida del jugador.
	_session.saves = SaveGameService.new(_folder)
	tree.root.add_child(_session)
	await TerrainFixture.wait_ticks(tree, 30)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
	_clean()


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(_folder):
		return
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
