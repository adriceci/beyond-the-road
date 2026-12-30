class_name Forest
extends Node3D
## Dibuja los árboles, los tocones y las rocas y les da colisión. Las ramas no chocan.

const OBSTACLE_LAYER: int = 8
const TRUNK_HEIGHT_M: float = 4.0
## Altura hasta la que choca una roca, algo por encima de lo que se ve.
const ROCK_WALL_M: float = 0.9
## Tronco que queda bajo tierra: las ruedas pueden bajar el suelo de alrededor.
const BURIED_M: float = 0.8
## El choque es algo más ancho que el tronco porque las ruedas sobresalen de la
## carrocería, que es lo que choca.
const COLLISION_MARGIN_M: float = 0.1

## Altura del tocón que queda al talar. El vehículo pasa por encima.
const STUMP_HEIGHT_M: float = 0.15
## Lo que mengua una roca justo antes de romperse.
const ROCK_SHRINK: float = 0.3

@export var shader: Shader = preload("res://resources/materials/forest.gdshader")

var _map: ObstacleMap
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _instances: Array[MultiMeshInstance3D] = []
var _material: ShaderMaterial
## Material de los troncos caídos. Se mueven, así que su tono no depende del sitio.
var log_material: ShaderMaterial
var _terrain: TerrainService
var _soil_depth: float
## Posición de cada obstáculo dentro de su MultiMesh.
var _slots: Array[int] = []
var _stump_body: StaticBody3D
var _stumps: Dictionary[Obstacle, Array] = {}


func setup(map: ObstacleMap) -> void:
	_map = map
	_material = ShaderMaterial.new()
	_material.shader = shader
	log_material = ShaderMaterial.new()
	log_material.shader = shader
	log_material.set_shader_parameter("fixed_shade", 0.5)
	_stump_body = StaticBody3D.new()
	_stump_body.name = "Stumps"
	_stump_body.collision_layer = TestVehicleController.WOOD_LAYER
	_stump_body.collision_mask = 0
	add_child(_stump_body)
	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = OBSTACLE_LAYER
	_body.collision_mask = 0
	var counts: Array[int] = [0, 0, 0]
	for obstacle: Obstacle in map.obstacles:
		_slots.append(counts[obstacle.kind])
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
	_terrain = terrain
	_soil_depth = soil_depth
	for obstacle: Obstacle in _map.obstacles:
		refresh_obstacle(obstacle)
	if _body.get_parent() == null:
		add_child(_body)


## Suelo original bajo un obstáculo.
func get_ground(obstacle: Obstacle) -> Vector3:
	var grid := Vector2i(_terrain.world_to_grid(obstacle.position).round())
	return Vector3(obstacle.position.x, _terrain.get_bedrock(grid) + _soil_depth, obstacle.position.y)


## Lleva el estado de un obstáculo a lo que se ve y a lo que choca.
func refresh_obstacle(obstacle: Obstacle) -> void:
	var ground: Vector3 = get_ground(obstacle)
	var turn := Basis(Vector3.UP, obstacle.yaw)
	var intact: bool = obstacle.state == Obstacle.State.INTACT
	# Una roca golpeada va menguando.
	var size: Vector3 = Vector3.ONE \
			* (obstacle.scale * (1.0 - ROCK_SHRINK * obstacle.damage) if intact else 0.0)
	_instances[obstacle.kind].multimesh.set_instance_transform(_slots[obstacle.index],
			Transform3D(turn.scaled(size), ground))
	var lift: float = TRUNK_HEIGHT_M * 0.5 - BURIED_M if obstacle.is_tree() else 0.0
	_shapes[obstacle.index].transform = Transform3D(turn, ground + Vector3.UP * lift)
	_shapes[obstacle.index].disabled = not intact
	for node: Node in _stumps.get(obstacle, []):
		node.queue_free()
	_stumps.erase(obstacle)
	if obstacle.state == Obstacle.State.STUMP:
		_add_stump(obstacle, ground)


func _add_stump(obstacle: Obstacle, ground: Vector3) -> void:
	var height: float = STUMP_HEIGHT_M + BURIED_M
	var center: Vector3 = ground + Vector3.UP * (STUMP_HEIGHT_M - height * 0.5)
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = obstacle.radius
	shape.height = height
	node.shape = shape
	node.position = center
	_stump_body.add_child(node)
	var model := MeshInstance3D.new()
	model.mesh = ForestMeshes.build_log(obstacle.kind, height / obstacle.scale, false)
	model.scale = Vector3.ONE * obstacle.scale
	model.position = center + Vector3.DOWN * height * 0.5
	model.material_override = _material
	add_child(model)
	_stumps[obstacle] = [node, model]


## Las ramas que están más cerca que esto y en el centro de la pantalla se vuelven casi
## transparentes, para que no tapen lo que se mira. Con 0 no se aplica.
func set_clear_distance(distance: float) -> void:
	_material.set_shader_parameter("clear_distance", distance)
	log_material.set_shader_parameter("clear_distance", distance)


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
