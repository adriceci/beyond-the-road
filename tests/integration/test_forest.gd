extends TestCase
## Fase B, B-08, B-09 y B-12: árboles y rocas son obstáculos fijos.

const IDS: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]


static func _obstacle(kind: Obstacle.Kind, point: Vector2) -> Obstacle:
	var result := Obstacle.new()
	result.kind = kind
	result.position = point
	result.scale = 1.0
	result.radius = ForestGenerator.ROCK_RADIUS_M if kind == Obstacle.Kind.ROCK \
			else ForestGenerator.TRUNK_RADIUS_M
	return result


## Terreno llano con un solo obstáculo.
func _spawn_with(obstacle: Obstacle) -> TerrainWorld:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			tree, TerrainFixture.flat_generator(), 129, 0.125)
	world.obstacles = ObstacleMap.new()
	world.obstacles.add(obstacle)
	world.deformation.obstacles = world.obstacles
	var forest := Forest.new()
	world.add_child(forest)
	forest.setup(world.obstacles)
	forest.settle(world.service, world.generator.soil_depth)
	await TerrainFixture.wait_ticks(tree, 2)
	return world


## B-08.
func test_b08_vehicle_does_not_pass_through() -> void:
	for kind: Obstacle.Kind in [Obstacle.Kind.WIDE_FIR, Obstacle.Kind.ROCK]:
		var world: TerrainWorld = await _spawn_with(_obstacle(kind, Vector2(0.2, 0)))
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 5))
		vehicle.throttle = 1.0
		await TerrainFixture.wait_ticks(tree, 240)
		check(vehicle.position.z > 1.0, "se detiene delante (tipo %d): z = %.2f" % [kind, vehicle.position.z])
		check(vehicle.position.y < 1.6 and vehicle.global_basis.y.y > 0.8, "sin salir despedido")
		vehicle.throttle = -1.0
		await TerrainFixture.wait_ticks(tree, 180)
		check(vehicle.position.z > 3.0, "puede volver atrás (tipo %d): z = %.2f" % [kind, vehicle.position.z])
		await TerrainFixture.free_nodes(tree, [vehicle, world])


## B-08, a pie.
func test_b08_player_does_not_pass_through() -> void:
	for kind: Obstacle.Kind in [Obstacle.Kind.SLIM_FIR, Obstacle.Kind.ROCK]:
		var world: TerrainWorld = await _spawn_with(_obstacle(kind, Vector2(0, 0)))
		var player: PlayerController = (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate()
		tree.root.add_child(player)
		player.terrain = world.service
		player.set_active(true)
		player.place(Vector3(0, world.service.get_surface_sample(Vector3(0, 0, 3)).height, 3), 0.0)
		player.move_input = Vector2(0, -1)
		await TerrainFixture.wait_ticks(tree, 150)
		check(player.position.z > 0.2 or absf(player.position.x) > 0.3,
				"no lo atraviesa (tipo %d): %s" % [kind, player.position])
		check(player.position.y < world.service.get_surface_sample(player.position).height + 0.3, "ni se sube")
		await TerrainFixture.free_nodes(tree, [player, world])


## B-09: todas las operaciones se rechazan y no cambia nada.
func test_b09_ground_near_obstacles_is_protected() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 129, 0.125)
	var deformation := DeformationService.new(service)
	deformation.obstacles = ObstacleMap.new()
	deformation.obstacles.add(_obstacle(Obstacle.Kind.SLIM_FIR, Vector2(0, 0)))
	deformation.obstacles.add(_obstacle(Obstacle.Kind.ROCK, Vector2(5, 5)))
	var data: TerrainChunkData = service.get_chunk_data(Vector2i.ZERO)
	var before: PackedFloat64Array = data.layer_mass.duplicate()
	# Tronco de 0,15 m, 0,6 m protegidos y 0,5 m de zona de trabajo: 1,25 m.
	for point: Vector2 in [Vector2(0, 0), Vector2(1.2, 0), Vector2(5, 3.4)]:
		for result: MutationResult in [deformation.excavate(point, 0.5, 10.0),
				deformation.deposit(point, 0.5, 10.0, 1, 0.1), deformation.level(point, 0.5, 0.5),
				deformation.compact(point, 0.5, 0.5)]:
			check(not result.ok and result.error.contains("Demasiado cerca"), "rechazada en %s" % point)
	check(data.layer_mass == before, "nada cambia")
	check(deformation.excavate(Vector2(5, 3.4), 0.5, 10.0).error.contains("roca"), "dice qué es")
	check(deformation.excavate(Vector2(1.3, 0), 0.5, 10.0).ok, "algo más lejos sí se puede")


