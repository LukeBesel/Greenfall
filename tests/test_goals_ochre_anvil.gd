extends GutTest
## A new goal must be possible even if the crews finished the whole planet in an older save.
## The two real cards drive the same Goals chain. Only the survey and the crew counts stand in
## for the globe. Garden placement uses the same small field as test_decor.gd.

const WORDS := "res://tools/words/new/astra-goals-ochre-anvil.json"
const LATE_WORDS := "res://tools/words/new/astra-late-hands.json"
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "unknown_keys", "created_unix", "saved_unix"]
const LEGACY := {
	"ochre": [
		"ochre_pct_20", "ochre_side_mirrors", "ochre_pct_25", "ochre_side_gates", "ochre_pct_30",
		"ochre_side_organ", "ochre_pct_35", "ochre_side_camps", "ochre_pct_40", "ochre_side_bells",
		"ochre_pct_45", "ochre_side_photos", "ochre_cd_1", "ochre_pct_50", "ochre_pct_55",
		"ochre_pct_60", "ochre_pct_65", "ochre_pct_70", "ochre_pct_75", "ochre_pct_80",
		"ochre_pct_85", "ochre_pct_90", "ochre_pct_95", "ochre_pct_100",
	],
	"anvil": [
		"anvil_g_scoop", "anvil_g_bale1", "anvil_g_perfect", "anvil_g_sell10", "anvil_g_earn10k",
		"anvil_g_cool", "anvil_g_hex5", "anvil_g_upgrades5", "anvil_g_bots20", "anvil_g_hex20",
		"anvil_g_research1", "anvil_g_sell50", "anvil_g_earn50k", "anvil_g_hex40", "anvil_g_built3",
		"anvil_g_mk", "anvil_g_built6", "anvil_g_bots100", "anvil_g_hex80", "anvil_g_earn250k",
		"anvil_g_upgrades15", "anvil_g_research5", "anvil_g_hex120", "anvil_g_sell200", "anvil_g_built10",
		"anvil_g_pct25", "anvil_g_bots500", "anvil_g_hex200", "anvil_g_earn1m", "anvil_g_pct35",
		"anvil_g_crew20", "anvil_g_hex300", "anvil_g_pct50", "anvil_g_pct65", "anvil_g_hex400",
		"anvil_g_pct80", "anvil_g_pct90", "anvil_g_pct100",
	],
}


class Survey extends OrbitSites:
	var share := 0.0

	func planet_fraction() -> float:
		return share


class Crew extends Fleet:
	var types := {}

	func count(type_id: String) -> int:
		return int(types.get(type_id, 0))

	func robot_total() -> int:
		var total := 0
		for n: int in types.values():
			total += n
		return total


class Yard extends Node3D:
	var fleet: Crew
	var orbit: SliceOrbit
	var goals: Goals
	var photo: Node
	var hud: Node


class Lawn extends Node3D:
	var field: HexField
	var layout: CityLayout
	var patch: Node3D
	var orbit: SliceOrbit


var _state := {}
var _profile: Dictionary
var _persist: bool
var _planet: String
var _plan: String
var _yard: Yard
var _survey: Survey
var _card: Objectives
var _goals: Goals


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_state["_income_log"] = GameState._income_log.duplicate()
	_state["_crew_sales"] = GameState._crew_sales.duplicate()
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	CradleMode.persist = false
	_planet = PlanetCfg.current
	_plan = HubPlan.active_planet


func after_each() -> void:
	for key: String in _state:
		GameState.set(key, _state[key])
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	HubPlan.active_planet = _plan
	HubPlan.reload()


