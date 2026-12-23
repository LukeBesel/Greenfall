extends GutTest
## [v1guide] Owner playtest 2026-11-08: workbench tiers open the later tabs (#24, #28), upgrade rows
## keep a fixed order (#27), the Baler and the signal tower are findable (#20, #23), and the
## objectives only ask for what the workbench offers.

var _flags: Dictionary
var _stats: Dictionary
var _ups: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_ups = GameState.upgrades.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.currencies["parts"] = BigNum.from_float(0.0)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _ups
	GameState.currencies = _cur


func _ids(rows: Array) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in rows:
		out.append(str(r["id"]))
	return out


func test_fresh_game_is_tier_one_with_only_upgrades_and_build() -> void:
	assert_eq(BenchTiers.tier(), 1)
	assert_true(UpgradesScreen.tab_visible("patch"))
	for tab: String in ["bots", "research", "contracts"]:
		assert_false(UpgradesScreen.tab_visible(tab), "%s is shut on a fresh bench" % tab)


func test_earning_cubes_alone_opens_no_tab() -> void:
	assert_eq(BenchTiers.tier(), 1)  # the save's tier is fixed now
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.0e6).serialize()
	GameState.stats["robots_built"] = 3.0
	GameState.stats["research_done"] = 2.0
	assert_false(BenchTiers.tab_open("bots"), "only the Bot Bay opens robots")
	assert_false(UpgradesScreen.tab_visible("research"), "only a bench tier opens Research")


func test_each_tier_opens_its_tab_in_order() -> void:
	var order: Array[String] = []
	for i: int in range(2, BenchTiers.max_tier() + 1):
		for tab: Variant in BenchTiers.def(i).get("tabs", []):
			order.append(str(tab))
	assert_eq(order, ["bots", "research", "contracts"] as Array[String], "Bots, then Research, then Requests")
	GameState.flags["bench_tier"] = 2
	assert_true(BenchTiers.tab_open("bots"), "the Bot Bay stands: robots can be built")
	assert_false(UpgradesScreen.tab_visible("bots"), "[v10pace] robots are the Bot Bay's own screen, never a workbench tab")
	assert_false(UpgradesScreen.tab_visible("research"))
	GameState.flags["bench_tier"] = 3
	assert_true(UpgradesScreen.tab_visible("research"))


func test_tier_two_waits_for_the_tower_and_a_clean_hex_then_costs() -> void:
	assert_ne(BenchTiers.block_reason(), "", "not before the signal tower")
	GameState.flags["signal_tower"] = 1
	GameState.stats["hexes_cleaned"] = 0.0
	assert_eq(BenchTiers.block_reason(), "Clean 1 hex first.", "not before the first clean hex (singular)")
	GameState.stats["hexes_cleaned"] = 1.0  # [v8fix] item 75: was three (the first robot came too late)
	assert_eq(BenchTiers.block_reason(), "")
	assert_false(BenchTiers.buy(), "can't pay yet")
	var cost: Dictionary = BenchTiers.next_cost()
	for k: String in cost:
		GameState.currencies[k] = BigNum.from_float(float(cost[k]))
	assert_true(BenchTiers.buy())
	assert_eq(BenchTiers.tier(), 2)
	assert_true(Research.has("salvage_logic"), "the Bot Bay brings the robot blueprint: a first robot can be built")
	assert_true(BenchTiers.tab_open("bots") and BotBay.built())


func test_old_saves_keep_the_tabs_they_used() -> void:
	GameState.flags = {"bench_tabs": ["patch", "bots", "research"]}
	assert_eq(BenchTiers.tier(), 3)
	GameState.flags = {}
	GameState.stats = {"robots_built": 2.0}
	assert_eq(BenchTiers.tier(), 2)


func test_upgrade_rows_keep_a_fixed_order_whatever_you_can_pay() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(5.0)
	var poor: Array[String] = _ids(BenchLists.upgrades(null))
	GameState.currencies["cubes"] = BigNum.from_float(5000.0)
	var rich: Array[String] = _ids(BenchLists.upgrades(null))
	assert_eq(poor, rich, "the same rows in the same order, rich or poor")
	var order: Array[String] = BenchLists.bench_order()
	var last: int = -1
	for id: String in poor:
		var i: int = order.find(id)
		if i < 0:
			continue
		assert_gt(i, last, "%s keeps its place" % id)
		last = i


class Yard extends Node:
	var patch: Patch
	var objectives: Objectives
	var fleet: SphereFleet


