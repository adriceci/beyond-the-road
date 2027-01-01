class_name RegionGenerator
extends SpikeTerrainGenerator
## Valle con un camino curvo que lo recorre a lo largo del eje Z. Todo lo que hay en el
## camino se sitúa por su Z: barro, tierra blanda y piedras.
##
## El camino debe avanzar siempre hacia -Z. La altura depende de la Z, no de las curvas.

## Lo que se busca el camino a cada lado de un punto, además de su media anchura.
const ROAD_REACH_M: float = 4.0
## Metros entre las alturas ya calculadas del perfil y lo que se suaviza a cada lado.
const PROFILE_STEP_M: float = 1.0
const PROFILE_BLUR: int = 9
## Metros en los que una ladera pasa de llana a su pendiente final.
const WALL_FOOT_M: float = 3.0
const BUMP_CELL_M: float = 4.0
## Un bache se nota hasta esta cantidad de radios.
const BUMP_REACH: float = 2.5
## Una capa más fina que esto no se pone.
const MIN_PATCH_M: float = 0.005
## Metros en los que las irregularidades aparecen junto a un claro, el agua o el barro.
const CALM_EDGE_M: float = 5.0

@export_group("Camino")
## Puntos (X, Z) por los que pasa. Las curvas se redondean.
@export var road: PackedVector2Array = []
## Altura del valle: puntos (Z, altura), de menor a mayor Z.
@export var profile: PackedVector2Array = []
## Humedad y compactación de cada tramo de barro. Si falta, valen las de la franja.
@export var mud_state: Array[Vector2] = []
## Tramos de tierra blanda del camino: centro en Z y longitud.
@export var soft_stretches: Array[Vector2] = []
@export_range(0.0, 1.0, 0.01) var soft_compaction: float = 0.5
@export_range(0.0, 1.0, 0.01) var soft_moisture: float = 0.26
@export_range(0.0, 1.0, 0.01) var detour_compaction: float = 0.62

## Irregularidades del suelo. Sin él, el camino es liso.
@export var roughness: RoughnessMap

@export_group("Valle")
## Zona llana, en metros del mundo. Fuera de ella suben las laderas que cierran la región.
@export var floor_area: Rect2 = Rect2(-31, -287, 62, 302)
@export_range(0.0, 3.0, 0.05) var wall_slope: float = 1.3
## Lomas: X, Z, radio y altura.
@export var hills: Array[Vector4] = []
## Baches (altura negativa) y montículos pequeños, sobre todo en los desvíos: X, Z, radio y
## altura.
@export var bumps: Array[Vector4] = []
## Zonas húmedas y blandas fuera del camino: X, Z, radio y humedad.
@export var wet_spots: Array[Vector4] = []
@export_range(0.0, 1.0, 0.01) var wet_compaction: float = 0.4
## Claros sin árboles: X, Z y radio.
@export var clearings: Array[Vector3] = []

@export_group("Otros materiales")
## Nieve, arena, asfalto o grava sobre la tierra, de abajo arriba.
@export var patches: Array[GroundPatch] = []
## Sitios donde asoma la roca: X, Z y radio. Ahí no hay árboles.
@export var outcrops: Array[Vector3] = []

## Baches que alcanzan cada celda de BUMP_CELL_M. Mirarlos todos en cada muestra sería lento.
var _bump_cells: Dictionary[Vector2i, Array] = {}
var _path: PackedVector2Array
## Distancia recorrida al empezar cada segmento del camino.
var _offsets: PackedFloat32Array
var _heights: PackedFloat32Array
## Por cada altura del perfil, la X del camino y el coseno de su rumbo.
var _centers: PackedVector2Array
## Tramos de barro (posición en el camino, longitud, humedad y compactación) y de tierra blanda.
var _puddles: Array[Vector4] = []
var _soft: Array[Vector2] = []
## Los tramos de cada capa, como posición y longitud en el camino.
var _patch_ranges: Array[Array] = []


