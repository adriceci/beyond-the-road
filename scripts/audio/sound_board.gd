class_name SoundBoard
extends Node
## Hace sonar los sonidos cortos con un número fijo de reproductores. Si están todos
## ocupados, corta el que lleva más tiempo sonando.

## A menos de esta distancia no suena más fuerte; más lejos se va apagando.
const NEAR_M: float = 6.0
## Sube todo por igual. El limitador del canal principal evita que sature.
const GAIN_DB: float = 4.0
const PITCH_CHANGE: float = 0.06
const VOLUME_CHANGE_DB: float = 2.0
const FADE_SECONDS: float = 0.05
const LOG_SIZE: int = 400

@export var voices: int = 12

## Últimos sonidos, para las pruebas y para depurar.
var played: Array[StringName] = []

var _players: Array[AudioStreamPlayer3D] = []
var _next: int = 0
var _fading: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	for i: int in voices:
		var player := AudioStreamPlayer3D.new()
		setup_player(player)
		add_child(player)
		_players.append(player)


static func setup_player(player: AudioStreamPlayer3D) -> void:
	player.unit_size = NEAR_M
	player.panning_strength = 0.7
	player.attenuation_filter_cutoff_hz = 20500.0


## Suena en un punto o, si no es finito, sin posición. level_db es el volumen a menos de
## NEAR_M metros. Devuelve el reproductor, o null si el sonido no existe.
func play(sound: StringName, bus: StringName, level_db: float, at: Vector3 = Vector3.INF,
		pitch: float = 1.0) -> AudioStreamPlayer3D:
	var stream: AudioStream = null if sound == &"" else SoundBank.pick(sound)
	if stream == null:
		return null
	played.append(sound)
	if played.size() > LOG_SIZE:
		played = played.slice(LOG_SIZE / 2)
	var player: AudioStreamPlayer3D = _find_free()
	_fading.erase(player)
	player.stream = stream
	player.bus = bus
	player.volume_db = level_db + GAIN_DB + SoundBank.vary(VOLUME_CHANGE_DB)
	player.max_db = player.volume_db
	player.pitch_scale = pitch * (1.0 + SoundBank.vary(PITCH_CHANGE))
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE if at.is_finite() \
			else AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.panning_strength = 0.7 if at.is_finite() else 0.0
	player.position = at if at.is_finite() else Vector3.ZERO
	player.play()
	return player


## Lo apaga en FADE_SECONDS.
func fade_out(player: AudioStreamPlayer3D) -> void:
	if player != null and player.playing and not _fading.has(player):
		_fading.append(player)


func count_playing() -> int:
	return _players.filter(func(player: AudioStreamPlayer3D) -> bool: return player.playing).size()


func _find_free() -> AudioStreamPlayer3D:
	for i: int in voices:
		_next = (_next + 1) % voices
		if not _players[_next].playing:
			return _players[_next]
	_next = (_next + 1) % voices
	return _players[_next]


func _process(delta: float) -> void:
	for i: int in range(_fading.size() - 1, -1, -1):
		var player: AudioStreamPlayer3D = _fading[i]
		player.volume_db -= 50.0 * delta / FADE_SECONDS
		if player.volume_db < -60.0 or not player.playing:
			player.stop()
			_fading.remove_at(i)
