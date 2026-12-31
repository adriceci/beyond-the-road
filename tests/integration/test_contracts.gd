extends TestCase
## Fase D, etapas D4 y D5: la cabaña, el refugio y los encargos, jugados con el teclado.

const SCENE: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession
var _cabin: Place
var _refuge: Place
var _scout: ContractDefinition
var _supplies: ContractDefinition
var _gravel: ContractDefinition


## D-06: el primer encargo se acepta y se cumple una sola vez.
func test_d06_first_contract() -> void:
	await _open()
	check(_cabin.is_in_zone(_session.vehicle.global_position), "se empieza en la zona de la cabaña")
	check(_session.get_destination() == _cabin and _objective().begins_with("Cabaña · "), _objective())
	await _tap("interact")
	await _stand_at_board(_cabin)
	check(_texts().has("Mirar el tablón"), "acción a la vista: %s" % _texts())
	await _tap("interact")
	check(_session.board.visible and tree.paused, "se abre y detiene el juego")
	check(_sheets() == PackedStringArray(["scout", "supplies", "gravel", "road"]), "cuatro hojas: %s" % _sheets())
	await _look(_scout)
	check(_buttons() == PackedStringArray(["Aceptar", "Volver al tablón"]), "%s" % _buttons())
	await _tap("interact")
	check(_session.board.visible and _session.board.opened == null, "la tecla vuelve primero al tablón")
	await _look(_scout)
	await _press(0)
	check(_session.board.visible and _sheets() == PackedStringArray(["supplies", "gravel", "road"]), "arrancada: %s" % _sheets())
	check(_session.contracts.active == ([_scout] as Array[ContractDefinition]), "aceptado")
	await _tap("interact")
	check(_objective().begins_with("Refugio · 2"), _objective())
	check(not _session.collect_payment(_scout), "no se cobra en la cabaña")
	await _stand_at_board(_refuge)
	await _tap("interact")
	await _look(_scout)
	check(_buttons() == PackedStringArray(["Volver al tablón"]), "sin el vehículo no se termina: %s" % _buttons())
	await _tap("interact")
	await _tap("interact")
	check(not _session.board.visible and not tree.paused, "la misma tecla lo cierra")
	check(not _session.abandon_contract(_scout), "no se abandona en el refugio")
	_park(_refuge)
	await _wait(30)
	check(_objective() == "Refugio · 1 m", _objective())
	await _tap("interact")
	await _look(_scout)
	check(_buttons() == PackedStringArray(["Terminar y cobrar 150 €", "Volver al tablón"]), "%s" % _buttons())
	_check_money("0 €", "en el tablón")
	await _press(0)
	_check_money("150 €", "en el tablón, al cobrar")
	await _tap("interact")
	check(_session.contracts.get_state(_scout) == ContractBook.State.DONE, "hecho")
	check(_session.contracts.money == 150 and not _session.collect_payment(_scout) and _session.contracts.money == 150,
			"se cobra una vez")
	_check_money("150 €", "a pie")
	_session.menu.open(false)
	await _wait(2)
	_check_money("150 €", "en el menú de pausa")
	_session.menu.close()
	for mode: SpikeSession.Mode in [SpikeSession.Mode.OBSERVING, SpikeSession.Mode.DRIVING]:
		_session.set_mode(mode)
		await _wait(2)
		_check_money("150 €", "en el modo %d" % mode)
	check(_session.get_destination() == _cabin, "toca volver a por otro")
	await _close()


