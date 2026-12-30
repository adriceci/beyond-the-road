class_name MaterialPalette
extends Resource
## Conjunto de materiales disponibles, consultable por identificador.

@export var materials: Array[MaterialDefinition] = []


## Devuelve null si el identificador no existe.
func find(material_id: int) -> MaterialDefinition:
	for definition: MaterialDefinition in materials:
		if definition.material_id == material_id:
			return definition
	return null
