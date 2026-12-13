extends GutTest
## At 10% restoration the guided model, bill and physical Bay must agree.

class PanelHost extends Control:
	var expanded := false

class Yard extends Node:
	var fleet: SphereFleet
	var tutorial: Tutorial
	var objectives: Objectives
	var goals: Goals
	var orbit: SliceOrbit
	var patch: Patch

class Bay extends SphereFleet:
	var owned := {"scoopie": 6, "haulbug": 3}

	func count(type_id: String) -> int:
		return int(owned.get(type_id, 0))

	func here_hub() -> int:
		return 100

class Card extends Objectives:
	func bay_point() -> Variant:
		return Vector3(14.0, 0.0, 2.0)

var _state: Dictionary
var _previous: Array
var _bay: Bay
var _card: Card
var _menu: UpgradesScreen
var _drive: Dictionary


func before_each() -> void:
	_previous = [CradleMode.persist, CradleMode.profile, PlanetCfg.current]
	_state = GameState.to_dict()
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	GameState.new_game()
	GameState.world["hub_level"] = 5
	GameState.flags["bench_tier"] = 3
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	_drive = Homeward.next_drive().cost
	var yard: Yard = autofree(Yard.new())
	_bay = autofree(Bay.new())
	_bay.crew = autofree(SphereCrew.new())
	_bay.world = yard
	yard.fleet = _bay
	_menu = autofree(UpgradesScreen.new())
	_menu.fleet = _bay
	_menu.solo = "bots"
	_card = autofree(Card.new())
	_card.world = yard
	yard.objectives = _card
	_card.chain = Economy.read_json("res://data/objectives.json").objectives
	_card.step = _card.chain.size()
	_card.revealed = true
	yard.goals = autofree(Goals.new())
	yard.goals.world = yard
	yard.goals.load_chain()
	yard.goals.driven = true
	for goal: Dictionary in yard.goals.chain:
		if goal.id == "tier_1":
			break
		yard.goals._done[goal.id] = true


func after_each() -> void:
	CradleMode.persist = _previous[0]
	CradleMode.profile = _previous[1]
	PlanetCfg.current = _previous[2]
	GameState.from_dict(_state)


func _wallet(cubes: float, parts: float) -> void:
	GameState.currencies.cubes = BigNum.from_float(cubes)
	GameState.currencies.parts = BigNum.from_float(parts)


func test_first_load_card_and_workbench_point_to_the_same_upgrade() -> void:
	var yard := _bay.world as Yard
	var tut := Tutorial.new()
	yard.tutorial = autofree(tut)
	tut.step = 3
	_card.step = 0
	_menu.solo = ""
	_wallet(0.0, 0.0)
	assert_eq(tut.current_text(), tr("Buy a workbench upgrade"))
	assert_false(tut.suggests_chest(), "an old save may still be short")
	_wallet(Economy.upgrade_cost("compartment_size").to_float(), 0.0)
	assert_eq(tut.current_text(), tr("Buy a bigger chest"))
	assert_eq(_menu.objective_row(), ["patch", "compartment_size"])
	_menu.solo = "bots"
	assert_eq(_menu.objective_row(), [], "the Bay never becomes a workbench")
	var loads: Dictionary = _card.chain[0]
	assert_eq(Objectives.step_why(loads), str(loads.desc))
	GameState.upgrades["compartment_size"] = 1
	assert_false(tut.suggests_chest())
	assert_eq(Objectives.step_why(loads), "Each load here helps pay for the Baler.")


func _row(id: String) -> Dictionary:
	for row: Dictionary in BenchBots.rows(_bay, Callable()):
		if row.id == id:
			return row
	fail_test("Model missing from the Bot Bay: " + id)
	return {}


func test_shortfalls_lead_to_work_then_the_same_affordable_model_at_the_bay() -> void:
	for cash: Array in [[899, 200], [900, 199], [900, 200]]:
		_wallet(cash[0], cash[1])
		var shown := _card.current()
		assert_eq(shown.id, "tier_1")
		var row := _row("tier_scoopie")
		assert_eq(row.price, {"cubes": 900.0, "parts": 200.0})
		assert_eq(_card.step_price(shown), row.price)
		assert_eq(_card.bench_row(), ["bots", row.id])
		assert_eq(BenchBots.opening_row(_bay, _menu.objective_row()), ["bots", row.id])
		var target := _card.step_target(shown)
		if cash[0] == 900 and cash[1] == 200:
			assert_eq(row.state, "ready")
			assert_eq(target.to, "place")
			assert_eq(target.pos, _card.bay_point())
		else:
			assert_eq(row.state, "short")
			assert_eq(target.to, "hex")


