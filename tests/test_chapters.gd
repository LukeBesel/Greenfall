extends GutTest
## [chapters] The mission card in chapters (data/chapters.json, story/chapters.gd): the card says
## which part of the journey Lumi is in, and a chapter's end is one quiet moment (its done line in
## the completion notice, then WREN's line for the next chapter, once). Loads play nothing.

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _world: Dictionary
var _orbit: Dictionary
var _locale: String
var _story_state: Array


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_cur = GameState.currencies
	_world = GameState.world
	_orbit = GameState.orbit
	_locale = TranslationServer.get_locale()
	_story_state = [CradleMode.profile, CradleMode.persist, Homeward.hud_override, Objectives.quiet_until_ms, Subtitles.current, GameState._income_log, PlanetCfg.current]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = 0.046
	Objectives.quiet_until_ms = 0
	Subtitles.current = null
	GameState._income_log = []
	PlanetCfg.current = "verdance"
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.world = {}
	GameState.orbit = {}
	TranslationServer.set_locale("en")


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState.world = _world
	GameState.orbit = _orbit
	CradleMode.profile = _story_state[0]
	CradleMode.persist = _story_state[1]
	Homeward.hud_override = _story_state[2]
	Objectives.quiet_until_ms = _story_state[3]
	Subtitles.current = _story_state[4]
	GameState._income_log = _story_state[5]
	PlanetCfg.current = _story_state[6]
	TranslationServer.set_locale(_locale)


func _story() -> Array:
	return Economy.read_json("res://data/objectives.json").get("objectives", [])


func _story_ids() -> Array:
	return _story().map(func(d: Dictionary) -> String: return str(d["id"]))


func _goal_ids() -> Array:
	return Economy.read_json("res://data/goals.json").get("goals", []).map(func(d: Dictionary) -> String: return str(d["id"]))


# --- Data ---------------------------------------------------------------------------------------

func test_every_chapter_starts_at_a_real_step_or_goal() -> void:
	var l: Array = Chapters.list("verdance")
	assert_eq(l.size(), 9)
	var story: Array = _story_ids()
	var goals: Array = _goal_ids()
	var ids: Dictionary = {}
	for ch: Dictionary in l:
		var at: String = str(ch["starts_at"])
		assert_true(story.has(at) or goals.has(at), "%s starts at %s: a story step or a goal" % [ch["id"], at])
		assert_false(ids.has(str(ch["id"])), "ids are unique")
		ids[str(ch["id"])] = true


func test_chapters_are_in_chain_order() -> void:
	var l: Array = Chapters.list("verdance")
	assert_eq(Chapters.start_pos(l[0]), 0, "the first chapter starts with the first step")
	var last: int = -1
	for ch: Dictionary in l:
		var p: int = Chapters.start_pos(ch)
		assert_gt(p, last, "%s comes after the chapter before it" % ch["id"])
		last = p


func test_the_chapters_of_verdance() -> void:
	var want: Array = [["The crash yard", "dump3"], ["A voice on the air", "tower"], ["The first crew", "bench2"],
		["The walk to the coast", "hub_fly_2"], ["Bases by air", "hub_fly_3"], ["Big Wheel", "hub_fly_5"], ["Tall Stack", "hub_fly_6"],
		["Preparing for orbit", "pct_17"],
		["Off the ground", "home_drive_5"]]
	var l: Array = Chapters.list("verdance")
	for i: int in want.size():
		assert_eq(str(l[i]["title"]), str(want[i][0]))
		assert_eq(str(l[i]["starts_at"]), str(want[i][1]))


func test_lines_are_short_and_plain() -> void:
	for ch: Dictionary in Chapters.list("verdance"):
		for k: String in ["title", "line", "done"]:
			var t: String = str(ch.get(k, ""))
			assert_ne(t, "", "%s has a %s" % [ch["id"], k])
			assert_lt(t.length(), 70, "%s %s: one short line" % [ch["id"], k])
			assert_false(t.contains("!"), "%s %s: calm, no exclamation" % [ch["id"], k])
			assert_false(t.contains("—") or t.contains(";"), "%s %s: plain words" % [ch["id"], k])
		assert_true(str(ch["done"]).ends_with("."), "%s: the done line is a sentence" % ch["id"])


