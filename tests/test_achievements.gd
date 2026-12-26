extends GutTest

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary

const KNOWN_TYPES: Array[String] = ["stat", "junk_kg", "cubes_earned", "flag", "research", "research_id", "codex", "hub_level", "currency", "achievements", "list", "curiosities", "bases"]


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	_districts = GameState.districts
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {"junk_removed": {}, "cubes_earned_total": [0.0, 0]}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts


func test_definitions() -> void:
	var defs: Array = Achievements.defs()
	assert_gte(defs.size(), 40, "40+ achievements")
	var seen: Dictionary = {}
	for a: Dictionary in defs:
		assert_false(seen.has(a["id"]), "unique id %s" % a["id"])
		seen[a["id"]] = true
		assert_true(str(a.get("name", "")) != "" and str(a.get("desc", "")) != "", "%s has text" % a["id"])
		var c: Dictionary = a["cond"]
		assert_has(KNOWN_TYPES, str(c["type"]), "%s condition type" % a["id"])
		if str(c["type"]) == "research_id":
			assert_true(Research.exists(str(c["key"])), "%s research id exists" % a["id"])


func test_nothing_unlocked_on_a_fresh_game() -> void:
	assert_eq(Achievements.check_all(), [] as Array[String])
	assert_eq(Achievements.unlocked_count(), 0)


func test_retired_unlocks_stay_in_the_save_without_completing_overachiever() -> void:
	var history := {"extras_weekly_1": 1.0, "extras_weekly_4": 2.0}
	for a: Dictionary in Achievements.defs():
		if str(a["id"]) != "ach_25":
			history[a["id"]] = 3.0
		if history.size() == 26:
			break
	GameState.flags["achievements"] = history
	assert_eq(Achievements.unlocked_count(), 24)
	assert_false(Achievements.check_all().has("ach_25"))
	assert_eq(Achievements.unlocked_map().get("extras_weekly_4"), 2.0)


func test_stat_achievements_unlock_and_progress() -> void:
	GameState.stats["hexes_cleaned"] = 1
	var got: Array[String] = Achievements.check_all(5.0)
	assert_has(got, "hex_1")
	assert_does_not_have(got, "hex_10")
	assert_true(Achievements.is_unlocked("hex_1"))
	assert_almost_eq(Achievements.progress("hex_10"), 0.1, 0.001)
	assert_eq(float(Achievements.unlocked_map()["hex_1"]), 5.0)
	assert_eq(Achievements.check_all(), [] as Array[String], "no double unlocks")


func test_junk_kg_uses_codex_weights() -> void:
	GameState.add_junk_removed("metal", 100.0)
	var kg: float = 100.0 * Codex.kg_per_unit("metal")
	assert_almost_eq(Codex.junk_kg("metal"), kg, 0.001)
	assert_almost_eq(Codex.junk_kg("*"), kg, 0.001)
	var got: Array[String] = Achievements.check_all()
	assert_has(got, "first_scoop")
	assert_eq(Achievements.is_unlocked("kg_metal"), kg >= 500.0)


func test_research_and_meta_achievements() -> void:
	Research._complete("scoop_beam")  # [v10pace] a finished project; a grant is not one (critic 6)
	Research._complete("tractor_beam")
	var got: Array[String] = Achievements.check_all()
	assert_has(got, "research_1")
	assert_has(got, "tractor")
	assert_false(Achievements.is_unlocked("ach_25"))
	for id: String in ["hexes_cleaned", "cubes_made", "perfect_cubes", "pure_cubes", "lumpy_cubes", "upgrades_bought", "robots_built", "plants_planted", "plants_bloomed", "hexes_restored", "shards_found", "parts_found", "distance_m", "time_played", "air_filtered", "data_earned"]:
		GameState.stats[id] = 1.0e6
	Achievements.check_all()
	assert_true(Achievements.is_unlocked("ach_25"), "meta achievement in the same check")


func test_hub_level_reads_all_districts() -> void:
	GameState.districts[3] = {"hub_level": 5}
	assert_eq(Achievements.best_hub_level(), 5)
	assert_has(Achievements.check_all(), "hub_5")


func test_unlocks_persist_through_save() -> void:
	GameState.stats["hexes_cleaned"] = 10
	Achievements.check_all()
	Codex.unlock("junk:metal")
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	assert_true((d["flags"]["achievements"] as Dictionary).has("hex_10"))
	assert_has(d["flags"]["codex"], "junk:metal")


func test_live_node_toasts_and_tracks_restored() -> void:
	var n := Achievements.new()
	add_child_autofree(n)
	watch_signals(EventBus)
	EventBus.hex_restored.emit(4)
	assert_eq(float(GameState.stats["hexes_restored"]), 1.0)
	n._process(1.5)
	assert_signal_emitted_with_parameters(EventBus, "achievement_unlocked", ["restored_1"])
	assert_signal_emitted(EventBus, "toast")


