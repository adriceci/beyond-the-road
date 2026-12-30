class_name TerrainGrass
extends RefCounted
## Crea la multimalla de matas de hierba que comparten todos los chunks. El shader
## grass.gdshader decide la posición, el tamaño y si se ve cada una.

const BLADES: int = 4


## per_cell son las matas posibles por cada celda del terreno.
static func build(resolution: int, per_cell: int) -> MultiMesh:
	var cells: int = (resolution - 1) * (resolution - 1)
	return TerrainClutter.build_instances(_build_tuft(), cells * per_cell)


## Mata de 1 m de alto: hojas de un solo triángulo que se abren hacia fuera.
static func _build_tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in BLADES:
		var angle: float = i * TAU / BLADES + 0.3
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-outward.z, 0.0, outward.x) * 0.07
		tool.add_vertex(outward * 0.18 - side)
		tool.add_vertex(outward * 0.18 + side)
		tool.add_vertex(outward * 0.4 + Vector3.UP * (0.76 + 0.08 * i))
	return tool.commit()
