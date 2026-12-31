class_name TerrainFixture
extends RefCounted
## Construye terrenos y vehículos para las pruebas.

const CHUNK_SCENE: PackedScene = preload("res://scenes/terrain/terrain_chunk.tscn")
const VEHICLE_SCENE: PackedScene = preload("res://scenes/vehicle/test_vehicle.tscn")
const PALETTE: MaterialPalette = preload("res://resources/materials/spike_palette.tres")
const EARTH: MaterialDefinition = preload("res://resources/materials/earth.tres")
const GRAVEL: MaterialDefinition = preload("res://resources/materials/gravel.tres")


static func flat_generator() -> SpikeTerrainGenerator:
	var generator := SpikeTerrainGenerator.new()
	generator.material = EARTH
	generator.slope = 0.0
	generator.undulation = 0.0
	return generator


static func rough_generator() -> SpikeTerrainGenerator:
	var generator := RoughTerrainGenerator.new()
	generator.material = EARTH
	return generator


## Terreno sin escena, para pruebas que no necesitan física.
static func create_service(generator: SpikeTerrainGenerator, resolution: int, spacing: float,
		ids: Array[Vector2i] = [Vector2i.ZERO]) -> TerrainService:
	var service := TerrainService.new(resolution, spacing, PALETTE)
	for id: Vector2i in ids:
		service.add_chunk(generator.generate(id, resolution, spacing))
	return service


## Terreno completo, con malla y colisión listas para consultar.
static func spawn_world(tree: SceneTree, generator: SpikeTerrainGenerator, resolution: int,
		spacing: float, ids: Array[Vector2i] = [Vector2i.ZERO]) -> TerrainWorld:
	var world := TerrainWorld.new()
	world.chunk_scene = CHUNK_SCENE
	world.palette = PALETTE
	world.generator = generator
	world.resolution = resolution
	world.sample_spacing = spacing
	world.chunk_ids = ids
	tree.root.add_child(world)
	await wait_ticks(tree, 2)
	return world


static func spawn_vehicle(tree: SceneTree, world: TerrainWorld, point: Vector2,
		cargo: float = 0.0) -> TestVehicleController:
	var vehicle: TestVehicleController = VEHICLE_SCENE.instantiate()
	tree.root.add_child(vehicle)
	vehicle.terrain = world.service
	vehicle.set_cargo_mass(cargo)
	var ground: Vector3 = Vector3(point.x, 0.0, point.y)
	ground.y = world.service.get_surface_sample(ground).height
	vehicle.reset_to(ground, 0.0)
	await wait_ticks(tree, 90)
	return vehicle


static func attach_wheel_deformation(tree: SceneTree, world: TerrainWorld,
		vehicle: TestVehicleController, interval_ticks: int = 3) -> WheelDeformationSystem:
	var system := WheelDeformationSystem.new()
	system.vehicle = vehicle
	system.terrain = world
	system.interval_ticks = interval_ticks
	tree.root.add_child(system)
	return system


## Recorre el terreno hacia -Z a velocidad casi constante, desde from_z hasta to_z.
## Devuelve la aceleración media aplicada, de 0 a 1.
static func drive_pass(tree: SceneTree, world: TerrainWorld, vehicle: TestVehicleController,
		x: float, from_z: float, to_z: float, speed: float) -> float:
	var ground := Vector3(x, 0.0, from_z)
	ground.y = world.service.get_surface_sample(ground).height
	vehicle.reset_to(ground, 0.0)
	await wait_ticks(tree, 60)
	var effort: float = 0.0
	var ticks: int = 0
	while vehicle.position.z > to_z and ticks < 1200:
		vehicle.throttle = clampf((speed - vehicle.get_forward_speed()) * 0.4, 0.0, 1.0)
		vehicle.steering = clampf((vehicle.position.x - x) * -0.5 + vehicle.rotation.y * 1.5, -1.0, 1.0)
		effort += vehicle.throttle
		ticks += 1
		await tree.physics_frame
	vehicle.throttle = 0.0
	vehicle.steering = 0.0
	return effort / maxf(ticks, 1)


