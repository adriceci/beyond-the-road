class_name Drivetrain
extends RefCounted
## Del motor a las ruedas: tracción, reductora, diferencial, combustible y temperatura.
## La marcha la lleva Gearbox. El modo normal, 4x4 en largas con reparto igual, empuja como
## antes de que existieran los demás.

## Algo del motor necesita atención.
signal warned(text: String)

enum Drive { REAR, ALL, LOW }

const NAMES: Dictionary[int, String] = {Drive.REAR: "2H", Drive.ALL: "4H", Drive.LOW: "4L"}
const MESSAGES: Dictionary[int, String] = {
	Drive.REAR: "Tracción trasera: gasta menos",
	Drive.ALL: "Tracción a las cuatro ruedas",
	Drive.LOW: "Reductora: más fuerza y menos velocidad",
}
## La reductora multiplica la fuerza y divide la velocidad. Solo entra casi parado.
const LOW_FORCE: float = 1.8
const LOW_SPEED: float = 0.4
const LOW_SHIFT_SPEED: float = 1.5
## Lo que frena el motor en reductora al soltar el acelerador, en N·m por rueda.
const ENGINE_BRAKE: float = 220.0
## Fuerza de cada marcha respecto a la primera.
const GEAR_FORCE: PackedFloat32Array = [1.0, 0.9, 0.8]
## Con una marcha larga puesta a mano y poca velocidad, el motor se ahoga.
const LUGGING: float = 0.5
## Con el diferencial bloqueado, lo más que puede llevarse una rueda y lo que se pierde de giro.
const LOCK_MAX_SHARE: float = 0.6
const LOCK_STEERING: float = 0.75

## Lo que se deja girar de más a una rueda en 4x4, en m/s. La fuerza que sobra no se usa, como
## cuando quien conduce dosifica el pie. Es menos de lo que la pantalla llama patinar.
const SPARE_SPIN: float = 1.0
## Si se insiste sin avanzar más que esto, en m/s, durante estos segundos, las ruedas giran
## libres: se ve, se oye y se escarba.
const STUCK_SPEED: float = 0.5
const STUCK_SECONDS: float = 1.5

## Litros por segundo al ralentí y a fondo.
const IDLE_LITRES: float = 0.0015
const FULL_LITRES: float = 0.045
const REAR_SAVING: float = 0.85
const LOW_EXTRA: float = 1.25
const PRICE_PER_LITRE: float = 1.6
## Parte del depósito desde la que avisa.
const RESERVE: float = 0.15

## Temperatura del motor: 0 es frío, 0.6 lo normal y 1 el límite. Tarda en subir y en bajar.
const NORMAL_HEAT: float = 0.55
const WORK_HEAT: float = 0.6
const AIR_COOLING: float = 0.35
const HEAT_SECONDS: float = 45.0
const HOT: float = 1.0
const HOT_POWER: float = 0.65

var drive: Drive = Drive.ALL
var locked: bool = false
## Hay alguien al volante con el contacto dado.
var running: bool = true
var tank: float = 30.0
var fuel: float = 30.0
var heat: float = NORMAL_HEAT
## Multiplica el consumo; lo cambian los neumáticos.
var thirst: float = 1.0
## De -10 a 35 °C, más o menos.
var air_temperature: float = 15.0

var _stuck_seconds: float = 0.0
var _warned_reserve: bool = false
var _warned_heat: bool = false


func is_empty() -> bool:
	return fuel <= 0.0


## Pasa a la tracción siguiente. Devuelve lo que hay que decir.
func cycle_drive(speed: float) -> String:
	var next: Drive = ((drive + 1) % Drive.size()) as Drive
	if (next == Drive.LOW or drive == Drive.LOW) and absf(speed) > LOW_SHIFT_SPEED:
		return "Para el vehículo para usar la reductora"
	drive = next
	return MESSAGES[drive]


func toggle_lock() -> String:
	locked = not locked
	return "Diferencial bloqueado: las ruedas giran juntas y cuesta más girar" if locked else "Diferencial libre"


func get_speed_factor() -> float:
	return LOW_SPEED if drive == Drive.LOW else 1.0


func get_steering_factor() -> float:
	return LOCK_STEERING if locked else 1.0


