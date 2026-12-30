class_name ContractBook
extends RefCounted
## Lleva la cuenta de los encargos: cuál está en curso y cuáles se han hecho. Van en orden
## y de uno en uno.

enum State { LOCKED, OPEN, ACTIVE, DONE }

var contracts: Array[ContractDefinition] = []
## El que está en curso, o null.
var active: ContractDefinition

var _done: Dictionary[String, bool] = {}


func get_state(contract: ContractDefinition) -> State:
	if contract == active:
		return State.ACTIVE
	if _done.has(contract.contract_id):
		return State.DONE
	return State.OPEN if active == null and contract.available and contract == _get_next() \
			else State.LOCKED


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
	return true


func abandon() -> bool:
	if active == null:
		return false
	active = null
	return true


## Da por hecho el encargo en curso. Que se haya cumplido lo comprueba la sesión.
func complete() -> bool:
	if active == null:
		return false
	_done[active.contract_id] = true
	active = null
	return true


func to_dictionary() -> Dictionary:
	return {
		"active": active.contract_id if active != null else "",
		"done": PackedStringArray(_done.keys()),
	}


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	active = _find(state["active"])
	_done.clear()
	for id: String in state["done"]:
		_done[id] = true


## Comprueba también que no haya un encargo en curso que ya no exista.
func is_valid(state: Variant) -> bool:
	return state is Dictionary and state.get("active") is String and state.get("done") is PackedStringArray \
			and (state["active"] == "" or _find(state["active"]) != null)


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
