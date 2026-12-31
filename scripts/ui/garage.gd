class_name Garage
extends CanvasLayer
## Taller de la cabaña: se compran y se venden herramientas, repuestos y material, y se elige
## en qué hueco de la barra va cada herramienta. Va en tres pestañas. Detiene el juego mientras está abierto. Pide los cambios a la sesión.

enum Tab { TOOLS, VEHICLE, SALE }

const TAB_NAMES: Dictionary[int, String] = {Tab.TOOLS: "Herramientas", Tab.VEHICLE: "Vehículo", Tab.SALE: "Venta"}
const NOTICES: Dictionary[int, String] = {
	Tab.TOOLS: "Compra herramientas y elige en qué hueco de la barra va cada una.",
	Tab.VEHICLE: "Repara, mejora o cambia el vehículo, y compra repuestos.",
	Tab.SALE: "Todo lo que puedes vender ahora, con lo que te pagan.",
}
## Pestaña cerrada: papel a la sombra.
const TAB_SHADE := Color(0.7, 0.63, 0.5)
const ROW_SIZE := Vector2(416.0, 35.0)
const SLOT_PX: float = 58.0

## Herramienta que se está viendo, o null si es otra cosa.
var opened: ToolDefinition

## El repuesto que se está viendo, o -1.
var _kit: int = -1
## Se está viendo la venta de material.
var _selling: bool = false
## Se están viendo los colores.
var _painting: bool = false
## Mejora que se está viendo, o vacío. Con _customizing la lista es la de las mejoras.
var _upgrade: String = ""
var _customizing: bool = false
## Vehículo que se está mirando, o vacío.
var _model: String = ""

var _tab: Tab = Tab.TOOLS

var _session: SpikeSession

@onready var _rows: VBoxContainer = %Rows
@onready var _detail: VBoxContainer = %DetailRows
@onready var _tabs: HBoxContainer = %Tabs
@onready var _notice: Label = %Notice
@onready var _close: Button = %Close


func _ready() -> void:
	visible = false
	_close.pressed.connect(close)
	_close.mouse_entered.connect(_close.grab_focus)
	for tab: int in TAB_NAMES:
		var button: Button = Paper.make_button(TAB_NAMES[tab], show_tab.bind(tab))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(button)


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
	elif visible and event is InputEventJoypadButton:
		# Con el mando, los botones de arriba pasan de pestaña.
		var step: int = 1 if event.is_action_pressed("next_tool") else -1 if event.is_action_pressed("previous_tool") else 0
		if step != 0:
			show_tab(posmod(_tab + step, TAB_NAMES.size()))
			get_viewport().set_input_as_handled()


func show_tab(tab: int) -> void:
	match tab:
		Tab.TOOLS:
			show_tool(_session.tools.current)
		Tab.VEHICLE:
			show_vehicle()
		Tab.SALE:
			show_market()


## Con for_sale se ve sin salir de la pestaña de venta. Lo mismo en las demás.
func show_tool(tool: ToolDefinition, for_sale: bool = false) -> void:
	_select(Tab.SALE if for_sale else Tab.TOOLS)
	opened = tool
	_refresh()


func show_vehicle() -> void:
	_select(Tab.VEHICLE)
	_refresh()


## Página de mejoras del vehículo. Sin id enseña los neumáticos puestos.
func show_upgrade(id: String = "", for_sale: bool = false) -> void:
	_select(Tab.SALE if for_sale else Tab.VEHICLE)
	_customizing = true
	_upgrade = id if not id.is_empty() else "tires_mixed"
	_refresh()


func show_kit(kit: int, for_sale: bool = false) -> void:
	_select(Tab.SALE if for_sale else Tab.VEHICLE)
	_kit = kit
	_refresh()


func show_market() -> void:
	_select(Tab.SALE)
	_selling = true
	_refresh()


func show_paint() -> void:
	_select(Tab.VEHICLE)
	_painting = true
	_refresh()


## Los vehículos que se venden y los que ya se tienen.
func show_model(id: String = "", for_sale: bool = false) -> void:
	_select(Tab.SALE if for_sale else Tab.VEHICLE)
	_model = id if not id.is_empty() else _session.fleet.current
	_refresh()


## Cambia de pestaña sin nada elegido.
func _select(tab: Tab) -> void:
	_tab = tab
	opened = null
	_kit = -1
	_selling = false
	_painting = false
	_customizing = false
	_model = ""


