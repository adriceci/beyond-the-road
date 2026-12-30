class_name RockModel
extends RefCounted
## Roca a la que el pico va quitando trozos. Cada golpe le resta una esfera con centro en
## el punto golpeado. Todo va en las medidas de una roca de tamaño 1.
##
## La superficie se describe por su distancia al centro en cada dirección, así que un
## golpe solo puede acercarla.

const CENTER := Vector3(0.0, 0.1, 0.0)
## Cada cara se parte en cuatro tantas veces como esto, para que se note el hueco.
const DETAIL: int = 3
const MIN_RADIUS_M: float = 0.06
## Piedra recién rota, más clara.
const FRESH_STONE := Color(0.62, 0.6, 0.55)

static var _bases: Dictionary[String, Array] = {}

## Triángulos: tres vértices por cara.
var faces: PackedVector3Array
var _colors: PackedColorArray
var _fresh: PackedByteArray


func _init(model: String) -> void:
	if not _bases.has(model):
		var base: PackedVector3Array = ForestMeshes.get_rock_faces(model)[0]
		var colors: PackedColorArray = ForestMeshes.get_rock_faces(model)[1]
		for i: int in DETAIL:
			base = _subdivide(base)
			colors = _repeat_colors(colors)
		_bases[model] = [base, colors]
	faces = (_bases[model][0] as PackedVector3Array).duplicate()
	_colors = _bases[model][1]
	_fresh.resize(faces.size())


## Quita lo que queda dentro de una esfera.
func carve(center: Vector3, radius: float) -> void:
	var to_hit: Vector3 = center - CENTER
	var distance: float = maxf(to_hit.length(), radius + MIN_RADIUS_M)
	to_hit = to_hit.normalized() * distance
	var outside: float = distance * distance - radius * radius
	for i: int in faces.size():
		var offset: Vector3 = faces[i] - CENTER
		var length: float = offset.length()
		var along: float = offset.dot(to_hit) / length
		var inside: float = along * along - outside
		if along <= 0.0 or inside <= 0.0:
			continue
		var entry: float = maxf(along - sqrt(inside), MIN_RADIUS_M)
		if entry < length - 0.0001:
			faces[i] = CENTER + offset * (entry / length)
			_fresh[i] = 1


func build_mesh() -> ArrayMesh:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var vertices: PackedVector3Array = faces.duplicate()
	normals.resize(vertices.size())
	colors.resize(vertices.size())
	for i: int in range(0, vertices.size(), 3):
		var normal: Vector3 = (vertices[i + 2] - vertices[i]).cross(vertices[i + 1] - vertices[i]).normalized()
		if normal.dot(vertices[i] + vertices[i + 1] + vertices[i + 2] - CENTER * 3.0) < 0.0:
			normal = -normal
			var swap: Vector3 = vertices[i + 1]
			vertices[i + 1] = vertices[i + 2]
			vertices[i + 2] = swap
		var fresh: bool = _fresh[i] + _fresh[i + 1] + _fresh[i + 2] >= 2
		for k: int in 3:
			normals[i + k] = normal
			colors[i + k] = FRESH_STONE.srgb_to_linear() if fresh else _colors[i]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Cada cara partida en cuatro conserva el color de la entera.
static func _repeat_colors(source: PackedColorArray) -> PackedColorArray:
	var result := PackedColorArray()
	for i: int in range(0, source.size(), 3):
		for k: int in 12:
			result.append(source[i])
	return result


static func _subdivide(source: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i: int in range(0, source.size(), 3):
		var a: Vector3 = source[i]
		var b: Vector3 = source[i + 1]
		var c: Vector3 = source[i + 2]
		var ab: Vector3 = (a + b) * 0.5
		var bc: Vector3 = (b + c) * 0.5
		var ca: Vector3 = (c + a) * 0.5
		result.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
	return result
