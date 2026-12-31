class_name TerrainService
extends RefCounted
## Único punto de acceso al estado del terreno: resuelve coordenadas, consulta la
## superficie y aplica mutaciones validadas.
##
## El chunk (0, 0) está centrado en el origen del mundo. Un punto situado justo en
## un límite pertenece al chunk de coordenada mayor.
##
## Las muestras tienen coordenadas globales: chunk_id * (resolution - 1) + local.
## Una muestra de borde existe en varios chunks, pero su masa se cuenta una vez.

## Descuadre máximo admitido entre las columnas y mass_delta, en kg.
const MASS_TOLERANCE_KG: float = 1e-6
## Material en el que crece la hierba: la tierra.
const GRASS_MATERIAL: int = 1

var _chunks: Dictionary[Vector2i, TerrainChunkData] = {}
var _materials: Dictionary[int, MaterialDefinition] = {}
var _resolution: int
var _spacing: float
var _chunk_size: float
## El tiempo que hace: moja, seca o hiela el suelo al leerlo.
var _weather := GroundWeather.new()
var _query: SurfaceQueryService
var _next_sequence: int = 0
## Muestras globales modificadas desde la última recogida, por chunk. Incluye las
## que tocan el chunk desde fuera, porque afectan a sus normales.
var _dirty: Dictionary[Vector2i, Array] = {}
## Chunks en los que solo hay que volver a dibujar la hierba.
var _dirty_grass: Dictionary[Vector2i, bool] = {}


func _init(resolution: int, spacing: float, palette: MaterialPalette) -> void:
	assert(resolution >= 2 and spacing > 0.0, "Resolución o separación no válidas")
	_resolution = resolution
	_spacing = spacing
	_chunk_size = (resolution - 1) * spacing
	_query = SurfaceQueryService.new(palette)
	_materials = palette.get_by_id()


## Añade o sustituye un chunk y lo marca para regenerar junto con sus vecinos.
func add_chunk(data: TerrainChunkData) -> void:
	assert(data.resolution == _resolution and is_equal_approx(data.sample_spacing, _spacing),
			"Chunk incompatible")
	_chunks[data.chunk_id] = data
	_mark_dirty(get_chunk_grid_rect(data.chunk_id))
	_dirty_grass[data.chunk_id] = true


## Devuelve null si el chunk no está cargado.
func get_chunk_data(chunk_id: Vector2i) -> TerrainChunkData:
	return _chunks.get(chunk_id)


func get_chunk_ids() -> Array[Vector2i]:
	return _chunks.keys()


func get_chunk_size() -> float:
	return _chunk_size


func get_ground_weather() -> GroundWeather:
	return _weather


func get_sample_spacing() -> float:
	return _spacing


func world_to_chunk(world_position: Vector3) -> Vector2i:
	return Vector2i((_flatten(world_position) / _chunk_size + Vector2.ONE * 0.5).floor())


## Centro del chunk en el mundo, a altura cero.
func get_chunk_origin(chunk_id: Vector2i) -> Vector3:
	return Vector3(chunk_id.x, 0.0, chunk_id.y) * _chunk_size


## Posición (X, Z) respecto al centro del chunk indicado.
func world_to_local(world_position: Vector3, chunk_id: Vector2i) -> Vector2:
	return _flatten(world_position) - Vector2(chunk_id) * _chunk_size


## Muestras globales que contiene un chunk, bordes incluidos.
func get_chunk_grid_rect(chunk_id: Vector2i) -> Rect2i:
	return Rect2i(chunk_id * (_resolution - 1), Vector2i.ONE * _resolution)


## Coordenadas globales con decimales de una posición (X, Z) del mundo.
func world_to_grid(point: Vector2) -> Vector2:
	return (point + Vector2.ONE * _chunk_size * 0.5) / _spacing


## Posición (X, Z) en el mundo de una muestra global.
func grid_to_world(grid: Vector2i) -> Vector2:
	return Vector2(grid) * _spacing - Vector2.ONE * _chunk_size * 0.5


## Devuelve null si no hay terreno cargado en esa posición. Se ignora la Y.
func get_surface_sample(world_position: Vector3) -> SurfaceSample:
	var data: TerrainChunkData = _find_chunk_at(world_position)
	if data == null:
		return null
	var result: SurfaceSample = _query.sample(data, world_to_local(world_position, data.chunk_id))
	_weather.apply(result)
	return result


