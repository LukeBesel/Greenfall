extends GutTest
## Reopen Goals from the same flags GameState hands to a save, with the
## workbenches, island hosts, map and story card all absent.
const Guide := preload("res://ui/favour_guide.gd")
const Verdance := preload("res://planet/planets/verdance/favours/rules.gd")
const Rime := preload("res://planet/planets/rime/fun/favour_rules.gd")
const Anvil := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const RimeWords := preload("res://planet/planets/rime/fun/favour_words.gd")
const AnvilWords := preload("res://planet/planets/anvil/fun/favour_words.gd")


class World extends Node:
	var objectives: Objectives
	var goals: Goals
	var orbit: Node
	var hud: Node


var _before: Array


func before_each() -> void:
	_before = [GameState.flags, PlanetCfg.current]


func after_each() -> void:
	GameState.flags = _before[0]
	PlanetCfg.current = _before[1]


func _page(planet: String, flags: Dictionary, count: int) -> GoalsPage:
	PlanetCfg.current = planet
	var fresh = autofree(preload("res://autoload/GameState.gd").new())
	fresh.new_game()
	fresh.flags = flags
	var guide := Guide.new()
	var before := flags.duplicate(true)
	var shown := guide.rows(planet, flags)
	assert_eq(flags, before, "reading makes no records")
	assert_eq(shown.size(), count)
	var data: Dictionary = JSON.parse_string(JSON.stringify(fresh.to_dict()))
	var loaded = autofree(preload("res://autoload/GameState.gd").new())
	loaded.from_dict(data)
	GameState.flags = loaded.flags
	var restored := GameState.flags.duplicate(true)
	var hub: JunoHub = autofree(JunoHub.new())
	hub.world = add_child_autofree(World.new())
	var page: GoalsPage = add_child_autofree(GoalsPage.new(hub))
	page.refresh()
	assert_eq(page._shown_favours, shown, "the same instructions after a reload")
	assert_eq(page._favours_panel.visible, count > 0)
	assert_eq(page._favours.get_child_count(), count)
	assert_eq(page._steps.get_child_count(), 0, "no extra story steps")
	var previous := page._shown_favours
	page.refresh()
	assert_true(is_same(previous, page._shown_favours), "no new list on every poll")
	assert_eq(GameState.flags, restored)
	for i: int in page._favours.get_child_count():
		var row: Dictionary = page._shown_favours[i]
		var line := page._favours.get_child(i)
		var title := line.get_child(0) as Label
		var action := line.get_child(1) as Label
		assert_string_contains(title.text, HubPlan.hub_name(planet, row["site"]))
		assert_string_contains(title.text, row["title"])
		assert_ne(action.text, "")
		assert_eq(action.text, row["action"])
		assert_eq(action.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	return page


func _action(page: GoalsPage, site: int) -> String:
	for row: Dictionary in page._shown_favours:
		if row["site"] == site:
			return row["action"]
	return ""


func test_verdance_shows_an_available_step_after_independent_tasks() -> void:
	var flags := {}
	for site: int in range(1, 7):
		var job := Verdance.for_site(site)
		for i: int in 4:
			var choices := Verdance.choices(job, Verdance.record(flags, job))
			var pick: Dictionary = choices.back()
			assert_true(Verdance.take(flags, job, int(pick["at"]), str(pick["id"])))
	var page := _page("verdance", flags, 6)
	for site: int in range(1, 7):
		var job := Verdance.for_site(site)
		var valid := Verdance.choices(job, Verdance.record(flags, job))
		assert_eq(_action(page, site), tr(str(valid[0]["prompt"])))
		Verdance.record(GameState.flags, job)["done"] = true
	page.refresh()
	assert_false(page._favours_panel.visible)
	assert_eq(page._favours.get_child_count(), 0)


func test_rime_halfway_preserves_the_crate_in_hand_and_names_its_destination() -> void:
	var paths := {"brood": [0], "lamps": [0], "beans": [0, 1], "crates": [0, 2, 0],
		"supper": [0, 2], "vanes": [0, 1, 0]}
	var records := {}
	for key: String in paths:
		var row: Array = Rime.FIRST[key].duplicate()
		for k: int in paths[key]:
			assert_true(Rime.move(key, row, k))
		records[key] = {"row": row}
	var page := _page("rime", {"rime_fun_favours": records}, 6)
	var labels := RimeWords.new()
	var what := labels.action("crates", records["crates"]["row"], 1)
	assert_eq(_action(page, 9), tr("Stand %d  ·  %s") % [2, what])
	assert_string_contains(_action(page, 1), tr("put the duckling in the tub"))
	assert_string_contains(_action(page, 10), tr("pack soup"))
	GameState.flags["rime_fun_favours"]["supper"]["row"][1] = 1
	page.refresh()
	assert_string_contains(_action(page, 10), tr("pack bread"))


func test_anvil_uses_the_work_at_each_bench_and_ignores_a_call() -> void:
	var moves := {4: [0, 0], 6: [0, 2], 8: [0], 9: [0], 11: [0, 1, 2], 14: [1, 0, 0]}
	var records := {}
	for site: int in moves:
		var p := Anvil.start(site)
		for k: int in moves[site]:
			p = Anvil.advance(site, p, k)
		records[str(site)] = {"begun": true, "work": p}
	var page := _page("anvil", {"anvil_fun": {"favours": records}}, 6)
	assert_eq(_action(page, 11), AnvilWords.prompt(11, [2, 0], 1, true))
	assert_eq(_action(page, 14), AnvilWords.prompt(14, [0, 2, 0], 2, true))
	assert_eq(_action(page, 4), AnvilWords.prompt(4, [4], 2, true))
	GameState.flags["anvil_fun"]["favours"]["4"] = {"called": true}
	page.refresh()
	assert_eq(_action(page, 4), "")
	assert_eq(page._favours.get_child_count(), 5)


func test_tidewell_after_the_radio_moves_on_and_without_the_note() -> void:
	# A player can use the props before reading the board. None of these
	# records has "read", and "open" has expired since the visit.
	var jobs := {
		"bottles": {"begun": true, "cranks": 1, "water": [2, 0, 1, 2, 3]},
		"crab": {"begun": true, "m": 21.0, "waved": 1},
		"seamark": {"begun": true, "pile": [[2, 0], [1, 3.14], [3, 0.8]]},
		"sign": {"begun": true, "fields": [[1, 1], [], [2, 0]]},
		"pipe": {"begun": true, "bare": true},
		"lantern": {"begun": true, "turns": [6, 6, 6]},
		"terns": {"begun": true, "named": [0, 2]},
		"phone": {"begun": true, "found": 2, "open": [0, 3]}
	}
	var page := _page("tidewell", {"tw_fun": {"favours": {"open": "", "idle": 3600, "favs": jobs}}}, 8)
	assert_eq(_action(page, 6), tr("crank the horn"))
	assert_eq(_action(page, 2), tr("shut the valve"))
	assert_string_contains(_action(page, 1), "2/3")
	assert_string_contains(_action(page, 3), "3/6")
	assert_string_contains(_action(page, 11), "2/3")
	assert_eq(_action(page, 9), tr("Turn your back to the post with two studs."))
	assert_eq(_action(page, 7), tr("Choose the card that matches the shadow."))
	var live: Dictionary = GameState.flags["tw_fun"]["favours"]["favs"]
	live["phone"]["found"] = 3
	live["sign"]["fields"][1] = [0, 2]
	live["pipe"]["done"] = true
	page.refresh()
	assert_eq(_action(page, 11), tr("pick up the phone"))
	assert_eq(_action(page, 1), tr("hang up the sign"))
	assert_eq(_action(page, 2), "")


func test_ochre_present_or_absent_and_a_tie_that_must_be_undone() -> void:
	var flags := {
		"ochre_favour_2": [1, 0, 3, 4], "ochre_favour_3": [3, 3, 5, 1],
		"ochre_favour_4": [1, 1, 0, 0, 0], "ochre_favour_5": [1, 0, 0, 0, 2],
		"ochre_favour_6": [1, 1, 1], "ochre_favour_7": [0, 1, 2, 0, 3, 4, 0]
	}
	if not ResourceLoader.exists(Guide.OCHRE) or not ResourceLoader.exists(Guide.OCHRE_WORDS):
		_page("ochre", flags, 0)
		return
	var page := _page("ochre", flags, 6)
	var word_script := load(Guide.OCHRE_WORDS) as GDScript
	var words: RefCounted = word_script.new()
	var expected := {2: 2, 3: 2, 4: 2, 5: 2, 6: 1, 7: 0}
	for site: int in expected:
		var p: Array = flags["ochre_favour_%d" % site]
		var k: int = expected[site]
		var prompt: String = words.call("action", site, p, k)
		assert_eq(_action(page, site), tr("Stand %d  ·  %s") % [k + 1, prompt])
	GameState.flags["ochre_favour_7"] = [0, 1, 2, 3, 4, 0, 2, 4, 1, 3, 0]
	page.refresh()
	assert_eq(_action(page, 7), "")


func test_no_spoilers_from_placements_or_an_unanswered_radio_call() -> void:
	var jobs := {
		"bottles": {"begun": true, "water": [4, 3, 5, 0, 1]},
		"lantern": {"begun": true, "turns": [5, 8, 3]},
		"sign": {"begun": true, "fields": [[], [], []]},
		"phone": {"begun": true, "open": [], "in": 4},
		"pipe": {"begun": true, "read": true, "done": true}
	}
	var page := _page("tidewell", {"tw_fun": {"favours": {"open": "bottles", "favs": jobs}}}, 0)
	GameState.flags["tw_fun"]["favours"]["favs"]["bottles"]["read"] = true
	page.refresh()
	assert_eq(_action(page, 6), tr("crank the horn"))
	PlanetCfg.current = "rime"
	page.refresh()
	assert_false(page._favours_panel.visible)
	var reader := Guide.new()
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_true(reader.rows(planet, {}).is_empty())
		assert_true(reader.rows(planet, {"verdance_favours": {"vf_piano": {"steps": ["unknown"]}},
			"rime_fun_favours": {"crates": {"row": [1, null, 2]}, "supper": {"row": [0, 2, 0]}}, "anvil_fun": {"favours": null},
			"ochre_favour_4": [99], "tw_fun": {"favours": {"favs": {"phone": null}}}}).is_empty())
