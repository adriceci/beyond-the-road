class_name ToolController
extends Node3D
## Selección y uso de herramientas a pie. Elige la zona, la muestra en el suelo y
## pide la operación a los servicios; nunca modifica el terreno directamente.

## Cambia el mensaje para el jugador. Vacío si todo va bien.
signal message_changed(text: String)
## Una parte del uso ha llegado al mundo, o no ha podido.
signal use_advanced(result: MutationResult)
## No se puede. Una vez por clic, aunque el intento se repita con el botón pulsado.
signal use_denied

## Huecos de la barra: uno por cada número del teclado.
const SLOT_COUNT: int = Toolbox.SLOT_COUNT
const MIN_DISTANCE_M: float = 0.9
const MAX_DISTANCE_M: float = 2.5
const AIM_RAY_LENGTH: float = 30.0
const TERRAIN_MASK: int = 1
const VEHICLE_MASK: int = 2
## Alcance hasta un árbol, un tronco o una roca.
const OBJECT_REACH_M: float = 2.2
## Si el cursor no toca ninguno, se elige el que pase así de cerca.
const OBJECT_SNAP_M: float = 0.3
## Cuánto pesa pasar de largo frente a estar más lejos.
const MISS_WEIGHT: float = 10.0
## Lo que sobresale la línea de corte a cada lado del tronco.
const LINE_MARGIN_M: float = 0.12
## Lo que sobresale el círculo de la pala alrededor de un tocón.
const STUMP_MARK_M: float = 0.15
const STONE_MARK_M: float = 0.08
## Altura máxima a la que se engancha el cable en un árbol, y tamaño de su marca.
const ANCHOR_HEIGHT_M: float = 0.9
const ANCHOR_MARK_M: float = 0.16
## A lo que hay que apuntar para elegir un coche, desde su centro.
const CAR_AIM_M: float = 1.5
## Menos que esto no cuenta como sitio libre, para no dar paladas vacías.
const MIN_FREE_KG: float = 0.01
## Partes en que avanza cada golpe de pico mientras se mantiene el clic.
const PICK_STEP: float = 0.25
## Lo que avanza el corte entre dos dibujos de la ranura.
const SAW_STEP: float = 0.02
const OTHER_MATERIAL_MESSAGE: String = "En la pala llevas otro material. Deposítalo antes"
const FULL_MESSAGE: String = "Mochila y pala llenas. Deposita con el botón derecho"
const NO_TREE_MESSAGE: String = "Apunta a un árbol o a un tronco caído"
const NO_ROCK_MESSAGE: String = "Apunta a una roca"
## Material en que se convierte una piedra pequeña al romperla.
const RUBBLE_ID: int = 2
const SHORT_LOG_MESSAGE: String = "Este trozo ya es muy corto. Pulsa X para arrastrarlo"
## Tiempo de cortar un tronco caído respecto a talar un árbol.
const LOG_CUT_TIME: float = 0.5
## Compactación a partir de la que cuesta cavar, y cuánto más se tarda en lo más duro.
const HARD_COMPACTION: float = 0.8
const HARD_DIG_TIME: float = 1.5
## Segundos que tarda el pico en aflojar una zona, y hasta dónde llega.
const LOOSEN_SECONDS: float = 1.6
const LOOSEN_DEPTH_M: float = 0.12
const LOOSEN_RADIUS_M: float = 0.45
## Segundos que se tarda en sacar un tocón con la pala, y cada cuánto se nota.
const STUMP_DIG_SECONDS: float = 4.0
const STUMP_DIG_STEP: float = 0.05
## Depositar no es una herramienta que se tenga: es lo que hace siempre el botón derecho.
const DEPOSIT: ToolDefinition = preload("res://resources/tools/shovel_fill.tres")
const VALID_COLOR: Color = Color(0.4, 1.0, 0.5)
const BLOCKED_COLOR: Color = Color(1.0, 0.35, 0.3)

## Herramienta de cada hueco. Un hueco sin herramienta es null o no está. Al empezar son las
## que tiene el jugador, y el primero no puede estar vacío.
@export var tools: Array[ToolDefinition] = []
## Todas las que existen, con las que se venden en el taller. Vacío si no se vende ninguna.
@export var catalog: Array[ToolDefinition] = []
## Kilos de herramientas que se pueden llevar encima. Lo demás va en el vehículo.
@export_range(5.0, 200.0, 0.5, "suffix:kg") var carry_limit_kg: float = 200.0
@export var player: PlayerController
@export var terrain: TerrainWorld

