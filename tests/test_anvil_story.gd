extends GutTest
## Anvil's guided route and story text (data/anvil_route.json, data/planets/anvil/): every one of
## the 20 bases has a reason, a hint and a one-line desc; the card's ids are unique and keep the
## four ids the code names; the chapters cover the chain; Juno has a line for every step; the
## goals are sound. Text rules: money is Ingots, never cubes, and the word "dig" is not used.

const ROUTE: String = "res://data/anvil_route.json"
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
			if not k.begins_with("_") and k not in ["id", "type", "key", "starts_at", "text_source", "props_wanted", "from", "answers"]:
				_strings(v[k], out, k)
	elif v is Array:
		for e: Variant in v:
			_strings(e, out, key)
	elif v is String and key != "":
		out.append(v)


func test_every_base_has_a_reason_a_hint_and_a_desc() -> void:
	var text: Dictionary = Economy.read_json(DIR + "hubs_text.json")["hubs"]
	assert_eq(_hubs().size(), 20)
	assert_eq(text.size(), 20, "one text block per base")
	var reasons: Dictionary = {}
	for h: Dictionary in _hubs():
		var id: String = str(h["id"])
		assert_true(text.has(id), "%s has its text" % id)
		var t: Dictionary = text.get(id, {})
		for k: String in ["reason", "hint", "desc"]:
			var s: String = str(t.get(k, ""))
			assert_ne(s, "", "%s has a %s" % [id, k])
			assert_lt(s.length(), 90, "%s %s fits the card" % [id, k])
			assert_false("\n" in s, "%s %s is one line" % [id, k])
		assert_false(reasons.has(t.get("reason")), "%s has its own reason" % id)
		reasons[t.get("reason")] = true
		# A wake hint names the landmark the player must find there.
		if not h.get("home", false):
			assert_string_contains(str(t.get("hint", "")), str((h["landmark"] as Dictionary)["name"]))


func test_planets_json_reasons_are_never_missing_once_pasted() -> void:
	# data/planets.json is shared: until the texts are pasted there, bases 9 to 20 have no reason.
	# When any optional base has one, all of them must match this thread's file.
	var text: Dictionary = Economy.read_json(DIR + "hubs_text.json")["hubs"]
	var pasted: bool = false
	for h: Dictionary in _hubs():
		if int(h["order"]) > 8 and str(h.get("reason", "")) != "":
			pasted = true
	if not pasted:
		pass_test("the base texts are not in data/planets.json yet")
		return
	for h: Dictionary in _hubs():
		for k: String in ["reason", "hint", "desc"]:
			assert_eq(str(h.get(k, "")), str(text[h["id"]][k]), "%s %s" % [h["id"], k])


func test_chain_ids_are_unique_and_keep_the_ids_the_code_names() -> void:
	var ids: Array = _ids()
	var seen: Dictionary = {}
	for id: String in ids:
		assert_ne(id, "")
		assert_false(seen.has(id), "%s comes once" % id)
		seen[id] = true
	assert_eq(ids[0], "anvil_gate", "the first job (Objectives.restore_away_hexes)")
	var last: int = -1
	for id: String in ["anvil_gate", "anvil_tower", "hub_fly_2", "hub_fly_3", "hub_fly_4", "anvil_trail", "hub_fly_5", "hub_fly_6",
			"hub_fly_7", "hub_fly_8", "hub_wake_8", "anvil_power", "anvil_restore"]:
		assert_gt(ids.find(id), last, "%s is on the card, in order" % id)
		last = ids.find(id)
	assert_eq(ids.back(), "anvil_restore")
	assert_lt(ids.find("anvil_tower"), ids.find("anvil_bay"), "WREN's first line comes after her tower")


func test_every_main_base_is_flown_to_and_woken_in_order() -> void:
	var ids: Array = _ids()
	for k: int in range(2, 9):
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
	var tower: int = ids.find("anvil_tower")
	for i: int in tower + 1:
		assert_false(_chain()[i].get("radio", false), "%s: no radio line before the tower stands" % ids[i])
		assert_true((_chain()[i].get("lines", []) as Array).is_empty(), "%s: nothing for WREN to say yet" % ids[i])


func test_survey_marks_after_15_percent_are_ones_the_card_knows() -> void:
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
	assert_eq(prior, 1.0, "the card ends with Anvil clean")