func generate(chunk_id: Vector2i, resolution: int, spacing: float) -> TerrainChunkData:
	prepare()
	var data := TerrainChunkData.new(chunk_id, resolution, spacing)
	var area: float = spacing * spacing
	var materials: Dictionary[int, MaterialDefinition] = {material.material_id: material}
	var detour_distances: PackedFloat32Array = _get_detour_distances(chunk_id, resolution, spacing)
	var sides := PackedFloat32Array()
	var alongs := PackedFloat32Array()
	_locate_samples(data, sides, alongs)
	# Casi todo el valle es el mismo suelo. Se rellena de una vez y luego se cambian las
	# muestras que tienen algo distinto.
	var plain := TerrainColumn.new()
	plain.area = area
	plain.layers.append(TerrainLayer.create(material,
			soil_depth * area * material.get_density(ground_compaction), ground_compaction, ground_moisture))
	for patch: GroundPatch in patches:
		if patch.everywhere:
			_lay(plain, patch, Vector2(patch.depth, patch.compaction))
	_fill(data, plain)
	var plain_depth: float = plain.get_height()
	var covered: bool = plain.layers.size() > 1
	for i: int in data.heights.size():
		var grid: Vector2i = chunk_id * (resolution - 1) + data.get_sample_coords(i)
		var point: Vector2 = Vector2(grid) * spacing - Vector2.ONE * data.get_size() * 0.5
		data.bedrock[i] = get_height(point) - soil_depth
		var lane: float = _get_lane(sides[i])
		var mud: Vector3 = _get_mud_at(sides[i], alongs[i])
		var gravel: float = _get_landslide_depth(point)
		var wet: Vector2 = _get_wetness(point)
		var detour: float = 1.0 - smoothstep(-0.4, DETOUR_EDGE_M, detour_distances[i] - detour_width * 0.5)
		data.grass[i] = roundi(_get_grass(point, lane, maxf(mud.x, wet.x), detour_distances[i]) * 255.0)
		if lane <= 0.0 and mud.x <= 0.0 and gravel <= 0.0 and detour <= 0.0 and wet.x <= 0.0 \
				and not _is_patched(point):
			data.heights[i] = data.bedrock[i] + plain_depth
			if covered:
				data.bury_grass(i, material.material_id)
			continue
		var soft: float = _get_softness(alongs[i])
		var compaction: float = lerpf(ground_compaction, detour_compaction, detour)
		compaction = lerpf(compaction, lerpf(road_compaction, soft_compaction, soft), lane)
		var moisture: float = lerpf(ground_moisture, lerpf(road_moisture, soft_moisture, soft), lane)
		compaction = lerpf(compaction, wet_compaction, wet.x)
		moisture = lerpf(moisture, wet.y, wet.x)
		compaction = lerpf(compaction, mud.z, mud.x)
		var column := TerrainColumn.new()
		column.area = area
		column.bedrock = data.bedrock[i]
		column.layers.append(TerrainLayer.create(material,
				soil_depth * area * material.get_density(compaction), compaction,
				lerpf(moisture, mud.y, mud.x)))
		var bare: float = _get_bareness(point)
		if bare > 0.0:
			# La roca sube lo que la tierra pierde: la superficie no se mueve.
			column.bedrock += _thin(column, soil_depth * bare)
			data.bedrock[i] = column.bedrock
		var open: float = _get_openness(point)
		for n: int in patches.size():
			_lay(column, patches[n], patches[n].get_state(point, lane, alongs[i], _patch_ranges[n], open) * Vector2(1.0 - bare, 1.0))
		if gravel > 0.0:
			column.add_loose(landslide_material, gravel * area * landslide_material.loose_density, 0.1)
		data.write_column(i, column)
		data.bury_grass(i, material.material_id)
	add_pools(data)
	return data


func get_height(point: Vector2) -> float:
	prepare()
	var step: float = clampf((point.y - profile[0].x) / PROFILE_STEP_M, 0.0, _heights.size() - 1.001)
	var height: float = lerpf(_heights[int(step)], _heights[int(step) + 1], step - int(step))
	height += undulation * sin(point.x * 0.45) * cos(point.y * 0.35)
	height += undulation * 2.0 * sin(point.x * 0.11 + 1.0) * sin(point.y * 0.09)
	for hill: Vector4 in hills:
		var distance: float = point.distance_to(Vector2(hill.x, hill.y)) / hill.z
		if distance < 3.0:
			height += hill.w * exp(-distance * distance)
	for bump: Vector4 in _bump_cells.get(Vector2i((point / BUMP_CELL_M).floor()), []):
		var distance: float = point.distance_to(Vector2(bump.x, bump.y)) / bump.z
		if distance < BUMP_REACH:
			height += bump.w * (exp(-distance * distance) - exp(-BUMP_REACH * BUMP_REACH))
	return height + _get_wall_height(point) + _get_hill_height(point) + _get_roughness(point)


