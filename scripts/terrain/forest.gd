class_name Forest
extends Node3D
## Dibuja los árboles y las rocas y les da colisión. Las ramas no chocan.

const OBSTACLE_LAYER: int = 8
const TRUNK_HEIGHT_M: float = 4.0
## Altura hasta la que choca una roca, algo por encima de lo que se ve.
const ROCK_WALL_M: float = 0.9
## Tronco que queda bajo tierra: las ruedas pueden bajar el suelo de alrededor.
const BURIED_M: float = 0.8
## El choque es algo más ancho que el tronco porque las ruedas sobresalen de la
## carrocería, que es lo que choca.
const COLLISION_MARGIN_M: float = 0.1

@export var shader: Shader = preload("res://resources/materials/forest.gdshader")

var _map: ObstacleMap
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _instances: Array[MultiMeshInstance3D] = []
var _material: ShaderMaterial


func setup(map: ObstacleMap) -> void:
	_map = map
	_material = ShaderMaterial.new()
	_material.shader = shader
	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = OBSTACLE_LAYER
	_body.collision_mask = 0
	var counts: Array[int] = [0, 0, 0]
	for obstacle: Obstacle in map.obstacles:
		counts[obstacle.kind] += 1
		var node := CollisionShape3D.new()
		node.shape = _create_shape(obstacle)
		_body.add_child(node)
		_shapes.append(node)
	for kind: int in counts.size():
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = ForestMeshes.build(kind)
		multimesh.instance_count = counts[kind]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = _material
		add_child(instance)
		_instances.append(instance)


## Apoya cada obstáculo en el suelo original, que se deduce de la roca del fondo. Así una
## partida con otro relieve los tiene a su altura.
func settle(terrain: TerrainService, soil_depth: float) -> void:
	var next: Array[int] = [0, 0, 0]
	for i: int in _map.obstacles.size():
		var obstacle: Obstacle = _map.obstacles[i]
		var grid := Vector2i(terrain.world_to_grid(obstacle.position).round())
		var ground := Vector3(obstacle.position.x, terrain.get_bedrock(grid) + soil_depth,
				obstacle.position.y)
		var turn := Basis(Vector3.UP, obstacle.yaw)
		_instances[obstacle.kind].multimesh.set_instance_transform(next[obstacle.kind],
				Transform3D(turn.scaled(Vector3.ONE * obstacle.scale), ground))
		next[obstacle.kind] += 1
		var lift: float = TRUNK_HEIGHT_M * 0.5 - BURIED_M if obstacle.is_tree() else 0.0
		_shapes[i].transform = Transform3D(turn, ground + Vector3.UP * lift)
	if _body.get_parent() == null:
		add_child(_body)


## Las ramas que están más cerca que esto y en el centro de la pantalla se vuelven casi
## transparentes, para que no tapen lo que se mira. Con 0 no se aplica.
func set_clear_distance(distance: float) -> void:
	_material.set_shader_parameter("clear_distance", distance)


func _create_shape(obstacle: Obstacle) -> Shape3D:
	if obstacle.is_tree():
		var trunk := CylinderShape3D.new()
		trunk.radius = obstacle.radius + COLLISION_MARGIN_M
		trunk.height = TRUNK_HEIGHT_M
		return trunk
	var rock := ConvexPolygonShape3D.new()
	var points: PackedVector3Array = ForestMeshes.get_rock_points()
	for i: int in points.size():
		points[i] *= obstacle.scale
	# Paredes verticales: si se inclinaran como la roca, el vehículo la treparía.
	for i: int in points.size():
		points.append(Vector3(points[i].x, ROCK_WALL_M, points[i].z))
	rock.points = points
	return rock
