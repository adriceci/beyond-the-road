class_name TornScrap
extends Control
## Lo que queda en el tablón al arrancar una hoja: la tira de papel bajo la chincheta.


func _init() -> void:
	size = Vector2(OrderSheet.PINNED_SIZE.x, 42.0)
	pivot_offset = Vector2(size.x * 0.5, 16.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	Paper.draw_sheet(self, size, false, true)
	Paper.draw_pin(self, pivot_offset)
