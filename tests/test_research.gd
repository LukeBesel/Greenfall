extends GutTest

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _ups: Dictionary
var _income: Array[Vector2]


class FakeGarden extends Node:
	var species: Array = []


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_ups = GameState.upgrades.duplicate()
	_income = GameState._income_log
	GameState._income_log = []
	GameState.flags = {}
	GameState.currencies = {}
	GameState.upgrades = {}
	Research.now_override = 1000.0


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _ups
	GameState._income_log = _income
	Research.now_override = -1.0


## [money] Research costs cubes now (10 per old Data unit, Research.note_cubes()); the tests keep
## counting in the old units so the tree's numbers read the same.
func _give(n: float) -> void:
	GameState.add_currency(Research.CURRENCY, BigNum.from_float(n * Research.note_cubes()))


func _data() -> float:
	return GameState.get_currency(Research.CURRENCY).to_float() / Research.note_cubes()


func test_tree_data_is_consistent() -> void:
	var ids: Array[String] = Research.ids()
	assert_between(ids.size(), 28, 40, "about 30 nodes plus the frontier tiers")  # [biomes] tiers 6-7
	assert_eq(Research.branches().size(), 5)
	for id: String in ["conveyor", "auto_baler", "recycler", "rocket_cargo"]:
		assert_true(Research.exists(id), "logistics node %s" % id)
	for id: String in ids:
		var d: Dictionary = Research.def(id)
		# [biomes] frontier tiers (6-7) are the late-game long tail: up to 15 min.
		var max_s: float = 300.0 if int(d["tier"]) < 6 else 900.0
		assert_between(float(d["time_s"]), 30.0, max_s, "%s takes 30 s - %d min" % [id, int(max_s / 60.0)])
		for r: String in Research.requires(id):
			assert_true(Research.exists(r), "%s requires known %s" % [id, r])
			assert_lt(int(Research.def(r)["tier"]), int(d["tier"]), "%s requires an earlier tier" % id)


func test_optional_studies_count_toward_milestones_and_keep_their_prerequisites() -> void:
	for id: String in ["dune_charts", "thermal_lance", "heat_pumps", "dune_fences", "cold_hardy_seeds", "ark_beacon"]:
		assert_eq(Research.effect_lines(id), [tr("Counts as one research project")] as Array[String])
		assert_string_contains(str(Research.def(id).desc), "Optional study")
	GameState.stats = {"research_done": 9}
	Research.grant("evergreens")
	assert_eq(Research.finished_count(), 9, "a grant gives no project credit")
	assert_eq(Research.status("cold_hardy_seeds"), "locked")
	var cost := Research.cost("dune_fences")
	GameState.add_currency(Research.CURRENCY, cost)
	assert_true(Research.start("dune_fences"))
	assert_eq(_data(), 0.0)
	assert_eq(Research.finished_count(), 9)
	assert_eq(Research.update(Research.now() + Research.duration("dune_fences") + 1.0), ["dune_fences"] as Array[String])
	assert_eq(Research.finished_count(), 10)
	assert_eq(Research.status("cold_hardy_seeds"), "available")
	assert_true(Research.update(5000.0).is_empty())
	assert_eq(Research.finished_count(), 10)


func test_pump_works_keeps_both_skimmer_bonuses() -> void:
	var speed := Economy.robot_stat("skimmer", "speed")
	var rate := CrewRate.unit_rate("skimmer", 0)
	Research.grant("pump_works")
	assert_almost_eq(Economy.robot_stat("skimmer", "speed"), speed * 1.2, 0.00001)
	assert_almost_eq(CrewRate.unit_rate("skimmer", 0), rate * 1.2, 0.00001)
	assert_false(tr("Counts as one research project") in Research.effect_lines("pump_works"))


