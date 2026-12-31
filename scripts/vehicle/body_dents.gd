class_name BodyDents
extends RefCounted
## Abolladuras de la carrocería. No cambian cómo se conduce: enseñan los golpes que se ha
## llevado. Los vértices de la chapa cercanos a cada golpe se hunden hacia donde empujó.

## Choque más flojo que marca la chapa, en m/s, y lo que se hunde por cada m/s más.
const MIN_CHANGE: float = 1.3
const DEPTH_PER_SPEED: float = 0.035
const MAX_DEPTH_M: float = 0.15
const RADIUS_M: float = 0.5
const MAX_DENTS: int = 12
const PRICE_PER_DENT: int = 15
## Lo que se abolla. Los cristales y las ruedas, no.
const PARTS: Array[String] = ["Chassis", "DoorLeft", "DoorRight", "Tailgate"]
const GLASS: String = "Glass"

## Punto de cada golpe y hacia dónde y cuánto hundió, en los ejes del vehículo.
var places := PackedVector3Array()
var pushes := PackedVector3Array()

var _model: Node3D
var _originals: Dictionary[MeshInstance3D, Mesh] = {}


func setup(model: Node3D) -> void:
	_model = model
	_originals.clear()
	for part: String in PARTS:
		var view: MeshInstance3D = model.find_child(part, true, false) as MeshInstance3D
		if view != null:
			_originals[view] = view.mesh
	_reshape()


## change es el cambio de velocidad en el golpe y place dónde ha sido, en los ejes del vehículo.
func hit(place: Vector3, change: Vector3) -> void:
	var over: float = change.length() - MIN_CHANGE
	if over <= 0.0:
		return
	var push: Vector3 = change.normalized() * minf(over * DEPTH_PER_SPEED, MAX_DEPTH_M)
	# Un golpe repetido en el mismo sitio lo hunde más, hasta el límite.
	for i: int in places.size():
		if places[i].distance_to(place) < RADIUS_M * 0.5:
			pushes[i] = (pushes[i] + push).limit_length(MAX_DEPTH_M)
			_reshape()
			return
	if places.size() >= MAX_DENTS:
		places.remove_at(0)
		pushes.remove_at(0)
	places.append(place)
	pushes.append(push)
	_reshape()


func get_price() -> int:
	return places.size() * PRICE_PER_DENT


func repair() -> void:
	places.clear()
	pushes.clear()
	_reshape()


func to_dictionary() -> Dictionary:
	return {"places": places.duplicate(), "pushes": pushes.duplicate()}


static func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("places") is PackedVector3Array and state.get("pushes") is PackedVector3Array
			and state["places"].size() == state["pushes"].size() and state["places"].size() <= MAX_DENTS):
		return false
	return Array(state["places"] + state["pushes"]).all(func(point: Vector3) -> bool: return point.is_finite())


func restore(state: Dictionary) -> void:
	places = state["places"].duplicate()
	pushes = state["pushes"].duplicate()
	_reshape()


func _reshape() -> void:
	for view: MeshInstance3D in _originals:
		if is_instance_valid(view):
			view.mesh = _originals[view] if places.is_empty() else _build(view, _originals[view])


func _build(view: MeshInstance3D, original: Mesh) -> Mesh:
	var to_vehicle: Transform3D = Transform3D.IDENTITY
	var node: Node3D = view
	while node != null and node != _model:
		to_vehicle = node.transform * to_vehicle
		node = node.get_parent() as Node3D
	var back: Basis = to_vehicle.basis.inverse()
	var result := ArrayMesh.new()
	for surface: int in original.get_surface_count():
		var arrays: Array = original.surface_get_arrays(surface)
		var material: Material = original.surface_get_material(surface)
		if material == null or not material.resource_name.contains(GLASS):
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i: int in vertices.size():
				var point: Vector3 = to_vehicle * vertices[i]
				var push: Vector3 = Vector3.ZERO
				for n: int in places.size():
					var near: float = 1.0 - point.distance_to(places[n]) / RADIUS_M
					if near > 0.0:
						# Algo desigual, para que parezca chapa y no goma.
						push += pushes[n] * near * (1.5 + sin(point.x * 31.0 + point.y * 47.0 + point.z * 23.0) * 0.5)
				if push != Vector3.ZERO:
					vertices[i] += back * push
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = _get_normals(vertices, arrays[Mesh.ARRAY_INDEX], arrays[Mesh.ARRAY_NORMAL])
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, material)
	return result


func _get_normals(vertices: PackedVector3Array, indices: Variant, old: PackedVector3Array) -> PackedVector3Array:
	if not indices is PackedInt32Array:
		return old
	var result := PackedVector3Array()
	result.resize(vertices.size())
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var normal: Vector3 = (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		result[a] += normal
		result[b] += normal
		result[c] += normal
	for i: int in result.size():
		result[i] = result[i].normalized() if result[i].length_squared() > 0.0 else old[i]
	return result
