class_name GameEffects
extends Node3D
## Todas las partículas de una partida. Como el sonido, solo escucha a la sesión, que es su
## nodo padre: si se quita, el juego funciona igual.

## Emisores de golpe de cada clase. Con dos, un golpe no corta el anterior.
const BURST_COPIES: int = 2
const BURST_KINDS: Array[ParticleKind.Kind] = [ParticleKind.Kind.EARTH, ParticleKind.Kind.MUD,
	ParticleKind.Kind.GRAVEL, ParticleKind.Kind.WOOD, ParticleKind.Kind.ROCK, ParticleKind.Kind.LEAVES,
	ParticleKind.Kind.DUST, ParticleKind.Kind.SNOW, ParticleKind.Kind.SAND]
## Tras empezar un golpe de herramienta, parte de él en la que toca el suelo.
const HIT_SHARE: float = 0.5
const LOG_SPEED: float = 0.4
const LOG_WAIT: float = 0.22
const HIT_SPEED: float = 1.2
const LOG_SIZE: int = 200

var wheels := WheelEffects.new()
## Últimos golpes de partículas, para las pruebas.
var played: Array[ParticleKind.Kind] = []

var _session: SpikeSession
var _bursts: Dictionary[int, Array] = {}
var _next: Dictionary[int, int] = {}
var _sawdust: GPUParticles3D
var _beat: float = 0.0
var _log_wait: float = 0.0
var _speeds: Dictionary[WoodLog, Vector3] = {}


func _ready() -> void:
	_session = get_parent() as SpikeSession
	if not _session.is_node_ready():
		await _session.ready
	add_child(wheels)
	wheels.setup(_session.vehicle, _session.terrain.palette.rock)
	for kind: ParticleKind.Kind in BURST_KINDS:
		_bursts[kind] = []
		_next[kind] = 0
		for i: int in BURST_COPIES:
			var emitter: GPUParticles3D = ParticleKind.create(kind)
			emitter.one_shot = true
			emitter.explosiveness = 0.7 if kind == ParticleKind.Kind.DUST else 0.92
			add_child(emitter)
			_bursts[kind].append(emitter)
	_sawdust = ParticleKind.create(ParticleKind.Kind.SAWDUST)
	add_child(_sawdust)
	_listen()


func _listen() -> void:
	var terrain: TerrainWorld = _session.terrain
	terrain.rock_broken.connect(func(at: Vector3) -> void:
		burst(ParticleKind.Kind.ROCK, at + Vector3.UP * 0.2, Vector3.UP, 5.0)
		burst(ParticleKind.Kind.DUST, at + Vector3.UP * 0.2, Vector3.UP, 1.4))
	terrain.roadside.piece_broken.connect(func(piece: Breakable) -> void:
		burst(ParticleKind.Kind.WOOD, piece.global_position + Vector3.UP * 0.6, _session.vehicle.linear_velocity + Vector3.UP, 4.5))
	_session.cargo_dumped.connect(_on_cargo_dumped)
	_session.tools.use_advanced.connect(_on_use_advanced)
	_session.world_restored.connect(func() -> void: _speeds = {})
	if terrain.timber == null:
		return
	terrain.timber.tree_felled.connect(func(wood: WoodLog) -> void:
		burst(ParticleKind.Kind.WOOD, wood.get_ends()[0], Vector3.UP, 4.0)
		if wood.has_branches:
			burst(ParticleKind.Kind.LEAVES, wood.global_position + wood.global_basis.y * wood.length * 0.25, Vector3.UP, 2.0))
	terrain.timber.log_cut.connect(func(at: Vector3) -> void: burst(ParticleKind.Kind.WOOD, at, Vector3.UP, 3.2))


