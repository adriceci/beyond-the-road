extends TestCase
## Fase E: cabrestante y planchas de tracción.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const WINCH_SLOT: int = 6
const PLANKS_SLOT: int = 7

var _session: SpikeSession


## E-05: contra un árbol se mueve el vehículo, aunque nadie lo conduzca.
func test_e05_winch_pulls_the_vehicle() -> void:
	await _start()
	var tree_ahead: Obstacle = _find_anchor()
	var point: Vector3 = _get_anchor_point(tree_ahead)
	check(_session.winch.attach(tree_ahead, null, point) == "", "se engancha")
	var before: float = _session.winch.get_length()
	var place: Vector3 = _session.vehicle.global_position
	await _wait(120)
	check(_session.vehicle.global_position.distance_to(place) < 0.1, "sin recoger no tira")
	Input.action_press("winch")
	await _wait(240)
	Input.action_release("winch")
	var pulled: float = before - _session.winch.get_length()
	check(pulled > 1.2 and pulled < 3.5, "recoge %.2f m en 4 s" % pulled)
	check(tree_ahead.is_standing_tree(), "el árbol aguanta")
	await _wait(60)
	check(_session.vehicle.linear_velocity.length() < 0.1, "al soltar el botón se queda parado: %s, freno %.0f, a %.1f m" % [
			_session.vehicle.linear_velocity, _session.vehicle.brake, _session.winch.get_length()])
	await _finish()


## E-06: saca el vehículo cargado de un barro del que no sale solo.
func test_e06_winch_gets_it_out_of_the_mud() -> void:
	await _start()
	_session.cargo.add(1, 500.0, 0.2)
	_session.set_physics_process(false)
	var vehicle: TestVehicleController = _session.vehicle
	_place_vehicle(Vector2(0.0, 1.0))
	# Las cuatro ruedas metidas en hoyos, como después de patinar un buen rato.
	for wheel: VehicleWheel in vehicle.wheels:
		var at := Vector2(wheel.global_position.x, wheel.global_position.z)
		for i: int in 3:
			_session.terrain.deformation.excavate(at, 0.5, 60.0)
	_place_vehicle(Vector2(0.0, 1.0))
	await _wait(60)
	var stuck: float = vehicle.position.z
	vehicle.throttle = 1.0
	await _wait(300)
	check(stuck - vehicle.position.z < 1.0, "no sale solo: avanza %.1f m" % (stuck - vehicle.position.z))
	vehicle.throttle = 0.0
	await _wait(30)
	var anchor: Obstacle = null
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		# Delante, más allá del barro y a tiro de cable.
		if obstacle.is_standing_tree() and obstacle.position.y < vehicle.position.z - 7.0 \
				and _session.winch.get_attach_problem(obstacle, null, _get_anchor_point(obstacle)).is_empty() \
				and (anchor == null or absf(obstacle.position.x) < absf(anchor.position.x)):
			anchor = obstacle
	check(anchor != null and _session.winch.attach(anchor, null, _get_anchor_point(anchor)) == "", "hay dónde enganchar")
	var start: float = vehicle.position.z
	_session.winch.reeling = true
	await _wait(600)
	check(start - vehicle.position.z > 3.0, "avanza %.1f m" % (start - vehicle.position.z))
	await _finish()


## E-07: un tronco suelto viene hacia el vehículo, y el vehículo se queda.
func test_e07_winch_drags_a_log() -> void:
	await _start()
	var place: Vector3 = _session.vehicle.global_position + Vector3(0.0, 0.3, -7.0)
	var wood: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.3, 2.6, false,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), place))
	await _wait(120)
	check(wood.mass > LogCarrier.MAX_MASS_KG, "a mano no se puede: %.0f kg" % wood.mass)
	var before: Vector3 = _session.vehicle.global_position
	check(_session.winch.attach(null, wood, wood.global_position) == "", "se engancha")
	var length: float = _session.winch.get_length()
	Input.action_press("winch")
	await _wait(300)
	Input.action_release("winch")
	check(length - _session.winch.get_length() > 1.5, "el tronco se acerca %.1f m" % (length - _session.winch.get_length()))
	check(_session.vehicle.global_position.distance_to(before) < 0.3, "el vehículo aguanta")
	_session.terrain.timber.cut(wood, wood.global_position)
	await _wait(3)
	check(not _session.winch.is_attached(), "al cortarlo se suelta")
	await _finish()


func test_winch_limits() -> void:
	await _start()
	var winch: Winch = _session.winch
	check(not winch.attach(null, null, Vector3.ZERO).is_empty(), "al aire no")
	var far: Obstacle = null
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		if obstacle.is_standing_tree() and obstacle.position.distance_to(Vector2(0.0, 11.0)) > 24.0:
			far = obstacle
	check(winch.attach(far, null, _get_anchor_point(far)).contains("20 m"), "ni lejos")
	var near: Obstacle = _find_anchor()
	winch.attach(near, null, _get_anchor_point(near))
	_session.terrain.timber.fell(near, Vector2.RIGHT)
	await _wait(3)
	check(not winch.is_attached(), "al talar el árbol se suelta")
	near = _find_anchor()
	winch.attach(near, null, _get_anchor_point(near))
	_session.respawn_vehicle()
	check(not winch.is_attached(), "al recolocar el vehículo también")
	await _finish()


