class_name WheelDeformationSystem
extends Node
## Acumula el paso de las ruedas y lo aplica al terreno cada pocos ticks. Así la
## malla y la colisión se regeneran menos veces y el terreno que ve el vehículo
## siempre es coherente con el que pisa.

## Ticks de física entre actualizaciones. Con 1 se aplica todo de inmediato.
@export_range(1, 30) var interval_ticks: int = 3
@export var vehicle: TestVehicleController
@export var terrain: TerrainWorld

## Por debajo de este recorrido (en longitudes de huella) no se deforma nada, para
## que un vehículo parado no regenere el terreno.
const MIN_PASSES: float = 0.02
## Recorrido máximo de una sola huella. Si se supera, se crea otra para no dejar
## huecos a gran velocidad.
const MAX_PASSES: float = 0.5

## Duración de la última aplicación, en ms. No incluye malla ni colisión.
var last_apply_ms: float = 0.0

var _open: Dictionary[VehicleWheel, WheelContact] = {}
var _ready_contacts: Array[WheelContact] = []
var _ticks: int = 0


func _ready() -> void:
	# Después del vehículo y antes de TerrainWorld.
	process_physics_priority = 50


func _physics_process(delta: float) -> void:
	for wheel: VehicleWheel in vehicle.wheels:
		_accumulate(wheel, delta)
	_ticks += 1
	if _ticks >= interval_ticks:
		_ticks = 0
		flush()


## Olvida lo acumulado, por ejemplo al recolocar el vehículo.
func clear() -> void:
	_open.clear()
	_ready_contacts.clear()


func _accumulate(wheel: VehicleWheel, delta: float) -> void:
	if not wheel.grounded or wheel.surface == null:
		return
	var slip_distance: float = wheel.slip.length() * delta
	var added: float = (wheel.ground_speed * delta + slip_distance) / vehicle.contact_length
	if added <= 0.0:
		return
	var contact: WheelContact = _open.get(wheel)
	if contact == null:
		contact = WheelContact.new()
		contact.width = vehicle.tire_width
		contact.length = vehicle.contact_length
		_open[wheel] = contact
	# Presión media ponderada por recorrido.
	var total: float = contact.passes + added
	contact.pressure_kpa = lerpf(contact.pressure_kpa, vehicle.get_contact_pressure_kpa(wheel),
			added / total)
	contact.passes = total
	contact.slip_distance += slip_distance
	contact.center = Vector2(wheel.contact_point.x, wheel.contact_point.z)
	var heading := Vector2(wheel.forward.x, wheel.forward.z)
	contact.forward = heading.normalized()
	if contact.passes >= MAX_PASSES:
		_close(wheel)


func _close(wheel: VehicleWheel) -> void:
	_ready_contacts.append(_open[wheel])
	_open.erase(wheel)


## Aplica ya todo lo acumulado.
func flush() -> void:
	for wheel: VehicleWheel in _open.keys():
		if _open[wheel].passes >= MIN_PASSES:
			_close(wheel)
	if _ready_contacts.is_empty():
		return
	var start: int = Time.get_ticks_usec()
	for contact: WheelContact in _ready_contacts:
		terrain.deformation.apply_wheel(contact)
	_ready_contacts.clear()
	last_apply_ms = (Time.get_ticks_usec() - start) / 1000.0
