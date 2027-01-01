class_name TestVehicleController
extends RigidBody3D
## Vehículo de prueba: cuerpo rígido con cuatro ruedas simuladas con rayos. Se usa
## en lugar de VehicleBody3D porque hacen falta la carga y el deslizamiento de
## cada rueda para deformar el terreno (ver ADR-0005).
##
## El frente es -Z. Los mandos se fijan desde fuera con throttle, steering y brake.

## Algo lo ha frenado de golpe: cuánto ha cambiado su velocidad en un paso, en m/s.
signal crashed(change: float)
## Va a cambiar de vehículo: quien tenga algo colgado del modelo debe quitarlo.
signal replacing
## Es otro vehículo: el modelo es nuevo.
signal replaced

const GRAVITY: float = 9.8
## Parte del deslizamiento que se corrige en cada paso. Con 1 no queda margen frente
## a la interacción entre ruedas y suspensión.
const TIRE_GAIN: float = 0.7
## Terreno, madera suelta y piedras.
const RAY_MASK: int = 17 | Stone.LAYER
## Adherencia de un neumático sobre un tronco o una piedra, sin unidad.
const WOOD_FRICTION: float = 0.6
## Rayos por rueda, repartidos a lo largo de su diámetro. Un solo rayo caería en
## huecos que una rueda real salva.
const PROFILE_RAYS: int = 5
## Parte del radio que abarcan los rayos hacia delante y hacia atrás.
const PROFILE_REACH: float = 0.7
## Altura sobre el eje desde la que salen los rayos. Si salieran del eje, una rueda
## hundida en una ladera no encontraría el suelo.
const RAY_HEAD_M: float = 0.4
## Capa de física de los troncos caídos, los trozos y los tocones.
const WOOD_LAYER: int = 16
## Choques más flojos no se avisan, en m/s.
const CRASH_NOTICE: float = 0.5
## Medidas que cada vehículo trae en su VehicleDefinition.
const MEASURES: Array[StringName] = [&"chassis_mass", &"max_drive_force", &"max_power_kw", &"max_speed", &"brake_torque",
	&"max_steering_degrees", &"wheel_radius", &"tire_width", &"contact_length", &"wheel_inertia", &"spring_stiffness", &"damping"]
## Centro de la carga en la caja, en los ejes del vehículo.
const CARGO_CENTER := Vector3(0.0, 0.45, 0.6)
## Agua a la altura de las ruedas desde la que el motor sin snorkel la traga, en metros, lo
## que se estropea por segundo y la fuerza que le queda.
const WADE_M: float = 0.5
const FLOOD_DAMAGE: float = 0.02
const FLOOD_POWER: float = 0.7
## Resistencia a girar en cada eje, en m². Es la que da la forma del chasis: la cabina choca,
## pero no cambia cómo se conduce.
const INERTIA_PER_KG := Vector3(0.6107, 0.7264, 0.1456)

@export_group("Masa")
@export_range(300.0, 5000.0, 10.0, "suffix:kg") var chassis_mass: float = 1100.0
@export var center_of_mass_offset: Vector3 = Vector3(0.0, 0.1, 0.0)

@export_group("Motor y frenos")
@export_range(0.0, 50000.0, 100.0, "suffix:N") var max_drive_force: float = 7000.0
@export_range(0.0, 300.0, 1.0, "suffix:kW") var max_power_kw: float = 60.0
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var max_speed: float = 18.0
@export_range(0.0, 10000.0, 50.0, "suffix:N·m") var brake_torque: float = 1500.0
@export_range(0.0, 60.0, 1.0, "suffix:°") var max_steering_degrees: float = 32.0

@export_group("Ruedas")
@export_range(0.1, 1.0, 0.01, "suffix:m") var wheel_radius: float = 0.36
@export_range(0.05, 1.0, 0.01, "suffix:m") var tire_width: float = 0.25
@export_range(0.05, 1.0, 0.01, "suffix:m") var contact_length: float = 0.25
@export_range(0.1, 20.0, 0.1, "suffix:kg·m²") var wheel_inertia: float = 1.6

