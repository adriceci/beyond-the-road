class_name Planks
extends Node3D
## Lleva las planchas de tracción que están puestas y las mantiene apoyadas en el suelo.

## Las que se llevan. Se compran juntas.
const COUNT: int = 2
## Muestras a lo largo de una plancha para apoyarla.
const SAMPLES: int = 7

var planks: Array[Plank] = []

var _terrain: TerrainWorld


func setup(terrain: TerrainWorld) -> void:
	_terrain = terrain


func get_left() -> int:
	return COUNT - planks.size()


## Motivo por el que no se puede poner ahí, o una cadena vacía.
func get_place_problem(at: Vector2, yaw: float) -> String:
	if get_left() <= 0:
		return "No te quedan planchas. Recoge una de las puestas"
	var way: Vector2 = Vector2.UP.rotated(-yaw)
	var half := Vector2(Plank.SIZE.x, Plank.SIZE.z) * 0.5
	for i: int in SAMPLES:
		var point: Vector2 = at + way * half.y * (2.0 * i / (SAMPLES - 1) - 1.0)
		if _terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y)) == null:
			return "Aquí no se puede poner"
		if _terrain.timber != null and _terrain.timber.find_nearest(point, half.x) != null:
			return "Un tronco estorba"
		if planks.any(func(other: Plank) -> bool: return other.covers(point, half.x * 0.5)):
			return "Ya hay una plancha aquí"
	if _terrain.obstacles.overlaps_box(at, way, half):
		return "Aquí no cabe la plancha"
	return ""


func put_down(at: Vector2, yaw: float) -> Plank:
	var plank: Plank = Plank.create(at, yaw)
	planks.append(plank)
	add_child(plank)
	_settle(plank)
	return plank


func pick_up(plank: Plank) -> void:
	planks.erase(plank)
	remove_child(plank)
	plank.queue_free()


func clear() -> void:
	for plank: Plank in planks.duplicate():
		pick_up(plank)


## La plancha bajo un punto (X, Z), o null.
func find_at(point: Vector2, margin: float = 0.1) -> Plank:
	for plank: Plank in planks:
		if plank.covers(point, margin):
			return plank
	return null


## Vuelve a apoyar las que tocan una zona (X, Z) cuyo suelo ha cambiado.
func settle(area: Rect2) -> void:
	for plank: Plank in planks:
		if area.grow(Plank.SIZE.z * 0.5).has_point(plank.place):
			_settle(plank)


## Sigue la pendiente de sus dos extremos y sube lo justo para que no asome el suelo.
func _settle(plank: Plank) -> void:
	var way: Vector2 = Vector2.UP.rotated(-plank.yaw)
	var half: float = Plank.SIZE.z * 0.5
	var heights := PackedFloat32Array()
	for i: int in SAMPLES:
		var point: Vector2 = plank.place + way * half * (2.0 * i / (SAMPLES - 1) - 1.0)
		heights.append(_terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y)).height)
	var back: float = heights[0]
	var front: float = heights[-1]
	var over: float = 0.0
	for i: int in SAMPLES:
		over = maxf(over, heights[i] - lerpf(back, front, float(i) / (SAMPLES - 1)))
	plank.transform = Transform3D(
			Basis(Vector3.UP, plank.yaw) * Basis(Vector3.RIGHT, atan2(front - back, Plank.SIZE.z)),
			Vector3(plank.place.x, (back + front) * 0.5 + over, plank.place.y))


func to_array() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plank: Plank in planks:
		result.append({"place": plank.place, "yaw": plank.yaw})
	return result


static func is_valid(state: Variant) -> bool:
	if not state is Array or state.size() > COUNT:
		return false
	for entry: Variant in state:
		if not (entry is Dictionary and entry.get("place") is Vector2 and entry["place"].is_finite()
				and entry.get("yaw") is float and is_finite(entry["yaw"])):
			return false
	return true


## state tiene que haber pasado por is_valid. Lo que caiga fuera del mundo no se pone.
func restore(state: Array) -> void:
	clear()
	for entry: Dictionary in state:
		if get_place_problem(entry["place"], entry["yaw"]) != "Aquí no se puede poner":
			put_down(entry["place"], entry["yaw"])
