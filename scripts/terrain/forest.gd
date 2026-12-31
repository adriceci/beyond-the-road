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

## Altura más baja a la que se puede talar. El vehículo pasa por encima de ese tocón.
const STUMP_HEIGHT_M: float = 0.15
## Altura más alta a la que llega la motosierra.
const MAX_CUT_HEIGHT_M: float = 1.6
## Lo que se inclina, en radianes, y sube un tocón a punto de salir.
const LOOSE_TILT: float = 0.2
const LOOSE_LIFT_M: float = 0.08

@export var shader: Shader = preload("res://resources/materials/forest.gdshader")

var _map: ObstacleMap
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _instances: Dictionary[String, MultiMeshInstance3D] = {}
var _material: ShaderMaterial
## Material de los troncos caídos. Se mueven, así que su tono no depende del sitio.
var log_material: ShaderMaterial
var _terrain: TerrainService
var _soil_depth: float
## Modelo de cada obstáculo y su posición dentro de la MultiMesh de ese modelo.
var _model_names: Array[String] = []
var _slots: Array[int] = []
var _stump_body: StaticBody3D
var _stumps: Dictionary[Obstacle, Array] = {}
## Rocas golpeadas: su forma, lo que se ve y cuántos golpes tiene ya hechos.
var _models: Dictionary[Obstacle, RockModel] = {}
var _model_nodes: Dictionary[Obstacle, MeshInstance3D] = {}
var _carved: Dictionary[Obstacle, int] = {}
var _last_hit: Dictionary[Obstacle, Vector4] = {}
var _cut_models: Dictionary[Obstacle, Array] = {}
## Para saber a qué punto de una roca se apunta.
var _aim_meshes: Dictionary[Obstacle, TriangleMesh] = {}
## Lo mismo para las rocas enteras, por modelo.
var _whole_rocks: Dictionary[String, TriangleMesh] = {}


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
	var counts: Dictionary[String, int] = {}
	for obstacle: Obstacle in map.obstacles:
		var model: String = ForestMeshes.TREES[obstacle.kind] if obstacle.is_tree() \
				else ForestMeshes.pick(ForestMeshes.ROCKS, obstacle.yaw)
		_model_names.append(model)
		_slots.append(counts.get(model, 0))
		counts[model] = _slots[-1] + 1
		var node := CollisionShape3D.new()
		node.shape = _create_shape(obstacle)
		_body.add_child(node)
		_shapes.append(node)
	for model: String in counts:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = ForestMeshes.build(model)
		multimesh.instance_count = counts[model]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = _material
		add_child(instance)
		_instances[model] = instance


## Pinta las hojas según la época y el sitio.
func set_look(look: ForestGenerator) -> void:
	for material: ShaderMaterial in [_material, log_material]:
		material.set_shader_parameter("leaf_from", look.leaf_from)
		material.set_shader_parameter("leaf_to", look.leaf_to)
		material.set_shader_parameter("needle_tint", look.needle_tint)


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
	# Una roca golpeada tiene su propio modelo, con los huecos.
	var shared: bool = intact and obstacle.hits.is_empty()
	var size: Vector3 = Vector3.ONE * (obstacle.scale if shared else 0.0)
	_refresh_rock(obstacle, intact and not shared)
	_instances[_model_names[obstacle.index]].multimesh.set_instance_transform(_slots[obstacle.index],
			Transform3D(turn.scaled(size), ground))
	var lift: float = TRUNK_HEIGHT_M * 0.5 - BURIED_M if obstacle.is_tree() else 0.0
	_shapes[obstacle.index].transform = Transform3D(turn, ground + Vector3.UP * lift)
	_shapes[obstacle.index].disabled = not intact
	refresh_cuts(obstacle)
	for node: Node in _stumps.get(obstacle, []):
		node.queue_free()
	_stumps.erase(obstacle)
	if obstacle.state == Obstacle.State.STUMP:
		_add_stump(obstacle, ground)


