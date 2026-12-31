extends TestCase
## Fase C: talar con la motosierra.

const SPIKE: String = "res://scenes/spike/terrain_spike.tscn"

var _session: SpikeSession


## C-01 a través de la herramienta: el árbol cae lejos del jugador y queda un tocón.
func test_c01_chainsaw_fells_the_tree_in_front() -> void:
	await _open()
	var trunk: Obstacle = _find_tree_with_room()
	await _stand_facing(trunk.position, 1.4)
	_session.tools.select(2)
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
			if wood.length > 1.2:
				timber.cut(wood, wood.get_ends()[0] + wood.global_basis.y * 0.9)
	var length: float = 0.0
	var total: float = 0.0
	for wood: WoodLog in timber.logs:
		length += wood.length
		total += wood.mass
		check(wood.length <= 1.2 and wood.length >= 0.45,
				"trozo de %.2f m" % wood.length)
		check(wood.mass <= LogCarrier.MAX_MASS_KG and not wood.has_branches, "se puede arrastrar")
	check_near(length, 4.3, 0.001, "longitud total")
	check_near(total, mass, 0.05, "masa total")
	for wood: WoodLog in timber.logs:
		await _wait_until_still(wood)
	for wood: WoodLog in timber.logs:
		check(wood.sleeping, "quedan quietos: %s" % wood.position)
		check(wood.position.distance_to(Vector3(0, ground, 5)) < 4.0, "cerca: %s" % wood.position)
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
	while wood.length > 1.5 and cuts < 5:
		var pieces: Array[WoodLog] = world.timber.cut(wood, wood.get_ends()[0] + wood.global_basis.y * 1.2)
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


## C-08: con el pico, golpe a golpe, hasta que la roca queda en piedras con su misma masa.
func test_c08_rock_becomes_its_mass_in_stones() -> void:
	await _open()
	var rock: Obstacle = _find_rock()
	check(rock != null, "hay una roca accesible")
	await _stand_facing(rock.position, 1.7)
	_session.tools.select(5)
	await _look_at(_session.terrain.get_obstacle_ground(rock) + Vector3.UP * 0.25, 0.0)
	check(_session.tools.aimed_obstacle == rock, "apunta a la roca")
	var service: TerrainService = _session.terrain.service
	var before: Array[Stone] = _session.terrain.stones.stones.duplicate()
	var total: float = service.get_total_mass()
	var ticks: int = 0
	while rock.state == Obstacle.State.INTACT and ticks < 1200:
		_session.tools.start_use()
		await tree.physics_frame
		ticks += 1
	check(ticks > 800 and ticks < 1000, "unos 15 s: %.1f" % (ticks / 60.0))
	check(rock.state == Obstacle.State.GONE, "la roca desaparece")
	check(rock.get_rock_mass() > 190.0 and rock.get_rock_mass() < 650.0, "masa: %.0f kg" % rock.get_rock_mass())
	var mass: float = 0.0
	for stone: Stone in _session.terrain.stones.stones:
		if not before.has(stone):
			mass += stone.get_mass()
			check(stone.get_mass() < StoneHands.MAX_MASS_KG, "se puede coger: %.0f kg" % stone.get_mass())
	check_near(mass, rock.get_rock_mass(), 0.01, "todo queda en piedras")
	check_near(service.get_total_mass(), total, 0.01, "nada de grava")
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


## Se corta donde está el cursor: a distintas alturas del árbol, y luego el tocón más bajo.
func test_c18_cut_height_follows_the_cursor() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	var trunk: Obstacle = _find_tree_with_room()
	await _stand_facing(trunk.position, 1.4)
	_session.tools.select(2)
	var ground: Vector3 = _session.terrain.get_obstacle_ground(trunk)
	var previous: float = 0.0
	for height: float in [0.4, 1.3, 0.9]:
		await _look_at(ground + Vector3.UP * height, trunk.radius)
		check_near(_session.tools.aimed_along, height, 0.03, "altura de la línea")
	var shown: float = _session.tools.aimed_along
	_session.tools.start_use()
	await TerrainFixture.wait_ticks(tree, 185)
	check(trunk.state == Obstacle.State.STUMP, "talado")
	check_near(trunk.cut_height, shown, 0.001, "se corta por la línea")
	var fallen: WoodLog = timber.logs[0]
	check_near(fallen.length + trunk.cut_height, Timber.TREE_LENGTH_M * trunk.scale + Forest.STUMP_HEIGHT_M,
			0.001, "el tronco es lo que queda por encima")
	check(trunk.blocks(), "un tocón alto corta el paso")
	await _wait_until_still(fallen)
	timber.clear()
	await _look_at(ground + Vector3.UP * 0.1, trunk.radius)
	check(_session.tools.aimed_obstacle == trunk, "apunta al tocón")
	previous = trunk.cut_height
	_session.tools.start_use()
	await TerrainFixture.wait_ticks(tree, 95)
	check(trunk.cut_height < 0.25 and not trunk.blocks(), "tocón rebajado a %.2f m" % trunk.cut_height)
	check_near(timber.logs[0].length, previous - trunk.cut_height, 0.001, "el trozo es la diferencia")
	await _close()