## Las cajas se cargan al aceptar, pesan y se entregan enteras.
func test_supplies_from_start_to_end() -> void:
	await _open_at_board()
	var contract: ContractDefinition = _supplies
	var empty_mass: float = _session.vehicle.mass
	_session.cargo.add(2, 250.0, 0.1)
	await _tap("interact")
	await _look(contract)
	check(_buttons() == PackedStringArray(["Volver al tablón"]) and not _session.accept_contract(contract), "no caben")
	_session.board.close()
	_session.cargo.remove(2, 50.0)
	_session.vehicle.reset_to(Vector3(0.0, 0.5, -8.0), 0.0)
	await _wait(5)
	await _tap("interact")
	await _look(contract)
	check(_buttons().size() == 1, "sin el vehículo en la zona no se cargan")
	_session.board.close()
	_park(_cabin)
	await _tap("interact")
	await _look(contract)
	await _press(0)
	check(_session.contracts.active == ([contract] as Array[ContractDefinition]), "aceptado")
	await _tap("interact")
	check_near(_session.cargo.get_mass(100), 300.0, 1e-6, "cajas")
	check_near(_session.vehicle.mass, empty_mass + 500.0, 1e-3, "pesan")
	_park(_refuge)
	await _stand_at_board(_refuge)
	await _wait(20)
	await _tap("interact")
	await _look(contract)
	check(_buttons() == PackedStringArray(["Entregar 300 kg y cobrar 400 €", "Volver al tablón"]), "%s" % _buttons())
	await _press(0)
	await _tap("interact")
	check(_session.contracts.money == 400 and _session.cargo.get_mass(100) == 0.0, "entregadas y cobradas")
	check_near(_session.cargo.get_mass(2), 200.0, 1e-6, "la grava se queda en el vehículo")
	await _close()


func test_abandoned_supplies_are_returned() -> void:
	await _open_at_board()
	check(_session.accept_contract(_supplies), "aceptar")
	check(_session.abandon_contract(_supplies) and _session.cargo.is_empty(), "se devuelven")
	check(_session.contracts.money == 0 and _session.accept_contract(_supplies), "y se puede repetir")
	await _close()


## D-08: las cajas no se pueden coger, volcar, depositar ni perder.
func test_d08_crates_stay_in_the_vehicle() -> void:
	await _open_at_board()
	_session.accept_contract(_supplies)
	var side: Vector3 = _session.vehicle.global_position + Vector3(-1.6, 0.0, 0.0)
	await _stand(side, Vector3.RIGHT)
	check(_session.is_near_vehicle() and _session.get_carried_materials().is_empty(), "no se pueden elegir")
	check(_texts() == PackedStringArray(["Subir"]), "ni se ofrece: %s" % _texts())
	for action: String in ["next_material", "unload_cargo", "dump_cargo"]:
		await _tap(action)
	_session.tools.material_id = 100
	for action: String in ["unload_cargo", "dump_cargo"]:
		await _tap(action)
	check(not _session.terrain.materials.deposit(Vector2(3, 3), 0.8, 50.0, 100, _session.cargo).ok, "no son suelo")
	_session.respawn_vehicle()
	check_near(_session.cargo.get_mass(100), 300.0, 1e-9, "siguen todas")
	_session.cargo.add(2, 100.0, 0.1)
	check(_session.dump_cargo() and _session.cargo.get_mass(2) == 0.0, "la grava sí se vuelca")
	check_near(_session.cargo.get_mass(100), 300.0, 1e-9, "y las cajas no")
	await _close()


