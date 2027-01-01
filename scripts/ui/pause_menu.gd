class_name PauseMenu
extends CanvasLayer
## Menú de pausa. Detiene el juego mientras está abierto y avisa a la sesión de lo que se
## elige; no guarda ni carga por su cuenta.

signal save_requested
signal load_requested
## Con varios huecos, lo que se elige es uno de ellos.
signal slot_save_requested(slot: String)
signal slot_load_requested(slot: String)
signal reset_requested
signal quit_requested(save_first: bool)
signal options_changed

static var driving_controls: Array[PackedStringArray] = [
	PackedStringArray(["Acelerar y frenar", "move_forward", "move_back"]),
	PackedStringArray(["Girar", "move_left", "move_right"]),
	PackedStringArray(["Freno", "brake"]),
	PackedStringArray(["Cambiar de marcha", "next_tool"]),
	PackedStringArray(["Tracción y reductora", "traction"]),
	PackedStringArray(["Bloquear el diferencial", "diff_lock"]),
	PackedStringArray(["Presión de las ruedas", "tire_pressure"]),
	PackedStringArray(["Luces", "lights"]),
	PackedStringArray(["Bajar, parado", "interact"]),
	PackedStringArray(["Pedir un rescate", "reset_vehicle"]),
	PackedStringArray(["Mirar", "Ratón"]),
]
static var walking_controls: Array[PackedStringArray] = [
	PackedStringArray(["Moverse", "move_forward", "move_left", "move_back", "move_right"]),
	PackedStringArray(["Correr", "run"]),
	PackedStringArray(["Saltar", "jump"]),
	PackedStringArray(["Herramienta", "1 a 9", "next_tool"]),
	PackedStringArray(["Usar", "use_tool"]),
	PackedStringArray(["Depositar", "deposit"]),
	PackedStringArray(["Cambiar material", "next_material"]),
	PackedStringArray(["Dejar y coger carga", "load_cargo", "unload_cargo"]),
	PackedStringArray(["Volcar carga", "dump_cargo"]),
	PackedStringArray(["Arrastrar tronco", "drag_log"]),
]
static var game_controls: Array[PackedStringArray] = [
	PackedStringArray(["Guardar y cargar", "quick_save", "quick_load"]),
	PackedStringArray(["Ver contratos", "portfolio"]),
	PackedStringArray(["Ver el mapa", "map"]),
	PackedStringArray(["Recoger y soltar el cable", "winch", "drag_log"]),
	PackedStringArray(["Reparar el vehículo (mantener)", "repair"]),
	PackedStringArray(["Poner y quitar el gato", "jack"]),
	PackedStringArray(["Inspeccionar el suelo", "inspect"]),
]
static var testing_controls: Array[PackedStringArray] = [PackedStringArray(["Modo de observación", "toggle_observer"])]
const ROW_HEIGHT: float = 42.0
const VOLUME_STEP: float = 0.05

## Lo que cuesta devolver el vehículo a la cabaña, o -1 si es gratis y no se pregunta.
var rescue_cost: int = -1:
	set(value):
		rescue_cost = value
		(%Reset as Button).text = "Vehículo al inicio" if value < 0 else "Pedir un rescate"

## Dónde se guardan las partidas con varios huecos, o null si solo hay uno.
var saves: SaveGameService

var _measuring: bool = false
var _mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

@onready var _continue: Button = %Continue
@onready var _load: Button = %Load
@onready var _controls: PanelContainer = %Controls
@onready var _confirm: PanelContainer = %Confirm
@onready var _sound: PanelContainer = %Sound
@onready var _settings: OptionsPanel = %Settings
@onready var _question: Label = %Question
@onready var _answers: VBoxContainer = %Answers


func _ready() -> void:
	visible = false
	_continue.pressed.connect(close)
	(%Save as Button).pressed.connect(_ask_save)
	_load.pressed.connect(_ask_load)
	(%Reset as Button).pressed.connect(ask_rescue)
	(%ShowControls as Button).pressed.connect(func() -> void: _show_page(_controls))
	(%ShowSound as Button).pressed.connect(_show_sound)
	(%Quit as Button).pressed.connect(_ask_quit)
	(%ShowOptions as Button).pressed.connect(func() -> void: _show_page(_settings))
	_settings.changed.connect(options_changed.emit)
	_settings.can_measure = true
	_settings.measure_requested.connect(measure)
	for button: Node in %Options.get_children():
		_follow_mouse(button as Button)
	_add_controls(%DrivingControls, "Conducir", driving_controls)
	_add_controls(%WalkingControls, "A pie", walking_controls)
	_add_controls(%GameControls, "Partida", game_controls)
	_add_controls(%TestingControls, "Pruebas", testing_controls)


func _exit_tree() -> void:
	if visible or _measuring:
		get_tree().paused = false


func open(can_load: bool) -> void:
	_mouse_mode = Input.mouse_mode
	_load.disabled = not can_load
	_load.focus_mode = Control.FOCUS_ALL if can_load else Control.FOCUS_NONE
	_show_page(null)
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_continue.grab_focus()


