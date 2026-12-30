class_name ReferenceGrid
extends MeshInstance3D
## Cuadrícula de medición a nivel del suelo. Solo es visual: no tiene colisión
## ni forma parte del terreno.

## Lado de la zona de prueba, en metros (spike, apartado 5.2).
@export_range(1.0, 256.0, 1.0, "suffix:m") var size_m: float = 32.0
## Separación entre líneas, en metros.
@export_range(0.25, 16.0, 0.25, "suffix:m") var step_m: float = 1.0
@export var line_color: Color = Color(0.55, 0.6, 0.65)


func _ready() -> void:
	mesh = _build_mesh()


func _build_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var half: float = size_m * 0.5
	var line_count: int = roundi(size_m / step_m) + 1
	for i: int in line_count:
		var offset: float = minf(-half + i * step_m, half)
		vertices.append(Vector3(offset, 0.0, -half))
		vertices.append(Vector3(offset, 0.0, half))
		vertices.append(Vector3(-half, 0.0, offset))
		vertices.append(Vector3(half, 0.0, offset))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = line_color

	var grid := ArrayMesh.new()
	grid.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	grid.surface_set_material(0, material)
	return grid
