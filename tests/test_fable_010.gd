extends GutTest
## F010: long random Fabricator campaigns against a reference ledger. Report: docs/fable/F010.md.

const Campaign := preload("res://systems/fable/f010/campaign.gd")

var _grid: SphereGrid
var _terrain: SphereTerrain
var _keep: Array


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)


func before_each() -> void:
	_keep = [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log, GameState.upgrades]


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.currencies = _keep[1]
	GameState.stats = _keep[2]
	GameState._income_log = _keep[3]
	GameState.upgrades = _keep[4]


const SEEDS := 150
const OPS := 400


func test_random_campaigns_agree_with_the_reference_ledger() -> void:
	var kinds := {}
	var total_ops := 0
	var cover := {}
	for sd: int in SEEDS:
		var ops := Campaign.make_ops(1000 + sd, OPS)
		var r: Dictionary = Campaign.new(_grid, _terrain, self).run(ops)
		total_ops += ops.size() if int(r.index) < 0 else int(r.index) + 1
		for k: String in r.seen:
			cover[k] = int(cover.get(k, 0)) + int(r.seen[k])
		if int(r.index) >= 0:
			var code := str(r.fault).substr(0, 1)
			if not kinds.has(code):
				var short := Campaign.shrink(_grid, _terrain, self, ops.slice(0, int(r.index) + 1), code)
				kinds[code] = short
				gut.p("seed %d fault at op %d: %s" % [1000 + sd, int(r.index), r.fault])
				gut.p("  shortest (%d ops): %s" % [short.size(), str(short)])
	gut.p("%d operations checked over %d campaigns, fault kinds: %s" % [total_ops, SEEDS, str(kinds.keys())])
	gut.p("paths taken: %s" % str(cover))
	assert_eq(kinds.size(), 0, "no campaign diverges from the ledger")
	for k: String in cover:
		assert_gt(int(cover[k]), 20, "the campaigns really exercise: " + k)


## The harness has to be able to fail: a planted one-cube leak at delivery must be caught
## and shrunk to a handful of operations.
func test_ledger_catches_and_shrinks_a_planted_leak() -> void:
	var ops := Campaign.make_ops(1003, OPS)
	var leak := func(_model: String, _price: Dictionary) -> void:
		GameState.currencies["cubes"] = BigNum.from_float(GameState.get_currency("cubes").to_float() - 1.0)
	EventBus.fabricator_order_paid.connect(leak)
	var r: Dictionary = Campaign.new(_grid, _terrain, self).run(ops)
	var short: Array = []
	if int(r.index) >= 0:
		short = Campaign.shrink(_grid, _terrain, self, ops.slice(0, int(r.index) + 1), "W")
	EventBus.fabricator_order_paid.disconnect(leak)
	assert_gte(int(r.index), 0, "the leak is seen")
	assert_string_starts_with(str(r.fault), "W")
	gut.p("planted leak: seen at op %d, shrunk to %d ops: %s" % [int(r.index), short.size(), str(short)])
	assert_lte(short.size(), 3, "an unpaused line and one tick are enough to show it")
