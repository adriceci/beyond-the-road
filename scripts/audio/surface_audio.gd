class_name SurfaceAudio
extends Resource
## Cómo suena un suelo. Cada campo es el nombre de un sonido de assets/audio, sin el
## número de la variante; vacío si no suena.

@export var roll: StringName = &""
@export var slip: StringName = &""
@export var step: StringName = &""
@export var dig: StringName = &""
@export var drop: StringName = &""
@export var rake: StringName = &""
@export var dump: StringName = &""
## Volumen al rodar cuando está bien compactado, respecto a cuando está suelto.
@export_range(0.0, 1.0, 0.05) var packed_level: float = 1.0
