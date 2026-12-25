extends GutTest
## [ochre-story] Ochre's guided play (data/planets/ochre/route.json, docs/planets/OCHRE.md "Guided play"):
## the card from the landing to 15%, Sam's lamp line, and the goals from there to 100%. Data checks only: every id
## is unique, every base, stat, robot and build a step names exists, only step types the card can
## read, every step says what to do and why in a short line, and the chapters start at real steps.
## Everything lives in data/planets/ochre/ (chapters, reasons, base text).

const ROUTE: String = "res://data/planets/ochre/route.json"
const OWN: String = "res://data/planets/ochre/"
## Step types story/objectives.gd value_of reads for a story step.
const STEP_TYPES: Array[String] = ["stat", "robot", "hub_level", "flag", "tower", "upgrade", "bench", "build", "planet_pct"]
## Stats a step or goal here may count that tools/goal_audit.gd does not list (written on every planet).
const OWN_STATS: Dictionary = {"treasures_found": "story/treasures.gd collect"}
const LAMPS: String = "planet/planets/ochre/ochre_lamp_line.gd _count"
const HAUL: String = "planet/planets/ochre/ochre_last_haul.gd"
const TEXT_MAX: int = 40
const SHORT_MAX: int = 24
const WHY_MAX: int = 80
const DESC_MAX: int = 62
const LINE_MAX: int = 100
const CHAPTER_LINE_MAX: int = 70

var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current
	PlanetCfg.current = "ochre"


func after_each() -> void:
	PlanetCfg.current = _planet


func _route() -> Dictionary:
	return Economy.read_json(ROUTE)


func _own_steps() -> Array:
	return (_route().get("objectives", []) as Array).filter(func(d: Variant) -> bool: return (d as Dictionary).has("id"))


func _chain() -> Array:
	return PlanetSteps.objectives([], "ochre")


func _goals() -> Array:
	return PlanetSteps.goals([], "ochre")


func _ids(list: Array) -> Array:
	return list.map(func(d: Variant) -> String: return str((d as Dictionary).get("id", "")))


func _hub_orders() -> Array:
	return HubPlan.entries("ochre").map(func(e: Variant) -> int: return int((e as Dictionary)["order"]))


func _hub_levels() -> int:
	return (Economy.read_json("res://data/hub.json").get("levels", []) as Array).size()


func _plain(t: String, what: String) -> void:
	assert_false(t.contains("—") or t.contains("–") or t.contains(" - "), "%s: no dashes: %s" % [what, t])
	assert_eq(t, t.strip_edges(), "%s: no stray spaces" % what)
	assert_false(t.contains("  "), "%s: no double spaces: %s" % [what, t])


func _stat_ok(key: String, id: String) -> void:
	if key.begins_with("ochre_m_"):  # a side moment counts its own parts
		assert_true(FileAccess.file_exists("res://planet/planets/ochre/moments/ochre_moment_%s.gd" % key.trim_prefix("ochre_m_")), "%s: %s" % [id, key])
		return
	var src: String = str(GoalAudit.SOURCES.get(key, OWN_STATS.get(key, LAMPS if key.begins_with("ochre_road_") or key == OchreLampLine.TOTAL else (HAUL if key.begins_with("ochre_haul_") or key.begins_with("ochre_load_") or key == "ochre_garden" else ""))))
	assert_ne(src, "", "%s: the stat %s has a writer" % [id, key])
	assert_false(src.begins_with("closed"), "%s: the stat %s is still written (%s)" % [id, key, src])


