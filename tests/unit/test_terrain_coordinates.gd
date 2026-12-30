extends TestCase
## UT-001 y UT-002: índices de muestra y conversión entre mundo y chunk.


func test_ut001_index_round_trip() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 9, 0.25)
	for i: int in data.heights.size():
		check(data.get_sample_index(data.get_sample_coords(i)) == i, "índice %d" % i)
	check(data.get_sample_index(Vector2i(8, 0)) == 8, "X avanza dentro de la fila")
	check(data.get_sample_index(Vector2i(0, 1)) == 9, "Z avanza de fila en fila")


func test_ut001_index_out_of_bounds() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 9, 0.25)
	for coords: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(9, 0), Vector2i(0, 9)]:
		check(data.get_sample_index(coords) == -1, "%s está fuera" % coords)


func test_ut002_world_round_trip() -> void:
	for spacing: float in [0.5, 0.25, 0.125]:
		var data := TerrainChunkData.new(Vector2i(-2, 3), 17, spacing)
		var service := TerrainService.new(17, spacing, MaterialPalette.new())
		for i: int in data.heights.size():
			var coords: Vector2i = data.get_sample_coords(i)
			var local: Vector2 = data.sample_to_local(coords)
			var world: Vector3 = service.get_chunk_origin(data.chunk_id) \
					+ Vector3(local.x, 5.0, local.y)
			var back: Vector2 = service.world_to_local(world, data.chunk_id)
			check(data.local_to_sample(back) == coords, "muestra %s a %.3f m" % [coords, spacing])


func test_ut002_chunk_ownership() -> void:
	var service := TerrainService.new(129, 0.25, MaterialPalette.new())
	check(service.world_to_chunk(Vector3.ZERO) == Vector2i.ZERO, "centro")
	check(service.world_to_chunk(Vector3(15.99, 0, -16)) == Vector2i.ZERO, "interior")
	check(service.world_to_chunk(Vector3(16, 0, 0)) == Vector2i(1, 0), "límite: chunk mayor")
	check(service.world_to_chunk(Vector3(-16.01, 0, 0)) == Vector2i(-1, 0), "lado negativo")
