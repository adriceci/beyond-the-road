class_name TerrainSurfaceTexture
extends RefCounted
## Copia en la GPU del estado visible de un chunk. Canales por muestra: altura (m),
## humedad, compactación y grosor suelto (m). Una segunda textura lleva cuánto se ve
## de cada material (tierra, grava y roca) y si hay piedras o terrones. La nieve, la arena y el
## asfalto van en una tercera, que solo se crea en los chunks que los tienen.
##
## Lleva un margen de una muestra con las alturas de los vecinos para que la
## iluminación no se corte en los límites.

const CHANNELS: int = 4
const GRAVEL_CHANNEL: int = 1
const CLUTTER_CHANNEL: int = 3
## Hace falta este grosor suelto para que haya piedras o terrones.
const CLUTTER_MIN_LOOSE_M: float = 0.01
## La tierra con más humedad se dibuja sin terrones: es barro.
const CLUTTER_MAX_MOISTURE: float = 0.5

var texture: ImageTexture
var material_texture: ImageTexture
## Hay, o ha habido, piedras o terrones sueltos en el chunk.
var has_clutter: bool = false
## Null mientras no haga falta.
var extra_texture: ImageTexture

var _values: PackedFloat32Array
var _weights: PackedByteArray
var _extra: PackedByteArray
var _channels: Dictionary[int, int] = {}
var _side: int
var _image: Image
var _weights_image: Image
var _extra_image: Image


func _init(resolution: int, palette: MaterialPalette) -> void:
	_side = resolution + 2
	_values.resize(_side * _side * CHANNELS)
	_weights.resize(_side * _side * CHANNELS)
	for id: int in palette.get_by_id().keys() + [0]:
		_channels[id] = palette.get_channel(id)
	texture = ImageTexture.create_from_image(_create_image())
	material_texture = ImageTexture.create_from_image(_create_weights_image())


## Calcula lo que se enviará a la GPU. Puede llamarse desde otro hilo si nadie cambia el
## terreno mientras tanto. regions contiene Rect2i en muestras globales y puede incluir el
## margen.
func prepare(terrain: TerrainService, data: TerrainChunkData, regions: Array) -> void:
	for region: Rect2i in regions:
		_write_region(terrain, data, region)
	_image = _create_image()
	_weights_image = _create_weights_image()
	if not _extra.is_empty():
		_extra_image = Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, _extra)


## Envía a la GPU lo último que se calculó.
func upload() -> void:
	texture.update(_image)
	material_texture.update(_weights_image)
	if _extra_image != null:
		if extra_texture == null:
			extra_texture = ImageTexture.create_from_image(_extra_image)
		else:
			extra_texture.update(_extra_image)
		_extra_image = null
	_image = null
	_weights_image = null


func _write_region(terrain: TerrainService, data: TerrainChunkData, region: Rect2i) -> void:
	var inner: Rect2i = terrain.get_chunk_grid_rect(data.chunk_id)
	# El margen sin vecino se extrapola de la fila interior: también se rehace.
	var area: Rect2i = region.grow(1).intersection(inner.grow(1))
	var origin: Vector2i = inner.position - Vector2i.ONE
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var grid := Vector2i(x, z)
			var write: int = ((z - origin.y) * _side + x - origin.x) * CHANNELS
			if inner.has_point(grid):
				var index: int = data.get_sample_index(grid - inner.position)
				_values[write] = data.heights[index]
				var cover: float = data.surface_cover[index]
				_values[write + 1] = lerpf(
						data.under_moisture[index], data.surface_moisture[index], cover)
				_values[write + 2] = data.surface_compaction[index]
				_values[write + 3] = data.loose_depth[index]
				_write_weights(write, data, index, cover)
			else:
				_values[write] = _get_margin_height(terrain, data, inner, grid)


## Altura que usa el shader para una muestra local del chunk.
func get_height(coords: Vector2i) -> float:
	return _values[((coords.y + 1) * _side + coords.x + 1) * CHANNELS]


## Parte visible de un material (canal de MaterialPalette) en una muestra local.
func get_weight(coords: Vector2i, channel: int) -> float:
	var index: int = ((coords.y + 1) * _side + coords.x + 1) * CHANNELS + channel
	if channel < CHANNELS:
		return _weights[index] / 255.0
	return 0.0 if _extra.is_empty() else _extra[index - CHANNELS] / 255.0


func _write_weights(write: int, data: TerrainChunkData, index: int, cover: float) -> void:
	for channel: int in CHANNELS:
		_weights[write + channel] = 0
	var top: int = roundi(cover * 255.0)
	var surface: int = _channels[data.surface_material[index]]
	if not _extra.is_empty():
		for channel: int in CHANNELS:
			_extra[write + channel] = 0
	_add_weight(write, surface, top)
	_add_weight(write, _channels[data.under_material[index]], 255 - top)
	if data.loose_depth[index] >= CLUTTER_MIN_LOOSE_M and (surface == GRAVEL_CHANNEL
			or (surface < CHANNELS and data.surface_moisture[index] < CLUTTER_MAX_MOISTURE)):
		_weights[write + CLUTTER_CHANNEL] = 255
		has_clutter = true


func _add_weight(write: int, channel: int, amount: int) -> void:
	if amount == 0:
		return
	if channel < CHANNELS:
		_weights[write + channel] += amount
		return
	if _extra.is_empty():
		_extra.resize(_weights.size())
	_extra[write + channel - CHANNELS] += amount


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


func _create_weights_image() -> Image:
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, _weights)
