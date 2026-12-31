extends TestCase
## Los troncos tumbados se mueven hacia donde empuja el personaje; lo demás se coge.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")

var _session: SpikeSession
var _radius: float = ForestGenerator.TRUNK_RADIUS_M


## Rueda hasta un 10 % por encima de lo que se puede arrastrar, y más despacio cuanto más pesa.
func test_logs_roll_up_to_the_limit() -> void:
	await _start()
	var side := Basis(Vector3.BACK, PI * 0.5)
	var moved: Array[float] = []
	for mass: float in [40.0, 118.0, 124.0]:
		var wood: WoodLog = await _place(1.0, mass / WoodLog.get_mass_for(_radius, 1.0), side, _radius)
		moved.append(await _walk_into(wood))
	check(moved[0] > 3.0, "ligero: %.2f m" % moved[0])
	check(moved[1] > 1.5 and moved[1] < moved[0], "118 kg, que no se arrastran, ruedan: %.2f m" % moved[1])
	check(moved[2] < 0.5, "124 kg no: %.2f m" % moved[2])
	check(_session.hud.get_message().begins_with("Pesa demasiado para empujarlo"), _session.hud.get_message())
	await _finish()


## De pie sobre el corte no se mueve, pero se puede coger.
func test_what_cannot_roll_is_carried() -> void:
	await _start()
	var standing: WoodLog = await _place(1.5, 0.3, Basis.IDENTITY, 0.15)
	var moved: float = await _walk_into(standing)
	check(absf(moved) < 0.1, "de pie: %.2f m" % moved)
	check(_session.hud.get_message() == "Así no rueda. Cógelo para moverlo", _session.hud.get_message())
	check(_session.carrier.grab(), "se coge")
	_session.carrier.release()
	var along: WoodLog = await _place(1.0, 1.0, Basis(Vector3.RIGHT, PI * 0.5), _radius)
	check(LogPusher.get_rolling_direction(along, Vector3.FORWARD).is_zero_approx(), "de punta no rueda")
	check(LogPusher.get_rolling_direction(along, Vector3.RIGHT).x > 0.95, "de costado sí")
	along.stuck = true
	check(LogPusher.get_rolling_direction(along, Vector3.RIGHT).is_zero_approx(), "encajado tampoco")
	await _finish()


## La fuerza va hacia donde se anda y cuenta dónde se toca: por un extremo gira hacia ese
## lado y en oblicuo sale en oblicuo.
func test_the_push_follows_the_player() -> void:
	await _start()
	var side := Basis(Vector3.BACK, PI * 0.5)
	for end: float in [-1.0, 1.0]:
		var wood: WoodLog = await _place(1.0, 1.6, side, _radius)
		_session.player.place(Vector3(0.55 * end, _height(4.2), 4.2), 0.0)
		await _walk_into(wood, 90)
		var axis: Vector3 = wood.global_basis.y * signf(wood.global_basis.y.x)
		# El extremo empujado queda por delante, es decir, con Z menor.
		check(-axis.z * end > 0.3, "por el extremo %.0f gira: %.2f" % [end, -axis.z * end])
		wood = await _place(1.0, 1.6, side, _radius)
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, -0.6 * end)
		var from: Vector3 = Vector3(0.0, 0.0, 3.0 + _radius) - way * 0.9
		_session.player.place(Vector3(from.x, _height(from.z), from.z), -0.6 * end)
		var before: Vector3 = wood.global_position
		var ahead: float = await _walk_into(wood, 90)
		check(ahead > 0.3 and (wood.global_position.x - before.x) * end > 0.12,
				"oblicuo %.0f: %.2f al lado y %.2f adelante" % [end, wood.global_position.x - before.x, ahead])
	await _finish()


## De punta resbala: cuesta más y el límite es el de arrastrar.
func test_pushing_an_end_is_harder() -> void:
	await _start()
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	var light: WoodLog = await _place(1.0, 1.0, along, _radius)
	# Al caer rueda un poco: hay que ponerse justo detrás.
	_session.player.place(Vector3(light.global_position.x, _height(4.6), 4.6), 0.0)
	var slid: float = await _walk_into(light)
	light = await _place(1.0, 1.0, Basis(Vector3.BACK, PI * 0.5), _radius)
	var rolled: float = await _walk_into(light)
	check(slid > 0.5 and slid < rolled * 0.8, "de punta %.2f m, rodando %.2f m" % [slid, rolled])
	check_near(light.physics_material_override.friction, WoodLog.FRICTION, 1e-6, "al soltarlo roza como antes")
	var heavy: WoodLog = await _place(1.0, 116.0 / WoodLog.get_mass_for(_radius, 1.0), along, _radius)
	_session.player.place(Vector3(heavy.global_position.x, _height(5.2), 5.2), 0.0)
	slid = await _walk_into(heavy)
	check(slid < 0.3, "116 kg de punta no: %.2f m" % slid)
	await _finish()


