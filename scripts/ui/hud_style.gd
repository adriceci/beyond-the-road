class_name HudStyle
extends RefCounted
## Colores de la interfaz. Los textos y paneles toman los suyos de hud_theme.tres.

const LIGHT := Color(0.953, 0.925, 0.867)
const DARK := Color(0.11, 0.094, 0.078)
## Suelo blando o trabajo en curso.
const WARNING := Color(0.949, 0.694, 0.204)
## Se hunde o patina.
const DANGER := Color(0.91, 0.337, 0.184)
## Aviso que no es un problema, como los testigos azules de un coche.
const INFO := Color(0.44, 0.74, 0.95)
## Algo encendido a propósito, como las luces.
const GOOD := Color(0.55, 0.82, 0.45)
## Tamaño de la interfaz durante el juego respecto al de los menús.
const PLAY_SCALE: float = 0.8


static func make_label(text: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Una copia del tema con la letra y los márgenes más pequeños. Los menús siguen con el original.
static func shrink(theme: Theme, factor: float) -> Theme:
	var small: Theme = theme.duplicate()
	small.default_font_size = roundi(theme.default_font_size * factor)
	for type: String in theme.get_font_size_type_list():
		for item: String in theme.get_font_size_list(type):
			small.set_font_size(item, type, roundi(theme.get_font_size(item, type) * factor))
	for type: String in theme.get_stylebox_type_list():
		for item: String in theme.get_stylebox_list(type):
			var box: StyleBox = theme.get_stylebox(item, type).duplicate()
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				if box.get_content_margin(side) > 0.0:
					box.set_content_margin(side, box.get_content_margin(side) * factor)
			small.set_stylebox(item, type, box)
	return small


## Quita los hijos ya, sin esperar al final del fotograma, para que no cuenten al colocar.
static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