func test_a_planet_without_chapters_shows_none() -> void:
	assert_true(Chapters.list("no_such_planet").is_empty())
	assert_eq(Chapters.of_step(3, [], "no_such_planet"), -1)
	assert_eq(Chapters.of_goal("pct_17", [], "no_such_planet"), -1)
	assert_eq(Chapters.label(-1), "")


# --- Lookups ------------------------------------------------------------------------------------

func test_story_steps_find_their_chapter() -> void:
	var ids: Array = _story_ids()
	var want: Dictionary = {"dump3": 0, "power": 0, "tower": 1, "glim": 1, "hex": 1, "bench2": 2, "hex3": 2, "base2": 2,
		"hub_fly_2": 3, "shuttle": 3, "hub_fly_3": 4, "research1": 4, "hub_wake_4": 4}
	for id: String in want:
		assert_eq(Chapters.of_step(ids.find(id), ids, "verdance"), int(want[id]), "%s is in chapter %d" % [id, int(want[id]) + 1])


func test_goals_find_their_chapter() -> void:
	var want: Dictionary = {"base_4": 4, "hub_wake_5": 5, "base_5": 5, "hub_wake_6": 6, "pct_17": 7, "tier_1": 7, "pct_25": 7, "home_drive_5": 8, "late_eggs_30": 8}
	for id: String in want:
		assert_eq(Chapters.of_goal(id, [], "verdance"), int(want[id]), "%s is in chapter %d" % [id, int(want[id]) + 1])
	# A goal off the main path (left over from early on) belongs to the last chapter whose start passed.
	assert_eq(Chapters.of_goal("scoop_15", [], "verdance"), 4, "an early goal done after the story: Bases by air")
	assert_eq(Chapters.of_goal("", [], "verdance"), 8, "every goal done: the last chapter")
	assert_eq(Chapters.of_goal("not_a_goal", [], "verdance"), 4, "an unknown goal: the end of the story")


func test_label_number_and_title() -> void:
	assert_eq(Chapters.number(2), 3)
	assert_eq(Chapters.title(2, "verdance"), "The first crew")
	assert_eq(Chapters.label(2, "verdance"), "Chapter 3 · The first crew")
	assert_eq(Chapters.highest(["crash_yard", "coast", "voice"], "verdance"), 3)
	assert_eq(Chapters.highest([], "verdance"), -1)


func test_label_is_translated() -> void:
	TranslationServer.set_locale("de")
	assert_eq(Chapters.label(2, "verdance"), "Kapitel 3 · Das erste Team")
	for l: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(l)
		for i: int in Chapters.list("verdance").size():
			assert_ne(Chapters.title(i, "verdance"), str(Chapters.entry(i, "verdance")["title"]), "%s: chapter %d's title" % [l, i + 1])
			assert_true(Chapters.label(i, "verdance").contains(str(i + 1)), "%s: the number shows" % l)


func test_done_line_joins_the_notice_as_a_sentence() -> void:
	assert_eq(Chapters.with_done("Objective complete  ·  Sell 3 bales", "The old base has power again."),
		"Objective complete  ·  Sell 3 bales. The old base has power again.")
	assert_eq(Chapters.with_done("Objective complete  ·  Sell 3 bales", ""), "Objective complete  ·  Sell 3 bales")
	assert_eq(Chapters.with_done("目標達成  ·  ベールを3つ売る", "古い基地に電気が戻った。"), "目標達成  ·  ベールを3つ売る。古い基地に電気が戻った。")
	var cs: PackedStringArray = Subtitles.chunks(Chapters.with_done("Objective complete  ·  Build the rocket", "Garden Row is awake, and a rocket stands on its pad."))
	assert_eq(cs.size(), 2, "a long notice reads as two lines, the done line on its own")
	assert_eq(cs[1], "Garden Row is awake, and a rocket stands on its pad.")


# --- In play ------------------------------------------------------------------------------------

## A world with WREN, a HUD that keeps its notices, and (optionally) the goal chain.
func _world_node() -> Node:
	var src := GDScript.new()
	src.source_code = "extends Node\nvar wren\nvar hud\nvar goals\nvar patch\nvar orbit\nvar modal := false\nfunc any_modal_open() -> bool:\n\treturn modal\n"
	src.reload()
	var w: Node = src.new()
	add_child_autofree(w)
	var hs := GDScript.new()
	hs.source_code = "extends Node\nvar notes: Array = []\nfunc notify(text: String, kind: String = \"info\") -> void:\n\tnotes.append(text)\n"
	hs.reload()
	var hud: Node = hs.new()
	w.add_child(hud)
	w.set("hud", hud)
	var wren := Wren.new()
	wren.world = w
	w.add_child(wren)
	wren.set_process(false)
	w.set("wren", wren)
	return w


