class_name DeformationService
extends RefCounted
## Calcula cómo cambia el terreno en cada operación y entrega la mutación a
## TerrainService. No conoce inventarios: quien mueve material hacia o desde ellos
## es MaterialService.

## Compactación que alcanza el compactador manual.
const TOOL_MAX_COMPACTION: float = 0.95
## Máxima compactación que produce una rueda.
const WHEEL_MAX_COMPACTION: float = 0.98
## Ancho de los cordones laterales donde se acumula el material desplazado.
const RIM_WIDTH_M: float = 0.35
## Profundidad máxima que desplaza una huella en una operación.
const MAX_DISPLACED_DEPTH_M: float = 0.02
## Menos que esto no llega a apartarse.
const MIN_DISPLACED_DEPTH_M: float = 0.00002
## Con menos humedad la tierra no fluye bajo la rueda: solo se compacta.
const PLASTIC_LIMIT: float = 0.3
## Patinazo por debajo del cual una rueda no arranca nada de un suelo firme, en metros.
## Es el que hay siempre al rodar: un 4 % de la huella.
const MIN_SLIP_M: float = 0.01
## Desnivel entre cordón y surco a partir del cual el material vuelve a caer dentro.
const MAX_RUT_DEPTH_M: float = 0.45
## Exceso de altura que no llega a desmoronarse.
const SLUMP_TOLERANCE_M: float = 0.008
## Límite de pasos de un desmoronamiento, para acotar su coste. Lo que falte se completa
## en la siguiente operación.
const MAX_SLUMP_STEPS: int = 1500
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
## Hierba que quita el paso de una rueda. Cada pasada del vehículo son dos ruedas, así
## que desaparece a la tercera.
const GRASS_WEAR_PER_PASS: float = 0.17
## Hierba que arranca cada metro de patinazo.
const GRASS_WEAR_PER_SLIP_M: float = 2.0
## Hierba que quita un golpe del compactador en su centro.
const GRASS_WEAR_COMPACTOR: float = 0.4
## Al excavar o nivelar solo queda hierba en el borde mismo de la zona.
const GRASS_WEAR_DIGGING: float = 8.0

## Árboles y rocas junto a los que no se puede trabajar. Puede ser null.
var obstacles: ObstacleMap
## Troncos sueltos bajo los que no se puede trabajar. Puede ser null.
var timber: Timber

var _terrain: TerrainService


func _init(terrain: TerrainService) -> void:
	_terrain = terrain


## Extrae mass kg de un círculo. Se rechaza sin cambios si no hay suficiente.
func excavate(center: Vector2, radius: float, mass: float) -> MutationResult:
	var error: String = _validate(center, radius, mass)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.EXCAVATE)
	var material: MaterialDefinition = find_surface_material(center, radius)
	var available: float = 0.0
	for column: TerrainColumn in _terrain.read_columns_in_radius(center, radius):
		if material != null and _has_surface(column, material):
			mutation.columns.append(column)
			available += column.get_surface_mass()
	if available <= 0.0 or available < mass:
		return MutationResult.failure("No hay suficiente material en la zona")

	# Primero se reparte según la distancia al centro. Lo que las columnas agotadas
	# no pueden dar se toma del resto en proporción a lo que les queda.
	var weights: PackedFloat64Array = _get_weights(mutation.columns, center, radius)
	var pending: float = mass
	var moisture_mass: float = 0.0
	var left := PackedFloat64Array()
	for i: int in mutation.columns.size():
		var column: TerrainColumn = mutation.columns[i]
		var surface_mass: float = column.get_surface_mass()
		var taken: float = minf(mass * weights[i], surface_mass)
		moisture_mass += column.remove_mass(taken)
		left.append(surface_mass - taken)
		pending -= taken
	if pending > 0.0:
		var remaining: float = available - (mass - pending)
		for i: int in mutation.columns.size():
			moisture_mass += mutation.columns[i].remove_mass(
					minf(pending * left[i] / maxf(remaining, pending), left[i]))

	mutation.mass_delta = -mass
	mutation.material_id = material.material_id
	var result: MutationResult = _terrain.apply_mutation(mutation)
	if result.ok:
		result.moisture = clampf(moisture_mass / mass, 0.0, 1.0)
		_wear_grass(mutation.columns, center, radius, GRASS_WEAR_DIGGING)
		_slump(center, radius, material)
	return result


