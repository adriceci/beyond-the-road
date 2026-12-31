class_name VehicleCondition
extends RefCounted
## Estado mecánico del vehículo. Cada parte va de 1 (nueva) a 0 (destrozada). Ninguna avería
## lo deja inmóvil: solo lo hace más lento y difícil de llevar.
##
## Los umbrales salen de medir la expedición conducida con cuidado (a 5 m/s) y deprisa.

## Una parte ha empeorado lo bastante para avisar.
signal fault_appeared(text: String)

enum Part { TIRES, SUSPENSION, ENGINE, TRANSMISSION }
enum Severity { NONE, WARNING, DANGER }

const NAMES: Dictionary[int, String] = {
	Part.TIRES: "Neumáticos",
	Part.SUSPENSION: "Suspensión",
	Part.ENGINE: "Motor",
	Part.TRANSMISSION: "Transmisión",
}
## Lo que cuesta en el taller dejar nueva cada parte si está destrozada, en euros.
const PRICES: Dictionary[int, int] = {
	Part.TIRES: 240,
	Part.SUSPENSION: 160,
	Part.ENGINE: 250,
	Part.TRANSMISSION: 200,
}
const PRICE_STEP: int = 5
const TIRE_COUNT: int = 4
## Por debajo de esto una parte está dañada, y muy dañada.
const WORN: float = 0.6
const BROKEN: float = 0.3
## Un neumático avisa antes de pincharse.
const TIRE_WORN: float = 0.4

## Un bache que cargue una rueda más de estas veces su peso normal desgasta.
const HARD_LOAD: float = 4.0
## Desgaste por segundo y por cada vez de más: de la suspensión, y del neumático si el golpe
## es contra una piedra.
const SUSPENSION_WEAR: float = 0.08
const TIRE_WEAR: float = 0.8
## Cambio de velocidad en un choque, en m/s, a partir del que daña, y daño por cada m/s más.
const CRASH_SPEED: float = 2.0
const CRASH_DAMAGE: float = 0.06
## Diferencia de velocidad desde la que una rueda patina de verdad, en m/s, y desgaste por
## segundo de la transmisión si patinan las cuatro.
const SPIN_SPEED: float = 2.5
const SPIN_WEAR: float = 0.004

## Con la parte destrozada, lo que queda de cada cosa. Sin carga tiene que poder subir las
## cuestas de los desvíos del valle, de 19°.
const MIN_ENGINE: float = 0.7
const MIN_GEAR_SPEED: float = 0.45
const MIN_GEAR_FORCE: float = 0.92
const MIN_SPRING: float = 0.65
const MIN_DAMPING: float = 0.35
## Con el neumático pinchado: adherencia, resistencia añadida y radio que pierde.
const FLAT_GRIP: float = 0.75
const FLAT_RESISTANCE: float = 0.04
const FLAT_DROP_M: float = 0.07

var tires: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0]
var suspension: float = 1.0
var engine: float = 1.0
var transmission: float = 1.0
## Parte del daño que pasa por delante y por debajo con las protecciones, y lo que sufren los
## neumáticos que lleva. Los pone VehicleSetup.
var front_guard: float = 1.0
var under_guard: float = 1.0
var tire_toughness: float = 1.0


func is_flat(wheel: int) -> bool:
	return tires[wheel] <= 0.0


func get_power_factor() -> float:
	return lerpf(MIN_ENGINE, 1.0, engine) * lerpf(MIN_GEAR_FORCE, 1.0, transmission)


func get_speed_factor() -> float:
	return lerpf(MIN_GEAR_SPEED, 1.0, transmission)


func get_spring_factor() -> float:
	return lerpf(MIN_SPRING, 1.0, suspension)


func get_damping_factor() -> float:
	return lerpf(MIN_DAMPING, 1.0, suspension)


## load_ratio es la carga de la rueda respecto a la que tiene parada.
func bump(wheel: int, load_ratio: float, on_stone: bool, delta: float) -> void:
	var hard: float = (load_ratio - HARD_LOAD) * delta
	if hard <= 0.0:
		return
	_damage(Part.SUSPENSION, hard * SUSPENSION_WEAR * under_guard)
	if on_stone:
		_damage_tire(wheel, hard * TIRE_WEAR * under_guard * tire_toughness)


