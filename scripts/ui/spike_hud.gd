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

## A esta distancia del tramo por arreglar se ve cuánto falta.
const WORK_NEAR_M: float = 12.0

var _inspecting: bool = false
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
@onready var _drive: Dashboard = %Drive
@onready var _ground: GroundPanel = %Ground
@onready var _repair: PanelContainer = %Repair
@onready var _repair_view: ConditionView = %RepairCondition
@onready var _ring: WorkRing = %WorkRing
@onready var _hint: HBoxContainer = %Hint
@onready var _contract: VBoxContainer = %Contract
@onready var _objective: Label = %Objective
@onready var _mark: DestinationMark = %DestinationMark
@onready var _compass: Compass = %Compass
@onready var _minimap: Minimap = %Minimap
@onready var _tips: Tips = %Tips


func _ready() -> void:
	var screen: Control = $Screen
	screen.theme = HudStyle.shrink(screen.theme, HudStyle.PLAY_SCALE)
	var glyph: Control = InputGlyph.create("use_tool", HudStyle.PLAY_SCALE)
	_tool_glyph.add_child(glyph)
	_tool_glyph.move_child(glyph, 0)
	_hint.add_child(HudStyle.make_label("Menú y controles", &"Outlined"))
	_hint.add_child(InputGlyph.create("pause_menu", HudStyle.PLAY_SCALE))
	%PortfolioKey.add_child(InputGlyph.create("portfolio", HudStyle.PLAY_SCALE))
	%PortfolioKey.add_child(HudStyle.make_label("Ver contratos", &"Outlined"))
	# La sesión crea los inventarios al empezar, después de que exista la interfaz.
	session.ready.connect(_create_rows)
	session.ready.connect(func() -> void: _minimap.view.map = session.region_map)
	session.ready.connect(func() -> void: _tips.setup(session))


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS if not text.is_empty() else 0.0


## Enseña o esconde los datos del suelo señalado.
func toggle_ground() -> void:
	_inspecting = not _inspecting


## El último aviso, aunque ya no se vea.
func get_message() -> String:
	return _message.text


func _create_rows() -> void:
	_drive.condition.setup(session)
	_repair_view.setup(session)
	var palette: MaterialPalette = session.terrain.palette
	_rows = [LoadRow.new("Mochila", session.pack, palette), LoadRow.new("Pala", session.shovel, palette),
			LoadRow.new("Vehículo", session.cargo, palette)]
	for row: LoadRow in _rows:
		_load_rows.add_child(row)


## Los dibujos de los botones son los de lo que se está usando.
func _input(event: InputEvent) -> void:
	if InputSetup.notice(event):
		_actions.refresh()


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
	_compass.visible = (walking or driving) and GameSettings.is_on("compass")
	if _compass.visible:
		_compass.show_view(session, session.region_map.marker)
	_minimap.visible = driving and GameSettings.is_on("minimap") and session.region_map.is_complete
	if _minimap.visible:
		_minimap.show_around(session.vehicle)
	_tips.update(delta)
	_drive.visible = driving
	if driving:
		_drive.lights_on = session.lights.is_on
		_drive.update_from(session.vehicle, delta)
	# A pie, junto al vehículo, que es donde se repara.
	_repair.visible = walking and session.is_near_vehicle()
	if _repair.visible:
		_repair_view.update()
	_tool.visible = walking
	_ring.visible = walking
	_detail.visible = false
	_ground.visible = walking and _inspecting
	if _ground.visible:
		_ground.show_point(session.terrain, session.tools)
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
	# Primero hay que dejar el vehículo en la zona; después, o para aceptar, ir al tablón.
	var to_board: bool = session.contracts.active.is_empty() or place.is_in_zone(session.vehicle.global_position)
	var target: Vector3 = place.board.global_position if to_board else place.zone.global_position
	_objective.text = "%s · %s" % [place.get_short_name(), _format_distance(body.global_position, target)]
	var work: ContractDefinition = session.get_road_work()
	if work != null:
		var spot: Vector3 = session.get_road_place(work)
		var away: float = body.global_position.distance_to(spot)
		# Manda lo que esté más cerca: el tramo o el destino.
		if not work.is_road_work():
			target = spot + Vector3.UP
			_objective.text = "%s · %s" % [SiteWork.get_spot_name(work, session), _format_distance(body.global_position, spot)]
		elif away < body.global_position.distance_to(target):
			target = spot
			_objective.text = "Tramo firme · %d de %d %%" % [roundi(session.get_road_share(work) * 100.0),
				roundi(work.required_share * 100.0)] if away < WORK_NEAR_M else "Barro · %s" % _format_distance(body.global_position, spot)
	_mark.point_to(target, get_viewport().get_camera_3d())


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


