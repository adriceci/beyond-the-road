extends SceneTree
## Carga una partida en la escena real y muestra su huella. Lo usa
## test_persistence.gd en un proceso aparte para simular que se reinicia el juego.
##
## Uso: godot --headless --path . --script res://tests/tools/print_save_digest.gd -- <partida>


func _initialize() -> void:
	_run()


func _run() -> void:
	var slot: String = OS.get_cmdline_user_args()[0]
	var session: SpikeSession = (load("res://scenes/spike/terrain_spike.tscn") as PackedScene).instantiate()
	root.add_child(session)
	await physics_frame
	var result: SaveResult = session.load_game(slot)
	if not result.ok:
		print("ERROR=%s" % result.error)
		quit(1)
		return
	print("DIGEST=%s" % WorldSnapshot.get_digest(WorldSnapshot.capture(session)))
	print("MASS=%.9f" % session.terrain.materials.get_total_mass())
	print("VEHICLE=%s" % var_to_str(session.vehicle.global_transform.origin))
	quit(0)
