class_name VehicleSetup
extends RefCounted
## Preparación del vehículo: las mejoras que se tienen, las que lleva puestas y la presión de
## los neumáticos. Cada una cambia cómo se conduce, casi siempre con una pega.

## Ha cambiado lo que lleva puesto.
signal changed

enum Group { TIRES, SUSPENSION, FRONT, BELOW, INTAKE, ROOF, BED, TANK, GEAR }
enum Ground { ROAD, MUD, ROCK, SNOW }

const GROUP_NAMES: Dictionary[int, String] = {
	Group.TIRES: "Neumáticos", Group.SUSPENSION: "Suspensión", Group.FRONT: "Defensa", Group.BELOW: "Bajos",
	Group.INTAKE: "Toma de aire", Group.ROOF: "Techo", Group.BED: "Caja", Group.TANK: "Depósito", Group.GEAR: "Equipo",
}
## Todo lo que vende el taller. rep es la reputación necesaria. Un grupo solo admite una pieza
## puesta, salvo el equipo.
const CATALOG: Dictionary[String, Dictionary] = {
	"tires_mixed": {"name": "Neumáticos mixtos", "group": Group.TIRES, "price": 0, "rep": 0,
		"text": "Los de serie. No destacan en nada ni fallan en nada."},
	"tires_road": {"name": "Neumáticos de carretera", "group": Group.TIRES, "price": 180, "rep": 0,
		"text": "Agarran más en firme y gastan menos combustible. En el barro y en la nieve patinan."},
	"tires_mud": {"name": "Neumáticos de barro", "group": Group.TIRES, "price": 420, "rep": 1,
		"text": "Más anchos y con tacos: se hunden menos y agarran en el barro. En firme agarran menos y gastan más."},
	"tires_rock": {"name": "Neumáticos de roca", "group": Group.TIRES, "price": 460, "rep": 2,
		"text": "Agarran sobre piedras y troncos y casi no se pinchan. Son peores en la nieve."},
	"tires_snow": {"name": "Neumáticos de nieve", "group": Group.TIRES, "price": 440, "rep": 2,
		"text": "Los únicos que agarran de verdad en la nieve. En firme se gastan antes."},
	"lift": {"name": "Suspensión elevada", "group": Group.SUSPENSION, "price": 520, "rep": 1,
		"text": "Cinco centímetros más de altura libre y muelles más duros. El vehículo vuelca antes."},
	"bumper": {"name": "Defensa reforzada", "group": Group.FRONT, "price": 260, "rep": 0,
		"text": "Los golpes de frente dañan mucho menos. Pesa 45 kg y carga la dirección."},
	"skid_plates": {"name": "Protección de bajos", "group": Group.BELOW, "price": 240, "rep": 1,
		"text": "La suspensión y las ruedas sufren la mitad en las piedras. Pesa 35 kg."},
	"snorkel": {"name": "Snorkel", "group": Group.INTAKE, "price": 280, "rep": 1,
		"text": "El motor respira por el techo y no traga agua en los charcos hondos."},
	"roof_rack": {"name": "Portaequipajes", "group": Group.ROOF, "price": 220, "rep": 0,
		"text": "80 kg más de carga y sitio para herramientas. Es peso arriba: vuelca antes."},
	"containers": {"name": "Contenedores de carga", "group": Group.BED, "price": 300, "rep": 1,
		"text": "Cajones en la caja: 100 kg y 200 litros más. Pesan 40 kg vacíos."},
	"big_tank": {"name": "Depósito adicional", "group": Group.TANK, "price": 200, "rep": 0,
		"text": "20 litros más de combustible. Lleno pesa 20 kg."},
	"compressor": {"name": "Compresor", "group": Group.GEAR, "price": 160, "rep": 0,
		"text": "Vuelve a inflar los neumáticos en cualquier sitio. Desinflarlos se puede siempre."},
	"jack": {"name": "Gato hidráulico", "group": Group.GEAR, "price": 140, "rep": 0,
		"text": "Levanta una rueda para rellenar debajo o poner una plancha. Pesa 15 kg."},
}
## Adherencia en firme, barro, roca y nieve; ancho, largo de la huella, resistencia, consumo y
## desgaste por golpes, respecto a los de serie.
const TIRES: Dictionary[String, Array] = {
	"tires_mixed": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0],
	"tires_road": [1.12, 0.8, 0.85, 0.75, 0.94, 0.95, -0.004, 0.92, 1.2],
	"tires_mud": [0.94, 1.18, 1.0, 1.05, 1.14, 1.12, 0.006, 1.08, 0.9],
	"tires_rock": [0.98, 1.02, 1.28, 0.9, 1.04, 1.08, 0.004, 1.04, 0.35],
	"tires_snow": [0.95, 1.02, 0.92, 1.45, 1.06, 1.06, 0.003, 1.03, 1.1],
}
## Peso de cada mejora y dónde va, en los ejes del vehículo.
const WEIGHTS: Dictionary[String, Vector4] = {
	"bumper": Vector4(0.0, 0.15, -1.55, 45.0),
	"skid_plates": Vector4(0.0, -0.15, 0.0, 35.0),
	"snorkel": Vector4(0.6, 0.9, -0.6, 5.0),
	"roof_rack": Vector4(0.0, 1.3, 0.0, 25.0),
	"containers": Vector4(0.0, 0.5, 1.0, 40.0),
	"big_tank": Vector4(0.0, 0.0, 0.8, 20.0),
	"compressor": Vector4(0.0, 0.3, 0.6, 8.0),
	"jack": Vector4(0.0, 0.3, 0.6, 15.0),
}
## Piezas del modelo que solo se ven con su mejora.
const PIECES: Dictionary[String, String] = {
	"Snorkel": "snorkel", "RoofGear": "roof_rack", "BullBar": "bumper", "SkidPlates": "skid_plates",
	"Containers": "containers",
}
const COLORS: Dictionary[String, Array] = {
	"red": ["Rojo", Color("c9301f")], "blue": ["Azul", Color("2f5f8f")], "green": ["Verde", Color("46663a")],
	"sand": ["Arena", Color("b9975f")], "white": ["Hueso", Color("d8d2c0")], "grey": ["Gris", Color("5d666b")],
	"orange": ["Naranja", Color("d0702a")], "black": ["Negro", Color("2b2d30")],
}
const PAINT_PRICE: int = 60
const LIFT_M: float = 0.05
const LIFT_STIFFNESS: float = 1.12
const RACK_KG: float = 80.0
const CONTAINERS_KG: float = 100.0
const CONTAINERS_M3: float = 0.2
const BIG_TANK_LITRES: float = 20.0
## Parte de la presión normal con los neumáticos desinflados, y lo que cambia por segundo.
const SOFT_AIR: float = 0.5
const AIR_PER_SECOND: float = 0.08
const SOFT_LENGTH: float = 1.55
const SOFT_RESISTANCE: float = 0.012
## Más deprisa que esto, en m/s, un neumático blando se estropea.
const SOFT_SPEED: float = 9.0
const SOFT_WEAR: float = 0.004