## Mochila.
var inventory: MaterialInventory
## Las que tiene el jugador y sus huecos. tools es siempre su lista de huecos.
var toolbox: Toolbox
var winch: Winch
## Dice si el jugador llega al vehículo, para coger herramientas.
var is_near_vehicle: Callable = func() -> bool: return true
## Palada que se lleva en las manos cuando no cabe en la mochila.
var shovel: MaterialInventory
var current: ToolDefinition
## Centro de la zona elegida. Solo es válido si has_target.
var target: Vector3
var has_target: bool = false
## Árbol o roca elegidos, si la herramienta actúa sobre ellos.
var aimed_obstacle: Obstacle
var aimed_log: WoodLog
## Piedra pequeña elegida con el pico o con las manos.
var aimed_stone: Stone
var aimed_plank: Plank
var aimed_car: RigidBody3D
## Punto donde se cortaría, en el eje del tronco, o donde se golpearía la roca.
var aimed_point: Vector3
var aimed_normal: Vector3
## Distancia del corte al suelo o a la base del tronco caído.
var aimed_along: float
## Avance del uso en curso, de 0 a 1.
var progress: float = 0.0
var last_result: MutationResult
## Material que se deposita. Si no se lleva, se usa otro que sí.
var material_id: int = 1
## Piedra que se lleva en las manos.
var hands: StoneHands

var _active: bool = false
var _using: bool = false
var _use_target: Vector3
## Herramienta del uso en curso. El botón derecho deposita sin cambiar la elegida.
var _used: ToolDefinition
var _use_obstacle: Obstacle
## El uso en curso es sobre un árbol, un tronco, una roca o un tocón, y no sobre el suelo.
var _on_object: bool = false
var _use_log: WoodLog
var _use_stone: Stone
var _use_duration: float = 1.0
## Parte del uso que ya se ha llevado al mundo.
var _applied: float = 0.0
## Se ha terminado de cortar o de romper algo: hace falta otro clic para seguir.
var _done: bool = false
var _message: String = ""
## Todavía no se ha avisado de que no se puede con este clic.
var _may_deny: bool = true
## No se puede trabajar en target porque hay algo encima.
var _is_under_vehicle: bool = false

@onready var _marker: ToolMarker = $Marker


func _ready() -> void:
	hands = StoneHands.new(player, terrain)
	toolbox = Toolbox.new(tools, catalog)
	toolbox.limit_kg = carry_limit_kg
	tools = toolbox.slots
	toolbox.changed.connect(_keep_current)
	current = tools[0]
	_used = current
	set_active(false)


## La elegida tiene que seguir en la barra.
func _keep_current() -> void:
	if not tools.has(current) or toolbox.is_stowed(current):
		cancel_use()
		for tool: ToolDefinition in tools:
			if tool != null and not toolbox.is_stowed(tool):
				current = tool
				return


func set_active(active: bool) -> void:
	_active = active
	visible = active
	set_physics_process(active)
	stop_use()
	hands.release()


func select(index: int) -> void:
	if get_tool(index) == null or _using:
		return
	if hands.is_holding() and tools[index] != current:
		_set_message("Deja antes la piedra")
	elif toolbox.is_stowed(tools[index]):
		_fetch(tools[index])
	else:
		current = tools[index]
		_set_message("")


## Coge del vehículo una herramienta. Lo que no se puede llevar además se queda allí.
func _fetch(tool: ToolDefinition) -> void:
	if not is_near_vehicle.call():
		_set_message("%s: está en el vehículo" % tool.get_short_name())
		return
	var left: PackedStringArray = []
	current = tool
	for other: ToolDefinition in toolbox.take(tool):
		left.append(other.get_short_name().to_lower())
	_set_message("" if left.is_empty() else "Dejas en el vehículo: %s" % ", ".join(left))


## Pasa a otra herramienta: 1, la siguiente; -1, la anterior. Se salta los huecos vacíos y
## las del vehículo, y al llegar al final da la vuelta.
func cycle(step: int) -> void:
	var index: int = tools.find(current)
	for i: int in SLOT_COUNT:
		index = posmod(index + step, SLOT_COUNT)
		if get_tool(index) != null and not toolbox.is_stowed(get_tool(index)):
			select(index)
			return


## Herramienta de un hueco, o null si está vacío.
func get_tool(index: int) -> ToolDefinition:
	return tools[index] if index >= 0 and index < tools.size() else null


## Del jugador, aunque no esté en la barra.
func find_tool(action: ToolDefinition.Action) -> ToolDefinition:
	return toolbox.find_owned(action)


## Empieza a usar la herramienta elegida. Se completa al pasar su duración, y stop_use la
## para antes. new_click es false si el botón sigue pulsado desde el uso anterior.
func start_use(new_click: bool = true) -> void:
	if new_click:
		_may_deny = true
		_done = false
	if not _done:
		_start(current)


## Para donde esté: lo que ya se ha hecho se queda hecho.
func stop_use() -> void:
	if not _using:
		return
	if progress > _applied:
		_advance()
	cancel_use()


## Para sin aplicar nada más.
func cancel_use() -> void:
	_using = false
	progress = 0.0
	_applied = 0.0
	player.using_tool = false
	player.look_point = Vector3.INF


## Deposita material sin cambiar de herramienta, o deja la piedra que se lleva.
func start_deposit(new_click: bool = true) -> void:
	if new_click:
		_may_deny = true
		_done = false
	if not _done:
		_start(current if hands.is_holding() else DEPOSIT)


