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
## Tramos con barro: centro en Z (x) y longitud (y), en metros. El resto de la franja
## es camino firme. Sin tramos, toda la franja es barro.
@export var mud_stretches: Array[Vector2] = []
@export_range(0.0, 1.0, 0.01) var road_moisture: float = 0.2
@export_range(0.0, 1.0, 0.01) var road_compaction: float = 0.7

@export_group("Resto del terreno")
@export_range(0.0, 1.0, 0.01) var ground_moisture: float = 0.15
@export_range(0.0, 1.0, 0.01) var ground_compaction: float = 0.55

@export_group("Derrumbe de grava")
## Sin material no hay derrumbe. Está al pie de una ladera.
@export var landslide_material: MaterialDefinition
@export var landslide_center: Vector2 = Vector2(-17.0, -10.0)
@export var landslide_radius: Vector2 = Vector2(6.0, 5.0)
@export_range(0.1, 3.0, 0.05, "suffix:m") var landslide_depth: float = 1.1
@export_range(0.0, 8.0, 0.1, "suffix:m") var hill_height: float = 3.5


func generate(chunk_id: Vector2i, resolution: int, spacing: float) -> TerrainChunkData:
	var data := TerrainChunkData.new(chunk_id, resolution, spacing)
	var area: float = spacing * spacing
	var materials: Dictionary[int, MaterialDefinition] = {material.material_id: material}
	for i: int in data.heights.size():
		var grid: Vector2i = chunk_id * (resolution - 1) + data.get_sample_coords(i)
		var point: Vector2 = Vector2(grid) * spacing - Vector2.ONE * data.get_size() * 0.5
		var in_lane: bool = absf(point.x) <= lane_width * 0.5
		var mud: float = _get_mud(point.y)
		data.bedrock[i] = get_height(point) + _get_hill_height(point) - soil_depth
		var column: TerrainColumn = data.read_column(i, materials)
		var compaction: float = lerpf(road_compaction, lane_compaction, mud) if in_lane else ground_compaction
		column.layers.append(TerrainLayer.create(material,
				soil_depth * area * material.get_density(compaction), compaction,
				lerpf(road_moisture, lane_moisture, mud) if in_lane else ground_moisture))
		var gravel: float = _get_landslide_depth(point)
		if gravel > 0.0:
			column.add_loose(landslide_material, gravel * area * landslide_material.loose_density, 0.1)
		data.write_column(i, column)
	return data


## Altura inicial de la superficie. point es la posición (X, Z) en el mundo.
func get_height(point: Vector2) -> float:
	return point.y * slope + undulation * sin(point.x * 0.45) * cos(point.y * 0.35)


## Cuánto barro hay en la franja, de 0 (camino firme) a 1.
func _get_mud(z: float) -> float:
	if mud_stretches.is_empty():
		return 1.0
	var mud: float = 0.0
	for stretch: Vector2 in mud_stretches:
		var outside: float = absf(z - stretch.x) - stretch.y * 0.5
		mud = maxf(mud, 1.0 - smoothstep(-0.5, 0.5, outside))
	return mud


func _get_hill_height(point: Vector2) -> float:
	if landslide_material == null:
		return 0.0
	var across: float = (point.y - landslide_center.y) / 9.0
	return hill_height * smoothstep(landslide_center.x + 3.0, landslide_center.x - 7.0, point.x) \
			* exp(-across * across)


## Grosor de grava: un abanico de borde irregular.
func _get_landslide_depth(point: Vector2) -> float:
	if landslide_material == null:
		return 0.0
	var offset: Vector2 = (point - landslide_center) / landslide_radius
	var edge: float = 1.0 + 0.12 * sin(offset.angle() * 5.0) + 0.06 * sin(offset.angle() * 11.0 + 1.0)
	var distance: float = offset.length() / edge
	return maxf(1.0 - distance * distance, 0.0) * landslide_depth
