class_name ContractDefinition
extends Resource
## Un encargo: lo que se lee en el tablón, adónde hay que ir y qué hay que llevar.

@export var contract_id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
## place_id del sitio donde se termina.
@export var destination: String = ""
## Lo que se cobra al cumplirlo entero.
@export_range(0, 10000, 10, "suffix:€") var reward: int = 0
## Se puede volver a aceptar después de cobrarlo.
@export var repeatable: bool = false

@export_group("Carga")
## Lo que hay que entregar. Con 0 basta con llegar.
@export_range(0.0, 5000.0, 10.0, "suffix:kg") var required_kg: float = 0.0
@export var material_id: int = 0
## La carga se recibe al aceptar. Si no, hay que conseguirla.
@export var provided: bool = false

@export_group("Camino")
## Z en la que empieza y en la que acaba el tramo que hay que dejar firme. Con cero no hay
## que arreglar nada.
@export var road_stretch: Vector2 = Vector2.ZERO
## Parte del tramo que tiene que aguantar un vehículo.
@export_range(0.0, 1.0, 0.05) var required_share: float = 0.8


func is_road_work() -> bool:
	return road_stretch != Vector2.ZERO
