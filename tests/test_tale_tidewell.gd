extends GutTest
## What WREN says at Tidewell's chapters (data/planets/tidewell/chapters.json, story.json), driven on the
## planet's real card: every chapter's line is heard once and its last line stands in the notice. After
## the way to Rime is open he takes over Ruth's count of the lights, up to the last one at 100% clean.

const DIR: String = "res://data/planets/tidewell/"
const WORDS: String = "res://tools/words/new/playtest-tale-tidewell.json"
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const SeaLines := preload("res://planet/planets/tidewell/sea_lines.gd")
const LOADED: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey",
	"research_grant_v9", "onboard_brief", "wren_briefed"]


class DeckCrew extends Fleet:
	var size_now: int = 15
	var dredgers: int = 4
	func robot_total() -> int:
		return size_now
	func count(type_id: String) -> int:
		return dredgers if type_id == "dredger" else 0


class World extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var field: SphereField
	var fleet: Fleet
	var goals: Goals
	var objectives: Objectives
	var wren: Wren
	var hud: Node
	func any_modal_open() -> bool:
		return false


class Notes extends Node:
	var notes: Array = []
	func notify(text: String, _kind: String = "info") -> void:
		notes.append(text)


class Sites extends OrbitSites:
	var share: float = 0.0
	func planet_fraction() -> float:
		return share


var _save: Dictionary
var _prev: Array
var _heard: Array = []


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet, Homeward.hud_override, Subtitles.current,
		Objectives.quiet_until_ms, TranslationServer.get_locale()]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Subtitles.current = null
	Objectives.quiet_until_ms = 0
	TranslationServer.set_locale("en")
	for f: String in LOADED:
		GameState.flags[f] = true
	GameState.flags["signal_tower"] = 1  # WREN can talk
	_heard = []
	var k: int = Homeward.planet_index("tidewell")
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = Homeward.world_of(k)
	Homeward.state().drive = 5
	PlanetCfg.current = "tidewell"
	HubPlan.active_planet = "tidewell"


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	Homeward.hud_override = _prev[4]
	Subtitles.current = _prev[5]
	Objectives.quiet_until_ms = _prev[6]
	TranslationServer.set_locale(_prev[7])
	GameState.from_dict(_save)


func _chapters() -> Array:
	return Chapters.list("tidewell")


func _world() -> World:
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.hud = Notes.new()
	w.add_child(w.hud)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	w.wren.line_started.connect(func(text: String, _stage: int) -> void: _heard.append(text))
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.w = w
	var s: Sites = autofree(Sites.new())
	s.so = w.orbit
	s.sm = autofree(SiteManager.new())
	s.sm.planet_id = "tidewell"
	w.orbit.sites = s
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.load_chain()
	return w


func _card(w: World, step: int) -> Objectives:
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.revealed = true
	o.chain = PlanetSteps.objectives([], "tidewell")
	o.step = step
	w.objectives = o
	return o


func _clean(w: World, share: float) -> void:
	(w.orbit.sites as Sites).share = share
	Homeward.hud_override = share


## A few seconds of play: the card picks its route, then WREN says what is due.
func _listen(w: World) -> void:
	w.objectives._refresh_route()
	assert_true(w.objectives._home_route.is_empty(), "Tidewell's own goal is on the card")
	w.objectives._hold = 0.0
	w.objectives._narrate()
	for i: int in 3:
		w.wren._cooldown = 0.0
		w.wren._process(0.1)


func _last_note(w: World) -> String:
	var all: Array = (w.hud as Notes).notes
	return str(all[-1]) if not all.is_empty() else ""


func _count_lines() -> Array:
	return _chapters().slice(-4).map(func(c: Dictionary) -> String: return str(c["line"]))


# --- The story's chapters ------------------------------------------------------------------------------

