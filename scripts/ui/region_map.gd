class_name RegionMap
extends Node
## Mapa de papel de la región. Solo sale lo que se ha visto de cerca; del resto se conoce el
## trazado del camino. Primero se dibuja con un color por metro, suavizado, y después se afina lo
## que se ha visto. Luego se repasa despacio, así que lo que se cava o se rellena acaba saliendo.
## MapView junta el terreno, el papel y lo visto, y pinta encima los árboles y las rocas.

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
## Píxeles por metro, y por lado de cada casilla.
const DETAIL: int = 4
const CELL_PX: int = CELL_M * DETAIL
## Lo que se nota el papel debajo de lo dibujado, y la tinta del camino sin explorar.
const PAPER_SHARE: float = 0.28
const INK := Color(0.45, 0.36, 0.26)
const DASH_M: int = 5

## Filas por fotograma la primera vez, y fotogramas entre casillas al repasar.
const FIRST_ROWS: int = 3
const REFRESH_FRAMES: int = 2
## Milisegundos por fotograma para afinar: jugando y con el mapa abierto.
const PLAY_MS: float = 1.5
const OPEN_MS: float = 9.0
## Fotogramas entre dos envíos de la imagen a la gráfica.
const SHOW_FRAMES: int = 6
## Casillas alrededor del jugador que se repasan más a menudo: es donde se trabaja.
const NEAR_CELLS: int = 7
## Desde esta profundidad el agua se dibuja del todo.
const SHORE_M: float = 0.05
const WATER := Color(0.27, 0.46, 0.6)
const LAWN := Color(0.45, 0.54, 0.29)
const LIGHT_WAY := Vector3(-0.5, 0.7, -0.5)

@export var session: SpikeSession

## Lo que abarca, en metros, con X hacia el este y Z hacia el sur.
var area := Rect2()
var texture: ImageTexture
## Papel con el camino a trazos, y lo que se ha visto: una casilla por píxel.
var paper: ImageTexture
var seen_texture: ImageTexture
## Sitio al que quiere ir el jugador, o infinito. Es el único que sale en la brújula.
var marker := Vector2.INF
## Las demás marcas: X, Z y qué es (Mark).
var marks: Array[Vector3] = []
var is_complete: bool = false
## Cambia cuando hay que volver a pintar los árboles y las rocas.
var version: int = 0

## Todo el terreno, y su primer dibujo, a un píxel por metro.
var _image: Image
var _rough: Image
var _row: int = 0
## Una casilla por byte, por filas: 1 si se ha visto.
var _seen := PackedByteArray()
var _grid := Vector2i.ZERO
var _seen_count: int = 0
## Casillas vistas que faltan por afinar, y las que ya están afinadas o en la lista.
var _pending := PackedInt32Array()
var _next: int = 0
var _fine := PackedByteArray()
var _swept: int = 0
var _standing: int = -1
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
	_image = Image.create_empty(roundi(area.size.x) * DETAIL, roundi(area.size.y) * DETAIL, false, Image.FORMAT_RGB8)
	_image.fill(LAWN.darkened(0.25).lerp(Paper.SHEET, PAPER_SHARE))
	_rough = Image.create_empty(roundi(area.size.x), roundi(area.size.y), false, Image.FORMAT_RGB8)
	_grid = Vector2i((area.size / CELL_M).ceil())
	_seen.resize(_grid.x * _grid.y)
	_fine.resize(_seen.size())
	texture = ImageTexture.create_from_image(_image)
	paper = ImageTexture.create_from_image(_draw_paper())
	seen_texture = ImageTexture.create_from_image(_draw_seen())
	_compose()
	session.world_restored.connect(func() -> void: _look_wait = 0.0)


## Papel en blanco con el camino a trazos.
func _draw_paper() -> Image:
	var sheet: Image = Image.create_empty(_image.get_width(), _image.get_height(), false, Image.FORMAT_RGB8)
	sheet.fill(Paper.SHEET)
	var generator := session.terrain.generator as RegionGenerator
	if generator != null:
		var width: int = roundi(1.6 * DETAIL)
		for y: int in sheet.get_height():
			if y % (DASH_M * 2 * DETAIL) < DASH_M * DETAIL:
				var x: float = generator.get_road_point(area.position.y + (y + 0.5) / DETAIL).x - area.position.x
				sheet.fill_rect(Rect2i(roundi(x * DETAIL) - (width >> 1), y, width, 1), INK)
	return sheet


func _draw_seen() -> Image:
	var shown := PackedByteArray()
	shown.resize(_seen.size())
	for i: int in _seen.size():
		shown[i] = _seen[i] * 255
	return Image.create_from_data(_grid.x, _grid.y, false, Image.FORMAT_L8, shown)


## Pone al día lo visto y apunta lo que falta por afinar.
func _compose() -> void:
	_seen_count = _seen.count(1)
	version += 1
	seen_texture.update(_draw_seen())
	for i: int in _seen.size():
		if _seen[i] != 0:
			_uncover(Vector2i(i % _grid.x, i / _grid.x))


