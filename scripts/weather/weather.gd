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
## Los tiempos que se deciden por adelantado. Son los que salen en la previsión.
const PLANNED: int = 2
## Si salen varios iguales seguidos se decide alguno más, para saber cuándo cambia de verdad.
const MAX_PLANNED: int = 8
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
## Cuánto hay de las nubes de cada clima, de 0 a 1. Entre todas suman 1.
var cloud_shares: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]

var _sky_left: float = 300.0
## Lo que viene después, en orden: qué cielo (x) y cuántos segundos dura (y).
var _planned: Array[Vector2] = []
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
		_plan()
		var next: Vector2 = _planned.pop_front()
		set_sky(int(next.x) as Kind)
		_sky_left = next.y
	var look: Vector3 = LOOKS[sky]
	clouds = move_toward(clouds, look.x, delta / BLEND_SECONDS)
	rain = move_toward(rain, look.y, delta / BLEND_SECONDS)
	fog = move_toward(fog, look.z, delta / BLEND_SECONDS)
	for kind: int in cloud_shares.size():
		cloud_shares[kind] += ((1.0 if kind == sky else 0.0) - cloud_shares[kind]) * (1.0 - exp(-delta * 3.0 / BLEND_SECONDS))
	temperature = lerpf(temperature, _get_wanted_temperature(), 1.0 - exp(-delta / 60.0))
	_change_ground(delta)


func set_sky(value: Kind) -> void:
	sky = value
	_sky_left = _random.randf_range(SKY_SECONDS.x, SKY_SECONDS.y)
	changed_sky.emit(sky)


func _plan() -> void:
	while _planned.size() < PLANNED or (_planned.size() < MAX_PLANNED
			and _planned.all(func(next: Vector2) -> bool: return int(next.x) == sky)):
		_planned.append(Vector2(_pick_sky(), _random.randf_range(SKY_SECONDS.x, SKY_SECONDS.y)))


## El tiempo de ahora y los que vienen: qué cielo (x) y a qué hora se acaba (y).
func get_forecast() -> Array[Vector2]:
	_plan()
	var end: float = _get_hour_after(hour, maxf(_sky_left, 0.0))
	var result: Array[Vector2] = [Vector2(sky, end)]
	for next: Vector2 in _planned:
		end = _get_hour_after(end, next.y)
		if int(result[-1].x) == int(next.x):
			result[-1].y = end
		else:
			result.append(Vector2(next.x, end))
	return result


## Lo que hay ahora y el siguiente cambio: hora a la que empieza (x), qué cielo (y) y qué
## temperatura habrá (z). Si no se espera ningún cambio, solo lo de ahora.
func get_slots() -> Array[Vector3]:
	var result: Array[Vector3] = [Vector3(hour, sky, temperature)]
	var parts: Array[Vector2] = get_forecast()
	if parts.size() > 1:
		var look: Vector3 = LOOKS[int(parts[1].x)]
		result.append(Vector3(parts[0].y, parts[1].x, _get_usual_temperature(parts[0].y, look.x, look.y)))
	return result


## La hora que será dentro de unos segundos. De noche el reloj corre más.
static func _get_hour_after(from: float, seconds: float) -> float:
	var at: float = from
	while seconds > 0.0:
		var night: bool = at < SUNRISE or at >= SUNSET
		var speed: float = NIGHT_SECONDS if night else DAY_SECONDS
		var limit: float = SUNRISE if at < SUNRISE else 24.0 if night else SUNSET
		var step: float = minf(seconds / speed, limit - at)
		at += step
		seconds -= maxf(step, 0.0001) * speed
		if at >= 24.0:
			at = 0.0
	return at


## Llega de golpe a lo que pide el cielo. Para las pruebas y al viajar.
func settle() -> void:
	var look: Vector3 = LOOKS[sky]
	clouds = look.x
	rain = look.y
	fog = look.z
	_settle_clouds()
	temperature = _get_wanted_temperature()


func _settle_clouds() -> void:
	for kind: int in cloud_shares.size():
		cloud_shares[kind] = 1.0 if kind == sky else 0.0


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
	return _get_usual_temperature(hour, clouds, rain)


func _get_usual_temperature(at: float, cloudy: float, rainy: float) -> float:
	# Lo más caliente es a las tres de la tarde.
	var swing: float = cos((at - 15.0) / 24.0 * TAU) * climate.daily_swing
	return climate.temperature + swing * (1.0 - 0.6 * cloudy) - 3.0 * rainy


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
		"look": Vector3(clouds, rain, fog), "wetness": ground.wetness, "snow": ground.snow, "running": running,
		"planned": PackedVector2Array(_planned)}


static func is_valid(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	for key: String in ["hour", "left", "temperature", "wetness", "snow"]:
		if not (state.get(key) is float and is_finite(state[key])):
			return false
	return state["hour"] >= 0.0 and state["hour"] < 24.0 and state.get("day") is int and state.get("sky") is int \
			and LOOKS.has(state["sky"]) and state.get("look") is Vector3 and state.get("running") is bool \
			and _is_valid_plan(state.get("planned", PackedVector2Array())) and absf(state["wetness"]) <= 1.0 and state["snow"] >= 0.0 and state["snow"] <= 1.0


## Las partidas anteriores a la previsión no lo traen: se decide al cargar.
static func _is_valid_plan(plan: Variant) -> bool:
	if not plan is PackedVector2Array or plan.size() > MAX_PLANNED:
		return false
	for next: Vector2 in plan:
		if not LOOKS.has(int(next.x)) or not (next.y > 0.0 and next.y <= SKY_SECONDS.y):
			return false
	return true


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	hour = state["hour"]
	day = state["day"]
	sky = state["sky"] as Kind
	_sky_left = state["left"]
	_planned.assign(state.get("planned", PackedVector2Array()))
	temperature = state["temperature"]
	var look: Vector3 = state["look"]
	clouds = look.x
	rain = look.y
	fog = look.z
	_settle_clouds()
	ground.wetness = state["wetness"]
	ground.snow = state["snow"]
	ground.frost = clampf(inverse_lerp(FROST.x, FROST.y, temperature), 0.0, 1.0)


func get_clock() -> String:
	return format_hour(hour)


static func format_hour(value: float) -> String:
	return "%02d:%02d" % [int(value), int(fmod(value, 1.0) * 60.0)]