## Un tronco caído se corta por el punto señalado, no a una distancia fija.
func test_c18_logs_are_cut_at_the_line() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	_session.set_mode(SpikeSession.Mode.WALKING)
	var ground: float = _session.terrain.service.get_surface_sample(Vector3(0, 0, 5)).height
	for along: float in [0.7, 1.9]:
		var wood: WoodLog = timber.add_log(Obstacle.Kind.SLIM_FIR, 1.2, 3.0, false,
				Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.2, 5)))
		await _wait_until_still(wood)
		var point: Vector3 = wood.get_ends()[0] + wood.global_basis.y * along
		var feet := Vector3(point.x, 0.0, point.z + 1.4)
		feet.y = _session.terrain.service.get_surface_sample(feet).height
		_session.player.place(feet, 0.0)
		_session.tools.select(2)
		await _look_at(point, wood.radius, wood.global_basis.y)
		check(_session.tools.aimed_log == wood, "apunta al tronco")
		check_near(_session.tools.aimed_along, along, 0.05, "línea")
		var shown: float = _session.tools.aimed_along
		_session.tools.start_use()
		await TerrainFixture.wait_ticks(tree, 95)
		check(timber.logs.size() == 2, "dos trozos")
		check_near(timber.logs[0].length, shown, 0.002, "se corta por la línea")
		timber.clear()
	await _close()


## La roca pierde material donde se la golpea y en ningún otro sitio.
func test_c19_rock_breaks_from_the_hit_point() -> void:
	await _open()
	var world: TerrainWorld = _session.terrain
	var rock: Obstacle = _find_rock()
	await _stand_facing(rock.position, 1.5)
	_session.tools.select(5)
	await _look_at(_session.terrain.get_obstacle_ground(rock) + Vector3.UP * 0.25, 0.0)
	check(_session.tools.aimed_obstacle == rock, "apunta a la roca")
	var hit: Vector3 = _session.tools.aimed_point
	var middle: Vector3 = world.get_obstacle_ground(rock) + Vector3.UP * 0.1 * rock.scale
	var way: Vector3 = (hit - middle).normalized()
	var opposite := Vector3(-way.x, way.y, -way.z)
	var before: float = _get_depth(rock, middle, way)
	var behind: float = _get_depth(rock, middle, opposite)
	_session.tools.start_use()
	await TerrainFixture.wait_ticks(tree, 245)
	check(rock.hits.size() == 1, "un golpe")
	var carved: float = before - _get_depth(rock, middle, way)
	check(carved > 0.2 and carved < 0.35, "hueco de %.2f m donde se golpea" % carved)
	check_near(_get_depth(rock, middle, opposite), behind, 0.001, "el otro lado sigue igual")
	check(_session.tools.aimed_point.distance_to(hit) > 0.05, "el siguiente golpe entra más adentro")
	await _close()


