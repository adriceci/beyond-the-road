class_name LogRoad
extends RefCounted
## Camino de troncos: trozos cortados, puestos de lado a lado del camino y uno pegado a otro. Cada
## trozo se asienta medio enterrado y desde entonces es firme, como la grava. Se puede volver a sacar.

## Más corto no reparte el peso; más empinado, resbala.
const MIN_LENGTH_M: float = 1.0
const MAX_SLOPE: float = 0.45
## Parte del grosor que queda bajo el suelo.
const SUNK_SHARE: float = 0.6
## Lo que tiene que asomar del agua.
const DRY_M: float = 0.03
## Hasta dónde se pega a otro ya puesto, en metros entre superficies, y cuánto puede estar girado.
const SNAP_M: float = 0.45
const SNAP_COS: float = 0.8
## Corrimiento a lo largo que se corrige al pegarlo.
const ALIGN_M: float = 0.6
## Troncos seguidos que se saltan buscando el final de la hilera.
const MAX_SKIPS: int = 4
const SLOPE_POINTS: int = 9


## Dónde quedaría un trozo puesto cerca de point (X, Z), atravesado respecto a forward. Devuelve
## un Transform3D, o un texto con lo que lo impide.
static func find_place(wood: WoodLog, point: Vector2, forward: Vector2, terrain: TerrainWorld) -> Variant:
	if wood.has_branches or wood.length < MIN_LENGTH_M:
		return "Hace falta un trozo sin ramas de al menos un metro"
	var axis: Vector2 = forward.orthogonal().normalized()
	if _find_neighbour(wood, point, axis, terrain) == null:
		return _settle(wood, point, axis, terrain)
	# Por delante; si la hilera sigue, en el primer hueco hacia el jugador.
	for way: float in [1.0, -1.0]:
		var spot: Transform2D = _follow_row(wood, point, forward * way, axis, terrain)
		if spot.origin.is_finite():
			return _settle(wood, spot.origin, spot.x, terrain)
	return "Ahí ya hay troncos puestos"


## Primer hueco pegado a la hilera avanzando hacia way: X es el eje del tronco. Con el origen
## infinito si no hay ninguno cerca.
static func _follow_row(wood: WoodLog, point: Vector2, way: Vector2, axis: Vector2, terrain: TerrainWorld) -> Transform2D:
	for i: int in MAX_SKIPS:
		var next: WoodLog = _find_neighbour(wood, point, axis, terrain)
		if next == null:
			break
		var center := Vector2(next.global_position.x, next.global_position.z)
		var along: Vector2 = _get_axis(next)
		axis = along if along.dot(axis) >= 0.0 else -along
		var side: Vector2 = axis.orthogonal()
		var shift: float = (point - center).dot(axis)
		# Encima de otro, sigue hacia way.
		var away: float = (point - center).dot(side)
		if absf(away) < next.radius or i > 0:
			away = way.dot(side)
		point = center + axis * (0.0 if absf(shift) < ALIGN_M else shift) \
				+ side * signf(away) * (next.radius + wood.radius)
		if _find_overlap(wood, point, axis, terrain) == null:
			return Transform2D(axis, axis.orthogonal(), point)
	return Transform2D(axis, axis.orthogonal(), Vector2.INF)


## Solo tiene sentido donde el suelo no aguanta, o siguiendo una hilera.
static func is_useful(point: Vector2, terrain: TerrainWorld) -> bool:
	if not RoadCheck.is_firm(terrain.service.get_dry_sample(Vector3(point.x, 0.0, point.y))):
		return true
	return terrain.timber != null and terrain.timber.logs.any(func(wood: WoodLog) -> bool:
			return wood.bedded and wood.get_flat_distance(point) < SNAP_M)


static func lay(wood: WoodLog, place: Transform3D, terrain: TerrainWorld) -> void:
	wood.global_transform = place
	wood.bedded = true
	terrain.refresh_count += 1


## Lo suelta del suelo, para llevárselo o porque se ha cavado debajo.
static func lift(wood: WoodLog, terrain: TerrainWorld) -> void:
	wood.bedded = false
	wood.wake()
	terrain.refresh_count += 1