func _land(pid: String) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	# Bring real keepsakes and the first CD from Verdance. Travel gear can already be fitted.
	GameState.flags["treasures"] = Treasures.all("verdance").map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["songs"] = {"found": [Tunes.first_cd_id(), Tunes.first_cd_cfg()["bonus_track"]], "first_cd": true}
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile["travel_upgrades"] = {"air_conditioner": 2 if pid == "anvil" else 1}
	var carry := CradleMode._carry_flags()
	carry["rocket_tier"] = 3
	Homeward.make_planet_world(Homeward.planet_index(pid))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = pid
	HubPlan.active_planet = pid
	HubPlan.reload()
	CradleMode.prepare_new_world_state(carry)
	_yard = autofree(Yard.new())
	_yard.fleet = autofree(Crew.new())
	for bot: Variant in GameState.flags.get("late_start_robots", []):
		_yard.fleet.types[str(bot)] = _yard.fleet.count(str(bot)) + 1
	_yard.orbit = autofree(SliceOrbit.new())
	_survey = autofree(Survey.new())
	_yard.orbit.sites = _survey
	_goals = autofree(Goals.new())
	_goals.world = _yard
	_yard.goals = _goals
	_goals.load_chain()
	_card = autofree(Objectives.new())
	_card.world = _yard
	_card.chain = PlanetSteps.objectives([], pid)
	_card.step = 0


func _reload() -> void:
	var data: Dictionary = JSON.parse_string(SaveManager.json_bytes(GameState.to_dict()).get_string_from_utf8())
	GameState.from_dict(SaveManager.migrate(data))
	_goals.load_chain()


func test_no_payment_on_arrival(pid: String = use_parameters(["ochre", "anvil"])) -> void:
	_land(pid)
	assert_eq(_card._goal_index(), -1, "the story comes first")
	assert_false(_card._fold_front())
	assert_eq(_card._fold_goals(), "")
	assert_eq(_goals.done_count(), 0)
	assert_gt(Treasures.found_ids().size(), 0, "the shelf travelled")
	assert_true(Tunes.first_cd_found(), "the first CD travelled")
	assert_eq(PlanetSteps.finds_here("others_found"), 0)
	for i: int in _goals.chain.size():
		var d: Dictionary = _goals.chain[i]
		assert_false(_goals.is_done(i), str(d["id"]))
		if d["id"] not in LEGACY[pid]:
			assert_lt(_goals.value_of(i), _goals.target_of(i), str(d["id"]))


func test_the_new_jobs_go_beyond_the_story(pid: String = use_parameters(["ochre", "anvil"])) -> void:
	_land(pid)
	var most := {}
	for step: Dictionary in _card.chain:
		var pair := "%s/%s" % [step.get("type", "stat"), step.get("key", "")]
		most[pair] = maxf(float(most.get(pair, 0.0)), float(step.get("target", 1.0)))
	for d: Dictionary in _goals.chain:
		var pair := "%s/%s" % [d["type"], d.get("key", "")]
		if d["id"] not in LEGACY[pid]:
			assert_gt(float(d["target"]), float(most.get(pair, 0.0)), str(d["id"]))
		most[pair] = maxf(float(most.get(pair, 0.0)), float(d["target"]))


func test_the_early_goals_still_pay_during_the_story() -> void:
	_land("anvil")
	GameState.stats["junk_scooped"] = 49
	assert_eq(_card._fold_goals(), "")
	GameState.stats["junk_scooped"] = 50
	assert_ne(_card._fold_goals(), "")
	assert_eq(GameState.flags["goals_done"], ["anvil_g_scoop"])
	assert_eq(_card._goal_index(), -1)
	_reload()
	assert_eq(_card._fold_goals(), "", "the bale is still missing")
	assert_eq(_goals.done_count(), 1)


func test_ochre_pays_its_linked_moments_once() -> void:
	_land("ochre")
	for step: Dictionary in _card.chain:
		if step.has("goal"):
			GameState.stats[step["key"]] = step["target"]
			assert_ne(_card._pay_goal(str(step["goal"])), "", str(step["id"]))
	assert_eq(_goals.done_count(), 6)
	_survey.share = Homeward.leave_pct(Homeward.current_planet())
	_card.step = _card.chain.size()
	assert_true(_card._fold_front(), "20% and 25% hold at the exit")
	assert_eq(_goals.done_count(), 8, "none of the six jobs paid twice")
	assert_eq(_goals.chain[_card._goal_index()]["id"], "ochre_pct_30")


