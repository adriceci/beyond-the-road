class_name ContractBoard
extends CanvasLayer
## Tablón de encargos: cada uno es una hoja clavada. Al elegir una se amplía, y al aceptarla
## se arranca. Detiene el juego mientras se lee y avisa a la sesión de lo que se elige; no
## cambia los encargos por su cuenta.

signal accept_requested(contract: ContractDefinition)
signal deliver_requested(contract: ContractDefinition)
signal collect_requested(contract: ContractDefinition)
signal complete_all_requested

const ZOOM_SECONDS: float = 0.16
const LAYOUT_FRAMES: int = 3
const TEAR_SECONDS: float = 0.42
const SHEET_TOP: float = 128.0
const MAX_SPACING: float = 380.0
## Las que caben sin taparse.
const SHEETS_PER_PAGE: int = 4
## Cada hoja cuelga un poco torcida, siempre igual.
const TILTS: Array[float] = [-0.045, 0.03, -0.02, 0.05]

## Hoja ampliada, o null.
var opened: ContractDefinition

var _page: int = 0
var _place: Place
var _session: SpikeSession
## Una hoja se está arrancando: hasta que acabe no se atiende nada más.
var _tearing: bool = false
var _tween: Tween

var _forecast: Label

@onready var _surface: Control = %Surface
@onready var _title: Label = %Title
@onready var _sheets: Control = %Sheets
@onready var _notice: Label = %Notice
@onready var _answers: HBoxContainer = %Answers
@onready var _shade: ColorRect = %DetailShade
@onready var _detail: OrderDetail = %Detail


func _ready() -> void:
	visible = false
	var note := PanelContainer.new()
	note.name = "Forecast"
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	note.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	note.offset_right = -30.0
	note.offset_top = 22.0
	_forecast = HudStyle.make_label("", &"Small")
	note.add_child(_forecast)
	_surface.add_child(note)
	_surface.move_child(note, _sheets.get_index())


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func open(place: Place, session: SpikeSession) -> void:
	_place = place
	_session = session
	_title.text = "Contratos %s" % place.get_name_with_of() if place.gives_contracts \
			else "Entregas en %s" % place.display_name
	_page = 0
	_forecast.text = describe_forecast(session.weather)
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_board("")


## Una línea para ahora y otra para lo que viene, con horas redondas: es una previsión.
static func describe_forecast(weather: Weather) -> String:
	var parts: Array[Vector2] = weather.get_forecast()
	var lines := PackedStringArray(["Ahora: %s, hasta las %02d" % [Weather.NAMES[int(parts[0].x)].to_lower(), roundi(parts[0].y) % 24]])
	for i: int in range(1, parts.size()):
		lines.append("%s: %s, hasta las %02d" % ["Luego" if i == 1 else "Más tarde", Weather.NAMES[int(parts[i].x)].to_lower(), roundi(parts[i].y) % 24])
	return "\n".join(lines)


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func is_busy() -> bool:
	return _tearing


## Amplía una hoja del tablón.
func open_sheet(contract: ContractDefinition) -> void:
	if _tearing:
		return
	opened = contract
	_fill_detail()
	_shade.visible = true
	_detail.torn = false
	_detail.visible = true
	_detail.modulate.a = 0.0
	# Hacen falta unos fotogramas para saber cuánto ocupa el texto.
	for i: int in LAYOUT_FRAMES:
		await get_tree().process_frame
	if opened != contract or _tearing:
		return
	var sheet: Control = _sheets.get_node(contract.contract_id)
	var place: Vector2 = _get_detail_place()
	_detail.pivot_offset = _detail.size * 0.5
	_detail.position = sheet.get_global_transform() * (sheet.size * 0.5) - _detail.pivot_offset
	_detail.rotation = sheet.rotation
	_detail.scale = Vector2.ONE * sheet.size.y / _detail.size.y
	_detail.modulate.a = 1.0
	_restart_tween().set_parallel()
	_tween.tween_property(_detail, "position", place, ZOOM_SECONDS)
	_tween.tween_property(_detail, "rotation", 0.0, ZOOM_SECONDS)
	_tween.tween_property(_detail, "scale", Vector2.ONE, ZOOM_SECONDS)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event.is_action_pressed("pause_menu") or event.is_action_pressed("interact")):
		return
	get_viewport().set_input_as_handled()
	if _tearing:
		return
	if opened != null:
		_show_board("")
	else:
		close()