func test_chapters_cover_the_chain() -> void:
	var list: Array = Economy.read_json(DIR + "chapters.json")["anvil"]
	var ids: Array = _ids()
	assert_gte(list.size(), 5)
	assert_eq(ids.find(str(list[0]["starts_at"])), 0, "the first chapter starts with the first step")
	var last: int = -1
	var names: Dictionary = {}
	for ch: Dictionary in list:
		var at: int = ids.find(str(ch["starts_at"]))
		assert_gt(at, last, "chapter %s starts on the card, after the one before" % ch["id"])
		last = at
		assert_ne(str(ch.get("title", "")), "")
		assert_ne(str(ch.get("done", "")), "")
		assert_lt(str(ch.get("line", "")).length(), 70, "%s: WREN's chapter line is short" % ch["id"])
		assert_false(names.has(ch["id"]) or names.has(ch["title"]), "chapter ids and titles are unique")
		names[ch["id"]] = true
		names[ch["title"]] = true
	# No chapter runs longer than nine cards.
	var starts: Array = list.map(func(ch: Dictionary) -> int: return ids.find(str(ch["starts_at"])))
	starts.append(ids.size())
	for i: int in list.size():
		assert_lte(int(starts[i + 1]) - int(starts[i]), 9, "chapter %s is not too long" % list[i]["id"])


func test_chapters_work_once_pasted_into_the_shared_file() -> void:
	if Chapters.list("anvil").is_empty():
		pass_test("data/chapters.json has no anvil list yet")
		return
	var ids: Array = _ids()
	assert_eq(Chapters.of_step(0, ids, "anvil"), 0)
	assert_eq(Chapters.of_step(ids.size() - 1, ids, "anvil"), Chapters.list("anvil").size() - 1)
	for i: int in ids.size():
		assert_gte(Chapters.of_step(i, ids, "anvil"), 0, "%s is in a chapter" % ids[i])


func test_juno_has_a_line_for_every_step() -> void:
	var juno: Dictionary = Economy.read_json(DIR + "story.json")["juno"]
	for id: String in _ids():
		assert_ne(str(juno.get(id, "")), "", "Juno has a line for %s" % id)
		assert_lt(str(juno.get(id, "")).length(), 70, "%s: Juno is brief" % id)
	for id: String in juno:
		assert_true(_ids().has(id), "%s is a step on the card" % id)


func test_goals_are_sound() -> void:
	var goals: Array = Economy.read_json(ROUTE)["goals"]
	assert_gte(goals.size(), 40)
	assert_eq(PlanetSteps.goals([], "anvil").size(), goals.size(), "the game reads these goals on Anvil")
	var reasons: Dictionary = Economy.read_json(DIR + "story.json")["goal_reasons"]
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
		var kind: String = "%s:%s" % [g["type"], g.get("key", "")]
		assert_gt(float(g["target"]), float(best.get(kind, 0.0)), "%s asks for more than the %s goal before it" % [id, kind])
		best[kind] = float(g["target"])
	for k: int in range(2, 9):
		assert_ne(str(reasons.get("hub_wake_%d" % k, "")), "", "waking base %d says why" % k)


func test_text_rules() -> void:
	var all: Array = []
	_strings(Economy.read_json(ROUTE), all)
	for f: String in ["hubs_text.json", "chapters.json", "story.json", "story_arc_anvil.json"]:
		_strings(Economy.read_json(DIR + f), all)
	assert_gt(all.size(), 200)
	var dig := RegEx.create_from_string("(?i)\\b(dig|digs|digging|dug)\\b")
	for s: String in all:
		assert_null(dig.search(s), "no digging: %s" % s)
		assert_false("cube" in s.to_lower(), "money on Anvil is Ingots: %s" % s)
		assert_false("—" in s or "  " in s, "plain punctuation: %s" % s)


func test_the_story_arc_block_keeps_what_anvil_gives() -> void:
	var mine: Dictionary = Economy.read_json(DIR + "story_arc_anvil.json")["anvil"]
	var live: Dictionary = Economy.read_json("res://data/story_arc.json")["planets"]["anvil"]
	assert_eq(mine["gives"], live["gives"], "fuel and power must still add up to what home needs")
	for k: String in ["reason", "arrive", "half", "leave", "question", "answers", "from"]:
		assert_true(mine.has(k), "the block has %s" % k)


## The card, step by step, as the game words it (Objectives.texts). Printed so a run of this test
## shows the order a player sees; every card has a title and a why line.
func test_the_card_reads_in_order() -> void:
	var chain: Array = _chain()
	var ids: Array = _ids()
	var chapters: Array = Economy.read_json(DIR + "chapters.json")["anvil"]
	var starts: Dictionary = {}
	for i: int in chapters.size():
		starts[str(chapters[i]["starts_at"])] = "Chapter %d · %s" % [i + 1, chapters[i]["title"]]
	for i: int in chain.size():
		var t: Array[String] = Objectives.texts(chain[i])
		if starts.has(ids[i]):
			gut.p("-- %s" % starts[ids[i]])
		gut.p("%2d  %-16s %s | %s" % [i + 1, ids[i], t[0], t[1]])
		assert_ne(t[0], "", "%s has a title" % ids[i])
		assert_ne(t[1], "", "%s has a why line" % ids[i])
