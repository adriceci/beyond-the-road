extends TestCase
## Piedras pequeñas: las del camino, las que saltan al picar una roca y lo que se hunde
## bajo las ruedas.

const SCENE: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession
var _tries: int = 0


## Están en el camino, fuera del barro, y siempre en el mismo sitio.
func test_road_stones_are_always_the_same() -> void:
	await _start()
	var stones: Stones = _session.terrain.stones
	var generator: RegionGenerator = _session.terrain.generator
	check(stones.stones.size() > 200, "%d piedras" % stones.stones.size())
	var places := PackedVector3Array()
	for stone: Stone in stones.stones:
		places.append(stone.position)
		var at := Vector2(stone.position.x, stone.position.z)
		check(not generator.is_muddy(at) and at.distance_to(generator.get_road_point(at.y)) < generator.lane_width,
				"en el camino: %s" % at)
		for place: Place in _session.places:
			check(not place.is_in_zone(stone.position), "fuera de la zona de %s" % place.place_id)
	_session.terrain.reset_forest()
	check(stones.stones.size() == places.size() and stones.stones[-1].position.is_equal_approx(places[-1]), "iguales")
	await _finish()


## A más peso, más se hunde y más tierra aparta. La masa total no cambia.
func test_weight_sinks_stones_and_logs() -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	terrain.stones.clear()
	var total: float = terrain.materials.get_total_mass()
	var side := Basis(Vector3.BACK, PI * 0.5)
	for what: String in ["piedra", "tronco", "disco"]:
		var sunk: Array[float] = []
		var rims: Array[float] = []
		for load_n: float in [2700.0, 3900.0]:
			# Cada uno en un sitio sin tocar, separados a lo largo del camino.
			var at := Vector3(0.0, 0.0, 9.0 - 2.5 * _tries)
			_tries += 1
			at.y = _height(at)
			var body: Node3D
			match what:
				"piedra":
					body = terrain.stones.add(at, 0.4, 0.0)
				"tronco":
					body = terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.0, 2.0, false,
							Transform3D(side, at + Vector3.UP * ForestGenerator.TRUNK_RADIUS_M))
				"disco":
					body = terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.4, 0.2, false,
							Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1))
			if body is WoodLog:
				(body as WoodLog).stuck = true
			var beside: Vector3 = at + Vector3(0.0, 0.0, 0.4)
			var before: float = _height(beside)
			var start: float = body.position.y
			for i: int in 12:
				terrain.press.press(body, at, load_n, 0.5)
			sunk.append(start - body.position.y)
			rims.append(_height(beside) - before)
		check(sunk[0] > 0.02 and sunk[1] > sunk[0] * 1.2, "%s: se hunde %.3f y %.3f m" % [what, sunk[0], sunk[1]])
		check(rims[1] > rims[0] and rims[0] > 0.0, "%s: aparta %.3f y %.3f m" % [what, rims[0], rims[1]])
	check_near(terrain.materials.get_total_mass(), total, 1e-3, "masa total")
	await _finish()




## Conduciendo de verdad, y con un tronco suelto que cae a su hueco.
func test_driving_over_sinks() -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	terrain.stones.clear()
	_session.set_physics_process(false)
	var stones: Array[Stone] = []
	for x: float in [-0.7, 0.7]:
		stones.append(terrain.stones.add(Vector3(x, _height(Vector3(x, 0, 3)), 3.0), 0.36, 0.0))
	var radius: float = ForestGenerator.TRUNK_RADIUS_M
	var wood: WoodLog = terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.0, 2.4, false, Transform3D(
			Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, _height(Vector3.ZERO) + radius + 0.02, 0.0)))
	await _wait(60)
	var before: Array[float] = [stones[0].position.y, stones[1].position.y, wood.position.y]
	var vehicle: TestVehicleController = _session.vehicle
	for i: int in 420:
		vehicle.throttle = 0.5 if vehicle.get_forward_speed() < 3.0 else 0.0
		vehicle.steering = clampf(-vehicle.position.x * 2.0 - vehicle.linear_velocity.x, -1.0, 1.0)
		await _wait(1)
		if vehicle.position.z < -3.0:
			break
	check(vehicle.position.z < -3.0, "pasa por encima: z %.1f" % vehicle.position.z)
	check(stones[0].position.y < before[0] - 0.01 or stones[1].position.y < before[1] - 0.01, "piedra")
	check(wood.position.y < before[2] - 0.01, "tronco: %.3f m" % (before[2] - wood.position.y))
	# Si lo pisado desaparece antes de hundirse, no pasa nada.
	var wheel: VehicleWheel = vehicle.wheels[0]
	var stone: Stone = terrain.stones.add(wheel.contact_point, 0.3, 0.0)
	_session.wheel_deformation._pressed[stone.get_instance_id()] = [0.5, wheel.contact_point]
	terrain.stones.remove(stone)
	await _wait(2)
	_session.wheel_deformation.flush()
	check(_session.wheel_deformation._pressed.is_empty(), "no se queda atascado")
	await _finish()


