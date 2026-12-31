class_name GroundAudio
extends AudioModule
## Las ruedas sobre el suelo: rodar, patinar, hundirse, los charcos y la rueda pinchada.

const BUS: StringName = &"Suelo"
const ROLL_DB: float = -10.0
const SLIP_DB: float = -6.0
const PEBBLES_PER_SECOND: float = 5.0

var mix := GroundMix.new()

var _loops: Dictionary[StringName, SoundLoop] = {}
var _flat: SoundLoop
var _on_wood: Array[bool] = [false, false, false, false]
var _sunk: Array[bool] = [false, false, false, false]
var _pebble: float = 1.0
var _sink_wait: float = 0.0


func _prepare() -> void:
	for material: MaterialDefinition in session.terrain.palette.materials + [session.terrain.palette.rock]:
		if material == null:
			continue
		for surface: SurfaceAudio in [material.audio, material.wet_audio]:
			if surface != null:
				_add(surface.roll, ROLL_DB)
				_add(surface.slip, SLIP_DB)
	_add(&"ground_water", -9.0)
	_flat = add_loop(&"vehicle_flat", BUS, -8.0)


func _add(sound: StringName, level_db: float) -> void:
	if sound != &"" and not _loops.has(sound):
		_loops[sound] = add_loop(sound, BUS, level_db)


func get_level(sound: StringName) -> float:
	return _loops[sound].level


func update(delta: float) -> void:
	var vehicle: TestVehicleController = session.vehicle
	var rest_load: float = vehicle.mass * TestVehicleController.GRAVITY / vehicle.wheels.size()
	mix.clear()
	_sink_wait = maxf(_sink_wait - delta, 0.0)
	var flat_wheel: VehicleWheel = null
	for i: int in vehicle.wheels.size():
		var wheel: VehicleWheel = vehicle.wheels[i]
		mix.add_wheel(wheel, rest_load)
		_notice(i, wheel, vehicle)
		if vehicle.condition.is_flat(i) and wheel.grounded:
			flat_wheel = wheel
	for sound: StringName in _loops:
		var level: float = mix.levels.get(sound, 0.0)
		if level > 0.0:
			_loops[sound].position = mix.get_place(sound)
		# Al rodar deprisa suena algo más agudo.
		_loops[sound].follow(minf(level, 1.0), delta, 0.85 + 0.03 * minf(vehicle.linear_velocity.length(), 10.0))
	_throw_pebbles(delta)
	if flat_wheel == null:
		_flat.follow(0.0, delta)
	else:
		_flat.position = flat_wheel.contact_point
		# El bucle da cuatro vueltas por segundo.
		_flat.follow(minf(flat_wheel.ground_speed / 4.0, 1.0), delta, absf(flat_wheel.spin_speed) / TAU / 4.0)


## Lo que suena una vez, al empezar.
func _notice(i: int, wheel: VehicleWheel, vehicle: TestVehicleController) -> void:
	var pressing: bool = wheel.grounded and wheel.on_wood
	if pressing and not _on_wood[i] and wheel.ground_speed > 0.4 and not audio.is_settling():
		board.play(&"tool_plank" if wheel.pressed is Plank else &"tool_stone" if wheel.pressed is Stone else &"ground_over_wood",
				BUS, lerpf(-20.0, -8.0, minf(wheel.ground_speed / 6.0, 1.0)), wheel.contact_point)
	_on_wood[i] = pressing
	var sunk: bool = wheel.surface != null and vehicle.get_rolling_resistance(wheel) > WheelGrip.SINKING_RESISTANCE
	if sunk and not _sunk[i] and _sink_wait <= 0.0 and not audio.is_settling() \
			and GroundMix.get_wetness(wheel.surface.moisture) > 0.5:
		_sink_wait = 1.5
		board.play(&"ground_sink", BUS, -13.0, wheel.contact_point)
	_sunk[i] = sunk


## Patinando sobre grava, las piedras golpean los bajos.
func _throw_pebbles(delta: float) -> void:
	_pebble -= delta * PEBBLES_PER_SECOND * minf(mix.levels.get(&"ground_slip_gravel", 0.0), 1.0)
	if _pebble < 0.0:
		_pebble = 1.0 + SoundBank.vary(0.8)
		board.play(&"ground_pebble", BUS, -16.0 + SoundBank.vary(4.0), session.vehicle.global_position)
