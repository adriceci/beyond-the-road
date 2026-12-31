class_name SpeedDial
extends Control
## Velocímetro de aguja con la velocidad en números y la marcha engranada.

const MAX_KMH: float = 80.0
const START: float = deg_to_rad(135.0)
const SWEEP: float = deg_to_rad(270.0)
const ARC_RADIUS: float = 84.0
const NEEDLE_SPEED: float = 10.0
## Más despacio que esto, en m/s, el vehículo está parado.
const STILL: float = 0.3

var gear: String = "N"
var speed_kmh: float = 0.0
## Tracción puesta (2H, 4H o 4L) y si la marcha se ha elegido a mano.
var traction: String = "4H"
var manual: bool = false

var _needle: float = 0.0


func update_from(vehicle: TestVehicleController, delta: float) -> void:
	var wheel_speed: float = 0.0
	for wheel: VehicleWheel in vehicle.wheels:
		wheel_speed += wheel.spin_speed * vehicle.wheel_radius / vehicle.wheels.size()
	gear = get_gear_name(wheel_speed, vehicle.throttle, vehicle.gearbox.gear)
	traction = Drivetrain.NAMES[vehicle.drivetrain.drive]
	manual = vehicle.gearbox.is_manual()
	speed_kmh = absf(vehicle.get_forward_speed() * 3.6)
	_needle = lerpf(_needle, minf(speed_kmh, MAX_KMH), 1.0 - exp(-NEEDLE_SPEED * delta))
	queue_redraw()


## Cuentan las ruedas y no el vehículo: si resbala cuesta abajo hacia atrás, no va marcha atrás.
static func get_gear_name(wheel_speed: float, throttle: float, forward_gear: int) -> String:
	if absf(wheel_speed) < STILL:
		return "N" if is_zero_approx(throttle) else "R" if throttle < 0.0 else str(forward_gear + 1)
	return "R" if wheel_speed < 0.0 else str(forward_gear + 1)


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(middle.x, middle.y) - 1.0
	draw_circle(middle, radius, HudStyle.DARK, true, -1.0, true)
	draw_arc(middle, radius, 0.0, TAU, 96, Color(HudStyle.LIGHT, 0.28), 2.0, true)
	draw_arc(middle, ARC_RADIUS, START, START + SWEEP, 72, Color(HudStyle.LIGHT, 0.16), 5.0, true)
	var turn: float = SWEEP * _needle / MAX_KMH
	if turn > 0.01:
		draw_arc(middle, ARC_RADIUS, START, START + turn, 72, HudStyle.LIGHT, 5.0, true)
	var font: Font = get_theme_font(&"font", &"Speed")
	for kmh: int in range(0, int(MAX_KMH) + 1, 10):
		var way := Vector2.from_angle(START + SWEEP * kmh / MAX_KMH)
		var labelled: bool = kmh % 20 == 0
		draw_line(middle + way * (69.0 if labelled else 73.0), middle + way * 79.0,
				Color(HudStyle.LIGHT, 0.85 if labelled else 0.45), 2.0, true)
		if labelled:
			_write(font, str(kmh), middle + way * 57.0, 13, Color(HudStyle.LIGHT, 0.7))
	var tip := Vector2.from_angle(START + turn)
	draw_line(middle + tip * 66.0, middle + tip * 89.0, HudStyle.DARK, 8.0, true)
	draw_line(middle + tip * 66.0, middle + tip * 89.0, HudStyle.WARNING, 4.0, true)
	_write(font, "%.0f" % speed_kmh, middle + Vector2(0.0, -3.0), 50, HudStyle.LIGHT)
	_write(get_theme_font(&"font", &"Label"), "km/h", middle + Vector2(0.0, 29.0), 14, Color(HudStyle.LIGHT, 0.7))
	var chip := StyleBoxFlat.new()
	chip.bg_color = HudStyle.LIGHT
	chip.set_corner_radius_all(6)
	draw_style_box(chip, Rect2(middle + Vector2(-17.0, 45.0), Vector2(34.0, 32.0)))
	_write(font, gear, middle + Vector2(0.0, 61.0), 24, HudStyle.DARK)
	_write(font, traction, middle + Vector2(-37.0, 61.0), 17, HudStyle.WARNING if traction == "4L" else HudStyle.LIGHT)
	if manual:
		_write(font, "M", middle + Vector2(35.0, 61.0), 17, HudStyle.LIGHT)


## Escribe centrado en un punto.
func _write(font: Font, text: String, at: Vector2, font_size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	# Las cifras ocupan unos siete décimos del tamaño de la letra.
	draw_string(font, at + Vector2(-width * 0.5, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
