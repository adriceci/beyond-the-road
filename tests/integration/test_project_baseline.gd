extends TestCase
## Línea base fijada en el README.


func test_engine_version() -> void:
	var info: Dictionary = Engine.get_version_info()
	var version: String = "%d.%d.%d-%s" % [
		info["major"], info["minor"], info["patch"], info["status"]]
	check(version == "4.8.0-stable", "versión del motor: %s" % version)


func test_physics_backend() -> void:
	var backend: String = ProjectSettings.get_setting("physics/3d/physics_engine")
	check(backend == "Jolt Physics", "backend físico: %s" % backend)


func test_main_scene() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.physics_frame
	await tree.physics_frame
	var terrain: TerrainWorld = scene.get_node("Terrain") as TerrainWorld
	check(terrain.get_chunk(Vector2i.ZERO) != null, "hay un chunk cargado")
	check_near(terrain.service.get_chunk_data(Vector2i.ZERO).get_size(), 32.0, 1e-4, "lado del chunk")
	# En el centro de la pantalla siempre hay terreno.
	var inspector: TerrainInspector = scene.get_node("TerrainInspector") as TerrainInspector
	inspector.inspect(scene.get_viewport().get_visible_rect().size * 0.5)
	check(inspector.label.text.contains("Material: Barro"), "inspector: %s" % inspector.label.text)
	scene.queue_free()
	await tree.process_frame
