class_name TerrainInspector
extends Node3D
## Modo de observación: muestra los datos del punto que hay bajo el ratón y permite
## excavar (clic) o depositar (Mayús + clic) sin personaje. El material pasa por un
## inventario propio, así que tampoco aquí se crea ni se pierde masa.

const RAY_LENGTH: float = 300.0
const TERRAIN_MASK: int = 1
const BRUSH_RADIUS_M: float = 0.8
const BRUSH_MASS_KG: float = 60.0
const CAPACITY_KG: float = 5000.0

@export var terrain: TerrainWorld
@export var label: Label

var _has_point: bool = false
var _inventory: MaterialInventory

@onready var _marker: MeshInstance3D = $Marker


func _ready() -> void:
	_inventory = terrain.materials.create_inventory("debug", CAPACITY_KG)


func set_active(active: bool) -> void:
	set_physics_process(active)
	set_process_unhandled_input(active)
	visible = active
	label.visible = active


func _physics_process(_delta: float) -> void:
	inspect(get_viewport().get_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use_tool") and _has_point:
		var center := Vector2(_marker.global_position.x, _marker.global_position.z)
		if Input.is_action_pressed("run"):
			terrain.materials.deposit(center, BRUSH_RADIUS_M, BRUSH_MASS_KG,
					terrain.generator.material.material_id, _inventory)
		else:
			terrain.materials.extract(center, BRUSH_RADIUS_M, BRUSH_MASS_KG, _inventory)


func inspect(screen_position: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var from: Vector3 = camera.project_ray_origin(screen_position)
	var to: Vector3 = from + camera.project_ray_normal(screen_position) * RAY_LENGTH
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, TERRAIN_MASK))
	var surface: SurfaceSample = null
	if not hit.is_empty():
		surface = terrain.service.get_surface_sample(hit["position"])
	_has_point = surface != null
	_marker.visible = _has_point
	if not _has_point:
		label.text = "Pasa el ratón sobre el terreno"
		return
	var point: Vector3 = hit["position"]
	_marker.global_position = point
	label.text = "\n".join(PackedStringArray([
		"Posición: %.2f, %.2f m" % [point.x, point.z],
		"Altura: %.3f m (colisión %.3f m)" % [surface.height, point.y],
		"Pendiente: %.1f°" % rad_to_deg(surface.normal.angle_to(Vector3.UP)),
		"Material: %s" % surface.material.display_name,
		"Humedad: %d %%  Compactación: %d %%" % [
			roundi(surface.moisture * 100.0), roundi(surface.compaction * 100.0)],
		"Material suelto: %.1f cm" % (surface.loose_depth * 100.0),
		"Resistencia: %.0f kPa" % surface.get_strength_kpa(),
		"Material excavado: %.0f kg" % _inventory.get_total_mass(),
	]))