## Multiplica la fuerza del motor según la marcha, la reductora, el calor y el combustible.
func get_force_factor(gearbox: Gearbox) -> float:
	if is_empty():
		return 0.0
	var factor: float = GEAR_FORCE[gearbox.gear] * (LOW_FORCE if drive == Drive.LOW else 1.0)
	if gearbox.is_manual() and gearbox.gear > 0 and gearbox.rpm < 0.25:
		factor *= LUGGING
	if gearbox.is_manual() and gearbox.rpm >= 1.0:
		factor = 0.0
	return factor * lerpf(1.0, HOT_POWER, smoothstep(HOT, HOT + 0.15, heat))


## Parte de la fuerza que recibe cada rueda. Suman 1. Con el diferencial libre es igual en
## todas las que empujan; bloqueado, se la llevan las que agarran.
func get_shares(wheels: Array[VehicleWheel]) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	var total: float = 0.0
	for wheel: VehicleWheel in wheels:
		var driven: bool = drive != Drive.REAR or not wheel.steers
		var share: float = 1.0 if driven else 0.0
		if locked and driven:
			share = wheel.grip_n
		shares.append(share)
		total += share
	if total <= 0.0:
		shares.fill(1.0 / wheels.size())
		return shares
	for i: int in shares.size():
		shares[i] = minf(shares[i] / total, LOCK_MAX_SHARE)
	return shares


## Lo que puede girar de más una rueda, en m/s. Con solo las de atrás no hay quien la sujete.
func get_spare_spin() -> float:
	return INF if drive == Drive.REAR or _stuck_seconds >= STUCK_SECONDS else SPARE_SPIN


## Cuenta el tiempo que lleva pisando sin avanzar.
func feel_progress(effort: float, speed: float, delta: float) -> void:
	_stuck_seconds = _stuck_seconds + delta if effort > 0.5 and absf(speed) < STUCK_SPEED else 0.0


## effort va de 0 a 1 y es lo que se pisa; speed es la del vehículo, en m/s.
func advance(effort: float, rpm: float, speed: float, delta: float) -> void:
	if not running:
		heat = move_toward(heat, 0.0, delta / HEAT_SECONDS * 0.2)
		return
	if is_empty():
		return
	var rate: float = IDLE_LITRES + FULL_LITRES * effort * (0.25 + 0.75 * rpm)
	rate *= thirst * (REAR_SAVING if drive == Drive.REAR else LOW_EXTRA if drive == Drive.LOW else 1.0)
	fuel = maxf(fuel - rate * delta, 0.0)
	var target: float = NORMAL_HEAT + WORK_HEAT * effort * (0.4 + 0.6 * rpm) \
			- AIR_COOLING * minf(absf(speed) / 12.0, 1.0) * effort + (air_temperature - 15.0) * 0.004
	heat = lerpf(heat, target, 1.0 - exp(-delta / HEAT_SECONDS))
	if is_empty():
		warned.emit("Te has quedado sin combustible")
	elif fuel < tank * RESERVE and not _warned_reserve:
		warned.emit("Queda poco combustible")
	elif heat > HOT and not _warned_heat:
		warned.emit("El motor se calienta: afloja un momento")
	_warned_reserve = fuel < tank * RESERVE
	_warned_heat = heat > HOT if not _warned_heat else heat > HOT - 0.1


func refuel(litres: float) -> void:
	fuel = minf(fuel + litres, tank)


## Lo que cuesta llenarlo, en euros.
func get_fill_price() -> int:
	return ceili(maxf(tank - fuel - 0.5, 0.0) * PRICE_PER_LITRE)


func to_dictionary() -> Dictionary:
	return {"drive": int(drive), "locked": locked, "fuel": fuel, "heat": heat}


static func is_valid(state: Variant) -> bool:
	return state is Dictionary and state.get("drive") is int and state["drive"] >= 0 and state["drive"] < Drive.size() \
			and state.get("locked") is bool and state.get("fuel") is float and state["fuel"] >= 0.0 \
			and state.get("heat") is float


## state tiene que haber pasado por is_valid. El tamaño del depósito lo ponen las mejoras antes.
func restore(state: Dictionary) -> void:
	drive = state["drive"] as Drive
	locked = state["locked"]
	fuel = minf(state["fuel"], tank)
	heat = state["heat"]
