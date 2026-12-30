extends TestCase
## Capas de materiales: conservación por material y orden (A-01, A-02 y A-04).

const EARTH: MaterialDefinition = TerrainFixture.EARTH
const GRAVEL: MaterialDefinition = TerrainFixture.GRAVEL


func test_a01_two_materials_are_conserved() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.rough_generator(), 33, 0.25)
	var deformation := DeformationService.new(service)
	var materials := MaterialService.new(service, deformation)
	var inventory: MaterialInventory = materials.create_inventory("prueba", 1e6)
	inventory.add(1, 2000.0, 0.7)
	inventory.add(2, 5000.0, 0.1)
	var initial: Array[float] = [materials.get_total_mass(1), materials.get_total_mass(2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var done: int = 0
	for i: int in 2000:
		# Zona pequeña, para que las capas se acumulen y se tengan que unir.
		var center := Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
		var radius: float = rng.randf_range(0.4, 0.9)
		var result: MutationResult
		match rng.randi() % 6:
			0:
				var before: float = inventory.get_total_mass()
				var earth: float = inventory.get_mass(1)
				var gravel: float = inventory.get_mass(2)
				result = materials.extract_up_to(center, radius, 40.0, inventory)
				if result.ok:
					check(inventory.get_total_mass() - before <= 40.0 + 1e-6, "no saca de más")
					check(inventory.get_mass(1) == earth or inventory.get_mass(2) == gravel,
							"una palada, un material")
			1, 2:
				var id: int = 1 + rng.randi() % 2
				result = materials.deposit(center, radius,
						minf(rng.randf_range(5.0, 40.0), inventory.get_mass(id)), id, inventory)
			3:
				result = deformation.level(center, radius, 0.5)
			4:
				result = deformation.compact(center, radius, rng.randf())
			_:
				var contact := WheelContact.new()
				contact.center = center
				contact.forward = Vector2.UP.rotated(rng.randf() * TAU)
				contact.width = 0.25
				contact.length = 0.25
				contact.pressure_kpa = rng.randf_range(20.0, 90.0)
				contact.passes = rng.randf_range(0.1, 0.5)
				contact.slip_distance = rng.randf() * 0.2
				result = deformation.apply_wheel(contact)
		done += 1 if result.ok else 0
	check(done > 1700, "operaciones completadas: %d" % done)
	check_near(materials.get_total_mass(1), initial[0], 1e-6, "tierra")
	check_near(materials.get_total_mass(2), initial[1], 1e-6, "grava")
	var deepest: int = 0
	for x: int in range(-8, 9):
		for z: int in range(-8, 9):
			var column: TerrainColumn = service.read_column(Vector2i(16 + x, 16 + z))
			deepest = maxi(deepest, column.layers.size())
			check(column.is_valid(), "columna válida")
	check(deepest >= 3, "la prueba llega a apilar capas: %d" % deepest)


func test_a02_a_fifth_layer_merges_the_closest_pair() -> void:
	var column: TerrainColumn = _column()
	for i: int in 9:
		var before: Vector2 = _masses(column)
		var material: MaterialDefinition = EARTH if i % 2 == 0 else GRAVEL
		column.add_loose(material, 2.0, 0.3)
		check(column.layers.size() <= TerrainColumn.MAX_LAYERS, "máximo de capas")
		check(column.get_top().material == material, "lo recién depositado queda arriba")
		var added: Vector2 = Vector2(2.0, 0.0) if i % 2 == 0 else Vector2(0.0, 2.0)
		check(_masses(column).is_equal_approx(before + added), "masa por material")
	check(column.is_valid(), "columna válida")


func test_a04_a_shovelful_has_one_material() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 33, 0.25)
	var deformation := DeformationService.new(service)
	var materials := MaterialService.new(service, deformation)
	var inventory: MaterialInventory = materials.create_inventory("prueba", 1000.0)
	check(deformation.deposit(Vector2.ZERO, 0.6, 12.0, 2, 0.1).ok, "grava sobre tierra")
	var result: MutationResult = materials.extract_up_to(Vector2.ZERO, 0.6, 20.0, inventory)
	check(result.ok and result.material_id == 2, "primero sale la grava")
	check_near(inventory.get_mass(2), 12.0, 1e-6, "solo la que hay")
	check(inventory.get_mass(1) == 0.0, "sin tierra")
	result = materials.extract_up_to(Vector2.ZERO, 0.6, 20.0, inventory)
	check(result.ok and result.material_id == 1, "después, la tierra")
	check_near(inventory.get_mass(1), 20.0, 1e-6, "palada completa")


func test_deposit_goes_on_top_and_keeps_its_moisture() -> void:
	var column: TerrainColumn = _column()
	column.add_loose(GRAVEL, 5.0, 0.1)
	check(column.layers.size() == 2, "capa nueva")
	check(column.layers[0].moisture == 0.7 and column.get_top().moisture == 0.1, "cada una su humedad")
	column.add_loose(GRAVEL, 5.0, 0.1)
	check(column.layers.size() == 2 and column.get_top().mass == 10.0, "se une a la misma grava")
	column.compact_layer(1, 1.0, 0.8)
	check(column.layers.size() == 2 and is_equal_approx(column.get_top().compaction, 0.8), "se compacta")
	check(column.layers[0].compaction == 0.3, "la tierra no cambia")
	column.add_loose(GRAVEL, 5.0, 0.1)
	check(column.layers.size() == 3, "lo suelto no se mezcla con lo compactado")


func test_level_moves_only_the_top_material() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 33, 0.25)
	var deformation := DeformationService.new(service)
	deformation.deposit(Vector2.ZERO, 0.5, 60.0, 2, 0.1)
	var earth: Array[float] = _earth_masses(service)
	var peak: float = service.get_surface_sample(Vector3.ZERO).height
	for i: int in 6:
		check(deformation.level(Vector2.ZERO, 0.9, 0.7).ok, "nivelar")
	check(service.get_surface_sample(Vector3.ZERO).height < peak * 0.8, "la grava se extiende")
	check(_earth_masses(service) == earth, "la tierra no se mueve")


func _earth_masses(service: TerrainService) -> Array[float]:
	var result: Array[float] = []
	for column: TerrainColumn in service.read_columns_in_radius(Vector2.ZERO, 1.5):
		result.append(_masses(column).x)
	return result


func _column() -> TerrainColumn:
	var column := TerrainColumn.new()
	column.area = 0.0625
	column.layers.append(TerrainLayer.create(EARTH, 30.0, 0.3, 0.7))
	return column


func _masses(column: TerrainColumn) -> Vector2:
	var result := Vector2.ZERO
	for layer: TerrainLayer in column.layers:
		result[0 if layer.material == EARTH else 1] += layer.mass
	return result
