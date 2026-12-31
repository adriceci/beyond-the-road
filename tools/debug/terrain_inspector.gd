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
			for id: int in _inventory.get_material_ids():
				terrain.materials.deposit(center, BRUSH_RADIUS_M,
						minf(BRUSH_MASS_KG, _inventory.get_mass(id)), id, _inventory)
				break
		else:
			terrain.materials.extract_up_to(center, BRUSH_RADIUS_M, BRUSH_MASS_KG, _inventory)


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
		"Resistencia: %.0f kPa" % surface.support_kpa,
		"Agua: %.0f cm" % (surface.water_depth * 100.0),
		"Material excavado: %.0f kg" % _inventory.get_total_mass(),
		"Capas:",
	]) + _describe_layers(Vector2(point.x, point.z)))


## Una línea por capa, de arriba abajo.
func _describe_layers(point: Vector2) -> PackedStringArray:
	var lines := PackedStringArray()
	var column: TerrainColumn = terrain.service.read_column(
			Vector2i(terrain.service.world_to_grid(point).round()))
	for i: int in range(column.layers.size() - 1, -1, -1):
		var layer: TerrainLayer = column.layers[i]
		lines.append("  %s %s: %.1f cm, humedad %d %%" % [layer.material.display_name,
			"suelta" if layer.is_loose() else "compactada al %d %%" % roundi(layer.compaction * 100.0),
			column.get_depth(layer) * 100.0, roundi(layer.moisture * 100.0)])
	lines.append("  Roca")
	return lines
