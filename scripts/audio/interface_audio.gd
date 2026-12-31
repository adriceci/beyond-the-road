class_name InterfaceAudio
extends AudioModule
## Avisos, menús, encargos y música. Sigue sonando con el juego en pausa.

const BUS: StringName = &"Interfaz"
const LEVEL_DB: float = -18.0
const MUSIC_DB: float = -14.0
const DENIED_GAP_SECONDS: float = 0.3
const WINDOW_FADE_SECONDS: float = 0.3

var _own_board := SoundBoard.new()
var _tool: ToolDefinition
var _money: int = 0
var _active: int = 0
var _delivered: float = 0.0
## Encargos con los que ya se ha oído la llegada.
var _arrived: Dictionary[String, bool] = {}
var _denied_wait: float = 0.0
var _focused: bool = true


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _prepare() -> void:
	_own_board.voices = 6
	add_child(_own_board)
	board = _own_board
	session.tools.use_denied.connect(_deny)
	session.carrier.message_changed.connect(func(_text: String) -> void: _deny())
	session.background_save_finished.connect(func(result: SaveResult) -> void:
		board.play(&"ui_saved" if result.ok else &"ui_denied", BUS, LEVEL_DB))
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	resync()


func resync() -> void:
	_tool = session.tools.current
	_money = session.contracts.money
	_active = session.contracts.active.size()
	_delivered = session.delivered.get_total_mass()
	_arrived.clear()
	for contract: ContractDefinition in _get_arrivals():
		_arrived[contract.contract_id] = true


func count_playing() -> int:
	return board.count_playing()


func update(delta: float) -> void:
	_denied_wait = maxf(_denied_wait - delta, 0.0)
	if session.tools.current != _tool:
		_tool = session.tools.current
		if session.mode == SpikeSession.Mode.WALKING:
			board.play(&"ui_select", BUS, LEVEL_DB)
	_update_contracts()
	var gain: float = move_toward(AudioSettings.window_gain, 1.0 if _focused else 0.0, delta / WINDOW_FADE_SECONDS)
	if gain != AudioSettings.window_gain:
		AudioSettings.window_gain = gain


func _update_contracts() -> void:
	var book: ContractBook = session.contracts
	var delivered: float = session.delivered.get_total_mass()
	if book.active.size() > _active:
		board.play(&"ui_accepted", BUS, LEVEL_DB + 4.0)
	if delivered > _delivered:
		board.play(&"ui_delivered", BUS, LEVEL_DB + 6.0)
	if book.money != _money:
		board.play(&"ui_money", BUS, LEVEL_DB + 2.0)
		# La música es para los encargos, no para cada venta del taller.
		if book.money > _money and book.active.size() < _active:
			_play_music(&"music_paid")
	_active = book.active.size()
	_delivered = delivered
	_money = book.money
	for contract: ContractDefinition in _get_arrivals():
		if not _arrived.has(contract.contract_id):
			_arrived[contract.contract_id] = true
			_play_music(&"music_arrival")
	for id: String in _arrived.keys():
		# Al terminar un encargo se olvida, por si se vuelve a aceptar.
		if not book.active.any(func(contract: ContractDefinition) -> bool: return contract.contract_id == id):
			_arrived.erase(id)


## Sin el cambio de tono al azar de los demás sonidos: la música va siempre afinada.
func _play_music(piece: StringName) -> void:
	var player: AudioStreamPlayer3D = board.play(piece, &"Musica", MUSIC_DB)
	if player != null:
		player.pitch_scale = 1.0


## Encargos en curso cuyo destino es donde está el vehículo, sin contar el sitio de salida.
func _get_arrivals() -> Array[ContractDefinition]:
	return session.contracts.active.filter(func(contract: ContractDefinition) -> bool:
		var place: Place = session.find_place(contract.destination)
		return place != null and contract.giver != contract.destination and place.is_in_zone(session.vehicle.global_position))


func _deny() -> void:
	if _denied_wait <= 0.0:
		_denied_wait = DENIED_GAP_SECONDS
		board.play(&"ui_denied", BUS, LEVEL_DB)


func _on_focus_changed(control: Control) -> void:
	board.play(&"ui_move", BUS, LEVEL_DB - 4.0)
	if control is BaseButton and not (control as BaseButton).pressed.is_connected(_on_pressed):
		(control as BaseButton).pressed.connect(_on_pressed)


func _on_pressed() -> void:
	board.play(&"ui_choose", BUS, LEVEL_DB)


func _process(delta: float) -> void:
	if session != null:
		update(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
