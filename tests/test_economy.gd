extends GutTest

class PressInput extends InputSource:
	var pressed := false
	func cube_pressed() -> bool:
		return pressed

class BalerRig extends Patch:
	var bales: Array[Dictionary] = []
	func _ready() -> void:
		set_physics_process(false)
	func _spawn_cube() -> void:
		bales.append(Economy.evaluate_cube(compartment.take_all(), capacity()))

var _saved_upgrades: Dictionary
var _saved_cubes: BigNum


func before_each() -> void:
	_saved_upgrades = GameState.upgrades.duplicate()
	_saved_cubes = GameState.get_currency("cubes")
	GameState.upgrades = {}
	GameState.currencies["cubes"] = BigNum.zero()


func after_each() -> void:
	GameState.upgrades = _saved_upgrades
	GameState.currencies["cubes"] = _saved_cubes


func test_data_loaded() -> void:
	assert_gt(Economy.junk_ids.size(), 4)
	assert_true(Economy.upgrade_defs.has("compartment_size"))
	assert_almost_eq(Economy.stat("capacity"), float(Economy.patch_base["capacity"]), 0.001)


func test_stat_add_and_mul() -> void:
	GameState.upgrades["compartment_size"] = 3
	var per: float = float(Economy.upgrade_defs["compartment_size"]["amount"])  # [pace] data-driven
	assert_almost_eq(Economy.stat("capacity"), float(Economy.patch_base["capacity"]) + 3.0 * per, 0.001)
	GameState.upgrades["tread_speed"] = 2
	assert_almost_eq(Economy.stat("move_speed"), 4.6 * 1.2, 0.001)


func test_cost_growth_and_n() -> void:
	var b: float = float(Economy.upgrade_defs["compartment_size"]["base_cost"])
	var g: float = float(Economy.upgrade_defs["compartment_size"]["growth"])
	var c0: float = Economy.upgrade_cost("compartment_size").to_float()
	assert_almost_eq(c0, b, 0.001)
	var c3: float = Economy.cost_for_n("compartment_size", 3).to_float()
	assert_almost_eq(c3, b + ceilf(b * g) + ceilf(b * g * g), 0.01)


func test_bulk_prices_match_the_existing_single_level_quotes_for_lumi_and_the_fleet() -> void:
	var previous := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	GameState.flags["lumi"] = {"level": 30, "xp": 0, "total": 0}  # no tool level waits for Lumi (test_tool_levels.gd)
	for id: String in Economy.upgrade_order:
		var data: Dictionary = Economy.upgrade_defs[id]
		var cap := Economy.upgrade_max(id)
		var total := 0.0
		for lv: int in cap:
			var raw := float(data["base_cost"]) * pow(float(data["growth"]), lv)
			if lv == 0 and data.has("first_cost"):
				raw = float(data["first_cost"])
			# Historical quote. Precision fixes must not raise the price.
			var quote := ceilf(raw - 0.0001)
			assert_almost_eq(Economy.upgrade_cost(id, lv).to_float(), quote, 0.00001, "%s %d" % [id, lv])
			total += quote
		assert_almost_eq(Economy.cost_for_n(id, cap).to_float(), total, 0.00001, id)
		if cap > 0 and not data.has("chart_levels"):
			assert_eq(Economy.max_affordable(id, BigNum.from_float(total - 1.0)), cap - 1, id)
			assert_eq(Economy.max_affordable(id, BigNum.from_float(total)), cap, id)
	CradleMode.profile = previous


