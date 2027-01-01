class_name Breakable
extends StaticBody3D
## Un tramo de valla o una señal. Aguanta un roce, pero un vehículo o un tronco con
## velocidad lo tira abajo y casi no se frena.

signal broken(piece: Breakable)

enum Kind { FENCE, SIGN, BRANCH }

const LENGTH_M: float = 2.0
const HEIGHT_M: float = 1.1
const SIGN_HEIGHT_M: float = 2.2
## Velocidad hacia la pieza a partir de la que cede, en m/s.
const BREAK_SPEED: float = 1.6
## Empuje que se lleva quien la rompe, en kg·m/s. Un vehículo vacío pierde 0,4 m/s.
const COST_NS: float = 450.0
## Se nota lo que llega un poco antes de que toque, para romperla sin choque.
const NOTICE_M: float = 0.35
## Una rama cede con nada y casi no frena.
const BRANCH_SPEED: float = 0.4
const BRANCH_COST_NS: float = 90.0
const BRANCH_HEIGHT_M: float = 1.0
const FALL_SECONDS: float = 0.45
## Giro que cada flecha de la señal tiene en el modelo.
const UPPER_TURN: float = deg_to_rad(14.0)
const LOWER_TURN: float = deg_to_rad(196.0)
## Una señal caída queda casi tumbada.
const FALLEN_ANGLE: float = 1.42
const FENCE: PackedScene = preload("res://resources/models/fence.glb")
const FENCE_BROKEN: PackedScene = preload("res://resources/models/fence_broken.glb")
const SIGNPOST: PackedScene = preload("res://resources/models/signpost.glb")

var kind: Kind
## Centro (X, Z) y giro. La altura sale del suelo.
var place: Vector2
var yaw: float
## Largo de una rama.
var length: float = LENGTH_M
## Una rama lleva las hojas y el material de su árbol.
var broad: bool = false
var paint: Material
var is_broken: bool = false
## Hacia dónde cayó, en radianes. Solo cuenta en una señal.
var fall_yaw: float = 0.0

var _model: Node3D
var _shape := CollisionShape3D.new()
var _watch := Area3D.new()
var _slope: float = 0.0
var _tween: Tween


static func create(what: Kind, at: Vector2, turn: float, reach: float = LENGTH_M,
		material: Material = null, wide_leaves: bool = false) -> Breakable:
	var result := Breakable.new()
	result.paint = material
	result.broad = wide_leaves
	result.kind = what
	result.length = reach
	result.place = at
	result.yaw = turn
	result.collision_layer = Forest.OBSTACLE_LAYER
	result.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(LENGTH_M, HEIGHT_M, 0.12) if what == Kind.FENCE else Vector3(0.16, SIGN_HEIGHT_M, 0.16)
	result._shape.shape = box
	result._shape.position.y = box.size.y * 0.5
	result.add_child(result._shape)
	if what == Kind.BRANCH:
		# A pie se pasa por debajo o se aparta: solo la nota el vehículo.
		result.collision_layer = 0
		box.size = Vector3(reach, 0.5, 0.3)
	var notice := CollisionShape3D.new()
	var wide := BoxShape3D.new()
	wide.size = box.size + Vector3(0.0, 0.0, NOTICE_M * 2.0) if what == Kind.FENCE \
			else box.size + Vector3(NOTICE_M, 0.0, NOTICE_M) * 2.0
	notice.shape = wide
	notice.position.y = box.size.y * 0.5
	if what == Kind.BRANCH:
		notice.position = Vector3(reach * 0.5, BRANCH_HEIGHT_M, 0.0)
	result._watch.collision_layer = 0
	# El vehículo y la madera suelta.
	result._watch.collision_mask = 2 | TestVehicleController.WOOD_LAYER
	result._watch.monitorable = false
	result._watch.add_child(notice)
	result.add_child(result._watch)
	result._show_model()
	return result


## Las flechas de una señal, cada una hacia su destino. Son giros respecto al mundo.
func point_arrows(upper: float, lower: float) -> void:
	_point_arrow("ArrowUpper", UPPER_TURN, upper)
	_point_arrow("ArrowLower", LOWER_TURN, lower)