func _refresh() -> void:
	_paint_tabs()
	_notice.text = NOTICES[_tab]
	HudStyle.clear(_rows)
	var chosen: Button = null
	if _tab == Tab.TOOLS:
		chosen = _list_tools()
	elif _tab == Tab.SALE:
		chosen = _list_sales()
		if chosen == null:
			# Lo que se estaba viendo se acaba de vender.
			show_market()
			return
	elif _customizing:
		chosen = _list_upgrades()
	elif not _model.is_empty():
		chosen = _list_models()
	else:
		chosen = _list_vehicle()
	HudStyle.clear(_detail)
	if opened != null:
		_show_tool_detail()
	elif _kit >= 0:
		_show_kit_detail()
	elif _selling:
		_show_market_detail()
	elif _painting:
		_show_paint_detail()
	elif _customizing:
		_show_upgrade_detail(_session.vehicle.setup)
	elif not _model.is_empty():
		_show_model_detail(Fleet.find(_model))
	else:
		_show_vehicle_detail()
	if chosen != null:
		chosen.grab_focus()


## La pestaña abierta es del mismo papel que la lista, y queda unida a ella.
func _paint_tabs() -> void:
	for i: int in _tabs.get_child_count():
		var button: Button = _tabs.get_child(i)
		for state: StringName in [&"normal", &"hover", &"focus", &"pressed", &"hover_pressed"]:
			var style: StyleBoxFlat = button.get_theme_stylebox(state)
			style.corner_radius_bottom_left = 0
			style.corner_radius_bottom_right = 0
			if state == &"normal":
				style.bg_color = Paper.SHEET if i == _tab else TAB_SHADE


func _list_tools() -> Button:
	var box: Toolbox = _session.tools.toolbox
	var chosen: Button = null
	for tool: ToolDefinition in box.catalog:
		var state: String = "%d €" % tool.price
		if box.owns(tool):
			var slot: int = box.slots.find(tool)
			state = "Hueco %d" % (slot + 1) if slot >= 0 else "Guardada"
			if box.is_stowed(tool):
				state += " · coche"
		var row: Button = _add_row(tool.tool_id, tool.display_name, state, show_tool.bind(tool))
		if tool == opened:
			chosen = row
	return chosen


func _list_vehicle() -> Button:
	var setup: VehicleSetup = _session.vehicle.setup
	var chosen: Button = _add_row("vehicle", "Estado y reparaciones", _describe_vehicle(), show_vehicle)
	_add_row("models", "Cambiar de vehículo", Fleet.find(_session.fleet.current).display_name, show_model)
	_add_row("upgrades", "Mejoras", "%d puestas" % (setup.mounted.size() - 1), show_upgrade)
	var row: Button = _add_row("paint", "Pintura", VehicleSetup.COLORS[setup.color][0], show_paint)
	if _painting:
		chosen = row
	for kit: int in Repairs.Kit.values():
		row = _add_row("kit_%d" % kit, Repairs.NAMES[kit], "Llevas %d · %d €" % [
			_session.repairs.kits[kit], Repairs.PRICES[kit]], show_kit.bind(kit))
		if kit == _kit:
			chosen = row
	return chosen


func _list_models() -> Button:
	var chosen: Button = null
	_add_row("back", "Volver", "", show_vehicle)
	for id: String in Fleet.IDS:
		var each: VehicleDefinition = Fleet.find(id)
		var state: String = "En uso" if id == _session.fleet.current else "En el taller" if _session.fleet.owns(id) else "%d €" % each.price
		var row: Button = _add_row(id, each.display_name, state, show_model.bind(id))
		if id == _model:
			chosen = row
	_notice.text = "Las mejoras y la pintura valen para todos: pasan al vehículo que cojas."
	return chosen


func _list_upgrades() -> Button:
	var setup: VehicleSetup = _session.vehicle.setup
	var chosen: Button = null
	_add_row("back", "Volver", "", show_vehicle)
	for id: String in VehicleSetup.CATALOG:
		var entry: Dictionary = VehicleSetup.CATALOG[id]
		var state: String = "Puesto" if setup.has(id) else "Guardado" if setup.owned.has(id) else "%d €" % entry["price"]
		var row: Button = _add_row(id, entry["name"], state, show_upgrade.bind(id))
		if id == _upgrade:
			chosen = row
	_notice.text = "Cada mejora cambia cómo se conduce. Hay que traer el vehículo a la zona marcada para montarlas."
	return chosen


