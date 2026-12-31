class_name InputSetup
extends RefCounted
## Teclas y mando. Añade el mando a las acciones del proyecto y cambia las teclas que haya
## elegido el jugador, que se guardan con las demás opciones.

## Dónde se usa cada acción. Dos que coincidan no pueden compartir tecla.
enum Use { DRIVING = 1, WALKING = 2, BOTH = 3 }

const SECTION: String = "keys"
## Las que se pueden cambiar, en el orden de la lista.
const ACTIONS: Dictionary[String, Array] = {
	"move_forward": ["Avanzar y acelerar", Use.BOTH], "move_back": ["Retroceder", Use.BOTH],
	"move_left": ["Izquierda", Use.BOTH], "move_right": ["Derecha", Use.BOTH],
	"interact": ["Subir, bajar y mirar", Use.BOTH], "brake": ["Freno", Use.DRIVING],
	"traction": ["Tracción y reductora", Use.DRIVING], "diff_lock": ["Bloquear el diferencial", Use.DRIVING],
	"tire_pressure": ["Presión de las ruedas", Use.DRIVING], "lights": ["Luces", Use.BOTH],
	"run": ["Correr", Use.WALKING], "jump": ["Saltar", Use.WALKING],
	"next_material": ["Cambiar material", Use.WALKING], "load_cargo": ["Dejar carga", Use.WALKING],
	"unload_cargo": ["Coger carga", Use.WALKING], "dump_cargo": ["Volcar carga", Use.WALKING],
	"drag_log": ["Arrastrar y soltar", Use.BOTH], "winch": ["Recoger el cable", Use.BOTH],
	"repair": ["Reparar", Use.WALKING], "jack": ["Gato", Use.WALKING], "inspect": ["Inspeccionar", Use.WALKING],
	"map": ["Mapa", Use.BOTH], "portfolio": ["Contratos", Use.BOTH], "reset_vehicle": ["Pedir un rescate", Use.BOTH],
	"quick_save": ["Guardar", Use.BOTH], "quick_load": ["Cargar", Use.BOTH],
}
## Acciones que solo existen para el mando: mirar, y acelerar y frenar con los gatillos.
const PAD_ONLY: Array[String] = ["look_left", "look_right", "look_up", "look_down", "gas", "reverse"]
const BUTTONS: Dictionary[String, int] = {
	"interact": JOY_BUTTON_X, "brake": JOY_BUTTON_A, "jump": JOY_BUTTON_A, "drag_log": JOY_BUTTON_B, "winch": JOY_BUTTON_Y,
	"run": JOY_BUTTON_LEFT_STICK, "next_material": JOY_BUTTON_RIGHT_STICK,
	"next_tool": JOY_BUTTON_RIGHT_SHOULDER, "previous_tool": JOY_BUTTON_LEFT_SHOULDER, "inspect": JOY_BUTTON_LEFT_SHOULDER,
	"traction": JOY_BUTTON_DPAD_LEFT, "diff_lock": JOY_BUTTON_DPAD_RIGHT, "tire_pressure": JOY_BUTTON_DPAD_DOWN,
	"lights": JOY_BUTTON_DPAD_UP, "load_cargo": JOY_BUTTON_DPAD_LEFT, "unload_cargo": JOY_BUTTON_DPAD_RIGHT,
	"dump_cargo": JOY_BUTTON_DPAD_DOWN, "repair": JOY_BUTTON_DPAD_UP,
	"pause_menu": JOY_BUTTON_START, "map": JOY_BUTTON_BACK,
}
## Eje y sentido.
const AXES: Dictionary[String, Array] = {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"use_tool": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "deposit": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"gas": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "reverse": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const DEADZONE: float = 0.2
const BUTTON_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Vista",
	JOY_BUTTON_START: "Menú", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "↑",
	JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}
const AXIS_NAMES: Dictionary[int, String] = {
	JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT", JOY_AXIS_LEFT_X: "Palanca", JOY_AXIS_LEFT_Y: "Palanca",
	JOY_AXIS_RIGHT_X: "Palanca dcha.", JOY_AXIS_RIGHT_Y: "Palanca dcha.",
}

