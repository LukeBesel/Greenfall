extends GutTest
## [pace] The slow start (core/pace.gd): Lift Strength size classes, the Baler unlock, emptying the
## chest loose before the Baler, the tamed early economy, flag-gated events and old-save grants.

var _ups: Dictionary
var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_ups = GameState.upgrades.duplicate()
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero(), "seeds": BigNum.zero()}


func after_each() -> void:
	GameState.upgrades = _ups
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats


func test_size_classes_match_world2_thresholds() -> void:
	assert_eq(Pace.size_class(0.3), Pace.SIZE_SMALL)
	assert_eq(Pace.size_class(1.6), Pace.SIZE_MEDIUM)
	assert_eq(Pace.size_class(2.5), Pace.SIZE_LARGE)
	assert_eq(Pace.size_class(3.5), Pace.SIZE_LARGE)


func test_lift_strength_steps_small_medium_large() -> void:
	assert_eq(Pace.lift_class(), Pace.SIZE_SMALL, "a fresh Lumi lifts small junk only")
	GameState.upgrades[Pace.UP_LIFT] = 1
	assert_eq(Pace.lift_class(), Pace.SIZE_MEDIUM)
	GameState.upgrades[Pace.UP_LIFT] = 2
	assert_eq(Pace.lift_class(), Pace.SIZE_LARGE)
	assert_eq(Economy.upgrade_max(Pace.UP_LIFT), 2)


func test_baler_is_an_upgrade() -> void:
	assert_false(Pace.baler_unlocked(), "no bale press at the start")
	assert_true(Pace.dump_allowed(), "the chest can be emptied loose instead")
	GameState.add_currency("cubes", Economy.upgrade_cost(Pace.UP_BALER))
	assert_eq(Economy.buy_upgrade(Pace.UP_BALER), 1)
	assert_true(Pace.baler_unlocked())
	assert_true(bool(GameState.flags.get("has_baler", false)), "sync_flags mirrors it for events/requests")
	assert_false(Pace.dump_allowed(), "after the Baler, junk goes into bales")


func test_perfect_bonus_compares_the_same_mixed_load_at_the_starting_scale() -> void:
	var saved_world := GameState.world
	GameState.world = {}
	var depot := autofree(Depot.new()) as Depot
	var contents := {"metal": 8.0, "plastic": 8.0}
	GameState.upgrades = {"compartment_size": 1}
	var loose := Pace.dump_value(contents)  # already includes local trade
	GameState.upgrades[Pace.UP_BALER] = 1
	var perfect := Economy.evaluate_cube(contents, Economy.stat("capacity"))
	GameState.upgrades.compartment_size = 2
	var ordinary := Economy.evaluate_cube(contents, Economy.stat("capacity"))
	var payout: float = perfect.value.to_float() * depot.sell_factor()
	var regular: float = ordinary.value.to_float() * depot.sell_factor()
	assert_true(perfect.perfect)
	assert_false(ordinary.perfect)
	assert_almost_eq(payout, regular * 1.5 / Economy.loose_mult, 0.0001, "the check adds to a regular bale")
	assert_almost_eq(regular, loose, 0.0001, "a regular bale makes what the loose load did")
	assert_gt(payout, loose)
	assert_gt(Currencies.have_units(payout), Currencies.have_units(regular))
	GameState.world = saved_world


func _sell_loose() -> float:
	var paid: float = Pace.dump_value({"paper": 2.0})
	GameState.add_currency("cubes", BigNum.from_float(paid))
	return Pace._finish_dump(paid)


func test_first_dump_covers_only_the_guided_chest_shortfall() -> void:
	GameState.flags = {"tutorial_step": 2}
	GameState.stats = {}
	GameState.add_currency("cubes", BigNum.from_float(6.25))
	var price: BigNum = Economy.upgrade_cost("compartment_size")
	assert_almost_eq(_sell_loose(), price.to_float() - 6.25, 0.0001)
	assert_true(GameState.can_afford("cubes", price))
	assert_eq(GameState.stats["junk_dumps"], 1.0)
	assert_true(GameState.spend("cubes", price))
	var saved: Dictionary = GameState.to_dict()
	GameState.stats = saved["stats"]
	assert_almost_eq(_sell_loose(), Pace.dump_value({"paper": 2.0}), 0.0001)
	assert_false(GameState.can_afford("cubes", price), "the second dump is an ordinary sale")


