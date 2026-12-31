class_name TerrainChunkSerializer
extends RefCounted
## Convierte un chunk en datos simples y al revés. Las alturas no se guardan: se
## recalculan desde la masa y dan exactamente el mismo valor.


static func to_dictionary(data: TerrainChunkData) -> Dictionary:
	return {
		"chunk_id": data.chunk_id,
		"resolution": data.resolution,
		"sample_spacing": data.sample_spacing,
		"revision": data.revision,
		"bedrock": data.bedrock.duplicate(),
		"layer_material": data.layer_material.duplicate(),
		"layer_mass": data.layer_mass.duplicate(),
		"layer_compaction": data.layer_compaction.duplicate(),
		"layer_moisture": data.layer_moisture.duplicate(),
		"grass": data.grass.duplicate(),
		"water_level": data.water_level.duplicate(),
		"water_soak": data.water_soak.duplicate(),
	}


## Devuelve null si los datos no son coherentes. Una partida antigua trae la hierba vacía:
## la planta generator, si se indica.
static func from_dictionary(source: Dictionary, palette: MaterialPalette,
		generator: SpikeTerrainGenerator = null) -> TerrainChunkData:
	if not (source.get("chunk_id") is Vector2i and source.get("resolution") is int
			and source.get("sample_spacing") is float and source.get("revision") is int
			and source.get("bedrock") is PackedFloat32Array
			and source.get("layer_material") is PackedInt32Array
			and source.get("layer_mass") is PackedFloat64Array
			and source.get("layer_compaction") is PackedFloat32Array
			and source.get("layer_moisture") is PackedFloat32Array
			and source.get("grass") is PackedByteArray
			and source.get("water_level") is PackedFloat32Array
			and source.get("water_soak") is PackedFloat32Array):
		return null
	var resolution: int = source["resolution"]
	var spacing: float = source["sample_spacing"]
	if resolution < 2 or resolution > 4097 or not (spacing > 0.0):
		return null
	var data := TerrainChunkData.new(source["chunk_id"], resolution, spacing)
	var count: int = resolution * resolution
	data.revision = source["revision"]
	data.bedrock = source["bedrock"]
	data.layer_material = source["layer_material"]
	data.layer_mass = source["layer_mass"]
	data.layer_compaction = source["layer_compaction"]
	data.layer_moisture = source["layer_moisture"]
	data.water_level = source["water_level"]
	data.water_soak = source["water_soak"]
	var needs_grass: bool = (source["grass"] as PackedByteArray).is_empty()
	if not needs_grass:
		data.grass = source["grass"]
	var slots: int = count * TerrainColumn.MAX_LAYERS
	if data.bedrock.size() != count or data.layer_material.size() != slots \
			or data.layer_mass.size() != slots or data.layer_compaction.size() != slots \
			or data.layer_moisture.size() != slots or data.grass.size() != count:
		return null
	if data.water_level.size() != data.water_soak.size() \
			or (data.water_level.size() != 0 and data.water_level.size() != count):
		return null
	if not data.rebuild_caches(palette.get_by_id()):
		return null
	if needs_grass and generator != null:
		generator.plant_grass(data)
	return data
