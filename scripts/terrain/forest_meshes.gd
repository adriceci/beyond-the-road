class_name ForestMeshes
extends RefCounted
## Modelos sencillos de caras planas: dos abetos y una roca. El color va en los vértices.

const SIDES: int = 7
## Hasta dónde llega el tronco de un árbol en pie. Por encima lo tapa la copa.
const TRUNK_TOP_M: float = 2.3
const KERF_HEIGHT_M: float = 0.06
## Lo que asoma la ranura, respecto al grosor del tronco.
const KERF_SCALE: float = 1.04
const BARK := Color(0.33, 0.23, 0.15)
const CUT_WOOD := Color(0.72, 0.56, 0.36)
const STONE := Color(0.47, 0.45, 0.41)
## Copas de cada abeto: altura de la base, radio y alto de cada cono, y color.
const SLIM: Array = [[1.5, 1.0, 1.7, Color(0.17, 0.28, 0.16)], [2.6, 0.78, 1.6, Color(0.2, 0.32, 0.18)],
	[3.6, 0.52, 1.5, Color(0.24, 0.37, 0.2)]]
const WIDE: Array = [[1.4, 1.25, 1.6, Color(0.2, 0.29, 0.15)], [2.4, 0.9, 1.5, Color(0.25, 0.35, 0.18)]]


static func build(kind: Obstacle.Kind) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == Obstacle.Kind.ROCK:
		_add_rock(tool)
	else:
		_add_trunk(tool, -Forest.BURIED_M, TRUNK_TOP_M)
		_add_branches(tool, kind, 0.0)
	return tool.commit()


## Tronco cortado que empieza en el origen y sube length, en metros de un árbol de tamaño 1.
## cut_height es la altura del árbol a la que empieza, para poner las ramas en su sitio.
static func build_log(kind: Obstacle.Kind, length: float, branches: bool,
		cut_height: float = 0.0) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_trunk(tool, 0.0, length)
	if branches:
		_add_branches(tool, kind, cut_height)
	return tool.commit()


## Ranura de un corte a medias, centrada en el origen. depth va de 0 a 1 y angle dice por qué
## lado entra. Es madera clara que asoma un poco del tronco. Las medidas son metros reales.
static func build_kerf(radius: float, depth: float, angle: float) -> ArrayMesh:
	var outline := PackedVector2Array()
	for i: int in SIDES:
		outline.append(Vector2.from_angle(i * TAU / SIDES) * radius * KERF_SCALE)
	var reach: float = radius * KERF_SCALE
	var way: Vector2 = Vector2.from_angle(angle)
	var side: Vector2 = way.orthogonal() * reach * 2.0
	var near: Vector2 = way * reach * 1.1
	var far: Vector2 = way * reach * (1.0 - 2.0 * clampf(depth, 0.02, 1.0))
	var parts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(outline,
			PackedVector2Array([near - side, near + side, far + side, far - side]))
	if parts.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector3.UP * KERF_HEIGHT_M * 0.5
	var part: PackedVector2Array = parts[0]
	var middle := Vector2.ZERO
	for point: Vector2 in part:
		middle += point / part.size()
	var center := Vector3(middle.x, 0.0, middle.y)
	for i: int in part.size():
		var a := Vector3(part[i].x, 0.0, part[i].y)
		var next: Vector2 = part[(i + 1) % part.size()]
		var b := Vector3(next.x, 0.0, next.y)
		# El sentido del contorno depende del recorte.
		if (a - center).cross(b - center).y > 0.0:
			var swap: Vector3 = a
			a = b
			b = swap
		_add_face(tool, a + half, a - half, b - half, CUT_WOOD)
		_add_face(tool, a + half, b - half, b + half, CUT_WOOD)
		_add_face(tool, center + half, a + half, b + half, CUT_WOOD)
		_add_face(tool, center - half, b - half, a - half, CUT_WOOD)
	return tool.commit()


## Altura de la punta de la copa.
static func get_tree_height(kind: Obstacle.Kind) -> float:
	var top: Array = SLIM[-1] if kind == Obstacle.Kind.SLIM_FIR else WIDE[-1]
	return top[0] + top[2]


## Altura a la que empieza la copa.
static func get_crown_height(kind: Obstacle.Kind) -> float:
	return SLIM[0][0] if kind == Obstacle.Kind.SLIM_FIR else WIDE[0][0]


