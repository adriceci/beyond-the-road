class_name VehicleDefinition
extends Resource
## Un vehículo del taller: su modelo, sus medidas y lo que carga. Todos salen de estirar el
## compacto (ver SPECS en art/source/vehicle_model.py): la cabina es la misma.

## Desde dónde se estiran el morro, la caja y los costados del compacto, en metros.
const FRONT_FROM: float = -0.70
const REAR_FROM: float = 0.52
const SIDE_FROM: float = 0.60
## Medidas del compacto.
const AXLE_Z: float = 1.1
const BED := Rect2(-0.5, 0.525, 1.0, 0.95)

@export var vehicle_id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var model: PackedScene
@export var price: int = 0
## Nivel de reputación con el que se vende.
@export var level: int = 0

@export_group("Masa y motor")
@export var chassis_mass: float = 1100.0
@export var max_drive_force: float = 7000.0
@export var max_power_kw: float = 60.0
@export var max_speed: float = 18.0
@export var brake_torque: float = 1500.0
@export var max_steering_degrees: float = 32.0
@export var tank: float = 30.0
## Consumo respecto al compacto.
@export var thirst: float = 1.0

@export_group("Ruedas y suspensión")
@export var wheel_radius: float = 0.36
@export var tire_width: float = 0.25
@export var contact_length: float = 0.25
@export var wheel_inertia: float = 1.6
@export var spring_stiffness: float = 30000.0
@export var damping: float = 3000.0
## Media vía y altura del anclaje de las ruedas.
@export var track: float = 0.70
@export var axle_height: float = 0.05

@export_group("Carga y tamaño")
@export var cargo_kg: float = 500.0
@export var cargo_m3: float = 0.55
## Tirón del cabrestante respecto al del compacto.
@export var winch_strength: float = 1.0
@export var front_stretch: float = 1.0
@export var rear_stretch: float = 1.0
@export var side_stretch: float = 1.0
## Lo que choca además del chasis y la cabina, o vacío.
@export var body_box: AABB


## Lleva un punto del compacto a su sitio en este vehículo.
func stretch(point: Vector3) -> Vector3:
	if point.z < FRONT_FROM:
		point.z = FRONT_FROM + (point.z - FRONT_FROM) * front_stretch
	elif point.z > REAR_FROM:
		point.z = REAR_FROM + (point.z - REAR_FROM) * rear_stretch
	if absf(point.x) > SIDE_FROM:
		point.x = signf(point.x) * (SIDE_FROM + (absf(point.x) - SIDE_FROM) * side_stretch)
	return point


func get_anchor(front: bool, right: bool) -> Vector3:
	return Vector3(track if right else -track, axle_height, stretch(Vector3(0.0, 0.0, -AXLE_Z if front else AXLE_Z)).z)


## Fondo de la caja (x, z y tamaño).
func get_bed() -> Rect2:
	var start: float = stretch(Vector3(0.0, 0.0, BED.position.y)).z
	return Rect2(BED.position.x, start, BED.size.x, stretch(Vector3(0.0, 0.0, BED.end.y)).z - start)


## Media anchura y media longitud.
func get_half_size() -> Vector2:
	return Vector2(track + tire_width * 0.5, maxf(-stretch(Vector3(0.0, 0.0, -1.5)).z, stretch(Vector3(0.0, 0.0, 1.5)).z))


## Lo que cuesta girarlo respecto al compacto, por ser más largo o más ancho.
func get_inertia_factor() -> Vector3:
	var length: float = (stretch(Vector3(0, 0, 1.5)).z - stretch(Vector3(0, 0, -1.5)).z) / 3.0
	var width: float = track / 0.70
	return Vector3(length * length, length * length, width * width)
