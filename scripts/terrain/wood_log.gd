class_name WoodLog
extends RigidBody3D
## Árbol caído o trozo de tronco. Su eje es el Y local y el origen está en el centro.

## Densidad de la madera verde, en kg/m³.
const DENSITY: float = 700.0
const FRICTION: float = 0.8
## Por debajo de estas velocidades durante REST_SECONDS se da por parado.
const REST_SPEED: float = 0.12
const REST_SPIN: float = 0.25
const REST_SECONDS: float = 0.3
## Tiempo en movimiento tras el que se frena cada vez más, para que no quede rodando ni
## balanceándose entre otros árboles.
const FREE_SECONDS: float = 2.5
## El motor despierta un cuerpo recién añadido. Durante estos pasos se vuelve a parar.
const HOLD_TICKS: int = 3

var kind: Obstacle.Kind
## Tamaño del árbol del que procede.
var tree_scale: float
var length: float
var radius: float
## Conserva las ramas mientras no se corte por la copa.
var has_branches: bool
## Altura a la que estaba su base en el árbol, en metros. Coloca las ramas.
var base_height: float
## Cortes a medias, como en Obstacle, pero X es la distancia a la base.
var cuts: PackedVector3Array = []:
	set(value):
		cuts = value
		_show_cuts()
## Lo lleva el personaje, que decide su movimiento.
var held: bool = false
## Encajado en el suelo: no se mueve hasta que se corta.
var stuck: bool = false:
	set(value):
		stuck = value
		freeze = value

## Puesto en un camino de troncos (LogRoad). También está encajado, pero se puede volver a sacar.
var bedded: bool = false:
	set(value):
		bedded = value
		stuck = value

var _moving: float = 0.0
var _resting: float = 0.0
var _hold: int = 0
var _material: Material
var _cut_models: Array[MeshInstance3D] = []


static func create(from_kind: Obstacle.Kind, from_scale: float, log_length: float,
		branches: bool, material: Material, from_height: float) -> WoodLog:
	var result := WoodLog.new()
	result.kind = from_kind
	result.tree_scale = from_scale
	result.length = log_length
	result.radius = ForestGenerator.TRUNK_RADIUS_M * from_scale
	result.has_branches = branches
	result.base_height = from_height
	result.mass = get_mass_for(result.radius, log_length)
	result.collision_layer = TestVehicleController.WOOD_LAYER
	# Terreno, vehículo, personaje, obstáculos y otros troncos.
	result.collision_mask = 31
	var surface := PhysicsMaterial.new()
	surface.friction = FRICTION
	result.physics_material_override = surface
	result.continuous_cd = true
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = result.radius
	shape.height = log_length
	node.shape = shape
	result.add_child(node)
	var model := MeshInstance3D.new()
	model.mesh = ForestMeshes.build_log(from_kind, log_length / from_scale, branches,
			from_height / from_scale)
	model.scale = Vector3.ONE * from_scale
	model.position.y = -log_length * 0.5
	model.material_override = material
	result.add_child(model)
	result._material = material
	return result


static func get_mass_for(log_radius: float, log_length: float) -> float:
	return PI * log_radius * log_radius * log_length * DENSITY


func _ready() -> void:
	sleeping_state_changed.connect(_on_sleeping_changed)


func _physics_process(delta: float) -> void:
	if _hold > 0:
		_hold -= 1
		if not sleeping:
			_rest()
		return
	if sleeping or held or stuck:
		return
	_moving += delta
	var strain: float = maxf(_moving - FREE_SECONDS, 0.0)
	linear_damp = 0.1 + strain * 4.0
	# Un trozo sin ramas rodaría con cualquier pendiente.
	angular_damp = (0.8 if has_branches else 4.0) + strain * 6.0
	# Cuanto más tarda, menos quieto hace falta que esté.
	var patience: float = 1.0 + strain * 1.5
	var slow: bool = linear_velocity.length() < REST_SPEED * patience \
			and angular_velocity.length() < REST_SPIN * patience
	# Al empezar a caer también va despacio, pero cada vez más deprisa.
	_resting = _resting + delta if slow and _moving > 0.5 else 0.0
	if _resting >= REST_SECONDS:
		_rest()


## Lo deja en reposo donde está. Para un tronco recién añadido que ya estaba parado.
func rest_here() -> void:
	_hold = HOLD_TICKS
	_rest()


func _rest() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = true


## Deja que la física vuelva a moverlo, por ejemplo si cambia lo que lo sostiene.
func wake() -> void:
	_moving = 0.0
	_resting = 0.0
	sleeping = false


## Extremos del tronco en el mundo: primero el de la base.
func get_ends() -> PackedVector3Array:
	var half: Vector3 = global_basis.y * length * 0.5
	return PackedVector3Array([global_position - half, global_position + half])


## Distancia en planta de un punto (X, Z) a la superficie del tronco. Negativa debajo.
func get_flat_distance(point: Vector2) -> float:
	var ends: PackedVector3Array = get_ends()
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point,
			Vector2(ends[0].x, ends[0].z), Vector2(ends[1].x, ends[1].z))) - radius


func _show_cuts() -> void:
	for model: MeshInstance3D in _cut_models:
		model.queue_free()
	_cut_models.clear()
	for wood_cut: Vector3 in cuts:
		var model := MeshInstance3D.new()
		model.mesh = ForestMeshes.build_kerf(radius, wood_cut.y, wood_cut.z)
		model.position.y = wood_cut.x - length * 0.5
		model.material_override = _material
		add_child(model)
		_cut_models.append(model)


func _on_sleeping_changed() -> void:
	if not sleeping:
		_moving = 0.0
		_resting = 0.0
