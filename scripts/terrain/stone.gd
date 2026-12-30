class_name Stone
extends StaticBody3D
## Piedra pequeña: del camino o arrancada de una roca. El vehículo le pasa por encima y la
## hunde. El origen está a ras de suelo cuando se coloca; parte de ella queda enterrada.

## Capa propia: solo la notan las ruedas. El personaje y los troncos no tropiezan.
const LAYER: int = 64
## Medidas de una piedra de tamaño 1, que es una roca: lo que queda bajo el origen y encima.
const BELOW: float = 0.35
const ABOVE: float = 0.62
## A partir de aquí no se dibuja: a esa distancia no se ve.
const VISIBLE_M: float = 90.0

static var _mesh: ArrayMesh

var size: float
var yaw: float
## Sitio de la roca de la que se ha arrancado, o infinito si es una piedra del camino.
var source: Vector2 = Vector2.INF
var radius: float
var model: MeshInstance3D


static func create(stone_size: float, stone_yaw: float, from: Vector2, material: Material) -> Stone:
	if _mesh == null:
		_mesh = ForestMeshes.build(Obstacle.Kind.ROCK)
	var result := Stone.new()
	result.size = stone_size
	result.yaw = stone_yaw
	result.source = from
	result.radius = ForestGenerator.ROCK_RADIUS_M * stone_size
	result.collision_layer = LAYER
	result.collision_mask = 0
	result.rotation.y = stone_yaw
	var points: PackedVector3Array = ForestMeshes.get_rock_points()
	for i: int in points.size():
		points[i] *= stone_size
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var node := CollisionShape3D.new()
	node.shape = shape
	result.add_child(node)
	result.model = MeshInstance3D.new()
	result.model.mesh = _mesh
	result.model.scale = Vector3.ONE * stone_size
	result.model.material_override = material
	result.model.visibility_range_end = VISIBLE_M
	result.add_child(result.model)
	return result


static func get_size_for(mass: float) -> float:
	return pow(mass / Obstacle.ROCK_MASS_KG, 1.0 / 3.0)


## En las manos no se ve en el suelo ni la notan las ruedas.
func set_held(value: bool) -> void:
	visible = not value
	collision_layer = 0 if value else LAYER


func is_held() -> bool:
	return not visible


func get_mass() -> float:
	return Obstacle.ROCK_MASS_KG * size * size * size


func is_chip() -> bool:
	return source.is_finite()


func get_bottom() -> float:
	return position.y - BELOW * size


func get_height() -> float:
	return (BELOW + ABOVE) * size
