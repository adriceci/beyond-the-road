class_name StoneHands
extends RefCounted
## Lleva una piedra pequeña en las manos. Mientras tanto la piedra conserva el sitio de
## donde se cogió: si se guarda la partida, al cargarla está allí.

## Parte de la velocidad normal a la que se anda con una muy ligera y con la más pesada.
const LIGHT_FACTOR: float = 0.95
const HEAVY_FACTOR: float = 0.6
const MAX_MASS_KG: float = 45.0
## Lo que pueden solaparse dos piedras al dejarlas juntas.
const OVERLAP: float = 0.7
## A qué distancia del personaje cae si deja de llevarla.
const DROP_M: float = 0.6

var held: Stone

var _player: PlayerController
var _terrain: TerrainWorld


func _init(player: PlayerController, terrain: TerrainWorld) -> void:
	_player = player
	_terrain = terrain


func is_holding() -> bool:
	return is_instance_valid(held)


## Devuelve el motivo por el que no se puede, o una cadena vacía si la ha cogido.
func pick_up(stone: Stone) -> String:
	if is_holding():
		return "Ya llevas una piedra"
	if stone.get_mass() > MAX_MASS_KG:
		return "Pesa demasiado para cogerla. Rómpela con el pico"
	held = stone
	stone.set_held(true)
	_player.speed_factor = lerpf(LIGHT_FACTOR, HEAVY_FACTOR, stone.get_mass() / MAX_MASS_KG)
	_player.show_stone(stone)
	return ""


## Motivo por el que no se puede dejar en un punto, o una cadena vacía.
func get_place_problem(point: Vector3) -> String:
	var at := Vector2(point.x, point.z)
	if _terrain.service.get_surface_sample(point) == null:
		return "Aquí no se puede dejar"
	if _terrain.obstacles.find_nearest(at, held.radius) != null \
			or _terrain.timber.find_nearest(at, held.radius) != null \
			or not _terrain.stones.has_room(at, held.radius * OVERLAP, OVERLAP):
		return "Aquí no cabe la piedra"
	return ""


## Deja la piedra en el suelo. Devuelve el motivo si no se puede.
func put_down(point: Vector3) -> String:
	var problem: String = get_place_problem(point)
	if problem.is_empty():
		held.position = _terrain.stones.put_on_ground(Vector2(point.x, point.z))
		_let_go()
	return problem


## Deja de llevarla de golpe, por ejemplo al subir al vehículo: cae delante o, si no cabe,
## vuelve a su sitio.
func release() -> void:
	if is_holding():
		var ahead: Vector3 = Basis(Vector3.UP, _player.get_view_yaw()) * Vector3.FORWARD
		if not put_down(_player.global_position + ahead * DROP_M).is_empty():
			_let_go()


func _let_go() -> void:
	held.set_held(false)
	held = null
	_player.speed_factor = 1.0
	_player.show_stone(null)
