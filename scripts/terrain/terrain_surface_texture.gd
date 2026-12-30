class_name TerrainSurfaceTexture
extends RefCounted
## Copia en la GPU del estado visible de un chunk. Canales por muestra: altura (m),
## humedad, compactación y grosor suelto (m).
##
## Lleva un margen de una muestra con las alturas de los vecinos para que la
## iluminación no se corte en los límites.

const CHANNELS: int = 4

var texture: ImageTexture

var _values: PackedFloat32Array
var _side: int


func _init(resolution: int) -> void:
	_side = resolution + 2
	_values.resize(_side * _side * CHANNELS)
	texture = ImageTexture.create_from_image(_create_image())


## region está en muestras globales y puede incluir el margen.
func update(terrain: TerrainService, data: TerrainChunkData, material: MaterialDefinition,
		region: Rect2i) -> void:
	var inner: Rect2i = terrain.get_chunk_grid_rect(data.chunk_id)
	# El margen sin vecino se extrapola de la fila interior: también se rehace.
	var area: Rect2i = region.grow(1).intersection(inner.grow(1))
	var origin: Vector2i = inner.position - Vector2i.ONE
	var loose_scale: float = 1.0 / (data.sample_spacing * data.sample_spacing * material.loose_density)
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var grid := Vector2i(x, z)
			var write: int = ((z - origin.y) * _side + x - origin.x) * CHANNELS
			if inner.has_point(grid):
				var index: int = data.get_sample_index(grid - inner.position)
				_values[write] = data.heights[index]
				_values[write + 1] = data.moisture[index]
				_values[write + 2] = data.compaction[index]
				_values[write + 3] = data.loose_mass[index] * loose_scale
			else:
				_values[write] = _get_margin_height(terrain, data, inner, grid)
	texture.update(_create_image())


## Altura que usa el shader para una muestra local del chunk.
func get_height(coords: Vector2i) -> float:
	return _values[((coords.y + 1) * _side + coords.x + 1) * CHANNELS]


func _get_margin_height(terrain: TerrainService, data: TerrainChunkData, inner: Rect2i,
		grid: Vector2i) -> float:
	var height: float = terrain.get_grid_height(grid)
	if not is_nan(height):
		return height
	var edge: Vector2i = grid.clamp(inner.position, inner.end - Vector2i.ONE)
	var inside: Vector2i = edge * 2 - grid
	return 2.0 * data.heights[data.get_sample_index(edge - inner.position)] \
			- data.heights[data.get_sample_index(inside - inner.position)]


func _create_image() -> Image:
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RGBAF, _values.to_byte_array())