## Quita el menú de delante, mide con cada calidad y vuelve con el resultado. El juego sigue en pausa.
func measure(seconds: float = PerformanceTest.MEASURE_SECONDS) -> void:
	var test := PerformanceTest.new()
	test.seconds = seconds
	add_sibling(test)
	_measuring = true
	visible = false
	var times: Dictionary[int, float] = await test.run(options_changed.emit)
	test.queue_free()
	_measuring = false
	visible = true
	_show_page(_settings)
	_settings.show_result(times)


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause_menu"):
		close()
		get_viewport().set_input_as_handled()


## Vuelve al juego antes de actuar, para que el aviso del resultado se vea.
func _choose(action: Callable) -> void:
	close()
	action.call()


func _ask_save() -> void:
	if saves == null:
		_choose(save_requested.emit)
		return
	var answers: Dictionary[String, Callable] = {}
	for slot: String in SaveSlots.MANUAL:
		answers["%s: %s" % [SaveSlots.NAMES[slot], SaveSlots.describe(saves, slot)]] = slot_save_requested.emit.bind(slot)
	_ask("¿Dónde quieres guardar? Lo que hubiera en ese hueco se sustituye.", answers)


func _ask_load() -> void:
	if saves != null:
		var slots: Dictionary[String, Callable] = {}
		for slot: String in SaveSlots.NAMES:
			if saves.has_save(slot):
				slots["%s: %s" % [SaveSlots.NAMES[slot], SaveSlots.describe(saves, slot)]] = slot_load_requested.emit.bind(slot)
		_ask("Se perderá lo que hayas hecho desde la última vez que guardaste.", slots)
		return
	_ask("Se perderá lo que hayas hecho desde la última vez que guardaste.", {
		"Cargar partida": load_requested.emit,
	})


func ask_rescue() -> void:
	if rescue_cost < 0:
		_choose(reset_requested.emit)
		return
	_ask("Una grúa llevará el vehículo a la cabaña, con su carga. %s" % (
			"Cuesta %d €." % rescue_cost if rescue_cost > 0 else "Esta vez es gratis: no te queda dinero."), {
		"Pedir el rescate": reset_requested.emit,
	})


func _ask_quit() -> void:
	_ask("¿Quieres guardar antes de salir?", {
		"Guardar y salir": quit_requested.emit.bind(true),
		"Salir sin guardar": quit_requested.emit.bind(false),
	})


func _ask(question: String, answers: Dictionary[String, Callable]) -> void:
	_question.text = question
	HudStyle.clear(_answers)
	for text: String in answers:
		_add_answer(text, _choose.bind(answers[text]))
	_add_answer("Volver", func() -> void:
		_show_page(null)
		_continue.grab_focus())
	_show_page(_confirm)
	(_answers.get_child(-1) as Button).grab_focus()


func _add_answer(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	_follow_mouse(button)
	_answers.add_child(button)


## Así nunca hay dos opciones marcadas, una por el ratón y otra por el teclado.
func _follow_mouse(button: Button) -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())


func _show_page(page: Control) -> void:
	_controls.visible = page == _controls
	_confirm.visible = page == _confirm
	_sound.visible = page == _sound
	_settings.visible = page == _settings
	if page == _settings:
		_settings.show_tab(0)


## Los volúmenes se vuelven a leer cada vez que se abre la página.
func _show_sound() -> void:
	HudStyle.clear(%Volumes)
	for bus: StringName in AudioSettings.NAMES:
		_add_volume(bus)
	_show_page(_sound)
	(%Volumes.get_child(0).get_child(1) as HSlider).grab_focus()


func _add_volume(bus: StringName) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = ROW_HEIGHT
	line.add_theme_constant_override("separation", 14)
	var title: Label = HudStyle.make_label(AudioSettings.NAMES[bus])
	title.custom_minimum_size.x = 120.0
	line.add_child(title)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = VOLUME_STEP
	slider.value = AudioSettings.get_volume(bus)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slider)
	var number: Label = HudStyle.make_label("%d %%" % roundi(slider.value * 100.0))
	number.custom_minimum_size.x = 70.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = "%d %%" % roundi(value * 100.0)
		AudioSettings.set_volume(bus, value)
		AudioSettings.save())
	%Volumes.add_child(line)


func _add_controls(parent: VBoxContainer, title: String, rows: Array[PackedStringArray]) -> void:
	parent.add_theme_constant_override("separation", 0)
	var heading: Label = HudStyle.make_label(title, &"Heading")
	heading.custom_minimum_size.y = ROW_HEIGHT
	parent.add_child(heading)
	for row: PackedStringArray in rows:
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = ROW_HEIGHT
		line.add_theme_constant_override("separation", 5)
		var label: Label = HudStyle.make_label(row[0])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		for source: String in row.slice(1):
			line.add_child(InputGlyph.create(source))
		parent.add_child(line)
