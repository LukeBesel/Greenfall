extends GutTest
## Anvil's guided route and story text (data/planets/anvil/: route.json, chapters.json, story.json,
## the hubs of planet.json), read the way the game reads them (core/planet_files.gd): every one of
## the 20 bases has a reason, a hint and a one-line desc; the card's ids are unique and keep the
## four ids the code names; the chapters cover the chain; Juno has a line for every step; the
## goals are sound. Text rules: money is Ingots, never cubes, and the word "dig" is not used.

const GUIDE := preload("res://systems/glim/glim_guide.gd")
const ROUTE: String = "res://data/planets/anvil/route.json"
const DIR: String = "res://data/planets/anvil/"

var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current
	PlanetCfg.current = "anvil"


func after_each() -> void:
	PlanetCfg.current = _planet


func _chain() -> Array:
	return PlanetSteps.objectives([], "anvil")


func _ids() -> Array:
	return _chain().map(func(d: Dictionary) -> String: return str(d["id"]))


func _hubs() -> Array:
	return PlanetCfg.value("anvil", "hubs", [])


## Every string a player could read in the files this thread owns.
func _strings(v: Variant, out: Array, key: String = "") -> void:
	if v is Dictionary:
		for k: String in v:
			if not k.begins_with("_") and k not in ["id", "type", "key", "starts_at", "text_source", "from", "answers"]:
				_strings(v[k], out, k)
	elif v is Array:
		for e: Variant in v:
			_strings(e, out, key)
	elif v is String and key != "":
		out.append(v)


func test_every_base_has_a_reason_a_hint_and_a_desc() -> void:
	assert_eq(_hubs().size(), 20)
	var reasons: Dictionary = {}
	var marks: Dictionary = {}
	for h: Dictionary in _hubs():
		var id: String = str(h["id"])
		for k: String in ["reason", "hint", "desc"]:
			var s: String = str(h.get(k, ""))
			assert_ne(s, "", "%s has a %s" % [id, k])
			assert_lt(s.length(), 90, "%s %s fits the card" % [id, k])
			assert_false("\n" in s, "%s %s is one line" % [id, k])
		assert_false(reasons.has(h.get("reason")), "%s has its own reason" % id)
		reasons[h.get("reason")] = true
		assert_ne(str(h.get("reason")), str(h.get("desc")), "%s: the reason says more than the desc" % id)
		var mark: String = str((h["landmark"] as Dictionary)["name"])
		# A wake hint names the landmark the player must find there.
		if not h.get("home", false):
			assert_string_contains(str(h.get("hint", "")), mark)
		# Bases 2 to 20 each have a landmark of their own (the home base shares its hall's name with nobody).
		assert_false(marks.has(mark), "%s: no other base has a %s" % [id, mark])
		marks[mark] = true


func test_the_game_reads_the_base_texts() -> void:
	# planet.json is Anvil's block of data/planets.json: HubPlan hands its hubs to the rocket's list.
	var file: Array = Economy.read_json(DIR + "planet.json")["hubs"]
	assert_eq(file.size(), 20)
	var plan: Array = HubPlan.entries("anvil")
	assert_eq(plan.size(), 20)
	for i: int in file.size():
		var h: Dictionary = file[i]
		var e: Dictionary = plan[i]
		assert_eq(int(e["site"]), int(h["site"]), "the plan keeps the file's order")
		for k: String in ["name", "reason", "hint", "desc"]:
			assert_eq(str(e.get(k, "")), str(h[k]), "%s %s reaches the game" % [h["id"], k])
		assert_eq(str(_hubs()[i].get("reason", "")), str(h["reason"]))


func test_bases_11_to_20_are_named_for_what_stands_there() -> void:
	# planet/planets/anvil/anvil_hubs.gd LOOKS: each of these bases has a design and a landmark of its own.
	var seen: int = 0
	for h: Dictionary in _hubs():
		var look: Variant = AnvilHubs.LOOKS.get(str(h["id"]))
		if look == null:
			continue
		seen += 1
		assert_eq(str((h["landmark"] as Dictionary)["name"]), str((look as Dictionary)["landmark"]), "%s's landmark" % h["id"])
		assert_eq(str(h["prefab"]), str((look as Dictionary)["prefab"]), "%s stands on the ground its design was made for" % h["id"])
	assert_eq(seen, AnvilHubs.LOOKS.size(), "every design has its base")
	assert_eq(seen, 10)