## Lo irregular que es un punto, de 0 a 1: el mapa de calor, sin los sitios que se dejan
## tranquilos (los claros, el agua, el barro y el derrumbe, que ya son otra cosa).
func get_heat(point: Vector2) -> float:
	prepare()
	if roughness == null:
		return 0.0
	var heat: float = roughness.get_heat(point)
	if heat <= 0.0:
		return 0.0
	for clearing: Vector3 in clearings:
		heat *= _get_calm(point, Vector2(clearing.x, clearing.y), clearing.z * 1.3)
	for pool: Vector4 in pools:
		heat *= _get_calm(point, Vector2(pool.x, pool.y), pool.z * 1.22 + (water.get_reach() if water != null else 0.0))
	for spot: Vector4 in wet_spots:
		heat *= _get_calm(point, Vector2(spot.x, spot.y), spot.z * 1.2)
	for stretch: Vector2 in mud_stretches:
		heat *= smoothstep(0.0, CALM_EDGE_M, absf(point.y - stretch.x) - stretch.y * 0.5 - 1.0)
	if landslide_material != null:
		heat *= _get_calm(point, landslide_center, maxf(landslide_radius.x, landslide_radius.y))
	return heat


static func _get_calm(point: Vector2, center: Vector2, radius: float) -> float:
	return smoothstep(radius, radius + CALM_EDGE_M, point.distance_to(center))


func _get_roughness(point: Vector2) -> float:
	var heat: float = get_heat(point)
	if heat <= 0.0:
		return 0.0
	if point.y > _path[0].y or point.y < _path[-1].y:
		return roughness.get_offset(point, heat, INF, lane_width * 0.5)
	var step: float = clampf((point.y - profile[0].x) / PROFILE_STEP_M, 0.0, _centers.size() - 1.001)
	var center: Vector2 = _centers[int(step)].lerp(_centers[int(step) + 1], step - int(step))
	return roughness.get_offset(point, heat, (point.x - center.x) * center.y, lane_width * 0.5)


## En los claros la hierba está pisada, para que se vean el tablón y la zona del vehículo.
func _get_grass(point: Vector2, lane: float, mud: float, detour_distance: float) -> float:
	var grass: float = super(point, lane, mud, detour_distance)
	for clearing: Vector3 in clearings:
		grass *= smoothstep(clearing.z * 0.6, clearing.z, point.distance_to(Vector2(clearing.x, clearing.y)))
	return grass


## Recorrido del camino, con las curvas redondeadas.
func get_road_path() -> PackedVector2Array:
	prepare()
	return _path


## Punto del camino que está a esa Z.
func get_road_point(z: float) -> Vector2:
	prepare()
	for i: int in _path.size() - 1:
		if z <= _path[i].y and z >= _path[i + 1].y:
			return _path[i].lerp(_path[i + 1], inverse_lerp(_path[i].y, _path[i + 1].y, z))
	return _path[0] if z > _path[0].y else _path[-1]


func is_reserved(point: Vector2, margin: float, paths: Array[PackedVector2Array]) -> bool:
	for clearing: Vector3 in clearings:
		if point.distance_to(Vector2(clearing.x, clearing.y)) < clearing.z + margin:
			return true
	if is_pool(point):
		return true
	for rock: Vector3 in outcrops:
		if point.distance_to(Vector2(rock.x, rock.y)) < rock.z + margin:
			return true
	if _get_path_distance(point, paths, detour_width + margin) < detour_width * 0.5 + margin:
		return true
	var place: Vector2 = _locate(point)
	if absf(place.x) < lane_width * 0.5 + margin:
		return true
	var near_road: bool = absf(place.x) < lane_width * 0.5 + 2.0 + margin
	for i: int in 9:
		var step: Vector2 = Vector2.ZERO if i == 8 else Vector2.from_angle(i * TAU / 8.0) * margin
		if _get_landslide_depth(point + step) > 0.0 \
				or (near_road and _get_mud_at(place.x + step.x, place.y + step.y).x > DAMP_EDGE):
			return true
	return false


