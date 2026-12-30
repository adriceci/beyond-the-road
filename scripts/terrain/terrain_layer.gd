class_name TerrainLayer
extends RefCounted
## Capa de un solo material dentro de una columna de terreno.

var material: MaterialDefinition
## Masa seca, en kg.
var mass: float
## De 0 (recién removido) a 1.
var compaction: float
## De 0 a 1.
var moisture: float


static func create(definition: MaterialDefinition, layer_mass: float, layer_compaction: float,
		layer_moisture: float) -> TerrainLayer:
	var layer := TerrainLayer.new()
	layer.material = definition
	layer.mass = layer_mass
	layer.compaction = layer_compaction
	layer.moisture = layer_moisture
	return layer


## Una capa suelta no se ha compactado nunca: es lo recién depositado o removido.
func is_loose() -> bool:
	return compaction <= 0.0


func get_volume() -> float:
	return mass / lerpf(material.loose_density, material.dense_density, compaction)


func is_valid() -> bool:
	return is_finite(mass) and mass > 0.0 and compaction >= 0.0 and compaction <= 1.0 \
			and moisture >= 0.0 and moisture <= 1.0
