class_name SurfaceQueryService
extends RefCounted
## Consulta la superficie de un chunk a partir de sus datos canónicos.
##
## Cada celda se divide en dos triángulos por la diagonal (x+1, z)-(x, z+1), igual
## que HeightMapShape3D y TerrainMeshBuilder. Si cambia aquí, debe cambiar allí.

var _palette: MaterialPalette


func _init(palette: MaterialPalette) -> void:
	_palette = palette


## local es la posición (X, Z) respecto al centro del chunk. Fuera del chunk se
## usa el punto más cercano del borde.
func sample(data: TerrainChunkData, local: Vector2) -> SurfaceSample:
	var limit: float = data.resolution - 1
	var grid: Vector2 = data.local_to_grid(local).clamp(Vector2.ZERO, Vector2(limit, limit))
	var cell: Vector2i = Vector2i(grid).min(Vector2i.ONE * (data.resolution - 2))
	var f: Vector2 = grid - Vector2(cell)
	var i00: int = data.get_sample_index(cell)
	var i10: int = i00 + 1
	var i01: int = i00 + data.resolution
	var i11: int = i01 + 1

	var result := SurfaceSample.new()
	var h10: float = data.heights[i10]
	var h01: float = data.heights[i01]
	var slope: Vector2
	if f.x + f.y <= 1.0:
		var h00: float = data.heights[i00]
		slope = Vector2(h10 - h00, h01 - h00)
		result.height = h00 + slope.dot(f)
	else:
		var h11: float = data.heights[i11]
		slope = Vector2(h11 - h01, h11 - h10)
		result.height = h11 - slope.dot(Vector2.ONE - f)
	result.normal = Vector3(-slope.x, data.sample_spacing, -slope.y).normalized()

	var nearest: int = data.get_sample_index(Vector2i(grid.round()))
	result.material = _palette.find(data.surface_material[nearest])
	result.moisture = _bilinear(data.surface_moisture, i00, i10, i01, i11, f)
	result.compaction = _bilinear(data.surface_compaction, i00, i10, i01, i11, f)
	result.loose_depth = _bilinear(data.loose_depth, i00, i10, i01, i11, f)
	result.support_kpa = _bilinear(data.support, i00, i10, i01, i11, f)
	result.cover = _bilinear(data.surface_cover, i00, i10, i01, i11, f)
	result.under_material = _palette.find(data.under_material[nearest])
	result.under_moisture = data.under_moisture[nearest]
	result.water = _palette.water
	result.water_depth = data.get_water_depth(nearest, result.height)
	return result


func _bilinear(values: PackedFloat32Array, i00: int, i10: int, i01: int, i11: int,
		f: Vector2) -> float:
	return lerpf(lerpf(values[i00], values[i10], f.x), lerpf(values[i01], values[i11], f.x), f.y)
