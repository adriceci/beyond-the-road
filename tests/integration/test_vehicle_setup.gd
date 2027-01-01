extends TestCase
## Tracción, reductora, combustible, mejoras, presión y gato.

const MUD: float = 0.62

var _world: TerrainWorld
var _vehicle: TestVehicleController


func test_gears_push_differently() -> void:
	var box := Gearbox.new()
	var motor := Drivetrain.new()
	var first: float = motor.get_force_factor(box)
	box.gear = 2
	check(motor.get_force_factor(box) < first, "la tercera empuja menos")
	motor.drive = Drivetrain.Drive.LOW
	box.gear = 0
	check(motor.get_force_factor(box) > first * 1.5, "la reductora empuja más")
	box.shift(1)
	check(box.is_manual() and box.gear == 1, "a mano")
	box.advance(1.0, false, 1.0)
	check(box.gear == 1 and motor.get_force_factor(box) < first, "no reduce sola y se ahoga")
	box.shift(-1)
	box.shift(-1)
	check(not box.is_manual(), "vuelve a cambiar sola")
	check(not motor.cycle_drive(8.0).is_empty() and motor.drive == Drivetrain.Drive.LOW, "en marcha no se quita la reductora")


func test_low_range_is_slow_and_two_wheels_push() -> void:
	await _start()
	_vehicle.throttle = 1.0
	_vehicle.drivetrain.drive = Drivetrain.Drive.LOW
	await TerrainFixture.wait_ticks(tree, 300)
	check(_vehicle.get_forward_speed() < 7.3 and _vehicle.get_forward_speed() > 4.0, "reductora: %.1f m/s" % _vehicle.get_forward_speed())
	_vehicle.reset_to(Vector3(0.0, _vehicle.global_position.y - 0.5, 12.0), 0.0)
	_vehicle.drivetrain.drive = Drivetrain.Drive.REAR
	await TerrainFixture.wait_ticks(tree, 150)
	var shares: PackedFloat32Array = _vehicle.drivetrain.get_shares(_vehicle.wheels)
	check(shares[0] == 0.0 and is_equal_approx(shares[2], 0.5), "solo las de atrás: %s" % shares)
	check(_vehicle.get_forward_speed() > 2.0, "y anda: %.1f" % _vehicle.get_forward_speed())
	await _finish()


## A fondo en 4x4 y en reductora la rueda no gira de más. Si no avanza, al rato patina y se nota.
func test_wheels_only_spin_when_stuck() -> void:
	await _start()
	for drive: Drivetrain.Drive in [Drivetrain.Drive.ALL, Drivetrain.Drive.LOW]:
		_vehicle.reset_to(Vector3(0.0, _vehicle.global_position.y - 0.5, 12.0), 0.0)
		_vehicle.drivetrain.drive = drive
		_vehicle.throttle = 0.0
		await TerrainFixture.wait_ticks(tree, 60)
		_vehicle.throttle = 1.0
		var spin: float = await _get_worst_spin(150)
		check(spin < WheelGrip.SLIP_SPEED, "%s a fondo no patina: %.2f m/s" % [Drivetrain.NAMES[drive], spin])
		check(_vehicle.get_forward_speed() > 4.0, "y arranca con fuerza: %.1f m/s" % _vehicle.get_forward_speed())
	_vehicle.throttle = 0.0
	_vehicle.reset_to(Vector3(0.0, _vehicle.global_position.y - 0.5, 12.0), 0.0)
	_vehicle.axis_lock_linear_x = true
	_vehicle.axis_lock_linear_z = true
	await TerrainFixture.wait_ticks(tree, 60)
	_vehicle.throttle = 1.0
	var stuck: float = await _get_worst_spin(150)
	check(stuck > WheelGrip.SLIP_SPEED, "atascado acaba patinando: %.2f m/s" % stuck)
	await _finish()


func _get_worst_spin(ticks: int) -> float:
	var worst: float = 0.0
	for i: int in ticks:
		await TerrainFixture.wait_ticks(tree, 1)
		for wheel: VehicleWheel in _vehicle.wheels:
			if wheel.grounded:
				worst = maxf(worst, absf(wheel.slip.y))
	return worst


## Con dos ruedas en el aire o sin agarre, el bloqueo manda la fuerza a las otras.
func test_diff_lock_uses_the_wheels_that_grip() -> void:
	var motor := Drivetrain.new()
	var wheels: Array[VehicleWheel] = []
	for i: int in 4:
		wheels.append(VehicleWheel.new())
		wheels[i].grip_n = 3000.0 if i == 3 else 200.0
	check(is_equal_approx(motor.get_shares(wheels)[3], 0.25), "libre: por igual")
	motor.toggle_lock()
	check(motor.get_shares(wheels)[3] >= 0.6 and motor.get_steering_factor() < 1.0, "bloqueado: a la que agarra")
	for wheel: VehicleWheel in wheels:
		wheel.free()


