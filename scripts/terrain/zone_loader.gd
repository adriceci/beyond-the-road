class_name ZoneLoader
extends RefCounted
## Decide qué parte del mundo está cargada del todo. Los datos del terreno están siempre en
## memoria; la colisión solo existe cerca de quien se mueve, y la malla pierde detalle con la
## distancia a la cámara (ver ADR-0013).

## Distancia a la que se carga la colisión de un chunk y, más lejos, a la que se quita.
const LOAD_M: float = 44.0
const UNLOAD_M: float = 60.0
## Más cerca que esto no espera su turno.
const URGENT_M: float = 14.0
## Lo mismo alrededor de un tronco o un coche que se está moviendo.
const LOOSE_M: float = 8.0
const UPDATE_TICKS: int = 6
const PER_UPDATE: int = 2
## Distancia a la cámara desde la que se usa cada malla con menos detalle.
const DETAIL_M: Array[float] = [26.0, 52.0, 110.0]

## A quién sigue. Sin nadie, todo está cargado.
var followed: Array[Node3D] = []

var _world: TerrainWorld
var _rects: Dictionary[Vector2i, Rect2] = {}
var _wait: int = 0


func _init(world: TerrainWorld) -> void:
	_world = world
	for id: Vector2i in world.chunk_ids:
		var size: float = (world.resolution - 1) * world.sample_spacing
		_rects[id] = Rect2(Vector2(id) * size - Vector2.ONE * size * 0.5, Vector2.ONE * size)


## Pone y quita colisiones. Lo que está muy cerca se carga ahora; lo demás, poco a poco. Con
## all no deja nada para después.
func update(all: bool = false) -> void:
	_wait -= 1
	var calm: bool = _wait > 0 and not all
	if not calm:
		_wait = UPDATE_TICKS
	var points: Array[Vector2] = []
	for node: Node3D in followed:
		points.append(Vector2(node.global_position.x, node.global_position.z))
	var loose: Array[Vector2] = _find_loose()
	var left: int = PER_UPDATE
	for id: Vector2i in _rects:
		var near: float = 0.0 if points.is_empty() else INF
		for point: Vector2 in points:
			near = minf(near, _get_distance(_rects[id], point))
		var chunk: TerrainChunk = _world.get_chunk(id)
		var urgent: bool = near < URGENT_M or loose.any(func(point: Vector2) -> bool:
			return _get_distance(_rects[id], point) < LOOSE_M)
		if not chunk.has_collision():
			if urgent or all and near < LOAD_M:
				chunk.set_collision(true)
			elif not calm and near < LOAD_M and left > 0:
				left -= 1
				chunk.set_collision(true)
		elif not calm and near > UNLOAD_M and not urgent:
			chunk.set_collision(false)


## Elige la malla de cada chunk.
func update_detail(camera: Vector3) -> void:
	var from := Vector2(camera.x, camera.z)
	var reach: float = GameSettings.get_detail_factor()
	for id: Vector2i in _rects:
		var distance: float = _get_distance(_rects[id], from)
		var level: int = 0
		while level < DETAIL_M.size() and distance > DETAIL_M[level] * reach:
			level += 1
		_world.get_chunk(id).set_detail(level)


func get_loaded_count() -> int:
	return _rects.keys().filter(func(id: Vector2i) -> bool: return _world.get_chunk(id).has_collision()).size()


static func _get_distance(rect: Rect2, point: Vector2) -> float:
	return point.distance_to(point.clamp(rect.position, rect.end))


## Lo que se está moviendo por su cuenta necesita suelo aunque no haya nadie cerca.
func _find_loose() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var bodies: Array = _world.cars.values()
	if _world.timber != null:
		bodies += _world.timber.logs
	for body: RigidBody3D in bodies:
		if is_instance_valid(body) and body.is_inside_tree() and not body.freeze and not body.sleeping:
			result.append(Vector2(body.global_position.x, body.global_position.z))
	return result
