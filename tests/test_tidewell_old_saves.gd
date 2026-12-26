extends GutTest
## Tidewell saves from before the mail, the song, the forest and the outer islands joined the story:
## the card stands at the first new chapter, asks for nothing that was done, and pays nothing twice.
## Leaving in the middle of a chapter and coming back is played by tools/tw_travel_preview.gd.

const NEW: Array[String] = ["tw_mail_", "tw_song_", "tw_grove_"]

var _saved: Array


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies, HubPlan.active_planet, PlanetCfg.current]
	HubPlan.active_planet = "tidewell"
	PlanetCfg.current = "tidewell"
	GameState.stats = {}
	GameState.orbit = {"hub_plan": {"0": {"seen": true, "base": 0}}}
	GameState.currencies = {"cubes": BigNum.from_float(500.0), "parts": BigNum.from_float(5.0)}


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.orbit = _saved[2]
	GameState.currencies = _saved[3]
	HubPlan.active_planet = _saved[4]
	PlanetCfg.current = _saved[5]
	HubPlan.reload()


## The route as it was: nine bases on the story, then the answer (with or without the mail before it,
## in one piece behind base 9).
func _route(mail: bool) -> Array:
	var ids: Array = PlanetSteps.objectives([], "tidewell").map(func(d: Dictionary) -> String: return str(d["id"])).filter(func(id: String) -> bool:
		if id in ["hub_fly_10", "hub_wake_10", "hub_fly_11", "hub_wake_11", "hub_fly_12", "hub_wake_12"]:
			return false
		return not NEW.any(func(pre: String) -> bool: return id.begins_with(pre)))
	var at: int = ids.find("tw_dredger_4") + 1
	for d: Dictionary in PlanetSteps.objectives([], "tidewell"):
		if mail and str(d["id"]).begins_with("tw_mail_"):
			ids.insert(at, str(d["id"]))
			at += 1
	return ids


func _awake(sites: Array) -> void:
	for site: int in sites:
		HubPlan.state(site)["seen"] = true
		HubPlan.state(site)["woken"] = true
	GameState.stats["hubs_seen"] = sites.size()
	GameState.stats["hubs_woken"] = sites.size()


func _load(mail: bool, at: String) -> Objectives:
	var ids: Array = _route(mail)
	GameState.flags = {"objectives_v2": true, "objectives_v3": true, "onboard_brief": true, "signal_tower": 1, "rocket_tier": 7,
		"route_ids": ids, "objective_step": ids.find(at) if at != "" else ids.size()}
	return _again()


func _again() -> Objectives:
	return add_child_autofree(Objectives.new())


func _money() -> Array:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


func test_a_save_between_the_last_base_and_the_radio_goes_to_the_mail_boat() -> void:
	_awake(range(1, 9))
	var card: Objectives = _load(false, "tw_answer")
	assert_eq(card.current()["id"], "tw_mail_boat")
	assert_eq(_money(), [500.0, 5.0], "nothing is paid for what was done before")
	assert_eq(_again().current()["id"], "tw_mail_boat", "and it stays there")


## The boat's round stood after base 9 as one piece. Asked for base 9, such a save is sent to the boat
## first and sails the legs in their order.
func test_a_save_from_before_the_mail_was_split_starts_with_the_boat() -> void:
	_awake(range(1, 8))
	var card: Objectives = _load(true, "hub_wake_9")
	assert_eq(card.current()["id"], "tw_mail_boat")
	var seen: Array = []
	while seen.size() < 12 and str(card.current()["id"]) != "hub_fly_9":
		var def: Dictionary = card.current()
		seen.append(def["id"])
		GameState.stats[def["key"]] = 99
		card._catch_up()
	assert_eq(seen.slice(0, 5), ["tw_mail_boat", "tw_mail_reef", "tw_mail_quay", "tw_mail_ferry", "tw_mail_barge"])
	assert_does_not_have(seen, "hub_wake_8", "a base that is awake is not asked for")


## In the middle of the round, at the leg to Pim's Hill, all bases to the ninth awake: it goes on there.
func test_a_save_in_the_middle_of_the_round_goes_on_with_its_leg() -> void:
	_awake(range(1, 9))
	GameState.stats = {"hubs_seen": 8, "hubs_woken": 8, "tw_mail_boat": 1, "tw_mail_leg_1": 8, "tw_mail_leg_2": 8, "tw_mail_leg_3": 7, "tw_mail_leg_4": 9, "tw_mail_leg_5": 2}
	assert_eq(_load(true, "tw_mail_hill").current()["id"], "tw_mail_hill")


func test_a_save_after_the_first_mail_round_goes_to_tern_rocks() -> void:
	_awake(range(1, 9))
	GameState.orbit["rocket_owned"] = true
	var card: Objectives = _load(true, "tw_answer")
	assert_eq(card.current()["id"], "hub_fly_10")
	assert_eq(card.flight_destination(card.current()), HubPlan.hub_name("tidewell", 9))


