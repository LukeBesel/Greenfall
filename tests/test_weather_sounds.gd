extends GutTest
## The planets' weather heard (audio/weather_sounds.gd): one loop for the spell in the air and one
## for a shower, in and out over seconds, silent at rest, in space and on the map. The weather is a
## fake with the fields the real one has (planet/weather/planet_weather.gd), so this runs without it.


class FakeWeather:
	extends Node
	var spell: String = ""
	var strength: float = 0.0
	func level() -> float:
		return strength if spell != "" else 0.0


class FakeSky:
	extends Node
	var rain: float = 0.0
	var snow: float = 0.0
	var fog_scale: float = 1.0
	var space_fn: Callable


class FakeWorld:
	extends Node
	var sky_director: Node


class FakeBed:
	extends Node
	var cfg: Dictionary = {"enabled": true}


const LOOPS: Array[String] = ["dust_wind", "ground_mist", "seed_drift", "fireflies", "sand_drift", "gold_dust",
	"heat_still", "star_dust", "sea_fog", "rain_mist", "sea_breeze", "sea_glow", "ice_fog", "blowing_snow",
	"diamond_dust", "aurora_night", "ash_fall", "steam", "warm_embers", "clean_wind", "rain_soft", "rain_sea",
	"rain_iron", "snow_soft"]

var _world: FakeWorld
var _weather: FakeWeather
var _sky: FakeSky


func before_each() -> void:
	get_tree().paused = false
	await wait_process_frames(2)  # a pause another test left is let go by Audio a frame later


func _start(planet: String, with_weather: bool = true) -> WeatherSounds:
	_world = FakeWorld.new()
	add_child_autofree(_world)
	_sky = FakeSky.new()
	_world.add_child(_sky)
	_world.sky_director = _sky
	if with_weather:
		_weather = FakeWeather.new()
		_weather.name = "PlanetWeather"
		_world.add_child(_weather)
	var ws := WeatherSounds.new()
	_world.add_child(ws)
	ws.setup(_world, planet)
	ws.set_process(false)
	return ws


func _run(ws: WeatherSounds, seconds: float) -> void:
	for i: int in int(seconds / 0.25):
		ws.step(0.25, ws.wanted())


func _players(ws: WeatherSounds) -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in ws.get_children():
		if n is AudioStreamPlayer:
			out.append(n)
	return out


func test_every_weather_has_a_loop_of_its_own() -> void:
	var files: Dictionary = {}
	for id: String in LOOPS:
		assert_true(AreaSounds.is_loop("weather_" + id), id)
		var takes: Array = Audio.streams_of("weather_" + id)
		assert_eq(takes.size(), 1, id)
		if takes.size() == 1:
			files[(takes[0] as AudioStream).resource_path] = id
	assert_eq(files.size(), LOOPS.size(), "no two share a file")
	assert_eq(Audio.streams_of("weather_gust").size(), 4)
	for id: String in WeatherSounds.WINDY:
		assert_has(LOOPS, id, "a name in the code has its loop")
	for planet: String in WeatherSounds.RAIN:
		assert_has(LOOPS, str(WeatherSounds.RAIN[planet]), planet)
	assert_has(LOOPS, WeatherSounds.SNOW)


func test_the_gain_only_grows_and_has_no_jump() -> void:
	assert_eq(WeatherSounds.gain(0.0), 0.0)
	assert_almost_eq(WeatherSounds.gain(1.0), 1.0, 0.001)
	var prev: float = 0.0
	for i: int in range(1, 21):
		var g: float = WeatherSounds.gain(i / 20.0)
		assert_gte(g, prev)
		assert_lt(g - prev, 0.3)
		prev = g


func test_a_spell_comes_in_slowly_and_leaves_its_player_stopped() -> void:
	var ws := _start("ochre")
	_run(ws, 2.0)
	assert_eq(ws.heard(), [] as Array[String], "the air rests")
	_weather.spell = "sand_drift"
	_weather.strength = 1.0
	_run(ws, 1.0)
	assert_eq(ws.heard(), ["weather_sand_drift"] as Array[String])
	assert_lt(float(ws._voices[0]["cur"]), 0.3, "eased, never a switch")
	_run(ws, WeatherSounds.FADE_S + 1.0)
	assert_almost_eq(float(ws._voices[0]["cur"]), 1.0, 0.001)
	assert_eq((_players(ws)[0] as AudioStreamPlayer).bus, &"Ambience", "the slider for wind and animals sets it")
	_weather.spell = ""
	_run(ws, WeatherSounds.FADE_S + 1.0)
	assert_eq(ws.heard(), [] as Array[String])
	for p: AudioStreamPlayer in _players(ws):
		assert_false(p.playing)
		assert_null(p.stream, "a silent player lets go of its loop")