func test_whole_workbench_price_is_both_the_gate_and_the_debit() -> void:
	var id := "compartment_size"
	GameState.upgrades[id] = 1
	var data: Dictionary = Economy.upgrade_defs[id]
	var raw := float(data["base_cost"]) * float(data["growth"])
	var shown := ceilf(raw)
	GameState.currencies["cubes"] = BigNum.from_float(raw)
	var row := BenchLists._upgrade_item(id, "lumi")
	assert_eq(row["price"]["cubes"], shown)
	assert_eq(row["state"], "short")
	assert_eq(Currencies.missing("cubes", shown), 1.0)
	assert_eq(Economy.buy_upgrade(id), 0, "54.25 cannot buy an upgrade displayed as 55")
	GameState.currencies["cubes"] = BigNum.from_float(shown)
	row = BenchLists._upgrade_item(id, "lumi")
	assert_eq(row["state"], "ready")
	assert_true(row["act"].call())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.001)


func test_buy_spends_and_levels() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(100.0)
	var got: int = Economy.buy_upgrade("compartment_size", 1)
	assert_eq(got, 1)
	assert_eq(GameState.level_of("compartment_size"), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 100.0 - float(Economy.upgrade_defs["compartment_size"]["base_cost"]), 0.001)


func test_baler_upgrades_charge_the_entry_price_once_for_single_and_bulk_purchases() -> void:
	GameState.upgrades["baler"] = 1
	for id: String in ["carry_stack", "compactor_pressure"]:
		var data: Dictionary = Economy.upgrade_defs[id]
		var first := float(data["first_cost"])
		var second := ceilf(float(data["base_cost"]) * float(data["growth"]) - 0.0001)
		assert_almost_eq(Economy.cost_for_n(id, 1).to_float(), first, 0.001)
		assert_almost_eq(Economy.cost_for_n(id, 2).to_float(), first + second, 0.001)
		assert_eq(Economy.max_affordable(id, BigNum.from_float(first + second - 1.0)), 1)
		GameState.currencies["cubes"] = BigNum.from_float(first + second)
		assert_eq(Economy.buy_upgrade(id, 0), 2)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.001)
		var third := ceilf(float(data["base_cost"]) * pow(float(data["growth"]), 2.0) - 0.0001)
		assert_almost_eq(Economy.upgrade_cost(id).to_float(), third, 0.001)


func test_first_bale_tools_change_trips_or_sale_value_at_the_advertised_cost() -> void:
	GameState.upgrades = {"baler": 1, "compartment_size": 1}
	var pilot: BalerRig = autofree(BalerRig.new())
	var load_items := {"metal": 9.0, "plastic": 7.0}
	var stored := Economy.evaluate_cube(load_items, pilot.capacity())
	var value: float = stored.value.to_float()
	assert_true(stored.perfect)
	assert_eq(pilot.carry_cap(), 1)
	GameState.currencies.cubes = BigNum.from_float(14.91)
	var stack := BenchLists._upgrade_item("carry_stack", "lumi")
	assert_true(stack.act.call())
	assert_eq(pilot.carry_cap(), 2)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 6.91, 0.001)
	assert_almost_eq(Economy.evaluate_cube(load_items, pilot.capacity()).value.to_float(), value, 0.001)
	GameState.upgrades.erase("carry_stack")
	GameState.currencies.cubes = BigNum.from_float(14.91)
	var pressure := BenchLists._upgrade_item("compactor_pressure", "lumi")
	assert_true(pressure.act.call())
	assert_eq(pilot.carry_cap(), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 4.91, 0.001)
	assert_almost_eq(Economy.evaluate_cube(load_items, pilot.capacity()).value.to_float(), value * 1.12, 0.001)
	assert_eq(stored.value.to_float(), value, "no retroactive bonus on a stored bale")


func test_buy_max_respects_budget_and_cap() -> void:
	var previous := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	var got: int = Economy.buy_upgrade("auto_compactor", 0)
	assert_eq(got, 0, "locked until its requirements are met")
	GameState.upgrades["compartment_size"] = 6
	GameState.upgrades["baler"] = 1
	var done: Array = Research.done_list()
	var had: bool = "auto_baler" in done
	if not had:
		done.append("auto_baler")  # [pace] auto-cubing waits for the Auto-Baler research
	assert_eq(Economy.buy_upgrade("auto_compactor", 0), 0, "must first land on Ochre")
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	got = Economy.buy_upgrade("auto_compactor", 0)
	if not had:
		done.erase("auto_baler")
	assert_eq(got, 1, "max level 1")
	CradleMode.profile = previous


