extends GutTest
## Tidewell's story data (data/planets/tidewell/): the route, chapters, base hints and story block
## read straight from their files, so they hold with or without the per-planet folder loader.

const DIR: String = "res://data/planets/tidewell/"
const HUB_KEYS: Array[String] = ["hubs_seen", "hubs_woken", "rocket_tier"]
const HUB_PREFIXES: Array[String] = ["hub_fly_", "hub_wake_", "rocket_tier_"]
## Save keys older saves stand on: they stay, in this order.
const LEGACY_STORY: Array[String] = ["tw_pad", "tw_salt", "tw_dredger", "tw_hex25", "tw_base3", "tw_crew10",
	"tw_pct10", "tw_dredger_3", "tw_pct15", "tw_pct20", "tw_pct25"]
# The third Dredger is now in the story. The old sea20 key is now the 40% survey.
# Preserve the drive and paid survey marks, without fixing the positions of side jobs.
const LEGACY_GOALS: Array[String] = ["tw_drive_6", "tw_pct30", "tw_sea20", "tw_sea50",
	"tw_g_pct60", "tw_g_pct70", "tw_sea75", "tw_g_pct90", "tw_sea100"]


func _read(file: String) -> Dictionary:
	var txt: String = FileAccess.get_file_as_string(file)
	assert_ne(txt, "", file + " exists")
	var d: Variant = JSON.parse_string(txt)
	assert_true(d is Dictionary, file + " is a JSON object")
	return d if d is Dictionary else {}


func _route() -> Dictionary:
	return _read(DIR + "route.json")


func _steps(list: Array) -> Array:
	return list.filter(func(d: Dictionary) -> bool: return d.has("id"))


## The whole route in card order: story steps, then goals.
func _all_steps() -> Array:
	var r: Dictionary = _route()
	return _steps(r.get("objectives", [])) + _steps(r.get("goals", []))


func _hubs() -> Array:
	return _read(DIR + "planet.json").get("hubs", [])


func test_step_ids_are_unique_and_keep_the_save_keys() -> void:
	var seen: Dictionary = {}
	for d: Dictionary in _all_steps():
		assert_false(seen.has(d["id"]), "id used twice: %s" % d["id"])
		seen[d["id"]] = true
	var story: Array = _steps(_route()["objectives"]).map(func(d: Dictionary) -> String: return d["id"])
	var at: int = -1
	for id: String in LEGACY_STORY:
		assert_gt(story.find(id), at, "%s keeps its place" % id)
		at = story.find(id)
	var goals: Array = _steps(_route()["goals"]).map(func(d: Dictionary) -> String: return d["id"])
	assert_eq(Chapters.goal_ids("tidewell"), goals, "the card reads every goal in file order")
	assert_eq(goals.find("tw_drive_6"), 0, "the drive for Rime is the first goal")
	at = -1
	for id: String in LEGACY_GOALS:
		assert_gt(goals.find(id), at, "%s keeps its place between the old milestones" % id)
		at = goals.find(id)


func test_every_step_has_card_text_and_a_known_type() -> void:
	var types: Array[String] = ["stat", "robot", "hub_level", "tower", "planet_pct", "flag", "tier"]
	for d: Dictionary in _all_steps():
		for k: String in ["text", "short", "type", "target"]:
			assert_true(d.has(k), "%s has %s" % [d["id"], k])
		assert_true(types.has(str(d["type"])), "%s type %s" % [d["id"], d["type"]])
		assert_lte(str(d["short"]).length(), 32, "%s short fits the card" % d["id"])
		if d["id"] != "tw_drive_6":  # its why is data/story_reasons.json by_id
			assert_ne(str(d.get("desc", "")), "", "%s has a why" % d["id"])
		assert_false((d.get("lines", []) as Array).is_empty(), "%s has a line" % d["id"])
	for g: Dictionary in _steps(_route()["goals"]):
		assert_true(g.get("reward") is Dictionary, "%s pays a reward" % g["id"])
		assert_false(str(g["text"]).contains("Verdance"), g["id"])


func test_no_step_that_planet_smoke_rejects() -> void:
	# planet/sites/planet_smoke.gd: only the generated hub steps may be hub steps.
	for d: Dictionary in _all_steps():
		var id: String = str(d["id"])
		for pre: String in HUB_PREFIXES:
			assert_false(id.begins_with(pre), "%s reads as a generated hub step" % id)
		assert_false(str(d.get("type", "stat")) == "stat" and HUB_KEYS.has(str(d.get("key", ""))),
			"%s is keyed %s" % [id, d.get("key", "")])
	var chain: Array = PlanetSteps.objectives([], "tidewell")
	var hub_steps: Array = chain.filter(func(d: Dictionary) -> bool: return PlanetSteps.is_hub_step(d))
	assert_eq(hub_steps.size(), PlanetSteps.steps_for("tidewell").size(), "the card has exactly the generated hub steps")
	assert_eq(PlanetSteps.goals([], "tidewell").filter(func(d: Dictionary) -> bool: return PlanetSteps.is_hub_step(d)), [])


