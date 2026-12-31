class_name Dashboard
extends Control
## Cuadro de mandos: velocímetro y marcha, ruedas y testigos. Sin textos: cada aviso es un
## icono como los de un coche. Lo que significa cada uno está en docs/hud.md.

enum Lamp { SLIP, SINKING, WATER, BRAKE }

const ICONS: Dictionary[int, Texture2D] = {
	Lamp.SLIP: preload("res://resources/ui/icons/lamp_slip.svg"),
	Lamp.SINKING: preload("res://resources/ui/icons/lamp_sinking.svg"),
	Lamp.WATER: preload("res://resources/ui/icons/lamp_water.svg"),
	Lamp.BRAKE: preload("res://resources/ui/icons/lamp_brake.svg"),
}

var _lamps: Dictionary[int, Telltale] = {}

@onready var gauge: WheelGauge = %WheelGauge
@onready var dial: SpeedDial = %SpeedDial
@onready var condition: ConditionView = %Condition


func _ready() -> void:
	for lamp: int in ICONS:
		_lamps[lamp] = Telltale.new(ICONS[lamp])
		%GroundLamps.add_child(_lamps[lamp])


func update_from(vehicle: TestVehicleController, delta: float) -> void:
	gauge.update_from(vehicle, delta)
	dial.update_from(vehicle, delta)
	condition.update()
	var in_water: bool = vehicle.wheels.any(func(wheel: VehicleWheel) -> bool: return wheel.is_in_water())
	var sinking: bool = gauge.grips.has(WheelGrip.Grip.SINKING)
	_set_lamp(Lamp.SLIP, gauge.grips.has(WheelGrip.Grip.SLIPPING), HudStyle.DANGER)
	_set_lamp(Lamp.SINKING, sinking or gauge.grips.has(WheelGrip.Grip.SOFT),
			HudStyle.DANGER if sinking else HudStyle.WARNING)
	_set_lamp(Lamp.WATER, in_water, HudStyle.INFO)
	_set_lamp(Lamp.BRAKE, vehicle.brake_held, HudStyle.DANGER)


func get_lamp(lamp: Lamp) -> Telltale:
	return _lamps[lamp]


func _set_lamp(lamp: Lamp, lit: bool, color: Color) -> void:
	if lit:
		_lamps[lamp].light(color)
	elif _lamps[lamp].is_lit():
		_lamps[lamp].turn_off()
