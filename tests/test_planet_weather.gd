extends "res://addons/gut/test.gd"
## Each planet's own weather (planet/weather/planet_weather.gd, data/weather/).

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
var _flags: Dictionary
var _away: bool


func before_each() -> void:
	_away = InputGuard.away
	_flags = GameState.flags
	GameState.flags = _flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	InputGuard.away = _away
	PlanetCfg.current = ""


func _weather(id: String) -> PlanetWeather:
	PlanetCfg.current = id
	var world := Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky(id)
	sky.eye_fn = func() -> Vector3: return Vector3(1000, 0, 0)
	sky.player_fn = func() -> Vector3: return Vector3(997, 0, 0)
	var w := PlanetWeather.attach(world, sky)
	if w:
		w.set_process(false)
	return w


func _files() -> Array[String]:
	return PLANETS.filter(func(p: String) -> bool: return not PlanetWeather.load_cfg(p).is_empty())


func test_every_file_is_whole() -> void:
	for id: String in _files():
		var c := PlanetWeather.load_cfg(id)
		assert_gt((c["spells"] as Array).size(), 1, id)
		for s: Dictionary in c["spells"]:
			var what: String = "%s %s" % [id, s["id"]]
			assert_has(["any", "day", "night", "low_sun", "after_rain"], str(s.get("when", "any")), what)
			for l: String in s.get("layers", {}):
				assert_has(c["layers"], l, what)
			var air: Dictionary = s.get("air", {})
			for k: String in ["fog_mult", "fog_mult_clean"]:
				assert_lte(float(air.get(k, 1.0)), PlanetWeather.FOG_MAX, what + ": the way ahead always shows")
			assert_gte(float(air.get("sun", 1.0)), 0.6, what + ": never dark")
			var code: String = (load("res://planet/orbit/orbit_sky.gdshader") as Shader).get_shader_uniform_list().map(func(u: Dictionary) -> String: return u["name"]).reduce(func(a: String, b: String) -> String: return a + " " + b + " ", " ")
			for k: String in s.get("sky", {}):
				assert_string_contains(code, " " + k + " ", what)
		for l: String in c["layers"]:
			var cfg: Dictionary = c["layers"][l]
			if cfg.get("kind") == "veil":
				assert_gte(float(cfg.get("clear_m", 7.0)), 5.0, "%s %s opens round Lumi" % [id, l])
			assert_lte(int(cfg.get("count", 0)), 900, "%s %s stays cheap" % [id, l])


func test_the_weather_gets_gentler_as_a_planet_heals() -> void:
	for id: String in _files():
		var fog := Vector2.ZERO
		var sum := Vector2.ZERO
		for s: Dictionary in PlanetWeather.load_cfg(id)["spells"]:
			var air: Dictionary = s.get("air", {})
			var w0 := PlanetWeather.weight_of(s, 0.0)
			var w1 := PlanetWeather.weight_of(s, 1.0)
			fog.x += w0 * (float(air.get("fog_mult", 1.0)) - 1.0) * PlanetWeather.full_of(s, 0.0)
			fog.y += w1 * (float(air.get("fog_mult_clean", air.get("fog_mult", 1.0))) - 1.0) * PlanetWeather.full_of(s, 1.0)
			sum += Vector2(w0, w1)
		assert_lt(fog.y / sum.y, fog.x / sum.x, id + ": clearer air on a healed planet")


func test_a_spell_comes_slowly_and_leaves_slowly() -> void:
	for id: String in _files():
		var w := _weather(id)
		w.sky.time_of_day = 0.5
		w.sky.daylight = 1.0
		w.left = 0.0
		for i: int in 40:  # nothing may fit this hour: it asks again
			if w.spell != "":
				break
			w.turn(21.0)
		if w.spell == "":
			continue
		w.strength = 0.0
		w.left = 60.0
		var last: float = 0.0
		for i: int in 60:
			w.turn(0.5)
			assert_lt(absf(w.level() - last), 0.06, id + ": nothing sudden")
			last = w.level()
		assert_gt(w.level(), 0.0)
		w.left = 0.0
		for i: int in 60:
			w.turn(0.5)
		assert_eq(w.spell, "", id)
		assert_eq(w.level(), 0.0)


