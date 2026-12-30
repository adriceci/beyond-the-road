extends TestCase
## Fase B, B-01 a B-05 y B-07: la hierba guarda por dónde se ha pasado sin cambiar el
## comportamiento del terreno.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const IDS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1)]


static func _grassy_generator() -> SpikeTerrainGenerator:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	# Camino estrecho y lejos: el resto es campo firme con hierba.
	generator.lane_width = 0.0
	generator.grass_cover = 1.0
	return generator


func _grass_at(world: TerrainWorld, x: float, z: float) -> float:
	return world.service.get_grass(Vector2i(world.service.world_to_grid(Vector2(x, z)).round()))


## Hierba media bajo la rodada izquierda, entre dos posiciones.
func _mean_track_grass(world: TerrainWorld, x: float) -> float:
	var total: float = 0.0
	for i: int in 17:
		total += _grass_at(world, x, -2.0 + i * 0.25)
	return total / 17.0


## B-01 y B-02.
func test_b01_b02_wheels_flatten_grass_on_firm_ground() -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, _grassy_generator(), 129, 0.125)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(4, 6))
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	var track: float = 4.0 - absf(vehicle.wheels[0].position.x)
	var height: float = world.service.get_surface_sample(Vector3(track, 0, 0)).height
	var levels: Array[float] = [_mean_track_grass(world, track)]
	var beside: float = _mean_track_grass(world, 4.0)
	for i: int in 3:
		await TerrainFixture.drive_pass(tree, world, vehicle, 4.0, 5.5, -5.0, 4.0)
		levels.append(_mean_track_grass(world, track))
	print("    hierba en la rodada: ", levels)
	check(levels[1] < levels[0] * 0.85, "una pasada la reduce")
	check(levels[1] > 0.2, "una pasada no la borra")
	check(levels[3] < 0.05, "tres pasadas la borran")
	check_near(_mean_track_grass(world, 4.0), beside, 1e-6, "entre las ruedas sigue igual")
	check_near(world.service.get_surface_sample(Vector3(track, 0, 0)).height, height, 0.004,
			"el suelo firme apenas cede")
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])


func test_b02_one_skid_clears_grass() -> void:
	var service: TerrainService = TerrainFixture.create_service(_grassy_generator(), 65, 0.125)
	var deformation := DeformationService.new(service)
	var contact := WheelContact.new()
	contact.center = Vector2(1, 1)
	contact.forward = Vector2(0, -1)
	contact.width = 0.25
	contact.length = 0.25
	contact.pressure_kpa = 40.0
	contact.passes = 1.0
	contact.slip_distance = 0.6
	deformation.apply_wheel(contact)
	check(service.get_grass(Vector2i(service.world_to_grid(contact.center).round())) == 0.0,
			"una pasada patinando la borra")


## B-03.
func test_b03_tools_clear_grass() -> void:
	var service: TerrainService = TerrainFixture.create_service(_grassy_generator(), 129, 0.125)
	var deformation := DeformationService.new(service)
	var at: Callable = func(point: Vector2) -> float:
		return service.get_grass(Vector2i(service.world_to_grid(point).round()))
	var dug := Vector2(-4, -4)
	check(at.call(dug) > 0.5, "había hierba")
	check(deformation.excavate(dug, 0.5, 20.0).ok, "excavar")
	check(at.call(dug) == 0.0, "excavar la borra")
	check(at.call(dug + Vector2(0.75, 0)) > 0.5, "fuera de la zona sigue")

	var covered := Vector2(4, -4)
	check(deformation.deposit(covered, 0.5, 30.0, 2, 0.1).ok, "depositar")
	check(at.call(covered) == 0.0, "una capa gruesa la borra")
	var dusted := Vector2(4, 4)
	check(deformation.deposit(dusted, 0.8, 4.0, 1, 0.1).ok, "depositar poco")
	check(at.call(dusted) > 0.2, "una capa fina no la borra del todo")

	var levelled := Vector2(-4, 4)
	check(deformation.deposit(levelled + Vector2(0.3, 0), 0.3, 6.0, 1, 0.1).ok, "irregularidad")
	check(deformation.level(levelled, 0.8, 0.5).ok, "nivelar")
	check(at.call(levelled) == 0.0, "nivelar la borra")

	var packed := Vector2(1, 5)
	var before: float = at.call(packed)
	check(deformation.compact(packed, 0.5, 0.6).ok, "compactar")
	check(at.call(packed) < before and at.call(packed) > 0.0, "compactar la reduce")