## An Objectives as a load makes it (flags already set), then driven by hand.
func _objectives(w: Node) -> Objectives:
	for f: String in ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey", "research_grant_v9", "onboard_brief", "wren_briefed"]:
		GameState.flags[f] = true
	var o := Objectives.new()
	add_child_autofree(o)
	o.set_process(false)
	o.world = w
	o._catch_up()  # as the load does with its world in place (the goal chain)
	return o


func _texts(q: Array) -> Array:
	return q.map(func(l: Dictionary) -> String: return str(l["text"]))


func test_a_new_chapter_is_one_quiet_moment() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("base2")
	GameState.flags["signal_tower"] = 1  # WREN can talk
	var o: Objectives = _objectives(w)
	assert_eq(o.chapter(), 2)
	assert_eq(o.chapter_label(), "Chapter 3 · The first crew")
	assert_eq(GameState.flags.get("chapters_seen", []), ["crash_yard", "voice", "first_crew"], "a load marks the chapters so far as seen")
	assert_eq(o._chapter_due, -1, "a load plays nothing")
	o.complete()  # base 2 done: the walk to the coast starts
	var notes: Array = w.get("hud").get("notes")
	assert_eq(notes.size(), 1, "one notice, no second toast")
	# [clarity] main line: a step change itself says nothing (the card is the message); a chapter's end is the one notice
	assert_true(str(notes[0]).ends_with("Your crew can clean and burn bales without you."), "the finished chapter's done line: %s" % notes[0])
	assert_eq(o.chapter_label(), "Chapter 4 · The walk to the coast")
	assert_true("coast" in (GameState.flags["chapters_seen"] as Array))
	var wren: Wren = w.get("wren")
	var heard: Array[String] = []
	wren.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	o._narrate()
	assert_eq(wren._queue.size(), 0, "nothing while the done tick shows")
	o._hold = 0.0
	o._narrate()
	wren._process(0.1)
	assert_eq(heard, ["The last launch pad on this coast is at Garden Row."], "WREN's chapter line first")
	o._narrate()
	var directions: Array = _story()[_story_ids().find("hub_fly_2")]["lines"]
	assert_eq(_texts(wren._queue), directions, "then the step's own lines without Juno")
	o._narrate()
	assert_eq(_texts(wren._queue), directions, "no chapter or direction repeats")
	# The next step stays in the same chapter: a plain notice.
	o.complete()
	assert_eq(notes.size(), 1, "no notice inside a chapter")
	o._hold = 0.0
	o._narrate()
	assert_eq((heard + _texts(wren._queue)).count("The last launch pad on this coast is at Garden Row."), 1, "still once")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_reloading_a_save_mid_chapter_plays_nothing() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("hub_wake_2")
	GameState.flags["signal_tower"] = 1
	GameState.flags["chapters_seen"] = ["crash_yard", "voice", "first_crew", "coast"]
	var o: Objectives = _objectives(w)
	assert_eq(o.chapter(), 3)
	o._hold = 0.0
	o._narrate()
	assert_false(_texts((w.get("wren") as Wren)._queue).has("The last launch pad on this coast is at Garden Row."), "no chapter line after a load")
	# And a moment already played never plays again, even if the card steps back into it.
	o.step = _story_ids().find("base2")
	o.complete()
	var nn: Array = w.get("hud").get("notes")
	assert_true(nn.is_empty() or not str(nn[0]).contains("Three robots"), "a chapter already reached: no moment")
	assert_eq(o._chapter_due, -1)
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_old_save_shows_its_chapter_without_a_moment() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("hex3")  # a save from before chapters
	var o: Objectives = _objectives(w)
	assert_eq(o.chapter_label(), "Chapter 3 · The first crew")
	assert_eq(o._chapter_due, -1)
	assert_true(w.get("hud").get("notes").is_empty())
	var panel := GoalsPanel.new()
	add_child_autofree(panel)
	var card := panel.objective
	card.objectives = o
	card.refresh(false)
	assert_eq(card.chapter_text(), "", "the chapter waits in expanded goals")
	panel.expanded = true
	card._process(0.1)
	assert_eq(card.chapter_text(), "Chapter 3 · The first crew", "the card's small label")
	assert_eq(card._title.text, ObjectiveCard.title_of(_story()[_story_ids().find("hex3")]), "the title is still the step")


