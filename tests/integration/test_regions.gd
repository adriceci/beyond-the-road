extends TestCase
## Las regiones: qué tiene cada una, cómo se pasa de una a otra y qué se queda en ellas.


func test_materials_have_their_own_channel() -> void:
	var palette: MaterialPalette = TerrainFixture.PALETTE
	var channels: Dictionary[int, bool] = {}
	for id: int in [0, 1, 2, 3, 4, 5]:
		channels[palette.get_channel(id)] = true
	check(channels.size() == 6 and not channels.has(TerrainSurfaceTexture.CLUTTER_CHANNEL), "canales: %s" % [channels.keys()])
	var sand: MaterialDefinition = palette.find(4)
	check(sand.get_strength_kpa(0.5, 0.6) > sand.get_strength_kpa(0.5, 0.0), "la arena mojada aguanta más")
	var snow: MaterialDefinition = palette.find(3)
	check(snow.is_snow and snow.dense_density < palette.find(1).loose_density, "la nieve pesa poco")


func test_patches_cover_and_replace() -> void:
	var generator: RegionGenerator = _make_generator()
	var data: TerrainChunkData = generator.generate(Vector2i.ZERO, 65, 0.25)
	var asphalt: int = data.get_sample_index(data.local_to_sample(Vector2(0.0, 0.0)))
	check(data.surface_material[asphalt] == 5, "asfalto en el camino: %d" % data.surface_material[asphalt])
	check(absf(data.heights[asphalt] - generator.get_height(Vector2.ZERO)) < 0.002, "el asfalto no sube el suelo: %f" % (data.heights[asphalt] - generator.get_height(Vector2.ZERO)))
	var field: int = data.get_sample_index(data.local_to_sample(Vector2(7.0, 0.0)))
	check(data.surface_material[field] == 3, "nieve fuera")
	check(absf(data.heights[field] - generator.get_height(Vector2(7.0, 0.0)) - 0.3) < 0.002, "la nieve se apoya encima")
	var rock: int = data.get_sample_index(data.local_to_sample(Vector2(-6.0, 5.0)))
	check(data.surface_material[rock] == 0, "asoma la roca: %d" % data.surface_material[rock])
	check(generator.is_reserved(Vector2(-6.0, 5.0), 0.0, []), "y ahí no hay árboles")


func test_regions_are_ready() -> void:
	var ids: Dictionary[String, bool] = {}
	for world_id: String in RegionCatalog.LIST:
		var session: SpikeSession = (load(RegionCatalog.LIST[world_id]["scene"]) as PackedScene).instantiate()
		check((session.get_node("Terrain") as TerrainWorld).world_id == world_id, "identificador de %s" % world_id)
		check(session.region_name == RegionCatalog.LIST[world_id]["name"], "nombre de %s" % world_id)
		check(session.contract_list.size() >= 5 and session.climate != null, "encargos y clima de %s" % world_id)
		var destinations := PackedStringArray()
		for path: String in ["Cabin", "Refuge", "Lookout"]:
			destinations.append((session.get_node(path) as Place).place_id)
		var generator: RegionGenerator = session.get_node("Terrain").generator
		for contract: ContractDefinition in session.contract_list:
			check(not ids.has(contract.contract_id), "%s no se repite" % contract.contract_id)
			ids[contract.contract_id] = true
			check(contract.level >= RegionCatalog.LIST[world_id]["level"] and destinations.has(contract.destination), "%s se puede hacer" % contract.contract_id)
			if contract.is_rescue():
				var side: float = contract.stranded_at.x - generator.get_road_point(contract.stranded_at.y).x
				check(absf(side) < 2.0, "%s está en el camino: %.1f" % [contract.contract_id, side])
		session.free()


