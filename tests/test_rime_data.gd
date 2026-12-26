extends GutTest
## [rime-story] Rime's guidance and voice (data/planets/rime/): the card chain (route.json), the
## chapters (chapters.json), every base's reason, hint and desc (planet.json) and WREN's planet
## lines (story.json). The shape is checked hard, and the chain is walked step by step on a card
## the way a save catches up: every step must wait for its own work, then hand on to the next.
## These files are read straight from disk, so the tests hold before and after the per-planet
## loader lands. The last tests check the shared copies when they are in place.

const DIR: String = "res://data/planets/rime/"
const PLANET: String = "rime"
const KEPT: Array[String] = ["rime_camp", "rime_pipes", "rime_exit"]  # permanent save keys, named in code
const SHARED_IDS: Array[String] = ["tower"]  # the id the shared tower code answers to
const LINE_MAX: int = 90
const CHAPTER_MAX: int = 70
## Lines older than this file, kept word for word (their meaning is the story's spine).
const OLD_LONG: Array[String] = ["rime_exit"]
## Words the game does not use in player text on Rime.
## Counts the game keeps on every world, and what adds to each: hexes, sales, the workbench's research
## (systems/research.gd), the Recycler, claimed requests, and what was found here (PlanetSteps.finds_here).
const COUNTED: Array[String] = ["hexes_cleaned", "cubes_cashed", "research_done", "bales_recycled", "contracts_done", "treasures_found", "cds_found"]
## The bases of the main path, in card order. The first seven are permanent (hub_fly_N and hub_wake_N are
## numbered by order, so moving one would rename the steps of a save).
const PATH: Array[String] = ["drill_camp", "thaw_springs", "derrick_nine", "lantern_lake", "melt_works", "the_borehole", "glasshouse_ridge",
	"weather_hut", "ferry_cut", "pipe_bend", "relay_ridge"]
## The card before 23 Dec 2026's long card, as saves of that day hold it (flags.route_ids).
const OLD_ROUTE: Array[String] = ["rime_camp", "tower", "rime_ice", "rime_heater", "hub_fly_2", "hub_wake_2", "rime_heater2", "rime_base3", "rime_plow",
	"hub_fly_3", "hub_wake_3", "rocket_tier_2", "hub_fly_4", "hub_wake_4", "rime_pipes", "hub_fly_5", "hub_wake_5", "rime_plow2", "rocket_tier_3",
	"hub_fly_6", "hub_wake_6", "rime_base4", "hub_fly_7", "hub_wake_7", "rime_exit"]
const AVOID: Array[String] = ["station", "outpost", "cubes", "credits", "garbage", "!!"]

var _saved: Array


class FakeFleet extends Node:
	var crew: Dictionary = {}
	func count(type_id: String) -> int:
		return int(crew.get(type_id, 0))
	func robot_total() -> int:
		var n: int = 0
		for k: String in crew:
			n += int(crew[k])
		return n


class FakeWorld extends Node:
	var fleet: Node


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.orbit, GameState.upgrades, GameState.world,
		HubPlan.active_planet, PlanetCfg.current]
	GameState.flags = {"rocket_tier": 3, "songs": {"first_cd": true, "found": [], "scratched": []}}  # Verdance's CD is owned: the hidden ones show
	GameState.stats = {"hexes_cleaned": 0}
	GameState.orbit = {"hexes_paid": {}, "hub_plan": {"0": {"seen": true, "base": 0}}}
	GameState.upgrades = {}
	GameState.world = {"hub_level": 1}
	PlanetCfg.current = PLANET
	HubPlan.active_planet = PLANET


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.orbit = _saved[2]
	GameState.upgrades = _saved[3]
	GameState.world = _saved[4]
	HubPlan.active_planet = _saved[5]
	PlanetCfg.current = _saved[6]
	HubPlan.reload()


func _json(name: String) -> Dictionary:
	var f := FileAccess.open(DIR + name, FileAccess.READ)
	assert_not_null(f, name + " opens")
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	assert_true(v is Dictionary, name + " is a JSON object")
	return v if v is Dictionary else {}


func _route() -> Dictionary:
	return _json("route.json")


## The card as the game builds it: the {"hub": k} and {"hubs": "rest"} markers filled in.
func _built() -> Array:
	return PlanetSteps.expand_own(_route().get("objectives", []), PLANET)


func _ids(chain: Array) -> Array:
	return chain.map(func(d: Dictionary) -> String: return str(d.get("id", "")))