@export_group("Suspensión")
@export_range(0.05, 1.0, 0.01, "suffix:m") var suspension_travel: float = 0.3
@export_range(1000.0, 200000.0, 500.0, "suffix:N/m") var spring_stiffness: float = 30000.0
@export_range(0.0, 20000.0, 100.0, "suffix:N·s/m") var damping: float = 3000.0

## De -1 (marcha atrás) a 1. Si se opone al movimiento, frena.
var throttle: float = 0.0
## De -1 (izquierda) a 1 (derecha).
var steering: float = 0.0
## De 0 a 1.
var brake: float = 0.0

## Un cable tira de él: no se pone solo el freno de estacionamiento.
var towed: bool = false

var terrain: TerrainService
## Averías. Nunca es null.
var condition := VehicleCondition.new()
## Golpes que se ven en la chapa.
var dents := BodyDents.new()
var gearbox := Gearbox.new()
var drivetrain := Drivetrain.new()
var setup := VehicleSetup.new()
var jack := Jack.new()
## Qué vehículo es, o null si se usan las medidas de la escena.
var definition: VehicleDefinition
## El freno está puesto: lo pisa el conductor o es el de estacionamiento.
var brake_held: bool = false
var wheels: Array[VehicleWheel] = []

## Lo que pesa cada cosa que lleva además del chasis: su centro y, en w, sus kilos.
var _loads: Dictionary[StringName, Vector4] = {}
## Medidas de serie, antes de las mejoras.
var _base: Dictionary[StringName, float] = {}
## Velocidad en el paso anterior, para notar los choques.
var _last_velocity: Vector3

const PAINT_MATERIAL: String = "Paint"

var _paint_material: BaseMaterial3D
## Colisiones del compacto, de las que salen las demás.
var _hulls: Dictionary[CollisionShape3D, PackedVector3Array] = {}
var _body_box: CollisionShape3D

@onready var animator: VehicleAnimator = $Model


func _ready() -> void:
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 8
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	for child: Node in $Wheels.get_children():
		wheels.append(child as VehicleWheel)
	_read_base()
	setup.changed.connect(fit)
	fit()
	dents.setup($Model)


func _read_base() -> void:
	for key: StringName in [&"tire_width", &"contact_length", &"suspension_travel", &"spring_stiffness"]:
		_base[key] = get(key)


## Cambia de vehículo: modelo, ruedas, colisiones y medidas. Las mejoras se quedan puestas.
func use(next: VehicleDefinition) -> void:
	if next == definition or (definition == null and next.vehicle_id == Fleet.FIRST):
		definition = next
		return
	definition = next
	replacing.emit()
	suspension_travel = _base[&"suspension_travel"]
	for key: StringName in MEASURES:
		set(key, next.get(key))
	_read_base()
	for wheel: VehicleWheel in wheels:
		wheel.position = next.get_anchor(wheel.steers, wheel.position.x > 0.0)
		wheel.spin_speed = 0.0
		wheel.compression = 0.0
	_reshape(next)
	jack.remove()
	animator.replace(next.model)
	_paint_material = null
	dents.setup(animator)
	fit()
	replaced.emit()


func _reshape(next: VehicleDefinition) -> void:
	for shape: CollisionShape3D in [$Collision, $CabinCollision]:
		if not _hulls.has(shape):
			_hulls[shape] = (shape.shape as ConvexPolygonShape3D).points
		var points := PackedVector3Array()
		for point: Vector3 in _hulls[shape]:
			points.append(next.stretch(point))
		# Una forma nueva: la de la escena la comparten todos los vehículos.
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		shape.shape = hull
	if _body_box != null:
		_body_box.queue_free()
		_body_box = null
	if next.body_box.has_volume():
		var box := BoxShape3D.new()
		box.size = next.body_box.size
		_body_box = CollisionShape3D.new()
		_body_box.shape = box
		_body_box.position = next.body_box.get_center()
		add_child(_body_box)


