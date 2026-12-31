extends TestCase
## Charcos: siempre rodeados de barro, siguen la forma del suelo y afectan a la conducción.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const WATER: WaterDefinition = preload("res://resources/materials/water.tres")
const POOL := Vector4(0.0, 0.0, 1.2, 0.18)
## Humedad desde la que el suelo se dibuja como barro.
const MUD_MOISTURE: float = 0.62


func test_every_pool_of_the_valley_has_its_mud_ring() -> void:
	var generator: RegionGenerator = _get_valley_generator()
	check(not generator.pools.is_empty(), "hay charcos")
	generator.prepare()
	for pool: Vector4 in generator.pools:
		var ids: Array[Vector2i] = []
		var center := Vector2i((Vector2(pool.x, pool.y) / 16.0).round())
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				ids.append(center + Vector2i(x, z))
		_check_ring(TerrainFixture.create_service(generator, 129, 0.125, ids), pool)


func test_pool_across_chunks_has_no_seam() -> void:
	var service: TerrainService = TerrainFixture.create_service(_create_generator(Vector4(4.0, 0.3, 1.2, 0.18)),
			65, 0.125, [Vector2i.ZERO, Vector2i.RIGHT])
	var a: TerrainChunkData = service.get_chunk_data(Vector2i.ZERO)
	var b: TerrainChunkData = service.get_chunk_data(Vector2i.RIGHT)
	var wet: int = 0
	for z: int in 65:
		var i: int = a.get_sample_index(Vector2i(64, z))
		var j: int = b.get_sample_index(Vector2i(0, z))
		check(a.heights[i] == b.heights[j] and a.water_level[i] == b.water_level[j]
				and a.water_soak[i] == b.water_soak[j] and a.surface_moisture[i] == b.surface_moisture[j],
				"la fila %d no coincide" % z)
		wet += int(a.get_water_depth(i, a.heights[i]) > 0.0)
	check(wet > 10, "el charco cruza el borde")


func test_water_follows_the_ground() -> void:
	var service: TerrainService = TerrainFixture.create_service(_create_generator(POOL), 65, 0.125)
	var deformation := DeformationService.new(service)
	var before: float = _depth(service, Vector2.ZERO)
	check_near(before, POOL.w, 0.02, "profundidad en el centro")
	deformation.excavate(Vector2.ZERO, 0.6, 40.0)
	check(_depth(service, Vector2.ZERO) > before + 0.02, "al excavar es más hondo")
	for i: int in 12:
		deformation.deposit(Vector2.ZERO, 1.2, 150.0, 2, 0.1)
	check(_depth(service, Vector2.ZERO) == 0.0, "relleno de grava, no hay agua")


## La tierra seca que se echa junto al agua también se vuelve barro.
func test_mud_ring_cannot_be_dried() -> void:
	var service: TerrainService = TerrainFixture.create_service(_create_generator(POOL), 65, 0.125)
	var deformation := DeformationService.new(service)
	for i: int in 8:
		var place: Vector2 = Vector2.from_angle(i * TAU / 8.0) * 1.7
		check(deformation.deposit(place, 0.5, 20.0, 1, 0.05).ok, "se deposita")
	_check_ring(service, POOL)


## El mismo recorrido con y sin agua sobre el mismo fondo.
func test_water_slows_the_vehicle_and_reduces_grip() -> void:
	var dry: Vector2 = await _cross(false)
	var wet: Vector2 = await _cross(true)
	print("    velocidad al salir: %.2f m/s sin agua, %.2f con agua" % [dry.x, wet.x])
	check(wet.x < dry.x - 0.3, "el agua frena")
	check(wet.x > 0.0, "pero no empuja hacia atrás")
	check(wet.y < dry.y * 0.85, "hay menos adherencia")
	check(WATER.get_grip(0.1, 12.0) < WATER.get_grip(0.1, 1.0), "más deprisa se agarra menos")
	check(WATER.get_drag(0.2, 0.25, 5.0) > WATER.get_drag(0.1, 0.25, 5.0), "más hondo frena más")
	check(WATER.get_grip(0.0, 12.0) == 1.0 and WATER.get_drag(0.0, 0.25, 12.0) == 0.0, "fuera no hace nada")


