extends TestCase
## Consulta de altura, normal y propiedades sin escena ni física.


func test_plane_is_exact() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 9, 0.5)
	data.surface_material.fill(1)
	for i: int in data.heights.size():
		var p: Vector2 = data.sample_to_local(data.get_sample_coords(i))
		data.heights[i] = 1.0 + 0.5 * p.x - 0.25 * p.y
	var query := SurfaceQueryService.new(TerrainFixture.PALETTE)
	var expected: Vector3 = Vector3(-0.5, 1.0, 0.25).normalized()
	for point: Vector2 in [Vector2(0.1, 0.1), Vector2(-1.3, 0.77), Vector2(1.9, -1.9), Vector2(2, 2)]:
		var surface: SurfaceSample = query.sample(data, point)
		check_near(surface.height, 1.0 + 0.5 * point.x - 0.25 * point.y, 1e-5, "altura %s" % point)
		check(surface.normal.is_equal_approx(expected), "normal %s" % point)


func test_surface_properties() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 33, 0.5)
	var lane: SurfaceSample = service.get_surface_sample(Vector3.ZERO)
	var ground: SurfaceSample = service.get_surface_sample(Vector3(7, 0, 0))
	check(lane.material.display_name == "Tierra", "material")
	check(lane.moisture > ground.moisture, "el barro está más húmedo")
	check(lane.get_strength_kpa() < ground.get_strength_kpa(), "el barro resiste menos")
	check(lane.get_friction() < ground.get_friction(), "el barro agarra menos")
	check_near(lane.loose_depth, 0.0, 1e-6, "sin material suelto")


func test_outside_loaded_terrain() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 9, 1.0)
	check(service.get_surface_sample(Vector3(4.01, 0, 0)) == null, "fuera devuelve null")
	check(service.get_surface_sample(Vector3(4, 0, 4)) != null, "la esquina final es terreno")
	check(service.get_surface_sample(Vector3(4, 0, 1.3)) != null, "el borde final es terreno")
	check(service.get_surface_sample(Vector3(-4, 0, -4)) != null, "la esquina inicial es terreno")
	check(service.get_surface_sample(Vector3(4, 0, 9)) == null, "la prolongación del borde no")
	check(service.get_chunk_data(Vector2i(1, 0)) == null, "chunk no cargado")
