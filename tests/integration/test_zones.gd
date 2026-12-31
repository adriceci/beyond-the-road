extends TestCase
## Carga por zonas: la colisión solo existe cerca de quien se mueve y la malla pierde detalle
## de lejos. Los datos no cambian.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")


func test_coarse_meshes_have_no_cracks() -> void:
	var fine: int = _count_border(TerrainMeshBuilder.build_grid(17, 0.25), 17)
	for step: int in [2, 4, 8]:
		var mesh: ArrayMesh = TerrainMeshBuilder.build_grid(17, 0.25, step)
		check(_count_border(mesh, 17) == fine, "paso %d: el borde usa todas las muestras" % step)
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var area: float = 0.0
		var flipped: int = 0
		for i: int in range(0, indices.size(), 3):
			var turn: float = (points[indices[i + 1]] - points[indices[i]]).cross(points[indices[i + 2]] - points[indices[i]]).y
			area += absf(turn) * 0.5
			flipped += int(turn > 0.0)
		check(absf(area - 16.0) < 0.001 and flipped in [0, indices.size() / 3], "paso %d: cubre todo una vez (%.3f, %d)" % [step, area, flipped])
		check(points.size() == 17 * 17, "los vértices son las muestras")


func test_collision_follows_the_vehicle() -> void:
	var session: SpikeSession = VALLEY.instantiate()
	session.saves = SaveGameService.new("user://test_zones")
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 120)
	var zones: ZoneLoader = session.terrain.zones
	var total: int = session.terrain.chunk_ids.size()
	check(zones.get_loaded_count() < total / 2 and zones.get_loaded_count() > 8, "cargados %d de %d" % [zones.get_loaded_count(), total])
	var far: Vector2i = session.terrain.service.world_to_chunk(Vector3(0.0, 0.0, -200.0))
	check(not session.terrain.get_chunk(far).has_collision(), "lejos no hay colisión")
	# El suelo cambia sin estar cargado: al volver, la colisión es la nueva.
	var spot := Vector3(0.0, 0.0, -208.0)
	spot.x = (session.terrain.generator as RegionGenerator).get_road_point(spot.z).x
	check(session.terrain.deformation.deposit(Vector2(spot.x, spot.z), 2.0, 900.0, 1, 0.1, true).ok, "deposita lejos")
	await TerrainFixture.wait_ticks(tree, 3)
	spot.y = session.terrain.service.get_surface_sample(spot).height
	session.vehicle.reset_to(spot, 0.0)
	await TerrainFixture.wait_ticks(tree, 90)
	check(session.vehicle.wheels.all(func(wheel: VehicleWheel) -> bool: return wheel.grounded), "cae sobre suelo firme")
	check(absf(session.vehicle.global_position.y - spot.y) < 0.9, "y no lo atraviesa: %.2f" % (session.vehicle.global_position.y - spot.y))
	var hit: Dictionary = session.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(spot + Vector3(3.0, 5.0, 0.0), spot + Vector3(3.0, -5.0, 0.0), 1))
	var there: Vector3 = spot + Vector3(3.0, 0.0, 0.0)
	check(not hit.is_empty() and absf(hit["position"].y - session.terrain.service.get_surface_sample(there).height) < 0.01, "colisión y datos coinciden")
	await TerrainFixture.free_nodes(tree, [session])


func test_a_loose_log_keeps_its_ground() -> void:
	var session: SpikeSession = VALLEY.instantiate()
	session.saves = SaveGameService.new("user://test_zones")
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 30)
	var at := Vector3(8.0, 0.0, -200.0)
	at.y = session.terrain.service.get_surface_sample(at).height + 1.5
	var wood: WoodLog = session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.0, 2.0, false,
			Transform3D(Basis(Vector3.BACK, PI * 0.5), at))
	await TerrainFixture.wait_ticks(tree, 300)
	var ground: float = session.terrain.service.get_surface_sample(wood.global_position).height
	check(wood.global_position.y > ground - 0.05, "el tronco se queda sobre el suelo: %.2f" % (wood.global_position.y - ground))
	await TerrainFixture.free_nodes(tree, [session])


## La hierba es lo que más cuesta dibujar: ninguna calidad puede dejarla sin límite.
func test_grass_always_ends() -> void:
	for quality: int in GameSettings.QUALITY_NAMES:
		check(GameSettings.GRASS[quality] > 5.0 and GameSettings.GRASS[quality] <= 30.0, "calidad %d: %.0f m" % [quality, GameSettings.GRASS[quality]])


func _count_border(mesh: ArrayMesh, n: int) -> int:
	var used: Dictionary[int, bool] = {}
	for index: int in mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
		if index % n in [0, n - 1] or index / n in [0, n - 1]:
			used[index] = true
	return used.size()
