class_name ContractDefinition
extends Resource
## Un encargo: lo que se lee en el tablón, adónde hay que ir y qué hay que llevar.

@export var contract_id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
## place_id del sitio cuyo tablón lo ofrece.
@export var giver: String = "cabin"
## place_id del sitio donde se termina.
@export var destination: String = ""
## Lo que se cobra al cumplirlo entero.
@export_range(0, 10000, 10, "suffix:€") var reward: int = 0
## Se puede volver a aceptar después de cobrarlo.
@export var repeatable: bool = false

@export_group("Reputación")
## Nivel que hace falta para que lo ofrezcan, y lo que sube la reputación al cumplirlo entero.
@export_range(0, 4) var level: int = 0
@export_range(0, 10) var reputation: int = 1
## Mejora del vehículo que se recibe además la primera vez, o vacío.
@export var reward_upgrade: String = ""

@export_group("Carga")
## Lo que hay que entregar. Con 0 basta con llegar.
@export_range(0.0, 5000.0, 10.0, "suffix:kg") var required_kg: float = 0.0
@export var material_id: int = 0
## La carga se recibe al aceptar. Si no, hay que conseguirla.
@export var provided: bool = false
## De dónde tiene que haber salido el material, o vacío si da igual.
@export var origin: String = ""
## Se entregan troncos: hay que dejarlos en la zona del destino.
@export var wood: bool = false

@export_group("Camino")
## Z en la que empieza y en la que acaba el tramo que hay que dejar firme. Con cero no hay
## que arreglar nada.
@export var road_stretch: Vector2 = Vector2.ZERO
## Parte del tramo que tiene que aguantar un vehículo.
@export_range(0.0, 1.0, 0.05) var required_share: float = 0.8
## Basta con un paso provisional: también valen las planchas y los troncos.
@export var temporary: bool = false

@export_group("Obstáculos y vallas")
## Z en la que empieza y en la que acaba el tramo que hay que dejar sin troncos.
@export var clear_stretch: Vector2 = Vector2.ZERO
## Árboles que caen al aceptarlo: X, Z, largo y radio.
@export var fallen_trunks: Array[Vector4] = []
## Z en la que empieza y en la que acaba la valla que hay que reponer, y tramos que se
## encuentran rotos como poco.
@export var fence_stretch: Vector2 = Vector2.ZERO
@export_range(1, 20) var fences_to_mend: int = 4

@export_group("Rescate")
## Coche atascado: X, Z y hacia dónde mira, en grados. Con cero no hay ninguno.
@export var stranded_at: Vector3 = Vector3.ZERO
## Metros que hay que sacarlo.
@export_range(1.0, 40.0, 0.5, "suffix:m") var pull_out_m: float = 6.0


func is_road_work() -> bool:
	return road_stretch != Vector2.ZERO


func is_clearing() -> bool:
	return clear_stretch != Vector2.ZERO


func is_fencing() -> bool:
	return fence_stretch != Vector2.ZERO


func is_rescue() -> bool:
	return stranded_at != Vector3.ZERO
