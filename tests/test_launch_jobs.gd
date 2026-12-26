extends GutTest
## While the crews restore Verdance, a spare budget can fund a shared
## upgrade or the Requests board. A job must not become a departure gate.

const Jobs := preload("res://story/launch_jobs.gd")

class Yard extends Node:
	var contracts: Contracts
	var fleet: SphereFleet
	var patch: Patch
	var orbit: SliceOrbit
	var launching := false
	var menu_open := false

	func any_screen_open() -> bool:
		return menu_open

	func bench_pos() -> Vector3:
		return Vector3(4, 5, 6)

class Visit extends HubPurpose:
	var bench: Variant

	func bench_point() -> Variant:
		return bench

class Pilot extends Patch:
	func _ready() -> void:
		pass

class Board extends Contracts:
	var scans := 0
	func sustained_count() -> int:
		scans += 1
		return 0

class Bay extends SphereFleet:
	func here_hub() -> int:
		return 100

	func count(type_id: String) -> int:
		if crew:
			return super(type_id)
		return 1 if type_id == "scoopie" else 0


var save: Dictionary
var previous_planet: String
var previous_share: float
var yard: Yard
var fleet: Bay
var drive: Dictionary


# GameState.new_game leaves the campaign drive and survey intact.
var _previous_profile: Dictionary


func before_each() -> void:
	_previous_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	save = GameState.to_dict()
	previous_planet = PlanetCfg.current
	previous_share = Homeward.hud_override
	Homeward.hud_override = 0.04
	PlanetCfg.current = "verdance"
	GameState.new_game()
	GameState.world["hub_level"] = 3
	GameState.flags["bench_tier"] = 3
	yard = autofree(Yard.new())
	yard.contracts = autofree(Board.new())
	yard.contracts.world = yard
	fleet = autofree(Bay.new())
	drive = Homeward.next_drive()["cost"]
	_budget(0.0, 0.0)


func after_each() -> void:
	CradleMode.profile = _previous_profile
	GameState.from_dict(save)
	PlanetCfg.current = previous_planet
	Homeward.hud_override = previous_share


