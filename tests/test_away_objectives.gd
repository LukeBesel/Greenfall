extends GutTest
## A flight home before finishing a landing job. Crew catch-up does not
## emit first-clean events. The story can still see its completed ground.

var _saved: Array
var _sm: SiteManager


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies, HubPlan.active_planet, PlanetCfg.current]
	GameState.flags = {}
	GameState.stats = {"hexes_cleaned": 0}
	GameState.orbit = {"hexes_paid": {}, "hub_plan": {"0": {"seen": true, "base": 0}}}
	GameState.currencies = {"cubes": BigNum.from_float(4000.0), "parts": BigNum.from_float(37.0)}
	_sm = autofree(SiteManager.new())
	_sm.grid = SphereGrid.new()
	_sm.grid.generate(3)
	_sm.grid.radius_m = SphereGrid.radius_for(3, 10.0)
	_sm.cells = SphereCells.new(_sm.grid.cell_count())
	_sm.regions = [PackedInt32Array(range(8)), PackedInt32Array(range(7, 40))]
	_sm.built = PackedByteArray([1, 1])
	for c: int in 40:
		_sm._region_of[c] = 0 if c < 8 else 1


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.orbit = _saved[2]
	GameState.currencies = _saved[3]
	HubPlan.active_planet = _saved[4]
	PlanetCfg.current = _saved[5]
	HubPlan.reload()


func _card(planet: String) -> Objectives:
	_sm.planet_id = planet
	HubPlan.active_planet = planet
	var obj: Objectives = autofree(Objectives.new())
	obj.chain = PlanetSteps.objectives([], planet)
	obj.revealed = true
	obj._catch_up()
	return obj


class Yard extends Node:
	var field: SphereField


func test_paid_ochre_crew_clears_the_landing_job_during_absence_without_extra_payout() -> void:
	var obj := _card("ochre")
	var step: Dictionary = obj.current()
	assert_eq(step.id, "ochre_depot")
	assert_eq(obj.progress()[1], "0 / 3")
	var yard: Yard = autofree(Yard.new())
	yard.field = SphereField.new(_sm.grid, SphereTerrain.new(_sm.grid), _sm.cells)
	var levels: HexLevels = autofree(HexLevels.new())
	levels.world = yard
	levels.sparse = true
	var crew := [{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}]
	var work := SphereWork.catch_up(_sm.grid, _sm.cells, yard.field,
		[{"cell": 0, "robots": crew, "land_cells": PackedInt32Array([1, 2, 3])}], 3600.0, "ochre")
	levels.track_away(work.cleaned_land)
	assert_eq(_sm.region_counts(0), Vector2i(3, 8))
	assert_eq(GameState.stats.hexes_cleaned, 0)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.current().id, "tower")
	assert_eq(int(GameState.flags.objective_step), 1)
	assert_eq(obj.value_of(step), 3.0)
	var cells := SphereCells.new(_sm.cells.n)
	assert_true(cells.apply_dict(_sm.cells.to_dict()))
	_sm.cells = cells
	var replay := _card("ochre")
	replay.restore_away_hexes(_sm)
	replay.restore_away_hexes(_sm)
	assert_eq(replay.current().id, "tower")
	assert_eq(GameState.stats.hexes_cleaned, 0)
	assert_eq(GameState.orbit.hexes_paid, {})
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 4000.0, 0.0001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 37.0, 0.0001)


func _cleared(c: int) -> void:
	_sm.cells.set_junk(c, 0.0)
	_sm.cells.set_level(c, 1)


func test_only_tracked_distinct_landing_land_helps_each_first_job() -> void:
	var jobs := {"ochre": "ochre_depot", "tidewell": "tw_pad", "rime": "rime_camp", "anvil": "anvil_gate"}
	for planet: String in jobs:
		_sm.cells = SphereCells.new(_sm.grid.cell_count())
		GameState.orbit.hexes_paid = {"0": true}
		GameState.stats.hexes_cleaned = 1
		var obj := _card(planet)
		assert_eq(obj.current().id, jobs[planet])
		_cleared(0)  # already paid in live play
		_cleared(1)
		_cleared(2)
		_sm.cells.set_state(2, 5)  # water
		_cleared(3)
		_sm.cells.flags[3] = SphereCells.F_HUB
		_sm.cells.set_junk(4, 0.0)  # originally clear, never worked
		_sm.cells.set_level(5, 1)  # still dirty
		_cleared(8)  # another yard
		_cleared(41)  # outside the survey
		obj.restore_away_hexes(_sm)
		assert_eq(obj.progress()[1], "2 / 3")
		GameState.orbit.hexes_paid["1"] = true  # new litter cleared in live play
		GameState.stats.hexes_cleaned = 2
		assert_eq(obj.progress()[1], "2 / 3")
		_cleared(6)
		obj.restore_away_hexes(_sm)
		assert_eq(obj.step, 1)
		assert_eq(GameState.stats.hexes_cleaned, 2)