func test_travel_and_come_back() -> void:
	var saves := SaveGameService.new("user://test_travel_%d" % OS.get_process_id())
	var session: SpikeSession = (load("res://scenes/region/lost.tscn") as PackedScene).instantiate()
	session.saves = saves
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 60)
	session.contracts.money = 777
	session.contracts.reputation = 3
	check(session.get_travel_problem("pass-1").contains("reputación"), "hace falta fama")
	session.contracts.reputation = 20
	session.vehicle.setup.add("tires_snow")
	session.cargo.add(4, 200.0, 0.1)
	session.weather.hour = 15.0
	check(session.contracts.accept(session.contract_list[0]), "acepta uno de aquí")
	var spot := Vector2(2.5, 1.0)
	var hole: MutationResult = session.terrain.deformation.excavate(spot, 0.6, 60.0)
	check(hole.ok, "cava: %s" % hole.error)
	session.terrain.refresh()
	await TerrainFixture.wait_ticks(tree, 5)
	var dug: float = session.terrain.service.get_surface_sample(Vector3(spot.x, 0.0, spot.y)).height
	check(session.get_travel_problem("pass-1") == "", "listo: %s" % session.get_travel_problem("pass-1"))
	var away: SpikeSession = await _travel(session, "pass-1")
	check(away.terrain.world_id == "pass-1" and away.contracts.money == 777 and away.contracts.reputation == 20, "llega con su dinero")
	check(away.vehicle.setup.has("tires_snow") and absf(away.cargo.get_mass(4) - 200.0) < 0.01, "con el vehículo y la carga")
	check(away.contracts.active.is_empty() and absf(away.weather.hour - 15.0) < 0.1 and away.weather.temperature < 0.0, "los encargos se quedan y hace frío")
	check(away.places[0].is_in_zone(away.vehicle.global_position), "aparcado en la cabaña")
	check(away.save_game("valley").ok, "guarda las dos regiones")
	check(away.load_game("valley").ok and away.other_regions.has("lost-1"), "y las carga")
	await TerrainFixture.wait_ticks(tree, 30)
	var back: SpikeSession = await _travel(away, "lost-1")
	check(absf(back.terrain.service.get_surface_sample(Vector3(spot.x, 0.0, spot.y)).height - dug) < 0.001, "el hoyo sigue ahí")
	check(back.contracts.active.size() == 1 and back.other_regions.keys() == ["pass-1"], "y el encargo")
	# Una partida de otra región se abre en la suya.
	back.open_game("valley")
	var other: SpikeSession = null
	var limit: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < limit:
		await tree.process_frame
		other = tree.root.get_children().filter(func(node: Node) -> bool: return node is SpikeSession).pop_back()
		if other != null and other != back and not other.is_opening() and other.terrain.world_id == "pass-1" and not tree.paused:
			break
	check(other != null and other.terrain.world_id == "pass-1" and other.contracts.money == 777, "abre la partida del paso")
	await TerrainFixture.wait_ticks(tree, 10)
	await TerrainFixture.free_nodes(tree, [other])
	for file: String in DirAccess.get_files_at(saves.get_path("valley").get_base_dir()):
		DirAccess.remove_absolute(saves.get_path("valley").get_base_dir().path_join(file))


func _travel(session: SpikeSession, target: String) -> SpikeSession:
	var start: GameStart = session.travel(target)
	check(start != null, "sale hacia %s" % target)
	var result: SpikeSession = await start.started
	await TerrainFixture.wait_ticks(tree, 10)
	return result


