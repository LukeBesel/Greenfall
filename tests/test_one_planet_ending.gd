extends GutTest
## [end] The game ends on Verdance (owner, 8 Dec: one planet). While the next planet is closed
## (data/homeward.json "open": false; Homeward.ends_here) the six stations do not open a way onward:
## no exit beat, no system map, no drive, no tech cap from a closed planet, and the Cradle finale is
## the real one (story/bloom_finale.gd), followed by one end card. With the planets opened
## (--open-planets) the old campaign holds. The walk with real input: tools/walk_travel.gd.

const BANNED: Array[String] = ["to be continued", "ochre", "tidewell", "future update", "update", "fuel", "power", "planets", "worlds",
	"seed ark", "planting", "drive", "star map"]
const LOCALES: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]

var _keep: Array
var _profile: Dictionary
var _toasts: Array[String] = []


class StubWorld extends Node:
	var launching: bool = false


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	_toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	Homeward.hud_override = -1.0
	DevHooks.args.erase("close-planets")
	EventBus.toast.disconnect(_on_toast)
	DevHooks.args.erase("open-planets")
	get_tree().paused = false
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]


func _on_toast(t: String, _kind: String) -> void:
	_toasts.append(t)


## Six stations awake (data/homeward.json planets[0].leave), as the pure tests make them.
func _six_awake() -> void:
	for k: int in range(1, 7):
		GameState.districts[k] = {"hub_level": 2}


func _open_planets() -> void:
	DevHooks.args["open-planets"] = true


func _director() -> HomewardDirector:
	var w := StubWorld.new()
	add_child_autofree(w)
	var d := HomewardDirector.new()
	d.world = w
	w.add_child(d)
	d.set_process(false)  # the test ticks it
	d.tbc = ToBeContinued.new()
	d.add_child(d.tbc)
	return d


func _clean_text(what: String, t: String) -> void:
	for b: String in BANNED:
		assert_false(b in t.to_lower(), "%s must not say '%s': %s" % [what, b, t])


func test_the_game_ends_on_verdance_while_the_next_planet_is_closed() -> void:
	assert_true(Homeward.ends_here())
	assert_false(Homeward.ending_open(), "not before the six stations")
	_six_awake()
	assert_true(StoryArc.leave_open(0))
	assert_true(Homeward.ending_open(), "six stations awake: the ending is on offer")
	GameState.flags[ToBeContinued.seen_flag()] = true
	assert_false(Homeward.ending_open(), "the end card closed: free play")
	_open_planets()
	assert_false(Homeward.ends_here(), "with the planets open the campaign goes on")
	GameState.flags.erase(ToBeContinued.seen_flag())
	assert_false(Homeward.ending_open())


func test_system_stays_shut_on_one_planet() -> void:
	_six_awake()
	assert_false(Homeward.system_open(), "six stations do not open the system map")
	Homeward.state()["drive"] = 5
	Homeward.state()["answered"] = true
	assert_false(Homeward.system_open(), "nor does an old save's drive or the Cradle's old answer")
	_open_planets()
	assert_true(Homeward.system_open(), "the old campaign: they do")


func test_no_drive_is_sold() -> void:
	_six_awake()
	GameState.add_currency("cubes", BigNum.from_float(5.0e6))
	GameState.add_currency("parts", BigNum.from_float(1000))
	assert_true(Homeward.next_drive().is_empty(), "no drive on offer")
	assert_ne(Homeward.drive_blocker(), "")
	assert_false(Homeward.buy_drive(), "and none can be bought")
	assert_eq(Homeward.drive(), 0)
	assert_true(Objectives.arc_price(null, "drive_tier").is_empty(), "nothing to save up for")
	_open_planets()
	Homeward.hud_override = 0.26  # [planets] open, the way on is 25% of Verdance clean
	assert_eq(int(Homeward.next_drive().get("tier", 0)), 5, "the old campaign: the Mk V")
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.buy_drive())


func test_goals_that_need_more_than_one_planet_are_hidden() -> void:
	var g := Goals.new()
	autofree(g)
	g.load_chain()
	var ids: Array = g.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	for id: String in ["home_drive_5", "rocket", "home_land_1", "late_bridge", "late_world_1", "late_garden_1", "late_garden_10", "late_garden_kinds", "late_charm_20"]:
		assert_false(id in ids, "%s is not asked for on one planet" % id)
	for id: String in ["hub_wake_6", "base_5", "hex_130", "late_eggs_30"]:
		assert_true(id in ids, "%s stays" % id)
	assert_eq(GoalAudit.cap_of("drive_tier", null), 0.0, "the audit knows no drive can be built")
	_open_planets()
	g.load_chain()
	ids = g.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_true("home_drive_5" in ids and "rocket" in ids, "the old campaign keeps them")