## Un punto del compacto, en su sitio en este vehículo.
func adapt(point: Vector3) -> Vector3:
	return definition.stretch(point) if definition != null else point


## Aplica las mejoras que lleva puestas.
func fit() -> void:
	var lift: bool = setup.has("lift")
	tire_width = _base[&"tire_width"] * setup.get_tires()[4]
	contact_length = _base[&"contact_length"] * setup.get_length_factor()
	suspension_travel = _base[&"suspension_travel"] + (VehicleSetup.LIFT_M if lift else 0.0)
	spring_stiffness = _base[&"spring_stiffness"] * (VehicleSetup.LIFT_STIFFNESS if lift else 1.0)
	drivetrain.thirst = setup.get_tires()[7] * (definition.thirst if definition != null else 1.0)
	condition.front_guard = 0.35 if setup.has("bumper") else 1.0
	condition.under_guard = 0.5 if setup.has("skid_plates") else 1.0
	condition.tire_toughness = setup.get_tires()[8]
	for id: String in VehicleSetup.WEIGHTS:
		var weight: Vector4 = VehicleSetup.WEIGHTS[id] if setup.has(id) else Vector4.ZERO
		var place: Vector3 = adapt(Vector3(weight.x, weight.y, weight.z))
		_loads[StringName(id)] = Vector4(place.x, place.y, place.z, weight.w)
	_update_mass()
	for piece: String in VehicleSetup.PIECES:
		var view: Node3D = animator.find_child(piece, true, false) as Node3D
		if view != null:
			view.visible = setup.has(VehicleSetup.PIECES[piece])
	_paint()
	for wheel: VehicleWheel in wheels:
		wheel.visual.scale = Vector3(setup.get_tires()[4], 1.0, 1.0)


## Cambia el material de la pintura en todas las piezas del modelo.
func _paint() -> void:
	for view: Node in animator.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = view
		for i: int in piece.mesh.get_surface_count():
			var original: Material = piece.mesh.surface_get_material(i)
			if original is BaseMaterial3D and original.resource_name == PAINT_MATERIAL:
				if _paint_material == null:
					_paint_material = original.duplicate()
				_paint_material.albedo_color = VehicleSetup.COLORS[setup.color][1]
				piece.set_surface_override_material(i, _paint_material)


## center es dónde está el centro de la carga, en los ejes del vehículo. El centro de
## gravedad se acerca a ella: detrás aligera la dirección y arriba lo hace volcar antes.
func set_cargo_mass(value: float, center: Vector3 = CARGO_CENTER) -> void:
	set_load(&"cargo", value, center)


func set_load(id: StringName, value: float, center: Vector3) -> void:
	_loads[id] = Vector4(center.x, center.y, center.z, value)
	_update_mass()


func _update_mass() -> void:
	var total: float = chassis_mass
	var moment: Vector3 = center_of_mass_offset * chassis_mass
	for part: Vector4 in _loads.values():
		total += part.w
		moment += Vector3(part.x, part.y, part.z) * part.w
	mass = total
	center_of_mass = moment / total
	# Varias masas separadas cuestan más de girar que una sola en su centro.
	var spread: Vector3 = _get_spread(center_of_mass_offset, chassis_mass)
	for part: Vector4 in _loads.values():
		spread += _get_spread(Vector3(part.x, part.y, part.z), part.w)
	inertia = INERTIA_PER_KG * (definition.get_inertia_factor() if definition != null else Vector3.ONE) * mass + spread


func _get_spread(center: Vector3, value: float) -> Vector3:
	var apart: Vector3 = center - center_of_mass
	return value * Vector3(apart.y * apart.y + apart.z * apart.z,
			apart.x * apart.x + apart.z * apart.z, apart.x * apart.x + apart.y * apart.y)


func get_forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)