## Vuelve a clavar las hojas. notice es el resultado de la última elección.
func _show_board(notice: String) -> void:
	opened = null
	_tearing = false
	_shade.visible = false
	_detail.visible = false
	HudStyle.clear(_sheets)
	HudStyle.clear(_answers)
	var whole: Array[ContractDefinition] = _get_list()
	var pages: int = maxi(ceili(whole.size() / float(SHEETS_PER_PAGE)), 1)
	_page = _page % pages
	var list: Array[ContractDefinition] = whole.slice(_page * SHEETS_PER_PAGE, (_page + 1) * SHEETS_PER_PAGE)
	if notice.is_empty():
		notice = _get_hint(list)
	_notice.text = notice
	for i: int in list.size():
		_pin(list[i], i, list.size())
	if _place.place_id != "cabin":
		_add_complete_all()
	if pages > 1:
		_add_answer("Más hojas (%d de %d)" % [_page + 1, pages], func() -> void:
			_page += 1
			_show_board.call_deferred(""))
	_add_answer("Cerrar", close)
	for item: Node in _sheets.get_children() + _answers.get_children():
		if item is Button:
			(item as Button).grab_focus()
			break


## Si no caben todas, lo hecho deja sitio a lo nuevo.
func _get_list() -> Array[ContractDefinition]:
	if not _place.gives_contracts:
		return _session.get_active_for(_place)
	var book: ContractBook = _session.contracts
	var list: Array[ContractDefinition] = book.get_offered().filter(func(contract: ContractDefinition) -> bool:
		return contract.giver == _place.place_id or _ends_here(contract))
	if list.size() <= SHEETS_PER_PAGE:
		return list
	return list.filter(func(contract: ContractDefinition) -> bool:
		return book.get_state(contract) == ContractBook.State.OPEN or _ends_here(contract))


## Está en curso y se entrega en este mismo sitio.
func _ends_here(contract: ContractDefinition) -> bool:
	return _session.contracts.active.has(contract) and contract.destination == _place.place_id


func _get_hint(list: Array[ContractDefinition]) -> String:
	if _place.gives_contracts:
		var book: ContractBook = _session.contracts
		var missing: int = book.get_missing_reputation()
		return "%s · Reputación %d%s" % [ContractBook.LEVEL_NAMES[book.get_level()], book.reputation,
				". Con %d más llegarán otros encargos" % missing if missing > 0 else ""]
	if list.is_empty():
		return "No llevas ningún contrato para este sitio. Se aceptan en la cabaña."
	if not _place.is_in_zone(_session.vehicle.global_position):
		return "Deja el vehículo en la zona marcada para entregar."
	return "Elige una hoja para entregar."


## De las hojas que ya se han arrancado solo queda la tira de arriba.
func _pin(contract: ContractDefinition, index: int, count: int) -> void:
	var item: Control
	if _place.gives_contracts and contract.giver == _place.place_id and _session.contracts.get_state(contract) != ContractBook.State.OPEN and not _ends_here(contract):
		item = TornScrap.new()
	else:
		var sheet: OrderSheet = OrderSheet.create_pinned(contract)
		sheet.pressed.connect(open_sheet.bind(contract))
		item = sheet
	var spacing: float = minf(MAX_SPACING, _surface.size.x / count)
	_hang(item, Vector2(_surface.size.x * 0.5 + (index - (count - 1) * 0.5) * spacing - item.size.x * 0.5, SHEET_TOP),
			TILTS[index % TILTS.size()])


