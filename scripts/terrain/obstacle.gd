class_name Obstacle
extends RefCounted
## Árbol o roca. Su sitio siempre se calcula igual; solo cambia su estado.

## Abeto alto, abeto ancho y árbol de hoja ancha; los THIN son los mismos con pocas ramas y
## hojas. Los troncos caídos guardan este número: los nuevos van al final.
enum Kind { SLIM_FIR, WIDE_FIR, ROCK, LEAFY, SLIM_THIN, WIDE_THIN, LEAFY_THIN }
## Masa de una roca de tamaño 1, en kg.
const ROCK_MASS_KG: float = 400.0
## Un tocón más alto choca con la carrocería.
const PASSABLE_STUMP_M: float = 0.3
## Parte del árbol que puede quedar como tocón para poder sacarlo con la pala.
const DIGGABLE_STUMP_SHARE: float = 0.1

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
## Avance al romper una roca o al sacar un tocón, de 0 a 1.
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


## Altura del árbol entero, con su copa, en metros.
func get_tree_height() -> float:
	return ForestMeshes.get_tree_height(kind) * scale


## Un tocón más alto no se puede sacar con la pala.
func get_max_diggable_height() -> float:
	return get_tree_height() * DIGGABLE_STUMP_SHARE


func can_dig_out() -> bool:
	return is_tree() and state == State.STUMP and cut_height <= get_max_diggable_height()


func reset() -> void:
	state = State.INTACT
	damage = 0.0
	hits.clear()
	cuts.clear()
	cut_height = Forest.STUMP_HEIGHT_M


func is_standing_tree() -> bool:
	return is_tree() and state == State.INTACT
