class_name StrandedCar
extends RigidBody3D
## Coche atascado que hay que sacar con el cabrestante. En el barro se resiste; en firme rueda.
## Mientras nadie tira de él está frenado y no se mueve.

const MODEL: PackedScene = preload("res://resources/models/compact_4x4.glb")
const MASS_KG: float = 850.0
## Radio de las ruedas y dónde van.
const WHEEL_M: float = 0.34
const WHEEL_AT := Vector3(0.62, 0.34, 1.1)
## Altura del origen del modelo sobre el suelo.
const MODEL_LIFT_M: float = 0.41
## Lo que hay hasta el parachoques, para enganchar el cable.
const HOOK := Vector3(0.0, 0.5, 1.45)
## Resistencia a moverse por el barro y por terreno firme, en N.
const MUD_DRAG_N: float = 3800.0
const ROAD_DRAG_N: float = 500.0
const BRAKE_SECONDS: float = 0.3
const REST_SPEED: float = 0.12
const REST_SECONDS: float = 0.8
const PAINT := Color(0.28, 0.42, 0.5)

## Punto (X, Z) en el que se quedó atascado y metros que hay que sacarlo.
var start: Vector2
var distance_m: float = 5.0

var _terrain: TerrainWorld
var _still: float = 0.0
## Segundos desde que nadie tira de él.
var _loose: float = 0.0


static func create(terrain: TerrainWorld, at: Vector3, distance: float) -> StrandedCar:
	var car := StrandedCar.new()
	car._terrain = terrain
	car.start = Vector2(at.x, at.y)
	car.distance_m = distance
	car.mass = MASS_KG
	car.collision_layer = Forest.OBSTACLE_LAYER
	car.collision_mask = 1 | 2 | Forest.OBSTACLE_LAYER | TestVehicleController.WOOD_LAYER | Place.BUILDING_LAYER
	car.freeze = true
	car.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0.0, 0.35, 0.0)
	var surface := PhysicsMaterial.new()
	surface.friction = 0.05
	car.physics_material_override = surface
	car._add_shape(_make_box(Vector3(1.3, 0.55, 2.9)), Vector3(0.0, 0.72, 0.0))
	car._add_shape(_make_box(Vector3(1.05, 0.65, 0.95)), Vector3(0.0, 1.3, 0.05))
	var ball := SphereShape3D.new()
	ball.radius = WHEEL_M
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			car._add_shape(ball, WHEEL_AT * Vector3(x, 1.0, z))
	var model: Node3D = MODEL.instantiate()
	model.position.y = MODEL_LIFT_M
	car.add_child(model)
	for piece: String in VehicleSetup.PIECES:
		var view: Node3D = model.find_child(piece, true, false) as Node3D
		if view != null:
			view.visible = false
	car._paint(model)
	car.transform = terrain.get_car_place(at)
	return car


static func _make_box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	add_child(node)


## Cambia el rojo del jugador por otro color y lo mancha de barro.
func _paint(model: Node3D) -> void:
	var dirt := ShaderMaterial.new()
	dirt.shader = VehicleDirt.SHADER
	dirt.set_shader_parameter("amount", 0.75)
	for view: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		view.material_overlay = dirt
		for i: int in view.mesh.get_surface_count():
			var material := view.mesh.surface_get_material(i) as BaseMaterial3D
			if material != null and material.albedo_color.r > 0.4 and material.albedo_color.g < 0.2:
				var painted: BaseMaterial3D = material.duplicate()
				painted.albedo_color = PAINT
				view.set_surface_override_material(i, painted)


func wake() -> void:
	_loose = 0.0
	freeze = false


## El enganche más cercano a un punto, delante o detrás.
func get_hook(point: Vector3) -> Vector3:
	var front: Vector3 = to_global(HOOK * Vector3(1.0, 1.0, -1.0))
	var back: Vector3 = to_global(HOOK)
	return front if front.distance_to(point) < back.distance_to(point) else back


## Metros que lleva recorridos desde donde se atascó.
func get_moved() -> float:
	return Vector2(global_position.x, global_position.z).distance_to(start)


## Está fuera: lejos de donde se atascó y sobre suelo que lo aguanta.
func is_out() -> bool:
	return get_moved() >= distance_m and not _is_soft()


func _is_soft() -> bool:
	return not RoadCheck.is_firm(_terrain.service.get_dry_sample(global_position))


func _physics_process(delta: float) -> void:
	if freeze:
		return
	var speed: float = linear_velocity.length()
	_loose += delta
	_still = _still + delta if speed < REST_SPEED and _loose > BRAKE_SECONDS else 0.0
	if _still >= REST_SECONDS:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		freeze = true
		return
	if speed > 0.01:
		# Frena, pero nunca empuja hacia atrás. De lado las ruedas agarran.
		var limit: float = mass * speed / delta * 0.5
		apply_central_force(-linear_velocity / speed * minf(MUD_DRAG_N if _is_soft() else ROAD_DRAG_N, limit))
		var side: float = linear_velocity.dot(global_basis.x)
		apply_central_force(-global_basis.x * side * mass * 3.0)
	angular_velocity *= exp(-1.5 * delta)
	if _loose > BRAKE_SECONDS:
		# Alguien ha dejado puesto el freno de mano.
		linear_velocity *= exp(-12.0 * delta)
