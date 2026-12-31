class_name MaterialInventory
extends RefCounted
## Material almacenado en un contenedor: mochila, caja del vehículo, etc.
## Solo guarda cantidades; las reglas de traspaso están en MaterialService.

signal changed

const MIN_MASS_KG: float = 1e-6

## Identificador estable; se usa al guardar la partida.
var inventory_id: String
var capacity_kg: float
## Sitio que hay, en metros cúbicos. Lo suelto ocupa lo que diga su densidad.
var capacity_m3: float = INF

## Masa seca en kg y humedad media (0 a 1) por material_id.
var _mass: Dictionary[int, float] = {}
var _moisture: Dictionary[int, float] = {}
## De dónde sale lo que se lleva: kilos por sitio, para cada material.
var _origins: Dictionary[int, Dictionary] = {}
var _palette: MaterialPalette


func _init(id: String, capacity: float) -> void:
	inventory_id = id
	capacity_kg = capacity


## Limita también el volumen. Hace falta la paleta para saber lo que ocupa cada material.
func limit_volume(capacity: float, palette: MaterialPalette) -> void:
	capacity_m3 = capacity
	_palette = palette


func get_volume() -> float:
	var total: float = 0.0
	for id: int in _mass:
		total += _mass[id] / _get_density(id)
	return total


## Kilos de ese material que aún caben, por peso y por sitio.
func get_room(material_id: int) -> float:
	var room: float = get_free_capacity()
	if is_finite(capacity_m3):
		room = minf(room, maxf(capacity_m3 - get_volume(), 0.0) * _get_density(material_id))
	return room


func can_fit(material_id: int, mass: float) -> bool:
	return can_add(mass) and mass <= get_room(material_id) + 1e-6


func _get_density(material_id: int) -> float:
	var definition: MaterialDefinition = _palette.find(material_id) if _palette != null else null
	return definition.loose_density if definition != null else 1200.0


## Kilos de un material por el sitio del que salieron. Lo que no se sabe no aparece.
func get_origins(material_id: int) -> Dictionary:
	return _origins.get(material_id, {})


## Kilos de ese material que salieron de un sitio.
func get_mass_from(material_id: int, origin: String) -> float:
	return get_origins(material_id).get(origin, 0.0)


## El sitio del que ha salido la mayor parte, o una cadena vacía.
func get_main_origin(material_id: int) -> String:
	var best: String = ""
	var origins: Dictionary = get_origins(material_id)
	for origin: String in origins:
		if best.is_empty() or origins[origin] > origins[best]:
			best = origin
	return best if get_mass_from(material_id, best) >= get_mass(material_id) * 0.5 else ""


func get_mass(material_id: int) -> float:
	return _mass.get(material_id, 0.0)


func get_moisture(material_id: int) -> float:
	return _moisture.get(material_id, 0.0)


func get_total_mass() -> float:
	var total: float = 0.0
	for mass: float in _mass.values():
		total += mass
	return total


## Materiales que contiene. Los restos de redondeo no cuentan.
func get_material_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in _mass:
		if _mass[id] > MIN_MASS_KG:
			ids.append(id)
	return ids


func is_empty() -> bool:
	return get_material_ids().is_empty()


func get_free_capacity() -> float:
	return maxf(capacity_kg - get_total_mass(), 0.0)


func can_add(mass: float) -> bool:
	return is_finite(mass) and mass > 0.0 and get_total_mass() + mass <= capacity_kg + 1e-6


func can_remove(material_id: int, mass: float) -> bool:
	return is_finite(mass) and mass > 0.0 and mass <= get_mass(material_id)


## Devuelve false sin cambios si no cabe. origins reparte la masa por su procedencia.
func add(material_id: int, mass: float, moisture: float, origins: Dictionary = {}) -> bool:
	if not can_fit(material_id, mass):
		return false
	var known: Dictionary = _origins.get_or_add(material_id, {})
	for origin: String in origins:
		known[origin] = known.get(origin, 0.0) + origins[origin]
	var current: float = get_mass(material_id)
	_moisture[material_id] = lerpf(get_moisture(material_id), moisture, mass / (current + mass))
	_mass[material_id] = current + mass
	changed.emit()
	return true


## Devuelve false sin cambios si no hay suficiente. Con from, sale solo de lo que vino de ahí.
func remove(material_id: int, mass: float, from: String = "") -> bool:
	if not can_remove(material_id, mass) or (not from.is_empty() and mass > get_mass_from(material_id, from) + MIN_MASS_KG):
		return false
	if not from.is_empty():
		_origins[material_id][from] -= mass
		if _origins[material_id][from] <= MIN_MASS_KG:
			_origins[material_id].erase(from)
		_mass[material_id] -= mass
		changed.emit()
		return true
	var share: float = mass / _mass[material_id]
	var origins: Dictionary = get_origins(material_id)
	for origin: String in origins.keys():
		origins[origin] *= 1.0 - share
		if origins[origin] <= MIN_MASS_KG:
			origins.erase(origin)
	_mass[material_id] -= mass
	changed.emit()
	return true


func to_dictionary() -> Dictionary:
	return {"mass": _mass.duplicate(), "moisture": _moisture.duplicate(), "origins": _origins.duplicate(true)}


## Comprueba un estado creado con to_dictionary antes de usarlo.
static func is_valid_state(state: Variant) -> bool:
	if not (state is Dictionary and state.get("mass") is Dictionary
			and state.get("moisture") is Dictionary):
		return false
	for id: Variant in state["mass"]:
		var mass: Variant = state["mass"][id]
		var moisture: Variant = state["moisture"].get(id)
		if not (id is int and mass is float and moisture is float):
			return false
		if not is_finite(mass) or mass < 0.0 or not (moisture >= 0.0 and moisture <= 1.0):
			return false
	var origins: Variant = state.get("origins", {})
	if not origins is Dictionary:
		return false
	for id: Variant in origins:
		if not (id is int and origins[id] is Dictionary):
			return false
		for origin: Variant in origins[id]:
			var share: Variant = origins[id][origin]
			if not (origin is String and share is float and is_finite(share) and share >= 0.0):
				return false
	return true


## Sustituye el contenido por un estado ya comprobado.
func restore(state: Dictionary) -> void:
	_mass.clear()
	_moisture.clear()
	for id: int in state["mass"]:
		_mass[id] = state["mass"][id]
		_moisture[id] = state["moisture"][id]
	_origins.clear()
	for id: int in state.get("origins", {}):
		_origins[id] = state["origins"][id].duplicate()
	changed.emit()
