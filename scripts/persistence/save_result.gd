class_name SaveResult
extends RefCounted
## Resultado de guardar o cargar una partida.

var ok: bool = false
var error: String = ""
## Estado leído del archivo. Solo al cargar.
var state: Dictionary = {}
## Se ha usado la copia anterior porque el archivo principal no era válido.
var used_backup: bool = false


static func success(loaded_state: Dictionary = {}) -> SaveResult:
	var result := SaveResult.new()
	result.ok = true
	result.state = loaded_state
	return result


static func failure(reason: String) -> SaveResult:
	var result := SaveResult.new()
	result.error = reason
	return result
