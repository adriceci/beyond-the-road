class_name ContractBook
extends RefCounted
## Lleva la cuenta de los encargos: cuáles están en curso, cuánto se ha entregado de cada
## uno, cuáles se han hecho y el dinero ganado. Se pueden llevar varios a la vez, en
## cualquier orden, pero no el mismo dos veces.

## Se ha aceptado, entregado, cobrado o gastado algo.
signal changed

enum State { OPEN, ACTIVE, DONE }

## Reputación con la que se llega a cada nivel, y cómo se llama.
const LEVELS: Array[int] = [0, 3, 7, 12, 18]
const LEVEL_NAMES: Array[String] = ["Desconocido", "De confianza", "Experto", "Imprescindible", "Leyenda"]
## Lo que sube al repetir un encargo ya hecho.
const REPEAT_REPUTATION: int = 1

## Menos que esto no cuenta como que falte algo: son restos de redondeo.
const MIN_MISSING_KG: float = 0.01

var contracts: Array[ContractDefinition] = []
## Los que están en curso, en el orden en que se aceptaron.
var active: Array[ContractDefinition] = []
var money: int = 0
var reputation: int = 0

## Lo entregado ya de cada encargo en curso, en kg.
var _delivered: Dictionary[String, float] = {}
var _done: Dictionary[String, bool] = {}


func get_state(contract: ContractDefinition) -> State:
	if active.has(contract):
		return State.ACTIVE
	return State.DONE if is_done(contract) and not contract.repeatable else State.OPEN


## Indica si se ha cobrado alguna vez.
func is_done(contract: ContractDefinition) -> bool:
	return _done.has(contract.contract_id)


func has_finished_any() -> bool:
	return not _done.is_empty()


func get_level() -> int:
	return get_level_for(reputation)


static func get_level_for(points: int) -> int:
	var level: int = 0
	while level + 1 < LEVELS.size() and points >= LEVELS[level + 1]:
		level += 1
	return level


## Lo que falta para el siguiente nivel, o 0 si no hay más.
func get_missing_reputation() -> int:
	var level: int = get_level()
	return LEVELS[level + 1] - reputation if level + 1 < LEVELS.size() else 0


## Los que se ofrecen con la reputación que se tiene, y los que ya se aceptaron.
func get_offered() -> Array[ContractDefinition]:
	return contracts.filter(func(contract: ContractDefinition) -> bool:
		return contract.level <= get_level() or active.has(contract) or is_done(contract))


## Queda alguno que se puede aceptar en ese sitio y no se ha hecho nunca.
func has_new(place_id: String) -> bool:
	for contract: ContractDefinition in get_offered():
		if contract.giver == place_id and get_state(contract) == State.OPEN and not is_done(contract):
			return true
	return false


## Devuelve false si ya está en curso o hecho.
func accept(contract: ContractDefinition) -> bool:
	if get_state(contract) != State.OPEN or contract.level > get_level():
		return false
	active.append(contract)
	changed.emit()
	return true


## Si ya se ha entregado algo no se abandona: se cobra.
func abandon(contract: ContractDefinition) -> bool:
	if not active.has(contract) or get_delivered(contract) > 0.0:
		return false
	active.erase(contract)
	return true


func get_delivered(contract: ContractDefinition) -> float:
	return _delivered.get(contract.contract_id, 0.0)


## Lo que falta por entregar, en kg.
func get_missing(contract: ContractDefinition) -> float:
	var missing: float = contract.required_kg - get_delivered(contract)
	return missing if missing > MIN_MISSING_KG else 0.0


## Lo que se cobraría si se hubieran entregado extra_kg más: la parte que corresponda.
func get_payment(contract: ContractDefinition, extra_kg: float = 0.0) -> int:
	if get_missing(contract) - extra_kg <= MIN_MISSING_KG:
		return contract.reward
	return roundi(contract.reward * (get_delivered(contract) + extra_kg) / contract.required_kg)


## Apunta una entrega. Devuelve false si es más de lo que falta.
func deliver(contract: ContractDefinition, mass: float) -> bool:
	if not active.has(contract) or mass <= 0.0 or mass > get_missing(contract):
		return false
	_delivered[contract.contract_id] = get_delivered(contract) + mass
	changed.emit()
	return true


## Cobra lo entregado y da el encargo por hecho. Devuelve lo cobrado, o -1 si no hay nada
## que cobrar.
func collect(contract: ContractDefinition) -> int:
	if not active.has(contract) or (get_delivered(contract) <= 0.0 and get_missing(contract) > 0.0):
		return -1
	var payment: int = get_payment(contract)
	money += payment
	if get_missing(contract) <= 0.0:
		reputation += mini(REPEAT_REPUTATION, contract.reputation) if is_done(contract) else contract.reputation
	_done[contract.contract_id] = true
	_delivered.erase(contract.contract_id)
	active.erase(contract)
	changed.emit()
	return payment


## Paga con el dinero disponible. Devuelve false sin cambios si no llega.
func spend(amount: int) -> bool:
	if amount < 0 or amount > money:
		return false
	money -= amount
	changed.emit()
	return true


func earn(amount: int) -> void:
	money += maxi(amount, 0)
	changed.emit()


func to_dictionary() -> Dictionary:
	var ids := PackedStringArray()
	for contract: ContractDefinition in active:
		ids.append(contract.contract_id)
	return {
		"active": ids,
		"done": PackedStringArray(_done.keys()),
		"delivered": _delivered.duplicate(),
		"money": money,
		"reputation": reputation,
	}


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	active.clear()
	for id: String in state["active"]:
		active.append(_find(id))
	_delivered.clear()
	for id: String in state["delivered"]:
		_delivered[id] = state["delivered"][id]
	_done.clear()
	for id: String in state["done"]:
		_done[id] = true
	money = state["money"]
	reputation = state["reputation"]


## Comprueba también que los encargos en curso existan y no se repitan, y que solo haya
## entregas de ellos.
func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("active") is PackedStringArray
			and state.get("done") is PackedStringArray and state.get("delivered") is Dictionary
			and state.get("money") is int and state["money"] >= 0
			and state.get("reputation") is int and state["reputation"] >= 0):
		return false
	var ids: PackedStringArray = state["active"]
	for id: String in ids:
		if _find(id) == null or ids.count(id) > 1:
			return false
	for id: Variant in state["delivered"]:
		var mass: Variant = state["delivered"][id]
		if not (id is String and ids.has(id) and mass is float) \
				or not (mass >= 0.0 and mass <= _find(id).required_kg):
			return false
	return true


func _find(id: String) -> ContractDefinition:
	for contract: ContractDefinition in contracts:
		if contract.contract_id == id:
			return contract
	return null