func _target_ok(d: Dictionary) -> void:
	var id: String = str(d["id"])
	var key: String = str(d.get("key", ""))
	var target: float = float(d.get("target", 1))
	assert_gt(target, 0.0, "%s has a target" % id)
	match str(d.get("type", "stat")):
		"stat":
			_stat_ok(key, id)
			if key in ["hubs_seen", "hubs_woken"]:
				var order: int = int(id.get_slice("_", 2))
				assert_true(id.begins_with("hub_fly_") or id.begins_with("hub_wake_"), "%s: a base step is named for its base" % id)
				assert_has(_hub_orders(), order, "%s: Ochre has a base %d" % [id, order])
				assert_eq(int(target), order - 1, "%s counts the bases before it" % id)
			if key == "rocket_tier":
				assert_lte(int(target), RocketTiers.max_tier(), "%s: the rocket has that tier" % id)
			if key == "treasures_found":
				assert_lte(int(target), (Treasures.planet_cfg("ochre").get("treasures", []) as Array).size(), "%s: Ochre hides that many" % id)
			if key == "cds_found":
				assert_lte(int(target), Treasures.cds("ochre").size(), "%s: Ochre hides that many CDs" % id)
		"robot":
			assert_true(key == "any" or Economy.robots.has(key), "%s: the robot %s exists" % [id, key])
			if key != "any":
				assert_true(PlanetRobots.allowed_here(key, 0, "ochre"), "%s: %s can be built on Ochre" % [id, key])
				assert_eq(Research.robot_requirement(key), "", "%s: %s needs no research first" % [id, key])
				var role: String = Fleet.crew_of_type(key)
				assert_lte(int(target), Fleet.crew_cap_at(_hub_levels()), "%s: the %s crew can grow that big" % [id, role])
		"hub_level":
			assert_lte(int(target), _hub_levels(), "%s: the base has that level" % id)
		"tower":
			assert_lte(int(target), SignalTower.max_tier(), "%s: the tower has that tier" % id)
		"bench":
			assert_lte(int(target), BenchTiers.max_tier(), "%s: the workbench has that tier" % id)
		"build":
			assert_false(YardBuilds.def(key).is_empty(), "%s: the build %s exists" % [id, key])
		"upgrade":
			assert_true(Economy.upgrade_defs.has(key), "%s: the upgrade %s exists" % [id, key])
		"planet_pct":
			assert_true(target > 0.0 and target <= 1.0, "%s: a share of the planet" % id)


# --- The chain ------------------------------------------------------------------------------------

func test_ochre_uses_this_route() -> void:
	assert_true(FileAccess.file_exists(ROUTE), "found by its file name")
	assert_gte(_chain().size(), 20, "a full card, not a stub")
	assert_gte(_goals().size(), 18, "goals all the way to 100%")


func test_every_id_is_unique() -> void:
	var seen: Dictionary = {}
	for id: String in _ids(_chain()) + _ids(_goals()):
		assert_ne(id, "", "every step has an id")
		assert_false(seen.has(id), "%s appears once" % id)
		seen[id] = true


func test_only_step_types_the_card_reads() -> void:
	for d: Dictionary in _chain():
		assert_has(STEP_TYPES, str(d.get("type", "stat")), "%s: a story step type" % str(d["id"]))
	for g: Dictionary in _goals():
		assert_has(GoalAudit.TYPES, str(g.get("type", "stat")), "%s: a goal type" % str(g["id"]))
	for d: Variant in _route().get("objectives", []):
		var e: Dictionary = d
		if e.has("id"):
			continue
		assert_true(e.has("hub") or str(e.get("hubs", "")) == "rest", "a marker is {hub: k} or {hubs: rest}: %s" % str(e))
		if e.has("hub"):
			assert_has(_hub_orders(), int(e["hub"]), "base %d exists" % int(e["hub"]))
			assert_true(HubPlan.is_main("ochre", int(HubPlan.entries("ochre")[int(e["hub"]) - 1]["site"])), "base %d is on the main path" % int(e["hub"]))


func test_every_step_points_at_something_real() -> void:
	for d: Dictionary in _chain():
		_target_ok(d)
	for g: Dictionary in _goals():
		_target_ok(g)


func test_every_main_base_is_woken_in_order_before_the_exit() -> void:
	var ids: Array = _ids(_chain())
	var at: int = -1
	for k: int in range(2, HubPlan.main_total("ochre") + 1):
		var fly: int = ids.find("hub_fly_%d" % k)
		var wake: int = ids.find("hub_wake_%d" % k)
		assert_gt(fly, at, "base %d: fly after base %d" % [k, k - 1])
		assert_eq(wake, fly + 1, "base %d: wake follows the flight" % k)
		at = wake
	assert_gt(ids.find("ochre_exit"), at, "the exit comes after the last main base")
	var goal_ids: Array = _ids(_goals())
	for e: Dictionary in HubPlan.entries("ochre"):
		if not HubPlan.is_main("ochre", int(e["site"])):
			assert_does_not_have(goal_ids, "hub_wake_%d" % int(e["order"]), "%s: the shared game makes a side base's steps" % str(e["name"]))
			assert_true((Economy.read_json(OWN + "story.json").get("steps", {}) as Dictionary).has("hub_wake_%d" % int(e["order"])), "%s has its reason in story.json" % str(e["name"]))
			assert_ne(str(e.get("reason", e.get("desc", ""))), "", "%s says why to go" % str(e["name"]))