## Un golpe de partículas en un punto. share es la parte de las que caben, de 0 a 1.
func burst(kind: ParticleKind.Kind, at: Vector3, direction: Vector3, speed: float, share: float = 1.0,
		color: Color = Color.TRANSPARENT) -> void:
	var emitters: Array = _bursts[kind]
	var emitter: GPUParticles3D = emitters[_next[kind]]
	_next[kind] = (_next[kind] + 1) % emitters.size()
	emitter.global_position = at
	ParticleKind.aim(emitter, direction if direction.length() > 0.01 else Vector3.UP, speed,
			color if color != Color.TRANSPARENT else ParticleKind.COLORS[kind])
	emitter.amount_ratio = clampf(share, 0.1, 1.0)
	emitter.restart()
	played.append(kind)
	if played.size() > LOG_SIZE:
		played = played.slice(LOG_SIZE / 2)


func _physics_process(delta: float) -> void:
	if _sawdust == null:
		return
	wheels.update()
	_update_tool(delta)
	_update_logs(delta)


func _update_tool(delta: float) -> void:
	var tools: ToolController = _session.tools
	var tool: ToolDefinition = tools.get_tool_in_use()
	var sawing: bool = tools.is_using() and tool.action == ToolDefinition.Action.SAW
	if sawing:
		_sawdust.global_position = tools.aimed_point
		# El serrín sale hacia quien corta.
		ParticleKind.aim(_sawdust, _get_way_back(tools.aimed_point) + Vector3.UP * 0.2, 3.0,
				ParticleKind.COLORS[ParticleKind.Kind.SAWDUST])
	if _sawdust.emitting != sawing:
		_sawdust.emitting = sawing
	if not tools.is_using() or not ToolAudio.BEATS.has(tool.action):
		_beat = 0.0
		return
	var length: float = ToolAudio.STUMP_BEAT if tool.action == ToolDefinition.Action.EXTRACT and tools.is_working_on_object() \
			else ToolAudio.BEATS[tool.action]
	# El pico da al final de su movimiento; lo demás, a mitad.
	var hit: float = length * (0.95 if tool.action == ToolDefinition.Action.BREAK else HIT_SHARE)
	var before: float = _beat
	_beat += delta
	if before < hit and _beat >= hit:
		_hit(tool, tools.get_work_point())
	if _beat >= length:
		_beat = 0.0


func _hit(tool: ToolDefinition, at: Vector3) -> void:
	var back: Vector3 = _get_way_back(at)
	var surface: SurfaceSample = _session.terrain.service.get_surface_sample(at)
	match tool.action:
		ToolDefinition.Action.BREAK when not _session.tools.is_working_on_object():
			_throw_ground(surface, at, back + Vector3.UP * 1.4, 2.2, 0.6)
		ToolDefinition.Action.BREAK:
			burst(ParticleKind.Kind.ROCK, at, back + Vector3.UP, 4.2, 0.6)
			burst(ParticleKind.Kind.DUST, at, back + Vector3.UP, 0.8, 0.4)
		ToolDefinition.Action.EXTRACT:
			_throw_ground(surface, at, back + Vector3.UP * 1.6, 2.6, 0.7)
			if _session.tools.is_working_on_object():
				burst(ParticleKind.Kind.WOOD, at + Vector3.UP * 0.1, back + Vector3.UP, 2.4, 0.4)
		ToolDefinition.Action.DEPOSIT:
			var material: MaterialDefinition = _session.terrain.palette.find(_session.tools.get_deposit_material())
			_throw_material(material, 0.2, at + Vector3.UP * 0.25, Vector3.UP, 1.5, 0.8)
		ToolDefinition.Action.COMPACT:
			_throw_ground(surface, at, Vector3.UP, 1.6, 0.35)
			_raise_dust(surface, at, 1.2, 0.8)
		ToolDefinition.Action.LEVEL:
			_throw_ground(surface, at, back + Vector3.UP * 0.6, 1.7, 0.45)