## C-20: al soltar el botón el árbol queda a medio talar, y se sigue por el mismo corte.
func test_c20_half_felled_tree_waits() -> void:
	await _open()
	var trunk: Obstacle = _find_tree_with_room()
	await _stand_facing(trunk.position, 1.4)
	_session.tools.select(2)
	var ground: Vector3 = _session.terrain.get_obstacle_ground(trunk)
	await _look_at(ground + Vector3.UP * 0.9, trunk.radius)
	await _hold(90)
	check(trunk.is_standing_tree() and trunk.cuts.size() == 1, "sigue en pie con un corte")
	var half: Vector3 = trunk.cuts[0]
	check(half.y > 0.45 and half.y < 0.55, "a medias: %.2f" % half.y)
	await TerrainFixture.wait_ticks(tree, 120)
	check(trunk.is_standing_tree() and trunk.cuts[0] == half, "no sigue solo")
	# Un poco más arriba se sigue el mismo corte.
	await _look_at(ground + Vector3.UP * 0.94, trunk.radius)
	check_near(_session.tools.aimed_along, half.x, 0.001, "la línea se pega al corte")
	await _hold(60)
	check(trunk.is_standing_tree() and trunk.cuts.size() == 1 and trunk.cuts[0].y > 0.75, "avanza")
	await _hold(300)
	check(trunk.state == Obstacle.State.STUMP, "cae al completarlo")
	check_near(trunk.cut_height, half.x, 0.001, "por el corte empezado")
	check(trunk.cuts.is_empty(), "el tocón no se empieza a cortar solo")
	await _close()


func test_c20_half_cut_log_waits() -> void:
	await _open()
	var timber: Timber = _session.terrain.timber
	_session.set_mode(SpikeSession.Mode.WALKING)
	var ground: float = _session.terrain.service.get_surface_sample(Vector3(0, 0, 5)).height
	var wood: WoodLog = timber.add_log(Obstacle.Kind.SLIM_FIR, 1.2, 3.0, false,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, ground + 0.2, 5)))
	await _wait_until_still(wood)
	var point: Vector3 = wood.get_ends()[0] + wood.global_basis.y * 1.2
	var feet := Vector3(point.x, 0.0, point.z + 1.4)
	feet.y = _session.terrain.service.get_surface_sample(feet).height
	_session.player.place(feet, 0.0)
	_session.tools.select(2)
	await _look_at(point, wood.radius, wood.global_basis.y)
	await _hold(45)
	check(timber.logs.size() == 1 and wood.cuts.size() == 1, "un corte a medias")
	check(wood.cuts[0].y > 0.4 and wood.cuts[0].y < 0.6, "a medias: %.2f" % wood.cuts[0].y)
	var along: float = wood.cuts[0].x
	# Otro corte lejos: el primero se queda en su trozo.
	var pieces: Array[WoodLog] = timber.cut(wood, wood.get_ends()[0] + wood.global_basis.y * 0.5)
	check(pieces[0].cuts.is_empty() and pieces[1].cuts.size() == 1, "pasa al trozo que le toca")
	check_near(pieces[1].cuts[0].x, along - 0.5, 0.001, "en el mismo sitio")
	await _close()


func test_c20_half_hit_rock_waits() -> void:
	await _open()
	var rock: Obstacle = _find_rock()
	await _stand_facing(rock.position, 1.5)
	_session.tools.select(5)
	await _look_at(_session.terrain.get_obstacle_ground(rock) + Vector3.UP * 0.25, 0.0)
	await _hold(45)
	check(rock.hits.size() == 1, "un hueco")
	check(rock.damage > 0.04 and rock.damage < 0.06, "medio golpe: %.3f" % rock.damage)
	var radius: float = rock.hits[0].w * rock.scale
	check(radius > 0.16 and radius < 0.19, "más pequeño: %.2f m" % radius)
	var damage: float = rock.damage
	await TerrainFixture.wait_ticks(tree, 60)
	check(rock.damage == damage, "no sigue solo")
	await _close()


