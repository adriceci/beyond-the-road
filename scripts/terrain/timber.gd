class_name Timber
extends Node3D
## Tala los árboles y lleva la cuenta de los troncos caídos. Los troncos son cuerpos
## físicos; los árboles en pie y los tocones son de Forest.

## Un árbol en pie acaba de ceder.
signal tree_felled(wood: WoodLog)
## Se ha separado un trozo.
signal log_cut(at: Vector3)

## Largo del tronco de un árbol de tamaño 1, por encima de un tocón de altura mínima.
const TREE_LENGTH_M: float = 3.6
## Empujón con el que empieza a caer, en rad/s.
const FALL_SPIN: float = 0.6
## Cuánto se puede desviar la caída para encontrar un hueco, y en pasos de cuánto. Solo
## se desvía más si caería fuera del mundo.
const MAX_TURN_DEGREES: int = 60
const TURN_STEP_DEGREES: int = 10
## Hueco que hace falta a cada lado del tronco al caer.
const FALL_MARGIN_M: float = 0.2
const OUTSIDE_PENALTY_M: float = 100.0
## Lo que puede deslizarse de lado al caer sin salirse del mundo.
const EDGE_MARGIN_M: float = 1.0
## El trozo más corto que se puede separar.
const MIN_PIECE_M: float = 0.15
const CUT_SPEED: float = 0.5
## Apuntando así de cerca de un corte a medias, se sigue ese.
const SAME_CUT_M: float = 0.06
## Velocidad con la que cae lo que se quita de un tocón.
const STUMP_PUSH: float = 0.8
## Raíz que sale con un tocón.
const ROOT_M: float = 0.25

## Hueco bajo un tronco asentado con el que deja de estarlo.
const LOOSE_M: float = 0.08

var logs: Array[WoodLog] = []

var _terrain: TerrainService
var _forest: Forest
var _map: ObstacleMap


func setup(terrain: TerrainService, forest: Forest, map: ObstacleMap) -> void:
	_terrain = terrain
	_forest = forest
	_map = map


## Corta un árbol en pie a height metros del suelo. Cae más o menos hacia direction (X, Z).
## Null si no es un árbol en pie.
func fell(obstacle: Obstacle, direction: Vector2,
		height: float = Forest.STUMP_HEIGHT_M) -> WoodLog:
	if not obstacle.is_standing_tree():
		return null
	obstacle.state = Obstacle.State.STUMP
	obstacle.cut_height = clampf(height, Forest.STUMP_HEIGHT_M, Forest.MAX_CUT_HEIGHT_M)
	var cuts: PackedVector3Array = obstacle.cuts
	obstacle.cuts = _pick_cuts(cuts, 0.0, obstacle.cut_height)
	_forest.refresh_obstacle(obstacle)
	var foot: Vector3 = _forest.get_ground(obstacle) + Vector3.UP * (obstacle.cut_height + 0.01)
	var length: float = TREE_LENGTH_M * obstacle.scale + Forest.STUMP_HEIGHT_M - obstacle.cut_height
	var crowned: bool = obstacle.cut_height < ForestMeshes.get_crown_height(obstacle.kind) * obstacle.scale
	var fallen: WoodLog = add_log(obstacle.kind, obstacle.scale, length, crowned,
			Transform3D(Basis(Vector3.UP, obstacle.yaw), foot + Vector3.UP * length * 0.5),
			obstacle.cut_height)
	fallen.cuts = _pick_cuts(cuts, obstacle.cut_height, INF)
	var way: Vector2 = find_fall_direction(obstacle, direction)
	var spin: Vector3 = Vector3.UP.cross(Vector3(way.x, 0.0, way.y)) * FALL_SPIN
	fallen.angular_velocity = spin
	fallen.linear_velocity = spin.cross(Vector3.UP * fallen.length * 0.5)
	tree_felled.emit(fallen)
	return fallen


## Rebaja un tocón hasta height metros. Lo que se quita queda suelto y cae hacia
## direction. Null si no hay bastante que quitar.
func lower_stump(obstacle: Obstacle, direction: Vector2, height: float) -> WoodLog:
	if not can_lower(obstacle):
		return null
	var old: float = obstacle.cut_height
	obstacle.cut_height = clampf(height, Forest.STUMP_HEIGHT_M, old - MIN_PIECE_M)
	var cuts: PackedVector3Array = obstacle.cuts
	obstacle.cuts = _pick_cuts(cuts, 0.0, obstacle.cut_height)
	_forest.refresh_obstacle(obstacle)
	var length: float = old - obstacle.cut_height
	var piece: WoodLog = add_log(obstacle.kind, obstacle.scale, length, false,
			Transform3D(Basis(Vector3.UP, obstacle.yaw), _forest.get_ground(obstacle)
			+ Vector3.UP * (obstacle.cut_height + 0.01 + length * 0.5)), obstacle.cut_height)
	piece.cuts = _pick_cuts(cuts, obstacle.cut_height, old)
	log_cut.emit(piece.global_position)
	var way: Vector2 = direction.normalized()
	piece.linear_velocity = Vector3(way.x, 0.0, way.y) * STUMP_PUSH
	return piece


