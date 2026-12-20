extends GutTest
## O239 reference copy of tests/test_fable_036.gd (fable/verdance-F036-96cf7d7 @ b709506e), paths moved
## to tools/opus/o239/f036 so it runs on 6762a034. Not part of the suite.
## [F036] Work the home crew cannot reach (the east bank while the Wend bridge is down) may not
## take anything from the work it can reach. Real SphereCrew on the real Bellford ground; the
## search and its fault kinds are in tools/fable/f036/preempt_search.gd, the report in
## docs/fable/F036.md.
##
## Wide run with the table the report quotes:
##   F036_WIDE=40 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_036.gd -gexit

const Fixture := preload("res://tools/opus/o239/f036/bank_fixture.gd")
const Search := preload("res://tools/opus/o239/f036/preempt_search.gd")
const Guarded := preload("res://tools/opus/o239/f036/guarded_crew.gd")

## East-bank things with no robot on that bank.
const WORLD: Array[String] = ["east_junk", "east_bales", "east_paint", "reload"]
## Home robots a save put on the east bank.
const STRANDED: Array[String] = ["east_cleaner", "east_driver", "east_loaded"]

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


func test_the_rule_names_only_the_east_bank_and_only_while_the_bridge_is_down() -> void:
	var crew := fx.crew(self)
	var route := crew.crossing
	for c: int in fx.bank_cells(true):
		assert_true(route.cut_off(c))
	assert_true(route.cut_off(route.east_end))
	for c: int in fx.bank_cells(false):
		if route.cut_off(c):
			fail_test("west cell %d is called cut off" % c)
	assert_false(route.cut_off(fx.home))
	assert_false(route.cut_off(route.west_end))
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_false(route.cut_off(route.east_end), "the repair ends it at once, with no restart")
	for c: int in fx.bank_cells(true):
		if route.cut_off(c):
			fail_test("east cell %d stays cut off after the repair" % c)
	crew.free()


## Passes on the unchanged crew: east junk, east bales (crew's and Lumi's), an east paint order
## and a Continue never reach a west robot, both before and after the west bank's own share.
func test_east_bank_work_alone_changes_nothing_for_the_west_crew() -> void:
	var search := Search.new(fx, self)
	for seed_value: int in range(1, 7):
		var extras: Array = WORLD.duplicate()
		if seed_value % 2 == 0:
			extras.append("west_done")
		var r := search.compare(seed_value, extras)
		assert_gt(float(r.control.done_at), 0.0, "seed %d: the control finishes" % seed_value)
		assert_eq(r.faults, [] as Array[String], "seed %d" % seed_value)


## Fails on the unchanged crew (docs/fable/F036.md): a robot the save left on the east bank fails
## every route, and each failure hides its target from the whole crew for 30 s.
func test_stranded_robots_take_nothing_from_the_west_crew_with_the_proposed_rule() -> void:
	var search := Search.new(fx, self, Guarded)
	for seed_value: int in range(1, 7):
		var extras: Array = WORLD + STRANDED
		if seed_value % 2 == 0:
			extras.append("west_done")
		var r := search.compare(seed_value, extras)
		assert_eq(r.faults, [] as Array[String], "seed %d" % seed_value)
		assert_almost_eq(float(r.loaded.paid), float(r.control.paid), 0.001, "seed %d: same pay as the control" % seed_value)


## The loaded return trip: the load waits untouched while the bridge is down, and reaches the
## scale exactly once after the repair, without a restart.
func test_a_stranded_load_is_kept_and_paid_once_after_the_repair() -> void:
	var search := Search.new(fx, self, Guarded)
	for seed_value: int in [3, 4]:
		var p := search.plan(seed_value)
		var r := search.play(p, ["east_loaded", "reload"], 600.0)
		assert_eq(r.faults, [] as Array[String], "seed %d" % seed_value)
		assert_almost_eq(float(r.repair_paid), float(r.repair_min), 0.001, "seed %d: the stranded load, once" % seed_value)


## The shortest trace found: one loaded driver on the east bank, one driver and two bales at home.
func test_shortest_trace_one_stranded_driver_and_two_home_bales() -> void:
	var crew := fx.crew(self, Guarded)
	var west := fx.bank_cells(false)
	var east := fx.bank_cells(true)
	var lost := crew.spawn("haulbug", 0, east[east.size() / 2], fx.home)
	lost["carry"] = [7.0]
	var driver := crew.spawn("haulbug", 0, fx.home, fx.home)
	for i: int in 2:
		var c := west[20 + i * 7]
		crew.bales.append({"id": i + 1, "cell": c, "dir": fx.globe.grid.centers[c], "value": 10.0, "units": 1.0, "claimed": ""})
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	lost = crew.units[0]
	driver = crew.units[1]
	crew.run_far(150.0, 0.5)
	assert_true(crew.bales.is_empty(), "both home bales are collected")
	assert_almost_eq(crew.cashed, 20.0 * Hub.trade_mult(), 0.001)
	assert_eq(lost.carry, [7.0], "the stranded load waits")
	assert_true(crew._skip.is_empty(), "nothing was hidden from the crew")
	assert_eq(driver.log.hauled, 2.0)
	crew.free()


func test_wide_search_prints_the_table() -> void:
	var n := int(OS.get_environment("F036_WIDE"))
	if n <= 0:
		pass_test("set F036_WIDE=N for the wide run")
		return
	for row: Array in [["unchanged crew, east work only", null, WORLD], ["unchanged crew, stranded robots", null, WORLD + STRANDED],
			["proposed rule, stranded robots", Guarded, WORLD + STRANDED]]:
		var search := Search.new(fx, self, row[1])
		var failed := 0
		var never := 0
		var worst := 0.0
		var kinds := {}
		var first := -1
		for seed_value: int in range(1, n + 1):
			var extras: Array = (row[2] as Array).duplicate()
			if seed_value % 2 == 0:
				extras.append("west_done")
			var r := search.compare(seed_value, extras)
			if not (r.faults as Array).is_empty():
				failed += 1
				if first < 0:
					first = seed_value
				for f: String in r.faults:
					kinds[f.get_slice(" ", 0)] = int(kinds.get(f.get_slice(" ", 0), 0)) + 1
			if float(r.loaded.done_at) < 0.0:
				never += 1
			else:
				worst = maxf(worst, float(r.loaded.done_at) - float(r.control.done_at))
		print("[f036] %s: %d of %d seeds fail, %d never finish, worst delay of the rest %.1f s, kinds %s" % [row[0], failed, n, never, worst, kinds])
		if first >= 0:
			print("[f036]   seed %d fails with only %s" % [first, search.minimize(first, (row[2] as Array) + ["west_done"] if first % 2 == 0 else row[2])])
	pass_test("table printed")
