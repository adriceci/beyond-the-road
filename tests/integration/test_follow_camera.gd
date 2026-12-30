extends TestCase
## Cámara de conducción: giro con el ratón, regreso y suelo.

var _session: SpikeSession
var _camera: FollowCamera


func test_orbit_and_recenter() -> void:
	await _start()
	check(_get_angle() < 0.05, "empieza detrás del vehículo")
	_camera.orbit(Vector2(500, 0))
	await TerrainFixture.wait_ticks(tree, 180)
	check_near(_get_angle(), 1.5, 0.05, "parado, el giro se mantiene")
	Input.action_press("move_forward")
	await TerrainFixture.wait_ticks(tree, 240)
	Input.action_release("move_forward")
	check(_get_angle() < 0.15, "en marcha vuelve detrás: %.2f rad" % _get_angle())
	await _finish()


func test_camera_stays_above_ground() -> void:
	await _start()
	var place: Vector3 = _camera.global_position
	_session.terrain.deformation.deposit(Vector2(place.x, place.z), 1.5, 6000.0, 1, 0.2)
	_camera.orbit(Vector2(0, -2000))
	await TerrainFixture.wait_ticks(tree, 5)
	place = _camera.global_position
	check(place.y > _session.terrain.service.get_surface_sample(place).height + 0.3, "sobre el montículo")
	await _finish()


## Ángulo horizontal entre la cámara y la parte trasera del vehículo.
func _get_angle() -> float:
	var offset: Vector3 = (_camera.global_position - _session.vehicle.global_position).slide(Vector3.UP)
	return offset.angle_to(_session.vehicle.global_basis.z.slide(Vector3.UP))


func _start() -> void:
	_session = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	tree.root.add_child(_session)
	_camera = _session.get_node("FollowCamera") as FollowCamera
	await TerrainFixture.wait_ticks(tree, 60)


func _finish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
