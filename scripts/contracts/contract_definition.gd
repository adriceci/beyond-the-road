class_name ContractDefinition
extends Resource
## Un encargo: lo que se lee en el tablón y adónde hay que ir.

@export var contract_id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
## Lo que hay que hacer, en una línea corta para la pantalla.
@export var objective: String = ""
## place_id del sitio donde se termina.
@export var destination: String = ""
## Se puede aceptar. Los que todavía no funcionan se ven en el tablón, pero cerrados.
@export var available: bool = true
