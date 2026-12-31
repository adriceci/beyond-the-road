class_name CloudView
extends MeshInstance3D
## Las nubes. Cada clima tiene las suyas y al cambiar pasan poco a poco de unas a otras.

## De cada clima: hilos altos, copos sueltos, manto y banco bajo, de 0 a 1.
const LAYERS: Dictionary[int, Vector4] = {
	Weather.Kind.CLEAR: Vector4(0.8, 0.34, 0.0, 0.0),
	Weather.Kind.CLOUDY: Vector4(0.0, 0.72, 0.4, 0.0),
	Weather.Kind.RAIN: Vector4(0.0, 0.0, 1.0, 0.0),
	Weather.Kind.STORM: Vector4(0.0, 0.85, 1.0, 0.0),
	Weather.Kind.FOG: Vector4(0.0, 0.0, 0.55, 1.0),
}
## Lo oscuras que son, de 0 a 1, y lo deprisa que pasan.
const TONES: Dictionary[int, Vector2] = {
	Weather.Kind.CLEAR: Vector2(0.0, 1.0), Weather.Kind.CLOUDY: Vector2(0.25, 1.4), Weather.Kind.RAIN: Vector2(0.55, 1.8),
	Weather.Kind.STORM: Vector2(0.9, 4.0), Weather.Kind.FOG: Vector2(0.15, 0.4),
}
const WIND := Vector2(0.0011, 0.0006)
const LIT := Color(1.0, 0.98, 0.95)
const LIT_DUSK := Color(1.0, 0.68, 0.48)
const LIT_NIGHT := Color(0.1, 0.12, 0.19)
const SHADE := Color(0.68, 0.73, 0.8)
const SHADE_DUSK := Color(0.5, 0.4, 0.5)
const SHADE_NIGHT := Color(0.03, 0.04, 0.075)
const DARK := Color(0.19, 0.21, 0.25)

var amounts := Vector4.ZERO

var _paint := ShaderMaterial.new()
var _drift := Vector2.ZERO


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 2.0
	dome.radial_segments = 24
	dome.rings = 12
	mesh = dome
	_paint.shader = preload("res://resources/materials/clouds.gdshader")
	_paint.set_shader_parameter("noise", preload("res://resources/materials/cloud_noise.tres"))
	# Antes que el agua, el humo y lo demás que se transparenta.
	_paint.render_priority = Material.RENDER_PRIORITY_MIN
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# El shader la lleva con la cámara, así que no debe descartarse nunca.
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)


## to_sun es la dirección hacia el sol o la luna.
func refresh(weather: Weather, delta: float, to_sun: Vector3) -> void:
	amounts = Vector4.ZERO
	var tone := Vector2.ZERO
	for kind: int in LAYERS:
		amounts += LAYERS[kind] * weather.cloud_shares[kind]
		tone += TONES[kind] * weather.cloud_shares[kind]
	_drift += WIND * tone.y * delta
	var height: float = weather.get_sun_height()
	var daylight: float = smoothstep(-0.12, 0.3, height)
	var dusk: float = (1.0 - smoothstep(0.0, 0.34, absf(height))) * (1.0 - tone.x)
	var dark: Color = DARK * lerpf(0.12, 1.0, daylight)
	_paint.set_shader_parameter("layers", amounts)
	_paint.set_shader_parameter("drift", _drift)
	_paint.set_shader_parameter("sun_side", to_sun)
	_paint.set_shader_parameter("lit", LIT_NIGHT.lerp(LIT, daylight).lerp(LIT_DUSK, dusk * 0.75).lerp(dark * 1.5, tone.x))
	_paint.set_shader_parameter("shade", SHADE_NIGHT.lerp(SHADE, daylight).lerp(SHADE_DUSK, dusk * 0.7).lerp(dark, tone.x))