func test_arrival_plans_count_on_the_tree_but_not_for_the_paid_project_award() -> void:
	var expected_left := [37, 24, 24, 19, 14]
	for k: int in Homeward.planets().size():
		GameState.flags = {}
		GameState.stats = {}
		if k == 0:
			Research.grant("salvage_logic")
			Research.grant("wild_mint")
		else:
			Homeward.apply_kit({"research_tier": Homeward.arrival_kit(k).research_tier})
		for id: String in Research.story_ids():
			Research.unlock_story(id)
		var count := Research.shown_counts()
		assert_eq(count.y - count.x, expected_left[k], Homeward.planet_name(k))
		var listed := BenchLists.study_counts()
		assert_string_ends_with(BenchLists.research_counter(), "%d / %d" % [listed.x, listed.y])
		for id: String in BenchLists.studies():
			assert_false(bool(Research.def(id).get("study_only", false)), id + " changes nothing, so it is not offered")
		assert_eq(Research.finished_count(), 0)
		assert_false(Achievements.met(Achievements.def("research_all")))
	for id: String in Research.ids():
		Research.grant(id)
	var total := Research.shown_ids().size()
	assert_string_ends_with(BenchLists.research_counter(), "%d / %d" % [total, total])
	assert_eq(Research.finished_count(), 0)


func test_verdance_can_earn_thirty_projects_without_optional_studies_or_later_tools() -> void:
	var prior_world := GameState.world
	GameState.world = {"hub_level": 5}
	GameState.stats = {}
	Research.grant("salvage_logic")
	Research.grant("wild_mint")
	var target := Achievements.def("research_all")
	var projects: Array[String] = []
	var budget := 0.0
	for id: String in Research.ids():
		var d := Research.def(id)
		if Research.has(id) or d.has("requires_tech") or d.get("study_only", false):
			continue
		projects.append(id)
		budget += float(d.cost)
	projects.sort_custom(func(a: String, b: String) -> bool: return Research.def(a).tier < Research.def(b).tier)
	GameState.currencies[Research.CURRENCY] = BigNum.from_float(budget)
	for id: String in projects:
		assert_false(Achievements.met(target))
		assert_true(Research.start(id), id)
		Research.now_override += Research.duration(id) + 1.0
		assert_eq(Research.update(Research.now()), [id] as Array[String])
	GameState.world = prior_world
	assert_eq(Research.finished_count(), 30)
	assert_true(Achievements.met(target))
	assert_almost_eq(_data(), 0.0, 0.0001)


func test_start_needs_data_and_prereqs() -> void:
	assert_false(Research.can_start("scoop_beam"), "no cubes yet")
	assert_eq(Research.reason("scoop_beam"), "Not enough cubes")
	_give(1000)
	assert_eq(Research.status("wide_beam"), "locked")
	assert_false(Research.start("bigger_hopper"), "prereq missing")
	assert_true(Research.start("scoop_beam"))
	assert_almost_eq(_data(), 1000.0 - 25.0, 0.01)
	assert_eq(Research.status("scoop_beam"), "active")
	# A node whose prereq is running can be queued behind it.
	assert_eq(Research.status("wide_beam"), "available")
	assert_true(Research.start("wide_beam"))
	assert_eq(Research.status("wide_beam"), "queued")


func test_research_takes_real_time() -> void:
	_give(100)
	Research.start("scoop_beam", 1000.0)
	assert_almost_eq(Research.progress("scoop_beam", 1015.0), 0.5, 0.001)
	assert_almost_eq(Research.remaining(1015.0), 15.0, 0.001)
	assert_true(Research.update(1029.0).is_empty())
	assert_false(Research.has("scoop_beam"))
	var done: Array[String] = Research.update(1031.0)
	assert_eq(done, ["scoop_beam"] as Array[String])
	assert_true(Research.has("scoop_beam"))
	assert_eq(Research.status("scoop_beam"), "researched")
	assert_eq(Research.active_id(), "")


func test_queue_chains_through_a_long_step_of_the_clock() -> void:
	_give(1000)
	Research.start("scoop_beam", 1000.0)
	Research.start("wide_beam", 1000.0)
	Research.start("soil_survey", 1000.0)
	# An hour of play later: all three finish in order, back to back.
	var done: Array[String] = Research.update(1000.0 + 3600.0)
	assert_eq(done, ["scoop_beam", "wide_beam", "soil_survey"] as Array[String])
	assert_true(Research.queue().is_empty())
	# Partial: the second one starts exactly when the first ended.
	GameState.flags = {}
	_give(1000)
	Research.start("scoop_beam", 0.0)
	Research.start("wide_beam", 0.0)
	Research.update(40.0)
	assert_eq(Research.active_id(), "wide_beam")
	assert_almost_eq(float(Research.active()["start"]), 30.0, 0.001)
	assert_almost_eq(Research.progress("wide_beam", 60.0), 0.5, 0.001)


