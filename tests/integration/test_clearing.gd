extends TestCase
## Fase C: guardado del bosque, tronco del camino y atajos (C-10 a C-13).

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")

var _session: SpikeSession
var _slot: String = "test_forest_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


## C-12: tocones, troncos, trozos y rocas, en un proceso nuevo.
func test_c12_forest_changes_survive_restart() -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	await _change_forest()
	check(_session.save_game(_slot).ok, "guardar")
	var digest: String = WorldSnapshot.get_digest(WorldSnapshot.capture(_session))
	var logs: int = terrain.timber.logs.size()
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--script",
			"res://tests/tools/print_save_digest.gd", "--", _slot], output, true)
	var text: String = "".join(output)
	check(code == 0 and text.contains("DIGEST=%s" % digest), "idéntico: %s" % text.right(300))

	# En la misma sesión: se cambia más y se vuelve a cargar.
	terrain.timber.clear()
	terrain.reset_forest()
	check(_session.load_game(_slot).ok, "cargar")
	check(terrain.timber.logs.size() == logs, "mismos troncos")
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == digest, "mismo estado")
	# El vehículo sí puede asentar el suelo que pisa: aquí solo importa el bosque.
	var forest: Dictionary = ForestSerializer.capture(terrain)
	await _wait(120)
	var later: Dictionary = ForestSerializer.capture(terrain)
	for i: int in logs:
		var before: Transform3D = forest["logs"][i]["transform"]
		var after: Transform3D = later["logs"][i]["transform"]
		check(before.origin.distance_to(after.origin) < 0.001
				and before.basis.y.angle_to(after.basis.y) < 0.002, "tronco %d: de %s a %s" % [i, before, after])
	check(var_to_bytes(forest["changed"]) == var_to_bytes(later["changed"]), "árboles y rocas")
	await _finish()


## C-13.
func test_c13_version_4_save_has_every_tree() -> void:
	await _start()
	var state: Dictionary = WorldSnapshot.capture(_session)
	var mass: float = _session.terrain.service.get_total_mass()
	await _change_forest()
	state.erase("forest")
	check(SaveVersionMigrator.migrate(state, 4).is_empty(), "se actualiza")
	check(WorldSnapshot.restore(_session, state).is_empty(), "se restaura")
	check(_session.terrain.obstacles.obstacles.all(func(obstacle: Obstacle) -> bool:
			return obstacle.state == Obstacle.State.INTACT and obstacle.damage == 0.0), "todos en pie")
	check(_session.terrain.timber.logs.size() == 1, "solo el tronco del camino")
	check_near(_session.terrain.service.get_total_mass(), mass, 1e-6, "mismo terreno")
	await _finish()


## Una partida de la versión 5 no dice a qué altura se cortó: era siempre a 15 cm.
func test_version_5_save_keeps_stumps_and_logs() -> void:
	await _start()
	await _change_forest()
	var logs: int = _session.terrain.timber.logs.size()
	var state: Dictionary = bytes_to_var(var_to_bytes(WorldSnapshot.capture(_session)))
	for entry: Dictionary in state["forest"]["changed"]:
		entry.erase("cut_height")
		entry.erase("hits")
		entry.erase("cuts")
	for entry: Dictionary in state["forest"]["logs"]:
		entry.erase("base_height")
		entry.erase("cuts")
	check(not ForestSerializer.is_valid(state["forest"]), "le faltan datos")
	check(SaveVersionMigrator.migrate(state, 5).is_empty(), "se actualiza")
	check(WorldSnapshot.restore(_session, state).is_empty(), "se restaura")
	var stumps: int = 0
	for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
		if obstacle.state == Obstacle.State.STUMP:
			stumps += 1
			check_near(obstacle.cut_height, 0.15, 0.001, "tocón bajo")
	check(stumps == 2 and _session.terrain.timber.logs.size() == logs, "mismos tocones y troncos")
	await _finish()


