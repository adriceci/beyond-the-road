class_name TerrainWorld
extends Node3D
## Crea los chunks del terreno y da acceso a su TerrainService.
## El nodo debe estar en el origen del mundo, sin rotación ni escala.

@export var chunk_scene: PackedScene
@export var palette: MaterialPalette
@export var generator: SpikeTerrainGenerator
## Muestras por eje de cada chunk.
@export_range(2, 513) var resolution: int = 129
## Metros entre muestras.
@export_range(0.05, 2.0, 0.005, "suffix:m") var sample_spacing: float = 0.25
@export var chunk_ids: Array[Vector2i] = [Vector2i.ZERO]

var service: TerrainService

var _chunks: Dictionary[Vector2i, TerrainChunk] = {}


func _ready() -> void:
	service = TerrainService.new((resolution - 1) * sample_spacing, palette)
	for id: Vector2i in chunk_ids:
		_load_chunk(id)


## Devuelve null si el chunk no está cargado.
func get_chunk(chunk_id: Vector2i) -> TerrainChunk:
	return _chunks.get(chunk_id)


func _load_chunk(id: Vector2i) -> void:
	var data: TerrainChunkData = generator.generate(id, resolution, sample_spacing)
	service.add_chunk(data)
	var chunk: TerrainChunk = chunk_scene.instantiate()
	chunk.name = "Chunk_%d_%d" % [id.x, id.y]
	chunk.position = service.get_chunk_origin(id)
	add_child(chunk)
	chunk.rebuild(data, palette)
	_chunks[id] = chunk
