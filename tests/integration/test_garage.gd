extends TestCase
## Fase E: el taller, los huecos de la barra y el rescate.

const SCENE: PackedScene = preload("res://scenes/region/valley.tscn")

var _session: SpikeSession


## E-01 y E-02: se empieza con lo justo y se compra con lo que se gana.
func test_e01_buy_a_tool() -> void:
	await _open_at_bench()
	var box: Toolbox = _session.tools.toolbox
	check(box.to_dictionary()["owned"] == PackedStringArray(["hands", "shovel", "chainsaw"]) and box.slots[0] == _find("hands") and box.slots[1] == _find("shovel") and box.slots[2] == _find("chainsaw"), "manos, pala y motosierra")
	check(_texts().has("Abrir el taller"), "%s" % _texts())
	await _tap("interact")
	check(_session.garage.visible and tree.paused and not _session.hud.visible, "se abre y detiene el juego")
	check(_session.garage.get_node("%Rows").get_child_count() == 9, "se abre por las nueve herramientas")
	var compactor: ToolDefinition = _find("compactor")
	await _press("compactor")
	check(_buttons().is_empty(), "sin dinero no hay botón: %s" % _buttons())
	check(not _session.buy_tool(compactor), "ni se puede")
	_session.contracts.money = 150
	await _press("compactor")
	check(_buttons() == PackedStringArray(["Comprar por 120 €"]), "%s" % _buttons())
	await _press_detail(0)
	check(box.owns(compactor) and _session.contracts.money == 30, "comprado")
	check(box.slots[3] == compactor, "en el primer hueco libre")
	check(not _session.buy_tool(compactor) and _session.contracts.money == 30, "una sola vez")
	await _tap("interact")
	check(not _session.garage.visible and not tree.paused, "la misma tecla lo cierra")
	await _finish()


## E-03: se cambian de hueco sin perder ninguna.
func test_e03_slots() -> void:
	await _open_at_bench()
	var box: Toolbox = _session.tools.toolbox
	var hands: ToolDefinition = _find("hands")
	await _tap("interact")
	await _press("hands")
	(_session.garage.get_node("%DetailRows/Slots").get_child(1) as Button).pressed.emit()
	await _wait(3)
	check(box.slots[1] == hands and box.slots[0].tool_id == "shovel", "se cambian el sitio")
	for id: String in ["chainsaw", "shovel"]:
		check(box.unassign(_find(id)), "se quita %s" % id)
	check(not box.unassign(hands), "la última no")
	check(_session.tools.current == hands, "la elegida sigue en la barra")
	await _finish()


## E-04: se guarda, y una partida anterior conserva las que tenía.
func test_e04_saves() -> void:
	await _open_at_bench()
	var box: Toolbox = _session.tools.toolbox
	_session.contracts.money = 500
	_session.buy_tool(_find("rake"))
	box.assign(_find("rake"), 8)
	var state: Dictionary = WorldSnapshot.capture(_session)
	box.unassign(_find("rake"))
	check(WorldSnapshot.restore(_session, state).is_empty(), "se carga")
	check(box.slots[8] == _find("rake") and _session.contracts.money == 420, "como estaba")
	var old: Dictionary = WorldSnapshot.capture(_session)
	old.erase("tools")
	old.erase("planks")
	check(SaveVersionMigrator.migrate(old, 12).is_empty() and WorldSnapshot.restore(_session, old).is_empty(), "versión 12")
	check(box.owns(_find("pickaxe")) and box.slots[0] == _find("hands") and not box.owns(_find("winch")), "las de siempre")
	for before: PackedStringArray in [PackedStringArray(["shovel", "shovel_fill", "chainsaw", "hands", "rake", "", "", "", ""]),
			PackedStringArray(["rake", "shovel_fill", "hands", "", "", "", "", "", "shovel"])]:
		old = WorldSnapshot.capture(_session)
		old["tools"] = {"owned": PackedStringArray(["shovel", "shovel_fill", "chainsaw", "hands", "rake"]), "slots": before.duplicate()}
		check(SaveVersionMigrator.migrate(old, 17).is_empty() and WorldSnapshot.restore(_session, old).is_empty(), "versión 17")
		check(box.to_dictionary()["slots"] == (PackedStringArray(["hands", "shovel", "chainsaw", "", "rake", "", "", "", ""]) if before[0] == "shovel"
				else PackedStringArray(["rake", "", "hands", "", "", "", "", "", "shovel"])), "los huecos: %s" % box.to_dictionary()["slots"])
	state["tools"]["slots"][0] = "winch"
	check(not WorldSnapshot.restore(_session, state).is_empty(), "un hueco con algo que no se tiene no vale")
	await _finish()


