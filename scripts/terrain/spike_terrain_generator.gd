class_name SpikeTerrainGenerator
extends Resource
## Estado inicial del terreno de prueba. Depende solo de la posición en el mundo,
## de modo que los chunks vecinos coinciden en el borde.

## Diferencia de grosor por debajo de la cual se considera que nadie ha tocado el suelo.
const UNTOUCHED_M: float = 0.005
## Parte de barro (0 a 1) hasta la que un punto cuenta como borde húmedo y no como barro.
const DAMP_EDGE: float = 0.25
## Distancia al borde de un desvío a la que la hierba vuelve a ser la del campo.
const DETOUR_EDGE_M: float = 0.2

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

@export_group("Hierba")
## Hierba fuera del camino, de 0 a 1. Con 0 no hay.
@export_range(0.0, 1.0, 0.01) var grass_cover: float = 0.0

@export_group("Desvíos")
## Pasos firmes por el bosque para rodear el barro. Cada uno es una lista de puntos (X, Z)
## cuyas esquinas se redondean.
@export var detours: Array[PackedVector2Array] = []
@export_range(1.0, 8.0, 0.1, "suffix:m") var detour_width: float = 3.0
## Hierba que queda en los desvíos respecto a la del campo.
@export_range(0.0, 1.0, 0.01) var detour_grass: float = 0.2

@export_group("Derrumbe de grava")
## Sin material no hay derrumbe. Está al pie de una ladera.
@export var landslide_material: MaterialDefinition
@export var landslide_center: Vector2 = Vector2(-17.0, -10.0)
@export var landslide_radius: Vector2 = Vector2(6.0, 5.0)
@export_range(0.1, 3.0, 0.05, "suffix:m") var landslide_depth: float = 1.1
@export_range(0.0, 8.0, 0.1, "suffix:m") var hill_height: float = 3.5


## Cálculos comunes a todos los chunks. Se llama una vez, antes de repartirlos entre hilos.
func prepare() -> void:
	pass


func generate(chunk_id: Vector2i, resolution: int, spacing: float) -> TerrainChunkData:
	var detour_distances: PackedFloat32Array = _get_detour_distances(chunk_id, resolution, spacing)
	var data := TerrainChunkData.new(chunk_id, resolution, spacing)
	var area: float = spacing * spacing
	var materials: Dictionary[int, MaterialDefinition] = {material.material_id: material}
	for i: int in data.heights.size():
		var grid: Vector2i = chunk_id * (resolution - 1) + data.get_sample_coords(i)
		var point: Vector2 = Vector2(grid) * spacing - Vector2.ONE * data.get_size() * 0.5
		var lane: float = _get_lane(point.x)
		var mud: float = _get_mud(point)
		data.bedrock[i] = get_height(point) + _get_hill_height(point) - soil_depth
		var column: TerrainColumn = data.read_column(i, materials)
		var compaction: float = lerpf(
				lerpf(ground_compaction, road_compaction, lane), lane_compaction, mud)
		column.layers.append(TerrainLayer.create(material,
				soil_depth * area * material.get_density(compaction), compaction,
				lerpf(lerpf(ground_moisture, road_moisture, lane), lane_moisture, mud)))
		var gravel: float = _get_landslide_depth(point)
		if gravel > 0.0:
			column.add_loose(landslide_material, gravel * area * landslide_material.loose_density, 0.1)
		data.write_column(i, column)
		data.grass[i] = roundi(_get_grass(point, lane, mud, detour_distances[i]) * 255.0)
		data.bury_grass(i, material.material_id)
	return data


## Pone hierba en un terreno guardado antes de que existiera. Solo donde el suelo sigue
## como al principio.
func plant_grass(data: TerrainChunkData) -> void:
	var detour_distances: PackedFloat32Array = _get_detour_distances(
			data.chunk_id, data.resolution, data.sample_spacing)
	data.grass.resize(data.heights.size())
	for i: int in data.heights.size():
		var grid: Vector2i = data.chunk_id * (data.resolution - 1) + data.get_sample_coords(i)
		var point: Vector2 = Vector2(grid) * data.sample_spacing - Vector2.ONE * data.get_size() * 0.5
		var untouched: bool = absf(data.heights[i] - data.bedrock[i] - soil_depth) < UNTOUCHED_M
		data.grass[i] = roundi(_get_grass(point, _get_lane(point.x), _get_mud(point),
				detour_distances[i]) * 255.0) \
				if untouched else 0
		data.bury_grass(i, material.material_id)


## Altura inicial de la superficie. point es la posición (X, Z) en el mundo.
func get_height(point: Vector2) -> float:
	return point.y * slope + undulation * sin(point.x * 0.45) * cos(point.y * 0.35)


## Recorrido de cada desvío, con las esquinas redondeadas.
func get_detour_paths() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for detour: PackedVector2Array in detours:
		result.append(_smooth(detour, 2))
	return result


