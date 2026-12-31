class_name WoodAudio
extends AudioModule
## Árboles que caen y troncos que golpean. Un golpe se nota porque el tronco pierde
## velocidad en un solo paso; así no hace falta pedir los choques al motor de física.

const BUS: StringName = &"Golpes"
const HIT_SPEED: float = 0.7
const STRONG_SPEED: float = 4.0
const GAP_SECONDS: float = 0.12
## Con esta masa el golpe suena con su tono natural; con menos, más agudo.
const HEAVY_KG: float = 150.0

var _speeds: Dictionary[WoodLog, Vector3] = {}
var _wait: float = 0.0
var _branches_in: float = 0.0
var _falling: WoodLog


func _prepare() -> void:
	session.terrain.roadside.piece_broken.connect(func(piece: Breakable) -> void:
		board.play(&"wood_fence", BUS, -5.0, piece.global_position))
	var timber: Timber = session.terrain.timber
	if timber == null:
		return
	timber.tree_felled.connect(func(wood: WoodLog) -> void:
		_falling = wood
		_branches_in = 0.35
		board.play(&"wood_crack", BUS, -4.0, wood.global_position))
	timber.log_cut.connect(func(at: Vector3) -> void: board.play(&"wood_split", BUS, -8.0, at))


func resync() -> void:
	_speeds.clear()


func update(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _branches_in > 0.0:
		_branches_in -= delta
		if _branches_in <= 0.0 and is_instance_valid(_falling) and _falling.has_branches:
			board.play(&"wood_branches", BUS, -10.0, _falling.global_position)
	if session.terrain.timber == null:
		return
	var before: Dictionary[WoodLog, Vector3] = _speeds
	_speeds = {}
	for wood: WoodLog in session.terrain.timber.logs:
		if wood.sleeping or wood.freeze or wood.held:
			continue
		var velocity: Vector3 = wood.linear_velocity
		_speeds[wood] = velocity
		if before.has(wood) and _wait <= 0.0 and not audio.is_settling():
			var lost: float = (before[wood] - velocity).length()
			if lost > HIT_SPEED:
				_wait = GAP_SECONDS
				_hit(wood, clampf(inverse_lerp(HIT_SPEED, STRONG_SPEED, lost), 0.0, 1.0))


func _hit(wood: WoodLog, strength: float) -> void:
	var heavy: float = clampf(wood.mass / HEAVY_KG, 0.0, 1.0)
	# Un trozo ligero o un roce suenan a madera; un tronco que cae, a suelo.
	board.play(&"wood_fall" if heavy * strength > 0.12 else &"wood_knock", BUS,
			lerpf(-20.0, -1.0, strength) - 6.0 * (1.0 - heavy), wood.global_position, 1.3 - 0.3 * heavy)
	if heavy * strength > 0.5:
		audio.duck()
