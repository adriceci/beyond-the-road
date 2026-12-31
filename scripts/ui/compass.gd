class_name Compass
extends Control
## Brújula en lo alto de la pantalla, con los sitios de la región, la marca del mapa y, debajo,
## la hora, el tiempo que hace y la temperatura.

## Ángulo que abarca de lado a lado.
const SPAN: float = deg_to_rad(150.0)
const LETTERS: Array[String] = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
const TICK_DEGREES: int = 15

## Hacia dónde se mira, en radianes: 0 es el norte (-Z) y crece hacia el este.
var heading: float = 0.0
## Rumbo y color de cada marca.
var marks: Array[Vector2] = []

var _colors: Array[Color] = []
var _text: Label


func _ready() -> void:
	_text = HudStyle.make_label("", &"Outlined")
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.position.y = 26.0
	_text.size.x = size.x
	add_child(_text)


func show_view(session: SpikeSession, marker: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward: Vector3 = -camera.global_basis.z
	heading = get_bearing(Vector2(forward.x, forward.z))
	marks.clear()
	_colors.clear()
	var here := Vector2(camera.global_position.x, camera.global_position.z)
	var destination: Place = session.get_destination()
	for place: Place in session.places:
		var at := Vector2(place.zone.global_position.x, place.zone.global_position.z)
		_add_mark(at - here, HudStyle.WARNING if place == destination else HudStyle.LIGHT)
	if marker.is_finite():
		_add_mark(marker - here, HudStyle.INFO)
	_text.text = "%s · %s · %.0f °C" % [session.weather.get_clock(), Weather.NAMES[session.weather.sky], session.weather.temperature]
	queue_redraw()


## Rumbo de una dirección del mundo: X es el este y Z, el sur.
static func get_bearing(way: Vector2) -> float:
	return fposmod(atan2(way.x, -way.y), TAU)


func _add_mark(offset: Vector2, color: Color) -> void:
	marks.append(Vector2(get_bearing(offset), offset.length()))
	_colors.append(color)


## Dónde cae un rumbo a lo ancho, o NAN si no se ve.
func get_x(bearing: float) -> float:
	var away: float = wrapf(bearing - heading, -PI, PI)
	return NAN if absf(away) > SPAN * 0.5 else size.x * (0.5 + away / SPAN)


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for degrees: int in range(0, 360, TICK_DEGREES):
		var x: float = get_x(deg_to_rad(degrees))
		if is_nan(x):
			continue
		var fade: float = 1.0 - pow(absf(x / size.x * 2.0 - 1.0), 3.0)
		if degrees % 45 == 0:
			var text: String = LETTERS[floori(degrees / 45.0)]
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var at := Vector2(x - width * 0.5, 14.0)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(HudStyle.DARK, 0.75 * fade))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(HudStyle.LIGHT, fade))
		else:
			draw_line(Vector2(x, 5.0), Vector2(x, 12.0), Color(HudStyle.DARK, 0.6 * fade), 4.0)
			draw_line(Vector2(x, 5.0), Vector2(x, 12.0), Color(HudStyle.LIGHT, 0.8 * fade), 2.0)
	draw_line(Vector2(0.0, 19.0), Vector2(size.x, 19.0), Color(HudStyle.DARK, 0.5), 3.0)
	draw_line(Vector2(0.0, 19.0), Vector2(size.x, 19.0), Color(HudStyle.LIGHT, 0.7), 1.0)
	for i: int in marks.size():
		var x: float = get_x(marks[i].x)
		if not is_nan(x):
			var shape := PackedVector2Array([Vector2(x, 17.0), Vector2(x + 6.0, 25.0), Vector2(x - 6.0, 25.0)])
			draw_colored_polygon(shape, _colors[i])
			shape.append(shape[0])
			draw_polyline(shape, HudStyle.DARK, 1.5, true)
