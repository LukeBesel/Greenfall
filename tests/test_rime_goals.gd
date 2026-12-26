extends GutTest
## Rime's own goals after its story ("goals" in data/planets/rime/route.json). The card shows them one after
## another, so one that never counts would hide all that follow. Here each one is done the way the game does it
## (a robot's find is kept, a base is woken, a bench is put down) and has to count then and not one step sooner.
## None may be done by itself: not at the landing with a full bag from other planets, not in an older save.

const PLANET: String = "rime"
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const NEW_WORDS: String = "res://tools/words/new/"
const AVOID: Array[String] = ["station", "outpost", "cubes", "credits", "garbage", "!"]
const TEXT_MAX: int = 40
const SHORT_MAX: int = 24
const WHY_MAX: int = 80
## The three goals Rime had before: saves hold these ids.
const OLD_IDS: Array[String] = ["rime_plow_3", "rime_pct30", "rime_pct50"]
const STATE: Array[String] = ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "unknown_keys", "created_unix", "saved_unix"]
const IceBlocks := preload("res://planet/planets/rime/fun/ice_blocks.gd")
const Lights := preload("res://planet/planets/rime/fun/lights.gd")


class Crew extends Node:
	var crew: Dictionary = {}

	func count(type_id: String) -> int:
		return int(crew.get(type_id, 0))

	func robot_total() -> int:
		var n: int = 0
		for k: String in crew:
			n += int(crew[k])
		return n


## The survey of the land, set by hand.
class Survey extends OrbitSites:
	var share: float = 0.0

	func planet_fraction() -> float:
		return share


class Yard extends Node3D:
	var fleet: Crew
	var hex_levels: HexLevels
	var orbit: SliceOrbit
	var patch: Node3D


class Lawn extends Node3D:
	var field: HexField
	var layout: CityLayout


var _state: Dictionary = {}
var _profile: Dictionary
var _persist: bool
var _planet: String
var _plan: String
var _yard: Yard
var _survey: Survey


func before_each() -> void:
	for k: String in STATE:
		_state[k] = GameState.get(k)
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	_plan = HubPlan.active_planet
	CradleMode.persist = false


func after_each() -> void:
	for k: String in STATE:
		GameState.set(k, _state[k])
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	HubPlan.active_planet = _plan
	HubPlan.reload()


## Lumi's first landing on Rime, with all that travels along from the planets before it.
func _land() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	for id: String in FaunaRules.ids():
		Codex.unlock("animals:" + id)
	var carry: Dictionary = CradleMode._carry_flags()
	carry["rocket_tier"] = 3
	Homeward.make_planet_world(Homeward.planet_index(PLANET))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = PLANET
	HubPlan.active_planet = PLANET
	HubPlan.reload()
	CradleMode.prepare_new_world_state(carry)
	# the shelf of keepsakes comes along too (LockerItems)
	var kept: Array = []
	for pid: String in Treasures.planets():
		if pid != PLANET:
			for d: Dictionary in Treasures.all(pid):
				kept.append(str(d["id"]))
	GameState.flags["treasures"] = kept
	GameState.stats["treasures_found"] = float(kept.size())
	_yard = autofree(Yard.new())
	_yard.fleet = autofree(Crew.new())
	for type_id: Variant in GameState.flags.get("late_start_robots", []):
		_yard.fleet.crew[str(type_id)] = _yard.fleet.count(str(type_id)) + 1
	_yard.hex_levels = autofree(HexLevels.new())
	_survey = autofree(Survey.new())
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.sites = _survey


func _goals() -> Goals:
	var g: Goals = autofree(Goals.new())
	g.world = _yard
	g.load_chain()
	return g


func _route() -> Dictionary:
	return PlanetFiles.read(PLANET, "route.json")


func _own() -> Array:
	return _route().get("goals", [])


func _open(g: Goals) -> Array:
	var out: Array = []
	for i: int in g.chain.size():
		if g.value_of(i) >= g.target_of(i):
			out.append(str(g.chain[i]["id"]))
	return out


