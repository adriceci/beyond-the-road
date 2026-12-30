class_name TerrainService
extends RefCounted
## Punto de acceso al estado del terreno: resuelve coordenadas del mundo a chunks
## y consulta la superficie. Las mutaciones se añaden en la Fase 2.
##
## El chunk (0, 0) está centrado en el origen del mundo. Un punto situado justo en
## un límite pertenece al chunk de coordenada mayor.

var _chunks: Dictionary[Vector2i, TerrainChunkData] = {}
var _chunk_size: float
var _query: SurfaceQueryService


func _init(chunk_size: float, palette: MaterialPalette) -> void:
	assert(chunk_size > 0.0, "El tamaño de chunk debe ser positivo")
	_chunk_size = chunk_size
	_query = SurfaceQueryService.new(palette)


func add_chunk(data: TerrainChunkData) -> void:
	assert(is_equal_approx(data.get_size(), _chunk_size), "Tamaño de chunk incompatible")
	_chunks[data.chunk_id] = data


## Devuelve null si el chunk no está cargado.
func get_chunk_data(chunk_id: Vector2i) -> TerrainChunkData:
	return _chunks.get(chunk_id)


func world_to_chunk(world_position: Vector3) -> Vector2i:
	return Vector2i((_flatten(world_position) / _chunk_size + Vector2.ONE * 0.5).floor())


## Centro del chunk en el mundo, a altura cero.
func get_chunk_origin(chunk_id: Vector2i) -> Vector3:
	return Vector3(chunk_id.x, 0.0, chunk_id.y) * _chunk_size


## Posición (X, Z) respecto al centro del chunk indicado.
func world_to_local(world_position: Vector3, chunk_id: Vector2i) -> Vector2:
	return _flatten(world_position) - Vector2(chunk_id) * _chunk_size


## Devuelve null si no hay terreno cargado en esa posición. Se ignora la Y.
func get_surface_sample(world_position: Vector3) -> SurfaceSample:
	var data: TerrainChunkData = _find_chunk_at(world_position)
	if data == null:
		return null
	return _query.sample(data, world_to_local(world_position, data.chunk_id))


## Un límite sin vecino cargado se resuelve con el chunk que termina en él.
func _find_chunk_at(world_position: Vector3) -> TerrainChunkData:
	var owner_id: Vector2i = world_to_chunk(world_position)
	var local: Vector2 = world_to_local(world_position, owner_id)
	var start: float = -_chunk_size * 0.5
	var on_x: bool = is_equal_approx(local.x, start)
	var on_z: bool = is_equal_approx(local.y, start)
	var candidates: Array[Vector2i] = [owner_id]
	if on_x:
		candidates.append(owner_id + Vector2i.LEFT)
	if on_z:
		candidates.append(owner_id + Vector2i.UP)
	if on_x and on_z:
		candidates.append(owner_id - Vector2i.ONE)
	for id: Vector2i in candidates:
		if _chunks.has(id):
			return _chunks[id]
	return null


func _flatten(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)
