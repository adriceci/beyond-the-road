class_name ContractBoard
extends CanvasLayer
## Tablón de encargos. Detiene el juego mientras se lee y avisa a la sesión de lo que se
## elige; no cambia los encargos por su cuenta. Sigue abierto después de cada elección, para
## aceptar o entregar varios seguidos.

signal accept_requested(contract: ContractDefinition)
signal abandon_requested(contract: ContractDefinition)
signal deliver_requested(contract: ContractDefinition)
signal collect_requested(contract: ContractDefinition)
signal complete_all_requested

const STATE_NAMES: Dictionary[ContractBook.State, String] = {
	ContractBook.State.OPEN: "Disponible",
	ContractBook.State.ACTIVE: "En curso",
	ContractBook.State.DONE: "Hecho",
}
const ACTION_FONT_SIZE: int = 20

var _place: Place
var _session: SpikeSession
## Botón marcado al empezar. Nunca es el de abandonar, para que pulsar Intro varias veces
## no deshaga lo que se acaba de aceptar.
var _default: Button

@onready var _title: Label = %Title
@onready var _rows: VBoxContainer = %Rows
@onready var _notice: Label = %Notice
@onready var _answers: VBoxContainer = %Answers


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func open(place: Place, session: SpikeSession) -> void:
	_place = place
	_session = session
	_title.text = "Encargos %s" % place.get_name_with_of() if place.gives_contracts \
			else "Entregas en %s" % place.display_name
	_refresh("")
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_default.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause_menu") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


## notice es el resultado de la última elección.
func _refresh(notice: String) -> void:
	HudStyle.clear(_rows)
	HudStyle.clear(_answers)
	_default = null
	_notice.text = notice
	_notice.visible = not notice.is_empty()
	var book: ContractBook = _session.contracts
	if _place.gives_contracts:
		for contract: ContractDefinition in book.contracts:
			_add_offer(contract, book.get_state(contract))
	else:
		_add_deliveries()
	var last: Button = _add_button(_answers, "Cerrar", close)
	if _default == null:
		_default = last


func _add_offer(contract: ContractDefinition, state: ContractBook.State) -> void:
	var book: ContractBook = _session.contracts
	var box: VBoxContainer = _add_contract(contract, state)
	if state == ContractBook.State.OPEN:
		var problem: String = _session.get_accept_problem(contract)
		if problem.is_empty():
			_prefer(_add_action(box, "Aceptar", accept_requested.emit.bind(contract)))
		else:
			_add_text(box, problem)
	elif state == ContractBook.State.ACTIVE and book.get_delivered(contract) > 0.0:
		_add_action(box, "Dejarlo aquí y cobrar %d €" % book.get_payment(contract),
				collect_requested.emit.bind(contract))
	elif state == ContractBook.State.ACTIVE:
		_add_action(box, "Abandonar", abandon_requested.emit.bind(contract))


func _add_deliveries() -> void:
	var here: Array[ContractDefinition] = _session.get_active_for(_place)
	var parked: bool = _place.is_in_zone(_session.vehicle.global_position)
	if here.is_empty():
		_add_text(_rows, "No tienes ningún encargo para este sitio. Se aceptan en la cabaña.")
	elif not parked:
		_add_text(_rows, "Deja el vehículo en la zona marcada para entregar.")
	for contract: ContractDefinition in here:
		var box: VBoxContainer = _add_contract(contract, ContractBook.State.ACTIVE)
		if parked:
			_add_delivery(box, contract, _session.get_deliverable(contract))
	var ready_now: Array[ContractDefinition] = _session.get_completable()
	if ready_now.size() > 1:
		var total: int = 0
		for contract: ContractDefinition in ready_now:
			total += contract.reward
		_default = _add_button(_answers, "Completar los %d y cobrar %d €" % [ready_now.size(), total],
				_act.bind(complete_all_requested.emit))


## Lo que se puede hacer con lo que lleva el vehículo. Si no llega, se elige entre cobrar
## una parte o seguir.
func _add_delivery(box: VBoxContainer, contract: ContractDefinition, carried: float) -> void:
	var book: ContractBook = _session.contracts
	var collect: Callable = collect_requested.emit.bind(contract)
	if contract.required_kg <= 0.0:
		_prefer(_add_action(box, "Terminar y cobrar %d €" % contract.reward, collect))
		return
	var missing: float = book.get_missing(contract) - carried
	var lines := PackedStringArray(["El vehículo trae %.0f kg." % carried])
	if book.get_delivered(contract) > 0.0:
		lines.append("Ya habías entregado %.0f kg." % book.get_delivered(contract))
	if missing > ContractBook.MIN_MISSING_KG:
		lines.append("Faltarán %.0f kg de %.0f." % [ceilf(missing), contract.required_kg])
	_add_text(box, " ".join(lines))
	if missing <= ContractBook.MIN_MISSING_KG:
		_prefer(_add_action(box, "Entregar %.0f kg y cobrar %d €" % [carried, contract.reward], collect))
	elif carried > 0.0:
		_prefer(_add_action(box, "Entregar %.0f kg y volver a por más" % carried,
				deliver_requested.emit.bind(contract)))
		_add_action(box, "Entregar %.0f kg y cobrar ya %d €" % [
				carried, book.get_payment(contract, carried)], collect)
	elif book.get_delivered(contract) > 0.0:
		_add_action(box, "Cobrar ya %d €" % book.get_payment(contract), collect)


func _add_contract(contract: ContractDefinition, state: ContractBook.State) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = contract.contract_id
	box.add_theme_constant_override("separation", 4)
	var line := HBoxContainer.new()
	var title: Label = HudStyle.make_label(contract.title, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(HudStyle.make_label("%s · %d €" % [STATE_NAMES[state], contract.reward]))
	box.add_child(line)
	_add_text(box, contract.description)
	# Lo que ya no se puede hacer queda en segundo plano.
	if state == ContractBook.State.DONE:
		box.modulate.a = 0.55
	_rows.add_child(box)
	return box


func _add_text(parent: Control, text: String) -> void:
	var label: Label = HudStyle.make_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


## Botón de un encargo: con fondo propio, para que se vea a cuál pertenece.
func _add_action(parent: Control, text: String, action: Callable) -> Button:
	var button: Button = _add_button(parent, text, _act.bind(action))
	button.add_theme_font_size_override("font_size", ACTION_FONT_SIZE)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(HudStyle.LIGHT, 0.13)
	for state: StringName in [&"normal", &"hover", &"focus", &"pressed"]:
		var style: StyleBoxFlat = back.duplicate() if state == &"normal" \
				else button.get_theme_stylebox(state).duplicate()
		style.set_corner_radius_all(6)
		style.content_margin_left = 16.0
		style.content_margin_right = 16.0
		style.content_margin_top = 7.0
		style.content_margin_bottom = 7.0
		button.add_theme_stylebox_override(state, style)
	return button


func _prefer(button: Button) -> void:
	if _default == null:
		_default = button


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button


func _act(action: Callable) -> void:
	action.call()
	# Al terminar este aviso, porque el botón que lo ha enviado se va a quitar.
	_show_result.call_deferred()


func _show_result() -> void:
	if visible:
		_refresh(_session.hud.get_message())
		_default.grab_focus()
