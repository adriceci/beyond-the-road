class_name SaveVersionMigrator
extends RefCounted
## Versiones del esquema de guardado. Al cambiar el contenido de una partida hay que
## subir CURRENT y añadir aquí el paso desde la versión anterior.

## La 11 añade las piedras pequeñas. Si faltan, se ponen las del principio. La 12, los charcos.
## La 13, las herramientas del jugador, sus huecos y las planchas puestas.
## La 14, las averías y los repuestos. La 15, las vallas y señales rotas.
## La 16, todo lo que faltaba del GDD: abolladuras, clima, mejoras, reputación y regiones.
## La 17, lo explorado del mapa y sus marcas, que antes se veía entero, y la furgoneta.
## La 18 quita «depositar» de las herramientas y pone las manos en el primer hueco.
const CURRENT: int = 18
## Lo que paga el primer encargo, que en la versión 8 se terminaba sin cobrar.
const SCOUT_REWARD: int = 150
## Las que tenía todo el mundo antes de que se compraran, en sus huecos.
const FREE_TOOLS: Array[String] = ["hands", "shovel", "chainsaw", "compactor", "rake", "pickaxe"]
## Huecos con los que se empezaba antes de la versión 18, y los de ahora. Quien no los había
## tocado pasa a los nuevos.
const OLD_SLOTS: Array[Array] = [
	[["shovel", "shovel_fill", "chainsaw", "hands"], ["hands", "shovel", "chainsaw", ""]],
	[["shovel", "shovel_fill", "compactor", "rake", "chainsaw", "pickaxe", "hands"],
			["hands", "shovel", "chainsaw", "compactor", "rake", "pickaxe", ""]],
]


## Actualiza state a la versión actual. Devuelve el motivo si no es posible, o una
## cadena vacía.
static func migrate(state: Dictionary, version: int) -> String:
	if version > CURRENT:
		return "La partida es de una versión más nueva del juego (esquema %d)" % version
	if version < 1:
		return "Versión de esquema no válida (%d)" % version
	if version < 2:
		_add_shovel(state)
	if version < 3 and not _split_layers(state):
		return "El terreno guardado no es válido"
	if version < 4 and not _add_grass(state):
		return "El terreno guardado no es válido"
	if version < 5:
		# Versión 5: cambios del bosque. Vacío significa que está como al principio.
		state["forest"] = {}
	elif version < 6 and not _add_cut_points(state):
		return "El bosque guardado no es válido"
	if version < 7 and not _add_half_cuts(state):
		return "El bosque guardado no es válido"
	if version < 8:
		# Versión 8: los encargos. Ninguno aceptado ni hecho.
		state["contracts"] = {"active": "", "done": PackedStringArray()}
	if version < 9 and not _add_payments(state):
		return "Los encargos guardados no son válidos"
	if version < 10 and not _allow_several_contracts(state):
		return "Los encargos guardados no son válidos"
	if version < 12 and not _add_water(state):
		return "El terreno guardado no es válido"
	if version < 13:
		state["tools"] = {"owned": PackedStringArray(FREE_TOOLS), "slots": PackedStringArray(FREE_TOOLS + ["", "", ""] as Array[String])}
		state["planks"] = []
	if version < 14:
		var vehicle := VehicleCondition.new()
		state["condition"] = vehicle.to_dictionary()
		state["kits"] = Repairs.new(vehicle).kits
	if version < 15:
		state["roadside"] = {}
	if version < 16:
		_add_expansion(state)
	if version < 17:
		state["map"] = {"all": true}
		state["supplies"] = {}
	if version < 18:
		_drop_deposit(state)
	return ""


## Versión 18: depositar ya no es una herramienta. Si estaba en la barra, su hueco queda libre.
static func _drop_deposit(state: Dictionary) -> void:
	if not Toolbox.is_valid(state.get("tools")):
		return
	var owned: PackedStringArray = state["tools"]["owned"]
	var slots: PackedStringArray = state["tools"]["slots"]
	for pair: Array in OLD_SLOTS:
		if Array(slots).slice(0, pair[0].size()) == pair[0]:
			for i: int in pair[1].size():
				slots[i] = pair[1][i]
			break
	if owned.has("shovel_fill"):
		owned.remove_at(owned.find("shovel_fill"))
	if slots.has("shovel_fill"):
		slots[slots.find("shovel_fill")] = ""
	if slots.count("") == slots.size() and not owned.is_empty():
		slots[0] = owned[0]
	state["tools"]["owned"] = owned
	state["tools"]["slots"] = slots


## Versión 16: cada sistema nuevo empieza como en una partida recién creada.
static func _add_expansion(state: Dictionary) -> void:
	var kits: Variant = state.get("kits")
	if kits is PackedInt32Array and kits.size() < Repairs.Kit.size():
		var more: PackedInt32Array = kits
		more.resize(Repairs.Kit.size())
		state["kits"] = more
	var drivetrain := Drivetrain.new()
	state["drivetrain"] = drivetrain.to_dictionary()
	state["setup"] = VehicleSetup.new().to_dictionary()
	var contracts: Variant = state.get("contracts")
	if contracts is Dictionary and contracts.get("done") is PackedStringArray:
		contracts["reputation"] = contracts["done"].size()
	state["cars"] = {}
	state["regions"] = {}
	state["fleet"] = Fleet.new().to_dictionary()
	state["lights"] = false
	state["dirt"] = 0.0
	var weather := Weather.new(Climate.new(), GroundWeather.new())
	weather.running = true
	state["weather"] = weather.to_dictionary()
	state["body"] = {"places": PackedVector3Array(), "pushes": PackedVector3Array()}