## Suelta un tocón bajo hasta amount, de 0 a 1. Al llegar a 1 sale entero, cae hacia
## direction y se puede arrastrar. Devuelve false si no se puede sacar.
func dig_stump(obstacle: Obstacle, amount: float, direction: Vector2) -> bool:
	if not obstacle.can_dig_out():
		return false
	obstacle.damage = clampf(amount, obstacle.damage, 1.0)
	if obstacle.damage < 1.0:
		_forest.refresh_obstacle(obstacle)
		return true
	var length: float = obstacle.cut_height + ROOT_M
	var foot: Vector3 = _forest.get_ground(obstacle)
	obstacle.state = Obstacle.State.GONE
	obstacle.cuts.clear()
	_forest.refresh_obstacle(obstacle)
	var way: Vector2 = direction.normalized() if direction.length() > 0.01 else Vector2.UP
	# Aparece tumbado sobre el suelo, de lado respecto al jugador.
	var axis := Vector3(-way.y, 0.0, way.x)
	var place := Vector3(foot.x, 0.0, foot.z)
	place.y = maxf(foot.y, _terrain.get_surface_sample(foot).height) + obstacle.radius + 0.1
	var piece: WoodLog = add_log(obstacle.kind, obstacle.scale, length, false,
			Transform3D(Basis(Quaternion(Vector3.UP, axis)), place), 0.0)
	piece.linear_velocity = Vector3(way.x, 0.0, way.y) * STUMP_PUSH
	return true


## Índice del corte a medias que se seguiría apuntando a along, o -1.
static func find_cut(cuts: PackedVector3Array, along: float) -> int:
	var best: int = -1
	var nearest: float = SAME_CUT_M
	for i: int in cuts.size():
		if absf(cuts[i].x - along) < nearest:
			nearest = absf(cuts[i].x - along)
			best = i
	return best


## Deja un corte a medias en along, o hace avanzar el que ya hay.
static func deepen(cuts: PackedVector3Array, along: float, depth: float,
		angle: float) -> PackedVector3Array:
	var result: PackedVector3Array = cuts.duplicate()
	var index: int = find_cut(cuts, along)
	if index < 0:
		result.append(Vector3(along, depth, angle))
	else:
		result[index].y = maxf(result[index].y, depth)
	return result


func saw_tree(obstacle: Obstacle, along: float, depth: float, angle: float) -> void:
	obstacle.cuts = deepen(obstacle.cuts, along, depth, angle)
	_forest.refresh_cuts(obstacle)


