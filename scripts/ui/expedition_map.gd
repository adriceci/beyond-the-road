class_name ExpeditionMap
extends CanvasLayer
## Mapa de expedición: la región entera, el tiempo que hace y los encargos en curso. Se puede
## acercar, mover y poner una marca que después sale en la brújula.

const THEME: Theme = preload("res://resources/ui/hud_theme.tres")
const ZOOM_STEP: float = 1.2
const MAX_ZOOM: float = 16.0
## Más corto que esto, soltar el ratón es un clic y no un arrastre.
const CLICK_PX: float = 6.0
const PAD_SPEED: float = 500.0

@export var session: SpikeSession
@export var map: RegionMap

var view: MapView
var side: VBoxContainer

var _pressed_at := Vector2.INF
var _dragged: bool = false
var _title: Label


func _ready() -> void:
	visible = false
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	var screen := ColorRect.new()
	screen.color = Color(HudStyle.DARK, 0.88)
	screen.theme = THEME
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	row.add_theme_constant_override("separation", 28)
	screen.add_child(row)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(frame)
	view = MapView.new()
	view.map = map
	# La región es larga de norte a sur: tumbada se aprovecha la pantalla. El norte, a la izquierda.
	view.turn = -PI * 0.5
	view.clip_contents = true
	view.gui_input.connect(_on_view_input)
	frame.add_child(view)
	side = VBoxContainer.new()
	side.custom_minimum_size.x = 360.0
	side.add_theme_constant_override("separation", 10)
	row.add_child(side)
	_title = HudStyle.make_label("", &"Title")
	_title.add_theme_font_size_override("font_size", 34)


func open() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	map.finish()
	refresh()
	await get_tree().process_frame
	view.fit()
	view.queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("map") or event.is_action_pressed("pause_menu"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	var pan: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if pan != Vector2.ZERO:
		_move(-pan * PAD_SPEED * delta)
	view.queue_redraw()


func refresh() -> void:
	for child: Node in side.get_children():
		side.remove_child(child)
		if child != _title:
			child.queue_free()
	_title.text = session.region_name
	side.add_child(_title)
	side.add_child(HudStyle.make_label("Día %d · %s · %s · %.0f °C" % [session.weather.day, session.weather.get_clock(),
			Weather.NAMES[session.weather.sky], session.weather.temperature]))
	side.add_child(HSeparator.new())
	side.add_child(HudStyle.make_label("En curso", &"Heading"))
	if session.contracts.active.is_empty():
		_add_text("Nada. Los encargos se aceptan en el tablón.")
	for contract: ContractDefinition in session.contracts.active:
		var place: Place = session.find_place(contract.destination)
		_add_text("%s · %s" % [contract.title, place.get_short_name() if place != null else ""])
	if RegionCatalog.has(session.terrain.world_id):
		_add_regions()
	side.add_child(HSeparator.new())
	_add_text("Clic para poner o quitar la marca. Rueda para acercar y arrastrar para mover.", 0.7)
	var close_button := Button.new()
	close_button.text = "Cerrar"
	close_button.pressed.connect(close)
	side.add_child(close_button)
	close_button.grab_focus.call_deferred()


## Las demás regiones y lo que falta para ir a cada una.
func _add_regions() -> void:
	side.add_child(HSeparator.new())
	side.add_child(HudStyle.make_label("Viajar", &"Heading"))
	for id: String in RegionCatalog.LIST:
		if id == session.terrain.world_id:
			continue
		var region: Dictionary = RegionCatalog.LIST[id]
		var problem: String = session.get_travel_problem(id)
		var button := Button.new()
		button.text = region["name"]
		button.tooltip_text = region["text"]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = not problem.is_empty()
		button.pressed.connect(_travel.bind(id))
		side.add_child(button)
		_add_text(problem if button.disabled else region["text"], 0.7)


func _travel(id: String) -> void:
	close()
	session.travel(id)


func _add_text(text: String, alpha: float = 1.0) -> void:
	var label: Label = HudStyle.make_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = alpha
	side.add_child(label)


## Pone la marca ahí, o la quita si ya estaba cerca.
func toggle_marker(at: Vector2) -> void:
	var point: Vector2 = view.to_world(at)
	if map.marker.is_finite() and view.to_screen(map.marker).distance_to(at) < 16.0:
		map.marker = Vector2.INF
	elif map.area.has_point(point):
		map.marker = point


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed_at = button.position
				_dragged = false
			else:
				if not _dragged and _pressed_at.is_finite():
					toggle_marker(button.position)
				_pressed_at = Vector2.INF
		elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(button.position, ZOOM_STEP if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
	elif event is InputEventMouseMotion and _pressed_at.is_finite():
		var motion: InputEventMouseMotion = event
		_dragged = _dragged or motion.position.distance_to(_pressed_at) > CLICK_PX
		if _dragged:
			_move(motion.relative)


## Lo que hay bajo el ratón se queda donde estaba.
func zoom_at(at: Vector2, factor: float) -> void:
	var before: Vector2 = view.to_world(at)
	view.zoom = clampf(view.zoom * factor, 1.0, MAX_ZOOM)
	view.center += before - view.to_world(at)


func _move(pixels: Vector2) -> void:
	view.center = (view.center - (pixels / view.zoom).rotated(-view.turn)).clamp(map.area.position, map.area.end)
