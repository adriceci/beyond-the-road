class_name SpikeSession
extends Node3D
## Controla la escena de prueba: reparte la entrada entre conducir, caminar y
## observar, y gestiona el paso de un modo a otro.

enum Mode { DRIVING, WALKING, OBSERVING }

## Ha terminado un guardado en segundo plano.
signal background_save_finished(result: SaveResult)
## El vehículo o el mundo entero se han recolocado de golpe.
signal world_restored

## Altura del sol, de -1 a 1, por debajo de la que se encienden las luces.
const LIGHTS_SUN: float = 0.08
## Ha pasado material entre el vehículo y la mochila o la pala.
signal cargo_moved
signal cargo_dumped(material_id: int)

const PACK_CAPACITY_KG: float = 120.0
const CARGO_CAPACITY_KG: float = 500.0
## Sitio en la caja del vehículo. Con tierra o grava se llega antes al peso.
const CARGO_CAPACITY_M3: float = 0.55
## Dónde van las herramientas guardadas, en los ejes del vehículo: en la caja o en el techo.
const BED_LUGGAGE := Vector3(0.0, 0.55, 1.0)
const ROOF_LUGGAGE := Vector3(0.0, 1.4, 0.0)
## Material que se pasa de una vez entre la mochila y el vehículo.
const TRANSFER_KG: float = 40.0
## Material que se vuelca de una vez detrás del vehículo, y dónde cae.
const DUMP_KG: float = 100.0
const DUMP_RADIUS_M: float = 0.8
const DUMP_DISTANCE_M: float = 2.4
## Por debajo de esta altura se considera que algo ha caído del terreno.
const FALL_LIMIT_M: float = -10.0
## Velocidad máxima para bajar del vehículo.
const EXIT_SPEED: float = 0.5
## Junto a la puerta de quien conduce, respecto al vehículo. Por ahí se baja si hay sitio.
const DOOR_PLACE := Vector3(-1.12, 0.0, 0.5)
const DOOR_NEAR_M: float = 0.4
## Distancia al centro del vehículo para subir o mover carga.
const VEHICLE_REACH_M: float = 2.8
## Terreno, vehículo, obstáculos y madera suelta.
const SOLID_MASK: int = 27
## Distancia a la que la cámara de cada modo tiene lo que se mira.
const DRIVING_VIEW_M: float = 6.0
const WALKING_VIEW_M: float = 2.8
## Lo que cobra la grúa por llevar el vehículo a la cabaña. Nunca más de lo que se tiene.
const RESCUE_COST: int = 80
## Combustible que deja la grúa como mínimo, para que nadie se quede sin salida.
const RESCUE_LITRES: float = 10.0
## Cada cuánto se guarda solo, y lo que espera después de algo importante.
const AUTOSAVE_SECONDS: float = 240.0
const AUTOSAVE_DELAY: float = 1.0
## Por encima de esta velocidad el cable enganchado corre libre.
const CABLE_HOLD_SPEED: float = 2.0
const LOADING_SCREEN: PackedScene = preload("res://scenes/ui/loading_screen.tscn")

## Partida guardada de esta escena. Cada mundo tiene la suya.
@export var save_slot: String = "quick"
## Cómo se llama la región, para la lista de partidas y el mapa.
@export var region_name: String = "Valle"
## Encargos, en el orden en que se ofrecen, y sitios donde se aceptan y se terminan.
@export var climate: Climate
@export var contract_list: Array[ContractDefinition] = []
@export var places: Array[Place] = []

var mode: Mode = Mode.DRIVING
var weather: Weather
var pack: MaterialInventory
var cargo: MaterialInventory
## Lo que el taller compra.
var market := Market.new(self)
## Lo entregado en los encargos. Así ningún kilo desaparece de las cuentas.
var delivered: MaterialInventory
## Palada que se lleva en las manos.
var shovel: MaterialInventory
## Botón de herramienta que está pulsado, o vacío.
var _tool_button: StringName = &""
var saves := SaveGameService.new()
var contracts := ContractBook.new()
## Las demás regiones en las que se ha estado, comprimidas (ver RegionArchive).
var other_regions: Dictionary = {}
## Los vehículos que se tienen.
var fleet := Fleet.new()

## Modo al que se vuelve al dejar de observar.
## Repuestos y reparaciones en el campo.
var repairs: Repairs

var _previous_mode: Mode = Mode.DRIVING
## Hilo que escribe la partida, o null.
var _save_thread: Thread
## El juego de verdad guarda solo. Las pruebas y la zona de pruebas, no.
var autosave_enabled: bool = false
var _autosave_wait: float = 0.0
var _autosaving: bool = false
## Partida que se ha pedido guardar mientras se escribía otra, o vacío.
var _next_save: String = ""
## Hilo que lee una partida, o null.
var _load_thread: Thread
var _opening: bool = false
## Medidas de los tramos que hay que arreglar, por encargo.
## La furgoneta que recorre los caminos arreglados.
var supplies := SupplyRuns.new()

var _road_checks: Dictionary[String, RoadCheck] = {}

@onready var terrain: TerrainWorld = $Terrain
@onready var vehicle: TestVehicleController = $TestVehicle
@onready var player: PlayerController = $TestPlayer
@onready var tools: ToolController = $Tools
@onready var vehicle_spawn: Marker3D = $VehicleSpawn
@onready var wheel_deformation: WheelDeformationSystem = $WheelDeformation
@onready var carrier: LogCarrier = $LogCarrier
@onready var hud: SpikeHud = $Hud
@onready var menu: PauseMenu = $PauseMenu
@onready var board: ContractBoard = $ContractBoard
@onready var garage: Garage = $Garage
@onready var winch: Winch = $Winch
@onready var portfolio: Portfolio = $Portfolio
@onready var region_map: RegionMap = $RegionMap
@onready var expedition_map: ExpeditionMap = $ExpeditionMap
@onready var lights: VehicleLights = $TestVehicle/Lights
@onready var dirt: VehicleDirt = $TestVehicle/Dirt
@onready var weather_view: WeatherView = $Weather
@onready var _cargo_view: CargoView = $TestVehicle/Cargo
@onready var _follow_camera: FollowCamera = $FollowCamera
@onready var _observer_camera: ObservationCamera = $ObservationCamera
@onready var _debug_overlay: DebugOverlay = $DebugOverlay
@onready var _inspector: TerrainInspector = $TerrainInspector


