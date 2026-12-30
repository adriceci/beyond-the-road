class_name WheelJob
extends RefCounted
## Cálculo de una huella de rueda, separado de su escritura en el terreno.

var contact: WheelContact
## Null si el suelo aguanta.
var mutation: TerrainMutation
## Si es verdadero, la mutación ya se ha validado.
var checked: bool = false
## Hierba que se pierde en cada muestra.
var grass_grids: Array[Vector2i] = []
var grass_wear := PackedFloat64Array()


func _init(source: WheelContact) -> void:
	contact = source
