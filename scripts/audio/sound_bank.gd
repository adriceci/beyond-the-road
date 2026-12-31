class_name SoundBank
extends RefCounted
## Encuentra los archivos de cada sonido y elige una variante distinta cada vez. Usa su
## propio azar: el sonido no puede cambiar lo que pasa en el juego.

const FOLDER: String = "res://assets/audio"

static var _streams: Dictionary[StringName, Array] = {}
static var _last: Dictionary[StringName, int] = {}
static var _random := RandomNumberGenerator.new()


## Todas las variantes. Vacío si el sonido no existe.
static func get_variants(sound: StringName) -> Array:
	if not _streams.has(sound):
		var base: String = "%s/%s/%s" % [FOLDER, String(sound).get_slice("_", 0), sound]
		var found: Array = []
		if ResourceLoader.exists(base + ".wav"):
			found.append(load(base + ".wav"))
		while ResourceLoader.exists("%s_%02d.wav" % [base, found.size() + 1]):
			found.append(load("%s_%02d.wav" % [base, found.size() + 1]))
		if found.is_empty():
			push_error("No existe el sonido %s" % sound)
		_streams[sound] = found
	return _streams[sound]


## Una variante al azar, distinta de la anterior si hay más de una. Null si no existe.
static func pick(sound: StringName) -> AudioStream:
	var variants: Array = get_variants(sound)
	if variants.is_empty():
		return null
	var index: int = 0
	if variants.size() > 1:
		index = (_last.get(sound, -1) + _random.randi_range(1, variants.size() - 1)) % variants.size() \
				if _last.has(sound) else _random.randi_range(0, variants.size() - 1)
	_last[sound] = index
	return variants[index]


static func vary(amount: float) -> float:
	return _random.randf_range(-amount, amount)