func _update_tool() -> void:
	var tools: ToolController = session.tools
	_tool_bar.show_tools(tools)
	_tool_name.text = tools.current.display_name
	if tools.is_loosening(tools.current):
		_tool_name.text = "Pico: aflojar el suelo"
	if tools.hands.is_holding():
		_tool_name.text = "Dejar la piedra"
	elif tools.current.action == ToolDefinition.Action.HANDS and is_instance_valid(tools.aimed_stone):
		_tool_name.text = "Coger la piedra"
	elif tools.current.action == ToolDefinition.Action.WINCH:
		_tool_name.text = "Enganchar el cable"
	elif tools.current.action == ToolDefinition.Action.PROBE:
		_tool_name.text = "Clavar la varilla"
	elif tools.current.action == ToolDefinition.Action.PLANKS:
		_tool_name.text = "Poner una plancha" if tools.aimed_plank == null else "Recoger la plancha"
	_ring.progress = session.repairs.progress if session.repairs.is_working() \
			else tools.progress if tools.is_using() else -1.0
	_detail.text = _get_detail()
	_detail.visible = not _detail.text.is_empty()


## Lo que hace falta saber de lo que se está señalando, o una cadena vacía.
func _get_detail() -> String:
	var tools: ToolController = session.tools
	if tools.current.action == ToolDefinition.Action.WINCH:
		return "Cable: %.0f de %.0f m" % [session.winch.get_length(), Winch.MAX_LENGTH_M] \
				if session.winch.is_attached() else ""
	if tools.current.action == ToolDefinition.Action.PLANKS:
		return "Llevas %d de %d" % [session.terrain.planks.get_left(), Planks.COUNT]
	if not session.carrier.is_holding() and session.is_on_foot() and SiteWork.find_broken(Vector2(session.player.global_position.x,
			session.player.global_position.z), SiteWork.FENCE_REACH_M, session.terrain) != null:
		return "Está roto. Arrastra hasta aquí un tronco de %.0f kg o más para reponerlo" % SiteWork.FENCE_KG
	if session.carrier.is_holding():
		return "Arrastras un tronco de %.0f kg" % session.carrier.held.mass
	if tools.current.action == ToolDefinition.Action.BREAK and tools.aimed_obstacle != null:
		return "Roca de %.0f kg, rota al %d %%" % [
			tools.aimed_obstacle.get_rock_mass(), roundi(tools.aimed_obstacle.damage * 100.0)]
	if tools.hands.is_holding():
		return "Llevas una piedra de %.0f kg" % tools.hands.held.get_mass()
	if is_instance_valid(tools.aimed_stone):
		return "Piedra de %.0f kg" % tools.aimed_stone.get_mass()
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
			_add_cable_actions(rows)
			if session.can_exit_vehicle():
				rows.append(PackedStringArray(["Bajar", "interact"]))
			return rows
	var stone: bool = session.tools.hands.is_holding()
	var holding: bool = session.carrier.is_holding()
	var deposit_id: int = session.tools.get_deposit_material()
	if deposit_id != 0 and not holding and not stone:
		rows.append(PackedStringArray(["Depositar %s" % session.get_material_name(deposit_id), "deposit"]))
	if session.get_carried_materials().size() > 1:
		rows.append(PackedStringArray(["Cambiar a %s" % session.get_material_name(session.get_next_material()), "next_material"]))
	_add_cable_actions(rows)
	if session.get_mendable() != null:
		rows.append(PackedStringArray(["Reponer lo roto con este tronco", "interact"]))
	elif holding and session.carrier.find_bed() is Transform3D:
		rows.append(PackedStringArray(["Asentar el tronco atravesado", "interact"]))
	if holding:
		rows.append(PackedStringArray(["Soltar el tronco", "drag_log"]))
	elif not stone and not session.winch.is_attached() and session.carrier.can_grab(session.carrier.find_log()):
		rows.append(PackedStringArray(["Arrastrar el tronco", "drag_log"]))
	if session.is_near_vehicle():
		if session.cargo.get_free_capacity() > 0.0 and not (session.shovel.is_empty() and session.pack.is_empty()):
			rows.append(PackedStringArray(["Dejar en el vehículo", "load_cargo"]))
		if session.has_loose_cargo():
			if session.pack.get_free_capacity() > 0.0:
				rows.append(PackedStringArray(["Coger del vehículo", "unload_cargo"]))
			rows.append(PackedStringArray(["Volcar detrás", "dump_cargo"]))
		var fault: int = session.repairs.find_fault()
		if fault >= 0 and session.can_repair():
			rows.append(PackedStringArray([session.repairs.describe_fault(), "repair"]))
		if session.vehicle.jack.is_up():
			rows.append(PackedStringArray(["Bajar el gato", "jack"]))
		if session.get_near_board() == null and session.get_near_bench() == null:
			rows.append(PackedStringArray(["Subir", "interact"]))
	if session.get_near_board() != null:
		rows.append(PackedStringArray(["Mirar el tablón", "interact"]))
	elif session.get_near_bench() != null:
		rows.append(PackedStringArray(["Abrir el taller", "interact"]))
	return rows


func _add_cable_actions(rows: Array[PackedStringArray]) -> void:
	if session.winch.is_attached():
		rows.append(PackedStringArray(["Recoger cable", "winch"]))
		rows.append(PackedStringArray(["Soltar el cable", "drag_log"]))
