extends GutTest
## Rocket tiers, the supply limits on the globe, and legacy launch data.

var _cur: Dictionary
var _flags: Dictionary
var _keep: Array


func before_each() -> void:
	_keep = [CradleMode.profile, GameState.stats, GameState.orbit, GameState.world, ShuttleBuild.building]
	CradleMode.profile = CradleMode.default_profile()
	GameState.stats = {}
	GameState.orbit = {}
	GameState.world = {}
	ShuttleBuild.building = false
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	GameState.currencies = {}
	GameState.flags = {}


func after_each() -> void:
	CradleMode.profile = _keep[0]
	GameState.stats = _keep[1]
	GameState.orbit = _keep[2]
	GameState.world = _keep[3]
	ShuttleBuild.building = _keep[4]
	GameState.currencies = _cur
	GameState.flags = _flags


func _give(cost: Dictionary) -> void:
	for k: String in cost:
		GameState.add_currency(k, BigNum.from_float(float(cost[k])))


func test_tiers_get_better() -> void:
	assert_eq(RocketTiers.max_tier(), 4)
	for t: int in range(2, 5):
		var a: Dictionary = RocketTiers.def(t - 1)
		var b: Dictionary = RocketTiers.def(t)
		assert_lt(float(b["flight_s"]), float(a["flight_s"]), "faster flight at Mk %d" % t)
		assert_lt(float(b["recharge_s"]), float(a["recharge_s"]), "faster recharge at Mk %d" % t)
		assert_gt(float(b["cargo_mult"]), float(a["cargo_mult"]), "bigger cargo at Mk %d" % t)
	assert_true(bool(RocketTiers.def(4).get("warp", false)))


func test_first_hull_budget_survives_a_cached_offer_until_assembly_finishes() -> void:
	GameState.stats.hubs_woken = 1
	GameState.flags.shuttle_plans = true
	var cost: Dictionary = RocketTiers.next_def().cost
	_give(cost)
	assert_true(BenchLists._rocket(null).is_empty(), "the coil alone does not unlock the launch pad")
	GameState.flags.bench_tabs = ["rockets"]
	assert_true(BenchLists._rocket(null).is_empty(), "ignore a stale unlock on Continue")
	assert_false(RocketsPanel.buy_offer(2))
	YardBuilds.mark_built("shuttle")
	ShuttleBuild.building = true
	assert_true(BenchLists._rocket(null).is_empty())
	assert_false(RocketTiers.upgrade(), "do not refit a hull mid-animation")
	for key: String in cost:
		assert_almost_eq(GameState.get_currency(key).to_float(), float(cost[key]), 0.00001)
	ShuttleBuild.building = false
	GameState.flags.erase("bench_tabs")
	var rows := BenchLists._rocket(null)
	assert_eq(rows.size(), 2)
	if rows.size() == 2:
		assert_eq(rows[0].id, "rocket_tier")
		assert_eq(rows[1].id, "launch_pad")
		assert_true(rows[0].act.call())
		assert_eq(RocketTiers.tier(), 2)


func test_owned_ship_can_refit_without_local_bench_or_wake_history() -> void:
	var districts := GameState.districts
	GameState.districts = {}
	GameState.orbit.rocket_owned = true
	var rows := BenchLists._rocket(null)
	GameState.districts = districts
	assert_eq(rows.size(), 2)
	if rows.size() != 2:
		return
	assert_eq(rows[0].id, "rocket_tier")
	assert_eq(rows[1].id, "launch_pad")
	assert_eq(rows[0].state, "short")
	assert_false(rows[0].act.call(), "ownership does not cover the upgrade price")
	_give(rows[0].price)
	assert_true(rows[0].act.call())
	assert_eq(RocketTiers.tier(), 2)
	assert_false(rows[0].act.call(), "the same button cannot buy a second model")


func test_inbound_ship_keeps_its_refit_after_touchdown() -> void:
	GameState.flags.arrived_from_rocket = true
	assert_true(UpgradesScreen.tab_visible("rockets"))
	assert_true(OrbitSites.prepare_arrival())
	GameState.flags.erase("bench_tabs")
	assert_true(UpgradesScreen.tab_visible("rockets"))
	ShuttleBuild.building = true
	assert_false(UpgradesScreen.tab_visible("rockets"), "assembly still takes precedence over ownership")


func test_upgrade_pays_and_persists() -> void:
	GameState.orbit.rocket_owned = true
	assert_eq(RocketTiers.tier(), 1)
	assert_false(RocketTiers.upgrade(), "can't afford Mk II")
	_give(RocketTiers.next_def()["cost"])
	assert_eq(RocketTiers.blocker(), "")
	assert_true(RocketTiers.upgrade())
	assert_eq(RocketTiers.tier(), 2)
	assert_eq(int(GameState.flags["rocket_tier"]), 2)
	assert_false(GameState.get_currency("cubes").gte(BigNum.from_float(1.0)), "cubes spent")


func test_mk4_needs_research() -> void:  # [v6pace] Mk III is inside Verdance's arc now: its price is the gate
	GameState.orbit.rocket_owned = true
	GameState.flags["rocket_tier"] = 2
	_give(RocketTiers.next_def()["cost"])
	assert_eq(RocketTiers.blocker(), "")
	assert_true(RocketTiers.upgrade())
	_give(RocketTiers.next_def()["cost"])
	assert_ne(RocketTiers.blocker(), "", "the warp tier waits for Rocket Cargo")
	assert_false(RocketTiers.upgrade())
	assert_eq(RocketTiers.tier(), 3)