func _budget(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(float(drive.cubes) + cubes)
	GameState.currencies["parts"] = BigNum.from_float(float(drive.parts) + parts)


func _work(id: String = "pct_17", bench: bool = true, bay: bool = false) -> Dictionary:
	return Jobs.funded(yard, id, drive, bench, bay, fleet)


func test_request_hint_rechecks_the_yard_and_price_when_the_radio_is_free() -> void:
	var previous_bar := Subtitles.current
	var subtitles := Settings.subtitles_enabled
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	Settings.subtitles_enabled = false  # optional speech off, shop notices still on
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.hub_frame = autofree(HubFrame.new())
	yard.orbit.hub_frame.hub = 0
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = yard.orbit
	yard.orbit.sites = sites
	sites.hop = autofree(HubHop.new())
	var visit: Visit = autofree(Visit.new())
	sites.purpose = visit
	var cost := BenchTiers.next_cost()
	GameState.currencies = {"cubes": BigNum.from_float(cost.cubes), "parts": BigNum.from_float(cost.parts)}
	Camp.set_bench_ok(true)
	watch_signals(EventBus)
	# The last hub upgrade filled the radio slots. The next one comes
	# free in flight, then the new yard has no workbench yet.
	bar._starts.assign([0.0, 0.0, 0.0])
	yard.contracts._process(0.5)
	assert_false(GameState.flags.has("requests_bench_hint"))
	sites.hop.flying = true
	bar._clock = Subtitles.PACE_WINDOW_S + 1.0
	yard.contracts._process(0.5)
	sites.hop.flying = false
	yard.orbit.hub_frame.hub = -1
	yard.contracts._process(0.5)
	yard.orbit.hub_frame.hub = 8
	visit.site = 8
	yard.contracts._process(0.5)
	visit.bench = Vector3(8, 0, -7)
	GameState.currencies.cubes = BigNum.from_float(cost.cubes - 1.0)
	yard.contracts._process(0.5)
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(cost.parts - 1.0)
	yard.contracts._process(0.5)
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	yard.launching = true
	yard.contracts._process(0.5)
	yard.launching = false
	assert_signal_not_emitted(EventBus, "toast")
	yard.contracts._process(0.5)
	assert_true(GameState.flags.get("requests_bench_hint", false))
	assert_false(GameState.flags.get("requests_unlocked", false))
	assert_true(BenchTiers.can_buy(yard), "a hint buys nothing")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	yard.contracts._process(0.5)
	assert_signal_emit_count(EventBus, "toast", 1, "once across Continue")
	Settings.subtitles_enabled = subtitles
	Subtitles.current = previous_bar


func test_buying_the_board_manually_skips_a_pending_build_hint() -> void:
	_budget(0.0, 0.0)
	Camp.set_bench_ok(true)
	yard.menu_open = true
	yard.contracts._process(0.5)
	assert_false(GameState.flags.has("requests_bench_hint"))
	assert_true(BenchTiers.buy(yard))
	yard.contracts._process(0.5)
	yard.menu_open = false
	yard.contracts._process(0.5)
	assert_true(GameState.flags.get("requests_unlocked", false))
	assert_false(Contracts.slots().is_empty())
	assert_false(GameState.flags.has("requests_bench_hint"), "already installed")


func test_late_board_offer_needs_a_nearby_bench_a_small_price_and_every_flight_part() -> void:
	var o: Objectives = autofree(Objectives.new())
	o.world = yard
	yard.patch = Pilot.new()
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(yard.patch)
	GameState.upgrades.merge({"compartment_size": 2, "multi_lock": 1}, true)
	var cost := BenchTiers.next_cost()
	var limit := float(cost.cubes) * 10.0
	_budget(limit - drive.cubes - 1, cost.parts)
	assert_eq(o._drive_work(drive, 0, fleet, false, true).get("cue"), "fund_drive")
	_budget(limit - drive.cubes, cost.parts - 1)
	assert_eq(o._drive_work(drive, 0, fleet, false, true).get("cue"), "fund_drive")
	_budget(limit - drive.cubes, cost.parts)
	assert_eq(o._drive_work(drive, 0, fleet, false, false).get("cue"), "fund_drive", "no extra purchase before 15%")
	yard.patch.position = yard.bench_pos() + Vector3(30, 0, 0)
	assert_eq(o._drive_work(drive, 0, fleet, false, true).get("cue"), "fund_drive", "leave shopping advice at the yard")
	yard.patch.position = yard.bench_pos()
	assert_eq(o._drive_work(drive, 1, fleet, false, true).get("cue"), "fund_drive", "no local workbench")
	var job := o._drive_work(drive, 0, fleet, false, true)
	assert_eq(job.get("bench"), "bench_tier")
	assert_eq(GameState.level_of("multi_lock"), 1)
	assert_eq(BenchTiers.tier(), 3, "opening a row spends nothing")
	assert_true(BenchTiers.buy(yard))
	assert_true(GameState.can_afford_all({"parts": drive.parts}))
	assert_false(Homeward.cost_ok(drive))
	assert_eq(o._drive_work(drive, 0, fleet, false, true).get("cue"), "fund_drive", "no empty board tasks")


func test_the_launch_fund_remains_whole_even_after_an_actual_board_purchase() -> void:
	var cost := BenchTiers.next_cost()
	assert_true(_work().is_empty())
	_budget(cost.cubes - 1.0, cost.parts)
	assert_true(_work().is_empty())
	_budget(cost.cubes, cost.parts - 1.0)
	assert_true(_work().is_empty())
	_budget(cost.cubes, cost.parts)
	assert_true(_work("pct_17", false).is_empty(), "no bench here")
	assert_eq(_work().get("bench"), "bench_tier")
	assert_eq(_work().get("upgrade_cost"), cost)
	assert_true(_work("pct_25").is_empty(), "no new purchases for the final stretch")
	assert_true(BenchTiers.buy(yard))
	assert_true(Homeward.cost_ok(drive))
	assert_true(_work().is_empty(), "the upgrade is a one-off")


func test_live_board_progress_tracks_real_work_then_yields_to_a_single_claim() -> void:
	GameState.flags["bench_tier"] = 4
	var job := Contracts.make_offer(Contracts.template("clean_hexes"), 0)
	GameState.stats["hexes_cleaned"] = 702
	Contracts.accept_slot(job, yard.contracts.live_value(job))
	Contracts.slots().append(job)
	assert_string_contains(str(_work().get("why")), "0/2")
	GameState.inc_stat("hexes_cleaned")
	assert_string_contains(str(_work().get("why")), "1/2")
	assert_eq(_work().get("cue"), "request")
	assert_eq((yard.contracts as Board).scans, 0, "reading progress never scans unrelated hex levels")
	GameState.inc_stat("hexes_cleaned")
	Contracts.step(Contracts.state(), 0.1, yard.contracts.live_value, func(_i: int) -> Dictionary: return Contracts.wait_slot(15.0))
	assert_true(_work("pct_21", false).is_empty(), "don't send the player to a missing bench")
	assert_eq(_work("pct_25").get("cue"), "claim")
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	var destination := ob.step_target({"id": "pct_25", "_launch_work": _work("pct_25")})
	assert_eq(destination.to, "hex", "the crew can reach the launch without a detour")
	assert_eq(destination.row, ["contracts", "claim"])
	var paid := yard.contracts.claim(0)
	assert_gt(paid, 0.0)
	assert_eq(yard.contracts.claim(0), 0.0)
	assert_true(_work().is_empty())


func _post(id: String) -> Dictionary:
	var slot := Contracts.make_offer(Contracts.template(id), 3)
	Contracts.accept_slot(slot, yard.contracts.live_value(slot))
	Contracts.slots().append(slot)
	return slot


func test_a_tied_board_favors_everyday_work_then_follows_the_players_progress() -> void:
	GameState.flags["bench_tier"] = 4
	GameState.upgrades[Pace.UP_BALER] = 1
	var pure := _post("pure_bales")
	_post("streak")
	var cleaning := _post("clean_hexes")
	assert_string_contains(_work().why, Contracts.text_of(cleaning))
	var pieces := _post("scoop")
	assert_string_contains(Jobs.board_job(yard.contracts, true, "cubes").why, Contracts.text_of(pieces))
	GameState.inc_stat("pure_cubes")
	assert_string_contains(_work().why, "1/%d" % int(pure.n), "real progress takes precedence")
	pure.state = "done"
	assert_eq(Jobs.board_job(yard.contracts, true, "cubes").cue, "claim")


func test_a_lone_press_order_teaches_the_actual_button_and_retires_on_ejection() -> void:
	GameState.flags["bench_tier"] = 4
	GameState.upgrades[Pace.UP_BALER] = 1
	var pure := _post("pure_bales")
	var tip: String = Jobs.board_job(yard.contracts, true, "cubes").why
	assert_string_contains(tip, "0/%d" % int(pure.n))
	assert_string_contains(tip, "empty chest")
	assert_string_contains(tip, Settings.bale_prompt())
	assert_false("{cube}" in tip)
	GameState.inc_stat("pure_cubes", int(pure.n))
	var finished: String = Jobs.board_job(yard.contracts, true, "cubes").why
	assert_string_contains(finished, "%d/%d" % [int(pure.n), int(pure.n)])
	assert_false("press" in finished, "no stale action before the next board tick")
	Contracts.step(Contracts.state(), 0.25, yard.contracts.live_value, func(_i: int) -> Dictionary: return Contracts.wait_slot(15.0))
	assert_eq(Jobs.board_job(yard.contracts, true, "cubes").cue, "claim")
	Contracts.slots().clear()
	_post("perfect_bales")
	assert_string_contains(Jobs.board_job(yard.contracts, true, "cubes").why, "check appears")
	GameState.upgrades["auto_compactor"] = 1
	var old := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	var automatic: String = Jobs.board_job(yard.contracts, true, "cubes").why
	CradleMode.profile = old
	assert_string_contains(automatic, "switch off Auto Bale")
	assert_false("check appears" in automatic)


func test_shared_upgrade_requires_the_whole_surplus_and_a_local_bay() -> void:
	var next := fleet.tier_requirements("scoopie")
	_budget(next.cost.to_float(), next.parts.to_float() - 1.0)
	assert_true(_work("pct_17", false, true).is_empty())
	_budget(next.cost.to_float(), next.parts.to_float())
	assert_true(_work("pct_17", false, false).is_empty())
	var tip := _work("pct_17", false, true)
	assert_eq(tip.get("bay"), "tier_scoopie")
	assert_eq(tip.get("upgrade_cost"), {"cubes": next.cost.to_float(), "parts": next.parts.to_float()})
	assert_string_contains(tip.why, tr_n("%d robot", "%d robots", 1) % 1)
	GameState.flags["tier_scoopie"] = 1
	_budget(50000, 1000)
	assert_true(_work("pct_17", false, true).is_empty(), "only one tier at this stage")
	assert_eq(_work("pct_21", false, true).get("bay"), "tier_scoopie")
	assert_true(_work("pct_25", false, true).is_empty())


func test_optional_stack_works_hires_name_the_bay_while_the_beam_stays_on_cleanup() -> void:
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	yard.orbit.sites.purpose = autofree(HubPurpose.new())
	yard.orbit.sites.purpose.site = 4
	for site: int in [9, 7, 8, 2, 4]:
		HubPlan.state(site)["woken"] = true
	FarYard.mark_built(4, "bot_bay")
	Research.grant("haul_rig")
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = autofree(SphereCrew.new())
	fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 100})
	fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 200})
	_budget(100000.0 - drive.cubes, 1000.0)
	for stage: String in ["pct_17", "pct_25"]:
		_assert_hire_tip(ob, stage, "haulbug", tr("A Haul Bug from the Bot Bay can carry your bales too."))
	fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": 100})
	_assert_hire_tip(ob, "pct_17", "scoopie", tr("Add a Scoopie at the %s Bot Bay.") % "Stack Works")
	var orders := {BotBay.HOME: {"type": "haulbug", "left": 0.0}}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = orders
	assert_eq(ob._launch_work("pct_17").get("bay"), "build_scoopie", "home order stays at home")
	orders["4"] = {"type": "scoopie", "left": 3.2}
	for stage: String in ["pct_17", "pct_21", "pct_25"]:
		var active := ob._launch_work(stage)
		assert_string_contains(active.why, "4s")
		assert_false(active.has("upgrade_cost"))
		assert_eq(ob.step_target({"id": stage, "_launch_work": active}).to, "hex")
	orders["4"].left = 0.0
	var ready := ob._launch_work("pct_17")
	assert_string_contains(ready.why, "Release it at the Bot Bay")
	var spot := ob.step_target({"id": "pct_17", "_launch_work": ready})
	assert_eq(spot.row, ["bots", "build_scoopie"])
	assert_eq(spot.to, "place")