func test_queue_limit() -> void:
	_give(10000)
	for id: String in ["scoop_beam", "field_notebook", "soil_survey", "water_testing"]:  # [pace] salvage_logic waits for base 2
		assert_true(Research.start(id), id)
	assert_eq(Research.queue().size(), Research.max_queue())
	assert_false(Research.start("hardy_weeds"))
	assert_eq(Research.reason("hardy_weeds"), "Queue is full")


func test_workbench_marks_prepaid_projects_and_refunds_only_cancelled_work() -> void:
	_give(185)  # 250 + 600 + 1,000 cubes
	for id: String in ["scoop_beam", "wide_beam", "bigger_hopper"]:
		assert_true(Research.start(id))
	assert_almost_eq(GameState.get_currency(Research.CURRENCY).to_float(), 0.0, 0.001)
	var panel := ListDetail.new()
	panel.categories = BenchLists.research_cats()
	panel.provider = BenchLists.research
	add_child_autofree(panel)
	var tags := {"scoop_beam": Research.time_text(Research.remaining()),
		"wide_beam": tr("Queued #%d") % 1, "bigger_hopper": tr("Queued #%d") % 2}
	for id: String in tags:
		assert_true(panel.select_id(id))
		var tag: HBoxContainer = panel._rows[id].get_meta("parts")[4]
		assert_eq(tag.get_child(0).text, tags[id])
		assert_eq(panel._d_btn.text, tr("Cancel (refund)"))
		assert_false(panel._d_req.visible)
		assert_false(panel._d_cost.visible)
	var timer: PanelContainer = panel._rows.scoop_beam.get_meta("parts")[3]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	await wait_process_frames(3)
	click.position = timer.size * 0.5
	for down: bool in [true, false]:
		click.pressed = down
		timer.gui_input.emit(click)
	assert_eq(panel._sel, "scoop_beam")
	assert_eq(Research.active_id(), "scoop_beam", "inspecting a timer cannot undo the queue")
	assert_string_contains(timer.tooltip_text, Currencies.exact_text(1850))
	assert_string_contains(timer.tooltip_text, tr(Research.def("wide_beam").name))
	var amount := panel._d_table.get_child(1) as HBoxContainer
	assert_not_null(amount)
	if amount:
		assert_true(amount.get_child(0) is CurrencyIcon)
		assert_eq(amount.get_child(1).text, "+" + Currencies.exact_text(1850))
	assert_true(panel.select_id("bigger_hopper"))
	panel._d_btn.pressed.emit()
	assert_almost_eq(GameState.get_currency(Research.CURRENCY).to_float(), 1000.0, 0.001)
	assert_eq(panel._d_btn.text, tr("Queue"))
	assert_true(panel._d_cost.visible)
	assert_true(panel.select_id("scoop_beam"))
	timer = panel._rows.scoop_beam.get_meta("parts")[3]
	assert_string_contains(timer.tooltip_text, Currencies.cost_text({"cubes": 850}, 1.0, true))
	assert_false(timer.tooltip_text.contains(tr(Research.def("bigger_hopper").name)))
	panel._d_btn.pressed.emit()
	assert_true(Research.queue().is_empty())
	assert_almost_eq(GameState.get_currency(Research.CURRENCY).to_float(), 1850.0, 0.001, "both beams refunded")
	assert_eq(panel._d_btn.text, tr("Research"))
	await get_tree().process_frame  # release the replaced rows


