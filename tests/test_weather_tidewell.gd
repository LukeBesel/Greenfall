extends "res://addons/gut/test.gd"
## Tidewell's weather (data/weather/tidewell.json): what follows a shower, and its own soft rain.


func _spells() -> Dictionary:
	var out: Dictionary = {}
	for s: Dictionary in PlanetWeather.load_cfg("tidewell")["spells"]:
		out[str(s["id"])] = s
	return out


func test_steam_and_the_rainbow_mostly_follow_a_shower() -> void:
	var s := _spells()
	for tod: float in [0.32, 0.5, 0.7]:
		var others: float = 0.0
		for id: String in s:
			if id != "rain_mist" and PlanetWeather.fits(str(s[id]["when"]), 1.0, tod, 0.8, 0.0):
				others += PlanetWeather.weight_of(s[id], 1.0)
		assert_gt(PlanetWeather.weight_of(s["rain_mist"], 1.0), others, "at %.2f" % tod)
	assert_false(PlanetWeather.fits(str(s["rain_mist"]["when"]), 1.0, 0.5, 0.0, 0.0), "never on dry ground")
	assert_eq(float(s["rain_mist"]["sky"]["tide_wet"]), 1.0, "the bow shows without a thick deck")
	var sh: Dictionary = SkyDirector.load_planet_sky("tidewell")["shader"]
	assert_eq(float(sh["tide_bow"]), 0.0, "no rainbow over a dirty planet")
	assert_gt(float(sh["tide_bow_clean"]), 0.5)


func test_the_beautiful_spells_are_the_healed_planets() -> void:
	var s := _spells()
	for id: String in ["silver_haze", "sea_glow"]:
		assert_eq(PlanetWeather.weight_of(s[id], 0.0), 0.0, id)
		assert_gt(PlanetWeather.weight_of(s[id], 1.0), 0.0, id)
	assert_lt(PlanetWeather.weight_of(s["sea_fog"], 1.0), PlanetWeather.weight_of(s["sea_fog"], 0.0))


func _rain(id: String) -> Rainfall:
	var world := Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky(id)
	var r := Rainfall.attach(world, sky)
	r.set_process(false)
	return r


func test_tidewells_rain_is_softer_and_the_others_keep_theirs() -> void:
	var here := _rain("tidewell")
	var there := _rain("verdance")
	assert_lt(here.drops.initial_velocity_max, there.drops.initial_velocity_max)
	assert_almost_eq(there.drops.initial_velocity_max, Rainfall.FALL_MPS * 1.1, 0.001)
	assert_eq(there._tint, Color.WHITE)
	assert_eq(there._soft, 1.0)
	assert_almost_eq(here.drops.lifetime * here.drops.initial_velocity_max, there.drops.lifetime * there.drops.initial_velocity_max, 0.01, "the drops still reach the ground")


func test_the_steam_comes_soon_after_the_rain() -> void:
	var flags := GameState.flags
	GameState.flags = flags.duplicate(true)
	var was := PlanetCfg.current
	PlanetCfg.current = "tidewell"
	var r := _rain("tidewell")
	var world := r.get_parent()
	var sky := r.sky
	sky.haze = 0.15
	sky.daylight = 1.0
	sky.time_of_day = 0.5
	var came: int = 0
	for n: int in 10:
		var w := PlanetWeather.attach(world, sky)
		w.set_process(false)
		w._held_clean = 1.0
		w.clean = 1.0
		w.spell = ""
		w.left = 40.0
		sky.clouds = 0.8
		for i: int in 150:
			r._process(1.0)
			w.turn(1.0)
		assert_gt(r.wet, 0.9)
		for i: int in 100:  # the deck thins as in play (SkyDirector: 0.004 a second)
			sky.clouds = move_toward(sky.clouds, 0.4, 0.004)
			r._process(1.0)
			w.turn(1.0)
			if w.spell != "":
				break
		came += 1 if w.spell == "rain_mist" else 0
		world.remove_child(w)
		w.free()
	assert_gt(came, 4, "steam after most showers")
	PlanetCfg.current = was
	GameState.flags = flags


func test_the_haze_waits_for_a_low_sun() -> void:
	var flags := GameState.flags
	GameState.flags = flags.duplicate(true)
	var world := Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.player_fn = func() -> Vector3: return Vector3(0, 1000, 0)
	sky.sun = DirectionalLight3D.new()
	sky.add_child(sky.sun)
	var w := PlanetWeather.new()
	world.add_child(w)
	w.set_process(false)
	w.sky = sky
	var haze: Dictionary = _spells()["silver_haze"]
	for deg: float in [3.0, 10.0]:
		sky.sun.global_basis = SkyDirector._toward_dir(Vector3(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)), 0.0))
		assert_true(w._hour_fits(haze, 0.0, 0.0), "%d degrees up" % deg)
	for deg: float in [-12.0, 27.0]:
		sky.sun.global_basis = SkyDirector._toward_dir(Vector3(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)), 0.0))
		assert_false(w._hour_fits(haze, 0.0, 0.0), "%d degrees up" % deg)
	GameState.flags = flags