## Material que sacaría una excavación: el de la superficie en el centro o, si allí
## asoma la roca, el más abundante de la zona. Null si no queda ninguno.
func find_surface_material(center: Vector2, radius: float) -> MaterialDefinition:
	var column: TerrainColumn = _terrain.read_column(Vector2i(_terrain.world_to_grid(center).round()))
	if column != null and column.get_top() != null:
		return column.get_top().material
	var best: MaterialDefinition = null
	var masses: Dictionary[MaterialDefinition, float] = {}
	for other: TerrainColumn in _terrain.read_columns_in_radius(center, radius):
		if other.get_top() == null:
			continue
		var material: MaterialDefinition = other.get_top().material
		masses[material] = masses.get(material, 0.0) + other.get_surface_mass()
		if best == null or masses[material] > masses[best]:
			best = material
	return best


## Masa de ese material que se puede excavar en la zona sin atravesar otro, en kg.
func get_available_mass(center: Vector2, radius: float, material: MaterialDefinition) -> float:
	var total: float = 0.0
	for column: TerrainColumn in _terrain.read_columns_in_radius(center, radius):
		if _has_surface(column, material):
			total += column.get_surface_mass()
	return total


## Añade mass kg de material suelto en un círculo. Con anywhere no importa si hay árboles
## o troncos cerca.
func deposit(center: Vector2, radius: float, mass: float, material_id: int,
		moisture: float, anywhere: bool = false) -> MutationResult:
	var error: String = _validate(center, radius, mass, anywhere)
	if not error.is_empty():
		return MutationResult.failure(error)
	var material: MaterialDefinition = _terrain.get_material(material_id)
	if material == null:
		return MutationResult.failure("Material desconocido")
	var mutation := TerrainMutation.new(TerrainMutation.Operation.DEPOSIT)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	var weights: PackedFloat64Array = _get_weights(mutation.columns, center, radius)
	for i: int in mutation.columns.size():
		mutation.columns[i].add_loose(material, mass * weights[i], moisture)
	mutation.mass_delta = mass
	mutation.material_id = material_id
	var result: MutationResult = _terrain.apply_mutation(mutation)
	if result.ok:
		_slump(center, radius, material)
	return result


## Reduce las irregularidades respecto al plano medio de la zona, sin allanar la
## pendiente. strength va de 0 a 1. El material movido queda suelto.
func level(center: Vector2, radius: float, strength: float) -> MutationResult:
	var error: String = _validate(center, radius, strength)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.LEVEL)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	if mutation.columns.size() < 3:
		return MutationResult.failure("No hay terreno en la zona")

	var plane: Plane = _fit_plane(mutation.columns, center)
	var excesses := PackedFloat64Array()
	var excess_mass: Dictionary[MaterialDefinition, float] = {}
	var material: MaterialDefinition = null
	var room_total: float = 0.0
	for column: TerrainColumn in mutation.columns:
		var point: Vector2 = _terrain.grid_to_world(column.grid)
		var target: float = plane.intersects_ray(
				Vector3(point.x - center.x, 1000.0, point.y - center.y), Vector3.DOWN).y
		var excess: float = (column.get_height() - target) * minf(strength, 1.0) \
				* get_falloff(point, center, radius)
		excesses.append(excess)
		room_total += maxf(-excess, 0.0)
		if excess > 0.0 and column.get_top() != null:
			var top: MaterialDefinition = column.get_top().material
			excess_mass[top] = excess_mass.get(top, 0.0) + column.get_mass_in_top(excess)
			if material == null or excess_mass[top] > excess_mass[material]:
				material = top

	# Solo se mueve un material, el que más sobresale, para no mezclar capas.
	var moved: float = 0.0
	var moisture_mass: float = 0.0
	for i: int in mutation.columns.size():
		var column: TerrainColumn = mutation.columns[i]
		if excesses[i] > 0.0 and _has_surface(column, material):
			var taken: float = column.get_mass_in_top(excesses[i])
			moisture_mass += column.remove_mass(taken)
			moved += taken
	if moved <= 0.0 or room_total <= 0.0:
		return MutationResult.failure("La zona ya está nivelada")
	for i: int in mutation.columns.size():
		if excesses[i] < 0.0:
			mutation.columns[i].add_loose(material, moved * -excesses[i] / room_total,
					clampf(moisture_mass / moved, 0.0, 1.0))
	var result: MutationResult = _terrain.apply_mutation(mutation)
	if result.ok:
		_wear_grass(mutation.columns, center, radius, GRASS_WEAR_DIGGING)
	return result