func test_one_spell_fades_into_the_next_on_two_players() -> void:
	var ws := _start("tidewell")
	_weather.spell = "sea_fog"
	_weather.strength = 1.0
	_run(ws, WeatherSounds.FADE_S + 1.0)
	_weather.spell = "sea_breeze"
	_run(ws, 1.0)
	assert_eq(ws.heard().size(), 2, "one leaves while the other comes")
	_weather.spell = "sea_glow"  # both players are busy: it waits for a free one
	_run(ws, 0.5)
	assert_eq(ws.heard().size(), 2)
	_run(ws, WeatherSounds.FADE_S * 3.0)
	assert_eq(ws.heard(), ["weather_sea_glow"] as Array[String])
	assert_eq(_players(ws).size(), 2, "never more than two")


func test_a_shower_has_the_planets_own_rain_and_the_made_one_keeps_still() -> void:
	for planet: String in WeatherSounds.RAIN:
		var ws := _start(planet)
		var bed := FakeBed.new()
		bed.name = "RainBed"
		_world.add_child(bed)
		_sky.rain = 0.8
		_run(ws, WeatherSounds.FADE_S + 1.0)
		assert_eq(ws.heard(), ["weather_" + str(WeatherSounds.RAIN[planet])] as Array[String], planet)
		assert_false(bool(bed.cfg["enabled"]), "it does not rain twice on " + planet)


func test_verdance_keeps_its_rain_bed() -> void:
	var ws := _start("verdance")
	var bed := FakeBed.new()
	bed.name = "RainBed"
	_world.add_child(bed)
	_sky.rain = 1.0
	_run(ws, WeatherSounds.FADE_S + 1.0)
	assert_eq(ws.heard(), [] as Array[String])
	assert_true(bool(bed.cfg["enabled"]))


func test_snow_is_heard_beside_a_spell() -> void:
	var ws := _start("rime")
	_sky.snow = 0.7
	_weather.spell = "ice_fog"
	_weather.strength = 0.6
	_run(ws, WeatherSounds.FADE_S + 1.0)
	var heard: Array[String] = ws.heard()
	heard.sort()
	assert_eq(heard, ["weather_ice_fog", "weather_snow_soft"] as Array[String])


func test_silent_in_space_and_on_the_map() -> void:
	var ws := _start("ochre")
	_weather.spell = "dust_wind"
	_weather.strength = 1.0
	_sky.rain = 1.0
	assert_eq(ws.wanted().size(), 2)
	_sky.fog_scale = 0.4
	assert_eq(ws.wanted(), {})
	_sky.fog_scale = 1.0
	_sky.space_fn = func() -> bool: return true
	assert_eq(ws.wanted(), {})


func test_an_unknown_spell_and_a_world_without_weather_are_silent() -> void:
	var ws := _start("ochre")
	_weather.spell = "no_such_weather"
	_weather.strength = 1.0
	assert_eq(ws.wanted(), {})
	ws = _start("ochre", false)
	assert_eq(ws.wanted(), {})
	_run(ws, 1.0)
	assert_eq(ws.heard(), [] as Array[String])


func test_a_pause_holds_it_where_it_is() -> void:
	var ws := _start("ochre")
	_weather.spell = "gold_dust"
	_weather.strength = 1.0
	_run(ws, 2.0)
	var was: float = float(ws._voices[0]["cur"])
	Audio.hold_world("test_weather", true)
	for i: int in 20:
		ws._process(0.25)
	assert_eq(float(ws._voices[0]["cur"]), was, "no fade while the world is held")
	assert_true((_players(ws)[0] as AudioStreamPlayer).stream_paused)
	Audio.hold_world("test_weather", false)
	assert_false((_players(ws)[0] as AudioStreamPlayer).stream_paused)
	ws._process(0.25)
	assert_gt(float(ws._voices[0]["cur"]), was)


func test_a_spell_without_a_loop_of_its_own_borrows_one() -> void:
	for spell: String in WeatherSounds.SAME_AS:
		var loop: String = WeatherSounds.SAME_AS[spell]
		assert_has(LOOPS, loop, spell)
		assert_false(Audio.has_sound("weather_" + spell), spell + " has its own now: drop it from SAME_AS")
	var ws := _start("anvil")
	_weather.spell = "clear_wind"
	_weather.strength = 1.0
	assert_eq(ws.wanted(), {"weather_clean_wind": 1.0})