func test_fuel_and_heat() -> void:
	await _start()
	var before: float = _vehicle.drivetrain.fuel
	_vehicle.throttle = 1.0
	await TerrainFixture.wait_ticks(tree, 120)
	check(_vehicle.drivetrain.fuel < before, "gasta")
	_vehicle.drivetrain.fuel = 0.0
	_vehicle.reset_to(Vector3(0.0, _vehicle.global_position.y - 0.5, 0.0), 0.0)
	await TerrainFixture.wait_ticks(tree, 90)
	check(absf(_vehicle.get_forward_speed()) < 0.2, "sin combustible no anda")
	var motor := Drivetrain.new()
	for i: int in 200:
		motor.advance(1.0, 1.0, 1.0, 1.0)
		motor.fuel = 30.0
	check(motor.heat > Drivetrain.HOT and motor.get_force_factor(Gearbox.new()) < 0.9, "a fondo y parado se calienta: %.2f" % motor.heat)
	for i: int in 200:
		motor.advance(0.5, 0.5, 6.0, 1.0)
		motor.fuel = 30.0
	check(motor.heat < 0.9, "conduciendo normal, no: %.2f" % motor.heat)
	await _finish()


func test_soft_tires_sink_less() -> void:
	var ruts: Array[float] = []
	for air: float in [1.0, VehicleSetup.SOFT_AIR]:
		await _start(MUD)
		_vehicle.setup.air = air
		_vehicle.setup.target_air = air
		_vehicle.fit()
		await TerrainFixture.wait_ticks(tree, 30)
		ruts.append(_vehicle.get_contact_pressure_kpa(_vehicle.wheels[0]))
		await _finish()
	check(ruts[1] < ruts[0] * 0.72, "aprietan menos el suelo: %s" % [ruts])


func test_upgrades_change_the_vehicle() -> void:
	await _start()
	var height: float = _vehicle.global_position.y
	var center: float = _vehicle.center_of_mass.y
	var mass: float = _vehicle.mass
	_vehicle.setup.add("lift")
	_vehicle.setup.add("roof_rack")
	await TerrainFixture.wait_ticks(tree, 120)
	check(_vehicle.global_position.y > height + 0.03, "más alto: %.3f" % (_vehicle.global_position.y - height))
	check(_vehicle.center_of_mass.y > center and _vehicle.mass > mass, "con más peso arriba")
	check((_vehicle.animator.find_child("RoofGear") as Node3D).visible, "se ve")
	check(not (_vehicle.animator.find_child("Snorkel") as Node3D).visible, "lo que no se tiene, no")
	_vehicle.setup.add("tires_mud")
	check(not _vehicle.setup.has("tires_mixed") and _vehicle.setup.owned.has("tires_mixed"), "unos neumáticos quitan los otros")
	check(not _vehicle.setup.unmount("tires_mud"), "no se queda sin ruedas")
	var state: Dictionary = _vehicle.setup.to_dictionary()
	check(VehicleSetup.is_valid(state), "se puede guardar")
	check(_vehicle.setup.sell("tires_mud") and _vehicle.setup.has("tires_mixed"), "al venderlos vuelven los de serie")
	_vehicle.setup.restore(state)
	check(_vehicle.setup.has("tires_mud") and _vehicle.setup.has("lift"), "y se recupera")
	var hits: Array[float] = []
	for guard: bool in [false, true]:
		if guard:
			_vehicle.setup.add("bumper")
		_vehicle.condition.engine = 1.0
		_vehicle.condition.crash(Vector3(0, 0, 6))
		hits.append(1.0 - _vehicle.condition.engine)
	check(hits[1] < hits[0] * 0.5, "la defensa protege: %s" % [hits])
	await _finish()


func test_jack_lifts_a_wheel() -> void:
	await _start()
	_vehicle.brake = 1.0
	var wheel: VehicleWheel = _vehicle.wheels[3]
	check(_vehicle.jack.place(wheel, _vehicle), "apoya")
	await TerrainFixture.wait_ticks(tree, 60 * 5)
	check(not wheel.grounded, "la rueda queda en el aire")
	check(_vehicle.linear_velocity.length() < 0.1 and _vehicle.global_basis.y.y > 0.9, "quieto y sin volcar")
	_vehicle.jack.remove()
	await TerrainFixture.wait_ticks(tree, 90)
	check(wheel.grounded, "y vuelve a bajar")
	await _finish()


func _start(moisture: float = -1.0) -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	if moisture >= 0.0:
		generator.lane_moisture = moisture
	_world = await TerrainFixture.spawn_world(tree, generator, 129, 0.25)
	_vehicle = await TerrainFixture.spawn_vehicle(tree, _world, Vector2(0.0, 12.0))


func _finish() -> void:
	await TerrainFixture.free_nodes(tree, [_vehicle, _world])
