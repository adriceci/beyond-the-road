class_name TerrainMeshBuilder
extends RefCounted
## Crea la malla plana que comparten todos los chunks. El relieve lo añade
## terrain.gdshader en la GPU a partir de TerrainSurfaceTexture (ver ADR-0001).
##
## El orden de los vértices es el de las muestras: el shader depende de ello.


static func build_grid(resolution: int, spacing: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	vertices.resize(resolution * resolution)
	var half: float = (resolution - 1) * spacing * 0.5
	for z: int in resolution:
		for x: int in resolution:
			vertices[z * resolution + x] = Vector3(x * spacing - half, 0.0, z * spacing - half)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = _build_indices(resolution)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
