class_name Telltale
extends Control
## Testigo del cuadro de mandos: un icono que se enciende con el color del aviso. Apagado se
## adivina, como en un coche. Debajo puede llevar una barra con lo que le queda a la pieza.

const ICON_PX: float = 28.0
const BAR_PX := Vector2(28.0, 4.0)
const BAR_GAP: float = 2.0
const OFF_ALPHA: float = 0.2
## Un aviso nuevo parpadea este tiempo, para que se note sin leer nada.
const BLINK_SECONDS: float = 2.4
const BLINK_HZ: float = 2.5

var icon: Texture2D
var blinks: bool = false

var _color: Color = Color.TRANSPARENT
var _bars: PackedFloat32Array = []
var _bar_colors: PackedColorArray = []
var _blink_left: float = 0.0


func _init(texture: Texture2D, blink_when_new: bool = false, has_bar: bool = false) -> void:
	icon = texture
	blinks = blink_when_new
	custom_minimum_size = Vector2(ICON_PX, ICON_PX + (BAR_PX.y + 3.0 if has_bar else 0.0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func light(color: Color) -> void:
	if color == _color:
		return
	_color = color
	if blinks:
		_blink_left = BLINK_SECONDS
		set_process(true)
	queue_redraw()


func turn_off() -> void:
	_color = Color.TRANSPARENT
	_blink_left = 0.0
	queue_redraw()


func is_lit() -> bool:
	return _color.a > 0.0


func get_color() -> Color:
	return _color


## Cada valor va de 0 a 1 y se ve en su propio tramo de la barra.
func set_bars(values: PackedFloat32Array, colors: PackedColorArray) -> void:
	_bars = values
	_bar_colors = colors
	queue_redraw()


func _process(delta: float) -> void:
	_blink_left -= delta
	set_process(_blink_left > 0.0)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(0.0, 0.0, ICON_PX, ICON_PX)
	var dark_phase: bool = _blink_left > 0.0 and fmod(_blink_left * BLINK_HZ, 1.0) > 0.5
	draw_texture_rect(icon, box, false,
			_color if is_lit() and not dark_phase else Color(HudStyle.LIGHT, OFF_ALPHA))
	var width: float = (BAR_PX.x - BAR_GAP * (_bars.size() - 1)) / maxi(_bars.size(), 1)
	for i: int in _bars.size():
		var place := Vector2(i * (width + BAR_GAP), ICON_PX + 3.0)
		draw_rect(Rect2(place, Vector2(width, BAR_PX.y)), Color(_bar_colors[i], 0.25))
		if _bars[i] > 0.0:
			draw_rect(Rect2(place, Vector2(maxf(width * _bars[i], 1.0), BAR_PX.y)), _bar_colors[i])