## Un tocón bajo sale con la pala, se para donde se suelta el clic y deja trabajar el suelo.
func test_shovel_digs_out_a_low_stump() -> void:
	await _open()
	var trunk: Obstacle = _find_tree_with_room()
	var timber: Timber = _session.terrain.timber
	timber.fell(trunk, trunk.position)
	timber.clear()
	await _stand_facing(trunk.position, 1.4)
	await _look_at(_session.terrain.get_obstacle_ground(trunk) + Vector3.UP * trunk.cut_height * 0.5, trunk.radius)
	_session.tools.select(1)
	await TerrainFixture.wait_ticks(tree, 3)
	check(_session.tools.aimed_obstacle == trunk, "la pala apunta al tocón")
	await _hold(120)
	var loose: float = trunk.damage
	check(loose > 0.4 and loose < 0.6, "a medias: %.2f" % loose)
	await TerrainFixture.wait_ticks(tree, 60)
	check_near(trunk.damage, loose, 0.0001, "se para al soltar")
	var saved: Dictionary = ForestSerializer.capture(_session.terrain)
	check(ForestSerializer.is_valid(saved), "guardado válido")
	ForestSerializer.restore(_session.terrain, saved)
	check_near(trunk.damage, loose, 0.0001, "se guarda a medias")
	await _hold(150)
	check(trunk.state == Obstacle.State.GONE, "sale")
	check(timber.logs.size() == 1 and _session.pack.is_empty(), "queda un trozo suelto y no se ha cavado")
	await _wait_until_still(timber.logs[0])
	check(timber.logs[0].position.distance_to(_session.player.position) < 5.0, "no sale disparado")
	check(timber.logs[0].mass <= LogCarrier.MAX_MASS_KG, "se puede arrastrar")
	saved = ForestSerializer.capture(_session.terrain)
	check(ForestSerializer.is_valid(saved), "guardado válido sin tocón")
	ForestSerializer.restore(_session.terrain, saved)
	check(trunk.state == Obstacle.State.GONE and timber.logs.size() == 1, "sigue sacado al cargar")
	timber.clear()
	check(not _session.terrain.deformation.get_place_problem(trunk.position, 0.3).contains("tocón"), "ya no hay tocón")
	await _close()


## Un árbol cortado a media altura no sale con la pala: queda más del 10 %.
func test_shovel_rejects_a_high_stump() -> void:
	await _open()
	var trunk: Obstacle = _find_tree_with_room()
	var limit: float = trunk.get_max_diggable_height()
	check_near(limit, trunk.get_tree_height() * 0.1, 0.0001, "límite del 10 %")
	check(limit > Forest.STUMP_HEIGHT_M, "el corte más bajo siempre vale")
	var timber: Timber = _session.terrain.timber
	timber.fell(trunk, trunk.position, limit + 0.2)
	timber.clear()
	await _stand_facing(trunk.position, 1.4)
	await _look_at(_session.terrain.get_obstacle_ground(trunk) + Vector3.UP * trunk.cut_height * 0.5, trunk.radius)
	_session.tools.select(1)
	await TerrainFixture.wait_ticks(tree, 3)
	await _hold(300)
	check(trunk.state == Obstacle.State.STUMP and trunk.damage == 0.0, "no se mueve")
	check(_session.tools.last_result != null and _session.tools.last_result.error.contains("motosierra"), "avisa")
	check(timber.lower_stump(trunk, Vector2.RIGHT, limit - 0.01) != null, "se rebaja")
	check(trunk.can_dig_out(), "rebajado, ya sale")
	await _close()


## Mantiene el botón izquierdo unos pasos y lo suelta.
func _hold(ticks: int) -> void:
	Input.action_press("use_tool")
	await TerrainFixture.wait_ticks(tree, ticks)
	Input.action_release("use_tool")
	await TerrainFixture.wait_ticks(tree, 3)


## Distancia del centro de una roca a su superficie en una dirección.
func _get_depth(rock: Obstacle, middle: Vector3, way: Vector3) -> float:
	var hit: Dictionary = _session.terrain.intersect_rock(rock, middle + way * 3.0, -way)
	return middle.distance_to(hit["position"])


## Gira la vista hasta que el cursor cae en la superficie de un tronco, frente a un punto de
## su eje.
func _look_at(point: Vector3, radius: float, axis: Vector3 = Vector3.UP) -> void:
	for i: int in 30:
		await tree.physics_frame
		var camera: Camera3D = _session.player.camera
		var toward: Vector3 = (camera.global_position - point).slide(axis).normalized() * radius
		var wanted: Vector3 = point + toward - camera.global_position
		var forward: Vector3 = -camera.global_basis.z
		var turn: float = Vector2(forward.x, forward.z).angle_to(Vector2(wanted.x, wanted.z))
		_session.player.set_view(_session.player.get_view_yaw() - turn, asin(wanted.normalized().y))
	await TerrainFixture.wait_ticks(tree, 2)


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
## Una roca grande con sitio delante: de lado a lado de una pequeña llega el mismo golpe.
func _find_rock() -> Obstacle:
	var map: ObstacleMap = _session.terrain.obstacles
	for obstacle: Obstacle in map.obstacles:
		var place: Vector2 = obstacle.position - obstacle.position.normalized() * 1.7
		if not obstacle.is_tree() and obstacle.scale > 1.0 and map.find_nearest(place, 0.45) == null:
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