func test_an_unowned_or_maxed_model_is_never_quoted() -> void:
	_bay.owned.erase("scoopie")
	_wallet(2400, 200)
	assert_eq(_card.bench_row(), ["bots", "tier_haulbug"])
	assert_eq(_card.step_price(), _row("tier_haulbug").price)
	assert_eq(_card.step_price(), {"cubes": 2400.0, "parts": 200.0})
	GameState.flags.tier_haulbug = Economy.robot_tiers.size() - 1
	assert_true(BenchBots.tier_offer(_bay, {"type": "tier"}).is_empty())
	_bay.owned.clear()
	assert_true(BenchBots.tier_offer(_bay, {"type": "tier"}).is_empty())


func test_any_model_prefers_a_real_affordable_alternative_but_a_named_model_stays_named() -> void:
	# This generic menu request can include a Mk III candidate. The actual
	# tier_1 goal already counts a paid Mk II and never requires a second.
	GameState.flags.tier_scoopie = 1
	_wallet(2400, 200)
	var any := {"type": "tier", "key": "any"}
	var offer := BenchBots.tier_offer(_bay, any)
	assert_eq(_row("tier_scoopie").state, "short")
	assert_eq(_row("tier_haulbug").state, "ready")
	assert_eq(offer.row, ["bots", "tier_haulbug"])
	assert_eq(offer.price, _row("tier_haulbug").price)
	assert_eq(BenchBots.mission_row(_bay, any), offer.row)
	var named := BenchBots.tier_offer(_bay, {"type": "tier", "key": "scoopie"})
	assert_eq(named.row, ["bots", "tier_scoopie"])
	assert_eq(named.price, _row("tier_scoopie").price)


func test_the_real_upgrade_leaves_a_saved_drive_intact_and_counts_toward_the_goal() -> void:
	for extra: Array in [[0, 0], [899, 200], [900, 199]]:
		_wallet(_drive.cubes + extra[0], _drive.parts + extra[1])
		var shown := _card.current()
		assert_eq(_row("tier_scoopie").state, "ready", "manual choice stays open")
		assert_eq(_card.step_target(shown).to, "hex")
		assert_eq(_card.bench_row(), ["bots", ""])
		assert_eq(BenchBots.opening_row(_bay, _menu.objective_row()), ["bots", ""])
		assert_string_contains(shown.desc, tr("Keep the drive fund. Earn a little more for Mk II."))
		assert_true(Homeward.cost_ok(_drive))
	_wallet(_drive.cubes + 900, _drive.parts + 200)
	assert_eq(_card.bench_row(), ["bots", "tier_scoopie"])
	assert_eq(_card.step_target(_card.current()).to, "place")
	var row := _row("tier_scoopie")
	assert_true(row.act.call())
	assert_eq(_bay.tier_of("scoopie"), 1)
	assert_true(Homeward.cost_ok(_drive))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(_drive.cubes), 0.000001)
	assert_eq(GameState.get_currency("parts").to_float(), float(_drive.parts))
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "pct_21")


func test_no_duplicate_reservation_after_the_orbital_drive_was_paid() -> void:
	Homeward.state()["drive"] = 5
	var following: Dictionary = Homeward.next_drive().cost
	_wallet(following.cubes, following.parts)
	assert_eq(_card.step_target(_card.current()).to, "place")
	assert_eq(_menu.objective_row(), ["bots", "tier_scoopie"])


func _after_stack_works() -> void:
	var yard := _bay.world as Yard
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	yard.orbit.sites.purpose = autofree(HubPurpose.new())
	yard.orbit.sites.purpose.site = 0
	for site: int in [9, 7, 8, 2, 4]:
		HubPlan.state(site)["woken"] = true
	_bay.crew.units.append({"type": "scoopie", "role": "clean", "hub": 100})


