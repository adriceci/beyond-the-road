class_name BranchMesh
extends RefCounted
## Rama baja que invade el camino. Se construye aquí porque son cuatro formas sencillas.
## Sale del origen hacia +X.

const BARK := Color(0.36, 0.26, 0.18)
const LEAVES := Color(0.22, 0.31, 0.17)

static var _mesh: ArrayMesh


## Una rama de 1 m de largo; se estira al ponerla.
static func build() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(tool, Vector3.ZERO, Vector3(1.0, -0.06, 0.0), 0.035, BARK)
	for i: int in 9:
		var along: float = 0.25 + i * 0.085
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var from := Vector3(along, -0.06 * along, 0.0)
		_add_cone(tool, from, from + Vector3(0.16, -0.05 - 0.03 * (i % 3), side * (0.34 - along * 0.2)), 0.06, LEAVES.lightened(0.05 * (i % 3)))
	_add_cone(tool, Vector3(0.9, -0.05, 0.0), Vector3(1.12, -0.12, 0.0), 0.06, LEAVES)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	_mesh = tool.commit()
	return _mesh


static func _add_cone(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var way: Vector3 = from.direction_to(to)
	var across: Vector3 = way.cross(Vector3.UP).normalized() * radius
	var up: Vector3 = across.cross(way)
	tool.set_smooth_group(-1)
	tool.set_color(color)
	for i: int in 5:
		var a: float = i * TAU / 5.0
		var b: float = (i + 1) * TAU / 5.0
		tool.add_vertex(from + across * cos(a) + up * sin(a))
		tool.add_vertex(to)
		tool.add_vertex(from + across * cos(b) + up * sin(b))
