class_name RegionArchive
extends RefCounted
## Las regiones en las que no se está, comprimidas dentro de la partida. Lo que es de una
## región se queda en ella; el dinero, el vehículo y lo que se lleva viajan (ver ADR-0012).

## Lo que se queda en la región.
const WORLD_KEYS: Array[String] = ["world_id", "chunks", "forest", "planks", "roadside", "cars", "weather", "map", "supplies"]
## Lo que se queda, dentro de los encargos.
const BOOK_KEYS: Array[String] = ["active", "done", "delivered"]


## Saca de una partida completa lo que es de su región, comprimido.
static func pack(state: Dictionary) -> Dictionary:
	var world: Dictionary = {}
	for key: String in WORLD_KEYS:
		world[key] = state[key]
	world["book"] = _pick(state["contracts"], BOOK_KEYS)
	var bytes: PackedByteArray = var_to_bytes(world)
	return {"size": bytes.size(), "data": bytes.compress(FileAccess.COMPRESSION_ZSTD)}


## Vacío si los datos no son válidos.
static func unpack(packed: Dictionary) -> Dictionary:
	var bytes: PackedByteArray = (packed["data"] as PackedByteArray).decompress(packed["size"], FileAccess.COMPRESSION_ZSTD)
	var world: Variant = bytes_to_var(bytes) if bytes.size() == packed["size"] else null
	if world is Dictionary and not world.has("map"):
		# Guardada antes del mapa de papel.
		world["map"] = {"all": true}
		world["supplies"] = {}
	return world if world is Dictionary and world.has_all(WORLD_KEYS) and world.get("book") is Dictionary else {}


static func is_valid(regions: Variant) -> bool:
	if not regions is Dictionary:
		return false
	for id: Variant in regions:
		var packed: Variant = regions[id]
		if not (id is String and packed is Dictionary and packed.get("size") is int and packed["size"] > 0
				and packed.get("data") is PackedByteArray):
			return false
	return true


## Partida para llegar a una región con lo que se traía de otra. world sale de unpack o, la
## primera vez, de una partida recién empezada en ella.
static func arrive(profile: Dictionary, world: Dictionary, regions: Dictionary) -> Dictionary:
	var state: Dictionary = profile.duplicate()
	for key: String in WORLD_KEYS:
		state[key] = world[key]
	state["contracts"] = _pick(profile["contracts"], ["money", "reputation"])
	(state["contracts"] as Dictionary).merge(world["book"])
	# El reloj es el mismo en todas partes; el cielo y el suelo, no.
	state["weather"] = (world["weather"] as Dictionary).duplicate()
	for key: String in ["hour", "day", "running"]:
		state["weather"][key] = profile["weather"][key]
	state["regions"] = regions
	return state


static func _pick(from: Dictionary, keys: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	for key: String in keys:
		result[key] = from[key]
	return result