## Fuerza total de los neumáticos disponible sobre el suelo actual, en N.
func get_available_grip() -> float:
	var total: float = 0.0
	for wheel: VehicleWheel in wheels:
		if wheel.grounded and wheel.surface != null:
			total += wheel.load_n * wheel.surface.get_friction() * wheel.get_water_grip(linear_velocity.length())
	return total


## Coloca el vehículo parado y derecho.
func reset_to(position_on_ground: Vector3, yaw: float) -> void:
	move_to(Transform3D(Basis(Vector3.UP, yaw), position_on_ground + Vector3.UP * (0.80 + wheel_radius - 0.36 - wheels[0].position.y)),
			Vector3.ZERO, Vector3.ZERO)


func move_to(new_transform: Transform3D, linear: Vector3, angular: Vector3) -> void:
	global_transform = new_transform
	linear_velocity = linear
	_last_velocity = linear
	angular_velocity = angular
	for wheel: VehicleWheel in wheels:
		wheel.spin_speed = 0.0
		wheel.compression = 0.0
	jack.remove()
	reset_physics_interpolation()


## Un frenazo no llega a tanto en un solo paso: solo cuenta si toca algo.
func _feel_crash() -> void:
	var change: Vector3 = (linear_velocity - _last_velocity).slide(Vector3.UP)
	_last_velocity = linear_velocity
	if get_contact_count() == 0:
		return
	if change.length() > CRASH_NOTICE:
		crashed.emit(change.length())
	if change.length() > BodyDents.MIN_CHANGE:
		dents.hit(_find_blow(change), global_basis.inverse() * change)
	if change.length() > VehicleCondition.CRASH_SPEED:
		condition.crash(global_basis.inverse() * change)


## Punto en el que ha chocado, en sus ejes: el contacto más enfrentado al empujón. Un roce por
## debajo no abolla el techo.
func _find_blow(change: Vector3) -> Vector3:
	var state: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(get_rid())
	var best := Vector3.INF
	for i: int in state.get_contact_count():
		var place: Vector3 = to_local(state.get_contact_local_position(i))
		if not best.is_finite() or place.dot(global_basis.inverse() * change) < best.dot(global_basis.inverse() * change):
			best = place
	return best if best.is_finite() else global_basis.inverse() * -change.normalized()


func _physics_process(delta: float) -> void:
	_feel_crash()
	var speed: float = get_forward_speed()
	var opposes: bool = throttle * speed < 0.0 and absf(speed) > 0.5
	var brake_command: float = maxf(brake, absf(throttle)) if opposes else brake
	# Freno de estacionamiento automático: sin mandos y casi parado, no rueda.
	if absf(throttle) < 0.01 and absf(speed) < 0.3 and not towed:
		brake_command = 1.0
	brake_held = brake_command >= 0.5 and not opposes
	var drive_force: float = 0.0
	if not opposes:
		var limit: float = minf(max_drive_force, max_power_kw * 1000.0 / maxf(absf(speed), 1.0))
		drive_force = throttle * limit * condition.get_power_factor() * drivetrain.get_force_factor(gearbox) \
				* _get_flood_factor(delta)
	if drivetrain.drive == Drivetrain.Drive.LOW and is_zero_approx(throttle):
		brake_command = maxf(brake_command, Drivetrain.ENGINE_BRAKE / brake_torque)
	var steer_angle: float = -steering * deg_to_rad(max_steering_degrees) * drivetrain.get_steering_factor() \
			/ (1.0 + absf(speed) * 0.08)
	drivetrain.feel_progress(0.0 if opposes else absf(throttle), speed, delta)
	var shares: PackedFloat32Array = drivetrain.get_shares(wheels)
	for i: int in wheels.size():
		wheels[i].rotation.y = steer_angle if wheels[i].steers else 0.0
		_update_wheel(wheels[i], drive_force * shares[i], brake_command, delta)
	jack.advance(self, delta)
	if setup.advance_air(speed, delta):
		contact_length = _base[&"contact_length"] * setup.get_length_factor()
	if setup.air < 0.9 and absf(speed) > VehicleSetup.SOFT_SPEED:
		condition.wear_tires(VehicleSetup.SOFT_WEAR * delta)
	_update_gearbox(delta)
	drivetrain.advance(0.0 if opposes else absf(throttle), gearbox.rpm, speed, delta)