static func _add_trunk(tool: SurfaceTool, from: float, to: float) -> void:
	var radius: float = ForestGenerator.TRUNK_RADIUS_M
	var bottom := Vector3.UP * from
	var top := Vector3.UP * to
	for i: int in SIDES:
		var a := Vector3(cos(i * TAU / SIDES), 0.0, sin(i * TAU / SIDES)) * radius
		var b := Vector3(cos((i + 1) * TAU / SIDES), 0.0, sin((i + 1) * TAU / SIDES)) * radius
		_add_face(tool, a + top, a + bottom, b + bottom, BARK)
		_add_face(tool, a + top, b + bottom, b + top, BARK)
		_add_face(tool, top, a + top, b + top, CUT_WOOD)
		_add_face(tool, bottom, b + bottom, a + bottom, CUT_WOOD)


## Copa del árbol, bajada una altura. La de un árbol caído enseña la base, así que se
## oscurece menos.
static func _add_branches(tool: SurfaceTool, kind: Obstacle.Kind, lower: float) -> void:
	var cones: Array = SLIM if kind == Obstacle.Kind.SLIM_FIR else WIDE
	for i: int in cones.size():
		_add_cone(tool, cones[i][0] - lower, cones[i][1], cones[i][2], cones[i][3], 0.4 * i,
				0.45 if lower == 0.0 else 0.15)


static func get_rock_points() -> PackedVector3Array:
	var points := PackedVector3Array([Vector3(0.08, 0.62, -0.05), Vector3(-0.22, 0.52, 0.16)])
	var radii: Array[float] = [1.0, 0.86, 1.05, 0.9, 1.08, 0.84, 0.96]
	for i: int in SIDES:
		var outward := Vector3(cos(i * TAU / SIDES), 0.0, sin(i * TAU / SIDES)) \
				* radii[i] * ForestGenerator.ROCK_RADIUS_M
		points.append(outward + Vector3.DOWN * 0.35)
		points.append(outward * 0.86 + Vector3.UP * (0.3 + 0.12 * sin(i * 2.4)))
	return points


## Cono sin base de caras planas.
static func _add_cone(tool: SurfaceTool, from: float, radius: float, height: float,
		color: Color, turn: float, shade: float = 0.45) -> void:
	var top := Vector3(0.0, from + height, 0.0)
	for i: int in SIDES:
		var a: float = turn + i * TAU / SIDES
		var b: float = turn + (i + 1) * TAU / SIDES
		_add_face(tool, top, Vector3(cos(a) * radius, from, sin(a) * radius),
				Vector3(cos(b) * radius, from, sin(b) * radius), color)
		# Cara inferior, más oscura: se ve al mirar desde debajo.
		if from > 0.0:
			_add_face(tool, Vector3(0.0, from, 0.0), Vector3(cos(b) * radius, from, sin(b) * radius),
					Vector3(cos(a) * radius, from, sin(a) * radius), color.darkened(shade))


static func _add_rock(tool: SurfaceTool) -> void:
	var faces: PackedVector3Array = get_rock_faces()
	for i: int in range(0, faces.size(), 3):
		_add_face(tool, faces[i], faces[i + 1], faces[i + 2], STONE)


## Las caras del casco convexo, las mismas con las que se choca.
static func get_rock_faces() -> PackedVector3Array:
	return _get_hull_faces(get_rock_points())


## Caras de un casco convexo pequeño, por fuerza bruta.
static func _get_hull_faces(points: PackedVector3Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for a: int in points.size():
		for b: int in range(a + 1, points.size()):
			for c: int in range(b + 1, points.size()):
				var plane := Plane(points[a], points[b], points[c])
				var above: bool = false
				var below: bool = false
				for point: Vector3 in points:
					var distance: float = plane.distance_to(point)
					above = above or distance > 1e-5
					below = below or distance < -1e-5
				if above != below:
					faces.append_array([points[a], points[b], points[c]])
	return faces


## Añade un triángulo visto desde fuera, sea cual sea el orden de sus vértices.
static func _add_face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var center := Vector3(0.0, 0.1, 0.0) if color == STONE else Vector3(0.0, a.y, 0.0)
	if color == STONE and normal.dot((a + b + c) / 3.0 - center) < 0.0:
		normal = -normal
		var swap: Vector3 = b
		b = c
		c = swap
	tool.set_normal(normal)
	tool.set_color(color)
	for vertex: Vector3 in [a, b, c]:
		tool.add_vertex(vertex)
