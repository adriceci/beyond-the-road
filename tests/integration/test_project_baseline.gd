extends TestCase
## Línea base fijada en el README y carga de la escena principal.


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
	var start: GameStart = (load(path) as PackedScene).instantiate()
	start.asks = false
	tree.root.add_child(start)
	var session: SpikeSession = await start.started
	check(session.terrain.world_id == "valley-1", "empieza en el valle")
	await TerrainFixture.wait_ticks(tree, 60)
	for wheel: VehicleWheel in session.vehicle.wheels:
		check(wheel.grounded, "%s toca el suelo" % wheel.name)
	await TerrainFixture.free_nodes(tree, [session])


func test_inspector() -> void:
	var session: SpikeSession = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 60)
	session.set_mode(SpikeSession.Mode.OBSERVING)
	await tree.process_frame
	# En el centro de la pantalla siempre hay terreno.
	var inspector: TerrainInspector = session.get_node("TerrainInspector") as TerrainInspector
	inspector.inspect(session.get_viewport().get_visible_rect().size * 0.5)
	check(inspector.label.text.contains("Tierra compactada al 30 %: 60.0 cm"), "inspector: %s" % inspector.label.text)
	await TerrainFixture.free_nodes(tree, [session])


## Al pasar las escenas a binario, la exportación pierde datos (el camino, los encargos) sin avisar.
func test_export_keeps_scenes_as_text() -> void:
	check(ProjectSettings.get_setting("editor/export/convert_text_resources_to_binary", true) == false,
			"las escenas se exportan como texto")
