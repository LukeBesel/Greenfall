extends GutTest
## [GF-171] [GF-172] [GF-173] Lucas's Dec 11 economy list: few currencies, whole numbers on screen,
## prices that grow like an incremental game, one upgrade after about two bales, a late capped magnet.

var _saved_upgrades: Dictionary
var _saved: Dictionary


func before_each() -> void:
	_saved_upgrades = GameState.upgrades.duplicate()
	_saved = {"cubes": GameState.get_currency("cubes"), "parts": GameState.get_currency("parts")}
	GameState.upgrades = {}


func after_each() -> void:
	GameState.upgrades = _saved_upgrades
	for id: String in _saved:
		GameState.currencies[id] = _saved[id]


func test_two_currencies_only() -> void:
	assert_eq(Currencies.IDS, ["cubes", "parts"] as Array[String])


func test_fractional_wallets_and_prices_show_whole_numbers() -> void:
	# The wallet may carry a fraction of a cube from a scaled sale (6.91 after Carry Stack I);
	# every display floors what you have and rounds a price up, as the bench charges it.
	assert_eq(Currencies.have_text(6.91), "6")
	assert_eq(Currencies.have_text(9.5), "9")
	assert_eq(Currencies.price_text(182.4), "183")
	assert_eq(Currencies.price_text(7.2), "8")
	assert_false(L10nFmt.amount("cubes", 6.91).contains("."), L10nFmt.amount("cubes", 6.91))
	assert_false(L10nFmt.amount("parts", 2.5).contains("."), L10nFmt.amount("parts", 2.5))
	for v: float in [0.4, 1.5, 9.99, 12.32, 101.7]:
		for s: String in [Currencies.have_text(v), Currencies.price_text(v), L10nFmt.amount("cubes", v, true)]:
			assert_false(s.contains("."), "%s shows a fraction for %s" % [s, v])


func test_parts_balance_stays_whole() -> void:
	GameState.currencies["parts"] = BigNum.zero()
	GameState.add_currency("parts", BigNum.from_float(0.6))
	GameState.add_currency("parts", BigNum.from_float(0.6))
	var p: float = GameState.get_currency("parts").to_float()
	assert_eq(p, floorf(p), "parts balance %s" % p)
	assert_eq(p, 1.0)


func test_upgrade_prices_grow_geometrically() -> void:
	var checked := 0
	for id: String in Economy.upgrade_order:
		var top := Economy.upgrade_max(id)
		if top >= 0 and top < 3:
			continue
		var prev := Economy.upgrade_cost(id, 1).to_float()
		for lv: int in range(2, 6 if top < 0 else mini(top, 6)):
			var c := Economy.upgrade_cost(id, lv).to_float()
			assert_gt(c, prev * 1.1, "%s level %d: %s after %s" % [id, lv, c, prev])
			prev = c
		checked += 1
	assert_gt(checked, 10)


func test_leaving_verdance_costs_hundreds_of_thousands() -> void:
	var drive: Array = Economy.read_json("res://data/homeward.json").get("drive", [])
	assert_false(drive.is_empty())
	var mk5: Dictionary = drive[0]
	assert_eq(int(mk5.get("tier", 0)), 5)
	assert_gte(float(mk5.cost.get("cubes", 0.0)), 100000.0)


func _first_bale() -> float:
	var rig := Patch.new()
	add_child_autofree(rig)
	var cap: float = rig.capacity()
	return Economy.evaluate_cube({"metal": cap * 0.55, "plastic": cap * 0.4}, cap)["value"].to_float()


func test_two_bales_buy_about_one_upgrade() -> void:
	GameState.upgrades = {"baler": 1}
	var two := 2.0 * _first_bale()
	var prices: Array[float] = []
	for id: String in Economy.upgrade_order:
		if Economy.is_unlocked(id) and Economy.lock_reason(id) == "" and not Economy.is_maxed(id):
			prices.append(Economy.upgrade_cost(id).to_float())
	prices.sort()
	assert_gte(prices.size(), 3)
	assert_lte(prices[0], two, "the cheapest tool %s fits two bales (%s)" % [prices[0], two])
	assert_gt(prices[2], two, "two bales (%s) must not buy a third tool (%s)" % [two, prices[2]])


func test_magnet_comes_late_and_is_capped() -> void:
	var m: Dictionary = Economy.upgrade_defs["magnet_arm"]
	assert_gte(int(m.get("min_base_level", 0)), 2, "after the first base level")
	assert_true(m.get("requires", {}).has("lift_strength"), "after a stronger lift")
	assert_true(m.get("requires", {}).has("scoop_width"))
	assert_between(Economy.upgrade_max("magnet_arm"), 1, 6)
	assert_lte(float(m.amount) * Economy.upgrade_max("magnet_arm"), 4.0, "pull radius stays a few metres")
	assert_gte(Economy.upgrade_cost("magnet_arm", 0).to_float(), 20.0 * _first_bale(), "costs many early bales")
	GameState.upgrades = {"baler": 1}
	assert_false(Economy.is_unlocked("magnet_arm") and Economy.lock_reason("magnet_arm") == "", "not on sale at the start")


## [GF-067] "The water robot unlocks much later than it used to": the Skimmer's plans come after the
## Haul Bug's, at least half an hour after the first robot (the Haul Bug: 7 min), unless the base is
## already at level 3.
func test_water_robot_comes_late() -> void:
	var def: Dictionary = {}
	for d: Dictionary in Economy.read_json("res://data/research.json").get("story_unlocks", []):
		if str(d.get("id", "")) == "skimmer_rig":
			def = d
	assert_false(def.is_empty(), "Skimmer Plans exist")
	assert_true("haul_rig" in def.get("requires", []), "after the Haul Bug's plans")
	var wait := 0.0
	for c: Variant in def.get("when", []):
		if str(c[0]) == "since_first_robot":
			wait = float(c[1])
	assert_gte(wait, 1800.0, "at least 30 min after the first robot")
	assert_eq(Research.robot_requirement("skimmer"), "skimmer_rig", "no other way to the water robot")
