class_name WheelContact
extends RefCounted
## Paso de una rueda sobre un punto del terreno, listo para deformarlo.

## Centro de la huella en el mundo (X, Z).
var center: Vector2
## Dirección de avance en el plano (X, Z), de longitud 1.
var forward: Vector2 = Vector2.UP
## Tamaño de la huella, en metros.
var width: float
var length: float
## Presión media sobre el suelo, en kPa.
var pressure_kpa: float
## Longitudes de huella recorridas. Una pasada completa por un punto vale 1, sin
## importar la velocidad.
var passes: float
## Distancia que ha patinado el neumático, en metros.
var slip_distance: float
