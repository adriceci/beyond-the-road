extends TestCase
## Fase D, etapa D4: la cabaña, el refugio y los encargos, jugados con el teclado.

const SCENE: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession
var _cabin: Place
var _refuge: Place


## D-06: el primer encargo se acepta y se cumple una sola vez.
func test_d06_first_contract() -> void:
	await _open()
	check(_cabin.is_in_zone(_session.vehicle.global_position), "se empieza en la zona de la cabaña")
	check(_session.get_destination() == _cabin and _objective() == "Mira el tablón de la cabaña", _objective())
	await _tap("interact")
	await _stand_at_board(_cabin)
	check(_texts().has("Mirar el tablón"), "acción a la vista: %s" % _texts())
	await _tap("interact")
	check(_session.board.visible and tree.paused, "se abre y detiene el juego")
	check(_buttons() == PackedStringArray(["Aceptar «Reconocer el camino»", "Cerrar"]), "%s" % _buttons())
	_press(0)
	await _wait(3)
	check(not _session.board.visible and not tree.paused, "al aceptar se vuelve al juego")
	check(_session.contracts.active == _session.contracts.contracts[0], "aceptado")
	check(_objective().begins_with("Llega al refugio · "), _objective())
	check(not _session.complete_contract(), "no se termina en la cabaña")
	await _stand_at_board(_refuge)
	await _tap("interact")
	check(_buttons() == PackedStringArray(["Cerrar"]), "sin el vehículo no se termina: %s" % _buttons())
	await _tap("interact")
	check(not _session.board.visible and not tree.paused, "la misma tecla lo cierra")
	check(not _session.abandon_contract(), "no se abandona en el refugio")
	_park(_refuge)
	await _wait(30)
	check(_objective() == "Mira el tablón del refugio", _objective())
	await _tap("interact")
	check(_buttons() == PackedStringArray(["Terminar «Reconocer el camino»", "Cerrar"]), "%s" % _buttons())
	_press(0)
	await _wait(3)
	check(_session.contracts.get_state(_session.contracts.contracts[0]) == ContractBook.State.DONE, "hecho")
	check(not _session.complete_contract(), "no se cumple dos veces")
	check(_session.get_destination() == null and not _shown("%Contract") and not _shown("%DestinationMark"),
			"sin nada pendiente, la pantalla queda libre")
	await _close()


func test_abandon_and_accept_again() -> void:
	await _open()
	await _tap("interact")
	check(not _session.accept_contract(_session.contracts.contracts[0]), "lejos del tablón no se acepta")
	await _stand_at_board(_cabin)
	check(_session.accept_contract(_session.contracts.contracts[0]), "aceptar")
	await _tap("interact")
	check(_buttons() == PackedStringArray(["Abandonar «Reconocer el camino»", "Cerrar"]), "%s" % _buttons())
	_press(0)
	await _wait(3)
	check(_session.contracts.active == null and _session.contracts.get_open() != null, "se puede volver a aceptar")
	await _close()


## D-09, la parte de los encargos.
func test_d09_save_keeps_contracts() -> void:
	await _open()
	await _tap("interact")
	await _stand_at_board(_cabin)
	var old: Dictionary = WorldSnapshot.capture(_session)
	_session.accept_contract(_session.contracts.contracts[0])
	var state: Dictionary = WorldSnapshot.capture(_session)
	check(WorldSnapshot.get_digest(old) != WorldSnapshot.get_digest(state), "forma parte de la partida")
	_session.abandon_contract()
	check(WorldSnapshot.restore(_session, state).is_empty() and _session.contracts.active != null, "se recupera")
	# Una partida de la versión 7 no tenía encargos.
	old.erase("contracts")
	check(SaveVersionMigrator.migrate(old, 7).is_empty(), "se actualiza")
	check(WorldSnapshot.restore(_session, old).is_empty() and _session.contracts.active == null, "empieza sin ninguno")
	state["contracts"] = {"active": "otro", "done": PackedStringArray()}
	check(not WorldSnapshot.restore(_session, state).is_empty(), "un encargo desconocido no se carga")
	await _close()