func _hang(item: Control, at: Vector2, tilt: float) -> void:
	item.position = at
	item.rotation = tilt
	_sheets.add_child(item)


func _add_complete_all() -> void:
	var ready_now: Array[ContractDefinition] = _session.get_completable()
	if ready_now.size() < 2:
		return
	var total: int = 0
	for contract: ContractDefinition in ready_now:
		total += contract.reward
	_add_answer("Completar los %d y cobrar %d €" % [ready_now.size(), total], func() -> void:
		complete_all_requested.emit()
		_show_board.call_deferred(_session.hud.get_message()))


func _add_answer(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	_answers.add_child(button)


func _fill_detail() -> void:
	_detail.fill(opened, _session)
	if _place.gives_contracts and not _session.contracts.active.has(opened):
		var problem: String = _session.get_accept_problem(opened)
		if problem.is_empty():
			_detail.add_action("Aceptar", _accept)
		else:
			_detail.add_text(problem)
	elif not _place.is_in_zone(_session.vehicle.global_position):
		_detail.add_text("Deja el vehículo en la zona marcada para entregar.")
	else:
		_add_delivery(_session.get_deliverable(opened))
	_detail.add_action("Volver al tablón", _show_board.bind("").call_deferred)
	_detail.buttons[0].grab_focus.call_deferred()


## Lo que se puede hacer con lo que lleva el vehículo. Si no llega, se elige entre cobrar
## una parte o seguir.
func _add_delivery(carried: float) -> void:
	var book: ContractBook = _session.contracts
	var collect: Callable = _deliver.bind(collect_requested)
	var problem: String = SiteWork.get_problem(opened, _session)
	if not problem.is_empty():
		_detail.add_text(problem)
	elif opened.required_kg <= 0.0:
		_detail.add_action("Terminar y cobrar %d €" % opened.reward, collect)
	elif book.get_missing(opened) - carried <= ContractBook.MIN_MISSING_KG:
		_detail.add_action("Entregar %.0f kg y cobrar %d €" % [carried, opened.reward], collect)
	elif carried > 0.0:
		_detail.add_action("Entregar %.0f kg y volver a por más" % carried, _deliver.bind(deliver_requested))
		_detail.add_action("Entregar %.0f kg y cobrar ya %d €" % [carried, book.get_payment(opened, carried)], collect)
	elif book.get_delivered(opened) > 0.0:
		_detail.add_action("Cobrar ya %d €" % book.get_payment(opened), collect)
	else:
		_detail.add_text("No hay troncos en la zona marcada." if opened.wood else "El vehículo no trae nada para este contrato.")


func _accept() -> void:
	if _tearing:
		return
	accept_requested.emit(opened)
	if not _session.contracts.active.has(opened):
		_show_board.call_deferred(_session.hud.get_message())
		return
	# Un tirón corto y la hoja sale del tablón. Debajo queda la tira de la chincheta.
	_tearing = true
	var sheet: Control = _sheets.get_node(opened.contract_id)
	sheet.visible = false
	_hang(TornScrap.new(), sheet.position, sheet.rotation)
	_detail.torn = true
	var place: Vector2 = _get_detail_place()
	_restart_tween()
	_detail.scale = Vector2.ONE
	_tween.tween_property(_detail, "position", place + Vector2(0.0, 34.0), TEAR_SECONDS * 0.3)
	_tween.parallel().tween_property(_detail, "rotation", 0.07, TEAR_SECONDS * 0.3)
	_tween.tween_property(_detail, "position", place + Vector2(260.0, 1000.0), TEAR_SECONDS * 0.7) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_detail, "rotation", 0.4, TEAR_SECONDS * 0.7)
	_tween.tween_callback(func() -> void: _show_board(_session.hud.get_message()))


func _deliver(request: Signal) -> void:
	request.emit(opened)
	_show_board.call_deferred(_session.hud.get_message())


func _get_detail_place() -> Vector2:
	return ((_detail.get_parent() as Control).size - _detail.size) * 0.5


func _restart_tween() -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	return _tween