## El agua que entra por la toma de aire ahoga el motor y lo estropea.
func _get_flood_factor(delta: float) -> float:
	if setup.has("snorkel") or not drivetrain.running:
		return 1.0
	for wheel: VehicleWheel in wheels:
		if wheel.steers and wheel.is_in_water() and wheel.surface.water_depth > WADE_M:
			condition.flood(FLOOD_DAMAGE * delta)
			return FLOOD_POWER
	return 1.0


func _update_gearbox(delta: float) -> void:
	var speed: float = 0.0
	var slipping: bool = false
	for wheel: VehicleWheel in wheels:
		speed += absf(wheel.spin_speed) * wheel_radius / wheels.size()
		slipping = slipping or (wheel.grounded and absf(wheel.slip.y) > WheelGrip.SLIP_SPEED)
	gearbox.speed_factor = drivetrain.get_speed_factor()
	gearbox.advance(speed, slipping, delta)


func _update_wheel(wheel: VehicleWheel, drive_force: float, brake_command: float,
		delta: float) -> void:
	var compression: float = _find_contact(wheel)
	wheel.grounded = compression > 0.0
	wheel.load_n = 0.0
	wheel.grip_n = 0.0
	wheel.slip = Vector2.ZERO
	wheel.surface = null
	if wheel.grounded:
		_update_contact(wheel, compression, drive_force, brake_command, delta)
	else:
		wheel.compression = 0.0
		_spin_freely(wheel, drive_force, brake_command, delta)
	wheel.visual.position.y = wheel.compression - suspension_travel
	wheel.visual.rotate_object_local(Vector3.RIGHT, -wheel.spin_speed * delta)


## Busca el punto del suelo que más comprime la suspensión y lo guarda en la rueda.
## Devuelve la compresión en metros, o 0 si no toca.
func _find_contact(wheel: VehicleWheel) -> float:
	var up: Vector3 = global_basis.y
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var deepest: float = 0.0
	var radius: float = wheel_radius
	if condition.is_flat(wheel.get_index()):
		radius -= VehicleCondition.FLAT_DROP_M
	for i: int in PROFILE_RAYS:
		var offset: float = lerpf(-1.0, 1.0, float(i) / (PROFILE_RAYS - 1)) \
				* radius * PROFILE_REACH
		var origin: Vector3 = wheel.global_position - wheel.global_basis.z * offset
		var reach: float = suspension_travel + sqrt(radius * radius - offset * offset)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				origin + up * RAY_HEAD_M, origin - up * reach, RAY_MASK, [get_rid()]))
		if hit.is_empty():
			continue
		var point: Vector3 = hit["position"]
		var compression: float = reach - (origin - point).dot(up)
		if compression > deepest:
			deepest = compression
			wheel.contact_point = point
			wheel.contact_normal = hit["normal"]
			wheel.on_wood = hit["collider"] is PhysicsBody3D \
					and (hit["collider"] as PhysicsBody3D).collision_layer & (WOOD_LAYER | Stone.LAYER) != 0
			wheel.pressed = hit["collider"] as Node3D if wheel.on_wood else null
	return deepest


