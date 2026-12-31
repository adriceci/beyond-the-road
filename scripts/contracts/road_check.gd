class_name RoadCheck
extends RefCounted
## Mide si un tramo del camino aguanta un vehículo sin carga. Mira el suelo, no cómo se ha
## arreglado: vale la grava, compactar o lo que sea.

## Peso por superficie de las ruedas de un vehículo vacío, en kPa.
const VEHICLE_KPA: float = 43.0
## Lo que se tolera hundirse: hasta aquí la pantalla dice «Firme».
const TOLERANCE: float = 1.15
const MAX_WATER_M: float = 0.03
const STEP_M: float = 0.5
## Separación entre los puntos a lo ancho. Las rodadas distan TRACK_POINTS de ellos.
const SIDE_STEP_M: float = 0.35
const TRACK_POINTS: int = 4
const SIDES: int = 6
## Medir cuesta más de un milisegundo: como mucho, dos veces por segundo.
const WAIT_TICKS: int = 30

var center: Vector2

var _terrain: TerrainWorld
## Una fila por cada paso del camino, de izquierda a derecha.
var _rows: Array[PackedVector2Array] = []
var _share: float = 0.0
var _measured: int = -1
var _measured_tick: int = -WAIT_TICKS


## stretch es la Z en la que empieza y en la que acaba el tramo.
func _init(terrain: TerrainWorld, stretch: Vector2) -> void:
	_terrain = terrain
	var generator: RegionGenerator = terrain.generator
	center = generator.get_road_point((stretch.x + stretch.y) * 0.5)
	var z: float = stretch.x
	while z >= stretch.y:
		var ahead: Vector2 = generator.get_road_point(z + 0.5).direction_to(generator.get_road_point(z - 0.5))
		var row := PackedVector2Array()
		for i: int in range(-SIDES, SIDES + 1):
			row.append(generator.get_road_point(z) - ahead.orthogonal() * i * SIDE_STEP_M)
		_rows.append(row)
		z -= STEP_M


## Parte del tramo por la que pasan las dos ruedas sobre firme, de 0 a 1. Solo se vuelve a
## medir si el terreno ha cambiado.
func get_share() -> float:
	var tick: int = Engine.get_physics_frames()
	if _measured != _terrain.refresh_count and tick - _measured_tick >= WAIT_TICKS:
		_measured_tick = tick
		_measured = _terrain.refresh_count
		var good: int = 0
		for row: PackedVector2Array in _rows:
			good += 1 if _is_passable(row) else 0
		_share = float(good) / _rows.size()
	return _share


func _is_passable(row: PackedVector2Array) -> bool:
	var firm: Array[bool] = []
	for point: Vector2 in row:
		firm.append(is_firm(_terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y))))
	for i: int in firm.size() - TRACK_POINTS:
		if firm[i] and firm[i + TRACK_POINTS]:
			return true
	return false


static func is_firm(surface: SurfaceSample) -> bool:
	return surface != null and surface.water_depth <= MAX_WATER_M \
			and surface.support_kpa * TOLERANCE >= VEHICLE_KPA
