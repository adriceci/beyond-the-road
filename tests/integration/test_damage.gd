extends TestCase
## Fase F: averías en marcha, en el campo y en el taller.

const SPIKE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession


## F-01: un choque fuerte contra un árbol daña el motor; uno suave, no.
func test_f01_crash() -> void:
	await _start(SPIKE)
	_session.set_physics_process(false)
	var vehicle: TestVehicleController = _session.vehicle
	var target: Obstacle = null
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		if obstacle.is_standing_tree() and obstacle.radius > 0.12 and absf(obstacle.position.x) < 20.0 and _is_clear(obstacle):
			target = obstacle
			break
	check(target != null, "hay un árbol con sitio delante")
	var engines: Array[float] = []
	for speed: float in [1.2, 9.0]:
		vehicle.condition.repair_all()
		_place(target.position + Vector2(0.0, 4.0))
		vehicle.brake = 0.0
		await _wait(40)
		vehicle.linear_velocity = Vector3(0.0, 0.0, -speed)
		vehicle.throttle = 0.1
		await _wait(200)
		vehicle.throttle = 0.0
		engines.append(vehicle.condition.engine)
	check(engines[0] == 1.0, "despacio no pasa nada: %.2f" % engines[0])
	check(engines[1] < 0.95 and engines[1] > 0.2, "deprisa sí: %.2f" % engines[1])
	await _finish()


## F-02: con cuidado, el viaje entero casi no desgasta; deprisa, bastante más.
func test_f02_careful_trip() -> void:
	var worn: float = await _drive(5.0, true)
	check(worn < 0.06, "con cuidado se pierde %.3f" % worn)


func test_f02_careless_trip() -> void:
	var worn: float = await _drive(11.0, false)
	check(worn > 0.1, "deprisa se pierde %.3f" % worn)


## F-03: aun destrozado, el vehículo sin carga vuelve a casa.
func test_f03_never_immobile() -> void:
	await _start(VALLEY)
	_remove_trunk()
	for part: int in VehicleCondition.Part.values():
		_session.vehicle.condition.set_health(part, 0.0)
	var terrain: RegionGenerator = _session.terrain.generator
	var path: PackedVector2Array = RegionRoute.find(_session.terrain, terrain.get_road_point(0.0),
			terrain.get_road_point(-270.0), RegionRoute.SAFE_BODY_M, true)
	path.reverse()
	var notes := PackedStringArray()
	var seconds: float = await RegionRoute.drive(_session, path, notes)
	check(is_finite(seconds), "no llega: %s" % "; ".join(notes))
	await _finish()


## F-04: H repara junto al vehículo y se ve en la interfaz.
func test_f04_field_repair() -> void:
	await _start(SPIKE)
	_session.vehicle.condition.tires[0] = 0.0
	await _wait(5)
	var view: ConditionView = _session.hud.get_node("%Condition")
	check(view.is_visible_in_tree() and view.get_values(VehicleCondition.Part.TIRES)[0] == 0.0, "al volante se ve")
	check(view.get_lamp(VehicleCondition.Part.TIRES).get_color() == HudStyle.DANGER, "testigo en rojo")
	check(not view.get_lamp(VehicleCondition.Part.ENGINE).is_lit(), "lo que está bien, apagado")
	check(ConditionView.get_color(VehicleCondition.Part.TIRES, 0.0) == HudStyle.DANGER
			and ConditionView.get_color(VehicleCondition.Part.ENGINE, 0.5) == HudStyle.WARNING
			and ConditionView.get_color(VehicleCondition.Part.ENGINE, 1.0) == HudStyle.LIGHT, "con su color")
	await _tap("interact")
	view = _session.hud.get_node("%RepairCondition")
	check(view.is_visible_in_tree(), "a pie junto al vehículo también")
	check(_texts().has("Reparar: rueda pinchada"), "%s" % _texts())
	await _hold("repair", 60)
	check(_session.vehicle.condition.is_flat(0) and _session.repairs.kits[0] == 1, "si se suelta, no se repara")
	await _hold("repair", 260)
	check(not _session.vehicle.condition.is_flat(0) and _session.repairs.kits[0] == 0, "reparada")
	check(not view.get_lamp(VehicleCondition.Part.TIRES).is_lit(), "y el testigo se apaga")
	check(not _texts().has("Reparar: rueda pinchada"), "ya no se ofrece")
	await _finish()


