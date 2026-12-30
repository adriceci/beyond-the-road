class_name TerrainChunkData
extends RefCounted
## Estado canónico de un chunk. La malla, la colisión y las consultas se derivan
## de aquí; ninguna de ellas es fuente de verdad.
##
## El origen local está en el centro del chunk. Las muestras se guardan por filas:
## índice = z * resolution + x. Las muestras del borde están duplicadas en los
## chunks vecinos y deben valer lo mismo en ambos.

var chunk_id: Vector2i
## Muestras por eje.
var resolution: int
## Metros entre muestras.
var sample_spacing: float
## Metros sobre el nivel cero del mundo.
var heights: PackedFloat32Array
## MaterialDefinition.material_id de cada muestra.
var material_ids: PackedInt32Array
## De 0 (seco) a 1 (saturado).
var moisture: PackedFloat32Array
## De 0 (suelto) a 1 (compactado al máximo).
var compaction: PackedFloat32Array
## Aumenta con cada modificación aplicada.
var revision: int = 0


func _init(id: Vector2i, samples_per_axis: int, spacing: float) -> void:
	assert(samples_per_axis >= 2, "Un chunk necesita al menos 2 muestras por eje")
	assert(spacing > 0.0, "La separación entre muestras debe ser positiva")
	chunk_id = id
	resolution = samples_per_axis
	sample_spacing = spacing
	var count: int = resolution * resolution
	heights.resize(count)
	material_ids.resize(count)
	moisture.resize(count)
	compaction.resize(count)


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
