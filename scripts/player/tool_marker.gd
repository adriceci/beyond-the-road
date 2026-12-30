class_name ToolMarker
extends MeshInstance3D
## Dibuja en el mundo dónde va a actuar la herramienta: un círculo o una línea. Son cintas
## con grosor que miran a la cámara y se ven a través de lo que tengan delante.

const WIDTH_M: float = 0.025
const CIRCLE_POINTS: int = 32


func _ready() -> void:
	mesh = ImmediateMesh.new()


func clear() -> void:
	(mesh as ImmediateMesh).clear_surfaces()


## Círculo apoyado en el terreno.
func draw_on_ground(center: Vector3, radius: float, terrain: TerrainService, color: Color,
		eye: Vector3) -> void:
	var points: PackedVector3Array = _get_circle(center, Vector3.UP, radius)
	for i: int in points.size():
		var surface: SurfaceSample = terrain.get_surface_sample(points[i])
		points[i].y = (surface.height if surface != null else center.y) + 0.03
	_draw_ribbon(points, color, eye)


## Círculo sobre una superficie cualquiera. Se inclina hacia la cámara para que no se vea de
## canto en una pared de lado.
func draw_circle(center: Vector3, normal: Vector3, radius: float, color: Color, eye: Vector3) -> void:
	var facing: Vector3 = (normal + center.direction_to(eye)).normalized()
	_draw_ribbon(_get_circle(center + facing * 0.02, facing, radius), color, eye)


func draw_line(from: Vector3, to: Vector3, color: Color, eye: Vector3) -> void:
	_draw_ribbon(PackedVector3Array([from, to]), color, eye)


func _get_circle(center: Vector3, normal: Vector3, radius: float) -> PackedVector3Array:
	var side: Vector3 = normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.UP).normalized()
	var other: Vector3 = normal.cross(side)
	var points := PackedVector3Array()
	for i: int in CIRCLE_POINTS + 1:
		var angle: float = TAU * i / CIRCLE_POINTS
		points.append(center + (side * cos(angle) + other * sin(angle)) * radius)
	return points


func _draw_ribbon(points: PackedVector3Array, color: Color, eye: Vector3) -> void:
	var target: ImmediateMesh = mesh
	target.clear_surfaces()
	target.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	target.surface_set_color(color)
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var side: Vector3 = (b - a).cross(eye - a).normalized() * WIDTH_M * 0.5
		for vertex: Vector3 in [a - side, a + side, b + side, a - side, b + side, b - side]:
			target.surface_add_vertex(vertex)
	target.surface_end()
