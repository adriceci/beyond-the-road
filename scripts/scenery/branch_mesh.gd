class_name BranchMesh
extends RefCounted
## Rama baja que invade el camino. Se construye aquí porque son cuatro formas sencillas.
## Sale del origen hacia +X.

const BARK := Color(0.36, 0.26, 0.18)
const LEAVES := Color(0.22, 0.31, 0.17)

## El mismo verde sin azul que marca las hojas anchas en los modelos.
const BROAD := Color(0.37, 0.55, 0.18)

static var _meshes: Dictionary[bool, ArrayMesh] = {}


## Una rama de 1 m de largo; se estira al ponerla.
static func build(broad: bool = false) -> ArrayMesh:
	if _meshes.has(broad):
		return _meshes[broad]
	var leaves: Color = BROAD if broad else LEAVES
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(tool, Vector3.ZERO, Vector3(1.0, -0.08, 0.0), 0.022, BARK)
	# Ramillas a los dos lados, más cortas hacia la punta, como en una rama de abeto.
	for i: int in 14:
		var along: float = 0.3 + (i >> 1) * 0.1
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var reach: float = lerpf(0.24, 0.09, (along - 0.3) / 0.6)
		var from := Vector3(along, -0.08 * along, 0.0)
		_add_cone(tool, from, from + Vector3(reach * 0.75, -0.02 - 0.02 * (i % 3), side * reach), 0.03, leaves.darkened(0.05 * (i % 3)))
	_add_cone(tool, Vector3(0.88, -0.07, 0.0), Vector3(1.06, -0.11, 0.0), 0.03, leaves)
	tool.generate_normals()
	_meshes[broad] = tool.commit()
	return _meshes[broad]


static func _add_cone(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var way: Vector3 = from.direction_to(to)
	var across: Vector3 = way.cross(Vector3.UP).normalized() * radius
	var up: Vector3 = across.cross(way)
	tool.set_smooth_group(-1)
	tool.set_color(color.srgb_to_linear())
	for i: int in 5:
		var a: float = i * TAU / 5.0
		var b: float = (i + 1) * TAU / 5.0
		tool.add_vertex(from + across * cos(a) + up * sin(a))
		tool.add_vertex(to)
		tool.add_vertex(from + across * cos(b) + up * sin(b))
