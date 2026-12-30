extends TestCase
## Fase C: talar con la motosierra.

const SPIKE: String = "res://scenes/spike/terrain_spike.tscn"

var _session: SpikeSession


## C-01 a través de la herramienta: el árbol cae lejos del jugador y queda un tocón.
func test_c01_chainsaw_fells_the_tree_in_front() -> void:
	await _open()
	var trunk: Obstacle = _find_tree_with_room()
	await _stand_facing(trunk.position, 1.4)
	_session.tools.select(4)
	await TerrainFixture.wait_ticks(tree, 3)
	check(_session.tools.aimed_obstacle == trunk, "apunta al árbol")
	_session.tools.start_use()
	await TerrainFixture.wait_ticks(tree, 190)
	check(trunk.state == Obstacle.State.STUMP, "queda un tocón")
	var timber: Timber = _session.terrain.timber
	check(timber.logs.size() == 1, "hay un tronco")
	await _wait_until_still(timber.logs[0])
	var away := Vector2(timber.logs[0].position.x, timber.logs[0].position.z) - trunk.position
	var feet := Vector2(_session.player.position.x, _session.player.position.z)
	check(away.dot(trunk.position - feet) > 0.0, "cae hacia el otro lado")
	check(absf(timber.logs[0].global_basis.y.y) < 0.4, "queda tumbado")
	check(_session.terrain.deformation.get_place_problem(trunk.position, 0.5).contains("tocón")
			or _session.terrain.deformation.get_place_problem(trunk.position, 0.5).contains("tronco"),
			"el tocón protege el suelo")
	await _close()


## C-01: el vehículo pasa por encima del tocón.
func test_c01_vehicle_drives_over_a_stump() -> void:
	for x: float in [0.0, -0.7]:
		var world: TerrainWorld = await _spawn_with_tree(Vector2(x, 0))
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 5))
		world.obstacles.obstacles[0].state = Obstacle.State.STUMP
		world.settle_forest()
		vehicle.throttle = 0.6
		var ticks: int = 0
		while ticks < 420 and vehicle.position.z > -4.0:
			await tree.physics_frame
			ticks += 1
		check(vehicle.position.z <= -4.0, "tocón en x = %.1f: z = %.2f" % [x, vehicle.position.z])
		await TerrainFixture.free_nodes(tree, [vehicle, world])


## C-02, repartida para poder ejecutarla en paralelo.
func test_c02_every_tree_comes_to_rest_a() -> void:
	await _fell_all(0)


func test_c02_every_tree_comes_to_rest_b() -> void:
	await _fell_all(1)


func test_c02_every_tree_comes_to_rest_c() -> void:
	await _fell_all(2)


func test_c02_every_tree_comes_to_rest_d() -> void:
	await _fell_all(3)


func _fell_all(first: int) -> void:
	await _open()
	var world: TerrainWorld = _session.terrain
	var count: int = 0
	for obstacle: Obstacle in world.obstacles.obstacles:
		if not obstacle.is_tree() or obstacle.index % 4 != first:
			continue
		count += 1
		var fallen: WoodLog = world.timber.fell(obstacle, Vector2.RIGHT.rotated(obstacle.index * 1.7))
		var ticks: int = 0
		while ticks < 360 and not fallen.sleeping:
			await tree.physics_frame
			ticks += 1
		check(fallen.sleeping, "%s sigue moviéndose" % obstacle.position)
		var surface: SurfaceSample = world.service.get_surface_sample(fallen.position)
		check(surface != null and fallen.position.y > surface.height - 0.05,
				"%s se queda sobre el suelo" % obstacle.position)
		world.timber.clear()
		obstacle.state = Obstacle.State.INTACT
		world.settle_forest()
	check(count > 30, "se han talado %d" % count)
	await _close()


## C-06: en el camino, que tiene pendiente, un tronco no se va rodando.
func test_c06_logs_stay_where_they_fall() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	var ground: float = _session.terrain.service.get_surface_sample(Vector3(0, 0, 5)).height
	var wood: WoodLog = timber.add_log(Obstacle.Kind.SLIM_FIR, 1.0, 1.2, false,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.2, 5)))
	await _wait_until_still(wood)
	check(wood.sleeping, "se para")
	var place: Vector3 = wood.position
	check(Vector2(place.x, place.z - 5.0).length() < 0.6, "cerca de donde cayó: %s" % place)
	await TerrainFixture.wait_ticks(tree, 300)
	check(wood.position.distance_to(place) < 0.02, "no se mueve solo")
	await _close()


## C-09: ninguna operación cambia el suelo bajo un tronco.
func test_c09_ground_under_logs_is_protected() -> void:
	await _open()
	var world: TerrainWorld = _session.terrain
	var ground: float = world.service.get_surface_sample(Vector3(0, 0, 5)).height
	var wood: WoodLog = world.timber.add_log(Obstacle.Kind.SLIM_FIR, 1.0, 1.2, false,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.16, 5)))
	await _wait_until_still(wood)
	var place := Vector2(wood.position.x, wood.position.z)
	var mass: float = world.service.get_total_mass()
	for result: MutationResult in [world.deformation.excavate(place, 0.5, 10.0),
			world.deformation.deposit(place, 0.5, 10.0, 1, 0.1), world.deformation.level(place, 0.5, 0.5),
			world.deformation.compact(place, 0.5, 0.5)]:
		check(not result.ok and result.error.contains("tronco"), "se rechaza: %s" % result.error)
	check_near(world.service.get_total_mass(), mass, 1e-6, "la masa no cambia")
	await _close()


