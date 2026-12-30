class_name DeformationService
extends RefCounted
## Calcula cómo cambia el terreno en cada operación y entrega la mutación a
## TerrainService. No conoce inventarios: quien mueve material hacia o desde ellos
## es MaterialService.

## Compactación que alcanza el compactador manual.
const TOOL_MAX_COMPACTION: float = 0.95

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
		if column.material != mutation.columns[0].material:
			return MutationResult.failure("El spike no admite mezclar materiales")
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
	if result.ok:
		result.material_id = mutation.columns[0].material.material_id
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


## Reduce las irregularidades respecto al plano medio de la zona, sin allanar la
## pendiente. strength va de 0 a 1. El material movido queda suelto.
func level(center: Vector2, radius: float, strength: float) -> MutationResult:
	var error: String = _validate(radius, strength)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.LEVEL)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	if mutation.columns.size() < 3:
		return MutationResult.failure("No hay terreno en la zona")

	var plane: Plane = _fit_plane(mutation.columns, center)
	var moved: float = 0.0
	var moisture_mass: float = 0.0
	var room_total: float = 0.0
	var room := PackedFloat64Array()
	for column: TerrainColumn in mutation.columns:
		var point: Vector2 = _terrain.grid_to_world(column.grid)
		var target: float = plane.intersects_ray(
				Vector3(point.x - center.x, 1000.0, point.y - center.y), Vector3.DOWN).y
		var excess: float = (column.get_height() - target) * minf(strength, 1.0) \
				* get_falloff(point, center, radius)
		if excess > 0.0:
			var taken: float = minf(column.get_mass_in_top(excess), column.get_total_mass())
			column.remove_mass(taken)
			moved += taken
			moisture_mass += taken * column.moisture
		room.append(maxf(-excess, 0.0))
		room_total += maxf(-excess, 0.0)
	if moved <= 0.0 or room_total <= 0.0:
		return MutationResult.failure("La zona ya está nivelada")
	for i: int in mutation.columns.size():
		if room[i] > 0.0:
			mutation.columns[i].add_loose(moved * room[i] / room_total, moisture_mass / moved)
	return _terrain.apply_mutation(mutation)


## Apisona un círculo: asienta la capa suelta y aumenta la compactación de la firme.
## strength va de 0 a 1. Conserva la masa.
func compact(center: Vector2, radius: float, strength: float) -> MutationResult:
	var error: String = _validate(radius, strength)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.COMPACT)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	for column: TerrainColumn in mutation.columns:
		var effect: float = minf(strength, 1.0) \
				* get_falloff(_terrain.grid_to_world(column.grid), center, radius)
		column.compact(effect, maxf(column.compaction,
				lerpf(column.compaction, TOOL_MAX_COMPACTION, effect * 0.5)))
	return _terrain.apply_mutation(mutation)


## Plano que mejor se ajusta a la superficie, con el origen en center.
func _fit_plane(columns: Array[TerrainColumn], center: Vector2) -> Plane:
	var n: float = columns.size()
	var mean := Vector3.ZERO
	var points: Array[Vector3] = []
	for column: TerrainColumn in columns:
		var offset: Vector2 = _terrain.grid_to_world(column.grid) - center
		var point := Vector3(offset.x, column.get_height(), offset.y)
		points.append(point)
		mean += point / n
	var xx: float = 0.0
	var zz: float = 0.0
	var xz: float = 0.0
	var xy: float = 0.0
	var zy: float = 0.0
	for point: Vector3 in points:
		var d: Vector3 = point - mean
		xx += d.x * d.x
		zz += d.z * d.z
		xz += d.x * d.z
		xy += d.x * d.y
		zy += d.z * d.y
	var determinant: float = xx * zz - xz * xz
	if determinant < 1e-9:
		return Plane(Vector3.UP, mean)
	var slope_x: float = (xy * zz - zy * xz) / determinant
	var slope_z: float = (zy * xx - xy * xz) / determinant
	return Plane(Vector3(-slope_x, 1.0, -slope_z).normalized(), mean)


func _validate(radius: float, amount: float) -> String:
	if not is_finite(amount) or amount <= 0.0:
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