func _assert_hire_tip(ob: Objectives, stage: String, model: String, line: String) -> void:
	var hint := ob._launch_work(stage)
	assert_eq(hint.get("why"), line)
	var aim := ob.step_target({"id": stage, "_launch_work": hint})
	assert_eq(aim.to, "hex")
	assert_eq(aim.row, ["bots", "build_" + model])


func test_stack_works_model_hints_match_the_bay_and_keep_the_rocket_paid() -> void:
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	fleet.world = yard
	fleet.crew = autofree(SphereCrew.new())
	GameState.upgrades["bot_haulbug_speed"] = 2
	for model: String in ["scoopie", "haulbug"]:
		GameState.flags["tier_" + model] = 1
		for hub: int in [100, 200]:
			fleet.crew.units.append({"type": model, "role": "clean" if model == "scoopie" else "haul",
				"hub": hub, "tier": 1, "rec": {}, "bot": null})
	for stop: Array in [[0.06, "scoopie", 2], [0.08, "haulbug", 2], [0.12, "scoopie", 3]]:
		var model: String = stop[1]
		var stage := "pct_17" if stop[0] < 0.10 else "pct_21"
		var price := fleet.tier_requirements(model)
		var cash: float = price.cost.to_float()
		var parts: float = price.parts.to_float()
		_budget(cash, parts)
		Homeward.hud_override = stop[0] - 0.00001
		assert_false(_work(stage, true, true).has("bay"), "wait for the actual threshold")
		Homeward.hud_override = stop[0]
		assert_false(_work(stage, true, false).has("bay"), "no local bay")
		_budget(cash - 1.0, parts)
		assert_false(_work(stage, true, true).has("bay"), "reserve every launch cube")
		_budget(cash, parts - 1.0)
		assert_false(_work(stage, true, true).has("bay"), "reserve every launch Part")
		_budget(cash, parts)
		var hint := _work(stage, true, true)
		assert_eq(hint.get("bay"), "tier_" + model)
		var lines := str(hint.get("why", "")).split("\n")
		assert_eq(lines.size(), 3, "destination, fleet scope and benefit")
		if lines.size() != 3:
			return
		assert_string_contains(lines[0], tr("Bot Bay"))
		assert_string_contains(lines[0], tr(str(Economy.robots[model].name)))
		assert_string_contains(lines[0], Economy.tier_name(stop[2]))
		assert_string_contains(lines[1], Homeward.planet_name(0))
		assert_string_contains(lines[1], tr_n("%d robot", "%d robots", 2) % 2, "both yards, only this model")
		assert_eq(Subtitles.chunks(hint.why).size(), 1, "one Juno cue")
		var aim := ob.step_target({"id": stage, "_launch_work": hint})
		assert_eq(aim.to, "hex", "the marked block remains the main job")
		assert_eq(BenchBots.opening_row(fleet, aim.row), ["bots", "tier_" + model])
		var matches := BenchBots.rows(fleet, Callable()).filter(func(row: Dictionary) -> bool: return row.id == "tier_" + model)
		assert_eq(matches.size(), 1)
		if matches.is_empty():
			return
		assert_eq(matches[0].state, "ready")
		var quoted: Array = matches[0].table[2 if model == "haulbug" else 1]
		assert_eq(quoted[0], tr("Bales carried") if model == "haulbug" else tr("Work speed"))
		assert_eq(lines[2], "%s %s" % quoted, "the capped driver gains fork space and the cleaner gains work speed")
		assert_true(matches[0].act.call())
		for unit: Dictionary in fleet.crew.units:
			if unit.type == model:
				assert_eq(unit.tier, stop[2], "the same upgrade reaches distant crews")
		assert_true(Homeward.cost_ok(drive))
		assert_false(_work(stage, true, true).has("bay"))