func test_percent_targets_rise_and_the_story_stops_at_the_gate() -> void:
	var prior: float = 0.0
	var story_last: float = 0.0
	var story: Array = _steps(_route()["objectives"])
	for d: Dictionary in _all_steps():
		if d["type"] != "planet_pct":
			continue
		var t: float = float(d["target"])
		assert_gt(t, prior, "%s moves forward" % d["id"])
		prior = t
		var label: String = "%d%%" % roundi(t * 100.0)
		assert_string_contains(str(d["text"]), label)
		assert_string_contains(str(d["short"]), label)
		if story.has(d):
			story_last = t
	assert_almost_eq(story_last, Homeward.leave_pct(2), 0.0001, "the story ends where Rime opens")
	assert_almost_eq(prior, 1.0, 0.0001, "the goals go on to a clean planet")


func test_island_tasks_fit_the_actual_yards_and_unlocks() -> void:
	var g: Dictionary = {}
	for d: Dictionary in _steps(_route()["goals"]):
		g[d["id"]] = d
	var level := int(g["tw_g_base_5"]["target"])
	var levels: Array = Economy.read_json("res://data/hub.json")["levels"]
	assert_true(levels.any(func(d: Dictionary) -> bool: return int(d["level"]) == level))
	assert_gte(level, int(Economy.read_json("res://data/decor.json")["unlock_hub_level"]))
	var cap := Fleet.crew_cap_at(level)
	assert_lte(int(g["tw_g_dredgers_6"]["target"]), cap)
	var crew := int(g["tw_g_crew_25"]["target"])
	assert_lte(crew, 3 * cap, "Dredgers, Scoopies and Haul Bugs alone suffice")
	var cells := GlobeSpec.cells_for(int(GlobeSpec.of("tidewell")["frequency"]))
	assert_lte(crew, BotFabricator.cap_for_cells(cells))
	var finds: Dictionary = {}
	for item: Dictionary in Treasures.others("tidewell"):
		assert_lt(int(item["site"]), _hubs().size(), str(item["id"]))
		finds[item["id"]] = true
	var first_find := int(g.get("tw_g_left_4", {}).get("target", 0))
	assert_between(first_find, 1, int(g["tw_g_left_9"]["target"]) - 1, "the first keepsakes are a smaller job")
	assert_gte(finds.size(), int(g["tw_g_left_9"]["target"]))
	var things: Array = Economy.read_json("res://planet/planets/tidewell/fun_catch.json")["things"]
	assert_between(int(g["tw_g_catches_3"]["target"]), 1, int(g["tw_g_catches_7"]["target"]) - 1)
	assert_lte(int(g["tw_g_catches_7"]["target"]), things.size(), "the sea holds as many")
	var animals: Array = Economy.read_json("res://data/planets/tidewell/fauna.json")["species"]
	var easy: int = animals.filter(func(d: Dictionary) -> bool: return d["where"] != "own" and float(d.get("min_planet", 0.0)) <= 0.4).size()
	assert_lte(int(g["tw_g_animals_6"]["target"]), easy, "land and shore have as many by 40%")
	assert_lte(int(g["tw_g_photos_4"]["target"]), easy)
	assert_lt(int(g["tw_g_dredger_mk"]["target"]), Economy.robot_tiers.size())
	var run: Node = autofree(load("res://planet/planets/tidewell/mail_run.gd").new())
	assert_null(run.call("trail_target", g["tw_g_catches_3"]), "a robot hauls it up wherever Lumi is: no marker")
	assert_eq(run.call("trail_site", g["tw_g_catches_3"]), -1)
	var fitting: Dictionary = g.get("tw_g_robot_part", {})
	assert_eq(str(fitting.get("key", "")), "builder_parts_fitted", "the Locker job still counts fitted parts")
	for lock: Array in Homeward.planet_def(Homeward.planet_index("tidewell"))["needs_tech"]:
		var tech := Homeward.tech_def(str(lock[0]))
		var card: Dictionary = g["tw_g_pct90" if float(lock[1]) < 0.9 else "tw_sea100"]
		assert_string_contains(str(card["why"]), str(tech["name"]))
		assert_string_contains(str(card["why"]), str(tech["planet"]).capitalize())
		assert_string_contains(str(card["why"]), "%d%%" % roundi(100.0 * float(tech["at"])))