## Como lo haría el jugador: con la herramienta en la mano y las teclas.
func test_hook_and_release_with_the_keys() -> void:
	await _start()
	await _tap("interact")
	var anchor: Obstacle = _find_anchor()
	var way: Vector2 = (Vector2(_session.vehicle.position.x, _session.vehicle.position.z) - anchor.position).normalized()
	await _stand(anchor.position + way * (anchor.radius + 1.3), -way)
	_session.tools.select(WINCH_SLOT)
	await _wait(5)
	for i: int in 20:
		var camera: Camera3D = _session.player.camera
		var wanted: Vector3 = _get_anchor_point(anchor) - camera.global_position
		var forward: Vector3 = -camera.global_basis.z
		_session.player.set_view(_session.player.get_view_yaw() - Vector2(forward.x, forward.z).angle_to(
				Vector2(wanted.x, wanted.z)), asin(wanted.normalized().y))
		await tree.physics_frame
	check(_session.tools.aimed_obstacle == anchor, "se señala el árbol")
	await _tap("use_tool")
	check(_session.winch.is_attached(), "un clic lo engancha")
	check(_texts().has("Recoger cable") and _texts().has("Soltar el cable"), "%s" % _texts())
	await _tap("drag_log")
	check(not _session.winch.is_attached() and not _session.carrier.is_holding(), "X lo suelta")
	await _finish()


## E-08: se ponen, no se pierden y se recogen.
func test_e08_planks_are_put_and_taken() -> void:
	await _start()
	await _tap("interact")
	await _stand(Vector2(0.0, 5.0), Vector2.UP)
	_session.tools.select(PLANKS_SLOT)
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(5)
	var planks: Planks = _session.terrain.planks
	await _tap("use_tool")
	check(planks.planks.size() == 1 and planks.get_left() == 1, "una puesta")
	check(_session.tools.aimed_plank == planks.planks[0], "queda señalada")
	await _stand(Vector2(1.5, 5.0), Vector2.UP)
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(5)
	await _tap("use_tool")
	check(planks.get_left() == 0, "las dos")
	await _stand(Vector2(-1.5, 5.0), Vector2.UP)
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(5)
	await _tap("use_tool")
	check(planks.planks.size() == 2, "no hay una tercera")
	var state: Dictionary = WorldSnapshot.capture(_session)
	planks.clear()
	check(WorldSnapshot.restore(_session, state).is_empty() and planks.planks.size() == 2, "se guardan")
	planks.pick_up(planks.planks[0])
	check(planks.get_left() == 1, "se recoge")
	await _finish()


## E-09: sobre las planchas las ruedas agarran y no hunden el suelo.
func test_e09_planks_help_in_the_mud() -> void:
	await _start()
	_session.set_physics_process(false)
	_session.cargo.add(1, 500.0, 0.2)
	var vehicle: TestVehicleController = _session.vehicle
	var speeds: Array[float] = []
	for with_planks: bool in [false, true]:
		_place_vehicle(Vector2(0.0, 1.5))
		for wheel: VehicleWheel in vehicle.wheels:
			if with_planks and not wheel.steers:
				_session.terrain.planks.put_down(Vector2(wheel.global_position.x, wheel.global_position.z), 0.0)
		await _wait(60)
		for wheel: VehicleWheel in vehicle.wheels:
			if not wheel.steers:
				check((wheel.pressed is Plank) == with_planks, "pisa la plancha: %s" % with_planks)
		vehicle.throttle = 1.0
		await _wait(30)
		speeds.append(vehicle.get_forward_speed())
		vehicle.throttle = 0.0
	check(speeds[1] > speeds[0] * 1.25, "arranca mejor: %.2f y %.2f m/s" % [speeds[0], speeds[1]])
	await _finish()


## Al cavar al lado bajan con el suelo.
func test_planks_follow_the_ground() -> void:
	await _start()
	var planks: Planks = _session.terrain.planks
	var plank: Plank = planks.put_down(Vector2(3.0, 8.0), 0.4)
	var before: float = plank.position.y
	for i: int in 4:
		_session.terrain.deformation.excavate(Vector2(3.0, 8.0), 1.0, 60.0)
	await _wait(3)
	check(plank.position.y < before - 0.02, "baja %.3f m" % (before - plank.position.y))
	var ground: float = _session.terrain.service.get_surface_sample(plank.position).height
	check(plank.position.y >= ground - 0.001, "sin quedar enterrada")
	check(not planks.get_place_problem(Vector2(3.0, 8.0), 0.0).is_empty(), "no se pone una encima de otra")
	await _finish()


func _find_anchor() -> Obstacle:
	var best: Obstacle = null
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		if obstacle.is_standing_tree() and obstacle.position.y < _session.vehicle.position.z - 5.0 \
				and _session.winch.get_attach_problem(obstacle, null, _get_anchor_point(obstacle)).is_empty() \
				and (best == null or absf(obstacle.position.x) < absf(best.position.x)):
			best = obstacle
	return best


func _get_anchor_point(obstacle: Obstacle) -> Vector3:
	return _session.terrain.get_obstacle_ground(obstacle) + Vector3.UP * 0.5


func _place_vehicle(at: Vector2) -> void:
	var ground := Vector3(at.x, 0.0, at.y)
	ground.y = _session.terrain.service.get_surface_sample(ground).height
	_session.vehicle.reset_to(ground, 0.0)
	_session.vehicle.brake = 0.0


func _stand(at: Vector2, way: Vector2) -> void:
	var ground := Vector3(at.x, 0.0, at.y)
	ground.y = _session.terrain.service.get_surface_sample(ground).height
	_session.player.place(ground, atan2(-way.x, -way.y))
	await _wait(10)


func _texts() -> PackedStringArray:
	return (_session.hud.get_node("%Actions") as ActionList).get_texts()


func _start() -> void:
	_session = SCENE.instantiate()
	_session.saves = SaveGameService.new("user://test_recovery")
	tree.root.add_child(_session)
	await _wait(60)


func _finish() -> void:
	Input.action_release("winch")
	_session.queue_free()
	await _wait(3)


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(3)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await _wait(3)
	await TerrainFixture.wait_free(tree, _session)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