func _manual_cleaners() -> void:
	Homeward.hud_override = 0.10
	GameState.flags["tier_scoopie"] = 2
	GameState.upgrades["bot_scoopie_scoop_rate"] = 1
	fleet.world = yard
	fleet.crew = autofree(SphereCrew.new())
	for hub: int in [100, 200]:
		fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": hub, "tier": 2, "rec": {}, "bot": null})


func test_ten_percent_pickup_offer_opens_the_paid_row_and_speeds_both_yards() -> void:
	_manual_cleaners()
	const PICKUP := "bot_scoopie_scoop_rate"
	var price := Economy.upgrade_cost(PICKUP).to_float()
	_budget(price - 1, 0)
	assert_false(_work("pct_21", true, true).has("bay"), "reserve every launch cube")
	_budget(price, -1)
	assert_false(_work("pct_21", true, true).has("bay"), "reserve every launch Part")
	_budget(price, 0)
	assert_false(_work("pct_21", true, false).has("bay"), "no local Bay")
	var hint := _work("pct_21", true, true)
	assert_eq(hint.get("bay"), PICKUP)
	assert_eq(hint.get("upgrade_cost"), {"cubes": price})
	assert_string_contains(hint.get("why", ""), tr("Pick-up speed"))
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	var aim := ob.step_target({"id": "pct_21", "_launch_work": hint})
	assert_eq(aim.to, "hex")
	assert_eq(BenchBots.opening_row(fleet, aim.row, false), ["bots", PICKUP])
	var rows := BenchBots.rows(fleet, Callable()).filter(func(row: Dictionary) -> bool: return row.id == PICKUP)
	assert_eq(rows.size(), 1)
	if rows.is_empty():
		return
	assert_eq(rows[0].state, "ready")
	assert_eq(rows[0].price, {"cubes": price})
	assert_eq(GameState.level_of(PICKUP), 1, "opening the Bay spends nothing")
	var before := CrewTalk.hexes_per_hour(fleet.crew.units[0])
	assert_true(rows[0].act.call())
	for worker: Dictionary in fleet.crew.units:
		assert_gt(CrewTalk.hexes_per_hour(worker), before)
	assert_true(Homeward.cost_ok(drive))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(drive.cubes), 0.000001)
	assert_eq(GameState.level_of(PICKUP), 2)
	_budget(1000, 0)
	assert_false(_work("pct_21", true, true).has("bay"), "no repeat offer for level three")


