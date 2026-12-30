extends SceneTree
## Comprueba la línea base del proyecto (Fase 0). Termina con código 0 si todo
## es correcto y 1 si algo falla.
##
## Uso: godot --headless --path . --script res://tests/smoke_test.gd

const EXPECTED_VERSION: String = "4.8.0-stable"
const EXPECTED_PHYSICS: String = "Jolt Physics"

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var info: Dictionary = Engine.get_version_info()
	var version: String = "%d.%d.%d-%s" % [
		info["major"], info["minor"], info["patch"], info["status"],
	]
	_check(version == EXPECTED_VERSION, "versión del motor: %s" % version)

	var physics: String = ProjectSettings.get_setting("physics/3d/physics_engine")
	_check(physics == EXPECTED_PHYSICS, "backend físico: %s" % physics)

	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(scene_path) as PackedScene
	_check(packed != null, "la escena principal carga: %s" % scene_path)
	if packed != null:
		var scene: Node = packed.instantiate()
		root.add_child(scene)
		await process_frame
		await process_frame
		var grid: ReferenceGrid = scene.get_node_or_null("ReferenceGrid") as ReferenceGrid
		_check(grid != null, "la cuadrícula tiene su script")
		if grid != null:
			var size: Vector3 = grid.get_aabb().size
			# Godot da un grosor mínimo de 0,00001 m a las mallas planas.
			_check(size.distance_to(Vector3(32.0, 0.0, 32.0)) < 0.001, "la zona mide 32 x 32 m")
		var label: Label = scene.get_node_or_null("DebugOverlay/InfoLabel") as Label
		_check(label != null and not label.text.is_empty(), "el panel de debug muestra datos")

	print("Resultado: %s" % ("OK" if _failures == 0 else "%d fallo(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	print("[%s] %s" % ["OK" if condition else "FALLO", description])
	if not condition:
		_failures += 1
