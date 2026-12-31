class_name TerrainMutation
extends RefCounted
## Cambio propuesto sobre el terreno. TerrainService lo valida y lo aplica entero
## o no lo aplica.

enum Operation { EXCAVATE, DEPOSIT, LEVEL, COMPACT, WHEEL, SLUMP, LOOSEN }

var operation: Operation
## Estado final propuesto de cada muestra afectada, sin repetir muestras.
var columns: Array[TerrainColumn] = []
## Masa que entra (+) o sale (-) del terreno, en kg. Debe cuadrar con las columnas.
var mass_delta: float = 0.0
## Material al que se refiere mass_delta. Los demás no pueden cambiar de masa.
var material_id: int = 0
var source_id: String = ""
var target_id: String = ""


func _init(type: Operation) -> void:
	operation = type
