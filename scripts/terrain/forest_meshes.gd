class_name ForestMeshes
extends RefCounted
## Mallas de los árboles, los troncos, los tocones y las rocas. Las piezas salen de los modelos
## de resources/models y aquí se juntan y se ajustan de largo. El color va en los vértices.

## Caras del tronco. Las ranuras de los cortes tienen que coincidir con ellas.
const SIDES: int = 7
const KERF_HEIGHT_M: float = 0.06
## Lo que asoma la ranura, respecto al grosor del tronco.
const KERF_SCALE: float = 1.04
const CUT_WOOD := Color(0.72, 0.56, 0.36)
const MODEL_PATH: String = "res://resources/models/%s.glb"
const TREES: Dictionary[int, String] = {
	Obstacle.Kind.SLIM_FIR: "fir_slim", Obstacle.Kind.WIDE_FIR: "fir_wide", Obstacle.Kind.LEAFY: "leafy",
	Obstacle.Kind.SLIM_THIN: "fir_slim_thin", Obstacle.Kind.WIDE_THIN: "fir_wide_thin",
	Obstacle.Kind.LEAFY_THIN: "leafy_thin",
}
const ROCKS: Array[String] = ["rock_a", "rock_b", "rock_c"]
const STONES: Array[String] = ["stone_a", "stone_b"]
## Altura del modelo del tocón, sin estirar.
const STUMP_MODEL_M: float = 0.3
## Alturas a las que empieza la copa de cada árbol (x) y a las que acaba (y).
const CROWNS: Dictionary[int, Vector2] = {
	Obstacle.Kind.SLIM_FIR: Vector2(1.5, 5.1), Obstacle.Kind.WIDE_FIR: Vector2(1.4, 3.9),
	Obstacle.Kind.LEAFY: Vector2(1.5, 4.1), Obstacle.Kind.SLIM_THIN: Vector2(1.5, 4.75),
	Obstacle.Kind.WIDE_THIN: Vector2(1.5, 3.5), Obstacle.Kind.LEAFY_THIN: Vector2(1.5, 3.8),
}

## Piezas ya leídas de cada modelo: nombre y datos de su malla.
static var _models: Dictionary[String, Dictionary] = {}
static var _meshes: Dictionary[String, ArrayMesh] = {}


## Modelo entero en una sola malla, que comparten todas sus copias.
static func build(model: String) -> ArrayMesh:
	if not _meshes.has(model):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: String in _get_parts(model):
			_add_part(tool, model, part, _get_parts(model)[part]["offset"])
		_meshes[model] = tool.commit()
	return _meshes[model]


## La forma de un modelo sin sus colores, para lo que colorea un shader. Hay cientos de miles
## de copias, así que se queda con los vértices justos.
static func build_shape(model: String, normals: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Dictionary in _get_parts(model).values():
		var arrays: Array = part["arrays"]
		for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			if normals:
				tool.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
			tool.add_vertex(arrays[Mesh.ARRAY_VERTEX][i])
	tool.index()
	return tool.commit()


## Elige uno de varios modelos. Con el mismo giro, siempre el mismo: así una partida cargada
## conserva la forma de cada roca.
static func pick(models: Array[String], yaw: float) -> String:
	return models[int(absf(yaw) * 1000.0) % models.size()]


## Tronco cortado que empieza en el origen y sube length, en metros de un árbol de tamaño 1.
## cut_height es la altura del árbol a la que empieza, para poner las ramas en su sitio.
static func build_log(kind: Obstacle.Kind, length: float, branches: bool,
		cut_height: float = 0.0) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_part(tool, "log", "Bark", Vector3.UP * length * 0.5, length)
	_add_part(tool, "log", "EndBase", Vector3.ZERO)
	_add_part(tool, "log", "EndTop", Vector3.UP * length)
	if branches:
		_add_part(tool, TREES[kind], "Crown", Vector3.UP * (CROWNS[kind].x - cut_height))
	return tool.commit()


## Tocón con sus raíces, cortado a height metros del suelo en un árbol de tamaño 1.
static func build_stump(height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_part(tool, "stump", "Roots", Vector3.ZERO)
	_add_part(tool, "stump", "Bark", Vector3.ZERO, height / STUMP_MODEL_M)
	_add_part(tool, "stump", "Top", Vector3.UP * height)
	return tool.commit()


## Triángulos de una roca, tres vértices por cara, y el color de cada vértice.
static func get_rock_faces(model: String) -> Array:
	var arrays: Array = _get_parts(model)["Rock"]["arrays"]
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR]]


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
		_add_face(tool, a + half, a - half, b - half)
		_add_face(tool, a + half, b - half, b + half)
		_add_face(tool, center + half, a + half, b + half)
		_add_face(tool, center - half, b - half, a - half)
	return tool.commit()


## Altura de la punta de la copa.
static func get_tree_height(kind: Obstacle.Kind) -> float:
	return CROWNS[kind].y


## Altura a la que empieza la copa.
static func get_crown_height(kind: Obstacle.Kind) -> float:
	return CROWNS[kind].x


## Contorno con el que chocan todas las rocas y las piedras. Sus modelos caben dentro.
static func get_rock_points() -> PackedVector3Array:
	var points := PackedVector3Array([Vector3(0.08, 0.62, -0.05), Vector3(-0.22, 0.52, 0.16)])
	var radii: Array[float] = [1.0, 0.86, 1.05, 0.9, 1.08, 0.84, 0.96]
	for i: int in SIDES:
		var outward := Vector3(cos(i * TAU / SIDES), 0.0, sin(i * TAU / SIDES)) \
				* radii[i] * ForestGenerator.ROCK_RADIUS_M
		points.append(outward + Vector3.DOWN * 0.35)
		points.append(outward * 0.86 + Vector3.UP * (0.3 + 0.12 * sin(i * 2.4)))
	return points


## Piezas de un modelo por su nombre, cada una con su sitio y sus vértices sin índices.
static func _get_parts(model: String) -> Dictionary:
	if _models.has(model):
		return _models[model]
	var parts: Dictionary = {}
	var scene: Node = (load(MODEL_PATH % model) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		var tool := SurfaceTool.new()
		tool.create_from(node.mesh, 0)
		tool.deindex()
		parts[String(node.name)] = {"offset": node.position, "arrays": tool.commit_to_arrays()}
	scene.free()
	_models[model] = parts
	return parts


## Añade una pieza en offset. stretch la alarga hacia arriba desde su origen.
static func _add_part(tool: SurfaceTool, model: String, part: String, offset: Vector3,
		stretch: float = 1.0) -> void:
	var arrays: Array = _get_parts(model)[part]["arrays"]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i: int in vertices.size():
		tool.set_normal((normals[i] / Vector3(1.0, stretch, 1.0)).normalized())
		tool.set_color(colors[i])
		tool.add_vertex(vertices[i] * Vector3(1.0, stretch, 1.0) + offset)


## Triángulo de madera recién cortada. Los colores de los vértices van sin corregir.
static func _add_face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.set_normal((c - a).cross(b - a).normalized())
	tool.set_color(CUT_WOOD.srgb_to_linear())
	for vertex: Vector3 in [a, b, c]:
		tool.add_vertex(vertex)
