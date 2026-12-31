class_name MaterialPalette
extends Resource
## Conjunto de materiales disponibles, consultable por identificador.

## Primer canal de la segunda textura: nieve, arena y asfalto.
const EXTRA_CHANNEL: int = 4

## Lo que queda a la vista cuando no hay suelo. No se puede excavar.
@export var rock: MaterialDefinition
## Materiales que forman capas.
@export var materials: Array[MaterialDefinition] = []
## Mercancía en cajas. Se transporta en el vehículo, pero nunca forma parte del suelo.
@export var goods: Array[MaterialDefinition] = []
## Agua de los charcos. No es una capa: llena los huecos.
@export var water: WaterDefinition


## Devuelve null si el identificador no existe. El 0 es la roca.
func find(material_id: int) -> MaterialDefinition:
	if material_id == 0:
		return rock
	for definition: MaterialDefinition in materials + goods:
		if definition.material_id == material_id:
			return definition
	return null


func is_goods(material_id: int) -> bool:
	for definition: MaterialDefinition in goods:
		if definition.material_id == material_id:
			return true
	return false


## Solo los que pueden formar parte del suelo.
func get_by_id() -> Dictionary[int, MaterialDefinition]:
	var result: Dictionary[int, MaterialDefinition] = {}
	for definition: MaterialDefinition in materials:
		result[definition.material_id] = definition
	return result


## Canal de TerrainSurfaceTexture que ocupa un material: los dos primeros, en su orden; la
## roca, el 2, y los demás, desde EXTRA_CHANNEL.
func get_channel(material_id: int) -> int:
	if material_id == 0:
		return 2
	for i: int in materials.size():
		if materials[i].material_id == material_id:
			return i if i < 2 else EXTRA_CHANNEL + i - 2
	return 0