## Los que hay puestos cerca de un tramo, para no mirar todos los del bosque en cada punto.
static func get_near(center: Vector2, reach: float, terrain: TerrainWorld) -> Array[WoodLog]:
	var result: Array[WoodLog] = []
	if terrain.timber != null:
		for wood: WoodLog in terrain.timber.logs:
			if wood.bedded and Vector2(wood.global_position.x, wood.global_position.z).distance_to(center) < reach:
				result.append(wood)
	return result


static func _get_axis(wood: WoodLog) -> Vector2:
	return Vector2(wood.global_basis.y.x, wood.global_basis.y.z).normalized()


## El puesto más cercano y casi paralelo.
static func _find_neighbour(wood: WoodLog, point: Vector2, axis: Vector2, terrain: TerrainWorld) -> WoodLog:
	var best: WoodLog = null
	var closest: float = SNAP_M + wood.radius
	for other: WoodLog in terrain.timber.logs:
		if other != wood and other.bedded and absf(_get_axis(other).dot(axis)) > SNAP_COS:
			var away: float = other.get_flat_distance(point)
			if away < closest:
				closest = away
				best = other
	return best


static func _find_overlap(wood: WoodLog, point: Vector2, axis: Vector2, terrain: TerrainWorld) -> WoodLog:
	for other: WoodLog in terrain.timber.logs:
		if other == wood or not other.bedded:
			continue
		var gap: float = (wood.radius + other.radius) * 0.9
		for along: float in [-0.45, -0.2, 0.0, 0.2, 0.45]:
			if other.get_flat_distance(point + axis * wood.length * along) + other.radius < gap:
				return other
	return null


static func _settle(wood: WoodLog, point: Vector2, axis: Vector2, terrain: TerrainWorld) -> Variant:
	var levels := PackedFloat32Array()
	var water: float = 0.0
	for i: int in SLOPE_POINTS:
		var at: Vector2 = point + axis * wood.length * (float(i) / (SLOPE_POINTS - 1) - 0.5)
		var surface: SurfaceSample = terrain.service.get_surface_sample(Vector3(at.x, 0.0, at.y))
		if surface == null:
			return "Ahí no se puede poner"
		water = maxf(water, surface.water_depth)
		levels.append(surface.height)
	# Con agua se clava menos, para que asome.
	var sunk: float = minf(wood.radius * 2.0 * SUNK_SHARE, wood.radius * 2.0 - water - DRY_M)
	if sunk < 0.0:
		return "Hay demasiada agua: quedaría tapado"
	# Sigue la pendiente entre sus extremos y apoya en lo más alto.
	var slope: float = (levels[-1] - levels[0]) / wood.length
	if absf(slope) > MAX_SLOPE:
		return "Demasiada cuesta para que se quede quieto"
	var top: float = -INF
	for i: int in SLOPE_POINTS:
		top = maxf(top, levels[i] - slope * wood.length * (float(i) / (SLOPE_POINTS - 1) - 0.5))
	var up: Vector3 = Vector3(axis.x, slope, axis.y).normalized()
	var side: Vector3 = up.cross(Vector3.UP).normalized()
	var place := Transform3D(Basis(side, up, side.cross(up)),
			Vector3(point.x, top + wood.radius - sunk, point.y))
	if _is_blocked(wood, place, terrain):
		return "Quita antes lo que hay debajo"
	return place


## Vehículos, piedras, árboles y troncos sueltos no pueden quedar dentro. El suelo no cuenta.
static func _is_blocked(wood: WoodLog, place: Transform3D, terrain: TerrainWorld) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = wood.radius * 0.8
	shape.height = wood.length * 0.95
	query.shape = shape
	query.transform = place
	query.exclude = [wood.get_rid()]
	for hit: Dictionary in terrain.get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body: Object = hit["collider"]
		if body is RigidBody3D and not (body is WoodLog and (body as WoodLog).bedded) \
				or body is CollisionObject3D and (body as CollisionObject3D).collision_layer & Forest.OBSTACLE_LAYER != 0:
			return true
	return false
