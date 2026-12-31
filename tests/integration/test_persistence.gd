extends TestCase
## Criterio de salida de la Fase 6 (UT-008, IT-007 y apartado 14.4): el escenario
## vuelve al mismo estado lógico y físico tras cerrar y abrir el juego.

const SCENE: PackedScene = preload("res://scenes/spike/terrain_spike.tscn")

var _session: SpikeSession
## Partida propia de esta ejecución, para no tocar las del jugador ni chocar con
## otras pruebas simultáneas.
var _slot: String = "test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func test_ut008_chunk_round_trip() -> void:
	var service: TerrainService = TerrainFixture.create_service(
			TerrainFixture.rough_generator(), 33, 0.25)
	var deformation := DeformationService.new(service)
	deformation.excavate(Vector2(1, 1), 0.8, 50.0)
	deformation.deposit(Vector2(-1, 0), 0.8, 50.0, 1, 0.4)
	deformation.compact(Vector2(-1, 0), 0.5, 0.5)
	var original: TerrainChunkData = service.get_chunk_data(Vector2i.ZERO)
	var bytes: PackedByteArray = var_to_bytes(TerrainChunkSerializer.to_dictionary(original))
	var copy: TerrainChunkData = TerrainChunkSerializer.from_dictionary(
			bytes_to_var(bytes), TerrainFixture.PALETTE)
	check(copy != null, "se puede leer")
	check(copy.heights == original.heights, "alturas idénticas sin haberlas guardado")
	check(copy.layer_material == original.layer_material, "materiales")
	check(copy.layer_mass == original.layer_mass, "masas")
	check(copy.layer_compaction == original.layer_compaction, "compactación")
	check(copy.layer_moisture == original.layer_moisture, "humedad")
	check(copy.loose_depth == original.loose_depth, "cachés")
	check(copy.grass == original.grass, "hierba")


func test_corrupt_chunk_is_rejected() -> void:
	var data: TerrainChunkData = TerrainFixture.flat_generator().generate(Vector2i.ZERO, 9, 0.25)
	for change: Array in [["layer_mass", PackedFloat64Array([1.0])], ["resolution", 10],
			["layer_material", null], ["sample_spacing", -1.0],
			["grass", PackedByteArray([1])]]:
		var source: Dictionary = TerrainChunkSerializer.to_dictionary(data)
		source[change[0]] = change[1]
		check(TerrainChunkSerializer.from_dictionary(source, TerrainFixture.PALETTE) == null,
				"%s no válido" % change[0])
	data.layer_mass[3 * TerrainColumn.MAX_LAYERS] = -1.0
	check(TerrainChunkSerializer.from_dictionary(TerrainChunkSerializer.to_dictionary(data),
			TerrainFixture.PALETTE) == null, "masa negativa")


## A-09: un terreno guardado de verdad con la versión 2 conserva forma y masa.
func test_version_2_terrain_keeps_shape_and_mass() -> void:
	var file: FileAccess = FileAccess.open("res://tests/fixtures/chunk_v2.bin", FileAccess.READ)
	var size: int = file.get_32()
	var saved: Dictionary = bytes_to_var(file.get_buffer(file.get_length() - 4) \
			.decompress(size, FileAccess.COMPRESSION_ZSTD))
	check(SaveVersionMigrator.split_chunk_layers(saved["chunk"]), "se convierte")
	saved["chunk"]["grass"] = PackedByteArray()
	saved["chunk"]["water_level"] = PackedFloat32Array()
	saved["chunk"]["water_soak"] = PackedFloat32Array()
	var data: TerrainChunkData = TerrainChunkSerializer.from_dictionary(saved["chunk"], TerrainFixture.PALETTE)
	check(data != null, "se puede leer")
	check(data.heights == saved["heights"], "alturas idénticas")
	var service := TerrainService.new(data.resolution, data.sample_spacing, TerrainFixture.PALETTE)
	service.add_chunk(data)
	check_near(service.get_total_mass(), saved["total_mass"], 1e-6, "masa")


