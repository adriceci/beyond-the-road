extends TestCase
## Los vehículos del taller: qué cambia de uno a otro, comprarlos, cambiarlos y guardarlos.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")


func test_definitions_match_the_models() -> void:
	var compact: VehicleDefinition = Fleet.find("compact")
	var stock: TestVehicleController = TerrainFixture.VEHICLE_SCENE.instantiate()
	for key: StringName in TestVehicleController.MEASURES:
		check(is_equal_approx(compact.get(key), stock.get(key)), "el compacto tiene su %s" % key)
	stock.free()
	for id: String in Fleet.IDS:
		var each: VehicleDefinition = Fleet.find(id)
		check(each.vehicle_id == id and not each.display_name.is_empty(), id)
		var model: Node = each.model.instantiate()
		for piece: String in ["DoorMarkLeft", "DriverSeat", "TowFront", "TowRear", "SteeringWheel", "Chassis", "Tailgate",
				"HeadlightLeft", "RoofGear", "Snorkel", "BullBar", "SkidPlates", "Containers"]:
			check(model.find_child(piece, true, false) != null, "%s tiene %s" % [id, piece])
		for front: bool in [true, false]:
			var hub: Node3D = model.find_child("FrontRight" if front else "RearRight", true, false)
			check(hub.position.distance_to(each.get_anchor(front, true)) < 0.005, "%s: rueda en %s y no en %s" % [
				id, hub.position, each.get_anchor(front, true)])
		var wheel: MeshInstance3D = model.find_child("FrontRightMesh", true, false)
		check(absf(wheel.get_aabb().size.y * 0.5 - each.wheel_radius) < 0.02, "%s: radio de la rueda" % id)
		model.free()


func test_each_vehicle_stands_and_drives() -> void:
	for id: String in Fleet.IDS:
		var world: TerrainWorld = await TerrainFixture.spawn_world(tree, TerrainFixture.flat_generator(), 129, 0.25)
		var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0.0, 8.0))
		var each: VehicleDefinition = Fleet.find(id)
		vehicle.use(each)
		vehicle.reset_to(Vector3(0.0, vehicle.global_position.y - 0.5, 8.0), 0.0)
		vehicle.set_cargo_mass(each.cargo_kg, vehicle.adapt(TestVehicleController.CARGO_CENTER))
		await TerrainFixture.wait_ticks(tree, 120)
		check(vehicle.wheels.all(func(wheel: VehicleWheel) -> bool: return wheel.grounded), "%s apoya las cuatro" % id)
		check(vehicle.global_basis.y.y > 0.99, "%s cargado queda derecho: %.3f" % [id, vehicle.global_basis.y.y])
		check(vehicle.wheels.all(func(wheel: VehicleWheel) -> bool: return wheel.compression < vehicle.suspension_travel * 0.95),
				"%s no hace tope" % id)
		vehicle.throttle = 1.0
		await TerrainFixture.wait_ticks(tree, 150)
		check(vehicle.get_forward_speed() > 3.0 and vehicle.global_position.z < 5.0, "%s anda: %.1f m/s" % [id, vehicle.get_forward_speed()])
		check(vehicle.global_basis.y.y > 0.98, "%s no cabecea" % id)
		await TerrainFixture.free_nodes(tree, [vehicle, world])


func test_buy_swap_save_and_sell() -> void:
	var session: SpikeSession = VALLEY.instantiate()
	session.saves = SaveGameService.new("user://test_fleet_%d" % OS.get_process_id())
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 30)
	var compact_mass: float = session.vehicle.mass
	check(not session.buy_vehicle("truck"), "sin dinero ni fama no")
	session.contracts.money = 20000
	session.contracts.reputation = 20
	check(not session.buy_vehicle("truck"), "lejos del taller tampoco")
	_park(session)
	await TerrainFixture.wait_ticks(tree, 30)
	session.vehicle.setup.add("bumper")
	session.vehicle.condition.wear_tires(0.4)
	session.vehicle.drivetrain.fuel = 11.0
	check(session.buy_vehicle("truck"), "compra la camioneta: %s" % session.get_swap_problem("truck"))
	await TerrainFixture.wait_ticks(tree, 60)
	check(session.vehicle.mass > compact_mass + 700.0 and session.cargo.capacity_kg >= 1400.0, "pesa y carga más")
	check(session.vehicle.drivetrain.fuel > 55.0 and session.vehicle.condition.get_health(VehicleCondition.Part.TIRES) > 0.99, "sale nueva")
	check(session.vehicle.setup.has("bumper") and (session.vehicle.animator.find_child("BullBar", true, false) as Node3D).visible, "con las mejoras")
	check(absf(session.vehicle.linear_velocity.y) < 0.5 and session.vehicle.global_basis.y.y > 0.98, "y se queda quieta")
	session.garage.open(session)
	session.garage.show_model("recovery")
	check((session.garage.find_child("recovery", true, false) as Button).visible, "el taller los enseña")
	session.garage.close()
	session.cargo.add(1, 1200.0, 0.1)
	check(session.get_swap_problem("compact").contains("Descarga"), "la carga no cabe en el compacto")
	session.player.place(session.vehicle.to_global(SpikeSession.DOOR_PLACE), 0.0)
	check(session.enter_vehicle(), "se sube")
	await TerrainFixture.wait_ticks(tree, 120)
	check(session.vehicle.animator.driver.visible and session.exit_vehicle(), "y se baja")
	await TerrainFixture.wait_ticks(tree, 120)
	check(session.save_game("valley").ok, "guarda")
	_walk_to_bench(session)
	session.cargo.remove(1, 1200.0)
	check(session.swap_vehicle("compact"), "vuelve al compacto: %s" % session.get_swap_problem("compact"))
	check(absf(session.vehicle.drivetrain.fuel - 11.0) < 0.5 and session.vehicle.condition.get_health(VehicleCondition.Part.TIRES) < 0.7, "tal como estaba")
	check(session.sell_vehicle("truck") and not session.fleet.owns("truck") and not session.sell_vehicle("compact"), "vende la camioneta")
	check(session.load_game("valley").ok and session.fleet.current == "truck" and session.fleet.owns("compact"), "carga la partida")
	check(absf(session.cargo.get_total_mass() - 1200.0) < 0.1 and session.vehicle.wheel_radius > 0.43, "con su carga y sus ruedas")
	check(not Fleet.is_valid({"current": "avión", "parked": {}}), "un vehículo que no existe no vale")
	await TerrainFixture.wait_ticks(tree, 30)
	var folder: String = session.saves.get_path("valley").get_base_dir()
	await TerrainFixture.free_nodes(tree, [session])
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))


func _park(session: SpikeSession) -> void:
	for place: Place in session.places:
		if place.place_id == "cabin":
			var at: Vector3 = place.zone.global_position
			at.y = session.terrain.service.get_surface_sample(at).height
			session.vehicle.reset_to(at, 0.0)
	_walk_to_bench(session)


func _walk_to_bench(session: SpikeSession) -> void:
	for place: Place in session.places:
		if place.place_id == "cabin":
			session.set_mode(SpikeSession.Mode.WALKING)
			session.player.place(place.bench.global_position + place.bench.global_basis.z * 0.9 + Vector3.UP * 0.3, 0.0)