func test_every_chapter_of_the_story_is_heard_and_ends_in_the_notice() -> void:
	var all: Array = _chapters()
	var ids: Array = Chapters.story_ids("tidewell")
	for i: int in range(1, all.size() - 4):
		var at: int = ids.find(str(all[i]["starts_at"]))
		assert_gt(at, 0, "%s starts at a story step" % all[i]["id"])
		GameState.flags["chapters_seen"] = all.slice(0, i).map(func(c: Dictionary) -> String: return str(c["id"]))
		_heard = []
		var w := _world()
		var o := _card(w, at - 1)
		o.complete()
		assert_eq(o.step, at, "%s: its first step is on the card" % all[i]["id"])
		assert_true(_last_note(w).ends_with(str(all[i - 1]["done"])), "%s ends with its last line: %s" % [all[i - 1]["id"], _last_note(w)])
		_listen(w)
		assert_eq(_heard.count(str(all[i]["line"])), 1, "%s: WREN says its line, heard: %s" % [all[i]["id"], _heard])


# --- The evening count ------------------------------------------------------------------------------------

func _outer_finds(n: int) -> void:
	var outer: Array = Treasures.others("tidewell")
	assert_gte(outer.size(), n)
	for d: Dictionary in outer.slice(0, n):
		var id: String = str(d["id"])
		if not Treasures.is_found(id):
			assert_true(Treasures.keep(id), id)


# Do the work described in the file, independently of the card's active index.
func _meet_goal(w: World, crew: DeckCrew, goal: Dictionary) -> void:
	var key := str(goal.get("key", ""))
	var target := float(goal["target"])
	match str(goal["type"]):
		"planet_pct":
			_clean(w, target)
		"hub_level":
			GameState.world["hub_level"] = int(target)
		"stat":
			if key == "others_found":
				_outer_finds(int(target))
			else:
				GameState.stats[key] = int(target)
		"robot":
			if key == "any":
				crew.size_now = int(target)
			elif key == "dredger":
				crew.size_now += int(target) - crew.dredgers
				crew.dredgers = int(target)
			else:
				fail_test("unhandled crew type %s" % key)
		"tier":
			GameState.flags["tier_" + key] = int(target)
		_:
			fail_test("unhandled requirement on %s" % goal["id"])


func test_wren_counts_the_lights_from_the_way_on_to_the_last_one() -> void:
	var all: Array = _chapters()
	var ids: Array = Chapters.story_ids("tidewell")
	GameState.flags["chapters_seen"] = all.slice(0, -4).map(func(c: Dictionary) -> String: return str(c["id"]))
	var w := _world()
	var crew: DeckCrew = autofree(DeckCrew.new())
	w.fleet = crew
	GameState.world["hub_level"] = 4
	GameState.flags["treasures"] = Treasures.list("tidewell").map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_eq(PlanetSteps.finds_here("others_found"), 0, "Ruth's things do not fill the island card")
	_clean(w, 0.25)
	var o := _card(w, ids.size() - 1)
	assert_eq(str(o.current()["id"]), "tw_pct25")
	o.complete()
	assert_eq(str(o.current()["id"]), "tw_drive_6", "the story is told, the goals begin")
	assert_true(_last_note(w).ends_with(str(all[-5]["done"])), _last_note(w))
	_listen(w)
	assert_eq(_heard, _count_lines().slice(0, 1), "twelve lights")
	# The drive is built, Lumi flies to Rime and comes back: the count goes on where it stopped.
	GameState.stats["drive_tier"] = 6
	Homeward.state().drive = 6
	o.complete()
	Homeward.make_planet_world(Homeward.planet_index("rime"))
	CradleMode.profile["current"] = Homeward.world_of(Homeward.planet_index("tidewell"))
	var route: Array = Economy.read_json(DIR + "route.json")["goals"]
	var order := route.map(func(g: Dictionary) -> String: return str(g["id"]))
	assert_eq(w.goals.chain.map(func(g: Dictionary) -> String: return str(g["id"])), order, "the real card loads the whole route")
	var marks := all.slice(-4).map(func(c: Dictionary) -> String: return str(c["starts_at"]))
	assert_eq(marks, ["tw_drive_6", "tw_sea50", "tw_sea75", "tw_sea100"], "Ruth's four counts")
	var last := order.find(marks.back())
	if last <= 0:
		fail_test("the last count needs its own survey")
		return
	var heard := 1
	for i: int in range(1, last):
		var id := str(order[i])
		var card := o.current()
		assert_eq(str(card.get("id", "")), id)
		_listen(w)
		assert_eq(_heard, _count_lines().slice(0, heard), "no new count before %s" % id)
		assert_eq(o.target_of(card), float(route[i]["target"]), id)
		assert_lt(o.value_of(card), o.target_of(card), id)
		_meet_goal(w, crew, route[i])
		assert_gte(o.value_of(card), o.target_of(card), id)
		o.complete()
		if order[i + 1] in marks:
			assert_true(_last_note(w).ends_with(str(all[all.size() - 5 + heard]["done"])), _last_note(w))
			heard += 1
		_listen(w)
		assert_eq(_heard, _count_lines().slice(0, heard), id)
	assert_eq(heard, 4, "all four counts were due")
	assert_eq(str(o.current().get("id", "")), str(marks.back()))
	assert_eq(o.chapter(), all.size() - 1)
	assert_lt(o.value_of(o.current()), o.target_of(o.current()))
	_clean(w, 1.0)
	assert_gte(o.value_of(o.current()), o.target_of(o.current()))


