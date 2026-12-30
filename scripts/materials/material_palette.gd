class_name MaterialPalette
extends Resource
## Conjunto de materiales disponibles, consultable por identificador.

## Lo que queda a la vista cuando no hay suelo. No se puede excavar.
@export var rock: MaterialDefinition
## Materiales que forman capas.
@export var materials: Array[MaterialDefinition] = []


## Devuelve null si el identificador no existe. El 0 es la roca.
func find(material_id: int) -> MaterialDefinition:
	if material_id == 0:
		return rock
	for definition: MaterialDefinition in materials:
		if definition.material_id == material_id:
			return definition
	return null


func get_by_id() -> Dictionary[int, MaterialDefinition]:
	var result: Dictionary[int, MaterialDefinition] = {}
	for definition: MaterialDefinition in materials:
		result[definition.material_id] = definition
	return result


## Canal de TerrainSurfaceTexture que ocupa un material: la roca, el último, y el
## resto en su orden.
func get_channel(material_id: int) -> int:
	if material_id == 0:
		return 2
	for i: int in mini(materials.size(), 2):
		if materials[i].material_id == material_id:
			return i
	return 0