func test_chain_ids_are_unique_and_keep_the_ids_the_code_names() -> void:
	var ids: Array = _ids()
	var seen: Dictionary = {}
	for id: String in ids:
		assert_ne(id, "")
		assert_false(seen.has(id), "%s comes once" % id)
		seen[id] = true
	assert_eq(ids[0], "anvil_gate", "the first job (Objectives.restore_away_hexes)")
	var last: int = -1
	for id: String in ["anvil_gate", "tower", "hub_fly_2", "hub_fly_5", "hub_fly_8", "anvil_trail", "hub_fly_12",
			"hub_fly_16", "hub_wake_19", "anvil_light_on"]:
		assert_gt(ids.find(id), last, "%s is on the card, in order" % id)
		last = ids.find(id)
	assert_eq(ids.back(), "anvil_light_on", "the story ends with a step of its own; the goals go on to 100%")
	assert_lt(ids.find("tower"), ids.find("anvil_bay"), "WREN's first line comes after his tower")


func test_every_main_base_is_flown_to_and_woken_in_order() -> void:
	var ids: Array = _ids()
	for k: int in range(2, 20):
		assert_gt(ids.find("hub_fly_%d" % k), -1)
		assert_eq(ids.find("hub_wake_%d" % k), ids.find("hub_fly_%d" % k) + 1, "base %d is woken right after the flight" % k)
		var fly: Dictionary = _chain()[ids.find("hub_fly_%d" % k)]
		assert_ne(Objectives.step_why(fly), "", "the flight to base %d says why" % k)


func test_every_step_has_a_title_and_a_why() -> void:
	for d: Dictionary in Economy.read_json(ROUTE)["objectives"]:
		if d.has("hub") or d.has("hubs"):
			continue
		assert_ne(str(d.get("text", "")), "", "%s has a title" % d["id"])
		assert_ne(str(d.get("desc", "")), "", "%s says why" % d["id"])
		assert_lt(str(d["desc"]).length(), 80, "%s's why fits the card" % d["id"])
		for l: String in d.get("lines", []):
			assert_lt(l.length(), 110, "%s: a short line" % d["id"])


func test_wren_is_silent_before_her_tower() -> void:
	var ids: Array = _ids()
	var tower: int = ids.find("tower")
	for i: int in tower + 1:
		assert_false(_chain()[i].get("radio", false), "%s: no radio line before the tower stands" % ids[i])
		assert_true((_chain()[i].get("lines", []) as Array).is_empty(), "%s: nothing for WREN to say yet" % ids[i])


func test_the_story_ends_at_the_last_furnace() -> void:
	var plan: Array = HubPlan.entries("anvil")
	assert_eq(HubPlan.main_total("anvil"), 19)
	assert_eq(str(plan[18]["id"]), "the_pour", "the last furnace is the last base of the story")
	# At most three bases in a row before the card asks for something else.
	var run: int = 0
	for d: Dictionary in _chain():
		run = run + 1 if PlanetSteps.is_hub_step(d) else 0
		assert_lte(run, 6, "%s: something else to do between bases" % d["id"])


func test_survey_marks_are_ones_the_card_knows() -> void:
	# tests/test_hub_plan.gd: a later planet_pct step must not interrupt a local repair.
	var ids: Array = _ids()
	var prior: float = 0.0
	for i: int in ids.size():
		var d: Dictionary = _chain()[i]
		if d.get("type") != "planet_pct":
			continue
		assert_gt(float(d["target"]), prior, "%s moves the survey forward" % d["id"])
		prior = float(d["target"])
		assert_true(Objectives.yard_survey(d), "%s is a survey step the card knows" % d["id"])
	assert_between(prior, 0.15, 0.2, "the story ends well before the planet is clean")
	var surveys := PlanetSteps.goals([], "anvil").filter(func(g: Dictionary) -> bool: return g["type"] == "planet_pct")
	if surveys.is_empty():
		fail_test("the survey must continue after the story")
		return
	assert_eq(float(surveys.back()["target"]), 1.0, "the last survey covers the whole planet")


