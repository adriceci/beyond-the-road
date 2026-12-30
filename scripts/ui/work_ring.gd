class_name WorkRing
extends Control
## Punto que marca adónde se apunta y anillo que se completa mientras se trabaja.

const RADIUS: float = 24.0

## De 0 a 1, o negativo si no se está trabajando.
var progress: float = -1.0:
	set(value):
		if value != progress:
			progress = value
			queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(HudStyle.DARK, 0.7), true, -1.0, true)
	draw_circle(Vector2.ZERO, 3.5, HudStyle.LIGHT, true, -1.0, true)
	if progress < 0.0:
		return
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 48, Color(HudStyle.DARK, 0.55), 7.0, true)
	if progress > 0.0:
		draw_arc(Vector2.ZERO, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, HudStyle.WARNING, 5.0, true)