func test_only_work_since_arrival_combines_with_live_pay_on_return() -> void:
	GameState.orbit.hub_plan["0"] = {"seen": true, "base": 2}
	_cleared(0)
	_cleared(1)
	var obj := _card("ochre")
	obj.restore_away_hexes(_sm)
	assert_eq(obj.progress()[1], "0 / 3")
	_cleared(2)
	GameState.orbit.hexes_paid["2"] = true
	GameState.stats.hexes_cleaned = 1
	_cleared(3)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.progress()[1], "2 / 3")
	_cleared(4)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.current().id, "tower")
	assert_eq(GameState.stats.hexes_cleaned, 1)


func test_a_survey_estimate_cannot_replace_real_work_before_the_brief() -> void:
	var obj := _card("ochre")
	obj.revealed = false
	GameState.orbit.crew_regions = {"pct": [40, 40]}
	var was := Homeward.hud_override
	Homeward.hud_override = 1.0
	obj.restore_away_hexes(_sm)
	assert_eq(obj.value_of(obj.chain[0]), 0.0)
	Homeward.hud_override = was
	_cleared(0)
	_cleared(1)
	obj.restore_away_hexes(_sm)
	obj._reveal()
	assert_eq(obj.progress()[1], "2 / 3")
	_cleared(2)
	assert_eq(obj.progress()[1], "2 / 3", "no rescanning the survey in HUD redraws")
	GameState.orbit.hexes_paid["2"] = true
	GameState.stats.hexes_cleaned = 1
	assert_eq(obj.progress()[1], "3 / 3", "the next distinct live clear completes it")


func test_legacy_spotless_depot_moves_on_but_unmeasured_or_wrong_region_does_not() -> void:
	var obj := _card("ochre")
	for c: int in 8:
		_sm.cells.set_junk(c, 0.0)
		_sm.cells.flags[c] = SphereCells.F_HUB
	obj.restore_away_hexes(_sm)
	assert_eq(obj.progress()[1], "0 / 3")
	_sm.cells.flags.fill(0)
	_sm.cells.survey_revision += 1  # as every change through SphereCells
	_sm.planet_id = "verdance"
	obj.restore_away_hexes(_sm)
	assert_eq(obj.progress()[1], "0 / 3")
	_sm.planet_id = "ochre"
	obj.restore_away_hexes(_sm)
	assert_eq(obj.current().id, "tower")
	assert_eq(GameState.stats.hexes_cleaned, 0)


func test_tidewell_wider_goal_counts_both_regions_once_without_advancing_a_sale_or_story_stat() -> void:
	var obj := _card("tidewell")
	for c: int in 24:
		_cleared(c)
	_cleared(41)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.current().id, "tower")
	assert_eq(obj.value_of(obj.current()), 0.0)
	var later: Dictionary = obj.chain.filter(func(d: Dictionary) -> bool: return d.id == "tw_hex25")[0]
	assert_eq(obj.value_of(later), 24.0)
	_cleared(24)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.value_of(later), 25.0)
	assert_eq(obj.value_of({"type": "stat", "key": "hexes_cleaned", "id": "hex10"}), 0.0)
	assert_eq(obj.current().id, "tower")


class Landing extends Node:
	var fleet: SphereFleet
	var patch: Patch
	var orbit: SliceOrbit
	var goals: Goals
	var hub: Hub

	func bench_pos() -> Vector3:
		return Vector3(5, 0, 8)