func test_six_stations_call_the_cradle_and_play_no_exit_beat() -> void:
	var d: HomewardDirector = _director()
	_six_awake()
	d._process(HomewardDirector.CHECK_S + 0.1)
	assert_false(Homeward.beat_done(StoryArc.exit_beat(0)), "no exit beat: no fuel, no power, Ochre not charted")
	assert_false(Homeward.charted(1, Homeward.pct_list()))
	assert_true(d._queue.is_empty())
	assert_true(bool(GameState.flags.get("ending_called", false)), "WREN called Lumi home")
	assert_eq(_toasts, [str(Homeward.closed_cfg()["home_line"])] as Array[String], "one line, said once")
	d._process(HomewardDirector.CHECK_S + 0.1)
	d._process(HomewardDirector.CHECK_S + 0.1)
	assert_eq(_toasts.size(), 1, "and not again")
	assert_false(BloomFinale.playing, "the finale waits for Lumi at the home base")
	assert_false(d.tbc.is_open, "and the end card for the finale")


func test_open_planets_keep_the_exit_beat() -> void:
	_open_planets()
	Homeward.hud_override = 0.26  # [planets] open, the way on is 25% of Verdance clean
	var d: HomewardDirector = _director()
	_six_awake()
	d._process(HomewardDirector.CHECK_S + 0.1)
	assert_true(Homeward.beat_done(StoryArc.exit_beat(0)), "the old campaign: the exit beat plays")
	assert_false(GameState.flags.has("ending_called"))
	assert_true(" ".join(_toasts).contains("Ochre"), "and names the next planet")


func test_restored_planet_says_nothing_about_a_system() -> void:
	var d: HomewardDirector = _director()
	d._restored_beat(0)
	assert_eq(_toasts, [] as Array[String], "no 'System: 20%' toast: the end card said it")


func test_the_film_is_the_ending_and_no_card_follows_it() -> void:
	var d: HomewardDirector = _director()
	_six_awake()
	assert_eq(d.ending_tick(), "call")
	assert_eq(d.ending_tick(), "", "not at home: the film waits")
	assert_false(VerdanceEnding.playing)
	GameState.flags[VerdanceEnding.FLAG] = true  # the film has played through (story/verdance_ending.gd sets it at its end)
	assert_eq(d.ending_tick(), "seen")
	assert_false(d.tbc.is_open, "the film ends on its own title and credits: no end card")
	assert_false(Homeward.ending_open(), "free play from here")
	assert_true(bool(GameState.flags.get("bloom_finale_seen", false)), "the old finale will not play after it")
	assert_eq(d.ending_tick(), "", "once per save")
	assert_false(d.maybe_show_tbc())


func test_end_card_shows_once_after_the_finale() -> void:
	var d: HomewardDirector = _director()
	_six_awake()
	GameState.flags["tbc_seen_verdance"] = true  # a save that saw the old "to be continued" card
	Homeward.state()["drive"] = 5  # and built the old drive
	Homeward.mark_beat(StoryArc.exit_beat(0))  # after the old exit beat
	assert_eq(d.ending_tick(), "call", "such a save is called home like any other")
	assert_eq(d.ending_tick(), "", "no card before the finale (and Lumi is not at home here)")
	assert_false(d.maybe_show_tbc())
	GameState.flags["bloom_finale_seen"] = true
	BloomFinale.wrapping_up = true
	assert_eq(d.ending_tick(), "", "not while the credits roll")
	BloomFinale.wrapping_up = false
	assert_eq(d.ending_tick(), "card")
	assert_true(d.tbc.is_open)
	assert_true(bool(GameState.flags.get("end_seen_verdance", false)))
	d.tbc.close_card()
	assert_false(get_tree().paused)
	assert_eq(d.ending_tick(), "", "once per save")
	assert_false(d.tbc.is_open)
	assert_false(Homeward.ending_open(), "free play from here")


func test_finale_is_the_real_one() -> void:
	assert_false(Homeward.redirect_finale(null, false), "the Cradle comes home: no 'Cradle Answers' detour")
	_open_planets()
	Homeward.state()["answered"] = true
	assert_true(Homeward.redirect_finale(null, false), "the old campaign: redirected until the home launch")


