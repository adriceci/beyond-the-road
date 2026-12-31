class_name GroundPatch
extends Resource
## Una capa de otro material sobre la tierra de una región: nieve, arena, asfalto o grava.
## Puede cubrirlo todo, tramos del camino o manchas sueltas.

## A lo que se desvanece el borde de una mancha, respecto a su radio.
const EDGE: float = 0.25

@export var material: MaterialDefinition
@export_range(0.01, 2.0, 0.01, "suffix:m") var depth: float = 0.2
@export_range(0.0, 1.0, 0.01) var compaction: float = 0.4
@export_range(0.0, 1.0, 0.01) var moisture: float = 0.1
## Se apoya encima del suelo, como la nieve. Si no, ocupa el sitio de la tierra y la altura
## del terreno no cambia.
@export var on_top: bool = false

@export_group("Dónde")
## Cubre toda la región menos los claros.
@export var everywhere: bool = false
## Si cubre toda la región, lo que hay en el camino.
@export_range(0.0, 2.0, 0.01, "suffix:m") var road_depth: float = 0.05
@export_range(0.0, 1.0, 0.01) var road_compaction: float = 0.6
## Tramos del camino, de lado a lado: centro en Z y longitud.
@export var stretches: Array[Vector2] = []
## Manchas: X, Z y radio.
@export var spots: Array[Vector3] = []
## Parte que falta en los tramos, como los agujeros de un asfalto viejo.
@export_range(0.0, 1.0, 0.01) var holes: float = 0.0


## Grosor y compactación en un punto. lane es cuánto pertenece al camino y along, lo recorrido
## por él. ranges son los tramos como posición y longitud en el camino.
func get_state(point: Vector2, lane: float, along: float, ranges: Array[Vector2], open: float) -> Vector2:
	var result := Vector2(0.0, compaction)
	if everywhere:
		result = Vector2(lerpf(depth, road_depth, lane) * open, lerpf(compaction, road_compaction, lane))
	if lane > 0.0:
		for stretch: Vector2 in ranges:
			var inside: float = stretch.y * 0.5 - absf(along - stretch.x)
			if inside <= 0.0:
				continue
			var share: float = smoothstep(0.0, 0.8, inside) * smoothstep(0.25, 0.6, lane)
			if holes > 0.0:
				share *= smoothstep(holes - 0.06, holes + 0.06, _get_wear(point))
			result = _pick(result, share * depth)
	for spot: Vector3 in spots:
		var offset := point - Vector2(spot.x, spot.y)
		if absf(offset.x) > spot.z * 1.3 or absf(offset.y) > spot.z * 1.3:
			continue
		var edge: float = 1.0 + 0.14 * sin(offset.angle() * 3.0 + spot.x) + 0.08 * sin(offset.angle() * 7.0 + spot.y)
		result = _pick(result, (1.0 - smoothstep(1.0 - EDGE, 1.0, offset.length() / (spot.z * edge))) * depth)
	return result


func _pick(state: Vector2, value: float) -> Vector2:
	return Vector2(value, compaction) if value > state.x else state


## De 0 a 1, repartido más o menos por igual: donde es menor que holes, falta.
static func _get_wear(point: Vector2) -> float:
	var value: float = sin(point.x * 1.7 + sin(point.y * 0.8) * 1.9) + sin(point.y * 1.3 + sin(point.x * 1.1) * 2.3) \
			+ 0.6 * sin(point.x * 3.9 - point.y * 2.7)
	return clampf(0.5 + value / 4.4, 0.0, 1.0)