## Cortes a medias que quedan entre dos puntos, medidos desde el primero. Los que están
## pegados a un extremo se pierden: ya no se podría seguir por ahí.
static func _pick_cuts(cuts: PackedVector3Array, from: float, to: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for wood_cut: Vector3 in cuts:
		if wood_cut.x > from + MIN_PIECE_M - 0.001 and wood_cut.x < to - MIN_PIECE_M + 0.001:
			result.append(Vector3(wood_cut.x - from, wood_cut.y, wood_cut.z))
	return result


static func can_lower(obstacle: Obstacle) -> bool:
	return obstacle.state == Obstacle.State.STUMP \
			and obstacle.cut_height >= Forest.STUMP_HEIGHT_M + MIN_PIECE_M


static func can_cut(wood: WoodLog) -> bool:
	return wood.length >= MIN_PIECE_M * 2.0


## Distancia de la base a la que se cortaría un tronco apuntando a along. Solo cambia muy
## cerca de los extremos.
static func get_cut_length(wood: WoodLog, along: float) -> float:
	return clampf(along, MIN_PIECE_M, wood.length - MIN_PIECE_M)


## Corta un tronco por point. Devuelve los dos trozos, el de la base primero, o una lista
## vacía si el tronco es demasiado corto.
func cut(wood: WoodLog, point: Vector3) -> Array[WoodLog]:
	var pieces: Array[WoodLog] = []
	if not can_cut(wood):
		return pieces
	var axis: Vector3 = wood.global_basis.y
	var base: Vector3 = wood.get_ends()[0]
	var first: float = get_cut_length(wood, (point - base).dot(axis))
	# Al cortar por debajo de la copa, el trozo de arriba la conserva.
	var crowned: bool = wood.has_branches and wood.base_height + first \
			< ForestMeshes.get_crown_height(wood.kind) * wood.tree_scale
	logs.erase(wood)
	remove_child(wood)
	wood.queue_free()
	for part: Vector2 in [Vector2(0.0, first), Vector2(first, wood.length - first)]:
		pieces.append(add_log(wood.kind, wood.tree_scale, part.y, crowned and part.x > 0.0,
				Transform3D(wood.basis, base + axis * (part.x + part.y * 0.5)), wood.base_height + part.x))
		pieces[-1].cuts = _pick_cuts(wood.cuts, part.x, part.x + part.y)
	# Se separan un poco, para que se vea el corte.
	pieces[0].linear_velocity = -axis * CUT_SPEED
	pieces[1].linear_velocity = axis * CUT_SPEED
	log_cut.emit(base + axis * first)
	return pieces


## Dirección cercana a la pedida con más sitio libre para que el árbol llegue al suelo.
func find_fall_direction(obstacle: Obstacle, wanted: Vector2) -> Vector2:
	var straight: Vector2 = wanted.normalized() if wanted.length() > 0.01 else Vector2.UP
	var best: Vector2 = straight
	var best_room: float = -INF
	for step: int in range(0, 181, TURN_STEP_DEGREES):
		if step > MAX_TURN_DEGREES and best_room >= 0.0:
			break
		for sign: int in [1, -1]:
			var way: Vector2 = straight.rotated(deg_to_rad(step * sign))
			var room: float = _get_room(obstacle, way)
			if room > best_room + 0.05:
				best_room = room
				best = way
	return best


## Distancia libre en una dirección, hasta el largo del árbol.
func _get_room(obstacle: Obstacle, way: Vector2) -> float:
	var room: float = TREE_LENGTH_M * obstacle.scale + 0.3
	for other: Obstacle in _map.obstacles:
		if other == obstacle or not other.blocks():
			continue
		var offset: Vector2 = other.position - obstacle.position
		var along: float = offset.dot(way)
		if along > 0.0 and along < room \
				and absf(offset.dot(way.orthogonal())) < other.radius + obstacle.radius + FALL_MARGIN_M:
			room = along
	# Fuera del mundo no hay suelo: es peor que quedar apoyado en otro árbol.
	var tip: Vector2 = obstacle.position + way * (TREE_LENGTH_M * obstacle.scale + 0.3)
	for side: float in [-EDGE_MARGIN_M, EDGE_MARGIN_M]:
		var corner: Vector2 = tip + way.orthogonal() * side
		if _terrain.get_surface_sample(Vector3(corner.x, 0.0, corner.y)) == null:
			return room - OUTSIDE_PENALTY_M
	return room


## Tronco cuya superficie está más cerca de un punto (X, Z), o null si no hay ninguno a
## menos de reach metros.
func find_nearest(point: Vector2, reach: float) -> WoodLog:
	var best: WoodLog = null
	var best_distance: float = reach
	for wood: WoodLog in logs:
		var distance: float = wood.get_flat_distance(point)
		if distance < best_distance:
			best_distance = distance
			best = wood
	return best


## Vuelve a mover los troncos que tocan una zona (X, Z) del suelo que ha cambiado.
func wake(area: Rect2) -> void:
	for wood: WoodLog in logs:
		var ends: PackedVector3Array = wood.get_ends()
		var box := Rect2(Vector2(ends[0].x, ends[0].z), Vector2.ZERO).expand(
				Vector2(ends[1].x, ends[1].z)).grow(wood.radius)
		if wood.bedded and box.intersects(area):
			# Si se cava debajo, se queda sin apoyo y se suelta.
			var surface: SurfaceSample = _terrain.get_surface_sample(wood.global_position)
			if surface != null and surface.height < wood.global_position.y - wood.radius - LOOSE_M:
				wood.bedded = false
				wood.wake()
		elif wood.sleeping and box.intersects(area):
			wood.wake()


func remove_log(wood: WoodLog) -> void:
	logs.erase(wood)
	remove_child(wood)
	wood.queue_free()


func clear() -> void:
	for wood: WoodLog in logs:
		wood.queue_free()
		remove_child(wood)
	logs.clear()


## place lleva el centro del tronco y su eje, que es el Y.
func add_log(kind: Obstacle.Kind, tree_scale: float, length: float, branches: bool,
		place: Transform3D, base_height: float = Forest.STUMP_HEIGHT_M) -> WoodLog:
	var wood: WoodLog = WoodLog.create(kind, tree_scale, length, branches,
			_forest.log_material, base_height)
	wood.transform = place
	add_child(wood)
	logs.append(wood)
	return wood
