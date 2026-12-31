class_name WorkMarks
extends Node
## Señala sobre el terreno dónde se cumplen los encargos en curso: el tramo por arreglar y la
## zona en la que hay que dejar el vehículo. Mira a la sesión, que es su padre, y no cambia nada.

const LOOK_SECONDS: float = 0.25
const NORMAL := Color.WHITE
## Más que 1 para que la zona de destino se vea también a la sombra.
const WANTED := Color(1.5, 0.95, 0.2)
const REACHED := Color(0.65, 1.25, 0.5)

var marks: Dictionary[String, RoadMark] = {}

var _wait: float = 0.0

@onready var _session: SpikeSession = get_parent()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and _session.is_node_ready():
		_wait = LOOK_SECONDS
		refresh()


func refresh() -> void:
	var active: Array[ContractDefinition] = _session.contracts.active
	for id: String in marks.keys():
		if not active.any(func(contract: ContractDefinition) -> bool: return contract.contract_id == id):
			marks[id].queue_free()
			marks.erase(id)
	for contract: ContractDefinition in active:
		if contract.is_road_work():
			if not marks.has(contract.contract_id):
				marks[contract.contract_id] = RoadMark.new(_session.get_road_check(contract))
				add_child(marks[contract.contract_id])
			_session.get_road_share(contract)
			marks[contract.contract_id].update()
	for place: Place in _session.places:
		place.zone.modulate = NORMAL if _session.get_active_for(place).is_empty() \
				else REACHED if place.is_in_zone(_session.vehicle.global_position) else WANTED