func test_it007_survives_restart() -> void:
	await _start()
	await _modify_world()
	var mass: float = _session.terrain.materials.get_total_mass()
	check(_session.save_game(_slot).ok, "guardar")
	var digest: String = WorldSnapshot.get_digest(WorldSnapshot.capture(_session))
	var vehicle: Vector3 = _session.vehicle.global_position

	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--script",
			"res://tests/tools/print_save_digest.gd", "--", _slot], output, true)
	var text: String = "".join(output)
	check(code == 0, "el proceso nuevo carga la partida: %s" % text.right(300))
	check(text.contains("DIGEST=%s" % digest), "terreno e inventarios idénticos")
	check(text.contains("MASS=%.9f" % mass), "masa del sistema")
	check(text.contains("VEHICLE=%s" % var_to_str(vehicle)), "posición del vehículo")
	await _finish()


func test_load_restores_everything_and_vehicle_drives() -> void:
	await _start()
	await _modify_world()
	_session.exit_vehicle()
	await _wait(20)
	check(_session.save_game(_slot).ok, "guardar")
	var digest: String = WorldSnapshot.get_digest(WorldSnapshot.capture(_session))
	var player: Vector3 = _session.player.global_position
	var vehicle_mass: float = _session.vehicle.mass

	# Se cambia todo después de guardar.
	_session.terrain.materials.extract(Vector2(0, 9), 1.5, 100.0, _session.cargo)
	_session.player.global_position += Vector3(-2, 1, 0)
	_session.enter_vehicle()
	_session.set_mode(SpikeSession.Mode.DRIVING)
	await _wait(10)

	check(_session.load_game(_slot).ok, "cargar")
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == digest, "estado lógico")
	check(_session.mode == SpikeSession.Mode.WALKING, "seguía a pie")
	check(_session.player.global_position.distance_to(player) < 0.1, "posición del personaje")
	check_near(_session.vehicle.mass, vehicle_mass, 0.01, "masa del vehículo con su carga")
	await _wait(5)
	check_none(TerrainFixture.find_mismatches(_session.terrain, 1000, 0.001))

	_session.set_mode(SpikeSession.Mode.DRIVING)
	var start: Vector3 = _session.vehicle.global_position
	Input.action_press("move_forward")
	await _wait(90)
	Input.action_release("move_forward")
	check(_session.vehicle.global_position.distance_to(start) > 1.5, "se conduce sobre lo cargado")
	await _finish()


func test_damaged_save_uses_previous_one() -> void:
	await _start()
	check(_session.save_game(_slot).ok, "primera partida")
	var first: String = WorldSnapshot.get_digest(WorldSnapshot.capture(_session))
	_session.terrain.materials.extract(Vector2(3, 3), 0.8, 50.0, _session.pack)
	check(_session.save_game(_slot).ok, "segunda partida")
	var path: String = _session.saves.get_path(_slot)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() / 2] ^= 0xFF
	_write(path, bytes)
	var result: SaveResult = _session.load_game(_slot)
	check(result.ok and result.used_backup, "usa la copia: %s" % result.error)
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == first, "es la primera partida")

	# Guardado interrumpido: el archivo temporal quedó a medias.
	_write(path.get_basename() + ".tmp", bytes.slice(0, 100))
	check(_session.load_game(_slot).ok, "un temporal a medias no estorba")
	_write(_session.saves.get_backup_path(_slot), bytes.slice(0, 20))
	var before: String = WorldSnapshot.get_digest(WorldSnapshot.capture(_session))
	check(not _session.load_game(_slot).ok, "sin ninguna válida se rechaza")
	check(WorldSnapshot.get_digest(WorldSnapshot.capture(_session)) == before, "y nada cambia")
	await _finish()


func test_version_1_save_still_loads() -> void:
	await _start()
	_session.pack.add(1, 50.0, 0.2)
	var state: Dictionary = WorldSnapshot.capture(_session)
	state["inventories"].erase("shovel")
	_session.shovel.add(1, 20.0, 0.2)
	check(SaveVersionMigrator.migrate(_to_version_2(state), 1).is_empty(), "se actualiza")
	var error: String = WorldSnapshot.restore(_session, state)
	check(error.is_empty(), "se restaura: %s" % error)
	check_near(_session.pack.get_total_mass(), 50.0, 1e-6, "mochila")
	check_near(_session.shovel.get_total_mass(), 0.0, 1e-6, "pala vacía")
	await _finish()


