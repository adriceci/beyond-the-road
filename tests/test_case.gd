class_name TestCase
extends RefCounted
## Base de las pruebas. El runner ejecuta cada método que empieza por "test_".

var tree: SceneTree
var checks: int = 0
var failures: PackedStringArray = []


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)


func check_near(actual: float, expected: float, tolerance: float, description: String) -> void:
	check(absf(actual - expected) <= tolerance,
			"%s: %.6f, se esperaba %.6f ± %.6f" % [description, actual, expected, tolerance])


## Falla una vez por cada problema de la lista.
func check_none(problems: PackedStringArray) -> void:
	checks += 1
	failures.append_array(problems)
