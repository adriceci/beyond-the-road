class_name TerrainClutter
extends RefCounted
## Crea la multimalla de piedras y terrones que comparten todos los chunks. El
## shader clutter.gdshader decide la posición, el tamaño y si se ve cada una.

## Piedras posibles por cada celda del terreno.
const PER_CELL: int = 5


static func build(resolution: int) -> MultiMesh:
	return build_instances(_build_stone(), (resolution - 1) * (resolution - 1) * PER_CELL)


## Multimalla cuyas instancias coloca un shader.
static func build_instances(mesh: ArrayMesh, count: int) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.mesh = mesh
	result.instance_count = count
	# Sin una transformación neutra, el motor las dibuja con tamaño cero.
	var buffer := PackedFloat32Array()
	buffer.resize(result.instance_count * 12)
	for i: int in range(0, buffer.size(), 12):
		buffer[i] = 1.0
		buffer[i + 5] = 1.0
		buffer[i + 10] = 1.0
	result.buffer = buffer
	return result


## Piedra angulosa de 1 m de diámetro, con caras planas y sin la cara inferior.
static func _build_stone() -> ArrayMesh:
	var ring: Array[Vector3] = [Vector3(0.5, 0.05, 0.05), Vector3(0.12, -0.05, 0.48),
		Vector3(-0.44, 0.08, 0.2), Vector3(-0.3, -0.04, -0.4), Vector3(0.25, 0.06, -0.42)]
	var top := Vector3(0.06, 0.48, -0.05)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		tool.set_normal((b - top).cross(a - top).normalized() * signf((b - top).cross(a - top).y))
		for vertex: Vector3 in [top, a, b]:
			tool.add_vertex(vertex)
	return tool.commit()
