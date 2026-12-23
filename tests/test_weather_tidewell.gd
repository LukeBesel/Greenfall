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
