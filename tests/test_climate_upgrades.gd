extends GutTest
## Fit weather gear at a workbench, fly with it and revisit older local saves.
## Travel with a null tree runs the actual arrival kit without loading a scene.

const Ways := preload("res://tests/support/ways.gd")

const AC := "air_conditioner"
const HEAT := "heater"
var _state: Dictionary
var _profile: Dictionary
var _income: Array[Vector2]
var _previous: Array


func before_each() -> void:
	_state = GameState.to_dict()
	_profile = CradleMode.profile
	_income = GameState._income_log.duplicate()
	_previous = [CradleMode.persist, SaveManager.slot, Economy.planet["name"], Homeward.hud_override,
		PlanetCfg.current, HubPlan.active_planet]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = 0.0
	PlanetCfg.current = "verdance"
	HubPlan.active_planet = "verdance"
	GameState.new_game()
	Research.reload()


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _previous[0]
	SaveManager.slot = _previous[1]
	Economy.planet["name"] = _previous[2]
	Homeward.hud_override = _previous[3]
	PlanetCfg.current = _previous[4]
	HubPlan.active_planet = _previous[5]
	GameState.from_dict(_state)
	GameState._income_log = _income
	Research.reload()
	HubPlan.reload()


func _row(id: String) -> Dictionary:
	for row: Dictionary in BenchLists.upgrades(null):
		if row["id"] == id:
			return row
	return {}


func _arrive(id: String) -> void:
	Homeward.hud_override = 0.0
	assert_true(Homeward.travel_to_planet(Homeward.planet_index(id), null))
	PlanetCfg.current = id
	HubPlan.active_planet = id
	assert_true(UpgradesScreen.tab_visible("patch"))
	assert_eq(GameState.stats["upgrades_bought"], 0, "travelling never counts as a new purchase")


func test_workbench_sells_protection_before_the_exposed_trip() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(10000.0)
	Homeward.hud_override = Homeward.leave_pct(0) - 0.001
	for id: String in [AC, HEAT]:
		assert_true(_row(id).is_empty(), "keep the opening workbench clear")
		assert_eq(Economy.buy_upgrade(id, 0), 0)
		assert_eq(Economy.resistance(id), 0.0)
	Homeward.hud_override = Homeward.leave_pct(0)
	assert_lt(Homeward.drive(), 5)
	var kit: Dictionary = _row(AC)
	assert_eq(kit["state"], "ready")
	assert_eq(kit["table"][1][1], "0%")
	assert_eq(kit["table"][2][1], "65%")
	assert_eq(Economy.max_affordable(AC), 1, "Buy Max cannot skip the Anvil chart")
	assert_true(kit["act"].call())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 10000.0 - kit["price"]["cubes"], 0.01)
	assert_eq(Economy.resistance(AC), 0.65)
	assert_eq(Economy.buy_upgrade(AC), 0)
	assert_string_contains(_row(AC)["requires"], "Anvil")
	assert_true(_row(HEAT).is_empty())


func test_both_levels_have_real_local_prices_and_travel_with_lumi() -> void:
	var previous_slot: Dictionary = GameState.to_dict()
	_arrive("ochre")
	assert_eq(_row(AC)["state"], "short", "a landing starts from nothing: a missed one is earned here")
	GameState.currencies["cubes"] = BigNum.from_float(100000.0)
	assert_eq(_row(AC)["state"], "ready")
	assert_eq(Economy.buy_upgrade(AC, 0), 1)
	assert_eq(Economy.resistance(AC), 0.65)
	GameState.upgrades["tread_speed"] = 3
	GameState.upgrades["belt_speed"] = 3
	_arrive("tidewell")
	assert_eq(Economy.resistance(AC), 0.65)
	assert_eq(GameState.level_of("tread_speed"), 3, "Lumi's treads travel with the cooler")
	assert_eq(GameState.level_of("belt_speed"), 0, "the conveyor stays at its yard")
	assert_true(_row(HEAT).is_empty())
	Homeward.hud_override = Homeward.leave_pct(2)
	Ways.told()
	GameState.currencies["cubes"] = BigNum.from_float(100000.0)
	assert_eq(_row(HEAT)["state"], "ready")
	assert_eq(Economy.buy_upgrade(HEAT, 0), 1, "only the first level before the first Rime wake")
	_arrive("rime")
	assert_eq(Economy.resistance(HEAT), 0.65)
	assert_string_contains(_row(HEAT)["requires"], "Rime")
	assert_eq(Economy.buy_upgrade(HEAT), 0)
	GameState.currencies["cubes"] = BigNum.from_float(100000.0)
	HubPlan.wake("rime", int(HubPlan.entries("rime")[1]["site"]))
	var second: Dictionary = _row(HEAT)
	assert_eq(second["state"], "ready")
	assert_eq(second["table"][1][1], "65%")
	assert_eq(second["table"][2][1], "100%")
	assert_true(second["act"].call())
	assert_eq(Economy.resistance(HEAT), 1.0)
	assert_eq(_row(AC)["state"], "locked")
	Homeward.hud_override = Homeward.leave_pct(3)
	assert_eq(_row(AC)["state"], "ready")
	_arrive("anvil")
	GameState.currencies["cubes"] = BigNum.from_float(100000.0)
	assert_true(_row(AC)["act"].call())
	for id: String in [AC, HEAT]:
		assert_eq(Economy.resistance(id), 1.0)
		assert_eq(_row(id)["state"], "done")
		assert_eq(_row(id)["action"], "", "no third tier")
		assert_eq(Economy.buy_upgrade(id), 0)
	CradleMode.bank()
	CradleMode.profile = CradleMode.from_dict(CradleMode.to_dict())
	CradleMode.profile["current"] = 0
	GameState.from_dict(previous_slot)
	CradleMode.restore_locker()
	CradleMode.restore_locker()
	for id: String in [AC, HEAT]:
		assert_eq(GameState.level_of(id), 2, "older slots inherit the best level once")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.stats["upgrades_bought"], 0)