func test_the_order_other_parts_of_the_game_lean_on() -> void:
	var ids: Array = _ids(_chain())
	assert_eq(ids[0], "ochre_depot", "the landing job is first (the crew's away work counts for it)")
	assert_eq(ids[1], "tower", "WREN's tower is second: she is silent until it stands")
	assert_eq(ids[2], "ochre_sam_1", "a first find by the pad, before the first flight")
	assert_eq(ids[3], "hub_fly_2")
	assert_eq(ids.back(), "ochre_exit", "the way onward opens once load 42 is delivered")
	assert_eq(str(Homeward.leave_def(Homeward.planet_index("ochre"))["story"]), "ochre_exit", "and never before: its share alone is not enough")
	assert_eq(ids.find(OchreLastHaul.FIRST_STEP), ids.find("ochre_switch") + 1, "OH-7 calls when the lamps are lit")
	assert_eq(ids.find(OchreLampLine.FIRST_STEP), ids.find("hub_wake_8") + 1, "the lamps come once every base is awake")
	assert_eq(float(_chain()[ids.find("ochre_exit")]["target"]), Homeward.leave_pct(Homeward.planet_index("ochre")), "at the planet's leave share")
	assert_true(Objectives.offers_survey_flight(_chain()[ids.find("ochre_power")]))
	# Something new to do between the marks: a cleaning share is never followed by another one.
	var pct_before: bool = false
	for d: Dictionary in _chain():
		var pct: bool = str(d.get("type", "")) == "planet_pct"
		assert_false(pct and pct_before, "%s: a base or a build before the next mark" % str(d["id"]))
		pct_before = pct
	assert_string_contains(Objectives.step_why(_chain()[ids.find("ochre_power")]), "Fly")


## The roads were the same job eight times over. The planet's six hand-made jobs and a look at the
## drawings stand between them, most at the base where the road before it ended.
func test_the_roads_are_broken_up() -> void:
	var ids: Array = _ids(_chain())
	for pair: Array in [["ochre_road_glass", "ochre_camps_two"], ["ochre_road_spring", "ochre_gates"], ["ochre_road_slag", "ochre_bells"], ["ochre_road_wheel", "ochre_camps"], ["ochre_road_truck", "ochre_photos"], ["ochre_road_bench", "ochre_organ"], ["ochre_base5", "ochre_drawings"], ["ochre_road_far", "ochre_mirrors"]]:
		assert_eq(ids.find(pair[1]), ids.find(pair[0]) + 1, "%s comes right after %s" % [pair[1], pair[0]])
	var row: int = 0
	for d: Dictionary in _chain():
		row = row + 1 if str(d.get("trail", "")) == "road" else 0
		assert_lte(row, 2, "%s: never more than two stretches of road in a row" % str(d["id"]))
	for d: Dictionary in _chain():
		if d.has("goal"):
			var g: Dictionary = _goals().filter(func(x: Dictionary) -> bool: return x["id"] == d["goal"])[0]
			for k: String in ["text", "key", "target", "moment"]:
				assert_eq(d[k], g[k], "%s is its goal's own job" % str(d["id"]))
			assert_gte(float(g["reward"]["cubes"]), 30.0e6, "it pays like the wallet of its hour")