## Enseña los cortes a medias de un árbol o un tocón.
func refresh_cuts(obstacle: Obstacle) -> void:
	for node: Node in _cut_models.get(obstacle, []):
		node.queue_free()
	_cut_models.erase(obstacle)
	if obstacle.cuts.is_empty():
		return
	var models: Array = []
	for wood_cut: Vector3 in obstacle.cuts:
		var model := MeshInstance3D.new()
		model.mesh = ForestMeshes.build_kerf(obstacle.radius, wood_cut.y, wood_cut.z)
		model.transform = Transform3D(Basis(Vector3.UP, obstacle.yaw),
				get_ground(obstacle) + Vector3.UP * wood_cut.x)
		model.material_override = _material
		add_child(model)
		models.append(model)
	_cut_models[obstacle] = models


## Transform de una roca: de sus medidas a las del mundo.
func get_rock_transform(rock: Obstacle) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rock.yaw).scaled(Vector3.ONE * rock.scale), get_ground(rock))


## Punto de la superficie de una roca que encuentra un rayo, con position y normal en el
## mundo. Vacío si no la toca.
func intersect_rock(rock: Obstacle, from: Vector3, direction: Vector3) -> Dictionary:
	var model: String = _model_names[rock.index]
	if not _whole_rocks.has(model):
		_whole_rocks[model] = ForestMeshes.build(model).generate_triangle_mesh()
	var place: Transform3D = get_rock_transform(rock)
	var inverse: Transform3D = place.affine_inverse()
	var found: Dictionary = (_aim_meshes.get(rock, _whole_rocks[model]) as TriangleMesh).intersect_ray(
			inverse * from, (inverse.basis * direction).normalized())
	if found.is_empty():
		return {}
	return {"position": place * (found["position"] as Vector3),
		"normal": (place.basis * (found["normal"] as Vector3)).normalized()}


func _refresh_rock(rock: Obstacle, damaged: bool) -> void:
	if not damaged or _carved.get(rock, 0) > rock.hits.size():
		if _model_nodes.has(rock):
			_model_nodes[rock].queue_free()
		_model_nodes.erase(rock)
		_models.erase(rock)
		_carved.erase(rock)
		_aim_meshes.erase(rock)
	if not damaged:
		return
	if not _models.has(rock):
		_models[rock] = RockModel.new(_model_names[rock.index])
		var node := MeshInstance3D.new()
		node.material_override = _material
		add_child(node)
		_model_nodes[rock] = node
		_carved[rock] = 0
	_model_nodes[rock].transform = get_rock_transform(rock)
	if _carved[rock] == rock.hits.size() and _last_hit[rock] == rock.hits[-1]:
		return
	# El último golpe puede haber crecido: se repite, que no quita nada de más.
	for i: int in range(maxi(_carved[rock] - 1, 0), rock.hits.size()):
		var hit: Vector4 = rock.hits[i]
		_models[rock].carve(Vector3(hit.x, hit.y, hit.z), hit.w)
	_carved[rock] = rock.hits.size()
	_last_hit[rock] = rock.hits[-1]
	var mesh: ArrayMesh = _models[rock].build_mesh()
	_model_nodes[rock].mesh = mesh
	_aim_meshes[rock] = mesh.generate_triangle_mesh()


func _add_stump(obstacle: Obstacle, ground: Vector3) -> void:
	var height: float = obstacle.cut_height + BURIED_M
	var center: Vector3 = ground + Vector3.UP * (obstacle.cut_height - height * 0.5)
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = obstacle.radius + (COLLISION_MARGIN_M if obstacle.blocks() else 0.0)
	shape.height = height
	node.shape = shape
	node.position = center
	_stump_body.add_child(node)
	var model := MeshInstance3D.new()
	model.mesh = ForestMeshes.build_stump(obstacle.cut_height / obstacle.scale)
	model.position = ground
	# Se inclina y sube según se va soltando.
	model.basis = Basis(Vector3.RIGHT, obstacle.damage * LOOSE_TILT) \
			* Basis(Vector3.UP, obstacle.yaw).scaled(Vector3.ONE * obstacle.scale)
	model.position.y += obstacle.damage * LOOSE_LIFT_M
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
