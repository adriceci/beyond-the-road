extends TestCase
## Criterio de salida de la Fase 7 (IT-008): modificar junto a un límite no deja
## grietas, escalones ni masa contada dos veces.

const IDS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const RESOLUTION: int = 65
const SPACING: float = 0.125
## Límite entre chunks: con 8 m de lado, el primero termina en +4 m.
const BORDER: float = 4.0


func test_mutations_on_border_and_corner() -> void:
	var world: TerrainWorld = await _spawn(TerrainFixture.rough_generator())
	var total: float = world.materials.get_total_mass()
	var pack: MaterialInventory = world.materials.create_inventory("pack", 1e6)
	for center: Vector2 in [Vector2(BORDER, 0), Vector2(0, BORDER), Vector2(BORDER, BORDER),
			Vector2(BORDER + 0.3, 2), Vector2(BORDER - 0.3, BORDER + 0.3)]:
		check(world.materials.extract(center, 0.9, 80.0, pack).ok, "excavar en %s" % center)
		check(world.materials.deposit(center + Vector2(0.4, 0.2), 0.7, 60.0, 1, pack).ok, "rellenar")
		check(world.deformation.level(center, 1.0, 0.5).ok, "nivelar")
		check(world.deformation.compact(center, 0.8, 0.5).ok, "compactar")
	check_near(world.materials.get_total_mass(), total, 1e-6, "masa del sistema")
	await TerrainFixture.wait_ticks(tree, 3)
	_check_shared_samples(world)
	_check_continuity(world)
	check_none(TerrainFixture.find_mismatches(world, 800, 0.001))
	await TerrainFixture.free_nodes(tree, [world])


func test_border_mass_is_counted_once() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	generator.lane_compaction = generator.ground_compaction
	var single: TerrainService = TerrainFixture.create_service(generator, 129, SPACING)
	var split: TerrainService = TerrainFixture.create_service(generator, 65, SPACING, IDS)
	check_near(split.get_total_mass(), single.get_total_mass(), 1e-6,
			"16 x 16 m pesan lo mismo en uno o en cuatro chunks")


func test_normals_match_across_border() -> void:
	var world: TerrainWorld = await _spawn(TerrainFixture.rough_generator())
	world.deformation.excavate(Vector2(BORDER, 0), 0.8, 60.0)
	await TerrainFixture.wait_ticks(tree, 3)
	var left: TerrainChunk = world.get_chunk(Vector2i(0, 0))
	var right: TerrainChunk = world.get_chunk(Vector2i(1, 0))
	var last: int = RESOLUTION - 1
	for z: int in RESOLUTION:
		# El margen de un chunk es la primera fila interior del otro.
		check(left.get_visual_height(Vector2i(last + 1, z)) == right.get_visual_height(Vector2i(1, z)),
				"margen derecho en fila %d" % z)
		check(right.get_visual_height(Vector2i(-1, z)) == left.get_visual_height(Vector2i(last - 1, z)),
				"margen izquierdo en fila %d" % z)
	await TerrainFixture.free_nodes(tree, [world])


func test_vehicle_crosses_border_without_bump() -> void:
	# Mismo recorrido con límite en medio y sin él: la carga debe variar igual.
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 40.0
	var changes: Array[float] = []
	var depths: Array[float] = []
	for config: Array in [[65, IDS], [257, [Vector2i.ZERO] as Array[Vector2i]]]:
		var world: TerrainWorld = await TerrainFixture.spawn_world(
				tree, generator, config[0], SPACING, config[1])
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
				tree, world, Vector2(2, 9))
		var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(tree, world, vehicle)
		var mass: float = world.service.get_total_mass()
		var worst: float = 0.0
		var ticks: int = 0
		while vehicle.position.z > 0.0 and ticks < 600:
			vehicle.throttle = clampf((3.0 - vehicle.get_forward_speed()) * 0.4, 0.0, 1.0)
			var before: float = vehicle.linear_velocity.y
			await tree.physics_frame
			ticks += 1
			if absf(vehicle.position.z - BORDER) < 1.6:
				worst = maxf(worst, absf(vehicle.linear_velocity.y - before))
		check(vehicle.position.z <= 0.0, "cruza el límite")
		check_near(world.service.get_total_mass(), mass, 1e-6, "masa del terreno")
		await TerrainFixture.wait_ticks(tree, 3)
		if config[0] == 65:
			_check_shared_samples(world)
			_check_continuity(world)
		changes.append(worst)
		depths.append(-world.service.get_surface_sample(Vector3(1.3, 0, BORDER)).height)
		await TerrainFixture.free_nodes(tree, [system, vehicle, world])
	check(depths[0] > 0.02, "hay surco en el límite: %.1f mm" % (depths[0] * 1000.0))
	check_near(depths[0], depths[1], 0.01, "surco en el límite, con y sin él")
	check(changes[0] < changes[1] * 1.5 + 0.01,
			"sacudida vertical: %.4f m/s con límite, %.4f sin él" % changes)


func _spawn(generator: SpikeTerrainGenerator) -> TerrainWorld:
	return await TerrainFixture.spawn_world(tree, generator, RESOLUTION, SPACING, IDS)


## Todas las copias de una muestra de borde deben ser idénticas.
func _check_shared_samples(world: TerrainWorld) -> void:
	var seen: Dictionary[Vector2i, Array] = {}
	var problems := PackedStringArray()
	for id: Vector2i in world.service.get_chunk_ids():
		var data: TerrainChunkData = world.service.get_chunk_data(id)
		for i: int in data.heights.size():
			var coords: Vector2i = data.get_sample_coords(i)
			if coords.x % (RESOLUTION - 1) != 0 and coords.y % (RESOLUTION - 1) != 0:
				continue
			var slot: int = i * TerrainColumn.MAX_LAYERS
			var end: int = slot + TerrainColumn.MAX_LAYERS
			var values: Array = [data.heights[i], data.layer_material.slice(slot, end),
					data.layer_mass.slice(slot, end), data.layer_compaction.slice(slot, end),
					data.layer_moisture.slice(slot, end)]
			var grid: Vector2i = id * (RESOLUTION - 1) + coords
			if seen.has(grid) and seen[grid] != values:
				problems.append("muestra %s distinta en %s" % [grid, id])
			seen[grid] = values
	check_none(problems)


## La colisión a ambos lados del límite, a 1 mm, y justo sobre él.
func _check_continuity(world: TerrainWorld) -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var problems := PackedStringArray()
	for i: int in range(-70, 230):
		var along: float = i * 0.05 + 0.013
		for across_x: bool in [true, false]:
			var heights: Array[float] = []
			for side: float in [-0.001, 0.0, 0.001]:
				var point := Vector3(BORDER + side, 20.0, along)
				if not across_x:
					point = Vector3(along, 20.0, BORDER + side)
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
						point, point + Vector3.DOWN * 40.0, 1))
				if hit.is_empty():
					problems.append("grieta en %s" % point)
				else:
					heights.append((hit["position"] as Vector3).y)
			# 2 mm de separación horizontal: con pendientes de hasta 60° son 4 mm.
			if heights.size() == 3 and heights.max() - heights.min() > 0.005:
				problems.append("escalón de %.4f m en %.2f" % [heights.max() - heights.min(), along])
	check_none(problems)