func test_inherited_tools_show_which_levels_are_fitted_at_a_level_one_landing() -> void:
	GameState.upgrades = {"lift_strength": 2, "baler": 1, "compartment_size": 6, "tread_speed": 1,
		"scoop_width": 3, "hover_jets": 1, "auto_compactor": 1, "magnet_arm": 2}
	_arrive("ochre")
	assert_false(Economy.is_unlocked("hover_jets"), "the new yard has not reached level two")
	for id: String in ["lift_strength", "baler", "hover_jets"]:
		var paid := _row(id)
		assert_eq(paid.state, "done", id)
		assert_eq(paid.requires, "")
		assert_eq(paid.action, "")
		assert_eq(paid.price, {})
		assert_eq(paid.table.size(), 2, "no fictitious next level or price")
		assert_false(paid.act.call())
	var switch := _row("auto_compactor")
	assert_eq(switch.state, "ready", "a paid press can be switched off here")
	assert_true(switch.setting)
	assert_eq(switch.requires, "")
	assert_eq(switch.price, {})
	assert_eq(switch.table.size(), 2)
	assert_eq(switch.table[1][1], "On")
	assert_eq(Economy.buy_upgrade("auto_compactor", 1), 0, "still fully owned")
	var arm := _row("magnet_arm")
	assert_eq(arm.lv, 2)
	assert_eq(arm.state, "locked", "a further arm level still waits for base two")
	assert_string_contains(arm.requires, "2")
	assert_gt(Economy.stat("magnet_radius"), 0.0, "the current arm still works")
	assert_false(arm.act.call())
	assert_eq(GameState.level_of("magnet_arm"), 2)
	assert_eq(GameState.stats.upgrades_bought, 0)


func test_restore_preserves_newer_local_levels_and_only_carries_travel_gear() -> void:
	CradleMode.profile["travel_upgrades"] = {AC: 1, HEAT: 1, "tread_speed": 6, "belt_speed": 2}
	GameState.upgrades[AC] = 2
	CradleMode.restore_locker()
	assert_eq(GameState.level_of(HEAT), 1)
	assert_eq(GameState.level_of(AC), 2)
	assert_eq(GameState.level_of("tread_speed"), 6)
	assert_eq(GameState.level_of("belt_speed"), 0)


func test_fitted_auto_bale_mode_travels_without_selling_or_rebuying_the_tool() -> void:
	assert_false(Pace.set_automatic_press(true), "no free press")
	GameState.upgrades = {"baler": 1, "compartment_size": 6, "auto_compactor": 1}
	assert_true(Pace.automatic_press())
	var paid := _row("auto_compactor")
	assert_true(paid.act.call())
	assert_false(paid.act.call(), "stale input cannot reverse the selection")
	assert_false(Pace.automatic_press())
	assert_eq(_row("auto_compactor").tag, "Off")
	assert_eq(_row("auto_compactor").action, "Turn Auto Bale on")
	assert_eq(GameState.stats.upgrades_bought, 0)
	var parked := GameState.to_dict()
	_arrive("ochre")
	CradleMode.profile = CradleMode.from_dict(CradleMode.to_dict())
	assert_false(Pace.automatic_press(), "the profile remembers the hand setting")
	assert_eq(GameState.level_of("auto_compactor"), 1)
	var local := GameState.get_currency("cubes").to_float()
	assert_true(_row("auto_compactor").act.call())
	assert_true(Pace.automatic_press())
	assert_eq(GameState.get_currency("cubes").to_float(), local)
	assert_eq(GameState.stats.upgrades_bought, 0)
	CradleMode.bank()
	CradleMode.profile = CradleMode.from_dict(CradleMode.to_dict())
	CradleMode.profile["current"] = 0
	GameState.from_dict(parked)
	CradleMode.restore_locker()
	assert_true(Pace.automatic_press(), "the parked world cannot replace the later choice")
	assert_eq(_row("auto_compactor").action, "Press by hand")
	assert_true(_row("auto_compactor").act.call())
	assert_false(Pace.automatic_press())
	CradleMode.profile = CradleMode.from_dict(CradleMode.to_dict())
	assert_false(Pace.automatic_press(), "the profile keeps the final hand setting")
