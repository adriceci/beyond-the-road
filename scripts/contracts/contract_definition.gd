class_name ContractDefinition
extends Resource
## Un encargo: lo que se lee en el tablón, adónde hay que ir y qué hay que llevar.

@export var contract_id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
## Lo que hay que hacer, en una línea corta para la pantalla.
@export var objective: String = ""
## place_id del sitio donde se termina.
@export var destination: String = ""
## Lo que se cobra al cumplirlo entero.
@export_range(0, 10000, 10, "suffix:€") var reward: int = 0
## Se puede volver a aceptar cuando ya se han hecho todos.
@export var repeatable: bool = false

@export_group("Carga")
## Lo que hay que entregar. Con 0 basta con llegar.
@export_range(0.0, 5000.0, 10.0, "suffix:kg") var required_kg: float = 0.0
@export var material_id: int = 0
## La carga se recibe al aceptar. Si no, hay que conseguirla.
@export var provided: bool = false
