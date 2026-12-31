class_name Fleet
extends RefCounted
## Los vehículos que se tienen. Se conduce uno; los demás esperan en el taller, cada uno con
## sus averías, sus golpes y su combustible. Las mejoras son del jugador y sirven para todos.

const FIRST: String = "compact"
const FOLDER: String = "res://resources/vehicles/%s.tres"
const IDS: Array[String] = ["compact", "utility", "truck", "expedition", "recovery"]

var current: String = FIRST
## Estado de los que esperan.
var parked: Dictionary[String, Dictionary] = {}


static func find(id: String) -> VehicleDefinition:
	return load(FOLDER % id) if IDS.has(id) else null


func owns(id: String) -> bool:
	return id == current or parked.has(id)


func add(id: String) -> void:
	var motor := Drivetrain.new()
	motor.tank = find(id).tank
	motor.fuel = motor.tank
	parked[id] = {"condition": VehicleCondition.new().to_dictionary(), "body": BodyDents.new().to_dictionary(),
		"drivetrain": motor.to_dictionary()}


## Guarda el que se conduce y saca otro.
func swap(id: String, vehicle: TestVehicleController) -> bool:
	if not parked.has(id):
		return false
	var next: Dictionary = parked[id]
	parked.erase(id)
	parked[current] = {"condition": vehicle.condition.to_dictionary(), "body": vehicle.dents.to_dictionary(),
		"drivetrain": vehicle.drivetrain.to_dictionary()}
	current = id
	vehicle.use(find(id))
	vehicle.condition.restore(next["condition"])
	vehicle.dents.restore(next["body"])
	vehicle.drivetrain.restore(next["drivetrain"])
	return true


func to_dictionary() -> Dictionary:
	return {"current": current, "parked": parked.duplicate(true)}


static func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("current") is String and IDS.has(state["current"]) and state.get("parked") is Dictionary):
		return false
	for id: Variant in state["parked"]:
		var one: Variant = state["parked"][id]
		if not (id is String and IDS.has(id) and id != state["current"] and one is Dictionary
				and VehicleCondition.is_valid(one.get("condition")) and BodyDents.is_valid(one.get("body"))
				and Drivetrain.is_valid(one.get("drivetrain"))):
			return false
	return true


func restore(state: Dictionary, vehicle: TestVehicleController) -> void:
	current = state["current"]
	parked.assign(state["parked"].duplicate(true))
	vehicle.use(find(current))
