class_name SaveVersionMigrator
extends RefCounted
## Versiones del esquema de guardado. Al cambiar el contenido de una partida hay que
## subir CURRENT y añadir aquí el paso desde la versión anterior.

const CURRENT: int = 2


## Actualiza state a la versión actual. Devuelve el motivo si no es posible, o una
## cadena vacía.
static func migrate(state: Dictionary, version: int) -> String:
	if version > CURRENT:
		return "La partida es de una versión más nueva del juego (esquema %d)" % version
	if version < 1:
		return "Versión de esquema no válida (%d)" % version
	if version < 2:
		_add_shovel(state)
	return ""


## Versión 2: la palada en mano es un inventario más.
static func _add_shovel(state: Dictionary) -> void:
	var inventories: Variant = state.get("inventories")
	if inventories is Dictionary:
		inventories["shovel"] = {"mass": {}, "moisture": {}}
