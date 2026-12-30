class_name FramePause
extends RefCounted
## Reparte un trabajo largo del hilo principal en varios frames, para que la pantalla siga
## viva mientras tanto.

## Trabajo seguido antes de dejar dibujar un frame.
const BUDGET_USEC: int = 25000

var _tree: SceneTree
var _start: int


func _init(tree: SceneTree) -> void:
	_tree = tree
	_start = Time.get_ticks_usec()


## Se llama entre dos pasos del trabajo. Solo espera si toca.
func rest() -> void:
	if Time.get_ticks_usec() - _start >= BUDGET_USEC:
		await _tree.process_frame
		_start = Time.get_ticks_usec()