func get_place_name(point: Vector2) -> String:
	if _get_landslide_depth(point) <= 0.0 and absf(_locate(point).x) < lane_width * 0.5:
		return "el camino"
	return super(point)


## Indica si un punto es barro, también el que rodea a un charco, o agua.
func is_muddy(point: Vector2) -> bool:
	var place: Vector2 = _locate(point)
	return _get_mud_at(place.x, place.y).x > DAMP_EDGE or is_pool(point)


## Indica si un punto está cubierto por el derrumbe.
func is_landslide(point: Vector2) -> bool:
	return _get_landslide_depth(point) > 0.0


## Calcula el camino y el perfil. Hay que llamarla antes de repartir chunks entre hilos.
func prepare() -> void:
	if not _path.is_empty():
		return
	_path = _smooth(road, 3)
	_offsets = PackedFloat32Array([0.0])
	for i: int in _path.size() - 1:
		_offsets.append(_offsets[-1] + _path[i].distance_to(_path[i + 1]))
	_heights = _build_profile()
	for i: int in _heights.size():
		var z: float = profile[0].x + i * PROFILE_STEP_M
		_centers.append(Vector2(get_road_point(z).x,
				absf(get_road_point(z - 1.0).direction_to(get_road_point(z + 1.0)).y)))
	if roughness != null:
		roughness.prepare()
	for bump: Vector4 in bumps:
		var reach: Vector2 = Vector2.ONE * bump.z * BUMP_REACH
		var first := Vector2i(((Vector2(bump.x, bump.y) - reach) / BUMP_CELL_M).floor())
		var last := Vector2i(((Vector2(bump.x, bump.y) + reach) / BUMP_CELL_M).floor())
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				if not _bump_cells.has(Vector2i(x, z)):
					_bump_cells[Vector2i(x, z)] = []
				_bump_cells[Vector2i(x, z)].append(bump)
	for i: int in mud_stretches.size():
		var state: Vector2 = mud_state[i] if i < mud_state.size() else Vector2(lane_moisture, lane_compaction)
		_puddles.append(Vector4(_get_along(mud_stretches[i].x), mud_stretches[i].y, state.x, state.y))
	for stretch: Vector2 in soft_stretches:
		_soft.append(Vector2(_get_along(stretch.x), stretch.y))
	for patch: GroundPatch in patches:
		var ranges: Array[Vector2] = []
		for stretch: Vector2 in patch.stretches:
			ranges.append(Vector2(_get_along(stretch.x), stretch.y))
		_patch_ranges.append(ranges)


## Pone una capa en una columna. state es su grosor y su compactación.
func _lay(column: TerrainColumn, patch: GroundPatch, state: Vector2) -> void:
	if state.x < MIN_PATCH_M:
		return
	if not patch.on_top:
		_thin(column, minf(state.x, soil_depth))
	column.layers.append(TerrainLayer.create(patch.material,
			state.x * column.area * patch.material.get_density(state.y), state.y, patch.moisture))


## Quita grosor de la capa de abajo. Devuelve lo que ha quitado.
static func _thin(column: TerrainColumn, depth: float) -> float:
	if column.layers.is_empty():
		return 0.0
	var soil: TerrainLayer = column.layers[0]
	var before: float = column.get_depth(soil)
	if before - depth < MIN_PATCH_M:
		column.layers.remove_at(0)
		return before
	soil.mass = (before - depth) * column.area * soil.material.get_density(soil.compaction)
	return depth


## De 0 a 1: lo cerca que está de una roca que asoma.
func _get_bareness(point: Vector2) -> float:
	var result: float = 0.0
	for rock: Vector3 in outcrops:
		var offset := point - Vector2(rock.x, rock.y)
		if absf(offset.x) > rock.z * 1.3 or absf(offset.y) > rock.z * 1.3:
			continue
		var edge: float = 1.0 + 0.16 * sin(offset.angle() * 3.0 + rock.x) + 0.08 * sin(offset.angle() * 8.0)
		result = maxf(result, 1.0 - smoothstep(0.72, 1.0, offset.length() / (rock.z * edge)))
	return result