func test_pickup_offer_expires_and_yields_to_requests_and_a_built_line() -> void:
	_manual_cleaners()
	_budget(1000, 0)
	GameState.upgrades["bot_scoopie_scoop_rate"] = 0
	assert_false(_work("pct_21", true, true).has("bay"), "only the second level")
	GameState.upgrades["bot_scoopie_scoop_rate"] = 1
	for share: float in [0.09999, 0.11]:
		Homeward.hud_override = share
		assert_false(_work("pct_21", true, true).has("bay"))
	Homeward.hud_override = 0.10
	GameState.flags["bench_tier"] = 4
	var order := _post("clean_hexes")
	assert_eq(_work("pct_21", true, true).get("cue"), "request")
	GameState.inc_stat("hexes_cleaned")
	assert_eq(_work("pct_21", true, true).get("cue"), "request")
	order.state = "done"
	assert_eq(_work("pct_21", true, true).get("cue"), "claim")
	Contracts.slots().clear()
	assert_eq(_work("pct_21", true, true).get("bay"), "bot_scoopie_scoop_rate")
	var st := BotFabricator.state("verdance")
	st.built = true
	for paused: bool in [true, false]:
		st.paused = paused
		assert_false(_work("pct_21", true, true).has("bay"), "leave the 11% cue for the builder")