func _uncover(cell: Vector2i) -> void:
	var index: int = cell.y * _grid.x + cell.x
	if _fine[index] == 0:
		_fine[index] = 1
		_pending.append(index)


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
	var before: int = _seen_count
	for y: int in range(maxi(floori(center.y - cells), 0), mini(ceili(center.y + cells), _grid.y)):
		var width: float = sqrt(maxf(cells * cells - (y + 0.5 - center.y) * (y + 0.5 - center.y), 0.0))
		for x: int in range(maxi(ceili(center.x - width), 0), mini(ceili(center.x + width), _grid.x)):
			if _seen[y * _grid.x + x] == 0:
				_seen[y * _grid.x + x] = 1
				_seen_count += 1
				_uncover(Vector2i(x, y))
	if _seen_count != before:
		seen_texture.update(_draw_seen())
		version += 1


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
	# El terreno también puede ser otro: se vuelve a afinar todo.
	_fine.fill(0)
	_pending.clear()
	_next = 0
	_compose()


func _process(delta: float) -> void:
	if texture == null or session.is_opening():
		return
	_look_wait -= delta
	if _look_wait <= 0.0 and not get_tree().paused:
		_look_wait = LOOK_SECONDS
		_look_around()
	if is_complete:
		if _next < _pending.size():
			_refine(OPEN_MS if session.expedition_map.visible else PLAY_MS)
		elif Engine.get_process_frames() % REFRESH_FRAMES == 0:
			_sweep()
		if _dirty and Engine.get_process_frames() % SHOW_FRAMES == 0:
			_show()
		return
	for i: int in FIRST_ROWS:
		if not is_complete:
			_draw_row()


## Afina casillas hasta gastar el tiempo.
func _refine(budget_ms: float) -> void:
	var end: int = Time.get_ticks_usec() + roundi(budget_ms * 1000.0)
	while _next < _pending.size() and Time.get_ticks_usec() < end:
		_draw_cell(_pending[_next])
		_next += 1
	if _next >= _pending.size():
		_pending.clear()
		_next = 0


## Repasa una casilla: unas veces de las de alrededor y otras de cualquier sitio visto.
func _sweep() -> void:
	_swept += 1
	if _swept % 2 == 0:
		var body: Node3D = session.player if session.is_on_foot() else session.vehicle
		var side: int = NEAR_CELLS * 2 + 1
		var place: int = (_swept >> 1) % (side * side)
		var cell := Vector2i(((Vector2(body.global_position.x, body.global_position.z) - area.position) / CELL_M).floor()) \
				+ Vector2i(place % side - NEAR_CELLS, place / side - NEAR_CELLS)
		if Rect2i(Vector2i.ZERO, _grid).has_point(cell) and _seen[cell.y * _grid.x + cell.x] != 0:
			_draw_cell(cell.y * _grid.x + cell.x)
		return
	_row = _seen.find(1, _row + 1)
	if _row >= 0:
		_draw_cell(_row)
	var standing: int = 0
	if _swept % 121 == 1:
		for obstacle: Obstacle in session.terrain.obstacles.obstacles:
			standing += 1 if obstacle.state == Obstacle.State.INTACT else 0
		if standing != _standing:
			_standing = standing
			version += 1


func _draw_cell(index: int) -> void:
	var from := Vector2i(index % _grid.x, index / _grid.x) * CELL_PX
	var changed: bool = false
	for y: int in CELL_PX:
		for x: int in CELL_PX:
			var at := Vector2i(from.x + x, from.y + y)
			var before: Color = _image.get_pixelv(at)
			_image.set_pixelv(at, _get_color(area.position + (Vector2(at) + Vector2(0.5, 0.5)) / DETAIL).lerp(Paper.SHEET, PAPER_SHARE))
			changed = changed or _image.get_pixelv(at) != before
	if changed:
		_dirty = true


## Lo dibuja entero de una vez, por ejemplo al abrir el mapa.
func finish() -> void:
	while texture != null and not is_complete:
		_draw_row()
	if texture != null:
		_look_around()
		_show()


func _show() -> void:
	_dirty = false
	texture.update(_image)


func _draw_row() -> void:
	var z: float = area.position.y + _row + 0.5
	for x: int in _rough.get_width():
		_rough.set_pixel(x, _row, _get_color(Vector2(area.position.x + x + 0.5, z)).lerp(Paper.SHEET, PAPER_SHARE))
	_row += 1
	if _row >= roundi(area.size.y):
		_row = 0
		is_complete = true
		_image = _rough
		_rough = null
		_image.resize(texture.get_width(), texture.get_height(), Image.INTERPOLATE_CUBIC)
		_show()


func _get_color(point: Vector2) -> Color:
	var surface: SurfaceSample = session.terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y))
	if surface == null or surface.material == null:
		return LAWN.darkened(0.25)
	if surface.water_depth > SHORE_M:
		return WATER
	var color: Color = surface.material.surface_color.lerp(Color(0.24, 0.16, 0.1), surface.moisture * 0.6 * absf(surface.material.moisture_sensitivity))
	var service: TerrainService = session.terrain.service
	color = color.lerp(LAWN, 0.85 * service.get_grass(Vector2i(service.world_to_grid(point).round())))
	color = color.lerp(Color.WHITE, surface.snow * 0.8)
	color *= lerpf(0.62, 1.12, clampf(surface.normal.dot(LIGHT_WAY.normalized()) * 1.25, 0.0, 1.0))
	return color.lerp(WATER, smoothstep(0.0, SHORE_M, surface.water_depth))


## Punto del mundo en la imagen, de 0 a 1.
func to_share(point: Vector2) -> Vector2:
	return (point - area.position) / area.size