## Lo que se tiene y el taller compra. Devuelve null si ya no está lo que se veía.
func _list_sales() -> Button:
	var total: int = _session.market.get_total()
	var row: Button = _add_row("market", "Material y madera", "%d €" % total if total > 0 else "Nada", show_market)
	var chosen: Button = row if _selling else null
	for tool: ToolDefinition in _session.tools.toolbox.catalog:
		if tool.price > 0 and _session.tools.toolbox.owns(tool):
			row = _add_row(tool.tool_id, tool.display_name, "%d €" % Market.get_resale(tool.price), show_tool.bind(tool, true))
			if tool == opened:
				chosen = row
	for kit: int in Repairs.Kit.values():
		if _session.repairs.kits[kit] > 0:
			row = _add_row("kit_%d" % kit, Repairs.NAMES[kit], "Llevas %d · %d €" % [
				_session.repairs.kits[kit], Market.get_resale(Repairs.PRICES[kit])], show_kit.bind(kit, true))
			if kit == _kit:
				chosen = row
	for id: String in VehicleSetup.CATALOG:
		var entry: Dictionary = VehicleSetup.CATALOG[id]
		if entry["price"] > 0 and _session.vehicle.setup.owned.has(id):
			row = _add_row(id, entry["name"], "%d €" % Market.get_resale(entry["price"]), show_upgrade.bind(id, true))
			if _customizing and id == _upgrade:
				chosen = row
	for id: String in Fleet.IDS:
		var model: VehicleDefinition = Fleet.find(id)
		if model.price > 0 and _session.fleet.parked.has(id):
			row = _add_row(id, model.display_name, "%d €" % Market.get_resale(model.price), show_model.bind(id, true))
			if id == _model:
				chosen = row
	return chosen


func _show_model_detail(model: VehicleDefinition) -> void:
	_add_heading(model.display_name, model.description)
	for line: String in ["Pesa %.0f kg · motor de %.0f kW · hasta %.0f km/h" % [model.chassis_mass, model.max_power_kw, model.max_speed * 3.6],
			"Carga %.0f kg y %.0f litros · depósito de %.0f litros" % [model.cargo_kg, model.cargo_m3 * 1000.0, model.tank],
			"Ruedas de %.0f cm · cabrestante ×%.1f · consumo ×%.1f" % [model.wheel_radius * 200.0, model.winch_strength, model.thirst]]:
		_detail.add_child(Paper.make_label(line, &"Strong"))
	var id: String = model.vehicle_id
	if id == _session.fleet.current:
		_detail.add_child(Paper.make_label("Es el que llevas.", &"", 0.85))
		return
	var problem: String = _session.get_swap_problem(id)
	if not _session.fleet.owns(id):
		if model.level > _session.contracts.get_level():
			problem = "Solo se vende a quien es «%s». Cumple más encargos." % ContractBook.LEVEL_NAMES[model.level].to_lower()
		elif model.price > _session.contracts.money:
			problem = "Te faltan %d € para comprarlo." % (model.price - _session.contracts.money)
	if not problem.is_empty():
		_detail.add_child(Paper.make_label(problem, &"Strong"))
	elif _session.fleet.owns(id):
		_detail.add_child(Paper.make_button("Coger este", _act.bind(_session.swap_vehicle.bind(id))))
	else:
		_detail.add_child(Paper.make_button("Comprar por %d €" % model.price, _act.bind(_session.buy_vehicle.bind(id))))
	if _session.fleet.parked.has(id) and model.price > 0:
		_detail.add_child(Paper.make_button("Vender por %d €" % Market.get_resale(model.price),
				_act.bind(_session.sell_vehicle.bind(id))))


func _show_upgrade_detail(setup: VehicleSetup) -> void:
	var entry: Dictionary = VehicleSetup.CATALOG[_upgrade]
	_add_heading(entry["name"], entry["text"])
	_detail.add_child(Paper.make_label("Va en: %s" % (VehicleSetup.GROUP_NAMES[entry["group"]] as String).to_lower(), &"", 0.85))
	var here: bool = _session.is_vehicle_at_garage()
	if not setup.owned.has(_upgrade):
		var missing: int = entry["price"] - _session.contracts.money
		if entry["rep"] > _session.contracts.get_level():
			_detail.add_child(Paper.make_label("Solo se vende a quien es «%s». Cumple más encargos." %
					ContractBook.LEVEL_NAMES[entry["rep"]].to_lower(), &"Strong"))
		elif missing > 0:
			_detail.add_child(Paper.make_label("Te faltan %d € para comprarlo." % missing, &"Strong"))
		elif here:
			_detail.add_child(Paper.make_button("Comprar y montar por %d €" % entry["price"], _act.bind(_session.buy_upgrade.bind(_upgrade))))
		else:
			_detail.add_child(Paper.make_label("Trae el vehículo a la zona marcada.", &"Strong"))
		return
	if not here:
		_detail.add_child(Paper.make_label("Ya es tuyo. Trae el vehículo para cambiarlo.", &"Strong"))
		return
	if not setup.has(_upgrade):
		_detail.add_child(Paper.make_button("Montar", _act.bind(_session.mount_upgrade.bind(_upgrade))))
	elif not _session.can_remove_upgrade(_upgrade):
		_detail.add_child(Paper.make_label("Descarga antes el vehículo: sin esto no cabe lo que lleva.", &"Strong"))
		return
	elif entry["group"] != VehicleSetup.Group.TIRES:
		_detail.add_child(Paper.make_button("Quitar y guardar", _act.bind(_session.unmount_upgrade.bind(_upgrade))))
	if entry["price"] > 0:
		_detail.add_child(Paper.make_button("Vender por %d €" % Market.get_resale(entry["price"]),
				_act.bind(_session.sell_upgrade.bind(_upgrade))))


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


