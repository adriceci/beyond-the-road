extends TestCase
## Restos del MVP: reparto de la carga, volumen, procedencia, drenaje, abolladuras, ramas y
## guardado automático.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const WATER: WaterDefinition = preload("res://resources/materials/water.tres")
const FOLDER: String = "user://test_expansion"


func test_cargo_moves_the_center_of_mass() -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, TerrainFixture.flat_generator(), 129, 0.25)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2.ZERO)
	var empty: Vector3 = vehicle.center_of_mass
	var front: float = vehicle.wheels[0].load_n / vehicle.wheels[2].load_n
	vehicle.set_cargo_mass(500.0)
	await TerrainFixture.wait_ticks(tree, 90)
	check(vehicle.center_of_mass.z > empty.z + 0.15, "hacia atrás")
	check(vehicle.center_of_mass.y > empty.y + 0.05, "y hacia arriba")
	check(vehicle.wheels[0].load_n / vehicle.wheels[2].load_n < front * 0.85, "pesa más detrás")
	await TerrainFixture.free_nodes(tree, [vehicle, world])


func test_volume_and_origin() -> void:
	var bag := MaterialInventory.new("bag", 500.0)
	bag.limit_volume(0.1, TerrainFixture.PALETTE)
	check(not bag.add(1, 200.0, 0.1), "no cabe por volumen")
	check(bag.add(2, 60.0, 0.1, {"el derrumbe": 60.0}) and bag.add(2, 20.0, 0.1, {"el camino": 20.0}), "cabe")
	check(bag.get_main_origin(2) == "el derrumbe", "se sabe de dónde sale")
	bag.remove(2, 40.0)
	check_near(bag.get_mass_from(2, "el derrumbe"), 30.0, 0.001, "se saca en proporción")
	check(MaterialInventory.is_valid_state(bag.to_dictionary()), "se puede guardar")


func test_ditch_drains_a_pool() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.lane_width = 0.0
	generator.water = WATER
	generator.pools = [Vector4(0.0, 0.0, 1.0, 0.12)]
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.125)
	await TerrainFixture.wait_ticks(tree, 60)
	check(_depth(world) > 0.1, "sin zanja, el agua sigue ahí")
	for i: int in 14:
		for n: int in 3:
			world.deformation.excavate(Vector2(0.6 + i * 0.2, 0.0), 0.35, 16.0)
	await TerrainFixture.wait_ticks(tree, 60 * 20)
	check(_depth(world) < 0.02, "la zanja lo vacía: quedan %.3f m" % _depth(world))
	var before: float = world.service.get_surface_sample(Vector3(0.0, 0.0, -0.8)).moisture
	await TerrainFixture.wait_ticks(tree, 60 * 30)
	check(world.service.get_surface_sample(Vector3(0.0, 0.0, -0.8)).moisture < before - 0.1, "y el barro se seca")
	await TerrainFixture.free_nodes(tree, [world])


func test_crash_dents_the_body() -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, TerrainFixture.flat_generator(), 129, 0.25)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0.0, 6.0))
	var chassis: MeshInstance3D = vehicle.find_child("Chassis", true, false)
	var original: Mesh = chassis.mesh
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 4, 1)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = Forest.OBSTACLE_LAYER
	tree.root.add_child(wall)
	vehicle.linear_velocity = Vector3(0, 0, -7)
	await TerrainFixture.wait_ticks(tree, 60)
	check(vehicle.dents.places.size() > 0 and chassis.mesh != original, "queda abollado")
	if vehicle.dents.places.size() > 0:
		check(vehicle.dents.places[0].z < -1.0, "por delante: %s" % vehicle.dents.places[0])
	check(BodyDents.is_valid(vehicle.dents.to_dictionary()), "se puede guardar")
	vehicle.dents.repair()
	check(chassis.mesh == original, "el taller lo endereza")
	await TerrainFixture.free_nodes(tree, [vehicle, world, wall])


func test_valley_branches_and_slots() -> void:
	var session: SpikeSession = VALLEY.instantiate()
	session.saves = SaveGameService.new(FOLDER)
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 30)
	var branches: Array[Breakable] = session.terrain.roadside.pieces.filter(
			func(piece: Breakable) -> bool: return piece.kind == Breakable.Kind.BRANCH)
	check(branches.size() >= 4, "hay ramas: %d" % branches.size())
	var branch: Breakable = branches[0]
	var tip: Vector3 = branch.global_transform * Vector3(branch.length * 0.7, 0.0, 0.0)
	var ahead := Vector3(0, 0, 3)
	tip.y = session.terrain.service.get_surface_sample(tip + ahead).height
	session.vehicle.reset_to(tip + ahead, 0.0)
	await TerrainFixture.wait_ticks(tree, 40)
	session.vehicle.linear_velocity = Vector3(0, 0, -4)
	await TerrainFixture.wait_ticks(tree, 60)
	check(branch.is_broken, "el vehículo la rompe")
	check(session.vehicle.linear_velocity.length() > 1.0 or session.vehicle.global_position.z < tip.z, "y casi no lo frena")

	session.autosave_enabled = true
	session.contracts.earn(50)
	var limit: int = Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < limit:
		await tree.process_frame
		if session.saves.has_save(SaveSlots.AUTOSAVE) and not session.is_saving():
			break
	check(session.saves.has_save(SaveSlots.AUTOSAVE), "guarda solo al cobrar")
	check(SaveSlots.read_summary(session.saves, SaveSlots.AUTOSAVE).get("money") == 50.0, "con su resumen: %s" % SaveSlots.read_summary(session.saves, SaveSlots.AUTOSAVE))
	check(SaveSlots.find_last(session.saves) == SaveSlots.AUTOSAVE, "es la última")
	check(not session.saves.has_save("valley"), "sin tocar la del jugador")
	session.contracts.money = 0
	check(session.load_game(SaveSlots.AUTOSAVE).ok and session.contracts.money == 50, "se puede cargar")
	check(branch.is_broken, "y la rama sigue rota")
	await TerrainFixture.free_nodes(tree, [session])
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))


func _depth(world: TerrainWorld) -> float:
	return world.service.get_surface_sample(Vector3.ZERO).water_depth
