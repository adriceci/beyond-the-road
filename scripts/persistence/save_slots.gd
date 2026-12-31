class_name SaveSlots
extends RefCounted
## Los huecos de partida del juego y lo que se enseña de cada uno. El resumen va en un archivo
## aparte para no tener que leer la partida entera.

const MANUAL: Array[String] = ["valley", "valley_2", "valley_3"]
const AUTOSAVE: String = "valley_auto"
const NAMES: Dictionary[String, String] = {
	"valley": "Partida 1",
	"valley_2": "Partida 2",
	"valley_3": "Partida 3",
	"valley_auto": "Guardado automático",
}


static func _get_path(saves: SaveGameService, slot: String) -> String:
	return saves.get_path(slot).get_basename() + ".json"


static func write_summary(saves: SaveGameService, slot: String, summary: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(_get_path(saves, slot), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(summary))


## Vacío si no hay partida o es anterior a los resúmenes.
static func read_summary(saves: SaveGameService, slot: String) -> Dictionary:
	var path: String = _get_path(saves, slot)
	if not saves.has_save(slot) or not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## Región en la que se guardó, o vacío si no se sabe.
static func get_region(saves: SaveGameService, slot: String) -> String:
	var region: Variant = read_summary(saves, slot).get("region", "")
	return region if region is String and RegionCatalog.has(region) else ""


## Una línea para la lista: dónde, cuánto dinero y cuándo.
static func describe(saves: SaveGameService, slot: String) -> String:
	if not saves.has_save(slot):
		return "Vacía"
	var summary: Dictionary = read_summary(saves, slot)
	if summary.is_empty():
		return "Partida guardada"
	return "%s · %d € · %s" % [summary.get("place", ""), int(summary.get("money", 0)), summary.get("date", "")]


## El hueco que se guardó el último, o una cadena vacía.
static func find_last(saves: SaveGameService) -> String:
	var best: String = ""
	var newest: int = -1
	for slot: String in NAMES:
		if not saves.has_save(slot):
			continue
		var path: String = saves.get_path(slot) if FileAccess.file_exists(saves.get_path(slot)) else saves.get_backup_path(slot)
		var time: int = FileAccess.get_modified_time(path)
		if time > newest:
			newest = time
			best = slot
	return best