## C-04 y C-03: los trozos suman lo mismo, y un árbol apoyado baja al volver a cortarlo.
func test_c04_cutting_keeps_length_and_mass() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	var ground: float = _session.terrain.service.get_surface_sample(Vector3(0, 0, 5)).height
	var whole: WoodLog = timber.add_log(Obstacle.Kind.WIDE_FIR, 1.2, 4.3, true,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.3, 5)))
	await _wait_until_still(whole)
	var mass: float = whole.mass
	for i: int in 8:
		for wood: WoodLog in timber.logs.duplicate():
			timber.cut(wood, wood.get_ends()[0])
	var length: float = 0.0
	var total: float = 0.0
	for wood: WoodLog in timber.logs:
		length += wood.length
		total += wood.mass
		check(wood.length <= 1.3 and wood.length >= 0.45,
				"trozo de %.2f m" % wood.length)
		check(wood.mass <= LogCarrier.MAX_MASS_KG and not wood.has_branches, "se puede arrastrar")
	check_near(length, 4.3, 0.001, "longitud total")
	check_near(total, mass, 0.05, "masa total")
	await TerrainFixture.wait_ticks(tree, 240)
	for wood: WoodLog in timber.logs:
		check(wood.sleeping and wood.position.distance_to(Vector3(0, ground, 5)) < 4.0, "quedan quietos")
	await _close()


func test_c03_a_leaning_tree_comes_down_when_cut() -> void:
	var world: TerrainWorld = await _spawn_with_tree(Vector2(0, -2.2))
	var ground: float = world.service.get_surface_sample(Vector3.ZERO).height
	# Apoyado en el árbol que queda en pie.
	var tilt: float = -deg_to_rad(40.0)
	var axis := Vector3(0, cos(tilt), sin(tilt))
	var wood: WoodLog = world.timber.add_log(Obstacle.Kind.SLIM_FIR, 1.0, 3.6, true,
			Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, ground + 0.12, 0) + axis * 1.8))
	await _wait_until_still(wood)
	var cuts: int = 0
	while Timber.can_cut(wood) and cuts < 5:
		var pieces: Array[WoodLog] = world.timber.cut(wood, wood.get_ends()[0])
		cuts += 1
		wood = pieces[1]
		for piece: WoodLog in pieces:
			await _wait_until_still(piece)
	for piece: WoodLog in world.timber.logs:
		check(piece.position.y < ground + 0.9, "ha bajado: %.2f m" % (piece.position.y - ground))
	await TerrainFixture.free_nodes(tree, [world])


## C-05.
func test_c05_pieces_can_be_dragged_but_trunks_cannot() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	var service: TerrainService = _session.terrain.service
	_session.set_mode(SpikeSession.Mode.WALKING)
	var ground: float = service.get_surface_sample(Vector3(0, 0, 6)).height
	_session.player.place(Vector3(0, ground, 6), 0.0)
	var lying := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.2, 5))
	var trunk: WoodLog = timber.add_log(Obstacle.Kind.SLIM_FIR, 1.0, 3.6, true, lying)
	await _wait_until_still(trunk)
	check(not _session.carrier.grab(), "un tronco entero no")
	timber.clear()
	var piece: WoodLog = timber.add_log(Obstacle.Kind.SLIM_FIR, 1.35, 1.2, false, lying)
	await _wait_until_still(piece)
	check(_session.carrier.grab(), "un trozo sí")
	Input.action_press("move_forward")
	await TerrainFixture.wait_ticks(tree, 180)
	Input.action_release("move_forward")
	var walked: float = 6.0 - _session.player.position.z
	check(walked > 2.0 and walked < 4.5, "se camina despacio: %.2f m en 3 s" % walked)
	check(_session.carrier.is_holding() and piece.position.z < _session.player.position.z - 0.4, "lo lleva delante")
	_session.carrier.release()
	await _wait_until_still(piece)
	check(piece.sleeping and piece.position.z < 4.0, "se queda donde se suelta: z = %.2f" % piece.position.z)
	check(_session.player.speed_factor == 1.0, "vuelve a andar normal")
	await _close()


