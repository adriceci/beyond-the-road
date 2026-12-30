class_name ContractBook
extends RefCounted
## Lleva la cuenta de los encargos: cuál está en curso, cuánto se ha entregado, cuáles se
## han hecho y el dinero ganado. Van en orden y de uno en uno.

enum State { LOCKED, OPEN, ACTIVE, DONE }

## Menos que esto no cuenta como que falte algo: son restos de redondeo.
const MIN_MISSING_KG: float = 0.01

var contracts: Array[ContractDefinition] = []
## El que está en curso, o null.
var active: ContractDefinition
## Lo entregado ya del encargo en curso, en kg.
var delivered_kg: float = 0.0
var money: int = 0

var _done: Dictionary[String, bool] = {}


func get_state(contract: ContractDefinition) -> State:
	if contract == active:
		return State.ACTIVE
	var next: ContractDefinition = _get_next()
	if active == null and (contract == next or (next == null and contract.repeatable)):
		return State.OPEN
	return State.DONE if is_done(contract) else State.LOCKED


## Indica si se ha cobrado alguna vez.
func is_done(contract: ContractDefinition) -> bool:
	return _done.has(contract.contract_id)


## El que se puede aceptar ahora, o null.
func get_open() -> ContractDefinition:
	for contract: ContractDefinition in contracts:
		if get_state(contract) == State.OPEN:
			return contract
	return null


## Devuelve false si no es su turno o ya hay otro en curso.
func accept(contract: ContractDefinition) -> bool:
	if contract == null or get_state(contract) != State.OPEN:
		return false
	active = contract
	delivered_kg = 0.0
	return true


## Si ya se ha entregado algo no se abandona: se cobra.
func abandon() -> bool:
	if active == null or delivered_kg > 0.0:
		return false
	active = null
	return true


## Lo que falta por entregar, en kg.
func get_missing() -> float:
	if active == null:
		return 0.0
	var missing: float = active.required_kg - delivered_kg
	return missing if missing > MIN_MISSING_KG else 0.0


## Lo que se cobraría si se hubieran entregado extra_kg más: la parte que corresponda.
func get_payment(extra_kg: float = 0.0) -> int:
	if active == null:
		return 0
	if extra_kg >= get_missing():
		return active.reward
	return roundi(active.reward * (delivered_kg + extra_kg) / active.required_kg)


## Apunta una entrega. Devuelve false si es más de lo que falta.
func deliver(mass: float) -> bool:
	if active == null or mass <= 0.0 or mass > get_missing():
		return false
	delivered_kg += mass
	return true


## Cobra lo entregado y da el encargo por hecho. Devuelve lo cobrado, o -1 si no hay nada
## que cobrar.
func collect() -> int:
	if active == null or (delivered_kg <= 0.0 and get_missing() > 0.0):
		return -1
	var payment: int = get_payment()
	money += payment
	_done[active.contract_id] = true
	active = null
	delivered_kg = 0.0
	return payment


func to_dictionary() -> Dictionary:
	return {
		"active": active.contract_id if active != null else "",
		"done": PackedStringArray(_done.keys()),
		"delivered_kg": delivered_kg,
		"money": money,
	}


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	active = _find(state["active"])
	delivered_kg = state["delivered_kg"]
	money = state["money"]
	_done.clear()
	for id: String in state["done"]:
		_done[id] = true


## Comprueba también que no haya un encargo en curso que ya no exista.
func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("active") is String and state.get("done") is PackedStringArray
			and state.get("delivered_kg") is float and state.get("money") is int):
		return false
	var contract: ContractDefinition = _find(state["active"])
	var limit: float = contract.required_kg if contract != null else 0.0
	return (contract != null or state["active"] == "") and state["money"] >= 0 \
			and state["delivered_kg"] >= 0.0 and state["delivered_kg"] <= limit


func _get_next() -> ContractDefinition:
	for contract: ContractDefinition in contracts:
		if not _done.has(contract.contract_id):
			return contract
	return null


func _find(id: String) -> ContractDefinition:
	for contract: ContractDefinition in contracts:
		if contract.contract_id == id:
			return contract
	return null
