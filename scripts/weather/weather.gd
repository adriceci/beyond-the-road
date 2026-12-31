class_name Weather
extends RefCounted
## La hora, el cielo, la lluvia y la temperatura. Solo cuenta: quien lo dibuja es WeatherView.

signal changed_sky(sky: Kind)

enum Kind { CLEAR, CLOUDY, RAIN, STORM, FOG }

const NAMES: Dictionary[int, String] = {
	Kind.CLEAR: "Despejado", Kind.CLOUDY: "Nublado", Kind.RAIN: "Lluvia", Kind.STORM: "Tormenta", Kind.FOG: "Niebla",
}
## Nubes, lluvia y niebla de cada cielo, de 0 a 1.
const LOOKS: Dictionary[int, Vector3] = {
	Kind.CLEAR: Vector3(0.0, 0.0, 0.0), Kind.CLOUDY: Vector3(0.7, 0.0, 0.1), Kind.RAIN: Vector3(0.85, 0.55, 0.25),
	Kind.STORM: Vector3(1.0, 1.0, 0.4), Kind.FOG: Vector3(0.5, 0.0, 1.0),
}
const START_HOUR: float = 8.0
const SUNRISE: float = 6.0
const SUNSET: float = 20.5
## Segundos que dura una hora de día y una de noche.
const DAY_SECONDS: float = 110.0
const NIGHT_SECONDS: float = 45.0
## Lo que dura cada tiempo, en segundos, y lo que tarda en cambiar.
const SKY_SECONDS := Vector2(200.0, 480.0)
const BLEND_SECONDS: float = 40.0
## Lo que el suelo se moja y se seca por segundo, y lo que cuaja y se funde la nieve.
const SOAK_SPEED: float = 0.0032
const DRY_SPEED: float = 0.0009
const SNOW_SPEED: float = 0.004
const MELT_SPEED: float = 0.002
## Entre estas temperaturas se hiela el suelo; por debajo de la primera nieva.
const SNOW_BELOW: float = 1.0
const FROST := Vector2(0.0, -4.0)

var climate: Climate
var ground: GroundWeather
## Las pruebas y la zona de pruebas lo dejan parado.
var running: bool = false
var hour: float = START_HOUR
var day: int = 1
var sky: Kind = Kind.CLEAR
## Lo que se ve ahora: va hacia LOOKS poco a poco.
var clouds: float = 0.0
var rain: float = 0.0
var fog: float = 0.0
var temperature: float = 14.0

var _sky_left: float = 300.0
var _random := RandomNumberGenerator.new()


func _init(region_climate: Climate, ground_weather: GroundWeather) -> void:
	climate = region_climate
	ground = ground_weather
	ground.snow = climate.resting_snow
	temperature = _get_wanted_temperature()


func is_night() -> bool:
	return hour < SUNRISE or hour > SUNSET


## Altura del sol, de -1 a 1. Cero es el horizonte.
func get_sun_height() -> float:
	if is_night():
		var night: float = 24.0 - SUNSET + SUNRISE
		return -sin(PI * fposmod(hour - SUNSET, 24.0) / night)
	return sin(PI * (hour - SUNRISE) / (SUNSET - SUNRISE))


func is_snowing() -> bool:
	return rain > 0.05 and temperature < SNOW_BELOW


func advance(delta: float) -> void:
	if not running:
		return
	hour += delta / (NIGHT_SECONDS if is_night() else DAY_SECONDS)
	if hour >= 24.0:
		hour -= 24.0
		day += 1
	_sky_left -= delta
	if _sky_left <= 0.0:
		set_sky(_pick_sky())
	var look: Vector3 = LOOKS[sky]
	clouds = move_toward(clouds, look.x, delta / BLEND_SECONDS)
	rain = move_toward(rain, look.y, delta / BLEND_SECONDS)
	fog = move_toward(fog, look.z, delta / BLEND_SECONDS)
	temperature = lerpf(temperature, _get_wanted_temperature(), 1.0 - exp(-delta / 60.0))
	_change_ground(delta)


func set_sky(value: Kind) -> void:
	sky = value
	_sky_left = _random.randf_range(SKY_SECONDS.x, SKY_SECONDS.y)
	changed_sky.emit(sky)


## Llega de golpe a lo que pide el cielo. Para las pruebas y al viajar.
func settle() -> void:
	var look: Vector3 = LOOKS[sky]
	clouds = look.x
	rain = look.y
	fog = look.z
	temperature = _get_wanted_temperature()


## Pasan las horas sin jugarlas, por ejemplo al viajar o al dormir.
func skip(hours: float) -> void:
	var was: bool = running
	running = true
	var target: float = hours * DAY_SECONDS
	while target > 0.0:
		advance(5.0)
		target -= 5.0
	running = was


func _pick_sky() -> Kind:
	var total: float = 0.0
	for chance: float in climate.chances:
		total += chance
	var at: float = _random.randf() * total
	for i: int in climate.chances.size():
		at -= climate.chances[i]
		if at <= 0.0:
			return i as Kind
	return Kind.CLEAR


func _get_wanted_temperature() -> float:
	# Lo más caliente es a las tres de la tarde.
	var swing: float = cos((hour - 15.0) / 24.0 * TAU) * climate.daily_swing
	return climate.temperature + swing * (1.0 - 0.6 * clouds) - 3.0 * rain


func _change_ground(delta: float) -> void:
	var snowing: bool = is_snowing()
	if snowing:
		ground.snow = minf(ground.snow + SNOW_SPEED * rain * delta, 1.0)
	elif temperature > 2.0 and ground.snow > climate.resting_snow:
		var melted: float = minf(MELT_SPEED * delta, ground.snow - climate.resting_snow)
		ground.snow -= melted
		ground.wetness = minf(ground.wetness + melted * 0.5, 1.0)
	if rain > 0.05 and not snowing:
		ground.wetness = minf(ground.wetness + SOAK_SPEED * rain * delta, 1.0)
	else:
		var warm: float = clampf((temperature + 2.0) / 20.0, 0.15, 1.5) * (1.0 - 0.6 * clouds) * (0.3 if is_night() else 1.0)
		ground.wetness = move_toward(ground.wetness, -climate.dryness, DRY_SPEED * warm * delta)
	ground.frost = clampf(inverse_lerp(FROST.x, FROST.y, temperature), 0.0, 1.0)


func to_dictionary() -> Dictionary:
	return {"hour": hour, "day": day, "sky": int(sky), "left": _sky_left, "temperature": temperature,
		"look": Vector3(clouds, rain, fog), "wetness": ground.wetness, "snow": ground.snow, "running": running}


static func is_valid(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	for key: String in ["hour", "left", "temperature", "wetness", "snow"]:
		if not (state.get(key) is float and is_finite(state[key])):
			return false
	return state["hour"] >= 0.0 and state["hour"] < 24.0 and state.get("day") is int and state.get("sky") is int \
			and LOOKS.has(state["sky"]) and state.get("look") is Vector3 and state.get("running") is bool \
			and absf(state["wetness"]) <= 1.0 and state["snow"] >= 0.0 and state["snow"] <= 1.0


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	hour = state["hour"]
	day = state["day"]
	sky = state["sky"] as Kind
	_sky_left = state["left"]
	temperature = state["temperature"]
	var look: Vector3 = state["look"]
	clouds = look.x
	rain = look.y
	fog = look.z
	ground.wetness = state["wetness"]
	ground.snow = state["snow"]
	ground.frost = clampf(inverse_lerp(FROST.x, FROST.y, temperature), 0.0, 1.0)


func get_clock() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)]
