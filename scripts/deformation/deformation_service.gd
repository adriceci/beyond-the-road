class_name DeformationService
extends RefCounted
## Calcula cómo cambia el terreno en cada operación y entrega la mutación a
## TerrainService. No conoce inventarios: quien mueve material hacia o desde ellos
## es MaterialService.

var _terrain: TerrainService


func _init(terrain: TerrainService) -> void:
	_terrain = terrain


## Extrae mass kg de un círculo. Se rechaza sin cambios si no hay suficiente.
func excavate(center: Vector2, radius: float, mass: float) -> MutationResult:
	var error: String = _validate(radius, mass)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.EXCAVATE)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	var available: float = 0.0
	for column: TerrainColumn in mutation.columns:
		available += column.get_total_mass()
	if available < mass:
		return MutationResult.failure("No hay suficiente material en la zona")

	# Primero se reparte según la distancia al centro. Lo que las columnas agotadas
	# no pueden dar se toma del resto en proporción a lo que les queda.
	var weights: PackedFloat64Array = _get_weights(mutation.columns, center, radius)
	var pending: float = mass
	var moisture_mass: float = 0.0
	for i: int in mutation.columns.size():
		var column: TerrainColumn = mutation.columns[i]
		var taken: float = minf(mass * weights[i], column.get_total_mass())
		column.remove_mass(taken)
		moisture_mass += taken * column.moisture
		pending -= taken
	if pending > 0.0:
		var remaining: float = available - (mass - pending)
		for column: TerrainColumn in mutation.columns:
			var taken: float = minf(pending * column.get_total_mass() / maxf(remaining, pending),
					column.get_total_mass())
			column.remove_mass(taken)
			moisture_mass += taken * column.moisture

	mutation.mass_delta = -mass
	var result: MutationResult = _terrain.apply_mutation(mutation)
	result.moisture = clampf(moisture_mass / mass, 0.0, 1.0)
	return result


## Añade mass kg de material suelto en un círculo.
func deposit(center: Vector2, radius: float, mass: float, material_id: int,
		moisture: float) -> MutationResult:
	var error: String = _validate(radius, mass)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.DEPOSIT)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	var weights: PackedFloat64Array = _get_weights(mutation.columns, center, radius)
	for i: int in mutation.columns.size():
		if mutation.columns[i].material.material_id != material_id:
			return MutationResult.failure("El spike no admite mezclar materiales")
		mutation.columns[i].add_loose(mass * weights[i], moisture)
	mutation.mass_delta = mass
	return _terrain.apply_mutation(mutation)


func _validate(radius: float, mass: float) -> String:
	if not is_finite(mass) or mass <= 0.0:
		return "La cantidad debe ser mayor que cero"
	if not is_finite(radius) or radius < _terrain.get_sample_spacing():
		return "La zona es más pequeña que la separación entre muestras"
	return ""


## Reparto con forma de campana: máximo en el centro y cero en el borde. Suma 1.
func _get_weights(columns: Array[TerrainColumn], center: Vector2,
		radius: float) -> PackedFloat64Array:
	var weights := PackedFloat64Array()
	var total: float = 0.0
	for column: TerrainColumn in columns:
		var weight: float = get_falloff(_terrain.grid_to_world(column.grid), center, radius)
		weights.append(weight)
		total += weight
	for i: int in weights.size():
		weights[i] /= total
	return weights


static func get_falloff(point: Vector2, center: Vector2, radius: float) -> float:
	return 0.5 + 0.5 * cos(PI * minf(point.distance_to(center) / radius, 1.0))
