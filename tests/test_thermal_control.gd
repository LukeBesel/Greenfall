extends GutTest

const ControlUnit = preload("res://systems/thermal_control.gd")

class Ground extends Node:
	var sky_director: SkyDirector
	var field: HexField

var old_flags: Dictionary
var old_upgrades: Dictionary
var old_pid: String


func before_each() -> void:
	old_flags = GameState.flags
	old_upgrades = GameState.upgrades
	old_pid = PlanetCfg.current
	GameState.flags = {}
	GameState.upgrades = {}


func after_each() -> void:
	GameState.flags = old_flags
	GameState.upgrades = old_upgrades
	PlanetCfg.current = old_pid


func test_mild_worlds_have_a_clear_dock_and_no_boost_cost() -> void:
	for id in ["verdance", "tidewell", "testworld"]:
		var unit := ControlUnit.new()
		unit.configure(id)
		unit.advance(600.0, true, true, 1.0, 0.0, 1.0, false, false, 0.0)
		assert_false(unit.needs_gauge())
		assert_eq(unit.load_fraction, 0.0)


func test_ochre_has_cool_nights_while_anvil_has_furnaces() -> void:
	var unit := ControlUnit.new()
	unit.configure("ochre")
	assert_eq(unit.module, "air_conditioner")
	unit.advance(40.0, true, false, 0.0, 0.0, 0.0, false, false, 0.0)
	assert_eq(unit.load_fraction, 0.0)
	unit.advance(40.0, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_true(unit.needs_gauge())
	assert_gt(unit.load_fraction, ControlUnit.WARN)
	assert_eq(unit.reset_left, 0.0)
	unit.advance(15.0, true, false, 1.0, 1.0, 0.0, false, false, 0.0)
	assert_eq(unit.load_fraction, 0.0)
	unit.configure("anvil")
	unit.advance(40.0, true, false, 0.0, 0.0, 0.0, false, false, 0.0)
	assert_gt(unit.load_fraction, ControlUnit.WARN)


func test_rest_and_restoration_both_allow_continued_work() -> void:
	var unit := ControlUnit.new()
	unit.configure("anvil")
	unit.advance(23.0, false, true, 1.0, 0.0, 0.0, false, false, 0.0)
	var loaded := unit.load_fraction
	assert_gt(loaded, 0.36)
	unit.advance(2.0, false, false, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_lt(unit.load_fraction, loaded)
	unit.advance(9.0, true, true, 1.0, 0.0, 0.0, false, true, 0.0)
	assert_eq(unit.load_fraction, 0.0)


func test_winter_heats_up_with_work_and_boost() -> void:
	var unit := ControlUnit.new()
	unit.configure("rime")
	assert_eq(unit.module, "heater")
	unit.advance(30.0, false, false, 1.0, 0.0, 0.0, false, false, 0.0)
	var calm := unit.load_fraction
	unit.advance(10.0, false, true, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_lt(unit.load_fraction, calm)
	unit.advance(10.0, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_eq(unit.load_fraction, 0.0)
	unit.advance(30.0, false, false, 0.0, 0.0, 1.0, false, false, 0.0)
	assert_gt(unit.load_fraction, calm * 2.0)
	var frosty := unit.load_fraction
	unit.advance(3.0, true, false, 0.0, 0.0, 1.0, false, false, 0.0)
	assert_lt(unit.load_fraction, frosty)
	unit.advance(3.0, false, false, 0.0, 0.0, 1.0, true, false, 0.0)
	assert_eq(unit.load_fraction, 0.0)


func test_reset_is_bounded_under_held_input_and_on_continue() -> void:
	var unit := ControlUnit.new()
	unit.configure("anvil")
	for frame in 35 * 60:
		unit.advance(1.0 / 60.0, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_almost_eq(unit.reset_left, 6.0, 0.02)
	assert_ne(unit.readout(), "")
	var resumed := ControlUnit.new()
	resumed.configure("anvil", JSON.parse_string(JSON.stringify(unit.snapshot())))
	assert_almost_eq(resumed.reset_left, unit.reset_left, 0.001)
	resumed.advance(6.1, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
	assert_eq(resumed.reset_left, 0.0)
	assert_false(resumed.needs_gauge())
	resumed.configure("rime", unit.snapshot())
	assert_eq(resumed.load_fraction, 0.0)
	assert_eq(resumed.reset_left, 0.0)


func test_a_crew_base_provides_shelter_only_after_repair() -> void:
	var sm := SiteManager.new()
	autofree(sm)
	sm.sites = [{"transform": Transform3D.IDENTITY}, {"transform": Transform3D(Basis(), Vector3(0, 400, -600))}]
	sm.built = PackedByteArray([1, 0])
	var there := Vector3(0, 405, -613)
	assert_true(ControlUnit.near_station(sm, Vector3(2, 1, 3)))
	assert_false(ControlUnit.near_station(sm, there))
	sm.built[1] = 1
	assert_true(ControlUnit.near_station(sm, there))
	assert_false(ControlUnit.near_station(sm, Vector3(0, 405, -653)))


func test_gear_draws_actual_sky_and_only_the_right_module_protects() -> void:
	var world := Ground.new()
	autofree(world)
	world.sky_director = SkyDirector.new()
	autofree(world.sky_director)
	world.sky_director.snow = 1.0
	world.sky_director.daylight = 0.0
	PlanetCfg.current = "rime"
	GameState.upgrades["air_conditioner"] = 2
	var unit := ControlUnit.new()
	assert_true(unit.tick(20.0, world, Vector3.ZERO, -1, false, false))
	assert_almost_eq(unit.load_fraction, 0.4, 0.001)
	assert_true(GameState.flags.has(ControlUnit.FLAG))
	GameState.upgrades["heater"] = 1
	assert_true(unit.tick(20.0, world, Vector3.ZERO, -1, false, false))
	assert_almost_eq(unit.load_fraction, 0.54, 0.001)
	GameState.upgrades["heater"] = 2
	assert_true(unit.tick(120.0, world, Vector3.ZERO, -1, false, false))
	assert_false(GameState.flags.has(ControlUnit.FLAG))
	assert_false(unit.needs_gauge())
	PlanetCfg.current = "anvil"
	world.sky_director.daylight = 1.0
	unit.tick(120.0, world, Vector3.ZERO, -1, true, true)
	assert_eq(unit.load_fraction, 0.0)
	GameState.upgrades["air_conditioner"] = 0
	assert_false(unit.tick(35.0, world, Vector3.ZERO, -1, true, true))
	assert_true(unit.tick(7.0, world, Vector3.ZERO, -1, true, true))
	assert_true(Once.done("climate_anvil"))


func test_route_advice_matches_installed_protection_before_launch() -> void:
	assert_ne(ControlUnit.forecast("verdance"), "")
	assert_eq(ControlUnit.forecast("testworld"), "")
	assert_ne(ControlUnit.forecast("ochre"), ControlUnit.forecast("anvil"))
	GameState.upgrades["air_conditioner"] = 1
	assert_string_contains(ControlUnit.forecast("anvil"), "65%")
	assert_false(ControlUnit.forecast("rime").contains("65%"))
	GameState.upgrades["heater"] = 2
	assert_string_contains(ControlUnit.forecast("rime"), "100%")
