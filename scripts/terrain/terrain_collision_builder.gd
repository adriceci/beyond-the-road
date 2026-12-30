class_name TerrainCollisionBuilder
extends RefCounted
## Convierte los datos canónicos de un chunk en su colisión. Es el único lugar que
## conoce el tipo de forma usado (ver ADR-0001).


## Actualiza la forma del nodo, creándola si todavía no existe.
static func apply(data: TerrainChunkData, target: CollisionShape3D) -> void:
	var shape: HeightMapShape3D = target.shape as HeightMapShape3D
	if shape == null:
		shape = HeightMapShape3D.new()
	if shape.map_width != data.resolution or shape.map_depth != data.resolution:
		shape.map_width = data.resolution
		shape.map_depth = data.resolution

	# La forma separa sus muestras 1 unidad, así que se escala el nodo. La escala
	# debe ser uniforme y afecta también a la altura: por eso se compensa.
	var scaled_heights: PackedFloat32Array = data.heights.duplicate()
	for i: int in scaled_heights.size():
		scaled_heights[i] /= data.sample_spacing
	shape.map_data = scaled_heights
	target.scale = Vector3.ONE * data.sample_spacing
	target.shape = shape