func _update_contact(wheel: VehicleWheel, compression: float, drive_force: float,
		brake_command: float, delta: float) -> void:
	var normal: Vector3 = wheel.contact_normal
	var center: Vector3 = to_global(center_of_mass)
	var velocity: Vector3 = linear_velocity + angular_velocity.cross(wheel.contact_point - center)

	# Suspensión. Al hacer tope, un muelle más rígido evita atravesar el suelo.
	wheel.compression = minf(compression, suspension_travel)
	var force: float = spring_stiffness * condition.get_spring_factor() * compression \
			- damping * condition.get_damping_factor() * velocity.dot(normal)
	force += maxf(compression - suspension_travel, 0.0) * spring_stiffness * 5.0
	wheel.load_n = clampf(force, 0.0, mass * GRAVITY * 3.0)

	condition.bump(wheel.get_index(), wheel.load_n * wheels.size() / (mass * GRAVITY),
			wheel.pressed is Stone and wheel.on_wood, delta)

	# Sobre un tronco no hay suelo que deformar.
	if terrain != null and not wheel.on_wood:
		wheel.surface = terrain.get_surface_sample(wheel.contact_point)
	var friction: float = WOOD_FRICTION if wheel.on_wood else 0.8
	if wheel.pressed is Plank:
		friction = Plank.FRICTION
	var rolling_resistance: float = 0.015
	if wheel.surface != null:
		friction = wheel.surface.get_friction()
		rolling_resistance = get_rolling_resistance(wheel)
		friction *= wheel.get_water_grip(velocity.length())
	friction *= setup.get_grip(wheel)
	rolling_resistance += setup.get_extra_resistance()
	if condition.is_flat(wheel.get_index()):
		friction *= VehicleCondition.FLAT_GRIP
		rolling_resistance += VehicleCondition.FLAT_RESISTANCE

	# Ejes del neumático sobre el plano del suelo.
	var right: Vector3 = wheel.global_basis.x.slide(normal).normalized()
	wheel.forward = normal.cross(right)
	var lateral_speed: float = velocity.dot(right)
	var forward_speed: float = velocity.dot(wheel.forward)
	wheel.ground_speed = Vector2(lateral_speed, forward_speed).length()

	# Fuerzas que anulan el deslizamiento en este paso, compensando la gravedad para
	# que el vehículo no resbale poco a poco en una pendiente.
	var mass_share: float = mass / wheels.size()
	var arm: Vector3 = wheel.contact_point - center
	var lateral_mass: float = _get_contact_mass(arm, right)
	var forward_mass: float = _get_contact_mass(arm, wheel.forward)
	var gravity: Vector3 = Vector3.DOWN * GRAVITY
	var grip: float = friction * wheel.load_n
	wheel.grip_n = grip
	var lateral: float = -lateral_speed * TIRE_GAIN / delta * lateral_mass \
			- gravity.dot(right) * mass_share
	var brake_limit: float = brake_command * brake_torque \
			+ rolling_resistance * wheel.load_n * wheel_radius
	var longitudinal: float = _solve_longitudinal(wheel, forward_speed,
			gravity.dot(wheel.forward) * mass_share, drive_force, brake_limit, grip, forward_mass, delta)

	# La fuerza total no puede superar la adherencia.
	var tire := Vector2(lateral, longitudinal).limit_length(grip)
	wheel.slip = Vector2(lateral_speed if absf(lateral) > grip else 0.0,
			wheel.spin_speed * wheel_radius - forward_speed)
	condition.spin(absf(wheel.slip.y), delta)
	apply_force(normal * wheel.load_n + right * tire.x + wheel.forward * tire.y,
			wheel.contact_point - global_position)
	_apply_water_drag(wheel, velocity.slide(normal), delta)


## Una rueda dentro de un charco aparta el agua que tiene delante. Frena, pero nunca empuja
## hacia atrás.
func _apply_water_drag(wheel: VehicleWheel, velocity: Vector3, delta: float) -> void:
	var speed: float = velocity.length()
	if not wheel.is_in_water() or speed < 0.01:
		return
	var drag: float = wheel.surface.water.get_drag(
			minf(wheel.surface.water_depth, wheel_radius * 2.0), tire_width, speed)
	drag = minf(drag, mass / wheels.size() * speed / delta * TIRE_GAIN)
	apply_force(-velocity / speed * drag, wheel.contact_point - global_position)