func test_finale_milestone_comes_with_the_ending_not_before() -> void:
	var m: Dictionary = {"thriving_hexes": 400, "thriving_districts": 3, "planet_pct": 2.5, "cradle_returned": 1.0}
	var got: Array[String] = Bloom.check(m)
	assert_false("verdance_bloom" in got, "2% of the planet no longer brings the Cradle by itself")
	assert_false(Bloom.is_done("verdance_bloom"))
	assert_true("green_shoots" in got, "the other milestones still count")
	var cubes: float = GameState.get_currency("cubes").to_float()
	Bloom.end_bloom()
	assert_true(Bloom.is_done("verdance_bloom"), "the finale marks it")
	assert_gt(GameState.get_currency("cubes").to_float(), cubes, "and pays it")
	assert_almost_eq(CoreCharge.stored(), 1.0, 0.0001, "the Bloom Core is full")
	assert_eq(CoreCharge.store(1.0), [] as Array[int], "no Bloom Core beat (the memory, the ark as a far star) plays after the ark has come")
	assert_eq(CoreCharge.glow_for_flags(), CoreCharge.GLOW_BRIGHT, "Lumi's glow is the bright one")
	assert_false(Bloom.ark_unlocked(), "no Seed Ark loop on one planet")
	assert_false("Seed Ark" in Bloom.globe_line(), "the hologram does not count Seed Ark waves")
	_open_planets()
	assert_true(Bloom.ark_unlocked(), "the old campaign: it opens")


func test_open_planets_keep_the_finale_milestone() -> void:
	_open_planets()
	var got: Array[String] = Bloom.check({"planet_pct": 2.5})
	assert_true("verdance_bloom" in got)


func test_tech_from_closed_planets_caps_nothing_and_its_research_is_hidden() -> void:
	assert_eq(Homeward.cap_for(0), 1.0, "the Bloom Core can fill")
	assert_eq(Homeward.blocking_tech(0), "")
	assert_eq(CoreCharge.store(0.9), [25, 50, 75] as Array[int], "past the old 68% cap")
	assert_almost_eq(CoreCharge.stored(), 0.9, 0.0001)
	for id: String in ["dune_charts", "thermal_lance", "pump_works", "ark_beacon", "heat_pumps"]:
		assert_true(Research.hidden(id), "%s needs a closed planet's tech (or builds on one that does)" % id)
		assert_false(id in Research.shown_ids())
	assert_false(Research.hidden("rocket_cargo"))
	assert_gt(Research.shown_ids().size(), 10)
	for id: String in Research.shown_ids():
		assert_false("Ochre" in Research.reason(id), "%s: nothing says 'found on Ochre'" % id)
	_open_planets()
	assert_almost_eq(Homeward.cap_for(0), 0.68, 0.001, "the old campaign: capped until Ochre's Deep Drill")
	assert_false(Research.hidden("dune_charts"))
	assert_eq(Research.shown_ids().size(), Research.ids().size())


func test_ending_text_is_short_plain_and_about_one_planet() -> void:
	var c: Dictionary = Homeward.closed_cfg()
	var t: Dictionary = ToBeContinued.texts()
	assert_false(t.has("meter"), "no fuel and power meter on the end card")
	assert_eq(str(t["title"]), str(c["card"]["title"]))
	var step: Dictionary = Objectives.ending_step()
	assert_ne(str(step["text"]), "")
	var texts: Dictionary = {"card title": str(t["title"]), "card line": str(t["line"]), "WREN's line": str(c["home_line"]),
		"step": str(step["text"]), "step why": str(step["desc"])}
	for k: String in texts:
		assert_ne(texts[k], "", k)
		assert_lt((texts[k] as String).length(), 90, "%s is short" % k)
		_clean_text(k, texts[k])
	assert_false(c.has("drive_lines") or c.has("toast"), "the old 'to be continued' lines are gone")
	assert_lte(BloomFinale.LINES.size(), 6, "the finale: at most six lines")
	var cradle: int = 0
	for l: Array in BloomFinale.LINES:
		_clean_text("finale line", str(l[0]))
		assert_lt(str(l[0]).length(), 90)
		if str(l[0]).begins_with("CRADLE:"):
			cradle += 1
	assert_between(cradle, 1, 2, "the Cradle's own voice: one or two lines")
	assert_eq(ToBeContinued.seen_flag(), "end_seen_verdance")


func test_ending_text_is_translated() -> void:
	var c: Dictionary = Homeward.closed_cfg()
	var texts: Array = [str(c["card"]["title"]), str(c["card"]["line"]), str(c["card"]["hint"]), str(c["home_line"]),
		str(c["home_step"]["text"]), str(c["home_step"]["desc"])]
	for l: Array in BloomFinale.LINES:
		texts.append(str(l[0]))
	var was: String = TranslationServer.get_locale()
	for loc: String in LOCALES:
		TranslationServer.set_locale(loc)
		for t: Variant in texts:
			assert_ne(TranslationServer.translate(str(t)), str(t), "%s: '%s'" % [loc, t])
	TranslationServer.set_locale(was)


func test_no_cradle_mode_after_the_finale() -> void:
	GameState.flags["bloom_finale_seen"] = true
	var w := StubWorld.new()
	add_child_autofree(w)
	var ld := LateDirector.new()
	ld.world = w
	autofree(ld)
	assert_false(ld.open_bridge(), "the Ark Bridge stays shut: it leads to other worlds")
	ld._process(2.1)
	assert_false(GameState.flags.has("late_bridge_hint"), "and no 'seed a new world' message")
