extends TestCase
## La grava reparte el peso y arregla el barro (A-05, A-06 y A-07).

const RUT_X: float = 0.7
const START_Z: float = 6.0
const END_Z: float = -6.0
## Zona reparada. Cubre todo el recorrido, para medir la capa y no sus bordes.
const REPAIR: Rect2 = Rect2(-1.75, -8.0, 3.5, 16.0)


func test_pressure_table_of_the_specification() -> void:
	for row: Vector3 in [Vector3(0.05, 30, 44), Vector3(0.1, 22, 32), Vector3(0.15, 17, 25), Vector3(0.2, 13, 19)]:
		var column := TerrainColumn.new()
		column.area = 1.0
		column.layers.append(TerrainLayer.create(TerrainFixture.EARTH, 900.0, 0.3, 0.7))
		column.layers.append(TerrainLayer.create(TerrainFixture.GRAVEL, 1900.0 * row.x, 1.0, 0.1))
		check_near(column.get_load_ratios()[0] * 43.0, row.y, 1.0, "vacío, %.2f m" % row.x)
		check_near(column.get_load_ratios()[0] * 63.0, row.z, 1.0, "cargado, %.2f m" % row.x)


func test_thin_gravel_lets_the_mud_be_felt() -> void:
	var frictions: Array[float] = []
	for depth: float in [0.0, 0.01, 0.05]:
		var world: TerrainWorld = await _spawn()
		if depth > 0.0:
			check(TerrainFixture.lay(world, REPAIR, TerrainFixture.GRAVEL, depth, 0.8).ok, "capa")
		frictions.append(world.service.get_surface_sample(Vector3.ZERO).get_friction())
		await TerrainFixture.free_nodes(tree, [world])
	check(frictions[0] < frictions[1] and frictions[1] < frictions[2], "fricción: %s" % [frictions])
	check_near(frictions[1], (frictions[0] + frictions[2]) * 0.5, 0.01, "1 cm oculta la mitad")


func test_a05_compacted_gravel_protects_the_mud() -> void:
	var bare: float = await _measure_sinking(0.0, 0.0, 0.0, 10)
	var repaired: float = await _measure_sinking(0.15, 0.9, 0.0, 10)
	check(repaired < bare * 0.5, "barro hundido: %.1f y %.1f mm" % [repaired * 1000, bare * 1000])


func test_a06_thickness_matters() -> void:
	var thin: float = await _measure_sinking(0.05, 0.9, 400.0, 4)
	var thick: float = await _measure_sinking(0.15, 0.9, 400.0, 4)
	check(thick < thin * 0.8, "5 cm: %.1f mm, 15 cm: %.1f mm" % [thin * 1000, thick * 1000])


func test_a06_compacting_matters() -> void:
	var loose: float = await _measure_sinking(0.15, 0.0, 400.0, 4)
	var compacted: float = await _measure_sinking(0.15, 0.9, 400.0, 4)
	check(compacted < loose * 0.8, "suelta: %.1f mm, compactada: %.1f mm" % [loose * 1000, compacted * 1000])


func test_a07_loaded_vehicle_crosses_the_repair() -> void:
	var speeds: Array[float] = []
	for repaired: bool in [false, true]:
		var world: TerrainWorld = await _spawn()
		if repaired:
			TerrainFixture.lay(world, REPAIR, TerrainFixture.GRAVEL, 0.15, 0.9)
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
				tree, world, Vector2(0, 5.5), 500.0)
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		# Gas fijo y moderado: la diferencia la pone el suelo.
		vehicle.throttle = 0.45
		var ticks: int = 0
		while vehicle.position.z > -3.0 and ticks < 600:
			ticks += 1
			await tree.physics_frame
		speeds.append(vehicle.get_forward_speed())
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	check(speeds[1] > speeds[0] * 1.3 and speeds[1] > 2.0,
			"velocidad al salir, sin y con reparar: %.2f y %.2f m/s" % speeds)


## Metros que baja la parte superior del barro bajo una rodada, tras varias pasadas.
func _measure_sinking(depth: float, compaction: float, cargo: float, passes: int) -> float:
	var world: TerrainWorld = await _spawn()
	if depth > 0.0:
		check(TerrainFixture.lay(world, REPAIR, TerrainFixture.GRAVEL, depth, compaction).ok, "capa")
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
			tree, world, Vector2(0, START_Z), cargo)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
	var before: float = _mud_height(world)
	for i: int in passes:
		await TerrainFixture.drive_pass(tree, world, vehicle, 0.0, START_Z, END_Z, 3.0)
		# Sin reparar puede quedarse atascado; reparado, no.
		check(depth <= 0.0 or vehicle.position.z <= END_Z, "completa la pasada %d" % i)
	var result: float = before - _mud_height(world)
	await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	return result


## Altura media de la capa de tierra más baja.
func _mud_height(world: TerrainWorld) -> float:
	var total: float = 0.0
	for i: int in range(-8, 9):
		var column: TerrainColumn = world.service.read_column(Vector2i(
				world.service.world_to_grid(Vector2(RUT_X, i * 0.125)).round()))
		var height: float = column.bedrock
		for layer: TerrainLayer in column.layers:
			if layer.material == TerrainFixture.EARTH:
				height += column.get_depth(layer)
		total += height
	return total / 17.0


func _spawn() -> TerrainWorld:
	return await TerrainFixture.spawn_world(tree, TerrainFixture.flat_generator(), 129, 0.125)