func test_dredger_job_opens_the_bay_purchase_first_then_the_real_robot_without_advancing() -> void:
	PlanetCfg.current = "tidewell"
	GameState.stats.merge({"hexes_cleaned": 3, "cubes_cashed": 3}, true)
	GameState.flags.signal_tower = 1
	GameState.flags.bench_tier = 1
	GameState.currencies = {}
	# Tidewell as it is once Lumi has built his first crew.
	var kit := {"robots": ["scoopie", "scoopie", "haulbug", "scoopie", "haulbug"], "cubes": 5000, "parts": 500, "research_tier": 3}
	Homeward.apply_kit(kit)
	var yard: Landing = autofree(Landing.new())
	yard.fleet = autofree(SphereFleet.new())
	yard.fleet.world = yard
	yard.fleet.crew = autofree(SphereCrew.new())
	for kind: String in kit.robots:
		yard.fleet.crew.units.append({"type": kind, "role": Fleet.crew_of_type(kind), "hub": 0})
	var obj := _card("tidewell")
	obj.world = yard
	var saved_step := obj.step
	assert_eq(obj.current().id, "tw_dredger")
	var funds := GameState.get_currency("parts")
	GameState.currencies.parts = BigNum.from_float(34)
	assert_eq(obj.step_target(obj.current()).to, "hex", "the workshop still needs one Part")
	GameState.currencies.parts = funds
	assert_eq(obj.bench_row(), ["patch", "bot_bay"])
	assert_eq(obj.step_target(obj.current()).pos, yard.bench_pos())
	assert_eq(obj.step_price(), BenchTiers.next_cost())
	var juno := preload("res://systems/glim/glim_guide.gd").new()
	assert_eq(juno.task_cue(obj.current(), obj.step_target(obj.current()), obj).text, tr("Use the Bot Bay. Build it under Base at the workbench if needed."))
	assert_true(BenchTiers.buy(yard))
	obj._catch_up()
	assert_eq(obj.step, saved_step, "a Bay is not a Dredger")
	assert_eq(obj.current().id, "tw_dredger")
	assert_eq(obj.bench_row(), ["bots", "build_dredger"])
	assert_true(yard.fleet.can_build("dredger"), "the crew leaves room for a water specialist")
	assert_eq(obj.step_price(), {"cubes": 1100.0, "parts": 80.0})
	yard.fleet.crew.units.append({"type": "dredger", "role": "skim", "hub": 0})
	obj._catch_up()
	assert_eq(obj.current().id, "tw_keepsake")


func test_away_clears_do_not_skip_the_first_local_bay_requirement_or_hide_a_far_bay() -> void:
	PlanetCfg.current = "tidewell"
	GameState.stats.cubes_cashed = 3
	GameState.flags.signal_tower = 1
	GameState.flags.bench_tier = 1
	var obj := _card("tidewell")
	var yard: Landing = autofree(Landing.new())
	yard.fleet = autofree(SphereFleet.new())
	obj.world = yard
	for c: int in 3:
		_cleared(c)
	obj.restore_away_hexes(_sm)
	assert_eq(obj.current().id, "tw_dredger")
	assert_eq(obj.step_target(obj.current()).to, "hex")
	assert_eq(obj.current().get("_bay_action"), "unlock", "the compact card shows the actual first task")
	assert_eq(obj.step_price(), {}, "no quote before the Bay unlocks")
	assert_eq(Objectives.texts(obj.current())[1], BenchTiers.block_reason(yard))
	GameState.stats.hexes_cleaned = 1
	assert_eq(obj.step_price(), BenchTiers.next_cost())
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	yard.orbit.sites.purpose = autofree(HubPurpose.new())
	yard.orbit.sites.purpose.site = 1
	GameState.orbit.bot_bays = {"1": true}
	assert_eq(obj.step_price(), {"cubes": 1100.0, "parts": 80.0}, "an installed far Bay can hire the robot directly")


