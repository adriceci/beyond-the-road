class_name ToolDefinition
extends Resource
## Herramienta que usa el personaje. Los valores son de prueba.

enum Action { EXTRACT, DEPOSIT, COMPACT, LEVEL, SAW, BREAK, HANDS, WINCH, PLANKS, PROBE }

@export var tool_id: String = ""
@export var display_name: String = ""
## Dibujo blanco; la interfaz le da color.
@export var icon: Texture2D
@export var action: Action = Action.EXTRACT
## Lo que cuesta en el taller, y para qué sirve.
@export_range(0, 10000, 10, "suffix:€") var price: int = 0
@export_multiline var description: String = ""

@export_group("Equipaje")
## Lo que pesa y lo que ocupa, encima o en el vehículo. 0 si no hay que llevarla: va con otra
## o está montada.
@export_range(0.0, 50.0, 0.1, "suffix:kg") var weight_kg: float = 0.0
@export_range(0.0, 200.0, 0.5, "suffix:l") var volume_l: float = 0.0

@export_group("Uso")
## Radio de la zona afectada.
@export_range(0.1, 3.0, 0.05, "suffix:m") var radius: float = 0.5
## Tiempo que tarda cada uso.
@export_range(0.05, 10.0, 0.05, "suffix:s") var duration: float = 0.6
## Material movido por uso. Solo para extraer y depositar.
@export_range(0.0, 200.0, 0.5, "suffix:kg") var mass_per_use: float = 0.0
## Intensidad por uso, de 0 a 1. Para compactar, nivelar y romper rocas.
@export_range(0.0, 1.0, 0.05) var strength: float = 0.0


## El nombre sin la explicación: «Pico: romper rocas» es «Pico».
func get_short_name() -> String:
	return display_name.get_slice(":", 0)


## Indica si actúa sobre un árbol, un tronco o una roca en vez de sobre el suelo.
func needs_object() -> bool:
	return action == Action.SAW or action == Action.BREAK


## Actúa de golpe, una vez por clic, en lugar de trabajar mientras se mantiene.
func is_instant() -> bool:
	return action == Action.HANDS or action == Action.WINCH or action == Action.PLANKS \
			or action == Action.PROBE
