class_name PlayerAnimator
extends CharacterRig
## Elige la animación del personaje a pie según lo que esté haciendo y le pone en las manos
## la herramienta que toque. Solo mira el juego: nunca lo cambia.

## Velocidades a las que están dibujadas las animaciones de moverse, en m/s.
const STRIDES: Dictionary[StringName, float] = {&"walk": 2.2, &"run": 4.5, &"drag_walk": 1.21, &"log_push": 1.5}
## Herramienta de cada acción y postura con la que se lleva.
const TOOL_MODELS: Dictionary[ToolDefinition.Action, StringName] = {
	ToolDefinition.Action.EXTRACT: &"shovel", ToolDefinition.Action.DEPOSIT: &"shovel",
	ToolDefinition.Action.COMPACT: &"tamper", ToolDefinition.Action.LEVEL: &"rake",
	ToolDefinition.Action.SAW: &"chainsaw", ToolDefinition.Action.BREAK: &"pickaxe"}
const WORK_CLIPS: Dictionary[ToolDefinition.Action, StringName] = {
	ToolDefinition.Action.EXTRACT: &"shovel_dig", ToolDefinition.Action.DEPOSIT: &"shovel_deposit",
	ToolDefinition.Action.COMPACT: &"tamper_compact", ToolDefinition.Action.LEVEL: &"rake_level",
	ToolDefinition.Action.SAW: &"chainsaw_tree", ToolDefinition.Action.BREAK: &"pickaxe_break"}
## Distancia de los pies al punto de trabajo con la que está dibujada cada animación.
const REACH_M: Dictionary[StringName, float] = {
	&"shovel_dig": 1.3, &"shovel_deposit": 1.66, &"shovel_stump": 0.9, &"tamper_compact": 0.9,
	&"rake_level": 1.0, &"chainsaw_tree": 0.9, &"chainsaw_log": 1.1, &"pickaxe_break": 0.9}
## El modelo se adelanta o se retrasa para llegar, sin mover el cuerpo que choca.
const MAX_STEP_FORWARD_M: float = 1.2
const MAX_STEP_BACK_M: float = 0.35
const STEP_SPEED: float = 9.0
## Alturas a las que están dibujados los dos cortes de un árbol.
const LOW_CUT_M: float = 0.22
const HIGH_CUT_M: float = 1.3
## Animaciones en las que la parte de arriba es la de llevar la herramienta.
const FREE_HANDS: Array[StringName] = [&"idle", &"walk", &"run", &"jump_rise", &"jump_fall", &"jump_land"]
const HOLDS: Array[StringName] = [&"hold_shovel", &"hold_tamper", &"hold_rake", &"hold_chainsaw",
	&"hold_pickaxe", &"hold_stone"]
const MOVING_SPEED: float = 0.25
## Un bache corto no cuenta como caída.
const FALL_SECONDS: float = 0.15
## Cuándo cambia la herramienta dentro del gesto de cambiarla.
const SWAP_SECONDS: float = 0.2
## Con el botón pulsado hay un instante entre un uso y el siguiente: no se deja la postura.
const WORK_GAP_SECONDS: float = 0.08
## El pico va de las manos al aire sin pasar antes por la roca.
const LIFT_SECONDS: float = 0.3
const LAYER_SECONDS: float = 0.12
## Lo que se mantiene la postura de empujar al perder el contacto un momento.
const PUSH_SECONDS: float = 0.2

@export var player: PlayerController

var tools: ToolController
var carrier: LogCarrier
var pusher: LogPusher

var _models: Dictionary[StringName, Node3D] = {}
var _load: MeshInstance3D
var _load_material := StandardMaterial3D.new()
var _portfolio: Node3D
## Herramienta en las manos, o vacío.
var _held: StringName = &""
var _swap_left: float = 0.0
var _hold_weight: float = 0.0
## Gesto que se hace una vez, y lo que le queda.
var _gesture: StringName = &""
var _gesture_left: float = 0.0
var _gesture_locks: bool = false
var _reading: StringName = &""
var _air: float = 0.0
var _was_dragging: bool = false
var _push_left: float = 0.0
## Trabajo en curso o recién terminado, y lo que se conserva su postura.
var _work: StringName = &""
var _work_left: float = 0.0


