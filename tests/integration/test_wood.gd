extends TestCase
## Fase C: troncos, talado y rocas.


## C-07: la rueda sube al tronco y el suelo de debajo no cambia.
func test_c07_wheels_roll_over_logs_without_digging() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.125)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 5))
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	# Suelo blando, para que se note si la rueda lo toca.
	check(world.deformation.deposit(Vector2(-0.7, 0), 0.6, 30.0, 1, 0.5).ok, "suelo suelto")
	world.refresh()
	var under := Vector2i(world.service.world_to_grid(Vector2(-0.7, 0)).round())
	var before: float = world.service.get_grid_height(under)
	var trunk := StaticBody3D.new()
	trunk.collision_layer = TestVehicleController.WOOD_LAYER
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.15
	shape.height = 4.0
	node.shape = shape
	node.rotation.z = PI * 0.5
	trunk.add_child(node)
	tree.root.add_child(trunk)
	trunk.position = Vector3(0, before + 0.15, 0)
	vehicle.throttle = 0.6
	var on_wood: int = 0
	var ticks: int = 0
	while ticks < 420 and vehicle.position.z > -4.0:
		await tree.physics_frame
		ticks += 1
		for wheel: VehicleWheel in vehicle.wheels:
			on_wood += int(wheel.grounded and wheel.on_wood)
	check(vehicle.position.z <= -4.0, "lo supera: z = %.2f" % vehicle.position.z)
	check(on_wood > 4, "las ruedas lo pisan: %d ticks" % on_wood)
	check(absf(world.service.get_grid_height(under) - before) < 0.002,
			"el suelo de debajo no cambia: %.4f m" % (world.service.get_grid_height(under) - before))
	await TerrainFixture.free_nodes(tree, [system, vehicle, trunk, world])


## Calcular las huellas a la vez da lo mismo que una a una.
func test_wheels_in_parallel_match_one_by_one() -> void:
	var services: Array[TerrainService] = []
	for parallel: bool in [false, true]:
		var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
		generator.ground_moisture = 0.6
		var service: TerrainService = TerrainFixture.create_service(generator, 129, 0.125)
		var deformation := DeformationService.new(service)
		var contacts: Array[WheelContact] = []
		# Unas separadas y otras encima de las anteriores.
		for point: Vector2 in [Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(-0.7, 2.2),
				Vector2(-0.6, 0.3), Vector2(0.7, 2.2), Vector2(0.8, 1.9)]:
			var contact := WheelContact.new()
			contact.center = point
			contact.forward = Vector2(0.2, -1.0).normalized()
			contact.width = 0.25
			contact.length = 0.8
			contact.pressure_kpa = 60.0
			contact.passes = 0.8
			contact.slip_distance = 0.05
			contacts.append(contact)
		if parallel:
			deformation.apply_wheels(contacts)
		else:
			for contact: WheelContact in contacts:
				deformation.apply_wheel(contact)
		services.append(service)
	var a: TerrainChunkData = services[0].get_chunk_data(Vector2i.ZERO)
	var b: TerrainChunkData = services[1].get_chunk_data(Vector2i.ZERO)
	var worst: float = 0.0
	for i: int in a.layer_mass.size():
		worst = maxf(worst, absf(a.layer_mass[i] - b.layer_mass[i]))
	check(worst < 1e-9, "misma masa en cada capa: %s kg" % worst)
	check(a.layer_material == b.layer_material and a.grass == b.grass, "mismos materiales e hierba")