## Coge la piedra señalada o deja la que se lleva. Es inmediato, una vez por clic.
func _use_hands() -> void:
	_done = true
	var problem: String = ""
	if hands.is_holding():
		problem = hands.put_down(target) if has_target else "Aquí no se puede dejar"
	elif not shovel.is_empty():
		problem = "Deposita antes lo que llevas en la pala"
	elif aimed_stone == null:
		problem = "Apunta a una piedra pequeña"
	else:
		problem = hands.pick_up(aimed_stone)
	last_result = _succeed() if problem.is_empty() else MutationResult.failure(problem)
	_set_message(problem)
	use_advanced.emit(last_result)
	_update_object()


## Recoge la plancha señalada o pone otra. Es inmediato, una vez por clic.
func _use_planks() -> void:
	var at: Vector2 = _flatten(target)
	if aimed_plank == null:
		var problem: String = terrain.planks.get_place_problem(at, player.get_view_yaw()) if has_target \
				else "Aquí no se puede poner"
		if problem.is_empty():
			terrain.planks.put_down(at, player.get_view_yaw())
		_finish_instant(problem)
	elif winch.vehicle.wheels.any(func(wheel: VehicleWheel) -> bool: return wheel.grounded and wheel.pressed == aimed_plank):
		_finish_instant("El vehículo está encima")
	else:
		terrain.planks.pick_up(aimed_plank)
		_finish_instant("")


func _use_probe() -> void:
	var found: String = terrain.probes.probe(_flatten(target)) if has_target else ""
	_finish_instant("Aquí no se puede clavar" if found.is_empty() else "")
	if not found.is_empty():
		_set_message(found)


func _finish_instant(problem: String) -> void:
	_done = true
	if problem.is_empty() and current.action == ToolDefinition.Action.WINCH:
		winch.release()
		problem = winch.attach(aimed_obstacle, _get_aimed_body(), aimed_point)
	last_result = _succeed() if problem.is_empty() else MutationResult.failure(problem)
	_set_message(problem)
	use_advanced.emit(last_result)
	_update_object()


func _start(tool: ToolDefinition) -> void:
	if tool.is_instant():
		if _active and not _using:
			match tool.action:
				ToolDefinition.Action.HANDS:
					_use_hands()
				ToolDefinition.Action.WINCH:
					_finish_instant(winch.get_attach_problem(aimed_obstacle, _get_aimed_body(), aimed_point))
				ToolDefinition.Action.PLANKS:
					_use_planks()
				ToolDefinition.Action.PROBE:
					_use_probe()
		return
	var loosens: bool = is_loosening(tool)
	var on_object: bool = (tool.needs_object() and not loosens) or _digs_stump(tool)
	if not _active or _using or not (has_target or on_object):
		return
	var problem: String = _get_problem(tool)
	if problem.is_empty() and not on_object:
		problem = terrain.deformation.get_place_problem(_flatten(target), LOOSEN_RADIUS_M if loosens else tool.radius)
	if not problem.is_empty():
		last_result = MutationResult.failure(problem)
		_set_message(problem)
		return
	_used = tool
	_using = true
	_on_object = on_object
	_use_target = aimed_point if on_object else target
	_use_obstacle = aimed_obstacle
	_use_log = aimed_log
	_use_stone = aimed_stone
	_use_duration = tool.duration * (LOG_CUT_TIME if tool.action == ToolDefinition.Action.SAW and (aimed_log != null
			or aimed_obstacle.state == Obstacle.State.STUMP) else 1.0)
	if loosens:
		_use_duration = LOOSEN_SECONDS
	elif tool.action == ToolDefinition.Action.EXTRACT:
		_use_duration *= get_dig_factor(target)
	progress = 0.0
	if tool.action == ToolDefinition.Action.SAW:
		progress = get_cut_depth()
	elif _digs_stump(tool):
		_use_duration = STUMP_DIG_SECONDS
		progress = aimed_obstacle.damage
	_applied = progress
	player.using_tool = true
	player.look_point = _use_target


func is_using() -> bool:
	return _using


## La del uso en curso o, si no hay, la elegida.
func get_tool_in_use() -> ToolDefinition:
	return _used if _using else current


## El uso en curso es sobre un árbol, un tronco, una roca o un tocón.
func is_working_on_object() -> bool:
	return _using and _on_object


func is_cutting_log() -> bool:
	return _using and is_instance_valid(_use_log)


func get_work_point() -> Vector3:
	return _use_target


## Lo que tarda el uso en curso desde el principio, en segundos.
func get_use_duration() -> float:
	return _use_duration


func _physics_process(delta: float) -> void:
	_update_target()
	if not _using:
		_update_object()
	if _using:
		progress = minf(progress + delta / _use_duration, 1.0)
		if progress >= 1.0 or progress - _applied >= _get_step():
			_advance()
		if progress >= 1.0:
			cancel_use()
		if not _using:
			# Lo que se ha cortado ya no existe: se vuelve a apuntar.
			_update_object()
	_draw_marker()


