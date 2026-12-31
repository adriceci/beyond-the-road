class_name GameStart
extends Node
## Primera escena del juego. Prepara el mundo con la pantalla de carga delante y después
## le deja el sitio. También se usa para pasar de una región a otra.

## Terminado: session ya es la escena actual y se ve.
signal started(session: SpikeSession)

const SCENE_PATH: String = "res://scenes/main/main.tscn"

## Región en la que se empieza.
@export var world_id: String = RegionCatalog.FIRST

## Enseñar antes la pantalla de inicio. Sin ella se empieza una partida nueva.
@export var asks: bool = true

## Hueco de la partida, si ya se sabe, y si hay que abrirla.
var slot: String = ""
var opens: bool = false
## Al viajar: la partida de la región que se deja, y su hueco.
var luggage: Dictionary = {}
var saves := SaveGameService.new()
var autosaves: bool = true

var _session: SpikeSession

@onready var _loading: LoadingScreen = $LoadingScreen


## Quita la sesión actual y prepara otra región. Devuelve quien lo hace, que avisa al terminar.
static func replace(session: SpikeSession, target: String, slot_name: String, state: Dictionary) -> GameStart:
	var start: GameStart = (load(SCENE_PATH) as PackedScene).instantiate()
	start.asks = false
	start.world_id = target
	start.slot = slot_name
	start.opens = state.is_empty()
	start.luggage = state
	start.saves = session.saves
	start.autosaves = session.autosave_enabled
	var tree: SceneTree = session.get_tree()
	tree.paused = false
	if tree.current_scene == session:
		tree.current_scene = null
	session.get_parent().remove_child(session)
	session.queue_free()
	tree.root.add_child(start)
	return start


func _ready() -> void:
	GameSettings.load_saved()
	AudioSettings.load_saved()
	InputSetup.install()
	GameSettings.apply_window(get_tree().root)
	if asks:
		var title := TitleScreen.new()
		title.saves = saves
		add_child(title)
		var choice: Array = await title.chosen
		slot = choice[0]
		opens = not choice[1]
		if opens:
			world_id = SaveSlots.get_region(saves, slot)
			if world_id.is_empty():
				world_id = RegionCatalog.FIRST
		title.queue_free()
	_loading.open("Viajando: %s" % RegionCatalog.get_region_name(world_id) if not luggage.is_empty()
			else "Preparando: %s" % RegionCatalog.get_region_name(world_id))
	# Que la pantalla se vea antes de empezar a trabajar.
	await get_tree().process_frame
	await get_tree().process_frame
	_session = (load(RegionCatalog.LIST[world_id]["scene"]) as PackedScene).instantiate()
	await (_session.get_node("Terrain") as TerrainWorld).build_ahead(get_tree(), _loading.report)
	var session: SpikeSession = _session
	_session = null
	session.saves = saves
	session.autosave_enabled = autosaves and luggage.is_empty()
	get_tree().root.add_child(session)
	session.weather.running = true
	if get_tree().current_scene == self or get_tree().current_scene == null:
		get_tree().current_scene = session
	if slot in SaveSlots.MANUAL:
		session.save_slot = slot
	if not luggage.is_empty():
		await session.arrive(luggage, _loading.report)
		luggage = {}
		session.autosave_enabled = autosaves
		session.autosave()
	elif opens and not slot.is_empty():
		await session.open_game(slot)
		if not is_instance_valid(session) or not session.is_inside_tree():
			# Era de otra región: ya la está preparando otro.
			queue_free()
			return
	await _loading.close()
	started.emit(session)
	queue_free()


## Al cerrar el juego a media carga, hay que esperar a los hilos antes de liberar el mundo.
func _exit_tree() -> void:
	if _session != null:
		(_session.get_node("Terrain") as TerrainWorld).finish_work()
		_session.free()
