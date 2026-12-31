class_name Market
extends RefCounted
## Lo que el taller compra: herramientas, repuestos, material suelto y troncos cortados. Las
## cajas de los encargos no se venden, y las herramientas del principio tampoco.

## Parte del precio de compra que se recupera.
const RESALE: float = 0.5
const PRICE_STEP: int = 5
## Euros por cada 100 kg. Poco: el dinero de verdad está en los encargos.
const EURO_PER_100_KG: Dictionary[int, float] = {1: 3.0, 2: 12.0, 4: 8.0, 5: 20.0}
## Estos se compran siempre; los demás solo salen en la lista si se lleva alguno.
const ALWAYS: Array[int] = [1, 2]
const WOOD_EURO_PER_100_KG: float = 15.0

var _session: SpikeSession


func _init(session: SpikeSession) -> void:
	_session = session


static func get_resale(price: int) -> int:
	return floori(price * RESALE / PRICE_STEP) * PRICE_STEP


## Motivo por el que no se puede vender una herramienta, o una cadena vacía.
func get_tool_problem(tool: ToolDefinition) -> String:
	if tool.price <= 0:
		return "Esta herramienta no se vende: hace falta para salir adelante."
	if tool.action == ToolDefinition.Action.PLANKS and _session.terrain.planks.get_left() < Planks.COUNT:
		return "Recoge antes las planchas que has dejado puestas."
	return ""


func sell_tool(tool: ToolDefinition) -> bool:
	if not _is_open() or not _session.tools.toolbox.owns(tool) or not get_tool_problem(tool).is_empty():
		return false
	if tool.action == ToolDefinition.Action.WINCH:
		_session.winch.release()
	_session.tools.toolbox.remove(tool)
	_session.contracts.earn(get_resale(tool.price))
	return true


func sell_kit(kit: Repairs.Kit) -> bool:
	if not _is_open() or _session.repairs.kits[kit] <= 0:
		return false
	_session.repairs.kits[kit] -= 1
	_session.contracts.earn(get_resale(Repairs.PRICES[kit]))
	return true


## Materiales que se compran, en su orden.
func get_materials() -> Array[int]:
	return EURO_PER_100_KG.keys().filter(func(id: int) -> bool: return id in ALWAYS or get_stock(id) > 0.0)


## Lo que hay para vender de un material: en la mochila, en la pala y en el vehículo si está
## en la zona de la cabaña.
func get_stock(material_id: int) -> float:
	var total: float = 0.0
	for source: MaterialInventory in _get_sources():
		total += source.get_mass(material_id)
	return total


## De dónde ha salido, para la lista del taller. Vacío si no se sabe.
func get_origin_text(material_id: int) -> String:
	var names := PackedStringArray()
	for source: MaterialInventory in _get_sources():
		for origin: String in source.get_origins(material_id):
			if not names.has(origin):
				names.append(origin)
	return "" if names.is_empty() else ", de %s" % " y ".join(names)


## Lo que se paga por todo lo que hay. Se redondea hacia abajo.
func get_material_price(material_id: int) -> int:
	return floori(get_stock(material_id) * EURO_PER_100_KG[material_id] / 100.0 + 0.001)


func sell_material(material_id: int) -> bool:
	var price: int = get_material_price(material_id)
	if not _is_open() or price <= 0:
		return false
	for source: MaterialInventory in _get_sources():
		var mass: float = source.get_mass(material_id)
		if mass > 0.0:
			source.remove(material_id, mass)
	_session.contracts.earn(price)
	return true


## Troncos sueltos dentro de la zona marcada. El que se lleva a rastras o enganchado, no.
func get_logs() -> Array[WoodLog]:
	var result: Array[WoodLog] = []
	var place: Place = _session.get_near_bench()
	if place == null or _session.terrain.timber == null:
		return result
	for wood: WoodLog in _session.terrain.timber.logs:
		if not wood.held and not wood.stuck and place.is_in_zone(wood.global_position):
			result.append(wood)
	return result


func get_wood_mass() -> float:
	var total: float = 0.0
	for wood: WoodLog in get_logs():
		total += wood.mass
	return total


func get_wood_price() -> int:
	return floori(get_wood_mass() * WOOD_EURO_PER_100_KG / 100.0)


func sell_wood() -> bool:
	var price: int = get_wood_price()
	if not _is_open() or price <= 0:
		return false
	_session.winch.release()
	for wood: WoodLog in get_logs():
		_session.terrain.timber.remove_log(wood)
	_session.contracts.earn(price)
	return true


## Lo que se sacaría por todo el material y la madera.
func get_total() -> int:
	var total: int = get_wood_price()
	for id: int in get_materials():
		total += get_material_price(id)
	return total


func _is_open() -> bool:
	return _session.get_near_bench() != null


func _get_sources() -> Array[MaterialInventory]:
	var result: Array[MaterialInventory] = [_session.pack, _session.shovel]
	if _session.is_vehicle_at_garage():
		result.append(_session.cargo)
	return result