## B-12.
func test_b12_forest_is_always_the_same_and_leaves_the_road_free() -> void:
	var session: SpikeSession = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	var world: TerrainWorld = session.get_node("Terrain")
	var terrain: SpikeTerrainGenerator = world.generator
	var forest: ForestGenerator = world.forest_generator
	var paths: Array[PackedVector2Array] = terrain.get_detour_paths()
	session.free()
	var bounds := Rect2(-24, -24, 48, 48)
	var first: ObstacleMap = forest.generate(terrain, bounds)
	var second: ObstacleMap = forest.generate(terrain, bounds)
	check(first.obstacles.size() > 80, "hay bosque: %d" % first.obstacles.size())
	check(first.obstacles.size() == second.obstacles.size(), "misma cantidad")
	for i: int in first.obstacles.size():
		var obstacle: Obstacle = first.obstacles[i]
		check(obstacle.position == second.obstacles[i].position and obstacle.kind == second.obstacles[i].kind,
				"mismo sitio")
		check(not terrain.is_reserved(obstacle.position, obstacle.radius, paths), "%s estorba" % obstacle.position)


func test_obstacles_stand_on_the_ground() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.rough_generator()
	var world := TerrainWorld.new()
	world.chunk_scene = TerrainFixture.CHUNK_SCENE
	world.palette = TerrainFixture.PALETTE
	world.generator = generator
	world.forest_generator = ForestGenerator.new()
	world.resolution = 65
	world.sample_spacing = 0.25
	world.chunk_ids = IDS
	tree.root.add_child(world)
	await TerrainFixture.wait_ticks(tree, 2)
	check(world.obstacles.obstacles.size() > 10, "hay obstáculos")
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for obstacle: Obstacle in world.obstacles.obstacles:
		var ground: float = world.service.get_surface_sample(
				Vector3(obstacle.position.x, 0, obstacle.position.y)).height
		var at := Vector3(obstacle.position.x, ground + 0.25, obstacle.position.y)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				at + Vector3(2, 0, 0), at, Forest.OBSTACLE_LAYER))
		check(not hit.is_empty(), "se choca a ras de suelo en %s" % obstacle.position)
	await TerrainFixture.free_nodes(tree, [world])


## La cámara se acerca cuando un tronco tapa el vehículo.
func test_camera_avoids_trunks() -> void:
	var world: TerrainWorld = await _spawn_with(_obstacle(Obstacle.Kind.WIDE_FIR, Vector2(0, 4)))
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0, 0))
	var camera := FollowCamera.new()
	camera.target = vehicle
	camera.terrain = world
	tree.root.add_child(camera)
	check_near(camera.global_position.distance_to(vehicle.global_position + Vector3.UP * 0.8),
			camera.distance, 0.05, "al empezar, a su distancia")
	await TerrainFixture.wait_ticks(tree, 60)
	check(camera.global_position.z < 4.0, "delante del tronco: z = %.2f" % camera.global_position.z)
	camera.orbit(Vector2(500, 0))
	await TerrainFixture.wait_ticks(tree, 240)
	check_near(camera.global_position.distance_to(vehicle.global_position + Vector3.UP * 0.8),
			camera.distance, 0.15, "sin nada delante vuelve a su sitio")
	await TerrainFixture.free_nodes(tree, [camera, vehicle, world])


## Una partida anterior puede tener al vehículo donde ahora hay un árbol.
func test_loading_never_leaves_the_vehicle_inside_a_tree() -> void:
	var session: SpikeSession = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 30)
	var tree_place: Vector2 = session.terrain.obstacles.obstacles[-1].position
	var state: Dictionary = bytes_to_var(var_to_bytes(WorldSnapshot.capture(session)))
	var ground := Vector3(tree_place.x, 0, tree_place.y)
	ground.y = session.terrain.service.get_surface_sample(ground).height
	state["vehicle"]["transform"] = Transform3D(Basis.IDENTITY, ground + Vector3.UP * 0.7)
	state["walking"] = true
	state["player"]["position"] = ground
	check(WorldSnapshot.restore(session, state).is_empty(), "se carga")
	var spawn: Vector3 = session.vehicle_spawn.global_position
	check(Vector2(session.vehicle.position.x - spawn.x, session.vehicle.position.z - spawn.z).length() < 0.5,
			"el vehículo vuelve al camino")
	check(session.is_near_vehicle(), "y el personaje, a su lado")
	# Si no hay ningún árbol encima, se respeta la posición guardada.
	state["vehicle"]["transform"] = Transform3D(Basis.IDENTITY, Vector3(0.5, 1.0, -6.0))
	state["player"]["position"] = Vector3(2.0, 0.0, 6.0)
	check(WorldSnapshot.restore(session, state).is_empty(), "se carga otra vez")
	check_near(session.vehicle.position.z, -6.0, 0.1, "sitio libre: no se mueve")
	check_near(session.player.position.z, 6.0, 0.1, "ni el personaje")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [session])
