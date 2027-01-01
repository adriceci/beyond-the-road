class_name WorldSnapshot
extends RefCounted
## Reúne el estado de la escena de prueba en un diccionario y lo restaura.
## Al restaurar se comprueba todo antes de cambiar nada.


static func capture(session: SpikeSession) -> Dictionary:
	var service: TerrainService = session.terrain.service
	var chunks: Array[Dictionary] = []
	for id: Vector2i in service.get_chunk_ids():
		chunks.append(TerrainChunkSerializer.to_dictionary(service.get_chunk_data(id)))
	var inventories: Dictionary = {}
	for inventory: MaterialInventory in session.terrain.materials.get_inventories():
		inventories[inventory.inventory_id] = inventory.to_dictionary()
	var vehicle: TestVehicleController = session.vehicle
	return {
		"world_id": session.terrain.world_id,
		"chunks": chunks,
		"inventories": inventories,
		"forest": ForestSerializer.capture(session.terrain),
		"contracts": session.contracts.to_dictionary(),
		"tools": session.tools.toolbox.to_dictionary(),
		"planks": session.terrain.planks.to_array(),
		"roadside": session.terrain.roadside.to_dictionary(),
		"condition": session.vehicle.condition.to_dictionary(),
		"kits": session.repairs.kits.duplicate(),
		"body": session.vehicle.dents.to_dictionary(),
		"drivetrain": session.vehicle.drivetrain.to_dictionary(),
		"setup": session.vehicle.setup.to_dictionary(),
		"cars": _capture_cars(session.terrain),
		"lights": session.lights.is_on,
		"dirt": session.dirt.amount,
		"weather": session.weather.to_dictionary(),
		"map": session.region_map.to_dictionary(),
		"supplies": session.supplies.to_dictionary(),
		"regions": session.other_regions.duplicate(),
		"fleet": session.fleet.to_dictionary(),
		"walking": session.is_on_foot(),
		"vehicle": {
			"transform": vehicle.global_transform,
			"linear_velocity": vehicle.linear_velocity,
			"angular_velocity": vehicle.angular_velocity,
			"chassis_mass": vehicle.chassis_mass,
		},
		"player": {
			"position": session.player.global_position,
			"yaw": session.player.get_view_yaw(),
		},
	}


static func _capture_cars(terrain: TerrainWorld) -> Dictionary:
	var result: Dictionary = {}
	for id: String in terrain.cars:
		result[id] = terrain.cars[id].transform
	return result


## Devuelve el motivo si no se puede restaurar, o una cadena vacía. En caso de error
## la escena no cambia.
static func restore(session: SpikeSession, state: Dictionary) -> String:
	var chunks: Array[TerrainChunkData] = []
	var error: String = check(session, state, chunks)
	if error.is_empty():
		place_terrain(session, chunks)
		session.terrain.refresh()
		place_rest(session, state)
	return error


## Primer paso de restore: comprueba todo y deja en chunks el terreno ya preparado. No
## cambia la escena, así que puede hacerse en otro hilo con el juego detenido.
static func check(session: SpikeSession, state: Dictionary, chunks: Array[TerrainChunkData]) -> String:
	if state.get("world_id") != session.terrain.world_id:
		return "La partida es de otro mundo"
	var terrain: TerrainWorld = session.terrain
	var ids: Dictionary[Vector2i, bool] = {}
	var saved_chunks: Variant = state.get("chunks")
	if not saved_chunks is Array:
		return "Falta el terreno"
	var loaded: Array[TerrainChunkData] = []
	loaded.resize(saved_chunks.size())
	TerrainWorld.run_parallel(saved_chunks.size(), func(i: int) -> void:
		if saved_chunks[i] is Dictionary:
			loaded[i] = TerrainChunkSerializer.from_dictionary(
					saved_chunks[i], terrain.palette, terrain.generator))
	for data: TerrainChunkData in loaded:
		if data == null:
			return "El terreno guardado no es válido"
		if data.resolution != terrain.resolution \
				or not is_equal_approx(data.sample_spacing, terrain.sample_spacing) \
				or terrain.get_chunk(data.chunk_id) == null:
			return "La partida usa otra configuración de terreno"
		chunks.append(data)
		ids[data.chunk_id] = true
	if ids.size() != terrain.chunk_ids.size() or chunks.size() != ids.size():
		return "Faltan partes del terreno"
	if state.get("needs_water", false):
		terrain.generator.add_missing_pools(chunks)

	var inventories: Variant = state.get("inventories")
	if not inventories is Dictionary:
		return "Faltan los inventarios"
	for inventory: MaterialInventory in terrain.materials.get_inventories():
		if not MaterialInventory.is_valid_state(inventories.get(inventory.inventory_id)):
			return "El inventario «%s» no es válido" % inventory.inventory_id

	var vehicle: Variant = state.get("vehicle")
	if not (vehicle is Dictionary and vehicle.get("transform") is Transform3D
			and vehicle.get("linear_velocity") is Vector3
			and vehicle.get("angular_velocity") is Vector3
			and vehicle.get("chassis_mass") is float):
		return "El vehículo guardado no es válido"
	var player: Variant = state.get("player")
	if not (player is Dictionary and player.get("position") is Vector3
			and player.get("yaw") is float and state.get("walking") is bool):
		return "El personaje guardado no es válido"

	if not ForestSerializer.is_valid(state.get("forest")):
		return "El bosque guardado no es válido"
	if not session.contracts.is_valid(state.get("contracts")):
		return "Los encargos guardados no son válidos"
	if not Toolbox.is_valid(state.get("tools")) or not Planks.is_valid(state.get("planks")):
		return "Las herramientas guardadas no son válidas"
	if not VehicleCondition.is_valid(state.get("condition")) or not Repairs.is_valid(state.get("kits")):
		return "Las averías guardadas no son válidas"
	if not BodyDents.is_valid(state.get("body")):
		return "La carrocería guardada no es válida"
	if not Drivetrain.is_valid(state.get("drivetrain")) or not VehicleSetup.is_valid(state.get("setup")) \
			or not state.get("lights") is bool:
		return "La preparación del vehículo no es válida"
	var cars: Variant = state.get("cars")
	if not cars is Dictionary or not cars.values().all(func(place: Variant) -> bool:
			return place is Transform3D and place.is_finite()):
		return "Los coches atascados no son válidos"
	if not Weather.is_valid(state.get("weather")) or not state.get("dirt") is float:
		return "El tiempo guardado no es válido"
	if not SupplyRuns.is_valid(state.get("supplies", {})):
		return "La furgoneta guardada no es válida"
	if not RegionMap.is_valid(state.get("map")):
		return "El mapa guardado no es válido"
	if not Fleet.is_valid(state.get("fleet")):
		return "Los vehículos guardados no son válidos"
	if not RegionArchive.is_valid(state.get("regions")):
		return "Las otras regiones guardadas no son válidas"
	if not Roadside.is_valid(state.get("roadside")):
		return "Las vallas guardadas no son válidas"

	return ""


