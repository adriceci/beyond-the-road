class_name InputGlyph
extends RefCounted
## Crea el dibujo de una tecla o de un botón del ratón, para enseñar qué hay que pulsar.

const MOUSE_SIZE := Vector2(30.0, 36.0)
const KEY_SIZE := Vector2(30.0, 30.0)
const MOUSE_ICONS: Dictionary[int, Texture2D] = {
	MOUSE_BUTTON_LEFT: preload("res://resources/ui/icons/mouse_left.svg"),
	MOUSE_BUTTON_RIGHT: preload("res://resources/ui/icons/mouse_right.svg"),
	MOUSE_BUTTON_WHEEL_UP: preload("res://resources/ui/icons/mouse_wheel.svg"),
	MOUSE_BUTTON_WHEEL_DOWN: preload("res://resources/ui/icons/mouse_wheel.svg"),
}
const KEY_NAMES: Dictionary[int, String] = {
	KEY_SPACE: "Espacio",
	KEY_SHIFT: "Mayús",
	KEY_ESCAPE: "Esc",
}


## source es una acción de entrada o, si no existe ninguna con ese nombre, el texto tal cual.
static func create(source: String, factor: float = 1.0) -> Control:
	if not InputMap.has_action(source):
		return _create_key(source, factor)
	var event: InputEvent = _pick_event(source)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return _create_key(InputSetup.get_pad_name(event), factor)
	if event is InputEventMouseButton:
		var icon := TextureRect.new()
		icon.texture = MOUSE_ICONS[(event as InputEventMouseButton).button_index]
		icon.custom_minimum_size = MOUSE_SIZE * factor
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return icon
	return _create_key(get_key_name(event as InputEventKey), factor)


## El del mando si se está jugando con él y esa acción lo tiene.
static func _pick_event(action: String) -> InputEvent:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	for event: InputEvent in events:
		if (event is InputEventJoypadButton or event is InputEventJoypadMotion) == InputSetup.using_pad:
			return event
	return events[0]


## Nombre de la tecla en el teclado del jugador.
static func get_key_name(event: InputEventKey) -> String:
	var key: Key = event.physical_keycode
	if KEY_NAMES.has(key):
		return KEY_NAMES[key]
	if DisplayServer.get_name() != "headless":
		key = DisplayServer.keyboard_get_label_from_physical(key)
	return OS.get_keycode_string(key)


static func _create_key(text: String, factor: float) -> Label:
	var label: Label = HudStyle.make_label(text, &"KeyCap")
	label.custom_minimum_size = KEY_SIZE * factor
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label
