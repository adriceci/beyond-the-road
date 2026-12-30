class_name CharacterRig
extends Node3D
## Modelo del personaje con las piezas para mezclar sus animaciones. Lo usan quien va a pie
## (PlayerAnimator) y quien conduce (DriverAnimator).
##
## Cada animación pasa por tres nodos: la animación, su posición y su velocidad. Un
## conmutador elige una de varias y una capa pone otra encima en algunos huesos.

const FADE_SECONDS: float = 0.15

var skeleton: Skeleton3D
## Huesos de cintura para arriba, con lo que se lleve en las manos.
var upper_body: PackedStringArray = []

var _player: AnimationPlayer
var _tree: AnimationTree
var _graph := AnimationNodeBlendTree.new()
var _bone_path: String
## Animación elegida en cada conmutador.
var _chosen: Dictionary[StringName, StringName] = {}


func _ready() -> void:
	skeleton = find_children("*", "Skeleton3D", true, false)[0]
	_player = find_children("*", "AnimationPlayer", true, false)[0]
	# Se mueve en cada fotograma, no en cada paso de la física.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bone_path = "%s:" % _player.get_node(_player.root_node).get_path_to(skeleton)
	upper_body = _get_branch("Spine")
	var output: StringName = _build()
	_graph.connect_node("output", 0, output)
	_tree = AnimationTree.new()
	_tree.name = "Mixer"
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_player)
	_tree.tree_root = _graph
	_tree.active = true


## Monta la mezcla y devuelve el nodo del que sale.
func _build() -> StringName:
	return &""


func get_clip_length(clip: StringName) -> float:
	return _player.get_animation(clip).length


## Elige la animación de un conmutador. Si no era la elegida, empieza desde el principio.
func play(switch: StringName, clip: StringName, fade: float = FADE_SECONDS) -> void:
	if _chosen.get(switch) == clip:
		return
	_chosen[switch] = clip
	(_graph.get_node(switch) as AnimationNodeTransition).xfade_time = fade
	_tree.set("parameters/%s/transition_request" % switch, String(clip))


func get_playing(switch: StringName) -> StringName:
	return _chosen.get(switch, &"")


## Coloca una animación en un punto. Hay que repetirlo en cada fotograma.
func seek(clip: StringName, seconds: float) -> void:
	_tree.set("parameters/seek_%s/seek_request" % clip, clampf(seconds, 0.0, get_clip_length(clip)))


func set_speed(clip: StringName, scale_factor: float) -> void:
	_tree.set("parameters/speed_%s/scale" % clip, scale_factor)


## Cuánto se nota una capa, de 0 a 1.
func set_weight(layer: StringName, weight: float) -> void:
	_tree.set("parameters/%s/blend_amount" % layer, weight)


## Aplica los cambios ya, sin esperar al siguiente fotograma.
func refresh() -> void:
	_tree.advance(0.0)


func _add_clip(clip: StringName) -> StringName:
	var animation := AnimationNodeAnimation.new()
	animation.animation = clip
	_graph.add_node("clip_%s" % clip, animation)
	_graph.add_node("seek_%s" % clip, AnimationNodeTimeSeek.new())
	_graph.add_node("speed_%s" % clip, AnimationNodeTimeScale.new())
	_graph.connect_node("seek_%s" % clip, 0, "clip_%s" % clip)
	_graph.connect_node("speed_%s" % clip, 0, "seek_%s" % clip)
	return "speed_%s" % clip


## Conmutador entre animaciones. sources dice de qué nodo sale cada una; las que no están
## salen de su propio archivo.
func _add_switch(switch: StringName, clips: Array[StringName],
		sources: Dictionary[StringName, StringName] = {}) -> StringName:
	var node := AnimationNodeTransition.new()
	_graph.add_node(switch, node)
	for i: int in clips.size():
		node.add_input(clips[i])
		_graph.connect_node(switch, i, sources[clips[i]] if sources.has(clips[i]) else _add_clip(clips[i]))
	return switch


## Capa que pone top sobre base en los huesos dados, o en todos.
func _add_layer(layer: StringName, base: StringName, top: StringName,
		bones: PackedStringArray = []) -> StringName:
	var node := AnimationNodeBlend2.new()
	_filter(node, bones)
	_graph.add_node(layer, node)
	_graph.connect_node(layer, 0, base)
	_graph.connect_node(layer, 1, top)
	return layer


func _filter(node: AnimationNode, bones: PackedStringArray) -> void:
	node.filter_enabled = not bones.is_empty()
	for bone: String in bones:
		node.set_filter_path(NodePath(_bone_path + bone), true)


## Un hueso y todos los que cuelgan de él.
func _get_branch(bone: String) -> PackedStringArray:
	var result: PackedStringArray = [bone]
	for child: int in skeleton.get_bone_children(skeleton.find_bone(bone)):
		result.append_array(_get_branch(skeleton.get_bone_name(child)))
	return result
