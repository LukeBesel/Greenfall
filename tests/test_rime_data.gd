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
	GameState.flags = {"rocket_tier": 3}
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
				assert_true(str(e.get("key", "")) in ["hexes_cleaned", "cubes_cashed"], "%s counts a stat the game keeps" % e.get("id"))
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
	assert_eq(total, 7, "Rime's main path (data/planets.json rime.hub_defaults.main_path)")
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
			else:
				GameState.stats[key] = target
				if key == "hexes_cleaned":
					for c: int in int(target):
						(GameState.orbit["hexes_paid"] as Dictionary)[str(c)] = true
		"tower":
			GameState.flags["signal_tower"] = int(target)
		"upgrade":
			GameState.upgrades[key] = int(target)
		"hub_level":
			GameState.world["hub_level"] = int(target)
		"robot":
			fleet.crew[key] = int(target)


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
		if str(d.get("type", "")) == "planet_pct":
			obj.step += 1  # the survey share needs the real globe (tools: see story_apply.md)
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


# --- chapters.json ----------------------------------------------------------------------------

func test_chapters_start_on_the_card_in_order_and_cover_it() -> void:
	var ids: Array = _ids(_built())
	var chapters: Array = _json("chapters.json").get("chapters", [])
	assert_between(chapters.size(), 5, 7, "five to seven chapters")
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
	assert_eq(str((chapters[-1] as Dictionary)["starts_at"]), "rime_exit", "the last chapter is the leave gate")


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
			assert_true(k in ["gives", "from", "reason", "answers", "question", "half", "arrive", "leave", "steps"],
				k + " is a key systems/story_arc.gd or story/planet_steps.gd reads")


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
	for k: String in ["arrive", "leave"]:
		for l: Variant in st.get(k, []):
			all.append(str(l))
	for id: String in st.get("steps", {}):
		all.append(str(st["steps"][id]["why"]))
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
	assert_eq(StoryArc.arrive_lines(k).size(), (_json("story.json")["arrive"] as Array).size())
	assert_eq(StoryArc._lines(k, "leave").size(), (_json("story.json")["leave"] as Array).size())
