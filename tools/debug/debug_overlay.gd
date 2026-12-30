class_name DebugOverlay
extends CanvasLayer
## Muestra en pantalla la configuración con la que se ejecuta el spike, para que
## las capturas y mediciones sean reproducibles (spike, apartado 18).

const REFRESH_SECONDS: float = 0.25

@onready var _label: Label = %InfoLabel

var _environment_text: String = ""
var _elapsed: float = REFRESH_SECONDS


func _ready() -> void:
	_environment_text = "\n".join(PackedStringArray([
		"Godot %s" % Engine.get_version_info()["string"],
		"Física: %s a %d Hz" % [
			ProjectSettings.get_setting("physics/3d/physics_engine"),
			Engine.physics_ticks_per_second,
		],
		"Renderer: %s" % RenderingServer.get_current_rendering_method(),
		"GPU: %s" % RenderingServer.get_video_adapter_name(),
	]))


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < REFRESH_SECONDS:
		return
	_elapsed = 0.0
	_label.text = "%s\nFPS: %d" % [_environment_text, Engine.get_frames_per_second()]