func test_cannot_overspend() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(float(Economy.upgrade_defs["compartment_size"]["base_cost"]) - 5.0)
	assert_eq(Economy.buy_upgrade("compartment_size", 1), 0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(Economy.upgrade_defs["compartment_size"]["base_cost"]) - 5.0, 0.001)


func test_cube_values() -> void:
	var mixed: Dictionary = Economy.evaluate_cube({"metal": 5.0, "plastic": 3.0}, 10.0, 1.0)
	assert_false(mixed["pure"])
	assert_false(mixed["perfect"])
	assert_almost_eq((mixed["value"] as BigNum).to_float(), (5.0 * 1.0 + 3.0 * 0.6) * Economy.loose_mult, 0.001)
	var pure_perfect: Dictionary = Economy.evaluate_cube({"metal": 9.5}, 10.0, 1.0)
	assert_true(pure_perfect["pure"])
	assert_true(pure_perfect["perfect"])
	assert_almost_eq((pure_perfect["value"] as BigNum).to_float(), 9.5 * 2.0 * 1.5, 0.001)
	var lumpy: Dictionary = Economy.evaluate_cube({"glass": 6.0, "metal": 5.0}, 10.0, 1.0)
	assert_true(lumpy["lumpy"])
	assert_false(lumpy["perfect"])
	assert_almost_eq((lumpy["value"] as BigNum).to_float(), (6.0 * 0.85 + 5.0) * Economy.loose_mult, 0.001)


## The Dell's 30 minutes by hand, 25 Dec 2026: the Baler cost 80 cubes and each load made less after it.
func test_a_pressed_load_never_makes_less_than_the_same_load_loose() -> void:
	for load_items: Dictionary in [{"metal": 1.0, "plastic": 1.0}, {"metal": 7.0, "plastic": 6.0}, {"metal": 8.0, "plastic": 8.0}, {"metal": 10.0, "plastic": 10.0}, {"glass": 24.0, "metal": 1.0}, {"plastic": 5.0}]:
		var loose: float = Pace.dump_value(load_items)
		var pressed: float = (Economy.evaluate_cube(load_items, 17.0)["value"] as BigNum).to_float() * Hub.trade_mult()
		assert_gte(pressed, loose - 0.0001, str(load_items))
	var crew: Dictionary = Economy.evaluate_cube({"metal": 5.0, "plastic": 3.0}, 10.0, 1.0, false)
	assert_almost_eq((crew["value"] as BigNum).to_float(), 6.8, 0.001, "crews and machines keep theirs")


func test_skill_beats_idle() -> void:
	# A perfect manual cube is always worth more than the same junk overstuffed.
	var perfect: float = (Economy.evaluate_cube({"metal": 9.4}, 10.0, 1.0)["value"] as BigNum).to_float()
	var lumpy: float = (Economy.evaluate_cube({"metal": 10.6}, 10.0, 1.0)["value"] as BigNum).to_float()
	assert_gt(perfect, lumpy)


func test_a_single_last_bite_earns_base_value_and_keeps_the_perfect_bonus_distinct() -> void:
	var one_bite := SphereField.FLAT_BITE_VOL * 1.25  # SphereField.bite takes the final crumbs together
	for capacity: float in [17.0, 72.0]:
		var full := capacity - 0.01
		var pressed := Economy.evaluate_cube({"metal": full}, capacity, 1.0)
		var held := Economy.evaluate_cube({"metal": full + one_bite}, capacity, 1.0)
		var stuffed := Economy.evaluate_cube({"metal": full + 2.0 * one_bite}, capacity, 1.0)
		assert_true(pressed["perfect"])
		assert_false(held["perfect"])
		assert_true(held["lumpy"], "still counts toward the lumpy-bale achievement")
		assert_almost_eq(held["value"].to_float(), (full + one_bite) * 2.0, 0.001)
		assert_gt(pressed["value"].to_float(), held["value"].to_float())
		assert_almost_eq(stuffed["value"].to_float(), (full + 2.0 * one_bite) * 2.0 * 0.8, 0.001)


