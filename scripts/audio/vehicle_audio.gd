class_name VehicleAudio
extends AudioModule
## Motor, suspensión, golpes, averías y cabrestante.

const BUS: StringName = &"Vehiculo"
const HITS: StringName = &"Golpes"
## Explosiones por segundo al ralentí y al máximo, y las que tiene cada bucle.
const IDLE_HZ: float = 28.0
const MAX_HZ: float = 132.0
const LOW_HZ: float = 60.0
const HIGH_HZ: float = 120.0
## Velocidad de compresión desde la que se oye el muelle y la que ya es un golpe fuerte.
const SPRING_SPEED: float = 1.4
const HARD_SPEED: float = 3.5
## Cambio de velocidad de un choque que ya se oye y el del más fuerte, en m/s.
const HIT_SPEED: float = 0.8
const STRONG_HIT_SPEED: float = 6.0
const HIT_GAP_SECONDS: float = 0.12
const CARGO_KG: float = 20.0
## Con el motor peor que esto, falla a ratos.
const FAILING: float = 0.6

var motor := MotorSound.new()

var _vehicle: TestVehicleController
var _idle: SoundLoop
var _low: SoundLoop
var _high: SoundLoop
var _coast: SoundLoop
var _winch: SoundLoop
var _scrape: SoundLoop
var _repair: SoundLoop
var _running: bool = false
var _attached: bool = false
var _flat: Array[bool] = [false, false, false, false]
var _compression: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
var _hit_wait: float = 0.0
var _cargo_wait: float = 0.0
var _cough: float = 0.0


func _prepare() -> void:
	_vehicle = session.vehicle
	_idle = add_loop(&"vehicle_engine_idle", BUS, -18.0)
	_low = add_loop(&"vehicle_engine_low", BUS, -10.0)
	_high = add_loop(&"vehicle_engine_high", BUS, -9.0)
	_coast = add_loop(&"vehicle_engine_coast", BUS, -14.0)
	_winch = add_loop(&"vehicle_winch", BUS, -11.0)
	_scrape = add_loop(&"player_drag", HITS, -8.0)
	_repair = add_loop(&"player_repair", &"Herramientas", -14.0)
	_vehicle.crashed.connect(_on_crashed)


func resync() -> void:
	_running = not session.is_on_foot()
	_attached = session.winch.is_attached()
	motor.reset()
	for i: int in _flat.size():
		_flat[i] = _vehicle.condition.is_flat(i)
		_compression[i] = _vehicle.wheels[i].compression


func update(delta: float) -> void:
	_hit_wait = maxf(_hit_wait - delta, 0.0)
	_cargo_wait = maxf(_cargo_wait - delta, 0.0)
	_update_running()
	_update_engine(delta)
	_update_suspension(delta)
	_update_winch(delta)
	var scraping: bool = not audio.is_settling() and _vehicle.get_contact_count() > 0
	_place(_scrape).follow(minf(_vehicle.linear_velocity.length() / 5.0, 1.0) if scraping else 0.0, delta, 0.7)
	_place(_repair).follow(1.0 if session.repairs.is_working() else 0.0, delta)


func _place(loop: SoundLoop) -> SoundLoop:
	loop.position = _vehicle.global_position
	return loop


## El motor solo está en marcha con alguien al volante.
func _update_running() -> void:
	if _running == session.is_on_foot():
		_running = not _running
		motor.reset()
		board.play(&"vehicle_door", BUS, -14.0, _vehicle.global_position)
		board.play(&"vehicle_engine_start" if _running else &"vehicle_engine_stop", BUS, -13.0,
				_vehicle.global_position)


func _update_engine(delta: float) -> void:
	var speed: float = 0.0
	var slipping: bool = false
	for wheel: VehicleWheel in _vehicle.wheels:
		speed += absf(wheel.spin_speed) * _vehicle.wheel_radius / _vehicle.wheels.size()
		slipping = slipping or (wheel.grounded and absf(wheel.slip.y) > WheelGrip.SLIP_SPEED)
	motor.advance(speed, slipping, delta)
	var effort: float = absf(_vehicle.throttle)
	if _vehicle.throttle * _vehicle.get_forward_speed() < -0.5:
		# Va en contra del movimiento: está frenando.
		effort = 0.0
	var gain: float = audio.get_duck_gain() * _get_health_gain(delta) if _running else 0.0
	if slipping:
		# Manda el sonido del suelo.
		gain *= db_to_linear(-3.0)
	# Al pisar a fondo casi parado también se acelera un poco.
	var turning: float = maxf(motor.rpm, effort * 0.22)
	var hertz: float = lerpf(IDLE_HZ, MAX_HZ, turning)
	var idling: float = 1.0 - smoothstep(0.08, 0.3, turning)
	var fast: float = smoothstep(0.4, 0.85, turning)
	var load_gain: float = 0.35 + 0.65 * effort
	_place(_idle).follow(gain * idling, delta, hertz / IDLE_HZ)
	_place(_low).follow(gain * (1.0 - idling) * (1.0 - fast) * effort * load_gain, delta, hertz / LOW_HZ)
	_place(_high).follow(gain * fast * effort * load_gain, delta, hertz / HIGH_HZ)
	_place(_coast).follow(gain * (1.0 - idling) * (1.0 - effort), delta, hertz / LOW_HZ)


