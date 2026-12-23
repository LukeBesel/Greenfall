extends GutTest
## After Verdance's ending its crews clean on, but their sales no longer pile up without end:
## full pay up to a balance no single price needs more than, less and less above it.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _planet: String


func before_each() -> void:
	_cur = GameState.currencies
	_flags = GameState.flags
	_stats = GameState.stats
	_planet = PlanetCfg.current
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {}
	PlanetCfg.current = "verdance"


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	PlanetCfg.current = _planet


func _full() -> float:
	return float(Currencies.cfg()["after_ending"]["full_until"])


func _sell(value: float) -> float:
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	var before: float = GameState.get_currency("cubes").to_float()
	crew.cash(0.0, 100, null, value)
	return GameState.get_currency("cubes").to_float() - before


func test_nothing_changes_before_the_ending() -> void:
	GameState.currencies.cubes = BigNum.from_float(_full() * 10.0)
	assert_almost_eq(_sell(50000.0), 50000.0, 0.01)


func test_a_full_wallet_after_the_ending_earns_less_and_spending_brings_full_pay_back() -> void:
	GameState.flags[VerdanceEnding.STEP] = "film"  # all the ending that flies on leaves
	GameState.currencies.cubes = BigNum.from_float(_full() - 100000.0)
	assert_almost_eq(_sell(50000.0), 50000.0, 0.01, "full pay while something could still cost more")
	GameState.currencies.cubes = BigNum.from_float(_full() * 2.0)
	var paid: float = _sell(50000.0)
	assert_lt(paid, 25000.0)
	assert_gt(paid, 0.0, "never nothing")
	GameState.currencies.cubes = BigNum.from_float(1000.0)
	assert_almost_eq(_sell(50000.0), 50000.0, 0.01)


func test_short_trips_add_up_to_a_long_one() -> void:
	var start: float = _full() * 0.8
	var balance: float = start
	for k: int in 40:
		balance += Currencies.eased_pay(500000.0, balance, "verdance")
	assert_almost_eq(balance - start, Currencies.eased_pay(20000000.0, start, "verdance"), 1.0)
	assert_eq(Currencies.eased_pay(20000000.0, start, "ochre"), 20000000.0, "other planets keep their own money's pace")


func test_no_single_price_on_verdance_is_above_the_full_pay_balance() -> void:
	for t: Dictionary in Economy.read_json("res://data/rockets.json")["tiers"]:
		assert_lte(float((t.get("cost", {}) as Dictionary).get("cubes", 0.0)), _full())
	for drive: Dictionary in Economy.read_json("res://data/homeward.json")["drive"]:
		assert_lte(float((drive.get("cost", {}) as Dictionary).get("cubes", 0.0)), _full())


## The telescope's "Waiting for you" says what landing on Verdance will pay; the cleaning is the same.
func test_the_away_estimate_is_eased_but_cleans_as_much() -> void:
	var save := {"flags": {}, "currencies": {"cubes": BigNum.from_float(_full() * 2.0).serialize()},
		"orbit": {"schema": 1, "planet_id": "verdance",
			"robots": {"robots": [{"type": "scoopie", "tier": 1, "hub": 500}, {"type": "haulbug", "tier": 0, "hub": 500}]},
			"site_state": {"built": [1, 1, 1, 1, 1, 1]},
			"crew_regions": {"pct": [1500, 8700], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}}}}
	var before := RemoteProgress.estimate(RemoteProgress.snapshot_from_save(save), {"away_s": 3600.0})
	save.flags[VerdanceEnding.STEP] = "film"
	var after := RemoteProgress.estimate(RemoteProgress.snapshot_from_save(save), {"away_s": 3600.0})
	var due: float = float(before["cubes"]) + float(before["waiting_value"])
	assert_gt(due, 0.0)
	assert_almost_eq(float(after["cubes"]) + float(after["waiting_value"]), Currencies.eased_pay(due, _full() * 2.0, "verdance"), 1.0)
	assert_eq(after["cells"], before["cells"])
	assert_eq(after["gain"], before["gain"])