func test_catch_up_never_fires_a_moment() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("power")
	GameState.stats["cubes_cashed"] = 3  # "Burn 3 bales" already holds: the load passes it silently
	var o: Objectives = _objectives(w)
	assert_eq(str(o.chain[o.step]["id"]), "tower", "caught up to the tower")
	assert_eq(o.chapter(), 1)
	assert_eq(GameState.flags["chapters_seen"], ["crash_yard", "voice"])
	assert_eq(o._chapter_due, -1, "no line due")
	assert_true(w.get("hud").get("notes").is_empty(), "no notice")


func test_a_chapter_wren_cannot_reach_shows_on_the_card_alone() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("power")
	GameState.flags["signal_tower"] = 0  # no tower yet: WREN is silent
	var o: Objectives = _objectives(w)
	o.complete()
	assert_true(str(w.get("hud").get("notes")[0]).ends_with("The old base has power again."))
	assert_eq(o.chapter_label(), "Chapter 2 · A voice on the air")
	o._hold = 0.0
	o._narrate()
	assert_eq(o._chapter_due, -1, "dropped, not kept for later")
	GameState.flags["signal_tower"] = 1  # the tower goes up later: his chapter line does not come late
	o._narrate()
	assert_false(_texts((w.get("wren") as Wren)._queue).has("Power's back. Now a signal, so we can talk."))
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func _wake_goal(w: Node, id: String) -> Objectives:
	var gids: Array = _goal_ids()
	GameState.flags["goals_done"] = gids.slice(0, gids.find(id))
	GameState.flags["objective_step"] = _story_ids().size()
	GameState.flags["signal_tower"] = 1
	var g := Goals.new()
	g.world = w
	add_child_autofree(g)
	g.set_process(false)
	w.set("goals", g)
	var o: Objectives = _objectives(w)
	o.revealed = true
	return o


func test_continue_keeps_the_job_on_the_card_and_base_count_in_expanded_goals(base: int = use_parameters([2, 3, 4, 5, 6])) -> void:
	var jobs := ["Recover the lift coil", "Reinforce the rocket frame", "Restore rocket guidance",
		"Recover the fuel cell", "Fit the thrusters"]
	var id := "hub_wake_%d" % base
	var w := _world_node()
	GameState.flags["signal_tower"] = 1
	GameState.flags["wren_steps"] = [id]
	GameState.flags["objective_step"] = _story_ids().find(id)
	var o := _objectives(w) if base <= 4 else _wake_goal(w, id)
	assert_eq(o.current().id, id)
	var panel := GoalsPanel.new()
	add_child_autofree(panel)
	var card := panel.objective
	card.bind(o)
	assert_eq(card._title.text, jobs[base - 2])
	panel.expanded = true
	card._process(0.1)
	assert_eq(card._title.text, "Wake base %d of 6" % base)
	assert_eq(card.chapter_text(), ["Chapter 4 · The walk to the coast", "Chapter 5 · Bases by air", "Chapter 5 · Bases by air", "Chapter 6 · Big Wheel", "Chapter 7 · Tall Stack"][base - 2])
	o._narrate()
	assert_true((w.get("wren") as Wren)._queue.is_empty(), "no radio repeat on Continue")
	assert_true(w.get("hud").get("notes").is_empty())


func test_the_ascent_keeps_its_destination_before_the_diversion() -> void:
	GameState.flags["objective_step"] = _story_ids().find("hub_fly_3")
	GameState.orbit["rocket_owned"] = true
	var o := _objectives(_world_node())
	assert_eq(ObjectiveCard.title_of(o.current()), "Fly to the next base")
	assert_string_contains(Objectives.texts(o.current())[1], "Try for orbit")


