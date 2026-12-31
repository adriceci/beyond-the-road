extends TestCase
## Criterio de salida de la Fase 4: repetir el recorrido produce surcos acumulativos
## y altera el comportamiento del vehículo (IT-003 e IT-006).

## X de las ruedas izquierdas cuando el vehículo circula por el centro.
const RUT_X: float = -0.7
const START_Z: float = 5.5
const END_Z: float = -5.5
const SPEED: float = 3.0
const MUD: float = 0.7
const DRY: float = 0.15


func test_it003_ruts_accumulate_and_conserve_mass() -> void:
	var world: TerrainWorld = await _spawn_world(MUD)
	var vehicle: TestVehicleController = await _spawn_vehicle(world)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	var mass: float = world.service.get_total_mass()
	var original: float = _rut_height(world)
	var previous: float = original
	for i: int in 3:
		await _drive(world, vehicle)
		var height: float = _rut_height(world)
		check(height < previous - 0.01, "pasada %d: baja %.1f mm" % [i + 1, (previous - height) * 1000.0])
		previous = height
	check(_height(world, RUT_X - 0.35) > original + 0.01, "se forman cordones laterales")
	check_near(world.service.get_total_mass(), mass, 1e-6, "masa del terreno")
	await TerrainFixture.wait_ticks(tree, 5)
	check_none(TerrainFixture.find_mismatches(world, 1000, 0.001))
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])


## A-03: con solo tierra, los surcos son los del modelo sin capas del spike.
func test_earth_ruts_match_the_spike() -> void:
	for expected: Array in [[0.0, [81.01, 123.47, 154.07]], [400.0, [102.73, 153.98, 187.76]]]:
		var world: TerrainWorld = await TerrainFixture.spawn_world(
				tree, TerrainFixture.flat_generator(), 129, 0.125)
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
				tree, world, Vector2(0, START_Z), expected[0])
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		var before: float = _fine_rut_height(world)
		for depth: float in expected[1]:
			await _drive(world, vehicle)
			var actual: float = (before - _fine_rut_height(world)) * 1000.0
			check_near(actual, depth, depth * 0.05, "surco con %.0f kg (mm)" % expected[0])
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])


func _fine_rut_height(world: TerrainWorld) -> float:
	var total: float = 0.0
	for i: int in range(-12, 13):
		total += world.service.get_surface_sample(Vector3(RUT_X, 0, i * 0.125)).height
	return total / 25.0


func test_load_and_moisture_change_the_result() -> void:
	var light: float = await _measure_rut(MUD, 0.0)
	var heavy: float = await _measure_rut(MUD, 400.0)
	var dry: float = await _measure_rut(DRY, 0.0)
	check(heavy > light * 1.1, "más carga, surco más hondo: %.1f y %.1f mm" % [heavy * 1000, light * 1000])
	check(dry < light * 0.2, "en seco apenas se marca: %.1f mm" % (dry * 1000))


func test_chassis_mass_changes_the_result() -> void:
	var light: float = await _measure_rut(MUD, 0.0, 900.0)
	var heavy: float = await _measure_rut(MUD, 0.0, 1500.0)
	check(heavy > light * 1.1, "vehículo más pesado: %.1f y %.1f mm" % [heavy * 1000, light * 1000])


func test_it006_compacted_fill_resists_more() -> void:
	var loose: float = await _measure_repaired_rut(false)
	var compacted: float = await _measure_repaired_rut(true)
	check(compacted < loose * 0.6,
			"el relleno compactado cede menos: %.1f y %.1f mm" % [compacted * 1000, loose * 1000])


func test_mud_takes_more_effort_than_firm_ground() -> void:
	var efforts: Array[float] = []
	for moisture: float in [MUD, DRY]:
		var world: TerrainWorld = await _spawn_world(moisture)
		var vehicle: TestVehicleController = await _spawn_vehicle(world)
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		efforts.append(await _drive(world, vehicle))
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	check(efforts[0] > efforts[1] * 1.5, "gas medio: barro %.2f, firme %.2f" % efforts)


