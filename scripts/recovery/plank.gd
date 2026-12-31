class_name Plank
extends StaticBody3D
## Plancha de tracción puesta en el suelo. Las ruedas la pisan en lugar del barro, así que
## agarran y no lo hunden. El origen es su cara de abajo y el largo va según Z.

const SIZE := Vector3(0.38, 0.045, 1.5)
## Adherencia de un neumático sobre los tacos.
const FRICTION: float = 0.95
const MODEL: PackedScene = preload("res://resources/models/traction_plank.glb")

## Centro (X, Z) y giro con los que se ha puesto. La altura sale del suelo.
var place: Vector2
var yaw: float


static func create(at: Vector2, turn: float) -> Plank:
	var result := Plank.new()
	result.place = at
	result.yaw = turn
	# La misma capa que las piedras: solo la notan las ruedas.
	result.collision_layer = Stone.LAYER
	result.collision_mask = 0
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	node.shape = shape
	node.position.y = SIZE.y * 0.5
	result.add_child(node)
	result.add_child(MODEL.instantiate())
	return result


## Indica si un punto (X, Z) cae encima, con un margen alrededor.
func covers(point: Vector2, margin: float = 0.0) -> bool:
	var local: Vector2 = (point - place).rotated(yaw)
	return absf(local.x) <= SIZE.x * 0.5 + margin and absf(local.y) <= SIZE.z * 0.5 + margin
