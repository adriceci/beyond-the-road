class_name WeatherView
extends Node3D
## Dibuja el tiempo: sol, cielo, niebla, lluvia y nieve, y avisa a los shaders del suelo.
## Con el tiempo parado deja la luz de la escena como está.

const NOON_DEGREES: float = 58.0
## Con la hora de empezar, la luz queda como la de siempre.
const START_YAW: float = 118.0
const YAW_PER_HOUR: float = 13.0
const SUN_LOW := Color(1.0, 0.62, 0.36)
const SUN_WARM := Color(1.0, 0.88, 0.72)
const SUN_HIGH := Color(1.0, 0.96, 0.9)
const MOON := Color(0.55, 0.66, 0.95)
const SUN_ENERGY: float = 1.35
const MOON_ENERGY: float = 0.24
const TOP_DAY := Color(0.29, 0.45, 0.62)
const TOP_DUSK := Color(0.24, 0.27, 0.45)
const TOP_NIGHT := Color(0.018, 0.028, 0.06)
const EDGE_DAY := Color(0.86, 0.8, 0.7)
const EDGE_DUSK := Color(0.98, 0.55, 0.3)
const EDGE_NIGHT := Color(0.05, 0.07, 0.13)
const GREY := Color(0.55, 0.58, 0.61)
const AMBIENT := Color(0.78, 0.74, 0.68)
const AMBIENT_NIGHT := Color(0.32, 0.4, 0.62)
const AMBIENT_ENERGY: float = 0.75
const NIGHT_AMBIENT_ENERGY: float = 0.42
const CLEAR_FOG: float = 0.0012
const THICK_FOG: float = 0.038
const DROPS: int = 1500
const FLAKES: int = 1100
const FALL_BOX := Vector3(13.0, 0.5, 13.0)
const FALL_HEIGHT: float = 9.0

@export var session: SpikeSession
@export var sun: DirectionalLight3D
@export var world: WorldEnvironment

var weather: Weather

var _environment: Environment
var _sky: ProceduralSkyMaterial
var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _sky_wait: float = 0.0
var _clouds := CloudView.new()


func setup(value: Weather) -> void:
	weather = value
	# La escena comparte su cielo con las demás copias: aquí se cambia uno propio.
	_environment = world.environment.duplicate()
	_environment.sky = _environment.sky.duplicate()
	_sky = _environment.sky.sky_material.duplicate()
	_environment.sky.sky_material = _sky
	world.environment = _environment
	_rain = _make_fall(DROPS, Vector3(0.012, 0.42, 0.012), Color(0.75, 0.82, 0.9, 0.38), 13.0, 0.9)
	_snow = _make_fall(FLAKES, Vector3(0.035, 0.035, 0.035), Color(0.95, 0.97, 1.0, 0.9), 1.7, 6.0)
	add_child(_clouds)
	_clouds.refresh(weather, 0.0, sun.global_basis.z)
	_tell_shaders()


func _exit_tree() -> void:
	for key: StringName in [&"weather_wetness", &"weather_frost", &"weather_snow", &"weather_rain"]:
		RenderingServer.global_shader_parameter_set(key, 0.0)


func _process(delta: float) -> void:
	if weather == null:
		return
	_tell_shaders()
	if not weather.running:
		return
	_light_up()
	_clouds.refresh(weather, delta, sun.global_basis.z)
	_sky_wait -= delta
	if _sky_wait <= 0.0:
		# Cambiar el cielo rehace la luz de ambiente: basta con un par de veces por segundo.
		_sky_wait = 0.5
		_paint_sky()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var ahead: Vector3 = (-camera.global_basis.z).slide(Vector3.UP) * 5.0
		for fall: GPUParticles3D in [_rain, _snow]:
			fall.global_position = camera.global_position + ahead + Vector3.UP * FALL_HEIGHT
	var snowing: bool = weather.is_snowing()
	_set_fall(_rain, 0.0 if snowing else weather.rain)
	_set_fall(_snow, weather.rain if snowing else 0.0)


