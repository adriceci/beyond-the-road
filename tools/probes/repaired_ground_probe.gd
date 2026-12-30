extends SceneTree
## Coste de actualizar el terreno al conducir según las capas que haya (A-11).
## Incluye la deformación, la malla y la colisión, con el vehículo cargado.
##
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/probes/repaired_ground_probe.gd


func _initialize() -> void:
	_run()


func _run() -> void:
	await _measure("solo barro", 0)
	await _measure("barro + grava compactada", 1)
	await _measure("barro + grava compactada + suelta", 2)
	await _measure("barro + grava + tierra + grava suelta", 3)
	quit()


func _measure(title: String, layers: int) -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			self, TerrainFixture.flat_generator(), 129, 0.125)
	var area := Rect2(-2.5, -8.0, 5.0, 16.0)
	if layers > 0:
		TerrainFixture.lay(world, area, TerrainFixture.GRAVEL, 0.12, 0.9)
	if layers == 3:
		TerrainFixture.lay(world, area, TerrainFixture.EARTH, 0.05, 0.8)
	if layers > 1:
		TerrainFixture.lay(world, area, TerrainFixture.GRAVEL, 0.05, 0.0)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(
			self, world, Vector2(0, 6), 300.0)
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(self, world, vehicle)
	var costs: Array[float] = []
	var applying: Array[float] = []
	for i: int in 2:
		vehicle.reset_to(Vector3(0, world.service.get_surface_sample(Vector3(0, 0, 6)).height, 6), 0.0)
		var ticks: int = 0
		while vehicle.position.z > -6.0 and ticks < 500:
			vehicle.throttle = clampf((3.0 - vehicle.get_forward_speed()) * 0.4, 0.0, 1.0)
			var refreshes: int = world.refresh_count
			await physics_frame
			ticks += 1
			if world.refresh_count != refreshes:
				costs.append(system.last_apply_ms + world.last_refresh_ms)
				applying.append(system.last_apply_ms)
	costs.sort()
	applying.sort()
	print("%s: mediana %.2f ms, percentil 95 %.2f ms, peor %.2f ms (ruedas: %.2f ms) en %d actualizaciones" % [
		title, costs[costs.size() / 2], costs[costs.size() * 95 / 100], costs[-1],
		applying[applying.size() / 2], costs.size()])
	await TerrainFixture.free_nodes(self, [system, vehicle, world])