## D-07: por partes, a través del tablón, sin que cambie la masa total.
func test_d07_partial_delivery() -> void:
	await _open_at_board()
	_session.accept_contract(_gravel)
	_session.cargo.add(2, 200.0, 0.1)
	_session.cargo.add(1, 100.0, 0.1)
	var total: float = _session.terrain.materials.get_total_mass()
	_park(_refuge)
	await _stand_at_board(_refuge)
	await _wait(20)
	await _tap("interact")
	await _look(_gravel)
	check(_buttons() == PackedStringArray(["Entregar 200 kg y volver a por más", "Entregar 200 kg y cobrar ya 180 €",
			"Volver al tablón"]), "%s" % _buttons())
	await _press(0)
	check(_session.contracts.active.size() == 1 and _session.contracts.money == 0, "sigue en curso")
	check_near(_session.contracts.get_delivered(_gravel), 200.0, 1e-9, "entregado")
	check_near(_session.cargo.get_mass(1), 100.0, 1e-9, "la tierra no se entrega")
	check_near(_session.terrain.materials.get_total_mass(), total, 1e-3, "masa total")
	var state: Dictionary = WorldSnapshot.capture(_session)
	await _look(_gravel)
	check(_buttons() == PackedStringArray(["Cobrar ya 180 €", "Volver al tablón"]), "%s" % _buttons())
	await _tap("interact")
	await _tap("interact")
	check(_objective() == "Refugio · 1 m" and not _shown("%DestinationMark"), _objective())
	await _tap("interact")
	await _look(_gravel)
	await _press(0)
	check(_session.contracts.money == 180 and _session.contracts.active.is_empty(), "cobrado en parte")
	await _tap("interact")
	# Desde el mismo punto, pero volviendo a por más.
	check(WorldSnapshot.restore(_session, state).is_empty(), "D-09: se recupera la entrega a medias")
	_session.cargo.remove(1, 100.0)
	_session.cargo.add(2, 400.0, 0.1)
	await _stand_at_board(_refuge)
	await _tap("interact")
	await _look(_gravel)
	check(_buttons() == PackedStringArray(["Entregar 300 kg y cobrar 450 €", "Volver al tablón"]), "%s" % _buttons())
	await _press(0)
	await _tap("interact")
	check(_session.contracts.money == 450, "entero")
	check_near(_session.cargo.get_mass(2), 100.0, 1e-9, "lo que sobra no se entrega")
	check(_session.contracts.get_state(_gravel) == ContractBook.State.OPEN, "el de grava se puede repetir")
	await _close()


## Los tres a la vez: se aceptan seguidos y se completan juntos los que se puedan.
func test_several_contracts_together() -> void:
	await _open_at_board()
	await _tap("interact")
	for i: int in 3:
		# Con el teclado: siempre queda marcada la siguiente hoja y, al ampliarla, aceptar.
		_get_marked().pressed.emit()
		await _wait(8)
		check(_get_marked().text == "Aceptar", "marcado el %d" % i)
		_get_marked().pressed.emit()
		await _wait(45)
	check(_sheets() == PackedStringArray(["road"]), "queda el del camino")
	check(_session.contracts.active.size() == 3, "tres en curso")
	await _tap("interact")
	_session.cargo.add(2, 200.0, 0.1)
	await _wait(3)
	check(_objective().begins_with("Refugio · 2") and _shown("%PortfolioKey"), _objective())
	check(_session.hud.get_node("%Contract").get_child_count() == 2, "solo el destino y la tecla")
	_park(_refuge)
	await _stand_at_board(_refuge)
	await _wait(20)
	await _tap("interact")
	check(_sheets().size() == 3, "las tres hojas")
	check(_buttons() == PackedStringArray(["Completar los 2 y cobrar 550 €", "Cerrar"]), "%s" % _buttons())
	await _press(0)
	check(_session.contracts.money == 550, "los dos completos se cobran juntos")
	check(_session.contracts.active == ([_gravel] as Array[ContractDefinition]), "el de grava sigue")
	check_near(_session.cargo.get_mass(2), 200.0, 1e-9, "y su grava no se ha tocado")
	await _look(_gravel)
	await _press(1)
	check(_session.contracts.money == 730 and _session.cargo.is_empty(), "cobrada su parte")
	var road: ContractDefinition = _session.contract_list[3]
	_session.contracts.accept(road)
	_session.contracts.collect(road)
	# Con la fama ganada llegan más: se dan por hechos.
	for contract: ContractDefinition in _session.contract_list.slice(4):
		_session.contracts._done[contract.contract_id] = true
	await _tap("interact")
	check(_session.get_destination() == null and not _shown("%Contract") and not _shown("%DestinationMark"),
			"con todo hecho, la pantalla queda libre")
	await _close()


## En la cabaña se cobra lo entregado, pero no lo que lleve el vehículo.
func test_leaving_a_half_delivered_contract() -> void:
	await _open_at_board()
	_session.accept_contract(_gravel)
	_session.contracts.deliver(_gravel, 100.0)
	_session.cargo.add(2, 50.0, 0.1)
	check(not _session.abandon_contract(_gravel), "no se pierde")
	await _tap("portfolio")
	await _look(_gravel)
	check(_buttons() == PackedStringArray(["Dejarlo aquí y cobrar 90 €"]), "%s" % _buttons())
	await _press(0)
	check(_session.contracts.money == 90 and _session.cargo.get_mass(2) == 50.0, "cobrado")
	await _close()


