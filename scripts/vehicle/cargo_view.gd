class_name CargoView
extends Node3D
## Montones que se ven en la caja del vehículo, uno por material y con su volumen
## real. Son solo un dibujo: el peso ya lo tiene el vehículo.

## Parte del volumen de su caja que ocupa un montón con los lados inclinados.
const HEAP_FILL: float = 0.77

## Ancho (x) y largo (z) útiles de la caja, en metros. El origen es su fondo.
@export var bed_size: Vector2 = Vector2(1.0, 0.95)


func show_cargo(cargo: MaterialInventory, palette: MaterialPalette) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var volumes: Dictionary[int, float] = {}
	var total: float = 0.0
	for id: int in cargo.get_material_ids():
		volumes[id] = cargo.get_mass(id) / palette.find(id).loose_density
		total += volumes[id]
	var offset: float = -bed_size.y * 0.5
	for id: int in volumes:
		var length: float = bed_size.y * volumes[id] / total
		var heap := MeshInstance3D.new()
		heap.mesh = _create_heap(palette.find(id).get_visible_color(cargo.get_moisture(id)))
		heap.scale = Vector3(bed_size.x, total / (bed_size.x * bed_size.y * HEAP_FILL), length)
		heap.position = Vector3(0.0, heap.scale.y * 0.5, offset + length * 0.5)
		add_child(heap)
		offset += length


## Pirámide truncada que cabe en un cubo de 1 m.
func _create_heap(color: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i: int in 4:
		var a: Vector2 = corners[i] * 0.5
		var b: Vector2 = corners[(i + 1) % 4] * 0.5
		var low_a := Vector3(a.x, -0.5, a.y)
		var low_b := Vector3(b.x, -0.5, b.y)
		var high_a := Vector3(a.x * 0.75, 0.5, a.y * 0.75)
		var high_b := Vector3(b.x * 0.75, 0.5, b.y * 0.75)
		for vertex: Vector3 in [low_a, low_b, high_b, low_a, high_b, high_a,
				high_a, high_b, Vector3(0.0, 0.5, 0.0)]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	tool.set_material(material)
	return tool.commit()
