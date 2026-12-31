class_name AmbienceAudio
extends AudioModule
## Bosque, viento, pájaros y crujidos.

const BUS: StringName = &"Ambiente"
const ON_FOOT_DB: float = -22.0
const DRIVING_DB: float = -30.0
## Altura sobre el punto de salida a la que manda el viento, en metros.
const HIGH_M: float = 20.0
const TREES_M: float = 25.0
## Con tantos árboles alrededor, el bosque suena del todo.
const DENSE_TREES: float = 60.0
## Tras un ruido fuerte, los pájaros cercanos callan este tiempo.
const HUSH_SECONDS: float = 20.0
const LOOK_SECONDS: float = 1.0

var _forest: SoundLoop
var _wind: SoundLoop
var _rain: SoundLoop
var _thunder_in: float = 20.0
var _bird_in: float = 6.0
var _creak_in: float = 40.0
var _hush: float = 0.0
var _look_in: float = 0.0
var _density: float = 0.5
var _near: Array[Obstacle] = []
var _low_height: float = 0.0


func _prepare() -> void:
	_forest = add_loop(&"ambience_forest", BUS, ON_FOOT_DB, false)
	_wind = add_loop(&"ambience_wind", BUS, ON_FOOT_DB, false)
	_rain = add_loop(&"ambience_rain", BUS, ON_FOOT_DB + 3.0, false)
	_low_height = session.vehicle_spawn.global_position.y
	var ground: SurfaceSample = session.terrain.service.get_surface_sample(session.vehicle_spawn.global_position)
	if ground != null:
		_low_height = ground.height


## De 0, junto a la salida, a 1, en lo alto.
func get_height_share() -> float:
	return clampf((_get_place().y - _low_height) / HIGH_M, 0.0, 1.0)


func is_hushed() -> bool:
	return _hush > 0.0


func update(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_SECONDS
		_look_around()
	_hush = maxf(_hush - delta, 0.0)
	if _is_noisy():
		_hush = HUSH_SECONDS
	var gain: float = audio.get_duck_gain() * (1.0 if session.is_on_foot() else db_to_linear(DRIVING_DB - ON_FOOT_DB))
	var height: float = get_height_share()
	_forest.follow(gain * (0.35 + 0.65 * _density) * (1.0 - 0.5 * height), delta)
	_wind.follow(gain * (0.3 + 0.9 * height), delta)
	var weather: Weather = session.weather
	_rain.follow(gain * weather.rain if not weather.is_snowing() else 0.0, delta)
	if weather.sky == Weather.Kind.STORM and weather.rain > 0.7:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			_thunder_in = 28.0 + SoundBank.vary(16.0)
			board.play(&"ambience_thunder", BUS, -9.0 + SoundBank.vary(3.0), _get_place() + Vector3(SoundBank.vary(60.0), 30.0, SoundBank.vary(60.0)))
	_bird_in -= delta
	if _bird_in <= 0.0:
		_bird_in = 32.0 + SoundBank.vary(16.0)
		# Los pájaros callan de noche y con lluvia.
		if not is_hushed() and weather.rain < 0.1 and not weather.is_night():
			_sing(&"ambience_bird", -19.0 - 5.0 * height)
	_creak_in -= delta
	if _creak_in <= 0.0:
		_creak_in = 60.0 + SoundBank.vary(30.0)
		_sing(&"ambience_creak", -25.0)


func _is_noisy() -> bool:
	return audio.vehicle.motor.rpm > 0.1 or (session.tools.is_using()
			and session.tools.get_tool_in_use().action == ToolDefinition.Action.SAW)


func _get_place() -> Vector3:
	return session.player.global_position if session.is_on_foot() else session.vehicle.global_position


func _look_around() -> void:
	var here := Vector2(_get_place().x, _get_place().z)
	_near.clear()
	for obstacle: Obstacle in session.terrain.obstacles.obstacles:
		if obstacle.is_standing_tree() and obstacle.position.distance_squared_to(here) < TREES_M * TREES_M:
			_near.append(obstacle)
	_density = clampf(_near.size() / DENSE_TREES, 0.0, 1.0)


## Desde lo alto de un árbol cercano.
func _sing(sound: StringName, level_db: float) -> void:
	if _near.is_empty():
		return
	var tree: Obstacle = _near[int(absf(SoundBank.vary(1.0)) * (_near.size() - 1))]
	board.play(sound, BUS, level_db, session.terrain.get_obstacle_ground(tree) + Vector3.UP * tree.get_tree_height())