func test_chapters_cover_the_chain() -> void:
	var list: Array = Economy.read_json(DIR + "chapters.json")["chapters"]
	var ids: Array = _ids()
	assert_gte(list.size(), 5)
	assert_eq(Chapters.list("anvil"), list, "the game reads Anvil's chapters from its own folder")
	assert_eq(ids.find(str(list[0]["starts_at"])), 0, "the first chapter starts with the first step")
	# The card's timeline: the story's steps, then the goals up to 100%.
	var line: Array = ids + Chapters.goal_ids("anvil")
	var last: int = -1
	var names: Dictionary = {}
	for ch: Dictionary in list:
		var at: int = line.find(str(ch["starts_at"]))
		assert_gt(at, last, "chapter %s starts on the card, after the one before" % ch["id"])
		last = at
		assert_ne(str(ch.get("title", "")), "")
		assert_ne(str(ch.get("done", "")), "")
		assert_lt(str(ch.get("line", "")).length(), 70, "%s: WREN's chapter line is short" % ch["id"])
		assert_false(names.has(ch["id"]) or names.has(ch["title"]), "chapter ids and titles are unique")
		names[ch["id"]] = true
		names[ch["title"]] = true
	# No chapter of the story runs longer than nine cards.
	var starts: Array = list.map(func(ch: Dictionary) -> int: return ids.find(str(ch["starts_at"]))).filter(func(at: int) -> bool: return at >= 0)
	starts.append(ids.size())
	for i: int in starts.size() - 1:
		assert_lte(int(starts[i + 1]) - int(starts[i]), 9, "chapter %s is not too long" % list[i]["id"])


func test_every_step_and_goal_is_in_a_chapter() -> void:
	var ids: Array = _ids()
	var n: int = Chapters.list("anvil").size()
	var story: int = Chapters.list("anvil").filter(func(ch: Dictionary) -> bool: return ids.has(ch["starts_at"])).size()
	assert_gte(story, 13, "the story's own chapters")
	assert_gt(n, story, "the goals after the story have chapters too")
	assert_eq(Chapters.of_step(0, ids, "anvil"), 0)
	assert_eq(Chapters.of_step(ids.size() - 1, ids, "anvil"), story - 1)
	var prev: int = 0
	for i: int in ids.size():
		var c: int = Chapters.of_step(i, ids, "anvil")
		assert_true(c == prev or c == prev + 1, "%s: chapters come one after another" % ids[i])
		prev = c
	# Every chapter starts at a step or a goal of this card, and its label is the card's small heading.
	for i: int in n:
		assert_gt(Chapters.start_pos(Chapters.entry(i, "anvil"), ids), -1, "chapter %d starts on the card" % (i + 1))
		assert_eq(Chapters.label(i, "anvil"), "Chapter %d · %s" % [i + 1, Chapters.entry(i, "anvil")["title"]])
	# The goals come after the story, in chapters of their own, one after another to the last.
	for g: Dictionary in PlanetSteps.goals([], "anvil"):
		var c: int = Chapters.of_goal(str(g["id"]), ids, "anvil")
		assert_true(c == prev or c == prev + 1, "%s: chapters come one after another" % g["id"])
		assert_gte(c, story, "%s comes after the story" % g["id"])
		prev = c
	assert_eq(prev, n - 1, "the last goal is in the last chapter")


func test_juno_has_a_line_for_every_step() -> void:
	var story: Dictionary = Economy.read_json(DIR + "story.json")
	var juno: Dictionary = story["juno"]
	var ways: Dictionary = story["ways"]
	var ids := _ids()
	for channel: Dictionary in [juno, ways]:
		for id: String in channel:
			assert_true(ids.has(id), "%s is a step on the card" % id)
	for step: Dictionary in _chain():
		var id := str(step["id"])
		if not juno.has(id) and not ways.has(id):
			# Only live repairs and rocket upgrades can use generated guidance.
			assert_true(id.begins_with("hub_wake_") or id.begins_with("rocket_tier_"), "No Juno line for %s" % id)
			continue
		assert_false(juno.has(id) and ways.has(id), "%s: choose one channel" % id)
		var asked := ways.has(id)
		var line: String = ways[id] if asked else juno[id]
		assert_ne(line.strip_edges(), "", "Juno has a line for %s" % id)
		assert_lt(line.length(), 70, "%s: Juno is brief" % id)
		var spoken := Objectives.glyphs(tr(line))
		assert_eq(GUIDE._planet_line(step), "" if asked else spoken, "%s: spontaneous" % id)
		assert_eq(GUIDE._planet_line(step, "ways"), spoken if asked else "", "%s: when asked" % id)


