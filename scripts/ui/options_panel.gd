class_name OptionsPanel
extends PanelContainer
## Página de opciones: imagen, juego y teclas. La usan el menú de pausa y la pantalla de inicio.

## Ha cambiado algo que afecta a lo que se dibuja.
signal changed
## Se quiere medir el rendimiento. Hace falta un mundo delante.
signal measure_requested

const ROW_HEIGHT: float = 42.0
const LIST_HEIGHT: float = 560.0

## Hay una región cargada en la que medir.
var can_measure: bool = false

## Acción que espera una tecla, o vacía.
var waiting: String = ""

var _rows: VBoxContainer
var _notice: Label
var _tab: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(620.0, 0.0)
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	box.add_child(tabs)
	for i: int in 3:
		tabs.add_child(_make_button(["Imagen", "Juego", "Teclas"][i], show_tab.bind(i)))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_notice = HudStyle.make_label("", &"Small")
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_notice)
	show_tab(0)


func get_rows() -> Array[Node]:
	return _rows.get_children()


func show_tab(index: int) -> void:
	_tab = index
	waiting = ""
	_notice.text = ""
	HudStyle.clear(_rows)
	match index:
		0:
			_add_switch("Pantalla completa", "fullscreen")
			_add_switch("Sincronizar con el monitor", "vsync")
			_add_choice("Calidad", "quality", GameSettings.QUALITY_NAMES)
			_add_choice("Hierba", "grass", GameSettings.GRASS_NAMES)
			_add_switch("Sombras", "shadows")
			_add_slider("Resolución del dibujo", "scale", GameSettings.MIN_SCALE, 1.0, 0.05)
			if can_measure:
				_rows.add_child(_make_button("Medir y recomendar", measure_requested.emit))
			_notice.text = "Si el juego va lento, baja primero la calidad, luego la hierba y después la resolución."
		1:
			_add_switch("Brújula y hora", "compass")
			_add_switch("Minimapa al conducir", "minimap")
			_add_switch("Consejos para empezar", "tips")
			_add_slider("Velocidad al mirar", "mouse_speed", 0.3, 2.0, 0.1)
		2:
			for action: String in InputSetup.ACTIONS:
				_add_key(action)
			_rows.add_child(_make_button("Volver a las teclas de fábrica", func() -> void:
				InputSetup.reset()
				show_tab(2)))
			_notice.text = "Elige una y pulsa la tecla nueva. El mando funciona solo con conectarlo."


## Lo que se ha medido, con un botón para ponerlo.
func show_result(times: Dictionary[int, float]) -> void:
	show_tab(0)
	var best: Vector2 = PerformanceTest.recommend(times)
	var title: String = "Poner calidad %s" % GameSettings.QUALITY_NAMES[int(best.x)].to_lower()
	if best.y < 1.0:
		title += " y resolución al %d %%" % roundi(best.y * 100.0)
	var button: Button = _make_button(title, func() -> void:
		GameSettings.set_value("scale", best.y)
		_set_value("quality", int(best.x))
		show_tab(0)
		_notice.text = "Hecho.")
	button.name = "Recommended"
	_rows.add_child(button)
	_notice.text = "%s Recomendado: %s. Si te sobra, sube lo que quieras." % [PerformanceTest.describe(times),
			"calidad " + GameSettings.QUALITY_NAMES[int(best.x)].to_lower()]
	button.grab_focus.call_deferred()


## Antes que nadie, para que la tecla elegida no haga nada más.
func _input(event: InputEvent) -> void:
	if waiting.is_empty() or not is_visible_in_tree() or not event is InputEventKey or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	var key: Key = (event as InputEventKey).physical_keycode
	var action: String = waiting
	waiting = ""
	var text: String = ""
	if key == KEY_ESCAPE:
		text = "Sin cambios."
	elif InputSetup.is_reserved(key):
		text = "Esa tecla es de las herramientas."
	else:
		var other: String = InputSetup.rebind(action, key)
		InputSetup.save()
		text = "Cambiada." if other.is_empty() else "Cambiada. «%s» se queda con la anterior." % other
	var place: int = InputSetup.ACTIONS.keys().find(action)
	show_tab(2)
	_notice.text = text
	(_rows.get_child(place).get_child(1) as Control).grab_focus()


func _set_value(key: String, value: Variant) -> void:
	GameSettings.set_value(key, value)
	GameSettings.save()
	GameSettings.apply_window(get_tree().root)
	changed.emit()


func _add_line(title: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = ROW_HEIGHT
	var label: Label = HudStyle.make_label(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	_rows.add_child(line)
	return line


func _add_switch(title: String, key: String) -> void:
	var button: Button = _make_button("Sí" if GameSettings.is_on(key) else "No", Callable())
	button.pressed.connect(func() -> void:
		_set_value(key, not GameSettings.is_on(key))
		button.text = "Sí" if GameSettings.is_on(key) else "No")
	_add_line(title).add_child(button)


func _add_choice(title: String, key: String, names: Dictionary[int, String]) -> void:
	var button: Button = _make_button(names[GameSettings.get_value(key)], Callable())
	button.pressed.connect(func() -> void:
		_set_value(key, posmod(int(GameSettings.get_value(key)) - 1, names.size()))
		button.text = names[GameSettings.get_value(key)])
	_add_line(title).add_child(button)


func _add_slider(title: String, key: String, low: float, high: float, step: float) -> void:
	var line: HBoxContainer = _add_line(title)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = GameSettings.get_value(key)
	slider.custom_minimum_size.x = 180.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slider)
	var number: Label = HudStyle.make_label("%d %%" % roundi(slider.value * 100.0))
	number.custom_minimum_size.x = 80.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = "%d %%" % roundi(value * 100.0)
		_set_value(key, value))


func _add_key(action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = InputSetup.get_key(action)
	var button: Button = _make_button(InputGlyph.get_key_name(event), Callable())
	button.pressed.connect(func() -> void:
		waiting = action
		button.text = "Pulsa una tecla"
		_notice.text = "Esc para dejarla como está.")
	_add_line(InputSetup.ACTIONS[action][0]).add_child(button)


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 21)
	button.custom_minimum_size.x = 120.0
	if action.is_valid():
		button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	return button
