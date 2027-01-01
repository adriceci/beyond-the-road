extends TestCase
## Partículas y marcas de los encargos sobre el terreno.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession
var _effects: GameEffects


func test_each_ground_throws_its_own() -> void:
	await _start(SCENE)
	var palette: MaterialPalette = _session.terrain.palette
	var cases: Array[Array] = [[1, 0.1, ParticleKind.Kind.EARTH], [1, 0.95, ParticleKind.Kind.MUD],
			[2, 0.1, ParticleKind.Kind.GRAVEL], [2, 0.95, ParticleKind.Kind.GRAVEL]]
	for case: Array in cases:
		check(WheelEffects.get_material_kind(palette.find(case[0]), case[1], palette.rock) == case[2],
				"material %d con humedad %.2f" % [case[0], case[1]])
	check(WheelEffects.get_material_kind(palette.rock, 0.0, palette.rock) == -1, "la roca solo da polvo")
	await _finish()


## Parado no sale nada; al acelerar sí, y hacia atrás.
func test_wheels_throw_backwards() -> void:
	await _start(SCENE)
	check(_count_emitting() == 0, "parado no lanza nada")
	Input.action_press("move_forward")
	await _wait(100)
	check(_count_emitting() > 0, "en marcha lanza: %d" % _count_emitting())
	for emitter: Node in _effects.wheels.get_children():
		if (emitter as GPUParticles3D).emitting:
			check((-emitter.global_basis.z).dot(-_session.vehicle.global_basis.z) < 0.0, "%s sale hacia atrás" % emitter.name)
	Input.action_release("move_forward")
	await _finish()


func test_digging_throws_ground() -> void:
	await _start(SCENE)
	_session.exit_vehicle()
	await TerrainFixture.wait_free(tree, _session)
	_session.player.set_view(_session.player.get_view_yaw(), -0.6)
	await _wait(10)
	_effects.played.clear()
	Input.action_press("use_tool")
	await _wait(60)
	Input.action_release("use_tool")
	check(_effects.played.any(func(kind: int) -> bool:
		return kind in [ParticleKind.Kind.EARTH, ParticleKind.Kind.MUD, ParticleKind.Kind.GRAVEL]), "salta tierra: %s" % [_effects.played])
	await _finish()


func test_rocks_and_trees_throw_chips() -> void:
	await _start(SCENE)
	_effects.played.clear()
	_session.terrain.rock_broken.emit(Vector3.ZERO)
	check(_effects.played.has(ParticleKind.Kind.ROCK), "esquirlas al partir una roca")
	_session.terrain.timber.log_cut.emit(Vector3.ZERO)
	check(_effects.played.has(ParticleKind.Kind.WOOD), "astillas al cortar")
	await _finish()


## El tramo por arreglar se ve mientras dura el encargo, y se pone al día con el suelo.
func test_road_stretch_is_marked() -> void:
	await _start(VALLEY)
	var marks: WorkMarks = _session.get_node("WorkMarks")
	var road: ContractDefinition = null
	for contract: ContractDefinition in _session.contract_list:
		if contract.is_road_work() and contract.level == 0:
			road = contract
	marks.refresh()
	check(marks.marks.is_empty(), "sin encargo no hay marcas")
	_session.contracts.accept(road)
	marks.refresh()
	check(marks.marks.has(road.contract_id), "aceptado, se marca")
	var check_road: RoadCheck = _session.get_road_check(road)
	var good: int = check_road.passable.count(true)
	check_near(float(good) / check_road.rows.size(), _session.get_road_share(road), 1e-6, "lo verde es lo que cuenta")
	check(good < check_road.rows.size(), "queda algo por arreglar")
	for place: Place in _session.places:
		check((place.zone.modulate != WorkMarks.NORMAL) == (place.place_id == road.destination), "zona de %s" % place.place_id)
	_session.contracts.active.clear()
	marks.refresh()
	check(marks.marks.is_empty(), "al terminar se quita")
	await _finish()


func _count_emitting() -> int:
	return _effects.wheels.get_children().filter(func(emitter: GPUParticles3D) -> bool: return emitter.emitting).size()


func _start(scene: PackedScene) -> void:
	_session = scene.instantiate()
	tree.root.add_child(_session)
	await _wait(60)
	_session.tools.select(1)
	_effects = _session.get_node("Effects")


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
