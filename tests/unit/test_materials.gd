extends TestCase
## Criterio de salida de la Fase 3 (UT-003 a UT-007 y regresión de 17.3): ninguna
## operación crea o destruye masa y los fallos no dejan estado parcial.

const EARTH_ID: int = 1
## Tolerancia para la suma de todo el sistema, en kg. El terreno de prueba pesa
## unas 57 toneladas.
const TOLERANCE_KG: float = 1e-6

var _terrain: TerrainService
var _deformation: DeformationService
var _materials: MaterialService
var _pack: MaterialInventory


func _init() -> void:
	_terrain = TerrainFixture.create_service(TerrainFixture.flat_generator(), 33, 0.25)
	_deformation = DeformationService.new(_terrain)
	_materials = MaterialService.new(_terrain, _deformation)
	_pack = _materials.create_inventory("pack", 200.0)


func test_ut003_partial_extraction() -> void:
	var terrain_before: float = _terrain.get_total_mass()
	check(_materials.extract(Vector2.ZERO, 0.8, 35.0, _pack).ok, "extracción")
	check_near(_pack.get_mass(EARTH_ID), 35.0, 1e-9, "inventario")
	check_near(_terrain.get_total_mass(), terrain_before - 35.0, TOLERANCE_KG, "terreno")
	check_near(_pack.get_moisture(EARTH_ID), 0.7, 0.01, "el material conserva la humedad del barro")


func test_ut004_extraction_over_limits() -> void:
	var big: MaterialInventory = _materials.create_inventory("big", 1e9)
	_check_unchanged(_materials.extract(Vector2.ZERO, 0.8, 1e6, big), "más de lo disponible")
	_check_unchanged(_materials.extract(Vector2.ZERO, 0.8, 201.0, _pack), "más de lo que cabe")


func test_ut005_partial_deposit() -> void:
	_materials.extract(Vector2.ZERO, 0.8, 80.0, _pack)
	var terrain_before: float = _terrain.get_total_mass()
	check(_materials.deposit(Vector2(2, 2), 0.8, 30.0, EARTH_ID, _pack).ok, "depósito")
	check_near(_pack.get_mass(EARTH_ID), 50.0, 1e-9, "inventario")
	check_near(_terrain.get_total_mass(), terrain_before + 30.0, TOLERANCE_KG, "terreno")


func test_ut006_deposit_without_material() -> void:
	_materials.extract(Vector2.ZERO, 0.8, 10.0, _pack)
	_check_unchanged(_materials.deposit(Vector2(2, 2), 0.8, 10.5, EARTH_ID, _pack), "más de lo que hay")
	_check_unchanged(_materials.deposit(Vector2(50, 2), 0.8, 5.0, EARTH_ID, _pack), "fuera del terreno")


func test_ut007_compaction() -> void:
	_materials.extract(Vector2(2, 2), 0.8, 100.0, _pack)
	_materials.deposit(Vector2.ZERO, 0.8, 100.0, EARTH_ID, _pack)
	var mass: float = _terrain.get_total_mass()
	var before: SurfaceSample = _terrain.get_surface_sample(Vector3.ZERO)
	for i: int in 6:
		check(_deformation.compact(Vector2.ZERO, 0.8, 0.6).ok, "pasada %d" % i)
	var after: SurfaceSample = _terrain.get_surface_sample(Vector3.ZERO)
	check_near(_terrain.get_total_mass(), mass, TOLERANCE_KG, "masa constante")
	check(after.height < before.height - 0.02, "el volumen baja")
	check(after.compaction > before.compaction, "la compactación sube")
	check(after.loose_depth < before.loose_depth * 0.1, "el material suelto se asienta")
	check(after.get_strength_kpa() > before.get_strength_kpa() * 2.0, "la superficie resiste más")


func test_level_reduces_irregularity_and_keeps_slope() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.rough_generator()
	var terrain: TerrainService = TerrainFixture.create_service(generator, 33, 0.25)
	var deformation := DeformationService.new(terrain)
	var mass: float = terrain.get_total_mass()
	var before: float = _roughness(terrain)
	for i: int in 5:
		check(deformation.level(Vector2.ZERO, 1.5, 0.5).ok, "pasada %d" % i)
	check(_roughness(terrain) < before * 0.4, "irregularidad: %f y %f" % [before, _roughness(terrain)])
	check_near(terrain.get_total_mass(), mass, TOLERANCE_KG, "masa constante")
	var slope: float = terrain.get_surface_sample(Vector3(0.5, 0, 0)).height \
			- terrain.get_surface_sample(Vector3(-0.5, 0, 0)).height
	check_near(slope, 0.1, 0.04, "la pendiente de 0,1 m/m se mantiene")


func test_transfer_between_inventories() -> void:
	var cargo: MaterialInventory = _materials.create_inventory("cargo", 50.0)
	_materials.extract(Vector2.ZERO, 0.8, 80.0, _pack)
	check(not _materials.transfer(_pack, cargo, EARTH_ID, 60.0), "no cabe")
	check(not _materials.transfer(cargo, _pack, EARTH_ID, 1.0), "está vacío")
	check(not _materials.transfer(_pack, _pack, EARTH_ID, 1.0), "consigo mismo")
	check_near(_pack.get_mass(EARTH_ID), 80.0, 1e-9, "sin cambios")
	check(_materials.transfer(_pack, cargo, EARTH_ID, 50.0), "traspaso")
	check_near(_pack.get_mass(EARTH_ID), 30.0, 1e-9, "origen")
	check_near(cargo.get_mass(EARTH_ID), 50.0, 1e-9, "destino")


func test_long_sequence_conserves_mass() -> void:
	var total: float = _materials.get_total_mass()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var applied: int = 0
	for i: int in 2000:
		# Incluye operaciones que se salen del terreno o que deben rechazarse.
		var center := Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		var radius: float = rng.randf_range(0.2, 1.2)
		var mass: float = rng.randf_range(0.1, 90.0)
		var result: MutationResult
		match rng.randi_range(0, 3):
			0: result = _materials.extract(center, radius, mass, _pack)
			1: result = _materials.deposit(center, radius, mass, EARTH_ID, _pack)
			2: result = _deformation.level(center, radius, rng.randf())
			3: result = _deformation.compact(center, radius, rng.randf())
		applied += int(result.ok)
	check(applied > 1000, "operaciones aplicadas: %d" % applied)
	check_near(_materials.get_total_mass(), total, TOLERANCE_KG, "masa del sistema")


func _roughness(terrain: TerrainService) -> float:
	var total: float = 0.0
	for x: int in range(-3, 4):
		var h: float = terrain.get_surface_sample(Vector3(x * 0.25, 0, 0)).height
		total += absf(h - (terrain.get_surface_sample(Vector3(x * 0.25 - 0.25, 0, 0)).height
				+ terrain.get_surface_sample(Vector3(x * 0.25 + 0.25, 0, 0)).height) * 0.5)
	return total


func _check_unchanged(result: MutationResult, description: String) -> void:
	# La operación ya se ha ejecutado: se compara con el estado que tendría sin ella.
	check(not result.ok and not result.error.is_empty(), "%s: rechazada" % description)
	var expected: float = 0.0
	for inventory: MaterialInventory in _materials.get_inventories():
		expected += inventory.get_total_mass()
	check_near(_terrain.get_total_mass() + expected, _initial_mass(), TOLERANCE_KG, description)


func _initial_mass() -> float:
	return TerrainFixture.create_service(
			TerrainFixture.flat_generator(), 33, 0.25).get_total_mass()