func test_auto_bale_cancellation_preview_preserves_the_independent_conveyor() -> void:
	assert_true(Research.cancellation_plan("scoop_beam").is_empty())
	assert_false(GameState.flags.has("research"))
	GameState.flags.research = {"done": ["salvage_logic", "field_notebook"],
		"active": {"id": "scoop_beam", "start": 990.0, "dur": 27.0},
		"queue": ["wide_beam", "conveyor", "auto_baler"]}
	var before: Dictionary = GameState.flags.research.duplicate(true)
	watch_signals(EventBus)
	var plan := Research.cancellation_plan("scoop_beam")
	assert_eq(plan.ids, ["scoop_beam", "wide_beam", "auto_baler"] as Array[String])
	assert_eq(plan.refund, 5350)
	assert_true(Research.cancellation_plan("field_notebook").is_empty())
	assert_true(Research.cancellation_plan("").is_empty())
	assert_eq(GameState.flags.research, before)
	assert_signal_not_emitted(EventBus, "currency_changed")
	assert_true(Research.cancel("scoop_beam"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(plan.refund), 0.001)
	assert_eq(Research.active_id(), "conveyor")
	assert_true(Research.queue().is_empty())
	assert_eq(Research.cancellation_plan("conveyor").refund, 3000)
	assert_true(Research.cancellation_plan("auto_baler").is_empty())
	assert_false(Research.cancel("auto_baler"))
	assert_signal_emit_count(EventBus, "currency_changed", 3)


func test_queued_cancellation_preview_keeps_the_active_timer_and_unrelated_order() -> void:
	_give(210)
	for id: String in ["scoop_beam", "wide_beam", "bigger_hopper", "field_notebook"]:
		assert_true(Research.start(id))
	var timer := Research.active().duplicate()
	var plan := Research.cancellation_plan("wide_beam")
	assert_eq(plan.ids, ["wide_beam", "bigger_hopper"] as Array[String])
	assert_eq(plan.refund, 1600)
	assert_eq(Research.cancellation_plan("scoop_beam").refund, 1850)
	assert_eq(Research.queue().size(), 3)
	assert_true(Research.cancel("wide_beam"))
	assert_eq(Research.active(), timer)
	assert_eq(Research.queue(), ["field_notebook"])
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(plan.refund), 0.001)
	assert_eq(Research.cancellation_plan("field_notebook").refund, 250)


func test_cancel_refunds_and_cascades() -> void:
	_give(1000)
	var earned: Array = GameState.stats.cubes_earned_total.duplicate()
	var income := GameState._income_log.duplicate()
	Research.start("scoop_beam")
	Research.start("wide_beam")
	Research.start("soil_survey")
	assert_almost_eq(_data(), 1000.0 - 25 - 60 - 25, 0.01)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	watch_signals(EventBus)
	assert_true(Research.cancel("scoop_beam"))
	# wide_beam depended on it: dropped and refunded; soil_survey moves up and starts.
	assert_almost_eq(_data(), 1000.0 - 25, 0.01)
	assert_eq(Research.active_id(), "soil_survey")
	assert_true(Research.queue().is_empty())
	assert_false(Research.cancel("scoop_beam"), "nothing to cancel")
	assert_signal_emit_count(EventBus, "currency_changed", 2, "both refunds refresh the wallet")
	assert_eq(GameState.stats.cubes_earned_total, earned, "a refund is not income for goals or achievements")
	assert_eq(GameState._income_log, income, "the HUD rate still reflects earned income")


func test_queue_missing_a_prerequisite_returns_its_payment_without_an_income_spike() -> void:
	_give(100)
	var income := GameState._income_log.duplicate()
	var earned: Array = GameState.stats.cubes_earned_total.duplicate()
	assert_true(Research.start("scoop_beam"))
	assert_true(Research.start("wide_beam"))
	Research.state()["active"] = {}  # old slot with only the dependent paid queue remaining
	Research.update()
	assert_true(Research.queue().is_empty())
	assert_almost_eq(_data(), 75.0, 0.001)
	assert_eq(GameState.stats.cubes_earned_total, earned)
	assert_eq(GameState._income_log, income)