## Segundo paso: cambia el terreno. Después hay que llamar a refresh o a refresh_gradually.
static func place_terrain(session: SpikeSession, chunks: Array[TerrainChunkData]) -> void:
	session.tools.cancel_use()
	session.wheel_deformation.clear()
	for data: TerrainChunkData in chunks:
		session.terrain.replace_chunk(data)
	session.carrier.release()
	session.tools.hands.release()
	session.winch.release()


## Último paso: el bosque, lo que se lleva, el vehículo y el personaje.
static func place_rest(session: SpikeSession, state: Dictionary) -> void:
	var terrain: TerrainWorld = session.terrain
	var inventories: Dictionary = state["inventories"]
	var vehicle: Dictionary = state["vehicle"]
	var player: Dictionary = state["player"]
	ForestSerializer.restore(terrain, state["forest"])
	for inventory: MaterialInventory in terrain.materials.get_inventories():
		inventory.restore(inventories[inventory.inventory_id])
	session.contracts.restore(state["contracts"])
	for id: String in terrain.cars.keys():
		terrain.remove_car(id)
	session.contracts.changed.emit()
	for id: String in state["cars"]:
		if terrain.cars.has(id):
			terrain.cars[id].transform = state["cars"][id]
	session.tools.toolbox.restore(state["tools"])
	terrain.planks.restore(state["planks"])
	terrain.roadside.restore(state["roadside"])
	session.repairs.cancel()
	session.repairs.kits = state["kits"].duplicate()
	session.fleet.restore(state["fleet"], session.vehicle)
	session.vehicle.condition.restore(state["condition"])
	session.vehicle.dents.restore(state["body"])
	session.vehicle.setup.restore(state["setup"])
	session.vehicle.drivetrain.restore(state["drivetrain"])
	session.lights.is_on = state["lights"]
	session.dirt.amount = state["dirt"]
	session.weather.restore(state["weather"])
	session.region_map.restore(state["map"])
	session.other_regions = state["regions"].duplicate()
	var body: TestVehicleController = session.vehicle
	body.chassis_mass = vehicle["chassis_mass"]
	body.set_cargo_mass(session.cargo.get_total_mass(), body.adapt(TestVehicleController.CARGO_CENTER))
	body.move_to(vehicle["transform"], vehicle["linear_velocity"], vehicle["angular_velocity"])
	session.set_mode(SpikeSession.Mode.WALKING if state["walking"] else SpikeSession.Mode.DRIVING)
	session.player.place(player["position"], player["yaw"])
	session.leave_obstacles()
	session.supplies.restore(state.get("supplies", {}))
	session.world_restored.emit()


## Huella de todo lo que no se mueve solo, para comparar dos estados.
static func get_digest(state: Dictionary) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	for chunk: Dictionary in state["chunks"]:
		for key: String in ["bedrock", "layer_material", "layer_mass", "layer_compaction", "layer_moisture",
				"grass", "water_level", "water_soak"]:
			context.update(var_to_bytes(chunk[key]))
	context.update(var_to_bytes(state["inventories"]))
	context.update(var_to_bytes(state["forest"]))
	for key: String in ["contracts", "tools", "planks", "kits", "roadside", "body", "setup"]:
		context.update(var_to_bytes(state[key]))
	return context.finish().hex_encode()