## Apisona un círculo: asienta lo suelto y compacta lo firme. El efecto se reduce en
## las capas que quedan debajo de otro material.
## strength va de 0 a 1. Conserva la masa.
func compact(center: Vector2, radius: float, strength: float) -> MutationResult:
	var error: String = _validate(center, radius, strength)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.COMPACT)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	for column: TerrainColumn in mutation.columns:
		var effect: float = minf(strength, 1.0) \
				* get_falloff(_terrain.grid_to_world(column.grid), center, radius)
		var ratios: PackedFloat64Array = column.get_load_ratios()
		for i: int in range(ratios.size() - 1, -1, -1):
			# Al compactar pueden unirse capas inferiores.
			if i >= column.layers.size():
				continue
			var layer_effect: float = effect * ratios[i]
			var compaction: float = _get_firm_compaction(column, i)
			column.compact_layer(i, layer_effect, maxf(compaction,
					lerpf(compaction, TOOL_MAX_COMPACTION, layer_effect * 0.5)))
	var result: MutationResult = _terrain.apply_mutation(mutation)
	if result.ok:
		_wear_grass(mutation.columns, center, radius, GRASS_WEAR_COMPACTOR * minf(strength, 1.0))
	return result


## Rompe lo apretado hasta una profundidad: queda suelto y ocupa más.
func loosen(center: Vector2, radius: float, depth: float) -> MutationResult:
	var error: String = _validate(center, radius, depth)
	if not error.is_empty():
		return MutationResult.failure(error)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.LOOSEN)
	mutation.columns = _terrain.read_columns_in_radius(center, radius)
	var moved: float = 0.0
	for column: TerrainColumn in mutation.columns:
		moved += column.loosen(depth * get_falloff(_terrain.grid_to_world(column.grid), center, radius))
	if moved <= 0.0:
		return MutationResult.failure("Aquí ya está suelto")
	var result: MutationResult = _terrain.apply_mutation(mutation)
	if result.ok:
		_wear_grass(mutation.columns, center, radius, GRASS_WEAR_DIGGING)
	return result


## Paso de una rueda. Comprime el suelo hasta que aguanta la presión y desplaza
## parte hacia los lados si está húmedo o si el neumático patina.
func apply_wheel(contact: WheelContact) -> MutationResult:
	var job := WheelJob.new(contact)
	_solve_wheel(job)
	return _finish_wheel(job)


## Igual que aplicar las huellas una a una y en orden, pero calcula a la vez las que no
## se tocan. Solo la escritura se hace en serie.
func apply_wheels(contacts: Array[WheelContact]) -> void:
	var pending: Array[WheelContact] = contacts.duplicate()
	while not pending.is_empty():
		var jobs: Array[WheelJob] = []
		var later: Array[WheelContact] = []
		for contact: WheelContact in pending:
			var free: bool = later.all(func(other: WheelContact) -> bool:
					return _are_apart(contact, other))
			free = free and jobs.all(func(job: WheelJob) -> bool:
					return _are_apart(contact, job.contact))
			if free:
				jobs.append(WheelJob.new(contact))
			else:
				later.append(contact)
		if jobs.size() == 1:
			_solve_wheel(jobs[0])
		else:
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(
					func(i: int) -> void: _solve_wheel(jobs[i]), jobs.size(), -1, true))
		for job: WheelJob in jobs:
			_finish_wheel(job)
		pending = later


