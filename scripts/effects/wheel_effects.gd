class_name WheelEffects
extends Node3D
## Lo que lanzan las ruedas hacia atrás: terrones, barro, grava o agua según el suelo que
## pisan, y polvo si está seco. Más cuanto más patinan y más deprisa se va.

const KINDS: Array[ParticleKind.Kind] = [ParticleKind.Kind.EARTH, ParticleKind.Kind.MUD,
	ParticleKind.Kind.GRAVEL, ParticleKind.Kind.WATER, ParticleKind.Kind.DUST,
	ParticleKind.Kind.SNOW, ParticleKind.Kind.SAND]
const SLIP_START: float = 0.8
const SLIP_FULL: float = 4.0
## Velocidad desde la que rodar ya levanta algo, y con la que levanta lo que más, en m/s.
const ROLL_START: float = 1.0
const ROLL_FULL: float = 8.0
## Parte que levanta una rueda que rueda sin patinar.
const ROLL_SHARE: float = 0.7
const LEAST: float = 0.05
## Un suelo que aguanta más que esto, como el asfalto, no suelta trozos.
const HARD_KPA: float = 600.0
const MIN_SPEED: float = 1.6
const MAX_SPEED: float = 7.5

## Lo que sale ahora de cada rueda, de 0 a 1 por clase. Para las pruebas.
var levels: Array[Dictionary] = []

var _vehicle: TestVehicleController
var _rock: MaterialDefinition
var _emitters: Array[Dictionary] = []


func setup(vehicle: TestVehicleController, rock: MaterialDefinition) -> void:
	_vehicle = vehicle
	_rock = rock
	for i: int in vehicle.wheels.size():
		var own: Dictionary = {}
		for kind: ParticleKind.Kind in KINDS:
			own[kind] = ParticleKind.create(kind)
			add_child(own[kind])
		_emitters.append(own)
		levels.append({})


func update() -> void:
	for i: int in _emitters.size():
		var wheel: VehicleWheel = _vehicle.wheels[i]
		levels[i] = get_levels(wheel, _rock)
		for kind: ParticleKind.Kind in KINDS:
			var emitter: GPUParticles3D = _emitters[i][kind]
			var level: float = levels[i].get(kind, 0.0)
			if level <= LEAST:
				if emitter.emitting:
					emitter.emitting = false
				continue
			_throw(emitter, kind, wheel, level)


func _throw(emitter: GPUParticles3D, kind: ParticleKind.Kind, wheel: VehicleWheel, level: float) -> void:
	# La parte de abajo de la rueda va hacia atrás cuando el vehículo tira hacia delante.
	var back: Vector3 = -wheel.forward * (signf(wheel.spin_speed) if absf(wheel.spin_speed) > 0.1 else 1.0)
	emitter.global_position = wheel.contact_point + back * _vehicle.wheel_radius * 0.6 + Vector3.UP * 0.06
	var speed: float = clampf(absf(wheel.spin_speed) * _vehicle.wheel_radius * 0.75, MIN_SPEED, MAX_SPEED)
	var color: Color = ParticleKind.COLORS[kind]
	if kind == ParticleKind.Kind.EARTH:
		color = wheel.surface.material.get_visible_color(wheel.surface.moisture)
	ParticleKind.aim(emitter, back + Vector3.UP * (0.35 if kind == ParticleKind.Kind.DUST else 0.6),
			speed * (0.4 if kind == ParticleKind.Kind.DUST else 1.0), color)
	emitter.amount_ratio = clampf(level, 0.1, 1.0)
	if not emitter.emitting:
		emitter.emitting = true


static func get_levels(wheel: VehicleWheel, rock: MaterialDefinition) -> Dictionary:
	var result: Dictionary = {}
	if not wheel.grounded or wheel.surface == null or wheel.on_wood:
		return result
	var slip: float = smoothstep(SLIP_START, SLIP_FULL, absf(wheel.slip.y))
	var roll: float = clampf(inverse_lerp(ROLL_START, ROLL_FULL, wheel.ground_speed), 0.0, 1.0) * ROLL_SHARE
	var strength: float = maxf(slip, roll)
	if strength <= 0.0:
		return result
	var kind: int = get_ground_kind(wheel.surface, rock)
	if kind >= 0:
		result[kind] = strength
	# El polvo solo sale de lo seco.
	var dry: float = 1.0 - smoothstep(0.25, 0.55, wheel.surface.moisture)
	if kind not in [ParticleKind.Kind.WATER, ParticleKind.Kind.MUD, ParticleKind.Kind.SNOW]:
		result[ParticleKind.Kind.DUST] = strength * dry
	return result


## Lo que salta de un suelo, o -1 si es roca o asfalto y solo da polvo.
static func get_ground_kind(surface: SurfaceSample, rock: MaterialDefinition) -> int:
	if surface.water_depth > 0.01:
		return ParticleKind.Kind.WATER
	var wetness: float = surface.moisture
	var material: MaterialDefinition = surface.material
	if surface.cover < 0.5 and surface.under_material != null:
		material = surface.under_material
		wetness = surface.under_moisture
	return get_material_kind(material, wetness, rock)


static func get_material_kind(material: MaterialDefinition, moisture: float, rock: MaterialDefinition) -> int:
	if material == null or material == rock or material.bearing_strength_kpa > HARD_KPA:
		return -1
	if material.is_snow:
		return ParticleKind.Kind.SNOW
	if material.moisture_sensitivity < 0.0:
		return ParticleKind.Kind.SAND
	# Solo la tierra se vuelve barro.
	if material.wet_audio == null:
		return ParticleKind.Kind.GRAVEL
	return ParticleKind.Kind.MUD if GroundMix.get_wetness(moisture) > 0.5 else ParticleKind.Kind.EARTH
