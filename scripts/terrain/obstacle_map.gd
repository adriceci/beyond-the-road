class_name ObstacleMap
extends RefCounted
## Consulta rápida de los árboles y rocas cercanos a un punto.

const CELL_M: float = 4.0
## Distancia a un tronco o una roca en la que no se puede trabajar el suelo. Así
## ninguno queda flotando ni enterrado.
const PROTECTED_M: float = 0.6

var obstacles: Array[Obstacle] = []

var _cells: Dictionary[Vector2i, Array] = {}


func add(obstacle: Obstacle) -> void:
	obstacle.index = obstacles.size()
	obstacles.append(obstacle)
	var cell: Vector2i = _get_cell(obstacle.position)
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(obstacle)


## Obstáculo cuya superficie está más cerca del punto, o null si no hay ninguno a menos
## de reach metros. Con only_intact no cuentan los tocones.
func find_nearest(point: Vector2, reach: float, only_intact: bool = false) -> Obstacle:
	var best: Obstacle = null
	var best_distance: float = reach
	# Un obstáculo nunca es más ancho que una celda.
	var margin: Vector2 = Vector2.ONE * (reach + CELL_M * 0.5)
	var first: Vector2i = _get_cell(point - margin)
	var last: Vector2i = _get_cell(point + margin)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			for obstacle: Obstacle in _cells.get(Vector2i(x, z), []):
				if obstacle.state == Obstacle.State.GONE \
						or (only_intact and obstacle.state != Obstacle.State.INTACT):
					continue
				var distance: float = obstacle.position.distance_to(point) - obstacle.radius
				if distance < best_distance:
					best_distance = distance
					best = obstacle
	return best


## Motivo por el que no se puede trabajar un círculo de terreno, o una cadena vacía.
func get_work_problem(center: Vector2, radius: float) -> String:
	var near: Obstacle = find_nearest(center, radius + PROTECTED_M)
	if near == null:
		return ""
	if near.state == Obstacle.State.STUMP:
		return "Demasiado cerca de un tocón"
	return "Demasiado cerca de un árbol" if near.is_tree() else "Demasiado cerca de una roca"


## Indica si algún obstáculo se mete en un rectángulo girado. forward tiene longitud 1;
## half_size es la mitad del ancho (x) y del largo (y).
func overlaps_box(center: Vector2, forward: Vector2, half_size: Vector2) -> bool:
	var side := Vector2(-forward.y, forward.x)
	for obstacle: Obstacle in obstacles:
		if obstacle.state != Obstacle.State.INTACT:
			continue
		var offset: Vector2 = obstacle.position - center
		var outside := Vector2(maxf(absf(offset.dot(side)) - half_size.x, 0.0),
				maxf(absf(offset.dot(forward)) - half_size.y, 0.0))
		if outside.length() < obstacle.radius:
			return true
	return false


func _get_cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_M).floor())