## Indica si dos huellas, con sus cordones, no comparten ninguna muestra.
func _are_apart(a: WheelContact, b: WheelContact) -> bool:
	var offset: Vector2 = b.center - a.center
	for axis: Vector2 in [a.forward, a.forward.orthogonal(), b.forward, b.forward.orthogonal()]:
		var reach: float = 0.0
		for contact: WheelContact in [a, b]:
			var half: Vector2 = _get_wheel_reach(contact)
			reach += absf(contact.forward.dot(axis)) * half.y \
					+ absf(contact.forward.orthogonal().dot(axis)) * half.x
		if absf(offset.dot(axis)) > reach + 0.001:
			return true
	return false


## Mitad del ancho (x) y del largo (y) de la zona que puede cambiar una rueda.
func _get_wheel_reach(contact: WheelContact) -> Vector2:
	return Vector2(contact.width * 0.5 + RIM_WIDTH_M,
			contact.length * 0.5 + _terrain.get_sample_spacing())


## Escribe lo calculado en _solve_wheel.
func _finish_wheel(job: WheelJob) -> MutationResult:
	for i: int in job.grass_grids.size():
		_terrain.wear_grass(job.grass_grids[i], job.grass_wear[i])
	if job.mutation == null:
		return MutationResult.failure("El suelo aguanta")
	return _terrain.apply_mutation(job.mutation, job.checked)


## Calcula una huella sin modificar nada: puede ejecutarse en otro hilo.
func _solve_wheel(job: WheelJob) -> void:
	var contact: WheelContact = job.contact
	var half_width: float = contact.width * 0.5
	var half_length: float = contact.length * 0.5
	var spacing: float = _terrain.get_sample_spacing()
	var reach: Vector2 = _get_wheel_reach(contact)
	var mutation := TerrainMutation.new(TerrainMutation.Operation.WHEEL)
	var side := Vector2(-contact.forward.y, contact.forward.x)
	var grass_wear: float = contact.passes * GRASS_WEAR_PER_PASS \
			+ contact.slip_distance * GRASS_WEAR_PER_SLIP_M

	var rut: Array[TerrainColumn] = []
	var rut_weights := PackedFloat64Array()
	var beside: Array[Vector2i] = []
	var beside_weights := PackedFloat64Array()
	for grid: Vector2i in _terrain.get_grids_in_box(contact.center, contact.forward, reach):
		var offset: Vector2 = _terrain.grid_to_world(grid) - contact.center
		var across: float = absf(offset.dot(side))
		var along: float = _get_coverage(absf(offset.dot(contact.forward)), half_length, spacing)
		if along <= 0.0:
			continue
		var inside: float = _get_coverage(across, half_width, spacing) * along
		if inside > 0.0:
			# También en suelo firme: la hierba se aplasta aunque la tierra no ceda.
			job.grass_grids.append(grid)
			job.grass_wear.append(grass_wear * inside)
			# Rodar por suelo firme no lo cambia, así que no se lee ni se rehace.
			if contact.slip_distance < MIN_SLIP_M \
					and _terrain.is_firm(grid, contact.pressure_kpa, PLASTIC_LIMIT):
				continue
			var column: TerrainColumn = _terrain.read_column(grid)
			if column != null:
				rut.append(column)
				rut_weights.append(inside)
		elif across < reach.x:
			beside.append(grid)
			beside_weights.append(sin(PI * (across - half_width) / RIM_WIDTH_M) * along)
	if rut.is_empty():
		return

	# De los cordones basta la altura mientras no reciban material.
	var rim: Array[Vector2i] = []
	var rim_weights := PackedFloat64Array()
	var rim_total: float = 0.0
	var rim_height: float = 0.0
	for i: int in beside.size():
		var weight: float = beside_weights[i]
		var height: float = _terrain.get_grid_height(beside[i])
		if weight > 0.0 and not is_nan(height):
			rim.append(beside[i])
			rim_weights.append(weight)
			rim_total += weight
			rim_height += weight * height

	# Solo se desplaza un material, el que ocupa más huella.
	var material: MaterialDefinition = _find_main_material(rut, rut_weights)
	var moved: float = 0.0
	var moisture_mass: float = 0.0
	for i: int in rut.size():
		var column: TerrainColumn = rut[i]
		_compress(column, contact, rut_weights[i])
		if not _has_surface(column, material) or rim.is_empty() \
				or rim_height / rim_total - column.get_height() > MAX_RUT_DEPTH_M:
			continue
		var depth: float = _get_displaced_depth(column, contact) * rut_weights[i]
		var taken: float = column.get_mass_in_top(depth)
		moisture_mass += column.remove_mass(taken)
		moved += taken
	mutation.columns = rut
	if moved > 0.0:
		for i: int in rim.size():
			var column: TerrainColumn = _terrain.read_column(rim[i])
			column.add_loose(material, moved * rim_weights[i] / rim_total,
					clampf(moisture_mass / moved, 0.0, 1.0))
			mutation.columns.append(column)
	job.mutation = mutation
	job.checked = _terrain.get_mutation_problem(mutation).is_empty()


