class_name ToolAudio
extends AudioModule
## Las herramientas, la carga y las piedras que se cogen.

const BUS: StringName = &"Herramientas"
const LEVEL_DB: float = -10.0
## Cada cuánto da un golpe cada herramienta mientras se usa, en segundos.
const BEATS: Dictionary[int, float] = {
	ToolDefinition.Action.EXTRACT: 0.5,
	ToolDefinition.Action.DEPOSIT: 0.4,
	ToolDefinition.Action.COMPACT: 0.5,
	ToolDefinition.Action.LEVEL: 0.5,
	ToolDefinition.Action.BREAK: 1.0,
}
## Sacar un tocón cuesta más y va más despacio.
const STUMP_BEAT: float = 0.8
## Manteniendo el botón, un uso empieza justo después del anterior.
const CHAIN_SECONDS: float = 0.02
const FIRM_COMPACTION: float = 0.75

var _tools: ToolController
var _saw_idle: SoundLoop
var _saw_cut: SoundLoop
var _wait: float = 0.0
var _idle: float = 0.0
var _last: AudioStreamPlayer3D


func _prepare() -> void:
	_tools = session.tools
	_saw_idle = add_loop(&"tool_saw_idle", BUS, -20.0)
	_saw_cut = add_loop(&"tool_saw_cut", BUS, -7.0)
	_tools.use_advanced.connect(_on_use_advanced)
	session.terrain.rock_broken.connect(func(at: Vector3) -> void:
		board.play(&"tool_rock_break", BUS, -5.0, at))
	session.cargo_moved.connect(func() -> void:
		board.play(&"tool_transfer", BUS, -13.0, session.vehicle.global_position))
	session.cargo_dumped.connect(_on_cargo_dumped)


func update(delta: float) -> void:
	_wait -= delta
	var using: bool = _tools.is_using()
	var tool: ToolDefinition = _tools.get_tool_in_use()
	var sawing: bool = tool.action == ToolDefinition.Action.SAW and session.mode == SpikeSession.Mode.WALKING
	for loop: SoundLoop in [_saw_idle, _saw_cut]:
		loop.position = session.player.global_position + Vector3.UP
	_saw_idle.follow(1.0 if sawing and not using else 0.0, delta)
	# Cuanto más hondo el corte, más se frena.
	_saw_cut.follow(1.0 if sawing and using else 0.0, delta, 1.08 - 0.2 * _tools.progress)
	if using:
		_idle = 0.0
		if BEATS.has(tool.action) and _wait <= 0.0:
			_beat(tool)
		return
	_idle += delta
	if _idle > CHAIN_SECONDS and _last != null:
		board.fade_out(_last)
		_last = null
		_wait = 0.0


func _beat(tool: ToolDefinition) -> void:
	_wait = STUMP_BEAT if tool.action == ToolDefinition.Action.EXTRACT and _tools.is_working_on_object() \
			else BEATS[tool.action]
	var at: Vector3 = _tools.get_work_point()
	var surface: SurfaceSample = session.terrain.service.get_surface_sample(at)
	var ground: SurfaceAudio = GroundMix.get_main(surface)
	var sound: StringName = &""
	var pitch: float = 1.0
	match tool.action:
		ToolDefinition.Action.EXTRACT:
			sound = ground.dig if ground != null else &""
		ToolDefinition.Action.DEPOSIT:
			var material: MaterialDefinition = session.terrain.palette.find(_tools.get_deposit_material())
			sound = material.audio.drop if material != null and material.audio != null else &""
		ToolDefinition.Action.COMPACT:
			sound = &"tool_tamp_firm" if surface != null and surface.compaction > FIRM_COMPACTION \
					and surface.loose_depth < 0.01 else &"tool_tamp_soft"
		ToolDefinition.Action.LEVEL:
			sound = ground.rake if ground != null else &""
		ToolDefinition.Action.BREAK when not _tools.is_working_on_object():
			sound = ground.dig if ground != null else &""
			pitch = 0.8
		ToolDefinition.Action.BREAK:
			sound = &"tool_pick"
			if _tools.aimed_obstacle != null:
				# Más grave cuando está a punto de romperse.
				pitch = 1.0 - 0.25 * smoothstep(0.6, 1.0, _tools.aimed_obstacle.damage)
	_last = board.play(sound, BUS, LEVEL_DB, at, pitch)


## Las que actúan de golpe no tienen uso que seguir.
func _on_use_advanced(result: MutationResult) -> void:
	if not result.ok or not _tools.current.is_instant() or _tools.is_using():
		return
	match _tools.current.action:
		ToolDefinition.Action.HANDS:
			board.play(&"tool_stone", BUS, -13.0, _tools.target)
		ToolDefinition.Action.PLANKS:
			board.play(&"tool_plank", BUS, -9.0, _tools.target)
		ToolDefinition.Action.PROBE:
			board.play(&"tool_stone", BUS, -17.0, _tools.target)


func _on_cargo_dumped(material_id: int) -> void:
	var material: MaterialDefinition = session.terrain.palette.find(material_id)
	if material != null and material.audio != null:
		board.play(material.audio.dump, BUS, -7.0, session.vehicle.global_position)
