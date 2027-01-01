class_name WeatherRow
extends HBoxContainer
## Una hora con el tiempo que hace: «14:00», su dibujo, «(Nublado)» y los grados.

const ICON_PATH: String = "res://resources/ui/icons/weather_%s.svg"
const ICONS: Dictionary[int, String] = {
	Weather.Kind.CLEAR: "sun", Weather.Kind.CLOUDY: "cloud", Weather.Kind.RAIN: "rain",
	Weather.Kind.STORM: "storm", Weather.Kind.FOG: "fog",
}

var icon := TextureRect.new()

var _clock: Label
var _text: Label
var _drawn: String = ""


func _init(variation: StringName = &"", icon_px: float = 30.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 7)
	_clock = HudStyle.make_label("", variation)
	_text = HudStyle.make_label("", variation)
	icon.custom_minimum_size = Vector2(icon_px, icon_px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [_clock, icon, _text]:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(part)


## slot es lo que devuelve Weather.get_slots().
func show_slot(slot: Vector3) -> void:
	var kind: int = int(slot.y)
	var wet: bool = kind == Weather.Kind.RAIN or kind == Weather.Kind.STORM
	var snows: bool = wet and slot.z < Weather.SNOW_BELOW
	var night: bool = slot.x < Weather.SUNRISE or slot.x > Weather.SUNSET
	var drawing: String = "snow" if snows else "moon" if night and kind == Weather.Kind.CLEAR else ICONS[kind]
	_clock.text = Weather.format_hour(slot.x)
	_text.text = "(%s) %.0f °C" % ["Nieve" if snows else Weather.NAMES[kind], slot.z]
	if drawing != _drawn:
		_drawn = drawing
		icon.texture = load(ICON_PATH % drawing)


func get_text() -> String:
	return "%s %s" % [_clock.text, _text.text]
