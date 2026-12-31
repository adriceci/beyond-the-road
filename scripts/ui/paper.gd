class_name Paper
extends RefCounted
## Aspecto de las hojas de pedido: papel, borde arrancado, chincheta, tinta y botones.

const SHEET := Color(0.93, 0.89, 0.78)
const PIN := Color(0.8, 0.2, 0.13)
const TOOTH_PX: float = 12.0
const TEAR_PX: float = 9.0


## Dibuja una hoja con su sombra. Los bordes de arriba y de abajo pueden estar arrancados.
static func draw_sheet(item: CanvasItem, size: Vector2, torn_top: bool, torn_bottom: bool) -> void:
	var shape: PackedVector2Array = _get_edge(size.x, 0.0, torn_top)
	var bottom: PackedVector2Array = _get_edge(size.x, size.y - TEAR_PX if torn_bottom else size.y, torn_bottom)
	bottom.reverse()
	shape.append_array(bottom)
	var shadow := PackedVector2Array()
	for point: Vector2 in shape:
		shadow.append(point + Vector2(4.0, 6.0))
	item.draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.35))
	item.draw_colored_polygon(shape, SHEET)


static func draw_pin(item: CanvasItem, at: Vector2) -> void:
	item.draw_circle(at + Vector2(3.0, 5.0), 9.0, Color(0.0, 0.0, 0.0, 0.35), true, -1.0, true)
	item.draw_circle(at, 9.0, PIN, true, -1.0, true)
	item.draw_circle(at - Vector2(3.0, 3.0), 3.0, Color(1.0, 1.0, 1.0, 0.55), true, -1.0, true)


static func make_label(text: String, variation: StringName = &"", alpha: float = 1.0) -> Label:
	var label: Label = HudStyle.make_label(text, variation)
	label.add_theme_color_override("font_color", Color(HudStyle.DARK, alpha))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## Botón para poner sobre el papel. Marcado se ve en tinta sólida.
static func make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 21)
	for state: StringName in [&"normal", &"hover", &"focus", &"pressed", &"hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(HudStyle.DARK, 0.12) if state == &"normal" else HudStyle.DARK
		style.set_corner_radius_all(5)
		style.content_margin_left = 16.0
		style.content_margin_right = 16.0
		style.content_margin_top = 9.0
		style.content_margin_bottom = 9.0
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", HudStyle.DARK)
	button.add_theme_color_override("font_disabled_color", Color(HudStyle.DARK, 0.6))
	for color: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(color, SHEET)
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	return button


## Borde de izquierda a derecha, recto o con dientes. Siempre sale el mismo.
static func _get_edge(width: float, y: float, torn: bool) -> PackedVector2Array:
	var edge := PackedVector2Array()
	var count: int = ceili(width / TOOTH_PX) if torn else 1
	for i: int in count + 1:
		edge.append(Vector2(width * i / count, y + (TEAR_PX * fposmod(sin(i * 12.9898) * 43758.5, 1.0) if torn else 0.0)))
	return edge