func test_codex_entries_and_scan() -> void:
	var entries: Array[Dictionary] = Codex.entries()
	assert_eq(Codex.total("junk"), Economy.junk_ids.size())
	# [one planet] The Codex lists every robot of the worlds that are open: the robots built on closed
	# planets (closed.hide_codex in data/homeward.json) have their entry but are left out of the list.
	var robots_shown: int = 0
	var robots_all: int = 0
	for id: Variant in Economy.robot_order:
		if not OnePlanet.codex_hidden("robots:" + str(id)):
			robots_shown += 1
	for e: Dictionary in entries:
		if str(e["cat"]) == "robots":
			robots_all += 1
	assert_eq(robots_all, Economy.robot_order.size(), "every robot has a Codex entry")
	assert_eq(Codex.total("robots"), robots_shown, "the list shows the robots of the open worlds")
	assert_gt(robots_shown, 0)
	assert_gte(entries.size(), 40)
	for e: Dictionary in entries:
		assert_true(str(e["desc"]) != "", "%s has a description" % e["key"])
	assert_eq(Codex.count(), 0)
	GameState.add_junk_removed("glass", 1.0)
	GameState.flags["shards_found"] = ["receipt"]
	var found: Array[String] = Codex.scan()
	assert_has(found, "junk:glass")
	assert_has(found, "shards:receipt")
	assert_eq(Codex.count("junk"), 1)
	assert_false(Codex.unlock("junk:glass"), "already unlocked")
	assert_false(Codex.unlock("junk:nope"), "unknown key")


func test_screen_builds_every_tab() -> void:
	var s := CodexScreen.new()
	add_child_autofree(s)
	for t: String in ["codex", "achievements", "stats"]:
		s.open_screen(t)
		assert_true(s.is_open)
		s.close_screen()
	assert_false(s.is_open)


func after_all() -> void:
	# The screen test builds the shared UI theme; drop the cached statics so nothing leaks at exit.
	UITheme._theme = null
	UITheme._font = null
	# Unlock chimes may still be playing; stop them so their playbacks don't outlive the run.
	for p: AudioStreamPlayer in Audio._players:
		p.stop()


func test_codex_opens_the_announced_find_once_even_after_a_save() -> void:
	var prior := Settings.last_input_pad
	Settings.last_input_pad = false
	GameState.stats["junk_removed"] = {"glass": 2}
	var found := Codex.scan()
	var lesson := Codex.introduce(found)
	var title := tr(str(Codex.entry("junk:glass")["name"]))
	assert_string_contains(lesson, title)
	assert_string_contains(lesson, Settings.glyph("open_juno"))
	assert_false(Subtitles.cut(lesson, "story"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var screen := CodexScreen.new()
	add_child_autofree(screen)
	screen.open_screen("stats")
	assert_eq(screen._tab, "stats")
	assert_eq(GameState.flags["codex_lesson"], "junk:glass")
	screen.close_screen()
	screen.open_screen()
	assert_eq(screen._tab, "codex")
	assert_eq(screen._d_name.text, title)
	await get_tree().process_frame
	assert_true(screen._focus_first.has_focus())
	screen.close_screen()
	assert_eq(GameState.flags["codex_lesson"], "")
	assert_eq(Codex.introduce(found), "")
	screen.open_screen()
	assert_eq(screen._d_name.text, title)
	screen.close_screen()
	GameState.flags.erase("codex_lesson")
	Settings.last_input_pad = true
	assert_string_contains(Codex.introduce(found), Settings.glyph("open_juno"))
	Settings.last_input_pad = prior


class FlightWorld extends Node:
	var objectives: FlightCard


class FlightCard extends Objectives:
	var job := "shuttle"
	var flying := false

	func current() -> Dictionary:
		return {"id": job}

	func guide_off() -> bool:
		return flying


func test_first_find_waits_for_landing_across_continue() -> void:
	var tracker := autofree(Achievements.new()) as Achievements
	var scene := autofree(FlightWorld.new()) as FlightWorld
	var card := autofree(FlightCard.new()) as FlightCard
	tracker.world = scene
	scene.objectives = card
	GameState.stats["junk_removed"] = {"glass": 2}
	var discoveries := Codex.scan()
	assert_eq(tracker._codex_lesson(discoveries), "")
	assert_true(discoveries.is_empty(), "the ordinary toast must not leak into launch")
	assert_eq(GameState.flags.get("codex_lesson"), "junk:glass")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	card.job = "hub_fly_3"
	assert_eq(tracker._codex_lesson([]), "")
	card.job = "hub_wake_3"
	card.flying = true
	assert_eq(tracker._codex_lesson([]), "")
	card.flying = false
	GameState.flags["wren_gantry"] = 2
	assert_eq(tracker._codex_lesson([]), "", "leave room for the rest of the landing report")
	GameState.flags.erase("wren_gantry")
	assert_string_contains(tracker._codex_lesson([]), tr(str(Codex.entry("junk:glass").name)))
	assert_eq(tracker._codex_lesson([]), "")
	assert_false(GameState.flags.has("codex_lesson_pending"))


func test_opening_the_book_during_launch_retires_the_deferred_lesson() -> void:
	var tracker := autofree(Achievements.new()) as Achievements
	GameState.flags["codex_lesson_pending"] = true
	GameState.flags["codex_lesson"] = ""
	assert_eq(tracker._codex_lesson([]), "")
	assert_false(GameState.flags.has("codex_lesson_pending"))
