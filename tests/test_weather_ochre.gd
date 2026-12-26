extends "res://addons/gut/test.gd"
## Ochre's weather: dry whatever the clouds do, never too thick, and one rain in the whole game
## (planet/weather/ochre_first_rain.gd).

const FirstRain := preload("res://planet/weather/ochre_first_rain.gd")
const FLAG := "ochre_first_rain"

var _flags: Dictionary
var world: World
var w: PlanetWeather
var rain: Rainfall
var one: Node


class Events extends WorldEvents:
	var paused: bool = false

	func _ready() -> void:
		set_process(false)

	func _process(_delta: float) -> void:
		pass

	func _paused() -> bool:
		return paused


class World extends Node3D:
	var events: WorldEvents


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = _flags.duplicate(true)
	GameState.flags.erase(FLAG)
	GameState.flags.erase("weather_ochre")
	GameState.flags["events"] = {"next_in": 400.0, "recent": [], "done": {}}
	PlanetCfg.current = "ochre"
	_start()


func after_each() -> void:
	GameState.flags = _flags
	PlanetCfg.current = ""


## A new session on whatever the flags say.
func _start() -> void:
	world = World.new()
	add_child_autofree(world)
	world.events = Events.new()
	world.add_child(world.events)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky("ochre")
	sky.eye_fn = func() -> Vector3: return Vector3(1000, 0, 0)
	sky.player_fn = func() -> Vector3: return Vector3(997, 0, 0)
	sky.clarity = 0.95
	sky.haze = 0.15
	sky.clouds = 0.3
	sky.time_of_day = 0.5
	sky.daylight = 1.0
	rain = Rainfall.attach(world, sky)
	rain.set_process(false)
	w = PlanetWeather.attach(world, sky)
	w.set_process(false)
	one = w.get_node("Extra")
	one.set_process(false)
	if w.spell == "":
		w.left = 900.0  # a long rest: only the first rain may come


## The order of the real game: Rainfall, PlanetWeather, then its extra.
func _play(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds * 4.0):
		rain._process(0.25)
		w._process(0.25)
		one._process(0.25)
		if each.is_valid():
			each.call()


func test_the_clouds_alone_never_bring_rain() -> void:
	var wx: Dictionary = SkyDirector.load_planet_sky("ochre")["weather"]
	for i: int in 11:
		var k: float = i / 10.0
		var top: float = lerpf(float(wx["cloud_max"]), float(wx["cloud_max_clean"]), k)
		for haze: float in [0.0, 0.15, 0.5, 1.0]:
			var cover: float = top + (haze - 0.5) * 0.1  # SkyDirector._process_sphere
			assert_eq(Rainfall.wanted(cover, haze), 0.0)
			assert_eq(Rainfall.wanted(top + 0.05, 0.0), 0.0, "the most bias in the clearest air")


func test_the_real_weather_clock_stays_dry() -> void:
	w.sky.frozen = true
	for clean: float in [0.0, 1.0]:
		w.sky.clarity = clean
		w.sky._clarity_seen = true
		w.sky.clean_fn = func() -> float: return clean
		w.sky.planet_sky["weather"]["cloud_min"] = w.sky.planet_sky["weather"]["cloud_max"]
		w.sky.planet_sky["weather"]["cloud_min_clean"] = w.sky.planet_sky["weather"]["cloud_max_clean"]
		w.sky._weather_t = 0.0
		w.sky._process_sphere(100.0)
		assert_gt(w.sky.clouds, 0.3)
		rain._process(60.0)
		assert_eq(rain.amount, 0.0)


func test_a_dust_storm_and_sand_do_not_pile_up() -> void:
	var sh := ShaderMaterial.new()
	sh.shader = load("res://planet/orbit/orbit_sky.gdshader")
	var sun: DirectionalLight3D = autofree(DirectionalLight3D.new())
	w.clean = 0.0
	w.spell = "sand_drift"
	w.strength = 1.0
	var env := Environment.new()
	env.fog_density = 0.001
	w.color_air(env, sun, sh)
	assert_gt(env.fog_density, 0.0015, "sand by itself thickens the distance")
	w.sky.spell_storm = float(w.says("storm")["dust"])
	env.fog_density = 0.001
	w.color_air(env, sun, sh)
	assert_lt(env.fog_density, 0.00115, "in a storm it adds next to nothing")