## Como get_surface_sample, sin lo que moja o hiela el tiempo: así se mide el estado del
## terreno y no el del día.
func get_dry_sample(world_position: Vector3) -> SurfaceSample:
	var data: TerrainChunkData = _find_chunk_at(world_position)
	return _query.sample(data, world_to_local(world_position, data.chunk_id)) if data != null else null


## Altura de una muestra global, o NAN si no está cargada.
func get_grid_height(grid: Vector2i) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return NAN
	return data.heights[_get_index(data, grid)]


## Agua de una muestra global: altura (x) y humedad obligada (y). Con 1 puede haber agua.
func get_grid_water(grid: Vector2i) -> Vector2:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null or data.water_soak.is_empty():
		return Vector2(TerrainChunkData.NO_WATER, 0.0)
	var index: int = _get_index(data, grid)
	return Vector2(data.water_level[index], data.water_soak[index])


func get_grid_moisture(grid: Vector2i) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	return 0.0 if data == null else data.surface_moisture[_get_index(data, grid)]


## Cambia el agua de una muestra en todos los chunks que la tienen. No cambia el suelo.
func set_grid_water(grid: Vector2i, level: float, soak: float) -> void:
	for data: TerrainChunkData in _find_holders(grid):
		data.add_water()
		var index: int = _get_index(data, grid)
		data.water_level[index] = level
		data.water_soak[index] = soak


func get_holder_ids(grid: Vector2i) -> Array[Vector2i]:
	var ids: Array[Vector2i] = []
	for data: TerrainChunkData in _find_holders(grid):
		ids.append(data.chunk_id)
	return ids


## Grosor suelto de un material en la superficie de una muestra global, en metros.
func get_loose_depth(grid: Vector2i, material_id: int) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return 0.0
	var index: int = _get_index(data, grid)
	return data.loose_depth[index] if data.surface_material[index] == material_id else 0.0


## Altura de la roca del fondo en una muestra global, o NAN si no está cargada.
func get_bedrock(grid: Vector2i) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	return NAN if data == null else data.bedrock[_get_index(data, grid)]


## Indica si una muestra soporta esa presión sin cambiar: ni cede, ni tiene material
## suelto que asentar, ni barro que apartar.
func is_firm(grid: Vector2i, pressure_kpa: float, max_moisture: float) -> bool:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return true
	var index: int = _get_index(data, grid)
	var support: float = data.support[index]
	var moisture: float = data.surface_moisture[index]
	if not _weather.is_neutral():
		var material: MaterialDefinition = _materials.get(data.surface_material[index])
		var soft: float = _weather.get_soft_moisture(moisture)
		if material != null:
			support *= material.get_strength_kpa(1.0, soft) / maxf(material.get_strength_kpa(1.0, moisture), 0.001)
		moisture = soft
	return support >= pressure_kpa and data.loose_depth[index] <= 0.0 \
			and moisture < max_moisture and data.surface_cover[index] >= 1.0


## Null si el identificador no está en la paleta.
func get_material(material_id: int) -> MaterialDefinition:
	return _materials.get(material_id)


## Copia editable de una muestra global, o null si no está cargada.
func read_column(grid: Vector2i) -> TerrainColumn:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return null
	var index: int = _get_index(data, grid)
	var column: TerrainColumn = data.read_column(index, _materials)
	column.grid = grid
	return column


## Copias editables de las muestras cargadas a menos de radius metros de un punto
## (X, Z) del mundo.
func read_columns_in_radius(center: Vector2, radius: float) -> Array[TerrainColumn]:
	var result: Array[TerrainColumn] = []
	var first := Vector2i(world_to_grid(center - Vector2.ONE * radius).ceil())
	var last := Vector2i(world_to_grid(center + Vector2.ONE * radius).floor())
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var grid := Vector2i(x, z)
			if grid_to_world(grid).distance_to(center) >= radius:
				continue
			var column: TerrainColumn = read_column(grid)
			if column != null:
				result.append(column)
	return result