# Give the old save the work up to a particular card. Leave both receipts and payments to the game.
func _work_before(w: World, crew: DeckCrew, stop: String) -> void:
	var paid: Array = GameState.flags["goals_done"]
	for goal: Dictionary in Economy.read_json(DIR + "route.json")["goals"]:
		if goal["id"] == stop:
			return
		if goal["id"] not in paid:
			_meet_goal(w, crew, goal)
	fail_test("missing save milestone %s" % stop)


func test_a_save_from_before_the_count_goes_on_quietly() -> void:
	GameState.flags["chapters_seen"] = _chapters().slice(0, -3).map(func(c: Dictionary) -> String: return str(c["id"]))
	GameState.flags["goals_done"] = ["tw_drive_6", "tw_sea20", "tw_pct30"]
	GameState.stats["drive_tier"] = 6
	Homeward.state().drive = 6
	Homeward.make_planet_world(Homeward.planet_index("rime"))
	CradleMode.profile["current"] = Homeward.world_of(Homeward.planet_index("tidewell"))
	var w := _world()
	# This save has already paid the old 20% card and done the work for the new side goals.
	var crew: DeckCrew = autofree(DeckCrew.new())
	w.fleet = crew
	_clean(w, 0.4)
	_work_before(w, crew, "tw_sea50")
	var o := _card(w, Chapters.story_ids("tidewell").size())
	assert_true(o._fold_front())
	assert_eq(str(o.current()["id"]), "tw_sea50")
	assert_eq((GameState.flags["goals_done"] as Array).count("tw_sea20"), 1, "no second payment")
	o._catch_up()
	_listen(w)
	assert_eq(_heard, [], "a load tells no chapter")
	assert_eq((w.hud as Notes).notes, [])
	assert_eq(str(Chapters.entry(o.chapter(), "tidewell")["starts_at"]), "tw_sea50", "the card stands in the chapter of its goal")
	_clean(w, 0.5)
	_work_before(w, crew, "tw_g_decor_10")
	o.complete()
	_listen(w)
	assert_eq(_heard, [], "no replay of the lights on the garden card")
	assert_eq(str(o.current()["id"]), "tw_g_decor_10")
	_work_before(w, crew, "tw_sea75")
	o.complete()
	assert_eq(str(o.current()["id"]), "tw_sea75")
	_listen(w)
	assert_eq(_heard, _count_lines().slice(2, 3), "the next mark is told as in a new game")


func test_late_goals_pay_parts_or_a_bounded_share_of_tidewell_earnings() -> void:
	var g: Goals = autofree(Goals.new())
	g.chain = PlanetSteps.goals([], "tidewell")
	var floor_before := 0.0
	var cap_before := 0.0
	for i: int in g.chain.size():
		var d: Dictionary = g.chain[i]
		var id := str(d["id"])
		var pay: Dictionary = d["reward"]
		assert_gt(int(pay["parts"]), 0, id)
		if d["type"] != "planet_pct":
			assert_false(pay.has("cubes"), id + " stays on the card even for a rich crew")
			continue
		var minimum := float(d.get("pay_least", 0))
		var ceiling := float(pay.get("cubes", 0))
		assert_gt(minimum, floor_before, id)
		assert_gt(ceiling, cap_before, id)
		assert_lt(minimum, ceiling, id)
		GameState.stats["cubes_earned_total"] = [0.0, 0]
		assert_almost_eq(float(g.reward_of(i)["cubes"]), minimum, 0.01, id)
		GameState.stats["cubes_earned_total"] = BigNum.from_float(1.234e10).serialize()
		assert_almost_eq(float(g.reward_of(i)["cubes"]), 1.2e9, 0.01, id)
		GameState.stats["cubes_earned_total"] = BigNum.from_float(2.0e14).serialize()
		assert_almost_eq(float(g.reward_of(i)["cubes"]), ceiling, 0.01, id)
		floor_before = minimum
		cap_before = ceiling


