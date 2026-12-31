class_name Garage
extends CanvasLayer
## Taller de la cabaña: se compran herramientas y se elige en qué hueco de la barra va cada
## una. Detiene el juego mientras está abierto. Pide los cambios a la sesión.

const ROW_SIZE := Vector2(430.0, 46.0)
const SLOT_PX: float = 58.0

## Herramienta que se está viendo, o null.
var opened: ToolDefinition

var _session: SpikeSession

@onready var _rows: VBoxContainer = %Rows
@onready var _detail: VBoxContainer = %DetailRows
@onready var _notice: Label = %Notice
@onready var _close: Button = %Close


func _ready() -> void:
	visible = false
	_close.pressed.connect(close)
	_close.mouse_entered.connect(_close.grab_focus)


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func open(session: SpikeSession) -> void:
	_session = session
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_tool(_session.tools.current)


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause_menu") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


func show_tool(tool: ToolDefinition) -> void:
	opened = tool
	_refresh()


func _refresh() -> void:
	var box: Toolbox = _session.tools.toolbox
	HudStyle.clear(_rows)
	var chosen: Button = null
	for tool: ToolDefinition in box.catalog:
		var state: String = "%d €" % tool.price
		if box.owns(tool):
			var slot: int = box.slots.find(tool)
			state = "Hueco %d" % (slot + 1) if slot >= 0 else "Guardada"
		var row: Button = _add_row(tool.tool_id, tool.display_name, state, show_tool.bind(tool))
		if tool == opened:
			chosen = row
	HudStyle.clear(_detail)
	_show_tool_detail()
	_notice.text = "Elige una herramienta para comprarla o cambiarla de hueco."
	if chosen != null:
		chosen.grab_focus()


## Fila de la lista: el nombre a la izquierda y cómo está a la derecha.
func _add_row(id: String, title: String, state: String, action: Callable) -> Button:
	var row: Button = Paper.make_button(title, action)
	row.name = id
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.custom_minimum_size = ROW_SIZE
	# Pasar por encima no cambia lo que se está viendo: solo marca la fila.
	var label: Label = HudStyle.make_label(state, &"Strong")
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_right = -16.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var paint: Callable = func() -> void:
		label.add_theme_color_override("font_color", Paper.SHEET if row.has_focus() else HudStyle.DARK)
	row.focus_entered.connect(paint)
	row.focus_exited.connect(paint)
	paint.call()
	row.add_child(label)
	_rows.add_child(row)
	return row


func _show_tool_detail() -> void:
	var box: Toolbox = _session.tools.toolbox
	var title: Label = Paper.make_label(opened.display_name, &"Title")
	title.add_theme_font_size_override("font_size", 34)
	_detail.add_child(title)
	_detail.add_child(Paper.make_label(opened.description, &"", 0.85))
	if not box.owns(opened):
		var missing: int = opened.price - _session.contracts.money
		if missing > 0:
			_detail.add_child(Paper.make_label("Te faltan %d € para comprarla." % missing, &"Strong"))
		else:
			_detail.add_child(Paper.make_button("Comprar por %d €" % opened.price, _buy))
		return
	_detail.add_child(Paper.make_label("Hueco de la barra", &"Strong"))
	var line := HBoxContainer.new()
	line.name = "Slots"
	line.add_theme_constant_override("separation", 4)
	for i: int in Toolbox.SLOT_COUNT:
		line.add_child(_make_slot(i, box.slots[i]))
	_detail.add_child(line)
	if box.slots.has(opened) and box.slots.count(null) < Toolbox.SLOT_COUNT - 1:
		_detail.add_child(Paper.make_button("Quitar de la barra", _act.bind(box.unassign.bind(opened))))


func _make_slot(index: int, tool: ToolDefinition) -> Button:
	var slot: Button = Paper.make_button(str(index + 1), _act.bind(
			_session.tools.toolbox.assign.bind(opened, index)))
	slot.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX + 16.0)
	slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.expand_icon = true
	slot.icon = tool.icon if tool != null else null
	slot.tooltip_text = tool.display_name if tool != null else "Vacío"
	slot.add_theme_color_override("icon_normal_color", HudStyle.DARK)
	for state: StringName in [&"icon_hover_color", &"icon_focus_color", &"icon_pressed_color", &"icon_hover_pressed_color"]:
		slot.add_theme_color_override(state, Paper.SHEET)
	for state: StringName in [&"normal", &"hover", &"focus", &"pressed", &"hover_pressed"]:
		var style: StyleBoxFlat = slot.get_theme_stylebox(state)
		style.content_margin_left = 6.0
		style.content_margin_right = 6.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 5.0
		if tool == opened:
			style.set_border_width_all(3)
			style.border_color = HudStyle.WARNING
	return slot


func _buy() -> void:
	var bought: bool = _session.buy_tool(opened)
	_refresh.call_deferred()
	if bought:
		(func() -> void: _notice.text = "Ya es tuya: %s" % opened.display_name).call_deferred()


func _act(change: Callable) -> void:
	change.call()
	_refresh.call_deferred()