## Cada cuánto se lleva el avance al mundo. En el suelo, solo al terminar o al parar.
func _get_step() -> float:
	match _used.action:
		ToolDefinition.Action.SAW:
			return SAW_STEP
		ToolDefinition.Action.BREAK:
			return PICK_STEP if _on_object else 1.0
	return STUMP_DIG_STEP if _on_object else 1.0


## Cuánto más se tarda en cavar ahí: 1 en lo normal, más donde está apretado o helado.
func get_dig_factor(point: Vector3) -> float:
	var surface: SurfaceSample = terrain.service.get_surface_sample(point)
	if surface == null or surface.loose_depth > 0.03:
		return 1.0
	var hard: float = maxf(inverse_lerp(HARD_COMPACTION, 1.0, surface.compaction), surface.frost * surface.moisture)
	return 1.0 + HARD_DIG_TIME * clampf(hard, 0.0, 1.0)


## El pico, si no señala una roca, afloja el suelo.
func is_loosening(tool: ToolDefinition) -> bool:
	return tool.action == ToolDefinition.Action.BREAK and has_target and (_using and not _on_object
			or not _using and aimed_obstacle == null and aimed_stone == null)


## Indica si esa herramienta sacaría ahora un tocón en lugar de cavar.
func _digs_stump(tool: ToolDefinition) -> bool:
	return tool.action == ToolDefinition.Action.EXTRACT and current == tool and aimed_obstacle != null


## Lleva al mundo lo avanzado desde la última vez.
func _advance() -> void:
	last_result = _work_object() if _on_object \
			else _work_ground(_flatten(_use_target), progress - _applied)
	_applied = progress
	_set_message(last_result.error)
	use_advanced.emit(last_result)
	if not last_result.ok:
		cancel_use()


## part es la parte de un uso completo, de 0 a 1.
func _work_ground(center: Vector2, part: float) -> MutationResult:
	# La carga pudo cambiar durante el uso.
	var problem: String = _get_problem(_used)
	if not problem.is_empty():
		return MutationResult.failure(problem)
	match _used.action:
		ToolDefinition.Action.EXTRACT:
			_stow_shovel()
			var into: MaterialInventory = inventory if _has_room(inventory) else shovel
			# En la pala solo cabe un material.
			if into == shovel and not shovel.is_empty():
				var material: MaterialDefinition = terrain.deformation.find_surface_material(
						center, _used.radius)
				if material != null and shovel.get_mass(material.material_id) <= 0.0:
					return MutationResult.failure(OTHER_MATERIAL_MESSAGE)
			return terrain.materials.extract_up_to(center, _used.radius, _used.mass_per_use * part, into)
		ToolDefinition.Action.DEPOSIT:
			var id: int = get_deposit_material()
			var from: MaterialInventory = shovel if shovel.get_mass(id) > 0.0 else inventory
			var mass: float = minf(_used.mass_per_use * part, from.get_mass(id))
			return terrain.materials.deposit(center, _used.radius, mass, id, from)
		ToolDefinition.Action.COMPACT:
			return terrain.deformation.compact(center, _used.radius, _get_strength(part))
		ToolDefinition.Action.BREAK:
			return terrain.deformation.loosen(center, LOOSEN_RADIUS_M, LOOSEN_DEPTH_M * part)
		_:
			return terrain.deformation.level(center, _used.radius, _get_strength(part))


## Intensidad de una parte del uso. Dos mitades hacen lo mismo que uno entero.
func _get_strength(part: float) -> float:
	return _used.strength if part >= 1.0 else 1.0 - pow(1.0 - _used.strength, part)


## Hace avanzar el trabajo sobre el árbol, el tronco o la roca elegidos al empezar.
func _work_object() -> MutationResult:
	if _used.action == ToolDefinition.Action.EXTRACT:
		_done = progress >= 1.0
		var side: Vector2 = _use_obstacle.position - _flatten(player.global_position)
		return _succeed() if terrain.timber.dig_stump(_use_obstacle, progress, side) \
				else MutationResult.failure(NO_TREE_MESSAGE)
	if _used.action == ToolDefinition.Action.BREAK:
		if is_instance_valid(_use_stone):
			# Es pequeña: se rompe entera al terminar el golpe.
			return _succeed() if progress < 1.0 else terrain.break_stone(_use_stone, RUBBLE_ID)
		if _use_obstacle == null:
			return MutationResult.failure(NO_ROCK_MESSAGE)
		# El volumen del hueco crece con el tiempo.
		var result: MutationResult = terrain.hit_rock(_use_obstacle, _use_target,
				_used.radius * pow(progress, 1.0 / 3.0), _used.strength * (progress - _applied),
				_applied > 0.0)
		if _use_obstacle.state != Obstacle.State.INTACT:
			_done = true
			progress = 1.0
		return result
	if _use_obstacle == null and not is_instance_valid(_use_log):
		return MutationResult.failure(NO_TREE_MESSAGE)
	if progress < 1.0:
		_deepen_cut()
		return _succeed()
	_done = true
	if is_instance_valid(_use_log):
		if terrain.timber.cut(_use_log, aimed_point).is_empty():
			return MutationResult.failure(SHORT_LOG_MESSAGE)
		return _succeed()
	if _use_obstacle == null:
		return MutationResult.failure(NO_TREE_MESSAGE)
	var away: Vector2 = _use_obstacle.position - _flatten(player.global_position)
	if _use_obstacle.is_standing_tree():
		terrain.timber.fell(_use_obstacle, away, aimed_along)
	elif terrain.timber.lower_stump(_use_obstacle, away, aimed_along) == null:
		return MutationResult.failure(NO_TREE_MESSAGE)
	return _succeed()