func test_optional_tools_quote_the_actual_shortfall_without_reserving_money(job: String = use_parameters(["bench2", "robot"])) -> void:
	var yard: Yard = autofree(Yard.new())
	yard.fleet = autofree(SphereFleet.new())
	var ob: Objectives = autofree(Objectives.new())
	yard.objectives = ob
	ob.world = yard
	ob.revealed = true
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	ob.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == job)
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.flags = {"bench_tier": 2 if job == "robot" else 1, "signal_tower": 1}
	GameState.stats["hexes_cleaned"] = 1
	if job == "robot":
		Research.grant("salvage_logic")
	GameState.upgrades[Pace.UP_BALER] = 1
	GameState.currencies["parts"] = BigNum.from_float(68)
	var bill := ob.step_price()
	var speed := Economy.upgrade_cost("scoop_speed").to_float()
	var safe := float(bill.cubes) + speed
	var row := func(id: String) -> Dictionary:
		var rows := BenchLists.upgrades(yard)
		return rows[_ids(rows).find(id)]
	var original: String = BenchLists._upgrade_item("scoop_speed", "lumi").desc
	GameState.currencies["cubes"] = BigNum.from_float(safe)
	assert_eq(row.call("scoop_speed").desc, original, "enough for both")
	GameState.currencies["cubes"] = BigNum.from_float(safe - 4.821)
	var offer: Dictionary = row.call("scoop_speed")
	assert_string_contains(offer.desc, Currencies.local_amount(5))
	assert_string_contains(offer.desc, "Scoopie" if job == "robot" else "Bot Bay")
	assert_eq(row.call("carry_stack").desc, BenchLists._upgrade_item("carry_stack", "lumi").desc, "the cheaper tool is safe")
	assert_true(offer.act.call(), "the player can choose the upgrade")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(bill.cubes) - 4.821, 0.001)
	assert_eq(ob.current().get("_bay_action"), "save")
	assert_eq(row.call("scoop_speed").desc, original, "no more warnings while already saving")
	PlanetCfg.current = planet


func test_chest_size_keeps_the_same_load_on_both_sides_of_the_purchase() -> void:
	var yard: Yard = autofree(Yard.new())
	yard.patch = autofree(Patch.new())
	var before := yard.patch.capacity()
	var chest := yard.patch.compartment
	var offer := func() -> Dictionary:
		var rows := BenchLists.upgrades(yard)
		return rows[_ids(rows).find("compartment_size")]
	var preview := func() -> Array: return ListDetail.squeeze_table(offer.call().table)
	var after := Economy.stat_with_upgrade_level("compartment_size", 1)
	assert_eq(preview.call()[1], Hotbar.chest_text(0, before))
	chest.fill = before - 1.0
	chest.pending = 1.0
	assert_eq(preview.call()[1], Hotbar.chest_text(before, before))
	assert_eq(preview.call()[2], Hotbar.chest_text(before, after))
	GameState.currencies.cubes = Economy.upgrade_cost("compartment_size")
	assert_true(offer.call().act.call())
	assert_eq(preview.call()[1], Hotbar.chest_text(before, yard.patch.capacity()))
	assert_eq(chest.reserved_fill(), before)
	GameState.upgrades.compartment_size = Economy.upgrade_max("compartment_size")
	assert_eq(preview.call()[2], "", "no imaginary next capacity at maximum")


func test_chest_size_describes_the_current_way_to_unload() -> void:
	var card := UpgradeCard.new("compartment_size")
	add_child_autofree(card)
	assert_true(Pace.dump_allowed())
	assert_string_contains(card._desc.text, "bin")
	assert_eq(BenchLists._upgrade_item("compartment_size", "lumi").desc, card._desc.text)
	GameState.upgrades[Pace.UP_BALER] = 1
	card.refresh()
	assert_false(Pace.dump_allowed())
	assert_string_contains(card._desc.text, "press bales")
	assert_eq(BenchLists._upgrade_item("compartment_size", "lumi").desc, card._desc.text)


func test_scoop_size_previews_the_next_lock_count_and_stops_at_the_maximum() -> void:
	var card := UpgradeCard.new(Pace.UP_SCOOP_SIZE)
	add_child_autofree(card)
	var maximum := Economy.upgrade_max(Pace.UP_SCOOP_SIZE)
	for level: int in maximum + 1:
		GameState.upgrades[Pace.UP_SCOOP_SIZE] = level
		card.refresh()
		var row := BenchLists._upgrade_item(Pace.UP_SCOOP_SIZE, "lumi")
		var locks := roundi(Economy.stat_with_upgrade_level(Pace.UP_SCOOP_SIZE, mini(level + 1, maximum)))
		assert_string_contains(row.desc, "%d grabs" % locks)
		assert_eq(card._desc.text, row.desc)


func test_the_baler_is_listed_from_the_start() -> void:
	var ids: Array[String] = _ids(BenchLists.upgrades(null))
	assert_true("baler" in ids, "the Baler the objective asks to save for is on the bench")
	assert_lt(ids.find("compartment_size"), ids.find("baler"))
	assert_lt(ids.find("multi_lock"), ids.find("baler"))


func test_buying_keeps_the_row_in_place() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(5000.0)
	var before: Array[String] = _ids(BenchLists.upgrades(null))
	Economy.buy_upgrade("baler", 1)
	var after: Array[String] = _ids(BenchLists.upgrades(null))
	assert_eq(after.find("baler"), before.find("baler"), "a maxed upgrade stays where it was (DONE)")


