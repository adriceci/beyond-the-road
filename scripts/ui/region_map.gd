class_name RegionMap
extends Node
## Mapa de papel de la región, a un píxel por metro. Solo sale lo que se ha visto de cerca; del
## resto se conoce el trazado del camino. Se dibuja por filas para no parar el juego y luego se
## repasa despacio, así que lo que se cava o se rellena acaba saliendo.

enum Mark { GOAL, MUD, DANGER, SUPPLY }

const MARK_NAMES: Dictionary[int, String] = {Mark.GOAL: "Ir aquí", Mark.MUD: "Barro", Mark.DANGER: "Peligro", Mark.SUPPLY: "Material"}
const MARK_COLORS: Dictionary[int, Color] = {
	Mark.GOAL: HudStyle.INFO, Mark.MUD: Color(0.62, 0.42, 0.24), Mark.DANGER: HudStyle.DANGER, Mark.SUPPLY: HudStyle.GOOD,
}
const MAX_MARKS: int = 40
## Lado de cada casilla de lo explorado, y hasta dónde se ve alrededor. Desde el mirador, más.
const CELL_M: int = 2
const SIGHT_M: float = 32.0
const LOOKOUT_SIGHT_M: float = 80.0
const LOOKOUT_NEAR_M: float = 9.0
const LOOK_SECONDS: float = 0.25
## Lo que se nota el papel debajo de lo dibujado, y la tinta del camino sin explorar.
const PAPER_SHARE: float = 0.28
const INK := Color(0.45, 0.36, 0.26)
const DASH_M: int = 5

## Filas por fotograma la primera vez, y fotogramas entre filas al repasar.
const FIRST_ROWS: int = 3
const REFRESH_FRAMES: int = 3
const WATER := Color(0.27, 0.46, 0.6)
const TREE := Color(0.2, 0.32, 0.17)
const ROCK := Color(0.52, 0.5, 0.47)
const LAWN := Color(0.45, 0.54, 0.29)
const LIGHT_WAY := Vector3(-0.5, 0.7, -0.5)

@export var session: SpikeSession

## Lo que abarca, en metros, con X hacia el este y Z hacia el sur.
var area := Rect2()
var texture: ImageTexture
## Sitio al que quiere ir el jugador, o infinito. Es el único que sale en la brújula.
var marker := Vector2.INF
## Las demás marcas: X, Z y qué es (Mark).
var marks: Array[Vector3] = []
var is_complete: bool = false

## Todo el terreno, y lo que se enseña de él.
var _image: Image
var _shown: Image
var _row: int = 0
## Una casilla por byte, por filas: 1 si se ha visto.
var _seen := PackedByteArray()
var _grid := Vector2i.ZERO
var _seen_count: int = 0
var _look_wait: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# El terreno termina de crearse después.
	session.ready.connect(_start)


func _start() -> void:
	for id: Vector2i in session.terrain.service.get_chunk_ids():
		var side: float = session.terrain.service.get_chunk_size()
		var tile := Rect2((Vector2(id) - Vector2.ONE * 0.5) * side, Vector2.ONE * side)
		area = tile if not area.has_area() else area.merge(tile)
	_image = Image.create_empty(roundi(area.size.x), roundi(area.size.y), false, Image.FORMAT_RGB8)
	_image.fill(LAWN.darkened(0.25))
	_grid = Vector2i((area.size / CELL_M).ceil())
	_seen.resize(_grid.x * _grid.y)
	_shown = Image.create_empty(_image.get_width(), _image.get_height(), false, Image.FORMAT_RGB8)
	_compose()
	texture = ImageTexture.create_from_image(_shown)
	session.world_restored.connect(func() -> void: _look_wait = 0.0)


## Papel en blanco con el camino a trazos, y encima lo que se ha visto.
func _compose() -> void:
	_shown.fill(Paper.SHEET)
	var generator := session.terrain.generator as RegionGenerator
	if generator != null:
		for y: int in _shown.get_height():
			if y % (DASH_M * 2) < DASH_M:
				var x: int = roundi(generator.get_road_point(area.position.y + y + 0.5).x - area.position.x)
				for side: int in 2:
					if x + side >= 0 and x + side < _shown.get_width():
						_shown.set_pixel(x + side, y, INK)
	_seen_count = _seen.count(1)
	for i: int in _seen.size():
		if _seen[i] != 0:
			_uncover(Vector2i(i % _grid.x, i / _grid.x))
	_dirty = true


func _uncover(cell: Vector2i) -> void:
	_shown.blit_rect(_image, Rect2i(cell * CELL_M, Vector2i.ONE * CELL_M), cell * CELL_M)


func is_seen(point: Vector2) -> bool:
	var cell := Vector2i(((point - area.position) / CELL_M).floor())
	return Rect2i(Vector2i.ZERO, _grid).has_point(cell) and _seen[cell.y * _grid.x + cell.x] != 0


## Parte de la región que ya sale en el mapa, de 0 a 1.
func get_seen_share() -> float:
	return float(_seen_count) / maxi(_seen.size(), 1)


