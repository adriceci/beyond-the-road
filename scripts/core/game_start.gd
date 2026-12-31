class_name GameStart
extends Node
## Primera escena del juego. Prepara el mundo con la pantalla de carga delante y después
## le deja el sitio.

## Terminado: session ya es la escena actual y se ve.
signal started(session: SpikeSession)

@export_file("*.tscn") var world_path: String = "res://scenes/region/valley.tscn"

## Enseñar antes la pantalla de inicio. Sin ella se empieza una partida nueva.
@export var asks: bool = true

var _session: SpikeSession

@onready var _loading: LoadingScreen = $LoadingScreen


func _ready() -> void:
	GameSettings.load_saved()
	AudioSettings.load_saved()
	InputSetup.install()
	GameSettings.apply_window(get_tree().root)
	var slot: String = ""
	var is_new: bool = true
	if asks:
		var title := TitleScreen.new()
		add_child(title)
		var choice: Array = await title.chosen
		slot = choice[0]
		is_new = choice[1]
		title.queue_free()
	_loading.open("Preparando el valle")
	# Que la pantalla se vea antes de empezar a trabajar.
	await get_tree().process_frame
	await get_tree().process_frame
	_session = (load(world_path) as PackedScene).instantiate()
	await (_session.get_node("Terrain") as TerrainWorld).build_ahead(get_tree(), _loading.report)
	var session: SpikeSession = _session
	_session = null
	session.autosave_enabled = true
	get_tree().root.add_child(session)
	session.weather.running = true
	if get_tree().current_scene == self:
		get_tree().current_scene = session
	if not slot.is_empty():
		if slot in SaveSlots.MANUAL:
			session.save_slot = slot
		if not is_new:
			await session.open_game(slot)
	await _loading.close()
	started.emit(session)
	queue_free()


## Al cerrar el juego a media carga, hay que esperar a los hilos antes de liberar el mundo.
func _exit_tree() -> void:
	if _session != null:
		(_session.get_node("Terrain") as TerrainWorld).finish_work()
		_session.free()