func test_bases_that_are_awake_are_not_asked_for() -> void:
	_awake(range(1, 12))
	var card: Objectives = _load(false, "tw_answer")
	assert_eq(card.current()["id"], "tw_mail_boat")
	for d: Dictionary in card.chain:
		if PlanetSteps.is_hub_step(d) and d["key"] != "rocket_tier":
			assert_gte(card.value_of(d), card.target_of(d), "%s is met" % d["id"])
	for id: String in _route(true).filter(func(s: String) -> bool: return s.begins_with("tw_mail_")):
		GameState.stats[_def(card, id)["key"]] = 99
	card.step = _at(card, "tw_mail_home")
	card.complete()
	assert_eq(card.current()["id"], "tw_song_boat", "after the letters the card goes past both islands at once")
	assert_eq(_money(), [500.0, 5.0], "their gifts came when they woke")


## The radio was answered before the outer islands and the boat's later chapters came: those chapters
## are left out, and after Sunk Pier the card goes on to Far Rig without showing each of their steps.
func test_chapters_that_are_left_out_do_not_come_up_one_by_one() -> void:
	_awake(range(1, 11))
	GameState.flags["tw_harbour_answered"] = true
	var card: Objectives = _load(true, "")
	GameState.flags["tw_harbour_answered"] = true
	for d: Dictionary in card.chain:
		if d.has("trail"):
			GameState.stats[d["key"]] = int(d["target"])
	card.step = _at(card, "hub_wake_11")
	card.complete()
	assert_eq(card.current()["id"], "hub_fly_12")
	_awake(range(1, 12))
	card.step = _at(card, "hub_wake_11")
	card.complete()
	assert_eq(card.current()["id"], "tw_pct25", "with Far Rig awake only the clean share for the way onward is left")


## One of the three woken as a side base: only the two others are asked for, each by its own name.
func test_one_side_base_awake() -> void:
	for site: int in [9, 10, 11]:
		_awake(range(1, 9) + [site])
		var card: Objectives = _load(true, "tw_answer")
		assert_eq(card.current()["id"], "tw_song_boat" if site == 9 else "hub_fly_10", "site %d is awake" % site)
		for other: int in [9, 10, 11]:
			var wake: Dictionary = _def(card, "hub_wake_%d" % (other + 1))
			assert_eq(card.value_of(wake) >= card.target_of(wake), other == site, "%d awake, %s" % [site, wake["id"]])
		GameState.orbit = {"hub_plan": {"0": {"seen": true, "base": 0}}}


func test_the_goals_that_became_story_steps_do_no_harm() -> void:
	_awake(range(1, 9))
	var card: Objectives = _load(true, "")
	GameState.flags["goals_done"] = ["tw_drive_6", "tw_sea20", "tw_tern_rocks", "tw_sunk_pier", "tw_far_rig"]
	var goals: Array = PlanetSteps.goals([], "tidewell").map(func(d: Dictionary) -> String: return str(d["id"]))
	for id: String in ["tw_tern_rocks", "tw_sunk_pier", "tw_far_rig"]:
		assert_does_not_have(goals, id)
	assert_eq(card.current()["id"], "hub_fly_10")


func test_a_step_that_is_gone_from_the_route_leaves_a_card() -> void:
	_awake(range(1, 9))
	var ids: Array = _route(false)
	ids.insert(ids.find("tw_answer"), "tw_tern_rocks")
	GameState.flags = {"objectives_v2": true, "objectives_v3": true, "onboard_brief": true, "signal_tower": 1, "rocket_tier": 7,
		"route_ids": ids, "objective_step": ids.find("tw_tern_rocks")}
	assert_eq(_again().current()["id"], "tw_mail_boat")


## Old ground whose sea has no way for the boat: the boat's chapters are left out.
class World extends Node:
	var objectives: Objectives


func _leave_out(card: Objectives, chapters: Array) -> void:
	var world: World = add_child_autofree(World.new())
	world.objectives = card
	for file: String in chapters:
		var run: Node = (load("res://planet/planets/tidewell/%s.gd" % file) as GDScript).new()
		run.set_process(false)
		world.add_child(run)
		run.call("_skip")


func test_a_ferry_that_is_left_out_is_passed_at_once() -> void:
	_awake(range(1, 11))
	var card: Objectives = _load(true, "tw_answer")
	card.step = _at(card, "tw_lost_log")
	_leave_out(card, ["lost_run"])
	assert_eq(card.current()["id"], "tw_answer")


func test_chapters_left_out_before_their_turn_are_passed_when_it_comes() -> void:
	_awake(range(1, 11))
	var card: Objectives = _load(true, "tw_answer")
	card.step = _at(card, "hub_wake_11")
	_leave_out(card, ["song_run", "grove_run", "lost_run"])
	assert_eq(card.current()["id"], "hub_wake_11", "not before the island is done")
	card.complete()
	assert_eq(card.current()["id"], "hub_fly_12", "none of their cards comes up")


func _at(card: Objectives, id: String) -> int:
	return card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find(id)


func _def(card: Objectives, id: String) -> Dictionary:
	return card.chain[_at(card, id)]