## Apunta lo que se ve desde un punto (X, Z).
func reveal(from: Vector2, reach: float) -> void:
	var center: Vector2 = (from - area.position) / CELL_M
	var cells: float = reach / CELL_M
	for y: int in range(maxi(floori(center.y - cells), 0), mini(ceili(center.y + cells), _grid.y)):
		var width: float = sqrt(maxf(cells * cells - (y + 0.5 - center.y) * (y + 0.5 - center.y), 0.0))
		for x: int in range(maxi(ceili(center.x - width), 0), mini(ceili(center.x + width), _grid.x)):
			if _seen[y * _grid.x + x] == 0:
				_seen[y * _grid.x + x] = 1
				_seen_count += 1
				_uncover(Vector2i(x, y))
				_dirty = true


func reveal_all() -> void:
	_seen.fill(1)
	_compose()


func _look_around() -> void:
	var body: Node3D = session.player if session.is_on_foot() else session.vehicle
	var here := Vector2(body.global_position.x, body.global_position.z)
	var place: Place = session.find_place("lookout")
	var high: bool = place != null and session.is_on_foot() and place.get_board_distance(body.global_position) < LOOKOUT_NEAR_M
	reveal(here, LOOKOUT_SIGHT_M if high else SIGHT_M)


## La marca que hay cerca de un punto, o -1. La de «Ir aquí» no cuenta.
func find_mark(point: Vector2, reach: float) -> int:
	var best: int = -1
	for i: int in marks.size():
		var away: float = Vector2(marks[i].x, marks[i].y).distance_to(point)
		if away < reach:
			reach = away
			best = i
	return best


func add_mark(point: Vector2, kind: Mark) -> bool:
	if not area.has_point(point):
		return false
	if kind == Mark.GOAL:
		marker = point
		return true
	if marks.size() >= MAX_MARKS:
		return false
	marks.append(Vector3(point.x, point.y, kind))
	return true


func to_dictionary() -> Dictionary:
	return {"seen": _seen.duplicate(), "marks": PackedVector3Array(marks), "marker": marker}


## Con «all» está todo visto: las partidas anteriores al mapa de papel ya lo enseñaban entero.
static func is_valid(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	if state.get("all", false) is bool and state.get("all", false):
		return true
	if not (state.get("seen") is PackedByteArray and state.get("marks") is PackedVector3Array and state.get("marker") is Vector2) \
			or state["marks"].size() > MAX_MARKS:
		return false
	for mark: Vector3 in state["marks"]:
		if not mark.is_finite() or not MARK_NAMES.has(int(mark.z)):
			return false
	return true


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	marks.assign(state.get("marks", PackedVector3Array()))
	marker = state.get("marker", Vector2.INF)
	_seen.fill(1 if state.has("all") else 0)
	if not state.has("all") and state["seen"].size() == _seen.size():
		_seen = state["seen"].duplicate()
	_compose()


func _process(delta: float) -> void:
	if texture == null or session.is_opening():
		return
	_look_wait -= delta
	if _look_wait <= 0.0 and not get_tree().paused:
		_look_wait = LOOK_SECONDS
		_look_around()
	if _dirty and is_complete:
		_show()
	if is_complete:
		if Engine.get_process_frames() % REFRESH_FRAMES == 0:
			_draw_row()
		return
	for i: int in FIRST_ROWS:
		_draw_row()


## Lo dibuja entero de una vez, por ejemplo al abrir el mapa.
func finish() -> void:
	while texture != null and not is_complete:
		_draw_row()
	if texture != null:
		_look_around()
		_show()


func _show() -> void:
	_dirty = false
	texture.update(_shown)


func _draw_row() -> void:
	var z: float = area.position.y + _row + 0.5
	var cells: int = (_row / CELL_M) * _grid.x
	for x: int in _image.get_width():
		var color: Color = _get_color(Vector2(area.position.x + x + 0.5, z)).lerp(Paper.SHEET, PAPER_SHARE)
		_image.set_pixel(x, _row, color)
		if _seen[cells + x / CELL_M] != 0:
			_shown.set_pixel(x, _row, color)
	_row += 1
	if _row >= _image.get_height():
		_row = 0
		_draw_obstacles()
		is_complete = true
	if _row % 16 == 0:
		_show()


func _get_color(point: Vector2) -> Color:
	var surface: SurfaceSample = session.terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y))
	if surface == null or surface.material == null:
		return LAWN.darkened(0.25)
	if surface.water_depth > 0.03:
		return WATER
	var color: Color = surface.material.surface_color.lerp(Color(0.24, 0.16, 0.1), surface.moisture * 0.6 * absf(surface.material.moisture_sensitivity))
	var service: TerrainService = session.terrain.service
	color = color.lerp(LAWN, 0.85 * service.get_grass(Vector2i(service.world_to_grid(point).round())))
	color = color.lerp(Color.WHITE, surface.snow * 0.8)
	return color * lerpf(0.62, 1.12, clampf(surface.normal.dot(LIGHT_WAY.normalized()) * 1.25, 0.0, 1.0))


func _draw_obstacles() -> void:
	for obstacle: Obstacle in session.terrain.obstacles.obstacles:
		if obstacle.state != Obstacle.State.INTACT:
			continue
		var at := Vector2i((obstacle.position - area.position).floor())
		if Rect2i(Vector2i.ZERO, _image.get_size()).has_point(at):
			_image.set_pixelv(at, TREE if obstacle.is_tree() else ROCK)
			if is_seen(obstacle.position):
				_shown.set_pixelv(at, TREE if obstacle.is_tree() else ROCK)


## Punto del mundo en la imagen, de 0 a 1.
func to_share(point: Vector2) -> Vector2:
	return (point - area.position) / area.size
