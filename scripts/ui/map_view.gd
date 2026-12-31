class_name MapView
extends Control
## Dibuja la imagen de la región con los sitios, el vehículo, el personaje y la marca. Sirve
## para el mapa grande y para el minimapa.

const PLACE_PX: float = 6.0
const LABEL_PX: int = 15

@export var map: RegionMap

## Punto del mundo que queda en el centro, y píxeles por metro.
var center := Vector2.ZERO
var zoom: float = 3.0
## Radianes que se gira el mapa. En el minimapa, lo que haga falta para mirar hacia arriba.
var turn: float = 0.0
var show_names: bool = true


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
	if not show_names:
		draw_rect(Rect2(Vector2.ZERO, size), Paper.SHEET.darkened(0.15))
	draw_set_transform(size * 0.5, turn, Vector2.ONE * zoom)
	draw_texture_rect(map.texture, Rect2(map.area.position - center, map.area.size), false)
	draw_set_transform(Vector2.ZERO)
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


func _draw_dot(at: Vector2, color: Color, text: String) -> void:
	if not Rect2(Vector2.ZERO, size).grow(-4.0).has_point(at):
		return
	draw_circle(at, PLACE_PX + 2.0, HudStyle.DARK, true, -1.0, true)
	draw_circle(at, PLACE_PX, color, true, -1.0, true)
	if show_names and not text.is_empty():
		var font: Font = get_theme_default_font()
		var from: Vector2 = at + Vector2(PLACE_PX + 6.0, 5.0)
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
