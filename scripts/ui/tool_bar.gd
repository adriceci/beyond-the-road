class_name ToolBar
extends HBoxContainer
## Barra de herramientas: un hueco por cada número del teclado. Los que no tienen
## herramienta se ven vacíos.

const SLOT_PX: float = 52.0
const ICON_PX: float = 32.0
## Las que están en el vehículo se ven apagadas.
const STOWED_ALPHA: float = 0.3

var _selected: StyleBoxFlat = _make_box(HudStyle.LIGHT)
var _filled: StyleBoxFlat = _make_box(Color.TRANSPARENT)
var _empty: StyleBoxFlat = _make_box(Color.TRANSPARENT, Color(HudStyle.LIGHT, 0.22))
var _slots: Array[Panel] = []
var _numbers: Array[Label] = []
var _icons: Array[TextureRect] = []


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	for i: int in ToolController.SLOT_COUNT:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number: Label = HudStyle.make_label(str(i + 1), &"Small")
		number.position = Vector2(5.0, 1.0)
		slot.add_child(number)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.position = Vector2(13.0, 15.0)
		icon.size = Vector2(ICON_PX, ICON_PX)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		add_child(slot)
		_slots.append(slot)
		_numbers.append(number)
		_icons.append(icon)


func show_tools(tools: ToolController) -> void:
	for i: int in _slots.size():
		var tool: ToolDefinition = tools.get_tool(i)
		var is_current: bool = tool != null and tool == tools.current
		var color: Color = HudStyle.DARK if is_current else HudStyle.LIGHT
		_slots[i].add_theme_stylebox_override("panel",
				_empty if tool == null else (_selected if is_current else _filled))
		_numbers[i].add_theme_color_override("font_color", Color(color, 0.5 if tool == null else 1.0))
		_icons[i].texture = tool.icon if tool != null else null
		_icons[i].modulate = Color(color, STOWED_ALPHA) if tools.toolbox.is_stowed(tool) else color


static func _make_box(color: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(5)
	if border.a > 0.0:
		box.set_border_width_all(2)
		box.border_color = border
	return box