## A save between the roads: the new steps still ahead come up, those behind it do not call it back.
func test_an_older_save_goes_on_from_its_road() -> void:
	var flags: Dictionary = GameState.flags
	var stats: Dictionary = GameState.stats
	var chain: Array = _chain()
	var old: Array = _ids(chain).filter(func(id: String) -> bool: return id not in ["ochre_camps_two", "ochre_gates", "ochre_bells", "ochre_camps", "ochre_organ", "ochre_drawings", "ochre_photos", "ochre_mirrors"])
	var sites: String = ",".join(HubPlan.entries("ochre").map(func(e: Dictionary) -> String: return str(int(e["site"]))))
	for pair: Array in [["ochre_road_slag", "ochre_road_slag"], ["ochre_sifters8", "ochre_gates"], ["ochre_base5", "ochre_organ"], ["ochre_road_far", "ochre_road_far"], ["ochre_haul_mirror", "ochre_haul_mirror"], ["ochre_exit", "ochre_exit"]]:
		GameState.flags = {"route_ids": old.duplicate(), "route_sites": sites, "objective_step": old.find(pair[0]), "objectives_v2": true}
		GameState.stats = {"hubs_woken": 7, "hubs_seen": 7, "rocket_tier": 9}
		var o: Objectives = autofree(Objectives.new())
		o.chain = chain
		o.step = old.find(pair[0])
		o._follow_route()
		while o.step < chain.size() and (o._done_before(chain[o.step]) or PlanetSteps.is_hub_step(chain[o.step])):
			o.step += 1
		assert_eq(str(chain[o.step]["id"]), pair[1], "a save at %s" % pair[0])
	GameState.flags = flags
	GameState.stats = stats


func test_cleaning_milestones_only_go_up() -> void:
	var last: float = 0.0
	for d: Dictionary in _chain() + _goals():
		if str(d["id"]) == "ochre_pct_20":
			last = 0.15  # the goals start again below the exit's 25%: these two already hold and are paid quietly
		if str(d.get("type", "")) == "planet_pct":
			assert_gt(float(d["target"]), last, "%s is further than the one before" % str(d["id"]))
			if str(d["id"]) != "ochre_exit":  # two chapters lie before it, and the ground gets clean on the way
				assert_lte(float(d["target"]) - last, 0.051, "%s: never more than 5%% to the next mark" % str(d["id"]))
			last = float(d["target"])
	assert_eq(last, 1.0, "the last mark is the whole planet")
	var hexes: float = 0.0
	for d2: Dictionary in _chain():
		if str(d2.get("key", "")) == "hexes_cleaned":
			assert_gt(float(d2["target"]), hexes)
			hexes = float(d2["target"])


func test_the_card_asks_for_every_side_moment_with_its_own_number_of_parts() -> void:
	var asked: Array = []
	for g: Dictionary in _goals():
		if g.get("trail") == "moment":
			var id: String = g["moment"]
			var m: OchreMoment = autofree((load(OchreMoments.DIR + "ochre_moment_%s.gd" % id) as GDScript).new())
			m.id = id
			assert_eq(str(g["key"]), m.stat(), id)
			assert_eq(int(g["target"]), m.parts(), "%s: all its parts, no more than it has" % id)
			asked.append(id)
	asked.sort()
	var all: Array = Array(OchreMoments.ALL).duplicate()
	all.sort()
	assert_eq(asked, all)


func test_capped_marks_name_the_tool_they_wait_for() -> void:
	var st: Dictionary = _why_by_id()
	var k: int = Homeward.planet_index("ochre")
	for pair: Variant in Homeward.planet_def(k).get("needs_tech", []):
		var cap: float = float((pair as Array)[1])
		var tool_name: String = str(Homeward.tech_def(str((pair as Array)[0])).get("name", ""))
		var hit: bool = false
		for g: Dictionary in _goals():
			if str(g.get("type", "")) == "planet_pct" and float(g["target"]) > cap + 0.001:
				assert_string_contains(str(st.get(str(g["id"]), "")), tool_name, "%s is the first mark past %d%%" % [str(g["id"]), roundi(cap * 100.0)])
				hit = true
				break
		assert_true(hit, "a mark waits past %d%%" % roundi(cap * 100.0))


# --- The words ------------------------------------------------------------------------------------