## Lo que se tiene, puesto o guardado en el taller.
var owned: Dictionary[String, bool] = {"tires_mixed": true}
var mounted: Dictionary[String, bool] = {"tires_mixed": true}
## Color de la carrocería, uno de COLORS.
var color: String = "red"
## Presión de los neumáticos, de SOFT_AIR a 1, y a la que se quiere llegar.
var air: float = 1.0
var target_air: float = 1.0


func has(id: String) -> bool:
	return mounted.has(id)


func add(id: String) -> void:
	owned[id] = true
	mount(id)


## Pone una pieza y quita la que hubiera en su sitio.
func mount(id: String) -> bool:
	if not owned.has(id) or mounted.has(id):
		return false
	if CATALOG[id]["group"] != Group.GEAR:
		for other: String in mounted.keys():
			if CATALOG[other]["group"] == CATALOG[id]["group"]:
				mounted.erase(other)
	mounted[id] = true
	changed.emit()
	return true


## Los neumáticos no se quitan: se cambian por otros.
func unmount(id: String) -> bool:
	if not mounted.has(id) or CATALOG[id]["group"] == Group.TIRES:
		return false
	mounted.erase(id)
	changed.emit()
	return true


func sell(id: String) -> bool:
	if not owned.has(id) or CATALOG[id]["price"] <= 0:
		return false
	owned.erase(id)
	if mounted.erase(id) and CATALOG[id]["group"] == Group.TIRES:
		mounted["tires_mixed"] = true
	changed.emit()
	return true


