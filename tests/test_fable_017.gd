extends GutTest
## F017: the 10,000-cube hover-sled stays optional and is worth having.
## Trips run on the game's own SphereMotor with HoverSled's tuning; prices
## and ownership go through Economy and the save. The pacing half is
## tools/fable/f017/sled_pace.py. Findings: docs/fable/F017.md.

const Trade := preload("res://systems/fable/f017/sled_trade.gd")

var _trade: Trade
var _saved: Dictionary
var _had_def: bool


func before_each() -> void:
	_saved = GameState.to_dict()
	_had_def = Economy.upgrade_defs.has(HoverSled.UPGRADE_ID)
	_trade = Trade.new()
	_trade.open(self)


func after_each() -> void:
	_trade.close()
	GameState.from_dict(_saved)
	if not _had_def and Economy.upgrade_defs.has(HoverSled.UPGRADE_ID):
		Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
		Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
		Economy._index_upgrades()


func _line(tag: String, d: Dictionary) -> void:
	print("[f017] ", JSON.stringify({"tag": tag}.merged(d)))


# --- useful ---------------------------------------------------------------------

func test_trips_stop_at_the_mark_on_the_ground() -> void:
	for tier: int in 4:
		for d: float in [50.0, 500.0]:
			var r := _trade.trip_s(d, tier)
			assert_almost_eq(float(r["short_m"]), 0.0, 5.0, "tier %d stops within 5 m of %d m" % [tier, int(d)])
			assert_eq(int(r["air_ticks"]), 0, "the motor stays on the ground")


func test_top_speeds_are_the_motors_own() -> void:
	var walk := Economy.stat("move_speed", {})
	var boost := float(Economy.read_json("res://data/patch.json")["move"]["boost_mult"])
	assert_almost_eq(float(_trade.trip_s(600.0, 0, {}, false)["top"]), walk, 0.05)
	assert_almost_eq(float(_trade.trip_s(600.0, 0)["top"]), walk * boost, 0.1)
	for tier: int in [1, 2, 3]:
		var k := HoverSled.tune(tier)
		assert_almost_eq(float(_trade.trip_s(2500.0, tier)["top"]), walk * float(k["speed_mult"]) * float(k["boost_mult"]), 0.2)


func test_the_sled_loses_short_runs_and_wins_long_ones() -> void:
	var bale := _trade.trip_s(50.0, 0)
	assert_gt(float(_trade.trip_s(50.0, 1)["s"]), float(bale["s"]), "a bale run is quicker on foot with the boost")
	var far_foot := float(_trade.trip_s(1900.0, 0)["s"])
	var far_sled := float(_trade.trip_s(1900.0, 1)["s"])
	assert_lt(far_sled, far_foot * 0.7, "the walk to the second base is a third shorter")
	assert_gt(far_foot - far_sled, 30.0)
	# The crossover, to the nearest 10 m.
	var cross := 0.0
	for d: int in range(40, 400, 10):
		if float(_trade.trip_s(d, 1)["s"]) < float(_trade.trip_s(d, 0)["s"]):
			cross = d
			break
	_line("crossover", {"m": cross})
	assert_between(cross, 100.0, 200.0, "the sled starts to pay between 100 and 200 m")


func test_each_level_is_faster_on_a_long_run() -> void:
	var last := INF
	for tier: int in [1, 2, 3]:
		var s := float(_trade.trip_s(1900.0, tier)["s"])
		assert_lt(s, last)
		last = s


func test_tread_speed_helps_rider_and_walker_alike() -> void:
	var levels := {"tread_speed": 5}
	var foot := float(_trade.trip_s(1000.0, 0)["s"]) / float(_trade.trip_s(1000.0, 0, levels)["s"])
	var ride := float(_trade.trip_s(1000.0, 1)["s"]) / float(_trade.trip_s(1000.0, 1, levels)["s"])
	assert_gt(ride, 1.2, "Tread Speed carries onto the sled")
	assert_almost_eq(ride, foot, 0.15)


# --- optional -------------------------------------------------------------------

func test_no_goal_step_or_chain_asks_for_the_sled() -> void:
	var dir := DirAccess.open("res://data")
	var files: Array[String] = []
	for f: String in dir.get_files():
		if f.ends_with(".json"):
			files.append("res://data/" + f)
	for f: String in DirAccess.get_files_at("res://data/chains"):
		if f.ends_with(".json"):
			files.append("res://data/chains/" + f)
	assert_gt(files.size(), 40)
	for path: String in files:
		var text := FileAccess.get_file_as_string(path)
		assert_false("hover_sled" in text or "sled_tier" in text, "%s must not require the sled" % path)


func test_the_sled_is_not_a_hand_work_upgrade() -> void:
	HoverSled.register_upgrade()
	for stat: String in ["capacity", "scoop_rate", "move_speed", "carry_stack", "cube_value_mult", "pickup_count", "lift_class"]:
		assert_eq(Economy.stat(stat, {HoverSled.UPGRADE_ID: 3}), Economy.stat(stat, {}), "owning the sled changes no %s" % stat)