func test_full_throttle_leaves_the_mud() -> void:
	var world: TerrainWorld = await _spawn_world(MUD)
	var vehicle: TestVehicleController = await _spawn_vehicle(world)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	vehicle.throttle = 1.0
	await TerrainFixture.wait_ticks(tree, 180)
	check(vehicle.position.z < 0.0, "a fondo desde parado avanza: z = %.2f" % vehicle.position.z)
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])


func test_parked_vehicle_does_not_touch_terrain() -> void:
	var world: TerrainWorld = await _spawn_world(MUD)
	var vehicle: TestVehicleController = await _spawn_vehicle(world)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	await TerrainFixture.wait_ticks(tree, 60)
	var refreshes: int = world.refresh_count
	await TerrainFixture.wait_ticks(tree, 300)
	check(world.refresh_count == refreshes, "sin regenerar en 5 s: %d" % (world.refresh_count - refreshes))
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])


func test_same_input_gives_same_terrain() -> void:
	var results: Array[PackedFloat32Array] = []
	for run: int in 2:
		var service: TerrainService = TerrainFixture.create_service(_generator(MUD), 33, 0.25)
		var deformation := DeformationService.new(service)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i: int in 300:
			var contact := WheelContact.new()
			contact.center = Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
			contact.forward = Vector2.UP.rotated(rng.randf() * TAU)
			contact.width = 0.25
			contact.length = 0.25
			contact.pressure_kpa = rng.randf_range(20, 90)
			contact.passes = rng.randf_range(0.1, 0.5)
			contact.slip_distance = rng.randf() * 0.2
			deformation.apply_wheel(contact)
		results.append(service.get_chunk_data(Vector2i.ZERO).heights)
	check(results[0] == results[1], "alturas idénticas")


func _measure_rut(moisture: float, cargo: float, chassis: float = 1100.0) -> float:
	var world: TerrainWorld = await _spawn_world(moisture)
	var vehicle: TestVehicleController = await _spawn_vehicle(world)
	vehicle.chassis_mass = chassis
	# Como en el spike: el peso repartido entre las cuatro ruedas.
	vehicle.set_cargo_mass(cargo, vehicle.center_of_mass_offset)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	var before: float = _rut_height(world)
	await _drive(world, vehicle)
	var depth: float = before - _rut_height(world)
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	return depth


## Dos pasadas, relleno con tierra seca y otra pasada. Devuelve lo que cede.
func _measure_repaired_rut(compacted: bool) -> float:
	var world: TerrainWorld = await _spawn_world(MUD)
	var vehicle: TestVehicleController = await _spawn_vehicle(world)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	for i: int in 2:
		await _drive(world, vehicle)
	for x: float in [RUT_X, -RUT_X]:
		for z: float in range(-8, 9):
			var center := Vector2(x, z * 0.5)
			check(world.deformation.deposit(center, 0.5, 40.0, 1, DRY).ok, "relleno")
			if compacted:
				for i: int in 5:
					world.deformation.compact(center, 0.5, 0.7)
	await TerrainFixture.wait_ticks(tree, 2)
	var before: float = _rut_height(world)
	await _drive(world, vehicle)
	var depth: float = before - _rut_height(world)
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	return depth


func _drive(world: TerrainWorld, vehicle: TestVehicleController) -> float:
	var effort: float = await TerrainFixture.drive_pass(tree, world, vehicle, 0.0, START_Z, END_Z, SPEED)
	check(vehicle.position.z <= END_Z, "completa el recorrido: z = %.2f" % vehicle.position.z)
	return effort


## Altura media del fondo del surco izquierdo en la zona central.
func _rut_height(world: TerrainWorld) -> float:
	return _height(world, RUT_X)


func _height(world: TerrainWorld, x: float) -> float:
	var total: float = 0.0
	for i: int in range(-6, 7):
		total += world.service.get_surface_sample(Vector3(x, 0, i * 0.25)).height
	return total / 13.0


func _generator(moisture: float) -> SpikeTerrainGenerator:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_moisture = moisture
	if moisture == DRY:
		generator.lane_compaction = generator.ground_compaction
	return generator


func _spawn_world(moisture: float) -> TerrainWorld:
	return await TerrainFixture.spawn_world(tree, _generator(moisture), 65, 0.25)


func _spawn_vehicle(world: TerrainWorld) -> TestVehicleController:
	return await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, START_Z))