## Deja a la vista lo cortado hasta ahora.
func _deepen_cut() -> void:
	var on_log: bool = is_instance_valid(_use_log)
	var frame: Basis = _use_log.global_basis if on_log else Basis(Vector3.UP, _use_obstacle.yaw)
	var side: Vector3 = frame.inverse() * (player.camera.global_position - aimed_point)
	var angle: float = atan2(side.z, side.x)
	if on_log:
		_use_log.cuts = Timber.deepen(_use_log.cuts, aimed_along, progress, angle)
	else:
		terrain.timber.saw_tree(_use_obstacle, aimed_along, progress, angle)


## Lo que ya está cortado en la línea señalada, de 0 a 1.
func get_cut_depth() -> float:
	var cuts: PackedVector3Array = _get_aimed_cuts()
	var index: int = Timber.find_cut(cuts, aimed_along)
	return cuts[index].y if index >= 0 else 0.0


func _get_aimed_cuts() -> PackedVector3Array:
	if is_instance_valid(aimed_log):
		return aimed_log.cuts
	return aimed_obstacle.cuts if aimed_obstacle != null else PackedVector3Array()


## Resultado de una acción que no cambia el suelo.
func _succeed() -> MutationResult:
	var result := MutationResult.new()
	result.ok = true
	return result


## Motivo por el que no se puede usar la herramienta, o una cadena vacía.
func _get_problem(tool: ToolDefinition) -> String:
	match tool.action:
		ToolDefinition.Action.EXTRACT:
			if not _using and _digs_stump(tool):
				return "" if aimed_obstacle.can_dig_out() else "Tocón demasiado alto para la pala. Rebájalo con la motosierra"
			if not _has_room(inventory) and not _has_room(shovel):
				return FULL_MESSAGE
		ToolDefinition.Action.DEPOSIT:
			if get_deposit_material() == 0:
				return "No llevas material"
		ToolDefinition.Action.SAW:
			if not _using and is_instance_valid(aimed_log):
				return "" if Timber.can_cut(aimed_log) else SHORT_LOG_MESSAGE
			if not _using and aimed_obstacle == null:
				return NO_TREE_MESSAGE
		ToolDefinition.Action.BREAK:
			if not _using and aimed_obstacle == null and aimed_stone == null and not is_loosening(tool):
				return NO_ROCK_MESSAGE
	return ""


## Material que se depositaría ahora, o 0 si no se lleva ninguno.
func get_deposit_material() -> int:
	var ids: Array[int] = shovel.get_material_ids() + inventory.get_material_ids()
	if ids.is_empty() or ids.has(material_id):
		return 0 if ids.is_empty() else material_id
	return ids[0]


func _has_room(target_inventory: MaterialInventory) -> bool:
	return target_inventory.get_free_capacity() >= MIN_FREE_KG


## Si vuelve a haber sitio en la mochila, la palada en mano se guarda antes de
## excavar otra.
func _stow_shovel() -> void:
	for id: int in shovel.get_material_ids():
		var mass: float = minf(shovel.get_mass(id), inventory.get_room(id))
		terrain.materials.transfer(shovel, inventory, id, mass)


## La zona sigue al centro de la cámara, limitada al alcance del personaje.
func _update_target() -> void:
	var camera: Camera3D = player.camera
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + forward * AIM_RAY_LENGTH, TERRAIN_MASK))
	var feet: Vector3 = player.global_position
	var offset: Vector3 = forward.slide(Vector3.UP).normalized() * MAX_DISTANCE_M
	if not hit.is_empty():
		var point: Vector3 = hit["position"]
		var aimed: Vector3 = (point - feet).slide(Vector3.UP)
		# Un punto detrás del personaje, muy cerca de la cámara, no sirve.
		if aimed.dot(offset) > 0.0:
			offset = aimed.normalized() * clampf(aimed.length(), MIN_DISTANCE_M, MAX_DISTANCE_M)
		else:
			offset = offset.normalized() * MIN_DISTANCE_M
	target = feet + offset
	var surface: SurfaceSample = terrain.service.get_surface_sample(target)
	has_target = surface != null
	_is_under_vehicle = false
	if not has_target:
		return
	target.y = surface.height
	# No se trabaja debajo del vehículo ni dentro de una construcción.
	var above := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 3.0,
			target + Vector3.UP * 0.02, VEHICLE_MASK | Place.BUILDING_LAYER)
	above.hit_from_inside = true
	# Con la rueda levantada por el gato sí se llega debajo.
	has_target = space.intersect_ray(above).is_empty() or winch.vehicle.jack.covers(target)
	_is_under_vehicle = not has_target


