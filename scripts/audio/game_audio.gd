class_name GameAudio
extends Node
## Todo el sonido de una partida. Escucha a la sesión, que es su nodo padre: si se quita,
## el juego funciona igual.

## Tras recolocar el mundo no suenan golpes durante este tiempo.
const SETTLE_SECONDS: float = 0.2
## Lo que baja lo demás cuando hay un golpe fuerte, y durante cuánto.
const DUCK_DB: float = 4.0
const DUCK_SECONDS: float = 0.3

var session: SpikeSession
var board := SoundBoard.new()
var vehicle := VehicleAudio.new()
var ground := GroundAudio.new()
var tools := ToolAudio.new()
var footsteps := FootstepAudio.new()
var wood := WoodAudio.new()
var ambience := AmbienceAudio.new()
var interface := InterfaceAudio.new()
## Lo que ha costado el último paso, en milisegundos.
var last_ms: float = 0.0

var _modules: Array[AudioModule] = []
var _settling: float = SETTLE_SECONDS
var _duck: float = 0.0


func _ready() -> void:
	session = get_parent() as SpikeSession
	if not session.is_node_ready():
		await session.ready
	AudioSettings.load_saved()
	add_child(board)
	_modules = [vehicle, ground, tools, footsteps, wood, ambience]
	for module: AudioModule in _modules + ([interface] as Array[AudioModule]):
		module.name = (module.get_script() as Script).get_global_name()
		add_child(module)
		module.setup(self)
	session.world_restored.connect(_resync)
	_resync()


## El mundo se acaba de recolocar: los movimientos que se vean no son golpes.
func is_settling() -> bool:
	return _settling > 0.0


func duck() -> void:
	_duck = DUCK_SECONDS


## Parte del volumen normal que tienen ahora el motor y el ambiente.
func get_duck_gain() -> float:
	return db_to_linear(-DUCK_DB) if _duck > 0.0 else 1.0


func count_voices() -> int:
	var total: int = board.count_playing() + interface.count_playing()
	for module: AudioModule in _modules:
		for child: Node in module.get_children():
			if child is SoundLoop and (child as SoundLoop).playing:
				total += 1
	return total


func _resync() -> void:
	_settling = SETTLE_SECONDS
	for module: AudioModule in _modules:
		module.resync()
	interface.resync()


func _physics_process(delta: float) -> void:
	if _modules.is_empty():
		return
	var start: int = Time.get_ticks_usec()
	_settling = maxf(_settling - delta, 0.0)
	_duck = maxf(_duck - delta, 0.0)
	for module: AudioModule in _modules:
		module.update(delta)
	last_ms = (Time.get_ticks_usec() - start) / 1000.0
