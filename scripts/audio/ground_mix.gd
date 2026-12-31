class_name GroundMix
extends RefCounted
## Cuánto suena cada suelo bajo las ruedas, y dónde.

## Humedad entre la que la tierra pasa a sonar a barro. Es donde cambia de color.
const DRY_MOISTURE: float = 0.30
const WET_MOISTURE: float = 0.62
const FULL_SPEED: float = 10.0
const SLIP_START: float = 0.8
const SLIP_FULL: float = 3.0
## Capa suelta con la que un suelo suena del todo suelto, en metros.
const LOOSE_M: float = 0.04

## Nivel de cada sonido de rodar o de patinar, de 0 a 1.
var levels: Dictionary[StringName, float] = {}

var _places: Dictionary[StringName, Vector3] = {}


func clear() -> void:
	levels.clear()
	_places.clear()


## Qué suelos suenan en un punto y en qué proporción. Suman 1.
static func get_parts(surface: SurfaceSample) -> Dictionary[SurfaceAudio, float]:
	var parts: Dictionary[SurfaceAudio, float] = {}
	_add_material(parts, surface.material, surface.moisture, surface.cover)
	if surface.cover < 1.0:
		_add_material(parts, surface.under_material, surface.under_moisture, 1.0 - surface.cover)
	return parts


## El suelo que más suena en un punto, o null.
static func get_main(surface: SurfaceSample) -> SurfaceAudio:
	var best: SurfaceAudio = null
	if surface != null:
		var parts: Dictionary[SurfaceAudio, float] = get_parts(surface)
		for part: SurfaceAudio in parts:
			if best == null or parts[part] > parts[best]:
				best = part
	return best


static func get_wetness(moisture: float) -> float:
	return smoothstep(DRY_MOISTURE, WET_MOISTURE, moisture)


static func _add_material(parts: Dictionary[SurfaceAudio, float], material: MaterialDefinition,
		moisture: float, weight: float) -> void:
	if material == null or weight <= 0.0:
		return
	var wet: float = get_wetness(moisture) if material.wet_audio != null else 0.0
	for pair: Array in [[material.audio, 1.0 - wet], [material.wet_audio, wet]]:
		if pair[0] != null and pair[1] > 0.0:
			parts[pair[0]] = parts.get(pair[0], 0.0) + weight * pair[1]


## Suma una rueda. rest_load es lo que carga parada, en N.
func add_wheel(wheel: VehicleWheel, rest_load: float) -> void:
	if not wheel.grounded or wheel.surface == null:
		return
	var parts: Dictionary[SurfaceAudio, float] = get_parts(wheel.surface)
	var roll: float = clampf(wheel.load_n / rest_load, 0.0, 2.0) * minf(wheel.ground_speed / FULL_SPEED, 1.0)
	var slip: float = smoothstep(SLIP_START, SLIP_FULL, absf(wheel.slip.y))
	var loose: float = clampf(wheel.surface.loose_depth / LOOSE_M, 0.0, 1.0)
	for audio: SurfaceAudio in parts:
		_add(audio.roll, parts[audio] * roll * lerpf(audio.packed_level, 1.0, loose) * 0.25, wheel.contact_point)
		_add(audio.slip, parts[audio] * slip * 0.4, wheel.contact_point)
	if wheel.is_in_water():
		_add(&"ground_water", minf(wheel.ground_speed / 6.0 + slip, 1.0) * 0.4, wheel.contact_point)


## Punto medio de las ruedas que lo producen, según lo que aporta cada una.
func get_place(sound: StringName) -> Vector3:
	return _places[sound] / levels[sound]


func _add(sound: StringName, amount: float, at: Vector3) -> void:
	if sound != &"" and amount > 0.0001:
		levels[sound] = levels.get(sound, 0.0) + amount
		_places[sound] = _places.get(sound, Vector3.ZERO) + at * amount
