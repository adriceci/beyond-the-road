class_name RoughnessMap
extends Resource
## Mapa de calor de lo irregular que es el suelo: 0 es llano y 1, lo peor. Donde está caliente
## el camino tiene ondulaciones, roderas y baches; fuera de él, solo ondulaciones suaves.
## Depende solo de estos valores, así que siempre sale igual.

## Parte de las ondulaciones que llega al monte y a los desvíos.
const FIELD_SHARE: float = 0.35
## Las roderas y los baches se notan a partir de este calor.
const RUT_FROM: float = 0.35
const HOLE_FROM: float = 0.25
## Media distancia entre las dos roderas, su media anchura y lo que se mueven de lado.
const RUT_SIDE_M: float = 0.75
const RUT_HALF_M: float = 0.26
const RUT_WANDER_M: float = 0.5
## Un bache como mucho por casilla.
const HOLE_CELL_M: float = 2.4

@export var random_seed: int = 5
## Multiplica todas las alturas. Con 0 el suelo queda llano.
@export_range(0.0, 2.0, 0.05) var strength: float = 1.0
## Tamaño de las zonas de calor.
@export_range(5.0, 80.0, 1.0, "suffix:m") var patch_m: float = 28.0
## Cuánto suelo queda tranquilo, de 0 a 1.
@export_range(0.0, 1.0, 0.01) var calm_share: float = 0.4
@export_range(0.0, 0.3, 0.005, "suffix:m") var swell_m: float = 0.075
@export_range(0.0, 0.3, 0.005, "suffix:m") var rut_m: float = 0.1
@export_range(0.0, 0.4, 0.005, "suffix:m") var hole_m: float = 0.15
## Parte de las casillas del camino con bache en lo más caliente.
@export_range(0.0, 1.0, 0.01) var hole_share: float = 0.5

var _heat: FastNoiseLite
var _swell: FastNoiseLite


## Hay que llamarla antes de repartir el trabajo entre hilos.
func prepare() -> void:
	if _heat != null:
		return
	_swell = FastNoiseLite.new()
	_swell.seed = random_seed + 1
	_swell.frequency = 1.0 / 3.6
	_swell.fractal_type = FastNoiseLite.FRACTAL_NONE
	var heat := FastNoiseLite.new()
	heat.seed = random_seed
	heat.frequency = 1.0 / (patch_m * 2.0)
	heat.fractal_octaves = 2
	_heat = heat


func get_heat(point: Vector2) -> float:
	var value: float = _heat.get_noise_2dv(point) * 0.9 + 0.5
	return smoothstep(calm_share, minf(calm_share + 0.35, 1.0), value)


## Lo que sube o baja el suelo, en metros. side es la distancia al centro del camino y
## half_width su media anchura.
func get_offset(point: Vector2, heat: float, side: float, half_width: float) -> float:
	var lane: float = 1.0 - smoothstep(half_width - 0.6, half_width + 0.6, absf(side))
	var result: float = _swell.get_noise_2dv(point) * swell_m * heat * lerpf(FIELD_SHARE, 1.0, lane)
	if lane > 0.0:
		var worn: float = smoothstep(RUT_FROM, 1.0, heat) * lane
		if worn > 0.0:
			var middle: float = _swell.get_noise_2d(point.y * 0.35, 300.0) * RUT_WANDER_M
			var off: float = (absf(side - middle) - RUT_SIDE_M) / RUT_HALF_M
			result -= rut_m * worn * exp(-off * off)
		if heat > HOLE_FROM:
			result -= hole_m * _get_hole(point) * lane
	return result * strength


## De 0 a 1: lo hondo que está en el bache que le toque.
func _get_hole(point: Vector2) -> float:
	var cell := Vector2i((point / HOLE_CELL_M).floor())
	var lot: int = hash(Vector3i(cell.x, cell.y, random_seed))
	# El calor es el del centro de la casilla: el bache está entero o no está.
	var heat: float = get_heat((Vector2(cell) + Vector2(0.5, 0.5)) * HOLE_CELL_M)
	if (lot & 255) / 255.0 >= hole_share * smoothstep(HOLE_FROM, 1.0, heat):
		return 0.0
	var radius: float = lerpf(0.5, 0.85, ((lot >> 8) & 255) / 255.0)
	var free: float = HOLE_CELL_M - radius * 2.0
	var center: Vector2 = Vector2(cell) * HOLE_CELL_M + Vector2(radius, radius) \
			+ Vector2(((lot >> 16) & 127) / 127.0, ((lot >> 23) & 127) / 127.0) * free
	var part: float = 1.0 - smoothstep(0.35, 1.0, point.distance_to(center) / radius)
	return part * lerpf(0.6, 1.0, ((lot >> 4) & 15) / 15.0)
