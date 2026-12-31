class_name TerrainChunkData
extends RefCounted
## Estado canónico de un chunk (ver ADR-0002 y ADR-0007). La malla, la colisión y las
## consultas se derivan de aquí; ninguna de ellas es fuente de verdad.
##
## El origen local está en el centro del chunk. Las muestras se guardan por filas:
## índice = z * resolution + x. Las muestras del borde están duplicadas en los
## chunks vecinos y TerrainService las mantiene iguales.

## Una superficie más fina que esto deja ver y notar lo que tiene debajo.
const COVER_M: float = 0.02
## Lo que puede avanzar el agua más allá de la orilla inicial, por ejemplo por una rodada.
const SHORE_M: float = 0.2
## Altura del agua donde no hay ningún charco cerca.
const NO_WATER: float = -1000.0

var chunk_id: Vector2i
## Muestras por eje.
var resolution: int
## Metros entre muestras.
var sample_spacing: float
## Altura de la roca, en metros. No cambia.
var bedrock: PackedFloat32Array
## Capas de cada muestra, de abajo arriba. La capa n de la muestra i está en
## i * TerrainColumn.MAX_LAYERS + n. Un material 0 indica que no hay más capas.
var layer_material: PackedInt32Array
## Masa seca, en kg. Doble precisión para que las sumas sean estables.
var layer_mass: PackedFloat64Array
var layer_compaction: PackedFloat32Array
var layer_moisture: PackedFloat32Array
## Cuánta hierba hay, de 0 a 255. No se deduce del suelo: rodar sobre tierra firme no
## la deforma, pero sí aplasta la hierba.
var grass: PackedByteArray
## Altura del agua y humedad mínima del suelo que rodea a los charcos. Con humedad 1 puede
## haber agua; con menos, solo barro. Vacías si el chunk no tiene ninguno.
var water_level: PackedFloat32Array
var water_soak: PackedFloat32Array

## Cachés derivadas de los campos anteriores, por muestra.
## Altura de la superficie, en metros.
var heights: PackedFloat32Array
## Material de la superficie, o 0 si es roca.
var surface_material: PackedInt32Array
var surface_moisture: PackedFloat32Array
## Compactación de la parte firme de la superficie. 0 si todo está suelto.
var surface_compaction: PackedFloat32Array
## Grosor suelto de la superficie, en metros.
var loose_depth: PackedFloat32Array
## Presión que soporta el conjunto de capas, en kPa.
var support: PackedFloat32Array
## Cuánto oculta la superficie a lo que tiene debajo, de 0 a 1.
var surface_cover: PackedFloat32Array
## Material que hay bajo la superficie, o 0 si es roca, y su humedad.
var under_material: PackedInt32Array
var under_moisture: PackedFloat32Array
## Aumenta con cada modificación aplicada.
var revision: int = 0


func _init(id: Vector2i, samples_per_axis: int, spacing: float) -> void:
	assert(samples_per_axis >= 2, "Un chunk necesita al menos 2 muestras por eje")
	assert(spacing > 0.0, "La separación entre muestras debe ser positiva")
	chunk_id = id
	resolution = samples_per_axis
	sample_spacing = spacing
	var count: int = resolution * resolution
	bedrock.resize(count)
	layer_material.resize(count * TerrainColumn.MAX_LAYERS)
	layer_mass.resize(count * TerrainColumn.MAX_LAYERS)
	layer_compaction.resize(count * TerrainColumn.MAX_LAYERS)
	layer_moisture.resize(count * TerrainColumn.MAX_LAYERS)
	grass.resize(count)
	heights.resize(count)
	surface_material.resize(count)
	surface_moisture.resize(count)
	surface_compaction.resize(count)
	loose_depth.resize(count)
	support.resize(count)
	surface_cover.resize(count)
	under_material.resize(count)
	under_moisture.resize(count)


## Lado del chunk, en metros.
func get_size() -> float:
	return (resolution - 1) * sample_spacing


func is_valid_sample(coords: Vector2i) -> bool:
	return coords.x >= 0 and coords.y >= 0 and coords.x < resolution and coords.y < resolution


## coords.x es la columna (eje X) y coords.y la fila (eje Z).
## Devuelve -1 si está fuera del chunk.
func get_sample_index(coords: Vector2i) -> int:
	return coords.y * resolution + coords.x if is_valid_sample(coords) else -1


func get_sample_coords(index: int) -> Vector2i:
	return Vector2i(index % resolution, index / resolution)


## Posición local (X, Z) de una muestra, en metros.
func sample_to_local(coords: Vector2i) -> Vector2:
	return Vector2(coords) * sample_spacing - Vector2.ONE * get_size() * 0.5


## Coordenadas de cuadrícula con decimales de una posición local (X, Z).
func local_to_grid(local: Vector2) -> Vector2:
	return (local + Vector2.ONE * get_size() * 0.5) / sample_spacing


## Muestra más cercana a una posición local (X, Z). Puede quedar fuera del chunk.
func local_to_sample(local: Vector2) -> Vector2i:
	return Vector2i(local_to_grid(local).round())


## materials relaciona cada material_id con su definición.
func read_column(index: int, materials: Dictionary[int, MaterialDefinition]) -> TerrainColumn:
	var column := TerrainColumn.new()
	column.area = sample_spacing * sample_spacing
	column.bedrock = bedrock[index]
	var slot: int = index * TerrainColumn.MAX_LAYERS
	for i: int in TerrainColumn.MAX_LAYERS:
		var id: int = layer_material[slot + i]
		if id == 0:
			break
		column.layers.append(TerrainLayer.create(materials[id], layer_mass[slot + i],
				layer_compaction[slot + i], layer_moisture[slot + i]))
	return column


