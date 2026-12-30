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

var _chunks: Dictionary[Vector2i, TerrainChunkData] = {}
var _materials: Dictionary[int, MaterialDefinition] = {}
var _resolution: int
var _spacing: float
var _chunk_size: float
var _query: SurfaceQueryService
var _next_sequence: int = 0
## Muestras globales modificadas desde la última recogida, por chunk. Incluye las
## que tocan el chunk desde fuera, porque afectan a sus normales.
var _dirty: Dictionary[Vector2i, Rect2i] = {}


func _init(resolution: int, spacing: float, palette: MaterialPalette) -> void:
	assert(resolution >= 2 and spacing > 0.0, "Resolución o separación no válidas")
	_resolution = resolution
	_spacing = spacing
	_chunk_size = (resolution - 1) * spacing
	_query = SurfaceQueryService.new(palette)
	for definition: MaterialDefinition in palette.materials:
		_materials[definition.material_id] = definition


## Añade o sustituye un chunk y lo marca para regenerar junto con sus vecinos.
func add_chunk(data: TerrainChunkData) -> void:
	assert(data.resolution == _resolution and is_equal_approx(data.sample_spacing, _spacing),
			"Chunk incompatible")
	_chunks[data.chunk_id] = data
	_mark_dirty(get_chunk_grid_rect(data.chunk_id))


## Devuelve null si el chunk no está cargado.
func get_chunk_data(chunk_id: Vector2i) -> TerrainChunkData:
	return _chunks.get(chunk_id)


func get_chunk_ids() -> Array[Vector2i]:
	return _chunks.keys()


func get_chunk_size() -> float:
	return _chunk_size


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
	return _query.sample(data, world_to_local(world_position, data.chunk_id))


## Altura de una muestra global, o NAN si no está cargada.
func get_grid_height(grid: Vector2i) -> float:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return NAN
	return data.heights[_get_index(data, grid)]


## Copia editable de una muestra global, o null si no está cargada.
func read_column(grid: Vector2i) -> TerrainColumn:
	var data: TerrainChunkData = _find_owner(grid)
	if data == null:
		return null
	var index: int = _get_index(data, grid)
	var column: TerrainColumn = data.read_column(index, _materials[data.material_ids[index]])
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


## Copias editables de las muestras cargadas dentro de un rectángulo girado. forward
## tiene longitud 1; half_size es la mitad del ancho (x) y del largo (y).
func read_columns_in_box(center: Vector2, forward: Vector2,
		half_size: Vector2) -> Array[TerrainColumn]:
	var result: Array[TerrainColumn] = []
	var side := Vector2(-forward.y, forward.x)
	var extent: Vector2 = side.abs() * half_size.x + forward.abs() * half_size.y
	var first := Vector2i(world_to_grid(center - extent).ceil())
	var last := Vector2i(world_to_grid(center + extent).floor())
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var grid := Vector2i(x, z)
			var offset: Vector2 = grid_to_world(grid) - center
			if absf(offset.dot(side)) >= half_size.x or absf(offset.dot(forward)) >= half_size.y:
				continue
			var column: TerrainColumn = read_column(grid)
			if column != null:
				result.append(column)
	return result


## Valida la mutación completa antes de escribir nada. Si se rechaza, el terreno
## queda intacto.
func apply_mutation(mutation: TerrainMutation) -> MutationResult:
	if mutation.columns.is_empty():
		return MutationResult.failure("No hay terreno en la zona")
	var balance: float = 0.0
	var seen: Dictionary[Vector2i, bool] = {}
	for column: TerrainColumn in mutation.columns:
		if not column.is_valid():
			return MutationResult.failure("La operación produce un estado no válido")
		if seen.has(column.grid):
			return MutationResult.failure("La operación repite una muestra")
		seen[column.grid] = true
		var data: TerrainChunkData = _find_owner(column.grid)
		if data == null:
			return MutationResult.failure("La operación sale del terreno cargado")
		var index: int = _get_index(data, column.grid)
		balance += column.get_total_mass() - data.firm_mass[index] - data.loose_mass[index]
	if absf(balance - mutation.mass_delta) > MASS_TOLERANCE_KG:
		return MutationResult.failure("La operación no conserva la masa")

	var region := Rect2i(mutation.columns[0].grid, Vector2i.ONE)
	for column: TerrainColumn in mutation.columns:
		if _is_on_border(column.grid):
			for data: TerrainChunkData in _find_holders(column.grid):
				data.write_column(_get_index(data, column.grid), column)
		else:
			var data: TerrainChunkData = _find_owner(column.grid)
			data.write_column(_get_index(data, column.grid), column)
		region = region.merge(Rect2i(column.grid, Vector2i.ONE))
	_mark_dirty(region)

	var result := MutationResult.new()
	result.ok = true
	result.sequence = _next_sequence
	result.mass_delta = mutation.mass_delta
	_next_sequence += 1
	return result


func has_dirty_chunks() -> bool:
	return not _dirty.is_empty()


## Entrega las zonas modificadas (muestras globales) por chunk y las olvida.
func take_dirty_regions() -> Dictionary[Vector2i, Rect2i]:
	var result: Dictionary[Vector2i, Rect2i] = _dirty
	_dirty = {}
	return result


## Masa seca de todo el terreno cargado, en kg.
func get_total_mass() -> float:
	var total: float = 0.0
	for data: TerrainChunkData in _chunks.values():
		var origin: Vector2i = get_chunk_grid_rect(data.chunk_id).position
		for z: int in _resolution:
			for x: int in _resolution:
				var is_border: bool = x == 0 or z == 0 or x == _resolution - 1 or z == _resolution - 1
				if is_border and _find_owner(origin + Vector2i(x, z)) != data:
					continue
				var index: int = z * _resolution + x
				total += data.firm_mass[index] + data.loose_mass[index]
	return total


func _mark_dirty(region: Rect2i) -> void:
	for id: Vector2i in _chunks:
		var touched: Rect2i = get_chunk_grid_rect(id).grow(1).intersection(region)
		if touched.has_area():
			_dirty[id] = _dirty[id].merge(touched) if _dirty.has(id) else touched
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
