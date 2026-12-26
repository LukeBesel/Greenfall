extends GutTest
## The rate belongs to the existing welcome, including a first visit with no signal.

class Landing extends Node:
	var wren: Wren
	var orbit: SliceOrbit
	var objectives: Objectives
	var doc_view: Node


var _keep: Array


func before_each() -> void:
	_keep = [CradleMode.profile, CradleMode.persist, CradleMode.unsaved, GameState.flags,
		GameState.stats, TranslationServer.get_locale(), Subtitles.current, Subtitles.film_holds_toasts,
		Subtitles.race_holds, DevHooks.args, PlanetCfg.current]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	TranslationServer.set_locale("en")
	Subtitles.current = null
	Subtitles.film_holds_toasts = false
	Subtitles.race_holds = false
	DevHooks.args = {}


func after_each() -> void:
	CradleMode.profile = _keep[0]
	CradleMode.persist = _keep[1]
	CradleMode.unsaved = _keep[2]
	GameState.flags = _keep[3]
	GameState.stats = _keep[4]
	TranslationServer.set_locale(_keep[5])
	Subtitles.current = _keep[6]
	Subtitles.film_holds_toasts = _keep[7]
	Subtitles.race_holds = _keep[8]
	DevHooks.args = _keep[9]
	PlanetCfg.current = _keep[10]


func _visit(heard: Array[String]) -> HomewardDirector:
	var yard: Landing = autofree(Landing.new())
	yard.wren = add_child_autofree(Wren.new())
	yard.wren.set_process(false)
	yard.wren.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
	var director: HomewardDirector = autofree(HomewardDirector.new())
	director.world = yard
	return director


func _listen(director: HomewardDirector) -> void:
	var radio := director.world.get("wren") as Wren
	for i: int in radio.queued():
		radio._process(60.0)
	assert_eq(radio.queued(), 0)


func test_one_rate_per_late_planet_even_with_delayed_signal_and_a_return() -> void:
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var k := Homeward.planet_index(pid)
		if k > 0:
			Homeward.make_planet_world(k, k)
		CradleMode.profile["current"] = k
		PlanetCfg.current = pid
		GameState.flags = {}
		var heard: Array[String] = []
		var first := _visit(heard)
		if k > 0:
			first._arrival_beat(k)
			_listen(first)
			assert_true(heard.is_empty(), pid + " waits for the tower")
		GameState.flags["signal_tower"] = 1
		first._arrival_beat(k)
		first.signal_up()
		_listen(first)
		var welcome := StoryArc._lines(k, "arrive")
		if pid in ["tidewell", "rime", "anvil"]:
			var rate := float(Hub.far_cfg(k)["own_bale"])
			welcome.append("Scrap is worth less here, Lumi, so your bales start at %d%% of the usual price before bonuses." % roundi(100.0 * rate))
		assert_eq(heard, welcome, pid + " keeps the original welcome in order")
		assert_true(Homeward.beat_done(pid + "_arc_arrive"))
		# New radio and director, same saved profile.
		CradleMode.profile = CradleMode.profile.duplicate(true)
		var back := _visit(heard)
		back._arrival_beat(k)
		back.signal_up()
		_listen(back)
		assert_eq(heard, welcome, pid + " does not repeat the rate")


func test_wording_follows_the_rate_without_moving_it_or_changing_another_world() -> void:
	var k := Homeward.planet_index("rime")
	Homeward.make_planet_world(k, 1)
	CradleMode.profile["current"] = 1
	DevHooks.args["own-bale"] = "0.42"
	assert_string_contains(str(StoryArc.arrive_lines(k).back()), "42%")
	assert_eq(StoryArc.arrive_lines(0), StoryArc._lines(0, "arrive"))
	DevHooks.args["own-bale"] = "1.0"
	assert_eq(StoryArc.arrive_lines(k), StoryArc._lines(k, "arrive"))