## E-10: la grúa cobra, pero nunca más de lo que hay.
func test_e10_rescue() -> void:
	await _open_at_bench()
	_session.contracts.money = 100
	for left: int in [20, 0]:
		_session.vehicle.reset_to(Vector3(0.0, 1.0, -20.0), 0.0)
		await _wait(5)
		await _tap("reset_vehicle")
		check(_session.menu.visible and _session.vehicle.position.z < -10.0, "antes pregunta")
		(_session.menu.get_node("%Answers").get_child(0) as Button).pressed.emit()
		await _wait(10)
		check(_session.vehicle.position.z > 0.0 and _session.contracts.money == left, "quedan %d €" % _session.contracts.money)
		check(_session.is_near_vehicle(), "y quien va a pie, al lado")
	await _finish()


## Vender devuelve la mitad, y las herramientas del principio no se venden.
func test_sell_tools_and_kits() -> void:
	await _open_at_bench()
	var box: Toolbox = _session.tools.toolbox
	_session.contracts.money = 800
	_session.buy_tool(_find("rake"))
	_session.buy_tool(_find("winch"))
	check(_session.contracts.money == 120, "comprados")
	await _tap("interact")
	await _press("rake")
	check(_buttons().has("Vender por 40 €"), "%s" % _buttons())
	await _press_detail(_buttons().find("Vender por 40 €"))
	check(not box.owns(_find("rake")) and not box.slots.has(_find("rake")) and _session.contracts.money == 160, "vendido")
	check(not _session.market.sell_tool(_find("rake")) and _session.contracts.money == 160, "una sola vez")
	check(_session.market.sell_tool(_find("winch")) and _session.contracts.money == 460, "el cabrestante")
	check(not _session.winch.is_attached() and box.find_owned(ToolDefinition.Action.WINCH) == null, "ya no está")
	for id: String in ["shovel", "chainsaw", "hands"]:
		check(not _session.market.sell_tool(_find(id)), "%s no se vende" % id)
	check(_session.market.sell_kit(Repairs.Kit.TIRE) and _session.contracts.money == 480, "un repuesto")
	check(not _session.market.sell_kit(Repairs.Kit.TIRE), "no quedan más")
	_session.buy_tool(_find("planks"))
	_session.terrain.planks.put_down(Vector2(3.0, -8.0), 0.0)
	check(not _session.market.sell_tool(_find("planks")), "con una puesta no")
	check(WorldSnapshot.restore(_session, WorldSnapshot.capture(_session)).is_empty(), "se guarda y se carga")
	await _finish()


## Tres pestañas: lo que se compra, lo del vehículo y lo que se puede vender.
func test_tabs() -> void:
	await _open_at_bench()
	_session.contracts.money = 800
	_session.buy_tool(_find("rake"))
	await _tap("interact")
	await _press_tab(Garage.Tab.VEHICLE)
	check(_rows() == PackedStringArray(["vehicle", "models", "upgrades", "paint", "kit_0", "kit_1", "kit_2"]), "vehículo: %s" % _rows())
	await _press("models")
	check(_rows().has("back") and _rows().has("truck"), "los vehículos: %s" % _rows())
	await _press("back")
	check(_rows().has("paint"), "y vuelve")
	await _press_tab(Garage.Tab.SALE)
	check(_rows() == PackedStringArray(["market", "rake", "kit_0"]), "venta: %s" % _rows())
	await _press("rake")
	check(_rows().has("market"), "sin salir de la venta")
	await _press_detail(_buttons().find("Vender por 40 €"))
	check(_rows() == PackedStringArray(["market", "kit_0"]) and _session.contracts.money == 760, "vendido, y se va de la lista: %s" % _rows())
	await _press_tab(Garage.Tab.TOOLS)
	check(_rows().size() == 9, "y otra vez las herramientas")
	InputSetup.install()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
	pad.pressed = true
	Input.parse_input_event(pad)
	await _wait(3)
	check(_rows().has("paint"), "con el mando también se pasa")
	pad = pad.duplicate()
	pad.pressed = false
	Input.parse_input_event(pad)
	_session.garage.close()
	await _finish()


