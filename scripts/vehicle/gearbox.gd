class_name Gearbox
extends RefCounted
## Marcha y revoluciones, para el sonido y el cuadro de mandos. Al vehículo todavía no le
## afectan: empuja igual en todas, y aquí se fingen tres (docs/audio.md).

## Velocidad de las ruedas a la que se agota cada marcha, en m/s.
const GEARS: PackedFloat32Array = [5.0, 11.0, 18.0]
## Se reduce esto por debajo de cada límite, para no ir y venir.
const MARGIN: float = 1.0
const SMOOTH_SECONDS: float = 0.15

## 0 es la primera.
var gear: int = 0
## De 0, ralentí, a 1, al máximo.
var rpm: float = 0.0


## wheel_speed es la velocidad media de los neumáticos en m/s, patinen o no.
func advance(wheel_speed: float, slipping: bool, delta: float) -> void:
	if not slipping:
		while gear < GEARS.size() - 1 and wheel_speed > GEARS[gear]:
			gear += 1
		while gear > 0 and wheel_speed < GEARS[gear - 1] - MARGIN:
			gear -= 1
	rpm = lerpf(rpm, clampf(wheel_speed / GEARS[gear], 0.0, 1.0), 1.0 - exp(-delta / SMOOTH_SECONDS))


func reset() -> void:
	gear = 0
	rpm = 0.0
