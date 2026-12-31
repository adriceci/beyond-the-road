class_name TitleScreen
extends CanvasLayer
## Pantalla de inicio: seguir, empezar, cargar una partida o cambiar las opciones.

## slot es el hueco de la partida. Vacío si se empieza de nuevo.
signal chosen(slot: String, is_new: bool)

const THEME: Theme = preload("res://resources/ui/hud_theme.tres")

var saves := SaveGameService.new()

var _menu: VBoxContainer
var _page: VBoxContainer
var _options: OptionsPanel
var _side: ColorRect


func _ready() -> void:
	layer = 15
	var screen := Control.new()
	screen.theme = THEME
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var view := TitleView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(view)
	_side = ColorRect.new()
	_side.color = Color(HudStyle.DARK, 0.82)
	_side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_side.offset_right = 520.0
	screen.add_child(_side)
	var title: Label = HudStyle.make_label("Beyond the Road", &"Title")
	title.position = Vector2(70.0, 140.0)
	_side.add_child(title)
	_menu = VBoxContainer.new()
	_menu.position = Vector2(50.0, 254.0)
	_menu.size.x = 420.0
	_menu.add_theme_constant_override("separation", 6)
	_side.add_child(_menu)
	var panel := PanelContainer.new()
	panel.position = Vector2(580.0, 150.0)
	panel.custom_minimum_size.x = 620.0
	panel.visible = false
	screen.add_child(panel)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	panel.add_child(_page)
	_options = OptionsPanel.new()
	_options.position = Vector2(580.0, 90.0)
	_options.visible = false
	screen.add_child(_options)
	_fill_menu()


func _fill_menu() -> void:
	HudStyle.clear(_menu)
	var last: String = SaveSlots.find_last(saves)
	if not last.is_empty():
		_add(_menu, "Continuar", choose.bind(last, false))
	_add(_menu, "Nueva partida", _ask_new)
	if not last.is_empty():
		_add(_menu, "Cargar partida", _show_saves)
	_add(_menu, "Opciones", func() -> void:
		_show_page(false)
		_options.visible = not _options.visible)
	_add(_menu, "Salir", get_tree().quit)
	(_menu.get_child(0) as Button).grab_focus.call_deferred()


func choose(slot: String, is_new: bool) -> void:
	chosen.emit(slot, is_new)


## El primer hueco libre o, si no queda ninguno, el que lleva más tiempo sin usarse.
static func find_free_slot(from: SaveGameService) -> String:
	var oldest: String = SaveSlots.MANUAL[0]
	for slot: String in SaveSlots.MANUAL:
		if not from.has_save(slot):
			return slot
		if FileAccess.get_modified_time(from.get_path(slot)) < FileAccess.get_modified_time(from.get_path(oldest)):
			oldest = slot
	return oldest


func _ask_new() -> void:
	var slot: String = find_free_slot(saves)
	if not saves.has_save(slot):
		choose(slot, true)
		return
	_show_page(true)
	_page.add_child(_make_text("No quedan huecos libres. Al guardar se sustituirá la %s: %s." % [
			SaveSlots.NAMES[slot], SaveSlots.describe(saves, slot)]))
	_add(_page, "Empezar de todas formas", choose.bind(slot, true)).grab_focus()
	_add(_page, "Volver", _show_page.bind(false))


func _show_saves() -> void:
	_show_page(true)
	for slot: String in SaveSlots.NAMES:
		if saves.has_save(slot):
			_add(_page, "%s: %s" % [SaveSlots.NAMES[slot], SaveSlots.describe(saves, slot)], choose.bind(slot, false))
	_add(_page, "Volver", _show_page.bind(false))
	(_page.get_child(0) as Button).grab_focus()


func _show_page(value: bool) -> void:
	_options.visible = false
	HudStyle.clear(_page)
	(_page.get_parent() as Control).visible = value
	if not value:
		(_menu.get_child(0) as Button).grab_focus()


func _make_text(text: String) -> Label:
	var label: Label = HudStyle.make_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _add(parent: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button
