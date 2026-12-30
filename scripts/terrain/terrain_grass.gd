class_name TerrainGrass
extends RefCounted
## Crea la multimalla de matas de hierba que comparten todos los chunks. El shader
## grass.gdshader decide la posición, el tamaño y si se ve cada una.


## per_cell son las matas posibles por cada celda del terreno.
static func build(resolution: int, per_cell: int) -> MultiMesh:
	var cells: int = (resolution - 1) * (resolution - 1)
	return TerrainClutter.build_instances(ForestMeshes.build_shape("grass_tuft", false), cells * per_cell)