func test_a_save_short_of_40_percent_never_has_to_repeat_the_old_paid_card() -> void:
	GameState.flags["goals_done"] = ["tw_drive_6", "tw_sea20", "tw_pct30"]
	var w := _world()
	var crew: DeckCrew = autofree(DeckCrew.new())
	w.fleet = crew
	_clean(w, 0.31)
	GameState.world["hub_level"] = 4
	_work_before(w, crew, "tw_g_base_5")
	var o := _card(w, Chapters.story_ids("tidewell").size())
	o._fold_front()
	assert_eq(str(o.current()["id"]), "tw_g_base_5", "new work is still offered")
	_work_before(w, crew, "tw_g_dredgers_6")
	assert_lt(Homeward.hud_override, 0.4, "still below the paid mark")
	o.complete()
	assert_eq(str(o.current()["id"]), "tw_g_dredgers_6", "the same threshold key stays paid")
	assert_eq((GameState.flags["goals_done"] as Array).count("tw_sea20"), 1)


func test_the_last_light_is_named_once_the_sea_is_clean() -> void:
	var w := _world()
	assert_eq(SeaLines.due(false, 1.0, true), ["finish"] as Array[String])
	SeaLines.say(w, Homeward.planet_index("tidewell"), "finish")
	for i: int in 3:
		w.wren._cooldown = 0.0
		w.wren._process(0.1)
	var finish: Array = PlanetFiles.read("tidewell", "story.json")["finish"]
	assert_eq(_heard, finish)
	assert_string_contains(str(finish[-1]), "Forty-one lights", "as many as in Ruth's book (wind_words.gd)")
	assert_eq(SeaLines.due(false, 1.0, true), [] as Array[String], "said once")


# --- The card and the languages -----------------------------------------------------------------------------

func test_the_reason_to_wake_the_ferry_crane_is_on_the_card() -> void:
	var why: String = str(PlanetFiles.read("tidewell", "story.json")["steps"]["hub_wake_8"]["why"])
	var step: Array = PlanetSteps.objectives([], "tidewell").filter(func(d: Dictionary) -> bool: return str(d["id"]) == "hub_wake_8")
	assert_eq(Objectives.texts(step[0])[1], why)
	assert_false(why.contains("raft"), "no raft carries bales between the islands")


## Every text of both files has its six languages: in the game's own files already, or waiting in the
## words file of this branch until the translations are joined.
func test_every_line_has_its_six_languages() -> void:
	var texts: Array[String] = []
	for c: Dictionary in _chapters():
		for k: String in ["title", "line", "done"]:
			texts.append(str(c[k]))
	var s: Dictionary = PlanetFiles.read("tidewell", "story.json")
	for k: String in ["half", "arrive", "leave", "letter", "three_quarters", "finish", "answer"]:
		for l: String in s[k]:
			texts.append(l)
	for k: String in ["finish_toast", "answer_toast"]:
		texts.append(str(s[k]))
	for id: String in s["steps"]:
		texts.append(str(s["steps"][id]["why"]))
	for id: String in s["juno"]:
		texts.append(str(s["juno"][id]))
	var words: Dictionary = Economy.read_json(WORDS) if FileAccess.file_exists(WORDS) else {}
	for lang: String in LANGS:
		var t: Translation = load("res://locale/%s.po" % lang)
		for en: String in texts:
			var out: String = str(t.get_message(en))
			if out == "":
				out = str((words.get(en, {}) as Dictionary).get(lang, ""))
			assert_ne(out, "", "%s: %s" % [lang, en])