## El material se vende desde la mochila y, en la zona, desde el vehículo. Las cajas no.
func test_sell_materials() -> void:
	await _open_at_bench()
	var market: Market = _session.market
	var place: Place = _session.places[0]
	_session.contracts.money = 0
	check(market.get_total() == 0 and not market.sell_material(2), "nada que vender")
	_session.pack.add(2, 100.0, 0.2)
	_session.cargo.add(2, 200.0, 0.2)
	_session.cargo.add(100, 100.0, 0.0)
	var zone: Vector3 = place.zone.global_position
	zone.y = _session.terrain.service.get_surface_sample(zone).height
	_session.vehicle.reset_to(Vector3(0.0, 1.0, -20.0), 0.0)
	await _wait(5)
	check(market.get_material_price(2) == 12, "lejos, solo la mochila: %d" % market.get_material_price(2))
	_session.vehicle.reset_to(zone, 0.0)
	await _wait(5)
	await _tap("interact")
	await _press_tab(Garage.Tab.SALE)
	check(_session.garage.get_node("%Rows/market") != null and _buttons() == PackedStringArray(["Vender por 36 €"]), "%s" % _buttons())
	await _press_detail(0)
	check(_session.contracts.money == 36 and _session.pack.is_empty(), "cobrado: %d" % _session.contracts.money)
	check(_session.cargo.get_mass(2) == 0.0 and _session.cargo.get_mass(100) == 100.0, "las cajas siguen")
	_session.garage.close()
	var wood: WoodLog = _session.terrain.timber.add_log(Obstacle.Kind.WIDE_FIR, 1.0, 2.0, false,
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), zone + Vector3(1.9, 0.4, 0.0)))
	var before: int = _session.terrain.timber.logs.size()
	var price: int = floori(wood.mass * 0.15)
	check(price > 5 and market.get_wood_price() == price, "la madera de la zona: %d" % market.get_wood_price())
	check(market.sell_wood() and _session.contracts.money == 36 + price, "vendida")
	check(_session.terrain.timber.logs.size() == before - 1, "y desaparece")
	_session.player.place(Vector3(0.0, 1.0, -20.0), 0.0)
	_session.pack.add(2, 100.0, 0.2)
	check(not market.sell_material(2), "lejos del taller no")
	await _finish()


func _find(id: String) -> ToolDefinition:
	for tool: ToolDefinition in _session.tools.toolbox.catalog:
		if tool.tool_id == id:
			return tool
	return null


func _press(id: String) -> void:
	(_session.garage.get_node("%Rows").get_node(id) as Button).pressed.emit()
	await _wait(3)


func _press_tab(tab: Garage.Tab) -> void:
	(_session.garage.get_node("%Tabs").get_child(tab) as Button).pressed.emit()
	await _wait(3)


func _rows() -> PackedStringArray:
	var result := PackedStringArray()
	for row: Node in _session.garage.get_node("%Rows").get_children():
		result.append(row.name)
	return result


func _press_detail(index: int) -> void:
	for item: Node in _session.garage.get_node("%DetailRows").get_children():
		if item is Button:
			if index == 0:
				(item as Button).pressed.emit()
				break
			index -= 1
	await _wait(3)


func _buttons() -> PackedStringArray:
	var result := PackedStringArray()
	for item: Node in _session.garage.get_node("%DetailRows").get_children():
		if item is Button:
			result.append((item as Button).text)
	return result


func _texts() -> PackedStringArray:
	return (_session.hud.get_node("%Actions") as ActionList).get_texts()


func _open_at_bench() -> void:
	_session = SCENE.instantiate()
	_session.saves = SaveGameService.new("user://test_garage")
	tree.root.add_child(_session)
	await _wait(30)
	await _tap("interact")
	var bench: Node3D = _session.places[0].bench
	var front: Vector3 = -bench.global_basis.z
	var point: Vector3 = bench.global_position + front * 1.3
	point.y = _session.terrain.service.get_surface_sample(point).height
	_session.player.place(point, atan2(front.x, front.z))
	await _wait(5)


func _finish() -> void:
	tree.paused = false
	_session.queue_free()
	await _wait(3)


func _tap(action: String) -> void:
	await TerrainFixture.wait_free(tree, _session)
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(3)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await _wait(3)
	await TerrainFixture.wait_free(tree, _session)


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func test_buy_and_mount_upgrades() -> void:
	await _open_at_bench()
	_session.garage.close()
	var setup: VehicleSetup = _session.vehicle.setup
	_session.contracts.money = 1000
	_session.contracts.reputation = 3
	_session.vehicle.reset_to(Vector3(0.0, 0.0, -60.0), 0.0)
	check(not _session.buy_upgrade("containers"), "con el vehículo lejos, no")
	var zone: Vector3 = _session.places[0].zone.global_position
	_session.vehicle.reset_to(zone, 0.0)
	await _wait(30)
	_session.garage.open(_session)
	_session.garage.show_upgrade("containers")
	check(_session.garage.get_node("%Rows").get_child_count() == VehicleSetup.CATALOG.size() + 1, "todas las mejoras y volver")
	check(_session.buy_upgrade("containers") and setup.has("containers") and _session.contracts.money == 700, "comprado y puesto")
	check(is_equal_approx(_session.cargo.capacity_kg, 600.0), "cabe más")
	_session.cargo.add(2, 580.0, 0.1)
	check(not _session.unmount_upgrade("containers"), "con la carga puesta no se quita")
	_session.cargo.remove(2, 300.0)
	check(_session.unmount_upgrade("containers") and setup.owned.has("containers"), "vacío sí, y se guarda")
	_session.vehicle.drivetrain.fuel = 10.0
	check(_session.buy_fuel() and _session.vehicle.drivetrain.fuel > 29.0 and _session.contracts.money < 700, "reposta")
	_session.garage.close()
	await _finish()
