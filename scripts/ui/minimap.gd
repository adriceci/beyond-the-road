class_name Minimap
extends PanelContainer
## Lo que rodea al vehículo, con el frente hacia arriba.

const SIZE := Vector2(190.0, 190.0)
const ZOOM: float = 3.2

var view := MapView.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.custom_minimum_size = SIZE
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.show_names = false
	view.zoom = ZOOM
	add_child(view)


func show_around(body: Node3D) -> void:
	var forward: Vector3 = -body.global_basis.z
	view.center = Vector2(body.global_position.x, body.global_position.z)
	view.turn = -Compass.get_bearing(Vector2(forward.x, forward.z))
	view.queue_redraw()