# --- None by itself -------------------------------------------------------------------------------------

func test_a_landing_with_a_full_bag_finishes_none() -> void:
	_land()
	assert_gt((GameState.flags["treasures"] as Array).size(), 6, "keepsakes of the other planets came along")
	assert_gt(_yard.fleet.robot_total(), 0, "and the robots of the landing")
	assert_true(Codex.is_unlocked("animals:gull"), "and the book, with animals met elsewhere")
	var g := _goals()
	assert_eq(g.chain.map(func(d: Dictionary) -> String: return str(d["id"])), _own().map(func(d: Dictionary) -> String: return str(d["id"])), "the card runs Rime's own goals")
	for i: int in g.chain.size():
		assert_lt(g.value_of(i), g.target_of(i), "%s is still to do" % g.chain[i]["id"])
	assert_eq(g.absorb(), {}, "nothing is paid for landing")
	assert_eq(g.done_count(), 0)


## A save from before these goals, soon after the ride at the end of the story: ten bases awake besides the
## first, a tenth of the land clean, the eight Frost Plows paid, and none of the new counters in it.
func test_an_older_save_finishes_none_by_itself() -> void:
	_land()
	GameState.flags["goals_done"] = ["rime_plow_3"]
	GameState.stats = {"hexes_cleaned": 4000.0, "hubs_seen": 10.0, "hubs_woken": 10.0, "cubes_cashed": 60.0, "robots_built": 40.0,
		"research_done": 5.0, "treasures_found": GameState.stats["treasures_found"], "cubes_earned_total": BigNum.from_float(3.0e7).serialize()}
	_yard.fleet.crew = {"scoopie": 12, "haulbug": 9, "frost_plow": 8}
	_survey.share = Homeward.leave_pct(Homeward.planet_index(PLANET))
	var g := _goals()
	assert_eq(_open(g), ["rime_plow_3"], "no other holds yet")
	assert_eq(g.absorb(), {}, "and nothing is paid again")
	assert_eq(g.done_count(), 1, "what was done stays done")
	assert_eq(str(g.chain[g.current()[0]]["id"]), "rime_g_ice", "the first new one is on the card")
	var ids: Array = _own().map(func(d: Dictionary) -> String: return str(d["id"]))
	for id: String in OLD_IDS:
		assert_has(ids, id, "an id saves hold")


# --- Each one counts --------------------------------------------------------------------------------------

## The whole list from the first to the last, each goal done by the code that does it in the game.
func test_every_goal_can_be_reached_and_counts() -> void:
	_land()
	GameState.stats["cubes_earned_total"] = BigNum.from_float(3.0e7).serialize()
	var g := _goals()
	for i: int in g.chain.size():
		var d: Dictionary = g.chain[i]
		var id: String = str(d["id"])
		assert_eq(g.current()[0], i, "%s is next on the card" % id)
		GameState.currencies = {"cubes": BigNum.from_float(1.0e12), "parts": BigNum.from_float(1.0e12)}
		_do(d, false)
		assert_lt(g.value_of(i), g.target_of(i), "%s: one short is not enough" % id)
		_do(d, true)
		assert_gte(g.value_of(i), g.target_of(i), "%s counts" % id)
		var due: Dictionary = g.reward_of(i)
		var parts: float = GameState.get_currency("parts").to_float()
		assert_eq(g.absorb(1).size(), due.size(), "%s is paid" % id)
		assert_true(g.is_done(i), "%s is done" % id)
		assert_almost_eq(GameState.get_currency("parts").to_float() - parts, float(due.get("parts", 0.0)), 0.5, "%s: its Parts" % id)
	assert_eq(g.current(), [] as Array[int], "nothing is left")
	# A save and a load: all of it is still done, and still counts without the list of done goals.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	assert_eq(_goals().done_count(), g.chain.size())
	GameState.flags.erase("goals_done")
	assert_eq(_open(_goals()).size(), g.chain.size(), "what was done is in the save by itself")


