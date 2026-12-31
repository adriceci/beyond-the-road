class_name ScriptErrorLog
extends Logger
## Recoge los errores de código que aparecen durante una prueba. Uno solo interrumpe la
## función en la que ocurre, así que la prueba podría darse por buena sin haber terminado.

var _errors: PackedStringArray = []
## Los errores pueden venir de cualquier hilo.
var _mutex := Mutex.new()


func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_mutex.lock()
	_errors.append("error de código en %s:%d: %s" % [file.get_file(), line, rationale if not rationale.is_empty() else code])
	_mutex.unlock()


## Los que hay desde la última vez, sin repetir.
func take() -> PackedStringArray:
	_mutex.lock()
	var result: PackedStringArray = []
	for error: String in _errors:
		if not result.has(error):
			result.append(error)
	_errors.clear()
	_mutex.unlock()
	return result
