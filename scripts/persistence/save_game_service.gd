class_name SaveGameService
extends RefCounted
## Lee y escribe partidas. No sabe qué contienen (ver WorldSnapshot).
##
## Formato: firma, versión del esquema, tamaño, SHA-256 y datos comprimidos.
## La partida anterior se conserva como copia y se usa si la principal está dañada.

const MAGIC: String = "BTRS"
const HEADER_BYTES: int = 4 + 4 + 4 + 32
const MAX_STATE_BYTES: int = 512 * 1024 * 1024

var _folder: String


func _init(folder: String = "user://saves") -> void:
	_folder = folder


func get_path(slot: String) -> String:
	return _folder.path_join(slot + ".sav")


func get_backup_path(slot: String) -> String:
	return _folder.path_join(slot + ".bak")


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(get_path(slot)) or FileAccess.file_exists(get_backup_path(slot))


## La partida existente solo se sustituye cuando la nueva está escrita y verificada.
func save(slot: String, state: Dictionary) -> SaveResult:
	if not slot.is_valid_filename() or slot.is_empty():
		return SaveResult.failure("Nombre de partida no válido")
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		return SaveResult.failure("No se puede crear la carpeta de partidas")
	var temporary: String = _folder.path_join(slot + ".tmp")
	var error: String = _write_file(temporary, state)
	if not error.is_empty():
		return SaveResult.failure(error)
	var written: SaveResult = _read_file(temporary)
	if not written.ok:
		return SaveResult.failure("La partida no se ha escrito bien: %s" % written.error)

	var path: String = get_path(slot)
	# Una partida dañada no debe reemplazar a la copia buena.
	if FileAccess.file_exists(path) and _read_file(path).ok:
		DirAccess.remove_absolute(get_backup_path(slot))
		if DirAccess.rename_absolute(path, get_backup_path(slot)) != OK:
			return SaveResult.failure("No se puede conservar la partida anterior")
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(temporary, path) != OK:
		return SaveResult.failure("No se puede completar el guardado")
	return SaveResult.success()


func load_slot(slot: String) -> SaveResult:
	if not slot.is_valid_filename() or slot.is_empty():
		return SaveResult.failure("Nombre de partida no válido")
	if not has_save(slot):
		return SaveResult.failure("No hay ninguna partida guardada")
	var result: SaveResult = _read_file(get_path(slot))
	if result.ok:
		return result
	var backup: SaveResult = _read_file(get_backup_path(slot))
	if backup.ok:
		backup.used_backup = true
		return backup
	return result


func _write_file(path: String, state: Dictionary) -> String:
	var payload: PackedByteArray = var_to_bytes(state)
	var compressed: PackedByteArray = payload.compress(FileAccess.COMPRESSION_ZSTD)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "No se puede escribir: %s" % error_string(FileAccess.get_open_error())
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_32(SaveVersionMigrator.CURRENT)
	file.store_32(payload.size())
	file.store_buffer(_hash(compressed))
	file.store_buffer(compressed)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return "" if error == OK else "Error al escribir: %s" % error_string(error)


func _read_file(path: String) -> SaveResult:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() <= HEADER_BYTES or bytes.slice(0, 4) != MAGIC.to_ascii_buffer():
		return SaveResult.failure("El archivo no es una partida válida")
	var version: int = bytes.decode_u32(4)
	var size: int = bytes.decode_u32(8)
	var compressed: PackedByteArray = bytes.slice(HEADER_BYTES)
	if bytes.slice(12, HEADER_BYTES) != _hash(compressed):
		return SaveResult.failure("La partida está dañada")
	if size > MAX_STATE_BYTES:
		return SaveResult.failure("La partida es demasiado grande")
	# bytes_to_var no admite objetos, así que una partida no puede ejecutar código.
	var state: Variant = bytes_to_var(compressed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if not state is Dictionary:
		return SaveResult.failure("La partida no tiene el contenido esperado")
	var error: String = SaveVersionMigrator.migrate(state, version)
	return SaveResult.failure(error) if not error.is_empty() else SaveResult.success(state)


func _hash(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()
