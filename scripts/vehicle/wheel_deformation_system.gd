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
## Pasadas por punto a partir de las que se cierra una huella y empieza otra. Al rodar
## equivale a 1 m de recorrido.
const MAX_PASSES: float = 0.8

## Duración de la última aplicación, en ms. No incluye malla ni colisión.
var last_apply_ms: float = 0.0

var _open: Dictionary[VehicleWheel, WheelContact] = {}
## Dónde empezó cada huella abierta y recorrido acumulado, en longitudes de huella.
var _starts: Dictionary[VehicleWheel, Vector2] = {}
var _travel: Dictionary[VehicleWheel, float] = {}
## Patinazo acumulado de cada huella abierta, en metros.
var _slip: Dictionary[VehicleWheel, float] = {}
var _ready_contacts: Array[WheelContact] = []
var _ticks: int = 0
## Piedras y troncos pisados desde la última vez, por su identificador, porque pueden
## desaparecer antes: metros recorridos encima y último punto.
var _pressed: Dictionary[int, Array] = {}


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
	_pressed.clear()


func _accumulate(wheel: VehicleWheel, delta: float) -> void:
	if wheel.grounded and wheel.on_wood and _open.has(wheel):
		# La huella acaba donde empieza el tronco.
		_close(wheel)
	if wheel.grounded and wheel.on_wood and wheel.load_n > 0.0 and is_instance_valid(wheel.pressed):
		var id: int = wheel.pressed.get_instance_id()
		var so_far: float = _pressed[id][0] if _pressed.has(id) else 0.0
		_pressed[id] = [so_far + wheel.ground_speed * delta, wheel.contact_point]
	if not wheel.grounded or wheel.surface == null:
		return
	var slip_distance: float = wheel.slip.length() * delta
	var added: float = (wheel.ground_speed * delta + slip_distance) / vehicle.contact_length
	if added <= 0.0:
		return
	var point := Vector2(wheel.contact_point.x, wheel.contact_point.z)
	var contact: WheelContact = _open.get(wheel)
	if contact == null:
		contact = WheelContact.new()
		contact.width = vehicle.tire_width
		_open[wheel] = contact
		_starts[wheel] = point
		_travel[wheel] = 0.0
		_slip[wheel] = 0.0
	# Presión media ponderada por recorrido.
	var total: float = _travel[wheel] + added
	contact.pressure_kpa = lerpf(contact.pressure_kpa, vehicle.get_contact_pressure_kpa(wheel),
			added / total)
	_travel[wheel] = total
	_slip[wheel] += slip_distance
	# Una sola huella alargada cubre todo el tramo. Cada punto recibe la parte que le
	# toca, en lugar de calcular muchas huellas solapadas.
	var path: Vector2 = point - _starts[wheel]
	contact.center = _starts[wheel] + path * 0.5
	contact.length = vehicle.contact_length + path.length()
	var share: float = vehicle.contact_length / contact.length
	contact.passes = total * share
	contact.slip_distance = _slip[wheel] * share
	contact.forward = path.normalized() if path.length() > vehicle.contact_length * 0.2 \
			else Vector2(wheel.forward.x, wheel.forward.z).normalized()
	if contact.passes >= MAX_PASSES:
		_close(wheel)


func _close(wheel: VehicleWheel) -> void:
	_ready_contacts.append(_open[wheel])
	_open.erase(wheel)


## Hunde lo que se ha pisado. Cuenta el peso que toca a cada rueda y no los golpes, que
## cambian mucho de un paso a otro.
func _press() -> void:
	var load_n: float = vehicle.mass * TestVehicleController.GRAVITY / vehicle.wheels.size()
	for id: int in _pressed:
		var body := instance_from_id(id) as Node3D
		var total: Array = _pressed[id]
		if body != null and not body.is_queued_for_deletion() and total[0] > 0.0:
			terrain.press.press(body, total[1], load_n, total[0])
	_pressed.clear()


## Aplica ya todo lo acumulado.
func flush() -> void:
	_press()
	for wheel: VehicleWheel in _open.keys():
		if _open[wheel].passes >= MIN_PASSES:
			_close(wheel)
	if _ready_contacts.is_empty():
		return
	var start: int = Time.get_ticks_usec()
	terrain.deformation.apply_wheels(_ready_contacts)
	_ready_contacts.clear()
	last_apply_ms = (Time.get_ticks_usec() - start) / 1000.0