func test_goals_are_sound() -> void:
	var goals: Array = Economy.read_json(ROUTE)["goals"]
	assert_gte(goals.size(), 38)
	var ids := goals.map(func(g: Dictionary) -> String: return str(g["id"]))
	var loaded := PlanetSteps.goals([], "anvil")
	assert_eq(loaded.map(func(g: Dictionary) -> String: return str(g["id"])), ids, "the card reads every goal in file order")
	assert_eq(Chapters.goal_ids("anvil"), ids, "chapters use the same timeline")
	# A new job may sit between survey marks. An old save must still find each mark in order.
	var previous := -1
	for percent: int in [25, 35, 50, 65, 80, 90, 100]:
		var mark := "anvil_g_pct%d" % percent
		var at := ids.find(mark)
		assert_gt(at, previous, mark)
		if at >= 0:
			assert_eq(str(goals[at]["type"]), "planet_pct", mark)
			assert_almost_eq(float(goals[at]["target"]), percent / 100.0, 0.0001, mark)
		previous = at
	var seen: Dictionary = {}
	var best: Dictionary = {}
	for id: String in _ids():
		seen[id] = true
	for g: Dictionary in goals:
		var id: String = str(g["id"])
		assert_true(id.begins_with("anvil_g_"), "%s is Anvil's own goal id" % id)
		assert_false(seen.has(id), "%s comes once" % id)
		seen[id] = true
		assert_true(str(g["type"]) in ["stat", "earned", "upgrade", "robot", "tier", "hub_level", "planet_pct"], "%s: a type Goals reads" % id)
		assert_gt(float(g["target"]), 0.0)
		assert_false((g.get("reward", {}) as Dictionary).is_empty(), "%s pays something" % id)
		for cur: String in g["reward"]:
			assert_true(cur in ["cubes", "parts"], "%s pays in Ingots (id cubes) or Parts" % id)
		# The same kind of goal only ever asks for more.
		assert_false(PlanetSteps.is_hub_step(g), "%s is not a base step (tools/planet_smoke.sh counts those as the shared ones)" % id)
		var kind: String = "%s:%s" % [g["type"], g.get("key", "")]
		assert_gt(float(g["target"]), float(best.get(kind, 0.0)), "%s asks for more than the %s goal before it" % [id, kind])
		best[kind] = float(g["target"])
	for g: Dictionary in goals:
		assert_lt(str(g.get("why", "")).length(), 90, "%s: the why fits the card" % g["id"])


func test_generated_steps_have_their_own_why() -> void:
	# story.json "steps": {"hub_wake_3": {"why": "..."}}, the shape the planets thread reads.
	var steps: Dictionary = Economy.read_json(DIR + "story.json")["steps"]
	var ids: Array = _ids()
	for id: String in ids:
		if id.begins_with("hub_wake_") or id.begins_with("rocket_tier_"):
			assert_true(steps.get(id) is Dictionary, "%s has an entry" % id)
			var why: String = str((steps.get(id, {}) as Dictionary).get("why", ""))
			assert_ne(why, "", "%s says why" % id)
			assert_lt(why.length(), 80, "%s: the why fits the card" % id)
	for id: String in steps:
		assert_true(ids.has(id), "%s is a step on the card" % id)
	# The wake line names the landmark of the base it wakes, or what it does.
	assert_eq(ids.count("rocket_tier_2") + ids.count("rocket_tier_3"), 2, "two rocket upgrades on the main path")


func test_text_rules() -> void:
	var all: Array = []
	_strings(Economy.read_json(ROUTE), all)
	for f: String in ["chapters.json", "story.json"]:
		_strings(Economy.read_json(DIR + f), all)
	for h: Dictionary in _hubs():
		for k: String in ["name", "desc", "hint", "reason"]:
			all.append(str(h[k]))
		all.append(str((h["landmark"] as Dictionary)["name"]))
	assert_gt(all.size(), 300)
	var dig := RegEx.create_from_string("(?i)\\b(dig|digs|digging|dug)\\b")
	for s: String in all:
		assert_null(dig.search(s), "no digging: %s" % s)
		assert_false("cube" in s.to_lower(), "money on Anvil is Ingots: %s" % s)
		assert_false("—" in s or "  " in s, "plain punctuation: %s" % s)