func _tell_shaders() -> void:
	RenderingServer.global_shader_parameter_set(&"weather_wetness", weather.ground.wetness)
	RenderingServer.global_shader_parameter_set(&"weather_frost", weather.ground.frost)
	RenderingServer.global_shader_parameter_set(&"weather_snow", weather.ground.snow)
	RenderingServer.global_shader_parameter_set(&"weather_rain", 0.0 if weather.is_snowing() else weather.rain)


func _light_up() -> void:
	var height: float = weather.get_sun_height()
	var night: bool = weather.is_night()
	# De noche alumbra la luna desde el mismo lado.
	var lift: float = maxf(absf(height) * NOON_DEGREES, 5.0)
	sun.rotation_degrees = Vector3(-lift, START_YAW - (weather.hour - Weather.START_HOUR) * YAW_PER_HOUR, 0.0)
	var cover: float = 1.0 - 0.72 * weather.clouds
	if night:
		sun.light_color = MOON
		sun.light_energy = MOON_ENERGY * smoothstep(0.0, 0.25, -height) * cover
	else:
		sun.light_color = SUN_LOW.lerp(SUN_WARM, smoothstep(0.08, 0.4, height)).lerp(SUN_HIGH, smoothstep(0.45, 0.9, height))
		sun.light_energy = SUN_ENERGY * smoothstep(0.0, 0.16, height) * cover
	sun.shadow_opacity = lerpf(0.85, 0.45, weather.clouds)


func _paint_sky() -> void:
	var height: float = weather.get_sun_height()
	var daylight: float = smoothstep(-0.12, 0.3, height)
	var dusk: float = (1.0 - smoothstep(0.0, 0.34, absf(height))) * (1.0 - 0.8 * weather.clouds)
	var top: Color = TOP_NIGHT.lerp(TOP_DAY, daylight).lerp(TOP_DUSK, dusk * 0.7)
	var edge: Color = EDGE_NIGHT.lerp(EDGE_DAY, daylight).lerp(EDGE_DUSK, dusk * 0.8)
	var grey: Color = GREY * lerpf(0.09, 1.0, daylight) * lerpf(1.0, 0.72, weather.rain)
	grey.a = 1.0
	var cover: float = maxf(weather.clouds, weather.fog * 0.8)
	_sky.sky_top_color = top.lerp(grey * 0.85, cover)
	_sky.sky_horizon_color = edge.lerp(grey, cover)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color(0.42, 0.42, 0.4) * lerpf(0.06, 1.0, daylight)
	_environment.ambient_light_color = AMBIENT_NIGHT.lerp(AMBIENT, daylight)
	_environment.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY, AMBIENT_ENERGY, daylight)
	_environment.fog_enabled = true
	_environment.fog_light_color = _sky.sky_horizon_color
	_environment.fog_light_energy = lerpf(0.35, 1.0, daylight)
	_environment.fog_sky_affect = weather.fog * 0.8
	# De madrugada queda algo de bruma en el valle.
	var mist: float = (1.0 - smoothstep(0.0, 0.3, height)) * 0.12
	_environment.fog_density = lerpf(CLEAR_FOG, THICK_FOG, pow(maxf(weather.fog, mist), 1.6))


func _set_fall(fall: GPUParticles3D, amount: float) -> void:
	fall.emitting = amount > 0.02
	fall.amount_ratio = clampf(amount, 0.05, 1.0)


func _make_fall(count: int, size: Vector3, color: Color, speed: float, seconds: float) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = FALL_BOX
	process.direction = Vector3(0.06, -1.0, 0.03)
	process.spread = 3.0
	process.initial_velocity_min = speed * 0.9
	process.initial_velocity_max = speed * 1.1
	process.gravity = Vector3.ZERO
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mesh.material = material
	var fall := GPUParticles3D.new()
	fall.amount = count
	fall.lifetime = seconds
	fall.process_material = process
	fall.draw_pass_1 = mesh
	fall.local_coords = false
	fall.emitting = false
	fall.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 18, 32))
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fall)
	return fall
