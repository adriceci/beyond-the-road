class_name Place
extends Node3D
## Un sitio con construcción, tablón y zona para el vehículo. Sus partes se colocan a la
## altura del suelo inicial: así no se mueven aunque se cave al lado.

## Capa de física de las construcciones: ahí no se puede cavar ni depositar.
const BUILDING_LAYER: int = 32
## Distancia desde la que se lee el tablón.
const BOARD_REACH_M: float = 2.6
## Medidas de la planta del banco de trabajo.
const BENCH_SIZE := Vector2(1.9, 0.8)

@export var place_id: String = ""
## Con artículo, para usarlo en frases: «la cabaña».
@export var display_name: String = ""
## Aquí se aceptan y se abandonan encargos.
@export var gives_contracts: bool = false
## Medidas de la planta de la construcción (ancho y fondo).
@export var footprint := Vector2(5.0, 4.0)
## Medidas de la zona del vehículo (ancho y largo).
@export var zone_size := Vector2(4.5, 8.0)

@onready var building: Node3D = $Building
@onready var board: Node3D = $Board
@onready var zone: Decal = $Zone
## Banco de trabajo del taller, o null si aquí no hay.
@onready var bench: Node3D = get_node_or_null("Workbench")


func settle(generator: SpikeTerrainGenerator) -> void:
	# La base queda a la altura del punto más alto que pisa, para que no asome el suelo.
	var top: float = -INF
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var corner := Vector3(x * footprint.x * 0.25, 0.0, z * footprint.y * 0.25)
			top = maxf(top, _get_height(generator, building.global_transform * corner))
	building.global_position.y = top
	board.global_position.y = _get_height(generator, board.global_position)
	if bench != null:
		bench.global_position.y = _get_height(generator, bench.global_position)
	zone.global_position.y = _get_height(generator, zone.global_position)
	zone.size = Vector3(zone_size.x, zone.size.y, zone_size.y)


func get_board_distance(point: Vector3) -> float:
	return _flatten(board.global_position).distance_to(_flatten(point))


func is_at_board(point: Vector3) -> bool:
	return get_board_distance(point) <= BOARD_REACH_M


## Sin artículo y con mayúscula, como en un letrero.
func get_short_name() -> String:
	var short: String = display_name.substr(display_name.find(" ") + 1)
	return short.left(1).to_upper() + short.substr(1)


## INF si aquí no hay banco de trabajo.
func get_bench_distance(point: Vector3) -> float:
	return _flatten(bench.global_position).distance_to(_flatten(point)) if bench != null else INF


## «de la cabaña», «del refugio».
func get_name_with_of() -> String:
	return "d" + display_name if display_name.begins_with("el ") else "de " + display_name


## Basta con que el centro del vehículo esté dentro.
func is_in_zone(point: Vector3) -> bool:
	return _is_inside(zone, zone_size, point)


## Indica si el punto cae en la construcción o en el banco, con un margen alrededor.
func is_in_building(point: Vector3, margin: float) -> bool:
	if bench != null and _is_inside(bench, BENCH_SIZE + Vector2.ONE * margin * 2.0, point):
		return true
	return _is_inside(building, footprint + Vector2.ONE * margin * 2.0, point)


func _is_inside(part: Node3D, size: Vector2, point: Vector3) -> bool:
	var local: Vector3 = part.global_transform.affine_inverse() * point
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5


func _get_height(generator: SpikeTerrainGenerator, point: Vector3) -> float:
	return generator.get_height(_flatten(point))


func _flatten(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
