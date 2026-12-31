extends TestCase
## Herramientas guardadas en el vehículo, pico para aflojar e inspección del suelo.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession


func test_heavy_tools_travel_in_the_vehicle() -> void:
	await _open()
	var tools: ToolController = _session.tools
	var box: Toolbox = tools.toolbox
	_next_to_vehicle()
	check(box.get_stowed() == Vector2.ZERO, "al empezar se lleva todo")
	var before: float = _session.vehicle.mass
	var room: float = _session.cargo.capacity_m3
	box.add_all()
	check(box.is_stowed(_find("compactor")) and box.get_carried_kg() <= 12.0, "lo que no cabe va al coche")
	check(_session.vehicle.mass > before and _session.cargo.capacity_m3 < room, "pesa y ocupa allí")
	_session.vehicle.setup.add("roof_rack")
	check(_session.cargo.capacity_m3 > room, "en el techo no quita sitio")
	tools.select(box.slots.find(_find("compactor")))
	check(tools.current == _find("compactor") and box.is_stowed(_find("chainsaw")), "junto al coche se cambia")
	check(not box.is_stowed(_find("shovel")) and box.get_carried_kg() <= 12.0, "la pala no se deja")
	_session.player.place(_session.vehicle.global_position + Vector3(12.0, 1.0, 0.0), 0.0)
	tools.select(box.slots.find(_find("chainsaw")))
	check(tools.current == _find("compactor") and _session.hud.get_message().contains("vehículo"), "lejos no: %s" % _session.hud.get_message())
	var state: Dictionary = box.to_dictionary()
	box.take(_find("chainsaw"))
	check(Toolbox.is_valid(state), "se puede guardar")
	box.restore(state)
	check(box.is_stowed(_find("chainsaw")), "y se recupera")
	await _close()


func test_pick_loosens_hard_ground() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.25)
	var center := Vector2(3.0, 3.0)
	for i: int in 12:
		world.deformation.compact(center, 0.8, 1.0)
	var at := Vector3(center.x, 0.0, center.y)
	var hard: SurfaceSample = world.service.get_surface_sample(at)
	var mass: float = world.service.get_total_mass()
	check(world.deformation.loosen(center, 0.45, 0.12).ok, "afloja")
	var soft: SurfaceSample = world.service.get_surface_sample(at)
	check(soft.loose_depth > hard.loose_depth + 0.03 and soft.height > hard.height, "queda suelto y abulta: %.3f" % soft.loose_depth)
	check(soft.support_kpa < hard.support_kpa, "y aguanta menos")
	check_near(world.service.get_total_mass(), mass, mass * 1e-6, "sin perder tierra")
	world.deformation.loosen(center, 0.45, 0.12)
	check(not world.deformation.loosen(center, 0.45, 0.02).ok, "no hay más que aflojar")
	await TerrainFixture.free_nodes(tree, [world])


func test_inspecting_the_ground() -> void:
	await _open()
	_next_to_vehicle()
	_session.set_mode(SpikeSession.Mode.WALKING)
	var panel: GroundPanel = _session.hud.get_node("%Ground")
	await TerrainFixture.wait_ticks(tree, 5)
	check(not panel.visible, "de entrada no se ve")
	_session.hud.toggle_ground()
	await TerrainFixture.wait_ticks(tree, 30)
	check(panel.visible and not panel.verdict.is_empty(), "dice cómo está: %s" % panel.verdict)
	var road: Vector2 = (_session.terrain.generator as RegionGenerator).get_road_point(-178.0)
	var mud: SurfaceSample = _session.terrain.service.get_surface_sample(Vector3(road.x, 0.0, road.y))
	check(not GroundPanel.describe(mud).begins_with("Firme"), "el barro se nota: %s" % GroundPanel.describe(mud))
	await _close()


func _next_to_vehicle() -> void:
	_session.set_mode(SpikeSession.Mode.WALKING)
	_session.player.place(_session.vehicle.global_position + Vector3(1.8, 0.5, 0.0), 0.0)


func _find(id: String) -> ToolDefinition:
	for tool: ToolDefinition in _session.tools.toolbox.catalog:
		if tool.tool_id == id:
			return tool
	return null


func _open() -> void:
	_session = VALLEY.instantiate()
	_session.saves = SaveGameService.new("user://test_luggage")
	tree.root.add_child(_session)
	await TerrainFixture.wait_ticks(tree, 5)


func _close() -> void:
	await TerrainFixture.free_nodes(tree, [_session])
