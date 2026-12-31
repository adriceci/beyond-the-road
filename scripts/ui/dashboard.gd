class_name Dashboard
extends Control
## Cuadro de mandos: velocímetro y marcha, ruedas y testigos. Sin textos: cada aviso es un
## icono como los de un coche. Lo que significa cada uno está en docs/hud.md.

enum Lamp { SLIP, SINKING, WATER, BRAKE, FUEL, HEAT, DIFF, LIGHTS }
## Los que van en la fila de abajo, con lo que hace el propio vehículo.
const SYSTEMS: Array[int] = [Lamp.FUEL, Lamp.HEAT, Lamp.DIFF, Lamp.LIGHTS]

const ICONS: Dictionary[int, Texture2D] = {
	Lamp.SLIP: preload("res://resources/ui/icons/lamp_slip.svg"),
	Lamp.SINKING: preload("res://resources/ui/icons/lamp_sinking.svg"),
	Lamp.WATER: preload("res://resources/ui/icons/lamp_water.svg"),
	Lamp.BRAKE: preload("res://resources/ui/icons/lamp_brake.svg"),
	Lamp.FUEL: preload("res://resources/ui/icons/lamp_fuel.svg"),
	Lamp.HEAT: preload("res://resources/ui/icons/lamp_heat.svg"),
	Lamp.DIFF: preload("res://resources/ui/icons/lamp_diff.svg"),
	Lamp.LIGHTS: preload("res://resources/ui/icons/lamp_lights.svg"),
}

var lights_on: bool = false

var _lamps: Dictionary[int, Telltale] = {}

@onready var gauge: WheelGauge = %WheelGauge
@onready var dial: SpeedDial = %SpeedDial
@onready var condition: ConditionView = %Condition


func _ready() -> void:
	for lamp: int in ICONS:
		var with_bar: bool = lamp == Lamp.FUEL or lamp == Lamp.HEAT
		_lamps[lamp] = Telltale.new(ICONS[lamp], with_bar, with_bar)
		(%SystemLamps if lamp in SYSTEMS else %GroundLamps).add_child(_lamps[lamp])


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
	var motor: Drivetrain = vehicle.drivetrain
	var level: float = motor.fuel / motor.tank
	var low: bool = level < Drivetrain.RESERVE
	_set_lamp(Lamp.FUEL, low, HudStyle.DANGER if motor.is_empty() else HudStyle.WARNING)
	_lamps[Lamp.FUEL].set_bars([level], [HudStyle.WARNING if low else HudStyle.LIGHT])
	var hot: bool = motor.heat > Drivetrain.HOT
	_set_lamp(Lamp.HEAT, hot, HudStyle.DANGER)
	_lamps[Lamp.HEAT].set_bars([minf(motor.heat / 1.15, 1.0)], [HudStyle.DANGER if hot else HudStyle.LIGHT])
	_set_lamp(Lamp.DIFF, motor.locked, HudStyle.WARNING)
	_set_lamp(Lamp.LIGHTS, lights_on, HudStyle.GOOD)


func get_lamp(lamp: Lamp) -> Telltale:
	return _lamps[lamp]


func _set_lamp(lamp: Lamp, lit: bool, color: Color) -> void:
	if lit:
		_lamps[lamp].light(color)
	elif _lamps[lamp].is_lit():
		_lamps[lamp].turn_off()
