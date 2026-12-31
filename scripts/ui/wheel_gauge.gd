class_name WheelGauge
extends Control
## El vehículo visto desde arriba, con cada rueda del color de lo que le cuesta avanzar.

enum Grip { AIRBORNE, FIRM, SOFT, SINKING, SLIPPING }

const NAMES: Dictionary[int, String] = {
	Grip.AIRBORNE: "Sin apoyo",
	Grip.FIRM: "Firme",
	Grip.SOFT: "Blando",
	Grip.SINKING: "Se hunde",
	Grip.SLIPPING: "Patina",
}
## Resistencia a la rodadura desde la que el suelo se considera blando, y desde la que se
## hunde: ahí la presión del neumático dobla lo que el suelo aguanta.
const SOFT_RESISTANCE: float = 0.03
const SINKING_RESISTANCE: float = 0.115
## Diferencia de velocidad entre la rueda y el suelo desde la que patina, en m/s.
const SLIP_SPEED: float = 1.5
## Rapidez con la que sigue a los datos, para que no parpadee.
const SMOOTHING: float = 8.0
const WHEEL_PX := Vector2(17.0, 34.0)

var grips: Array[Grip] = []

## Ruedas pinchadas, que se ven tachadas.
var _flat: Array[bool] = []
var _resistance: PackedFloat32Array = []
var _slip: PackedFloat32Array = []
var _places: PackedVector2Array = []


func update_from(vehicle: TestVehicleController, delta: float) -> void:
	var count: int = vehicle.wheels.size()
	if grips.size() != count:
		grips.resize(count)
		_resistance.resize(count)
		_slip.resize(count)
		_places.resize(count)
		_flat.resize(count)
	var weight: float = 1.0 - exp(-SMOOTHING * delta)
	for i: int in count:
		var wheel: VehicleWheel = vehicle.wheels[i]
		var resistance: float = vehicle.get_rolling_resistance(wheel) if wheel.surface != null else 0.0
		_resistance[i] = lerpf(_resistance[i], resistance, weight)
		_slip[i] = lerpf(_slip[i], absf(wheel.slip.y) if wheel.grounded else 0.0, weight)
		_places[i] = Vector2(signf(wheel.position.x), signf(wheel.position.z))
		_flat[i] = vehicle.condition.is_flat(i)
		grips[i] = classify(wheel.grounded, _resistance[i], _slip[i])
	queue_redraw()


static func classify(grounded: bool, resistance: float, slip: float) -> Grip:
	if not grounded:
		return Grip.AIRBORNE
	if slip > SLIP_SPEED:
		return Grip.SLIPPING
	if resistance > SINKING_RESISTANCE:
		return Grip.SINKING
	return Grip.SOFT if resistance > SOFT_RESISTANCE else Grip.FIRM


## El estado de la rueda que peor está.
func get_worst() -> Grip:
	var worst: Grip = Grip.AIRBORNE
	for grip: Grip in grips:
		worst = maxi(worst, grip) as Grip
	return worst


static func get_color(grip: Grip) -> Color:
	match grip:
		Grip.SLIPPING, Grip.SINKING:
			return HudStyle.DANGER
		Grip.SOFT:
			return HudStyle.WARNING
		Grip.AIRBORNE:
			return Color(HudStyle.LIGHT, 0.3)
	return HudStyle.LIGHT


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var axle := Vector2(32.0, 39.0)
	var frame := Color(HudStyle.LIGHT, 0.45)
	for side: float in [-1.0, 1.0]:
		draw_line(middle + Vector2(-axle.x, axle.y * side), middle + Vector2(axle.x, axle.y * side), frame, 4.0)
	var body := StyleBoxFlat.new()
	body.bg_color = Color(0.227, 0.2, 0.173)
	body.border_color = HudStyle.LIGHT
	body.set_border_width_all(2)
	body.set_corner_radius_all(8)
	draw_style_box(body, Rect2(middle - Vector2(17.0, 64.0), Vector2(34.0, 128.0)))
	for y: float in [-20.0, 8.0]:
		draw_line(middle + Vector2(-13.0, y), middle + Vector2(13.0, y), HudStyle.LIGHT, 2.5)
	for i: int in grips.size():
		var wheel := StyleBoxFlat.new()
		wheel.bg_color = get_color(grips[i])
		wheel.set_corner_radius_all(4)
		draw_style_box(wheel, Rect2(middle + _places[i] * axle - WHEEL_PX * 0.5, WHEEL_PX))
		if _flat[i]:
			var half: Vector2 = WHEEL_PX * 0.5 + Vector2(4.0, -4.0)
			for side: float in [-1.0, 1.0]:
				var way := Vector2(half.x * side, half.y)
				draw_line(middle + _places[i] * axle - way, middle + _places[i] * axle + way, HudStyle.DARK, 7.0)
				draw_line(middle + _places[i] * axle - way, middle + _places[i] * axle + way, HudStyle.DANGER, 4.0)
