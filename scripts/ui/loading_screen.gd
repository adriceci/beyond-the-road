class_name LoadingScreen
extends CanvasLayer
## Tapa el juego mientras se prepara el terreno y enseña cuánto falta.

const FADE_SECONDS: float = 0.35
## Frames que se dibujan tapados al terminar: en ellos se preparan los shaders.
const WARM_UP_FRAMES: int = 4

@onready var _screen: Control = %Screen
@onready var _text: Label = %Text
@onready var _bar: ProgressBar = %Bar


func open(text: String) -> void:
	_text.text = text
	_bar.value = 0.0
	_screen.modulate.a = 1.0
	visible = true


## part va de 0 a 1. La barra nunca retrocede.
func report(part: float) -> void:
	_bar.value = maxf(_bar.value, part)


func get_progress() -> float:
	return _bar.value


## Descubre el juego. Termina cuando ya no se ve.
func close() -> void:
	_bar.value = 1.0
	for i: int in WARM_UP_FRAMES:
		await get_tree().process_frame
	var fade: Tween = create_tween()
	fade.tween_property(_screen, "modulate:a", 0.0, FADE_SECONDS)
	await fade.finished
	visible = false