func test_invalid_forest_is_rejected() -> void:
	await _start()
	var good: Dictionary = ForestSerializer.capture(_session.terrain)
	check(ForestSerializer.is_valid(good) and ForestSerializer.is_valid({}), "lo normal es válido")
	for change: Array in [["length", -1.0], ["length", NAN], ["kind", 2], ["tree_scale", 0.0],
			["transform", Transform3D(Basis(), Vector3(INF, 0, 0))], ["branches", null], ["stuck", 1], ["cuts", PackedVector3Array([Vector3(1, 2, 0)])]]:
		var bad: Dictionary = good.duplicate(true)
		bad["logs"][0][change[0]] = change[1]
		check(not ForestSerializer.is_valid(bad), "%s = %s" % change)
	var state: Dictionary = WorldSnapshot.capture(_session)
	state["forest"] = {"changed": [{"position": Vector2.ZERO, "state": 9, "damage": 0.0}], "logs": []}
	check(not WorldSnapshot.restore(_session, state).is_empty(), "estado desconocido")
	await _finish()


## El tronco del camino para al vehículo, y cortando un lado se pasa.
func test_road_trunk_blocks_until_it_is_cut() -> void:
	await _start()
	var timber: Timber = _session.terrain.timber
	await _wait(90)
	check(await _drive_at_trunk(0.0) > -18.0, "de frente no se pasa")
	check(await _drive_at_trunk(0.35) > -18.0, "en diagonal tampoco")
	# Con trozos que se pueden arrastrar.
	var cuts: int = 0
	while cuts < 6:
		var trunk: WoodLog = timber.logs.reduce(func(a: WoodLog, b: WoodLog) -> WoodLog:
				return a if a.length > b.length else b)
		var pieces: Array[WoodLog] = timber.cut(trunk, _get_right_end(trunk, 0.36))
		var piece: WoodLog = pieces[0] if pieces[0].position.x > pieces[1].position.x else pieces[1]
		check(piece.mass <= LogCarrier.MAX_MASS_KG, "trozo de %.0f kg" % piece.mass)
		timber.logs.erase(piece)
		piece.free()
		cuts += 1
	await _wait(30)
	check(await _drive_at_trunk(0.0, 2.2) <= -19.5, "con %d cortes hay paso" % cuts)
	await _finish()


## C-10: se talan de verdad los árboles que cierran un lado del barro y se pasa por ahí.
func test_c10_felling_two_trees_opens_the_first_mud() -> void:
	await _check_shortcut(PackedVector2Array([Vector2(0, 9), Vector2(5.7, 3.5), Vector2(5.7, -3.5),
			Vector2(0, -9)]), 2)


func test_c10_felling_one_tree_opens_the_second_mud() -> void:
	await _check_shortcut(PackedVector2Array([Vector2(0, -6), Vector2(5.95, -11), Vector2(5.95, -17),
			Vector2(5, -20), Vector2(0, -21.5)]), 1)


func _check_shortcut(path: PackedVector2Array, most_trees: int) -> void:
	await _start()
	var terrain: TerrainWorld = _session.terrain
	var closing: Array[Obstacle] = []
	for obstacle: Obstacle in terrain.obstacles.obstacles:
		for i: int in path.size() - 1:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(obstacle.position, path[i], path[i + 1])
			if near.distance_to(obstacle.position) - obstacle.radius < 0.85 and not closing.has(obstacle):
				closing.append(obstacle)
	check(not closing.is_empty(), "al principio está cerrado")
	check(closing.size() <= most_trees and closing.all(func(obstacle: Obstacle) -> bool:
			return obstacle.is_tree()), "bastan %d árboles, hay %d" % [most_trees, closing.size()])
	for obstacle: Obstacle in closing:
		# Desde el camino, así que caen hacia fuera.
		terrain.timber.fell(obstacle, Vector2.RIGHT)
	await _wait(400)
	var seconds: float = await _follow(path)
	print("    atajo con %d árboles: %.1f s de conducción y %.0f s de tala" % [closing.size(),
			seconds, closing.size() * 3.0])
	check(is_finite(seconds), "llega al otro lado sin pisar barro")
	await _finish()


