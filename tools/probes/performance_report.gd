extends SceneTree
## Mide los apartados 17.2 y 18 de la especificación en la escena real y los muestra
## como Markdown. Debe ejecutarse con ventana y sin nada pesado en segundo plano.
##
## Uso: godot --disable-vsync --path . --script res://tools/probes/performance_report.gd
## Mide la zona de pruebas. Con "-- region" mide el valle.

const SCENE_PATH: String = "res://scenes/spike/terrain_spike.tscn"
const REGION_PATH: String = "res://scenes/region/valley.tscn"
const DRIVE_SECONDS: float = 4.0

var _session: SpikeSession


func _initialize() -> void:
	_run()


func _run() -> void:
	var memory_before: int = OS.get_static_memory_usage()
	var start: int = Time.get_ticks_usec()
	_session = (load(REGION_PATH if "region" in OS.get_cmdline_user_args() else SCENE_PATH) as PackedScene).instantiate()
	root.add_child(_session)
	await process_frame
	var load_ms: float = (Time.get_ticks_usec() - start) / 1000.0
	await create_timer(1.5).timeout

	_print_environment()
	print("\n| Medida | Mediana | Percentil 95 | Peor |\n|---|---|---|---|")
	var idle: Array[float] = await _measure_frames(false)
	var driving: Array[float] = await _measure_frames(true)
	_print_row("Frame con el vehículo parado", idle)
	_print_row("Frame deformando el terreno", driving)
	_print_row("Actualización completa por las ruedas", _total_ms)
	_print_row("Cálculo de las ruedas, por actualización", _apply_ms)
	_print_row("Malla, por actualización", _mesh_ms)
	_print_row("Colisión, por actualización", _collision_ms)
	await _measure_tool()
	# Antes de cargar partidas enteras: lo que eso deja en memoria falsearía el tirón.
	await _measure_background_save()
	_measure_saves()

	var terrain: TerrainWorld = _session.terrain
	var data: TerrainChunkData = terrain.service.get_chunk_data(Vector2i.ZERO)
	var samples: int = data.heights.size()
	# Roca, hierba, cuatro capas (id, masa, compactación y humedad) y nueve cachés.
	var bytes: int = samples * (4 + 1 + 4 * (4 + 8 + 4 + 4) + 9 * 4)
	print("\n| Dato | Valor |\n|---|---|")
	print("| Actualizaciones por segundo al conducir | %.0f |" % (_apply_ms.size() / DRIVE_SECONDS))
	print("| Chunks | %d de %.0f m, %d x %d muestras |" % [
		terrain.chunk_ids.size(), data.get_size(), data.resolution, data.resolution])
	print("| Vértices y triángulos por chunk | %d y %d |" % [samples, (data.resolution - 1) ** 2 * 2])
	print("| Datos canónicos por chunk | %.2f MB |" % (bytes / 1048576.0))
	print("| Texturas de estado por chunk | %.2f MB |" % ((data.resolution + 2) ** 2 * 20 / 1048576.0))
	print("| Memoria de la escena completa | %.0f MB |" % (
			(OS.get_static_memory_usage() - memory_before) / 1048576.0))
	print("| Carga inicial de la escena | %.0f ms |" % load_ms)
	print("| Tamaño de la partida | %.2f MB |" % _save_megabytes)
	quit()


var _total_ms: Array[float] = []
var _apply_ms: Array[float] = []
var _mesh_ms: Array[float] = []
var _collision_ms: Array[float] = []
var _save_megabytes: float = 0.0


func _measure_frames(drive: bool) -> Array[float]:
	var frames: Array[float] = []
	var refreshes: int = _session.terrain.refresh_count
	var end: int = Time.get_ticks_msec() + int(DRIVE_SECONDS * 1000.0)
	if drive:
		Input.action_press("move_forward")
	var last: int = Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		if drive:
			_steer_along_detour()
		await process_frame
		var now: int = Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		if drive and _session.terrain.refresh_count != refreshes:
			refreshes = _session.terrain.refresh_count
			_apply_ms.append(_session.wheel_deformation.last_apply_ms)
			var mesh: float = 0.0
			var collision: float = 0.0
			for id: Vector2i in _session.terrain.last_refresh_ids:
				mesh += _session.terrain.get_chunk(id).last_mesh_ms
				collision += _session.terrain.get_chunk(id).last_collision_ms
			_mesh_ms.append(mesh)
			_collision_ms.append(collision)
			_total_ms.append(_apply_ms[-1] + mesh + collision)
	Input.action_release("move_forward")
	Input.action_release("move_left")
	Input.action_release("move_right")
	return frames