## C-08: con el pico, golpe a golpe, hasta que la roca se convierte en su masa de grava.
func test_c08_rock_becomes_its_mass_in_gravel() -> void:
	await _open()
	var rock: Obstacle = _find_rock()
	check(rock != null, "hay una roca accesible")
	await _stand_facing(rock.position, 1.7)
	_session.tools.select(5)
	await TerrainFixture.wait_ticks(tree, 3)
	check(_session.tools.aimed_obstacle == rock, "apunta a la roca")
	var service: TerrainService = _session.terrain.service
	var gravel: float = service.get_total_mass(ToolController.RUBBLE_ID)
	var total: float = service.get_total_mass()
	var ticks: int = 0
	while rock.state == Obstacle.State.INTACT and ticks < 1200:
		_session.tools.start_use()
		await tree.physics_frame
		ticks += 1
	check(ticks > 800 and ticks < 1000, "unos 15 s: %.1f" % (ticks / 60.0))
	check(rock.state == Obstacle.State.GONE, "la roca desaparece")
	check(rock.get_rock_mass() > 190.0 and rock.get_rock_mass() < 650.0, "masa: %.0f kg" % rock.get_rock_mass())
	check_near(service.get_total_mass(ToolController.RUBBLE_ID) - gravel, rock.get_rock_mass(), 0.01, "grava")
	check_near(service.get_total_mass() - total, rock.get_rock_mass(), 0.01, "nada más cambia")
	check(_session.terrain.materials.extract_up_to(rock.position, 0.5, 20.0, _session.pack).ok
			or not _session.terrain.deformation.get_place_problem(rock.position, 0.5).is_empty(),
			"la grava se puede recoger")
	await _close()


## El vehículo aparta un trozo suelto sin quedarse parado.
func test_vehicle_gets_past_loose_pieces() -> void:
	var world: TerrainWorld = await _spawn_with_tree(Vector2(6, 6))
	var ground: float = world.service.get_surface_sample(Vector3.ZERO).height
	for angle: float in [0.0, 0.8]:
		var wood: WoodLog = world.timber.add_log(Obstacle.Kind.SLIM_FIR, 1.3, 1.2, false, Transform3D(
				Basis(Vector3.UP, angle) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.2, ground + 0.22, 0)))
		await _wait_until_still(wood)
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 5))
		vehicle.throttle = 1.0
		var ticks: int = 0
		while ticks < 420 and vehicle.position.z > -4.0:
			await tree.physics_frame
			ticks += 1
		check(vehicle.position.z <= -4.0, "pasa: z = %.2f" % vehicle.position.z)
		world.timber.clear()
		await TerrainFixture.free_nodes(tree, [vehicle])
	await TerrainFixture.free_nodes(tree, [world])


func _open() -> void:
	_session = (load(SPIKE) as PackedScene).instantiate()
	tree.root.add_child(_session)
	await TerrainFixture.wait_ticks(tree, 5)
	# El tronco del camino se prueba aparte.
	_session.terrain.timber.clear()


func _close() -> void:
	await TerrainFixture.free_nodes(tree, [_session])
	_session = null


## Coloca al personaje junto a un punto, mirándolo.
func _stand_facing(point: Vector2, distance: float) -> void:
	_session.set_mode(SpikeSession.Mode.WALKING)
	var from: Vector2 = point + (Vector2.ZERO - point).normalized() * distance
	var ground := Vector3(from.x, 0.0, from.y)
	ground.y = _session.terrain.service.get_surface_sample(ground).height
	var way: Vector2 = point - from
	_session.player.place(ground, atan2(-way.x, -way.y))
	# La cámara va sobre el hombro: se gira hasta tener el punto en el centro.
	for i: int in 20:
		await tree.physics_frame
		var camera: Camera3D = _session.player.camera
		var forward := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z)
		var wanted: Vector2 = point - Vector2(camera.global_position.x, camera.global_position.z)
		_session.player.set_view(_session.player.get_view_yaw() - forward.angle_to(wanted), -0.35)


## Una roca del escenario con sitio delante.
func _find_rock() -> Obstacle:
	var map: ObstacleMap = _session.terrain.obstacles
	for obstacle: Obstacle in map.obstacles:
		var place: Vector2 = obstacle.position - obstacle.position.normalized() * 1.7
		if not obstacle.is_tree() and map.find_nearest(place, 0.45) == null:
			return obstacle
	return null


## Un árbol con sitio alrededor para ponerse delante.
func _find_tree_with_room() -> Obstacle:
	var map: ObstacleMap = _session.terrain.obstacles
	for obstacle: Obstacle in map.obstacles:
		if not obstacle.is_tree() or obstacle.position.length() > 16.0:
			continue
		var place: Vector2 = obstacle.position - obstacle.position.normalized() * 1.4
		if map.find_nearest(place, 0.9) == null:
			return obstacle
	return null


func _spawn_with_tree(point: Vector2) -> TerrainWorld:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.125)
	var obstacle := Obstacle.new()
	obstacle.kind = Obstacle.Kind.SLIM_FIR
	obstacle.position = point
	obstacle.scale = 1.0
	obstacle.radius = ForestGenerator.TRUNK_RADIUS_M
	var map := ObstacleMap.new()
	map.add(obstacle)
	world.plant(map)
	return world


func _wait_until_still(wood: WoodLog) -> void:
	var ticks: int = 0
	while ticks < 360 and not wood.sleeping:
		await tree.physics_frame
		ticks += 1
