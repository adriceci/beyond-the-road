extends SceneTree
## Mide cuánto cuesta regenerar un chunk completo de 32 x 32 m.
##
## Uso: godot --headless --path . --script res://tools/probes/terrain_build_probe.gd

const REPEATS: int = 20
const PALETTE: MaterialPalette = preload("res://resources/materials/spike_palette.tres")


func _initialize() -> void:
	_run()


func _run() -> void:
	for config: Vector2 in [Vector2(65, 0.5), Vector2(129, 0.25), Vector2(257, 0.125)]:
		var data := TerrainChunkData.new(Vector2i.ZERO, int(config.x), config.y)
		data.material_ids.fill(1)
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		body.add_child(collision)
		root.add_child(body)
		var mesh_ms: Array[float] = []
		var collision_ms: Array[float] = []
		for i: int in REPEATS:
			var start: int = Time.get_ticks_usec()
			TerrainMeshBuilder.build(data, PALETTE)
			var middle: int = Time.get_ticks_usec()
			TerrainCollisionBuilder.apply(data, collision)
			# El rayo obliga a construir la forma antes de parar el reloj.
			root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
					Vector3(0.0, 10.0, 0.0), Vector3(0.0, -10.0, 0.0)))
			mesh_ms.append((middle - start) / 1000.0)
			collision_ms.append((Time.get_ticks_usec() - middle) / 1000.0)
			await physics_frame
		mesh_ms.sort()
		collision_ms.sort()
		print("%d muestras a %.3f m: malla %.2f ms, colisión %.2f ms (medianas)" % [
			data.resolution, data.sample_spacing, mesh_ms[REPEATS / 2], collision_ms[REPEATS / 2]])
		body.queue_free()
		await physics_frame
	quit()