## Un motor averiado pierde explosiones a ratos.
func _get_health_gain(delta: float) -> float:
	var health: float = _vehicle.condition.engine
	_cough -= delta
	if health < FAILING and _cough < -0.1:
		_cough = 0.06 if absf(SoundBank.vary(1.0)) > lerpf(0.55, 0.95, health / FAILING) else 0.0
	return 0.25 if _cough > 0.0 else 1.0


func _update_suspension(delta: float) -> void:
	for i: int in _vehicle.wheels.size():
		var wheel: VehicleWheel = _vehicle.wheels[i]
		var speed: float = (wheel.compression - _compression[i]) / delta
		var arrives: bool = wheel.compression >= _vehicle.suspension_travel - 0.001 \
				and _compression[i] < _vehicle.suspension_travel - 0.001
		_compression[i] = wheel.compression
		if _flat[i] != _vehicle.condition.is_flat(i):
			_flat[i] = not _flat[i]
			if _flat[i]:
				board.play(&"vehicle_puncture", HITS, -4.0, wheel.global_position)
		if audio.is_settling() or _hit_wait > 0.0 or not wheel.grounded:
			continue
		var strength: float = clampf(speed / HARD_SPEED, 0.0, 1.0)
		if arrives and speed > 0.5:
			board.play(&"vehicle_bump", HITS, lerpf(-16.0, -3.0, strength), wheel.global_position)
		elif speed > SPRING_SPEED:
			board.play(&"vehicle_spring", HITS, lerpf(-24.0, -14.0, strength), wheel.global_position)
		else:
			continue
		_hit_wait = HIT_GAP_SECONDS
		if session.cargo.get_total_mass() > CARGO_KG and _cargo_wait <= 0.0:
			_cargo_wait = 0.4
			board.play(&"vehicle_cargo", HITS, lerpf(-20.0, -11.0, strength), _vehicle.global_position)


func _update_winch(delta: float) -> void:
	var winch: Winch = session.winch
	if _attached != winch.is_attached():
		_attached = not _attached
		if not audio.is_settling():
			board.play(&"vehicle_hook", &"Herramientas", -10.0,
					winch.get_anchor_point() if _attached else _vehicle.global_position)
	var strain: float = clampf(winch.tension / Winch.MAX_FORCE_N, 0.0, 1.0)
	_place(_winch).follow(0.6 + 0.4 * strain if winch.reeling else 0.0, delta, 1.05 - 0.25 * strain)


func _on_crashed(change: float) -> void:
	if change < HIT_SPEED or _hit_wait > 0.0 or audio.is_settling():
		return
	_hit_wait = HIT_GAP_SECONDS
	var strength: float = clampf(inverse_lerp(HIT_SPEED, STRONG_HIT_SPEED, change), 0.0, 1.0)
	board.play(_get_hit_sound(), HITS, lerpf(-14.0, 0.0, strength), _vehicle.global_position)
	if strength > 0.5:
		audio.duck()


## Según lo que ha tocado la carrocería.
func _get_hit_sound() -> StringName:
	for body: Node3D in _vehicle.get_colliding_bodies():
		if body is Stone:
			return &"vehicle_hit_rock"
		if body is WoodLog or (body as CollisionObject3D).collision_layer & Place.BUILDING_LAYER != 0:
			return &"vehicle_hit_wood"
	var near: Obstacle = session.terrain.obstacles.find_nearest(
			Vector2(_vehicle.global_position.x, _vehicle.global_position.z), 2.2, true)
	if near == null:
		return &"vehicle_hit_earth"
	return &"vehicle_hit_wood" if near.is_tree() else &"vehicle_hit_rock"