## Brings goal d to its target, or to one short of it.
func _do(d: Dictionary, whole: bool) -> void:
	var key: String = str(d.get("key", ""))
	var n: int = int(d["target"]) - (0 if whole else 1)
	match str(d.get("type", "stat")):
		"planet_pct":
			_survey.share = float(d["target"]) - (0.0 if whole else 0.002)
		"robot":
			_yard.fleet.crew[key] = n
		"hex_level":
			for h: int in n:
				_yard.hex_levels.levels[h] = int(key)
			for h: int in range(100000, 100100):
				_yard.hex_levels.levels[h] = int(key) - 1  # one level lower does not count
		"tier":
			if whole:
				var bay: Fleet = autofree(Fleet.new())
				assert_true(bay.upgrade_tier(key), "the Bot Bay upgrades it")
		"research":
			if whole:
				Research.grant(key)
		"flag":
			if whole:
				_meet(key)
		"stat":
			_count(key, n)
		_:
			fail_test("%s: this test does not know how it is done" % d["id"])


func _meet(key: String) -> void:
	match key:
		"rime_fun_ice_blocks":
			var ice: Node3D = autofree(IceBlocks.new())
			ice.set("id", "ice_blocks")
			ice.call("_note", "breakfast", 0.2)
		"rime_fun_lights":
			var sky: Node3D = autofree(Lights.new())
			sky.set("id", "lights")
			(sky.get("state") as Dictionary)["seen"] = 1
			sky.call("keep")
		"egg_snow_bot":
			var eggs: EasterEggs = autofree(EasterEggs.new())
			eggs.world = _yard
			for d: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
				eggs.defs[str(d["id"])] = d
			eggs.found("snow_bot")
		_:
			fail_test("%s: nobody sets it here" % key)


func _count(key: String, n: int) -> void:
	var have := func() -> int:
		var here: int = PlanetSteps.finds_here(key)
		return here if here >= 0 else int(GameState.stats.get(key, 0))
	match key:
		"hubs_woken":
			for e: Dictionary in HubPlan.entries(PLANET):
				if int(have.call()) < n and not HubPlan.is_home(PLANET, int(e["site"])):
					HubPlan.wake(PLANET, int(e["site"]))
		"crew_found", "others_found":
			for d: Dictionary in (Treasures.crew(PLANET) if key == "crew_found" else Treasures.others(PLANET)):
				if int(have.call()) < n:
					Treasures.keep(str(d["id"]))
		"animal_photos", "animals_spotted":
			var fauna: Fauna = autofree(Fauna.new())
			fauna.world = _yard
			for id: String in _animals():
				if int(have.call()) < n:
					fauna.call("record_photo" if key == "animal_photos" else "mark_seen", id)
		"radio_plays":
			for k: int in n:
				assert_true(Radio.play("verdance_sprout"), "a song everybody has from the start")
			Radio.play("")
		"decor_placed":
			var garden := _garden()
			for x: int in range(-20, 21):
				if int(have.call()) < n:
					garden.place("path", Vector2i(x, 32), 0, false, false)
		_:
			fail_test("%s: nobody counts it here" % key)
	assert_eq(int(have.call()), n, "%s can be brought to %d" % [key, n])


## A clean piece of ground with Garden Mode on it.
func _garden() -> Decor:
	var w := Lawn.new()
	add_child_autofree(w)
	w.field = HexField.new(3, 10.0, 4471, null)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field.generate(types, Vector2i(4, 6))
	for h: int in w.field.hex_count():
		for pid: int in w.field.hex_pieces[h]:
			w.field.remove_piece(pid)
		w.field.hex_clean[h] = 1
	var d := Decor.new()
	w.add_child(d)
	d.setup(w)
	return d


## The animals that come to Rime's land and shores by themselves.
func _animals() -> Array[String]:
	var regs: Array = FaunaRules.planet_regions(PLANET, 0) + [FaunaRules.planet_tag(PLANET)]
	var out: Array[String] = []
	for d: Dictionary in FaunaRules.defs():
		if FaunaRules.in_region(d, regs) and not (str(d.get("where", "land")) in ["district", "own"]):
			out.append(str(d["id"]))
	return out