func test_abandon_and_accept_again() -> void:
	await _open()
	await _tap("interact")
	check(not _session.accept_contract(_scout), "lejos del tablón no se acepta")
	await _stand_at_board(_cabin)
	check(_session.accept_contract(_scout), "aceptar")
	await _tap("interact")
	check(_sheets() == PackedStringArray(["supplies", "gravel", "road"]), "ya no está en el tablón")
	await _tap("portfolio")
	check(_session.portfolio.visible and not _session.board.visible, "el portafolios sustituye al tablón")
	await _look(_scout)
	check(_buttons() == PackedStringArray(["Devolver al tablón"]), "%s" % _buttons())
	await _press(0)
	check(_session.contracts.active.is_empty() and _sheets().is_empty(), "devuelto")
	await _tap("portfolio")
	await _tap("interact")
	check(_sheets().size() == 4, "vuelve a estar en el tablón")
	await _close()


## La lista de comprobación sigue lo que pasa en el juego.
func test_checklist_follows_the_game() -> void:
	await _open_at_board()
	check(_steps(_supplies) == [true, true, false, false], "antes de aceptar: %s" % [_steps(_supplies)])
	_session.cargo.add(2, 300.0, 0.1)
	check(_steps(_supplies) == [true, false, false, false], "sin sitio")
	_session.cargo.remove(2, 300.0)
	_session.accept_contract(_gravel)
	_session.accept_contract(_scout)
	check(_steps(_gravel) == [false, false, false], "recién aceptado")
	check_near(ContractStep.get_progress(_scout, _session), 0.0, 0.02, "sin moverse")
	_session.cargo.add(2, 500.0, 0.1)
	check(_steps(_gravel) == [true, false, false], "cargado")
	_park(_refuge)
	await _wait(5)
	check(_steps(_gravel) == [true, true, false], "en el refugio")
	check(ContractStep.get_progress(_scout, _session) == 1.0, "camino hecho")
	_session.contracts.deliver(_gravel, 125.0)
	check_near(ContractStep.get_progress(_gravel, _session), 0.25, 1e-6, "entregado un cuarto")
	await _close()


## Se abre y se cierra con la misma tecla, a pie y al volante, y no cambia nada.
func test_portfolio_key() -> void:
	await _open()
	await _tap("portfolio")
	check(_session.portfolio.visible and tree.paused and _sheets().is_empty(), "vacío")
	await _tap("portfolio")
	check(not _session.portfolio.visible and not tree.paused, "se cierra")
	await _tap("interact")
	await _stand_at_board(_cabin)
	_session.accept_contract(_scout)
	_session.accept_contract(_gravel)
	await _stand(_cabin.zone.global_position + Vector3(0.0, 0.0, -12.0), Vector3.FORWARD)
	await _tap("portfolio")
	check(_sheets() == PackedStringArray(["scout", "gravel"]), "los aceptados: %s" % _sheets())
	await _look(_gravel)
	check(_session.portfolio.opened == _gravel and _buttons().is_empty(), "lejos del tablón solo se mira")
	await _tap("pause_menu")
	check(not _session.portfolio.visible and not _session.menu.visible, "Esc solo cierra el portafolios")
	_session.menu.open(false)
	await _tap("portfolio")
	check(not _session.portfolio.visible and _session.menu.visible, "con el menú abierto no hace nada")
	_session.menu.close()
	await _close()