func test_older_save_with_both_gift_and_paid_timer_returns_only_one_fee() -> void:
	GameState.flags.research = {"done": ["wild_mint"],
		"active": {"id": "wild_mint", "start": 966.0, "dur": 90.0}, "queue": ["pollinator_survey"]}
	for i: int in 2:
		var n := Research.new()
		add_child(n)
		assert_eq(Research.active_id(), "pollinator_survey")
		assert_eq(GameState.get_currency("cubes").to_float(), Research.cost("wild_mint").to_float())
		assert_true(GameState._income_log.is_empty())
		n.free()
		GameState.flags = GameState.flags.duplicate(true)


func test_effects_apply_through_economy_stat() -> void:
	var cap0: float = Economy.stat("capacity")
	var reach0: float = Economy.stat("scoop_reach")
	Research.grant("bigger_hopper")
	Research.grant("scoop_beam")
	assert_almost_eq(Economy.stat("capacity"), cap0 * 1.2, 0.001)
	assert_almost_eq(Economy.stat("scoop_reach"), reach0 + 0.5, 0.001)
	var rows: Array[Dictionary] = Economy.stat_breakdown("capacity")
	assert_true(str(rows[rows.size() - 1]["source"]).begins_with("Research"))
	# Robot stats too.
	var sp0: float = Economy.robot_stat("haulbug", "speed")
	Research.grant("haul_routes")
	assert_almost_eq(Economy.robot_stat("haulbug", "speed"), sp0 * 1.2, 0.001)
	assert_false(Research.effect_lines("bigger_hopper").is_empty())


func test_research_speed_shortens_time() -> void:
	var d0: float = Research.duration("wide_beam")
	Research.grant("field_notebook")
	assert_almost_eq(Research.duration("wide_beam"), d0 / 1.1, 0.01)


func test_robot_types_gated() -> void:
	assert_false(Research.robot_unlocked("scoopie"), "[pace] helpers wait for Salvage Logic (base 2)")
	assert_false(Research.robot_unlocked("haulbug"))
	Research.grant("salvage_logic")
	assert_true(Research.robot_unlocked("scoopie"))
	assert_false(Research.robot_unlocked("haulbug"), "[v4bots] the Scoopie comes alone (owner item 46)")
	assert_false(Research.robot_unlocked("skimmer"), "[v4bots] and the water bot later still (item 44)")
	Research.unlock_story("haul_rig")
	assert_true(Research.robot_unlocked("haulbug"))
	assert_false(Research.robot_unlocked("multibot"))
	Research.grant("multibot_blueprint")
	assert_true(Research.robot_unlocked("multibot"))


func test_plant_species_gated() -> void:
	var g := FakeGarden.new()
	add_child_autofree(g)
	g.species = (Economy.read_json("res://data/plants.json")["species"] as Array).duplicate(true)
	Research.apply_garden(g)
	var by_id: Dictionary = {}
	for sp: Dictionary in g.species:
		by_id[sp["id"]] = sp
	assert_gt(float(by_id["grass"]["weight"]), 0.0)
	assert_eq(float(by_id["nettle"]["weight"]), 0.0, "locked species never picked")
	assert_eq(float(by_id["pine"]["weight"]), 0.0)
	Research.grant("hardy_weeds")
	Research.apply_garden(g)
	assert_gt(float(by_id["nettle"]["weight"]), 0.0)
	assert_eq(float(by_id["pine"]["weight"]), 0.0)


func test_data_award_and_bonus() -> void:
	GameState.flags["hint_data"] = true
	assert_almost_eq(Research.award_data(10.0), 10.0, 0.001)
	Research.grant("soil_survey")
	assert_almost_eq(Research.award_data(10.0), 11.5, 0.001)
	assert_almost_eq(_data(), 21.5, 0.001)
	assert_almost_eq(float(GameState.stats["data_earned"]), float(_stats.get("data_earned", 0.0)) + 21.5, 0.001)


func test_live_node_awards_data_from_events() -> void:
	GameState.flags["hint_data"] = true
	var n := Research.new()
	add_child_autofree(n)
	EventBus.hex_cleaned.emit(0, Vector3.ZERO, BigNum.zero())
	EventBus.hex_restored.emit(0)
	assert_almost_eq(_data(), Research.reward("hex_cleaned") + Research.reward("hex_restored"), 0.001)
	GameState.inc_stat("shards_found")
	n._process(1.0)
	assert_almost_eq(_data(), Research.reward("hex_cleaned") + Research.reward("hex_restored") + Research.reward("shard_read"), 0.001)