func test_a_goal_can_start_a_chapter() -> void:
	var w: Node = _world_node()
	var o := _wake_goal(w, "hub_wake_6")
	assert_eq(str(o.current().get("id", "")), "hub_wake_6")
	assert_eq(o.chapter_label(), "Chapter 7 · Tall Stack")
	o.complete()  # base 6 woken: the crews take over
	var note: String = str(w.get("hud").get("notes")[0])
	assert_true(note.begins_with("Goal complete") and note.ends_with(". All six bases are awake again."), note)
	assert_eq(str(o.current().get("id", "")), "pct_17")
	assert_eq(o.chapter_label(), "Chapter 8 · Preparing for orbit")
	o._hold = 0.0
	o._narrate()
	assert_eq(_texts((w.get("wren") as Wren)._queue), ["Clean around our bases, Lumi. At 15% we can fit the Orbital drive."])
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_gantry_repair_precedes_the_tower_request_or_fast_purchase(buy_early: bool = use_parameters([false, true])) -> void:
	var w := _world_node()
	var wr: Wren = w.get("wren")
	var bar := Subtitles.new()
	w.add_child(bar)
	bar.set_process(false)
	wr.line_out.connect(bar.show_line)
	GameState.flags["signal_tower"] = 1
	GameState.flags["rocket_frame_bent"] = true
	GameState.flags["objective_step"] = _story_ids().find("tower2")
	# The 1x Gantry checkpoint has 23,598 cubes and 1,717 Parts after the crane gift.
	GameState.currencies = {"cubes": BigNum.from_float(23598), "parts": BigNum.from_float(1567)}
	var gave := HubPlan.wake("verdance", 7)
	var news := HubPurpose.wake_line("Gantry Crane is awake. Gantry Works keeps cleaning when you fly on.", gave)
	bar.queue_toast(news, "story")
	var o := _objectives(w)
	assert_eq(o.current().id, "tower2")
	var heard: Array[String] = []
	wr.line_out.connect(func(text: String, _st: int) -> void: heard.append(text))
	var read_frame := false
	var cut_in := false
	for tick: int in 120:
		if tick == 8:
			assert_false("tower2" in GameState.flags.get("wren_steps", []), "Continue still owes the unheard line")
			if buy_early:
				assert_true(GameState.spend_all(SignalTower.next_cost()))
				GameState.flags["signal_tower"] = 2
				wr.on_signal_raised(2)
		if tick * 0.25 >= Objectives.NEXT_DELAY_S:
			o._narrate()
		wr._process(0.25)
		read_frame = read_frame or bar.current_text().contains("Frame repaired")
		cut_in = cut_in or (bar.is_busy("toast:story") and bar.is_busy("wren"))
		bar._process(0.25)
	assert_true(read_frame, "the pilot learns what the crane actually repaired")
	assert_false(cut_in)
	assert_eq(heard.size(), 1)
	assert_string_contains(" ".join(heard), "wind" if buy_early else "Boost the tower")


func test_gantry_continue_waits_for_an_affordable_tower_and_remembers_the_line() -> void:
	GameState.flags["signal_tower"] = 1
	GameState.flags["objective_step"] = _story_ids().find("tower2")
	var w := _world_node()
	var o := _objectives(w)
	var price := SignalTower.next_cost()
	GameState.currencies = {"cubes": BigNum.from_float(price.cubes), "parts": BigNum.from_float(price.parts - 1)}
	o._narrate()
	assert_eq((w.get("wren") as Wren).queued(), 0, "no tower command while earning Parts")
	GameState.currencies["parts"] = BigNum.from_float(price.parts)
	var resume := _world_node()
	var next := _objectives(resume)
	next._narrate()
	next._narrate()
	assert_eq(_texts((resume.get("wren") as Wren)._queue), ["Boost the tower. I'll listen for the next town."])
	assert_false("tower2" in GameState.flags.get("wren_steps", []), "the radio queue is not saved")
	(resume.get("wren") as Wren)._process(0.1)
	var again := _world_node()
	_objectives(again)._narrate()
	assert_eq((again.get("wren") as Wren).queued(), 0)


func test_windpump_coil_is_shown_before_the_rocket_call_and_continue_can_resume_it() -> void:
	GameState.flags["signal_tower"] = 1
	GameState.flags["objective_step"] = _story_ids().find("shuttle")
	var w := _world_node()
	var bar := Subtitles.new()
	w.add_child(bar)
	var gave := HubPlan.wake("verdance", 9)
	bar.queue_toast(HubPurpose.wake_line("Windpump is awake. Garden Row keeps cleaning when you fly on.", gave), "story")
	_objectives(w)._narrate()
	assert_eq((w.get("wren") as Wren).queued(), 0)
	bar.free()
	var resume := _world_node()
	_objectives(resume)._narrate()
	var wr: Wren = resume.get("wren")
	assert_string_contains(" ".join(_texts(wr._queue)), "coil")
	wr._process(0.1)
	assert_true("shuttle" in GameState.flags.wren_steps)


