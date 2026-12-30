extends SceneTree
## Sondeo previo a ADR-0001: precisión y coste de actualizar HeightMapShape3D
## con escala uniforme, usando el backend físico configurado en el proyecto.
##
## Uso: godot --headless --path . --script res://tools/probes/heightmap_probe.gd

const UPDATES: int = 30
const RAYS: int = 400


func _initialize() -> void:
	_run()


func _run() -> void:
	print("Backend: %s" % ProjectSettings.get_setting("physics/3d/physics_engine"))
	await _probe(65, 0.5)
	await _probe(129, 0.25)
	await _probe(257, 0.125)
	quit()


func _probe(resolution: int, spacing: float) -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = resolution
	shape.map_depth = resolution
	shape.map_data = _build_heights(resolution, spacing, 1.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.scale = Vector3.ONE * spacing
	var body := StaticBody3D.new()
	body.add_child(collision)
	root.add_child(body)
	await physics_frame
	await physics_frame

	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	print("%d x %d a %.3f m" % [resolution, resolution, spacing])
	print("  inicial: %s" % _measure_error(space, resolution, spacing, 1.0))

	var times_ms: Array[float] = []
	var amplitude: float = 1.0
	for i: int in UPDATES:
		amplitude = 1.0 + 0.02 * (i + 1)
		var heights: PackedFloat32Array = _build_heights(resolution, spacing, amplitude)
		var start: int = Time.get_ticks_usec()
		shape.map_data = heights
		# El rayo obliga a que la forma nueva esté construida antes de parar el reloj.
		space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(0.0, 10.0, 0.0), Vector3(0.0, -10.0, 0.0)))
		times_ms.append((Time.get_ticks_usec() - start) / 1000.0)
		if i == 0:
			print("  mismo frame: %s" % _measure_error(space, resolution, spacing, amplitude))
		await physics_frame
	times_ms.sort()
	print("  tras %d cambios: %s" % [
		UPDATES, _measure_error(space, resolution, spacing, amplitude)])
	print("  coste: mediana %.3f ms, máximo %.3f ms" % [
		times_ms[UPDATES / 2], times_ms[UPDATES - 1]])
	body.queue_free()
	await physics_frame


func _height_at(x: float, z: float, amplitude: float) -> float:
	return amplitude * (sin(x * 0.7) * 0.4 + cos(z * 0.5) * 0.3)


## Las alturas se dividen por la escala porque el nodo escala también el eje Y.
func _build_heights(resolution: int, spacing: float, amplitude: float) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(resolution * resolution)
	var half: float = (resolution - 1) * spacing * 0.5
	for z: int in resolution:
		for x: int in resolution:
			heights[z * resolution + x] = _height_at(
					x * spacing - half, z * spacing - half, amplitude) / spacing
	return heights


func _measure_error(space: PhysicsDirectSpaceState3D, resolution: int, spacing: float,
		amplitude: float) -> String:
	var worst: float = 0.0
	var misses: int = 0
	var half: float = (resolution - 1) * spacing * 0.5
	for i: int in RAYS:
		var x: float = (1 + (i * 37) % (resolution - 2)) * spacing - half
		var z: float = (1 + (i * 53) % (resolution - 2)) * spacing - half
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(x, 10.0, z), Vector3(x, -10.0, z)))
		if hit.is_empty():
			misses += 1
		else:
			var point: Vector3 = hit["position"]
			worst = maxf(worst, absf(point.y - _height_at(x, z, amplitude)))
	return "error máx. %.5f m, rayos fallidos %d de %d" % [worst, misses, RAYS]
