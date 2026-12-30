class_name SpikeTerrainGenerator
extends Resource
## Estado inicial del terreno de prueba. Depende solo de la posición en el mundo,
## de modo que los chunks vecinos coinciden en el borde.

@export var material: MaterialDefinition
## Desnivel a lo largo del eje Z, en metros por metro.
@export_range(-0.3, 0.3, 0.005) var slope: float = 0.03
## Altura de las ondulaciones, en metros. Con 0 el terreno es un plano.
@export_range(0.0, 2.0, 0.01, "suffix:m") var undulation: float = 0.2
## Profundidad de suelo sobre la roca.
@export_range(0.05, 5.0, 0.05, "suffix:m") var soil_depth: float = 0.6

@export_group("Franja de barro")
## El barro es tierra con mucha humedad. Cruza el terreno a lo largo del eje Z.
@export_range(0.0, 32.0, 0.5, "suffix:m") var lane_width: float = 8.0
@export_range(0.0, 1.0, 0.01) var lane_moisture: float = 0.7
@export_range(0.0, 1.0, 0.01) var lane_compaction: float = 0.3

@export_group("Resto del terreno")
@export_range(0.0, 1.0, 0.01) var ground_moisture: float = 0.15
@export_range(0.0, 1.0, 0.01) var ground_compaction: float = 0.55


func generate(chunk_id: Vector2i, resolution: int, spacing: float) -> TerrainChunkData:
	var data := TerrainChunkData.new(chunk_id, resolution, spacing)
	var area: float = spacing * spacing
	var materials: Dictionary[int, MaterialDefinition] = {material.material_id: material}
	for i: int in data.heights.size():
		var grid: Vector2i = chunk_id * (resolution - 1) + data.get_sample_coords(i)
		var point: Vector2 = Vector2(grid) * spacing - Vector2.ONE * data.get_size() * 0.5
		var in_lane: bool = absf(point.x) <= lane_width * 0.5
		data.bedrock[i] = get_height(point) - soil_depth
		var column: TerrainColumn = data.read_column(i, materials)
		var compaction: float = lane_compaction if in_lane else ground_compaction
		column.layers.append(TerrainLayer.create(material,
				soil_depth * area * material.get_density(compaction), compaction,
				lane_moisture if in_lane else ground_moisture))
		data.write_column(i, column)
	return data


## Altura inicial de la superficie. point es la posición (X, Z) en el mundo.
func get_height(point: Vector2) -> float:
	return point.y * slope + undulation * sin(point.x * 0.45) * cos(point.y * 0.35)
