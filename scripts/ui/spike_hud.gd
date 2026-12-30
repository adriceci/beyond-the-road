class_name SpikeHud
extends CanvasLayer
## Interfaz durante el juego. Enseña solo lo que sirve en cada momento: la carga si se
## lleva algo y las teclas si su acción es posible. El diseño está en docs/hud.md.

const MESSAGE_SECONDS: float = 3.0
## Tiempo que se recuerda al empezar dónde están los controles.
const HINT_SECONDS: float = 10.0

static var observing_actions: Array[PackedStringArray] = [
	PackedStringArray(["Excavar", "use_tool"]),
	PackedStringArray(["Depositar", "run", "use_tool"]),
	PackedStringArray(["Girar", "deposit"]),
	PackedStringArray(["Desplazar", "Botón central"]),
	PackedStringArray(["Acercar o alejar", "next_tool"]),
	PackedStringArray(["Volver", "toggle_observer"]),
]

@export var session: SpikeSession

var _message_left: float = 0.0
var _hint_left: float = HINT_SECONDS
var _rows: Array[LoadRow] = []

@onready var _loads: PanelContainer = %Loads
@onready var _load_rows: VBoxContainer = %LoadRows
@onready var _message: Label = %Message
@onready var _detail: Label = %Detail
@onready var _tool: VBoxContainer = %Tool
@onready var _tool_glyph: HBoxContainer = %ToolGlyph
@onready var _tool_name: Label = %ToolName
@onready var _tool_bar: ToolBar = %ToolBar
@onready var _actions: ActionList = %Actions
@onready var _drive: PanelContainer = %Drive
@onready var _speed: Label = %Speed
@onready var _grip: Label = %Grip
@onready var _gauge: WheelGauge = %WheelGauge
@onready var _ring: WorkRing = %WorkRing
@onready var _hint: HBoxContainer = %Hint
@onready var _contract: VBoxContainer = %Contract
@onready var _contract_title: Label = %ContractTitle
@onready var _objective: Label = %Objective
@onready var _portfolio_key: HBoxContainer = %PortfolioKey
@onready var _mark: DestinationMark = %DestinationMark


func _ready() -> void:
	var glyph: Control = InputGlyph.create("use_tool")
	_tool_glyph.add_child(glyph)
	_tool_glyph.move_child(glyph, 0)
	_hint.add_child(HudStyle.make_label("Menú y controles", &"Outlined"))
	_hint.add_child(InputGlyph.create("pause_menu"))
	_portfolio_key.add_child(InputGlyph.create("portfolio"))
	_portfolio_key.add_child(HudStyle.make_label("Ver contratos", &"Outlined"))
	# La sesión crea los inventarios al empezar, después de que exista la interfaz.
	session.ready.connect(_create_rows)


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS if not text.is_empty() else 0.0


## El último aviso, aunque ya no se vea.
func get_message() -> String:
	return _message.text


func _create_rows() -> void:
	var palette: MaterialPalette = session.terrain.palette
	_rows = [LoadRow.new("Mochila", session.pack, palette), LoadRow.new("Pala", session.shovel, palette),
			LoadRow.new("Vehículo", session.cargo, palette)]
	for row: LoadRow in _rows:
		_load_rows.add_child(row)


func _process(delta: float) -> void:
	var walking: bool = session.mode == SpikeSession.Mode.WALKING
	var driving: bool = session.mode == SpikeSession.Mode.DRIVING
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_hint_left -= delta
	_hint.visible = _hint_left > 0.0
	_update_contract(walking or driving)
	_update_loads(walking, driving)
	_actions.show_actions(_get_actions())
	_drive.visible = driving
	if driving:
		_update_drive(delta)
	_tool.visible = walking
	_ring.visible = walking
	_detail.visible = false
	if walking:
		_update_tool()


## Qué hay que hacer ahora y dónde. Observando no se ve: ahí mandan los datos técnicos.
func _update_contract(playing: bool) -> void:
	var place: Place = session.get_destination()
	_contract.visible = playing and place != null
	_mark.visible = _contract.visible
	if not _contract.visible:
		return
	var body: Node3D = session.player if session.is_on_foot() else session.vehicle
	var target: Vector3 = place.zone.global_position
	var here: Array[ContractDefinition] = session.get_active_for(place)
	_portfolio_key.visible = not session.contracts.active.is_empty()
	_contract_title.text = "Contratos" if here.is_empty() else _get_contract_lines()
	var parked: bool = place.is_in_zone(session.vehicle.global_position)
	if here.is_empty() or (parked and _can_hand_over(here)):
		target = place.board.global_position
		_objective.text = "Mira el tablón %s" % place.get_name_with_of()
	elif parked:
		# Ya se está donde hay que entregar, pero sin nada que entregar.
		_mark.visible = false
		_objective.text = "Consigue lo que falta para entregarlo aquí"
		return
	elif place.is_in_zone(body.global_position):
		_objective.text = "Trae el vehículo a la zona marcada"
	else:
		var text: String = here[0].objective if session.contracts.active.size() == 1 \
				else "Ve hasta %s" % place.display_name
		_objective.text = "%s · %s" % [text, _format_distance(body.global_position, target)]
	_mark.point_to(target, get_viewport().get_camera_3d())


## Un encargo por línea, con lo que falta contando lo que ya va en el vehículo.
func _get_contract_lines() -> String:
	var lines := PackedStringArray()
	for contract: ContractDefinition in session.contracts.active:
		var missing: float = session.contracts.get_missing(contract) - session.get_deliverable(contract)
		lines.append(contract.title if missing < 0.5 else "%s · Faltan %.0f kg" % [contract.title, missing])
	return "\n".join(lines)


