class_name SpikeHud
extends CanvasLayer
## Interfaz mínima del spike: estado del modo actual, materiales y avisos.

const MESSAGE_SECONDS: float = 3.0

const HELP: Dictionary[int, String] = {
	SpikeSession.Mode.DRIVING: "W/S acelerar y frenar · A/D girar · Ratón mirar · Espacio freno · E bajar · R recolocar · C observar · F5 guardar · F9 cargar",
	SpikeSession.Mode.WALKING: "WASD moverse · Mayús correr · 1-6 herramienta · Clic usar · Clic derecho depositar · Q material · F dejar en el vehículo · G coger · T volcar · X arrastrar tronco · E subir · C observar · F5 guardar · F9 cargar",
	SpikeSession.Mode.OBSERVING: "Clic excavar · Mayús+clic depositar · Botón derecho girar · Botón central desplazar · Rueda zoom · C volver",
}

@export var session: SpikeSession

var _message_left: float = 0.0

@onready var _status: Label = $Status
@onready var _help: Label = $Help
@onready var _message: Label = $Message
@onready var _crosshair: Label = $Crosshair


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS


func _process(delta: float) -> void:
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_help.text = HELP[session.mode]
	_crosshair.visible = session.mode == SpikeSession.Mode.WALKING
	_status.visible = session.mode != SpikeSession.Mode.OBSERVING
	_status.text = "\n".join(_get_status_lines())


func _get_status_lines() -> PackedStringArray:
	var vehicle: TestVehicleController = session.vehicle
	var lines := PackedStringArray()
	if session.mode == SpikeSession.Mode.WALKING:
		var tools: ToolController = session.tools
		lines.append("Herramienta: %s" % tools.current.display_name)
		if tools.current.action == ToolDefinition.Action.BREAK and tools.aimed_obstacle != null:
			lines.append("Roca de %.0f kg: rota al %d %%" % [
				tools.aimed_obstacle.get_rock_mass(), roundi(tools.aimed_obstacle.damage * 100.0)])
		if tools.current.action == ToolDefinition.Action.SAW:
			_append_cut(lines, tools)
		if session.carrier.is_holding():
			lines.append("Arrastrando: tronco de %.0f kg (X suelta)" % session.carrier.held.mass)
		if tools.is_using():
			lines.append("Trabajando: %d %%" % roundi(tools.progress * 100.0))
	else:
		var depth: float = 0.0
		var resistance: float = 0.0
		for wheel: VehicleWheel in vehicle.wheels:
			if wheel.surface != null:
				depth = maxf(depth, wheel.surface.loose_depth)
				resistance += vehicle.get_rolling_resistance(wheel) / vehicle.wheels.size()
		lines.append("Velocidad: %.0f km/h" % absf(vehicle.get_forward_speed() * 3.6))
		lines.append("Resistencia del suelo: %.0f %%" % (resistance * 100.0))
	_append_inventory(lines, "Pala", session.shovel)
	_append_inventory(lines, "Mochila", session.pack)
	_append_inventory(lines, "Vehículo", session.cargo)
	if session.mode == SpikeSession.Mode.WALKING and session.get_carried_materials().size() > 1:
		lines.append("Elegido: %s (Q cambia)" % session.get_material_name(session.get_selected_material()))
	return lines


## Qué quedará si se corta por la línea, para saber si se podrá arrastrar.
func _append_cut(lines: PackedStringArray, tools: ToolController) -> void:
	if tools.get_cut_depth() > 0.0 and not tools.is_using():
		lines.append("Cortado al %d %%" % roundi(tools.get_cut_depth() * 100.0))
	if is_instance_valid(tools.aimed_log):
		var wood: WoodLog = tools.aimed_log
		if Timber.can_cut(wood):
			var first: float = wood.mass * tools.aimed_along / wood.length
			lines.append("Corte: trozos de %.0f y %.0f kg (se arrastran hasta %.0f kg)" % [
				first, wood.mass - first, LogCarrier.MAX_MASS_KG])
	elif tools.aimed_obstacle != null:
		lines.append("Corte a %.0f cm del suelo%s" % [tools.aimed_along * 100.0,
			": el tocón cortará el paso" if tools.aimed_along > Obstacle.PASSABLE_STUMP_M else ""])


## Una línea con lo que lleva el contenedor. Si está vacío no se muestra.
func _append_inventory(lines: PackedStringArray, title: String, inventory: MaterialInventory) -> void:
	if inventory.is_empty():
		return
	var parts := PackedStringArray()
	for id: int in inventory.get_material_ids():
		parts.append("%.0f kg de %s" % [inventory.get_mass(id), session.get_material_name(id)])
	lines.append("%s: %s (máximo %.0f kg)" % [title, " y ".join(parts), inventory.capacity_kg])