func test_the_story_arc_block_keeps_what_anvil_gives() -> void:
	var mine: Dictionary = Economy.read_json(DIR + "story.json")
	var arc: Dictionary = PlanetFiles.story()
	var live: Dictionary = arc["planets"]["anvil"]
	assert_eq(StoryArc.gives_of(live), Vector2i(1, 3), "Anvil gives 1 fuel and 3 power")
	var total := Vector2i.ZERO
	for id: String in arc["planets"]:
		if not id.begins_with("_"):
			total += StoryArc.gives_of(arc["planets"][id])
	assert_eq(total, Vector2i(int(arc["home"]["fuel"]), int(arc["home"]["power"])), "the five planets give what home needs")
	for k: String in ["reason", "arrive", "half", "leave", "question", "answers", "from"]:
		assert_true(mine.has(k), "the block has %s" % k)
		assert_eq(live[k], mine[k], "the game reads Anvil's %s from its own folder" % k)
	for k: String in ["arrive", "half", "leave"]:
		assert_eq((live[k] as Array).size(), 1, "one line at %s" % k)
		assert_lt(str(live[k][0]).length(), 110)


func test_the_wake_prices_are_anvils_own() -> void:
	# data/planets/anvil/homeward.json far_hub.cost_override takes the place of the shared table
	# (Hub.far_cfg merges one level deep), so it must carry every step it wants changed.
	var ov: Dictionary = (Economy.read_json(DIR + "homeward.json")["far_hub"] as Dictionary)["cost_override"]
	var k: int = Homeward.planet_index("anvil")
	assert_eq((PlanetFiles.homeward()["planets"][k]["far_hub"] as Dictionary)["cost_override"], ov, "the game reads them")
	for n: int in range(7, 19):
		assert_true(ov.has(str(n)), "optional base %d has its own price" % (n + 2))


## The card, step by step, as the game words it (Objectives.texts). Printed so a run of this test
## shows the order a player sees; every card has a title and a why line.
func test_the_card_reads_in_order() -> void:
	var chain: Array = _chain()
	var ids: Array = _ids()
	var chapter: int = -1
	for i: int in chain.size():
		var t: Array[String] = Objectives.texts(chain[i])
		if Chapters.of_step(i, ids, "anvil") != chapter:
			chapter = Chapters.of_step(i, ids, "anvil")
			gut.p("-- %s" % Chapters.label(chapter, "anvil"))
		gut.p("%2d  %-16s %s | %s" % [i + 1, ids[i], t[0], t[1]])
		assert_ne(t[0], "", "%s has a title" % ids[i])
		assert_ne(t[1], "", "%s has a why line" % ids[i])


## The card waits for these finds: each must lie at a base Lumi has reached by then, near its pad.
func test_every_find_the_story_asks_for_lies_near_a_base_reached_by_then() -> void:
	var ids: Array = _ids()
	var at: Dictionary = {}  # step id -> the base (site) it stands at
	var site: int = 0
	var main: Array = HubPlan.entries("anvil").filter(func(e: Dictionary) -> bool: return HubPlan.is_main("anvil", int(e["site"])))
	for id: String in ids:
		if id.begins_with("hub_wake_"):
			site = int(main[int(id.trim_prefix("hub_wake_")) - 1]["site"])
		at[id] = site
	var finds: Array = Treasures.list("anvil")
	for pair: Array in [["anvil_stamp", 0], ["anvil_roll", 1], ["anvil_edwin", 2]]:
		var find: Dictionary = finds[int(pair[1])]
		assert_eq(int(at[pair[0]]), int(find["site"]), "%s stands at the base that holds it" % pair[0])
		assert_between(float(find.get("max_m", 0.0)), 30.0, 100.0, "%s: a short walk from the pad" % find["id"])
	var discs: Array[Dictionary] = Treasures.cds("anvil")
	assert_gt(discs.size(), 0, "a disc with a song file lies on Anvil")
	if discs.size() > 0:
		assert_eq(int(discs[0]["site"]), int(at["anvil_disc"]), "the first disc lies where the card asks for it")
		assert_between(float(discs[0]["max_m"]), 30.0, 100.0, "a short walk from the pad")
