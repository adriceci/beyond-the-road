extends TestCase
## Fase F: cómo se daña y se repara el vehículo, sin escena.


func test_soft_bumps_do_nothing() -> void:
	var condition := VehicleCondition.new()
	condition.bump(0, VehicleCondition.HARD_LOAD, true, 10.0)
	condition.crash(Vector3(0.0, 0.0, VehicleCondition.CRASH_SPEED))
	condition.spin(VehicleCondition.SPIN_SPEED, 100.0)
	for part: int in VehicleCondition.Part.values():
		check(condition.get_health(part) == 1.0 and condition.get_price(part) == 0, "parte %d intacta" % part)


func test_each_source_hurts_its_part() -> void:
	var condition := VehicleCondition.new()
	condition.crash(Vector3(1.0, 0.0, 6.0))
	check(condition.engine < 1.0 and condition.transmission == 1.0, "de frente, el motor")
	condition.crash(Vector3(1.0, 0.0, -6.0))
	check(condition.transmission < 1.0, "por detrás, la transmisión")
	condition.crash(Vector3(6.0, 0.0, 1.0))
	check(condition.suspension < 1.0, "de lado, la suspensión")
	condition.bump(2, 8.0, false, 0.1)
	check(condition.tires[2] == 1.0, "un bache sin piedra no pincha")
	condition.bump(2, 8.0, true, 0.1)
	check(condition.tires[2] < 1.0 and condition.tires[0] == 1.0, "una piedra desgasta esa rueda")


func test_warnings_come_once() -> void:
	var condition := VehicleCondition.new()
	var texts: Array[String] = []
	condition.fault_appeared.connect(func(text: String) -> void: texts.append(text))
	for i: int in 200:
		condition.bump(1, 8.0, true, 0.01)
	check(texts.has("Neumático desgastado") and texts.has("Rueda pinchada"), "%s" % [texts])
	check(texts.size() == texts.filter(func(text: String) -> bool: return texts.count(text) == 1).size(), "sin repetir: %s" % [texts])
	check(condition.is_flat(1), "pinchada")


func test_field_repairs() -> void:
	var condition := VehicleCondition.new()
	var repairs := Repairs.new(condition)
	check(not repairs.start().is_empty(), "sin averías no se gasta nada")
	condition.tires[3] = 0.0
	condition.engine = 0.2
	check(repairs.start().is_empty(), "hay un kit de neumáticos")
	repairs.advance(1.0)
	repairs.cancel()
	check(repairs.kits[0] == 1 and condition.is_flat(3), "a medias no se gasta")
	repairs.start()
	check(repairs.advance(Repairs.SECONDS) == "Rueda reparada", "terminada")
	check(condition.tires[3] == 1.0 and repairs.kits[0] == 0, "y gastado")
	check(repairs.start().contains("kit mecánico"), "el motor pide el otro")
	repairs.add(Repairs.Kit.MECHANIC)
	repairs.start()
	repairs.advance(Repairs.SECONDS)
	check(condition.engine == Repairs.FIELD_HEALTH, "arreglo provisional")
	check(condition.get_price(VehicleCondition.Part.ENGINE) > 0, "el taller aún tiene algo que hacer")


func test_invalid_states() -> void:
	var state: Dictionary = VehicleCondition.new().to_dictionary()
	check(VehicleCondition.is_valid(state), "nuevo")
	for change: Array in [["engine", 1.5], ["engine", null], ["suspension", -0.1], ["tires", PackedFloat32Array([1.0])]]:
		var bad: Dictionary = state.duplicate()
		bad[change[0]] = change[1]
		check(not VehicleCondition.is_valid(bad), "%s" % [change])
	check(not Repairs.is_valid(PackedInt32Array([1])) and not Repairs.is_valid(PackedInt32Array([1, 99])), "repuestos")
