extends GutTest
## [C271-C275] Anvil finish. Fixtures on production calls (tools/claude2/c271/anvil_lab.gd).

const Lab := preload("res://tools/claude2/c271/anvil_lab.gd")

var _profile: Dictionary
var _persist: bool
var _planet: String
var _active: String
var _slot: int
var _save: Dictionary
var _research: Variant


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	_active = HubPlan.active_planet
	_slot = SaveManager.slot
	_save = GameState.to_dict()


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	HubPlan.active_planet = _active
	SaveManager.slot = _slot
	GameState.from_dict(_save)
	Hub.invalidate_trade_cache()


# --- C271 · first affordable local purchase under a minimum arrival wallet ----------------------

func test_c271_minimum_arrival_wallet_is_the_kit_once() -> void:
	for g: String in ["bare", "half", "max"]:
		var w := Lab.arrive(Lab.gear(g), 0.0)
		assert_eq(Homeward.current_planet(), Lab.ANVIL)
		assert_almost_eq(float(w.ingots), 15000.0, 0.001, "minimum ingots = Anvil kit (%s gear)" % g)
		assert_almost_eq(float(w.parts), 1500.0, 0.001, "minimum Parts = Anvil kit (%s gear)" % g)
		assert_true(Homeward.apply_arrival(Lab.ANVIL).is_empty(), "a second arrival adds nothing")
		assert_eq(Lab.wallet(), w, "the wallet is unchanged by a repeated arrival")
	# A carried balance is added, never replaced, and the kit still arrives once.
	var w2 := Lab.arrive(Lab.gear("half"), 2345.0)
	assert_almost_eq(float(w2.parts), 2345.0 + 1500.0, 0.001, "carried + kit")
	assert_almost_eq(float(w2.ingots), 15000.0, 0.001, "local money never carries")


func test_c271_first_required_purchase_is_the_coilworks_wake_and_fits_the_kit() -> void:
	Lab.arrive(Lab.gear("max"), 0.0)
	var chain := HubPlan.chain("anvil", 1)
	assert_eq(chain, [{"do": "clean", "hexes": 6}, {"do": "wake"}], "Coilworks: clean 6, then wake; no paid build before it")
	var first := HubPlan.wake_cost("anvil")
	gut.p("[c271] first wake (Coilworks) costs %s, wallet %s" % [first, Lab.wallet()])
	assert_eq(first, {"cubes": 600.0, "parts": 30.0})
	assert_true(GameState.can_afford_all(first), "minimum wallet covers the first wake at landing")
	assert_false(HubPlan.at_limit("anvil"), "a Mk III hull (the Verdance minimum) is not at its supply limit")


func test_c271_bench_census_at_landing() -> void:
	for g: String in ["bare", "half", "max"]:
		Lab.arrive(Lab.gear(g), 0.0)
		var rs := Lab.shop()
		var ready := rs.filter(func(r: Dictionary) -> bool: return r.state == "ready")
		var short := rs.filter(func(r: Dictionary) -> bool: return r.state == "short")
		ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost_ingots < b.cost_ingots)
		var cheapest: Dictionary = ready[0] if not ready.is_empty() else {}
		gut.p("[c271] gear=%s rows=%d ready=%d short=%d cheapest=%s/%s %d ingots %d Parts; short rows: %s" % [g, rs.size(), ready.size(), short.size(),
			cheapest.get("tab", "-"), cheapest.get("id", "-"), int(cheapest.get("cost_ingots", 0)), int(cheapest.get("cost_parts", 0)),
			", ".join(short.map(func(r: Dictionary) -> String: return "%s %d/%d" % [r.id, int(r.cost_ingots), int(r.cost_parts)]))])
		assert_false(ready.is_empty(), "something is affordable at landing with %s gear" % g)
		for r: Dictionary in ready:
			assert_true(float(r.cost_ingots) <= 15000.0 and float(r.cost_parts) <= 1500.0, "ready means affordable: " + str(r.id))


func test_c271_spending_adversary_cannot_price_out_the_first_wake_parts() -> void:
	for order: String in ["cheap", "parts"]:
		for g: String in ["bare", "max"]:
			Lab.arrive(Lab.gear(g), 0.0)
			var log_ := Lab.spend_all(order)
			var bought := 0
			var sim := 0
			for e: Dictionary in log_:
				if e.ok:
					bought += 1
					sim += 1 if e.via == "simulated" else 0
					# The price on the row is exactly what the wallet loses.
					assert_almost_eq(float(e.charged_ingots), float(e.row.cost_ingots), 0.5, "charged = listed ingots: " + str(e.row.id))
					assert_almost_eq(float(e.charged_parts), float(e.row.cost_parts), 0.5, "charged = listed Parts: " + str(e.row.id))
			var w := Lab.wallet()
			var wake := HubPlan.wake_cost("anvil")
			gut.p("[c271] spend order=%s gear=%s bought=%d (simulated %d) left %d ingots %d Parts; wake needs %d/%d -> short %d ingots %d Parts; refused: %s" % [
				order, g, bought, sim, int(w.ingots), int(w.parts), int(wake.cubes), int(wake.parts),
				maxi(0, int(wake.cubes - w.ingots)), maxi(0, int(wake.parts - w.parts)),
				", ".join(log_.filter(func(e: Dictionary) -> bool: return not e.ok).map(func(e: Dictionary) -> String: return str(e.row.id)))])
			assert_gte(float(w.parts), float(wake.parts), "no ingot-limited spending order can drain the kit's Parts below the first wake (%s, %s)" % [order, g])
