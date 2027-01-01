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

## Cuentan también las planchas y los troncos puestos.
var temporary: bool = false

var _terrain: TerrainWorld
## Una fila por cada paso del camino, de izquierda a derecha.
var rows: Array[PackedVector2Array] = []
## Lo medido la última vez en cada fila: si pasan las dos ruedas, y la altura del suelo o del
## agua en cada punto.
var passable: Array[bool] = []
var heights: Array[PackedFloat32Array] = []
## Cambia cada vez que se mide.
var version: int = 0

## Troncos asentados que caen en el tramo. Son un arreglo de verdad.
var _bedded: Array[WoodLog] = []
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
		rows.append(row)
		z -= STEP_M


## Parte del tramo por la que pasan las dos ruedas sobre firme, de 0 a 1. Solo se vuelve a
## medir si el terreno ha cambiado.
func get_share() -> float:
	var tick: int = Engine.get_physics_frames()
	if (temporary or _measured != _terrain.refresh_count) and tick - _measured_tick >= WAIT_TICKS:
		_measured_tick = tick
		_measured = _terrain.refresh_count
		version += 1
		passable.clear()
		heights.clear()
		_bedded = LogRoad.get_near(center, rows.size() * STEP_M + 5.0, _terrain)
		for row: PackedVector2Array in rows:
			_measure(row)
		_share = float(passable.count(true)) / rows.size()
	return _share


func _measure(row: PackedVector2Array) -> void:
	var firm: Array[bool] = []
	var levels := PackedFloat32Array()
	for point: Vector2 in row:
		var surface: SurfaceSample = _terrain.service.get_dry_sample(Vector3(point.x, 0.0, point.y))
		firm.append(is_firm(surface) or _is_on_bed(point) or (temporary and _is_covered(point)))
		levels.append(surface.height + surface.water_depth if surface != null else 0.0)
	heights.append(levels)
	var passes: bool = false
	for i: int in firm.size() - TRACK_POINTS:
		passes = passes or (firm[i] and firm[i + TRACK_POINTS])
	passable.append(passes)


func _is_on_bed(point: Vector2) -> bool:
	for wood: WoodLog in _bedded:
		if wood.get_flat_distance(point) < 0.15:
			return true
	return false


func _is_covered(point: Vector2) -> bool:
	return _terrain.planks.find_at(point, 0.15) != null \
			or (_terrain.timber != null and _terrain.timber.find_nearest(point, 0.15) != null)


static func is_firm(surface: SurfaceSample) -> bool:
	return surface != null and surface.water_depth <= MAX_WATER_M \
			and surface.support_kpa * TOLERANCE >= VEHICLE_KPA