## Escribe la columna y actualiza las cachés. Solo debe llamarlo TerrainService o
## quien esté creando el chunk.
func write_column(index: int, column: TerrainColumn) -> void:
	var slot: int = index * TerrainColumn.MAX_LAYERS
	for i: int in TerrainColumn.MAX_LAYERS:
		if i >= column.layers.size():
			layer_material[slot + i] = 0
			layer_mass[slot + i] = 0.0
			layer_compaction[slot + i] = 0.0
			layer_moisture[slot + i] = 0.0
			continue
		var layer: TerrainLayer = column.layers[i]
		layer_material[slot + i] = layer.material.material_id
		layer_mass[slot + i] = layer.mass
		layer_compaction[slot + i] = layer.compaction
		layer_moisture[slot + i] = layer.moisture
		# Se usa el valor ya redondeado a 32 bits: así, recalcular la altura al
		# cargar da exactamente el mismo resultado.
		layer.compaction = layer_compaction[slot + i]
	_update_caches(index, column)


## Prepara el chunk para tener charcos.
func add_water() -> void:
	if water_level.is_empty():
		water_level.resize(heights.size())
		water_level.fill(NO_WATER)
		water_soak.resize(heights.size())


## Profundidad del agua en una muestra, en metros, si el suelo está a esa altura.
func get_water_depth(index: int, height: float) -> float:
	if water_soak.is_empty() or water_soak[index] < 1.0:
		return 0.0
	return maxf(water_level[index] - height, 0.0)


## El suelo que rodea a un charco está siempre mojado, también el que se acaba de echar.
func soak_column(index: int, column: TerrainColumn) -> void:
	if water_soak.is_empty() or water_soak[index] <= 0.0:
		return
	for layer: TerrainLayer in column.layers:
		layer.moisture = maxf(layer.moisture, water_soak[index])


## La hierba no asoma por encima del material suelto ni crece en otro que no sea el suyo.
## Devuelve true si ha cambiado.
func bury_grass(index: int, grass_material: int) -> bool:
	if grass[index] == 0:
		return false
	var room: float = 1.0 - minf(loose_depth[index] / COVER_M, 1.0)
	if surface_material[index] != grass_material:
		room = minf(room, 1.0 - surface_cover[index])
	var limit: int = roundi(room * 255.0)
	if grass[index] <= limit:
		return false
	grass[index] = limit
	return true


## Comprueba todas las muestras y recalcula sus cachés, por ejemplo al cargar una
## partida. Devuelve false si alguna no es válida.
func rebuild_caches(materials: Dictionary[int, MaterialDefinition]) -> bool:
	# Casi todo el suelo es una sola capa igual a la de al lado: se calcula una vez y se copia.
	var model: int = -1
	var model_slot: int = 0
	var model_depth: float = 0.0
	for i: int in heights.size():
		var slot: int = i * TerrainColumn.MAX_LAYERS
		if model >= 0 and layer_mass[slot] == layer_mass[model_slot] \
				and layer_material[slot] == layer_material[model_slot] \
				and layer_compaction[slot] == layer_compaction[model_slot] \
				and layer_moisture[slot] == layer_moisture[model_slot] \
				and layer_material[slot + 1] == 0 and layer_material[slot + 2] == 0 \
				and layer_material[slot + 3] == 0 and is_finite(bedrock[i]):
			_copy_caches(model, i)
			heights[i] = bedrock[i] + model_depth
			continue
		var ended: bool = false
		for n: int in TerrainColumn.MAX_LAYERS:
			var id: int = layer_material[slot + n]
			if id == 0:
				ended = true
			elif ended or not materials.has(id):
				return false
		var column: TerrainColumn = read_column(i, materials)
		if not column.is_valid() or not is_finite(column.bedrock):
			return false
		_update_caches(i, column)
		if column.layers.size() == 1:
			model = i
			model_slot = slot
			model_depth = column.get_depth(column.layers[0])
	return true


## Copia todas las cachés de una muestra a otra, menos la altura.
func _copy_caches(from: int, to: int) -> void:
	support[to] = support[from]
	surface_material[to] = surface_material[from]
	surface_moisture[to] = surface_moisture[from]
	surface_compaction[to] = surface_compaction[from]
	loose_depth[to] = loose_depth[from]
	surface_cover[to] = surface_cover[from]
	under_material[to] = under_material[from]
	under_moisture[to] = under_moisture[from]


func _update_caches(index: int, column: TerrainColumn) -> void:
	heights[index] = column.get_height()
	support[index] = column.get_support_kpa()
	var top: TerrainLayer = column.get_top()
	if top == null:
		surface_material[index] = 0
		surface_moisture[index] = 0.0
		surface_compaction[index] = 1.0
		loose_depth[index] = 0.0
		surface_cover[index] = 1.0
		under_material[index] = 0
		under_moisture[index] = 0.0
		return
	var start: int = column.get_surface_start()
	var firm: TerrainLayer = top
	loose_depth[index] = 0.0
	if top.is_loose():
		loose_depth[index] = column.get_depth(top)
		if column.layers.size() - 1 > start:
			firm = column.layers[-2]
	surface_material[index] = top.material.material_id
	surface_moisture[index] = top.moisture
	surface_compaction[index] = firm.compaction
	if start > 0:
		var under: TerrainLayer = column.layers[start - 1]
		under_material[index] = under.material.material_id
		under_moisture[index] = under.moisture
	else:
		under_material[index] = 0
		under_moisture[index] = 0.0
	# Casi siempre basta con la capa superior para ocultar lo de debajo.
	var depth: float = column.get_depth(top)
	surface_cover[index] = 1.0 if depth >= COVER_M \
			else minf(column.get_surface_depth() / COVER_M, 1.0)
