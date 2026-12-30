extends TestCase
## Consulta de altura, normal y propiedades sin escena ni física.

const PALETTE: MaterialPalette = preload("res://resources/materials/spike_palette.tres")


func test_plane_is_exact() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 9, 0.5)
	for i: int in data.heights.size():
		var p: Vector2 = data.sample_to_local(data.get_sample_coords(i))
		data.heights[i] = 1.0 + 0.5 * p.x - 0.25 * p.y
	var query := SurfaceQueryService.new(PALETTE)
	var expected: Vector3 = Vector3(-0.5, 1.0, 0.25).normalized()
	for point: Vector2 in [Vector2(0.1, 0.1), Vector2(-1.3, 0.77), Vector2(1.9, -1.9), Vector2(2, 2)]:
		var surface: SurfaceSample = query.sample(data, point)
		check_near(surface.height, 1.0 + 0.5 * point.x - 0.25 * point.y, 1e-5, "altura %s" % point)
		check(surface.normal.is_equal_approx(expected), "normal %s" % point)


func test_surface_properties() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 3, 1.0)
	data.material_ids.fill(1)
	data.material_ids[data.get_sample_index(Vector2i(2, 1))] = 2
	data.moisture[data.get_sample_index(Vector2i(2, 1))] = 1.0
	var query := SurfaceQueryService.new(PALETTE)
	check(query.sample(data, Vector2(0.2, 0)).material.display_name == "Tierra", "tierra")
	check(query.sample(data, Vector2(0.8, 0)).material.display_name == "Barro", "barro")
	check_near(query.sample(data, Vector2(0.8, 0)).moisture, 0.8, 1e-5, "humedad interpolada")


func test_outside_loaded_terrain() -> void:
	var service := TerrainService.new(8.0, PALETTE)
	service.add_chunk(TerrainChunkData.new(Vector2i.ZERO, 9, 1.0))
	check(service.get_surface_sample(Vector3(4.01, 0, 0)) == null, "fuera devuelve null")
	check(service.get_surface_sample(Vector3(4, 0, 4)) != null, "la esquina final es terreno")
	check(service.get_surface_sample(Vector3(-4, 0, -4)) != null, "la esquina inicial es terreno")
	check(service.get_chunk_data(Vector2i(1, 0)) == null, "chunk no cargado")
