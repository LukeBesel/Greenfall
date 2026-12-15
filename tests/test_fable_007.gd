extends GutTest
## F007: the demand estimator (systems/fable/f007/demand.gd) on a real SphereCrew.
## Report and tables: docs/fable/F007.md, tools/fable/f007/compare.gd.

const Arena := preload("res://systems/fable/f007/yard_arena.gd")
const Demand := preload("res://systems/fable/f007/demand.gd")
const Compare := preload("res://tools/fable/f007/compare_run.gd")

const HUB := 100
const ALLOWED: Array[String] = ["scoopie", "haulbug"]

var _grid: SphereGrid
var _keep: Array


func before_all() -> void:
	_grid = Arena.new_grid()


func before_each() -> void:
	_keep = [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log, GameState.upgrades]
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.currencies = _keep[1]
	GameState.stats = _keep[2]
	GameState._income_log = _keep[3]
	GameState.upgrades = _keep[4]


func _yard(layout: Dictionary) -> Arena:
	var a := Arena.new()
	add_child_autofree(a.build(_grid, layout))
	a.seed_bales(layout)
	return a


func _row(a: Arena, limits: Dictionary = {}) -> Dictionary:
	return Demand.survey(a.crew, a.sites, limits)[0]


func test_empty_clean_yard_asks_for_nothing() -> void:
	var a := _yard({"hubs": [HUB], "rings": 6, "dirt": {}})
	assert_eq(Demand.choose(a.crew, a.sites, ALLOWED).type, "", "no ground, no bales: wait")


func test_a_new_yard_starts_with_a_cleaner_then_a_driver() -> void:
	var a := _yard({"hubs": [HUB], "rings": 6, "dirt": {HUB: 5}})
	assert_eq(Demand.choose(a.crew, a.sites, ALLOWED).type, "scoopie")
	a.run(240.0, 1e9, 0, ["scoopie"], func(_x: Arena) -> String: return "")
	var row := _row(a)
	assert_eq(int(row.cleaners), 1)
	assert_gt(int(row.waiting), 0, "the lone cleaner leaves bales")
	assert_eq(Demand.choose(a.crew, a.sites, ALLOWED).type, "haulbug", "bales with no driver")


func test_loose_pile_counts_only_past_what_idle_drivers_take() -> void:
	var layout := {"hubs": [HUB], "rings": 6, "dirt": {}, "bales": {HUB: 3}}
	var a := _yard(layout)
	assert_gt(float(Demand.gains(_row(a)).haul), 0.0, "a pile and nobody to fetch it")
	a.crew.spawn("haulbug", 0, HUB, HUB)
	var row := _row(a)
	assert_eq(int(row.idle_drivers), 1)
	assert_eq(int(row.waiting), 3)
	assert_eq(float(Demand.gains(row).haul), 0.0, "one idle fork holds all three")
	assert_eq(Demand.choose(a.crew, a.sites, ALLOWED).type, "")


func test_claimed_and_carried_bales_are_in_flight_not_waiting() -> void:
	var a := _yard({"hubs": [HUB], "rings": 6, "dirt": {}, "bales": {HUB: 4}})
	var driver := a.crew.spawn("haulbug", 0, HUB, HUB)
	a.crew.bales[0].claimed = str(driver.name)
	a.crew.bales[1].claimed = str(driver.name)
	driver.carry = [10.0]
	var row := _row(a)
	assert_eq(int(row.waiting), 2)
	assert_eq(int(row.claimed), 2)
	assert_eq(int(row.carried), 1)
	assert_eq(int(row.idle_drivers), 0, "a loaded driver is not idle")


func test_a_full_local_crew_takes_no_delivery() -> void:
	var a := _yard({"hubs": [HUB], "rings": 6, "dirt": {HUB: 5}, "bales": {HUB: 40}})
	a.crew.spawn("scoopie", 0, HUB, HUB)
	assert_ne(Demand.choose(a.crew, a.sites, ALLOWED).type, "")
	var g := Demand.gains(_row(a, {HUB: 1}))
	assert_eq(float(g.haul), 0.0)
	assert_eq(float(g.clean), 0.0)
	assert_eq(Demand.choose(a.crew, a.sites, ALLOWED, {HUB: 1}).type, "", "the only yard is full")


func test_nearly_finished_ground_gets_no_extra_cleaner() -> void:
	var a := _yard({"hubs": [HUB], "rings": 6, "dirt": {HUB: 1}})
	for i: int in 3:
		a.crew.spawn("scoopie", 0, HUB, HUB)
	a.crew.spawn("haulbug", 0, HUB, HUB)
	var row := _row(a)
	assert_true(bool(row.open_clean), "ground is left")
	assert_eq(float(Demand.gains(row).clean), 0.0, "6 hexes among 4 cleaners is under the payback time")


func test_longer_hauls_lower_what_a_driver_can_move() -> void:
	var near := _yard({"hubs": [HUB], "rings": 12, "dirt": {HUB: 3}})
	near.crew.spawn("scoopie", 0, _grid.cells_around(HUB, 2)[-1], HUB)
	var far := _yard({"hubs": [HUB], "rings": 12, "dirt": {HUB: 11}, "dirt_from": {HUB: 8}})
	far.crew.spawn("scoopie", 0, _grid.cells_around(HUB, 10)[-1], HUB)
	var a := _row(near)
	var b := _row(far)
	assert_gt(float(b.haul_m), float(a.haul_m) * 2.0)
	assert_lt(float(b.per_driver), float(a.per_driver) * 0.8)


func test_survey_changes_nothing() -> void:
	var a := _yard({"hubs": [HUB, 3000], "rings": 6, "dirt": {HUB: 3, 3000: 4}, "bales": {HUB: 9}})
	a.run(300.0, 1e9, 0, ["scoopie", "haulbug", "scoopie"], func(_x: Arena) -> String: return "")
	var before := JSON.stringify(a.crew.to_dict())
	for i: int in 3:
		Demand.choose(a.crew, a.sites, ALLOWED)
	assert_eq(JSON.stringify(a.crew.to_dict()), before)


## The three layouts of the report, one seed each: the estimator must at least match the
## mix the game uses today on value at the scale, and beat it on two.
func test_estimator_beats_the_fixed_mix_on_three_layouts() -> void:
	var runner: Compare = add_child_autofree(Compare.new())
	var all := Compare.policies()
	var wins := 0
	for name_: String in Compare.LAYOUTS:
		var fixed := runner.run_one(_grid, Compare.LAYOUTS[name_], all["fixed 2:1 + work gate (game today)"])
		var est := runner.run_one(_grid, Compare.LAYOUTS[name_], all["demand estimator"])
		gut.p("%s: fixed %.1f (done %s), estimator %.1f (done %s)" % [name_, fixed.cashed, fixed.done_at, est.cashed, est.done_at])
		assert_gte(float(est.cashed), float(fixed.cashed) - 0.5, name_)
		assert_lt(float(est.waiting_bale_s), float(fixed.waiting_bale_s) * 1.25, name_ + ": bales do not wait much longer")
		var sooner := float(est.done_at) >= 0.0 and (float(fixed.done_at) < 0.0 or float(est.done_at) < float(fixed.done_at))
		if float(est.cashed) > float(fixed.cashed) + 0.5 or sooner:
			wins += 1
	assert_eq(wins, 3, "more at the scale, or the same sooner, on every layout")