func test_route_is_as_long_as_verdances() -> void:
	var card: Array = PlanetSteps.objectives([], "tidewell")
	assert_gte(card.size(), 24, "story steps with the hub steps filled in: %d" % card.size())
	assert_gte(card.size() + PlanetSteps.goals([], "tidewell").size(), 26)


func test_tower_comes_before_wrens_first_line() -> void:
	var story: Array = _steps(_route()["objectives"])
	var tower: int = -1
	for i: int in story.size():
		if story[i]["type"] == "tower" and int(story[i]["target"]) == 1:
			tower = i
	assert_between(tower, 1, 3, "the signal tower is an early step")
	for i: int in story.size():
		if i <= tower:
			var id: String = str(story[i]["id"])
			assert_false(bool(story[i].get("radio", false)), id)
			var ln: String = str((_read(DIR + "story.json").get("juno", {}) as Dictionary).get(id, ""))
			assert_ne(ln, "", "%s has Juno's line in story.json" % id)
			assert_false(ln.contains("I'm") or ln.contains("I'll") or ln.contains("I "), "%s: no first person before the tower" % id)


func test_optional_bases_each_have_a_step() -> void:
	var by_site: Dictionary = {}
	for g: Dictionary in _steps(_route()["objectives"]) + _steps(_route()["goals"]):
		if g["type"] == "flag" and g.has("site"):
			assert_eq(str(g["key"]), "hub_woken_%d" % int(g["site"]), g["id"])
			by_site[int(g["site"])] = g
	for h: Dictionary in _hubs():
		if int(h["order"]) > HubPlan.main_total("tidewell"):
			assert_true(by_site.has(int(h["site"])), "%s has a goal" % h["name"])
			assert_string_contains(str(by_site[int(h["site"])]["desc"]), str(h["name"]))
			assert_string_contains(str(by_site[int(h["site"])]["desc"]), str(h["landmark"]["name"]))
	assert_eq(by_site.size(), 12 - HubPlan.main_total("tidewell"), "a base on the main path has the generated steps, not one of its own")


func test_chapters_start_at_real_steps_in_route_order() -> void:
	var chapters: Array = _read(DIR + "chapters.json").get("chapters", [])
	assert_between(chapters.size(), 5, 20)
	var timeline: Array = PlanetSteps.objectives([], "tidewell").map(func(d: Dictionary) -> String: return str(d["id"]))
	timeline.append_array(_steps(_route()["goals"]).map(func(d: Dictionary) -> String: return str(d["id"])))
	var own: Array = _all_steps().map(func(d: Dictionary) -> String: return str(d["id"]))
	var ids: Dictionary = {}
	var at: int = -1
	for c: Dictionary in chapters:
		for k: String in ["id", "title", "starts_at", "line", "done"]:
			assert_ne(str(c.get(k, "")), "", "chapter has %s" % k)
		assert_false(ids.has(c["id"]), "chapter id used twice: %s" % c["id"])
		ids[c["id"]] = true
		var s: String = str(c["starts_at"])
		var hub_step: bool = false
		for n: int in range(2, HubPlan.main_total("tidewell") + 1):
			hub_step = hub_step or s == "hub_fly_%d" % n or s == "hub_wake_%d" % n
		assert_true(own.has(s) or hub_step, "%s starts at a real step (%s)" % [c["id"], s])
		assert_gt(timeline.find(s), at, "%s comes after the chapter before" % c["id"])
		at = timeline.find(s)
		assert_lt(str(c["line"]).length(), 70, c["id"])
		assert_lt(str(c["done"]).length(), 70, c["id"])
	assert_eq(str(chapters[0]["starts_at"]), timeline[0], "the first chapter starts with the route")


func test_every_base_has_a_hint_and_a_reason() -> void:
	var hubs: Array = _hubs()
	assert_eq(hubs.size(), 12)
	for i: int in hubs.size():
		var h: Dictionary = hubs[i]
		assert_eq(int(h["site"]), i)
		assert_ne(str(h.get("hint", "")), "", "%s hint" % h["name"])
		if i >= 1:
			assert_ne(str(h.get("reason", "")), "", "%s reason" % h["name"])
		for k: String in ["id", "name", "prefab", "order", "landmark"]:
			assert_true(h.has(k), "%s keeps %s" % [h["name"], k])
		for k: String in ["hint", "reason", "desc"]:
			assert_false(str(h.get(k, "")).to_lower().contains("industrial"), "%s %s" % [h["name"], k])
		assert_ne(str(h.get("town", "")), "industrial", "%s is not an industrial town" % h["name"])