func test_launch_chapter_leaves_the_radio_clear_for_the_first_climb() -> void:
	GameState.flags["signal_tower"] = 1
	GameState.flags["objective_step"] = _story_ids().find("shuttle")
	var w := _world_node()
	var o := _objectives(w)
	o.complete()
	assert_eq(o.last_notice, "")
	assert_eq(w.get("hud").get("notes"), [])
	assert_true("by_air" in GameState.flags.chapters_seen)
	o._hold = 0.0
	o._narrate()
	var wr := w.get("wren") as Wren
	assert_eq(_texts(wr._queue)[0], "Let's try for orbit over Gantry Works. I'll guide you up, Lumi.")
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.hop = autofree(HubHop.new())
	orbit.sites = sites
	w.set("orbit", orbit)
	assert_false(wr._stale(wr._queue.front()))
	sites.hop.flying = true
	sites.hop._divert = true
	assert_true(wr._stale(wr._queue.front()), "an early boarding leaves room for the actual warning")


func test_stack_repair_is_read_in_full_before_wren_explains_orbit() -> void:
	var w := _world_node()
	var o := _wake_goal(w, "hub_wake_6")
	var g: Goals = w.get("goals")
	var wr: Wren = w.get("wren")
	var bar := Subtitles.new()
	w.add_child(bar)
	bar.set_process(false)
	wr.line_out.connect(bar.show_line)
	var i := o._goal_index()
	var gave := HubPlan.wake("verdance", o.plan_site(6))
	var news := HubPurpose.wake_line("Tall Stack is awake. Stack Works keeps cleaning when you fly on.", gave)
	bar.queue_toast(news, "story")
	Objectives.quiet_until_ms = Time.get_ticks_msec() + 3000
	o.complete()
	assert_true(g.is_done(i))
	assert_false(g.quiet)
	assert_eq(o.last_notice, "")
	assert_true(w.get("hud").get("notes").is_empty())
	assert_eq(o.current().id, "pct_17")
	assert_true(GameState.flags.get("rocket_piece_fuel", false))
	g.complete(i)
	assert_eq(GameState.get_currency("cubes").to_float(), 25000.0, "the goal pays once")
	assert_eq(GameState.get_currency("parts").to_float(), 400.0, "the site gift is separate")
	o._hold = 0.0
	var read_part := false
	var cut_in := false
	for tick: int in 140:
		if not bar.is_busy("toast:story"):
			break
		read_part = read_part or bar.current_text().contains("gravity")
		o._narrate()
		cut_in = cut_in or wr.queued() > 0
		bar._process(0.25)
	assert_true(read_part, "the end of the repair line reached the bar")
	assert_false(cut_in)
	assert_false(bar.is_busy("toast:story"))
	o._narrate()
	o._narrate()
	assert_eq(_texts(wr._queue), ["Clean around our bases, Lumi. At 15% we can fit the Orbital drive."])
	wr._process(0.1)
	assert_true(bar.is_busy("wren"))
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_big_wheel_wake_alone_announces_its_piece_and_pays_the_goal() -> void:
	var w := _world_node()
	var o := _wake_goal(w, "hub_wake_5")
	HubPlan.wake("verdance", o.plan_site(5))
	Objectives.quiet_until_ms = Time.get_ticks_msec() + 3000
	o.complete()
	assert_true(w.get("hud").get("notes").is_empty())
	assert_eq(o.current().id, "rocket_tier_3")
	assert_true(GameState.flags.get("rocket_piece_cell", false))
	assert_eq(GameState.get_currency("cubes").to_float(), 5000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 250.0)
	assert_eq(o._chapter_due, -1)
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_no_cleaning_reminder_when_the_crew_reached_the_gate_while_wren_waited() -> void:
	var w := _world_node()
	var o := _wake_goal(w, "hub_wake_6")
	var wr: Wren = w.get("wren")
	o.complete()
	o._hold = 0.0
	o._narrate()
	assert_eq(wr.queued(), 1)
	watch_signals(wr)
	Homeward.hud_override = 0.15
	wr._process(0.1)
	assert_eq(wr.queued(), 0)
	assert_signal_not_emitted(wr, "line_started")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)
