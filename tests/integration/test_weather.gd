extends TestCase
## Hora, lluvia, secado, helada, nieve y barro en el vehículo.

const VALLEY: PackedScene = preload("res://scenes/region/valley.tscn")
const FOLDER: String = "user://test_weather"
const MUD_AT := Vector3(4.5, 0.0, -42.0)


func test_ground_reads() -> void:
	var ground := GroundWeather.new()
	check(ground.is_neutral() and ground.get_moisture(0.4) == 0.4, "sin tiempo no cambia nada")
	ground.wetness = 1.0
	check(ground.get_moisture(0.2) > 0.6 and ground.get_moisture(0.95) <= 1.0, "la lluvia empapa sin pasarse")
	ground.wetness = -1.0
	check(ground.get_moisture(0.9) < 0.5, "la sequía seca el barro")
	ground.wetness = 0.0
	ground.frost = 1.0
	check(ground.get_moisture(0.9) == 0.9 and ground.get_soft_moisture(0.9) == 0.0, "helado sigue mojado pero no cede")


func test_a_day_goes_round() -> void:
	var weather := _create()
	check(not weather.is_night() and weather.get_sun_height() > 0.3, "se empieza de día")
	weather.hour = 13.25
	check(weather.get_sun_height() > 0.99, "al mediodía está en lo alto")
	weather.hour = 23.99
	weather.advance(5.0)
	check(weather.day == 2 and weather.is_night() and weather.get_sun_height() < 0.0, "pasa al día siguiente, de noche")
	weather.running = false
	var before: float = weather.hour
	weather.advance(100.0)
	check(weather.hour == before, "parado no avanza")


func test_rain_soaks_and_sun_dries() -> void:
	var weather := _create()
	weather.set_sky(Weather.Kind.STORM)
	weather.settle()
	for i: int in 30:
		weather.advance(5.0)
	var soaked: float = weather.ground.wetness
	check(soaked > 0.35, "dos minutos y medio de tormenta: %.2f" % soaked)
	weather.set_sky(Weather.Kind.CLEAR)
	weather.settle()
	weather.hour = 10.0
	for i: int in 40:
		weather.advance(5.0)
	check(weather.ground.wetness < soaked - 0.1, "luego se seca: %.2f" % weather.ground.wetness)


func test_cold_snows_and_freezes() -> void:
	var weather := _create(-8.0)
	weather.set_sky(Weather.Kind.STORM)
	weather.settle()
	for i: int in 30:
		weather.advance(5.0)
	check(weather.is_snowing() and weather.ground.snow > 0.3, "nieva: %.2f" % weather.ground.snow)
	check(weather.ground.frost > 0.9 and weather.ground.wetness <= 0.0, "y el suelo está helado")


## Lo que dice la previsión es lo que pasa, también después de guardar y cargar.
## Cada clima tiene sus nubes, y al cambiar pasan de unas a otras sin saltos.
func test_clouds_follow_the_weather() -> void:
	var weather := Weather.new(Climate.new(), GroundWeather.new())
	weather.running = true
	var view := CloudView.new()
	var seen: Array[Vector4] = []
	for kind: int in Weather.NAMES:
		weather.set_sky(kind as Weather.Kind)
		weather.settle()
		view.refresh(weather, 0.1, Vector3.UP)
		check(view.amounts.is_equal_approx(CloudView.LAYERS[kind]), "las suyas: %s" % Weather.NAMES[kind])
		check(not seen.has(view.amounts), "distintas de las demás")
		seen.append(view.amounts)
	weather.set_sky(Weather.Kind.CLEAR)
	weather.settle()
	weather.set_sky(Weather.Kind.STORM)
	var last: float = CloudView.LAYERS[Weather.Kind.CLEAR].z
	for i: int in 120:
		weather.advance(0.5)
		view.refresh(weather, 0.5, Vector3.UP)
		check(view.amounts.z >= last - 0.0001 and view.amounts.z - last < 0.06, "poco a poco")
		last = view.amounts.z
	check(last > 0.95, "acaban siendo las de tormenta: %.2f" % last)
	view.free()


func test_forecast_comes_true() -> void:
	var weather := _create()
	weather.set_sky(Weather.Kind.STORM)
	var said: Array[Vector2] = weather.get_forecast()
	check(said.size() >= 1 and said[0].x == Weather.Kind.STORM, "empieza por lo de ahora")
	var saved: Dictionary = weather.to_dictionary()
	check(Weather.is_valid(saved), "se guarda")
	var other := _create()
	other.restore(saved)
	check(other.get_forecast() == said, "y vuelve igual")
	for i: int in said.size() - 1:
		var kind: int = int(said[i].x)
		for n: int in 3000:
			if weather.sky != kind:
				break
			weather.advance(1.0)
		check(weather.sky == int(said[i + 1].x), "llega %s" % Weather.NAMES[int(said[i + 1].x)])
		check(absf(angle_difference(weather.hour * TAU / 24.0, said[i].y * TAU / 24.0)) < 0.02, "a su hora: %.2f y %.2f" % [weather.hour, said[i].y])
	var slots: Array[Vector3] = weather.get_slots()
	check(slots.size() == 2 and int(slots[0].y) == weather.sky and int(slots[1].y) != weather.sky, "ahora y el siguiente cambio: %s" % [slots])
	check(is_equal_approx(slots[1].x, weather.get_forecast()[0].y), "a la hora a la que cambia")
	var row := WeatherRow.new()
	row.show_slot(Vector3(14.0, Weather.Kind.CLOUDY, 12.0))
	check(row.get_text() == "14:00 (Nublado) 12 °C" and row.icon.texture != null, "se lee: %s" % row.get_text())
	row.show_slot(Vector3(2.5, Weather.Kind.RAIN, -3.0))
	check(row.get_text() == "02:30 (Nieve) -3 °C", "con frío nieva: %s" % row.get_text())
	row.free()
	saved.erase("planned")
	check(Weather.is_valid(saved), "una partida anterior también vale")
	other.restore(saved)
	check(other.get_forecast().size() >= 1, "y decide entonces")
	check(is_equal_approx(Weather._get_hour_after(20.0, 0.5 * Weather.DAY_SECONDS + Weather.NIGHT_SECONDS), 21.5), "de noche el reloj corre más")
	check(is_equal_approx(Weather._get_hour_after(23.0, 2.0 * Weather.NIGHT_SECONDS), 1.0), "pasa de medianoche")


