extends "res://addons/gut/test.gd"
## Verdance's own weather (data/weather/verdance.json): the guided start stays clear, and the
## rough air gives way to seeds, petals and mist.

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = _flags.duplicate(true)
	GameState.stats = _stats.duplicate(true)
	GameState.flags.erase("weather_verdance")


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	PlanetCfg.current = ""


func _weather() -> PlanetWeather:
	PlanetCfg.current = "verdance"
	var world := Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky("verdance")
	sky.time_of_day = 0.5
	sky.daylight = 1.0
	var w := PlanetWeather.attach(world, sky)
	w.set_process(false)
	return w


func _spell(w: PlanetWeather, id: String) -> Dictionary:
	return w._spells[id]


func test_nothing_comes_before_the_first_clean_hex() -> void:
	GameState.stats["hexes_cleaned"] = 0
	var w := _weather()
	assert_gte(w.left, 240.0, "the first minutes are clear")
	for i: int in 200:
		w.turn(10.0)
		assert_eq(w.spell, "")
	GameState.stats["hexes_cleaned"] = 1
	for i: int in 10:
		w.turn(10.0)
	assert_ne(w.spell, "", "after the first hex it may come")


func test_the_opening_film_holds_the_clock() -> void:
	GameState.stats["hexes_cleaned"] = 5
	var w := _weather()
	var before: float = w.left
	w.sky.weather_grace = 60.0  # the director sets this again each frame while the film runs
	for i: int in 100:
		w.turn(10.0)
	assert_eq(w.left, before)
	assert_eq(w.level(), 0.0)


func test_dust_leaves_and_seeds_come_as_the_planet_heals() -> void:
	var w := _weather()
	assert_gt(PlanetWeather.weight_of(_spell(w, "dust_wind"), 0.0), 0.0)
	assert_eq(PlanetWeather.weight_of(_spell(w, "dust_wind"), 1.0), 0.0)
	for id: String in ["seed_drift", "night_mist"]:
		assert_eq(PlanetWeather.weight_of(_spell(w, id), 0.0), 0.0, id)
		assert_gt(PlanetWeather.weight_of(_spell(w, id), 1.0), 0.0, id)


func test_every_hour_of_a_healed_day_has_a_spell() -> void:
	GameState.stats["hexes_cleaned"] = 50
	for hour: Array in [[0.5, 1.0], [0.25, 0.5], [0.75, 0.5], [0.0, 0.0]]:
		var w := _weather()
		w.clean = 0.9
		w.sky.time_of_day = hour[0]
		w.sky.daylight = hour[1]
		assert_ne(w._pick(), "", "at %s" % hour[0])


## PlanetWeather wraps the walked way at 7200 m: a box that doesn't divide it would make every piece
## jump there, and at the start whenever Lumi walks west or north of it.
func test_boxes_fit_the_wrapped_way() -> void:
	var layers: Dictionary = PlanetWeather.load_cfg("verdance")["layers"]
	for id: String in layers:
		var c: Dictionary = layers[id]
		var turns: float = 7200.0 / (2.0 * float(c["box"][0]))
		assert_almost_eq(turns, roundf(turns), 0.0001, id + " x")
		assert_eq(c["box"][0], c["box"][2], id)
		if str(c["kind"]) == "drift":
			turns = 7200.0 / (2.0 * float(c["box"][1]))
			assert_almost_eq(turns, roundf(turns), 0.001, id + " y")


func test_the_mist_has_as_many_sheets_as_its_shader_expects() -> void:
	var code: String = FileAccess.get_file_as_string("res://art/shaders/weather_verdance_mist.gdshader")
	assert_string_contains(code, "SHEETS = 8.0")
	var layers: Dictionary = PlanetWeather.load_cfg("verdance")["layers"]
	for id: String in layers:
		if str(layers[id].get("shader", "")).ends_with("mist.gdshader"):
			assert_eq(int(layers[id]["count"]), 8, id)
