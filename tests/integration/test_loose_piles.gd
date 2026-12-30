extends TestCase
## Montones hechos con la pala: se desmoronan y el vehículo puede subirlos.

const PILE := Vector2(-0.7, 0.0)


func test_wheel_climbs_piles_of_shoveled_earth() -> void:
	for shovels: int in [10, 40, 80]:
		var world: TerrainWorld = await _spawn_flat_world()
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
				tree, world, Vector2(0, 5))
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		_pile_up(world, shovels)
		world.refresh()
		vehicle.throttle = 1.0
		var ticks: int = 0
		while ticks < 360 and vehicle.position.z > -4.0:
			await tree.physics_frame
			ticks += 1
		check(vehicle.position.z <= -4.0,
				"%d paladas: parado en z = %.2f" % [shovels, vehicle.position.z])
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])


func test_loose_earth_slumps_and_keeps_its_mass() -> void:
	var world: TerrainWorld = await _spawn_flat_world()
	var before: float = world.service.get_total_mass()
	_pile_up(world, 20)
	var limit: float = tan(deg_to_rad(world.palette.find(1).repose_degrees)) + 0.1
	var spacing: float = world.service.get_sample_spacing()
	var steepest: float = 0.0
	for grid: Vector2i in world.service.get_grids_in_box(PILE, Vector2.UP, Vector2.ONE * 3.0):
		steepest = maxf(steepest, absf(world.service.get_grid_height(grid)
				- world.service.get_grid_height(grid + Vector2i.RIGHT)) / spacing)
	check(steepest <= limit, "pendiente %.2f, límite %.2f" % [steepest, limit])
	check(absf(world.service.get_total_mass() - before - 400.0) < 0.1, "la masa cuadra")
	await TerrainFixture.free_nodes(tree, [world])


func _spawn_flat_world() -> TerrainWorld:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	return await TerrainFixture.spawn_world(tree, generator, 129, 0.125)


func _pile_up(world: TerrainWorld, shovels: int) -> void:
	for i: int in shovels:
		world.deformation.deposit(PILE, 0.5, 20.0, 1, 0.15)