func test_objective_upgrades_and_builds_are_ones_the_bench_has() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/objectives.json"))
	var ids: Array = (cfg["objectives"] as Array).map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_lt(ids.find("bench2"), ids.find("robot"), "the Bot Bay comes before the first robot")
	assert_lt(ids.find("tower"), ids.find("bench2"))
	for d: Dictionary in cfg["objectives"]:
		if str(d.get("type", "")) == "upgrade":
			assert_true(Economy.upgrade_defs.has(str(d["key"])), "%s names a real upgrade" % d["id"])
			assert_eq(Economy.lock_reason(str(d["key"])), "", "%s is never locked" % d["id"])
	var base: Array = BenchLists.upgrades(null).filter(func(r: Dictionary) -> bool: return r["cat"] == "base")
	assert_true(_ids(base).has("bot_bay"), "the Bot Bay is a row under Base")


func test_bench_objective_reads_the_tier() -> void:
	var o := Objectives.new()
	assert_eq(o.value_of({"type": "bench", "target": 2}), 1.0)
	GameState.flags["bench_tier"] = 2
	assert_eq(o.value_of({"type": "bench", "target": 2}), 2.0)
	o.free()


func test_bay_shows_the_first_robot_kit_separately_from_its_purchase_price() -> void:
	GameState.flags["signal_tower"] = 1
	GameState.stats["hexes_cleaned"] = 1.0
	var panel := ListDetail.new()
	panel.provider = func() -> Array: return BenchLists.upgrades(null)
	panel.categories = BenchLists.UPGRADE_CATS
	panel.size = Vector2(940, 520)
	add_child_autofree(panel)
	panel.refresh(true)
	assert_true(panel.select_id("bot_bay"))
	await get_tree().process_frame
	assert_eq(panel._d_table.get_child_count(), 2)
	var kit := panel._d_table.get_child(1) as HBoxContainer
	assert_not_null(kit)
	if not kit:
		return
	assert_eq(kit.accessibility_name, L10nFmt.rewards(BenchTiers.def(2).grants))
	assert_eq(kit.get_child_count(), 4)
	assert_eq(kit.get_child(0).currency, "cubes")
	assert_eq(kit.get_child(1).text, "+150")
	assert_eq(kit.get_child(2).currency, "parts")
	assert_eq(kit.get_child(3).text, "+55")
	assert_lt(kit.get_combined_minimum_size().x, 180.0)
	assert_true(panel._d_cost.visible)
	assert_eq(panel._d_cost.get_child(1).text, "180")
	assert_eq(panel._d_cost.get_child(4).text, "35")


func _price_pointer(at: Vector2, down: bool, motion: bool = false) -> void:
	var event: InputEventMouse
	if motion:
		var move := InputEventMouseMotion.new()
		move.relative = at - get_viewport().get_mouse_position()
		event = move
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		event = click
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(event, true)
	await wait_process_frames(2)


func test_dragging_off_chest_price_cancels_then_a_tap_buys_once() -> void:
	var mode := Input.mouse_mode
	var pad := Settings.last_input_pad
	var pointer := UIFeel.pointer_mode()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var cash := 1000.0
	var price := Economy.upgrade_cost("compartment_size").to_float()
	GameState.currencies.cubes = BigNum.from_float(cash)
	var layer := CanvasLayer.new()
	layer.layer = 129  # Above GUT's output so the real price tag receives the drag.
	add_child_autofree(layer)
	var panel := ListDetail.new()
	panel.modules = true
	panel.provider = func() -> Array: return BenchLists.upgrades(null)
	panel.categories = BenchLists.UPGRADE_CATS
	panel.size = Vector2(940, 520)
	layer.add_child(panel)
	assert_true(panel.select_id("compartment_size"))
	await wait_process_frames(5)
	var row: Button = panel._rows.compartment_size
	var tag := (row.get_meta("parts") as Array)[3] as Control
	var inside := tag.get_global_transform_with_canvas() * (tag.size * 0.5)
	var outside := tag.get_global_transform_with_canvas() * Vector2(-30.0, tag.size.y * 0.5)
	await _price_pointer(inside, false, true)
	var hovered := get_viewport().gui_get_hovered_control()
	assert_true(hovered == tag or (hovered != null and tag.is_ancestor_of(hovered)))
	await _price_pointer(inside, true)
	await _price_pointer(outside, true, true)
	await _price_pointer(outside, false)
	assert_eq(GameState.level_of("compartment_size"), 0, "dragging away cancels")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cash, 0.001)
	await _price_pointer(inside, false, true)
	await _price_pointer(inside, true)
	await _price_pointer(inside, false)
	assert_eq(GameState.level_of("compartment_size"), 1, "the next tap still works")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cash - price, 0.001)
	Input.mouse_mode = mode
	Settings.last_input_pad = pad
	if UIFeel.get_feel():
		UIFeel.get_feel().pointer = pointer


func test_old_detector_levels_stay_saved_without_offering_another_purchase() -> void:
	GameState.currencies.cubes = BigNum.from_float(10000.0)
	for id in ["detector_range", "signal_finder"]:
		GameState.upgrades[id] = 1
		assert_false(id in BenchLists.bench_order())
		assert_eq(Economy.buy_upgrade(id), 0)
		assert_eq(GameState.level_of(id), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 10000.0)