## Al cambiar de rumbo sin soltar la tecla no se pierde: gira con el personaje y sigue delante.
func test_the_log_turns_with_the_player() -> void:
	await _start()
	var player: PlayerController = _session.player
	for rolls: bool in [true, false]:
		for turn: float in [PI * 0.5, -PI * 0.5]:
			for sudden: bool in [true, false]:
				var wood: WoodLog = await _place(1.0, 1.2, Basis(Vector3.BACK if rolls else Vector3.RIGHT, PI * 0.5), _radius)
				player.place(Vector3(wood.global_position.x, _height(4.6), 4.6), 0.0)
				Input.action_press("move_forward")
				await TerrainFixture.wait_ticks(tree, 60)
				var axis: Vector3 = wood.global_basis.y
				for i: int in 60:
					player.set_view(turn if sudden else turn * (i + 1) / 60.0, -0.4)
					await TerrainFixture.wait_ticks(tree, 1)
				await TerrainFixture.wait_ticks(tree, 60)
				var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn)
				var to_log: Vector3 = wood.global_position - player.global_position
				to_log.y = 0.0
				var label: String = "%s, %.0f°, %s" % ["rodando" if rolls else "de punta", rad_to_deg(turn), "de golpe" if sudden else "poco a poco"]
				check((_session.get_node("LogPusher") as LogPusher).is_pushing(), label + ": lo sigue empujando")
				check(to_log.normalized().dot(way) > 0.9 and to_log.length() < 1.3, label + ": va delante (%.2f a %.2f m)" % [to_log.normalized().dot(way), to_log.length()])
				check(absf(wood.global_basis.y.dot(axis.rotated(Vector3.UP, turn))) > 0.9, label + ": ha girado con él (%.2f)" % absf(wood.global_basis.y.dot(axis.rotated(Vector3.UP, turn))))
				Input.action_release("move_forward")
				await TerrainFixture.wait_ticks(tree, 20)
				check(not (_session.get_node("LogPusher") as LogPusher).is_pushing(), label + ": al parar se suelta")
	await _finish()


## Arrastrando, un giro rápido de la cámara no hace que se escape.
func test_a_held_log_survives_a_quick_turn() -> void:
	await _start()
	var player: PlayerController = _session.player
	for length: float in [0.8, 2.0]:
		var wood: WoodLog = await _place(1.0 if length < 1.0 else 0.8, length, Basis(Vector3.RIGHT, PI * 0.5), _radius)
		player.place(Vector3(wood.global_position.x, _height(3.9 + length * 0.5), 3.4 + length * 0.5), 0.0)
		check(_session.carrier.grab(), "lo coge")
		await TerrainFixture.wait_ticks(tree, 60)
		player.set_view(PI * 0.95, -0.4)
		await TerrainFixture.wait_ticks(tree, 180)
		check(_session.carrier.is_holding(), "%.1f m: no se suelta" % length)
		var way: Vector3 = Basis(Vector3.UP, PI * 0.95) * Vector3.FORWARD
		check(absf(wood.global_basis.y.dot(way)) > 0.9, "%.1f m: acaba donde mira" % length)
		_session.carrier.release()
	await _finish()


## Encima de un tronco se va a la velocidad de siempre: ni rueda con él ni sale lanzado.
func test_walking_on_a_log_does_not_speed_up() -> void:
	await _start()
	var player: PlayerController = _session.player
	for tree_scale: float in [1.0, 1.8]:
		for yaw: float in [0.0, 0.8]:
			for run: bool in [false, true]:
				var radius: float = _radius * tree_scale
				var wood: WoodLog = await _place(tree_scale, 2.0, Basis(Vector3.BACK, PI * 0.5), radius)
				player.place(wood.global_position + Vector3.UP * (radius + 0.03), yaw)
				await TerrainFixture.wait_ticks(tree, 20)
				check(player.position.y - _height(player.position.z) > radius, "está encima")
				var top: float = 0.0
				Input.action_press("move_forward")
				if run:
					Input.action_press("run")
				for i: int in 60:
					var last: Vector3 = player.position
					await TerrainFixture.wait_ticks(tree, 1)
					top = maxf(top, Vector2(player.position.x - last.x, player.position.z - last.z).length() * 60.0)
				Input.action_release("move_forward")
				Input.action_release("run")
				var usual: float = player.run_speed if run else player.walk_speed
				check(top > usual * 0.9 and top < usual * 1.5, "radio %.2f, giro %.1f: %.1f m/s de %.1f" % [radius, yaw, top, usual])
	await _finish()


## Tronco parado a los pies de una zona llana, con el personaje detrás.
func _place(tree_scale: float, length: float, basis: Basis, up: float) -> WoodLog:
	_session.terrain.timber.clear()
	var wood: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, tree_scale, length, false,
			Transform3D(basis, Vector3(0.0, _height(3.0) + up + 0.03, 3.0)))
	await TerrainFixture.wait_ticks(tree, 90)
	_session.player.place(Vector3(0.0, _height(4.6), 4.6), 0.0)
	await TerrainFixture.wait_ticks(tree, 10)
	return wood


## Lo que avanza el tronco al andar contra él esos pasos.
func _walk_into(wood: WoodLog, ticks: int = 180) -> float:
	var from: float = wood.global_position.z
	Input.action_press("move_forward")
	await TerrainFixture.wait_ticks(tree, ticks)
	Input.action_release("move_forward")
	await TerrainFixture.wait_ticks(tree, 20)
	return from - wood.global_position.z


func _height(z: float) -> float:
	return _session.terrain.service.get_surface_sample(Vector3(0.0, 0.0, z)).height


func _start() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await TerrainFixture.wait_ticks(tree, 30)
	_session.vehicle.move_to(Transform3D(Basis.IDENTITY, Vector3(8, 1, 8)), Vector3.ZERO, Vector3.ZERO)
	_session.exit_vehicle()


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
