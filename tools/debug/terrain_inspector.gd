class_name TerrainInspector
extends Node3D
## Muestra los datos del punto del terreno que hay bajo el ratón y compara la
## altura consultada con la altura de la colisión.

const RAY_LENGTH: float = 300.0

@export var terrain: TerrainWorld
@export var label: Label

@onready var _marker: MeshInstance3D = $Marker


func _physics_process(_delta: float) -> void:
	inspect(get_viewport().get_mouse_position())


func inspect(screen_position: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var from: Vector3 = camera.project_ray_origin(screen_position)
	var to: Vector3 = from + camera.project_ray_normal(screen_position) * RAY_LENGTH
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to))
	var surface: SurfaceSample = null
	if not hit.is_empty():
		surface = terrain.service.get_surface_sample(hit["position"])
	_marker.visible = surface != null
	if surface == null:
		label.text = "Pasa el ratón sobre el terreno"
		return
	var point: Vector3 = hit["position"]
	_marker.global_position = point
	label.text = "\n".join(PackedStringArray([
		"Posición: %.2f, %.2f m" % [point.x, point.z],
		"Altura: %.3f m (colisión %.3f m)" % [surface.height, point.y],
		"Pendiente: %.1f°" % rad_to_deg(surface.normal.angle_to(Vector3.UP)),
		"Material: %s" % (surface.material.display_name if surface.material else "desconocido"),
		"Humedad: %d %%  Compactación: %d %%" % [
			roundi(surface.moisture * 100.0), roundi(surface.compaction * 100.0)],
	]))
