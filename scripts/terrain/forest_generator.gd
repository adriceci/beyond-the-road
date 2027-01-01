class_name ForestGenerator
extends Resource
## Reparte árboles y rocas. El resultado depende solo de estos valores y del terreno
## inicial, así que es siempre el mismo.

const TRUNK_RADIUS_M: float = 0.15
const ROCK_RADIUS_M: float = 0.55
const MAX_TREE_SCALE: float = 1.35
const BARRIER_STEP_M: float = 0.1
## Lo que cambia la frondosidad entre las manchas del mapa de calor y lo que quita una cuesta.
const HEAT_SPREAD: float = 0.55
const SLOPE_LOSS: float = 0.45
## Parte de los árboles que queda donde menos hay.
const FEWEST: float = 0.5
const THIN: Dictionary[int, Obstacle.Kind] = {
	Obstacle.Kind.SLIM_FIR: Obstacle.Kind.SLIM_THIN, Obstacle.Kind.WIDE_FIR: Obstacle.Kind.WIDE_THIN,
	Obstacle.Kind.LEAFY: Obstacle.Kind.LEAFY_THIN,
}

@export var random_seed: int = 7
## Separación media entre árboles, en metros.
@export_range(1.0, 10.0, 0.1, "suffix:m") var spacing: float = 2.6
## Parte de los sitios posibles que se ocupa.
@export_range(0.0, 1.0, 0.01) var density: float = 0.7
@export_range(0.0, 1.0, 0.01) var rock_share: float = 0.12
## Espacio libre alrededor del camino, el barro, la grava y los desvíos.
@export_range(0.0, 5.0, 0.1, "suffix:m") var margin: float = 0.7

## Lo frondosa que es la zona: 0 es alta montaña, con pocos árboles y casi sin hojas, y 1, un
## llano fértil. El mapa de calor la sube y la baja por zonas, y en las cuestas baja.
@export_range(0.0, 1.0, 0.01) var lushness: float = 0.7
## Árboles que se añaden donde más frondoso es, como parte de los sitios que quedan libres.
@export_range(0.0, 1.0, 0.01) var extra_share: float = 0.0
## Cuánto hay de cada árbol: abeto alto, abeto ancho y hoja ancha.
@export var mix: Vector3 = Vector3(0.4, 0.3, 0.3)
## Tamaño de las manchas de cada tipo.
@export_range(5.0, 80.0, 1.0, "suffix:m") var patch_m: float = 24.0

@export_group("Aspecto")
## Las hojas anchas van de un color al otro, según el árbol. Es lo que dice la época del año.
@export var leaf_from: Color = Color(0.33, 0.5, 0.17)
@export var leaf_to: Color = Color(0.47, 0.62, 0.22)
## Multiplica el color de los abetos.
@export var needle_tint: Color = Color.WHITE

@export_group("")
## Rocas puestas a mano, también en el camino: X, Z y tamaño.
@export var placed_rocks: Array[Vector3] = []

@export_group("Cierres")
## Filas de árboles que no dejan pasar al vehículo, como listas de puntos (X, Z). Se
## interrumpen en el camino, el barro, la grava y los desvíos.
@export var barriers: Array[PackedVector2Array] = []
## Separación entre los árboles de un cierre. La carrocería mide 1,3 m de ancho.
@export_range(0.5, 3.0, 0.05, "suffix:m") var barrier_spacing: float = 1.15


var _noise: FastNoiseLite


## Mapa de calor de lo frondoso, de 0 a 1.
func get_lushness(terrain: SpikeTerrainGenerator, point: Vector2) -> float:
	var step := Vector2(1.5, 0.0)
	var slope: float = Vector2(terrain.get_height(point + step) - terrain.get_height(point - step),
			terrain.get_height(point + step.orthogonal()) - terrain.get_height(point - step.orthogonal())).length() / 3.0
	return clampf(lushness + _get_noise(point, 0.0) * HEAT_SPREAD - SLOPE_LOSS * smoothstep(0.3, 1.0, slope), 0.0, 1.0)


## El tipo que toca. Cada uno tiene sus manchas, así que se agrupan en vez de salir a voleo.
## lot es un número al azar, de 0 a 1.
func pick_tree(point: Vector2, lush: float, lot: float) -> Obstacle.Kind:
	var kinds: Array[Obstacle.Kind] = [Obstacle.Kind.SLIM_FIR, Obstacle.Kind.WIDE_FIR, Obstacle.Kind.LEAFY]
	var chances := Vector3.ZERO
	for i: int in 3:
		chances[i] = mix[i] * exp(_get_noise(point, 500.0 * (i + 1)) * 4.0)
	var left: float = lot * (chances.x + chances.y + chances.z)
	var kind: Obstacle.Kind = Obstacle.Kind.SLIM_FIR
	for i: int in 3:
		if chances[i] > 0.0:
			kind = kinds[i]
			if left < chances[i]:
				break
		left -= chances[i]
	# Otro azar para las hojas, sacado del mismo número.
	return THIN[kind] if fposmod(lot * 53.0, 1.0) > smoothstep(0.1, 0.7, lush) else kind


func _get_noise(point: Vector2, layer: float) -> float:
	return clampf(_noise.get_noise_2d(point.x + layer, point.y) * 1.5, -1.0, 1.0)


