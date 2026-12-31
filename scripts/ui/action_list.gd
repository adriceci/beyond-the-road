class_name ActionList
extends VBoxContainer
## Lista de acciones con la tecla de cada una. Solo se rehace cuando cambia.

var _shown: Array[PackedStringArray] = []


## Cada fila lleva el texto y, detrás, sus acciones de entrada (ver InputGlyph).
func show_actions(rows: Array[PackedStringArray]) -> void:
	visible = not rows.is_empty()
	if rows == _shown:
		return
	_shown = rows
	HudStyle.clear(self)
	for row: PackedStringArray in rows:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_END
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 8)
		line.add_child(HudStyle.make_label(row[0], &"Outlined"))
		for source: String in row.slice(1):
			line.add_child(InputGlyph.create(source, HudStyle.PLAY_SCALE))
		add_child(line)


## Vuelve a dibujar las teclas, que pueden haber cambiado.
func refresh() -> void:
	var rows: Array[PackedStringArray] = _shown
	_shown = []
	show_actions(rows)


func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for row: PackedStringArray in _shown:
		texts.append(row[0])
	return texts