## Conduce por una lista de puntos. Devuelve los segundos, o INF si no llega o pisa barro.
func _follow(path: PackedVector2Array) -> float:
	var vehicle: TestVehicleController = _session.vehicle
	var direction: Vector2 = path[1] - path[0]
	vehicle.reset_to(_on_ground(path[0]), atan2(-direction.x, -direction.y))
	_session.wheel_deformation.clear()
	vehicle.brake = 0.0
	await _wait(40)
	var curve := Curve2D.new()
	for point: Vector2 in path:
		curve.add_point(point)
	var length: float = curve.get_baked_length()
	for ticks: int in 1500:
		var place := Vector2(vehicle.position.x, vehicle.position.z)
		var offset: float = curve.get_closest_offset(place)
		if offset > length - 0.6:
			return ticks / 60.0
		var forward := Vector2(-vehicle.global_basis.z.x, -vehicle.global_basis.z.z)
		var turn: float = forward.angle_to(curve.sample_baked(minf(offset + 2.0, length)) - place)
		vehicle.steering = clampf(turn * 2.2, -1.0, 1.0)
		var speed: float = lerpf(4.5, 1.8, clampf(absf(turn) * 1.6, 0.0, 1.0))
		vehicle.throttle = clampf((speed - vehicle.get_forward_speed()) * 0.5, -0.5, 0.8)
		for wheel: VehicleWheel in vehicle.wheels:
			if wheel.grounded and wheel.surface != null and wheel.surface.moisture > 0.3:
				check(false, "pisa barro en %s: rueda en %s, humedad %.2f" % [
						place, wheel.global_position, wheel.surface.moisture])
				return INF
		await tree.physics_frame
	check(false, "se queda en %s" % vehicle.position)
	return INF


## Acelera a fondo hacia el tronco. Devuelve hasta qué Z llega.
func _drive_at_trunk(yaw: float, x: float = 0.0) -> float:
	var vehicle: TestVehicleController = _session.vehicle
	vehicle.reset_to(_on_ground(Vector2(x + tan(yaw) * 2.0, -15.0)), yaw)
	vehicle.brake = 0.0
	await _wait(40)
	vehicle.throttle = 1.0
	var reached: float = 0.0
	for i: int in 360:
		await tree.physics_frame
		reached = minf(reached, vehicle.position.z)
		if reached < -19.5:
			break
	vehicle.throttle = 0.0
	vehicle.brake = 1.0
	return reached


func _on_ground(point: Vector2) -> Vector3:
	var place := Vector3(point.x, 0.0, point.y)
	place.y = _session.terrain.service.get_surface_sample(place).height
	return place


## Tala un árbol, corta el tronco una vez, golpea una roca y rompe otra.
func _change_forest() -> void:
	var terrain: TerrainWorld = _session.terrain
	var trees: Array[Obstacle] = terrain.obstacles.obstacles.filter(
			func(obstacle: Obstacle) -> bool: return obstacle.is_tree())
	var rocks: Array[Obstacle] = terrain.obstacles.obstacles.filter(
			func(obstacle: Obstacle) -> bool: return not obstacle.is_tree())
	terrain.timber.fell(trees[70], Vector2.RIGHT, 0.9)
	var fallen: WoodLog = terrain.timber.fell(trees[90], Vector2.LEFT)
	await _wait(400)
	check(terrain.timber.cut(fallen, fallen.position).size() == 2, "cortar")
	terrain.timber.saw_tree(trees[50], 0.8, 0.4, 1.0)
	terrain.timber.logs[0].cuts = Timber.deepen(terrain.timber.logs[0].cuts, 1.0, 0.6, 2.0)
	check(_hit(rocks[0], 0.3).ok, "golpear")
	check(_hit(rocks[1], 1.0).ok, "romper")
	await _wait(500)
	for wood: WoodLog in terrain.timber.logs:
		check(wood.sleeping or wood.stuck, "todo quieto antes de guardar")


func _hit(rock: Obstacle, amount: float) -> MutationResult:
	var top: Vector3 = _session.terrain.get_obstacle_ground(rock) + Vector3.UP * 2.0
	return _session.terrain.hit_rock(rock, _session.terrain.intersect_rock(rock, top, Vector3.DOWN)["position"],
			0.22, amount, 2)


## Punto a una distancia del extremo derecho de un tronco.
func _get_right_end(wood: WoodLog, distance: float) -> Vector3:
	var ends: PackedVector3Array = wood.get_ends()
	var right: Vector3 = ends[0] if ends[0].x > ends[1].x else ends[1]
	return right + (wood.position - right).normalized() * distance


func _start() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await _wait(60)
	_session.set_physics_process(false)


func _finish() -> void:
	var path: String = _session.saves.get_path(_slot)
	for file: String in [path, _session.saves.get_backup_path(_slot)]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
