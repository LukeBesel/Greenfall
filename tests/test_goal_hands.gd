extends GutTest
## Carried equipment, production and the shared crew used to satisfy these cards by
## themselves. Keep the ids in the save, but wait for a choice made on this planet.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "unknown_keys", "created_unix", "saved_unix"]
const JOBS := ["anvil_g_cool", "anvil_g_bots500", "anvil_g_hex200", "anvil_g_earn1m",
	"anvil_g_crew20", "anvil_g_hex300", "anvil_g_hex400"]


class Crew extends Fleet:
	func count(type_id: String) -> int:
		return int({"scrap_cutter": 6, "scoopie": 8, "haulbug": 8}.get(type_id, 0))

	func robot_total() -> int:
		return 22


class Yard extends Node3D:
	var fleet: Crew
	var orbit: SliceOrbit
	var photo: Node
	var hud: Node


var _state := {}
var _profile: Dictionary
var _persist: bool
var _planet: String
var _plan: String
var _slot: int
var _yard: Yard
var _goals: Goals


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_state["_income_log"] = GameState._income_log.duplicate()
	_state["_crew_sales"] = GameState._crew_sales.duplicate()
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_slot = SaveManager.slot
	SaveManager.slot = 0
	CradleMode.persist = false
	_planet = PlanetCfg.current
	_plan = HubPlan.active_planet


func after_each() -> void:
	for key: String in _state:
		GameState.set(key, _state[key])
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	SaveManager.slot = _slot
	PlanetCfg.current = _planet
	HubPlan.active_planet = _plan
	HubPlan.reload()


func _land(pid: String) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	CradleMode.profile["travel_upgrades"] = {"air_conditioner": 1}
	var carry := CradleMode._carry_flags()
	Homeward.make_planet_world(Homeward.planet_index(pid))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = pid
	HubPlan.active_planet = pid
	HubPlan.reload()
	CradleMode.prepare_new_world_state(carry)
	_yard = autofree(Yard.new())
	_yard.fleet = autofree(Crew.new())
	_goals = autofree(Goals.new())
	_goals.world = _yard
	_goals.load_chain()


func test_arrival_research(pid: String = use_parameters(["ochre", "tidewell", "rime", "anvil"])) -> void:
	_land(pid)
	assert_eq(Research.finished_count(), 0, pid)
	for i: int in _goals.chain.size():
		var d: Dictionary = _goals.chain[i]
		if d["type"] == "research" or d.get("key") == "research_done":
			assert_lt(_goals.value_of(i), _goals.target_of(i), str(d["id"]))


func _job(id: String) -> int:
	return _goals.chain.find_custom(func(d: Dictionary) -> bool: return d["id"] == id)


func test_the_old_automatic_targets_no_longer_pay_by_themselves() -> void:
	_land("anvil")
	assert_gte(GameState.level_of("air_conditioner"), 1)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.8e15).serialize()
	GameState.stats["robot_bales"] = 8500
	GameState.stats["hexes_cleaned"] = 9000
	GameState.flags["tier_scrap_cutter"] = 1
	for id: String in JOBS:
		var i := _job(id)
		assert_gte(i, 0, id)
		if i >= 0:
			# is_done also hides low-value offers. Test what actually earns the reward.
			assert_lt(_goals.value_of(i), _goals.target_of(i), id)
	var photo := _job("anvil_g_hex400")
	if photo >= 0:
		assert_false(_goals.is_done(photo), "Photo Mode still gets a turn")


func test_an_unplayed_radio_does_not_delay_the_early_cleaning_payments() -> void:
	_land("anvil")
	GameState.stats["junk_scooped"] = 50
	GameState.stats["cubes_made"] = 10
	GameState.stats["perfect_cubes"] = 1
	GameState.stats["cubes_cashed"] = 10
	GameState.stats["cubes_earned_total"] = BigNum.from_float(40000.0).serialize()
	GameState.stats["hexes_cleaned"] = 5
	_goals.absorb()
	_goals.absorb()
	var paid: Array = GameState.flags.get("goals_done", [])
	assert_has(paid, "anvil_g_hex5")
	assert_false(paid.has("anvil_g_cool"))


func test_player_actions_earn_each_card_once() -> void:
	_land("anvil")
	GameState.world["hub_level"] = 5
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(5000.0)}
	_goals.quiet = true
	var benches := []
	for id: String in JOBS:
		var i := _job(id)
		assert_gte(i, 0, id)
		if i < 0:
			return
		assert_lt(_goals.value_of(i), _goals.target_of(i), id)
		match id:
			"anvil_g_cool":
				# The play button counts, resuming after a load does not. Leave audio alone.
				GameState.inc_stat("radio_plays")
			"anvil_g_bots500", "anvil_g_crew20":
				var kind := "scoopie" if id == "anvil_g_bots500" else "haulbug"
				assert_eq(BenchBots.tier_offer(_yard.fleet, _goals.chain[i]).get("row"), ["bots", "tier_" + kind])
				assert_true(_yard.fleet.upgrade_tier(kind))
			"anvil_g_hex200":
				assert_true(Decor.unlocked())
				GameState.inc_stat("decor_placed")
				benches.append({"t": "bench"})
				GameState.stats["decor_charm_best"] = Decor.charm_of(benches)
			"anvil_g_earn1m":
				YardBuilds.mark_built("locker")
				assert_eq(RobotBuilder.obtain("crew_flag"), "")
				assert_lt(_goals.value_of(i), _goals.target_of(i), "buying the flag is not fitting it")
				assert_eq(RobotDesign.set_part(null, "scrap_cutter", "topper", "crew_flag"), "")
			"anvil_g_hex300":
				for _n: int in 3:
					assert_lt(_goals.value_of(i), _goals.target_of(i), "still missing a bench")
					benches.append({"t": "bench"})
					GameState.stats["decor_charm_best"] = Decor.charm_of(benches)
			"anvil_g_hex400":
				var fauna: Fauna = autofree(Fauna.new())
				fauna.world = _yard
				fauna.record_photo("jackdaw")
		assert_eq(_goals.value_of(i), _goals.target_of(i), id)
		_goals.complete(i)
		assert_true(_goals.is_done(i), id)
	assert_eq(GameState.flags["goals_done"], JOBS)
	var data: Dictionary = JSON.parse_string(SaveManager.json_bytes(GameState.to_dict()).get_string_from_utf8())
	GameState.from_dict(SaveManager.migrate(data))
	_goals.load_chain()
	var before := GameState.get_currency("cubes").to_float()
	for id: String in JOBS:
		var index := _job(id)
		assert_gte(index, 0, id)
		if index >= 0:
			_goals.complete(index)
	assert_eq(GameState.get_currency("cubes").to_float(), before)
	assert_eq(GameState.flags["goals_done"], JOBS)


func test_paid_ids_in_an_old_save_do_not_need_the_new_actions() -> void:
	_land("anvil")
	GameState.flags["goals_done"] = JOBS.duplicate()
	_goals.load_chain()
	for id: String in JOBS:
		var index := _job(id)
		assert_gte(index, 0, id)
		if index >= 0:
			assert_true(_goals.is_done(index), id)
	assert_eq(_goals.done_count(), JOBS.size())