## 0 en los claros, que están limpios de nieve, y 1 fuera.
func _get_openness(point: Vector2) -> float:
	var result: float = 1.0
	for clearing: Vector3 in clearings:
		result = minf(result, smoothstep(clearing.z * 0.7, clearing.z * 1.1, point.distance_to(Vector2(clearing.x, clearing.y))))
	return result


## Indica si aquí hay algo distinto de las capas que lo cubren todo.
func _is_patched(point: Vector2) -> bool:
	for rock: Vector3 in outcrops:
		if point.distance_squared_to(Vector2(rock.x, rock.y)) < rock.z * rock.z * 1.6:
			return true
	for patch: GroundPatch in patches:
		if patch.everywhere and _get_openness(point) < 1.0:
			return true
		for spot: Vector3 in patch.spots:
			if point.distance_squared_to(Vector2(spot.x, spot.y)) < spot.z * spot.z * 1.6:
				return true
	return false


func _get_along(z: float) -> float:
	for i: int in _path.size() - 1:
		if z <= _path[i].y and z >= _path[i + 1].y:
			return lerpf(_offsets[i], _offsets[i + 1], inverse_lerp(_path[i].y, _path[i + 1].y, z))
	return -INF


func _build_profile() -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	var part: int = 0
	var count: int = ceili((profile[-1].x - profile[0].x) / PROFILE_STEP_M) + 1
	for i: int in count:
		var z: float = profile[0].x + i * PROFILE_STEP_M
		while part < profile.size() - 2 and z > profile[part + 1].x:
			part += 1
		raw.append(lerpf(profile[part].y, profile[part + 1].y,
				clampf(inverse_lerp(profile[part].x, profile[part + 1].x, z), 0.0, 1.0)))
	var result := PackedFloat32Array()
	for i: int in count:
		var total: float = 0.0
		for n: int in range(-PROFILE_BLUR, PROFILE_BLUR + 1):
			total += raw[clampi(i + n, 0, count - 1)]
		result.append(total / (PROFILE_BLUR * 2 + 1))
	return result


## Lado y distancia recorrida del punto del camino más cercano. El lado es positivo a la
## derecha según se avanza, e INF si el camino está lejos.
func _locate(point: Vector2) -> Vector2:
	prepare()
	var reach: float = lane_width * 0.5 + ROAD_REACH_M
	var best := Vector2(INF, 0.0)
	for i: int in _path.size() - 1:
		var a: Vector2 = _path[i]
		var b: Vector2 = _path[i + 1]
		if point.y > a.y + reach or point.y < b.y - reach or point.x < minf(a.x, b.x) - reach \
				or point.x > maxf(a.x, b.x) + reach:
			continue
		best = _pick_nearest(best, point, a, b, _offsets[i])
	return best


static func _pick_nearest(best: Vector2, point: Vector2, a: Vector2, b: Vector2, offset: float) -> Vector2:
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
	var distance: float = point.distance_to(nearest)
	if distance >= absf(best.x):
		return best
	return Vector2(distance if (b - a).cross(point - a) >= 0.0 else -distance, offset + a.distance_to(nearest))


## Como _locate, para todas las muestras de un chunk. Recorre solo lo que rodea al camino.
func _locate_samples(data: TerrainChunkData, sides: PackedFloat32Array, alongs: PackedFloat32Array) -> void:
	sides.resize(data.heights.size())
	sides.fill(INF)
	alongs.resize(data.heights.size())
	var cells: int = data.resolution - 1
	var corner: Vector2 = Vector2.ONE * data.get_size() * 0.5
	var origin: Vector2 = Vector2(data.chunk_id * cells) * data.sample_spacing - corner
	var reach: Vector2 = Vector2.ONE * (lane_width * 0.5 + ROAD_REACH_M)
	for i: int in _path.size() - 1:
		var a: Vector2 = _path[i]
		var b: Vector2 = _path[i + 1]
		var first := Vector2i(((a.min(b) - reach - origin) / data.sample_spacing).ceil()).maxi(0)
		var last := Vector2i(((a.max(b) + reach - origin) / data.sample_spacing).floor()).mini(cells)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var index: int = z * data.resolution + x
				# La misma cuenta en los dos chunks de un borde: así coinciden del todo.
				var point: Vector2 = Vector2(data.chunk_id * cells + Vector2i(x, z)) * data.sample_spacing - corner
				var best: Vector2 = _pick_nearest(
						Vector2(sides[index], alongs[index]), point, a, b, _offsets[i])
				sides[index] = best.x
				alongs[index] = best.y


