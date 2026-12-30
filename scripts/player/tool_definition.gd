class_name ToolDefinition
extends Resource
## Herramienta que usa el personaje. Los valores son de prueba.

enum Action { EXTRACT, DEPOSIT, COMPACT, LEVEL, SAW, BREAK, HANDS }

@export var tool_id: String = ""
@export var display_name: String = ""
## Dibujo blanco; la interfaz le da color.
@export var icon: Texture2D
@export var action: Action = Action.EXTRACT
## Radio de la zona afectada.
@export_range(0.1, 3.0, 0.05, "suffix:m") var radius: float = 0.5
## Tiempo que tarda cada uso.
@export_range(0.05, 10.0, 0.05, "suffix:s") var duration: float = 0.6
## Material movido por uso. Solo para extraer y depositar.
@export_range(0.0, 200.0, 0.5, "suffix:kg") var mass_per_use: float = 0.0
## Intensidad por uso, de 0 a 1. Para compactar, nivelar y romper rocas.
@export_range(0.0, 1.0, 0.05) var strength: float = 0.0


## Indica si actúa sobre un árbol, un tronco o una roca en vez de sobre el suelo.
func needs_object() -> bool:
	return action == Action.SAW or action == Action.BREAK
