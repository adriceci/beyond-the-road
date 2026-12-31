class_name Roadside
extends Node3D
## Vallas y señales del borde del camino. Se colocan al empezar, siempre igual; la partida
## solo guarda las que se han roto.

## Se ha roto una pieza.
signal piece_broken(piece: Breakable)

## Hueco que se deja a árboles y rocas, y a los desvíos.
const TREE_GAP_M: float = 0.35
const DETOUR_GAP_M: float = 1.0
## Hasta dónde se busca un árbol para una rama, hacia dónde apunta (metros desde el centro del
## camino) y lo que mide como mucho en un árbol de tamaño 1: poco más que su copa.
const BRANCH_SEARCH_M: float = 4.0
const BRANCH_TIP_M: float = 0.7
const BRANCH_LENGTH_M: float = 1.35

var pieces: Array[Breakable] = []

var _terrain: TerrainWorld


## fences son tramos (Z inicial, Z final y metros a la derecha del camino) y signs, señales
## (X, Z y hacia dónde apunta cada flecha, en grados; 0 es -Z).
## branches son sitios (Z y lado del camino, 1 o -1) donde un árbol cercano echa una rama baja.
func setup(terrain: TerrainWorld, fences: Array[Vector3], signs: Array[Vector4], branches: Array[Vector2] = []) -> void:
	_terrain = terrain
	for line: Vector3 in fences:
		_add_line(line)
	for post: Vector4 in signs:
		var piece: Breakable = _add(Breakable.Kind.SIGN, Vector2(post.x, post.y), 0.0)
		piece.point_arrows(deg_to_rad(post.z), deg_to_rad(post.w))
	for branch: Vector2 in branches:
		_add_branch(branch)
	settle(Rect2(-INF, -INF, INF, INF))


## Sigue el camino a una distancia fija. Donde hay un árbol o sale un desvío queda un hueco.
func _add_line(line: Vector3) -> void:
	var generator: RegionGenerator = _terrain.generator
	var detours: Array[PackedVector2Array] = generator.get_detour_paths()
	var from: Vector2 = _get_side_point(generator, line.x, line.z)
	var z: float = line.x
	while z > line.y:
		z -= 0.1
		var to: Vector2 = _get_side_point(generator, z, line.z)
		if from.distance_to(to) < Breakable.LENGTH_M:
			continue
		var middle: Vector2 = (from + to) * 0.5
		var reach: float = Breakable.LENGTH_M * 0.5
		if not _terrain.obstacles.overlaps_box(middle, from.direction_to(to), Vector2(TREE_GAP_M, reach)) \
				and SpikeTerrainGenerator._get_path_distance(middle, detours, 5.0) \
				> generator.detour_width * 0.5 + DETOUR_GAP_M + reach:
			_add(Breakable.Kind.FENCE, middle, -from.direction_to(to).angle())
		from = to


## La rama sale del árbol más cercano al borde y asoma al camino, sin ser mayor que su copa.
func _add_branch(branch: Vector2) -> void:
	var generator: RegionGenerator = _terrain.generator
	var edge: Vector2 = _get_side_point(generator, branch.x, branch.y * generator.lane_width * 0.5)
	var best: Obstacle = null
	for obstacle: Obstacle in _terrain.obstacles.obstacles:
		if obstacle.is_tree() and obstacle.position.distance_to(edge) < BRANCH_SEARCH_M and (best == null
				or obstacle.position.distance_to(edge) < best.position.distance_to(edge)):
			best = obstacle
	if best == null:
		return
	var tip: Vector2 = _get_side_point(generator, branch.x, branch.y * BRANCH_TIP_M)
	var way: Vector2 = best.position.direction_to(tip)
	_add(Breakable.Kind.BRANCH, best.position, -way.angle(), minf(best.position.distance_to(tip), BRANCH_LENGTH_M * best.scale),
			_terrain.get_wood_material(), best.kind == Obstacle.Kind.LEAFY or best.kind == Obstacle.Kind.LEAFY_THIN)


func _get_side_point(generator: RegionGenerator, z: float, side: float) -> Vector2:
	var ahead: Vector2 = generator.get_road_point(z + 0.5).direction_to(generator.get_road_point(z - 0.5))
	return generator.get_road_point(z) + ahead.orthogonal() * -side


func _add(kind: Breakable.Kind, at: Vector2, yaw: float, length: float = Breakable.LENGTH_M,
		material: Material = null, broad: bool = false) -> Breakable:
	var piece: Breakable = Breakable.create(kind, at, yaw, length, material, broad)
	piece.broken.connect(piece_broken.emit)
	pieces.append(piece)
	add_child(piece)
	return piece


## Vuelve a apoyar las que tocan una zona (X, Z) cuyo suelo ha cambiado.
func settle(area: Rect2) -> void:
	for piece: Breakable in pieces:
		if area.size.x == INF or area.grow(Breakable.LENGTH_M * 0.5).has_point(piece.place):
			var half: Vector2 = Vector2.RIGHT.rotated(-piece.yaw) * Breakable.LENGTH_M * 0.5
			if piece.kind != Breakable.Kind.FENCE:
				half = Vector2.ZERO
			piece.rest_on(_get_height(piece.place - half), _get_height(piece.place + half))


## Las que tocan un punto (X, Z) se rompen sin ruido. Sirve para partidas en las que el
## vehículo estaba donde ahora hay una valla.
func clear_around(point: Vector2, reach: float) -> void:
	for piece: Breakable in pieces:
		var along: Vector2 = Vector2.RIGHT.rotated(-piece.yaw) * Breakable.LENGTH_M * 0.5 \
				* (1.0 if piece.kind == Breakable.Kind.FENCE else 0.0)
		if Geometry2D.get_closest_point_to_segment(point, piece.place - along, piece.place + along).distance_to(point) < reach:
			piece.break_down(piece.place - point, false)


func _get_height(point: Vector2) -> float:
	var surface: SurfaceSample = _terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y))
	return surface.height if surface != null else 0.0


## Número de cada pieza rota y hacia dónde cayó.
func to_dictionary() -> Dictionary:
	var result: Dictionary = {}
	for i: int in pieces.size():
		if pieces[i].is_broken:
			result[i] = pieces[i].fall_yaw
	return result


static func is_valid(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	for key: Variant in state:
		if not (key is int and state[key] is float and is_finite(state[key])):
			return false
	return true


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	for i: int in pieces.size():
		pieces[i].mend()
		if state.has(i):
			pieces[i].break_down(Vector2(sin(state[i]), cos(state[i])), false)
