class_name SpikeHud
extends CanvasLayer
## Interfaz mínima del spike: estado del modo actual, materiales y avisos.

const MESSAGE_SECONDS: float = 3.0

const HELP: Dictionary[int, String] = {
	SpikeSession.Mode.DRIVING: "W/S acelerar y frenar · A/D girar · Ratón mirar · Espacio freno · E bajar · R recolocar · C observar · F5 guardar · F9 cargar",
	SpikeSession.Mode.WALKING: "WASD moverse · Mayús correr · 1-4 herramienta · Clic usar · Clic derecho depositar · F dejar en el vehículo · G coger · E subir · C observar · F5 guardar · F9 cargar",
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
	lines.append("Pala: %.0f / %.0f kg" % [
		session.shovel.get_total_mass(), session.shovel.capacity_kg])
	lines.append("Mochila: %.0f / %.0f kg" % [
		session.pack.get_total_mass(), session.pack.capacity_kg])
	lines.append("Carga del vehículo: %.0f / %.0f kg (total %.0f kg)" % [
		session.cargo.get_total_mass(), session.cargo.capacity_kg, vehicle.mass])
	return lines