## Deshace la división en capas, válida mientras haya un solo material.
func _to_version_2(state: Dictionary) -> Dictionary:
	for chunk: Dictionary in state["chunks"]:
		var count: int = chunk["bedrock"].size()
		var firm := PackedFloat64Array()
		var values := PackedFloat32Array()
		var ids := PackedInt32Array()
		for i: int in count:
			firm.append(chunk["layer_mass"][i * 4])
			values.append(chunk["layer_compaction"][i * 4])
			ids.append(chunk["layer_material"][i * 4])
		var loose := PackedFloat64Array()
		loose.resize(count)
		chunk.merge({"firm_mass": firm, "loose_mass": loose, "compaction": values,
			"moisture": values, "material_ids": ids})
	return state


func test_incompatible_saves_are_rejected() -> void:
	await _start()
	_session.save_game(_slot)
	var path: String = _session.saves.get_path(_slot)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	bytes.encode_u32(4, SaveVersionMigrator.CURRENT + 1)
	_write(path, bytes)
	var result: SaveResult = _session.load_game(_slot)
	check(not result.ok and result.error.contains("más nueva"), "esquema futuro: %s" % result.error)
	var state: Dictionary = WorldSnapshot.capture(_session)
	state["chunks"] = []
	check(not WorldSnapshot.restore(_session, state).is_empty(), "sin terreno")
	state = WorldSnapshot.capture(_session)
	state["world_id"] = "otro"
	check(not WorldSnapshot.restore(_session, state).is_empty(), "otro mundo")
	state = WorldSnapshot.capture(_session)
	state["inventories"]["pack"]["mass"][1] = -5.0
	state["inventories"]["pack"]["moisture"][1] = 0.0
	check(not WorldSnapshot.restore(_session, state).is_empty(), "inventario negativo")
	check(not _session.saves.save("../fuera", {}).ok, "nombre que sale de la carpeta")
	await _finish()


func _start() -> void:
	_session = SCENE.instantiate()
	tree.root.add_child(_session)
	await _wait(60)


## Surcos, excavación, relleno, compactado y carga en el vehículo.
func _modify_world() -> void:
	# Varias capas en el mismo sitio.
	var deformation: DeformationService = _session.terrain.deformation
	for id: int in [2, 1, 2]:
		check(deformation.deposit(Vector2(3, 8), 0.8, 60.0, id, 0.2).ok, "capa de material %d" % id)
		check(deformation.compact(Vector2(3, 8), 0.8, 0.5).ok, "compactar")
	check(_session.terrain.service.get_surface_sample(Vector3(3, 0, 8)).material.material_id == 2, "grava arriba")
	Input.action_press("move_forward")
	await _wait(120)
	Input.action_release("move_forward")
	Input.action_press("brake")
	await _wait(90)
	Input.action_release("brake")
	var materials: MaterialService = _session.terrain.materials
	check(materials.extract(Vector2(3, 5.5), 0.8, 90.0, _session.pack).ok, "excavar")
	check(materials.deposit(Vector2(-0.7, 8), 0.6, 30.0, 1, _session.pack).ok, "rellenar")
	check(_session.terrain.deformation.compact(Vector2(-0.7, 8), 0.6, 0.7).ok, "compactar")
	check(materials.transfer(_session.pack, _session.cargo, 1, 25.0), "cargar el vehículo")
	await _wait(5)


func _finish() -> void:
	var path: String = _session.saves.get_path(_slot)
	for file: String in [path, _session.saves.get_backup_path(_slot), path.get_basename() + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await TerrainFixture.free_nodes(tree, [_session])


func _wait(ticks: int) -> void:
	await TerrainFixture.wait_ticks(tree, ticks)


func _write(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
