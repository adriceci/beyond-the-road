class_name GroundPress
extends RefCounted
## Hunde en el suelo lo que pisa una rueda: una piedra o un tronco. Cuanto más carga la
## rueda y más blando es el suelo, más hondo llega y más tierra aparta.

## Parte que se hunde cuando la presión iguala lo que aguanta el suelo. Con más, entero.
const DEPTH_AT_SUPPORT: float = 1.0
## Con una sola pasada no llega hasta el fondo.
const STEP_SHARE: float = 0.6
## Un cambio menor que este no compensa rehacer el suelo.
const MIN_STEP_M: float = 0.003
const MAX_STEP_M: float = 0.08
## Parte de la base de una piedra o del ancho de un tronco que apoya de verdad.
const BASE_SHARE: float = 0.7
## Un tronco largo cede donde se pisa: solo cuenta este largo.
const MAX_LOG_BASE_M: float = 1.2
## Peso que le toca a un tronco asentado en una hilera.
const BED_SHARE: float = 0.5
## A qué distancia del borde se mide el suelo de alrededor.
const AROUND_M: float = 0.45

var _terrain: TerrainService
var _deformation: DeformationService


func _init(terrain: TerrainService, deformation: DeformationService) -> void:
	_terrain = terrain
	_deformation = deformation


## point es donde pisa la rueda; load_n, lo que carga, y travel, los metros recorridos
## encima. Devuelve lo que se ha hundido, en metros.
func press(body: Node3D, point: Vector3, load_n: float, travel: float) -> float:
	var stone := body as Stone
	if stone != null:
		var base: float = PI * stone.radius * stone.radius * BASE_SHARE
		return _sink(stone, Vector2(stone.position.x, stone.position.z), Vector2.UP, Vector2.ONE * stone.radius,
				stone.get_bottom(), stone.get_height(), load_n / base, travel)
	var wood := body as WoodLog
	if wood == null or wood.held:
		return 0.0
	var axis: Vector3 = wood.global_basis.y
	var center: Vector3 = wood.global_position
	if absf(axis.y) > 0.9:
		# De pie sobre el corte.
		return _sink(wood, Vector2(center.x, center.z), Vector2.UP, Vector2.ONE * wood.radius,
				center.y - wood.length * 0.5, wood.length,
				load_n / (PI * wood.radius * wood.radius * BASE_SHARE), travel)
	if absf(axis.y) > 0.5:
		return 0.0
	var along: float = clampf((point - center).dot(axis), -wood.length * 0.5, wood.length * 0.5)
	var bottom: float = (center + axis * along).y - wood.radius
	if wood.bedded:
		# Asentado, apoya en todo su largo y los de los lados se llevan parte del peso.
		load_n *= BED_SHARE * minf(wood.length, MAX_LOG_BASE_M) / wood.length
	return _sink(wood, Vector2(center.x, center.z), Vector2(axis.x, axis.z).normalized(),
			Vector2(wood.radius, wood.length * 0.5), bottom, wood.radius * 2.0,
			load_n / (minf(wood.length, MAX_LOG_BASE_M) * wood.radius * 2.0 * BASE_SHARE), travel,
			Vector2(point.x, point.z))


## forward es el eje largo y half la mitad del ancho (x) y del largo (y).
func _sink(body: Node3D, center: Vector2, forward: Vector2, half: Vector2, bottom: float, height: float,
		pressure_pa: float, travel: float, measured: Vector2 = center) -> float:
	var around: float = _get_ground_around(measured, forward, half)
	if is_nan(around):
		return 0.0
	var support: float = _terrain.get_surface_sample(Vector3(center.x, 0.0, center.y)).support_kpa * 1000.0
	var wanted: float = minf(pressure_pa / maxf(support, 1000.0) * DEPTH_AT_SUPPORT, 1.0) * height
	var step: float = (wanted - (around - bottom)) * minf(travel / (half.x * 2.0), 1.0) * STEP_SHARE
	step = minf(step, MAX_STEP_M)
	if step < MIN_STEP_M or not _deformation.press(center, forward, half, step).ok:
		return 0.0
	# Los troncos sueltos caen solos al bajar su suelo.
	if body is Stone or (body as WoodLog).stuck:
		body.position.y -= step
	return step


## Altura media del suelo a los dos lados, fuera de la tierra apartada.
func _get_ground_around(center: Vector2, forward: Vector2, half: Vector2) -> float:
	var total: float = 0.0
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = center + forward.orthogonal() * side * (half.x + AROUND_M)
		var surface: SurfaceSample = _terrain.get_surface_sample(Vector3(at.x, 0.0, at.y))
		if surface == null:
			return NAN
		total += surface.height * 0.5
	return total