func test_optional_survey_hires_leave_the_drive_parts_in_the_wallet() -> void:
	_after_stack_works()
	for model: String in ["haulbug", "scoopie"]:
		var parts := float(_drive.parts) + _bay.build_parts(model).to_float()
		_wallet(100000, parts - 1.0)
		assert_true(_bay.can_build(model), "manual hires are still available")
		assert_false(_card._launch_work("pct_17").has("bay"))
		_wallet(100000, parts)
		assert_eq(_card._launch_work("pct_17").get("bay"), "build_" + model)
		assert_eq(_card._launch_work("pct_17").get("upgrade_cost"),
			{"cubes": _bay.build_cost(model).to_float(), "parts": _bay.build_parts(model).to_float()})
		_wallet(float(_drive.cubes) * 0.9, parts)
		assert_eq(_card._launch_work("pct_17").get("cue"), "fund_drive")
		_bay.crew.units.append({"type": model, "role": Fleet.crew_of_type(model), "hub": 100})


func test_optional_haul_upgrade_yields_to_the_last_drive_cubes_or_reserved_parts() -> void:
	_after_stack_works()
	_bay.crew.units.append({"type": "haulbug", "role": "haul", "hub": 100, "tier": 0, "rec": {}, "bot": null})
	GameState.flags.tier_scoopie = 1
	assert_true(_card._fold_front())
	var parts := float(_drive.parts) + float(_row("tier_haulbug").price.parts)
	_wallet(_drive.cubes - 1, _drive.parts)
	var final := _card.current()
	assert_eq(final.id, "pct_21")
	assert_eq(final._launch_work.get("cue"), "fund_drive")
	assert_eq(_card.step_price(final), _drive)
	assert_eq(_card.bench_row(), [])
	assert_eq(_row("tier_haulbug").state, "ready")
	_wallet(_drive.cubes - 1, parts)
	assert_false(_card.current()._launch_work.has("bay"), "even with spare Parts")
	_wallet(100000, parts - 1.0)
	assert_false(_card.current()._launch_work.has("bay"))
	_wallet(100000, parts)
	assert_eq(_card.bench_row(), ["bots", "tier_haulbug"])
	assert_true(_row("tier_haulbug").act.call())
	assert_eq(GameState.get_currency("parts").to_float(), float(_drive.parts))


func test_haul_advice_needs_a_local_driver_and_spare_cash_for_an_effective_level() -> void:
	_bay.crew.units.append({"type": "haulbug", "role": "haul", "hub": 100})
	_wallet(_drive.cubes + 99, _drive.parts)
	assert_eq(BenchBots._haul_upgrade(_bay, 100), "", "preserve the funded drive")
	_wallet(_drive.cubes + 100, _drive.parts)
	assert_eq(BenchBots._haul_upgrade(_bay, 101), "", "another base owns the driver")
	assert_eq(BenchBots._haul_upgrade(_bay, 100), "bot_haulbug_speed")
	assert_true(Homeward.cost_ok(_drive))
	# At this point the motor is capped and the next level adds less
	# than a whole bale. Keep the choice open without recommending it.
	GameState.upgrades = {"bot_haulbug_speed": 9, "bot_haulbug_carry": 5}
	_wallet(_drive.cubes + 10000, _drive.parts)
	assert_eq(_row("bot_haulbug_speed").state, "ready")
	assert_eq(BenchBots._haul_upgrade(_bay, 100), "")
	_bay.crew.units.clear()


func test_survey_card_shows_the_purchase_price_in_play_and_reward_in_goals() -> void:
	_after_stack_works()
	_bay.crew.units.append({"type": "haulbug", "role": "haul", "hub": 100, "tier": 0, "rec": {}, "bot": null})
	GameState.flags.tier_scoopie = 1
	assert_true(_card._fold_front())
	var cost: Dictionary = _row("tier_haulbug").price
	_wallet(100000, float(_drive.parts) + float(cost.parts))
	var task := _card.current()
	assert_eq(task.id, "pct_21")
	assert_eq(task._launch_work.get("upgrade_cost"), cost)
	var panel := PanelHost.new()
	add_child_autofree(panel)
	var card := ObjectiveCard.new()
	panel.add_child(card)
	card.bind(_card)
	for show_goals: bool in [false, true, false]:
		panel.expanded = show_goals
		card._set_texts(task)
		assert_true(card._reward_row.visible)
		assert_eq(card._reward, task.reward if show_goals else cost)
		assert_eq(card._reward_row.get_child(0).text, tr("Reward") if show_goals else tr("Cost"))
		assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)
