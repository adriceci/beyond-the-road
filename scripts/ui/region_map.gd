class_name RegionMap
extends Node
## Imagen de la región vista desde arriba, a un píxel por metro. Se dibuja por filas para no
## parar el juego y luego se repasa despacio, así que lo que se cava o se rellena acaba saliendo.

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
## Sitio marcado por el jugador, o infinito.
var marker := Vector2.INF
var is_complete: bool = false

var _image: Image
var _row: int = 0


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
	texture = ImageTexture.create_from_image(_image)


func _process(_delta: float) -> void:
	if texture == null or session.is_opening():
		return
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
		texture.update(_image)


func _draw_row() -> void:
	var z: float = area.position.y + _row + 0.5
	for x: int in _image.get_width():
		_image.set_pixel(x, _row, _get_color(Vector2(area.position.x + x + 0.5, z)))
	_row += 1
	if _row >= _image.get_height():
		_row = 0
		_draw_obstacles()
		is_complete = true
	if _row % 16 == 0:
		texture.update(_image)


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


## Punto del mundo en la imagen, de 0 a 1.
func to_share(point: Vector2) -> Vector2:
	return (point - area.position) / area.size