func test_saved_state() -> void:
	var weather := _create()
	weather.set_sky(Weather.Kind.RAIN)
	weather.settle()
	weather.ground.wetness = 0.4
	var state: Dictionary = weather.to_dictionary()
	var other := _create()
	check(Weather.is_valid(state), "es válido")
	other.restore(state)
	check(other.to_dictionary() == state, "vuelve igual")
	state["hour"] = 30.0
	check(not Weather.is_valid(state), "una hora imposible no vale")


## En el valle de verdad: el mismo barro cede más con lluvia y casi nada helado.
func test_valley_feels_it() -> void:
	var session: SpikeSession = VALLEY.instantiate()
	session.saves = SaveGameService.new(FOLDER)
	tree.root.add_child(session)
	await TerrainFixture.wait_ticks(tree, 5)
	var service: TerrainService = session.terrain.service
	var normal: SurfaceSample = service.get_surface_sample(MUD_AT)
	var ground: GroundWeather = session.weather.ground
	ground.wetness = 1.0
	var wet: SurfaceSample = service.get_surface_sample(MUD_AT)
	check(wet.support_kpa < normal.support_kpa and wet.moisture > normal.moisture, "con lluvia aguanta menos: %.0f y %.0f kPa" % [wet.support_kpa, normal.support_kpa])
	check(wet.get_friction() < normal.get_friction(), "y resbala más")
	ground.wetness = 0.0
	ground.frost = 1.0
	var ice: SurfaceSample = service.get_surface_sample(MUD_AT)
	check(ice.support_kpa > normal.support_kpa * 1.5, "helado aguanta: %.0f kPa" % ice.support_kpa)
	check(ice.get_friction() < normal.get_friction(), "pero resbala")
	ground.frost = 0.0
	session.weather.running = true
	session.weather.set_sky(Weather.Kind.STORM)
	session.weather.settle()
	await TerrainFixture.wait_ticks(tree, 5)
	check(session.terrain.drainage.rain > 0.9, "la lluvia llega a los charcos")
	session.dirt.amount = 0.5
	await TerrainFixture.wait_ticks(tree, 120)
	check(session.dirt.amount < 0.5, "y lava el vehículo")
	check(session.save_game("prueba").ok, "guarda")
	var hour: float = session.weather.hour
	session.weather.hour = 3.0
	session.dirt.amount = 0.0
	check(session.load_game("prueba").ok, "carga")
	check_near(session.weather.hour, hour, 0.01, "la hora")
	check(session.dirt.amount > 0.3, "y el barro pegado")
	await TerrainFixture.free_nodes(tree, [session])


func test_mud_sticks_to_the_vehicle() -> void:
	var generator: SpikeTerrainGenerator = TerrainFixture.flat_generator()
	generator.mud_stretches = [Vector2(4.0, 30.0)]
	var world: TerrainWorld = await TerrainFixture.spawn_world(tree, generator, 129, 0.25)
	var vehicle: TestVehicleController = await TerrainFixture.spawn_vehicle(tree, world, Vector2(0.0, 10.0))
	var dirt: VehicleDirt = vehicle.get_node("Dirt")
	vehicle.throttle = 1.0
	await TerrainFixture.wait_ticks(tree, 180)
	check(dirt.amount > 0.01, "se ensucia: %.3f" % dirt.amount)
	# Con lluvia se limpia, también rodando por el barro.
	for rain: float in [Weather.LOOKS[Weather.Kind.RAIN].y, Weather.LOOKS[Weather.Kind.STORM].y]:
		vehicle.reset_to(Vector3(0.0, vehicle.global_position.y, 10.0), 0.0)
		dirt.amount = 1.0
		dirt.rain = rain
		await TerrainFixture.wait_ticks(tree, 180)
		check(dirt.amount < 0.98, "la lluvia lo limpia en marcha: %.3f" % dirt.amount)
	await TerrainFixture.free_nodes(tree, [vehicle, world])


func _create(temperature: float = 14.0) -> Weather:
	var climate := Climate.new()
	climate.temperature = temperature
	var weather := Weather.new(climate, GroundWeather.new())
	weather.running = true
	return weather
