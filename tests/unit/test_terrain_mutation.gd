extends TestCase
## Validación y aplicación de mutaciones, sin escena.


func test_excavate_lowers_and_deposit_raises() -> void:
	var service: TerrainService = _create()
	var deformation := DeformationService.new(service)
	var before: float = _height(service)
	var total: float = service.get_total_mass()
	var dug: MutationResult = deformation.excavate(Vector2.ZERO, 0.8, 60.0)
	check(dug.ok, dug.error)
	check(_height(service) < before - 0.03, "excavar baja la superficie")
	check_near(service.get_total_mass(), total - 60.0, 1e-6, "sale la masa pedida")
	var lowered: float = _height(service)
	var filled: MutationResult = deformation.deposit(Vector2.ZERO, 0.8, 60.0, 1, 0.2)
	check(filled.ok, filled.error)
	check(_height(service) > lowered + 0.03, "depositar sube la superficie")
	check(_height(service) > before, "suelto ocupa más que compactado")
	check_near(service.get_total_mass(), total, 1e-6, "la masa vuelve a ser la inicial")


func test_excavate_everything_available() -> void:
	var service: TerrainService = _create()
	var deformation := DeformationService.new(service)
	var available: float = 0.0
	for column: TerrainColumn in service.read_columns_in_radius(Vector2.ZERO, 0.6):
		available += column.get_total_mass()
	var result: MutationResult = deformation.excavate(Vector2.ZERO, 0.6, available * 0.999)
	check(result.ok, result.error)
	check_near(_height(service), -0.6, 0.02, "se llega a la roca y no más abajo")
	check(not deformation.excavate(Vector2.ZERO, 0.6, available * 0.01).ok, "ya no queda material")
	check(deformation.excavate(Vector2.ZERO, 0.6, deformation.get_available_mass(
			Vector2.ZERO, 0.6, TerrainFixture.EARTH)).ok, "se saca hasta el último kilo")
	var surface: SurfaceSample = service.get_surface_sample(Vector3.ZERO)
	check(surface.material == TerrainFixture.PALETTE.rock, "asoma la roca")
	check(surface.get_strength_kpa() > 500.0, "la roca no cede")
	check(deformation.deposit(Vector2.ZERO, 0.6, 20.0, 1, 0.2).ok, "se puede rellenar")


func test_rejected_operations_change_nothing() -> void:
	var service: TerrainService = _create()
	var deformation := DeformationService.new(service)
	service.take_dirty_regions()
	var before: PackedFloat64Array = service.get_chunk_data(Vector2i.ZERO).layer_mass.duplicate()
	check(not deformation.excavate(Vector2.ZERO, 0.8, 1e6).ok, "más de lo que hay")
	check(not deformation.excavate(Vector2.ZERO, 0.8, -5.0).ok, "cantidad negativa")
	check(not deformation.excavate(Vector2.ZERO, 0.8, NAN).ok, "cantidad no numérica")
	check(not deformation.excavate(Vector2.ZERO, 0.01, 5.0).ok, "zona sin muestras")
	check(not deformation.deposit(Vector2(100, 0), 0.8, 5.0, 1, 0.2).ok, "fuera del terreno")
	check(not deformation.deposit(Vector2.ZERO, 0.8, 5.0, 99, 0.2).ok, "material desconocido")
	check(service.get_chunk_data(Vector2i.ZERO).layer_mass == before, "el terreno no cambia")
	check(not service.has_dirty_chunks(), "no hay nada que regenerar")


func test_service_rejects_unbalanced_mutation() -> void:
	var service: TerrainService = _create()
	var mutation := TerrainMutation.new(TerrainMutation.Operation.DEPOSIT)
	mutation.columns = [service.read_column(Vector2i(5, 5))]
	mutation.material_id = 1
	mutation.columns[0].add_loose(TerrainFixture.EARTH, 1.0, 0.2)
	check(not service.apply_mutation(mutation).ok, "masa de la nada")
	mutation.mass_delta = 1.0
	check(service.apply_mutation(mutation).ok, "la misma, declarada")
	mutation.columns.append(mutation.columns[0])
	mutation.mass_delta = 0.0
	check(not service.apply_mutation(mutation).ok, "muestra repetida")


func _create() -> TerrainService:
	return TerrainFixture.create_service(TerrainFixture.flat_generator(), 33, 0.25)


func _height(service: TerrainService) -> float:
	return service.get_surface_sample(Vector3.ZERO).height
