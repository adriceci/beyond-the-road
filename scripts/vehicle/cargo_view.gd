class_name CargoView
extends Node3D
## Lo que se ve en la caja del vehículo: un montón por material, con su volumen real, y las
## cajas de mercancía. Es solo un dibujo: el peso ya lo tiene el vehículo.

## Parte del volumen de su caja que ocupa un montón con los lados inclinados.
const HEAP_FILL: float = 0.77
## Peso de cada caja y sitio que ocupa, con su holgura. Van junto a la cabina.
const CRATE_KG: float = 25.0
const CRATE_SPACE := Vector3(0.32, 0.26, 0.31)
const CRATES_PER_ROW: int = 3
const CRATES_HIGH: int = 2

## Ancho (x) y largo (z) útiles de la caja, en metros. El origen es su fondo.
@export var bed_size: Vector2 = Vector2(1.0, 0.95)

var _crate_material: StandardMaterial3D


func _init() -> void:
	# El color de las cajas va en sus vértices.
	_crate_material = _create_material(Color.WHITE)
	_crate_material.vertex_color_use_as_albedo = true


func show_cargo(cargo: MaterialInventory, palette: MaterialPalette) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var volumes: Dictionary[int, float] = {}
	var total: float = 0.0
	var start: float = -bed_size.y * 0.5
	for id: int in cargo.get_material_ids():
		if palette.is_goods(id):
			start += _add_crates(ceili(cargo.get_mass(id) / CRATE_KG), start)
			continue
		volumes[id] = cargo.get_mass(id) / palette.find(id).loose_density
		total += volumes[id]
	var free_length: float = bed_size.y * 0.5 - start
	var offset: float = start
	for id: int in volumes:
		var length: float = free_length * volumes[id] / total
		var heap := MeshInstance3D.new()
		heap.mesh = _create_heap(palette.find(id).get_visible_color(cargo.get_moisture(id)))
		heap.scale = Vector3(bed_size.x, total / (bed_size.x * free_length * HEAP_FILL), length)
		heap.position = Vector3(0.0, heap.scale.y * 0.5, offset + length * 0.5)
		add_child(heap)
		offset += length


## Apila las cajas a partir de start. Devuelve el largo que ocupan.
func _add_crates(count: int, start: float) -> float:
	var mesh: Mesh = ForestMeshes.build("supply_crate")
	var rows: int = ceili(float(count) / (CRATES_PER_ROW * CRATES_HIGH))
	for i: int in count:
		# Primero se llena el suelo de la caja y luego se apila.
		var on_floor: int = i % (CRATES_PER_ROW * rows)
		var crate := MeshInstance3D.new()
		crate.mesh = mesh
		crate.material_override = _crate_material
		crate.position = Vector3((on_floor % CRATES_PER_ROW - 1) * CRATE_SPACE.x,
				i / (CRATES_PER_ROW * rows) * CRATE_SPACE.y,
				start + (on_floor / CRATES_PER_ROW + 0.5) * CRATE_SPACE.z)
		add_child(crate)
	return rows * CRATE_SPACE.z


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
	tool.set_material(_create_material(color))
	return tool.commit()


func _create_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