# --- No goal asks for more than Rime has ------------------------------------------------------------------

func test_the_targets_are_there_to_be_reached() -> void:
	_land()
	var most: Dictionary = {}
	for g: Dictionary in _own():
		var what: String = "%s %s" % [g["type"], g.get("key", "")]
		most[what] = maxf(float(most.get(what, 0.0)), float(g["target"]))
	assert_eq(int(most["stat hubs_woken"]), HubPlan.entries(PLANET).size() - 1, "the last base goal is every base but the first, which was awake")
	assert_gt(float(most["stat hubs_woken"]), float(HubPlan.main_total(PLANET)), "the bases off the main path too")
	assert_lte(int(most["stat crew_found"]), Treasures.crew(PLANET).size())
	assert_lte(int(most["stat others_found"]), Treasures.others(PLANET).size())
	assert_lte(int(most["stat animals_spotted"]), _animals().size())
	assert_lte(int(most["stat animal_photos"]), _animals().size())
	assert_true(PlanetRobots.allowed_here("frost_plow"), "the Bot Bay builds it here")
	assert_lt(int(most["tier frost_plow"]), Economy.robot_tiers.size())
	assert_eq(most["planet_pct "], 1.0, "the last one is the whole planet")
	# 3,000 of the globe's hexes: a small part, long there when the goal comes up
	var f: int = _frequency(PlanetFiles.read(PLANET, "planet.json"))
	assert_gt(f, 50, "Rime's grid")
	assert_lt(float(most["hex_level 4"]), 0.02 * float(10 * f * f + 2))
	assert_lte(4, HexLevels.MAX_LEVEL)


func _frequency(v: Variant) -> int:
	if v is Dictionary:
		if (v as Dictionary).has("frequency"):
			return int(v["frequency"])
		for k: Variant in v:
			var n: int = _frequency(v[k])
			if n > 0:
				return n
	return 0


## What the workbench has to study first is there to study, and needs no tool that lies beyond Anvil.
func test_the_two_studies_can_be_started() -> void:
	_land()
	var need: Dictionary = {}
	for g: Dictionary in _own():
		if str(g["type"]) != "research":
			continue
		var id: String = str(g["key"])
		assert_true(Research.exists(id), id)
		assert_false(Research.has(id), "%s is not in the landing's bag" % id)
		assert_false(Research.hidden(id), "%s can be seen at the workbench" % id)
		need[id] = _tools(id, {})
	assert_eq(need, {"cold_hardy_seeds": [], "heat_pumps": ["heat_core"]}, "only the Heat Pumps wait for a tool")
	assert_eq(str(Homeward.tech_def("heat_core").get("planet", "")), "anvil", "and Anvil has it")


## Tools a study and all before it need.
func _tools(id: String, seen: Dictionary) -> Array:
	var out: Array = []
	if seen.has(id):
		return out
	seen[id] = true
	assert_false(Research.is_story(id) and not Research.has(id), "%s can be studied" % id)
	var tool_id: String = str(Research.def(id).get("requires_tech", ""))
	if tool_id != "":
		out.append(tool_id)
	for r: Variant in Research.requires(id):
		assert_true(Research.exists(str(r)), "%s, before %s" % [r, id])
		for t: Variant in _tools(str(r), seen):
			if not (t in out):
				out.append(t)
	return out


## Rime stops at 80% until the Heat Core is found: the first goal past it says so.
func test_the_goal_past_the_ice_names_the_heat_core() -> void:
	_land()
	var cap: float = Homeward.cap_for(Homeward.planet_index(PLANET))
	assert_almost_eq(cap, 0.8, 0.001)
	for g: Dictionary in _own():
		if str(g["type"]) == "planet_pct" and float(g["target"]) > cap:
			assert_string_contains(str(g["why"]), "Heat Core")
			assert_string_contains(str(g["why"]), "Anvil")
			return
	fail_test("a goal lies past the cap")


# --- Money, words -----------------------------------------------------------------------------------------