## Owner item 110: pausing pays nothing. The node runs while paused (the workbench pauses the
## game), so it once paid a robot's bale made just before a pause during the pause; the notes now
## wait until the game goes on.
func test_notes_wait_while_paused() -> void:
	GameState.flags["hint_data"] = true
	var n := Research.new()
	add_child_autofree(n)
	GameState.inc_stat("robot_bales")
	get_tree().paused = true
	n._process(1.0)
	var while_paused: float = _data()
	get_tree().paused = false
	assert_almost_eq(while_paused, 0.0, 0.001, "nothing is paid while the game is paused")
	n._process(1.0)
	assert_almost_eq(_data(), Research.reward("robot_bale"), 0.001, "the bale's notes are paid once the game goes on")


func test_notes_after_paused_saves_only_pay_work_since_the_last_tick() -> void:
	# The old slot predates pending notes. No retroactive pay on Continue.
	GameState.stats = {"robot_bales": 74, "shards_found": 2}
	var n := Research.new()
	add_child(n)
	n._process(1.0)
	assert_eq(_data(), 0.0)
	GameState.inc_stat("robot_bales", 2.0)
	GameState.inc_stat("shards_found")
	get_tree().paused = true
	for i: int in 2:
		n._process(1.0)
		get_tree().call_group("persist", "persist_save")
		n.free()
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		# A shard already read elsewhere is included in this world's
		# restored collection. It is not a second local discovery.
		GameState.stats.shards_found += 1
		n = Research.new()
		add_child(n)
	assert_eq(_data(), 0.0)
	get_tree().paused = false
	n._process(1.0)
	var expected := 2.0 * Research.reward("robot_bale") + Research.reward("shard_read")
	assert_almost_eq(_data(), expected, 0.001)
	get_tree().call_group("persist", "persist_save")
	n.free()
	n = Research.new()
	add_child_autofree(n)
	n._process(1.0)
	assert_almost_eq(_data(), expected, 0.001, "the paid counts are no longer pending")


func test_saving_at_the_desk_cannot_spend_the_same_bale_twice() -> void:
	var n := Research.new()
	add_child(n)
	var fee := Research.cost("scoop_beam").to_float()
	var award := Research.reward("robot_bale") * Research.note_cubes()
	GameState.add_currency("cubes", BigNum.from_float(fee - award))
	GameState.inc_stat("robot_bales")
	get_tree().paused = true
	get_tree().call_group("persist", "persist_save")
	assert_false(Research.start("scoop_beam"), "the pending note is not spendable during pause")
	n.free()
	GameState.flags = GameState.flags.duplicate(true)
	n = Research.new()
	add_child(n)
	get_tree().paused = false
	n._process(1.0)
	assert_true(Research.start("scoop_beam"))
	get_tree().call_group("persist", "persist_save")
	n.free()
	n = Research.new()
	add_child_autofree(n)
	n._process(1.0)
	assert_eq(_data(), 0.0)
	assert_eq(Research.active_id(), "scoop_beam")


func test_state_survives_save_round_trip() -> void:
	_give(1000)
	Research.start("scoop_beam", 1000.0)
	Research.start("wide_beam", 1000.0)
	Research.grant("water_testing")
	var backup: Dictionary = {"world": GameState.world, "districts": GameState.districts, "parts": GameState.parts, "planet": GameState.planet_state, "hub": GameState.current_hub}
	var d: Dictionary = GameState.to_dict()
	GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	GameState.world = backup["world"]
	GameState.districts = backup["districts"]
	GameState.parts = backup["parts"]
	GameState.planet_state = backup["planet"]
	GameState.current_hub = backup["hub"]
	assert_true(Research.has("water_testing"))
	assert_eq(Research.active_id(), "scoop_beam")
	assert_eq(Research.queue(), ["wide_beam"])
	Research.update(1000.0 + 500.0)
	assert_true(Research.has("wide_beam"))
