class_name OrderDetail
extends PanelContainer
## Hoja de pedido ampliada: el encargo como lista de comprobación, con su progreso si está
## aceptado y los botones que ponga quien la enseña.

const CHECK_PX: float = 24.0

## El borde de arriba se ve arrancado: ya no está en el tablón.
var torn: bool = false:
	set(value):
		torn = value
		queue_redraw()
## Botones que se han añadido, en orden.
var buttons: Array[Button] = []

var _rows: VBoxContainer


func _init() -> void:
	var margin := StyleBoxEmpty.new()
	margin.content_margin_left = 44.0
	margin.content_margin_right = 44.0
	margin.content_margin_top = 42.0
	margin.content_margin_bottom = 32.0
	add_theme_stylebox_override("panel", margin)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 12)
	add_child(_rows)
	# El alto del texto solo se sabe después de repartirlo en líneas.
	minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)


func fill(contract: ContractDefinition, session: SpikeSession) -> void:
	HudStyle.clear(_rows)
	buttons.clear()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	var title: Label = Paper.make_label(contract.title, &"Title")
	title.add_theme_font_size_override("font_size", 36)
	top.add_child(title)
	var reward: Label = Paper.make_label("%d €" % contract.reward, &"Title")
	reward.add_theme_font_size_override("font_size", 36)
	reward.autowrap_mode = TextServer.AUTOWRAP_OFF
	reward.size_flags_horizontal = Control.SIZE_SHRINK_END
	top.add_child(reward)
	_rows.add_child(top)
	_rows.add_child(Paper.make_label(contract.description, &"", 0.8))
	var extra: String = "Reputación +%d" % (contract.reputation if not session.contracts.is_done(contract) else mini(contract.reputation, ContractBook.REPEAT_REPUTATION))
	if not contract.reward_upgrade.is_empty() and not session.contracts.is_done(contract):
		extra += " · Además: %s" % (VehicleSetup.CATALOG[contract.reward_upgrade]["name"] as String).to_lower()
	_rows.add_child(Paper.make_label(extra, &"Strong", 0.8))
	_rows.add_child(_make_line())
	for step: ContractStep in ContractStep.list(contract, session):
		_rows.add_child(_make_step(step))
	if session.contracts.active.has(contract):
		_add_progress(contract, session)
	_rows.add_child(_make_line())
	# La hoja se encoge si ahora hay menos que contar.
	reset_size()


func add_text(text: String) -> void:
	_rows.add_child(Paper.make_label(text))


func add_action(text: String, action: Callable) -> Button:
	var button: Button = Paper.make_button(text, action)
	_rows.add_child(button)
	buttons.append(button)
	return button


func _draw() -> void:
	Paper.draw_sheet(self, size, torn, false)
	if not torn:
		Paper.draw_pin(self, Vector2(size.x * 0.5, 18.0))


func _add_progress(contract: ContractDefinition, session: SpikeSession) -> void:
	var done: float = ContractStep.get_progress(contract, session)
	var text: String = "Progreso: %d %%" % floori(done * 100.0 + 0.001)
	var carried: float = 0.0
	if contract.required_kg > 0.0:
		carried = session.get_deliverable(contract) / contract.required_kg
		text += " entregado"
		if carried > 0.0:
			text += " y %.0f kg en el vehículo" % session.get_deliverable(contract)
	_rows.add_child(Paper.make_label(text, &"Strong"))
	var bar := Control.new()
	bar.custom_minimum_size.y = 14.0
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(HudStyle.DARK, 0.15))
		bar.draw_rect(Rect2(0.0, 0.0, bar.size.x * (done + carried), bar.size.y), Color(0.32, 0.45, 0.2, 0.45))
		bar.draw_rect(Rect2(0.0, 0.0, bar.size.x * done, bar.size.y), Color(0.32, 0.45, 0.2)))
	_rows.add_child(bar)


func _make_step(step: ContractStep) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var box := Control.new()
	box.custom_minimum_size = Vector2(CHECK_PX, CHECK_PX)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(1.0, 1.0, CHECK_PX - 2.0, CHECK_PX - 2.0), Color(HudStyle.DARK, 0.75), false, 2.0)
		if step.done:
			# A mano: se sale un poco de la casilla.
			box.draw_polyline(PackedVector2Array([Vector2(5.0, 12.0), Vector2(11.0, 19.0), Vector2(25.0, -1.0)]),
					Color(0.32, 0.45, 0.2), 4.0, true))
	line.add_child(box)
	line.add_child(Paper.make_label(step.text, &"", 0.6 if step.done else 1.0))
	if not step.amount.is_empty():
		var amount: Label = Paper.make_label(step.amount, &"Strong", 0.6 if step.done else 1.0)
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		amount.size_flags_horizontal = Control.SIZE_SHRINK_END
		line.add_child(amount)
	return line


func _make_line() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(HudStyle.DARK, 0.25)
	line.custom_minimum_size.y = 2.0
	return line
