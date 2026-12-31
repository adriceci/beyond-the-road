class_name ContractStep
extends RefCounted
## Un punto de la lista de un encargo: qué hay que hacer, si ya está y cuánto falta. Se
## calcula a partir del estado del juego; no se guarda.

var text: String
var done: bool
## Cantidad o distancia que acompaña al texto, o vacío.
var amount: String


func _init(new_text: String, is_done: bool, new_amount: String = "") -> void:
	text = new_text
	done = is_done
	amount = new_amount


static func list(contract: ContractDefinition, session: SpikeSession) -> Array[ContractStep]:
	var steps: Array[ContractStep] = []
	var accepted: bool = session.contracts.active.has(contract)
	var target: Place = session.find_place(contract.destination)
	var point: Vector3 = session.vehicle.global_position
	if contract.provided and not accepted:
		# Lo que hace falta para poder aceptarlo.
		var origin: Place = session.get_near_board()
		if origin != null:
			steps.append(ContractStep.new("Dejar el vehículo en la zona marcada", origin.is_in_zone(point)))
		steps.append(ContractStep.new("Tener sitio para %.0f kg" % contract.required_kg,
				session.cargo.can_fit(contract.material_id, contract.required_kg),
				"%.0f kg libres" % session.cargo.get_room(contract.material_id)))
	elif contract.required_kg > 0.0:
		var brought: float = session.contracts.get_delivered(contract) + session.get_deliverable(contract)
		var goods: String = "las cajas" if contract.provided else "troncos" if contract.wood \
				else session.get_material_name(contract.material_id)
		if not contract.origin.is_empty():
			goods += " sacada de %s" % contract.origin if not contract.origin.begins_with("el ") else " sacada d%s" % contract.origin
		steps.append(ContractStep.new("Dejar troncos en la zona marcada" if contract.wood else "Cargar %s en el vehículo" % goods,
				contract.required_kg - brought <= ContractBook.MIN_MISSING_KG,
				"%.0f / %.0f kg" % [brought, contract.required_kg]))
	if contract.is_road_work():
		steps.append(ContractStep.new("Dejar firme el tramo", session.is_road_ready(contract), "%d / %d %%" % [
			roundi(session.get_road_share(contract) * 100.0), roundi(contract.required_share * 100.0)]))
	if contract.is_rescue():
		var car: StrandedCar = session.terrain.cars.get(contract.contract_id)
		steps.append(ContractStep.new("Sacar el coche a suelo firme con el cabrestante", session.is_car_out(contract) and accepted,
				"%.0f / %.0f m" % [minf(car.get_moved(), contract.pull_out_m) if car != null else 0.0, contract.pull_out_m]))
	if contract.is_clearing():
		var logs: int = SiteWork.get_logs_in_way(contract, session.terrain).size()
		steps.append(ContractStep.new("Dejar el camino sin troncos", accepted and logs == 0,
				"quedan %d" % logs if accepted and logs > 0 else ""))
	if contract.is_fencing():
		var broken: int = SiteWork.get_broken_fences(contract, session.terrain).size()
		steps.append(ContractStep.new("Reponer la valla. Cada %.0f kg de tronco dan para un tramo" % SiteWork.FENCE_KG,
				accepted and broken == 0, "quedan %d" % broken if accepted and broken > 0 else ""))
	if target == null:
		return steps
	steps.append(ContractStep.new("Llevar el vehículo hasta %s" % target.display_name,
			accepted and target.is_in_zone(point), "%.0f m" % _get_distance(target, point) if accepted else ""))
	if contract.required_kg > 0.0:
		steps.append(ContractStep.new("Entregar en su tablón", false, "%.0f / %.0f kg" % [
			session.contracts.get_delivered(contract), contract.required_kg]))
	else:
		steps.append(ContractStep.new("Dar parte en su tablón", false))
	return steps


## De 0 a 1: lo entregado o, si no hay que entregar nada, lo arreglado
## del camino o lo recorrido hasta el destino.
static func get_progress(contract: ContractDefinition, session: SpikeSession) -> float:
	if contract.required_kg > 0.0:
		return session.contracts.get_delivered(contract) / contract.required_kg
	if contract.is_rescue():
		var car: StrandedCar = session.terrain.cars.get(contract.contract_id)
		return clampf(car.get_moved() / contract.pull_out_m, 0.0, 1.0) if car != null else 0.0
	if contract.is_road_work():
		return minf(session.get_road_share(contract) / contract.required_share, 1.0)
	if contract.is_clearing():
		return 1.0 / (1.0 + SiteWork.get_logs_in_way(contract, session.terrain).size())
	if contract.is_fencing():
		var broken: int = SiteWork.get_broken_fences(contract, session.terrain).size()
		return clampf(1.0 - float(broken) / contract.fences_to_mend, 0.0, 1.0)
	var target: Place = session.find_place(contract.destination)
	if target == null or target.is_in_zone(session.vehicle.global_position):
		return 1.0
	var whole: float = maxf(_get_distance(target, session.vehicle_spawn.global_position), 1.0)
	return clampf(1.0 - _get_distance(target, session.vehicle.global_position) / whole, 0.0, 1.0)


static func _get_distance(place: Place, point: Vector3) -> float:
	var to: Vector3 = place.zone.global_position
	return Vector2(to.x, to.z).distance_to(Vector2(point.x, point.z))
