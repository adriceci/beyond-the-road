class_name SoundLoop
extends AudioStreamPlayer3D
## Sonido continuo cuyo volumen sigue a un dato del juego. En silencio no gasta nada.

## Rapidez con la que sigue al dato.
const SMOOTHING: float = 14.0
## Los bucles se graban más flojos que los golpes para que no saturen.
const GAIN_DB: float = 9.0
const SILENCE: float = 0.004

## Volumen con nivel 1.
var full_db: float = 0.0
## Nivel actual, de 0 a 1.
var level: float = 0.0

var _sound: StringName


static func create(sound: StringName, channel: StringName, level_db: float, placed: bool = true) -> SoundLoop:
	var result := SoundLoop.new()
	SoundBoard.setup_player(result)
	result._sound = sound
	result.name = String(sound).to_pascal_case()
	result.bus = channel
	result.full_db = level_db + GAIN_DB
	if not placed:
		result.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		result.panning_strength = 0.0
	return result


## Se llama en cada paso con el nivel deseado, de 0 a 1.
func follow(wanted: float, delta: float, pitch: float = 1.0) -> void:
	level = lerpf(level, wanted, 1.0 - exp(-SMOOTHING * delta))
	if level < SILENCE and wanted <= 0.0:
		level = 0.0
		if playing:
			stop()
		return
	volume_db = full_db + linear_to_db(maxf(level, 0.001))
	max_db = volume_db
	pitch_scale = maxf(pitch, 0.05)
	if not playing:
		if stream == null:
			stream = SoundBank.pick(_sound)
		if stream != null:
			play(absf(SoundBank.vary(stream.get_length() * 0.9)))


func silence() -> void:
	level = 0.0
	stop()