## Versión 12: los charcos. Aquí solo se marca que faltan; WorldSnapshot los pone, porque
## dependen del mundo.
static func _add_water(state: Dictionary) -> bool:
	var chunks: Variant = state.get("chunks")
	if not chunks is Array:
		return false
	for chunk: Variant in chunks:
		if not chunk is Dictionary:
			return false
		chunk["water_level"] = PackedFloat32Array()
		chunk["water_soak"] = PackedFloat32Array()
	state["needs_water"] = true
	return true


## Versión 10: varios encargos a la vez, cada uno con su entrega.
static func _allow_several_contracts(state: Dictionary) -> bool:
	var contracts: Variant = state.get("contracts")
	if not (contracts is Dictionary and contracts.get("active") is String
			and contracts.get("delivered_kg") is float):
		return false
	var id: String = contracts["active"]
	var mass: float = contracts["delivered_kg"]
	contracts["active"] = PackedStringArray() if id.is_empty() else PackedStringArray([id])
	contracts["delivered"] = {id: mass} if mass > 0.0 else {}
	contracts.erase("delivered_kg")
	return true


## Versión 9: el dinero, lo entregado y el almacén del refugio.
static func _add_payments(state: Dictionary) -> bool:
	var contracts: Variant = state.get("contracts")
	if not (contracts is Dictionary and contracts.get("done") is PackedStringArray):
		return false
	contracts["delivered_kg"] = 0.0
	contracts["money"] = SCOUT_REWARD if contracts["done"].has("scout") else 0
	var inventories: Variant = state.get("inventories")
	if inventories is Dictionary:
		inventories["delivered"] = {"mass": {}, "moisture": {}}
	return true


## Versión 2: la palada en mano es un inventario más.
static func _add_shovel(state: Dictionary) -> void:
	var inventories: Variant = state.get("inventories")
	if inventories is Dictionary:
		inventories["shovel"] = {"mass": {}, "moisture": {}}


## Versión 3: las partes firme y suelta de cada muestra pasan a ser capas.
static func _split_layers(state: Dictionary) -> bool:
	var chunks: Variant = state.get("chunks")
	if not chunks is Array:
		return false
	for chunk: Variant in chunks:
		if not chunk is Dictionary or not split_chunk_layers(chunk):
			return false
	return true


## Versión 4: cada muestra guarda su hierba. Aquí solo se marca que falta, con una lista
## vacía; WorldSnapshot la planta, porque depende del terreno inicial del mundo.
static func _add_grass(state: Dictionary) -> bool:
	var chunks: Variant = state.get("chunks")
	if not chunks is Array:
		return false
	for chunk: Variant in chunks:
		if not chunk is Dictionary:
			return false
		chunk["grass"] = PackedByteArray()
	return true


## Versión 7: los cortes a medias.
static func _add_half_cuts(state: Dictionary) -> bool:
	var forest: Variant = state.get("forest")
	if not forest is Dictionary:
		return false
	for key: String in ["changed", "logs"]:
		var entries: Variant = forest.get(key, [])
		if not entries is Array:
			return false
		for entry: Variant in entries:
			if not entry is Dictionary:
				return false
			entry["cuts"] = PackedVector3Array()
	return true


## Versión 6: a qué altura se cortó cada árbol y dónde se golpeó cada roca. Antes siempre
## se cortaba a 15 cm.
static func _add_cut_points(state: Dictionary) -> bool:
	var forest: Variant = state.get("forest")
	if not (forest is Dictionary and forest.get("changed", []) is Array and forest.get("logs", []) is Array):
		return false
	for entry: Variant in forest.get("changed", []):
		if not entry is Dictionary:
			return false
		entry["cut_height"] = 0.15
		entry["hits"] = PackedVector4Array()
	for entry: Variant in forest.get("logs", []):
		if not entry is Dictionary:
			return false
		entry["base_height"] = 0.15
	return true


## Convierte un chunk de la versión 2. Devuelve false si le faltan datos.
static func split_chunk_layers(chunk: Dictionary) -> bool:
	if not (chunk.get("firm_mass") is PackedFloat64Array
			and chunk.get("loose_mass") is PackedFloat64Array
			and chunk.get("compaction") is PackedFloat32Array
			and chunk.get("moisture") is PackedFloat32Array
			and chunk.get("material_ids") is PackedInt32Array):
		return false
	var firm: PackedFloat64Array = chunk["firm_mass"]
	var loose: PackedFloat64Array = chunk["loose_mass"]
	var compaction: PackedFloat32Array = chunk["compaction"]
	var moisture: PackedFloat32Array = chunk["moisture"]
	var ids: PackedInt32Array = chunk["material_ids"]
	var count: int = firm.size()
	if loose.size() != count or compaction.size() != count or moisture.size() != count \
			or ids.size() != count:
		return false
	var materials := PackedInt32Array()
	var masses := PackedFloat64Array()
	var compactions := PackedFloat32Array()
	var moistures := PackedFloat32Array()
	# Cuatro capas por muestra: el valor que tenía la versión 3 al crearse.
	materials.resize(count * 4)
	masses.resize(count * 4)
	compactions.resize(count * 4)
	moistures.resize(count * 4)
	for i: int in count:
		var slot: int = i * 4
		if firm[i] != 0.0:
			materials[slot] = ids[i]
			masses[slot] = firm[i]
			compactions[slot] = compaction[i]
			moistures[slot] = moisture[i]
			slot += 1
		if loose[i] != 0.0:
			materials[slot] = ids[i]
			masses[slot] = loose[i]
			moistures[slot] = moisture[i]
	chunk["layer_material"] = materials
	chunk["layer_mass"] = masses
	chunk["layer_compaction"] = compactions
	chunk["layer_moisture"] = moistures
	for key: String in ["firm_mass", "loose_mass", "compaction", "moisture", "material_ids"]:
		chunk.erase(key)
	return true