## The step types the card can measure: the match arms of Objectives.value_of, read from the code.
func _code_types(path: String, fn: String) -> Array[String]:
	var out: Array[String] = []
	var src: String = FileAccess.get_file_as_string(path)
	var at: int = src.find("\nfunc %s(" % fn)
	assert_gt(at, 0, "%s has %s" % [path, fn])
	var body: String = src.substr(at + 1)
	var end: int = body.find("\nfunc ", 1)
	var stat: int = body.find("\nstatic func ", 1)
	if stat > 0 and (end < 0 or stat < end):
		end = stat
	var re := RegEx.new()
	re.compile("^\\t\\t\"([a-z_]+)\"(?:, \"[a-z_]+\")*:")
	for ln: String in body.substr(0, end).split("\n"):
		var m := re.search(ln)
		if m:
			for part: String in ln.strip_edges().trim_suffix(":").split(","):
				out.append(part.strip_edges().trim_prefix("\"").split("\"")[0])
	return out


func _texts_of_step(d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in ["text", "short", "desc", "hint"]:
		if d.has(k):
			out.append(str(d[k]))
	for l: Variant in d.get("lines", []):
		out.append(str(l))
	return out


func _clean(s: String, what: String) -> void:
	assert_ne(s.strip_edges(), "", what + " has text")
	assert_eq(s, s.strip_edges(), what + " has no stray spaces")
	assert_false(s.contains("  "), what + " has no double space")
	var low: String = s.to_lower()
	for w: String in AVOID:
		assert_false(low.contains(w), "%s avoids '%s': %s" % [what, w, s])
	assert_lt(s.count("!"), 1, what + " has no exclamation mark: " + s)


# --- route.json ---------------------------------------------------------------------------

func test_every_step_is_a_kind_the_card_can_measure() -> void:
	var types: Array[String] = _code_types("res://story/objectives.gd", "value_of")
	assert_true(types.has("stat") and types.has("planet_pct") and types.has("robot"), "read the card's types from the code: %s" % [types])
	for d: Variant in _route().get("objectives", []):
		var e: Dictionary = d
		if e.has("hub") or e.has("hubs"):
			continue
		var typ: String = str(e.get("type", "stat"))
		assert_true(types.has(typ), "%s: the card measures '%s'" % [e.get("id"), typ])
		assert_gt(float(e.get("target", 0)), 0.0, "%s has a target" % e.get("id"))
		match typ:
			"stat":
				# a story chapter's step (planet/planets/rime/tales/) counts for itself
				assert_true(str(e.get("key", "")) in COUNTED or (e.has("trail") and e["key"] == e["id"]), "%s counts a stat the game keeps" % e.get("id"))
			"build":
				assert_true(HubBuilds.ids().has(str(e.get("key", ""))), "%s names a machine of data/builds.json" % e.get("id"))
			"tower":
				assert_between(int(e["target"]), 1, SignalTower.max_tier(), "%s is a tower that exists" % e.get("id"))
			"robot":
				var key: String = str(e.get("key", ""))
				assert_true(key == "any" or Economy.robots.has(key), "%s names a robot of data/robots.json" % e.get("id"))
				if key != "any":
					assert_true(str((Economy.robots[key] as Dictionary).get("planet", PLANET)) == PLANET, "%s is built on Rime" % key)
			"upgrade":
				assert_true(Economy.upgrade_defs.has(str(e.get("key", ""))), "%s names an upgrade of data/upgrades.json" % e.get("id"))
				assert_lte(int(e["target"]), int((Economy.upgrade_defs[str(e["key"])] as Dictionary).get("max_level", 1)), "%s is a level the upgrade has" % e.get("id"))
			"hub_level":
				assert_between(int(e["target"]), 2, 5, "%s is a base level that exists" % e.get("id"))
			"planet_pct":
				assert_between(float(e["target"]), 0.01, 1.0, "%s is a share" % e.get("id"))


func test_goal_kinds_exist_and_pay() -> void:
	var types: Array[String] = _code_types("res://story/goals.gd", "value_of")
	var seen: Dictionary = {}
	var goals: Array = _route().get("goals", [])
	assert_gte(goals.size(), 3, "things to aim for after Anvil opens")
	for g: Dictionary in goals:
		var id: String = str(g.get("id", ""))
		assert_true(id.begins_with("rime_"), id + " is Rime's")
		assert_false(seen.has(id), id + " is used once")
		seen[id] = true
		assert_true(types.has(str(g.get("type", "stat"))), "%s: the goal card measures '%s'" % [id, g.get("type")])
		_clean(str(g.get("text", "")), id + " text")
		assert_false((g.get("reward", {}) as Dictionary).is_empty(), id + " pays a reward")
		for k: String in g.get("reward", {}):
			assert_true(k in ["cubes", "parts"], "%s pays in the planet's money or Parts" % id)
	var leave: float = Homeward.leave_pct(Homeward.planet_index(PLANET))
	for g: Dictionary in goals:
		if str(g.get("type", "")) == "planet_pct":
			assert_gt(float(g["target"]), leave, "%s lies beyond the leave gate" % g["id"])


func test_step_ids_are_unique_prefixed_and_the_old_ones_stay() -> void:
	var seen: Dictionary = {}
	for d: Variant in _route().get("objectives", []):
		var e: Dictionary = d
		if e.has("hub") or e.has("hubs"):
			continue
		var id: String = str(e.get("id", ""))
		assert_ne(id, "", "every step has an id")
		assert_false(seen.has(id), id + " is used once")
		seen[id] = true
		assert_true(id.begins_with("rime_") or SHARED_IDS.has(id), id + " is Rime's")
	for id: String in KEPT:
		assert_true(seen.has(id), id + " is a permanent save key and stays")
	for g: Dictionary in _route().get("goals", []):
		assert_false(seen.has(str(g.get("id", ""))), "%s is not also a step" % g.get("id"))


func test_the_card_starts_at_the_camp_then_the_tower_and_ends_at_the_gate() -> void:
	var ids: Array = _ids(_built())
	assert_eq(ids[0], "rime_camp", "the landing job is first (tests/test_away_objectives.gd)")
	assert_eq(ids[1], "tower", "WREN is silent until her tower stands: it comes straight after")
	assert_eq(ids[-1], "rime_exit", "the card ends where Anvil opens")
	var last: Dictionary = _built()[-1]
	assert_almost_eq(float(last["target"]), Homeward.leave_pct(Homeward.planet_index(PLANET)), 0.0001, "the last step is the leave gate of data/homeward.json")
	# The survey flight to Melt Works is offered during rime_pipes (tests/test_hub_plan.gd).
	assert_gt(ids.find("rime_pipes"), ids.find("hub_wake_4"))
	assert_lt(ids.find("rime_pipes"), ids.find("hub_fly_5"))
	# The Heater's second level opens at the first base woken on Rime (data/upgrades.json chart_levels).
	assert_gt(ids.find("rime_heater2"), ids.find("hub_wake_2"))
	assert_lt(ids.find("rime_heater"), ids.find("hub_fly_2"))


func test_every_main_base_is_on_the_card_once_and_in_order() -> void:
	var ids: Array = _ids(_built())
	var total: int = HubPlan.main_total(PLANET)
	assert_eq(total, PATH.size(), "Rime's main path (planet.json hub_defaults.main_path)")
	assert_eq(HubPlan.entries(PLANET).slice(0, total).map(func(e: Dictionary) -> String: return str(e["id"])), PATH, "the bases of the main path, in order")
	var orders: Array = HubPlan.entries(PLANET).map(func(e: Dictionary) -> int: return int(e["order"]))
	assert_eq(orders, range(1, orders.size() + 1), "every base has a place of its own")
	var at: int = -1
	for k: int in range(2, total + 1):
		for id: String in ["hub_fly_%d" % k, "hub_wake_%d" % k]:
			assert_eq(ids.count(id), 1, id + " is on the card once")
			assert_gt(ids.find(id), at, id + " comes in order")
			at = ids.find(id)
	var rest: int = 0
	var named: Dictionary = {}
	for d: Variant in _route().get("objectives", []):
		var e: Dictionary = d
		if e.has("hubs"):
			rest += 1
			assert_eq(str(e["hubs"]), "rest")
		if e.has("hub"):
			assert_between(int(e["hub"]), 2, total, "a marker names a main-path base")
			assert_false(named.has(int(e["hub"])), "base %d is placed once" % int(e["hub"]))
			named[int(e["hub"])] = true
	assert_eq(rest, 1, "one marker takes every base not placed by number")


func test_step_text_is_short_plain_and_never_repeats() -> void:
	var said: Dictionary = {}
	for d: Variant in _route().get("objectives", []):
		var e: Dictionary = d
		if e.has("hub") or e.has("hubs"):
			continue
		var id: String = str(e["id"])
		assert_true(e.has("text") and e.has("desc"), id + " has a title and a why line")
		assert_false((e.get("lines", []) as Array).is_empty(), id + " has a line for WREN")
		for t: String in _texts_of_step(e):
			_clean(t, id)
			if not OLD_LONG.has(id):
				assert_lte(t.length(), LINE_MAX, "%s fits the bar (%d): %s" % [id, t.length(), t])
		for l: Variant in e.get("lines", []):
			assert_false(said.has(str(l)), "WREN says it once: " + str(l))
			said[str(l)] = true
		if str(e.get("type", "")) == "robot" and e.has("needs_bench"):
			assert_true(e.has("hint"), id + " says how to open the Bots tab while the bench lacks it")


# --- The chain plays: every step waits for its work, then hands on -------------------------------

## What the player does to finish step `d`, as the save would hold it afterwards.
func _do(d: Dictionary, fleet: FakeFleet) -> void:
	var key: String = str(d.get("key", ""))
	var target: float = float(d.get("target", 1))
	match str(d.get("type", "stat")):
		"stat":
			if key == "hubs_seen" or key == "hubs_woken":
				var order: int = int(str(d["id"]).get_slice("_", 2))
				for e: Dictionary in HubPlan.entries(PLANET):
					if int(e["order"]) == order:
						HubPlan.state(int(e["site"])).merge({"seen": true, "woken": key == "hubs_woken"}, true)
			elif key == "rocket_tier":
				GameState.flags["rocket_tier"] = int(target)
			elif key in ["treasures_found", "cds_found"]:
				_find(key, int(target))
			else:
				GameState.stats[key] = target
				if key == "hexes_cleaned":
					for c: int in int(target):
						(GameState.orbit["hexes_paid"] as Dictionary)[str(c)] = true
		"flag":
			GameState.flags[key] = true
		"tower":
			GameState.flags["signal_tower"] = int(target)
		"upgrade":
			GameState.upgrades[key] = int(target)
		"hub_level":
			GameState.world["hub_level"] = int(target)
		"robot":
			fleet.crew[key] = int(target)


## Something of Rime's kept: the stat, and the list PlanetSteps.finds_here reads for each planet.
func _find(key: String, n: int) -> void:
	GameState.stats[key] = n
	if key == "treasures_found":
		GameState.flags["treasures"] = Treasures.list(PLANET).slice(0, n).map(func(d: Dictionary) -> String: return str(d["id"]))
	else:
		GameState.flags["songs"] = {"first_cd": true, "found": Tunes.songs().filter(func(d: Dictionary) -> bool: return Tunes.found_on(str(d["id"])) == PLANET and Tunes.has_file(str(d["id"]))).slice(0, n).map(func(d: Dictionary) -> String: return str(d["id"])), "scratched": []}


func test_the_card_walks_from_the_landing_to_the_gate_one_step_at_a_time() -> void:
	GameState.flags["rocket_tier"] = 1  # the smallest rocket: its two upgrades are steps of the card too
	var chain: Array = _built()
	var world: FakeWorld = autofree(FakeWorld.new())
	var fleet: FakeFleet = autofree(FakeFleet.new())
	fleet.crew = {"scoopie": 4, "haulbug": 3}  # the crew Lumi lands with (data/homeward.json rime arrival)
	world.fleet = fleet
	var obj: Objectives = autofree(Objectives.new())
	obj.world = world
	obj.chain = chain
	obj.revealed = true
	obj._catch_up()
	assert_eq(obj.step, 0, "a fresh landing starts at the first step: nothing is done for the player")
	var walked: Array = []
	var guard: int = 0
	while obj.step < chain.size() and guard < 200:
		guard += 1
		var i: int = obj.step
		var d: Dictionary = chain[i]
		var id: String = str(d["id"])
		walked.append(id)
		assert_lt(obj.value_of(d), obj.target_of(d), id + " waits for its own work")
		assert_ne(Objectives.task_title(d), "", id + " has a title on the card")
		assert_ne(Objectives.step_why(d), "", id + " has a why line on the card")
		assert_false(Objectives.step_lines(d).is_empty(), id + " has something for WREN to say")
		if str(d.get("type", "")) in ["planet_pct", "build"]:
			obj.step += 1  # the survey share and the Telescope need the real yard (an autoplay run plays them)
			continue
		_do(d, fleet)
		assert_gte(obj.value_of(d), obj.target_of(d), id + " is done by doing what it asks")
		obj._catch_up()
		assert_eq(obj.step, i + 1, "%s hands on to the next step and skips none" % id)
	assert_eq(obj.step, chain.size(), "the card reaches its end")
	assert_eq(walked, _ids(chain), "every step was shown, in order")


func test_a_rocket_that_keeps_three_bases_gets_its_upgrades_in_time() -> void:
	var ids: Array = _ids(_built())
	# Mk I keeps 3 bases, Mk II 5 (data/rockets.json): the card asks before the base that needs it.
	assert_true(ids.has("rocket_tier_2") and ids.has("rocket_tier_3"), "%s" % [ids])
	assert_lt(ids.find("rocket_tier_2"), ids.find("hub_fly_4"))
	assert_gt(ids.find("rocket_tier_2"), ids.find("hub_wake_3"))
	assert_lt(ids.find("rocket_tier_3"), ids.find("hub_fly_6"))


# --- The long card (23 Dec 2026): about 280 test-player minutes, eleven bases ----------------------

func _card(chain: Array, crew: Dictionary) -> Objectives:
	var world: FakeWorld = autofree(FakeWorld.new())
	var fleet: FakeFleet = autofree(FakeFleet.new())
	fleet.crew = crew
	world.fleet = fleet
	var obj: Objectives = autofree(Objectives.new())
	obj.world = world
	obj.chain = chain
	obj.revealed = true
	return obj


func test_nothing_on_the_card_is_done_by_the_landing_kit() -> void:
	var kit: Dictionary = _json("homeward.json").get("arrival", {})
	var crew: Dictionary = {}
	assert_eq(kit.keys(), ["research_tier"], "nothing but what is known")
	var chain: Array = _built()
	GameState.flags["rocket_tier"] = 1
	GameState.flags["songs"] = {"first_cd": true, "found": [], "scratched": []}
	var obj: Objectives = _card(chain, crew)
	for d: Dictionary in chain:
		if str(d["type"]) != "planet_pct":
			assert_lt(obj.value_of(d), obj.target_of(d), "%s is still to do on landing" % d["id"])


func test_the_card_is_long_and_never_asks_for_the_same_thing_twice_running() -> void:
	var chain: Array = _built()
	assert_gte(chain.size(), 40, "a new job about every seven test minutes over 280")
	var own: Array = _route()["objectives"].filter(func(d: Dictionary) -> bool: return d.has("id"))
	assert_gte(own.size(), 20, "jobs of Rime's own between the bases")
	var asked: Dictionary = {}
	for i: int in chain.size():
		var d: Dictionary = chain[i]
		var kind: String = "%s:%s" % [d["type"], d.get("key", "")]
		if i > 0:
			var p: Dictionary = chain[i - 1]
			assert_ne(kind, "%s:%s" % [p["type"], p.get("key", "")], "%s is another kind of job than %s" % [d["id"], p["id"]])
		assert_gt(float(d["target"]), float(asked.get(kind, 0.0)), "%s asks for more than the last job of its kind" % d["id"])
		asked[kind] = float(d["target"])
	# Between two bases there is always something else to do, from the first base to the last.
	var list: Array = _route()["objectives"]
	var run: int = 0
	for d: Dictionary in list:
		run = run + 1 if d.has("hub") or d.has("hubs") else 0
		assert_lt(run, 2, "two bases never follow each other: %s" % [d])


func test_every_base_asks_for_its_own_work() -> void:
	var seen: Dictionary = {}
	for e: Dictionary in HubPlan.entries(PLANET).slice(1, PATH.size()):
		var c: Array = HubPlan.chain(PLANET, int(e["site"]))
		assert_eq([str(c[0]["do"]), str(c[0].get("id", ""))], ["build", FarYard.BIN], "%s starts with its trash bin" % e["id"])
		c = c.slice(1)
		assert_eq(str(c[0]["do"]), "clean", "%s goes on with its ground" % e["id"])
		assert_eq(str(c[-1]["do"]), "wake", "%s ends with its landmark" % e["id"])
		assert_eq(c.filter(func(s: Dictionary) -> bool: return s["do"] == "wake").size(), 1, "%s wakes once" % e["id"])
		var bay: int = -1
		for i: int in c.size():
			if c[i]["do"] == "build":
				assert_true(str(c[i]["id"]) in ["bench", "bot_bay"], "%s builds a machine far bases have" % e["id"])
				if c[i]["id"] == "bot_bay":
					bay = i
			if c[i]["do"] == "robot":
				assert_gt(i, bay, "%s has its Bot Bay before its robot" % e["id"])
				assert_gt(bay, 0, "%s builds a Bot Bay for its robot" % e["id"])
				assert_eq(int(c[i]["count"]), 1, "only a base's first robot has a place when the crew is full (SphereFleet.first_here)")
			if c[i]["do"] == "outposts":
				assert_between(int(c[i]["count"]), 1, 2, "a base has three or four ruins (data/outposts.json)")
		seen[JSON.stringify(c)] = true
	assert_gte(seen.size(), 6, "the bases are not all the same visit")


## The way to Anvil is the share of clean land alone: no number of bases, and no base level.
func test_ten_percent_opens_anvil_however_many_bases_sleep() -> void:
	var leave: Dictionary = Homeward.leave_def(Homeward.planet_index(PLANET))
	assert_almost_eq(float(leave["pct"]), 0.10, 0.0001)
	for k: String in ["hubs", "base_level", "hub_level"]:
		assert_false(leave.has(k), "the gate does not ask for %s" % k)
	assert_true(Homeward.leave_pct_opens(Homeward.planet_index(PLANET)))


## A save of the old card, standing at `at` with everything before it done, opened on this one.
func _old_save(at: String, extra_sites: Array = []) -> String:
	var old: Array = OLD_ROUTE.duplicate()
	if at == "":
		GameState.flags["objective_step"] = old.size()
	else:
		GameState.flags["objective_step"] = old.find(at)
	var crew: Dictionary = {"scoopie": 9, "haulbug": 4}
	GameState.flags["route_ids"] = old
	GameState.flags.erase("route_done")
	GameState.flags["signal_tower"] = 2
	GameState.stats = {"hexes_cleaned": 300, "cubes_cashed": 200}
	GameState.upgrades = {"heater": 2}
	GameState.world = {"hub_level": 3}
	GameState.orbit = {"hexes_paid": {}, "hub_plan": {"0": {"seen": true, "base": 0}}}
	for id: String in old.slice(0, int(GameState.flags["objective_step"])):
		if id.begins_with("hub_wake_"):
			_wake(int(id.get_slice("_", 2)))
		elif id.begins_with("hub_fly_"):
			HubPlan.state(_site(int(id.get_slice("_", 2))))["seen"] = true
		elif id == "rime_plow":
			crew["frost_plow"] = 1
		elif id == "rime_plow2":
			crew["frost_plow"] = 2
		elif id == "rime_base4":
			GameState.world["hub_level"] = 4
	for s: int in extra_sites:
		HubPlan.state(s).merge({"seen": true, "woken": true}, true)
	var obj: Objectives = _card(_built(), crew)
	obj.step = int(GameState.flags["objective_step"])
	obj._follow_route()
	obj._catch_up()
	return str(obj.chain[obj.step]["id"]) if obj.step < obj.chain.size() else ""


func _site(order: int) -> int:
	for e: Dictionary in HubPlan.entries(PLANET):
		if int(e["order"]) == order:
			return int(e["site"])
	return -1


func _wake(order: int) -> void:
	HubPlan.state(_site(order)).merge({"seen": true, "woken": true}, true)


func test_old_saves_land_on_the_first_job_they_have_not_done() -> void:
	assert_eq(_old_save("rime_heater"), "hub_fly_2", "what is met is not asked for: the Heater was already on")
	assert_eq(_old_save("hub_wake_2"), "hub_wake_2", "a save in the middle of a base stays there")
	assert_eq(_old_save("rime_plow"), "rime_cd", "past the first base: the new finds come first, then the plow")
	for at: String in ["hub_wake_4", "rime_pipes", "hub_wake_7", "rime_exit", ""]:
		assert_eq(_old_save(at), "rime_cd", "a save at '%s' is offered the new jobs in card order" % at)
	# With the finds, the research, the bales and the requests done, the same saves stand where they stood.
	for at: String in ["hub_wake_4", "rime_pipes", "hub_wake_6", "hub_wake_7"]:
		_old_save(at)
		_find("cds_found", 1)
		_find("treasures_found", 3)
		GameState.stats.merge({"research_done": 8, "bales_recycled": 20, "contracts_done": 3}, true)
		for d: Dictionary in _built():
			if d.get("trail") == "tracks":  # and the story chapter that comes in between
				GameState.stats[d["key"]] = d["target"]
		var crew: Dictionary = {"frost_plow": 3}
		var obj: Objectives = _card(_built(), crew)
		obj._follow_route()
		obj._catch_up()
		assert_eq(str(obj.chain[obj.step]["id"]), at, "a save at %s keeps its place once the side jobs are done" % at)


func test_an_old_save_is_never_sent_back_to_a_base_it_woke() -> void:
	# Relay Ridge and Pipe Bend were side bases before: a save that woke them has those steps behind it.
	for at: String in ["hub_wake_7", "rime_exit", ""]:
		_old_save(at, [_site(11), _site(10)])
		var obj: Objectives = _card(_built(), {"frost_plow": 2})
		for d: Dictionary in obj.chain:
			if PlanetSteps.is_hub_step(d) and str(d["key"]) != "rocket_tier":
				var order: int = int(str(d["id"]).get_slice("_", 2))
				var done: bool = obj._done_before(d) or obj.value_of(d) >= obj.target_of(d)
				var awake: bool = HubPlan.woken(_site(order))
				if awake:
					assert_true(done, "%s is behind a save at '%s' that woke that base" % [d["id"], at])
				elif order >= 8:
					assert_false(done, "%s is still ahead of a save at '%s'" % [d["id"], at])


func test_a_finished_old_step_is_not_reopened_by_its_new_target() -> void:
	_old_save("rime_base4")  # it ran two Frost Plows when the card asked for two
	assert_true("rime_plow2" in GameState.flags["route_done"])
	var chain: Array = _built()
	var obj: Objectives = _card(chain, {"frost_plow": 2})
	assert_true(obj._done_before(chain[_ids(chain).find("rime_plow2")]))


# --- chapters.json ----------------------------------------------------------------------------

func test_chapters_start_on_the_card_in_order_and_cover_it() -> void:
	var ids: Array = _ids(_built())
	var chapters: Array = _json("chapters.json").get("chapters", [])
	assert_between(chapters.size(), 7, 14, "seven to fourteen chapters (four are the story chapters on the ice)")
	var seen: Dictionary = {}
	var said: Dictionary = {}
	var at: int = -1
	for c: Dictionary in chapters:
		var id: String = str(c.get("id", ""))
		assert_true(id.begins_with("rime_"), id + " is Rime's")
		assert_false(seen.has(id), id + " is used once")
		seen[id] = true
		var pos: int = ids.find(str(c.get("starts_at", "")))
		assert_gte(pos, 0, "%s starts at a step of the card (%s)" % [id, c.get("starts_at")])
		assert_gt(pos, at, id + " starts after the chapter before it")
		at = pos
		for k: String in ["title", "line", "done"]:
			var t: String = str(c.get(k, ""))
			_clean(t, "%s %s" % [id, k])
			assert_lte(t.length(), CHAPTER_MAX, "%s %s is under %d characters: %s" % [id, k, CHAPTER_MAX, t])
			assert_false(said.has(t), "said once: " + t)
			said[t] = true
		assert_lte(str(c["title"]).length(), 28, id + " title fits the card's label")
	assert_eq(str((chapters[0] as Dictionary)["starts_at"]), ids[0], "the first chapter starts with the card")
	assert_gt(at, ids.find("hub_wake_10"), "the last chapter is the end of the road: the memos, then the leave gate")


# --- planet.json: the bases ----------------------------------------------------------------------

func test_every_base_keeps_its_data_and_gains_a_reason_and_a_hint() -> void:
	var mine: Array = _json("planet.json").get("hubs", [])
	var shared: Array = (PlanetCfg.all()[PLANET] as Dictionary).get("hubs", [])
	assert_eq(mine.size(), 16)
	assert_eq(mine.size(), shared.size(), "a list replaces a list: all 16 bases are here")
	var said: Dictionary = {}
	for i: int in mine.size():
		var h: Dictionary = mine[i]
		var s: Dictionary = shared[i]
		var id: String = str(h.get("id", ""))
		assert_eq(id, str(s.get("id", "")), "base %d is the same base, in the same place" % i)
		for k: String in s:
			if k not in ["desc", "reason", "hint"]:
				assert_eq(h.get(k), s[k], "%s keeps its %s" % [id, k])
		for k: String in ["desc", "reason", "hint"]:
			var t: String = str(h.get(k, ""))
			_clean(t, "%s %s" % [id, k])
			assert_lte(t.length(), LINE_MAX, "%s %s fits the bar (%d): %s" % [id, k, t.length(), t])
			assert_false(said.has(t), "said once: " + t)
			said[t] = true
		assert_false(str(h["desc"]).begins_with("An old"), id + " has its own description")
		if i > 0:
			assert_true(str(h["hint"]).begins_with(str(h["name"]) + ". "), id + ": the arrival line names the base first")
			assert_true(str(h["hint"]).contains(str((h["landmark"] as Dictionary)["name"])), id + ": the arrival line names the landmark to wake")
		# A base that pays in Ice never promises Parts, and the other way round.
		var gift: Dictionary = h.get("gift", {})
		var all_text: String = "%s %s %s" % [h["desc"], h["reason"], h["hint"]]
		if gift.has("cubes") and not gift.has("parts"):
			assert_false(all_text.contains("Parts"), id + " pays Ice, not Parts")
		if gift.has("parts") and not gift.has("cubes"):
			assert_false(all_text.contains("with Ice") or all_text.contains("for Ice"), id + " pays Parts, not Ice")


func test_the_card_chain_named_here_is_this_folders() -> void:
	# The folder's own route.json is the card (core/planet_files.gd); no chain key is needed.
	assert_true(FileAccess.file_exists(DIR + "route.json"))
	assert_true(_ids(PlanetSteps.objectives([], PLANET)).has("rime_plow"), "the game reads this folder's card")


# --- story.json ---------------------------------------------------------------------------

func test_planet_lines_keep_their_first_line_and_add_to_it() -> void:
	var mine: Dictionary = _json("story.json")
	# story.json is Rime's whole story block now (it moved here from data/story_arc.json).
	var arc: Dictionary = mine
	var first: Dictionary = {"arrive": "Rime. You used to ask me what a lake sounds like. Let's wake this one up so you can hear it.",
		"leave": "I found the order to drain the heat. It came from the head office on Anvil."}
	var said: Dictionary = {}
	assert_eq((mine.get("half", []) as Array).size(), 1, "the keeper's diary gets exactly one reply (tests/test_story_arc.gd)")
	for k: String in ["arrive", "leave"]:
		var ls: Array = mine.get(k, [])
		assert_eq(ls.size(), 2, k + " keeps its line and adds one")
		assert_eq(str(ls[0]), str(first[k]), k + " keeps its first line word for word")
		for l: Variant in ls:
			_clean(str(l), k)
			assert_lte(str(l).length(), 100, "%s fits two subtitle bars: %s" % [k, l])
			assert_false(said.has(str(l)), "said once: " + str(l))
			said[str(l)] = true
	# The spine: the lake Lumi asked about, the seedlings in the coat, the order from Anvil.
	assert_true(str(mine["arrive"][0]).contains("lake"))
	assert_true(str(arc["half"][0]).contains("coat"))
	assert_true(str(mine["leave"][0]).contains("head office on Anvil"), "the question is answered on Anvil")
	assert_true(str(arc["question"]).contains("head office"))
	for k: String in mine:
		if not k.begins_with("_"):
			assert_true(k in ["gives", "from", "reason", "answers", "question", "half", "arrive", "leave", "steps", "hall", "lake_voice", "light", "tracks", "juno", "ways"],
				k + " is a key systems/story_arc.gd, story/planet_steps.gd, systems/glim/glim_guide.gd or a chapter of planet/planets/rime/tales/ reads")


## "steps": {"hub_wake_3": {"why": "..."}}: Rime's own line for a generated base step
## (PlanetSteps._by_planet; without one the card shows the shared line for every base).
func test_every_base_and_rocket_step_has_its_own_line() -> void:
	var steps: Dictionary = _json("story.json").get("steps", {})
	var made: Array = _ids(PlanetSteps.steps_for(PLANET))
	var said: Dictionary = {}
	for id: String in steps:
		assert_true(made.has(id), id + " is a step the game makes for Rime: %s" % [made])
		assert_true(steps[id] is Dictionary and (steps[id] as Dictionary).keys() == ["why"], id + " holds one why line")
		var why: String = str((steps[id] as Dictionary).get("why", ""))
		_clean(why, id)
		assert_lte(why.length(), LINE_MAX, "%s fits the bar (%d): %s" % [id, why.length(), why])
		assert_false(said.has(why), "said once: " + why)
		said[why] = true
	for id: String in made:
		if id.begins_with("hub_wake_") or id.begins_with("rocket_tier_"):
			assert_true(steps.has(id), id + " has Rime's own line")
	# The rocket lines count bases: they must say what data/rockets.json gives.
	for id: String in steps:
		if not id.begins_with("rocket_tier_"):
			continue
		var tier: int = int(id.get_slice("_", 2))
		var keeps: int = RocketTiers.hub_limit(tier - 1)
		var word: String = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"][keeps]
		assert_true(str(steps[id].why).to_lower().contains(word), "%s says the %d bases the smaller rocket keeps" % [id, keeps])
		var next: Dictionary = {}
		for e: Dictionary in HubPlan.entries(PLANET):
			if int(e["order"]) == keeps + 1:
				next = e
		assert_true(str(steps[id].why).contains(str(next.get("name", "?"))), "%s names the base it is for" % id)


func test_nothing_is_said_twice_across_the_files() -> void:
	var said: Dictionary = {}
	var all: Array[String] = []
	for d: Variant in _route().get("objectives", []):
		for l: Variant in (d as Dictionary).get("lines", []):
			all.append(str(l))
	for c: Dictionary in _json("chapters.json").get("chapters", []):
		all.append(str(c["line"]))
		all.append(str(c["done"]))
	for h: Dictionary in _json("planet.json").get("hubs", []):
		all.append(str(h["reason"]))
		all.append(str(h["hint"]))
	var st: Dictionary = _json("story.json")
	for k: String in ["arrive", "half", "leave", "light", "lake_voice", "hall", "tracks"]:
		for l: Variant in st.get(k, []):
			all.append(str(l))
	for id: String in st.get("steps", {}):
		all.append(str(st["steps"][id]["why"]))
	all.append_array((st.get("juno", {}) as Dictionary).values())
	for l: String in all:
		assert_false(said.has(l), "said once: " + l)
		said[l] = true
	assert_gt(all.size(), 60, "Rime has a voice: %d lines" % all.size())


# --- The shared copies, once they are in place -------------------------------------------------

func test_the_game_reads_this_card_once_it_is_applied() -> void:
	var live: Array = _ids(PlanetSteps.objectives([], PLANET))
	if not live.has("rime_plow"):
		pass_test("not applied yet: the game still reads the short card of data/rime_route.json")
		return
	assert_eq(live, _ids(_built()), "the game's card is this card")
	Chapters._cfg = {}
	var list: Array = Chapters.list(PLANET)
	assert_eq(list, _json("chapters.json").get("chapters", []), "data/chapters.json rime = chapters.json")
	var last: int = -1
	var met: Dictionary = {}
	for i: int in live.size():
		var ch: int = Chapters.of_step(i, live, PLANET)
		assert_gte(ch, last, "%s: chapters only go forward" % live[i])
		last = ch
		met[ch] = true
	assert_eq(met.size(), list.size(), "every chapter is reached on the card")
	assert_eq(Chapters.label(0, PLANET), "Chapter 1 · The frozen camp")
	var k: int = Homeward.planet_index(PLANET)
	StoryArc._cfg = {}
	var opening := StoryArc._lines(k, "arrive")
	assert_eq(opening.size(), (_json("story.json")["arrive"] as Array).size())
	var welcome := StoryArc.arrive_lines(k)
	assert_eq(welcome.slice(0, opening.size()), opening)
	assert_eq(welcome.size(), opening.size() + 1, "WREN adds the local bale rate after the original welcome")
	assert_eq(StoryArc._lines(k, "leave").size(), (_json("story.json")["leave"] as Array).size())
