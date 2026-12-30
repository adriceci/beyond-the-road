class_name LoadRow
extends VBoxContainer
## Carga de un contenedor: nombre, kilos y una barra con el color de cada material.

const BAR_HEIGHT: float = 12.0
const GAP: float = 2.0

var inventory: MaterialInventory

var _palette: MaterialPalette
var _amount: Label
var _bar: Control
var _legend: HBoxContainer


func _init(title: String, source: MaterialInventory, palette: MaterialPalette) -> void:
	inventory = source
	_palette = palette
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label: Label = HudStyle.make_label(title, &"Strong")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	_amount = HudStyle.make_label("")
	top.add_child(_amount)
	add_child(top)
	_bar = Control.new()
	_bar.custom_minimum_size.y = BAR_HEIGHT
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_legend = HBoxContainer.new()
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend.add_theme_constant_override("separation", 6)
	add_child(_legend)
	inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_amount.text = "%.0f / %.0f kg" % [inventory.get_total_mass(), inventory.capacity_kg]
	HudStyle.clear(_legend)
	for id: int in _get_ids():
		var material_info: MaterialDefinition = _palette.find(id)
		var swatch := ColorRect.new()
		swatch.color = material_info.ui_color
		swatch.custom_minimum_size = Vector2(11.0, 11.0)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_legend.add_child(swatch)
		var text: Label = HudStyle.make_label("%s %.0f kg" % [
				material_info.display_name, inventory.get_mass(id)], &"Small")
		_legend.add_child(text)
	_bar.queue_redraw()


## Siempre en el mismo orden, para que los colores no salten de sitio.
func _get_ids() -> Array[int]:
	var ids: Array[int] = inventory.get_material_ids()
	ids.sort()
	return ids


func _draw_bar() -> void:
	_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color(HudStyle.LIGHT, 0.18))
	var x: float = 0.0
	for id: int in _get_ids():
		var width: float = _bar.size.x * inventory.get_mass(id) / inventory.capacity_kg
		_bar.draw_rect(Rect2(x, 0.0, maxf(width - GAP, 1.0), _bar.size.y), _palette.find(id).ui_color)
		x += width