func paint(id: String) -> bool:
	if not COLORS.has(id) or id == color:
		return false
	color = id
	changed.emit()
	return true


func get_tires() -> PackedFloat32Array:
	for id: String in TIRES:
		if mounted.has(id):
			return PackedFloat32Array(TIRES[id])
	return PackedFloat32Array(TIRES["tires_mixed"])


## Multiplica la adherencia de una rueda según lo que pisa.
func get_grip(wheel: VehicleWheel) -> float:
	var tires: PackedFloat32Array = get_tires()
	if wheel.on_wood:
		return tires[Ground.ROCK]
	if wheel.surface == null:
		return tires[Ground.ROAD]
	var material: MaterialDefinition = wheel.surface.material
	if material.is_snow:
		return tires[Ground.SNOW]
	var grip: float = lerpf(tires[Ground.ROAD], tires[Ground.MUD],
			clampf(wheel.surface.moisture * maxf(material.moisture_sensitivity, 0.0) * 1.6, 0.0, 1.0))
	return lerpf(grip, tires[Ground.SNOW], maxf(wheel.surface.snow, wheel.surface.frost * wheel.surface.moisture))


## Con menos aire la huella es más larga: se hunde menos, pero rueda peor.
func get_length_factor() -> float:
	return get_tires()[5] * lerpf(SOFT_LENGTH, 1.0, inverse_lerp(SOFT_AIR, 1.0, air))


func get_extra_resistance() -> float:
	return get_tires()[6] + SOFT_RESISTANCE * inverse_lerp(1.0, SOFT_AIR, air)


func get_extra_mass() -> float:
	var total: float = 0.0
	for id: String in mounted:
		total += WEIGHTS.get(id, Vector4.ZERO).w
	return total


func get_extra_capacity() -> Vector2:
	return Vector2((RACK_KG if has("roof_rack") else 0.0) + (CONTAINERS_KG if has("containers") else 0.0),
			(0.1 if has("roof_rack") else 0.0) + (CONTAINERS_M3 if has("containers") else 0.0))


## Desinfla, o infla si estaba blando. at_garage permite inflar sin compresor.
func toggle_air(at_garage: bool = false) -> String:
	if target_air >= 1.0:
		target_air = SOFT_AIR
		return "Desinflando: se hunde menos y rueda peor"
	if not has("compressor") and not at_garage:
		return "Para inflar hace falta el compresor, o hacerlo en el taller"
	target_air = 1.0
	return "Inflando los neumáticos"


## Devuelve si ha cambiado algo. Solo se mueve con el vehículo parado.
func advance_air(speed: float, delta: float) -> bool:
	if is_equal_approx(air, target_air) or absf(speed) > 1.0:
		return false
	air = move_toward(air, target_air, AIR_PER_SECOND * delta)
	return true


func to_dictionary() -> Dictionary:
	return {"owned": PackedStringArray(owned.keys()), "mounted": PackedStringArray(mounted.keys()),
		"air": air, "target_air": target_air, "color": color}


static func is_valid(state: Variant) -> bool:
	if not (state is Dictionary and state.get("owned") is PackedStringArray and state.get("mounted") is PackedStringArray
			and state.get("air") is float and state.get("target_air") is float
			and state["air"] >= SOFT_AIR and state["air"] <= 1.0
			and state["target_air"] >= SOFT_AIR and state["target_air"] <= 1.0):
		return false
	return Array(state["mounted"]).all(func(id: String) -> bool: return state["owned"].has(id))


## state tiene que haber pasado por is_valid. Una mejora que ya no exista se ignora.
func restore(state: Dictionary) -> void:
	owned = {"tires_mixed": true}
	mounted = {}
	for id: String in state["owned"]:
		if CATALOG.has(id):
			owned[id] = true
	for id: String in state["mounted"]:
		if CATALOG.has(id):
			mounted[id] = true
	if not mounted.keys().any(func(id: String) -> bool: return TIRES.has(id)):
		mounted["tires_mixed"] = true
	color = state.get("color", "red") if COLORS.has(state.get("color", "red")) else "red"
	air = state["air"]
	target_air = state["target_air"]
	changed.emit()