## Lo que salta es del suelo que hay ahí.
func _throw_ground(surface: SurfaceSample, at: Vector3, way: Vector3, speed: float, share: float) -> void:
	if surface == null:
		return
	var rock: MaterialDefinition = _session.terrain.palette.rock
	var kind: int = WheelEffects.get_material_kind(surface.material, surface.moisture, rock)
	if kind < 0:
		_raise_dust(surface, at, speed * 0.4, share)
		return
	burst(kind as ParticleKind.Kind, at + Vector3.UP * 0.05, way, speed, share, surface.material.get_visible_color(surface.moisture)
			if kind == ParticleKind.Kind.EARTH else ParticleKind.COLORS[kind])


func _throw_material(material: MaterialDefinition, moisture: float, at: Vector3, way: Vector3, speed: float, share: float) -> void:
	var kind: int = WheelEffects.get_material_kind(material, moisture, _session.terrain.palette.rock)
	if kind >= 0:
		burst(kind as ParticleKind.Kind, at, way, speed, share)


func _raise_dust(surface: SurfaceSample, at: Vector3, speed: float, share: float) -> void:
	if surface != null and surface.water_depth <= 0.01 and surface.moisture < 0.4 and not surface.material.is_snow:
		burst(ParticleKind.Kind.DUST, at + Vector3.UP * 0.1, Vector3.UP, speed, share)


## Las que actúan de golpe: piedras y planchas.
func _on_use_advanced(result: MutationResult) -> void:
	var tools: ToolController = _session.tools
	if result.ok and tools.current.is_instant() and not tools.is_using() and tools.current.action != ToolDefinition.Action.WINCH:
		_throw_ground(_session.terrain.service.get_surface_sample(tools.target), tools.target, Vector3.UP, 1.3, 0.4)


func _on_cargo_dumped(material_id: int) -> void:
	var vehicle: TestVehicleController = _session.vehicle
	var at: Vector3 = vehicle.global_position + vehicle.global_basis.z * SpikeSession.DUMP_DISTANCE_M + Vector3.UP * 0.3
	_throw_material(_session.terrain.palette.find(material_id), 0.2, at, vehicle.global_basis.z + Vector3.UP, 2.4, 1.0)
	burst(ParticleKind.Kind.DUST, at, Vector3.UP, 1.4)


## Un tronco que se arrastra o rueda remueve el suelo, y al caer levanta polvo.
func _update_logs(delta: float) -> void:
	_log_wait -= delta
	if _session.terrain.timber == null:
		return
	var before: Dictionary[WoodLog, Vector3] = _speeds
	_speeds = {}
	for wood: WoodLog in _session.terrain.timber.logs:
		if wood.sleeping or wood.freeze:
			continue
		var velocity: Vector3 = wood.linear_velocity
		_speeds[wood] = velocity
		if _log_wait > 0.0:
			continue
		var lost: float = (before[wood] - velocity).length() if before.has(wood) and not wood.held else 0.0
		var low: Vector3 = wood.get_ends()[0] if wood.get_ends()[0].y < wood.get_ends()[1].y else wood.get_ends()[1]
		if lost > HIT_SPEED:
			_log_wait = LOG_WAIT
			var surface: SurfaceSample = _session.terrain.service.get_surface_sample(wood.global_position)
			_throw_ground(surface, low, Vector3.UP, 2.5, clampf(lost / 4.0, 0.3, 1.0))
			_raise_dust(surface, wood.global_position, 1.8, clampf(lost / 4.0, 0.4, 1.0))
		elif Vector2(velocity.x, velocity.z).length() > LOG_SPEED and (wood.held or absf(velocity.y) < 0.5):
			_log_wait = LOG_WAIT
			_throw_ground(_session.terrain.service.get_surface_sample(low), low - Vector3.UP * wood.radius, -velocity + Vector3.UP, 1.2, 0.2)


func _get_way_back(at: Vector3) -> Vector3:
	var way: Vector3 = _session.player.global_position - at
	return Vector3(way.x, 0.0, way.z).normalized()
