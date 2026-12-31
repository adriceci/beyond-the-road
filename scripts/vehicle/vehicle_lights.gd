class_name VehicleLights
extends Node3D
## Faros y pilotos. La luz sale de las marcas del modelo.

const RANGE_M: float = 38.0
const ANGLE: float = 32.0
const ENERGY: float = 9.0
const COLOR := Color(1.0, 0.93, 0.78)

@export var vehicle: TestVehicleController

var is_on: bool = false:
	set(value):
		is_on = value
		for lamp: SpotLight3D in _lamps:
			lamp.visible = value

var _lamps: Array[SpotLight3D] = []
var _braking: bool = false


func _ready() -> void:
	rebuild.call_deferred()
	vehicle.replacing.connect(_remove_lamps)


## Vuelve a colgar los faros del modelo, que puede haber cambiado.
func rebuild() -> void:
	_remove_lamps()
	for side: String in ["Left", "Right"]:
		var mark: Node3D = vehicle.animator.find_child("Headlight%s" % side, true, false)
		if mark == null:
			continue
		var lamp := SpotLight3D.new()
		lamp.spot_range = RANGE_M
		lamp.spot_angle = ANGLE
		lamp.spot_attenuation = 0.8
		lamp.light_energy = ENERGY
		lamp.light_color = COLOR
		lamp.shadow_enabled = side == "Left"
		mark.add_child(lamp)
		lamp.position = Vector3(0.0, 0.0, -0.06)
		lamp.rotation.x = -0.09
		_lamps.append(lamp)
	is_on = is_on
	_show_glass()


func _remove_lamps() -> void:
	for lamp: SpotLight3D in _lamps:
		lamp.queue_free()
	_lamps.clear()


func _process(_delta: float) -> void:
	var braking: bool = vehicle.brake_held and vehicle.drivetrain.running
	if braking != _braking:
		_braking = braking
		_show_glass()


func toggle() -> void:
	is_on = not is_on
	_show_glass()


## Los cristales de los faros y de los pilotos brillan aunque sea de día.
func _show_glass() -> void:
	var body: MeshInstance3D = vehicle.animator.find_child("Chassis", true, false)
	if body == null:
		return
	for i: int in body.mesh.get_surface_count():
		var material := body.mesh.surface_get_material(i) as StandardMaterial3D
		if material == null or not (material.resource_name in ["Headlight", "TailLight"]):
			continue
		var tail: bool = material.resource_name == "TailLight"
		var power: float = (3.0 if _braking else 0.8 if is_on else 0.0) if tail else (4.0 if is_on else 0.0)
		var lit: StandardMaterial3D = material.duplicate()
		lit.emission_enabled = power > 0.0
		lit.emission = Color(1.0, 0.08, 0.04) if tail else COLOR
		lit.emission_energy_multiplier = power
		body.set_surface_override_material(i, lit)
