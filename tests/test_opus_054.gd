extends GutTest
## O054: crew scale. Real SphereCrew calls on a level 5 globe (as tests/test_crew_scale.gd).
## Counts are deterministic; no timing is asserted here (see docs/opus/O054.md).

const CountingCrew := preload("res://systems/opus/o054/counting_crew.gd")
const FastCrew := preload("res://systems/opus/o054/fast_search_crew.gd")
const HOME := 100
const AWAY := 3000

var grid: SphereGrid
var _saved: Array = []


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, GameState.flags, GameState._income_log, SphereCrew.active]
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	GameState.flags = _saved[2]
	GameState._income_log = _saved[3]
	SphereCrew.active = _saved[4]


func _crew(script: GDScript, density: float, rng_seed: int) -> SphereCrew:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew: SphereCrew = script.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.rings = 8
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for c: int in grid.cell_count():
		crew.cells.junk[c] = rng.randf_range(0.3, 1.0) if rng.randf() < density else 0.0
		crew.cells.state[c] = 0 if crew.cells.junk[c] > 0.0 else 1
	return crew


func _fleet(crew: SphereCrew, n: int) -> void:
	for i: int in n:
		var hub: int = crew.hubs[i % 2]
		var around := grid.cells_around(hub, 1)
		crew.spawn("haulbug" if i % 4 == 3 else "scoopie", 0, around[i % around.size()], hub, "W%03d" % i)


func _run(crew: SphereCrew, seconds: float, rng_seed: int) -> void:
	seed(rng_seed)
	crew.run_far(seconds, crew.far_every)


func test_candidate_search_keeps_every_claim_and_the_whole_state() -> void:
	var cases := 0
	for density: float in [1.0, 0.2, 0.03, 0.005, 0.0]:
		for n: int in [1, 6, 24, 60]:
			var s := 5400 + n + int(density * 1000.0)
			var a: SphereCrew = _crew(CountingCrew, density, s)
			var b: SphereCrew = _crew(FastCrew, density, s)
			_fleet(a, n)
			_fleet(b, n)
			for step: int in 6:
				_run(a, 20.0, s + step)
				_run(b, 20.0, s + step)
				assert_eq(b.call("state_hash"), a.call("state_hash"), "density %s, %d robots, after %d s" % [density, n, (step + 1) * 20])
			assert_eq(b.call("counts")["searches"], a.call("counts")["searches"], "same number of searches")
			assert_eq(b.call("counts")["wants"], a.call("counts")["wants"], "same cells tested, in the same order")
			cases += 1
			a.free()
			b.free()
	assert_eq(cases, 20)


func test_an_exhausted_yard_answers_a_waiting_fleet_with_one_search() -> void:
	var crew: SphereCrew = _crew(CountingCrew, 0.0, 1)
	_fleet(crew, 40)
	_run(crew, 5.0, 2)
	crew.call("reset_counts")
	_run(crew, 30.0, 3)
	var c: Dictionary = crew.call("counts")
	var region := grid.cells_around(HOME, 9).size()
	# Every idle cleaner asks about every 0.8 s; only retries every ~2 s per yard and job look at cells.
	assert_gt(int(c.searches), 300, "the fleet keeps asking")
	assert_lt(int(c.wants), 2 * 16 * region, "cells tested stay bounded by yard retries, not by robots")
	assert_eq(int(c.found), 0)


func test_one_reopened_cell_costs_at_most_two_full_searches_and_one_claim() -> void:
	var crew: SphereCrew = _crew(CountingCrew, 0.0, 4)
	_fleet(crew, 40)
	_run(crew, 5.0, 5)
	var target := grid.cells_around(AWAY, 3)[-1]
	crew.call("reset_counts")
	crew.cells.set_junk(target, 0.8)
	crew.cells.set_state(target, 0)
	var c: Dictionary = crew.call("counts")
	assert_gte(int(c.invalidations), 1, "the new work wakes its yard")
	_run(crew, 1.0, 6)
	c = crew.call("counts")
	assert_eq(int(c.found), 1, "exactly one robot takes it")
	assert_true(crew.is_claimed(target))
	var region := grid.cells_around(AWAY, 9).size()
	assert_lt(int(c.wants), 3 * region, "one finding search plus one exhausting search, not one per robot")


func test_simultaneous_completions_cost_one_search_each() -> void:
	var crew: SphereCrew = _crew(CountingCrew, 0.6, 7)
	_fleet(crew, 24)
	_run(crew, 30.0, 8)
	var workers: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if u.mode == "work" and int(u.job) >= 0 and u.role == "clean":
			workers.append(u)
	assert_gte(workers.size(), 4, "fixture has a working crew")
	for u: Dictionary in workers:
		crew.cells.set_junk(int(u.job), 0.051)
		crew._left.erase(int(u.job))
	crew.call("reset_counts")
	seed(9)
	crew.run_far(crew.far_every, crew.far_every)
	var c: Dictionary = crew.call("counts")
	assert_eq(int(c.cleaned), workers.size(), "every hex reports clean once")
	assert_eq(int(c.invalidations), 0, "finished claims do not wake empty yards")
	seed(10)
	crew.run_far(crew.far_every, crew.far_every)
	c = crew.call("counts")
	assert_lte(int(c.searches), workers.size() + 2, "one search per freed robot (plus hiring-free retries)")
