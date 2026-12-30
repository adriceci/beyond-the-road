class_name WoodPanel
extends Panel
## Tablas del tablón de anuncios.

const PLANK_PX: float = 116.0


func _draw() -> void:
	var y: float = PLANK_PX
	while y < size.y - 20.0:
		draw_line(Vector2(16.0, y), Vector2(size.x - 16.0, y), Color(0.0, 0.0, 0.0, 0.28), 3.0)
		draw_line(Vector2(16.0, y + 3.0), Vector2(size.x - 16.0, y + 3.0), Color(1.0, 1.0, 1.0, 0.06), 2.0)
		y += PLANK_PX