## Sigue el primer desvío: hierba, suelo firme y árboles cerca.
func _steer_along_detour() -> void:
	var vehicle: TestVehicleController = _session.vehicle
	var place := Vector2(vehicle.position.x, vehicle.position.z)
	var forward := Vector2(-vehicle.global_basis.z.x, -vehicle.global_basis.z.z)
	var curve := Curve2D.new()
	for point: Vector2 in _session.terrain.generator.get_detour_paths()[0]:
		curve.add_point(point)
	var aim: Vector2 = curve.sample_baked(curve.get_closest_offset(place) + 2.5) - place
	var turn: float = clampf(forward.angle_to(aim) * 2.2, -1.0, 1.0)
	Input.action_press("move_left", maxf(-turn, 0.0))
	Input.action_press("move_right", maxf(turn, 0.0))


## Desde que se pide la operación hasta que un rayo choca con la forma nueva.
func _measure_tool() -> void:
	var inside: Array[float] = []
	var corner: Array[float] = []
	var pack: MaterialInventory = _session.pack
	# Alguna esquina entre cuatro chunks sin árboles al lado.
	var corner_place := Vector2.ZERO
	for place: Vector2 in [Vector2(8, -8), Vector2(-8, -8), Vector2(-8, 8), Vector2(8, 8)]:
		if _session.terrain.deformation.get_place_problem(place, 0.5).is_empty():
			corner_place = place
	for i: int in 60:
		var on_corner: bool = i % 4 >= 2
		var center: Vector2 = corner_place if on_corner else Vector2(3, 8)
		var start: int = Time.get_ticks_usec()
		var result: MutationResult
		if i % 2 == 0:
			result = _session.terrain.materials.extract(center, 0.5, 20.0, pack)
		else:
			result = _session.terrain.materials.deposit(center, 0.5, 20.0, 1, pack)
		_session.terrain.refresh()
		_session.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(center.x, 10.0, center.y), Vector3(center.x, -10.0, center.y), 1))
		var elapsed: float = (Time.get_ticks_usec() - start) / 1000.0
		assert(result.ok)
		(corner if on_corner else inside).append(elapsed)
		await physics_frame
	_print_row("Pala: de la orden a la colisión efectiva", inside)
	_print_row("Lo mismo en la esquina de cuatro chunks", corner)


func _measure_saves() -> void:
	var save_ms: Array[float] = []
	var load_ms: Array[float] = []
	var slot: String = "benchmark_%d" % OS.get_process_id()
	for i: int in 5:
		var start: int = Time.get_ticks_usec()
		_session.save_game(slot)
		var middle: int = Time.get_ticks_usec()
		_session.load_game(slot)
		save_ms.append((middle - start) / 1000.0)
		load_ms.append((Time.get_ticks_usec() - middle) / 1000.0)
	_print_row("Guardar de una vez los %d chunks" % _session.terrain.chunk_ids.size(), save_ms)
	_print_row("Cargar de una vez los %d chunks" % _session.terrain.chunk_ids.size(), load_ms)
	var path: String = _session.saves.get_path(slot)
	_save_megabytes = FileAccess.get_file_as_bytes(path).size() / 1048576.0
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(_session.saves.get_backup_path(slot))


## El frame más largo mientras se guarda como en el juego.
func _measure_background_save() -> void:
	var slot: String = "benchmark_%d" % OS.get_process_id()
	var worst: Array[float] = []
	for i: int in 5:
		await create_timer(0.3).timeout
		var last: int = Time.get_ticks_usec()
		var longest: float = 0.0
		_session.save_in_background(slot)
		while _session.is_saving():
			await process_frame
			var now: int = Time.get_ticks_usec()
			longest = maxf(longest, (now - last) / 1000.0)
			last = now
		worst.append(longest)
	_print_row("Peor frame al guardar en segundo plano", worst)
	DirAccess.remove_absolute(_session.saves.get_path(slot))
	DirAccess.remove_absolute(_session.saves.get_backup_path(slot))


func _print_row(title: String, values: Array[float]) -> void:
	values.sort()
	print("| %s | %.2f ms | %.2f ms | %.2f ms |" % [title, values[values.size() / 2],
		values[int(values.size() * 0.95)], values[-1]])


func _print_environment() -> void:
	print("\n| Entorno | Valor |\n|---|---|")
	print("| Motor | %s |" % Engine.get_version_info()["string"])
	print("| Compilación | %s |" % ("depuración" if OS.is_debug_build() else "exportación"))
	print("| CPU | %s |" % OS.get_processor_name().strip_edges())
	print("| GPU | %s |" % RenderingServer.get_video_adapter_name())
	print("| Sistema | %s %s |" % [OS.get_name(), OS.get_version()])
	print("| Renderer | %s |" % RenderingServer.get_current_rendering_method())
	print("| Física | %s a %d Hz |" % [
		ProjectSettings.get_setting("physics/3d/physics_engine"), Engine.physics_ticks_per_second])
	print("| Resolución | %d x %d |" % [root.size.x, root.size.y])
