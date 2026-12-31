class_name Portfolio
extends CanvasLayer
## Portafolios con las hojas de los encargos aceptados. Al elegir una se ve su lista y su
## progreso. Se abre en cualquier sitio; para dejar un encargo hay que estar en la cabaña.

signal abandon_requested(contract: ContractDefinition)
signal collect_requested(contract: ContractDefinition)

@export var session: SpikeSession

## Hoja que se está viendo, o null.
var opened: ContractDefinition

@onready var _list: VBoxContainer = %List
@onready var _empty: Label = %Empty
@onready var _detail: OrderDetail = %Detail


func _ready() -> void:
	visible = false
	(%Close as Button).pressed.connect(close)
	(%Close as Button).mouse_entered.connect((%Close as Button).grab_focus)
	var map := Button.new()
	map.name = "Map"
	map.text = "Mapa"
	map.position = Vector2(214.0, 602.0)
	map.size = Vector2(170.0, 58.0)
	map.pressed.connect(open_map)
	map.mouse_entered.connect(map.grab_focus)
	%Close.get_parent().add_child(map)


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


## Antes que los botones, porque el tabulador también sirve para moverse entre ellos.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("portfolio"):
		return
	if visible:
		close()
	elif session.board.visible and not session.board.is_busy():
		session.board.close()
		open()
	elif not get_tree().paused and session.mode != SpikeSession.Mode.OBSERVING \
			and not session.contract_list.is_empty():
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("map"):
		open_map()
		get_viewport().set_input_as_handled()
	elif visible and (event.is_action_pressed("pause_menu") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh(null)


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## El mapa va doblado en el portafolios.
func open_map() -> void:
	close()
	session.expedition_map.open()


func open_sheet(contract: ContractDefinition) -> void:
	opened = contract
	_detail.visible = true
	_empty.visible = false
	_detail.torn = true
	_detail.fill(contract, session)
	var place: Place = session.get_near_board()
	if place == null or not place.gives_contracts or contract.giver != place.place_id:
		_detail.add_text("Para dejarlo, abre el portafolios junto al tablón %s." % session.find_place(contract.giver).get_name_with_of())
	elif session.contracts.get_delivered(contract) > 0.0:
		_detail.add_action("Dejarlo aquí y cobrar %d €" % session.contracts.get_payment(contract),
				_act.bind(collect_requested))
	else:
		_detail.add_action("Devolver al tablón", _act.bind(abandon_requested))


func _refresh(selected: ContractDefinition) -> void:
	opened = null
	_detail.visible = false
	_empty.visible = true
	_empty.text = "Elige un contrato para ver su progreso." if not session.contracts.active.is_empty() \
			else "No llevas ningún contrato. Se aceptan en el tablón de la cabaña."
	HudStyle.clear(_list)
	for contract: ContractDefinition in session.contracts.active:
		var sheet: OrderSheet = OrderSheet.create_compact(contract, ContractStep.get_progress(contract, session))
		sheet.pressed.connect(open_sheet.bind(contract))
		_list.add_child(sheet)
	if selected != null:
		open_sheet(selected)
	var first: Control = _list.get_child(0) if _list.get_child_count() > 0 else %Close
	first.grab_focus()


func _act(request: Signal) -> void:
	request.emit(opened)
	_refresh.call_deferred(null)