## F-05: el taller repara con el vehículo delante y vende repuestos.
func test_f05_workshop() -> void:
	await _start(VALLEY)
	await _tap("interact")
	var bench: Node3D = _session.places[0].bench
	var point: Vector3 = bench.global_position - bench.global_basis.z * 1.3
	point.y = _session.terrain.service.get_surface_sample(point).height
	_session.player.place(point, 0.0)
	await _wait(5)
	var condition: VehicleCondition = _session.vehicle.condition
	condition.engine = 0.5
	_session.contracts.money = 100
	check(not _session.buy_repair(VehicleCondition.Part.ENGINE), "no llega el dinero")
	_session.contracts.money = 200
	await _tap("interact")
	(_session.garage.get_node("%Rows/vehicle") as Button).pressed.emit()
	await _wait(3)
	var button: Button = null
	for item: Node in _session.garage.get_node("%DetailRows").get_children():
		if item is Button:
			button = item
	check(button != null and button.text == "Reparar por 125 €", "se ofrece el motor")
	button.pressed.emit()
	await _wait(3)
	check(condition.engine == 1.0 and _session.contracts.money == 75, "reparado")
	check(_session.buy_kit(Repairs.Kit.TIRE) and _session.repairs.kits[0] == 2 and _session.contracts.money == 35, "un repuesto")
	_session.garage.close()
	condition.engine = 0.5
	_session.contracts.money = 500
	_session.vehicle.reset_to(Vector3(0.0, 1.0, -20.0), 0.0)
	await _wait(5)
	check(not _session.buy_repair(VehicleCondition.Part.ENGINE), "con el vehículo lejos no")
	await _finish()


## F-06: se guarda, y una partida anterior tiene el vehículo nuevo.
func test_f06_saves() -> void:
	await _start(SPIKE)
	var condition: VehicleCondition = _session.vehicle.condition
	condition.tires[2] = 0.0
	condition.engine = 0.4
	_session.repairs.kits = PackedInt32Array([3, 2, 1])
	var state: Dictionary = WorldSnapshot.capture(_session)
	condition.repair_all()
	_session.repairs.kits = PackedInt32Array([0, 0, 0])
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(condition.is_flat(2) and is_equal_approx(condition.engine, 0.4) and _session.repairs.kits[1] == 2, "como estaba")
	state.erase("condition")
	state.erase("kits")
	check(SaveVersionMigrator.migrate(state, 13).is_empty() and WorldSnapshot.restore(_session, state).is_empty(), "versión 13")
	check(condition.engine == 1.0 and not condition.is_flat(2) and _session.repairs.kits[0] == 1, "nuevo")
	await _finish()


func _drive(cruise: float, avoid_mud: bool) -> float:
	await _start(VALLEY)
	_remove_trunk()
	var terrain: RegionGenerator = _session.terrain.generator
	var path: PackedVector2Array = RegionRoute.find(_session.terrain, terrain.get_road_point(0.0),
			terrain.get_road_point(-270.0), RegionRoute.SAFE_BODY_M, avoid_mud)
	var notes := PackedStringArray()
	var seconds: float = await RegionRoute.drive(_session, path, notes, cruise)
	check(is_finite(seconds), "no llega: %s" % "; ".join(notes))
	var worn: float = 0.0
	for part: int in VehicleCondition.Part.values():
		worn = maxf(worn, 1.0 - _session.vehicle.condition.get_health(part))
	await _finish()
	return worn


func _is_clear(target: Obstacle) -> bool:
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		var ahead: Vector2 = obstacle.position - target.position
		if obstacle != target and obstacle.blocks() and absf(ahead.x) < 1.4 and ahead.y > -0.5 and ahead.y < 6.0:
			return false
	return _session.terrain.service.get_surface_sample(Vector3(target.position.x, 0.0, target.position.y + 6.0)) != null


func _remove_trunk() -> void:
	var timber: Timber = _session.terrain.timber
	for wood: WoodLog in timber.logs.duplicate():
		if wood.radius > RegionRoute.THIN_LOG_M:
			timber.logs.erase(wood)
			wood.free()


func _place(at: Vector2) -> void:
	var ground := Vector3(at.x, 0.0, at.y)
	ground.y = _session.terrain.service.get_surface_sample(ground).height
	_session.vehicle.reset_to(ground, 0.0)


func _texts() -> PackedStringArray:
	return (_session.hud.get_node("%Actions") as ActionList).get_texts()


func _start(scene: PackedScene) -> void:
	_session = scene.instantiate()
	_session.saves = SaveGameService.new("user://test_damage")
	tree.root.add_child(_session)
	await _wait(60)


func _finish() -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	await _hold(action, 3)
	await TerrainFixture.wait_free(tree, _session)


func _hold(action: String, ticks: int) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(ticks)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await _wait(3)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