## Redondea las esquinas de un recorrido. Cada pasada las recorta (algoritmo de Chaikin).
static func _smooth(path: PackedVector2Array, passes: int) -> PackedVector2Array:
	for pass_index: int in passes:
		var smooth := PackedVector2Array([path[0]])
		for i: int in path.size() - 1:
			smooth.append(path[i].lerp(path[i + 1], 0.25))
			smooth.append(path[i].lerp(path[i + 1], 0.75))
		smooth.append(path[-1])
		path = smooth
	return path


## Distancia de cada muestra de un chunk al desvío más cercano, o INF si está lejos.
## Recorre solo lo que rodea a cada tramo: hacerlo muestra a muestra tarda diez veces más.
func _get_detour_distances(chunk_id: Vector2i, resolution: int, spacing: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(resolution * resolution)
	result.fill(INF)
	var cells: int = resolution - 1
	var corner: Vector2 = Vector2.ONE * cells * spacing * 0.5
	var origin: Vector2 = Vector2(chunk_id * cells) * spacing - corner
	var reach: Vector2 = Vector2.ONE * (detour_width * 0.5 + DETOUR_EDGE_M)
	for path: PackedVector2Array in get_detour_paths():
		for i: int in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var first := Vector2i(((a.min(b) - reach - origin) / spacing).ceil()).maxi(0)
			var last := Vector2i(((a.max(b) + reach - origin) / spacing).floor()).mini(cells)
			for z: int in range(first.y, last.y + 1):
				for x: int in range(first.x, last.x + 1):
					# La misma cuenta en los dos chunks de un borde: así coinciden del todo.
					var point: Vector2 = Vector2(chunk_id * cells + Vector2i(x, z)) * spacing - corner
					var distance: float = point.distance_to(
							Geometry2D.get_closest_point_to_segment(point, a, b))
					if distance < result[z * resolution + x]:
						result[z * resolution + x] = distance
	return result


## Distancia al desvío más cercano, en metros. Más allá de reach devuelve INF.
static func _get_path_distance(point: Vector2, paths: Array[PackedVector2Array], reach: float) -> float:
	var best: float = INF
	for path: PackedVector2Array in paths:
		for i: int in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			# Descarte rápido: la mayoría de los puntos están lejos.
			if point.x < minf(a.x, b.x) - reach or point.x > maxf(a.x, b.x) + reach \
					or point.y < minf(a.y, b.y) - reach or point.y > maxf(a.y, b.y) + reach:
				continue
			best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return best


## Indica si a menos de margin metros de un punto hay camino, barro, grava o desvío.
## paths es el resultado de get_detour_paths.
func is_reserved(point: Vector2, margin: float, paths: Array[PackedVector2Array]) -> bool:
	if _get_path_distance(point, paths, detour_width + margin) < detour_width * 0.5 + margin:
		return true
	for i: int in 9:
		var near: Vector2 = point if i == 8 else point + Vector2.from_angle(i * TAU / 8.0) * margin
		if absf(near.x) < lane_width * 0.5 or _get_mud(near) > DAMP_EDGE \
				or _get_landslide_depth(near) > 0.0:
			return true
	return false


## Cuánto pertenece un punto a la franja, de 0 a 1. Con tramos, el borde es gradual.
func _get_lane(x: float) -> float:
	var outside: float = absf(x) - lane_width * 0.5
	return float(outside <= 0.0) if mud_stretches.is_empty() else 1.0 - smoothstep(-0.8, 0.8, outside)


## Cuánto barro hay, de 0 a 1.
func _get_mud(point: Vector2) -> float:
	if mud_stretches.is_empty():
		return _get_lane(point.x)
	var mud: float = 0.0
	for stretch: Vector2 in mud_stretches:
		mud = maxf(mud, get_puddle(Vector2(point.x, point.y - stretch.x), lane_width, stretch.y, stretch.x))
	return mud


## Charco alargado de borde irregular, algo más ancho que el camino. point es la posición
## respecto a su centro, con Y a lo largo del camino, y center, dónde está en él.
static func get_puddle(point: Vector2, width: float, length: float, center: float) -> float:
	var offset := Vector2(point.x / (width * 0.5 + 0.6), point.y / (length * 0.5 + 0.4))
	var distance: float = pow(pow(absf(offset.x), 4.0) + pow(absf(offset.y), 4.0), 0.25)
	distance += 0.08 * sin(point.x * 1.9 + center) + 0.06 * sin(point.x * 4.3 - (point.y + center) * 2.1)
	return 1.0 - smoothstep(0.75, 1.1, distance)


## Hierba inicial, de 0 a 1: menos en los bordes del camino y con claros irregulares.
func _get_grass(point: Vector2, lane: float, mud: float,
		detour_distance: float) -> float:
	if grass_cover <= 0.0:
		return 0.0
	var patches: float = 0.8 + 0.2 * sin(point.x * 1.3 + sin(point.y * 0.9) * 2.0) \
			* sin(point.y * 1.1 + sin(point.x * 0.7) * 2.0)
	patches *= lerpf(detour_grass, 1.0,
			smoothstep(-0.6, DETOUR_EDGE_M, detour_distance - detour_width * 0.5))
	return clampf(grass_cover * patches * (1.0 - lane) * (1.0 - smoothstep(0.0, 0.3, mud)), 0.0, 1.0)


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
