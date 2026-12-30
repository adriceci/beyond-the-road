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


## Compactación que nota una rueda: 10 cm de material suelto ocultan la capa firme.
func get_effective_compaction() -> float:
	return lerpf(compaction, 0.05, clampf(loose_depth / 0.1, 0.0, 1.0))


## Presión que soporta la superficie sin ceder, en kPa.
func get_strength_kpa() -> float:
	return material.get_strength_kpa(get_effective_compaction(), moisture)


## Coeficiente de fricción con el neumático, sin unidad.
func get_friction() -> float:
	return material.friction * (1.0 - 0.6 * material.moisture_sensitivity * moisture)