## B-04: con y sin hierba, el terreno acaba idéntico.
func test_b04_grass_does_not_change_the_ground() -> void:
	var results: Array[PackedByteArray] = []
	for cover: float in [0.0, 1.0]:
		var generator: SpikeTerrainGenerator = _grassy_generator()
		generator.ground_moisture = 0.6
		generator.ground_compaction = 0.3
		generator.grass_cover = cover
		var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.125)
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 6))
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		await TerrainFixture.drive_pass(tree, world, vehicle, 0.0, 5.5, -4.0, 4.0)
		var data: TerrainChunkData = world.service.get_chunk_data(Vector2i.ZERO)
		results.append(var_to_bytes([data.layer_mass, data.layer_compaction, data.heights, vehicle.transform]))
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	check(results[0] == results[1], "mismos surcos, masa y trayectoria")


## B-05.
func test_b05_borders_match() -> void:
	var service: TerrainService = TerrainFixture.create_service(_grassy_generator(), 65, 0.125, IDS)
	var first: TerrainChunkData = service.get_chunk_data(IDS[0])
	var second: TerrainChunkData = service.get_chunk_data(IDS[1])
	var deformation := DeformationService.new(service)
	var before: int = first.grass[first.get_sample_index(Vector2i(40, 64))]
	check(deformation.compact(Vector2(1, 4), 0.6, 0.6).ok, "compactar en el límite")
	check(first.grass[first.get_sample_index(Vector2i(40, 64))] < before, "ha cambiado")
	for x: int in 65:
		check(first.grass[first.get_sample_index(Vector2i(x, 64))]
				== second.grass[second.get_sample_index(Vector2i(x, 0))], "muestra %d" % x)
	check(service.take_dirty_grass().size() == 2, "se redibujan los dos")


## Sitio con hierba, lejos de árboles y rocas.
func _find_free_place(terrain: TerrainWorld) -> Vector2:
	for i: int in 200:
		var point := Vector2(8.0 + (i % 20) * 0.7, 8.0 + (i / 20) * 1.2)
		if terrain.obstacles.find_nearest(point, 1.6) == null:
			return point
	check(false, "no hay ningún sitio libre")
	return Vector2.ZERO


## B-07: una partida de la versión 3 no tenía hierba.
func test_b07_version_3_save_gets_grass() -> void:
	var session: SpikeSession = SCENE.instantiate()
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 5)
	var service: TerrainService = session.terrain.service
	var dug: Vector2 = _find_free_place(session.terrain)
	check(session.terrain.deformation.excavate(dug, 0.5, 20.0).ok, "excavar")
	var state: Dictionary = WorldSnapshot.capture(session)
	var saved: Dictionary = bytes_to_var(var_to_bytes(state))
	for chunk: Dictionary in saved["chunks"]:
		chunk.erase("grass")
	check(SaveVersionMigrator.migrate(saved, 3).is_empty(), "se actualiza")
	var mass: float = service.get_total_mass()
	var error: String = WorldSnapshot.restore(session, saved)
	check(error.is_empty(), "se restaura: %s" % error)
	check_near(service.get_total_mass(), mass, 1e-6, "misma masa")
	for i: int in state["chunks"].size():
		check(service.get_chunk_data(state["chunks"][i]["chunk_id"]).layer_mass
				== state["chunks"][i]["layer_mass"], "mismo terreno")
	var grass: Callable = func(point: Vector2) -> float:
		return service.get_grass(Vector2i(service.world_to_grid(point).round()))
	check(grass.call(dug + Vector2(0.9, 0)) > 0.4, "hierba en el campo")
	check(grass.call(dug) == 0.0, "no donde se excavó")
	check(grass.call(Vector2(0, 9)) == 0.0, "ni en el camino")
	check(grass.call(Vector2(0, 0)) == 0.0, "ni en el barro")
	check(grass.call(Vector2(-17, -10)) == 0.0, "ni en la grava")
	await TerrainFixture.free_nodes(tree, [session])


## Lo que se dibuja es lo que dicen los datos, y marcar hierba no rehace la colisión.
func test_drawn_grass_follows_the_data() -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, _grassy_generator(), 65, 0.125)
	var chunk: TerrainChunk = world.get_chunk(Vector2i.ZERO)
	var coords := Vector2i(40, 20)
	check_near(chunk.get_visual_grass(coords), world.service.get_grass(coords), 0.001, "al principio")
	var refreshes: int = world.refresh_count
	world.service.wear_grass(coords, 0.3)
	await TerrainFixture.wait_ticks(tree, 2)
	check_near(chunk.get_visual_grass(coords), world.service.get_grass(coords), 0.001, "tras aplastarla")
	check(world.refresh_count == refreshes, "la malla y la colisión no se rehacen")
	await TerrainFixture.free_nodes(tree, [world])