func _ready() -> void:
	weather = Weather.new(climate if climate != null else Climate.new(), terrain.service.get_ground_weather())
	weather_view.setup(weather)
	weather.changed_sky.connect(func(sky: Weather.Kind) -> void: hud.show_message(Weather.NAMES[sky]))
	vehicle.terrain = terrain.service
	player.terrain = terrain.service
	pack = terrain.materials.create_inventory("pack", PACK_CAPACITY_KG)
	cargo = terrain.materials.create_inventory("cargo", CARGO_CAPACITY_KG)
	cargo.limit_volume(CARGO_CAPACITY_M3, terrain.palette)
	cargo.changed.connect(_update_cargo)
	terrain.materials.name_place = terrain.generator.get_place_name
	shovel = terrain.materials.create_inventory("shovel",
			tools.find_tool(ToolDefinition.Action.EXTRACT).mass_per_use)
	delivered = terrain.materials.create_inventory("delivered", INF)
	player.animator.tools = tools
	player.animator.carrier = carrier
	player.animator.pusher = $LogPusher
	vehicle.animator.exited.connect(player.set_model_visible.bind(true))
	tools.inventory = pack
	tools.shovel = shovel
	shovel.changed.connect(_update_shovel)
	_update_shovel()
	tools.message_changed.connect(hud.show_message)
	tools.winch = winch
	terrain.probes.get_loads = get_ground_loads
	world_restored.connect(terrain.probes.clear)
	tools.is_near_vehicle = is_near_vehicle
	repairs = Repairs.new(vehicle.condition, vehicle.drivetrain)
	vehicle.drivetrain.warned.connect(hud.show_message)
	vehicle.setup.changed.connect(_update_capacity)
	vehicle.replaced.connect(_refit_vehicle)
	vehicle.condition.fault_appeared.connect(hud.show_message)
	winch.message_changed.connect(hud.show_message)
	tools.toolbox.changed.connect(_show_winch)
	tools.toolbox.changed.connect(_update_luggage)
	_update_luggage()
	_show_winch()
	carrier.message_changed.connect(hud.show_message)
	($LogPusher as LogPusher).message_changed.connect(hud.show_message)
	for screen: CanvasLayer in [menu, board, portfolio, garage, expedition_map]:
		screen.visibility_changed.connect(func() -> void:
			hud.visible = not (menu.visible or board.visible or portfolio.visible or garage.visible or expedition_map.visible))
	menu.options_changed.connect(apply_options)
	apply_options()
	for screen: CanvasLayer in [board, portfolio]:
		screen.visibility_changed.connect(_update_reading)
	menu.save_requested.connect(save_in_background.bind(save_slot))
	menu.load_requested.connect(open_game.bind(save_slot))
	menu.slot_save_requested.connect(func(slot: String) -> void:
		save_slot = slot
		save_in_background(slot))
	menu.slot_load_requested.connect(func(slot: String) -> void:
		if slot != SaveSlots.AUTOSAVE:
			save_slot = slot
		open_game(slot))
	menu.reset_requested.connect(rescue_vehicle)
	menu.quit_requested.connect(quit_game)
	contracts.contracts = contract_list
	contracts.changed.connect(_autosave_soon)
	contracts.changed.connect(_update_cars)
	contracts.changed.connect(_update_places)
	world_restored.connect(_update_places)
	_autosave_wait = AUTOSAVE_SECONDS
	for place: Place in places:
		place.settle(terrain.generator)
	_update_places()
	board.accept_requested.connect(accept_contract)
	portfolio.abandon_requested.connect(abandon_contract)
	portfolio.collect_requested.connect(collect_payment)
	board.deliver_requested.connect(deliver)
	board.collect_requested.connect(collect_payment)
	board.complete_all_requested.connect(complete_all)
	respawn_vehicle()
	set_mode(Mode.DRIVING)
	terrain.zones.followed = [vehicle, player]
	supplies.setup(self)
	add_child(supplies)
	terrain.zones.update(true)


func _enter_tree() -> void:
	# Al cerrar la ventana se guarda antes de salir (ver leave).
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()
		get_tree().quit()


## Se cierra el juego sin pasar por el menú: lo hecho va al guardado automático, y espera a
## que esté escrito.
func leave() -> void:
	if not autosave_enabled or _opening:
		return
	autosave()
	while is_saving():
		_finish_save()


func _process(delta: float) -> void:
	if is_saving() and not _save_thread.is_alive():
		_finish_save()
	_autosave_wait -= delta
	if _autosave_wait <= 0.0 and not is_saving() and not _opening:
		autosave()


## No se deja una partida a medio escribir ni un hilo que use nodos ya liberados.
func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
	if is_saving():
		_save_thread.wait_to_finish()
		_save_thread = null
	if _load_thread != null:
		_load_thread.wait_to_finish()
		_load_thread = null
	if _opening:
		get_tree().paused = false


## Lleva al mundo las opciones de imagen.
func apply_options() -> void:
	GameSettings.apply_quality($Sun, ($WorldEnvironment as WorldEnvironment).environment)


## Lleva el tiempo a lo que lo nota.
func _update_weather(delta: float) -> void:
	weather.advance(delta)
	var falling: float = 0.0 if weather.is_snowing() else weather.rain
	terrain.drainage.rain = falling
	vehicle.drivetrain.air_temperature = weather.temperature
	dirt.rain = falling
	if Engine.get_physics_frames() % 60 == 0:
		_update_places()


func _physics_process(delta: float) -> void:
	_update_weather(delta)
	winch.reeling = winch.is_attached() and mode != Mode.OBSERVING and Input.is_action_pressed("winch")
	match mode:
		Mode.DRIVING:
			# Hasta que no está sentado no conduce.
			var ready_to_drive: bool = not is_busy()
			vehicle.throttle = InputSetup.get_throttle() if ready_to_drive else 0.0
			vehicle.steering = Input.get_axis("move_left", "move_right") if ready_to_drive else 0.0
			vehicle.brake = 1.0 if _is_held_by_cable() or not ready_to_drive else Input.get_action_strength("brake")
		Mode.WALKING:
			player.move_input = Input.get_vector(
					"move_left", "move_right", "move_forward", "move_back") if not is_busy() else Vector2.ZERO
			vehicle.brake = 0.0 if vehicle.towed else 1.0
			player.running = Input.is_action_pressed("run")
			player.load_kg = pack.get_total_mass() + shovel.get_total_mass()
			if Input.is_action_just_pressed("run") and player.load_kg >= PlayerController.NO_RUN_KG:
				hud.show_message("Con %.0f kg encima no puedes correr" % player.load_kg)
			_update_repair(delta)
			_update_tool_button()
			if player.global_position.y < FALL_LIMIT_M:
				player.place(_find_exit_point(), vehicle.global_rotation.y)
	if vehicle.global_position.y < FALL_LIMIT_M:
		respawn_vehicle()


## Al dejar de recoger, el cable sujeta el vehículo donde está hasta que se acelera.
func _is_held_by_cable() -> bool:
	return winch.is_attached() and not winch.reeling and is_zero_approx(vehicle.throttle) \
			and vehicle.linear_velocity.length() < CABLE_HOLD_SPEED


## Quien está a pie abre el portafolios o mira el tablón, que detienen el juego.
func _update_reading() -> void:
	var place: Place = get_near_board() if board.visible else null
	if place != null:
		player.turn_toward(place.board.global_position)
	elif garage.visible and get_near_bench() != null:
		player.turn_toward(get_near_bench().bench.global_position)
	player.animator.read(&"board_read" if board.visible or garage.visible else &"portfolio_read" if portfolio.visible else &"")


