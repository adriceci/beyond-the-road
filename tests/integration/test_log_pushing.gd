extends TestCase
## Los troncos sueltos ruedan al chocar con ellos de frente; lo que no rueda se coge.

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


## De pie sobre el corte o de punta no se mueve, pero se puede coger.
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


## Tronco parado a los pies de una zona llana, con el personaje detrás.
func _place(tree_scale: float, length: float, basis: Basis, up: float) -> WoodLog:
	_session.terrain.timber.clear()
	var wood: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, tree_scale, length, false,
			Transform3D(basis, Vector3(0.0, _height(3.0) + up + 0.03, 3.0)))
	await TerrainFixture.wait_ticks(tree, 90)
	_session.player.place(Vector3(0.0, _height(4.6), 4.6), 0.0)
	await TerrainFixture.wait_ticks(tree, 10)
	return wood


## Lo que avanza el tronco al andar contra él durante tres segundos.
func _walk_into(wood: WoodLog) -> float:
	var from: float = wood.global_position.z
	Input.action_press("move_forward")
	await TerrainFixture.wait_ticks(tree, 180)
	Input.action_release("move_forward")
	await TerrainFixture.wait_ticks(tree, 2)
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
