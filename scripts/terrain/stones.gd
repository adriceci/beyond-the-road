class_name Stones
extends Node3D
## Lleva las piedras pequeñas: reparte las del camino, saca las que salen al picar una roca
## y las mantiene apoyadas en el suelo.

## Con menos masa pendiente no salta ninguna piedra al picar.
const MIN_CHIP_KG: float = 20.0
## Lo que se alejan de la roca las piedras arrancadas.
const CHIP_NEAR_M: float = 0.25
const CHIP_FAR_M: float = 0.95
## Sitios que se prueban para que una piedra no caiga encima de otra, cada vez más lejos.
const CHIP_TRIES: int = 16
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
			add(put_on_ground(at), size, yaw)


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
## lado golpeado. Si la roca se ha acabado, sale todo lo que queda y las piedras ya no
## dependen de ella.
func chip(rock: Obstacle, point: Vector3) -> void:
	var gone: bool = rock.state == Obstacle.State.GONE
	var chips: Array[Stone] = get_chips(rock)
	var pending: float = (1.0 if gone else rock.damage) * rock.get_rock_mass()
	for stone: Stone in chips:
		pending -= stone.get_mass()
	if pending >= MIN_CHIP_KG or (gone and chips.is_empty()):
		var count: int = maxi(int(pending / MIN_CHIP_KG), 1)
		for i: int in count:
			chips.append(_throw_chip(rock, point, pending / count, chips.size()))
	elif gone and pending > 0.0:
		# El resto es poco para una piedra: se junta con la última y, si da para dos, se reparte.
		var last: Stone = chips.pop_back()
		var mass: float = last.get_mass() + pending
		var count: int = maxi(int(mass / MIN_CHIP_KG), 1)
		var place: Vector3 = last.position
		var yaw: float = last.yaw
		remove(last)
		chips.append(add(place, Stone.get_size_for(mass / count), yaw, rock.position))
		for i: int in count - 1:
			chips.append(_throw_chip(rock, point, mass / count, chips.size()))
	if gone:
		for stone: Stone in chips:
			stone.source = Vector2.INF


func _throw_chip(rock: Obstacle, point: Vector3, mass: float, index: int) -> Stone:
	var random := RandomNumberGenerator.new()
	random.seed = hash([rock.position, index])
	var size: float = Stone.get_size_for(mass)
	var side: Vector2 = Vector2(point.x, point.z) - rock.position
	var angle: float = side.angle() if side.length() > 0.05 else random.randf() * TAU
	var at: Vector2 = rock.position
	for i: int in CHIP_TRIES:
		var part: float = float(i) / CHIP_TRIES
		var way: Vector2 = Vector2.from_angle(angle + random.randf_range(-1.1, 1.1) * (1.0 + part * 2.0))
		at = rock.position + way * (rock.radius + random.randf_range(CHIP_NEAR_M, CHIP_FAR_M + part))
		if _terrain.get_surface_sample(Vector3(at.x, 0.0, at.y)) == null:
			at = rock.position
		elif has_room(at, ForestGenerator.ROCK_RADIUS_M * size):
			break
	var stone: Stone = add(put_on_ground(at), size, random.randf() * TAU, rock.position)
	_throw(stone, point)
	return stone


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


## Punto del suelo donde se apoya una piedra.
func put_on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _terrain.get_surface_sample(Vector3(at.x, 0.0, at.y)).height, at.y)


func _is_free(at: Vector2) -> bool:
	return stones.all(func(stone: Stone) -> bool:
		return at.distance_to(Vector2(stone.position.x, stone.position.z)) > APART_M)


## Indica si cabe una piedra de ese radio. share es la parte del radio de las demás que
## cuenta.
func has_room(at: Vector2, radius: float, share: float = 1.0) -> bool:
	return stones.all(func(stone: Stone) -> bool:
		return stone.is_held() or at.distance_to(Vector2(stone.position.x, stone.position.z)) \
				> radius + stone.radius * share)


## Solo se ve: la piedra ya está en su sitio desde el principio.
func _throw(stone: Stone, from: Vector3) -> void:
	var start: Vector3 = stone.global_transform.affine_inverse() * from
	var move: Tween = stone.create_tween()
	move.tween_method(func(part: float) -> void:
		stone.model.position = start * (1.0 - part) + Vector3.UP * sin(part * PI) * 0.35,
		0.0, 1.0, FLIGHT_SECONDS)
