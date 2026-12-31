class_name Toolbox
extends RefCounted
## Herramientas que existen, cuáles son del jugador y en qué hueco de la barra va cada una.

signal changed

const SLOT_COUNT: int = 9

## Todas las que hay, en el orden en que se enseñan en el taller.
var catalog: Array[ToolDefinition] = []
## La herramienta de cada hueco, o null. Siempre mide SLOT_COUNT.
var slots: Array[ToolDefinition] = []

## Lo que puede llevar encima el jugador, en kilos.
var limit_kg: float = INF

var _owned: Dictionary[String, bool] = {}
## Las que están guardadas en el vehículo.
var _stowed: Dictionary[String, bool] = {}


## Al empezar se tienen las de start, ya colocadas. all son las demás que se pueden comprar.
func _init(start: Array[ToolDefinition], all: Array[ToolDefinition] = []) -> void:
	slots = start.duplicate()
	slots.resize(SLOT_COUNT)
	catalog = all.duplicate()
	for tool: ToolDefinition in start:
		if tool != null:
			_owned[tool.tool_id] = true
			if not catalog.has(tool):
				catalog.append(tool)


func owns(tool: ToolDefinition) -> bool:
	return tool != null and _owned.has(tool.tool_id)


## La añade a las del jugador y la pone en el primer hueco libre, si queda alguno.
func add(tool: ToolDefinition) -> bool:
	if not catalog.has(tool) or owns(tool):
		return false
	_owned[tool.tool_id] = true
	if can_stow(tool) and get_carried_kg() > limit_kg:
		_stowed[tool.tool_id] = true
	var free: int = slots.find(null)
	if free >= 0:
		slots[free] = tool
	changed.emit()
	return true


## La pala va siempre encima. Las que no pesan no se guardan.
func can_stow(tool: ToolDefinition) -> bool:
	return tool.weight_kg > 0.0 and tool.action != ToolDefinition.Action.EXTRACT


func is_stowed(tool: ToolDefinition) -> bool:
	return tool != null and _stowed.has(tool.tool_id)


func get_carried_kg() -> float:
	return _sum(false).x


## Kilos y litros de lo que hay en el vehículo.
func get_stowed() -> Vector2:
	return _sum(true)


func _sum(stowed: bool) -> Vector2:
	var total := Vector2.ZERO
	for tool: ToolDefinition in catalog:
		if owns(tool) and is_stowed(tool) == stowed:
			total += Vector2(tool.weight_kg, tool.volume_l)
	return total


## La saca del vehículo y, si pesa demasiado, deja a cambio las más pesadas. Devuelve las que
## se han quedado.
func take(tool: ToolDefinition) -> Array[ToolDefinition]:
	var left: Array[ToolDefinition] = []
	_stowed.erase(tool.tool_id)
	while get_carried_kg() > limit_kg:
		var heaviest: ToolDefinition = null
		for other: ToolDefinition in catalog:
			if other != tool and owns(other) and not is_stowed(other) and can_stow(other) \
					and (heaviest == null or other.weight_kg > heaviest.weight_kg):
				heaviest = other
		if heaviest == null:
			break
		_stowed[heaviest.tool_id] = true
		left.append(heaviest)
	changed.emit()
	return left


func stow(tool: ToolDefinition) -> bool:
	if not owns(tool) or is_stowed(tool) or not can_stow(tool):
		return false
	_stowed[tool.tool_id] = true
	changed.emit()
	return true


## La quita del todo. Si la barra se queda vacía, pone otra de las que quedan. La última que
## se tiene no se puede quitar.
func remove(tool: ToolDefinition) -> bool:
	if not owns(tool) or _owned.size() <= 1:
		return false
	_owned.erase(tool.tool_id)
	_stowed.erase(tool.tool_id)
	var index: int = slots.find(tool)
	if index >= 0:
		slots[index] = null
	if slots.count(null) == SLOT_COUNT:
		for other: ToolDefinition in catalog:
			if owns(other):
				slots[0] = other
				break
	changed.emit()
	return true


## Todas las del catálogo, por ejemplo en las pruebas.
func add_all() -> void:
	for tool: ToolDefinition in catalog:
		add(tool)


## Pone una herramienta en un hueco. Si ya estaba en otro, las dos se cambian el sitio.
func assign(tool: ToolDefinition, index: int) -> bool:
	if not owns(tool) or index < 0 or index >= SLOT_COUNT or slots[index] == tool:
		return false
	var before: int = slots.find(tool)
	if before >= 0:
		slots[before] = slots[index]
	slots[index] = tool
	changed.emit()
	return true


## La quita de la barra; sigue siendo del jugador. La última no se puede quitar.
func unassign(tool: ToolDefinition) -> bool:
	var index: int = slots.find(tool)
	if tool == null or index < 0 or slots.count(null) >= SLOT_COUNT - 1:
		return false
	slots[index] = null
	changed.emit()
	return true


## Herramienta del jugador que hace una acción, aunque no esté en la barra. Null si no la tiene.
func find_owned(action: ToolDefinition.Action) -> ToolDefinition:
	for tool: ToolDefinition in catalog:
		if tool.action == action and owns(tool):
			return tool
	return null


func to_dictionary() -> Dictionary:
	var places := PackedStringArray()
	for tool: ToolDefinition in slots:
		places.append(tool.tool_id if tool != null else "")
	return {"owned": PackedStringArray(_owned.keys()), "slots": places, "stowed": PackedStringArray(_stowed.keys())}


## Una herramienta que ya no exista en el juego no impide cargar: se ignora.
static func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("owned") is PackedStringArray
			and state.get("slots") is PackedStringArray and state["slots"].size() == SLOT_COUNT
			and state.get("stowed", PackedStringArray()) is PackedStringArray):
		return false
	var some: bool = false
	for id: String in state["slots"]:
		if id.is_empty():
			continue
		if not state["owned"].has(id) or state["slots"].count(id) > 1:
			return false
		some = true
	return some


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	_owned.clear()
	_stowed.clear()
	for id: String in state["owned"]:
		if _find(id) != null:
			_owned[id] = true
	for id: String in state.get("stowed", PackedStringArray()):
		if _owned.has(id) and can_stow(_find(id)):
			_stowed[id] = true
	for i: int in SLOT_COUNT:
		slots[i] = _find(state["slots"][i])
	if slots.count(null) == SLOT_COUNT:
		slots[0] = catalog[0]
		_owned[catalog[0].tool_id] = true
	changed.emit()


func _find(id: String) -> ToolDefinition:
	for tool: ToolDefinition in catalog:
		if tool.tool_id == id:
			return tool
	return null
