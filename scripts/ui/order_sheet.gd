class_name OrderSheet
extends Button
## Hoja de pedido pequeña, para elegirla: clavada en el tablón o, en compacto, dentro del
## portafolios con su progreso.

const PINNED_SIZE := Vector2(290.0, 370.0)
const COMPACT_SIZE := Vector2(420.0, 92.0)

var contract: ContractDefinition

var _compact: bool = false


static func create_pinned(source: ContractDefinition) -> OrderSheet:
	var sheet := OrderSheet.new()
	var rows: VBoxContainer = sheet._build(source, PINNED_SIZE, Vector2(24.0, 40.0))
	rows.add_child(Paper.make_label(source.title, &"Heading"))
	rows.add_child(Paper.make_label(source.description, &"", 0.8))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(gap)
	var reward: Label = Paper.make_label("%d €" % source.reward, &"Title")
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows.add_child(reward)
	return sheet


## progress va de 0 a 1.
static func create_compact(source: ContractDefinition, progress: float) -> OrderSheet:
	var sheet := OrderSheet.new()
	sheet._compact = true
	var rows: VBoxContainer = sheet._build(source, COMPACT_SIZE, Vector2(20.0, 14.0))
	rows.add_child(Paper.make_label(source.title, &"Heading"))
	rows.add_child(Paper.make_label("Progreso: %d %%" % floori(progress * 100.0 + 0.001), &"", 0.8))
	return sheet


func _build(source: ContractDefinition, sheet_size: Vector2, margin: Vector2) -> VBoxContainer:
	contract = source
	name = source.contract_id
	custom_minimum_size = sheet_size
	size = sheet_size
	# Gira y crece alrededor de la chincheta.
	pivot_offset = Vector2(sheet_size.x * 0.5, 16.0)
	for state: StringName in [&"normal", &"hover", &"focus", &"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	var rows := VBoxContainer.new()
	rows.position = margin
	rows.size = sheet_size - Vector2(margin.x * 2.0, margin.y + 14.0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 8 if not _compact else 0)
	add_child(rows)
	return rows


func _draw() -> void:
	Paper.draw_sheet(self, size, false, false)
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), HudStyle.WARNING, false, 4.0)
	if not _compact:
		Paper.draw_pin(self, pivot_offset)