## change es el cambio de velocidad en el golpe, en los ejes del vehículo (el frente es -Z).
func crash(change: Vector3) -> void:
	var over: float = change.length() - CRASH_SPEED
	if over <= 0.0:
		return
	var part: Part = Part.SUSPENSION
	if absf(change.z) > absf(change.x):
		part = Part.ENGINE if change.z > 0.0 else Part.TRANSMISSION
	_damage(part, over * CRASH_DAMAGE * (front_guard if part == Part.ENGINE else 1.0))


func flood(amount: float) -> void:
	_damage(Part.ENGINE, amount)


## Rodar deprisa con los neumáticos blandos los gasta todos, pero no los pincha.
func wear_tires(amount: float) -> void:
	for i: int in TIRE_COUNT:
		if tires[i] > 0.1:
			_damage_tire(i, amount)


func spin(slip_speed: float, delta: float) -> void:
	if slip_speed > SPIN_SPEED:
		_damage(Part.TRANSMISSION, SPIN_WEAR * delta / TIRE_COUNT)


func get_health(part: Part) -> float:
	match part:
		Part.SUSPENSION:
			return suspension
		Part.ENGINE:
			return engine
		Part.TRANSMISSION:
			return transmission
	var total: float = 0.0
	for tire: float in tires:
		total += tire
	return total / TIRE_COUNT


func set_health(part: Part, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match part:
		Part.TIRES:
			tires.fill(value)
		Part.SUSPENSION:
			suspension = value
		Part.ENGINE:
			engine = value
		Part.TRANSMISSION:
			transmission = value


func get_severity(part: Part) -> Severity:
	if part == Part.TIRES:
		var worst: float = tires[get_worst_tire()]
		return Severity.DANGER if worst <= 0.0 else Severity.WARNING if worst < TIRE_WORN else Severity.NONE
	var health: float = get_health(part)
	return Severity.DANGER if health < BROKEN else Severity.WARNING if health < WORN else Severity.NONE


## Lo que le pasa a una parte, o una cadena vacía si está bien.
func describe(part: Part) -> String:
	var severity: Severity = get_severity(part)
	if severity == Severity.NONE:
		return ""
	if part != Part.TIRES:
		var bad: bool = severity == Severity.DANGER
		return "%s muy %s" % [NAMES[part], _get_adjective(part)] if bad else "%s %s" % [NAMES[part], _get_adjective(part)]
	if severity == Severity.WARNING:
		return "Neumático desgastado"
	var flat: int = Array(tires).filter(func(tire: float) -> bool: return tire <= 0.0).size()
	return "Rueda pinchada" if flat == 1 else "%d ruedas pinchadas" % flat


func _get_adjective(part: Part) -> String:
	return "dañado" if part == Part.ENGINE else "dañada"


func get_worst_tire() -> int:
	var worst: int = 0
	for i: int in TIRE_COUNT:
		if tires[i] < tires[worst]:
			worst = i
	return worst


## Lo que cobra el taller por dejarla nueva. Cero si no hace falta.
func get_price(part: Part) -> int:
	var missing: float = (1.0 - get_health(part)) * PRICES[part]
	return 0 if missing < 1.0 else ceili(missing / PRICE_STEP) * PRICE_STEP


func repair_all() -> void:
	for part: int in Part.values():
		set_health(part as Part, 1.0)


func to_dictionary() -> Dictionary:
	return {"tires": tires.duplicate(), "suspension": suspension, "engine": engine, "transmission": transmission}


static func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("tires") is PackedFloat32Array and state["tires"].size() == TIRE_COUNT):
		return false
	var values: Array = Array(state["tires"])
	for key: String in ["suspension", "engine", "transmission"]:
		values.append(state.get(key))
	return values.all(func(value: Variant) -> bool: return value is float and value >= 0.0 and value <= 1.0)


## state tiene que haber pasado por is_valid.
func restore(state: Dictionary) -> void:
	tires = state["tires"].duplicate()
	suspension = state["suspension"]
	engine = state["engine"]
	transmission = state["transmission"]


func _damage(part: Part, amount: float) -> void:
	var before: Severity = get_severity(part)
	set_health(part, get_health(part) - amount)
	_report(part, before)


func _damage_tire(wheel: int, amount: float) -> void:
	var before: Severity = get_severity(Part.TIRES)
	var was_flat: bool = is_flat(wheel)
	tires[wheel] = maxf(tires[wheel] - amount, 0.0)
	if is_flat(wheel) and not was_flat:
		fault_appeared.emit(describe(Part.TIRES))
	else:
		_report(Part.TIRES, before)


func _report(part: Part, before: Severity) -> void:
	if get_severity(part) > before:
		fault_appeared.emit(describe(part))
