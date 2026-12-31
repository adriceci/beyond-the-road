class_name Repairs
extends RefCounted
## Reparaciones en el campo, con los repuestos que se llevan. El taller las hace mejores.

enum Kit { TIRE, MECHANIC }

const NAMES: Dictionary[int, String] = {
	Kit.TIRE: "Kit de neumáticos",
	Kit.MECHANIC: "Kit mecánico",
}
const DESCRIPTIONS: Dictionary[int, String] = {
	Kit.TIRE: "Repara una rueda pinchada o desgastada en cualquier sitio. Se gasta al usarlo.",
	Kit.MECHANIC: "Arregla a medias el motor, la transmisión o la suspensión en cualquier sitio. Se gasta al usarlo.",
}
const PRICES: Dictionary[int, int] = {Kit.TIRE: 40, Kit.MECHANIC: 80}
const MAX_KITS: int = 5
const SECONDS: float = 4.0
## Hasta dónde se puede arreglar una parte mecánica sin taller.
const FIELD_HEALTH: float = 0.75

## Los que se llevan de cada tipo. Se empieza con uno de neumáticos.
var kits: PackedInt32Array = [1, 0]
## De 0 a 1 mientras se repara, o negativo.
var progress: float = -1.0

var _condition: VehicleCondition
var _part: VehicleCondition.Part


func _init(condition: VehicleCondition) -> void:
	_condition = condition


## La avería que se repararía ahora: la rueda si hace falta y, si no, la parte que peor está.
## -1 si no hay ninguna.
func find_fault() -> int:
	if _condition.get_severity(VehicleCondition.Part.TIRES) != VehicleCondition.Severity.NONE:
		return VehicleCondition.Part.TIRES
	var worst: int = -1
	for part: int in [VehicleCondition.Part.ENGINE, VehicleCondition.Part.TRANSMISSION, VehicleCondition.Part.SUSPENSION]:
		if _condition.get_severity(part as VehicleCondition.Part) != VehicleCondition.Severity.NONE and (worst < 0
				or _condition.get_health(part as VehicleCondition.Part) < _condition.get_health(worst as VehicleCondition.Part)):
			worst = part
	return worst


static func get_kit(part: int) -> Kit:
	return Kit.TIRE if part == VehicleCondition.Part.TIRES else Kit.MECHANIC


## Motivo por el que no se puede reparar aquí, o una cadena vacía.
func get_problem() -> String:
	var fault: int = find_fault()
	if fault < 0:
		return "El vehículo no necesita reparaciones"
	if kits[get_kit(fault)] <= 0:
		return "No llevas ningún %s. Se compran en el taller" % NAMES[get_kit(fault)].to_lower()
	return ""


func start() -> String:
	var problem: String = get_problem()
	if problem.is_empty():
		_part = find_fault() as VehicleCondition.Part
		progress = 0.0
	return problem


func cancel() -> void:
	progress = -1.0


func is_working() -> bool:
	return progress >= 0.0


## Devuelve lo que se ha reparado al terminar, o una cadena vacía mientras tanto. El repuesto
## se gasta al terminar, no al empezar.
func advance(delta: float) -> String:
	if not is_working():
		return ""
	progress += delta / SECONDS
	if progress < 1.0:
		return ""
	progress = -1.0
	kits[get_kit(_part)] -= 1
	if _part == VehicleCondition.Part.TIRES:
		_condition.tires[_condition.get_worst_tire()] = 1.0
		return "Rueda reparada"
	_condition.set_health(_part, maxf(_condition.get_health(_part), FIELD_HEALTH))
	return "%s: arreglo provisional" % VehicleCondition.NAMES[_part]


func add(kit: Kit) -> bool:
	if kits[kit] >= MAX_KITS:
		return false
	kits[kit] += 1
	return true


static func is_valid(state: Variant) -> bool:
	return state is PackedInt32Array and state.size() == Kit.size() \
			and Array(state).all(func(count: int) -> bool: return count >= 0 and count <= MAX_KITS)