func test_new_cards_and_cleanup_to_the_last_hex(pid: String = use_parameters(["ochre", "anvil"])) -> void:
	_land(pid)
	# A save at the end of the story with every previous side job already paid.
	var legacy: Array = LEGACY[pid]
	var paid: Array = []
	for d: Dictionary in _goals.chain:
		if d["id"] in legacy and d["type"] != "planet_pct":
			paid.append(d["id"])
	GameState.flags["goals_done"] = paid
	GameState.world["hub_level"] = 5
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(5000.0)}
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.8e15).serialize()
	_yard.fleet.types = {"sand_sifter": 8} if pid == "ochre" else {"scrap_cutter": 6}
	if pid == "anvil":
		GameState.flags["tier_scrap_cutter"] = 1  # the original Mk II goal
	_survey.share = 0.25 if pid == "ochre" else 0.2
	Homeward.state()["pct"][pid] = _survey.share
	Homeward.grant_techs(Homeward.current_planet())
	_card.step = _card.chain.size()
	_reload()
	_card._fold_front()
	var jobs := 0
	for i: int in _goals.chain.size():
		if _goals.is_done(i):
			continue
		var d: Dictionary = _goals.chain[i]
		var id: String = d["id"]
		assert_eq(_card._goal_index(), i, id)
		assert_lt(_goals.value_of(i), _goals.target_of(i), id)
		if d["type"] == "planet_pct":
			_check_access(d)
			_survey.share = float(d["target"]) - 0.001
			_one_short(i)
			_survey.share = float(d["target"])
			Homeward.state()["pct"][pid] = _survey.share
			Homeward.grant_techs(Homeward.current_planet())
		else:
			jobs += 1
			_do_job(i, d)
		assert_gte(_goals.value_of(i), _goals.target_of(i), id)
		var before := GameState.get_currency("parts").to_float()
		_card._goal_seen = i
		assert_false(_card._fold_front(), "an earned goal on the card gets its own turn")
		_card._complete_goal()
		var reward := float(d["reward"]["parts"])
		assert_almost_eq(GameState.get_currency("parts").to_float() - before, reward, 0.01, id)
		assert_true(_goals.is_done(i), id)
		if id not in legacy:
			_reload()
			assert_true(_goals.is_done(i), id)
			assert_eq((GameState.flags["goals_done"] as Array).count(id), 1, id)
	assert_eq(jobs, 6 if pid == "ochre" else 4)
	assert_eq(_survey.share, 1.0)
	_reload()
	assert_eq(_card._goal_index(), -1)
	assert_eq(_goals.done_count(), _goals.chain.size())
	assert_eq(_goals.absorb(), {})


func _one_short(i: int) -> void:
	assert_lt(_goals.value_of(i), _goals.target_of(i), str(_goals.chain[i]["id"]))
	assert_false(_card._fold_front())
	assert_eq(_card._goal_index(), i)


func _check_access(d: Dictionary) -> void:
	var k := Homeward.current_planet()
	if float(d["target"]) > Homeward.cap_for(k):
		var key := Homeward.blocking_tech(k)
		var tech := Homeward.tech_def(key)
		var source: String = tech["planet"]
		assert_string_contains(str(d["why"]), str(tech["name"]))
		assert_string_contains(str(d["why"]).to_lower(), source)
		Homeward.state()["pct"][source] = tech["at"]
		assert_has(Homeward.grant_techs(Homeward.planet_index(source)), key)
	assert_lte(float(d["target"]), Homeward.cap_for(k))


