class_name VehicleDirt
extends Node
## Barro que se pega al vehículo al rodar y que la lluvia y los charcos se llevan.

const SHADER: Shader = preload("res://resources/materials/vehicle_dirt.gdshader")
const PARTS: Array[String] = ["Chassis", "DoorLeft", "DoorRight", "Tailgate", "BullBar"]
const MUD_MOISTURE: float = 0.5
## Metros de barro hasta estar cubierto del todo; con las ruedas patinando salpica más.
const FULL_M: float = 220.0
## Lo que se lleva la lluvia más fuerte por segundo: una tormenta lo limpia en un minuto y una
## lluvia normal, en menos de dos.
const RAIN_WASH: float = 0.018
## Parte del barro que no llega a pegarse mientras llueve, porque va cayendo.
const RAIN_RINSE: float = 0.9
const WATER_WASH: float = 0.02

@export var vehicle: TestVehicleController

## De 0, limpio, a 1.
var amount: float = 0.0:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		_material.set_shader_parameter("amount", amount)
## Lluvia que cae, de 0 a 1.
var rain: float = 0.0

var _material := ShaderMaterial.new()


func _init() -> void:
	_material.shader = SHADER


func _ready() -> void:
	rebuild.call_deferred()


func rebuild() -> void:
	for part: String in PARTS:
		var view := vehicle.animator.find_child(part, true, false) as GeometryInstance3D
		if view != null:
			view.material_overlay = _material
	for wheel: VehicleWheel in vehicle.wheels:
		for view: Node in wheel.visual.find_children("*", "MeshInstance3D", true, false):
			(view as GeometryInstance3D).material_overlay = _material


func _physics_process(delta: float) -> void:
	var change: float = -RAIN_WASH * rain * delta
	for wheel: VehicleWheel in vehicle.wheels:
		if not wheel.grounded or wheel.surface == null or wheel.ground_speed + absf(wheel.slip.y) < 0.3:
			continue
		var share: float = delta / vehicle.wheels.size()
		if wheel.surface.water_depth > 0.03:
			change -= WATER_WASH * share
		elif wheel.surface.moisture > MUD_MOISTURE and wheel.surface.material.moisture_sensitivity > 0.4:
			change += (wheel.ground_speed + absf(wheel.slip.y)) / FULL_M * share * (1.0 - RAIN_RINSE * smoothstep(0.0, 0.5, rain))
	if not is_zero_approx(change):
		amount += change
