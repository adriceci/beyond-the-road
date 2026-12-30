class_name ForestGenerator
extends Resource
## Reparte árboles y rocas. El resultado depende solo de estos valores y del terreno
## inicial, así que es siempre el mismo.

const TRUNK_RADIUS_M: float = 0.15
const ROCK_RADIUS_M: float = 0.55

@export var random_seed: int = 7
## Separación media entre árboles, en metros.
@export_range(1.0, 10.0, 0.1, "suffix:m") var spacing: float = 2.6
## Parte de los sitios posibles que se ocupa.
@export_range(0.0, 1.0, 0.01) var density: float = 0.7
@export_range(0.0, 1.0, 0.01) var rock_share: float = 0.12
## Espacio libre alrededor del camino, el barro, la grava y los desvíos.
@export_range(0.0, 5.0, 0.1, "suffix:m") var margin: float = 0.7


## bounds es la zona del mundo que se puebla.
func generate(terrain: SpikeTerrainGenerator, bounds: Rect2) -> ObstacleMap:
	var result := ObstacleMap.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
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
			if lot < density and inner.has_point(point):
				_plant(result, terrain, point, kind_lot, size, yaw, margin)
	return result


func _plant(map: ObstacleMap, terrain: SpikeTerrainGenerator, point: Vector2, kind_lot: float,
		size: float, yaw: float, free_margin: float) -> void:
	var obstacle := Obstacle.new()
	obstacle.position = point
	obstacle.yaw = yaw
	if kind_lot < rock_share:
		obstacle.kind = Obstacle.Kind.ROCK
		obstacle.scale = lerpf(0.75, 1.3, size)
		obstacle.radius = ROCK_RADIUS_M * obstacle.scale
	else:
		obstacle.kind = Obstacle.Kind.SLIM_FIR if kind_lot < 0.6 else Obstacle.Kind.WIDE_FIR
		obstacle.scale = lerpf(0.8, 1.35, size)
		obstacle.radius = TRUNK_RADIUS_M * obstacle.scale
	if terrain.is_reserved(point, obstacle.radius + free_margin) \
			or map.find_nearest(point, obstacle.radius + 0.4) != null:
		return
	map.add(obstacle)
