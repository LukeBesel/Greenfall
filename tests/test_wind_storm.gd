extends GutTest
## Ochre's storm: announced, a few minutes long, with real calm after it, and a push that only bends a walk.

class NoRaces extends Races:
	func _ready() -> void:
		set_process(false)


var _flags: Dictionary
var world: Node3D
var w: PlanetWeather
var _was_away: bool


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_flags = GameState.flags
	GameState.flags = _flags.duplicate(true)
	GameState.flags.erase("weather_ochre")
	GameState.flags.erase("wind_line")
	PlanetCfg.current = "ochre"
	world = Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky("ochre")
	sky.eye_fn = func() -> Vector3: return Vector3(1000, 0, 0)
	sky.player_fn = func() -> Vector3: return Vector3(997, 0, 0)
	sky.time_of_day = 0.5
	sky.daylight = 1.0
	w = PlanetWeather.attach(world, sky)
	w.set_process(false)
	w.get_node("Extra").set_process(false)
	w._rng.seed = 7


func after_each() -> void:
	InputGuard.away = _was_away
	GameState.flags = _flags
	PlanetCfg.current = ""


func test_it_lasts_a_few_minutes_and_then_there_is_calm() -> void:
	var seen := {"warned": -1.0, "from": -1.0, "to": -INF, "n": 0, "blown": 0.0}
	var t: float = 0.0
	w.storm_coming.connect(func(_id: String) -> void: seen.warned = 0.0)
	for i: int in 6 * 3600 * 2:
		t += 0.5
		var was: bool = w.is_storm()
		if float(seen.warned) >= 0.0 and not was:
			seen.warned = float(seen.warned) + 0.5
		w.turn(0.5)
		if w.is_storm() and not was:
			assert_between(float(seen.warned), PlanetWeather.WARN_S - 1.0, PlanetWeather.WARN_S + 1.0, "it was announced")
			assert_gt(t - float(seen.to), 240.0, "calm between two storms")
			seen.from = t
			seen.n += 1
			seen.warned = -1.0
		elif was and not w.is_storm():
			assert_between(t - float(seen.from), 60.0, 200.0, "a few minutes")
			seen.to = t
		if w.is_storm():
			seen.blown += 0.5
	assert_gt(int(seen.n), 10, "but it does come back")
	assert_lt(float(seen.blown) / t, 0.35, "most of the time the air is calm")


func test_the_dust_in_the_sky_comes_and_goes_with_it() -> void:
	w.hold("sand_drift", 0.0)
	w._process(0.1)
	assert_almost_eq(w.sky.spell_storm, 0.5, 0.01)
	w.hold("sand_drift", 1.0)
	w._process(0.1)
	assert_almost_eq(w.sky.spell_storm, 0.0, 0.001, "a healed planet has no dust left")
	w.hold("-")
	w._process(0.1)
	assert_eq(w.sky.spell_storm, 0.0)
	assert_eq(float(w.sky.planet_sky["weather"].get("storm_chance", 0.0)), 0.0, "no second storm on a clock of its own")


func test_no_storm_during_a_race() -> void:
	var races := NoRaces.new()
	races.name = "Races"
	world.add_child(races)
	races.run = {"id": "x"}
	w.left = 0.0
	w.coming = "sand_drift"
	w.turn(0.5)
	assert_eq(w.spell + w.coming, "", "an announced one is called off")
	w.spell = "sand_drift"
	w.left = 100.0
	w.strength = 1.0
	w.turn(0.5)
	w.turn(0.5)
	assert_lt(w.strength, 1.0, "one that blows dies down")
	races.run = {}