func _build() -> StringName:
	var hand := BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = "Tool"
	for model: StringName in [&"shovel", &"tamper", &"rake", &"chainsaw", &"pickaxe"]:
		_models[model] = (load("res://resources/models/%s.glb" % model) as PackedScene).instantiate()
		_models[model].visible = false
		hand.add_child(_models[model])
	_load = _models[&"shovel"].find_child("Load")
	_load.visible = false
	_load.material_override = _load_material
	_load_material.roughness = 1.0
	_portfolio = preload("res://resources/models/portfolio.glb").instantiate()
	_portfolio.visible = false
	add_child(_portfolio)

	# Los dos cortes de un árbol se mezclan según la altura.
	var tree_cut: StringName = _add_layer(&"cut_height", _add_clip(&"chainsaw_tree_low"), _add_clip(&"chainsaw_tree_high"))
	var base: StringName = _add_switch(&"base", [&"idle", &"walk", &"run", &"jump_rise", &"jump_fall", &"jump_land",
		&"shovel_dig", &"shovel_deposit", &"shovel_stump", &"tamper_compact", &"rake_level", &"chainsaw_tree",
		&"chainsaw_log", &"pickaxe_break", &"drag_grab", &"drag_idle", &"drag_walk", &"drag_release", &"log_push",
		&"cargo_load", &"cargo_unload", &"cargo_dump", &"board_read", &"portfolio_read"],
		{&"chainsaw_tree": tree_cut})
	var held: StringName = _add_layer(&"hold_layer", base, _add_switch(&"hold", HOLDS), upper_body)
	var swap := AnimationNodeOneShot.new()
	swap.fadein_time = 0.08
	swap.fadeout_time = 0.12
	_filter(swap, upper_body)
	_graph.add_node("swap", swap)
	_graph.connect_node("swap", 0, held)
	_graph.connect_node("swap", 1, _add_clip(&"tool_swap"))
	return &"swap"


## Material que lleva la pala, de 0 (vacía) a 1 (llena).
func show_load(fill: float, color: Color) -> void:
	_load.visible = fill > 0.0
	_load.scale = Vector3.ONE * maxf(pow(fill, 1.0 / 3.0), 0.01)
	_load_material.albedo_color = color


## Hace un gesto una vez, mirando a point. Si locks es falso, andar lo interrumpe.
func gesture(clip: StringName, point: Vector3, locks: bool = true) -> void:
	_gesture_locks = locks
	_gesture = clip
	_gesture_left = get_clip_length(clip)
	player.look_point = point


## Está en medio de un gesto que hay que terminar antes de hacer otra cosa.
func is_locked() -> bool:
	return _gesture != &"" and _gesture_locks and _gesture_left > 0.0


## Lee el tablón o el portafolios con el juego detenido. Vacío para dejarlo.
func read(clip: StringName) -> void:
	_reading = clip
	process_mode = Node.PROCESS_MODE_INHERIT if clip == &"" else Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if tools == null or not is_visible_in_tree():
		return
	var clip: StringName = _choose(delta)
	play(&"base", clip, LIFT_SECONDS if clip == &"pickaxe_break" else FADE_SECONDS)
	_pace(clip)
	_step_to_work(clip, delta)
	_hold(clip, delta)
	_portfolio.visible = clip == &"portfolio_read"


func _choose(delta: float) -> StringName:
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var moving: bool = speed > MOVING_SPEED
	_push_left = PUSH_SECONDS if pusher.is_pushing() and moving else _push_left - delta
	if _reading != &"":
		return _reading
	if tools.is_using():
		_end_gesture()
		_work = _choose_work()
		_work_left = WORK_GAP_SECONDS
		return _work
	_work_left -= delta
	if _work_left > 0.0 and not moving:
		return _work
	_work = &""
	if carrier.is_holding() != _was_dragging:
		_was_dragging = carrier.is_holding()
		_gesture = &"drag_grab" if _was_dragging else &"drag_release"
		_gesture_left = get_clip_length(_gesture)
		# Un tronco también se suelta solo: eso no debe parar a quien anda.
		_gesture_locks = _was_dragging
	var grounded: bool = player.is_on_floor()
	if not grounded:
		_air += delta
		if player.velocity.y > 1.0 or _air > FALL_SECONDS:
			_end_gesture()
			return &"jump_rise" if player.velocity.y > 0.0 else &"jump_fall"
	else:
		if _gesture == &"" and get_playing(&"base") == &"jump_fall" and not moving:
			_gesture = &"jump_land"
			_gesture_locks = false
			_gesture_left = get_clip_length(_gesture)
		_air = 0.0
	if _gesture != &"":
		_gesture_left -= delta
		if _gesture_left > 0.0 and (_gesture_locks or not moving):
			return _gesture
		_end_gesture()
	if carrier.is_holding():
		return &"drag_walk" if moving else &"drag_idle"
	if _push_left > 0.0:
		return &"log_push"
	if not moving:
		return &"idle"
	return &"run" if speed > (STRIDES[&"walk"] + STRIDES[&"run"]) * 0.5 else &"walk"