func _can_hand_over(list: Array[ContractDefinition]) -> bool:
	for contract: ContractDefinition in list:
		if contract.required_kg <= 0.0 or session.get_deliverable(contract) > 0.0:
			return true
	return false


## De lejos se redondea: el número no tiene que bailar.
func _format_distance(from: Vector3, to: Vector3) -> String:
	var meters: float = Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
	return "%d m" % (roundi(meters / 10.0) * 10 if meters > 50.0 else roundi(meters))


func _update_loads(walking: bool, driving: bool) -> void:
	var any: bool = false
	for row: LoadRow in _rows:
		var in_reach: bool = walking
		if row.inventory == session.cargo:
			in_reach = driving or (walking and session.is_near_vehicle())
		row.visible = in_reach and not row.inventory.is_empty()
		any = any or row.visible
	_loads.visible = any


func _update_drive(delta: float) -> void:
	_gauge.update_from(session.vehicle, delta)
	_speed.text = "%.0f" % absf(session.vehicle.get_forward_speed() * 3.6)
	var worst: WheelGauge.Grip = _gauge.get_worst()
	_grip.text = WheelGauge.NAMES[worst]
	# Algo más claro que el de las ruedas, para que se lea sobre el panel.
	_grip.add_theme_color_override("font_color", WheelGauge.get_color(worst).lightened(0.15))


func _update_tool() -> void:
	var tools: ToolController = session.tools
	_tool_bar.show_tools(tools)
	_tool_name.text = tools.current.display_name
	_ring.progress = tools.progress if tools.is_using() else -1.0
	_detail.text = _get_detail()
	_detail.visible = not _detail.text.is_empty()


## Lo que hace falta saber de lo que se está señalando, o una cadena vacía.
func _get_detail() -> String:
	var tools: ToolController = session.tools
	if session.carrier.is_holding():
		return "Arrastras un tronco de %.0f kg" % session.carrier.held.mass
	if tools.current.action == ToolDefinition.Action.BREAK and tools.aimed_obstacle != null:
		return "Roca de %.0f kg, rota al %d %%" % [
			tools.aimed_obstacle.get_rock_mass(), roundi(tools.aimed_obstacle.damage * 100.0)]
	if tools.current.action == ToolDefinition.Action.EXTRACT and tools.aimed_obstacle != null:
		var stump: Obstacle = tools.aimed_obstacle
		if stump.can_dig_out():
			return "Tocón suelto al %d %%" % roundi(stump.damage * 100.0)
		return "Tocón de %.0f cm. Con la pala salen hasta %.0f cm" % [
			stump.cut_height * 100.0, stump.get_max_diggable_height() * 100.0]
	if tools.current.action != ToolDefinition.Action.SAW:
		return ""
	var lines := PackedStringArray()
	if tools.get_cut_depth() > 0.0 and not tools.is_using():
		lines.append("Cortado al %d %%" % roundi(tools.get_cut_depth() * 100.0))
	# Qué quedará si se corta por la línea, para saber si se podrá arrastrar.
	if is_instance_valid(tools.aimed_log):
		var wood: WoodLog = tools.aimed_log
		if Timber.can_cut(wood):
			var first: float = wood.mass * tools.aimed_along / wood.length
			lines.append("Trozos de %.0f y %.0f kg. Se arrastran hasta %.0f kg" % [
				first, wood.mass - first, LogCarrier.MAX_MASS_KG])
	elif tools.aimed_obstacle != null:
		lines.append("Corte a %.0f cm del suelo%s" % [tools.aimed_along * 100.0,
			_get_stump_warning(tools.aimed_obstacle, tools.aimed_along)])
	return "\n".join(lines)


## Lo que no se podrá hacer con un tocón de esa altura.
func _get_stump_warning(trunk: Obstacle, height: float) -> String:
	if height > trunk.get_max_diggable_height():
		return ": el tocón cortará el paso y no saldrá con la pala"
	return ": el tocón cortará el paso" if height > Obstacle.PASSABLE_STUMP_M else ""


## Acciones posibles ahora mismo. La lista completa está en el menú de pausa.
func _get_actions() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	match session.mode:
		SpikeSession.Mode.OBSERVING:
			return observing_actions
		SpikeSession.Mode.DRIVING:
			if session.can_exit_vehicle():
				rows.append(PackedStringArray(["Bajar", "interact"]))
			return rows
	var holding: bool = session.carrier.is_holding()
	var deposit_id: int = session.tools.get_deposit_material()
	if deposit_id != 0 and not holding:
		rows.append(PackedStringArray(["Depositar %s" % session.get_material_name(deposit_id), "deposit"]))
	if session.get_carried_materials().size() > 1:
		rows.append(PackedStringArray(["Cambiar a %s" % session.get_material_name(session.get_next_material()), "next_material"]))
	if holding:
		rows.append(PackedStringArray(["Soltar el tronco", "drag_log"]))
	elif session.carrier.can_grab(session.carrier.find_log()):
		rows.append(PackedStringArray(["Arrastrar el tronco", "drag_log"]))
	if session.is_near_vehicle():
		if session.cargo.get_free_capacity() > 0.0 and not (session.shovel.is_empty() and session.pack.is_empty()):
			rows.append(PackedStringArray(["Dejar en el vehículo", "load_cargo"]))
		if session.has_loose_cargo():
			if session.pack.get_free_capacity() > 0.0:
				rows.append(PackedStringArray(["Coger del vehículo", "unload_cargo"]))
			rows.append(PackedStringArray(["Volcar detrás", "dump_cargo"]))
		if session.get_near_board() == null:
			rows.append(PackedStringArray(["Subir", "interact"]))
	if session.get_near_board() != null:
		rows.append(PackedStringArray(["Mirar el tablón", "interact"]))
	return rows