func test_places_have_room() -> void:
	await _open()
	for place: Place in _session.places:
		for obstacle: Obstacle in _session.terrain.obstacles.obstacles:
			var at := Vector3(obstacle.position.x, 0.0, obstacle.position.y)
			check(not place.is_in_building(at, obstacle.radius + 0.3) and not place.is_in_zone(at)
					and place.get_board_distance(at) > 1.2, "%s: obstáculo en %s" % [place.place_id, at])
		check(not place.is_in_building(place.zone.global_position, 2.5), "la zona no toca la casa")
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				var corner: Vector3 = place.building.global_transform * Vector3(
						place.footprint.x * x * 0.25, 0.0, place.footprint.y * z * 0.25)
				var gap: float = corner.y - _session.terrain.service.get_surface_sample(corner).height
				check(gap > -0.05 and gap < 1.0, "%s: hueco de %.2f m bajo la casa" % [place.place_id, gap])
	await _close()


## No se puede cavar ni depositar dentro de una casa, pero al lado sí.
func test_no_digging_inside_a_building() -> void:
	await _open()
	await _tap("interact")
	var front: Vector3 = -_cabin.building.global_basis.z
	await _stand(_cabin.building.global_position + front * 3.0, -front)
	_session.player.set_view(_session.player.get_view_yaw(), -0.3)
	await _wait(5)
	check(_cabin.is_in_building(_session.tools.target, 0.0), "apunta dentro")
	check(not _session.tools.has_target, "no se puede")
	await _stand(_cabin.building.global_position + front * 3.0, front)
	check(_session.tools.has_target, "hacia fuera sí")
	await _close()


## Una partida anterior pudo dejar el vehículo donde ahora está la cabaña.
func test_old_save_inside_a_building() -> void:
	await _open()
	var state: Dictionary = WorldSnapshot.capture(_session)
	state["vehicle"]["transform"] = _cabin.building.global_transform.translated(Vector3.UP)
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(not _cabin.is_in_building(_session.vehicle.global_position, 1.0), "fuera de la casa")
	await _close()


func test_vehicle_and_board_share_the_key() -> void:
	await _open()
	await _tap("interact")
	await _stand_at_board(_cabin)
	_session.vehicle.move_to(Transform3D(Basis.IDENTITY, _session.player.global_position + Vector3(1.0, 0.6, 0.0)),
			Vector3.ZERO, Vector3.ZERO)
	check(_session.get_near_board() == null, "manda el que está más cerca")
	await _close()


func test_mark_points_to_the_destination() -> void:
	await _open()
	var mark: DestinationMark = _session.hud.get_node("%DestinationMark")
	var camera := Camera3D.new()
	_session.add_child(camera)
	camera.global_position = Vector3(0.0, 5.0, 0.0)
	for pair: Array in [[Vector3(0, 0, -100), 0.0], [Vector3(100, 0, 0), PI * 0.5], [Vector3(-100, 0, 0), -PI * 0.5]]:
		mark.point_to(pair[0], camera)
		check(mark.visible and is_equal_approx(mark.angle, pair[1]), "%s: %.2f" % [pair[0], mark.angle])
	mark.point_to(Vector3(0, 0, 100), camera)
	check(mark.visible and is_equal_approx(absf(mark.angle), PI), "detrás")
	mark.point_to(Vector3(0, 4, -20), camera)
	check(not mark.visible, "de cerca y a la vista sobra")
	mark.point_to(Vector3(0, 4, 20), camera)
	check(mark.visible, "de cerca pero detrás hace falta")
	await _close()


func test_testing_ground_has_no_contracts() -> void:
	_session = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	tree.root.add_child(_session)
	await _wait(10)
	check(_session.get_destination() == null and not _shown("%Contract"), "la zona de pruebas sigue igual")
	await _close()


func _stand_at_board(place: Place) -> void:
	var front: Vector3 = -place.board.global_basis.z
	await _stand(place.board.global_position + front * 1.5, -front)


func _stand(point: Vector3, way: Vector3) -> void:
	point.y = _session.terrain.service.get_surface_sample(point).height
	_session.player.place(point, atan2(-way.x, -way.z))
	await _wait(5)


func _park(place: Place) -> void:
	_session.vehicle.reset_to(place.zone.global_position, place.zone.global_rotation.y)


func _objective() -> String:
	return (_session.hud.get_node("%Objective") as Label).text


func _texts() -> PackedStringArray:
	return (_session.hud.get_node("%Actions") as ActionList).get_texts()


func _shown(path: String) -> bool:
	return (_session.hud.get_node(path) as Control).visible


func _buttons() -> PackedStringArray:
	var result := PackedStringArray()
	for button: Button in _session.board.get_node("%Answers").get_children():
		result.append(button.text)
	return result


func _press(index: int) -> void:
	(_session.board.get_node("%Answers").get_child(index) as Button).pressed.emit()


func _tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(2)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _open() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	_cabin = _session.places[0]
	_refuge = _session.places[1]
	await _wait(40)


func _close() -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