## D-09, la parte de los encargos.
func test_d09_save_keeps_contracts() -> void:
	await _open()
	await _tap("interact")
	await _stand_at_board(_cabin)
	var old: Dictionary = WorldSnapshot.capture(_session)
	_session.accept_contract(_scout)
	_session.accept_contract(_gravel)
	var state: Dictionary = WorldSnapshot.capture(_session)
	check(WorldSnapshot.get_digest(old) != WorldSnapshot.get_digest(state), "forma parte de la partida")
	_session.abandon_contract(_scout)
	check(WorldSnapshot.restore(_session, state).is_empty() and _session.contracts.active.size() == 2, "se recuperan los dos")
	# Una partida de la versión 7 no tenía encargos.
	old.erase("contracts")
	check(SaveVersionMigrator.migrate(old, 7).is_empty(), "se actualiza")
	check(WorldSnapshot.restore(_session, old).is_empty() and _session.contracts.active.is_empty(), "empieza sin ninguno")
	# En la 8 el primero se terminaba sin cobrar.
	old = WorldSnapshot.capture(_session)
	old["contracts"] = {"active": "", "done": PackedStringArray(["scout"])}
	old["inventories"].erase("delivered")
	check(SaveVersionMigrator.migrate(old, 8).is_empty() and WorldSnapshot.restore(_session, old).is_empty(), "versión 8")
	check(_session.contracts.money == 150, "se paga lo que se debía")
	# En la 9 solo había uno en curso.
	old = WorldSnapshot.capture(_session)
	old["contracts"] = {"active": "gravel", "done": PackedStringArray(["scout"]), "delivered_kg": 120.0, "money": 150}
	check(SaveVersionMigrator.migrate(old, 9).is_empty() and WorldSnapshot.restore(_session, old).is_empty(), "versión 9")
	check(_session.contracts.active == ([_gravel] as Array[ContractDefinition]), "sigue en curso")
	check_near(_session.contracts.get_delivered(_gravel), 120.0, 1e-9, "con lo entregado")
	state["contracts"]["active"] = PackedStringArray(["otro"])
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
	check(not (_session.hud.get_node("Money") as MoneyView).visible, "ni dinero")
	await _close()


func _check_money(text: String, place: String) -> void:
	var view: MoneyView = _session.hud.get_node("Money")
	var label: Label = view.get_node("%Amount")
	check(view.visible and label.is_visible_in_tree() and label.text == text, "dinero %s: %s" % [place, label.text])


## A pie ante el tablón de la cabaña.
func _open_at_board() -> void:
	await _open()
	await _tap("interact")
	await _stand_at_board(_cabin)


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


## Hojas que se pueden elegir en lo que esté abierto.
func _sheets() -> PackedStringArray:
	var result := PackedStringArray()
	for sheet: Node in _get_screen().find_children("*", "Button", true, false):
		if sheet is OrderSheet:
			result.append((sheet as OrderSheet).contract.contract_id)
	return result


func _look(contract: ContractDefinition) -> void:
	(_get_screen().find_child(contract.contract_id, true, false) as OrderSheet).pressed.emit()
	await _wait(8)


func _get_screen() -> CanvasLayer:
	return _session.portfolio if _session.portfolio.visible else _session.board


func _get_marked() -> Button:
	return _session.get_viewport().gui_get_focus_owner()


func _steps(contract: ContractDefinition) -> Array[bool]:
	var result: Array[bool] = []
	for step: ContractStep in ContractStep.list(contract, _session):
		result.append(step.done)
	return result


func _buttons() -> PackedStringArray:
	var result := PackedStringArray()
	for button: Button in _get_buttons():
		result.append(button.text)
	return result


## Espera también a que la hoja termine de arrancarse.
func _press(index: int) -> void:
	_get_buttons()[index].pressed.emit()
	await _wait(45)


## Los de la hoja ampliada o, si no hay ninguna, los del pie del tablón.
func _get_buttons() -> Array[Button]:
	var detail: OrderDetail = _get_screen().get_node("%Detail")
	if detail.visible:
		return detail.buttons
	var result: Array[Button] = []
	result.assign(_session.board.get_node("%Answers").get_children())
	return result


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(2)
	await TerrainFixture.wait_free(tree, _session)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _open() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	_cabin = _session.places[0]
	_refuge = _session.places[1]
	await _wait(40)
	_scout = _session.contracts.contracts[0]
	_supplies = _session.contracts.contracts[1]
	_gravel = _session.contracts.contracts[2]


func _close() -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])
