class_name GroundPanel
extends PanelContainer
## Lo que se sabe del suelo señalado: de qué es, si aguantará el vehículo y por qué.

const BAR := Vector2(110.0, 8.0)
## Cada cuánto se vuelve a mirar, en segundos.
const REFRESH_SECONDS: float = 0.15

var verdict: String = ""

var _title: Label
var _verdict: Label
var _below: Label
var _values: Dictionary[String, float] = {"Humedad": 0.0, "Compactación": 0.0, "Resistencia": 0.0}
var _bars: Dictionary[String, Control] = {}
var _wait: float = 0.0


func _ready() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 5)
	add_child(box)
	_title = HudStyle.make_label("", &"Strong")
	box.add_child(_title)
	_verdict = HudStyle.make_label("")
	box.add_child(_verdict)
	for title: String in _values:
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label: Label = HudStyle.make_label(title, &"Small")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var bar := Control.new()
		bar.custom_minimum_size = BAR
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw.connect(_draw_bar.bind(title))
		line.add_child(bar)
		_bars[title] = bar
		box.add_child(line)
	_below = HudStyle.make_label("", &"Small")
	box.add_child(_below)


func show_point(terrain: TerrainWorld, tools: ToolController) -> void:
	_wait -= get_process_delta_time()
	if _wait > 0.0:
		return
	_wait = REFRESH_SECONDS
	var surface: SurfaceSample = terrain.service.get_surface_sample(tools.target)
	if surface == null or surface.material == null:
		return
	_title.text = "%s%s" % [surface.material.display_name, " · nieve encima" if surface.snow > 0.3
			else (" · helado" if surface.frost * surface.moisture > 0.3 else "")]
	verdict = describe(surface)
	_verdict.text = verdict
	_verdict.add_theme_color_override("font_color", HudStyle.GOOD if RoadCheck.is_firm(surface)
			else (HudStyle.DANGER if surface.support_kpa < RoadCheck.VEHICLE_KPA * 0.5 else HudStyle.WARNING))
	_values["Humedad"] = surface.moisture
	_values["Compactación"] = surface.compaction
	# La mitad de la barra es lo que pide el vehículo vacío.
	_values["Resistencia"] = clampf(surface.support_kpa / RoadCheck.VEHICLE_KPA * 0.5, 0.0, 1.0)
	for bar: Control in _bars.values():
		bar.queue_redraw()
	var lines := PackedStringArray()
	if surface.water_depth > 0.0:
		lines.append("Agua: %.0f cm" % (surface.water_depth * 100.0))
	if surface.loose_depth > 0.005:
		lines.append("Suelto: %.0f cm por encima" % maxf(surface.loose_depth * 100.0, 1.0))
	if tools.get_dig_factor(tools.target) > 1.2:
		lines.append("Muy duro para la pala: aflójalo con el pico")
	_below.text = "\n".join(lines)
	_below.visible = not lines.is_empty()


## Lo que pasaría al pisarlo con el vehículo vacío, y qué se puede hacer.
static func describe(surface: SurfaceSample) -> String:
	if surface.water_depth > RoadCheck.MAX_WATER_M:
		return "Encharcado: rellena o abre un canal"
	if RoadCheck.is_firm(surface):
		return "Firme: aguanta el vehículo"
	if surface.moisture > 0.45:
		return "Barro: se hunde. Echa grava"
	return "Blando: se hunde. Compáctalo"


func _draw_bar(title: String) -> void:
	var bar: Control = _bars[title]
	bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(HudStyle.LIGHT, 0.18))
	bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * _values[title], bar.size.y)), HudStyle.LIGHT)
	if title == "Resistencia":
		bar.draw_rect(Rect2(bar.size.x * 0.5 - 1.0, -2.0, 2.0, bar.size.y + 4.0), HudStyle.WARNING)
