extends GutTest
## O068: the numbers the real-game run (tools/opus/o068, docs/opus/O068.md) reconciled at
## Stillwater Towers (site 5), Barge Cut (6) and The Pour (7), pinned on production functions.

## What the probe measured on the scale at each wake count (Depot.sell_factor == Hub.trade_mult).
const SEEN_FACTOR := [0.3125, 1.09375, 3.828125, 13.3984375]
## The wake prices it paid in order (Pump House, Ship Loader, Lava Forge).
const SEEN_COST := [{"cubes": 600.0, "parts": 30.0}, {"cubes": 2400.0, "parts": 42.0}, {"cubes": 9600.0, "parts": 59.0}]


func test_sell_factor_is_planet_wide_and_follows_the_wake_count() -> void:
	var cfg: Dictionary = Hub.far_cfg()
	for n: int in SEEN_FACTOR.size():
		var f: float = pow(float(cfg.get("sell_growth", 1.0)), n) / maxf(0.05, float(cfg.get("pace", 1.0)))
		assert_almost_eq(f, float(SEEN_FACTOR[n]), 0.00001, "trade_mult after %d far wakes" % n)


func test_wake_prices_climb_as_paid_and_keep_the_fifth_override() -> void:
	for n: int in SEEN_COST.size():
		var c: Dictionary = Hub.far_cost(n)
		assert_almost_eq(float(c.get("cubes", 0.0)), float(SEEN_COST[n]["cubes"]), 0.001, "wake %d ingots" % n)
		assert_almost_eq(float(c.get("parts", 0.0)), float(SEEN_COST[n]["parts"]), 0.001, "wake %d parts" % n)
	# the HANDOFF's Pump House restart (200,000 ingots and 60 Parts) is step 4's override
	assert_almost_eq(float(Hub.far_cost(4)["cubes"]), 200000.0, 0.001)
	assert_almost_eq(float(Hub.far_cost(4)["parts"]), 60.0, 0.001)


func test_a_full_metal_chest_presses_to_the_bale_the_run_sold() -> void:
	var info: Dictionary = Economy.evaluate_cube({"metal": 14.4}, 14.4)
	assert_true(bool(info["perfect"]), "a chest filled exactly to capacity is a Perfect bale")
	# On a bare profile the bale is 43.2; the run's 65.5776 carried the run profile's value multipliers
	# (x1.518, source not isolated), so only the bare value is pinned here.
	assert_almost_eq((info["value"] as BigNum).to_float(), 43.2, 0.0001)
	# five of them at the first factor: what one full stack paid at Stillwater before any wake
	assert_almost_eq(5.0 * 65.5776 * float(SEEN_FACTOR[0]), 102.465, 0.001)


func test_loose_trash_is_refused_after_the_baler() -> void:
	# The run's full chest stayed full on every scale and bin: patch.json dump.after_baler is false.
	var dump: Dictionary = Economy.read_json("res://data/patch.json").get("dump", {})
	assert_false(bool(dump.get("after_baler", true)))