func test_they_pay_little_beside_what_was_earned() -> void:
	_land()
	var last_cubes: float = 0.0
	var last_least: float = 0.0
	for earned: float in [2.6e7, 5.0e7, 2.0e8]:
		GameState.stats["cubes_earned_total"] = BigNum.from_float(earned).serialize()
		var g := _goals()
		for i: int in g.chain.size():
			assert_lte(float(g.reward_of(i).get("cubes", 0.0)), earned * 0.1 + 1.0, "%s with %d earned" % [g.chain[i]["id"], int(earned)])
	for d: Dictionary in _own():
		var r: Dictionary = d["reward"]
		assert_between(float(r.get("parts", 0.0)), 1.0, 500.0, "%s pays Parts" % d["id"])
		assert_eq(r.has("cubes"), d.has("pay_least"), "%s: all money has a floor and a ceiling" % d["id"])
		if r.has("cubes"):
			assert_gt(float(r["cubes"]), last_cubes, "%s pays more than the one before" % d["id"])
			assert_gt(float(d["pay_least"]), last_least, "%s" % d["id"])
			assert_lt(float(d["pay_least"]), float(r["cubes"]), "%s" % d["id"])
			last_cubes = float(r["cubes"])
			last_least = float(d["pay_least"])


## A goal never asks for what a step of the story has asked before.
func test_none_repeats_a_step_or_another_goal() -> void:
	_land()
	var most: Dictionary = {}
	for d: Dictionary in PlanetSteps.expand_own(_route().get("objectives", []), PLANET):
		var what: String = "%s %s" % [d.get("type", "stat"), d.get("key", "")]
		most[what] = maxf(float(most.get(what, 0.0)), float(d.get("target", 1)))
	for g: Dictionary in _own():
		var what: String = "%s %s" % [g["type"], g.get("key", "")]
		assert_gt(float(g["target"]), float(most.get(what, 0.0)), "%s asks for more than was asked before" % g["id"])
		most[what] = float(g["target"])


func test_the_words_fit_the_card() -> void:
	var seen: Dictionary = {}
	assert_between(_own().size(), 20, 30, "about twenty goals")
	for g: Dictionary in _own():
		var id: String = str(g["id"])
		for part: Array in [["text", TEXT_MAX], ["short", SHORT_MAX], ["why", WHY_MAX]]:
			var s: String = str(g.get(part[0], ""))
			assert_between(s.length(), 5, int(part[1]), "%s: %s" % [id, s])
			assert_eq(s, s.strip_edges(), "%s: no stray spaces" % id)
			assert_false(s.contains("  "), "%s: no double spaces" % id)
			assert_false(seen.has(s), "%s: said once only: %s" % [id, s])
			seen[s] = true
			for word: String in AVOID:
				assert_false(s.to_lower().contains(word), "%s: '%s' in: %s" % [id, word, s])


## In the language file, or in a file whose words go in there at the merge (docs/LOCALIZATION.md).
func test_every_text_is_translated() -> void:
	var fresh: Dictionary = {}
	for f: String in DirAccess.get_files_at(NEW_WORDS):
		if f.ends_with(".json"):
			fresh.merge(Economy.read_json(NEW_WORDS + f))
	var locale: String = TranslationServer.get_locale()
	var override: String = Settings.locale_override
	for l: String in LANGS:
		var book: Translation = load("res://locale/%s.po" % l)
		Settings.locale_override = l
		Settings.apply_language()
		var font: Font = UITheme.font()
		for g: Dictionary in _own():
			for part: String in ["text", "short", "why"]:
				var out: String = str(book.get_message(str(g[part])))
				if out == "":
					out = str((fresh.get(str(g[part]), {}) as Dictionary).get(l, ""))
				assert_ne(out, "", "%s: %s" % [l, g[part]])
				for k: int in out.length():
					assert_true(out[k] == " " or font.has_char(out.unicode_at(k)), "%s: the font has %s" % [l, out[k]])
	Settings.locale_override = override
	Settings.apply_language()
	TranslationServer.set_locale(locale)