func test_it_rains_once_for_about_a_minute_and_a_half() -> void:
	var seen := {"rain": 0.0, "peak": 0.0, "jump": 0.0, "last": 0.0, "mist": false}
	var watch := func() -> void:
		if rain.amount > 0.05:
			seen.rain += 0.25
		seen.peak = maxf(seen.peak, rain.amount)
		seen.jump = maxf(seen.jump, absf(rain.amount - float(seen.last)))
		seen.last = rain.amount
		seen.mist = seen.mist or (w.spell == "rain_scent" and w.level() > 0.9)
	_play(60.0, watch)
	assert_eq(w.spell, "first_rain")
	assert_gt(rain.amount, 0.3)
	assert_gt(rain.wet, 0.0, "the ground gets wet")
	_play(300.0, watch)
	assert_between(float(seen.rain), 80.0, 115.0)
	assert_between(float(seen.peak), 0.4, 0.7, "soft")
	assert_lt(float(seen.jump), 0.05, "nothing sudden")
	assert_true(seen.mist, "then the mist that smells of rain")
	assert_eq(w.spell, "")
	assert_eq(float(GameState.flags[FLAG]), 0.0)
	seen.rain = 0.0
	w.left = 9000.0
	_play(900.0, watch)
	assert_eq(float(seen.rain), 0.0, "never again")
	_start()
	_play(300.0, watch)
	assert_eq(float(seen.rain), 0.0, "nor after a Continue")


func test_it_waits_for_its_moment() -> void:
	var sky := w.sky
	var dry := func(why: String) -> void:
		_play(60.0)
		assert_false(GameState.flags.has(FLAG), why)
		assert_eq(rain.amount, 0.0, why)
	sky.clarity = 0.8
	dry.call("not clean enough")
	sky.clarity = 0.95
	sky.daylight = 0.0
	sky.time_of_day = 0.0
	dry.call("at night")
	sky.daylight = 1.0
	sky.time_of_day = 0.5
	GameState.flags["events"]["next_in"] = 20.0
	dry.call("an event is due")
	GameState.flags["events"]["next_in"] = 100.0
	dry.call("an event would fall into it")
	GameState.flags["events"]["next_in"] = 400.0
	world.events.active = {"id": "wildlife_visit"}
	dry.call("an event is on")
	world.events.active = {}
	(world.events as Events).paused = true
	dry.call("a menu or a film")
	(world.events as Events).paused = false
	sky.fog_scale = 0.27
	dry.call("on the map")
	sky.fog_scale = 1.0
	sky.weather_grace = 100.0
	dry.call("just landed")
	sky.weather_grace = 0.0
	w.hold("-")
	dry.call("held for a render")
	w._held = -1.0
	_play(60.0)
	assert_true(GameState.flags.has(FLAG), "now")


func test_a_quit_in_the_middle_picks_it_up_and_never_restarts_it() -> void:
	for at: float in [32.0, 80.0, 128.0, 200.0]:
		GameState.flags.erase(FLAG)
		GameState.flags.erase("weather_ochre")
		_start()
		_play(at)
		var left: float = float(GameState.flags[FLAG])
		assert_between(left, 1.0, 239.0)
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # the save file
		_start()
		assert_eq(rain.amount, 0.0)
		var wettest: Array[float] = [0.0]
		_play(20.0, func() -> void: wettest[0] = maxf(wettest[0], rain.amount))
		assert_almost_eq(float(GameState.flags[FLAG]), left - 20.0, 1.0, "from %d s" % int(at))
		if left > 170.0:
			assert_gt(wettest[0], 0.3, "it rains on")
		elif left <= 150.0:
			assert_eq(wettest[0], 0.0, "the rain itself was over")
		_play(400.0)
		assert_eq(float(GameState.flags[FLAG]), 0.0)
		assert_eq(rain.amount, 0.0)
		assert_ne(w.spell, "first_rain")


func test_a_landing_or_a_night_in_the_middle_only_holds_it() -> void:
	_play(60.0)
	var left: float = float(GameState.flags[FLAG])
	w.sky.weather_grace = 100.0
	_play(20.0)
	assert_eq(rain.amount, 0.0)
	assert_eq(float(GameState.flags[FLAG]), left)
	w.sky.weather_grace = 0.0
	w.sky.daylight = 0.0
	_play(60.0)
	assert_eq(rain.amount, 0.0, "no rain by night")
	assert_eq(w.spell, "")
	assert_eq(float(GameState.flags[FLAG]), left)
	w.sky.daylight = 1.0
	w.left = 900.0
	_play(30.0)
	assert_gt(rain.amount, 0.3, "and on it goes in the morning")


func test_the_rain_is_never_picked_like_other_weather() -> void:
	var checked: Array[String] = []
	for s: Dictionary in w.cfg["spells"]:
		if s["id"] in ["first_rain", "rain_scent"]:
			checked.append(s["id"])
			for k: float in [0.0, 0.5, 1.0]:
				assert_eq(PlanetWeather.weight_of(s, k), 0.0)
	assert_has(checked, "first_rain")
	assert_has(checked, "rain_scent")


func test_the_healed_planet_has_weather_of_its_own() -> void:
	var s: Dictionary = w._spells["star_dust"]
	assert_eq(PlanetWeather.weight_of(s, 0.0), 0.0)
	assert_gt(PlanetWeather.weight_of(s, 1.0), 0.0)
