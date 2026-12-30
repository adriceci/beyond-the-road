class_name TerrainCollisionBuilder
extends RefCounted
## Mantiene la colisión de un chunk a partir de sus datos canónicos. Es el único
## lugar que conoce el tipo de forma usado (ver ADR-0001).

var _shape: HeightMapShape3D
## Alturas divididas por la separación. La forma separa sus muestras 1 unidad, así
## que se escala el nodo; la escala debe ser uniforme y afecta también a la altura.
var _scaled_heights: PackedFloat32Array


func _init(target: CollisionShape3D, resolution: int, spacing: float) -> void:
	_scaled_heights.resize(resolution * resolution)
	_shape = HeightMapShape3D.new()
	_shape.map_width = resolution
	_shape.map_depth = resolution
	target.shape = _shape
	target.scale = Vector3.ONE * spacing


## Calcula las alturas de la forma. Puede llamarse desde otro hilo. Las zonas están en
## muestras locales y deben quedar dentro del chunk.
func prepare(data: TerrainChunkData, regions: Array[Rect2i]) -> void:
	for region: Rect2i in regions:
		for z: int in range(region.position.y, region.end.y):
			for x: int in range(region.position.x, region.end.x):
				var index: int = z * data.resolution + x
				_scaled_heights[index] = data.heights[index] / data.sample_spacing


## Lleva las alturas al motor de física.
func upload() -> void:
	_shape.map_data = _scaled_heights
