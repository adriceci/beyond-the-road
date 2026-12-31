class_name Tips
extends PanelContainer
## Ayuda para empezar: cada consejo sale la primera vez que hace falta y se va al hacer lo que
## dice. Lo ya visto se recuerda entre partidas.

const WAIT_SECONDS: float = 0.5
## Lo que se queda como mucho, y el descanso hasta el siguiente.
const MAX_SECONDS: float = 25.0
const REST_SECONDS: float = 3.0

var session: SpikeSession
## Consejo que se está viendo, o vacío.
var current: String = ""

var _seen: Dictionary[String, bool] = {}
var _wait: float = 0.0
var _shown: float = 0.0
var _text: Label
var _keys: HBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size.x = 380.0
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_text = HudStyle.make_label("")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	_keys = HBoxContainer.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_keys)


func setup(from: SpikeSession) -> void:
	session = from
	_seen.clear()
	for id: String in (GameSettings.get_value("tips_seen") as String).split(",", false):
		_seen[id] = true


## Por orden de importancia: texto, teclas, cuándo sale y cuándo se da por hecho.
func _get_tips() -> Dictionary[String, Array]:
	var driving: bool = session.mode == SpikeSession.Mode.DRIVING
	var walking: bool = session.mode == SpikeSession.Mode.WALKING
	var car: TestVehicleController = session.vehicle
	var grips: Array = car.wheels.map(func(wheel: VehicleWheel) -> bool: return wheel.grounded and absf(wheel.slip.y) > 1.5)
	var stuck: bool = driving and grips.count(true) >= 2 and absf(car.get_forward_speed()) < 1.0
	var busy: bool = not session.contracts.active.is_empty()
	# Lo más básico solo se explica hasta terminar el primer encargo.
	var first: bool = not session.contracts.has_finished_any()
	var speed: float = absf(car.get_forward_speed())
	var target: Place = session.get_destination()
	var arrived: bool = busy and target != null and target.is_in_zone(car.global_position)
	return {
		"exit": ["Los encargos están en el tablón de la cabaña. Baja del vehículo y acércate.", ["interact"],
				driving and not busy and session.places.size() > 0 and session.can_exit_vehicle(), walking or busy],
		"walk": ["Para andar, estas teclas; el ratón gira la vista. El tablón está junto a la cabaña.",
				["move_forward", "move_left", "move_back", "move_right", "run"], walking and first and not busy and session.get_near_board() == null,
				_shown > 4.0 and session.player.velocity.length() > 1.0],
		"board": ["Mira el tablón y acepta el primer encargo.", ["interact"], walking and session.get_near_board() != null and not busy, busy],
		"drive": ["Ya tienes encargo. Vuelve al vehículo: la flecha del borde y la brújula dicen por dónde se va.",
				["interact"], walking and busy, driving],
		"gas": ["Acelera, frena y gira con estas teclas. El freno fuerte es la última. El ratón gira la cámara.",
				["move_forward", "move_back", "move_left", "move_right", "brake"], driving and busy and first and speed < 2.0 and not session.is_busy(),
				speed > 5.0 or walking],
		"arrive": ["Has llegado. Baja y da parte en el tablón para cobrar.", ["interact"], driving and arrived and first and speed < 1.0,
				not busy or not arrived],
		"trunk": ["Un tronco corta el paso. Baja, córtalo con la motosierra y arrastra los trozos fuera del camino.", ["use_tool", "drag_log"],
				busy and first and _is_trunk_ahead(car), not _is_trunk_ahead(car)],
		"mud": ["Barro delante. Para antes de entrar y baja a mirarlo: se puede rodear por un desvío, rellenarlo con grava o cruzarlo despacio con la reductora.",
				["inspect", "traction"], driving and busy and first and speed > 1.0 and _is_mud_ahead(car), false],
		"paid": ["Con lo ganado se compran herramientas y mejoras en el banco de trabajo de la cabaña. La partida se guarda sola; también puedes guardarla tú.",
				["quick_save"], not first and not busy, false],
		"map": ["En el mapa se ven el camino, los desvíos y el barro.", ["map"], driving and busy and absf(car.get_forward_speed()) > 3.0, false],
		"stuck": ["Patinas. Pon la tracción a las cuatro ruedas o la reductora, y acelera poco. Si no sale, bloquea el diferencial o usa el cabrestante.",
				["traction", "diff_lock"], stuck, car.drivetrain.drive != Drivetrain.Drive.REAR and absf(car.get_forward_speed()) > 1.5],
		"soft": ["Suelo blando. Baja y mira cómo está: con grava, compactando o con planchas deja de hundirse.", ["inspect"],
				walking and busy and session.is_near_vehicle() and _is_on_mud(car), false],
		"tool": ["La pala saca material con el botón izquierdo y lo echa con el derecho. Mantén pulsado.", ["use_tool", "deposit"],
				walking and busy and session.tools.current.action == ToolDefinition.Action.EXTRACT and not session.is_near_vehicle()
				and session.get_near_board() == null, not session.pack.is_empty()],
		"fuel": ["Queda poco combustible. Se reposta en el taller de la cabaña; si te quedas sin él, pide un rescate.", ["reset_vehicle"],
				driving and car.drivetrain.fuel / car.drivetrain.tank < Drivetrain.RESERVE, false],
		"night": ["Se hace de noche.", ["lights"], driving and session.weather.is_night() and not session.lights.is_on, session.lights.is_on],
		"rain": ["Llueve: la tierra se ablanda y los charcos crecen. La grava aguanta mejor.", [], session.weather.rain > 0.4, false],
	}


func _is_mud_ahead(car: TestVehicleController) -> bool:
	for away: float in [6.0, 9.0, 12.0]:
		var surface: SurfaceSample = session.terrain.service.get_surface_sample(car.global_position - car.global_basis.z * away)
		if surface != null and surface.support_kpa < RoadCheck.VEHICLE_KPA * 0.6:
			return true
	return false


func _is_trunk_ahead(car: TestVehicleController) -> bool:
	var ahead: Vector3 = car.global_position - car.global_basis.z * 5.0
	var wood: WoodLog = session.terrain.timber.find_nearest(Vector2(ahead.x, ahead.z), 4.0) if session.terrain.timber != null else null
	return wood != null and wood.mass > LogCarrier.MAX_MASS_KG


func _is_on_mud(car: TestVehicleController) -> bool:
	return car.wheels.any(func(wheel: VehicleWheel) -> bool:
		return wheel.grounded and wheel.surface != null and not RoadCheck.is_firm(wheel.surface))


func update(delta: float) -> void:
	_wait -= delta
	_shown += delta
	if _wait > 0.0:
		return
	_wait = WAIT_SECONDS
	if not GameSettings.is_on("tips"):
		visible = false
		return
	var tips: Dictionary[String, Array] = _get_tips()
	if not current.is_empty():
		if tips[current][3] or _shown > MAX_SECONDS:
			_finish()
		return
	for id: String in tips:
		if not _seen.has(id) and tips[id][2] and not tips[id][3]:
			_show(id, tips[id])
			return


func _show(id: String, tip: Array) -> void:
	current = id
	_shown = 0.0
	visible = true
	_text.text = tip[0]
	HudStyle.clear(_keys)
	for action: String in tip[1]:
		_keys.add_child(InputGlyph.create(action, HudStyle.PLAY_SCALE))


func _finish() -> void:
	_seen[current] = true
	current = ""
	visible = false
	_wait = REST_SECONDS
	GameSettings.set_value("tips_seen", ",".join(PackedStringArray(_seen.keys())))
	GameSettings.save()
