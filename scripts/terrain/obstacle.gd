class_name Obstacle
extends RefCounted
## Árbol o roca. Su sitio siempre se calcula igual; solo cambia su estado.

enum Kind { SLIM_FIR, WIDE_FIR, ROCK }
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
## Posición en ObstacleMap.obstacles.
var index: int = -1


func is_tree() -> bool:
	return kind != Kind.ROCK


func is_standing_tree() -> bool:
	return is_tree() and state == State.INTACT