func _describe_vehicle() -> String:
	var faults: int = 0
	for part: int in VehicleCondition.Part.values():
		if not _session.vehicle.condition.describe(part as VehicleCondition.Part).is_empty():
			faults += 1
	return "En buen estado" if faults == 0 else "1 avería" if faults == 1 else "%d averías" % faults


func _add_heading(title: String, description: String) -> void:
	var label: Label = Paper.make_label(title, &"Title")
	label.add_theme_font_size_override("font_size", 34)
	_detail.add_child(label)
	_detail.add_child(Paper.make_label(description, &"", 0.85))


func _show_vehicle_detail() -> void:
	var condition: VehicleCondition = _session.vehicle.condition
	var here: bool = _session.is_vehicle_at_garage()
	_add_heading("Vehículo", "Aquí las reparaciones lo dejan como nuevo." if here
			else "Trae el vehículo a la zona marcada para repararlo.")
	for value: int in VehicleCondition.Part.values():
		var part := value as VehicleCondition.Part
		var price: int = condition.get_price(part)
		var state: String = "%s: %d %%" % [VehicleCondition.NAMES[part], floori(condition.get_health(part) * 100.0)]
		var flat: String = condition.describe(part) if part == VehicleCondition.Part.TIRES else ""
		_detail.add_child(Paper.make_label(state if flat.is_empty() else "%s · %s" % [state, flat], &"Strong"))
		if price > 0 and here and price <= _session.contracts.money:
			_detail.add_child(Paper.make_button("Reparar por %d €" % price, _act.bind(_session.buy_repair.bind(part))))
		elif price > 0 and here:
			_detail.add_child(Paper.make_label("Cuesta %d €. Te faltan %d €." % [
				price, price - _session.contracts.money], &"", 0.85))
	var motor: Drivetrain = _session.vehicle.drivetrain
	_detail.add_child(Paper.make_label("Combustible: %.0f de %.0f litros" % [motor.fuel, motor.tank], &"Strong"))
	if here and motor.get_fill_price() > 0 and _session.contracts.money > 0:
		_detail.add_child(Paper.make_button("Repostar por %d €" % mini(motor.get_fill_price(), _session.contracts.money),
				_act.bind(_session.buy_fuel)))
	if here and _session.vehicle.setup.target_air < 1.0:
		_detail.add_child(Paper.make_button("Inflar los neumáticos, gratis", _act.bind(_session.vehicle.setup.toggle_air.bind(true))))
	var dents: BodyDents = _session.vehicle.dents
	_detail.add_child(Paper.make_label("Chapa: %s" % ("sin golpes" if dents.places.is_empty()
			else "1 golpe" if dents.places.size() == 1 else "%d golpes" % dents.places.size()), &"Strong"))
	if here and dents.get_price() > 0 and dents.get_price() <= _session.contracts.money:
		_detail.add_child(Paper.make_button("Enderezar por %d €" % dents.get_price(), _act.bind(_session.buy_body_repair)))


func _show_kit_detail() -> void:
	_add_heading(Repairs.NAMES[_kit], Repairs.DESCRIPTIONS[_kit])
	_detail.add_child(Paper.make_label("Llevas %d de %d." % [_session.repairs.kits[_kit], Repairs.MAX_KITS], &"Strong"))
	var missing: int = Repairs.PRICES[_kit] - _session.contracts.money
	if missing > 0:
		_detail.add_child(Paper.make_label("Te faltan %d € para comprarlo." % missing, &"Strong"))
	elif _session.repairs.kits[_kit] < Repairs.MAX_KITS:
		_detail.add_child(Paper.make_button("Comprar por %d €" % Repairs.PRICES[_kit],
				_act.bind(_session.buy_kit.bind(_kit))))
	if _session.repairs.kits[_kit] > 0:
		_detail.add_child(Paper.make_button("Vender uno por %d €" % Market.get_resale(Repairs.PRICES[_kit]),
				_act.bind(_session.market.sell_kit.bind(_kit))))


