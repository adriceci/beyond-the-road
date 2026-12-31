class_name ConditionView
extends PanelContainer
## Cómo está el vehículo: una barra por rueda y otra por cada parte mecánica, y los repuestos
## que se llevan. El color avisa: claro si está bien, ámbar si está dañado y rojo si está muy mal.

const LABEL_PX: float = 118.0
const BAR_PX := Vector2(150.0, 10.0)
const GAP: float = 4.0

var _session: SpikeSession
var _bars: Dictionary[int, Control] = {}
var _kits: Label
## Lo que se está viendo, para no dibujar si no ha cambiado.
var _shown: Array = []


func setup(session: SpikeSession) -> void:
	_session = session
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 0)
	add_child(rows)
	for part: int in VehicleCondition.Part.values():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label: Label = HudStyle.make_label(VehicleCondition.NAMES[part], &"Small")
		label.custom_minimum_size.x = LABEL_PX
		row.add_child(label)
		var bar := Control.new()
		bar.custom_minimum_size = BAR_PX
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw.connect(_draw_bar.bind(bar, part))
		row.add_child(bar)
		rows.add_child(row)
		_bars[part] = bar
	_kits = HudStyle.make_label("", &"Small")
	rows.add_child(_kits)


func update() -> void:
	var state: Array = [_session.vehicle.condition.to_dictionary(), _session.repairs.kits.duplicate()]
	if state == _shown:
		return
	_shown = state
	_kits.text = "Repuestos: %d de neumático · %d mecánico%s" % [_session.repairs.kits[Repairs.Kit.TIRE],
		_session.repairs.kits[Repairs.Kit.MECHANIC], "" if _session.repairs.kits[Repairs.Kit.MECHANIC] == 1 else "s"]
	for bar: Control in _bars.values():
		bar.queue_redraw()


## Los valores de la barra de una parte, de 0 a 1. Las ruedas van por separado: delante
## izquierda y derecha, y detrás izquierda y derecha.
func get_values(part: VehicleCondition.Part) -> PackedFloat32Array:
	var condition: VehicleCondition = _session.vehicle.condition
	return condition.tires if part == VehicleCondition.Part.TIRES else PackedFloat32Array([condition.get_health(part)])


static func get_color(part: VehicleCondition.Part, value: float) -> Color:
	var tire: bool = part == VehicleCondition.Part.TIRES
	if value <= 0.0 or (not tire and value < VehicleCondition.BROKEN):
		return HudStyle.DANGER
	return HudStyle.WARNING if value < (VehicleCondition.TIRE_WORN if tire else VehicleCondition.WORN) else HudStyle.LIGHT


func _draw_bar(bar: Control, part: VehicleCondition.Part) -> void:
	var values: PackedFloat32Array = get_values(part)
	var width: float = (bar.size.x - GAP * (values.size() - 1)) / values.size()
	for i: int in values.size():
		var box := Rect2(i * (width + GAP), 0.0, width, bar.size.y)
		var color: Color = get_color(part, values[i])
		bar.draw_rect(box, Color(color, 0.25))
		if values[i] > 0.0:
			bar.draw_rect(Rect2(box.position, Vector2(maxf(box.size.x * values[i], 2.0), box.size.y)), color)
		else:
			# Pinchada o destrozada: se ve tachada, además de en rojo.
			bar.draw_line(box.position, box.end, color, 3.0)
