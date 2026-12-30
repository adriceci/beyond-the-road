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
		"bedrock": data.bedrock,
		"firm_mass": data.firm_mass,
		"loose_mass": data.loose_mass,
		"compaction": data.compaction,
		"moisture": data.moisture,
		"material_ids": data.material_ids,
	}


## Devuelve null si los datos no son coherentes.
static func from_dictionary(source: Dictionary, palette: MaterialPalette) -> TerrainChunkData:
	if not (source.get("chunk_id") is Vector2i and source.get("resolution") is int
			and source.get("sample_spacing") is float and source.get("revision") is int
			and source.get("bedrock") is PackedFloat32Array
			and source.get("firm_mass") is PackedFloat64Array
			and source.get("loose_mass") is PackedFloat64Array
			and source.get("compaction") is PackedFloat32Array
			and source.get("moisture") is PackedFloat32Array
			and source.get("material_ids") is PackedInt32Array):
		return null
	var resolution: int = source["resolution"]
	var spacing: float = source["sample_spacing"]
	if resolution < 2 or resolution > 4097 or not (spacing > 0.0):
		return null
	var data := TerrainChunkData.new(source["chunk_id"], resolution, spacing)
	var count: int = resolution * resolution
	data.revision = source["revision"]
	data.bedrock = source["bedrock"]
	data.firm_mass = source["firm_mass"]
	data.loose_mass = source["loose_mass"]
	data.compaction = source["compaction"]
	data.moisture = source["moisture"]
	data.material_ids = source["material_ids"]
	if data.bedrock.size() != count or data.firm_mass.size() != count \
			or data.loose_mass.size() != count or data.compaction.size() != count \
			or data.moisture.size() != count or data.material_ids.size() != count:
		return null
	for i: int in count:
		var material: MaterialDefinition = palette.find(data.material_ids[i])
		if material == null or not data.read_column(i, material).is_valid():
			return null
	data.rebuild_heights(palette)
	return data
