class_name AudioSettings
extends RefCounted
## Volúmenes que elige el jugador. Se guardan aparte de la partida.

## Canales que se pueden ajustar y cómo se llaman en el menú.
const NAMES: Dictionary[StringName, String] = {
	&"Master": "General",
	&"Efectos": "Efectos",
	&"Ambiente": "Ambiente",
	&"Musica": "Música",
}
## Volumen de fábrica. La música y el ambiente acompañan: mandan el motor y el suelo.
const DEFAULTS: Dictionary[StringName, float] = {
	&"Master": 1.0,
	&"Efectos": 1.0,
	&"Ambiente": 0.5,
	&"Musica": 0.5,
}
const SECTION: String = "audio"

## Las pruebas usan otro archivo.
static var path: String = "user://settings.cfg"
## Baja a 0 mientras la ventana del juego no es la activa.
static var window_gain: float = 1.0:
	set(value):
		window_gain = value
		_apply(&"Master")

static var _volumes: Dictionary[StringName, float] = {}


## Lee lo guardado, o deja el volumen de fábrica.
static func load_saved() -> void:
	var file := ConfigFile.new()
	var error: Error = file.load(path)
	for bus: StringName in NAMES:
		var saved: Variant = file.get_value(SECTION, bus, DEFAULTS[bus]) if error == OK else DEFAULTS[bus]
		_volumes[bus] = clampf(saved, 0.0, 1.0) if saved is float or saved is int else DEFAULTS[bus]
		_apply(bus)


## De 0 a 1.
static func get_volume(bus: StringName) -> float:
	return _volumes.get(bus, DEFAULTS.get(bus, 1.0))


static func set_volume(bus: StringName, value: float) -> void:
	_volumes[bus] = clampf(value, 0.0, 1.0)
	_apply(bus)


## Conserva lo que haya en el archivo que no sea de sonido.
static func save() -> Error:
	var file := ConfigFile.new()
	file.load(path)
	for bus: StringName in NAMES:
		file.set_value(SECTION, bus, get_volume(bus))
	return file.save(path)


static func _apply(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var gain: float = get_volume(bus) * (window_gain if bus == &"Master" else 1.0)
	AudioServer.set_bus_mute(index, gain < 0.005)
	# El oído nota las diferencias por proporciones: al cuadrado, la mitad suena a la mitad.
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(gain * gain, 0.0001)))
