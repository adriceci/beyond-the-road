class_name TerrainMeshBuilder
extends RefCounted
## Convierte los datos canónicos de un chunk en su malla visual.
##
## Las normales del borde usan solo muestras del propio chunk; la continuidad de
## la iluminación entre vecinos se resuelve en la Fase 7.

## Magenta: el terreno usa un material que no está en la paleta.
const MISSING_COLOR: Color = Color(1.0, 0.0, 1.0)


static func build(data: TerrainChunkData, palette: MaterialPalette) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	_fill_vertices(data, palette, arrays)
	arrays[Mesh.ARRAY_INDEX] = _build_indices(data.resolution)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _fill_vertices(data: TerrainChunkData, palette: MaterialPalette,
		arrays: Array) -> void:
	var n: int = data.resolution
	var spacing: float = data.sample_spacing
	var half: float = data.get_size() * 0.5
	var heights: PackedFloat32Array = data.heights
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(n * n)
	normals.resize(n * n)
	uvs.resize(n * n)
	colors.resize(n * n)

	var palette_colors: Dictionary[int, Color] = {}
	for definition: MaterialDefinition in palette.materials:
		palette_colors[definition.material_id] = definition.surface_color

	for z: int in n:
		var z_prev: int = maxi(z - 1, 0)
		var z_next: int = mini(z + 1, n - 1)
		for x: int in n:
			var i: int = z * n + x
			var x_prev: int = maxi(x - 1, 0)
			var x_next: int = mini(x + 1, n - 1)
			var slope_x: float = (heights[z * n + x_next] - heights[z * n + x_prev]) \
					/ ((x_next - x_prev) * spacing)
			var slope_z: float = (heights[z_next * n + x] - heights[z_prev * n + x]) \
					/ ((z_next - z_prev) * spacing)
			vertices[i] = Vector3(x * spacing - half, heights[i], z * spacing - half)
			normals[i] = Vector3(-slope_x, 1.0, -slope_z).normalized()
			# UV en metros, para que la textura no dependa de la resolución.
			uvs[i] = Vector2(x * spacing, z * spacing)
			colors[i] = palette_colors.get(data.material_ids[i], MISSING_COLOR)

	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors


## Dos triángulos por celda, con la diagonal descrita en SurfaceQueryService.
static func _build_indices(n: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize((n - 1) * (n - 1) * 6)
	var write: int = 0
	for z: int in n - 1:
		for x: int in n - 1:
			var i00: int = z * n + x
			indices[write] = i00
			indices[write + 1] = i00 + 1
			indices[write + 2] = i00 + n
			indices[write + 3] = i00 + 1
			indices[write + 4] = i00 + n + 1
			indices[write + 5] = i00 + n
			write += 6
	return indices