func test_recharge_follows_tier() -> void:
	RocketTiers.mark_launched()
	var left1: float = RocketTiers.recharge_left()
	assert_almost_eq(left1, float(RocketTiers.def(1)["recharge_s"]), 2.0)
	GameState.flags["rocket_tier"] = 4
	RocketTiers.mark_launched()
	assert_eq(RocketTiers.recharge_left(), 0.0, "Mk IV has no recharge")


class PadWorld extends Node3D:
	var planet := PlanetData.new(5, 2)
	var orbit := SliceOrbit.new()
	var hub: Hub

	func _init() -> void:
		add_child(orbit)
		orbit.w = self
		orbit.sites = OrbitSites.new()
		orbit.add_child(orbit.sites)
		orbit.sites.so = orbit

	func rocket_status() -> String:
		return tr("Energy cells recharging: %s. Rocket upgrades refill them faster.") % "2:00"


func _pad() -> RocketsPanel:
	GameState.flags.bench_tabs = ["rockets"]
	GameState.orbit.rocket_owned = true
	var panel := RocketsPanel.new()
	panel.world = autofree(PadWorld.new())
	autofree(panel)
	panel.refresh()
	return panel


## The list keeps the panel of the chosen row: its button stayed grey with the old shortage.
func test_the_launch_pad_row_follows_the_wallet() -> void:
	GameState.flags.bench_tabs = ["rockets"]
	GameState.orbit.rocket_owned = true
	var pad: PadWorld = autofree(PadWorld.new())
	var ld := ListDetail.new()
	ld.bench = true
	ld.world = pad
	ld.categories = [["rocket", "Rocket"]]
	ld.provider = func() -> Array: return BenchLists._rocket(pad)
	add_child_autofree(ld)
	await wait_process_frames(2)
	ld.select_id("launch_pad")
	var rp := ld._d_custom as RocketsPanel
	assert_not_null(rp, "the row shows the launch pad")
	if rp == null:
		return
	assert_true(rp._buy.disabled, "too few cubes")
	_give(RocketTiers.def(2).cost)
	ld.refresh()
	rp = ld._d_custom as RocketsPanel
	assert_false(rp._buy.disabled, "enough now, and the same row is still chosen")
	assert_eq(rp._buy.text, tr("Upgrade to %s") % tr(str(RocketTiers.def(2)["name"])))


func test_globe_bench_retains_access_to_all_bases_but_skips_hardware_on_the_drive() -> void:
	Homeward.state().drive = 5
	Research.grant("rocket_cargo")
	for t: int in [2, 3, 4]:
		_give(RocketTiers.def(t).cost)
	for t: int in [2, 3]:
		var panel := _pad()
		var rows: Array = BenchLists._rocket(panel.world)
		assert_eq(rows[0].id, "rocket_tier")
		assert_eq(rows[0].max, 3, "Mk III supplies all the bases")
		assert_eq(rows[0].price, RocketTiers.def(t).cost)
		var currencies := []
		for control in panel.find_children("*", "Control", true, false):
			if control is CurrencyIcon:
				currencies.append(control.currency)
		assert_eq(currencies, ["cubes", "parts"] if t == 2 else ["cubes"])
		assert_eq(panel.find_children("*", "Button", true, false).size(), 1)
		assert_true(rows[0].act.call())
		assert_eq(RocketTiers.tier(), t)
		if t == 3:
			assert_false(rows[0].act.call(), "a stale row must not buy the next model")
	var top := _pad()
	assert_eq(BenchLists._rocket(top.world).size(), 1)
	assert_eq(BenchLists._rocket(top.world)[0].id, "launch_pad")
	assert_true(top.find_children("*", "Button", true, false).is_empty())
	assert_eq(RocketTiers.tier(), 3)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 10000.0, 0.00001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2500000.0, 0.00001)
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_gte(RocketTiers.hub_limit(), HubPlan.entries(planet).size(), planet)


func test_globe_pad_quotes_appearance_changes_without_legacy_flight_promises() -> void:
	GameState.flags.rocket_tier = 3
	Research.grant("rocket_cargo")
	_give(RocketTiers.def(4).cost)
	var panel := _pad()
	assert_true(panel._ready_to_launch(), "an old cell timer cannot ground an owned globe rocket")
	var offer: Dictionary = BenchLists._rocket(panel.world)[0]
	assert_eq(offer.id, "rocket_tier")
	assert_eq(offer.max, 4)
	assert_eq(offer.desc, tr(str(RocketTiers.def(4).desc)))
	assert_false(str(RocketTiers.def(4).desc).contains("instant hops"))
	for label: Node in panel.find_children("*", "Label", true, false):
		assert_false(str(label.text).contains("Cargo pods x"), "no retired pod schedule")
	assert_true(offer.act.call())
	assert_eq(RocketTiers.tier(), 4)
	assert_true("pods" in ShipTiers.parts_for(ShipTiers.look()))
	Homeward.state().drive = 5
	assert_true("pods" in ShipTiers.parts_for(ShipTiers.look()))
	assert_eq(BenchLists._rocket(panel.world).size(), 1)
	assert_eq(RocketTiers.tier(), 4, "a paid hull stays paid after fitting the drive")
