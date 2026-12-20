extends GutTest
## Claude 2 block C266-C270 (Rime recovery): fixture checks on production predicates that back the
## live runs in docs/claude2/C266.md. The profile is kept in memory (never written).

var _keep: Array
var _profile: Dictionary
var _rime_leave: Dictionary


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true),
		GameState.upgrades.duplicate(true), SaveManager.slot]
	_profile = CradleMode.profile.duplicate(true)
	_rime_leave = (Homeward.planet_def(3)["leave"] as Dictionary).duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	Homeward.hud_override = -1.0
	var lv: Dictionary = Homeward.planet_def(3)["leave"]
	lv.clear()
	lv.merge(_rime_leave)
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.upgrades = _keep[3]
	SaveManager.slot = _keep[4]


func _on_rime() -> void:
	Homeward.make_planet_world(3)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	assert_eq(Homeward.current_planet(), 3, "fixture stands on Rime")


## C266: the arrival kit pays for the first Heater with Ice alone, and the Heater travels.
func test_c266_kit_pays_heater_one_and_it_travels() -> void:
	var kit := Homeward.arrival_kit(3)
	var cost := Economy.cost_for_n("heater", 1).to_float()
	assert_eq(cost, 1200.0, "Heater I costs 1,200 Ice")
	assert_true(float(kit.get("cubes", 0.0)) >= cost, "the 10,000 Ice kit affords it")
	assert_true(bool(Economy.upgrade_defs["heater"].get("travels", false)), "the Heater is portable gear")


## C267: the Bot Bay (bench tier 2) waits for the tower and one hex; the kit crew is over the base-1 cap.
func test_c267_bay_gate_and_kit_over_cap() -> void:
	var bay := BenchTiers.def(2)
	assert_eq(str(bay.get("build", "")), "bot_bay", "tier 2 is the Bot Bay build (Build tab, not a bench row)")
	assert_eq(bay.get("requires"), [["tower", 1], ["stat", "hexes_cleaned", 1]])
	var scoopies := 0
	for r: Variant in Homeward.arrival_kit(3).get("robots", []):
		scoopies += 1 if str(r) == "scoopie" else 0
	# Observation O-C267-1 pinned as a fact: 4 cleaners land against 3 robots per crew at base 1.
	assert_eq(scoopies, 4, "Rime kit: 4 Scoopies")
	assert_eq(Fleet.crew_cap_at(1), 3, "base level 1: 3 robots per crew")
	assert_true(scoopies > Fleet.crew_cap_at(1), "the kit lands a cleaning crew over cap")


## C268: portable gear keeps the best level across worlds, never lowers it, never carries hub upgrades.
func test_c268_travel_upgrades_keep_best_level() -> void:
	var tide := {"tread_speed": 0}
	assert_true(CradleMode._keep_travel_upgrades({"tread_speed": 1}, tide), "Rime's Tread I raises Tidewell's")
	assert_eq(int(tide["tread_speed"]), 1)
	var better := {"tread_speed": 3}
	assert_false(CradleMode._keep_travel_upgrades({"tread_speed": 1}, better), "never lowers")
	assert_eq(int(better["tread_speed"]), 3)
	var hub := {}
	assert_false(CradleMode._keep_travel_upgrades({"belt_speed": 4}, hub), "hub upgrades stay home")
	assert_true(hub.is_empty())
	var cap := {}
	CradleMode._keep_travel_upgrades({"heater": 99}, cap)
	assert_eq(int(cap["heater"]), Economy.upgrade_max("heater"), "clamped to the upgrade's max")


## C270: the isolated 45 % fixture opens at exactly 45 % (with SHARE_EPS) and not one cell below.
func test_c270_fixture_45_gate_edges() -> void:
	_on_rime()
	assert_almost_eq(Homeward.leave_pct(3), 0.15, 1e-9, "pinned default 15 %")
	(Homeward.planet_def(3)["leave"] as Dictionary)["pct"] = 0.45
	var st: Dictionary = Homeward.state()["pct"]
	st["rime"] = 0.4499
	assert_false(Homeward.leave_ready(3), "44.99 % stays shut")
	assert_string_contains(Homeward.departure_blocker(3), "45%")
	assert_string_contains(Homeward.departure_blocker(3), "(44% now)")
	st["rime"] = 0.45 - 0.5e-10
	assert_true(Homeward.leave_ready(3), "within SHARE_EPS of 45 % opens")
	st["rime"] = 0.45
	assert_true(Homeward.leave_ready(3))
	assert_eq(Homeward.departure_blocker(3), "")
	assert_true(Homeward.cap_for(3) >= 0.45, "no tech cap below the 45 % gate on Rime (cap %.2f)" % Homeward.cap_for(3))
	assert_true(Homeward.discovered_of(4, [0.0, 0.0, 0.0, 0.45, 0.0], [], [true, true, true, true, false]), "Anvil is found at the fixture's 45 %")
	assert_false(Homeward.discovered_of(4, [0.0, 0.0, 0.0, 0.4499, 0.0], [], [true, true, true, true, false]), "not below it")
	Homeward.state()["drive"] = 6
	assert_eq(Homeward.reach_blocker(4, 6, [0.0, 0.0, 0.0, 0.45, 0.0]), "", "charted and in Mk VI range")