## Coordenadas de las muestras dentro de un rectángulo girado, cargadas o no. forward
## tiene longitud 1; half_size es la mitad del ancho (x) y del largo (y).
func get_grids_in_box(center: Vector2, forward: Vector2,
		half_size: Vector2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var side := Vector2(-forward.y, forward.x)
	var extent: Vector2 = side.abs() * half_size.x + forward.abs() * half_size.y
	var first := Vector2i(world_to_grid(center - extent).ceil())
	var last := Vector2i(world_to_grid(center + extent).floor())
	var shift: Vector2 = Vector2.ONE * _chunk_size * 0.5
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var offset: Vector2 = Vector2(x, z) * _spacing - shift - center
			if absf(offset.dot(side)) < half_size.x and absf(offset.dot(forward)) < half_size.y:
				result.append(Vector2i(x, z))
	return result


## Motivo por el que una mutación no se puede aplicar, o una cadena vacía. Solo lee.
func get_mutation_problem(mutation: TerrainMutation) -> String:
	if mutation.columns.is_empty():
		return "No hay terreno en la zona"
	# Diferencia de masa por material: cada uno se conserva por separado.
	var balance: Dictionary[int, float] = {mutation.material_id: -mutation.mass_delta}
	var seen: Dictionary[Vector2i, bool] = {}
	for column: TerrainColumn in mutation.columns:
		if not column.is_valid():
			return "La operación produce un estado no válido"
		if seen.has(column.grid):
			return "La operación repite una muestra"
		seen[column.grid] = true
		var data: TerrainChunkData = _find_owner(column.grid)
		if data == null:
			return "La operación sale del terreno cargado"
		for layer: TerrainLayer in column.layers:
			balance[layer.material.material_id] = \
					balance.get(layer.material.material_id, 0.0) + layer.mass
		var slot: int = _get_index(data, column.grid) * TerrainColumn.MAX_LAYERS
		for i: int in range(slot, slot + TerrainColumn.MAX_LAYERS):
			var id: int = data.layer_material[i]
			if id == 0:
				break
			balance[id] = balance.get(id, 0.0) - data.layer_mass[i]
	for difference: float in balance.values():
		if absf(difference) > MASS_TOLERANCE_KG:
			return "La operación no conserva la masa"
	return ""


## Valida la mutación completa antes de escribir nada. Si se rechaza, el terreno
## queda intacto. checked indica que ya se ha validado con el terreno en este estado.
func apply_mutation(mutation: TerrainMutation, checked: bool = false) -> MutationResult:
	var problem: String = "" if checked else get_mutation_problem(mutation)
	if not problem.is_empty():
		return MutationResult.failure(problem)
	var region := Rect2i(mutation.columns[0].grid, Vector2i.ONE)
	var last: Vector2i = region.position
	for column: TerrainColumn in mutation.columns:
		if _is_on_border(column.grid):
			for data: TerrainChunkData in _find_holders(column.grid):
				_write_column(data, column)
		else:
			_write_column(_find_owner(column.grid), column)
		region.position = region.position.min(column.grid)
		last = last.max(column.grid)
	region.end = last + Vector2i.ONE
	_mark_dirty(region)

	var result := MutationResult.new()
	result.ok = true
	result.sequence = _next_sequence
	result.mass_delta = mutation.mass_delta
	result.material_id = mutation.material_id
	_next_sequence += 1
	return result


## Hierba de una muestra global, de 0 a 1.
func get_grass(grid: Vector2i) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	return 0.0 if data == null else data.grass[_get_index(data, grid)] / 255.0


## Quita hierba de una muestra global. amount va de 0 a 1. No cambia el suelo, así que no
## obliga a rehacer la malla ni la colisión.
func wear_grass(grid: Vector2i, amount: float) -> void:
	var owner: TerrainChunkData = _find_owner(grid)
	if owner == null:
		return
	var index: int = _get_index(owner, grid)
	var current: int = owner.grass[index]
	if current == 0 or amount <= 0.0:
		return
	var left: int = maxi(current - ceili(amount * 255.0), 0)
	if not _is_on_border(grid):
		owner.grass[index] = left
		_dirty_grass[owner.chunk_id] = true
		return
	for data: TerrainChunkData in _find_holders(grid):
		data.grass[_get_index(data, grid)] = left
		_dirty_grass[data.chunk_id] = true


## Entrega los chunks cuya hierba ha cambiado y los olvida.
func take_dirty_grass() -> Array[Vector2i]:
	var result: Array[Vector2i] = _dirty_grass.keys()
	_dirty_grass.clear()
	return result


func has_dirty_chunks() -> bool:
	return not _dirty.is_empty()


## Entrega las zonas modificadas de cada chunk y las olvida. Cada una es un Rect2i en
## muestras globales. Las separadas no se unen, para no rehacer lo que hay entre ellas.
func take_dirty_regions() -> Dictionary[Vector2i, Array]:
	var result: Dictionary[Vector2i, Array] = _dirty
	_dirty = {}
	return result


## Masa seca de todo el terreno cargado, en kg. Con material_id, solo la de ese material.
func get_total_mass(material_id: int = 0) -> float:
	var total: float = 0.0
	for data: TerrainChunkData in _chunks.values():
		var origin: Vector2i = get_chunk_grid_rect(data.chunk_id).position
		for z: int in _resolution:
			for x: int in _resolution:
				var is_border: bool = x == 0 or z == 0 or x == _resolution - 1 or z == _resolution - 1
				if is_border and _find_owner(origin + Vector2i(x, z)) != data:
					continue
				var slot: int = (z * _resolution + x) * TerrainColumn.MAX_LAYERS
				for i: int in range(slot, slot + TerrainColumn.MAX_LAYERS):
					if material_id == 0 or data.layer_material[i] == material_id:
						total += data.layer_mass[i]
	return total


func _write_column(data: TerrainChunkData, column: TerrainColumn) -> void:
	var index: int = _get_index(data, column.grid)
	data.soak_column(index, column)
	data.write_column(index, column)
	if data.bury_grass(index, GRASS_MATERIAL):
		_dirty_grass[data.chunk_id] = true


func _mark_dirty(region: Rect2i) -> void:
	for id: Vector2i in _chunks:
		var touched: Rect2i = get_chunk_grid_rect(id).grow(1).intersection(region)
		if touched.has_area():
			var regions: Array = _dirty.get(id, [])
			for i: int in range(regions.size() - 1, -1, -1):
				var other: Rect2i = regions[i]
				if other.intersects(touched):
					touched = touched.merge(other)
					regions.remove_at(i)
			regions.append(touched)
			_dirty[id] = regions
			_chunks[id].revision += 1


func _get_index(data: TerrainChunkData, grid: Vector2i) -> int:
	var local: Vector2i = grid - data.chunk_id * (_resolution - 1)
	return local.y * _resolution + local.x


## Chunk cargado que cuenta la masa de la muestra: el de coordenada mayor.
func _find_owner(grid: Vector2i) -> TerrainChunkData:
	# Caso habitual, sin crear listas: el chunk de coordenada mayor está cargado.
	var id := Vector2i((Vector2(grid) / (_resolution - 1)).floor())
	if _chunks.has(id):
		return _chunks[id]
	if not _is_on_border(grid):
		return null
	var holders: Array[TerrainChunkData] = _find_holders(grid)
	return null if holders.is_empty() else holders[0]


func _is_on_border(grid: Vector2i) -> bool:
	return grid.x % (_resolution - 1) == 0 or grid.y % (_resolution - 1) == 0


## Chunks cargados que contienen la muestra, el de coordenada mayor primero.
func _find_holders(grid: Vector2i) -> Array[TerrainChunkData]:
	var cells: int = _resolution - 1
	var id := Vector2i((Vector2(grid) / cells).floor())
	var on_x: bool = grid.x == id.x * cells
	var on_z: bool = grid.y == id.y * cells
	var result: Array[TerrainChunkData] = []
	_append_loaded(result, id)
	if on_x:
		_append_loaded(result, id + Vector2i.LEFT)
	if on_z:
		_append_loaded(result, id + Vector2i.UP)
	if on_x and on_z:
		_append_loaded(result, id - Vector2i.ONE)
	return result


func _append_loaded(result: Array[TerrainChunkData], id: Vector2i) -> void:
	if _chunks.has(id):
		result.append(_chunks[id])


## Un límite sin vecino cargado se resuelve con el chunk que termina en él.
func _find_chunk_at(world_position: Vector3) -> TerrainChunkData:
	var owner_id: Vector2i = world_to_chunk(world_position)
	if _chunks.has(owner_id):
		return _chunks[owner_id]
	var grid: Vector2 = world_to_grid(_flatten(world_position))
	var snapped_grid: Vector2 = grid.round()
	var on_x: bool = is_equal_approx(grid.x, snapped_grid.x)
	var on_z: bool = is_equal_approx(grid.y, snapped_grid.y)
	for id: Vector2i in [owner_id + Vector2i.LEFT, owner_id + Vector2i.UP, owner_id - Vector2i.ONE]:
		if not _chunks.has(id):
			continue
		var last: Vector2i = get_chunk_grid_rect(id).end - Vector2i.ONE
		var fits_x: bool = id.x == owner_id.x or (on_x and int(snapped_grid.x) == last.x)
		var fits_z: bool = id.y == owner_id.y or (on_z and int(snapped_grid.y) == last.y)
		if fits_x and fits_z:
			return _chunks[id]
	return null


func _flatten(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)
