@abstract class_name AudioModule
extends Node
## Parte del audio. Mira el juego en cada paso y no lo cambia nunca.

var audio: GameAudio
var session: SpikeSession
var board: SoundBoard


func setup(owner_audio: GameAudio) -> void:
	audio = owner_audio
	session = audio.session
	board = audio.board
	_prepare()


## Crea los bucles y conecta los avisos.
@abstract func _prepare() -> void


@abstract func update(delta: float) -> void


## El mundo ha cambiado de golpe: lo que hay ahora es el nuevo punto de partida.
func resync() -> void:
	pass


func add_loop(sound: StringName, bus: StringName, level_db: float, placed: bool = true) -> SoundLoop:
	var result: SoundLoop = SoundLoop.create(sound, bus, level_db, placed)
	add_child(result)
	return result
