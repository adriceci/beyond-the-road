class_name PerformanceTest
extends CanvasLayer
## Mide cuánto tarda en dibujarse lo que se está viendo con cada calidad y recomienda una. Se
## hace con el juego en pausa, así que se deja un margen para la física.

## Para ir a 60 imágenes por segundo.
const TARGET_MS: float = 1000.0 / 60.0
## Lo que gasta el juego al conducir y cavar y que aquí no se mide.
const RESERVE_MS: float = 3.5
const SETTLE_FRAMES: int = 20
const MEASURE_SECONDS: float = 1.6
## Se cuenta el fotograma peor de cada veinte, no la media: los tirones son lo que molesta.
const PERCENTILE: float = 0.95

## Lo que se mide en cada calidad, en segundos. Las pruebas lo acortan.
var seconds: float = MEASURE_SECONDS

var _label: Label


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 30
	var panel := PanelContainer.new()
	panel.theme = TitleScreen.THEME
	panel.position = Vector2(40.0, 40.0)
	_label = HudStyle.make_label("")
	panel.add_child(_label)
	add_child(panel)


## apply lleva las opciones a la imagen. Devuelve los milisegundos por imagen de cada calidad y
## deja las opciones como estaban.
func run(apply: Callable) -> Dictionary[int, float]:
	var result: Dictionary[int, float] = {}
	var before: Dictionary[String, Variant] = {}
	for key: String in ["quality", "scale", "vsync"]:
		before[key] = GameSettings.get_value(key)
	var limit: int = Engine.max_fps
	Engine.max_fps = 0
	GameSettings.set_value("scale", 1.0)
	GameSettings.set_value("vsync", false)
	for quality: int in [GameSettings.Quality.HIGH, GameSettings.Quality.MEDIUM, GameSettings.Quality.LOW]:
		GameSettings.set_value("quality", quality)
		GameSettings.apply_window(get_tree().root)
		apply.call()
		_label.text = "Midiendo la calidad %s…" % GameSettings.QUALITY_NAMES[quality].to_lower()
		result[quality] = await _measure()
	for key: String in before:
		GameSettings.set_value(key, before[key])
	Engine.max_fps = limit
	GameSettings.apply_window(get_tree().root)
	apply.call()
	return result


func _measure() -> float:
	for i: int in SETTLE_FRAMES:
		await get_tree().process_frame
	var times := PackedFloat32Array()
	var last: int = Time.get_ticks_usec()
	var end: int = last + roundi(seconds * 1.0e6)
	while last < end:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	return times[mini(floori(times.size() * PERCENTILE), times.size() - 1)]


## La mejor calidad que deja margen (x) y la resolución del dibujo (y), que solo baja si ni la
## calidad baja llega.
static func recommend(times: Dictionary[int, float]) -> Vector2:
	for quality: int in [GameSettings.Quality.HIGH, GameSettings.Quality.MEDIUM, GameSettings.Quality.LOW]:
		if times[quality] + RESERVE_MS <= TARGET_MS:
			return Vector2(quality, 1.0)
	# El coste va con el número de puntos, que es el cuadrado de la escala.
	var scale: float = sqrt((TARGET_MS - RESERVE_MS) / times[GameSettings.Quality.LOW])
	return Vector2(GameSettings.Quality.LOW, clampf(floorf(scale * 20.0) / 20.0, GameSettings.MIN_SCALE, 1.0))


static func describe(times: Dictionary[int, float]) -> String:
	var parts := PackedStringArray()
	for quality: int in times:
		parts.append("%s: %d" % [GameSettings.QUALITY_NAMES[quality], roundi(1000.0 / maxf(times[quality], 0.1))])
	return "Imágenes por segundo aquí, en los peores momentos. %s." % ", ".join(parts)
