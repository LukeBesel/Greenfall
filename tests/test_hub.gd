extends GutTest

var _cur: Dictionary
var _flags: Dictionary
var _world: Dictionary


class Yard extends Node:
	var hub: Hub


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}
	GameState.currencies = {}
	_world = GameState.world
	GameState.world = {}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.world = _world


func test_upgrade_needs_materials() -> void:
	var hub := Hub.new()
	add_child_autofree(hub)
	GameState.add_currency("cubes", BigNum.from_float(10000))
	assert_false(hub.upgrade(), "no sheet metal yet")
	var cost: Dictionary = hub.level_def(2).get("cost", {})
	for k: String in cost:
		if k != "cubes":
			GameState.add_currency(k, BigNum.from_float(float(cost[k])))
	assert_true(hub.upgrade())
	assert_eq(hub.level, 2)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 10000.0 - float(cost.get("cubes", 0.0)), 0.01)
	assert_gt(hub.sell_mult(), 0.0)


func test_scrubber_requires_level_and_scales() -> void:
	var hub := Hub.new()
	add_child_autofree(hub)
	for k: String in Currencies.IDS:  # [money]
		GameState.add_currency(k, BigNum.from_float(1.0e6))
	assert_false(hub.build_scrubber(), "locked at level 1")
	hub.upgrade()
	var m0: float = hub.scrubber_cost_mult()
	assert_true(hub.build_scrubber())
	assert_gt(hub.scrubber_cost_mult(), m0)


func test_each_scrubber_charges_the_exact_whole_workbench_quote() -> void:
	var yard := Yard.new()
	yard.hub = Hub.new()
	yard.add_child(yard.hub)
	add_child_autofree(yard)
	yard.hub.level = 2
	for price: float in [1200.0, 2160.0, 3888.0, 6999.0, 12598.0, 22675.0]:
		GameState.currencies["cubes"] = BigNum.from_float(price - 0.1)
		var row := HubBuilds.entry(yard, "air_scrubber")
		assert_eq(row.cost, {"cubes": price})
		assert_false(row.reason.is_empty())
		assert_false(yard.hub.build_scrubber())
		GameState.currencies["cubes"] = BigNum.from_float(price + 0.25)
		assert_true(HubBuilds.entry(yard, "air_scrubber").reason.is_empty())
		assert_true(yard.hub.build_scrubber())
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.25, 0.000001)
	assert_eq(yard.hub.scrubbers, 6)
	assert_false(yard.hub.build_scrubber())
