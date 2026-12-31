class_name TerrainMeshBuilder
extends RefCounted
## Crea la malla plana que comparten todos los chunks. El relieve lo añade
## terrain.gdshader en la GPU a partir de TerrainSurfaceTexture (ver ADR-0001).
##
## El orden de los vértices es el de las muestras: el shader depende de ello.


## Con step mayor que 1 los triángulos saltan muestras por dentro, pero el borde las usa todas:
## así no quedan rendijas con el chunk de al lado, tenga el detalle que tenga.
static func build_grid(resolution: int, spacing: float, step: int = 1) -> ArrayMesh:
	var vertices := PackedVector3Array()
	vertices.resize(resolution * resolution)
	var half: float = (resolution - 1) * spacing * 0.5
	for z: int in resolution:
		for x: int in resolution:
			vertices[z * resolution + x] = Vector3(x * spacing - half, 0.0, z * spacing - half)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = _build_indices(resolution) if step == 1 else _build_coarse_indices(resolution, step)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_coarse_indices(n: int, step: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var last: int = n - 1
	for z: int in range(0, last, step):
		for x: int in range(0, last, step):
			var i00: int = z * n + x
			if x > 0 and z > 0 and x + step < last and z + step < last:
				indices.append_array([i00, i00 + step, i00 + step * n,
						i00 + step, i00 + step * n + step, i00 + step * n])
				continue
			# Abanico desde el centro de la celda, con todas las muestras del lado que da fuera.
			var ring := PackedInt32Array()
			for i: int in range(0, step, 1 if z == 0 else step):
				ring.append(i00 + i)
			for i: int in range(0, step, 1 if x + step == last else step):
				ring.append(i00 + step + i * n)
			for i: int in range(0, step, 1 if z + step == last else step):
				ring.append(i00 + step * n + step - i)
			for i: int in range(0, step, 1 if x == 0 else step):
				ring.append(i00 + (step - i) * n)
			var center: int = i00 + (n + 1) * (step / 2)
			for i: int in ring.size():
				indices.append_array([center, ring[i], ring[(i + 1) % ring.size()]])
	return indices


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