func test_pools_are_saved() -> void:
	var service: TerrainService = TerrainFixture.create_service(_create_generator(POOL), 65, 0.125)
	var data: TerrainChunkData = service.get_chunk_data(Vector2i.ZERO)
	var copy: TerrainChunkData = TerrainChunkSerializer.from_dictionary(
			TerrainChunkSerializer.to_dictionary(data), TerrainFixture.PALETTE)
	check(copy.water_level == data.water_level and copy.water_soak == data.water_soak, "agua")
	check(copy.heights == data.heights, "alturas")


## Una partida de la versión 11 recibe los charcos, menos donde se ha echado grava.
func test_old_saves_get_pools() -> void:
	var generator: SpikeTerrainGenerator = _create_generator(POOL)
	for repaired: bool in [false, true]:
		var service: TerrainService = TerrainFixture.create_service(TerrainFixture.flat_generator(), 65, 0.125)
		if repaired:
			DeformationService.new(service).deposit(Vector2(0.5, 0.0), 0.5, 30.0, 2, 0.1)
		var chunk: Dictionary = TerrainChunkSerializer.to_dictionary(service.get_chunk_data(Vector2i.ZERO))
		chunk.erase("water_level")
		chunk.erase("water_soak")
		var state: Dictionary = {"chunks": [chunk]}
		check(SaveVersionMigrator.migrate(state, 11).is_empty() and state["needs_water"], "se actualiza")
		var data: TerrainChunkData = TerrainChunkSerializer.from_dictionary(chunk, TerrainFixture.PALETTE)
		var chunks: Array[TerrainChunkData] = [data]
		generator.add_missing_pools(chunks)
		check(data.water_level.is_empty() == repaired, "charco solo si no hay grava")


## Devuelve la velocidad al salir y la adherencia media dentro.
func _cross(with_water: bool) -> Vector2:
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree,
			_create_generator(Vector4(0.0, 0.0, 2.5, 0.15)), 129, 0.125)
	if not with_water:
		world.service.get_chunk_data(Vector2i.ZERO).water_level.fill(TerrainChunkData.NO_WATER)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0.0, 5.0))
	vehicle.linear_velocity = Vector3(0.0, 0.0, -7.0)
	for wheel: VehicleWheel in vehicle.wheels:
		wheel.spin_speed = 7.0 / vehicle.wheel_radius
	vehicle.throttle = 0.1
	var grip: float = 0.0
	var inside: int = 0
	for i: int in 240:
		await tree.physics_frame
		if absf(vehicle.position.z) < 0.8:
			grip += vehicle.get_available_grip()
			inside += 1
		if vehicle.position.z < -3.5:
			break
	check(inside > 0, "pasa por el centro")
	var speed: float = vehicle.get_forward_speed() if vehicle.position.z < -3.5 else 0.01
	await TerrainFixture.free_nodes(tree, [vehicle, world])
	return Vector2(speed, grip / maxi(inside, 1))


## Desde cada punto con agua, en todas direcciones y hasta el ancho del anillo, solo hay
## agua o barro.
func _check_ring(service: TerrainService, pool: Vector4) -> void:
	var wet: int = 0
	var bad: int = 0
	var spacing: float = service.get_sample_spacing()
	var reach: int = ceili((pool.z * 1.3 + 0.5) / spacing)
	var center := Vector2i(service.world_to_grid(Vector2(pool.x, pool.y)).round())
	for z: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var place: Vector2 = service.grid_to_world(center + Vector2i(x, z))
			if _depth(service, place) <= 0.0:
				continue
			wet += 1
			for n: int in 12:
				for step: float in [0.25, WATER.mud_ring_m - TerrainChunkData.SHORE_M]:
					var near: Vector2 = place + Vector2.from_angle(n * TAU / 12.0) * step
					var surface: SurfaceSample = service.get_surface_sample(Vector3(near.x, 0.0, near.y))
					if surface.moisture < MUD_MOISTURE or surface.material.material_id != 1:
						bad += 1
	check(wet > 20, "hay agua en %s: %d muestras" % [pool, wet])
	check(bad == 0, "falta barro alrededor de %s en %d puntos" % [pool, bad])


func _depth(service: TerrainService, place: Vector2) -> float:
	return service.get_surface_sample(Vector3(place.x, 0.0, place.y)).water_depth


func _create_generator(pool: Vector4) -> SpikeTerrainGenerator:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	generator.water = WATER
	generator.pools = [pool]
	return generator


func _get_valley_generator() -> RegionGenerator:
	var session: Node = VALLEY.instantiate()
	var generator: RegionGenerator = (session.get_node("Terrain") as TerrainWorld).generator
	session.free()
	return generator
