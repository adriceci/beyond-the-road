class_name TerrainCollisionBuilder
extends RefCounted
## Mantiene la colisión de un chunk a partir de sus datos canónicos. Es el único
## lugar que conoce el tipo de forma usado (ver ADR-0001).

## Null si la zona no está cargada.
var _shape: HeightMapShape3D
var _target: CollisionShape3D
var _resolution: int
## Alturas divididas por la separación. La forma separa sus muestras 1 unidad, así
## que se escala el nodo; la escala debe ser uniforme y afecta también a la altura.
var _scaled_heights: PackedFloat32Array


func _init(target: CollisionShape3D, resolution: int, spacing: float) -> void:
	_scaled_heights.resize(resolution * resolution)
	_target = target
	_resolution = resolution
	target.scale = Vector3.ONE * spacing
	set_loaded(true)


func is_loaded() -> bool:
	return _shape != null


## Crea o quita la forma. Las alturas se conservan y siguen al día.
func set_loaded(value: bool) -> void:
	if value == is_loaded():
		return
	_shape = null
	if value:
		_shape = HeightMapShape3D.new()
		_shape.map_width = _resolution
		_shape.map_depth = _resolution
		_shape.map_data = _scaled_heights
	_target.shape = _shape


## Calcula las alturas de la forma. Puede llamarse desde otro hilo. Las zonas están en
## muestras locales y deben quedar dentro del chunk.
func prepare(data: TerrainChunkData, regions: Array[Rect2i]) -> void:
	for region: Rect2i in regions:
		for z: int in range(region.position.y, region.end.y):
			for x: int in range(region.position.x, region.end.x):
				var index: int = z * data.resolution + x
				_scaled_heights[index] = data.heights[index] / data.sample_spacing


## Lleva las alturas al motor de física, si la zona está cargada.
func upload() -> void:
	if _shape != null:
		_shape.map_data = _scaled_heights