func test_late_drive_funding_leaves_time_to_buy_mk_iii_before_the_driver_offer() -> void:
	GameState.flags["tier_scoopie"] = 1
	var price := fleet.tier_requirements("scoopie")
	Homeward.hud_override = 0.079
	_budget(price.cost.to_float() - 1, price.parts.to_float())
	assert_false(_work("pct_17", true, true).has("bay"))
	_budget(price.cost.to_float(), price.parts.to_float())
	assert_eq(_work("pct_17", true, true).get("bay"), "tier_scoopie")
	Homeward.hud_override = 0.08
	assert_false(_work("pct_17", true, true).has("bay"))


func test_fleet_tip_yields_to_the_active_order_and_expires_if_skipped() -> void:
	GameState.flags["bench_tier"] = 4
	GameState.flags["tier_scoopie"] = 1
	_budget(50000, 3000)
	var order := _post("clean_hexes")
	Homeward.hud_override = 0.06
	assert_eq(_work("pct_17", true, true).get("bay"), "tier_scoopie")
	assert_eq(order.state, "active", "the optional tip never cancels an order")
	Homeward.hud_override = 0.07
	assert_eq(_work("pct_17", true, true).get("cue"), "request")
	Homeward.hud_override = 0.08
	assert_eq(_work("pct_17", true, true).get("cue"), "request", "no Haul Bug in this fleet")
	Homeward.hud_override = 0.065
	GameState.inc_stat("hexes_cleaned")
	assert_eq(_work("pct_17", true, true).get("cue"), "request")
	order.state = "done"
	assert_eq(_work("pct_17", true, true).get("cue"), "claim")
	Contracts.slots().clear()
	Homeward.hud_override = 0.13
	assert_true(_work("pct_25", true, true).is_empty(), "no shopping during the final two percent")


func _desk(first_project: String = "scoop_beam") -> void:
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})  # returning with field automation unlocked
	GameState.upgrades[Pace.UP_BALER] = 1
	GameState.upgrades["compartment_size"] = 6
	Research.grant("salvage_logic")
	Research.grant(first_project)


func test_manual_cleaners_can_follow_the_actual_research_queue_without_spending_the_drive() -> void:
	_desk()
	_follow_press_research(["wide_beam", "field_notebook", "conveyor", "auto_baler"])


func test_field_notebook_first_can_queue_both_beams_and_finish_auto_bale() -> void:
	_desk("field_notebook")
	_follow_press_research(["scoop_beam", "wide_beam", "conveyor", "auto_baler"])


func test_missing_scoop_beam_requires_spare_funds_and_an_open_research_window() -> void:
	_desk("field_notebook")
	var price := Research.cost("scoop_beam").to_float()
	_budget(price - 1.0, 0)
	assert_false(_work().has("research"))
	_budget(price, -1)
	assert_false(_work().has("research"))
	_budget(price, 0)
	assert_false(_work("pct_17", false).has("research"))
	assert_eq(_work().get("research"), "scoop_beam")
	assert_eq(_work("pct_21").get("research"), "scoop_beam", "logistics already started")
	assert_false(_work("pct_25").has("research"))


func _follow_press_research(chain: Array[String]) -> void:
	var budget := Economy.upgrade_cost("auto_compactor").to_float()
	for project: String in chain:
		budget += Research.cost(project).to_float()
	_budget(budget, 0)
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	for project: String in chain:
		var job := _work()
		assert_eq(job.get("research"), project)
		assert_eq(job.get("upgrade_cost"), {"cubes": Research.cost(project).to_float()})
		var target := ob.step_target({"id": "pct_17", "_launch_work": job})
		assert_eq(target.to, "hex", "the laser stays on cleaning")
		assert_eq(target.row, ["research", project])
		var matches := BenchLists.research().filter(func(item: Dictionary) -> bool: return item.id == project)
		assert_eq(matches.size(), 1, "the bench actually shows the project")
		if matches.is_empty():
			return
		var row: Dictionary = matches[0]
		assert_eq(row.state, "ready")
		assert_false(row.get("_busy_tag", false), "no link to Cancel")
		assert_true(row.act.call())
		assert_true(Homeward.cost_ok(drive))
	assert_eq(Research.queue().size(), 3)
	assert_false(_work().has("research"), "a full queue leaves room for other work")
	assert_eq(Research.update(Research.now() + 600.0).size(), 4)
	assert_eq(_work("pct_21").get("bench"), "auto_compactor")
	assert_eq(_work("pct_17").get("bench"), "auto_compactor")
	assert_eq(_work().get("upgrade_cost"), {"cubes": Economy.upgrade_cost("auto_compactor").to_float()})
	assert_true(_work("pct_25").is_empty())
	assert_eq(Economy.buy_upgrade("auto_compactor", 1), 1)
	assert_eq(Economy.stat("auto_compactor"), 1.0)
	assert_true(Homeward.cost_ok(drive))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(drive.cubes), 0.0000001)
	assert_true(_work().is_empty())
	_budget(Research.cost("bigger_hopper").to_float(), 0)
	assert_eq(_work("pct_21").get("research"), "bigger_hopper")
	assert_eq(_work("pct_21").get("upgrade_cost"), {"cubes": Research.cost("bigger_hopper").to_float()})


