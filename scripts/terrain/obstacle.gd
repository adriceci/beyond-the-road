class_name Obstacle
extends RefCounted
## Árbol o roca. Es fijo: no se guarda, porque siempre se calcula igual.

enum Kind { SLIM_FIR, WIDE_FIR, ROCK }

var kind: Kind
## Posición (X, Z) en el mundo.
var position: Vector2
## Radio a ras de suelo del tronco o de la roca, en metros.
var radius: float
## Tamaño respecto al modelo.
var scale: float
var yaw: float


func is_tree() -> bool:
	return kind != Kind.ROCK