func test_press_on_the_visible_reservation_includes_the_flying_piece_once() -> void:
	GameState.upgrades = {"baler": 1, "compartment_size": 1}
	var p := BalerRig.new()
	var controls := PressInput.new()
	p.input = controls
	p.model = autofree(PatchModel.new())
	p.model.vent_points.clear()
	add_child_autofree(p)
	var hud: Hotbar = autofree(Hotbar.new())
	hud.patch = p
	p.compartment.add("metal", 15.0)
	p.compartment.reserve(1.1)
	hud._process(0.1)
	assert_eq(Hotbar.chest_text(p.compartment.reserved_fill(), p.capacity()), "16 / 17")
	assert_eq(hud._hopper_color(), UITheme.meter_colors()["good"])
	p._handle_cubing(0.1)
	assert_eq(p._cubing, 0.0, "entering the band alone never starts a press")
	controls.pressed = true
	p._handle_cubing(0.1)
	assert_eq(p._cubing, Patch.CUBE_TIME, "a manual press prevents another pulse immediately")
	controls.pressed = false
	p._crunched = true  # skip camera shake and particles
	p._handle_cubing(Patch.CUBE_TIME)
	assert_true(p.bales.is_empty(), "a slow arrival cannot be left out of its bale")
	p.compartment.add("metal", 1.1)
	p._handle_cubing(0.1)
	p._handle_cubing(Patch.CUBE_TIME)
	assert_eq(p.bales.size(), 1)
	if p.bales.size() == 1:
		assert_true(p.bales[0]["perfect"])
		assert_almost_eq(p.bales[0]["volume"], 16.1, 0.001)
	p.compartment.add("plastic", 1.0)
	p._handle_cubing(0.1)
	assert_lte(p._cubing, 0.0, "the next load cannot inherit the press")


func test_field_automation_opens_on_landing_and_can_be_disabled() -> void:
	var previous := CradleMode.profile
	var persist := CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies.cubes = BigNum.from_float(20000)
	for id: String in ["auto_compactor", "magnet_arm", "auto_collect"]:
		assert_eq(Economy.lock_reason(id), tr("Land on Ochre"))
		assert_true(Economy.upgrade_hidden(id), "not listed before Ochre is within reach")
		assert_eq(Economy.buy_upgrade(id, 0), 0)
	GameState.upgrades = {"auto_compactor": 1, "magnet_arm": 1}
	assert_false(Economy.upgrade_hidden("magnet_arm"), "one already fitted stays listed")
	assert_eq(BenchLists.upgrades(null).filter(func(row: Dictionary) -> bool: return row.id == "auto_collect"), [])
	assert_eq(Economy.buy_upgrade("auto_collect"), 0)
	assert_true(Pace.automatic_press())
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	CradleMode.profile.current = 1
	assert_eq(Economy.buy_upgrade("auto_collect"), 1)
	assert_true(Pace.auto_collect())
	CradleMode.profile.current = 0
	assert_true(Economy.field_automation_open())
	var rows := BenchLists.upgrades(null).filter(func(row: Dictionary) -> bool: return row.id == "auto_collect")
	assert_eq(rows.size(), 1)
	if not rows.is_empty():
		assert_true(rows[0].act.call())
		assert_false(Pace.auto_collect())
		assert_true(Pace.automatic_press())
		# The choice is written with the profile, so Continue has to read it (it did not).
		assert_true(CradleMode.from_dict(CradleMode.to_dict()).get(Pace.MANUAL_COLLECT), "scooping by hand is kept after Continue")
		assert_true(Pace.set_auto_collect(true))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 10000.0, 0.001)
	CradleMode.persist = persist
	CradleMode.profile = previous
