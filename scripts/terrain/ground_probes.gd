class_name GroundProbes
extends Node3D
## Varillas clavadas para sondear el suelo. Cada una queda puesta con una cinta del color de lo
## que ha dicho, hasta que se clavan muchas o el suelo de al lado cambia. No se guardan.

enum Verdict { SINKS, EMPTY_ONLY, FIRM }

const MAX_COUNT: int = 10
const LENGTH_M: float = 1.1
const RADIUS_M: float = 0.012
## Lo que entra en el suelo: más cuanto más blando.
const DEPTH_M := Vector2(0.12, 0.6)
## Se mira también alrededor: manda lo más flojo.
const AROUND_M: float = 0.2
const COLORS: Dictionary[int, Color] = {
	Verdict.SINKS: HudStyle.DANGER, Verdict.EMPTY_ONLY: HudStyle.WARNING, Verdict.FIRM: HudStyle.GOOD,
}

## Lo que aprieta el vehículo contra el suelo vacío y cargado del todo, en kPa, y lo que carga,
## en kg. Lo cambia la sesión.
var get_loads: Callable = func() -> Vector3: return Vector3(RoadCheck.VEHICLE_KPA, 63.0, 500.0)

var _terrain: TerrainWorld


func setup(terrain: TerrainWorld) -> void:
	_terrain = terrain


## Clava una en un punto (X, Z). Devuelve lo que se averigua, o vacío si ahí no hay suelo.
func probe(at: Vector2) -> String:
	var surface: SurfaceSample = _find_weakest(at)
	if surface == null:
		return ""
	var loads: Vector3 = get_loads.call()
	var verdict: Verdict = judge(surface, loads)
	_plant(at, verdict, clampf(1.0 - surface.support_kpa / (loads.y * 1.5), 0.0, 1.0))
	var text: String = describe(surface, loads)
	if surface.water_depth > RoadCheck.MAX_WATER_M:
		text += " Hay %.0f cm de agua." % (surface.water_depth * 100.0)
	return text


func clear() -> void:
	for stake: Node in get_children():
		remove_child(stake)
		stake.queue_free()


## Quita las que tocan una zona (X, Z) que ha cambiado: lo que decían ya no vale.
func forget(area: Rect2) -> void:
	for stake: Node3D in get_children():
		if area.grow(AROUND_M).has_point(Vector2(stake.position.x, stake.position.z)):
			remove_child(stake)
			stake.queue_free()


static func judge(surface: SurfaceSample, loads: Vector3) -> Verdict:
	var holds: float = surface.support_kpa * RoadCheck.TOLERANCE
	return Verdict.SINKS if holds < loads.x else Verdict.EMPTY_ONLY if holds < loads.y else Verdict.FIRM


static func describe(surface: SurfaceSample, loads: Vector3) -> String:
	match judge(surface, loads):
		Verdict.SINKS:
			return "La varilla se hunde sola: no aguanta ni el vehículo vacío."
		Verdict.EMPTY_ONLY:
			var part: float = inverse_lerp(loads.x, loads.y, surface.support_kpa * RoadCheck.TOLERANCE)
			return "Aguanta el vehículo con unos %d kg de carga. Con más, se hunde." % (floori(part * loads.z / 50.0) * 50)
	return "Firme: aguanta el vehículo cargado del todo."


func _find_weakest(at: Vector2) -> SurfaceSample:
	var worst: SurfaceSample = null
	for offset: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var point: Vector2 = at + offset * AROUND_M
		var surface: SurfaceSample = _terrain.service.get_surface_sample(Vector3(point.x, 0.0, point.y))
		if surface != null and (worst == null or surface.support_kpa < worst.support_kpa):
			worst = surface
	return worst


func _plant(at: Vector2, verdict: Verdict, softness: float) -> void:
	if get_child_count() >= MAX_COUNT:
		var oldest: Node = get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var stake := Node3D.new()
	stake.set_meta(&"verdict", verdict)
	var rod := CylinderMesh.new()
	rod.top_radius = RADIUS_M
	rod.bottom_radius = RADIUS_M
	rod.height = LENGTH_M
	rod.radial_segments = 6
	_add_piece(stake, rod, Vector3.UP * LENGTH_M * 0.5, Color(0.42, 0.4, 0.38))
	var ribbon := BoxMesh.new()
	ribbon.size = Vector3(0.16, 0.09, 0.01)
	_add_piece(stake, ribbon, Vector3(0.08, LENGTH_M - 0.07, 0.0), COLORS[verdict])
	add_child(stake)
	var ground: float = _terrain.service.get_surface_sample(Vector3(at.x, 0.0, at.y)).height
	stake.position = Vector3(at.x, ground - lerpf(DEPTH_M.x, DEPTH_M.y, softness), at.y)


func _add_piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.position = at
	parent.add_child(view)
