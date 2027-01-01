class_name GameSettings
extends RefCounted
## Opciones de imagen y de juego que elige el jugador. Van en el mismo archivo que el sonido,
## aparte de la partida.

enum Quality { LOW, MEDIUM, HIGH }

const SECTION: String = "game"
const QUALITY_NAMES: Dictionary[int, String] = {Quality.LOW: "Baja", Quality.MEDIUM: "Media", Quality.HIGH: "Alta"}
const DEFAULTS: Dictionary[String, Variant] = {
	"fullscreen": false, "vsync": true, "scale": 1.0, "quality": Quality.HIGH, "grass": 2, "shadows": true,
	"mouse_speed": 1.0, "minimap": true, "compass": true, "tips": true, "tips_seen": "",
}
const GRASS_NAMES: Dictionary[int, String] = {0: "Sin hierba", 1: "Poca", 2: "Normal"}
## Parte de la distancia de su calidad a la que se ve la hierba.
const GRASS_SHARE: Dictionary[int, float] = {0: 0.0, 1: 0.5, 2: 1.0}
## Hasta dónde llegan las sombras, su tamaño, y desde dónde se deja de ver la hierba.
const SHADOWS: Dictionary[int, float] = {Quality.LOW: 25.0, Quality.MEDIUM: 40.0, Quality.HIGH: 60.0}
const SHADOW_SIZE: Dictionary[int, int] = {Quality.LOW: 1024, Quality.MEDIUM: 2048, Quality.HIGH: 4096}
const GRASS: Dictionary[int, float] = {Quality.LOW: 14.0, Quality.MEDIUM: 22.0, Quality.HIGH: 30.0}
## La distancia a un chunk se mide desde su centro: hasta su esquina hay esto más.
const CHUNK_MARGIN_M: float = 12.0
## Hasta dónde llega el suelo con todo el detalle, respecto a la calidad alta.
const DETAIL: Dictionary[int, float] = {Quality.LOW: 0.45, Quality.MEDIUM: 0.7, Quality.HIGH: 1.0}
const GRASS_GROUP: StringName = &"grass"
const MIN_SCALE: float = 0.5

static var _values: Dictionary[String, Variant] = {}


static func get_detail_factor() -> float:
	return DETAIL[get_value("quality")]


static func load_saved() -> void:
	_values.clear()
	var file := ConfigFile.new()
	if file.load(AudioSettings.path) != OK:
		return
	for key: String in DEFAULTS:
		var saved: Variant = file.get_value(SECTION, key, DEFAULTS[key])
		if typeof(saved) == typeof(DEFAULTS[key]):
			_values[key] = saved
	_values["scale"] = clampf(get_value("scale"), MIN_SCALE, 1.0)
	_values["quality"] = clampi(get_value("quality"), 0, QUALITY_NAMES.size() - 1)
	_values["grass"] = clampi(get_value("grass"), 0, GRASS_NAMES.size() - 1)
	_values["mouse_speed"] = clampf(get_value("mouse_speed"), 0.3, 2.0)


static func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS[key])


static func is_on(key: String) -> bool:
	return get_value(key)


static func set_value(key: String, value: Variant) -> void:
	_values[key] = value


## Conserva lo que haya en el archivo de los demás.
static func save() -> Error:
	var file := ConfigFile.new()
	file.load(AudioSettings.path)
	for key: String in DEFAULTS:
		file.set_value(SECTION, key, get_value(key))
	return file.save(AudioSettings.path)


## Pantalla completa, sincronización y resolución del dibujo.
static func apply_window(root: Window) -> void:
	root.scaling_3d_scale = get_value("scale")
	if DisplayServer.get_name() == "headless":
		return
	var full: bool = is_on("fullscreen")
	if full != (root.mode == Window.MODE_FULLSCREEN):
		root.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if is_on("vsync") else DisplayServer.VSYNC_DISABLED)


## Lo que se dibuja de un mundo ya creado.
static func apply_quality(sun: DirectionalLight3D, environment: Environment) -> void:
	var quality: int = get_value("quality")
	sun.directional_shadow_max_distance = SHADOWS[quality]
	sun.shadow_enabled = is_on("shadows")
	environment.ssao_enabled = quality == Quality.HIGH
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[quality], true)
	for grass: Node in sun.get_tree().get_nodes_in_group(GRASS_GROUP):
		var view := grass as GeometryInstance3D
		var reach: float = GRASS[quality] * GRASS_SHARE[get_value("grass")]
		view.visible = reach > 0.0
		if reach <= 0.0:
			continue
		view.visibility_range_end = reach + CHUNK_MARGIN_M
		var material := view.material_override as ShaderMaterial
		material.set_shader_parameter("fade_end", reach)
		material.set_shader_parameter("fade_start", reach * 0.66)