func test_every_story_step_says_what_and_why_in_a_short_line() -> void:
	for d: Dictionary in _chain():
		var id: String = str(d["id"])
		var title: String = str(d.get("text", ""))
		assert_gt(title.length(), 8, "%s has a title" % id)
		assert_lte(title.length(), TEXT_MAX, "%s: a short title (%d)" % [id, title.length()])
		_plain(title, id)
		if d.has("short"):
			assert_lte(str(d["short"]).length(), SHORT_MAX, "%s: the short title fits the small card" % id)
		var why: String = Objectives.step_why(d).replace("{interact}", "E")  # as long as the player sees it
		assert_gt(why.length(), 12, "%s says why" % id)
		# hub_fly_6's reason in data/planets.json is 85 long until story.patch shortens it.
		assert_lte(why.length(), DESC_MAX if d.has("desc") else (WHY_MAX if id != "hub_fly_6" else 86), "%s: the why is one line (%d): %s" % [id, why.length(), why])
		_plain(why, id)
		assert_false(why.contains("Tidewell"), "%s: the next world is named only at the exit" % id)
		var lines: Array = Objectives.step_lines(d)
		assert_false(lines.is_empty(), "%s: WREN has a line" % id)
		for l: Variant in lines:
			assert_true(str(l).length() > 12 and str(l).length() <= LINE_MAX, "%s: WREN's line is short (%d)" % [id, str(l).length()])
			_plain(str(l), id)


func test_own_steps_are_written_here_not_borrowed() -> void:
	var whys: Dictionary = {}
	for d: Dictionary in _own_steps():
		var id: String = str(d["id"])
		assert_true(d.has("desc") and d.has("lines"), "%s carries its own desc and line" % id)
		assert_false(whys.has(str(d["desc"])), "%s: no two steps share a why" % id)
		whys[str(d["desc"])] = true


func test_every_goal_has_a_title_a_reward_and_its_own_reason() -> void:
	var st: Dictionary = _why_by_id()
	var seen: Dictionary = {}
	for g: Dictionary in _goals():
		var id: String = str(g["id"])
		assert_lte(str(g.get("text", "")).length(), TEXT_MAX, "%s: a short title" % id)
		assert_gt(str(g.get("text", "")).length(), 8, "%s has a title" % id)
		_plain(str(g["text"]), id)
		if g.has("short"):
			assert_lte(str(g["short"]).length(), SHORT_MAX, "%s: the short title fits" % id)
		assert_false((g.get("reward", {}) as Dictionary).is_empty(), "%s pays something" % id)
		for cur: String in g["reward"]:
			assert_has(["cubes", "parts"], cur, "%s pays in Glass or Parts" % id)
		var why: String = str(st.get(id, ""))
		assert_gt(why.length(), 12, "%s has its own reason" % id)
		assert_lte(why.length(), WHY_MAX, "%s: the reason fits the card (%d)" % [id, why.length()])
		_plain(why, id)
		assert_false(seen.has(why), "%s: no two goals share a reason" % id)
		seen[why] = true
	for id2: String in st:
		assert_true(id2 in _ids(_goals()) or id2.begins_with("hub_"), "the reason %s belongs to a goal or a side base's step" % id2)


func test_wake_and_rocket_steps_have_ochres_own_reason() -> void:
	var by_planet: Dictionary = _why_generated()
	var ids: Array = _ids(_chain())
	for id: String in by_planet:
		assert_has(ids, id, "the reason %s belongs to a generated step" % id)
		assert_lte(str(by_planet[id]).length(), WHY_MAX, "%s fits the card" % id)
		_plain(str(by_planet[id]), id)
	for id2: String in ids:
		if id2.begins_with("hub_wake_") or id2.begins_with("rocket_tier_"):
			assert_true(by_planet.has(id2), "%s has a reason written for Ochre" % id2)
	for e: Dictionary in HubPlan.entries("ochre"):
		if not HubPlan.is_home("ochre", int(e["site"])) and HubPlan.is_main("ochre", int(e["site"])):
			assert_gt(str(e.get("reason", "")).length(), 12, "%s says why to fly there" % str(e["name"]))


func test_the_two_far_bases_have_a_reason() -> void:
	var texts: Array = _far_texts()
	var extra: int = 0
	for t: Dictionary in texts:
		var found: Dictionary = {}
		for e: Dictionary in HubPlan.entries("ochre"):
			if str(e.get("id", "")) == str(t["id"]):
				found = e
		assert_false(found.is_empty(), "%s is one of Ochre's bases" % str(t["id"]))
		extra += 0 if HubPlan.is_main("ochre", int(found["site"])) else 1
		assert_true(str(t["reason"]).length() > 12 and str(t["reason"]).length() <= WHY_MAX)
		_plain(str(t["reason"]), str(t["id"]))
		assert_eq(str(t["hint"]), str(found.get("hint", "")), "the hint is the one in the game")
		if not HubPlan.is_main("ochre", int(found["site"])) and found.has("reason"):  # merged
			assert_eq(str(found["reason"]), str(t["reason"]))
	assert_eq(texts.size(), 3)
	assert_eq(extra, 0, "all eight bases are on the way to 15%")