## Cubre un rectángulo del plano XZ con una capa uniforme.
static func lay(world: TerrainWorld, area: Rect2, material: MaterialDefinition, depth: float,
		compaction: float) -> MutationResult:
	var mutation := TerrainMutation.new(TerrainMutation.Operation.DEPOSIT)
	mutation.material_id = material.material_id
	var from := Vector2i(world.service.world_to_grid(area.position).ceil())
	var to := Vector2i(world.service.world_to_grid(area.end).floor())
	for z: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var column: TerrainColumn = world.service.read_column(Vector2i(x, z))
			var mass: float = depth * column.area * material.get_density(compaction)
			column.layers.append(TerrainLayer.create(material, mass, compaction, 0.1))
			mutation.columns.append(column)
			mutation.mass_delta += mass
	return world.service.apply_mutation(mutation)


static func wait_ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame


## Espera, como haría un jugador, a que acabe de subir, bajar o mover carga.
static func wait_free(tree: SceneTree, session: SpikeSession) -> void:
	for i: int in 240:
		if not session.is_busy():
			return
		await tree.physics_frame


static func free_nodes(tree: SceneTree, nodes: Array[Node]) -> void:
	for node: Node in nodes:
		node.queue_free()
	await wait_ticks(tree, 2)


## Triángulos tal como los dibuja la GPU: malla plana más altura de la textura.
static func get_visual_mesh(chunk: TerrainChunk, resolution: int) -> TriangleMesh:
	var mesh: ArrayMesh = (chunk.get_node("Mesh") as MeshInstance3D).mesh
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	for index: int in indices:
		var vertex: Vector3 = vertices[index]
		vertex.y = chunk.get_visual_height(Vector2i(index % resolution, index / resolution))
		faces.append(chunk.position + vertex)
	var result := TriangleMesh.new()
	result.create_from_faces(faces)
	return result


## Compara malla, consulta y colisión en puntos al azar. Devuelve los desacuerdos.
static func find_mismatches(world: TerrainWorld, points: int, tolerance: float) -> PackedStringArray:
	var problems := PackedStringArray()
	# De lejos no hay colisión y la malla salta muestras: aquí se compara todo cargado.
	for id: Vector2i in world.chunk_ids:
		world.get_chunk(id).set_collision(true)
		world.get_chunk(id).set_detail(0)
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for id: Vector2i in world.chunk_ids:
		var mesh: TriangleMesh = get_visual_mesh(world.get_chunk(id), world.resolution)
		var origin: Vector3 = world.service.get_chunk_origin(id)
		var half: float = world.service.get_chunk_size() * 0.5 - 0.01
		for i: int in points:
			var from: Vector3 = origin + Vector3(
					rng.randf_range(-half, half), 20.0, rng.randf_range(-half, half))
			var surface: SurfaceSample = world.service.get_surface_sample(from)
			var visual: Dictionary = mesh.intersect_ray(from, Vector3.DOWN)
			var physical: Dictionary = space.intersect_ray(
					PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1))
			if visual.is_empty() or physical.is_empty():
				problems.append("hueco en %s" % from)
				continue
			var visual_point: Vector3 = visual["position"]
			var physical_point: Vector3 = physical["position"]
			var physical_normal: Vector3 = physical["normal"]
			if absf(visual_point.y - surface.height) > tolerance:
				problems.append("malla en %s: %f y %f" % [from, visual_point.y, surface.height])
			if absf(physical_point.y - surface.height) > tolerance:
				problems.append("colisión en %s: %f y %f" % [from, physical_point.y, surface.height])
			if physical_normal.dot(surface.normal) < 0.999:
				problems.append("normal en %s" % from)
	return problems


## Pone en los siete primeros huecos las herramientas de la zona de pruebas, que en el valle
## se compran.
static func give_classic_tools(session: SpikeSession) -> void:
	var ids := PackedStringArray(SaveVersionMigrator.FREE_TOOLS)
	var slots: PackedStringArray = ids.duplicate()
	slots.resize(Toolbox.SLOT_COUNT)
	session.tools.toolbox.restore({"owned": ids, "slots": slots})
