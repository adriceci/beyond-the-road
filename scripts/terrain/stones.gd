class_name Stones
extends Node3D
## Lleva las piedras pequeñas: reparte las del camino, saca las que salen al picar una roca
## y las mantiene apoyadas en el suelo.

## Con menos masa pendiente no salta ninguna piedra al picar.
const MIN_CHIP_KG: float = 8.0
## Lo que se alejan de la roca las piedras arrancadas.
const CHIP_NEAR_M: float = 0.25
const CHIP_FAR_M: float = 0.95
const FLIGHT_SECONDS: float = 0.35
## Sitio que se deja libre hasta el borde del camino y entre dos piedras.
const EDGE_M: float = 0.4
const APART_M: float = 0.55
const SMALLEST_SHARE: float = 0.6
const SEED: int = 4711

var stones: Array[Stone] = []

var _terrain: TerrainService
var _material: Material


func setup(terrain: TerrainService, material: Material) -> void:
	_terrain = terrain
	_material = material


## Reparte piedras por el camino. Cada tramo lleva la Z en que empieza y en que acaba,
## cuántas hay y el tamaño de la mayor. Siempre salen en el mismo sitio.
func scatter(generator: RegionGenerator, stretches: Array[Vector4]) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var reach: float = generator.lane_width * 0.5 - EDGE_M
	for stretch: Vector4 in stretches:
		for i: int in int(stretch.z):
			# Una por porción, para que no se amontonen todas en un punto.
			var z: float = lerpf(stretch.x, stretch.y, (i + random.randf()) / stretch.z)
			var middle: Vector2 = generator.get_road_point(z)
			var ahead: Vector2 = (generator.get_road_point(z - 0.5) - generator.get_road_point(z + 0.5)).normalized()
			var at: Vector2 = middle + ahead.orthogonal() * random.randf_range(-reach, reach)
			var size: float = stretch.w * random.randf_range(SMALLEST_SHARE, 1.0)
			var yaw: float = random.randf() * TAU
			if generator.is_muddy(at) or generator.is_landslide(at) or not _is_free(at):
				continue
			add(_put_on_ground(at), size, yaw)


func add(place: Vector3, size: float, yaw: float, source: Vector2 = Vector2.INF) -> Stone:
	var stone: Stone = Stone.create(size, yaw, source, _material)
	stone.position = place
	add_child(stone)
	stones.append(stone)
	return stone


func remove(stone: Stone) -> void:
	stones.erase(stone)
	stone.queue_free()
	remove_child(stone)


func clear() -> void:
	for stone: Stone in stones.duplicate():
		remove(stone)


## Saca de una roca, como piedras, lo que se le ha picado desde la última. Salen por el
## lado golpeado.
func chip(rock: Obstacle, point: Vector3) -> void:
	var chips: Array[Stone] = get_chips(rock)
	var pending: float = rock.damage * rock.get_rock_mass()
	for stone: Stone in chips:
		pending -= stone.get_mass()
	if pending < MIN_CHIP_KG:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash([rock.position, chips.size()])
	var side: Vector2 = Vector2(point.x, point.z) - rock.position
	var angle: float = side.angle() if side.length() > 0.05 else random.randf() * TAU
	var way: Vector2 = Vector2.from_angle(angle + random.randf_range(-1.1, 1.1))
	var at: Vector2 = rock.position + way * (rock.radius + random.randf_range(CHIP_NEAR_M, CHIP_FAR_M))
	if _terrain.get_surface_sample(Vector3(at.x, 0.0, at.y)) == null:
		at = rock.position
	var stone: Stone = add(_put_on_ground(at), Stone.get_size_for(pending), random.randf() * TAU, rock.position)
	_throw(stone, point)


func get_chips(rock: Obstacle) -> Array[Stone]:
	return stones.filter(func(stone: Stone) -> bool: return stone.source == rock.position)


## Las piedras de una zona (X, Z) cuyo suelo ha bajado caen con él. Si sube, quedan
## enterradas.
func settle(area: Rect2) -> void:
	for stone: Stone in stones:
		if area.has_point(Vector2(stone.position.x, stone.position.z)):
			var surface: SurfaceSample = _terrain.get_surface_sample(stone.position)
			if surface != null:
				stone.position.y = minf(stone.position.y, surface.height + Stone.BELOW * stone.size)


func _put_on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _terrain.get_surface_sample(Vector3(at.x, 0.0, at.y)).height, at.y)


func _is_free(at: Vector2) -> bool:
	return stones.all(func(stone: Stone) -> bool:
		return at.distance_to(Vector2(stone.position.x, stone.position.z)) > APART_M)


## Solo se ve: la piedra ya está en su sitio desde el principio.
func _throw(stone: Stone, from: Vector3) -> void:
	var start: Vector3 = stone.global_transform.affine_inverse() * from
	var move: Tween = stone.create_tween()
	move.tween_method(func(part: float) -> void:
		stone.model.position = start * (1.0 - part) + Vector3.UP * sin(part * PI) * 0.35,
		0.0, 1.0, FLIGHT_SECONDS)