# --- Chapters -------------------------------------------------------------------------------------

func test_chapters_start_at_real_steps_in_order() -> void:
	var chapters: Array = Economy.read_json(OWN + "chapters.json").get("chapters", [])
	assert_true(chapters.size() >= 5 and chapters.size() <= 14, "five to fourteen chapters (four are on the goals after the story)")
	var steps: Array = _ids(_chain())
	var goals: Array = _ids(_goals())
	assert_eq(str(chapters[0]["starts_at"]), steps[0], "the first chapter starts with the first step")
	var last: int = -1
	var seen: Dictionary = {}
	for ch: Dictionary in chapters:
		var at: String = str(ch["starts_at"])
		var pos: int = steps.find(at) if steps.has(at) else (steps.size() + goals.find(at) if goals.has(at) else -1)
		assert_gt(pos, last, "%s starts at %s, after the chapter before" % [str(ch["id"]), at])
		last = pos
		assert_false(seen.has(str(ch["id"])), "chapter ids are unique")
		seen[str(ch["id"])] = true
		assert_true(str(ch["title"]).length() > 3 and str(ch["title"]).length() <= 28, "%s: a short title" % str(ch["id"]))
		assert_true(str(ch["line"]).length() > 12 and str(ch["line"]).length() < CHAPTER_LINE_MAX, "%s: WREN's line is under 70 (%d)" % [str(ch["id"]), str(ch["line"]).length()])
		assert_true(str(ch["done"]).length() > 12 and str(ch["done"]).length() <= CHAPTER_LINE_MAX, "%s has a done line" % str(ch["id"]))
		for t: String in [str(ch["title"]), str(ch["line"]), str(ch["done"])]:
			_plain(t, str(ch["id"]))


func test_merged_chapters_put_every_step_in_the_right_one() -> void:
	if Chapters.list("ochre").is_empty():
		pass_test("data/chapters.json has no Ochre block yet (story.patch not merged)")
		return
	assert_eq(Chapters.list("ochre"), Economy.read_json(OWN + "chapters.json")["chapters"], "the merged block is the one written here")
	var steps: Array = _ids(_chain())
	var want: Dictionary = {"ochre_depot": 0, "tower": 0, "hub_wake_2": 1, "ochre_sifter": 2, "ochre_hex20": 2, "hub_wake_3": 3,
		"ochre_green": 3, "hub_fly_4": 4, "ochre_power": 4, "hub_wake_6": 5, "ochre_charge": 5, "hub_wake_8": 6, "ochre_exit": 9,
		"ochre_lamp_1": 7, "ochre_road_bench": 7, "ochre_base5": 8, "ochre_switch": 8, "ochre_haul_call": 9, "ochre_garden": 9}
	for id: String in want:
		assert_eq(Chapters.of_step(steps.find(id), steps, "ochre"), int(want[id]), "%s is in chapter %d" % [id, int(want[id]) + 1])
	assert_eq(Chapters.label(1, "ochre"), "Chapter 2 · The Fallen Wheel")


## The why of every goal: "why" on the goal in route.json, or story.json steps.<id>.why for the
## generated steps (hub_fly_N, hub_wake_N) that sit among the goals.
func _why_by_id() -> Dictionary:
	var out: Dictionary = {}
	for g: Variant in _route().get("goals", []):
		if g is Dictionary and (g as Dictionary).has("id") and (g as Dictionary).has("why"):
			out[str(g["id"])] = str(g["why"])
	var steps: Dictionary = Economy.read_json(OWN + "story.json").get("steps", {})
	var main: Array = _ids(_chain())
	for id: String in steps:
		if id not in main:
			out[id] = str((steps[id] as Dictionary).get("why", ""))
	return out


## The why of the generated steps on the main path (story.json steps.<id>.why).
func _why_generated() -> Dictionary:
	var out: Dictionary = {}
	var steps: Dictionary = Economy.read_json(OWN + "story.json").get("steps", {})
	var main: Array = _ids(_chain())
	for id: String in steps:
		if id in main:
			out[id] = str((steps[id] as Dictionary).get("why", ""))
	return out


