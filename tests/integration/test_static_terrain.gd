extends TestCase
## Criterio de salida de la Fase 1: malla, consulta y colisión comparten
## coordenadas y elevación. Se comparan en puntos al azar, casi todos entre
## muestras, sobre un relieve irregular que delata una diagonal equivocada.

const CHUNK_SCENE: PackedScene = preload("res://scenes/terrain/terrain_chunk.tscn")
const PALETTE: MaterialPalette = preload("res://resources/materials/spike_palette.tres")
const POINTS: int = 500
## 1 mm: muy por debajo de lo que se ve o nota una rueda.
const TOLERANCE_M: float = 0.001


func test_agreement_at_0_5_m() -> void:
	await _compare(65, 0.5)


func test_agreement_at_0_25_m() -> void:
	await _compare(129, 0.25)


func test_agreement_at_0_125_m() -> void:
	await _compare(257, 0.125)


func test_agreement_after_rebuild() -> void:
	var data: TerrainChunkData = _rough_data(33, 0.25, 1)
	var chunk: TerrainChunk = await _spawn(data)
	data.heights = _rough_data(33, 0.25, 2).heights
	chunk.rebuild(data, PALETTE)
	_check_points(chunk, data)
	await _free_node(chunk)


func test_body_rests_on_surface() -> void:
	var data := TerrainChunkData.new(Vector2i.ZERO, 33, 0.25)
	data.heights.fill(1.5)
	var chunk: TerrainChunk = await _spawn(data)
	var ball := RigidBody3D.new()
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	collision.shape = sphere
	ball.add_child(collision)
	ball.position = Vector3(0.1, 2.5, 0.1)
	tree.root.add_child(ball)
	for i: int in 180:
		await tree.physics_frame
	# Jolt deja que los cuerpos en reposo penetren hasta este margen (2 cm).
	var slop: float = ProjectSettings.get_setting(
			"physics/jolt_physics_3d/simulation/penetration_slop")
	check_near(ball.position.y, 1.9, slop + 0.002, "altura de una bola de 0,4 m en reposo")
	await _free_node(ball)
	await _free_node(chunk)


func test_neighbours_share_border() -> void:
	var generator := SpikeTerrainGenerator.new()
	generator.ground_material = PALETTE.materials[0]
	generator.lane_material = PALETTE.materials[1]
	var left: TerrainChunkData = generator.generate(Vector2i.ZERO, 33, 0.25)
	var right: TerrainChunkData = generator.generate(Vector2i(1, 0), 33, 0.25)
	for z: int in 33:
		check(left.heights[left.get_sample_index(Vector2i(32, z))]
				== right.heights[right.get_sample_index(Vector2i(0, z))], "borde en fila %d" % z)


func _compare(resolution: int, spacing: float) -> void:
	var data: TerrainChunkData = _rough_data(resolution, spacing, 7)
	var chunk: TerrainChunk = await _spawn(data)
	_check_points(chunk, data)
	await _free_node(chunk)


func _check_points(chunk: TerrainChunk, data: TerrainChunkData) -> void:
	var query := SurfaceQueryService.new(PALETTE)
	var mesh: TriangleMesh = (chunk.get_node("Mesh") as MeshInstance3D).mesh.generate_triangle_mesh()
	var space: PhysicsDirectSpaceState3D = tree.root.world_3d.direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var half: float = data.get_size() * 0.5 - 0.01
	for i: int in POINTS:
		var point := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var from := Vector3(point.x, 20.0, point.y)
		var surface: SurfaceSample = query.sample(data, point)
		var visual: Dictionary = mesh.intersect_ray(from, Vector3.DOWN)
		var physical: Dictionary = space.intersect_ray(
				PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0))
		check(not visual.is_empty(), "la malla cubre %s" % point)
		check(not physical.is_empty(), "la colisión cubre %s" % point)
		if visual.is_empty() or physical.is_empty():
			continue
		var visual_point: Vector3 = visual["position"]
		var physical_point: Vector3 = physical["position"]
		var physical_normal: Vector3 = physical["normal"]
		check_near(visual_point.y, surface.height, TOLERANCE_M, "malla en %s" % point)
		check_near(physical_point.y, surface.height, TOLERANCE_M, "colisión en %s" % point)
		check(physical_normal.dot(surface.normal) > 0.999, "normal en %s" % point)


## Alturas al azar de hasta 20 cm entre muestras, más una pendiente.
func _rough_data(resolution: int, spacing: float, random_seed: int) -> TerrainChunkData:
	var data := TerrainChunkData.new(Vector2i.ZERO, resolution, spacing)
	data.material_ids.fill(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	for i: int in data.heights.size():
		var p: Vector2 = data.sample_to_local(data.get_sample_coords(i))
		data.heights[i] = p.x * 0.1 - p.y * 0.05 + rng.randf_range(0.0, 0.2)
	return data


func _spawn(data: TerrainChunkData) -> TerrainChunk:
	var chunk: TerrainChunk = CHUNK_SCENE.instantiate()
	tree.root.add_child(chunk)
	chunk.rebuild(data, PALETTE)
	await tree.physics_frame
	await tree.physics_frame
	return chunk


func _free_node(node: Node) -> void:
	node.queue_free()
	await tree.physics_frame
	await tree.physics_frame
