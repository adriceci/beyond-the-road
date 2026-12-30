class_name Obstacle
extends RefCounted
## Árbol o roca. Su sitio siempre se calcula igual; solo cambia su estado.

enum Kind { SLIM_FIR, WIDE_FIR, ROCK }
## Masa de una roca de tamaño 1, en kg.
const ROCK_MASS_KG: float = 400.0
## Un tocón más alto choca con la carrocería.
const PASSABLE_STUMP_M: float = 0.3

enum State { INTACT, STUMP, GONE }

var kind: Kind
## Posición (X, Z) en el mundo.
var position: Vector2
## Radio a ras de suelo del tronco o de la roca, en metros.
var radius: float
## Tamaño respecto al modelo.
var scale: float
var yaw: float
var state: State = State.INTACT
## Avance al romper una roca, de 0 a 1.
var damage: float = 0.0
## Golpes a una roca: centro y radio de cada hueco, en las medidas de una roca de tamaño 1.
var hits: PackedVector4Array = []
## Cortes a medias. X es la altura en metros; Y, lo cortado, de 0 a 1; Z, el ángulo del
## lado por el que entra la sierra.
var cuts: PackedVector3Array = []
## Altura a la que se cortó un árbol, en metros. Solo cuenta si es un tocón.
var cut_height: float = Forest.STUMP_HEIGHT_M
## Posición en ObstacleMap.obstacles.
var index: int = -1


func is_tree() -> bool:
	return kind != Kind.ROCK


func get_rock_mass() -> float:
	return ROCK_MASS_KG * scale * scale * scale


## Indica si corta el paso al vehículo. Un tocón bajo no.
func blocks() -> bool:
	return state == State.INTACT or (state == State.STUMP and cut_height > PASSABLE_STUMP_M)


func reset() -> void:
	state = State.INTACT
	damage = 0.0
	hits.clear()
	cuts.clear()
	cut_height = Forest.STUMP_HEIGHT_M


func is_standing_tree() -> bool:
	return is_tree() and state == State.INTACT