## La herramienta trabaja mientras se mantiene su botón. Al soltarlo se para donde esté.
func _update_tool_button() -> void:
	var button: StringName = &""
	if not carrier.is_holding() and not is_busy():
		if Input.is_action_pressed("use_tool"):
			button = &"use_tool"
		elif Input.is_action_pressed("deposit"):
			button = &"deposit"
	var changed: bool = button != _tool_button
	if changed and _tool_button != &"":
		tools.stop_use()
	_tool_button = button
	if button == &"use_tool":
		tools.start_use(changed)
	elif button == &"deposit":
		tools.start_deposit(changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_observer") and not is_busy():
		set_mode(_previous_mode if mode == Mode.OBSERVING else Mode.OBSERVING)
	elif event.is_action_pressed("reset_vehicle"):
		_open_menu()
		menu.ask_rescue()
	elif event.is_action_pressed("pause_menu"):
		_open_menu()
	elif event.is_action_pressed("drag_log") and mode != Mode.OBSERVING and winch.release():
		pass
	elif event.is_action_pressed("map") and mode != Mode.OBSERVING:
		expedition_map.open()
	elif event.is_action_pressed("quick_save"):
		save_in_background(save_slot)
	elif event.is_action_pressed("quick_load"):
		open_game(save_slot)
	elif is_busy():
		return
	elif event.is_action_pressed("interact"):
		if mode == Mode.DRIVING:
			exit_vehicle()
		elif mode == Mode.WALKING:
			var place: Place = get_near_board()
			if place != null:
				board.open(place, self)
			elif get_near_bench() != null:
				garage.open(self)
			elif get_mendable() != null:
				mend_fence()
			elif carrier.find_bed() != null:
				lay_log()
			else:
				enter_vehicle()
	elif mode == Mode.DRIVING and event.is_action_pressed("use_tool"):
		# Un clic recupera el ratón si se ha soltado al cambiar de ventana.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif mode == Mode.DRIVING:
		_handle_driving_input(event)
	elif mode == Mode.WALKING:
		_handle_walking_input(event)


func _handle_driving_input(event: InputEvent) -> void:
	if event.is_action_pressed("traction"):
		hud.show_message(vehicle.drivetrain.cycle_drive(vehicle.get_forward_speed()))
	elif event.is_action_pressed("diff_lock"):
		hud.show_message(vehicle.drivetrain.toggle_lock())
	elif event.is_action_pressed("lights"):
		lights.toggle()
	elif event.is_action_pressed("tire_pressure"):
		hud.show_message(vehicle.setup.toggle_air() if can_exit_vehicle() else "Para el vehículo para cambiar la presión")
	elif event.is_action_pressed("next_tool"):
		vehicle.gearbox.shift(1)
	elif event.is_action_pressed("previous_tool"):
		vehicle.gearbox.shift(-1)


func _handle_walking_input(event: InputEvent) -> void:
	if event.is_action_pressed("use_tool"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("repair"):
		_start_repair()
	elif event.is_action_pressed("jack"):
		toggle_jack()
	elif event.is_action_pressed("inspect"):
		hud.toggle_ground()
	elif event.is_action_pressed("lights"):
		lights.toggle()
	elif event.is_action_pressed("jump"):
		player.jump()
	elif event.is_action_pressed("load_cargo"):
		if load_vehicle():
			player.animator.gesture(&"cargo_load", vehicle.global_position)
	elif event.is_action_pressed("unload_cargo"):
		if move_material(cargo, pack):
			player.animator.gesture(&"cargo_unload", vehicle.global_position)
	elif event.is_action_pressed("next_material"):
		select_next_material()
	elif event.is_action_pressed("dump_cargo"):
		if dump_cargo():
			player.animator.gesture(&"cargo_dump", vehicle.global_position)
			vehicle.animator.open_tailgate()
	elif event.is_action_pressed("drag_log") and not tools.is_using() and not tools.hands.is_holding():
		carrier.toggle()
	elif event.is_action_pressed("next_tool"):
		tools.cycle(1)
	elif event.is_action_pressed("previous_tool"):
		tools.cycle(-1)
	for i: int in ToolController.SLOT_COUNT:
		if event.is_action_pressed("tool_%d" % (i + 1)):
			tools.select(i)


func set_mode(value: Mode) -> void:
	if value == Mode.OBSERVING and mode != Mode.OBSERVING:
		_previous_mode = mode
	mode = value
	repairs.cancel()
	carrier.release()
	vehicle.throttle = 0.0
	vehicle.steering = 0.0
	vehicle.brake = 0.0 if mode == Mode.DRIVING else 1.0
	vehicle.drivetrain.running = not is_on_foot()
	if not is_on_foot():
		vehicle.jack.remove()
	player.set_active(mode == Mode.WALKING)
	# Mientras se observa, el personaje sigue en su sitio.
	player.visible = is_on_foot()
	player.set_model_visible(true)
	vehicle.animator.set_occupied(not is_on_foot())
	tools.set_active(mode == Mode.WALKING)
	_inspector.set_active(mode == Mode.OBSERVING)
	# Los datos técnicos solo se ven al observar.
	_debug_overlay.visible = mode == Mode.OBSERVING
	terrain.set_grid_visible(mode == Mode.OBSERVING)
	_observer_camera.set_process_unhandled_input(mode == Mode.OBSERVING)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mode == Mode.OBSERVING \
			else Input.MOUSE_MODE_CAPTURED
	match mode:
		Mode.DRIVING:
			_follow_camera.make_current()
			terrain.set_clear_distance(DRIVING_VIEW_M)
		Mode.WALKING:
			player.camera.make_current()
			terrain.set_clear_distance(WALKING_VIEW_M)
		Mode.OBSERVING:
			_observer_camera.make_current()
			terrain.set_clear_distance(0.0)


## Devuelve false si no es seguro bajar.
func exit_vehicle() -> bool:
	if not can_exit_vehicle():
		hud.show_message("Detén el vehículo para bajar")
		return false
	var point: Vector3 = _find_exit_point()
	if not point.is_finite():
		hud.show_message("No hay sitio para bajar")
		return false
	set_mode(Mode.WALKING)
	player.place(point, vehicle.global_rotation.y)
	if _flatten(point).distance_to(_flatten(vehicle.to_global(DOOR_PLACE))) < DOOR_NEAR_M:
		player.turn_to(vehicle.global_rotation.y - PI * 0.5)
		player.set_model_visible(false)
		vehicle.animator.exit()
	return true


## Solo se baja con el vehículo parado.
func can_exit_vehicle() -> bool:
	return vehicle.linear_velocity.length() <= EXIT_SPEED


## Devuelve false si el vehículo está lejos.
func enter_vehicle() -> bool:
	if not is_near_vehicle():
		hud.show_message("Acércate al vehículo para subir")
		return false
	set_mode(Mode.DRIVING)
	_follow_camera.snap()
	vehicle.animator.enter()
	return true


## Hay una animación que tiene que terminar: subir, bajar, mover carga o coger un tronco.
## Mientras tanto no se anda, no se conduce ni se empieza nada. Los menús y guardar, sí.
func is_busy() -> bool:
	return vehicle.animator.climbing != &"" or (mode == Mode.WALKING and player.animator.is_locked())


## Lo que cabe en el vehículo con las mejoras que lleva.
func _update_capacity() -> void:
	var extra: Vector2 = vehicle.setup.get_extra_capacity()
	cargo.capacity_kg = get_base_capacity().x + extra.x
	_update_luggage()
	vehicle.drivetrain.tank = (vehicle.definition.tank if vehicle.definition != null else Drivetrain.new().tank) + (VehicleSetup.BIG_TANK_LITRES if vehicle.setup.has("big_tank") else 0.0)
	vehicle.drivetrain.refuel(0.0)


## Las herramientas guardadas pesan y quitan sitio a la carga. Con portaequipajes van arriba.
func _update_luggage() -> void:
	var stowed: Vector2 = tools.toolbox.get_stowed()
	var on_roof: bool = vehicle.setup.has("roof_rack")
	vehicle.set_load(&"tools", stowed.x, ROOF_LUGGAGE if on_roof else vehicle.adapt(BED_LUGGAGE))
	cargo.limit_volume(get_base_capacity().y + vehicle.setup.get_extra_capacity().y
			- (0.0 if on_roof else stowed.y * 0.001), terrain.palette)


## Compra una mejora y la pone. Solo en el taller y con el vehículo delante.
func buy_upgrade(id: String) -> bool:
	if not is_vehicle_at_garage() or vehicle.setup.owned.has(id) \
			or VehicleSetup.CATALOG[id]["rep"] > contracts.get_level() or not contracts.spend(VehicleSetup.CATALOG[id]["price"]):
		return false
	vehicle.setup.add(id)
	return true


func buy_paint(id: String) -> bool:
	if not is_vehicle_at_garage() or id == vehicle.setup.color or not contracts.spend(VehicleSetup.PAINT_PRICE):
		return false
	return vehicle.setup.paint(id)


func sell_upgrade(id: String) -> bool:
	if not can_remove_upgrade(id) or not vehicle.setup.sell(id):
		return false
	contracts.earn(Market.get_resale(VehicleSetup.CATALOG[id]["price"]))
	return true


func unmount_upgrade(id: String) -> bool:
	return can_remove_upgrade(id) and vehicle.setup.unmount(id)


func mount_upgrade(id: String) -> bool:
	return is_vehicle_at_garage() and vehicle.setup.mount(id)


## Hay que poder llevar la carga sin ella.
func can_remove_upgrade(id: String) -> bool:
	if not is_vehicle_at_garage():
		return false
	var before: Dictionary[String, bool] = vehicle.setup.mounted.duplicate()
	vehicle.setup.mounted.erase(id)
	var extra: Vector2 = vehicle.setup.get_extra_capacity()
	vehicle.setup.mounted = before
	return cargo.get_total_mass() <= get_base_capacity().x + extra.x and cargo.get_volume() <= get_base_capacity().y + extra.y


## Kilos y metros cúbicos que caben en el vehículo sin mejoras.
func get_base_capacity() -> Vector2:
	return Vector2(vehicle.definition.cargo_kg, vehicle.definition.cargo_m3) if vehicle.definition != null \
			else Vector2(CARGO_CAPACITY_KG, CARGO_CAPACITY_M3)


## Lo que depende del modelo y de las medidas del vehículo.
func _refit_vehicle() -> void:
	var bed: Rect2 = vehicle.definition.get_bed()
	_cargo_view.position.z = bed.get_center().y
	_cargo_view.bed_size = bed.size
	winch.strength = vehicle.definition.winch_strength
	lights.rebuild()
	dirt.rebuild()
	vehicle.animator.set_occupied(not is_on_foot())
	_update_capacity()
	_update_cargo()


## Lo que impide coger otro de los vehículos que se tienen, o vacío.
func get_swap_problem(id: String) -> String:
	if not is_vehicle_at_garage():
		return "Trae el vehículo a la zona marcada"
	var extra: Vector2 = vehicle.setup.get_extra_capacity()
	var next: VehicleDefinition = Fleet.find(id)
	var stowed: float = 0.0 if vehicle.setup.has("roof_rack") else tools.toolbox.get_stowed().y * 0.001
	if cargo.get_total_mass() > next.cargo_kg + extra.x or cargo.get_volume() + stowed > next.cargo_m3 + extra.y:
		return "Descarga antes: no le cabe lo que llevas"
	if winch.is_attached():
		return "Suelta antes el cabrestante"
	return ""


func swap_vehicle(id: String) -> bool:
	if not fleet.parked.has(id) or not get_swap_problem(id).is_empty():
		return false
	var place: Transform3D = vehicle.global_transform
	fleet.swap(id, vehicle)
	_update_capacity()
	var ground: SurfaceSample = terrain.service.get_surface_sample(place.origin)
	vehicle.reset_to(Vector3(place.origin.x, ground.height, place.origin.z), place.basis.get_euler().y)
	return true


func buy_vehicle(id: String) -> bool:
	var next: VehicleDefinition = Fleet.find(id)
	if fleet.owns(id) or next.level > contracts.get_level() or not get_swap_problem(id).is_empty() or not contracts.spend(next.price):
		return false
	fleet.add(id)
	return swap_vehicle(id)


## Solo los que esperan en el taller, y el compacto no: siempre queda uno.
func sell_vehicle(id: String) -> bool:
	if not fleet.parked.has(id) or Fleet.find(id).price == 0:
		return false
	fleet.parked.erase(id)
	contracts.earn(Market.get_resale(Fleet.find(id).price))
	return true


func buy_fuel() -> bool:
	var price: int = mini(vehicle.drivetrain.get_fill_price(), contracts.money)
	if not is_vehicle_at_garage() or price <= 0 or not contracts.spend(price):
		return false
	vehicle.drivetrain.refuel(price / Drivetrain.PRICE_PER_LITRE + 1.0)
	return true


## Pone el gato junto a la rueda más cercana, o lo quita.
func toggle_jack() -> void:
	if vehicle.jack.is_up():
		vehicle.jack.remove()
		hud.show_message("Gato recogido")
		return
	if not vehicle.setup.has("jack"):
		hud.show_message("No llevas gato. Se compra en el taller")
		return
	if not is_near_vehicle() or not can_exit_vehicle():
		hud.show_message("Acércate a una rueda del vehículo parado")
		return
	var best: VehicleWheel = vehicle.wheels[0]
	for wheel: VehicleWheel in vehicle.wheels:
		if wheel.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
			best = wheel
	hud.show_message("Levantando la rueda" if vehicle.jack.place(best, vehicle) else "Aquí no apoya el gato")


func is_near_vehicle() -> bool:
	return player.global_position.distance_to(vehicle.global_position) <= VEHICLE_REACH_M + get_vehicle_half_size().y - 1.5


## Sitio cuyo tablón se puede leer, o null. Si el vehículo está más cerca, tiene preferencia.
func get_near_board() -> Place:
	var feet: Vector3 = player.global_position
	for place: Place in places:
		if place.is_at_board(feet) and (not is_near_vehicle() or place.get_board_distance(feet)
				< _flatten(feet).distance_to(_flatten(vehicle.global_position))):
			return place
	return null


## Sitio cuyo banco de trabajo está al alcance, o null. Manda lo que esté más cerca.
func get_near_bench() -> Place:
	var feet: Vector3 = player.global_position
	for place: Place in places:
		var distance: float = place.get_bench_distance(feet)
		if distance <= Place.BOARD_REACH_M and distance < place.get_board_distance(feet) and (not is_near_vehicle()
				or distance < _flatten(feet).distance_to(_flatten(vehicle.global_position))):
			return place
	return null


## La valla o la señal rota que se puede reponer con el tronco que se lleva, o null.
func get_mendable() -> Breakable:
	if mode != Mode.WALKING or not carrier.is_holding() or carrier.held.mass < SiteWork.FENCE_KG:
		return null
	return SiteWork.find_broken(_flatten(player.global_position), SiteWork.FENCE_REACH_M, terrain)


func mend_fence() -> bool:
	var piece: Breakable = get_mendable()
	if piece == null:
		return false
	if _flatten(vehicle.global_position).distance_to(piece.place) < get_vehicle_half_size().y + 1.0:
		hud.show_message("Aparta antes el vehículo")
		return false
	var wood: WoodLog = carrier.held
	carrier.release()
	var count: int = SiteWork.mend_with(wood, _flatten(player.global_position), terrain)
	player.animator.gesture(&"cargo_load", Vector3(piece.place.x, player.global_position.y, piece.place.y))
	hud.show_message("Repuesta" if count == 1 else "Has repuesto %d tramos" % count)
	return true


## Asienta el tronco que se lleva en un camino de troncos.
func lay_log() -> bool:
	if not carrier.lay_down():
		return false
	player.animator.gesture(&"cargo_dump", player.global_position + player.global_basis.z * -1.0)
	return true


func can_repair() -> bool:
	return mode == Mode.WALKING and is_near_vehicle() and can_exit_vehicle() and not tools.is_using() \
			and not carrier.is_holding() and not tools.hands.is_holding()


func _start_repair() -> void:
	if not can_repair():
		hud.show_message("Acércate al vehículo parado y con las manos libres para repararlo")
		return
	var problem: String = repairs.start()
	hud.show_message(problem)
	if problem.is_empty():
		# Al soltar la tecla o andar se deja a medias.
		player.animator.gesture(&"cargo_load", vehicle.global_position, false)


## Hay que mantener la tecla y quedarse junto al vehículo.
func _update_repair(delta: float) -> void:
	if not repairs.is_working():
		return
	if not Input.is_action_pressed("repair") or not can_repair() or player.move_input != Vector2.ZERO:
		repairs.cancel()
		return
	var done: String = repairs.advance(delta)
	if not done.is_empty():
		hud.show_message(done)


## El taller repara el vehículo si está en la zona de la cabaña.
func is_vehicle_at_garage() -> bool:
	var place: Place = get_near_bench()
	return place != null and place.is_in_zone(vehicle.global_position)


func buy_repair(part: VehicleCondition.Part) -> bool:
	var price: int = vehicle.condition.get_price(part)
	if not is_vehicle_at_garage() or price <= 0 or not contracts.spend(price):
		return false
	vehicle.condition.set_health(part, 1.0)
	return true


func buy_body_repair() -> bool:
	var price: int = vehicle.dents.get_price()
	if not is_vehicle_at_garage() or price <= 0 or not contracts.spend(price):
		return false
	vehicle.dents.repair()
	return true


func buy_kit(kit: Repairs.Kit) -> bool:
	if get_near_bench() == null or contracts.money < Repairs.PRICES[kit] or not repairs.add(kit):
		return false
	return contracts.spend(Repairs.PRICES[kit])


## Compra una herramienta del taller y la pone en el primer hueco libre.
func buy_tool(tool: ToolDefinition) -> bool:
	if get_near_bench() == null or tools.toolbox.owns(tool) or not contracts.spend(tool.price):
		return false
	return tools.toolbox.add(tool)


func _show_winch() -> void:
	winch.set_installed(tools.toolbox.find_owned(ToolDefinition.Action.WINCH) != null)


## Adónde hay que ir ahora: al destino más cercano de los encargos en curso o, si no hay
## ninguno, a aceptar uno nuevo. Null si no queda nada que hacer. Los que se repiten no se
## recuerdan.
func get_destination() -> Place:
	var best: Place = null
	for place: Place in places:
		var wanted: bool = not get_active_for(place).is_empty() if not contracts.active.is_empty() \
				else place.gives_contracts and contracts.has_new(place.place_id)
		if wanted and (best == null or _get_zone_distance(place) < _get_zone_distance(best)):
			best = place
	return best


func find_place(id: String) -> Place:
	for place: Place in places:
		if place.place_id == id:
			return place
	return null


## Encargos en curso que se entregan en ese sitio.
func get_active_for(place: Place) -> Array[ContractDefinition]:
	return contracts.active.filter(func(contract: ContractDefinition) -> bool:
		return contract.destination == place.place_id)


func _get_zone_distance(place: Place) -> float:
	return place.zone.global_position.distance_to(vehicle.global_position)


func accept_contract(contract: ContractDefinition) -> bool:
	var place: Place = get_near_board()
	if place == null or not place.gives_contracts or contract.giver != place.place_id or not get_accept_problem(contract).is_empty() \
			or not contracts.accept(contract):
		return false
	if contract.provided:
		cargo.add(contract.material_id, contract.required_kg, 0.0)
	SiteWork.begin(contract, terrain)
	hud.show_message("Contrato aceptado: %s" % contract.title)
	return true


## Lo que impide cargar lo que da el encargo, o una cadena vacía.
func get_accept_problem(contract: ContractDefinition) -> String:
	var place: Place = get_near_board()
	if not contract.provided or place == null:
		return ""
	if not place.is_in_zone(vehicle.global_position):
		return "Trae el vehículo a la zona marcada para cargar las cajas."
	if not cargo.can_fit(contract.material_id, contract.required_kg):
		return "Haz sitio en el vehículo: hacen falta %.0f kg libres." % contract.required_kg
	return ""


## Lo que se recibió al aceptar se devuelve.
func abandon_contract(contract: ContractDefinition) -> bool:
	var place: Place = get_near_board()
	if place == null or not place.gives_contracts or contract.giver != place.place_id or not contracts.abandon(contract):
		return false
	if contract.provided:
		cargo.remove(contract.material_id, minf(contract.required_kg, cargo.get_mass(contract.material_id)))
	_update_cars()
	hud.show_message("Contrato devuelto: %s" % contract.title)
	return true


## Se entrega en el tablón del destino y con el vehículo en la zona.
func can_deliver(contract: ContractDefinition) -> bool:
	var place: Place = get_near_board()
	return place != null and contracts.active.has(contract) and place.place_id == contract.destination \
			and SiteWork.is_ready(contract, self) \
			and place.is_in_zone(vehicle.global_position)


## Parte del tramo de un encargo que ya aguanta un vehículo, de 0 a 1.
func get_road_share(contract: ContractDefinition) -> float:
	return get_road_check(contract).get_share()


func get_road_check(contract: ContractDefinition) -> RoadCheck:
	if not _road_checks.has(contract.contract_id):
		_road_checks[contract.contract_id] = RoadCheck.new(terrain, contract.road_stretch)
		_road_checks[contract.contract_id].temporary = contract.temporary
	return _road_checks[contract.contract_id]


## Cierto también si no hay nada que arreglar.
func is_road_ready(contract: ContractDefinition) -> bool:
	return not contract.is_road_work() or get_road_share(contract) >= contract.required_share


## Pone los coches de los rescates en curso y quita los demás.
func _update_cars() -> void:
	for id: String in terrain.cars.keys():
		if not contracts.active.any(func(contract: ContractDefinition) -> bool: return contract.contract_id == id):
			winch.release()
			terrain.remove_car(id)
	for contract: ContractDefinition in contracts.active:
		if contract.is_rescue() and not terrain.cars.has(contract.contract_id):
			terrain.add_car(contract.contract_id, contract.stranded_at, contract.pull_out_m)


## Los sitios mejoran con la reputación, y de noche encienden las luces.
func _update_places() -> void:
	var level: int = contracts.get_level()
	for place: Place in places:
		place.grow(level, contract_list.any(func(contract: ContractDefinition) -> bool: return contract.giver == place.place_id),
				terrain.service, _is_free_for_bench)
	_update_place_lights()


func _update_place_lights() -> void:
	for place: Place in places:
		place.set_lights(place.lights_level >= 0 and contracts.get_level() >= place.lights_level
				and weather.get_sun_height() < LIGHTS_SUN)


func _is_free_for_bench(at: Vector2) -> bool:
	return minf(_flatten(vehicle.global_position).distance_to(at), _flatten(player.global_position).distance_to(at)) > 3.5


## Lo que cambia en los sitios de la región al llegar a un nivel de reputación.
func _describe_growth(level: int) -> String:
	for place: Place in places:
		if place.lights_level == level:
			return ". %s ya enciende las luces de noche" % place.display_name.capitalize()
		if place.bench_level == level:
			return ". Hay taller nuevo en %s" % place.display_name
		if place.offers_level == level and place.gives_contracts:
			return ". %s tiene ahora sus propios encargos" % place.display_name.capitalize()
	return ""


## Cierto también si no hay ningún coche que sacar.
func is_car_out(contract: ContractDefinition) -> bool:
	return not contract.is_rescue() or (terrain.cars.has(contract.contract_id)
			and terrain.cars[contract.contract_id].is_out())


## Encargo en curso con algo por arreglar en el camino, o null.
func get_road_work() -> ContractDefinition:
	for contract: ContractDefinition in contracts.active:
		if not SiteWork.is_ready(contract, self):
			return contract
	return null


## Dónde está ese trabajo: el coche, lo que estorba o el centro del tramo, a la altura del suelo.
func get_road_place(contract: ContractDefinition) -> Vector3:
	if terrain.cars.has(contract.contract_id):
		return terrain.cars[contract.contract_id].global_position
	var body: Node3D = player if is_on_foot() else vehicle
	var center: Vector2 = get_road_check(contract).center if contract.is_road_work() \
			else SiteWork.get_spot(contract, terrain, _flatten(body.global_position))
	if not center.is_finite():
		return find_place(contract.destination).zone.global_position
	return Vector3(center.x, terrain.service.get_surface_sample(Vector3(center.x, 0.0, center.y)).height, center.y)


## Lo que el vehículo lleva para ese encargo: como mucho, lo que falta.
func get_deliverable(contract: ContractDefinition) -> float:
	return minf(_get_stock(contract), contracts.get_missing(contract))


## Todo lo que valdría para ese encargo: lo que lleva el vehículo o, si es madera, los troncos
## que hay en la zona del destino.
func _get_stock(contract: ContractDefinition) -> float:
	if contract.wood:
		var total: float = 0.0
		for wood: WoodLog in get_logs_for(contract):
			total += wood.mass
		return total
	return cargo.get_mass(contract.material_id) if contract.origin.is_empty() \
			else cargo.get_mass_from(contract.material_id, contract.origin)


func get_logs_for(contract: ContractDefinition) -> Array[WoodLog]:
	var result: Array[WoodLog] = []
	var place: Place = find_place(contract.destination)
	if place != null and terrain.timber != null:
		for wood: WoodLog in terrain.timber.logs:
			if not wood.held and not wood.stuck and place.is_in_zone(wood.global_position):
				result.append(wood)
	return result


## Encargos que se pueden cumplir enteros ahora mismo, todos con lo que lleva el vehículo.
func get_completable() -> Array[ContractDefinition]:
	var result: Array[ContractDefinition] = []
	var used: Dictionary[int, float] = {}
	for contract: ContractDefinition in contracts.active:
		var missing: float = contracts.get_missing(contract)
		var spent: float = used.get(contract.material_id, 0.0)
		if can_deliver(contract) and _get_stock(contract) - spent \
				>= missing - ContractBook.MIN_MISSING_KG:
			used[contract.material_id] = spent + missing
			result.append(contract)
	return result


## Entrega lo que lleve el vehículo y deja el encargo en curso.
func deliver(contract: ContractDefinition) -> bool:
	var mass: float = get_deliverable(contract)
	if not can_deliver(contract) or mass <= 0.0:
		return false
	if contract.wood:
		var left: float = mass
		for wood: WoodLog in get_logs_for(contract):
			if left > 0.0:
				left -= wood.mass
				winch.release()
				terrain.timber.remove_log(wood)
	elif not terrain.materials.transfer(cargo, delivered, contract.material_id, mass, contract.origin):
		return false
	contracts.deliver(contract, mass)
	hud.show_message("%s: entregados %.0f kg, faltan %.0f kg" % [
		contract.title, mass, contracts.get_missing(contract)])
	return true


## Entrega lo que se lleve, cobra la parte que corresponda y termina el encargo. En la
## cabaña solo se cobra lo que ya se había entregado.
func collect_payment(contract: ContractDefinition) -> bool:
	var place: Place = get_near_board()
	if place == null or not (can_deliver(contract)
			or (place.gives_contracts and contracts.get_delivered(contract) > 0.0)):
		return false
	if can_deliver(contract):
		deliver(contract)
	var before: int = contracts.get_level()
	var first: bool = not contracts.is_done(contract) and contracts.get_missing(contract) <= 0.0
	var payment: int = contracts.collect(contract)
	if payment < 0:
		return false
	var text: String = "%s: cobras %d €" % [contract.title, payment]
	if first and not contract.reward_upgrade.is_empty() and not vehicle.setup.owned.has(contract.reward_upgrade):
		vehicle.setup.owned[contract.reward_upgrade] = true
		text += ". Además, %s: móntalo en el taller" % (VehicleSetup.CATALOG[contract.reward_upgrade]["name"] as String).to_lower()
	if contracts.get_level() > before:
		text += ". Tu fama crece: %s" % ContractBook.LEVEL_NAMES[contracts.get_level()].to_lower() + _describe_growth(contracts.get_level())
	hud.show_message(text)
	if first:
		supplies.order(contract)
	return true


## Entrega y cobra de una vez todos los que se pueden cumplir enteros.
func complete_all() -> bool:
	var before: int = contracts.money
	var ready_now: Array[ContractDefinition] = get_completable()
	for contract: ContractDefinition in ready_now:
		collect_payment(contract)
	if ready_now.is_empty():
		return false
	hud.show_message("%d contratos terminados: cobras %d €" % [ready_now.size(), contracts.money - before])
	return true


## Pasa hasta TRANSFER_KG entre la mochila y la carga.
func move_material(from: MaterialInventory, to: MaterialInventory) -> bool:
	if not is_near_vehicle():
		hud.show_message("Acércate al vehículo para mover la carga")
		return false
	var material_id: int = _pick_material(from)
	var mass: float = minf(TRANSFER_KG, minf(from.get_mass(material_id), to.get_room(material_id)))
	if not terrain.materials.transfer(from, to, material_id, mass):
		hud.show_message("No hay material o no cabe más")
		return false
	cargo_moved.emit()
	return true


## Deja en el vehículo hasta TRANSFER_KG: primero la palada en mano y luego la mochila.
func load_vehicle() -> bool:
	var in_hands: float = shovel.get_total_mass()
	if in_hands <= 0.0:
		return move_material(pack, cargo)
	if not move_material(shovel, cargo):
		return false
	var material_id: int = _pick_material(pack)
	var rest: float = minf(TRANSFER_KG - in_hands,
			minf(pack.get_mass(material_id), cargo.get_room(material_id)))
	terrain.materials.transfer(pack, cargo, material_id, rest)
	return true


## Vuelca detrás del vehículo hasta DUMP_KG del material elegido.
func dump_cargo() -> bool:
	if not is_near_vehicle():
		hud.show_message("Acércate al vehículo para volcar la carga")
		return false
	if not has_loose_cargo():
		hud.show_message("El vehículo no lleva material para volcar")
		return false
	var id: int = _pick_material(cargo)
	var chosen: int = tools.material_id
	if id != chosen and pack.get_mass(chosen) + shovel.get_mass(chosen) > 0.0:
		hud.show_message("El vehículo no lleva %s. Pulsa Q para cambiar" % get_material_name(chosen))
		return false
	var back: Vector3 = vehicle.global_position \
			+ Basis(Vector3.UP, vehicle.global_rotation.y) * Vector3(0.0, 0.0, get_dump_distance())
	var mass: float = minf(DUMP_KG, cargo.get_mass(id))
	var result: MutationResult = terrain.materials.deposit(
			Vector2(back.x, back.z), DUMP_RADIUS_M, mass, id, cargo)
	hud.show_message("Volcados %.0f kg de %s" % [mass, get_material_name(id)] if result.ok else result.error)
	if result.ok:
		cargo_dumped.emit(id)
	return result.ok


## Elige el siguiente material de los que se llevan encima o, si está cerca, de los
## que hay en el vehículo.
func select_next_material() -> void:
	var next: int = get_next_material()
	if next == 0:
		hud.show_message("No llevas material")
		return
	tools.material_id = next
	hud.show_message("Material elegido: %s" % get_material_name(tools.material_id))


## El que elegiría select_next_material, o 0 si no hay ninguno.
func get_next_material() -> int:
	var ids: Array[int] = get_carried_materials()
	return 0 if ids.is_empty() else ids[(ids.find(get_selected_material()) + 1) % ids.size()]


func get_carried_materials() -> Array[int]:
	var ids: Array[int] = []
	var sources: Array[MaterialInventory] = [shovel, pack]
	if is_near_vehicle():
		sources.append(cargo)
	for source: MaterialInventory in sources:
		for id: int in _get_loose_materials(source):
			if not ids.has(id):
				ids.append(id)
	ids.sort()
	return ids


## El elegido o, si ya no se lleva, el primero disponible. 0 si no hay ninguno.
func get_selected_material() -> int:
	var ids: Array[int] = get_carried_materials()
	if ids.is_empty() or ids.has(tools.material_id):
		return 0 if ids.is_empty() else tools.material_id
	return ids[0]


func get_material_name(material_id: int) -> String:
	return terrain.palette.find(material_id).display_name.to_lower()


## El vehículo lleva algo que se puede volcar o coger. Las cajas no cuentan.
func has_loose_cargo() -> bool:
	return not _get_loose_materials(cargo).is_empty()


## Todo menos las cajas, que solo se cargan y se entregan en los tablones.
func _get_loose_materials(from: MaterialInventory) -> Array[int]:
	var ids: Array[int] = from.get_material_ids()
	return ids.filter(func(id: int) -> bool: return not terrain.palette.is_goods(id))


## Material que se saca de un inventario: el elegido o, si no hay, el primero. 0 si no
## queda ninguno.
func _pick_material(from: MaterialInventory) -> int:
	var ids: Array[int] = _get_loose_materials(from)
	if ids.is_empty() or ids.has(tools.material_id):
		return 0 if ids.is_empty() else tools.material_id
	return ids[0]


## Indica si el jugador está fuera del vehículo, también mientras observa.
func is_on_foot() -> bool:
	return mode == Mode.WALKING or (mode == Mode.OBSERVING and _previous_mode == Mode.WALKING)


## Guarda y espera a que termine. En el juego se usa save_in_background.
func save_game(slot: String) -> SaveResult:
	while is_saving():
		_finish_save()
	# Lo que las ruedas han acumulado forma parte del estado.
	wheel_deformation.flush()
	var result: SaveResult = saves.save(slot, WorldSnapshot.capture(self))
	hud.show_message("Partida guardada" if result.ok else result.error)
	return result


## Copia el estado ahora, que es rápido, y lo comprime y escribe en otro hilo. Avisa con
## background_save_finished. Si ya se está guardando, guarda otra vez al terminar.
func save_in_background(slot: String) -> void:
	if is_saving():
		_next_save = slot
		return
	wheel_deformation.flush()
	_save_thread = Thread.new()
	_save_thread.start(saves.save.bind(slot, WorldSnapshot.capture(self)))
	if slot in SaveSlots.NAMES:
		SaveSlots.write_summary(saves, slot, get_summary())


## Guarda en su propio hueco, sin tocar la partida del jugador. Se llama cada pocos minutos y
## después de lo que dolería repetir: cobrar, comprar o aceptar un encargo.
func autosave() -> void:
	_autosave_wait = AUTOSAVE_SECONDS
	if autosave_enabled:
		_autosaving = true
		save_in_background(get_autosave_slot())


## Lo que se lee de esta partida en la lista de huecos.
func get_summary() -> Dictionary:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	return {"place": region_name, "region": terrain.world_id, "money": contracts.money,
		"date": "%02d/%02d/%d %02d:%02d" % [now["day"], now["month"], now["year"], now["hour"], now["minute"]]}


func get_autosave_slot() -> String:
	return SaveSlots.AUTOSAVE


func _autosave_soon() -> void:
	_autosave_wait = minf(_autosave_wait, AUTOSAVE_DELAY)


func is_saving() -> bool:
	return _save_thread != null


func is_opening() -> bool:
	return _opening


func _finish_save() -> void:
	var result: SaveResult = _save_thread.wait_to_finish()
	_save_thread = null
	var next: String = _next_save
	_next_save = ""
	if not next.is_empty():
		save_in_background(next)
		return
	if not _autosaving or not result.ok:
		hud.show_message("Partida guardada" if result.ok else result.error)
	_autosaving = false
	background_save_finished.emit(result)


## Carga una partida con el juego detenido y la pantalla de carga delante. Si falla, el
## mundo queda como estaba.
func open_game(slot: String) -> void:
	if _opening:
		return
	while is_saving():
		_finish_save()
	if not saves.has_save(slot):
		hud.show_message(saves.load_slot(slot).error)
		return
	var region: String = SaveSlots.get_region(saves, slot)
	if RegionCatalog.has(terrain.world_id) and not region.is_empty() and region != terrain.world_id:
		GameStart.replace(self, region, slot, {})
		return
	_opening = true
	get_tree().paused = true
	var screen: LoadingScreen = LOADING_SCREEN.instantiate()
	add_child(screen)
	screen.open("Cargando la partida")
	var chunks: Array[TerrainChunkData] = []
	_load_thread = Thread.new()
	_load_thread.start(_read_game.bind(slot, chunks))
	while _load_thread.is_alive():
		await get_tree().process_frame
		# No se sabe cuánto falta por leer: la barra se acerca poco a poco a la mitad.
		screen.report(lerpf(screen.get_progress(), 0.5, 0.04))
	var result: SaveResult = _load_thread.wait_to_finish()
	_load_thread = null
	if result.ok:
		WorldSnapshot.place_terrain(self, chunks)
		await terrain.refresh_gradually(get_tree(), func(part: float) -> void: screen.report(0.5 + part * 0.5))
		WorldSnapshot.place_rest(self, result.state)
		_follow_camera.snap()
	get_tree().paused = false
	_show_load_result(result)
	await screen.close()
	screen.queue_free()
	_opening = false
	var saved: String = result.state.get("world_id", "")
	if not result.ok and saved != terrain.world_id and RegionCatalog.has(saved):
		GameStart.replace(self, saved, slot, {})


## Lo que impide irse a otra región, o vacío.
func get_travel_problem(world_id: String) -> String:
	if not RegionCatalog.has(world_id) or not RegionCatalog.has(terrain.world_id):
		return "No hay camino"
	if contracts.get_level() < RegionCatalog.LIST[world_id]["level"]:
		return "Hace falta la reputación «%s»" % ContractBook.LEVEL_NAMES[RegionCatalog.LIST[world_id]["level"]]
	if not places.any(func(place: Place) -> bool: return place.is_in_zone(vehicle.global_position)):
		return "Aparca antes en la zona marcada de un sitio"
	if mode != Mode.DRIVING:
		return "Sube antes al vehículo"
	if terrain.planks.get_left() < Planks.COUNT:
		return "Recoge antes las planchas que has dejado puestas"
	if winch.is_attached():
		return "Suelta antes el cabrestante"
	return ""


## Se va a otra región con el vehículo y todo lo que lleva. Esta queda como está.
func travel(world_id: String) -> GameStart:
	if world_id == terrain.world_id or not get_travel_problem(world_id).is_empty() or _opening:
		return null
	while is_saving():
		_finish_save()
	wheel_deformation.flush()
	return GameStart.replace(self, world_id, save_slot, WorldSnapshot.capture(self))


## Llega de otra región. state es la partida tal como estaba al salir de ella.
func arrive(state: Dictionary, report: Callable) -> void:
	_opening = true
	get_tree().paused = true
	var fresh: Dictionary = {} if (state["regions"] as Dictionary).has(terrain.world_id) else WorldSnapshot.capture(self)
	var chunks: Array[TerrainChunkData] = []
	var result: SaveResult = await _unpack_in_background(state, fresh, chunks)
	if not result.ok and fresh.is_empty():
		# Lo guardado de esta región no vale: mejor empezarla de nuevo que perder el resto.
		push_warning(result.error)
		fresh = WorldSnapshot.capture(self)
		chunks.clear()
		result = await _unpack_in_background(state, fresh, chunks)
	if result.ok:
		if fresh.is_empty():
			WorldSnapshot.place_terrain(self, chunks)
			await terrain.refresh_gradually(get_tree(), report)
		WorldSnapshot.place_rest(self, result.state)
		set_mode(Mode.DRIVING)
		respawn_vehicle()
	else:
		hud.show_message(result.error)
	get_tree().paused = false
	_opening = false


func _unpack_in_background(state: Dictionary, fresh: Dictionary, chunks: Array[TerrainChunkData]) -> SaveResult:
	_load_thread = Thread.new()
	_load_thread.start(_unpack_region.bind(state, fresh, chunks))
	while _load_thread.is_alive():
		await get_tree().process_frame
	var result: SaveResult = _load_thread.wait_to_finish()
	_load_thread = null
	return result


## Guarda comprimida la región que se deja y monta la partida de esta. Se ejecuta en otro hilo.
func _unpack_region(state: Dictionary, fresh: Dictionary, chunks: Array[TerrainChunkData]) -> SaveResult:
	var regions: Dictionary = (state["regions"] as Dictionary).duplicate()
	var world: Dictionary = fresh
	if fresh.is_empty():
		world = RegionArchive.unpack(regions[terrain.world_id])
		if world.is_empty():
			return SaveResult.failure("La región guardada no es válida")
	else:
		world["book"] = {"active": PackedStringArray(), "done": PackedStringArray(), "delivered": {}}
	regions.erase(terrain.world_id)
	regions[state["world_id"]] = RegionArchive.pack(state)
	var arrival: Dictionary = RegionArchive.arrive(state, world, regions)
	var error: String = WorldSnapshot.check(self, arrival, chunks)
	return SaveResult.success(arrival) if error.is_empty() else SaveResult.failure(error)


## Lee y comprueba una partida sin cambiar nada. Se ejecuta en otro hilo.
func _read_game(slot: String, chunks: Array[TerrainChunkData]) -> SaveResult:
	var result: SaveResult = saves.load_slot(slot)
	if result.ok:
		var error: String = WorldSnapshot.check(self, result.state, chunks)
		if not error.is_empty():
			var failed: SaveResult = SaveResult.failure(error)
			failed.state = result.state
			return failed
	return result


## Carga y espera a que termine. En el juego se usa open_game.
func load_game(slot: String) -> SaveResult:
	var result: SaveResult = saves.load_slot(slot)
	if result.ok:
		var error: String = WorldSnapshot.restore(self, result.state)
		if not error.is_empty():
			result = SaveResult.failure(error)
	_show_load_result(result)
	return result


func _show_load_result(result: SaveResult) -> void:
	if not result.ok:
		hud.show_message(result.error)
	elif result.used_backup:
		hud.show_message("La última partida estaba dañada. Se ha cargado la anterior")
	else:
		hud.show_message("Partida cargada")


## Si no se puede guardar, no sale: el aviso explica por qué.
func quit_game(save_first: bool) -> void:
	if save_first:
		hud.show_message("Guardando…")
		save_in_background(save_slot)
		var result: SaveResult = await background_save_finished
		if not result.ok:
			return
	get_tree().quit()


func _open_menu() -> void:
	menu.rescue_cost = -1 if contract_list.is_empty() else mini(RESCUE_COST, contracts.money)
	var has_slots: bool = save_slot in SaveSlots.MANUAL
	menu.saves = saves if has_slots else null
	menu.open(is_saving() or (not SaveSlots.find_last(saves).is_empty() if has_slots else saves.has_save(save_slot)))


## Devuelve el vehículo a la cabaña, y con él a quien vaya a pie. En la zona de pruebas es
## gratis y el personaje se queda donde esté.
func rescue_vehicle() -> void:
	respawn_vehicle()
	vehicle.drivetrain.refuel(maxf(RESCUE_LITRES - vehicle.drivetrain.fuel, 0.0))
	if contract_list.is_empty():
		vehicle.condition.repair_all()
		return
	contracts.spend(mini(RESCUE_COST, contracts.money))
	hud.show_message("La grúa ha dejado el vehículo en la cabaña")
	if is_on_foot():
		# Hasta el paso siguiente la física no sabe que el vehículo se ha movido.
		await get_tree().physics_frame
		await get_tree().physics_frame
		var point: Vector3 = _find_exit_point()
		if point.is_finite():
			player.place(point, vehicle.global_rotation.y)


func respawn_vehicle() -> void:
	winch.release()
	var spawn: Vector3 = vehicle_spawn.global_position
	spawn.y = terrain.service.get_surface_sample(spawn).height
	vehicle.reset_to(spawn, vehicle_spawn.global_rotation.y)
	wheel_deformation.clear()
	_follow_camera.snap()
	world_restored.emit()


func _update_cargo() -> void:
	vehicle.set_cargo_mass(cargo.get_total_mass(), vehicle.adapt(TestVehicleController.CARGO_CENTER))
	_cargo_view.show_cargo(cargo, terrain.palette)


## Lo que se ve en la pala.
func _update_shovel() -> void:
	var fill: float = shovel.get_total_mass() / shovel.capacity_kg
	var color := Color.WHITE
	for id: int in shovel.get_material_ids():
		color = terrain.palette.find(id).get_visible_color(shovel.get_moisture(id))
	player.animator.show_load(0.0 if shovel.is_empty() else fill, color)


## Una partida anterior puede tener al vehículo o al personaje donde ahora hay un árbol, una
## roca o una construcción. En ese caso se colocan en un sitio libre.
func leave_obstacles() -> void:
	terrain.roadside.clear_around(_flatten(vehicle.global_position), 1.0)
	var forward: Vector3 = -vehicle.global_basis.z
	if terrain.obstacles.overlaps_box(_flatten(vehicle.global_position),
			_flatten(forward).normalized(), get_vehicle_half_size() - Vector2(0.275, 0.1)) \
			or _is_in_building(vehicle.global_position, 1.4):
		respawn_vehicle()
	if is_on_foot() and (_is_in_building(player.global_position, 0.3)
			or terrain.obstacles.find_nearest(_flatten(player.global_position), 0.1, true) != null):
		var point: Vector3 = _find_exit_point()
		if point.is_finite():
			player.place(point, vehicle.global_rotation.y)


func _is_in_building(point: Vector3, margin: float) -> bool:
	for place: Place in places:
		if place.is_in_building(point, margin):
			return true
	return false


## Lo que aprieta el vehículo contra el suelo sin carga y con toda la que puede llevar, en kPa,
## y cuánta es, en kg.
func get_ground_loads() -> Vector3:
	var bare: float = vehicle.mass - cargo.get_total_mass()
	var to_kpa: float = TestVehicleController.GRAVITY / vehicle.wheels.size() \
			/ (vehicle.tire_width * vehicle.contact_length) / 1000.0
	return Vector3(bare * to_kpa, (bare + cargo.capacity_kg) * to_kpa, cargo.capacity_kg)


func get_vehicle_half_size() -> Vector2:
	return vehicle.definition.get_half_size() if vehicle.definition != null else Vector2(0.825, 1.5)


## Desde el centro del vehículo hasta donde cae la carga al volcarla.
func get_dump_distance() -> float:
	return DUMP_DISTANCE_M - 1.5 + vehicle.adapt(Vector3(0.0, 0.0, 1.5)).z


func _flatten(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Punto libre junto al vehículo, o un vector no finito si no hay ninguno.
func _find_exit_point() -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var frame := Basis(Vector3.UP, vehicle.global_rotation.y)
	var half: Vector2 = get_vehicle_half_size() + Vector2(0.775, 1.0)
	for offset: Vector3 in [DOOR_PLACE, Vector3(-half.x, 0, 0), Vector3(half.x, 0, 0), Vector3(0, 0, half.y), Vector3(0, 0, -half.y)]:
		var point: Vector3 = vehicle.global_position + frame * offset
		var surface: SurfaceSample = terrain.service.get_surface_sample(point)
		if surface == null:
			continue
		point.y = surface.height
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = player.get_shape()
		query.collision_mask = SOLID_MASK
		# Algo elevado: el suelo irregular no debe contar como obstáculo.
		query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 1.15)
		if space.intersect_shape(query, 1).is_empty():
			return point
	return Vector3.INF