func _make_generator() -> RegionGenerator:
	var generator := RegionGenerator.new()
	generator.material = TerrainFixture.PALETTE.find(1)
	generator.road = PackedVector2Array([Vector2(0, 30), Vector2(0, -30)])
	generator.profile = PackedVector2Array([Vector2(-40, 2), Vector2(40, 0)])
	generator.lane_width = 5.0
	generator.mud_stretches = [Vector2(-300.0, 1.0)]
	generator.floor_area = Rect2(-30, -30, 60, 60)
	var snow := GroundPatch.new()
	snow.material = TerrainFixture.PALETTE.find(3)
	snow.everywhere = true
	snow.on_top = true
	snow.depth = 0.3
	snow.road_depth = 0.0
	var asphalt := GroundPatch.new()
	asphalt.material = TerrainFixture.PALETTE.find(5)
	asphalt.depth = 0.12
	asphalt.compaction = 0.95
	asphalt.stretches = [Vector2(0.0, 10.0)]
	generator.patches = [snow, asphalt]
	generator.outcrops = [Vector3(-6.0, 5.0, 2.0)]
	return generator


## Cada región tiene su aspecto: en la montaña hay menos árboles y con menos hojas.
func test_forests_fit_their_region() -> void:
	var share: Dictionary[String, float] = {}
	var count: Dictionary[String, int] = {}
	for id: String in ["valley", "forest", "highlands", "pass"]:
		var scene: Node = (load("res://scenes/region/%s.tscn" % id) as PackedScene).instantiate()
		var world: TerrainWorld = scene.get_node("Terrain")
		var kinds: Dictionary[int, int] = {}
		for obstacle: Obstacle in world.forest_generator.generate(world.generator, Rect2(-40.0, -200.0, 80.0, 200.0)).obstacles:
			kinds[obstacle.kind] = kinds.get(obstacle.kind, 0) + 1
		var bare: int = kinds.get(Obstacle.Kind.SLIM_THIN, 0) + kinds.get(Obstacle.Kind.WIDE_THIN, 0) + kinds.get(Obstacle.Kind.LEAFY_THIN, 0)
		var full: int = kinds.get(Obstacle.Kind.SLIM_FIR, 0) + kinds.get(Obstacle.Kind.WIDE_FIR, 0) + kinds.get(Obstacle.Kind.LEAFY, 0)
		check(kinds.size() >= 6, "%s: hay de todo: %s" % [id, kinds])
		share[id] = float(bare) / (bare + full)
		count[id] = bare + full
		scene.free()
	check(share["highlands"] > 0.5 and share["valley"] < 0.35 and share["forest"] < share["valley"], "ralos: %s" % share)
	check(count["highlands"] < count["valley"] and count["pass"] < count["forest"], "árboles: %s" % count)


## El suelo irregular sale siempre igual, deja en paz claros, barro y agua, y no hace escalones.
func test_heat_map_roughens_the_road() -> void:
	for id: String in ["valley", "forest", "highlands", "lost", "pass"]:
		var scene: Node = (load("res://scenes/region/%s.tscn" % id) as PackedScene).instantiate()
		var generator: RegionGenerator = (scene.get_node("Terrain") as TerrainWorld).generator
		generator.prepare()
		var hot: int = 0
		var deepest: float = 0.0
		var step: float = 0.0
		for i: int in 800:
			var at: Vector2 = generator.get_road_point(-i * 0.25) + Vector2(0.7, 0.0)
			hot += 1 if generator.get_heat(at) > 0.3 else 0
			deepest = minf(deepest, generator._get_roughness(at))
			step = maxf(step, absf(generator._get_roughness(at) - generator._get_roughness(at + Vector2(0.0, 0.25))))
		check(hot > 120 and hot < 640, "%s: irregular el %d %% del camino" % [id, hot / 8])
		check(deepest < -0.08 and deepest > -0.4, "%s: lo más hondo, %.2f m" % [id, deepest])
		check(step < 0.2, "%s: sin escalones: %.2f m" % [id, step])
		for clearing: Vector3 in generator.clearings:
			check(generator._get_roughness(Vector2(clearing.x, clearing.y)) == 0.0, "%s: los claros, llanos" % id)
		for pool: Vector4 in generator.pools:
			check(generator._get_roughness(Vector2(pool.x + pool.z, pool.y)) == 0.0, "%s: las orillas, lisas" % id)
		scene.free()
