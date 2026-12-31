class_name MapView
extends Control
## Dibuja la imagen de la región con los sitios, el vehículo, el personaje y la marca. Sirve
## para el mapa grande y para el minimapa.

const PLACE_PX: float = 6.0
const TREE: Texture2D = preload("res://resources/ui/icons/map_tree.svg")
const ROCK: Texture2D = preload("res://resources/ui/icons/map_rock.svg")
## Ancho en metros de un árbol de tamaño 1, y de una roca respecto a su radio.
const TREE_M: float = 2.1
const ROCK_SHARE: float = 2.6
const LABEL_PX: int = 15
const SHADER: Shader = preload("res://resources/materials/map_paper.gdshader")

@export var map: RegionMap

## Punto del mundo que queda en el centro, y píxeles por metro.
var center := Vector2.ZERO
var zoom: float = 3.0
## Radianes que se gira el mapa. En el minimapa, lo que haga falta para mirar hacia arriba.
var turn: float = 0.0
var show_names: bool = true

## El terreno, y dentro de él los árboles. Van aparte para no repetir miles de dibujos en cada
## fotograma: al mover el mapa solo cambia dónde está.
var _ground := Node2D.new()
var _woods := Node2D.new()
var _version: int = -1


func _ready() -> void:
	if not show_names:
		var paper := ColorRect.new()
		paper.color = Paper.SHEET.darkened(0.15)
		paper.show_behind_parent = true
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(paper)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_ground.material = ShaderMaterial.new()
	(_ground.material as ShaderMaterial).shader = SHADER
	_woods.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_woods.draw.connect(_draw_woods)
	_ground.add_child(_woods)


func to_screen(point: Vector2) -> Vector2:
	return size * 0.5 + (point - center).rotated(turn) * zoom


func to_world(at: Vector2) -> Vector2:
	return center + ((at - size * 0.5) / zoom).rotated(-turn)


## Centra la región y la hace caber.
func fit() -> void:
	center = map.area.get_center()
	var box: Vector2 = map.area.size if is_zero_approx(turn) else Vector2(map.area.size.y, map.area.size.x)
	zoom = minf(size.x / box.x, size.y / box.y) * 0.97


func _draw() -> void:
	if map == null or map.texture == null:
		return
	_ground.transform = Transform2D(turn, Vector2.ONE * zoom, 0.0, to_screen(Vector2.ZERO))
	if _version != map.version:
		_version = map.version
		_ground.queue_redraw()
		_woods.queue_redraw()
	var session: SpikeSession = map.session
	for contract: ContractDefinition in session.contracts.active:
		if contract.is_road_work() and not session.is_road_ready(contract):
			var stretch := PackedVector2Array()
			for row: PackedVector2Array in session.get_road_check(contract).rows:
				stretch.append(to_screen(row[row.size() >> 1]))
			draw_polyline(stretch, HudStyle.DARK, 8.0, true)
			draw_polyline(stretch, HudStyle.WARNING, 5.0, true)
		elif not contract.is_road_work() and not SiteWork.is_ready(contract, session):
			var spot: Vector3 = session.get_road_place(contract)
			_draw_dot(to_screen(Vector2(spot.x, spot.z)), HudStyle.WARNING, SiteWork.get_spot_name(contract, session))
	var destination: Place = session.get_destination()
	for place: Place in session.places:
		var at := Vector2(place.zone.global_position.x, place.zone.global_position.z)
		_draw_dot(to_screen(at), HudStyle.WARNING if place == destination else HudStyle.LIGHT, place.get_short_name())
	for mark: Vector3 in map.marks:
		_draw_dot(to_screen(Vector2(mark.x, mark.y)), RegionMap.MARK_COLORS[int(mark.z)], RegionMap.MARK_NAMES[int(mark.z)])
	if map.marker.is_finite():
		_draw_dot(to_screen(map.marker), RegionMap.MARK_COLORS[RegionMap.Mark.GOAL], "")
	if session.supplies.van != null:
		_draw_dot(to_screen(session.supplies.van.get_flat_position()), HudStyle.DANGER if session.supplies.van.state == SupplyVan.State.STUCK
				else HudStyle.GOOD, "Furgoneta")
	_draw_arrow(session.vehicle, HudStyle.DANGER, 10.0)
	if session.is_on_foot():
		_draw_arrow(session.player, HudStyle.LIGHT, 7.0, session.player.get_view_yaw())


## En metros del mundo.
func _draw_ground() -> void:
	if map == null or map.texture == null:
		return
	var paint := _ground.material as ShaderMaterial
	paint.set_shader_parameter("ground", map.texture)
	paint.set_shader_parameter("paper", map.paper)
	paint.set_shader_parameter("seen", map.seen_texture)
	_ground.draw_texture_rect(map.texture, map.area, false)


func _draw_woods() -> void:
	if map == null or map.texture == null:
		return
	for obstacle: Obstacle in map.session.terrain.obstacles.obstacles:
		if obstacle.state == Obstacle.State.INTACT and map.is_seen(obstacle.position):
			var side: float = TREE_M * obstacle.scale if obstacle.is_tree() else obstacle.radius * ROCK_SHARE
			_woods.draw_texture_rect(TREE if obstacle.is_tree() else ROCK,
					Rect2(obstacle.position - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)


func _draw_dot(at: Vector2, color: Color, text: String) -> void:
	if not Rect2(Vector2.ZERO, size).grow(-4.0).has_point(at):
		return
	draw_circle(at, PLACE_PX + 2.0, HudStyle.DARK, true, -1.0, true)
	draw_circle(at, PLACE_PX, color, true, -1.0, true)
	if show_names and not text.is_empty():
		var font: Font = get_theme_default_font()
		var from: Vector2 = at + Vector2(PLACE_PX + 6.0, 5.0)
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_PX).x
		if from.x + wide > size.x - 4.0:
			from.x = at.x - PLACE_PX - 6.0 - wide
		draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_PX, 6, HudStyle.DARK)
		draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_PX, HudStyle.LIGHT)


func _draw_arrow(body: Node3D, color: Color, length: float, yaw: float = NAN) -> void:
	var at: Vector2 = to_screen(Vector2(body.global_position.x, body.global_position.z))
	if not Rect2(Vector2.ZERO, size).has_point(at):
		return
	var way: Vector2 = Vector2.UP.rotated(turn - (body.global_rotation.y if is_nan(yaw) else yaw))
	var side: Vector2 = way.orthogonal() * length * 0.7
	var shape := PackedVector2Array([at + way * length, at - way * length * 0.8 + side, at - way * length * 0.35, at - way * length * 0.8 - side])
	draw_colored_polygon(shape, color)
	shape.append(shape[0])
	draw_polyline(shape, HudStyle.DARK, 2.0, true)
