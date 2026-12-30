class_name MaterialInventory
extends RefCounted
## Material almacenado en un contenedor: mochila, caja del vehículo, etc.
## Solo guarda cantidades; las reglas de traspaso están en MaterialService.

signal changed

## Identificador estable; se usa al guardar la partida.
var inventory_id: String
var capacity_kg: float

## Masa seca en kg y humedad media (0 a 1) por material_id.
var _mass: Dictionary[int, float] = {}
var _moisture: Dictionary[int, float] = {}


func _init(id: String, capacity: float) -> void:
	inventory_id = id
	capacity_kg = capacity


func get_mass(material_id: int) -> float:
	return _mass.get(material_id, 0.0)


func get_moisture(material_id: int) -> float:
	return _moisture.get(material_id, 0.0)


func get_total_mass() -> float:
	var total: float = 0.0
	for mass: float in _mass.values():
		total += mass
	return total


func get_free_capacity() -> float:
	return maxf(capacity_kg - get_total_mass(), 0.0)


func can_add(mass: float) -> bool:
	return is_finite(mass) and mass > 0.0 and get_total_mass() + mass <= capacity_kg + 1e-6


func can_remove(material_id: int, mass: float) -> bool:
	return is_finite(mass) and mass > 0.0 and mass <= get_mass(material_id)


## Devuelve false sin cambios si no cabe.
func add(material_id: int, mass: float, moisture: float) -> bool:
	if not can_add(mass):
		return false
	var current: float = get_mass(material_id)
	_moisture[material_id] = lerpf(get_moisture(material_id), moisture, mass / (current + mass))
	_mass[material_id] = current + mass
	changed.emit()
	return true


## Devuelve false sin cambios si no hay suficiente.
func remove(material_id: int, mass: float) -> bool:
	if not can_remove(material_id, mass):
		return false
	_mass[material_id] -= mass
	changed.emit()
	return true
