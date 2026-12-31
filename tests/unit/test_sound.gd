extends TestCase
## Cálculos del sonido y archivos. No hace falta oír nada.

const EARTH: MaterialDefinition = preload("res://resources/materials/earth.tres")
const GRAVEL: MaterialDefinition = preload("res://resources/materials/gravel.tres")


## S-01: seca suena a tierra, empapada a barro y en medio a las dos.
func test_s01_mud_comes_with_moisture() -> void:
	check(_weigh(EARTH, 0.2) == {EARTH.audio: 1.0}, "seca, solo tierra")
	check(_weigh(EARTH, 0.7) == {EARTH.wet_audio: 1.0}, "empapada, solo barro")
	var middle: Dictionary[SurfaceAudio, float] = _weigh(EARTH, 0.46)
	check(middle.size() == 2 and is_equal_approx(middle[EARTH.audio] + middle[EARTH.wet_audio], 1.0), "en medio, las dos")


## S-02: una capa fina deja oír lo de debajo.
func test_s02_thin_layer() -> void:
	var surface: SurfaceSample = _make(GRAVEL, 0.1)
	surface.cover = 0.3
	surface.under_material = EARTH
	surface.under_moisture = 0.1
	var parts: Dictionary[SurfaceAudio, float] = GroundMix.get_parts(surface)
	check(absf(parts[GRAVEL.audio] - 0.3) < 0.001 and absf(parts[EARTH.audio] - 0.7) < 0.001, "en la proporción de cover: %s" % parts)


## S-03 y S-05: parado no suena; al patinar, sí, y antes de que la pantalla lo diga.
func test_s03_still_wheel_is_silent() -> void:
	var wheel := VehicleWheel.new()
	wheel.grounded = true
	wheel.load_n = 3000.0
	wheel.surface = _make(EARTH, 0.1)
	var mix := GroundMix.new()
	mix.add_wheel(wheel, 3000.0)
	check(mix.levels.is_empty(), "parado, silencio: %s" % mix.levels)
	wheel.slip.y = WheelGrip.SLIP_SPEED
	mix.add_wheel(wheel, 3000.0)
	check(mix.levels.get(&"ground_slip_earth", 0.0) > 0.05, "patinando se oye: %s" % mix.levels)
	wheel.free()


## La grava compactada crepita menos que la suelta.
func test_packed_gravel_is_quieter() -> void:
	var levels: Array[float] = []
	for loose: float in [0.0, 0.05]:
		var wheel := VehicleWheel.new()
		wheel.grounded = true
		wheel.load_n = 3000.0
		wheel.ground_speed = 6.0
		wheel.surface = _make(GRAVEL, 0.1)
		wheel.surface.loose_depth = loose
		var mix := GroundMix.new()
		mix.add_wheel(wheel, 3000.0)
		levels.append(mix.levels[&"ground_roll_gravel"])
		wheel.free()
	check(levels[0] < levels[1] * 0.6, "se nota la reparación: %s" % str(levels))


## S-04: atascado y acelerando suben las revoluciones, sin cambiar de marcha.
func test_s04_no_shift_while_slipping() -> void:
	var motor := MotorSound.new()
	for i: int in 60:
		motor.advance(12.0, true, 1.0 / 60.0)
	check(motor.gear == 0 and motor.rpm > 0.95, "marcha %d, %.2f" % [motor.gear, motor.rpm])
	for i: int in 60:
		motor.advance(12.0, false, 1.0 / 60.0)
	check(motor.gear == 2 and motor.rpm < 0.8, "sin patinar cambia: marcha %d, %.2f" % [motor.gear, motor.rpm])
	motor.advance(10.5, false, 1.0 / 60.0)
	check(motor.gear == 2, "no va y viene cerca del límite")
	motor.advance(9.5, false, 1.0 / 60.0)
	check(motor.gear == 1, "reduce al bajar más")


## S-10: los volúmenes se conservan, y no se pierde lo demás que haya en el archivo.
func test_s10_volumes_last() -> void:
	var real: String = AudioSettings.path
	AudioSettings.path = "user://test_settings.cfg"
	var other := ConfigFile.new()
	other.set_value("otra", "cosa", 7)
	other.save(AudioSettings.path)
	AudioSettings.load_saved()
	check(AudioSettings.get_volume(&"Ambiente") == 0.5 and AudioSettings.get_volume(&"Musica") == 0.5, "sin guardar, ambiente y música a la mitad")
	check(AudioSettings.get_volume(&"Master") == 1.0 and AudioSettings.get_volume(&"Efectos") == 1.0, "y lo demás al máximo")
	AudioSettings.set_volume(&"Ambiente", 0.4)
	AudioSettings.save()
	AudioSettings.set_volume(&"Ambiente", 0.9)
	AudioSettings.load_saved()
	check(is_equal_approx(AudioSettings.get_volume(&"Ambiente"), 0.4), "se conserva")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Ambiente")) < -10.0, "y llega al canal")
	other.load(AudioSettings.path)
	check(other.get_value("otra", "cosa", 0) == 7, "lo demás sigue")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AudioSettings.path))
	AudioSettings.path = real
	AudioSettings.load_saved()


## S-12 y límite de memoria: todos los archivos están en los créditos y ocupan poco.
func test_s12_credits_and_size() -> void:
	var credits: String = FileAccess.get_file_as_string("res://docs/audio-credits.md")
	var missing := PackedStringArray()
	var total: int = 0
	for folder: String in DirAccess.get_directories_at(SoundBank.FOLDER):
		for file: String in DirAccess.get_files_at(SoundBank.FOLDER.path_join(folder)):
			if not file.ends_with(".wav"):
				continue
			var sound: String = file.get_basename()
			if sound.right(2).is_valid_int():
				sound = sound.left(-3)
			if not credits.contains("`%s" % sound):
				missing.append(file)
			total += (load(SoundBank.FOLDER.path_join(folder).path_join(file)) as AudioStreamWAV).data.size()
	check(missing.is_empty(), "sin créditos: %s" % ", ".join(missing))
	check(total > 1000000 and total < 40000000, "ocupan %.1f MB" % (total / 1e6))


## Los bucles se repiten y las variantes no se repiten seguidas.
func test_loops_and_variants() -> void:
	for sound: StringName in [&"vehicle_engine_idle", &"ground_roll_mud", &"tool_saw_cut", &"ambience_wind"]:
		var stream: AudioStreamWAV = SoundBank.pick(sound)
		check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s se repite" % sound)
	check((SoundBank.pick(&"vehicle_door") as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "la puerta no")
	var last: AudioStream = null
	for i: int in 30:
		var stream: AudioStream = SoundBank.pick(&"player_step_earth")
		check(stream != last, "nunca dos iguales seguidos")
		last = stream


func _weigh(material: MaterialDefinition, moisture: float) -> Dictionary[SurfaceAudio, float]:
	return GroundMix.get_parts(_make(material, moisture))


func _make(material: MaterialDefinition, moisture: float) -> SurfaceSample:
	var surface := SurfaceSample.new()
	surface.material = material
	surface.moisture = moisture
	return surface