## Cuánto barro hay, de 0 a 1, su humedad y su compactación.
func _get_mud_at(side: float, along: float) -> Vector3:
	var result := Vector3.ZERO
	if absf(side) > lane_width * 0.5 + 2.0:
		return result
	for puddle: Vector4 in _puddles:
		var mud: float = get_puddle(Vector2(side, along - puddle.x), lane_width, puddle.y, puddle.x)
		if mud > result.x:
			result = Vector3(mud, puddle.z, puddle.w)
	return result


## Cuánto pertenece un punto a una zona húmeda, de 0 a 1, y su humedad.
func _get_wetness(point: Vector2) -> Vector2:
	var result := Vector2.ZERO
	for spot: Vector4 in wet_spots:
		var offset := point - Vector2(spot.x, spot.y)
		if absf(offset.x) > spot.z * 1.3 or absf(offset.y) > spot.z * 1.3:
			continue
		var edge: float = 1.0 + 0.12 * sin(offset.angle() * 3.0 + spot.x) + 0.07 * sin(offset.angle() * 7.0)
		var wet: float = 1.0 - smoothstep(0.75, 1.05, offset.length() / (spot.z * edge))
		if wet > result.x:
			result = Vector2(wet, spot.w)
	return result


func _get_softness(along: float) -> float:
	var result: float = 0.0
	for stretch: Vector2 in _soft:
		result = maxf(result, 1.0 - smoothstep(-2.0, 1.0, absf(along - stretch.x) - stretch.y * 0.5))
	return result


func _get_wall_height(point: Vector2) -> float:
	var wobble: float = 1.5 * sin(point.y * 0.07) + 0.8 * sin(point.y * 0.19 + point.x * 0.11)
	var out: float = maxf(maxf(floor_area.position.x - point.x + wobble, point.x - floor_area.end.x + wobble),
			maxf(floor_area.position.y - point.y, point.y - floor_area.end.y))
	if out <= 0.0:
		return 0.0
	# Empieza suave y acaba en su pendiente.
	return wall_slope * (out * out / (2.0 * WALL_FOOT_M) if out < WALL_FOOT_M else out - WALL_FOOT_M * 0.5)


## Copia una columna en todas las muestras.
static func _fill(data: TerrainChunkData, column: TerrainColumn) -> void:
	data.write_column(0, column)
	for i: int in range(1, data.resolution):
		data.write_column(i, column)
	# Con una fila hecha, el resto se copia por bloques.
	var slots: int = data.resolution * TerrainColumn.MAX_LAYERS
	var ids: PackedInt32Array = data.layer_material.slice(0, slots)
	var masses: PackedFloat64Array = data.layer_mass.slice(0, slots)
	var compactions: PackedFloat32Array = data.layer_compaction.slice(0, slots)
	var moistures: PackedFloat32Array = data.layer_moisture.slice(0, slots)
	data.layer_material.clear()
	data.layer_mass.clear()
	data.layer_compaction.clear()
	data.layer_moisture.clear()
	for row: int in data.resolution:
		data.layer_material.append_array(ids)
		data.layer_mass.append_array(masses)
		data.layer_compaction.append_array(compactions)
		data.layer_moisture.append_array(moistures)
	data.surface_material.fill(data.surface_material[0])
	data.surface_moisture.fill(data.surface_moisture[0])
	data.surface_compaction.fill(data.surface_compaction[0])
	data.loose_depth.fill(data.loose_depth[0])
	data.support.fill(data.support[0])
	data.surface_cover.fill(data.surface_cover[0])
	data.under_material.fill(data.under_material[0])
	data.under_moisture.fill(data.under_moisture[0])