## Lo último que se ha tocado es el mando: los dibujos de la pantalla son los suyos.
static var using_pad: bool = false


## Se puede llamar varias veces: siempre parte de lo que dice el proyecto.
static func install() -> void:
	InputMap.load_from_project_settings()
	for action: String in PAD_ONLY:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
	for action: String in BUTTONS:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = BUTTONS[action] as JoyButton
		InputMap.action_add_event(action, button)
	for action: String in AXES:
		var axis := InputEventJoypadMotion.new()
		axis.device = -1
		axis.axis = AXES[action][0] as JoyAxis
		axis.axis_value = AXES[action][1]
		InputMap.action_add_event(action, axis)
	var file := ConfigFile.new()
	if file.load(AudioSettings.path) != OK or not file.has_section(SECTION):
		return
	for action: String in file.get_section_keys(SECTION):
		var key: Variant = file.get_value(SECTION, action)
		if ACTIONS.has(action) and key is int:
			_set_key(action, key)


## Tecla de una acción, o KEY_NONE.
static func get_key(action: String) -> Key:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return (event as InputEventKey).physical_keycode
	return KEY_NONE


## Cambia una tecla. Si otra acción la usaba a la vez, las dos se la cambian. Devuelve el
## nombre de esa otra, o una cadena vacía.
static func rebind(action: String, key: Key) -> String:
	var before: Key = get_key(action)
	var swapped: String = ""
	for other: String in ACTIONS:
		if other != action and get_key(other) == key and (ACTIONS[other][1] & ACTIONS[action][1]) != 0:
			_set_key(other, before)
			swapped = ACTIONS[other][0]
	_set_key(action, key)
	return swapped


## Las que el juego necesita y no se pueden dar a otra cosa.
static func is_reserved(key: Key) -> bool:
	return key == KEY_ESCAPE or (key >= KEY_1 and key <= KEY_9)


static func save() -> Error:
	var file := ConfigFile.new()
	file.load(AudioSettings.path)
	for action: String in ACTIONS:
		file.set_value(SECTION, action, int(get_key(action)))
	return file.save(AudioSettings.path)


static func reset() -> void:
	var file := ConfigFile.new()
	if file.load(AudioSettings.path) == OK and file.has_section(SECTION):
		file.erase_section(SECTION)
		file.save(AudioSettings.path)
	install()


## Apunta si se está jugando con el mando. Devuelve si ha cambiado.
static func notice(event: InputEvent) -> bool:
	var pad: bool = using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if pad == using_pad:
		return false
	using_pad = pad
	return true


## Movimiento de la palanca derecha, en los píxeles de ratón que serían.
static func get_look(delta: float) -> Vector2:
	if not InputMap.has_action("look_left"):
		return Vector2.ZERO
	return Input.get_vector("look_left", "look_right", "look_up", "look_down") * 900.0 * delta


## Acelerador: las teclas y la palanca, o los gatillos.
static func get_throttle() -> float:
	var keys: float = Input.get_axis("move_back", "move_forward")
	if not InputMap.has_action("gas"):
		return keys
	var pads: float = Input.get_axis("reverse", "gas")
	return pads if absf(pads) > absf(keys) else keys


static func get_pad_name(event: InputEvent) -> String:
	if event is InputEventJoypadButton:
		return BUTTON_NAMES.get((event as InputEventJoypadButton).button_index, "?")
	return AXIS_NAMES.get((event as InputEventJoypadMotion).axis, "?")


static func _set_key(action: String, key: int) -> void:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	var changed := InputEventKey.new()
	changed.physical_keycode = key as Key
	InputMap.action_add_event(action, changed)
	var first: bool = true
	for event: InputEvent in events:
		# La tecla nueva sustituye a la primera; las demás, como las flechas, se quedan.
		if event is InputEventKey and first:
			first = false
			continue
		if not (event is InputEventKey and (event as InputEventKey).physical_keycode == key):
			InputMap.action_add_event(action, event)
