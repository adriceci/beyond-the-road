extends SceneTree
## Compara aplicar la deformación de las ruedas en cada tick con agruparla durante
## varios ticks (apartado 9.3 de la especificación).
##
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/probes/wheel_interval_probe.gd


func _initialize() -> void:
	_run()


func _run() -> void:
	for config: Vector2 in [Vector2(129, 0.25), Vector2(129, 0.125)]:
		print("%d muestras a %.3f m" % [config.x, config.y])
		for interval: int in [1, 3, 6, 12]:
			await _measure(int(config.x), config.y, interval)
	quit()


func _measure(resolution: int, spacing: float, interval: int) -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			self, TerrainFixture.flat_generator(), resolution, spacing)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(self, world, Vector2(0, 6))
	var system: WheelDeformationSystem = TerrainFixture.attach_wheel_deformation(
			self, world, vehicle, interval)
	var before: float = _rut_height(world)
	var costs: Array[float] = []
	var total_ms: float = 0.0
	var load_change: float = 0.0
	var ticks: int = 0
	while vehicle.position.z > -6.0 and ticks < 600:
		vehicle.throttle = clampf((3.0 - vehicle.get_forward_speed()) * 0.4, 0.0, 1.0)
		var refreshes: int = world.refresh_count
		var load_before: float = vehicle.wheels[2].load_n
		await physics_frame
		ticks += 1
		load_change += absf(vehicle.wheels[2].load_n - load_before)
		if world.refresh_count != refreshes:
			var cost: float = system.last_apply_ms + world.last_refresh_ms
			costs.append(cost)
			total_ms += cost
	costs.sort()
	print("  cada %2d ticks: mediana %.2f ms, peor %.2f ms, %.1f ms por segundo de juego, surco %.0f mm, variación de carga %.0f N/tick" % [
		interval, costs[costs.size() / 2], costs[-1], total_ms / ticks * 60.0,
		(before - _rut_height(world)) * 1000.0, load_change / ticks])
	await TerrainFixture.free_nodes(self, [system, vehicle, world])


func _rut_height(world: TerrainWorld) -> float:
	var total: float = 0.0
	for i: int in range(-6, 7):
		total += world.service.get_surface_sample(Vector3(-0.7, 0, i * 0.25)).height
	return total / 13.0