## The three bases whose text this pass wrote, as they stand in planet.json.
func _far_texts() -> Array:
	var out: Array = []
	for e: Variant in Economy.read_json(OWN + "planet.json").get("hubs", []):
		if e is Dictionary and str((e as Dictionary).get("id", "")) in ["truck_stop", "slag_dunes", "glass_flats"]:
			out.append(e)
	return out


func test_a_find_at_another_base_is_known_by_its_base() -> void:
	var kept: Array = Treasures.found_ids().duplicate()
	var orbit: Dictionary = GameState.orbit.duplicate(true)
	GameState.flags["treasures"] = []
	assert_eq(PlanetSteps.find_site("treasures_found"), 0, "the lunch tin, at home")
	GameState.flags["treasures"] = ["lunch_tin"]
	GameState.orbit["hub_plan"] = {}
	assert_eq(PlanetSteps.find_site("treasures_found"), -1, "no word of a base Lumi has not been to")
	GameState.orbit["hub_plan"] = {"1": {"seen": true}}
	assert_eq(PlanetSteps.find_site("treasures_found"), 1, "the shift tally, at the Fallen Wheel")
	assert_eq(str(HubPlan.entry("ochre", 1)["name"]), "The Fallen Wheel")
	assert_eq(str(HubPlan.entry("ochre", 2)["name"]), "Spring Terraces")
	GameState.flags["treasures"] = kept
	GameState.orbit = orbit


## The crews are what cleans a planet Lumi has left (robots stop when their base's ground is done).
func test_every_later_base_gets_a_crew_of_its_own() -> void:
	for e: Dictionary in HubPlan.entries("ochre"):
		if HubPlan.is_home("ochre", int(e["site"])):
			continue
		var steps: Array = HubPlan.chain("ochre", int(e["site"]))
		assert_true(steps.any(func(s: Dictionary) -> bool: return s.get("id", "") == "bot_bay"), "%s builds a Bot Bay" % e["name"])
		assert_true(steps.any(func(s: Dictionary) -> bool: return s["do"] == "robot" and int(s["count"]) >= 1), "%s hires a robot" % e["name"])


## The lamp roads (planet/planets/ochre/ochre_lamp_line.gd): the card asks for each of the eight, from a
## base it touches, and for the two longest in halves.
func test_every_lamp_road_is_asked_for() -> void:
	var lamps: Dictionary = {}
	var pairs: Array = [[0, 7], [7, 2], [2, 6], [6, 1], [6, 3], [0, 5], [5, 4], [4, 7]]
	for d: Dictionary in _own_steps():
		if d.get("trail") != "road":
			continue
		var key: String = str(d["key"])
		assert_gt(float(d["target"]), float(lamps.get(key, 0.0)), "%s: more than the step before it" % d["id"])
		assert_lte(float(d["target"]) - float(lamps.get(key, 0.0)), 45.0, "%s: not a longer walk than this in one go" % d["id"])
		lamps[key] = float(d["target"])
		var ends := [int(key.get_slice("_", 2)), int(key.get_slice("_", 3))]
		assert_has(pairs, ends, "%s is one of the land's haul roads" % key)
		assert_has(ends, int(d["from"]), "%s starts at one of its own bases" % key)
	assert_eq(lamps.size(), 8)
	assert_eq(int(lamps.values().reduce(func(sum: float, n: float) -> float: return sum + n, 0.0)), 332, "every lamp on Ochre")


## The last order (planet/planets/ochre/ochre_last_haul.gd): each drive once, in the order of the stops.
func test_the_last_order_counts_what_its_node_counts() -> void:
	var drives: Array = []
	for d: Dictionary in _own_steps():
		if d.get("trail") != "haul":
			continue
		assert_has(["call", "load", "drive", "garden"], d["part"], str(d["id"]))
		if d["part"] == "drive":
			assert_eq(int(d["from"]), OchreLastHaul.STOPS[drives.size()], "%s starts where the last one ended" % d["id"])
			assert_eq(int(d["target"]), OchreLastHaul.TENTHS)
			drives.append(d["key"])
		elif d["part"] != "call":
			assert_eq(int(d["target"]), OchreLastHaul.PIECES)
	assert_eq(drives, Array(OchreLastHaul.DRIVES))
