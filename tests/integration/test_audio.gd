extends TestCase
## Fase G, sonido: lo que se oye coincide con lo que pasa en el juego.

const SPIKE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession
var _audio: GameAudio


## S-03, S-04 y S-05: parado, calla; acelerando, ruge; patinando, manda el suelo.
func test_s05_driving() -> void:
	await _start(SPIKE)
	check(_audio.ground.mix.levels.is_empty() or _get_loudest() < 0.02, "parado no suena el suelo: %s" % _audio.ground.mix.levels)
	check(_is_playing("VehicleEngineIdle"), "suena el ralentí")
	_press("move_forward", true)
	await _wait(120)
	check(_audio.ground.mix.levels.size() > 0 and _get_loudest() > 0.05, "rodando sí: %s" % _audio.ground.mix.levels)
	check(_audio.vehicle.motor.rpm > 0.3, "suben las revoluciones: %.2f" % _audio.vehicle.motor.rpm)
	# Sin apenas adherencia: atascado.
	_press("move_forward", false)
	_session.vehicle.reset_to(Vector3(0.0, _ground(Vector2.ZERO), 0.0), 0.0)
	_session.vehicle.axis_lock_linear_x = true
	_session.vehicle.axis_lock_linear_z = true
	await _wait(60)
	_press("move_forward", true)
	await _wait(180)
	var gauge: WheelGauge = _session.hud.get_node("%WheelGauge")
	check(gauge.get_worst() == WheelGrip.Grip.SLIPPING, "la pantalla dice que patina")
	var slip: float = 0.0
	for sound: StringName in _audio.ground.mix.levels:
		if String(sound).begins_with("ground_slip"):
			slip += _audio.ground.get_level(sound)
	check(slip > 0.1, "y se oye: %.2f" % slip)
	check(_audio.vehicle.motor.gear == 0 and _audio.vehicle.motor.rpm > 0.45, "revolucionado y sin cambiar: %d, %.2f" % [_audio.vehicle.motor.gear, _audio.vehicle.motor.rpm])
	_press("move_forward", false)
	await _finish()


## S-06 y S-07: la pala suena seguida y para al soltar; lo imposible avisa una vez.
func test_s06_holding_a_tool() -> void:
	await _start(SPIKE)
	await _walk_out()
	_session.tools.select(1)
	_session.player.set_view(_session.player.get_view_yaw() + PI * 0.5, -0.9)
	await _wait(10)
	_audio.board.played.clear()
	_session.pack.capacity_kg = 1000.0
	_press("use_tool", true)
	await _wait(300)
	var digs: int = _count(_audio.board, "tool_dig")
	check(digs >= 9 and digs <= 11, "un golpe cada medio segundo: %d en 5 s" % digs)
	_press("use_tool", false)
	await _wait(7)
	check(_audio.tools._last == null and _audio.board._fading.is_empty(), "calla en 0,1 s")
	check(_count(_audio.interface.board, "ui_denied") == 0, "sin avisos")
	# Llena la mochila: ya no se puede.
	_session.pack.capacity_kg = _session.pack.get_total_mass()
	_session.shovel.capacity_kg = maxf(_session.shovel.get_total_mass(), 0.001)
	_press("use_tool", true)
	await _wait(120)
	check(_count(_audio.interface.board, "ui_denied") == 1, "un aviso por clic: %d" % _count(_audio.interface.board, "ui_denied"))
	_press("use_tool", false)
	await _finish()


## S-08: recolocar el mundo no suena a golpes.
func test_s08_loading_is_quiet() -> void:
	await _start(VALLEY)
	var state: Dictionary = WorldSnapshot.capture(_session)
	_session.vehicle.reset_to(_session.vehicle.global_position + Vector3(3.0, 1.0, 0.0), 0.4)
	await _wait(60)
	_audio.board.played.clear()
	_audio.interface.board.played.clear()
	_session.contracts.money = 500
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	await _wait(30)
	_session.respawn_vehicle()
	await _wait(30)
	var heard: Array[StringName] = _audio.board.played.filter(func(sound: StringName) -> bool:
		return not String(sound).begins_with("ambience"))
	check(heard.all(func(sound: StringName) -> bool: return sound == &"vehicle_spring" or sound == &"vehicle_bump") \
			and heard.size() <= 2, "como mucho, asentarse al caer: %s" % str(heard))
	check(_audio.interface.board.played.is_empty(), "ni a dinero: %s" % str(_audio.interface.board.played))
	await _finish()


## S-09: en pausa solo suena la interfaz.
func test_s09_pause() -> void:
	await _start(SPIKE)
	await _tap("pause_menu")
	check(_session.menu.visible and not _audio.board.can_process() and not _audio.vehicle.can_process(), "lo demás se para")
	check(_audio.interface.board.can_process(), "la interfaz sigue")
	_audio.interface.board.played.clear()
	(_session.menu.get_node("%ShowSound") as Button).pressed.emit()
	await _wait(3)
	var volumes: VBoxContainer = _session.menu.get_node("%Volumes")
	check(volumes.is_visible_in_tree() and volumes.get_child_count() == 4, "cuatro volúmenes")
	check(_count(_audio.interface.board, "ui_") >= 1, "y suena al moverse")
	await _tap("pause_menu")
	check(not tree.paused and _audio.board.can_process(), "vuelve")
	await _finish()


