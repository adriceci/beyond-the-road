extends TestCase
## El aspecto sale de los datos del terreno (A-12 y A-13). El color y la posición de
## las piedras se calculan en la GPU; aquí se comprueban los datos que recibe.

const CLUTTER: int = TerrainSurfaceTexture.CLUTTER_CHANNEL
const GRAVEL: int = TerrainSurfaceTexture.GRAVEL_CHANNEL
## Muestra central del chunk.
const CENTER: Vector2i = Vector2i(32, 32)


func test_a12_clutter_only_on_loose_dry_ground() -> void:
	for row: Array in [
		["grava suelta", 2, 0.1, false, true],
		["tierra seca suelta", 1, 0.1, false, true],
		["barro suelto", 1, 0.7, false, false],
		["grava compactada", 2, 0.1, true, false],
		["tierra compactada", 1, 0.1, true, false],
	]:
		var world: TerrainWorld = await _spawn()
		check(_weight(world, CLUTTER) == 0.0, "el suelo firme no tiene")
		world.deformation.deposit(Vector2.ZERO, 0.8, 80.0, row[1], row[2])
		if row[3]:
			for i: int in 14:
				world.deformation.compact(Vector2.ZERO, 1.0, 0.9)
		await TerrainFixture.wait_ticks(tree, 2)
		check((_weight(world, CLUTTER) > 0.5) == row[4], row[0])
		await TerrainFixture.free_nodes(tree, [world])


func test_a12_wheels_remove_the_stones() -> void:
	var world: TerrainWorld = await _spawn()
	world.deformation.deposit(Vector2.ZERO, 0.8, 80.0, 2, 0.1)
	await TerrainFixture.wait_ticks(tree, 2)
	check(_weight(world, CLUTTER) > 0.5, "antes hay piedras")
	var contact := WheelContact.new()
	contact.width = 0.25
	contact.length = 0.25
	contact.pressure_kpa = 43.0
	contact.passes = 1.0
	for i: int in 3:
		world.deformation.apply_wheel(contact)
	await TerrainFixture.wait_ticks(tree, 2)
	check(_weight(world, CLUTTER) == 0.0, "tras pasar las ruedas, no")
	check(_weight(world, GRAVEL) == 1.0, "sigue siendo grava")
	await TerrainFixture.free_nodes(tree, [world])


func test_thin_layer_shows_what_is_below() -> void:
	for row: Vector2 in [Vector2(0.005, 0.25), Vector2(0.01, 0.5), Vector2(0.03, 1.0)]:
		var world: TerrainWorld = await _spawn()
		TerrainFixture.lay(world, Rect2(-1, -1, 2, 2), TerrainFixture.GRAVEL, row.x, 0.8)
		await TerrainFixture.wait_ticks(tree, 2)
		check_near(_weight(world, GRAVEL), row.y, 0.01, "%.1f cm" % (row.x * 100.0))
		await TerrainFixture.free_nodes(tree, [world])


func test_a13_stones_have_no_mass_and_no_collision() -> void:
	var world: TerrainWorld = await _spawn()
	var clutter: MultiMeshInstance3D = world.get_chunk(Vector2i.ZERO).get_node("Clutter")
	check(clutter.multimesh.instance_count == 64 * 64 * TerrainClutter.PER_CELL, "cantidad fija")
	check(clutter.get_child_count() == 0, "sin colisión")
	# La posición solo puede depender del número de instancia y del chunk.
	var code: String = (clutter.material_override as ShaderMaterial).shader.code
	check(not code.contains("TIME") and code.contains("INSTANCE_ID"), "posición repetible")
	await TerrainFixture.free_nodes(tree, [world])


func test_debug_data_only_while_observing() -> void:
	var session: SpikeSession = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 5)
	var overlay: CanvasLayer = session.get_node("DebugOverlay")
	check(not overlay.visible, "al jugar no se ve")
	session.set_mode(SpikeSession.Mode.OBSERVING)
	check(overlay.visible, "al observar sí")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [session])


func _weight(world: TerrainWorld, channel: int) -> float:
	return world.get_chunk(Vector2i.ZERO).get_visual_weight(CENTER, channel)


func _spawn() -> TerrainWorld:
	return await TerrainFixture.spawn_world(tree, TerrainFixture.flat_generator(), 65, 0.25)