func test_launch_tools_respect_short_budgets_missing_benches_and_fitted_equipment() -> void:
	_desk()
	var price := Research.cost("wide_beam").to_float()
	_budget(price - 1.0, 0)
	assert_false(_work().has("research"))
	_budget(price, -1)
	assert_false(_work().has("research"))
	_budget(price, 0)
	assert_false(_work("pct_17", false).has("research"))
	assert_eq(_work().get("research"), "wide_beam")
	assert_false(_work("pct_21").has("research"), "no new long chain at 10%")
	GameState.upgrades["compartment_size"] = 5
	assert_eq(_work().get("bench"), "compartment_size")
	assert_eq(_work().get("upgrade_cost"), {"cubes": Economy.upgrade_cost("compartment_size").to_float()})
	GameState.upgrades["auto_compactor"] = 1
	assert_true(_work().is_empty(), "a press carried from elsewhere already works")
	assert_false(Research.has("auto_baler"))
	GameState.flags["bench_tier"] = 2
	GameState.upgrades.erase("auto_compactor")
	assert_false(_work().has("research"))


func test_an_auto_accepted_request_does_not_hide_a_finished_press_kit_forever() -> void:
	_desk()
	GameState.flags["bench_tier"] = 4
	var job := Contracts.make_offer(Contracts.template("clean_hexes"), 0)
	Contracts.accept_slot(job, yard.contracts.live_value(job))
	Contracts.slots().append(job)
	var price := Economy.upgrade_cost("auto_compactor").to_float()
	_budget(price, 0)
	assert_eq(_work().get("cue"), "request")
	Research.grant("auto_baler")
	assert_eq(_work().get("bench"), "auto_compactor")
	assert_eq(_work("pct_21").get("bench"), "auto_compactor")
	assert_eq(_work("pct_25").get("cue"), "request")
	_budget(price - 1, 0)
	assert_eq(_work().get("cue"), "request")
	_budget(price, 0)
	Contracts.slots()[0]["state"] = "done"
	assert_eq(_work().get("cue"), "claim")
	Contracts.slots()[0]["state"] = "active"
	assert_eq(Economy.buy_upgrade("auto_compactor", 1), 1)
	assert_eq(_work().get("cue"), "request")
	assert_true(Homeward.cost_ok(drive))


func test_auto_bale_recommends_work_that_keeps_the_scoop_moving() -> void:
	GameState.flags["bench_tier"] = 4
	GameState.upgrades[Pace.UP_BALER] = 1
	GameState.upgrades["auto_compactor"] = 1
	var profile := CradleMode.profile
	var persist := CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	var perfect := _post("perfect_bales")
	GameState.inc_stat("perfect_cubes", 13)
	var only := _work("pct_25")
	assert_true(Pace.automatic_press())
	assert_string_contains(only.why, "13/18")
	assert_string_contains(only.why, "switch off Auto Bale")
	assert_eq(only.get("bench", ""), "auto_compactor", "show the installed switch, never change it silently")
	assert_false(only.has("upgrade_cost"), "an installed switch is free")
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	var aim := ob.step_target({"id": "pct_25", "_launch_work": only})
	assert_eq(aim.to, "hex")
	assert_eq(aim.row, ["patch", "auto_compactor"])
	assert_false(_work("pct_25", false).has("bench"))
	var sweep := _post("scoop")
	GameState.inc_stat("junk_scooped", 6)
	assert_string_contains(_work().why, "6/%d" % int(sweep.n))
	assert_string_contains(Jobs.board_job(yard.contracts, true, "cubes").why, Contracts.text_of(sweep))
	assert_eq(Contracts.count_of(perfect, yard.contracts.live_value(perfect)), 13.0)
	assert_true(Pace.automatic_press())
	assert_true(Pace.set_automatic_press(false))
	assert_string_contains(_work().why, "13/18")
	assert_false(_work().has("bench"))
	assert_true(Pace.set_automatic_press(true))
	GameState.inc_stat("perfect_cubes", 5)
	assert_string_contains(_work().why, "18/18", "completed before the next board tick")
	assert_false(_work().has("bench"))
	Contracts.step(Contracts.state(), 0.25, yard.contracts.live_value, func(_i: int) -> Dictionary: return Contracts.wait_slot(15.0))
	assert_eq(_work().get("claim_slot", -1), 0, "collect it even with Auto Bale engaged")
	assert_true(Homeward.cost_ok(drive))
	CradleMode.profile = profile
	CradleMode.persist = persist


