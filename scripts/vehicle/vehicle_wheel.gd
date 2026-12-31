class_name VehicleWheel
extends Node3D
## Estado de una rueda del vehículo de prueba. El nodo se coloca en el anclaje de
## la suspensión; su hijo "Visual" es la rueda que se ve.

@export var steers: bool = false

## Compresión de la suspensión respecto a su extensión máxima, en metros.
var compression: float = 0.0
## Velocidad de giro en rad/s. Positiva hacia delante.
var spin_speed: float = 0.0
var grounded: bool = false
var contact_point: Vector3
var contact_normal: Vector3 = Vector3.UP
## Dirección de avance sobre el suelo.
var forward: Vector3 = Vector3.FORWARD
## Carga normal sobre el suelo, en N.
var load_n: float = 0.0
## Lo más que puede empujar sin patinar, en N.
var grip_n: float = 0.0
## Velocidad del neumático respecto al suelo, en m/s (x: lateral, y: longitudinal).
var slip: Vector2 = Vector2.ZERO
## Velocidad del centro de la rueda sobre el suelo, en m/s.
var ground_speed: float = 0.0
## Indica si pisa un tronco o una piedra en vez del suelo.
var on_wood: bool = false
## Lo que pisa si on_wood es cierto.
var pressed: Node3D
## Superficie bajo la rueda, o null si no hay terreno o pisa un tronco o una piedra.
var surface: SurfaceSample

@onready var visual: Node3D = $Visual


func is_in_water() -> bool:
	return surface != null and surface.water_depth > 0.0


## Parte de la adherencia que deja el agua, de 0 a 1. Fuera de un charco es 1.
func get_water_grip(speed: float) -> float:
	return surface.water.get_grip(surface.water_depth, speed) if is_in_water() else 1.0