## Use the same writers as the Bot Bay, workbench, Locker, Garden Mode and the two collections.
func _do_job(i: int, d: Dictionary) -> void:
	var key: String = d["key"]
	match key:
		"sand_sifter", "scrap_cutter":
			assert_true(PlanetRobots.allowed_here(key))
			assert_eq(BenchBots.tier_offer(_yard.fleet, d).get("row"), ["bots", "tier_" + key])
			_one_short(i)
			assert_true(_yard.fleet.upgrade_tier(key))
		"dune_charts", "dew_condensers":
			_study_before(key)
			assert_true(Research.start(key), key)
			_one_short(i)
			assert_has(Research.update(Research.now() + Research.duration(key) + 1.0), key)
		"decor_placed", "decor_kinds":
			var garden := _garden()
			var items: Array = ["path", "path", "path", "path", "path"] if key == "decor_placed" else ["bench", "lamp", "lamp", "flower_bed"]
			for n: int in items.size():
				if n == items.size() - 1:
					_one_short(i)  # two lamps still count as just one kind
				assert_true(_place(garden, items[n]), items[n])
		"builder_parts_fitted":
			assert_true(YardBuilds.unlocked("locker", 5))
			YardBuilds.mark_built("locker")
			assert_true(LockerCabinet.owned())
			assert_eq(RobotBuilder.obtain("crew_flag"), "")
			_one_short(i)  # buying the flag is not fitting it
			assert_eq(RobotDesign.set_part(null, "sand_sifter", "topper", "crew_flag"), "")
		"others_found":
			for t: Dictionary in Treasures.list("anvil"):
				assert_true(Treasures.keep(str(t["id"])))
			assert_eq(_goals.value_of(i), 0.0, "Edwin's set is separate")
			var things := Treasures.others("anvil")
			var bases := HubPlan.entries("anvil")
			assert_eq(things.size(), bases.size() - 3)
			for n: int in things.size():
				assert_eq(int(things[n]["site"]), int(bases[n + 3]["site"]), "one at each base from Tipple Junction")
			for n: int in 4:
				if n == 3:
					_one_short(i)
				assert_true(Treasures.keep(str(things[n]["id"])))
		"animal_photos":
			var fauna: Fauna = autofree(Fauna.new())
			fauna.world = _yard
			for animal: String in ["jackdaw", "jackdaw", "lantern_moth", "anvil_goat"]:
				assert_true(FaunaRules.in_region(FaunaRules.def(animal), FaunaRules.planet_regions("anvil", 0)))
				if animal == "anvil_goat":
					_one_short(i)  # a second picture of the same kind did not count
				fauna.record_photo(animal)
		_:
			fail_test("No writer for %s" % key)


func _study_before(key: String) -> void:
	for id: String in Research.requires(key):
		if Research.has(id):
			continue
		_study_before(id)
		assert_true(Research.start(id), id)
		assert_has(Research.update(Research.now() + Research.duration(id) + 1.0), id)


func _place(garden: Decor, item: String) -> bool:
	for x: int in range(-20, 21):
		var cell := Vector2i(x, 32)
		if garden.place_block_reason(item, cell, 0).is_empty():
			return garden.place(item, cell, 0, true, false)
	return false


func _garden() -> Decor:
	assert_true(Decor.unlocked())
	var lawn := Lawn.new()
	add_child_autofree(lawn)
	lawn.field = HexField.new(3, 10.0, 4471, null)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	lawn.field.generate(types, Vector2i(4, 6))
	for h: int in lawn.field.hex_count():
		for piece: int in lawn.field.hex_pieces[h]:
			lawn.field.remove_piece(piece)
		lawn.field.hex_clean[h] = 1
	var garden := Decor.new()
	lawn.add_child(garden)
	garden.setup(lawn)
	return garden


func test_paid_ids_survive_an_old_completed_save(pid: String = use_parameters(["ochre", "anvil"])) -> void:
	_land(pid)
	GameState.flags["goals_done"] = LEGACY[pid].duplicate()
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.8e15).serialize()
	_survey.share = 1.0
	Homeward.state()["pct"][pid] = 1.0
	_card.step = _card.chain.size()
	_reload()
	assert_eq(_goals.done_count(), LEGACY[pid].size())
	assert_false(_card._fold_front(), "nothing paid just for loading")
	var first: String = "ochre_g_drum" if pid == "ochre" else "anvil_g_lost"
	assert_eq(_goals.chain[_card._goal_index()]["id"], first)
	for i: int in _goals.chain.size():
		var id: String = _goals.chain[i]["id"]
		assert_eq(_goals.is_done(i), id in LEGACY[pid], id)