func test_builder_offers_preserve_the_drive_and_next_order_and_point_to_the_speed_row() -> void:
	var fab := BotFabricator.new()
	fab.name = "BotFabricator"
	fab.cap = 4
	fab.only_types = ["scoopie", "haulbug"]
	yard.add_child(fab)
	var st := BotFabricator.state("verdance")
	st.built = true
	st.cur = "haulbug"
	st.t = 0.6
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	for rank: int in [1, 2]:
		var stage := "pct_17" if rank == 1 else "pct_21"
		var point := 0.09 if rank == 1 else 0.11
		var arm := fab.upgrade_cost()
		var order := BotFabricator.robot_cost(fab.upcoming(1)[0], "verdance")
		var cash := float(arm.cubes) + float(order.cubes)
		var parts := float(arm.parts) + float(order.parts)
		_budget(cash, parts)
		Homeward.hud_override = point - 0.00001
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade")
		Homeward.hud_override = point
		assert_false(_work(stage, false, false).has("bay"), "no bay here")
		fab.set_paused(true)
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade")
		fab.set_paused(false)
		fab.cap = 1
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade", "final paid slot")
		fab.cap = 4
		_budget(cash - 1, parts)
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade")
		_budget(cash, parts - 1)
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade")
		_budget(cash, parts)
		var job := _work(stage, false, true)
		assert_eq(job.get("bay"), "fabricator_upgrade")
		assert_eq(job.get("upgrade_cost"), arm, "the protected order is not part of the arm price")
		assert_string_contains(job.get("why", ""), tr("%ds") % roundi(fab.build_seconds(rank + 1)))
		var aim := ob.step_target({"id": stage, "_launch_work": job})
		assert_eq(aim.to, "hex")
		assert_eq(BenchBots.opening_row(fleet, aim.row), ["bots", "fabricator_upgrade"])
		if rank == 1:
			Homeward.hud_override = 0.10999
			assert_eq(_work("pct_21", false, true), job, "the same arm remains available after the survey")
			_budget(cash, parts - 1)
			assert_ne(_work("pct_21", false, true).get("bay"), "fabricator_upgrade")
			_budget(cash, parts)
			Homeward.hud_override = 0.11
			assert_ne(_work("pct_21", false, true).get("bay"), "fabricator_upgrade", "Arm II expires")
			Homeward.hud_override = 0.10
			stage = "pct_21"
		assert_true(fab.upgrade())
		assert_eq(st.t, 0.6)
		assert_ne(_work(stage, false, true).get("bay"), "fabricator_upgrade", "only one arm at each stop")
		assert_true(Jobs.spare(drive, order))


func test_large_sale_keeps_mk_ii_drivers_ahead_of_mk_iii_cleaners() -> void:
	Homeward.hud_override = 0.105
	fleet.world = yard
	fleet.crew = autofree(SphereCrew.new())
	GameState.flags["tier_scoopie"] = 1
	fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 100, "tier": 1, "rec": {}, "bot": null})
	fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": 100, "tier": 0, "rec": {}, "bot": null})
	_budget(210, 1000)
	assert_false(_work("pct_21", false, true).has("bay"))
	# Skip over the short window where only the driver is affordable.
	GameState.add_currency("cubes", BigNum.from_float(5000))
	var hint := _work("pct_21", false, true)
	assert_eq(hint.get("bay"), "tier_haulbug")
	assert_string_contains(hint.why, tr("Speed"))
	assert_string_contains(hint.why, tr(" m/s"))
	assert_false(hint.why.contains(tr("Bales carried")), "the first driver upgrade still increases road speed")
	assert_false(_work("pct_25", false, true).has("bay"))
	assert_true(fleet.upgrade_tier("haulbug"))
	assert_true(Homeward.cost_ok(drive))
	_budget(int((fleet.tier_requirements("scoopie")["cost"] as BigNum).to_float()) + 500, 1000)
	assert_eq(_work("pct_21", false, true).get("bay"), "tier_scoopie")
