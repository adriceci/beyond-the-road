class_name Climate
extends Resource
## Qué tiempo hace en una región.

## Media del día y lo que sube a mediodía y baja de madrugada.
@export_range(-30.0, 40.0, 0.5, "suffix:°C") var temperature: float = 14.0
@export_range(0.0, 20.0, 0.5, "suffix:°C") var daily_swing: float = 6.0
## Lo probable que es cada tiempo, en este orden: despejado, nublado, lluvia, tormenta y niebla.
@export var chances: PackedFloat32Array = PackedFloat32Array([0.45, 0.25, 0.16, 0.05, 0.09])
## Nieve que hay siempre en el suelo, de 0 a 1.
@export_range(0.0, 1.0, 0.05) var resting_snow: float = 0.0
## Lo seco que acaba el suelo si no llueve, de 0 a 1.
@export_range(0.0, 1.0, 0.05) var dryness: float = 0.35