func test_the_bench_offers_the_sled_from_the_first_minute() -> void:
	HoverSled.register_upgrade()
	GameState.new_game()
	assert_true(Economy.is_unlocked(HoverSled.UPGRADE_ID), "no lock: the row is on the bench in a new game")
	var row := BenchLists._upgrade_item(HoverSled.UPGRADE_ID, "lumi")
	assert_eq(str(row["state"]), "short", "shown with its price, 10,000 against a new wallet")
	assert_lt(GameState.get_currency("cubes").to_float(), 100.0)


# --- price and ownership --------------------------------------------------------

func test_prices_are_ten_fifteen_and_ninety_thousand() -> void:
	assert_eq(Trade.prices(), [10000.0, 15000.0, 90000.0] as Array[float])


func test_an_owner_from_before_the_price_change_keeps_the_sled() -> void:
	HoverSled.register_upgrade()
	GameState.new_game()
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1  # bought when it cost less
	var wallet := GameState.get_currency("cubes").to_float()
	assert_lt(wallet, 10000.0)
	GameState.from_dict(GameState.to_dict())  # Continue
	assert_eq(HoverSled.owned_tier(), 1, "the sled survives the save")
	assert_eq(GameState.get_currency("cubes").to_float(), wallet, "loading charges nothing")
	HoverSled.register_upgrade()
	assert_eq(HoverSled.owned_tier(), 1, "registering again changes nothing")
	var row := BenchLists._upgrade_item(HoverSled.UPGRADE_ID, "lumi")
	assert_eq(int(row["lv"]), 1)
	assert_eq(float(row["price"]["cubes"]), 15000.0, "the next level costs the level-two price, not the first price again")
	assert_eq(str(row["state"]), "short")
	assert_eq(Economy.buy_upgrade(HoverSled.UPGRADE_ID), 0, "no purchase without the cubes")
	assert_eq(HoverSled.owned_tier(), 1)
	GameState.add_currency("cubes", BigNum.from_float(15000.0 - wallet))
	assert_eq(Economy.buy_upgrade(HoverSled.UPGRADE_ID), 1)
	assert_eq(HoverSled.owned_tier(), 2)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.001, "exactly 15,000 left the wallet")


func test_a_save_loaded_before_the_globe_registers_the_sled_keeps_it() -> void:
	HoverSled.register_upgrade()
	GameState.new_game()
	GameState.upgrades[HoverSled.UPGRADE_ID] = 2
	var save := GameState.to_dict()
	Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
	Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
	Economy._index_upgrades()
	GameState.from_dict(save)  # the title's Continue, before any globe scene
	assert_eq(HoverSled.owned_tier(), 0, "unknown to the bench until the globe is up")
	assert_eq(int(GameState.to_dict()["upgrades"].get(HoverSled.UPGRADE_ID, 0)), 2, "a save written now still holds it")
	HoverSled.register_upgrade()
	assert_eq(HoverSled.owned_tier(), 2, "and the globe finds it owned")
	assert_true(Economy.is_unlocked(HoverSled.UPGRADE_ID))
	assert_eq(Economy.upgrade_cost(HoverSled.UPGRADE_ID).to_float(), 90000.0)


func test_a_new_game_owns_no_sled_and_the_first_one_costs_ten_thousand() -> void:
	HoverSled.register_upgrade()
	GameState.new_game()
	assert_eq(HoverSled.owned_tier(), 0)
	GameState.add_currency("cubes", BigNum.from_float(9999.0 - GameState.get_currency("cubes").to_float()))
	assert_eq(Economy.buy_upgrade(HoverSled.UPGRADE_ID), 0, "9,999 is one short")
	GameState.add_currency("cubes", BigNum.from_float(1.0))
	assert_eq(Economy.buy_upgrade(HoverSled.UPGRADE_ID), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.001)


# --- overlap with Hover Jets ------------------------------------------------------

func test_riding_the_sled_crosses_water_like_hover_jets() -> void:
	GameState.new_game()
	var lumi: Patch = autofree(Patch.new())
	assert_false(lumi.can_hover_water())
	var sled: HoverSled = autofree(HoverSled.new())
	sled.name = "HoverSled"
	lumi.add_child(sled)
	assert_false(lumi.can_hover_water(), "parked under him is not riding")
	sled.mounted = true
	assert_true(lumi.can_hover_water(), "a rider floats over lakes and the Wend without Hover Jets or the bridge")
	lumi.remove_child(sled)


# --- the table (tools/fable/f017/sweep.sh) ---------------------------------------

func test_trip_table() -> void:
	if OS.get_environment("F017_SWEEP") == "":
		pending("set F017_SWEEP=1 (tools/fable/f017/sweep.sh)")
		return
	_line("prices", {"cubes": Trade.prices()})
	for trip: Dictionary in Trade.trips():
		_line("named", trip)
	for tread: int in [0, 3, 6]:
		for d: float in [25.0, 50.0, 100.0, 150.0, 205.0, 260.0, 500.0, 1000.0, 1450.0, 1900.0]:
			var row := {"m": d, "tread": tread, "walk": snappedf(float(_trade.trip_s(d, 0, {"tread_speed": tread}, false)["s"]), 0.01)}
			for tier: int in 4:
				row["tier%d" % tier] = snappedf(float(_trade.trip_s(d, tier, {"tread_speed": tread})["s"]), 0.01)
			_line("trip", row)
	assert_true(true)