## S-11: con audio y sin él, el mundo queda exactamente igual.
func test_s11_audio_only_listens() -> void:
	var digests: Array[String] = []
	# La primera sesión de un proceso no sirve: la física aún se está preparando.
	for listening: bool in [false, true, false]:
		_session = SPIKE.instantiate()
		_session.saves = SaveGameService.new("user://test_audio")
		if not listening:
			_session.get_node("Audio").free()
		tree.root.add_child(_session)
		await _wait(60)
		_press("move_forward", true)
		await _wait(240)
		_press("move_forward", false)
		await _wait(60)
		_session.wheel_deformation.flush()
		digests.append(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) + str(_session.vehicle.global_transform))
		await _finish()
	check(digests[1] == digests[2], "mismo mundo")


## S-13: voces y coste por paso, conduciendo por el valle.
func test_s13_limits() -> void:
	await _start(VALLEY)
	_press("move_forward", true)
	var total: float = 0.0
	var voices: int = 0
	for i: int in 300:
		await _wait(1)
		total += _audio.last_ms
		voices = maxi(voices, _audio.count_voices())
	_press("move_forward", false)
	print("  audio: %.3f ms por paso, %d voces" % [total / 300.0, voices])
	check(total / 300.0 < 0.3, "cuesta %.3f ms" % (total / 300.0))
	check(voices <= 32, "%d voces" % voices)
	await _finish()


## Talar: crujido y golpe. Y los pájaros callan con la motosierra.
func test_tree_sounds() -> void:
	await _start(SPIKE)
	var tree_found: Obstacle = null
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		if obstacle.is_standing_tree():
			tree_found = obstacle
			break
	_audio.board.played.clear()
	_session.terrain.timber.fell(tree_found, Vector2(1.0, 0.0))
	await _wait(240)
	check(_count(_audio.board, "wood_crack") == 1, "cruje")
	check(_count(_audio.board, "wood_fall") >= 1, "golpea el suelo: %s" % str(_audio.board.played))
	await _finish()


## Pasos: uno cada 0,9 m, según el suelo. Y el motor se apaga al bajar.
func test_steps_and_engine() -> void:
	await _start(SPIKE)
	await _walk_out()
	check(_audio.board.played.has(&"vehicle_engine_stop") and _audio.board.played.has(&"vehicle_door"), "al bajar se apaga")
	await _wait(60)
	check(not _is_playing("VehicleEngineIdle"), "no queda al ralentí")
	_audio.board.played.clear()
	var from: Vector3 = _session.player.global_position
	_press("move_back", true)
	await _wait(180)
	_press("move_back", false)
	var walked: float = _session.player.global_position.distance_to(from)
	var steps: int = _count(_audio.board, "player_step")
	check(walked > 3.0 and absf(steps - walked / 0.9) <= 1.5, "%d pasos en %.1f m" % [steps, walked])
	await _finish()


## Cobrar suena a dinero y a música; llegar al refugio, solo la primera vez.
func test_contract_sounds() -> void:
	await _start(VALLEY)
	var heard: Array[StringName] = _audio.interface.board.played
	var refuge: Place = _session.places[1]
	var contract: ContractDefinition = null
	for item: ContractDefinition in _session.contract_list:
		if item.destination == refuge.place_id and item.level == 0:
			contract = item
	_session.contracts.accept(contract)
	await _wait(3)
	check(heard.has(&"ui_accepted"), "aceptado: %s" % str(heard))
	_session.set_physics_process(false)
	for i: int in 2:
		var at: Vector3 = refuge.zone.global_position
		_session.vehicle.reset_to(at, 0.0)
		await _wait(20)
		_session.vehicle.reset_to(at + Vector3(0.0, 0.0, 25.0), 0.0)
		await _wait(20)
	check(_count(_audio.interface.board, "music_arrival") == 1, "una sola llegada")
	_session.contracts.money += 100
	await _wait(3)
	check(heard.has(&"ui_money") and not heard.has(&"music_paid"), "una venta suena a dinero, sin música")
	_session.contracts.active.erase(contract)
	_session.contracts.money += 100
	await _wait(3)
	check(heard.has(&"music_paid"), "un encargo cobrado, con música")
	await _finish()


func _get_loudest() -> float:
	var best: float = 0.0
	for sound: StringName in _audio.ground.mix.levels:
		best = maxf(best, _audio.ground.get_level(sound))
	return best


func _count(board: SoundBoard, start: String) -> int:
	return board.played.filter(func(sound: StringName) -> bool: return String(sound).begins_with(start)).size()


func _is_playing(loop: String) -> bool:
	return (_audio.vehicle.get_node(loop) as SoundLoop).playing


func _ground(at: Vector2) -> float:
	return _session.terrain.service.get_surface_sample(Vector3(at.x, 0.0, at.y)).height


func _walk_out() -> void:
	await _tap("interact")
	await _wait(90)
	check(_session.mode == SpikeSession.Mode.WALKING, "a pie")


func _start(scene: PackedScene) -> void:
	_session = scene.instantiate()
	_session.saves = SaveGameService.new("user://test_audio")
	tree.root.add_child(_session)
	await _wait(60)
	_audio = _session.get_node("Audio")


func _finish() -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	_press(action, true)
	await _wait(3)
	_press(action, false)
	await _wait(3)
	await TerrainFixture.wait_free(tree, _session)


func _press(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