## model_turn es hacia dónde apunta en el modelo, contando desde +X.
func _point_arrow(part: String, model_turn: float, angle: float) -> void:
	var arrow: Node3D = _model.find_child(part, true, false)
	arrow.basis = Basis(Vector3.UP, angle - yaw + PI * 0.5 - model_turn)
	# Solo tiene pintada la cara izquierda. Se vuelca si no la ve quien viene de la cabaña.
	if sin(angle) < 0.0:
		arrow.basis = arrow.basis * Basis(Vector3.RIGHT.rotated(Vector3.UP, model_turn), PI)


## Apoya la pieza. left y right son las alturas del suelo en sus extremos.
func rest_on(left: float, right: float) -> void:
	_slope = atan2(right - left, LENGTH_M) if kind == Kind.FENCE else 0.0
	transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _slope),
			Vector3(place.x, (left + right) * 0.5, place.y))


## La rompe. way (X, Z) es hacia donde empuja lo que la golpea.
func break_down(way: Vector2, animated: bool = true) -> void:
	if is_broken:
		return
	_set_broken(true)
	fall_yaw = atan2(way.x, way.y)
	if kind == Kind.FENCE:
		_show_model()
	elif kind == Kind.BRANCH:
		_drop(FALL_SECONDS if animated else 0.0)
	else:
		_lay_down(FALL_SECONDS if animated else 0.0)
	if animated:
		broken.emit(self)


func mend() -> void:
	if is_broken:
		_set_broken(false)
		_model.transform = Transform3D.IDENTITY
		if kind != Kind.SIGN:
			_show_model()


func _set_broken(value: bool) -> void:
	is_broken = value
	_shape.set_deferred("disabled", value)
	_watch.set_deferred("monitoring", not value)
	set_physics_process(not value)


func _show_model() -> void:
	if _model != null:
		_model.queue_free()
	if kind == Kind.BRANCH:
		var view := MeshInstance3D.new()
		view.mesh = BranchMesh.build(broad)
		view.material_override = paint
		view.scale = Vector3(length, 1.0 + length * 0.3, length)
		view.position.y = BRANCH_HEIGHT_M
		_model = view
		add_child(_model)
		return
	_model = (SIGNPOST if kind == Kind.SIGN else FENCE_BROKEN if is_broken else FENCE).instantiate()
	add_child(_model)


## La rama se parte y queda en el suelo, girada hacia donde iba quien la rompió.
func _drop(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	var turn: float = clampf(angle_difference(yaw + PI * 0.5, fall_yaw), -0.7, 0.7)
	var end := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(length, 0.5, length)), Vector3(0.0, 0.05, 0.0))
	if seconds <= 0.0:
		_model.transform = end
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_model, "transform", end, seconds)


## Gira el poste por su base alrededor de un eje horizontal.
func _lay_down(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	var local: Vector3 = Basis(Vector3.UP, -yaw) * Vector3(sin(fall_yaw), 0.0, cos(fall_yaw))
	var axis: Vector3 = Vector3.UP.cross(local).normalized()
	if seconds <= 0.0:
		_model.basis = Basis(axis, FALLEN_ANGLE)
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(func(angle: float) -> void: _model.basis = Basis(axis, angle), 0.0, FALLEN_ANGLE, seconds)


func _physics_process(_delta: float) -> void:
	if not _watch.monitoring:
		return
	for body: Node3D in _watch.get_overlapping_bodies():
		# Un coche que se acaba de quitar sigue en la lista un momento.
		if not body is RigidBody3D or not body.is_inside_tree():
			continue
		var velocity: Vector3 = (body as RigidBody3D).linear_velocity
		var toward: Vector3 = (global_position - body.global_position).slide(Vector3.UP).normalized()
		if kind == Kind.FENCE:
			# De frente a la valla, aunque la golpee por un extremo.
			toward = global_basis.z * signf(global_basis.z.dot(toward))
		elif kind == Kind.BRANCH:
			toward = velocity.normalized()
		if velocity.dot(toward) < (BRANCH_SPEED if kind == Kind.BRANCH else BREAK_SPEED):
			continue
		var push: Vector3 = velocity.slide(Vector3.UP)
		(body as RigidBody3D).apply_central_impulse(
				-push.normalized() * minf(BRANCH_COST_NS if kind == Kind.BRANCH else COST_NS, push.length() * (body as RigidBody3D).mass * 0.5))
		break_down(Vector2(push.x, push.z))
		return