func test_a_continue_finds_the_weather_it_left() -> void:
	for id: String in _files():
		var s: String = PlanetWeather.load_cfg(id)["spells"][0]["id"]
		GameState.flags["weather_" + id] = {"spell": s, "left": 77.0}
		var w := _weather(id)
		assert_eq(w.spell, s)
		assert_eq(w.left, 77.0)
		assert_eq(w.strength, 1.0)


func _forecast(id: String, spells: Array) -> PlanetWeather:
	var w: PlanetWeather = autofree(PlanetWeather.new())
	w.sky = autofree(SkyDirector.new())
	w.planet = id
	w.setup({"spells": spells, "first_rest": 0.0})
	return w


func test_an_old_save_and_a_continue_draw_the_same_next_spells_and_rests() -> void:
	var spells := [{"id": "mist"}, {"id": "dust", "weight": 2.0}]
	GameState.flags["weather_rime"] = {"left": 0.0}
	var original := _forecast("rime", spells)
	var twin := _forecast("rime", spells)
	for w: PlanetWeather in [original, twin]:
		w.turn(0.25)
		w.turn(6.0)
	assert_ne(original.spell, "")
	assert_eq(twin.spell, original.spell)
	assert_eq(twin.left, original.left)
	assert_eq(original.strength, 0.25)
	GameState.flags["weather_rime"] = JSON.parse_string(JSON.stringify(GameState.flags["weather_rime"]))
	var restored := _forecast("rime", spells)
	assert_eq(restored.strength, original.strength, "Continue during the fade in")
	assert_eq(restored._rng.state, original._rng.state, "a draw survives JSON exactly")
	for i: int in 8:
		for w: PlanetWeather in [original, restored]:
			w.turn(w.left + 0.25)
			w.turn(PlanetWeather.EASE_S)
		assert_eq(restored.spell, "")
		assert_eq(restored.left, original.left, "the rest between spells")
		original.turn(original.left + 0.25)
		restored.turn(restored.left + 0.25)
		assert_ne(original.spell, "")
		assert_eq(restored.spell, original.spell)
		assert_eq(restored.left, original.left, "the duration of the next spell")


func test_continue_keeps_the_announced_storm_and_its_remaining_warning_time() -> void:
	InputGuard.away = false
	GameState.flags.erase("weather_ochre")
	var spells := [{"id": "wind", "storm": {}}]
	var original := _forecast("ochre", spells)
	original._save_t = 4.0
	original.turn(0.25)
	assert_eq(original.coming, "wind")
	assert_eq(GameState.flags.get("weather_ochre", {}).get("coming", ""), "wind", "the warning is saved right away")
	original.turn(5.0)
	GameState.flags["weather_ochre"] = JSON.parse_string(JSON.stringify(GameState.flags["weather_ochre"]))
	var restored := _forecast("ochre", spells)
	var heard: Array[String] = []
	restored.storm_coming.connect(func(id: String) -> void: heard.append(id))
	assert_eq(restored.coming, "wind")
	InputGuard.away = true
	restored.turn(20.0)
	assert_eq(restored.left, PlanetWeather.WARN_S - 5.0)
	InputGuard.away = false
	original.turn(original.left)
	restored.turn(restored.left)
	assert_true(restored.is_storm())
	assert_eq(restored.left, original.left)
	assert_true(heard.is_empty(), "the warning stays visible without a second call")


func test_a_shower_and_a_flight_clear_a_spell() -> void:
	for id: String in _files():
		for s: Dictionary in PlanetWeather.load_cfg(id)["spells"]:
			var w := _weather(id)
			w.spell = s["id"]
			w.left = 100.0
			w.strength = 1.0
			w.sky.weather_grace = 5.0
			for i: int in 5:
				w.turn(1.0)
			assert_eq(w.level(), 0.0, "clear air for a landing")
			w.sky.weather_grace = 0.0
			if not bool(s.get("with_rain", false)):
				w.sky.rain = 1.0
				for i: int in 30:
					w.turn(1.0)
				assert_ne(w.spell, s["id"], "%s %s under a shower" % [id, s["id"]])


class WithEvents extends Node3D:
	var events: WorldEvents


