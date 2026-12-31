extends SceneTree
## Ejecuta todas las pruebas de tests/unit y tests/integration. Termina con
## código 0 si pasan todas y 1 si algo falla.
##
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
## Con --fixed-fps la física avanza sin esperar al reloj y las pruebas acaban antes.
## Para ejecutar solo algunos archivos, añade al final "--" y parte de su nombre:
##   ... --script res://tests/run_tests.gd -- materials wheel
## Con "archivo:prueba" se ejecuta solo esa prueba. "-- --list" las enumera.

const FOLDERS: Array[String] = ["res://tests/unit", "res://tests/integration"]

var _total: int = 0
var _failed: int = 0
var _errors := ScriptErrorLog.new()


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	for folder: String in FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if file.begins_with("test_") and file.ends_with(".gd") and _is_selected(file):
				await _run_file(folder.path_join(file))
	print("\n%d pruebas, %d con fallos" % [_total, _failed])
	quit(0 if _failed == 0 and _total > 0 else 1)


func _is_selected(file: String) -> bool:
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	if filters.is_empty() or filters[0] == "--list":
		return true
	for filter: String in filters:
		if file.contains(filter.get_slice(":", 0)):
			return true
	return false


func _is_method_selected(file: String, method_name: String) -> bool:
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	if filters.is_empty():
		return true
	for filter: String in filters:
		if file.contains(filter.get_slice(":", 0)) \
				and (not filter.contains(":") or method_name == filter.get_slice(":", 1)):
			return true
	return false


func _run_file(path: String) -> void:
	print("\n%s" % path.trim_prefix("res://tests/"))
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_report(false, "el archivo no se puede cargar", [])
		return
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		if OS.get_cmdline_user_args().has("--list"):
			print("LIST %s:%s" % [path.get_file().get_basename(), method_name])
			_total += 1
			continue
		if not _is_method_selected(path.get_file(), method_name):
			continue
		var test: TestCase = script.new()
		test.tree = self
		_errors.take()
		await test.call(method_name)
		test.failures.append_array(_errors.take())
		if test.checks == 0:
			test.failures.append("no se completó ninguna comprobación")
		_report(test.failures.is_empty(), method_name, test.failures)


func _report(passed: bool, title: String, failures: PackedStringArray) -> void:
	_total += 1
	print("  [%s] %s" % ["OK" if passed else "FALLO", title])
	if not passed:
		_failed += 1
		for failure: String in failures.slice(0, 5):
			print("      %s" % failure)
		if failures.size() > 5:
			print("      ... y %d más" % (failures.size() - 5))
