class_name TerrainClutter
extends RefCounted
## Crea la multimalla de piedras y terrones que comparten todos los chunks. El
## shader clutter.gdshader decide la posición, el tamaño y si se ve cada una.

## Piedras posibles por cada celda del terreno.
const PER_CELL: int = 5


static func build(resolution: int) -> MultiMesh:
	return build_instances(ForestMeshes.build_shape("gravel_chip", true), (resolution - 1) * (resolution - 1) * PER_CELL)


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
