class_name FootstepAudio
extends AudioModule
## Los pasos, y el roce de un tronco al arrastrarlo.

const BUS: StringName = &"Golpes"
const LEVEL_DB: float = -13.0
## Metros entre un paso y el siguiente.
const WALK_M: float = 0.9
const RUN_M: float = 1.5
const DRAG_M: float = 0.75
const RUN_SPEED: float = 3.0
## Por encima del terreno pisa otra cosa: un tronco, una piedra o una tarima.
const RAISED_M: float = 0.15

var _walked: float = 0.0
var _dragging: SoundLoop
var _holding: bool = false


func _prepare() -> void:
	_dragging = add_loop(&"player_drag", BUS, -12.0)


func resync() -> void:
	_walked = 0.0
	_holding = session.carrier.is_holding()


func update(delta: float) -> void:
	var player: PlayerController = session.player
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var holding: bool = session.carrier.is_holding()
	if holding != _holding:
		_holding = holding
		board.play(&"wood_grab" if holding else &"wood_knock", BUS, -14.0, player.global_position)
	if holding:
		_dragging.position = session.carrier.held.global_position
	_dragging.follow(clampf(speed / 1.2, 0.0, 1.0) if holding else 0.0, delta)
	if session.mode != SpikeSession.Mode.WALKING or not player.is_on_floor():
		return
	_walked += speed * delta
	if _walked < (DRAG_M if holding else RUN_M if speed > RUN_SPEED else WALK_M):
		return
	_walked = 0.0
	board.play(_get_sound(player.global_position), BUS, LEVEL_DB + (3.0 if speed > RUN_SPEED else 0.0),
			player.global_position)


func _get_sound(feet: Vector3) -> StringName:
	var surface: SurfaceSample = session.terrain.service.get_surface_sample(feet)
	if surface == null or feet.y > surface.height + RAISED_M:
		return &"player_step_rock"
	if surface.water_depth > 0.01:
		return &"player_step_water"
	var ground: SurfaceAudio = GroundMix.get_main(surface)
	return ground.step if ground != null else &""
