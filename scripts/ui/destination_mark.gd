class_name DestinationMark
extends Control
## Marca en el borde de la pantalla hacia el destino. Recorre el borde como lo haría una
## aguja: arriba si está delante, a los lados si está a los lados y abajo si está detrás.
## Desaparece al mirarlo de cerca.

## Más cerca de esto, y a la vista, no hace falta.
const NEAR_M: float = 40.0
const EDGE_PX: float = 20.0
const SIZE_PX: float = 13.0

## Hacia dónde está, en radianes: 0 delante, positivo a la derecha.
var angle: float = 0.0


func point_to(target: Vector3, camera: Camera3D) -> void:
	var local: Vector3 = camera.global_transform.affine_inverse() * target
	var forward: Vector3 = -camera.global_basis.z
	var offset: Vector3 = target - camera.global_position
	angle = Vector2(forward.x, forward.z).angle_to(Vector2(offset.x, offset.z))
	var in_view: bool = local.z < 0.0 and get_viewport_rect().has_point(camera.unproject_position(target))
	visible = not (in_view and offset.length() < NEAR_M)
	queue_redraw()


func _draw() -> void:
	var half: Vector2 = size * 0.5 - Vector2.ONE * EDGE_PX
	var way: Vector2 = Vector2.UP.rotated(angle)
	# Hasta donde la dirección toca el borde.
	var reach: float = minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	var tip: Vector2 = size * 0.5 + way * reach
	var side: Vector2 = way.orthogonal() * SIZE_PX * 0.75
	var back: Vector2 = tip - way * SIZE_PX * 1.3
	var shape := PackedVector2Array([tip, back + side, back - side])
	draw_colored_polygon(shape, HudStyle.LIGHT)
	shape.append(tip)
	draw_polyline(shape, HudStyle.DARK, 2.0, true)