## bounds es la zona del mundo que se puebla.
func generate(terrain: SpikeTerrainGenerator, bounds: Rect2) -> ObstacleMap:
	var result := ObstacleMap.new()
	_noise = FastNoiseLite.new()
	_noise.seed = random_seed
	_noise.frequency = 1.0 / (patch_m * 2.0)
	_noise.fractal_octaves = 2
	# Primero salen todos y luego se quitan y se añaden. Así ninguno cambia de sitio aunque su
	# zona sea más o menos frondosa, y las partidas guardadas los reconocen.
	var extras: Array[Array] = []
	var dropped: Dictionary[Obstacle, bool] = {}
	var paths: Array[PackedVector2Array] = terrain.get_detour_paths()
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	for place: Vector3 in placed_rocks:
		var rock := Obstacle.new()
		rock.kind = Obstacle.Kind.ROCK
		rock.position = Vector2(place.x, place.y)
		rock.scale = place.z
		rock.radius = ROCK_RADIUS_M * rock.scale
		rock.yaw = place.x * 2.3 + place.y
		result.add(rock)
	# Primero los cierres: el resto del bosque se aparta de ellos.
	for barrier: PackedVector2Array in barriers:
		_plant_barrier(result, terrain, paths, barrier, bounds, rng)
	var inner: Rect2 = bounds.grow(-1.0)
	var count := Vector2i((bounds.size / spacing).ceil())
	for z: int in count.y:
		for x: int in count.x:
			# Se consumen siempre los mismos números, se use o no el sitio.
			var jitter := Vector2(rng.randf(), rng.randf())
			var lot: float = rng.randf()
			var kind_lot: float = rng.randf()
			var size: float = rng.randf()
			var yaw: float = rng.randf() * TAU
			var point: Vector2 = bounds.position + (Vector2(x, z) + jitter) * spacing
			if not inner.has_point(point) or lot >= density + extra_share * (1.0 - density):
				continue
			var lush: float = get_lushness(terrain, point)
			if lot >= density:
				if lot < density + extra_share * (1.0 - density) * smoothstep(0.7, 1.0, lush):
					extras.append([point, kind_lot, size, yaw])
				continue
			var before: int = result.obstacles.size()
			_plant(result, terrain, paths, point, kind_lot, size, yaw, margin, 0.4)
			# Las rocas no dependen de lo frondoso.
			if result.obstacles.size() > before and result.obstacles[-1].is_tree() \
					and lot >= density * lerpf(FEWEST, 1.0, smoothstep(0.0, 0.6, lush)):
				dropped[result.obstacles[-1]] = true
	if not dropped.is_empty():
		var kept: Array[Obstacle] = result.obstacles.filter(func(one: Obstacle) -> bool: return not dropped.has(one))
		result = ObstacleMap.new()
		for obstacle: Obstacle in kept:
			result.add(obstacle)
	for extra: Array in extras:
		_plant(result, terrain, paths, extra[0], extra[1], extra[2], extra[3], margin, 0.6)
	return result


## Recorre la fila a pasos cortos. Planta en cuanto hay sitio y justo antes de cada
## interrupción, para que no queden huecos en los bordes.
func _plant_barrier(map: ObstacleMap, terrain: SpikeTerrainGenerator,
		paths: Array[PackedVector2Array], barrier: PackedVector2Array, bounds: Rect2,
		rng: RandomNumberGenerator) -> void:
	var reach: float = TRUNK_RADIUS_M * MAX_TREE_SCALE + 0.05
	for i: int in barrier.size() - 1:
		var side: Vector2 = (barrier[i + 1] - barrier[i]).normalized().orthogonal()
		var count: int = ceili(barrier[i].distance_to(barrier[i + 1]) / BARRIER_STEP_M)
		for n: int in count:
			var point: Vector2 = barrier[i].lerp(barrier[i + 1], float(n) / count)
			if not bounds.has_point(point) or terrain.is_reserved(point, reach, paths):
				continue
			var next: Vector2 = barrier[i].lerp(barrier[i + 1], float(n + 1) / count)
			var at_edge: bool = not bounds.has_point(next) or terrain.is_reserved(next, reach, paths)
			# Se desvían de la línea para que no parezcan un seto.
			var place: Vector2 = point + side * rng.randf_range(-0.25, 0.25)
			if at_edge or terrain.is_reserved(place, reach, paths):
				place = point
			var gap: float = 0.3 if at_edge else barrier_spacing - TRUNK_RADIUS_M * 2.0
			# Solo árboles: su tronco fino deja pasar al personaje.
			_plant(map, terrain, paths, place, 1.0, rng.randf(), rng.randf() * TAU, 0.0, gap)


## Pone un obstáculo si el sitio está libre. gap es la separación mínima con los demás.
func _plant(map: ObstacleMap, terrain: SpikeTerrainGenerator, paths: Array[PackedVector2Array],
		point: Vector2, kind_lot: float, size: float, yaw: float, free_margin: float,
		gap: float) -> void:
	var obstacle := Obstacle.new()
	obstacle.position = point
	obstacle.yaw = yaw
	if kind_lot < rock_share:
		obstacle.kind = Obstacle.Kind.ROCK
		obstacle.scale = lerpf(0.75, 1.3, size)
		obstacle.radius = ROCK_RADIUS_M * obstacle.scale
	else:
		obstacle.kind = pick_tree(point, get_lushness(terrain, point), fposmod(yaw * 37.0, 1.0))
		obstacle.scale = lerpf(0.8, MAX_TREE_SCALE, size)
		obstacle.radius = TRUNK_RADIUS_M * obstacle.scale
	if terrain.is_reserved(point, obstacle.radius + free_margin, paths) \
			or map.find_nearest(point, obstacle.radius + gap) != null:
		return
	map.add(obstacle)