## Aplasta un rectángulo de suelo depth metros y aparta su tierra alrededor. No cambia la
## masa total. half es la mitad del ancho (x) y del largo (y), que va según forward.
func press(center: Vector2, forward: Vector2, half: Vector2, depth: float) -> MutationResult:
	var spacing: float = _terrain.get_sample_spacing()
	var mutation := TerrainMutation.new(TerrainMutation.Operation.WHEEL)
	var rim: Array[TerrainColumn] = []
	var rim_weights := PackedFloat64Array()
	var rim_total: float = 0.0
	var masses: Dictionary[MaterialDefinition, float] = {}
	var waters: Dictionary[MaterialDefinition, float] = {}
	for grid: Vector2i in _terrain.get_grids_in_box(center, forward, half + Vector2.ONE * (RIM_WIDTH_M + spacing)):
		var offset: Vector2 = _terrain.grid_to_world(grid) - center
		var out := Vector2(absf(offset.dot(forward.orthogonal())), absf(offset.dot(forward)))
		var inside: float = _get_coverage(out.x, half.x, spacing) * _get_coverage(out.y, half.y, spacing)
		var distance: float = (out - half).max(Vector2.ZERO).length() - spacing * 0.5
		var column: TerrainColumn = _terrain.read_column(grid)
		if column == null or (inside <= 0.0 and (distance <= 0.0 or distance >= RIM_WIDTH_M)):
			continue
		mutation.columns.append(column)
		if inside <= 0.0:
			rim.append(column)
			rim_weights.append(sin(PI * distance / RIM_WIDTH_M))
			rim_total += rim_weights[-1]
			continue
		# Puede haber una capa fina encima: se sigue con la de debajo.
		var left: float = depth * inside
		while left > 0.0001 and column.get_top() != null:
			var before: float = column.get_height()
			var material: MaterialDefinition = column.get_top().material
			var mass: float = column.get_mass_in_top(left)
			if mass <= 0.0:
				break
			waters[material] = waters.get(material, 0.0) + column.remove_mass(mass)
			masses[material] = masses.get(material, 0.0) + mass
			left -= before - column.get_height()
	if masses.is_empty() or rim_total <= 0.0:
		return MutationResult.failure("No hay suelo que apartar")
	for i: int in rim.size():
		for material: MaterialDefinition in masses:
			rim[i].add_loose(material, masses[material] * rim_weights[i] / rim_total,
					clampf(waters[material] / masses[material], 0.0, 1.0))
	return _terrain.apply_mutation(mutation)