func _show_paint_detail() -> void:
	var here: bool = _session.is_vehicle_at_garage()
	_add_heading("Pintar el vehículo", "Cada mano de pintura cuesta %d €." % VehicleSetup.PAINT_PRICE if here
			else "Trae el vehículo a la zona marcada para pintarlo.")
	for id: String in VehicleSetup.COLORS:
		var title: String = VehicleSetup.COLORS[id][0]
		var button: Button = Paper.make_button("%s · puesto" % title if id == _session.vehicle.setup.color else title,
				_act.bind(_session.buy_paint.bind(id)))
		button.disabled = not here or id == _session.vehicle.setup.color or _session.contracts.money < VehicleSetup.PAINT_PRICE
		var swatch := Image.create_empty(26, 26, false, Image.FORMAT_RGB8)
		swatch.fill(VehicleSetup.COLORS[id][1])
		button.icon = ImageTexture.create_from_image(swatch)
		_detail.add_child(button)


func _show_market_detail() -> void:
	var market: Market = _session.market
	_add_heading("Vender material", "Se compra lo que llevas encima y, con el vehículo en la zona marcada, su carga. "
			+ "También los troncos cortados que dejes en esa zona. Las cajas de los encargos no se venden.")
	for id: int in market.get_materials():
		_add_sale("%s: %.0f kg%s" % [_session.terrain.palette.find(id).display_name, market.get_stock(id), market.get_origin_text(id)],
				Market.EURO_PER_100_KG[id], market.get_material_price(id), market.sell_material.bind(id))
	var count: int = market.get_logs().size()
	_add_sale("Madera: %.0f kg en %d tronco%s" % [market.get_wood_mass(), count, "" if count == 1 else "s"],
			Market.WOOD_EURO_PER_100_KG, market.get_wood_price(), market.sell_wood)


func _add_sale(title: String, rate: float, price: int, sell: Callable) -> void:
	_detail.add_child(Paper.make_label("%s · a %.0f € los 100 kg" % [title, rate], &"Strong"))
	if price > 0:
		_detail.add_child(Paper.make_button("Vender por %d €" % price, _act.bind(sell)))


func _show_tool_detail() -> void:
	var box: Toolbox = _session.tools.toolbox
	_add_heading(opened.display_name, opened.description)
	if not box.owns(opened):
		var missing: int = opened.price - _session.contracts.money
		if missing > 0:
			_detail.add_child(Paper.make_label("Te faltan %d € para comprarla." % missing, &"Strong"))
		else:
			_detail.add_child(Paper.make_button("Comprar por %d €" % opened.price, _buy))
		return
	if opened.weight_kg > 0.0:
		_detail.add_child(Paper.make_label("Pesa %.1f kg y ocupa %.0f l. Llevas encima %.1f de %.0f kg." % [opened.weight_kg,
				opened.volume_l, box.get_carried_kg(), box.limit_kg], &"", 0.85))
	if box.can_stow(opened):
		_detail.add_child(Paper.make_button("Llevarla encima", _act.bind(_take_tool)) if box.is_stowed(opened)
				else Paper.make_button("Dejarla en el vehículo", _act.bind(box.stow.bind(opened))))
	_detail.add_child(Paper.make_label("Hueco de la barra", &"Strong"))
	var line := HBoxContainer.new()
	line.name = "Slots"
	line.add_theme_constant_override("separation", 4)
	for i: int in Toolbox.SLOT_COUNT:
		line.add_child(_make_slot(i, box.slots[i]))
	_detail.add_child(line)
	if box.slots.has(opened) and box.slots.count(null) < Toolbox.SLOT_COUNT - 1:
		_detail.add_child(Paper.make_button("Quitar de la barra", _act.bind(box.unassign.bind(opened))))
	if opened.price <= 0:
		return
	var problem: String = _session.market.get_tool_problem(opened)
	if problem.is_empty():
		_detail.add_child(Paper.make_button("Vender por %d €" % Market.get_resale(opened.price),
				_act.bind(_session.market.sell_tool.bind(opened))))
	else:
		_detail.add_child(Paper.make_label(problem, &"", 0.85))


func _take_tool() -> void:
	_session.tools.toolbox.take(opened)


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
