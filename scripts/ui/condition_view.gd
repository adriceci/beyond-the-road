class_name ConditionView
extends HBoxContainer
## Testigos de las piezas del vehículo: motor, transmisión, suspensión y neumáticos. Se
## encienden en ámbar si la pieza está dañada y en rojo si está muy mal. La barra de debajo
## enseña lo que le queda; la de los neumáticos tiene un tramo por rueda.

const ICONS: Dictionary[int, Texture2D] = {
	VehicleCondition.Part.ENGINE: preload("res://resources/ui/icons/lamp_engine.svg"),
	VehicleCondition.Part.TRANSMISSION: preload("res://resources/ui/icons/lamp_transmission.svg"),
	VehicleCondition.Part.SUSPENSION: preload("res://resources/ui/icons/lamp_suspension.svg"),
	VehicleCondition.Part.TIRES: preload("res://resources/ui/icons/lamp_tires.svg"),
}
const KIT_ICONS: Dictionary[int, Texture2D] = {
	Repairs.Kit.TIRE: ICONS[VehicleCondition.Part.TIRES],
	Repairs.Kit.MECHANIC: preload("res://resources/ui/icons/lamp_wrench.svg"),
	Repairs.Kit.FUEL: preload("res://resources/ui/icons/lamp_fuel.svg"),
}

## A pie se ven también los repuestos que se llevan, que es cuando se gastan.
@export var show_kits: bool = false

var _session: SpikeSession
var _lamps: Dictionary[int, Telltale] = {}
var _kits: Dictionary[int, Label] = {}
## Lo que se está viendo, para no dibujar si no ha cambiado.
var _shown: Array = []


func setup(session: SpikeSession) -> void:
	_session = session
	for part: int in ICONS:
		_lamps[part] = Telltale.new(ICONS[part], not show_kits, true)
		add_child(_lamps[part])
	if not show_kits:
		return
	add_child(VSeparator.new())
	for kit: int in KIT_ICONS:
		var icon := Telltale.new(KIT_ICONS[kit])
		icon.light(HudStyle.LIGHT)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(icon)
		_kits[kit] = HudStyle.make_label("", &"Strong")
		add_child(_kits[kit])


func update() -> void:
	var state: Array = [_session.vehicle.condition.to_dictionary(), _session.repairs.kits.duplicate()]
	if state == _shown:
		return
	_shown = state
	for part: int in _lamps:
		var values: PackedFloat32Array = get_values(part as VehicleCondition.Part)
		var colors := PackedColorArray()
		for value: float in values:
			colors.append(get_color(part as VehicleCondition.Part, value))
		_lamps[part].set_bars(values, colors)
		match _session.vehicle.condition.get_severity(part as VehicleCondition.Part):
			VehicleCondition.Severity.NONE:
				_lamps[part].turn_off()
			VehicleCondition.Severity.WARNING:
				_lamps[part].light(HudStyle.WARNING)
			VehicleCondition.Severity.DANGER:
				_lamps[part].light(HudStyle.DANGER)
	for kit: int in _kits:
		_kits[kit].text = "×%d" % _session.repairs.kits[kit]


func get_lamp(part: VehicleCondition.Part) -> Telltale:
	return _lamps[part]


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
