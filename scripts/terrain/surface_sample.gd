class_name SurfaceSample
extends RefCounted
## Resultado de consultar la superficie en un punto.

## Metros sobre el nivel cero del mundo.
var height: float
## Normal del triángulo que hay bajo el punto; es la que devuelve la colisión.
var normal: Vector3
## Null si el terreno usa un identificador que no está en la paleta.
var material: MaterialDefinition
## De 0 a 1.
var moisture: float
## De 0 a 1. Compactación de la capa firme.
var compaction: float
## Grosor de la capa suelta, en metros.
var loose_depth: float
## Presión que soporta el conjunto de capas sin ceder, en kPa.
var support_kpa: float
## Cuánto oculta la superficie a lo que tiene debajo, de 0 a 1.
var cover: float = 1.0
var under_material: MaterialDefinition
var under_moisture: float
## Profundidad del agua, en metros. 0 si no hay charco.
var water_depth: float = 0.0
var water: WaterDefinition
## Nieve y hielo que ha puesto el tiempo, de 0 a 1.
var snow: float = 0.0
var frost: float = 0.0


## Coeficiente de fricción con el neumático, sin unidad. Una superficie muy fina deja
## notar el material de debajo.
func get_friction() -> float:
	var top: float = _get_friction(material, moisture)
	if cover < 1.0:
		top = lerpf(_get_friction(under_material, under_moisture), top, cover)
	if snow > 0.0 or frost > 0.0:
		top *= (1.0 - GroundWeather.ICE_LOSS * frost * moisture) * (1.0 - GroundWeather.SNOW_LOSS * snow)
	return top


func _get_friction(definition: MaterialDefinition, wetness: float) -> float:
	return definition.friction * (1.0 - 0.6 * maxf(definition.moisture_sensitivity, 0.0) * wetness)