## Busca lo que se quiere cortar o picar y el punto exacto: el que está bajo el cursor.
func _update_object() -> void:
	aimed_obstacle = null
	aimed_log = null
	aimed_stone = null
	aimed_plank = null
	aimed_car = null
	if current.action == ToolDefinition.Action.PLANKS:
		aimed_plank = terrain.planks.find_at(_flatten(target)) if has_target or _is_under_vehicle else null
		return
	var anchoring: bool = current.action == ToolDefinition.Action.WINCH
	var digging: bool = current.action == ToolDefinition.Action.EXTRACT
	var by_hand: bool = current.action == ToolDefinition.Action.HANDS
	if terrain.timber == null or not (digging or by_hand or anchoring or current.needs_object()):
		return
	var forward: Vector3 = -player.camera.global_basis.z
	var from: Vector3 = player.camera.global_position
	# Lo que queda entre la cámara y el personaje no cuenta.
	var chest: Vector3 = player.global_position + Vector3.UP
	from += forward * maxf((chest - from).dot(forward), 0.0)
	if digging:
		_aim_at_stump(from, forward)
	elif by_hand:
		if not hands.is_holding():
			_aim_at_stone(from, forward, INF)
	elif anchoring:
		_aim_at_anchor(from, forward)
	elif current.action == ToolDefinition.Action.BREAK:
		_aim_at_rock(from, forward)
	else:
		_aim_at_wood(from, forward)


## Con la pala se elige el tocón señalado o, si no hay, el que impide cavar en la zona.
func _aim_at_stump(from: Vector3, forward: Vector3) -> void:
	var best: float = INF
	for stump: Obstacle in terrain.obstacles.obstacles:
		if stump.state != Obstacle.State.STUMP or not _is_near(stump.position, stump.radius):
			continue
		var ground: Vector3 = terrain.get_obstacle_ground(stump)
		var aim: Vector2 = _aim_at_cylinder(from, forward, ground, Vector3.UP, stump.cut_height, stump.radius)
		if aim.y < best:
			best = aim.y
			aimed_obstacle = stump
			aimed_point = ground
	if aimed_obstacle != null:
		return
	var near: Obstacle = terrain.obstacles.find_nearest(
			_flatten(target), current.radius + ObstacleMap.PROTECTED_M) if has_target else null
	if near != null and near.state == Obstacle.State.STUMP and _is_near(near.position, near.radius):
		aimed_obstacle = near
		aimed_point = terrain.get_obstacle_ground(near)


## Lo que se puede mover con el cable: un coche o un tronco. Null si no se apunta a ninguno.
func _get_aimed_body() -> RigidBody3D:
	return aimed_car if aimed_car != null else aimed_log


## Un coche atascado se engancha por el parachoques más cercano.
func _aim_at_car(from: Vector3, forward: Vector3) -> bool:
	var cars: Array = terrain.cars.values()
	if terrain.van != null:
		cars.append(terrain.van)
	for car: RigidBody3D in cars:
		var middle: Vector3 = car.to_global(Vector3.UP * 0.8)
		var near: Vector3 = from + forward * maxf((middle - from).dot(forward), 0.0)
		if near.distance_to(middle) < CAR_AIM_M and _is_near(_flatten(car.global_position), CAR_AIM_M):
			aimed_car = car
			aimed_point = car.call(&"get_hook", player.global_position)
			aimed_normal = (from - aimed_point).normalized()
			return true
	return false


## Con el cabrestante vale un coche atascado, un árbol, un tocón, un tronco o una roca.
func _aim_at_anchor(from: Vector3, forward: Vector3) -> void:
	if _aim_at_car(from, forward):
		return
	_aim_at_wood(from, forward)
	if aimed_log != null:
		aimed_normal = (from - aimed_point).normalized()
	elif aimed_obstacle != null:
		var height: float = minf(aimed_along, ANCHOR_HEIGHT_M)
		aimed_point += Vector3.UP * (height - aimed_along)
		aimed_normal = (from - aimed_point).slide(Vector3.UP).normalized()
		aimed_point += aimed_normal * aimed_obstacle.radius
	else:
		_aim_at_rock(from, forward)
		if aimed_stone != null:
			aimed_stone = null
			aimed_obstacle = null


