class_name SurfaceSample
extends RefCounted
## Resultado de consultar la superficie en un punto.

## Metros sobre el nivel cero del mundo.
var height: float
## Normal del triángulo que hay bajo el punto; es la que devuelve la colisión.
var normal: Vector3
## Null si el terreno usa un identificador que no está en la paleta.
var material: MaterialDefinition
var moisture: float
var compaction: float