func _choose_work() -> StringName:
	var action: ToolDefinition.Action = tools.get_tool_in_use().action
	if action == ToolDefinition.Action.EXTRACT and tools.is_working_on_object():
		return &"shovel_stump"
	if action == ToolDefinition.Action.SAW and tools.is_cutting_log():
		return &"chainsaw_log"
	return WORK_CLIPS[action]


func _end_gesture() -> void:
	if _gesture != &"":
		_gesture = &""
		if not tools.is_using():
			player.look_point = Vector3.INF


## Los pasos van a la velocidad a la que se mueve; el trabajo, a la del avance de la
## herramienta.
func _pace(clip: StringName) -> void:
	if STRIDES.has(clip):
		var way: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
		# Al tirar de un tronco también se anda hacia atrás.
		var backwards: bool = clip == &"drag_walk" and way.dot(-player.get_facing().z) < 0.0
		set_speed(clip, way.length() / STRIDES[clip] * (-1.0 if backwards else 1.0))
	elif tools.is_using():
		if clip == &"chainsaw_tree":
			set_weight(&"cut_height", inverse_lerp(LOW_CUT_M, HIGH_CUT_M, clampf(tools.aimed_along, LOW_CUT_M, HIGH_CUT_M)))
			for cut: StringName in [&"chainsaw_tree_low", &"chainsaw_tree_high"]:
				seek(cut, tools.progress * get_clip_length(cut))
		elif clip == &"chainsaw_log":
			seek(clip, tools.progress * get_clip_length(clip))
		else:
			seek(clip, fposmod(tools.progress * tools.get_use_duration(), get_clip_length(clip)))


## La herramienta cae donde se trabaja aunque los pies estén algo más cerca o más lejos.
func _step_to_work(clip: StringName, delta: float) -> void:
	var step: float = 0.0
	if clip == _work and REACH_M.has(clip):
		var away: Vector3 = tools.get_work_point() - player.global_position
		step = clampf(Vector2(away.x, away.z).length() - REACH_M[clip], -MAX_STEP_BACK_M, MAX_STEP_FORWARD_M)
	position.z = lerpf(position.z, -step, 1.0 - exp(-STEP_SPEED * delta))


func _hold(clip: StringName, delta: float) -> void:
	var free: bool = FREE_HANDS.has(clip)
	var working: bool = clip == _work
	var wanted: StringName = &""
	if working:
		wanted = TOOL_MODELS[tools.get_tool_in_use().action] if tools.is_using() else _held
	elif free:
		wanted = TOOL_MODELS.get(tools.current.action, &"")
		# Con las manos libres no se deja la pala si lleva material.
		if wanted == &"" and _load.visible:
			wanted = &"shovel"
	if working or not free or _held == &"" or wanted == &"":
		_swap_left = 0.0
		if wanted != _held:
			_show_tool(wanted)
	elif _swap_left > 0.0:
		_swap_left -= delta
		if _swap_left <= 0.0:
			_show_tool(wanted)
	elif wanted != _held:
		# Al cambiar una por otra se hace el gesto, y la nueva aparece a la mitad.
		_swap_left = SWAP_SECONDS
		_tree.set("parameters/swap/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var carrying: bool = tools.hands.is_holding()
	if carrying:
		play(&"hold", &"hold_stone")
	elif _held != &"":
		play(&"hold", StringName("hold_%s" % _held))
	var weight: float = 1.0 if free and (carrying or _held != &"") else 0.0
	_hold_weight = move_toward(_hold_weight, weight, delta / LAYER_SECONDS)
	set_weight(&"hold_layer", _hold_weight)
	if _held == &"chainsaw":
		(_models[_held].get_node("AnimationPlayer") as AnimationPlayer).play(&"cutting" if working else &"engine_idle")


func _show_tool(tool: StringName) -> void:
	for model: StringName in _models:
		_models[model].visible = model == tool
	_held = tool
