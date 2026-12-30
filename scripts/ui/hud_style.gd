class_name HudStyle
extends RefCounted
## Colores de la interfaz. Los textos y paneles toman los suyos de hud_theme.tres.

const LIGHT := Color(0.953, 0.925, 0.867)
const DARK := Color(0.11, 0.094, 0.078)
## Suelo blando o trabajo en curso.
const WARNING := Color(0.949, 0.694, 0.204)
## Se hunde o patina.
const DANGER := Color(0.91, 0.337, 0.184)


static func make_label(text: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Quita los hijos ya, sin esperar al final del fotograma, para que no cuenten al colocar.
static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