## Lo picado salta como piedras con su misma masa. Al acabar, todo es grava.
func test_chips_become_gravel() -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	var rock: Obstacle = null
	for obstacle: Obstacle in terrain.obstacles.obstacles:
		if not obstacle.is_tree() and rock == null:
			rock = obstacle
	var service: TerrainService = terrain.service
	var gravel: float = service.get_total_mass(ToolController.RUBBLE_ID)
	var others: int = terrain.stones.stones.size()
	var point: Vector3 = terrain.get_obstacle_ground(rock) + Vector3(0.4, 0.3, 0.0)
	for i: int in 10:
		terrain.hit_rock(rock, point, 0.2, 0.05, ToolController.RUBBLE_ID)
	var chips: Array[Stone] = terrain.stones.get_chips(rock)
	var mass: float = 0.0
	for stone: Stone in chips:
		mass += stone.get_mass()
	check(chips.size() >= 5, "%d piedras" % chips.size())
	check(absf(mass - rock.get_rock_mass() * 0.5) < Stones.MIN_CHIP_KG, "la mitad de la roca: %.1f kg" % mass)
	check(service.get_total_mass(ToolController.RUBBLE_ID) == gravel, "aún no hay grava")
	# D-09: se guardan a medias.
	var state: Dictionary = WorldSnapshot.capture(_session)
	terrain.stones.clear()
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(terrain.stones.get_chips(rock).size() == chips.size(), "siguen siendo de su roca")
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == WorldSnapshot.get_digest(state), "igual")
	for i: int in 10:
		terrain.hit_rock(rock, point, 0.2, 0.05, ToolController.RUBBLE_ID)
	check(rock.state == Obstacle.State.GONE and terrain.stones.stones.size() == others, "no queda ninguna")
	check_near(service.get_total_mass(ToolController.RUBBLE_ID) - gravel, rock.get_rock_mass(), 0.01, "todo es grava")
	await _finish()


## Una piedra del camino se rompe con el pico, cae si se cava y queda enterrada si se cubre.
func test_stones_follow_the_ground() -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	terrain.stones.clear()
	var at := Vector3(0.0, 0.0, -2.0)
	at.y = _height(at)
	var stone: Stone = terrain.stones.add(at, 0.3, 0.0)
	check(terrain.deformation.deposit(Vector2(0, -2), 0.6, 150.0, 2, 0.1).ok, "cubrir")
	terrain.refresh()
	check(stone.position.y == at.y and _height(at) > at.y + 0.15, "enterrada")
	terrain.stones.clear()
	var road: Vector2 = terrain.generator.get_road_point(-8.0)
	at = Vector3(road.x, _height(Vector3(road.x, 0.0, -8.0)), -8.0)
	stone = terrain.stones.add(at, 0.3, 0.0)
	for i: int in 5:
		check(terrain.deformation.excavate(road, 0.6, 30.0).ok, "cavar")
	terrain.refresh()
	check(stone.position.y < at.y - 0.03, "cae al cavar: %.3f m" % (at.y - stone.position.y))
	var gravel: float = terrain.service.get_total_mass(2)
	var mass: float = stone.get_mass()
	check(terrain.break_stone(stone, 2).ok and terrain.stones.stones.is_empty(), "rota")
	check_near(terrain.service.get_total_mass(2) - gravel, mass, 0.01, "su masa en grava")
	# Con el pico de verdad.
	stone = terrain.stones.add(Vector3(0.0, _height(Vector3(0, 0, -5)), -5.0), 0.3, 0.0)
	_session.set_mode(SpikeSession.Mode.WALKING)
	_session.player.place(Vector3(0.0, _height(Vector3(0, 0, -3.6)), -3.6), 0.0)
	_session.player.set_view(0.0, -0.9)
	_session.tools.select(5)
	await _wait(10)
	check(_session.tools.aimed_stone == stone, "elegida")
	Input.action_press("use_tool")
	await _wait(150)
	Input.action_release("use_tool")
	check(terrain.stones.stones.is_empty(), "se rompe con el pico")
	await _finish()


## Las partidas anteriores a la versión 11 reciben las piedras del principio.
func test_old_saves_get_stones() -> void:
	await _start()
	var count: int = _session.terrain.stones.stones.size()
	var state: Dictionary = WorldSnapshot.capture(_session)
	state["forest"].erase("stones")
	_session.terrain.stones.clear()
	check(SaveVersionMigrator.migrate(state, 10).is_empty() and WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(_session.terrain.stones.stones.size() == count, "con sus piedras")
	state["forest"]["stones"] = [{"position": Vector3(NAN, 0, 0), "size": 0.3, "yaw": 0.0, "source": Vector2.INF}]
	check(not WorldSnapshot.restore(_session, state).is_empty(), "una piedra no válida no se carga")
	await _finish()


func _height(point: Vector3) -> float:
	return _session.terrain.service.get_surface_sample(point).height


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _start() -> void:
	_tries = 0
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await _wait(20)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