## Masa aparente del vehículo ante una fuerza en el contacto, repartida entre las
## ruedas. Es menor que la real porque la fuerza también lo hace girar.
func _get_contact_mass(arm: Vector3, direction: Vector3) -> float:
	var turning: Vector3 = get_inverse_inertia_tensor() * arm.cross(direction)
	return 1.0 / ((1.0 / mass + turning.cross(arm).dot(direction)) * wheels.size())


## gravity_force es la parte del peso que empuja en el sentido de avance, en N.
## Resuelve a la vez el giro de la rueda y la fuerza de avance. Actualiza
## wheel.spin_speed y devuelve la fuerza longitudinal en N.
func _solve_longitudinal(wheel: VehicleWheel, ground_speed: float, gravity_force: float,
		drive_force: float, brake_limit: float, grip: float, contact_mass: float,
		delta: float) -> float:
	var drive_torque: float = drive_force * wheel_radius \
			* clampf(1.0 - absf(wheel.spin_speed) * wheel_radius
			/ (max_speed * condition.get_speed_factor() * drivetrain.get_speed_factor()), 0.0, 1.0)

	# La fuerza que no agarra solo haría patinar la rueda: se queda en la que la deja girar un
	# poco más deprisa que el suelo.
	var spare: float = drivetrain.get_spare_spin()
	if is_finite(spare) and not is_zero_approx(drive_torque):
		var way: float = signf(drive_torque)
		var room: float = (ground_speed * way + spare) / wheel_radius - wheel.spin_speed * way
		drive_torque = way * clampf(grip * wheel_radius + brake_limit + room * wheel_inertia / delta,
				0.0, absf(drive_torque))

	# Rueda bloqueada: basta con que el freno aguante el par necesario.
	var hold: float = clampf(-ground_speed * TIRE_GAIN / delta * contact_mass - gravity_force, -grip, grip)
	var needed: float = wheel.spin_speed * wheel_inertia / delta + drive_torque - hold * wheel_radius
	if absf(needed) <= brake_limit:
		wheel.spin_speed = 0.0
		return hold

	# Rueda girando: fuerza que iguala la velocidad del neumático y la del suelo.
	var direction: float = signf(needed)
	var torque: float = drive_torque - direction * brake_limit
	var effective_mass: float = 1.0 / (1.0 / contact_mass + wheel_radius * wheel_radius / wheel_inertia)
	var slip_speed: float = wheel.spin_speed * wheel_radius - ground_speed
	var force: float = clampf((slip_speed / delta + torque * wheel_radius / wheel_inertia
			- gravity_force / contact_mass) * effective_mass, -grip, grip)
	wheel.spin_speed += (torque - force * wheel_radius) * delta / wheel_inertia
	return force


## Coeficiente de resistencia a la rodadura, sin unidad. Crece cuando la presión del
## neumático supera lo que aguanta la peor capa del suelo.
func get_rolling_resistance(wheel: VehicleWheel) -> float:
	var pressure_kpa: float = get_contact_pressure_kpa(wheel)
	var overload: float = pressure_kpa / maxf(wheel.surface.support_kpa, 1.0) - 1.0
	return 0.015 + 0.1 * clampf(overload, 0.0, 2.0)


func get_contact_pressure_kpa(wheel: VehicleWheel) -> float:
	return wheel.load_n / (tire_width * contact_length) / 1000.0


func _spin_freely(wheel: VehicleWheel, drive_force: float, brake_command: float,
		delta: float) -> void:
	# En el aire tampoco se acelera sola: al caer patinaría.
	var limit: float = minf(max_speed * drivetrain.get_speed_factor(),
			absf(get_forward_speed()) + drivetrain.get_spare_spin()) / wheel_radius
	wheel.spin_speed = clampf(
			wheel.spin_speed + drive_force * wheel_radius * delta / wheel_inertia, -limit, limit)
	wheel.spin_speed = move_toward(wheel.spin_speed, 0.0,
			(brake_command * brake_torque + 2.0) * delta / wheel_inertia)
