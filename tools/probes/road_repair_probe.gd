extends SceneTree
## Ocho pasadas por el barro del camino, sin reparar o reparado con montones de 20 kg.
## Muestra el tiempo y la velocidad mínima de cada una. Sirve para ajustar cantidades.
##
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/probes/road_repair_probe.gd -- <kg de carga> <kg de grava>

const PASSES: int = 8
const START_Z: float = 7.0
const END_Z: float = -5.0
const THROTTLE: float = 0.6

var _session: SpikeSession


func _initialize() -> void:
	_run()


func _run() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var cargo: float = float(arguments[0]) if arguments.size() > 0 else 0.0
	var gravel: float = float(arguments[1]) if arguments.size() > 1 else 0.0
	_session = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	root.add_child(_session)
	await TerrainFixture.wait_ticks(self, 30)
	_session.set_physics_process(false)
	_repair(gravel)
	if cargo > 0.0:
		_session.cargo.add(1, cargo, 0.2)
	print("Carga %.0f kg, grava %.0f kg" % [cargo, gravel])
	for i: int in PASSES:
		print("  pasada %d: %s" % [i + 1, await _drive()])
	quit()


## Cubre 6 m de las dos rodadas, nivela y compacta.
func _repair(gravel: float) -> void:
	var spots: Array[Vector2] = []
	for x: float in [-0.7, 0.7]:
		for i: int in 13:
			spots.append(Vector2(x, -3.0 + i * 0.5))
	var deformation: DeformationService = _session.terrain.deformation
	for i: int in int(gravel / 20.0):
		deformation.deposit(spots[i % spots.size()], 0.5, 20.0, 2, 0.1)
	if gravel <= 0.0:
		return
	for spot: Vector2 in spots:
		deformation.level(spot, 0.7, 0.4)
		for i: int in 4:
			deformation.compact(spot, 0.5, 0.6)


func _drive() -> String:
	var vehicle: TestVehicleController = _session.vehicle
	var start := Vector3(0.0, 0.0, START_Z)
	start.y = _session.terrain.service.get_surface_sample(start).height
	vehicle.reset_to(start, 0.0)
	vehicle.brake = 0.0
	await TerrainFixture.wait_ticks(self, 40)
	var ticks: int = 0
	var slowest: float = INF
	while vehicle.position.z > END_Z and ticks < 900:
		vehicle.throttle = THROTTLE
		vehicle.steering = clampf(vehicle.position.x * -0.5 + vehicle.rotation.y * 1.5, -1.0, 1.0)
		if vehicle.position.z < 1.0:
			slowest = minf(slowest, vehicle.get_forward_speed())
		ticks += 1
		await physics_frame
	vehicle.throttle = 0.0
	if vehicle.position.z > END_Z:
		return "atascado en z = %.1f" % vehicle.position.z
	return "%.1f s, mínima %.1f m/s" % [ticks / 60.0, slowest]