## Desmorona un material suelto donde la pendiente supera la que puede mantener. Empieza
## en un círculo y se extiende lo que haga falta. Solo mueve lo suelto: el suelo firme
## puede quedar en pared.
func _slump(center: Vector2, radius: float, material: MaterialDefinition) -> void:
	var spacing: float = _terrain.get_sample_spacing()
	var drop: float = tan(deg_to_rad(material.repose_degrees)) * spacing
	var heights: Dictionary[Vector2i, float] = {}
	var loose: Dictionary[Vector2i, float] = {}
	var moved: Dictionary[Vector2i, float] = {}
	var pending: Array[Vector2i] = _terrain.get_grids_in_box(
			center, Vector2.UP, Vector2.ONE * (radius + spacing))
	var waiting: Dictionary[Vector2i, bool] = {}
	for grid: Vector2i in pending:
		waiting[grid] = true
	var next: int = 0
	while next < pending.size() and next < MAX_SLUMP_STEPS:
		var grid: Vector2i = pending[next]
		next += 1
		waiting.erase(grid)
		_load_slump(grid, material, heights, loose)
		if loose[grid] <= 0.0 or is_nan(heights[grid]):
			continue
		# Cae a la vez hacia todos los lados con demasiada pendiente.
		var over := PackedFloat32Array()
		var total: float = 0.0
		var worst: float = 0.0
		for i: int in NEIGHBORS.size():
			var other: Vector2i = grid + NEIGHBORS[i]
			_load_slump(other, material, heights, loose)
			var excess: float = heights[grid] - heights[other] - (drop if i < 4 else drop * sqrt(2.0))
			# Una altura no válida (fuera del terreno) no supera la comparación.
			excess = excess if excess > SLUMP_TOLERANCE_M else 0.0
			over.append(excess)
			total += excess
			worst = maxf(worst, excess)
		if total <= 0.0:
			continue
		# Lo justo para que el lado más empinado quede en su pendiente, sin pasarse.
		var depth: float = minf(worst * total / (total + worst), loose[grid])
		heights[grid] -= depth
		loose[grid] -= depth
		moved[grid] = moved.get(grid, 0.0) - depth
		for i: int in NEIGHBORS.size():
			var other: Vector2i = grid + NEIGHBORS[i]
			var part: float = depth * over[i] / total
			if part > 0.0:
				heights[other] += part
				loose[other] += part
				moved[other] = moved.get(other, 0.0) + part
			if not waiting.has(other):
				waiting[other] = true
				pending.append(other)
		if not waiting.has(grid):
			waiting[grid] = true
			pending.append(grid)
	if not moved.is_empty():
		_apply_slump(moved, material)


func _load_slump(grid: Vector2i, material: MaterialDefinition,
		heights: Dictionary[Vector2i, float], loose: Dictionary[Vector2i, float]) -> void:
	if heights.has(grid):
		return
	heights[grid] = _terrain.get_grid_height(grid)
	loose[grid] = _terrain.get_loose_depth(grid, material.material_id)
	# No cae material junto a los troncos y las rocas.
	if obstacles != null and obstacles.find_nearest(
			_terrain.grid_to_world(grid), ObstacleMap.PROTECTED_M) != null:
		heights[grid] = NAN
	elif timber != null and timber.find_nearest(_terrain.grid_to_world(grid), 0.05) != null:
		heights[grid] = NAN


## moved es el cambio de grosor suelto de cada muestra, en metros.
func _apply_slump(moved: Dictionary[Vector2i, float], material: MaterialDefinition) -> void:
	var mutation := TerrainMutation.new(TerrainMutation.Operation.SLUMP)
	var taken: float = 0.0
	var moisture_mass: float = 0.0
	var gained: float = 0.0
	for grid: Vector2i in moved:
		var column: TerrainColumn = _terrain.read_column(grid)
		mutation.columns.append(column)
		if moved[grid] > 0.0:
			gained += moved[grid]
		elif _has_surface(column, material) and column.get_top().is_loose():
			var mass: float = minf(-moved[grid] * column.area * material.loose_density,
					column.get_top().mass)
			moisture_mass += column.remove_mass(mass)
			taken += mass
	if taken <= 0.0 or gained <= 0.0:
		return
	# Se reparte justo lo que se ha quitado, para conservar la masa.
	for column: TerrainColumn in mutation.columns:
		if moved[column.grid] > 0.0:
			column.add_loose(material, taken * moved[column.grid] / gained,
					clampf(moisture_mass / taken, 0.0, 1.0))
	_terrain.apply_mutation(mutation)


## amount es la hierba que se quita en el centro, de 0 a 1 o más; se reduce hacia el borde.
func _wear_grass(columns: Array[TerrainColumn], center: Vector2, radius: float,
		amount: float) -> void:
	for column: TerrainColumn in columns:
		_terrain.wear_grass(column.grid,
				amount * get_falloff(_terrain.grid_to_world(column.grid), center, radius))


