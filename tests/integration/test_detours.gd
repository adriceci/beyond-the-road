extends TestCase
## Fase B, B-10 y B-11: el barro se puede rodear por un desvío, y solo por él.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")
## Más allá, el vehículo se sale del terreno.
const HALF_WORLD_M: float = 23.5
const STEP_M: float = 0.2
## Algo menos que la mitad de la carrocería, para no dar por cerrado un hueco justo.
const HALF_BODY_M: float = 0.6
const CRUISE: float = 4.5

var _session: SpikeSession


func test_b10_detours_are_the_only_way_around() -> void:
	await _start()
	var terrain: SpikeTerrainGenerator = _session.terrain.generator
	var paths: Array[PackedVector2Array] = terrain.get_detour_paths()
	for z: float in [-9.0, -21.5]:
		check(_can_reach(z, []), "hay paso sin pisar barro hasta z = %.1f" % z)
	check(not _can_reach(-9.0, [paths[0]]), "sin el primer desvío no hay paso")
	check(not _can_reach(-21.5, [paths[2]]), "sin el segundo tampoco")
	await _finish()


func test_b10_first_detour_empty() -> void:
	await _check_detour(0, 0.0)


func test_b10_first_detour_loaded() -> void:
	await _check_detour(0, 500.0)


func test_b10_second_detour_empty() -> void:
	await _check_detour(2, 0.0)


func test_b10_second_detour_loaded() -> void:
	await _check_detour(2, 500.0)


## B-11.
func test_b11_detours_take_twice_as_long() -> void:
	await _start()
	# Camino ya reparado y sin el tronco: tierra firme en lugar de barro, sin escalones.
	for stretch: Vector2 in _session.terrain.generator.mud_stretches:
		_firm_up(stretch)
	_session.terrain.timber.clear()
	var paths: Array[PackedVector2Array] = _session.terrain.generator.get_detour_paths()
	for index: int in [0, 2]:
		var path: PackedVector2Array = paths[index]
		var around: float = await _drive(path)
		var straight: float = await _drive(PackedVector2Array([path[0], path[-1]]))
		print("    desvío %d: %.1f s, camino reparado: %.1f s" % [index, around, straight])
		check(around >= straight * 2.0, "el desvío %d tarda el doble" % index)
	await _finish()


func _check_detour(index: int, cargo: float) -> void:
	await _start()
	if cargo > 0.0:
		_session.cargo.add(1, cargo, 0.2)
	var seconds: float = await _drive(_session.terrain.generator.get_detour_paths()[index], true)
	check(is_finite(seconds), "llega al final")
	await _finish()


## Conduce por una lista de puntos. Devuelve los segundos, o INF si no llega. Con watch
## comprueba que ninguna rueda pisa barro y que no hay choques.
func _drive(path: PackedVector2Array, watch: bool = false) -> float:
	var vehicle: TestVehicleController = _session.vehicle
	var direction: Vector2 = (path[1] - path[0]).normalized()
	var start := Vector3(path[0].x, 0.0, path[0].y)
	start.y = _session.terrain.service.get_surface_sample(start).height
	vehicle.reset_to(start, atan2(-direction.x, -direction.y))
	vehicle.brake = 0.0
	vehicle.contact_monitor = true
	vehicle.max_contacts_reported = 8
	await _wait(40)
	var curve := Curve2D.new()
	for point: Vector2 in path:
		curve.add_point(point)
	var length: float = curve.get_baked_length()
	var ticks: int = 0
	while ticks < 2400:
		var place := Vector2(vehicle.position.x, vehicle.position.z)
		var offset: float = curve.get_closest_offset(place)
		if offset > length - 0.5:
			break
		var forward := Vector2(-vehicle.global_basis.z.x, -vehicle.global_basis.z.z)
		var aim: Vector2 = curve.sample_baked(minf(offset + 2.5, length)) - place
		var turn: float = forward.angle_to(aim)
		vehicle.steering = clampf(turn * 2.2, -1.0, 1.0)
		# En las curvas levanta el pie, como haría una persona.
		var ahead: Vector2 = curve.sample_baked(minf(offset + 4.0, length)) - place
		var speed: float = lerpf(CRUISE, 1.8, clampf(absf(forward.angle_to(ahead)) * 1.6, 0.0, 1.0))
		vehicle.throttle = clampf((speed - vehicle.get_forward_speed()) * 0.5, -0.5, 0.8)
		if watch:
			for body: Node3D in vehicle.get_colliding_bodies():
				if body.get_parent() is Forest or body is WoodLog:
					check(false, "choca en %s" % place)
					return INF
			for wheel: VehicleWheel in vehicle.wheels:
				if wheel.grounded and wheel.surface != null and wheel.surface.moisture > 0.3:
					check(false, "pisa barro en %s" % place)
					return INF
		ticks += 1
		await tree.physics_frame
	vehicle.throttle = 0.0
	vehicle.steering = 0.0
	return ticks / 60.0 if ticks < 2400 else INF


## Sustituye el barro de un tramo por tierra seca compactada, con la misma masa.
func _firm_up(stretch: Vector2) -> void:
	var service: TerrainService = _session.terrain.service
	var mutation := TerrainMutation.new(TerrainMutation.Operation.COMPACT)
	mutation.columns = service.read_columns_in_radius(Vector2(0.0, stretch.x), 5.5)
	for column: TerrainColumn in mutation.columns:
		for layer: TerrainLayer in column.layers:
			layer.moisture = 0.15
			layer.compaction = 0.7
	check(service.apply_mutation(mutation).ok, "tramo reparado")


## Busca paso para un círculo del ancho de la carrocería desde la salida hasta el camino
## en z, sin pisar barro. closed son desvíos que se dan por cortados.
func _can_reach(z: float, closed: Array[PackedVector2Array]) -> bool:
	var terrain: SpikeTerrainGenerator = _session.terrain.generator
	var map: ObstacleMap = _session.terrain.obstacles
	var goal := Vector2i((Vector2(0.0, z) / STEP_M).round())
	var first := Vector2i((Vector2(0.0, 11.0) / STEP_M).round())
	var seen: Dictionary[Vector2i, bool] = {first: true}
	var pending: Array[Vector2i] = [first]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		if cell == goal:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			var point: Vector2 = Vector2(next) * STEP_M
			if seen.has(next) or maxf(absf(point.x), absf(point.y)) > HALF_WORLD_M:
				continue
			seen[next] = true
			if map.find_nearest(point, HALF_BODY_M) != null or _touches_mud(terrain, point):
				continue
			if not closed.is_empty() and SpikeTerrainGenerator._get_path_distance(
					point, closed, 3.0) < terrain.detour_width * 0.5 + 0.3 and absf(point.x) > 4.6:
				continue
			pending.append(next)
	return false


## Las ruedas van a los lados: se mira todo el ancho, no solo el centro.
func _touches_mud(terrain: SpikeTerrainGenerator, point: Vector2) -> bool:
	for i: int in 8:
		if terrain._get_mud(point + Vector2.from_angle(i * TAU / 8.0) * HALF_BODY_M) > 0.3:
			return true
	return false


func _start() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await _wait(5)
	_session.set_physics_process(false)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)
