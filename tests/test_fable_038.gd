extends GutTest
## [F038] The bridge repair lands while the crew holds routes, claims, a half-run road search and
## a painted order: the east bank's work must be selectable at once, with no restart. Real
## SphereCrew on the real Bellford ground; the search is tools/fable/f038/repair_search.gd, the
## report docs/fable/F038.md. No defect was found: these tests keep it that way.
##
## Wide run: F038_WIDE=40 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_038.gd -gexit

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")
const Search := preload("res://tools/fable/f038/repair_search.gd")

var fx: Fixture
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active


func test_a_repair_under_held_routes_matches_a_restart() -> void:
	var search := Search.new(fx, self)
	var held := {}
	for seed_value: int in range(1, 9):
		var r := search.compare(seed_value)
		assert_eq(r.faults, [] as Array[String], "seed %d" % seed_value)
		assert_gt(float(r.live.done_at), 0.0, "seed %d: all east work is done and paid" % seed_value)
		assert_almost_eq(float(r.live.paid), float(r.restart.paid), 0.001, "seed %d: same pay as after a restart" % seed_value)
		for m: String in r.live.modes:
			held[m] = true
	# The eight seeds must really hold routes at the repair, or the test proves nothing.
	for m: String in ["go", "to_bale", "to_depot", "work", "idle"]:
		assert_true(held.has(m), "a robot was in mode %s at a repair" % m)


## The road map of a base is flooded a little at a time. A repair in the middle of that flood
## must not leave the half-made map of the closed town in use.
func test_a_half_made_road_map_is_dropped_at_the_repair() -> void:
	var crew := fx.crew(self)
	var east := fx.bank_cells(true)
	var west := fx.bank_cells(false)
	var target := east[east.size() / 2]
	fx.globe.cells.junk.fill(0.0)
	fx.globe.cells.state[target] = 0
	fx.globe.cells.junk[target] = 0.15
	fx.town.shares = {"west": 0.25, "east": 0.0}
	assert_true(crew.haul_land(fx.home, west[3]).has(west[3]))
	assert_true(crew._frontiers.has(fx.home), "the flood stopped part way")
	assert_false(crew._island_junk(fx.home))
	crew.bales.append({"id": 1, "cell": target, "dir": fx.globe.grid.centers[target], "value": 9.0, "units": 1.0, "claimed": ""})
	assert_eq(crew.bales_waiting(fx.home), 0)
	assert_eq(crew.claim_dirty(fx.home, fx.home), -1)
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(crew.bales_waiting(fx.home), 1, "the Bot Bay counts the east bale in the same frame")
	assert_true(crew.can_haul(fx.home, target))
	assert_eq(crew.claim_dirty(fx.home, fx.home), target, "the east hex is the next job")
	assert_false(crew.route(fx.home, target).is_empty())
	crew.free()


func test_wide_search_prints_the_table() -> void:
	var n := int(OS.get_environment("F038_WIDE"))
	if n <= 0:
		pass_test("set F038_WIDE=N for the wide run")
		return
	var search := Search.new(fx, self)
	var failed := 0
	var worst_idle_first := 0.0
	var worst_busy_first := 0.0
	var worst_ratio := 0.0
	var modes := {}
	for seed_value: int in range(1, n + 1):
		var r := search.compare(seed_value)
		if not (r.faults as Array).is_empty():
			failed += 1
			print("[f038]   seed %d: %s" % [seed_value, r.faults])
		for m: String in r.live.modes:
			modes[m] = int(modes.get(m, 0)) + int(r.live.modes[m])
		if (r.live.modes as Dictionary).has("idle"):
			worst_idle_first = maxf(worst_idle_first, float(r.live.first_claim))
		else:
			worst_busy_first = maxf(worst_busy_first, float(r.live.first_claim))
		worst_ratio = maxf(worst_ratio, float(r.live.done_at) / maxf(float(r.restart.done_at), 1.0))
	print("[f038] %d of %d seeds fail; robots at the repair by mode %s; first east claim at worst %.1f s with an idle robot, %.1f s with every robot on a held route; live end at worst %.2f x the restart's" % [
		failed, n, modes, worst_idle_first, worst_busy_first, worst_ratio])
	pass_test("table printed")