func test_story_block_keeps_the_arc_and_adds_the_finish() -> void:
	var s: Dictionary = _read(DIR + "story.json")
	var arc: Dictionary = (_read("res://data/story_arc.json")["planets"] as Dictionary)["tidewell"]
	for k: String in arc:
		assert_eq(s.get(k), arc[k], "story.json keeps %s" % k)
	for k: String in ["letter", "three_quarters", "finish"]:
		assert_false((s.get(k, []) as Array).is_empty(), k)
	assert_ne(str(s.get("finish_toast", "")), "")


func test_no_line_is_said_twice() -> void:
	var lines: Array[String] = []
	for d: Dictionary in _all_steps():
		for ln: String in d.get("lines", []):
			lines.append(ln)
	for c: Dictionary in _read(DIR + "chapters.json").get("chapters", []):
		lines.append(str(c["line"]))
		lines.append(str(c["done"]))
	var s: Dictionary = _read(DIR + "story.json")
	for k: String in ["half", "arrive", "leave", "letter", "three_quarters", "finish"]:
		for ln: String in s.get(k, []):
			lines.append(ln)
	for h: Dictionary in _hubs():
		for k: String in ["hint", "reason"]:
			if h.has(k):
				lines.append(str(h[k]))
	var why: Dictionary = _read(DIR + "story.json").get("steps", {})
	for k: String in why:
		lines.append(str(why[k]["why"]))
	var seen: Dictionary = {}
	for ln: String in lines:
		assert_false(seen.has(ln), "said twice: " + ln)
		seen[ln] = true
	assert_gte(lines.size(), 60)
	# Not Verdance's lines either.
	for d: Dictionary in Economy.read_json("res://data/objectives.json").get("objectives", []):
		for ln: String in d.get("lines", []):
			assert_false(seen.has(ln), "Verdance says it too: " + ln)


# --- The end of the story (planet/planets/tidewell/harbour_answer.gd) --------------------------------

func test_the_story_ends_with_the_reply_after_the_last_island() -> void:
	var card: Array = PlanetSteps.objectives([], "tidewell")
	var ids: Array = card.map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_eq(ids.slice(-2), ["tw_answer", "tw_pct25"], "the reply, then the mark that opens Rime")
	assert_gt(ids.find("tw_answer"), ids.find("hub_wake_%d" % HubPlan.main_total("tidewell")), "after the last island")
	var said: Dictionary = _read(DIR + "story.json")
	assert_gt((said["answer"] as Array).size(), 1)
	assert_ne(str(said["answer_toast"]), "")


func test_the_tower_takes_the_reply_only_while_the_card_asks() -> void:
	var old: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase("tw_harbour_answered")
	var src := GDScript.new()
	src.source_code = "extends Node\nvar interactables\nvar objectives\nvar wren\n"
	src.reload()
	var world: Node = src.new()
	add_child_autofree(world)
	var use := Interactables.new()
	world.add_child(use)
	world.set("interactables", use)
	var tower := SignalTower.new()
	tower.name = "SignalTower"
	world.add_child(tower)
	var steps := Objectives.new()
	autofree(steps)
	steps.revealed = true
	steps.chain = PlanetSteps.objectives([], "tidewell")
	world.set("objectives", steps)
	var reply: Node = (load("res://planet/planets/tidewell/harbour_answer.gd") as GDScript).new()
	world.add_child(reply)
	reply.call("_process", 0.1)
	assert_eq(use.count(), 1, "the tower has the reply to give")
	steps.step = steps.chain.size() - 3
	assert_false(reply.call("open"), "not before its step")
	steps.step = steps.chain.size() - 2
	assert_true(reply.call("open"))
	assert_eq(steps.value_of(steps.current()), 0.0)
	reply.set("hubs", [Vector3.UP, Vector3.RIGHT, Vector3.BACK] as Array[Vector3])
	var plan: Variant = GameState.orbit.get("hub_plan")
	GameState.orbit["hub_plan"] = {"1": {"woken": true}, "2": {"woken": false}}
	assert_eq(reply.call("replying"), [1] as Array[int], "only islands awake answer")
	reply.call("answer")
	reply.call("answer")
	assert_false(GameState.flags.get("tw_harbour_answered", false), "a quit on the way leaves it to be done")
	for c: Node in reply.get_children():  # Esc: the reply still counts
		if c is Cine:
			(c as Cine).skipped = true
	await wait_seconds(1.6)
	assert_true(GameState.flags.get("tw_harbour_answered", false))
	assert_eq(steps.value_of(steps.current()), 1.0, "the step is done")
	assert_false(reply.call("open"), "asked once")
	if plan == null:
		GameState.orbit.erase("hub_plan")
	else:
		GameState.orbit["hub_plan"] = plan
	GameState.flags = old
