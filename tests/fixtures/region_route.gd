class_name RegionRoute
extends RefCounted
## Busca un recorrido para el vehículo por la región y lo conduce.

const CELL_M: float = 0.25
## Media anchura de la carrocería, para buscar huecos, y con holgura, para conducir.
const HALF_BODY_M: float = 0.6
const SAFE_BODY_M: float = 0.95
const CRUISE: float = 5.0
const THIN_LOG_M: float = 0.15
## Lo que se puede subir por una ladera antes de darla por cerrada.
const WALL_M: float = 1.0


## Lista de puntos (X, Z), o vacía si no hay paso. closed son caminos que no se pueden usar.
static func find(world: TerrainWorld, from: Vector2, to: Vector2, half_body: float, avoid_mud: bool,
		closed: Array[PackedVector2Array] = []) -> PackedVector2Array:
	var terrain: RegionGenerator = world.generator
	var bounds: Rect2 = terrain.floor_area.grow(2.0)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, int(bounds.size.x / CELL_M), int(bounds.size.y / CELL_M))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	grid.update()
	grid.fill_weight_scale_region(grid.region, 4.0)
	var paths: Array[PackedVector2Array] = terrain.get_detour_paths()
	for path: PackedVector2Array in paths + [terrain.get_road_path()]:
		_paint(grid, bounds, path, 0.8, 1.0, false)
	if avoid_mud:
		var road: PackedVector2Array = terrain.get_road_path()
		for i: int in road.size() - 1:
			for n: int in ceili(road[i].distance_to(road[i + 1]) / CELL_M):
				var center: Vector2 = road[i].move_toward(road[i + 1], n * CELL_M)
				for side: int in range(-20, 21):
					var point: Vector2 = center + Vector2(side * CELL_M, 0.0)
					if terrain.is_muddy(point):
						_block(grid, bounds, point, half_body)
	for path: PackedVector2Array in closed:
		_paint(grid, bounds, path, terrain.detour_width * 0.5, 0.0, true)
	for obstacle: Obstacle in world.obstacles.obstacles:
		if obstacle.blocks():
			_block(grid, bounds, obstacle.position, obstacle.radius + half_body)
	for wood: WoodLog in world.timber.logs:
		# Los finos se pasan por encima.
		if wood.radius <= THIN_LOG_M:
			continue
		for i: int in 33:
			var at: Vector3 = wood.get_ends()[0].lerp(wood.get_ends()[1], i / 32.0)
			_block(grid, bounds, Vector2(at.x, at.z), wood.radius + half_body)
	for x: int in grid.region.size.x:
		for z: int in grid.region.size.y:
			if x < 24 or z < 24 or x > grid.region.size.x - 24 or z > grid.region.size.y - 24:
				if terrain._get_wall_height(bounds.position + Vector2(x, z) * CELL_M) > WALL_M:
					grid.set_point_solid(Vector2i(x, z))
	var a := Vector2i((from - bounds.position) / CELL_M)
	var b := Vector2i((to - bounds.position) / CELL_M)
	var result := PackedVector2Array()
	for cell: Vector2 in grid.get_point_path(a, b):
		result.append(bounds.position + cell * CELL_M)
	return result


static func _paint(grid: AStarGrid2D, bounds: Rect2, path: PackedVector2Array, radius: float,
		weight: float, solid: bool) -> void:
	for i: int in path.size() - 1:
		for n: int in ceili(path[i].distance_to(path[i + 1]) / CELL_M):
			_mark(grid, bounds, path[i].move_toward(path[i + 1], n * CELL_M), radius, weight, solid)


static func _block(grid: AStarGrid2D, bounds: Rect2, point: Vector2, radius: float) -> void:
	_mark(grid, bounds, point, radius, 0.0, true)


static func _mark(grid: AStarGrid2D, bounds: Rect2, point: Vector2, radius: float, weight: float,
		solid: bool) -> void:
	var center: Vector2 = (point - bounds.position) / CELL_M
	var reach: int = ceili(radius / CELL_M)
	for z: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var cell := Vector2i(center.round()) + Vector2i(x, z)
			if not grid.region.has_point(cell) or Vector2(cell).distance_to(center) * CELL_M > radius:
				continue
			if solid:
				grid.set_point_solid(cell)
			else:
				grid.set_point_weight_scale(cell, weight)


## Conduce por el recorrido. Devuelve los segundos, o INF si no llega. notes recoge los
## metros en los que va más despacio y dónde choca.
static func drive(session: SpikeSession, path: PackedVector2Array, notes: PackedStringArray,
		cruise: float = CRUISE) -> float:
	var tree: SceneTree = session.get_tree()
	var vehicle: TestVehicleController = session.vehicle
	# Si no, la sesión pondría los mandos a cero en cada paso.
	session.set_physics_process(false)
	var curve := Curve2D.new()
	# Se promedia para quitar los escalones de la cuadrícula.
	for i: int in range(0, path.size(), 2):
		var total := Vector2.ZERO
		for n: int in range(-5, 6):
			total += path[clampi(i + n, 0, path.size() - 1)]
		curve.add_point(total / 11.0)
	var length: float = curve.get_baked_length()
	var direction: Vector2 = curve.sample_baked(2.0) - curve.sample_baked(0.0)
	var start := Vector3(path[0].x, 0.0, path[0].y)
	start.y = session.terrain.service.get_surface_sample(start).height
	vehicle.reset_to(start, atan2(-direction.x, -direction.y))
	session.wheel_deformation.clear()
	vehicle.brake = 0.0
	vehicle.contact_monitor = true
	vehicle.max_contacts_reported = 8
	await TerrainFixture.wait_ticks(tree, 40)
	var ticks: int = 0
	var slow: int = 0
	var bumps: int = 0
	var pace: float = 1.0
	while ticks < 9000:
		var place := Vector2(vehicle.position.x, vehicle.position.z)
		var offset: float = curve.get_closest_offset(place)
		if offset > length - 1.5:
			break
		var forward := Vector2(-vehicle.global_basis.z.x, -vehicle.global_basis.z.z)
		var aim: Vector2 = curve.sample_baked(minf(offset + 2.5, length)) - place
		var ahead: Vector2 = curve.sample_baked(minf(offset + 4.5, length)) - place
		vehicle.steering = clampf(forward.angle_to(aim) * 2.2, -1.0, 1.0)
		var speed: float = lerpf(cruise, 1.8, clampf(absf(forward.angle_to(ahead)) * 1.6, 0.0, 1.0))
		vehicle.throttle = clampf((speed * pace - vehicle.get_forward_speed()) * 0.6, -0.5, 1.0)
		for body: Node3D in vehicle.get_colliding_bodies():
			if body.get_parent() is Forest:
				bumps += 1
				if bumps % 60 == 1:
					notes.append("roza un árbol o una roca en %s" % place.round())
		slow = slow + 1 if vehicle.linear_velocity.length() < 0.25 else 0
		if slow > 240:
			notes.append("atascado en %s, a %.0f de %.0f m" % [place.round(), offset, length])
			vehicle.throttle = 0.0
			return INF
		ticks += 1
		await tree.physics_frame
	vehicle.throttle = 0.0
	vehicle.steering = 0.0
	return ticks / 60.0