func test_only_a_real_load_ticks_the_fill_the_bin_goal() -> void:
	GameState.flags = {"tutorial_step": Tutorial.STEPS.size()}
	GameState.stats = {}
	assert_eq(Pace._finish_dump(1.0, 0.1), 1.0)
	assert_eq(GameState.stats["junk_dumps"], 1.0, "the very first unload always counts")
	assert_eq(Pace._finish_dump(1.0, 0.1), 1.0, "a piece or two still pays")
	assert_eq(GameState.stats["junk_dumps"], 1.0)
	Pace._finish_dump(5.0, Pace.COUNTS_FROM)
	assert_eq(GameState.stats["junk_dumps"], 2.0)


func test_first_dump_never_adds_to_an_affordable_chest_or_a_finished_checklist() -> void:
	var ordinary: float = Pace.dump_value({"paper": 2.0})
	GameState.flags = {"tutorial_step": 2}
	GameState.stats = {}
	GameState.add_currency("cubes", Economy.upgrade_cost("compartment_size"))
	assert_almost_eq(_sell_loose(), ordinary, 0.0001)
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.stats = {}
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	assert_almost_eq(_sell_loose(), ordinary, 0.0001)


func test_start_is_small_and_slow() -> void:
	assert_lte(Economy.stat("capacity"), 12.0, "a few pieces per chest at first")
	assert_lte(Economy.stat("scoop_rate"), 3.0, "a slow scoop: heaps take real time")
	assert_eq(int(Economy.stat("pickup_count")), 1)
	# A couple of upgrades bring back the old speed (30 capacity, 8 pieces/s).
	GameState.upgrades["compartment_size"] = 4
	GameState.upgrades["scoop_speed"] = 3
	GameState.upgrades[Pace.UP_SCOOP_SIZE] = 1
	assert_gte(Economy.stat("capacity"), 30.0)
	assert_gte(Economy.stat("scoop_rate") * Economy.stat("pickup_count"), 8.0)


func test_only_one_upgrade_after_two_early_bales() -> void:
	# The starting scale pays the local trade rate on the bale's raw value.
	GameState.upgrades = {"compartment_size": 1, Pace.UP_BALER: 1, Pace.UP_LIFT: 1}
	var bale: float = Economy.evaluate_cube({"metal": 7.0, "plastic": 7.0}, 15.0, 1.0)["value"].to_float()
	var budget: float = bale * Hub.trade_mult() * 2.0
	var costs: Array[float] = []
	for id: String in Economy.upgrade_order:
		if Economy.upgrade_defs[id].get("tab", "") == "patch" and Economy.is_unlocked(id) and not Economy.is_maxed(id):
			costs.append(Economy.upgrade_cost(id).to_float())
	costs.sort()
	var n: int = 0
	var spent: float = 0.0
	for c: float in costs:
		if spent + c > budget:
			break
		spent += c
		n += 1
	assert_eq(n, 1, "two bales (%.0f cubes) buy one upgrade, cheapest %s" % [budget, str(costs.slice(0, 3))])


func test_automation_waits_for_the_base() -> void:
	assert_gte(int(Research.def("conveyor").get("min_base_level", 0)), 2)
	assert_gte(int(Research.def("auto_baler").get("min_base_level", 0)), 2)
	assert_gte(int(Research.def("salvage_logic").get("min_base_level", 0)), 2, "robot assembly")
	for t: String in ["scoopie", "haulbug", "skimmer"]:
		assert_ne(Research.robot_requirement(t), "", "%s needs research" % t)
	assert_eq(str(Economy.upgrade_defs["auto_compactor"].get("requires_research", "")), "auto_baler")
	assert_false(Economy.is_unlocked("auto_compactor"))
	assert_false(Economy.is_unlocked("magnet_arm"))


func test_old_saves_keep_their_tools() -> void:
	var d: Dictionary = {"version": 2, "upgrades": {"compartment_size": 2}, "flags": {}, "currencies": {}}
	d = SaveManager.migrate(d)
	assert_eq(int(d["version"]), GameState.SAVE_VERSION)
	assert_eq(int(d["upgrades"][Pace.UP_BALER]), 1)
	assert_eq(int(d["upgrades"][Pace.UP_LIFT]), 2)
	assert_eq(int(d["upgrades"]["compartment_size"]), 6, "the lower base chest is made up")
	GameState.upgrades = d["upgrades"]
	assert_gte(Economy.stat("capacity"), 30.0, "an old save's chest is no smaller than before")
	assert_gte(Economy.stat("scoop_rate"), 7.5, "and the scoop no slower than about before")