func test_against_the_wind_is_slower_and_with_it_a_little_faster() -> void:
	var blow := Vector3.RIGHT
	assert_almost_eq(WindStorm.bend(Vector3.LEFT, blow, 1.0), Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_almost_eq(WindStorm.bend(Vector3.RIGHT, blow, 1.0), Vector3.RIGHT * WindStorm.WITH_IT, Vector3.ONE * 0.001)
	assert_almost_eq(WindStorm.bend(Vector3.FORWARD, blow, 1.0), Vector3.RIGHT * WindStorm.ACROSS, Vector3.ONE * 0.001)
	assert_eq(WindStorm.bend(Vector3.RIGHT, blow, 1.0, true), Vector3.ZERO, "never past the trash he scoops")
	assert_almost_eq(WindStorm.bend(Vector3.LEFT, blow, 1.0, true), Vector3.RIGHT, Vector3.ONE * 0.001)


func test_juno_says_another_line_each_time_once_he_works() -> void:
	var storm := w.get_node("WindStorm") as WindStorm
	GameState.flags["glim_repaired"] = false
	storm._on_coming("sand_drift")
	assert_false(GameState.flags.has("wind_line"), "he lies broken in the pod")
	GameState.flags["glim_repaired"] = true
	var ks: Array = []
	for i: int in storm.juno().size() + 1:
		storm._on_coming("sand_drift")
		ks.append(GameState.flags["wind_line"])
	assert_eq(ks, [0, 1, 2, 3, 4, 0])


func test_the_race_storm_never_meets_the_planets_own() -> void:
	for blowing: bool in [false, true]:
		w.spell = "sand_drift" if blowing else ""
		w.strength = 1.0 if blowing else 0.0
		w.coming = "" if blowing else "sand_drift"
		w.left = 60.0 if blowing else 5.0
		w.calm = 0.0
		w.lend("race_storm")
		assert_eq([w.spell, w.coming], ["race_storm", ""], "its warning goes too")
		for i: int in 120:
			w.turn(0.5)
			assert_false(w.is_storm(), "so nothing pushes")
		w.lend("")
		for i: int in 400:
			w.turn(0.5)
			assert_false(w.is_storm() or w.coming != "", "calm air after the race")


class Survey extends Node3D:
	var orbit: Node
	var map_open := false

	func any_screen_open() -> bool:
		return map_open


func test_the_wind_warning_gets_its_seconds_in_view() -> void:
	var view := Survey.new()
	add_child_autofree(view)
	view.orbit = view
	w._world = view
	GameState.flags["glim_repaired"] = true
	w._spells = {"sand_drift": w._spells["sand_drift"]}
	w.left = 0.0
	var heard: Array[String] = []
	w.storm_coming.connect(func(id: String) -> void: heard.append(id))
	w.turn(0.0)  # paused at the end of a rest
	assert_true(heard.is_empty())
	var film := Node.new()
	view.add_child(film)
	film.add_to_group(StoryScene.FILMS)
	w.turn(20.0)
	assert_true(heard.is_empty(), "no call from Juno under the picture")
	assert_eq(w.coming, "")
	assert_false(GameState.flags.has("wind_line"))
	film.free()
	w.turn(0.5)
	assert_eq(heard, ["sand_drift"])
	w.turn(3.0)
	view.map_open = true
	w.turn(PlanetWeather.WARN_S + 1.0)
	assert_eq(w.coming, "sand_drift")
	assert_eq(w.left, PlanetWeather.WARN_S - 3.0)
	assert_false(w.is_storm())
	view.map_open = false
	w.turn(PlanetWeather.WARN_S - 3.0)
	assert_true(w.is_storm())
	assert_eq(heard.size(), 1, "Juno doesn't repeat himself")
	assert_eq(GameState.flags.get("wind_line", -1), 0)
	var before := w.left
	view.map_open = true
	w.turn(1.0)
	assert_eq(w.left, before - 1.0, "a storm already here goes on")


func test_a_warning_needs_focus_and_a_frozen_sky_does_not_spend_the_sign() -> void:
	GameState.flags["glim_repaired"] = true
	w._spells = {"sand_drift": w._spells["sand_drift"]}
	w.left = 0.0
	var wind := w.get_node("WindStorm") as WindStorm
	InputGuard.away = true
	w.turn(1.0)
	assert_eq(w.coming, "")
	assert_false(GameState.flags.has("wind_line"))
	InputGuard.away = false
	w.turn(0.5)
	wind._process(0.5)
	assert_eq(w.coming, "sand_drift")
	InputGuard.away = true
	w.turn(PlanetWeather.WARN_S + 1.0)
	assert_eq(w.left, PlanetWeather.WARN_S)
	InputGuard.away = false
	w.turn(PlanetWeather.WARN_S)
	assert_true(w.is_storm())
	w.sky.weather_frozen = true
	wind._process(20.0)
	assert_eq(wind._sign_t, WindStorm.SIGN_STAYS_S)
	w.sky.weather_frozen = false
	InputGuard.away = true
	var before := w.left
	w.turn(1.0)
	wind._process(1.0)
	assert_eq(w.left, before - 1.0, "the storm itself goes on")
	assert_eq(wind._sign_t, WindStorm.SIGN_STAYS_S)
	InputGuard.away = false
	wind._process(1.0)
	assert_eq(wind._sign_t, WindStorm.SIGN_STAYS_S - 1.0)
