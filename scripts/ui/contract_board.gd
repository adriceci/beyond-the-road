class_name ContractBoard
extends CanvasLayer
## Tablón de encargos. Detiene el juego mientras se lee y avisa a la sesión de lo que se
## elige; no cambia los encargos por su cuenta.

signal accept_requested(contract: ContractDefinition)
signal abandon_requested
signal deliver_requested
signal collect_requested

const STATE_NAMES: Dictionary[ContractBook.State, String] = {
	ContractBook.State.LOCKED: "Después",
	ContractBook.State.OPEN: "Disponible",
	ContractBook.State.ACTIVE: "En curso",
	ContractBook.State.DONE: "Hecho",
}

@onready var _title: Label = %Title
@onready var _money: Label = %Money
@onready var _rows: VBoxContainer = %Rows
@onready var _answers: VBoxContainer = %Answers


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func open(place: Place, session: SpikeSession) -> void:
	var book: ContractBook = session.contracts
	HudStyle.clear(_rows)
	HudStyle.clear(_answers)
	_title.text = "Encargos %s" % place.get_name_with_of() if place.gives_contracts \
			else "Entregas en %s" % place.display_name
	_money.text = "Tienes %d €" % book.money
	if place.gives_contracts:
		for contract: ContractDefinition in book.contracts:
			_add_contract(contract, book.get_state(contract))
		var next: ContractDefinition = book.get_open()
		if next != null:
			var problem: String = session.get_accept_problem(next)
			if problem.is_empty():
				_add_answer("Aceptar «%s»" % next.title, accept_requested.emit.bind(next))
			else:
				_add_text(problem)
		elif book.active != null and book.delivered_kg > 0.0:
			_add_answer("Dejarlo aquí y cobrar %d €" % book.get_payment(), collect_requested.emit)
		elif book.active != null:
			_add_answer("Abandonar «%s»" % book.active.title, abandon_requested.emit)
	elif book.active != null and session.get_destination() == place:
		_add_contract(book.active, ContractBook.State.ACTIVE)
		if session.can_deliver():
			_add_delivery(book, session.get_deliverable())
		else:
			_add_text("Deja el vehículo en la zona marcada para terminarlo.")
	else:
		_add_text("No tienes ningún encargo para este sitio. Se aceptan en la cabaña.")
	_add_answer("Cerrar", Callable())
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_answers.get_child(0) as Button).grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause_menu") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


func _add_contract(contract: ContractDefinition, state: ContractBook.State) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	var title: Label = HudStyle.make_label(contract.title, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(HudStyle.make_label("%s · %d €" % [STATE_NAMES[state], contract.reward]))
	box.add_child(line)
	var text: Label = HudStyle.make_label(contract.description)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	# Lo que ahora no se puede hacer queda en segundo plano.
	if state == ContractBook.State.LOCKED or state == ContractBook.State.DONE:
		box.modulate.a = 0.55
	_rows.add_child(box)


## Lo que se puede hacer con lo que lleva el vehículo. Si no llega, se elige entre cobrar
## una parte o seguir.
func _add_delivery(book: ContractBook, carried: float) -> void:
	var contract: ContractDefinition = book.active
	if contract.required_kg <= 0.0:
		_add_answer("Terminar y cobrar %d €" % contract.reward, collect_requested.emit)
		return
	var missing: float = book.get_missing() - carried
	var lines := PackedStringArray(["El vehículo trae %.0f kg." % carried])
	if book.delivered_kg > 0.0:
		lines.append("Ya habías entregado %.0f kg." % book.delivered_kg)
	if missing > ContractBook.MIN_MISSING_KG:
		lines.append("Faltarán %.0f kg de %.0f." % [ceilf(missing), contract.required_kg])
	_add_text(" ".join(lines))
	if missing <= ContractBook.MIN_MISSING_KG:
		_add_answer("Entregar %.0f kg y cobrar %d €" % [carried, contract.reward], collect_requested.emit)
	elif carried > 0.0:
		_add_answer("Entregar %.0f kg y volver a por más" % carried, deliver_requested.emit)
		_add_answer("Entregar %.0f kg y cobrar ya %d €" % [carried, book.get_payment(carried)], collect_requested.emit)
	elif book.delivered_kg > 0.0:
		_add_answer("Cobrar ya %d €" % book.get_payment(), collect_requested.emit)


func _add_text(text: String) -> void:
	var label: Label = HudStyle.make_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(label)


## Vuelve al juego antes de actuar, para que el aviso del resultado se vea.
func _add_answer(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void:
		close()
		if action.is_valid():
			action.call())
	button.mouse_entered.connect(button.grab_focus)
	_answers.add_child(button)