func test_ten_robot_goal_follows_the_local_plot_order_and_release() -> void:
	PlanetCfg.current = "tidewell"
	var obj := _card("tidewell")
	var yard: Landing = autofree(Landing.new())
	yard.fleet = autofree(SphereFleet.new())
	yard.fleet.crew = autofree(SphereCrew.new())
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	yard.orbit.sites.purpose = autofree(HubPurpose.new())
	yard.orbit.sites.purpose.site = 2
	obj.world = yard
	for j in obj.chain.size():
		if obj.chain[j].id == "tw_crew10":
			obj.step = j
	GameState.flags.bay_orders_tidewell = {"0": {"type": "dredger", "left": 0.0}}
	yard.orbit.sites.purpose.site = -1
	assert_eq(obj.step_target(obj.current()).to, "")
	assert_eq(obj.step_price(), {})
	yard.orbit.sites.purpose.site = 2
	assert_eq(obj.current().get("_bay_plot"), 2)
	assert_eq(obj.step_price(), FarYard.cost("tidewell", "bot_bay"))
	assert_eq(obj.step_target(obj.current()).to, "place")
	GameState.currencies.parts = BigNum.from_float(19)
	assert_eq(obj.step_target(obj.current()).to, "hex")
	assert_true("Parts" in obj.current().desc)
	GameState.currencies.parts = BigNum.from_float(37)
	GameState.orbit.bot_bays = {"2": true}
	assert_false(obj.current().has("_bay_plot"))
	GameState.flags.bay_orders_tidewell["2"] = {"type": "scoopie", "left": 20.0}
	assert_true(obj.current().has("_assembly"))
	assert_eq(obj.step_price(), {})
	GameState.flags.bay_orders_tidewell["2"].left = 0.0
	assert_eq(obj.current()._bay_site, "2")
	assert_eq(obj.bench_row(), ["bots", "build_scoopie"])
	assert_eq(obj.current().id, "tw_crew10")


func test_an_older_tidewell_save_keeps_its_step() -> void:
	for was: int in [0, 1, 2]:
		GameState.flags = {"objectives_v2": true, "objective_step": was, "onboard_brief": true, "signal_tower": 1}
		GameState.stats = {"hexes_cleaned": 0 if was == 0 else 3, "cubes_cashed": 3 if was == 2 else 0}
		_sm.planet_id = "tidewell"
		HubPlan.active_planet = "tidewell"
		PlanetCfg.current = "tidewell"
		var obj: Objectives = add_child_autofree(Objectives.new())
		assert_eq(str(obj.current().id), ["tw_pad", "tw_salt", "tw_dredger"][was])


## The arrival counted as an old save (its checklist is finished) and got the tower for nothing.
func test_no_tower_stands_on_a_new_planet() -> void:
	var was: Dictionary = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	for k: int in [1, 2, 3, 4]:
		Homeward.make_planet_world(k)
		CradleMode.profile["current"] = CradleMode.worlds().size() - 1
		CradleMode.prepare_new_world_state({"signal_tower": 2})
		SignalTower.migrate(null)
		assert_eq(SignalTower.tier(), 0, Homeward.planet_name(k))
	CradleMode.profile = was


## A save from before the signal tower was a step comes back to it when the mast is not up yet, and
## goes past it when it is.
func test_a_changed_route_keeps_what_was_done_and_asks_for_what_is_new() -> void:
	GameState.flags = {"objectives_v2": true, "onboard_brief": true, "signal_tower": 1, "objective_step": 3,
		"route_ids": ["rime_camp", "tower", "gone", "hub_fly_2"]}
	GameState.stats = {}
	_sm.planet_id = "rime"
	HubPlan.active_planet = "rime"
	PlanetCfg.current = "rime"
	var obj: Objectives = add_child_autofree(Objectives.new())
	var i: int = 0
	while str(obj.chain[i].id) in ["rime_camp", "tower"]:
		i += 1
	assert_eq(obj.step, i, "rime_camp was done, so it is not asked for again though its count is 0 here")
	assert_eq(GameState.flags.route_done, ["rime_camp", "tower", "gone"])
	GameState.flags["objective_step"] = i
	var again: Objectives = add_child_autofree(Objectives.new())
	assert_eq(again.step, i, "the same route does not move the card")
	assert_eq(GameState.flags.route_done.size(), 3)


func test_a_save_from_before_the_tower_step_lands_on_the_right_step(id: String = use_parameters(["ochre", "rime", "anvil"])) -> void:
	for built: int in [0, 1]:
		GameState.flags = {"objectives_v2": true, "local_route_v1": true, "objective_step": 1, "onboard_brief": true, "signal_tower": built}
		GameState.stats = {"hexes_cleaned": 5}
		_sm.planet_id = id
		HubPlan.active_planet = id
		PlanetCfg.current = id
		var obj: Objectives = add_child_autofree(Objectives.new())
		var ids: Array = obj.chain.map(func(d: Dictionary) -> String: return str(d.id))
		assert_eq(obj.step, ids.find("tower") + built, "%s: past the tower only once it stands" % id)
		assert_eq(GameState.flags.route_ids.size(), obj.chain.size())
