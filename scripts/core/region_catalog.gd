class_name RegionCatalog
extends RefCounted
## Las regiones del juego, en el orden en que se abren.

const FIRST: String = "valley-1"
## Por world_id: nombre, escena, nivel de reputación que hace falta y cómo es.
const LIST: Dictionary[String, Dictionary] = {
	"valley-1": {"name": "Valle", "scene": "res://scenes/region/valley.tscn", "level": 0,
		"text": "Donde empieza todo: tierra, algo de barro y un derrumbe."},
	"forest-1": {"name": "Bosque salvaje", "scene": "res://scenes/region/forest.tscn", "level": 1,
		"text": "Cerrado y húmedo. Barro hondo, charcos y troncos cruzados. Pide neumáticos de barro."},
	"highlands-1": {"name": "Altos de roca", "scene": "res://scenes/region/highlands.tscn", "level": 2,
		"text": "Cuestas largas, roca a la vista y piedras sueltas. Pide reductora y paciencia."},
	"pass-1": {"name": "Paso helado", "scene": "res://scenes/region/pass.tscn", "level": 3,
		"text": "Nieve por todas partes y ventisqueros que cierran el camino. Pide neumáticos de nieve."},
	"lost-1": {"name": "Territorio perdido", "scene": "res://scenes/region/lost.tscn", "level": 4,
		"text": "Una carretera rota entre bancos de arena. Nadie va a ir a buscarte."},
}


static func has(world_id: String) -> bool:
	return LIST.has(world_id)


static func get_region_name(world_id: String) -> String:
	return LIST[world_id]["name"] if LIST.has(world_id) else ""
