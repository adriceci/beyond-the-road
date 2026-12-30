extends SceneTree
## Mide cuánto cuesta llevar un cambio a la malla y a la colisión, para una zona
## pequeña y para el chunk completo.
##
## Uso: godot --headless --path . --script res://tools/probes/terrain_build_probe.gd

const REPEATS: int = 40


func _initialize() -> void:
	_run()


func _run() -> void:
	await _measure(65, 0.5)
	await _measure(129, 0.25)
	await _measure(257, 0.125)
	await _measure(129, 0.125)
	quit()


func _measure(resolution: int, spacing: float) -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			self, TerrainFixture.flat_generator(), resolution, spacing)
	var apply_ms: Array[float] = []
	var refresh_ms: Array[float] = []
	for i: int in REPEATS:
		var center := Vector2(0.1 * (i % 10), 0.0)
		var start: int = Time.get_ticks_usec()
		if i % 2 == 0:
			world.deformation.excavate(center, 1.0, 20.0)
		else:
			world.deformation.deposit(center, 1.0, 20.0, 1, 0.2)
		apply_ms.append((Time.get_ticks_usec() - start) / 1000.0)
		refresh_ms.append(_refresh(world))
		await physics_frame
	var full_ms: Array[float] = []
	for i: int in 10:
		world.service.add_chunk(world.service.get_chunk_data(Vector2i.ZERO))
		full_ms.append(_refresh(world))
		await physics_frame
	print("%d x %d a %.3f m (%.0f m): mutación %.2f ms, malla y colisión %.2f ms, chunk completo %.2f ms" % [
		resolution, resolution, spacing, world.service.get_chunk_size(),
		_median(apply_ms), _median(refresh_ms), _median(full_ms)])
	await TerrainFixture.free_nodes(self, [world])


## El rayo obliga a construir la colisión antes de parar el reloj.
func _refresh(world: TerrainWorld) -> float:
	var start: int = Time.get_ticks_usec()
	world.refresh()
	world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(0.0, 10.0, 0.0), Vector3(0.0, -10.0, 0.0)))
	return (Time.get_ticks_usec() - start) / 1000.0


func _median(values: Array[float]) -> float:
	values.sort()
	return values[values.size() / 2]
