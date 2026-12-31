class_name WheelGrip
extends RefCounted
## Cómo va una rueda. Lo usan la pantalla y el sonido, para que digan lo mismo.

enum Grip { AIRBORNE, FIRM, SOFT, SINKING, SLIPPING }

## Resistencia a la rodadura desde la que el suelo se considera blando, y desde la que se
## hunde: ahí la presión del neumático dobla lo que el suelo aguanta.
const SOFT_RESISTANCE: float = 0.03
const SINKING_RESISTANCE: float = 0.115
## Diferencia de velocidad entre la rueda y el suelo desde la que patina, en m/s.
const SLIP_SPEED: float = 1.5


static func classify(grounded: bool, resistance: float, slip: float) -> Grip:
	if not grounded:
		return Grip.AIRBORNE
	if slip > SLIP_SPEED:
		return Grip.SLIPPING
	if resistance > SINKING_RESISTANCE:
		return Grip.SINKING
	return Grip.SOFT if resistance > SOFT_RESISTANCE else Grip.FIRM
