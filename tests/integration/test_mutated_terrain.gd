extends TestCase
## Criterio de salida de la Fase 2: una mutación cambia la geometría y el vehículo
## responde a la nueva colisión (IT-001, IT-002, IT-004 e IT-005).


func test_mesh_and_collision_follow_mutations() -> void:
	var world: TerrainWorld = await _spawn(TerrainFixture.rough_generator())
	for i: int in 12:
		var center := Vector2(-3.0 + i * 0.55, sin(i) * 3.0)
		check(world.deformation.excavate(center, 0.7, 40.0).ok, "excavación %d" % i)
		check(world.deformation.deposit(-center, 0.6, 40.0, 1, 0.3).ok, "depósito %d" % i)
		await tree.physics_frame
	await TerrainFixture.wait_ticks(tree, 2)
	check_none(TerrainFixture.find_mismatches(world, 1500, 0.001))
	await TerrainFixture.free_nodes(tree, [world])


## A-08: con varias capas, malla, consulta y colisión siguen de acuerdo en los bordes.
func test_layers_match_across_chunk_borders() -> void:
	var ids: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			tree, TerrainFixture.rough_generator(), 33, 0.25, ids)
	var corner := Vector2(4.0, 4.0)
	for i: int in 6:
		check(world.deformation.deposit(corner + Vector2(i * 0.3 - 0.8, 0.0), 0.8, 30.0,
				2 - i % 2, 0.2).ok, "depósito %d" % i)
	check(world.deformation.compact(corner, 0.8, 0.8).ok, "compactar")
	check(world.deformation.excavate(corner + Vector2(0.4, 0.4), 0.5, 5.0).ok, "excavar")
	check(world.service.read_column(Vector2i(32, 32)).layers.size() > 2, "hay varias capas")
	await TerrainFixture.wait_ticks(tree, 2)
	check_none(TerrainFixture.find_mismatches(world, 700, 0.001))
	check_near(world.get_chunk(Vector2i(0, 0)).get_visual_weight(Vector2i(32, 32), 1),
			world.get_chunk(Vector2i(1, 1)).get_visual_weight(Vector2i(0, 0), 1), 1e-6, "mismo color")
	await TerrainFixture.free_nodes(tree, [world])


func test_it001_vehicle_is_stable_on_flat_ground() -> void:
	var world: TerrainWorld = await _spawn(TerrainFixture.flat_generator())
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2.ZERO)
	var start: Vector3 = vehicle.position
	var load_n: float = 0.0
	for wheel: VehicleWheel in vehicle.wheels:
		check(wheel.grounded, "%s toca el suelo" % wheel.name)
		load_n += wheel.load_n
	check_near(load_n, vehicle.mass * 9.8, vehicle.mass * 0.2, "las ruedas soportan el peso")
	await TerrainFixture.wait_ticks(tree, 120)
	check(vehicle.position.distance_to(start) < 0.005, "parado no se desplaza")
	vehicle.throttle = 0.5
	await TerrainFixture.wait_ticks(tree, 60)
	check(vehicle.get_forward_speed() > 1.0, "acelera: %.2f m/s" % vehicle.get_forward_speed())
	check(absf(vehicle.position.x) < 0.05, "avanza recto: %.3f" % vehicle.position.x)
	vehicle.throttle = 0.0
	vehicle.brake = 1.0
	await TerrainFixture.wait_ticks(tree, 90)
	check(absf(vehicle.get_forward_speed()) < 0.05, "frena: %.3f" % vehicle.get_forward_speed())
	await TerrainFixture.free_nodes(tree, [vehicle, world])


func test_vehicle_holds_on_slope() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.slope = 0.2
	var world: TerrainWorld = await _spawn(generator)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2.ZERO)
	vehicle.brake = 1.0
	await TerrainFixture.wait_ticks(tree, 60)
	var start: Vector3 = vehicle.position
	await TerrainFixture.wait_ticks(tree, 300)
	check(vehicle.position.distance_to(start) < 0.02,
			"frenado en cuesta se mueve %.4f m en 5 s" % vehicle.position.distance_to(start))
	await TerrainFixture.free_nodes(tree, [vehicle, world])


func test_vehicle_feels_hole_and_fill() -> void:
	var world: TerrainWorld = await _spawn(TerrainFixture.flat_generator())
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2.ZERO)
	var wheel: VehicleWheel = vehicle.wheels[0]
	var center := Vector2(wheel.contact_point.x, wheel.contact_point.z)
	var flat: float = wheel.contact_point.y
	check(world.deformation.excavate(center, 0.7, 120.0).ok, "excavación bajo la rueda")
	await TerrainFixture.wait_ticks(tree, 60)
	var hole: float = wheel.contact_point.y
	check(hole < flat - 0.08, "la rueda baja al hueco: %.3f m" % (hole - flat))
	check(world.deformation.deposit(center, 0.7, 120.0, 1, 0.2).ok, "relleno bajo la rueda")
	await TerrainFixture.wait_ticks(tree, 60)
	check(wheel.contact_point.y > hole + 0.08, "el relleno la levanta")
	await TerrainFixture.free_nodes(tree, [vehicle, world])


func _spawn(generator: SpikeTerrainGenerator) -> TerrainWorld:
	return await TerrainFixture.spawn_world(tree, generator, 65, 0.25)