func test_weather_and_a_surprise_event_never_start_together() -> void:
	var w := _weather("ochre")
	w.sky.time_of_day = 0.5
	var world: WithEvents = autofree(WithEvents.new())
	world.events = autofree(WorldEvents.new())
	w._world = world
	GameState.flags["events"] = {"next_in": 10.0}
	w.left = 0.0
	w.turn(1.0)
	assert_eq(w.spell, "", "an event is due: the weather waits")
	GameState.flags["events"] = {"next_in": 500.0}
	world.events.active = {"id": "rain_shower"}
	w.left = 0.0
	w.turn(1.0)
	assert_eq(w.spell, "", "an event is on")
	world.events.active = {}
	w.left = 0.0
	w.turn(1.0)
	assert_ne(w.spell + w.coming, "", "it comes, or its warning")
	assert_true(w.arriving(), "and events can see it coming")


func test_the_sky_gets_its_own_numbers_back() -> void:
	assert_false(_files().is_empty())
	for id: String in _files():
		var w := _weather(id)
		var sh := ShaderMaterial.new()
		sh.shader = load("res://planet/orbit/orbit_sky.gdshader")
		for s: Dictionary in PlanetWeather.load_cfg(id)["spells"]:
			for key: String in s.get("sky", {}):
				if (w.sky.planet_sky["shader"] as Dictionary).has(key + "_clean"):
					continue
				sh.set_shader_parameter(key, 0.123)
				w.spell = s["id"]
				w.strength = 1.0
				var sun := DirectionalLight3D.new()
				w.color_air(Environment.new(), sun, sh)
				w.color_air(Environment.new(), sun, sh)
				w.strength = 0.0
				w.color_air(Environment.new(), sun, sh)
				sun.free()
				assert_almost_eq(float(sh.get_shader_parameter(key)), 0.123, 0.0001, "%s %s" % [id, key])


func test_nothing_is_drawn_on_the_map_or_in_space() -> void:
	for id: String in _files():
		var w := _weather(id)
		w.hold(PlanetWeather.load_cfg(id)["spells"][0]["id"])
		w._process(0.1)
		var seen := w.layers.values().filter(func(l: WeatherLayer) -> bool: return l.visible).size()
		assert_lte(seen, 3, "a few draws at most")
		w.sky.fog_scale = 0.27
		w._process(0.1)
		for l: WeatherLayer in w.layers.values():
			assert_false(l.visible)


## What changes over seconds goes to the shader ten times a second; a layer that comes into view
## has all of it at once.
func test_a_layer_shows_whole_from_its_first_frame() -> void:
	var w := _weather("ochre")
	w.hold("-")
	w._process(0.016)
	w.hold("sand_drift")
	w._process(0.016)
	assert_false(w.slow)
	var l: WeatherLayer = w.layers["sand"]
	assert_true(l.visible)
	assert_almost_eq(float(l.mat.get_shader_parameter("strength")), l.amount, 0.002)
	assert_gt(float(l.mat.get_shader_parameter("alpha")), 0.0)
	assert_not_null(l.mat.get_shader_parameter("tint"))
	var from: Vector3 = l.mat.get_shader_parameter("travel")
	w._process(0.016)
	assert_ne(l.mat.get_shader_parameter("travel"), from, "and moves every frame")


## The sheets take no light of their own: with the sun low they keep only a part of theirs, and
## nothing changes for a layer without the setting.
func test_pale_sheets_are_softer_when_the_sun_is_low() -> void:
	var low := Vector2(0.5, 0.6)
	assert_eq(WeatherLayer.by_sun(low, 0.0), low)
	assert_eq(WeatherLayer.by_sun(low, -0.4), low, "and at night")
	assert_eq(WeatherLayer.by_sun(low, 0.9), Vector2.ONE, "a high sun: as it was")
	assert_between(WeatherLayer.by_sun(low, 0.35).x, 0.55, 0.95, "with no jump between")
	var w := _weather("ochre")
	assert_lt((w.layers["ribbons"] as WeatherLayer)._low_sun.x, 1.0)
	assert_eq((w.layers["sand"] as WeatherLayer)._low_sun, Vector2.ONE)