func _aim_at_rock(from: Vector3, forward: Vector3) -> void:
	var best: float = INF
	for rock: Obstacle in terrain.obstacles.obstacles:
		if rock.is_tree() or rock.state != Obstacle.State.INTACT or not _is_near(rock.position, rock.radius):
			continue
		var middle: Vector3 = terrain.get_obstacle_ground(rock) + RockModel.CENTER * rock.scale
		var hit: Dictionary = terrain.intersect_rock(rock, from, forward)
		var miss: float = 0.0
		if hit.is_empty():
			# Si pasa rozando, o por un hueco ya abierto, vale la superficie más cercana.
			var near: Vector3 = from + forward * maxf((middle - from).dot(forward), 0.0)
			miss = near.distance_to(middle) - rock.radius
			var way: Vector3 = near.direction_to(middle)
			hit = terrain.intersect_rock(rock, middle - way * rock.scale * 2.0, way)
		if hit.is_empty() or miss > OBJECT_SNAP_M:
			continue
		var score: float = from.distance_to(hit["position"]) + maxf(miss, 0.0) * MISS_WEIGHT
		if score < best:
			best = score
			aimed_obstacle = rock
			aimed_point = hit["position"]
			aimed_normal = hit["normal"]
	_aim_at_stone(from, forward, best)


## Con el pico no se eligen las piedras de una roca a medias, que se sigue picando.
func _aim_at_stone(from: Vector3, forward: Vector3, best: float) -> void:
	for stone: Stone in terrain.stones.stones:
		var center: Vector3 = stone.global_position
		if (stone.is_chip() and current.action == ToolDefinition.Action.BREAK) or not _is_near(_flatten(center), stone.radius):
			continue
		var near: Vector3 = from + forward * maxf((center - from).dot(forward), 0.0)
		var miss: float = maxf(near.distance_to(center) - stone.radius, 0.0)
		var score: float = from.distance_to(center) + miss * MISS_WEIGHT
		if miss <= OBJECT_SNAP_M and score < best:
			best = score
			aimed_stone = stone
			aimed_obstacle = null
			aimed_point = center + Vector3.UP * Stone.ABOVE * stone.size
			aimed_normal = Vector3.UP


func _aim_at_wood(from: Vector3, forward: Vector3) -> void:
	var best: float = INF
	for obstacle: Obstacle in terrain.obstacles.obstacles:
		if not obstacle.is_tree() or not _is_near(obstacle.position, obstacle.radius) \
				or not (obstacle.is_standing_tree() or Timber.can_lower(obstacle)):
			continue
		var ground: Vector3 = terrain.get_obstacle_ground(obstacle)
		var top: float = Timber.TREE_LENGTH_M * obstacle.scale if obstacle.is_standing_tree() \
				else obstacle.cut_height
		var aim: Vector2 = _aim_at_cylinder(from, forward, ground, Vector3.UP, top, obstacle.radius)
		if aim.y < best:
			best = aim.y
			aimed_obstacle = obstacle
			var highest: float = Forest.MAX_CUT_HEIGHT_M if obstacle.is_standing_tree() \
					else obstacle.cut_height - Timber.MIN_PIECE_M
			aimed_along = clampf(aim.x, Forest.STUMP_HEIGHT_M, highest)
			aimed_point = ground + Vector3.UP * aimed_along
	for wood: WoodLog in terrain.timber.logs:
		var base: Vector3 = wood.get_ends()[0]
		var axis: Vector3 = wood.global_basis.y
		var aim: Vector2 = _aim_at_cylinder(from, forward, base, axis, wood.length, wood.radius)
		if aim.y < best and _is_near(_flatten(base + axis * aim.x), wood.radius):
			best = aim.y
			aimed_obstacle = null
			aimed_log = wood
			aimed_along = Timber.get_cut_length(wood, aim.x) if Timber.can_cut(wood) else wood.length * 0.5
			aimed_point = base + axis * aimed_along
	# Junto a un corte a medias, se sigue ese.
	var cuts: PackedVector3Array = _get_aimed_cuts()
	var index: int = Timber.find_cut(cuts, aimed_along)
	if index >= 0:
		var axis: Vector3 = aimed_log.global_basis.y if aimed_log != null else Vector3.UP
		aimed_point += axis * (cuts[index].x - aimed_along)
		aimed_along = cuts[index].x


## Dónde encuentra un rayo a un cilindro. X es la distancia desde la base a lo largo del
## eje; Y, lo bueno que es el acierto: menos es mejor, e INF si pasa lejos.
static func _aim_at_cylinder(from: Vector3, direction: Vector3, base: Vector3, axis: Vector3,
		length: float, radius: float) -> Vector2:
	var offset: Vector3 = from - base
	var start: float = offset.dot(axis)
	var slope: float = direction.dot(axis)
	var flat: Vector3 = direction - axis * slope
	var side: Vector3 = offset - axis * start
	var a: float = flat.length_squared()
	if a < 1e-6:
		return Vector2(0.0, INF)
	var middle: float = -side.dot(flat) / a
	var inside: float = side.dot(flat) * side.dot(flat) - a * (side.length_squared() - radius * radius)
	var half: float = sqrt(maxf(inside, 0.0)) / a
	var enter: float = start + slope * (middle - half)
	var leave: float = start + slope * (middle + half)
	# Por encima o por debajo de los extremos.
	var miss: float = maxf(maxf(minf(enter, leave) - length, -maxf(enter, leave)), 0.0)
	if inside < 0.0:
		miss += (side + flat * middle).length() - radius
	if middle - half < 0.0 or miss > OBJECT_SNAP_M:
		return Vector2(0.0, INF)
	return Vector2(clampf(enter, 0.0, length), middle - half + miss * MISS_WEIGHT)


