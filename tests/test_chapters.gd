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


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_cur = GameState.currencies
	_world = GameState.world
	_orbit = GameState.orbit
	_locale = TranslationServer.get_locale()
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
	assert_eq(l.size(), 7)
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
		["The walk to the coast", "hub_fly_2"], ["Bases by air", "hub_fly_3"], ["A quarter of Verdance", "pct_17"],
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
	var want: Dictionary = {"hub_wake_6": 4, "pct_17": 5, "tier_1": 5, "pct_25": 5, "home_drive_5": 6, "late_eggs_30": 6}
	for id: String in want:
		assert_eq(Chapters.of_goal(id, [], "verdance"), int(want[id]), "%s is in chapter %d" % [id, int(want[id]) + 1])
	# A goal off the main path (left over from early on) belongs to the last chapter whose start passed.
	assert_eq(Chapters.of_goal("scoop_15", [], "verdance"), 4, "an early goal done after the story: Bases by air")
	assert_eq(Chapters.of_goal("", [], "verdance"), 6, "every goal done: the last chapter")
	assert_eq(Chapters.of_goal("not_a_goal", [], "verdance"), 4, "an unknown goal: the end of the story")


func test_label_number_and_title() -> void:
	assert_eq(Chapters.number(2), 3)
	assert_eq(Chapters.title(2, "verdance"), "The first crew")
	assert_eq(Chapters.label(2, "verdance"), "Chapter 3 · The first crew")
	assert_eq(Chapters.highest(["crash_yard", "coast", "voice"], "verdance"), 3)
	assert_eq(Chapters.highest([], "verdance"), -1)


func test_label_is_translated() -> void:
	TranslationServer.set_locale("de")
	assert_eq(Chapters.label(2, "verdance"), "Kapitel 3 · Die erste Crew")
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
	src.source_code = "extends Node\nvar wren\nvar hud\nvar goals\nvar modal := false\nfunc any_modal_open() -> bool:\n\treturn modal\n"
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
	assert_true(str(notes[0]).ends_with("Three robots now work on their own."), "the finished chapter's done line: %s" % notes[0])
	assert_eq(o.chapter_label(), "Chapter 4 · The walk to the coast")
	assert_true("coast" in (GameState.flags["chapters_seen"] as Array))
	var wren: Wren = w.get("wren")
	o._narrate()
	assert_eq(wren._queue.size(), 0, "nothing while the done tick shows")
	o._hold = 0.0
	o._narrate()
	var said: Array = _texts(wren._queue)
	assert_gt(said.size(), 1)
	assert_eq(said[0], "You've done all you can here for now.", "WREN's chapter line first")
	assert_eq(said[1], str(_story()[_story_ids().find("hub_fly_2")]["lines"][0]), "then the step's own line")
	var n: int = said.size()
	o._narrate()
	assert_eq(wren._queue.size(), n, "the chapter line is said once")
	# The next step stays in the same chapter: a plain notice.
	o.complete()
	assert_eq(notes.size(), 1, "no notice inside a chapter")
	o._hold = 0.0
	o._narrate()
	assert_eq(_texts(wren._queue).count("You've done all you can here for now."), 1, "still once")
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
	assert_false(_texts((w.get("wren") as Wren)._queue).has("You've done all you can here for now."), "no chapter line after a load")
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
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.objectives = o
	card.refresh(false)
	assert_eq(card.chapter_text(), "Chapter 3 · The first crew", "the card's small label")
	assert_eq(card._title.text, ObjectiveCard.title_of(_story()[_story_ids().find("hex3")]), "the title is still the step")


func test_catch_up_never_fires_a_moment() -> void:
	var w: Node = _world_node()
	GameState.flags["objective_step"] = _story_ids().find("power")
	GameState.stats["cubes_cashed"] = 3  # "Sell 3 bales" already holds: the load passes it silently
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
	GameState.flags["signal_tower"] = 1  # the tower goes up later: her chapter line does not come late
	o._narrate()
	assert_false(_texts((w.get("wren") as Wren)._queue).has("Power's back. Now a signal, so we can talk."))
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_a_goal_can_start_a_chapter() -> void:
	var w: Node = _world_node()
	var gids: Array = _goal_ids()
	GameState.flags["goals_done"] = gids.slice(0, gids.find("hub_wake_6"))
	GameState.flags["objective_step"] = _story_ids().size()
	GameState.flags["signal_tower"] = 1
	var g := Goals.new()
	g.world = w
	add_child_autofree(g)
	g.set_process(false)
	w.set("goals", g)
	var o: Objectives = _objectives(w)
	o.revealed = true
	assert_eq(str(o.current().get("id", "")), "hub_wake_6")
	assert_eq(o.chapter_label(), "Chapter 5 · Bases by air")
	o.complete()  # base 6 woken: a quarter of Verdance starts
	var note: String = str(w.get("hud").get("notes")[0])
	assert_true(note.begins_with("Goal complete") and note.ends_with(". All six bases are awake again."), note)
	assert_eq(str(o.current().get("id", "")), "pct_17")
	assert_eq(o.chapter_label(), "Chapter 6 · A quarter of Verdance")
	o._hold = 0.0
	o._narrate()
	assert_eq(_texts((w.get("wren") as Wren)._queue), ["Six bases, six crews. Now we clean the land between them."])
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)