func test_ochre_counts_four_kinds_already_placed_before_the_card_existed() -> void:
	_land("ochre")
	var id := "ochre_g_four_kinds"
	var paid: Array = _goals.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	paid.erase(id)
	GameState.flags["goals_done"] = paid
	GameState.flags["decor_kinds"] = ["path", "bench", "lamp", "flower_bed"]
	GameState.stats["decor_kinds"] = 4.0
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.8e15).serialize()
	_survey.share = 1.0
	_card.step = _card.chain.size()
	_reload()
	var i := _card._goal_index()
	assert_gte(i, 0, id)
	if i < 0:
		return
	assert_eq(_goals.chain[i]["id"], id)
	assert_eq(_goals.chain[i]["key"], "decor_kinds")
	assert_eq(_goals.target_of(i), 4.0)
	assert_eq(_goals.reward_of(i).keys(), ["parts"])
	var before := GameState.get_currency("parts").to_float()
	assert_true(_card._fold_front())
	assert_almost_eq(GameState.get_currency("parts").to_float() - before, 120.0, 0.01)
	_reload()
	assert_false(_card._fold_front())
	assert_eq((GameState.flags["goals_done"] as Array).count(id), 1)
	assert_almost_eq(GameState.get_currency("parts").to_float() - before, 120.0, 0.01)


func test_every_payment_has_the_right_bounds(pid: String = use_parameters(["ochre", "anvil"])) -> void:
	_land(pid)
	for i: int in _goals.chain.size():
		var d: Dictionary = _goals.chain[i]
		var id: String = d["id"]
		var reward: Dictionary = d["reward"]
		assert_eq(d.has("pay_least"), reward.has("cubes"), id)
		if not reward.has("cubes"):
			assert_between(float(reward["parts"]), 1.0, 500.0, id)
			continue
		var low := float(d["pay_least"])
		var high := float(reward["cubes"])
		assert_gt(low, 0.0, id)
		assert_lt(low, high, id)
		for earned: float in [0.0, high * 2.0, high * 20.0]:
			GameState.stats["cubes_earned_total"] = BigNum.from_float(earned).serialize()
			var pay := _goals.reward_of(i)
			assert_almost_eq(float(pay["cubes"]), clampf(earned * Goals.PAY_SHARE, low, high), 0.01, id)
			assert_eq(pay.get("parts", 0), reward.get("parts", 0), id)


func test_cards_have_short_distinct_reasons_and_translations() -> void:
	var fresh: Dictionary = Economy.read_json(WORDS) if FileAccess.file_exists(WORDS) else {}
	if FileAccess.file_exists(LATE_WORDS):
		fresh.merge(Economy.read_json(LATE_WORDS))
	var reasons := {}
	for pid: String in ["ochre", "anvil"]:
		for d: Dictionary in PlanetSteps.goals([], pid):
			var id: String = d["id"]
			var why: String = d.get("why", "")
			assert_between(why.length(), 12, 80, id)
			assert_false(reasons.has(why), id)
			reasons[why] = true
			assert_lte(str(d["text"]).length(), 40, id)
			assert_lte(str(d.get("short", "")).length(), 24, id)
	for lang: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		var book: Translation = load("res://locale/%s.po" % lang)
		for pid: String in ["ochre", "anvil"]:
			for d: Dictionary in PlanetSteps.goals([], pid):
				for field: String in ["text", "short", "why"]:
					if not d.has(field):
						continue
					var msg: String = d[field]
					var translated := str(book.get_message(msg))
					if translated.is_empty():
						translated = str(fresh.get(msg, {}).get(lang, ""))
					assert_ne(translated.strip_edges(), "", "%s: %s" % [lang, msg])
