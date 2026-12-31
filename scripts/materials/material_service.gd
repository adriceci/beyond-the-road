class_name MaterialService
extends RefCounted
## Coordina el movimiento de material entre el terreno y los inventarios. Cada
## operación se completa en ambos lados o no cambia ninguno.

## Dice cómo se llama el sitio de un punto (X, Z). Sin ella no se sabe de dónde sale nada.
var name_place: Callable

var _terrain: TerrainService
var _deformation: DeformationService
var _inventories: Dictionary[String, MaterialInventory] = {}


func _init(terrain: TerrainService, deformation: DeformationService) -> void:
	_terrain = terrain
	_deformation = deformation


func create_inventory(id: String, capacity_kg: float) -> MaterialInventory:
	assert(not _inventories.has(id), "Ya existe un inventario con ese identificador")
	var inventory := MaterialInventory.new(id, capacity_kg)
	_inventories[id] = inventory
	return inventory


func get_inventories() -> Array[MaterialInventory]:
	return _inventories.values()


## Terreno a inventario.
func extract(center: Vector2, radius: float, mass: float,
		inventory: MaterialInventory) -> MutationResult:
	if not inventory.can_add(mass):
		return MutationResult.failure("No cabe más material")
	var result: MutationResult = _deformation.excavate(center, radius, mass)
	if result.ok:
		inventory.add(result.material_id, mass, result.moisture,
				{name_place.call(center): mass} if name_place.is_valid() else {})
	return result


## Como extract, pero saca lo que haya si no llega a max_mass o si no cabe todo.
func extract_up_to(center: Vector2, radius: float, max_mass: float,
		inventory: MaterialInventory) -> MutationResult:
	var material: MaterialDefinition = _deformation.find_surface_material(center, radius)
	if material == null:
		return MutationResult.failure("Aquí solo queda roca")
	var mass: float = minf(minf(max_mass, inventory.get_room(material.material_id)),
			_deformation.get_available_mass(center, radius, material))
	return extract(center, radius, mass, inventory)


## Inventario a terreno.
func deposit(center: Vector2, radius: float, mass: float, material_id: int,
		inventory: MaterialInventory) -> MutationResult:
	if not inventory.can_remove(material_id, mass):
		return MutationResult.failure("No llevas suficiente material")
	var result: MutationResult = _deformation.deposit(
			center, radius, mass, material_id, inventory.get_moisture(material_id))
	if result.ok:
		inventory.remove(material_id, mass)
	return result


## Inventario a inventario. Devuelve false sin cambios si no se puede completar.
func transfer(from: MaterialInventory, to: MaterialInventory, material_id: int,
		mass: float, origin: String = "") -> bool:
	if from == to or (not origin.is_empty() and mass > from.get_mass_from(material_id, origin) + MaterialInventory.MIN_MASS_KG) or not from.can_remove(material_id, mass) or not to.can_fit(material_id, mass):
		return false
	var moisture: float = from.get_moisture(material_id)
	var origins: Dictionary = from.get_origins(material_id).duplicate()
	for known: String in origins:
		origins[known] *= mass / from.get_mass(material_id)
	if not origin.is_empty():
		origins = {origin: mass}
	from.remove(material_id, mass, origin)
	to.add(material_id, mass, moisture, origins)
	return true


## Masa de todo el sistema, en kg. Ninguna operación debe cambiarla. Con material_id,
## solo la de ese material.
func get_total_mass(material_id: int = 0) -> float:
	var total: float = _terrain.get_total_mass(material_id)
	for inventory: MaterialInventory in _inventories.values():
		total += inventory.get_total_mass() if material_id == 0 else inventory.get_mass(material_id)
	return total