func _is_near(point: Vector2, radius: float) -> bool:
	return _flatten(player.global_position).distance_to(point) - radius <= OBJECT_REACH_M


static func _flatten(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Enseña dónde actuará: un círculo en el suelo, un círculo pequeño sobre la roca o una
## línea que cruza el tronco justo por donde se cortará.
func _draw_marker() -> void:
	var tool: ToolDefinition = _used if _using else current
	var eye: Vector3 = player.camera.global_position
	var center: Vector3 = _use_target if _using else target
	_marker.visible = true
	match tool.action:
		ToolDefinition.Action.HANDS:
			_draw_hands_marker(eye)
			return
		ToolDefinition.Action.WINCH:
			_marker.visible = aimed_obstacle != null or _get_aimed_body() != null
			if _marker.visible:
				_marker.draw_circle(aimed_point, aimed_normal, ANCHOR_MARK_M, VALID_COLOR if winch.get_attach_problem(
						aimed_obstacle, _get_aimed_body(), aimed_point).is_empty() else BLOCKED_COLOR, eye)
			return
		ToolDefinition.Action.PLANKS:
			var at: Vector2 = aimed_plank.place if aimed_plank != null else _flatten(target)
			var turn: float = aimed_plank.yaw if aimed_plank != null else player.get_view_yaw()
			_marker.draw_box_on_ground(at, turn, Vector2(Plank.SIZE.x, Plank.SIZE.z), terrain.service,
					VALID_COLOR if aimed_plank != null or (has_target and terrain.planks.get_place_problem(at, turn).is_empty())
					else BLOCKED_COLOR, eye)
			return
	if _on_object if _using else _digs_stump(tool):
		if not tool.needs_object():
			var stump: Obstacle = _use_obstacle if _using else aimed_obstacle
			_marker.draw_on_ground(aimed_point, stump.radius + STUMP_MARK_M, terrain.service,
					VALID_COLOR if _using or stump.can_dig_out() else BLOCKED_COLOR, eye)
			return
	var loosens: bool = is_loosening(tool)
	if not tool.needs_object() or loosens:
		var radius: float = LOOSEN_RADIUS_M if loosens else tool.radius
		var allowed: bool = _using or (has_target and terrain.deformation.get_place_problem(
				_flatten(center), radius).is_empty())
		_marker.draw_on_ground(center, radius, terrain.service,
				VALID_COLOR if allowed else BLOCKED_COLOR, eye)
		return
	var found: bool = aimed_obstacle != null or is_instance_valid(aimed_log) or is_instance_valid(aimed_stone)
	if tool.action == ToolDefinition.Action.BREAK:
		if found:
			_marker.draw_circle(aimed_point, aimed_normal, tool.radius, VALID_COLOR, eye)
		else:
			_marker.draw_on_ground(target, tool.radius, terrain.service, BLOCKED_COLOR, eye)
		return
	if not found:
		var right: Vector3 = player.camera.global_basis.x * tool.radius
		_marker.draw_line(target - right + Vector3.UP * 0.03, target + right + Vector3.UP * 0.03,
				BLOCKED_COLOR, eye)
		return
	var axis: Vector3 = Vector3.UP
	var radius: float = 0.0
	if is_instance_valid(aimed_log):
		axis = aimed_log.global_basis.y
		radius = aimed_log.radius
		# Un tronco puede moverse mientras se corta.
		aimed_point = aimed_log.get_ends()[0] + axis * aimed_along
	else:
		radius = aimed_obstacle.radius
	var toward: Vector3 = (eye - aimed_point).slide(axis).normalized()
	var across: Vector3 = axis.cross(toward) * (radius + LINE_MARGIN_M)
	var front: Vector3 = aimed_point + toward * radius
	var valid: bool = aimed_log == null or Timber.can_cut(aimed_log)
	_marker.draw_line(front - across, front + across, VALID_COLOR if valid else BLOCKED_COLOR, eye,
			progress if _using else get_cut_depth())


## Dónde quedaría la piedra que se lleva, o la que se cogería.
func _draw_hands_marker(eye: Vector3) -> void:
	if hands.is_holding():
		_marker.draw_on_ground(target, hands.held.radius, terrain.service, VALID_COLOR if has_target
				and hands.get_place_problem(target).is_empty() else BLOCKED_COLOR, eye)
	elif is_instance_valid(aimed_stone):
		_marker.draw_on_ground(aimed_stone.global_position, aimed_stone.radius + STONE_MARK_M, terrain.service,
				VALID_COLOR if shovel.is_empty() else BLOCKED_COLOR, eye)
	else:
		_marker.visible = false


func _set_message(text: String) -> void:
	if not text.is_empty() and _may_deny:
		_may_deny = false
		use_denied.emit()
	# Un aviso se repite en cada intento, para que el jugador lo vuelva a ver.
	if text != _message or not text.is_empty():
		_message = text
		message_changed.emit(text)
