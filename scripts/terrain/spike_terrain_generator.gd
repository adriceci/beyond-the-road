class_name SpikeTerrainGenerator
extends Resource
## Estado inicial del terreno de prueba. Depende solo de la posición en el mundo,
## de modo que los chunks vecinos coinciden en el borde.

@export var ground_material: MaterialDefinition
@export var lane_material: MaterialDefinition
## Desnivel a lo largo del eje Z, en metros por metro.
@export_range(-0.3, 0.3, 0.005) var slope: float = 0.03
## Altura de las ondulaciones, en metros. Con 0 el terreno es un plano.
@export_range(0.0, 2.0, 0.01, "suffix:m") var undulation: float = 0.2
## Ancho de la franja de barro que cruza el terreno a lo largo del eje Z.
@export_range(0.0, 32.0, 0.5, "suffix:m") var lane_width: float = 8.0
@export_range(0.0, 1.0, 0.01) var ground_moisture: float = 0.2
@export_range(0.0, 1.0, 0.01) var lane_moisture: float = 0.7
@export_range(0.0, 1.0, 0.01) var initial_compaction: float = 0.3


func generate(chunk_id: Vector2i, resolution: int, spacing: float) -> TerrainChunkData:
	var data := TerrainChunkData.new(chunk_id, resolution, spacing)
	var origin: Vector2 = Vector2(chunk_id) * data.get_size()
	for i: int in data.heights.size():
		var point: Vector2 = origin + data.sample_to_local(data.get_sample_coords(i))
		var in_lane: bool = absf(point.x) <= lane_width * 0.5
		data.heights[i] = get_height(point)
		data.material_ids[i] = (lane_material if in_lane else ground_material).material_id
		data.moisture[i] = lane_moisture if in_lane else ground_moisture
		data.compaction[i] = initial_compaction
	return data


## point es la posición (X, Z) en el mundo.
func get_height(point: Vector2) -> float:
	return point.y * slope + undulation * sin(point.x * 0.45) * cos(point.y * 0.35)