## Asienta cada capa hacia la compactación que soporta la presión que le llega.
func _compress(column: TerrainColumn, contact: WheelContact, weight: float) -> void:
	var ratios: PackedFloat64Array = column.get_load_ratios()
	for i: int in range(ratios.size() - 1, -1, -1):
		# Al compactar pueden unirse capas inferiores.
		if i >= column.layers.size():
			continue
		var layer: TerrainLayer = column.layers[i]
		var passes: float = contact.passes * weight * ratios[i]
		var full_strength: float = maxf(layer.material.get_strength_kpa(
				1.0, _terrain.get_ground_weather().get_soft_moisture(layer.moisture)), 0.001)
		var balance: float = minf(
				contact.pressure_kpa * ratios[i] / full_strength, WHEEL_MAX_COMPACTION)
		var target: float = _get_firm_compaction(column, i)
		if balance > target:
			target = lerpf(target, balance, 1.0 - exp(-passes * layer.material.compaction_rate))
		column.compact_layer(i, 1.0 - exp(-2.0 * passes), target)


## Compactación de partida de una capa. Lo suelto se asienta sobre la capa firme del
## mismo material, si la hay.
func _get_firm_compaction(column: TerrainColumn, index: int) -> float:
	var layer: TerrainLayer = column.layers[index]
	if layer.is_loose() and index > 0 and column.layers[index - 1].material == layer.material:
		return column.layers[index - 1].compaction
	return layer.compaction


func _has_surface(column: TerrainColumn, material: MaterialDefinition) -> bool:
	return not column.layers.is_empty() and column.layers[-1].material == material


func _find_main_material(columns: Array[TerrainColumn], weights: PackedFloat64Array) -> MaterialDefinition:
	var best: MaterialDefinition = null
	var totals: Dictionary[MaterialDefinition, float] = {}
	for i: int in columns.size():
		if columns[i].layers.is_empty():
			continue
		var material: MaterialDefinition = columns[i].layers[-1].material
		totals[material] = totals.get(material, 0.0) + weights[i]
		if best == null or totals[material] > totals[best]:
			best = material
	return best


## Grosor que la rueda aparta. Una superficie muy fina se mueve con lo que tiene debajo.
func _get_displaced_depth(column: TerrainColumn, contact: WheelContact) -> float:
	var depth: float = _get_layer_flow(column.get_top(), contact)
	var start: int = column.get_surface_start()
	if start > 0:
		var cover: float = column.get_surface_depth() / TerrainChunkData.COVER_M
		if cover < 1.0:
			depth = lerpf(_get_layer_flow(column.layers[start - 1], contact), depth, cover)
	return depth if depth >= MIN_DISPLACED_DEPTH_M else 0.0


func _get_layer_flow(layer: TerrainLayer, contact: WheelContact) -> float:
	var material: MaterialDefinition = layer.material
	var flow: float = 0.0
	var moisture: float = _terrain.get_ground_weather().get_soft_moisture(layer.moisture)
	if moisture >= PLASTIC_LIMIT:
		flow = material.plastic_flow * contact.passes * moisture * moisture \
				* contact.pressure_kpa / 50.0
	var shear: float = material.shear_rate * contact.slip_distance \
			* lerpf(0.3, 1.0, moisture)
	return minf(flow + shear, MAX_DISPLACED_DEPTH_M)


## Parte de una muestra (0 a 1) que queda bajo una huella de media anchura half.
func _get_coverage(distance: float, half: float, spacing: float) -> float:
	return clampf((half + spacing * 0.5 - distance) / spacing, 0.0, 1.0)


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


func _validate(center: Vector2, radius: float, amount: float, anywhere: bool = false) -> String:
	if not is_finite(amount) or amount <= 0.0:
		return "La cantidad debe ser mayor que cero"
	if not is_finite(radius) or radius < _terrain.get_sample_spacing():
		return "La zona es más pequeña que la separación entre muestras"
	return "" if anywhere else get_place_problem(center, radius)


## Motivo por el que no se puede trabajar en una zona, o una cadena vacía.
func get_place_problem(center: Vector2, radius: float) -> String:
	if timber != null and timber.find_nearest(center, radius) != null:
		return "Aparta antes el tronco"
	return "" if obstacles == null else obstacles.get_work_problem(center, radius)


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
