extends GutTest
## Deterministic search counts on the real crew. CPU timings vary by host.

const HOME := 100
const AWAY := 3000


class CountingGrid extends SphereGrid:
	var distances := 0

	func distance_m(a: int, b: int) -> float:
		distances += 1
		return super.distance_m(a, b)


class CountingCrew extends SphereCrew:
	var probes := 0

	func wants(role: String, c: int) -> bool:
		probes += 1
		return super.wants(role, c)


var grid: CountingGrid
var crew: CountingCrew
var _currency: Dictionary
var _stats: Dictionary
var _flags: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	grid = CountingGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_currency = GameState.currencies
	_stats = GameState.stats
	_flags = GameState.flags
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = CountingCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.rings = 8
	crew.cells.junk.fill(0.0)


func after_each() -> void:
	GameState.currencies = _currency
	GameState.stats = _stats
	GameState.flags = _flags
	GameState._income_log = _income
	SphereCrew.active = _active


func test_exhaustion_is_shared_only_with_the_same_yard_and_job() -> void:
	crew.cells.set_junk(AWAY, 1.0)
	var lake := grid.neighbors(HOME)[0]
	crew.cells.set_state(lake, 5)
	crew.cells.set_junk(lake, 1.0)
	assert_eq(crew.claim_dirty(HOME, HOME), -1)
	var first := crew.probes
	assert_gt(first, 50)
	for c: int in grid.cells_around(HOME, 3):
		assert_eq(crew.claim_dirty(c, HOME), -1)
	assert_eq(crew.probes, first, "no additional ground search for the other cleaners")
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "skim"), lake)
	assert_eq(crew.claim_dirty(AWAY, AWAY), AWAY)


func test_a_dropped_claim_is_available_immediately_even_with_every_other_bot_waiting() -> void:
	crew.cells.set_junk(HOME, 1.0)
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "clean", "one"), HOME)
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "clean", "two"), -1)
	crew.release(HOME)
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "clean", "two"), HOME)
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "clean", "one"), -1)
	var target := grid.neighbors(HOME)[1]
	crew.cells.set_junk(target, 0.75)
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "clean", "one"), target)


func test_painting_and_retrying_an_unstuck_job_cannot_starve_workers() -> void:
	crew._skip[HOME] = 0.49
	crew.cells.set_junk(HOME, 0.7)
	assert_eq(crew.claim_dirty(HOME, HOME), -1)
	crew.run_far(0.5, 0.25)
	assert_eq(crew.claim_dirty(HOME, HOME), HOME)
	assert_eq(crew.claim_dirty(HOME, HOME), -1)
	var target := grid.neighbors(HOME)[1]
	crew.cells.junk[target] = 1.0  # geometry restored without a per-cell event
	crew.set_zone_cell("clean", target, true)
	assert_eq(crew.claim_dirty(HOME, HOME), target)
	crew.clear_zone("clean")
	assert_eq(crew.claim_dirty(HOME, HOME), -1)
	crew.from_dict(crew.to_dict())
	assert_ne(crew.claim_dirty(HOME, HOME), -1, "Continue resets both the job and its search")


func test_an_idle_fleet_picks_up_new_work_once_and_keeps_hauling() -> void:
	for i: int in 18:
		crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(2.0, 0.25)
	var neighbor := grid.neighbors(HOME)[0]
	crew.cells.set_junk(HOME, 0.5)
	crew.cells.set_junk(neighbor, 0.5)
	crew.run_far(1.0, 0.25)
	assert_true(crew.is_claimed(HOME))
	assert_true(crew.is_claimed(neighbor))
	var occupied := 0
	for u: Dictionary in crew.units:
		if int(u.job) >= 0:
			occupied += 1
	assert_eq(occupied, 2)
	crew.run_far(180.0, 0.5)
	assert_eq(crew.cells_cleaned(), 2)
	assert_gt(crew.cashed, 0.0)
	assert_true(crew.bales.is_empty())


func _open(c: int) -> bool:
	return crew.cells.state[c] != 5 and not crew.blocked.has(c)


func test_first_local_jobs_use_the_same_paths_and_share_the_existing_search_buffers() -> void:
	var routes := grid.cells_around(HOME, 4)
	var expected := SpherePath.astar_grid(grid, HOME, routes[-1], _open, 6000)
	assert_gt(expected.size(), 2)
	var capacity := SpherePath._seen.size()
	assert_gte(capacity, grid.cell_count())
	for c: int in routes:
		assert_eq(crew.route(HOME, c), SpherePath.astar_grid(grid, HOME, c, _open, 6000))
	assert_true(crew._pocket.is_empty(), "a short job never surveys the entire town")
	assert_eq(SpherePath._seen.size(), capacity)
	assert_eq(SpherePath._g.size(), capacity)
	assert_eq(SpherePath._came.size(), capacity)
	assert_eq(SpherePath._closed.size(), capacity)


func test_local_route_uses_the_long_detour_when_the_small_search_runs_out() -> void:
	var goal := grid.cells_around(HOME, 6)[-1]
	assert_lt(grid.distance_m(HOME, goal), SphereCrew.LOCAL_ROUTE_M)
	# A wall around the fourth ring. The only exit is opposite the job.
	var inside := grid.cells_around(HOME, 4)
	var exit := -1
	for c: int in grid.cells_around(HOME, 5):
		if inside.has(c):
			continue
		crew.blocked[c] = true
		if exit < 0 or grid.distance_m(goal, c) > grid.distance_m(goal, exit):
			exit = c
	crew.blocked.erase(exit)
	assert_true(SpherePath.astar_grid(grid, HOME, goal, _open, SphereCrew.LOCAL_EXPANSIONS).is_empty())
	var expected := SpherePath.astar_grid(grid, HOME, goal, _open, 6000)
	assert_true(expected.has(exit))
	assert_eq(crew.route(HOME, goal, "haul"), expected)
	assert_true(crew._pocket.is_empty(), "two joined hexes are no closed pocket, so nothing is kept")
	assert_true(crew._loose_to.is_empty(), "the short search cannot mark a legal route as blocked")


func _make_island() -> int:
	var island := grid.cells_around(HOME, 4)[-1]
	var second := grid.neighbors(island)[0]
	for c: int in [island, second]:
		for nb: int in grid.neighbors(c):
			if nb != island and nb != second:
				crew.cells.set_state(nb, 5)
	return island


func test_a_local_island_still_needs_a_skimmer() -> void:
	var island := _make_island()
	assert_lt(grid.distance_m(HOME, island), SphereCrew.LOCAL_ROUTE_M)
	assert_true(crew.route(HOME, island).is_empty())
	assert_true(crew.route(island, HOME, "haul").is_empty())
	assert_false(crew.route(HOME, island, "skim").is_empty())


func test_a_first_pickup_only_surveys_the_next_junction_and_resumes_at_the_right_yard() -> void:
	var near := grid.neighbors(HOME)[0]
	var driver := crew.spawn("haulbug", 0, HOME, HOME)
	crew.bales.append({"id": 1, "cell": near, "value": 10.0, "claimed": ""})
	assert_eq(crew.bales_waiting(HOME), 1)
	var roads: Dictionary = crew._land[HOME]
	assert_eq(roads.size(), grid.neighbors(HOME).size() + 1, "all turns at the junction remain available")
	var next := grid.cells_around(AWAY, 5)[-1]
	crew.bales.append({"id": 2, "cell": next, "value": 20.0, "claimed": ""})
	crew.transfer(driver, AWAY)
	crew.run_far(90.0, 0.25)
	assert_eq(driver.log.hauled, 1.0)
	assert_eq(crew.bales.size(), 1)
	assert_eq(crew.bales[0].id, 1)
	assert_eq(roads.size(), grid.neighbors(HOME).size() + 1, "the other yard has its own pending turns")
	var later := grid.cells_around(HOME, 7)[-1]
	crew.bales.append({"id": 3, "cell": later, "value": 15.0, "claimed": ""})
	assert_eq(crew.bales_waiting(HOME), 2)
	assert_true(roads.has(later), "the first search continued")
	assert_lt(roads.size(), grid.cells_around(HOME, 9).size())
	crew.transfer(driver, HOME)
	crew.run_far(130.0, 0.25)
	assert_eq(driver.log.hauled, 3.0)
	assert_true(crew.bales.is_empty())


func test_an_island_requires_a_complete_search_but_nearby_jobs_and_saved_regions_match() -> void:
	var island := _make_island()
	var land := SphereWork.region(grid, crew.cells, HOME, crew.rings)
	var first := grid.neighbors(HOME)[0]
	assert_true(crew.can_haul(HOME, first))
	var reached := crew.filter_land(HOME, land)
	assert_false(reached.has(island))
	assert_true(reached.has(first))
	assert_false(crew._frontiers.has(HOME), "the island exhausted every possible road")
	var fresh := CountingCrew.new()
	fresh.visuals = false
	add_child_autofree(fresh)
	fresh.setup(grid, crew.cells, null, crew.surface, SphereSwarm.new(crew.surface))
	fresh.hub_cell = HOME
	fresh.depot_cell = HOME
	fresh.rings = crew.rings
	var one_pass := fresh.haul_land(HOME)
	assert_true(one_pass == crew.haul_land(HOME))
	var order := PackedInt32Array()
	for c: int in land:
		if one_pass.has(c):
			order.append(c)
	assert_eq(reached, order, "away crews clean the same eligible cells in the same order")
	crew.cells.set_junk(island, 1.0)
	crew.cells.set_junk(first, 0.5)
	assert_eq(crew.claim_dirty(HOME, HOME), first)
	assert_false(crew.can_haul(HOME, island))


func test_a_clean_coast_defers_the_haul_map_until_real_island_debris_returns() -> void:
	var island := _make_island()
	var lake := grid.neighbors(island)[1]
	crew.cells.set_junk(lake, 0.75)
	var bot := crew.spawn("scoopie", 0, HOME, HOME)
	assert_false(crew._find_job(bot))
	assert_eq(bot.idle, "zone clean")
	assert_true(crew._land.is_empty(), "water alone needs no ground survey")
	assert_eq(crew.claim_dirty(HOME, HOME, -1, "skim"), lake)
	crew.cells.set_junk(island, 0.6)
	assert_false(crew._find_job(bot))
	assert_eq(bot.idle, "islands")
	assert_false(crew.can_haul(HOME, island))
	crew.cells.set_junk(island, 0.0)
	assert_false(crew._find_job(bot))
	assert_eq(bot.idle, "zone clean")


func test_a_new_bale_still_reaches_the_scale_in_an_empty_yard() -> void:
	crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(1.0, 0.25)
	assert_true(crew._land.is_empty())
	crew.bales.append({"id": 1, "cell": grid.neighbors(HOME)[1], "value": 10.0, "claimed": ""})
	crew.run_far(30.0, 0.25)
	assert_true(crew._land.has(HOME))
	assert_true(crew.bales.is_empty())
	assert_gt(crew.cashed, 0.0)


func test_distant_streaming_keeps_a_clean_yard_asleep_until_its_own_retry() -> void:
	var island := _make_island()
	var bot := crew.spawn("scoopie", 0, HOME, HOME)
	crew.run_far(0.25, 0.25)
	crew.cells.set_junk(AWAY, 0.7)
	crew.cells.set_flag(AWAY, SphereCells.F_NEAR)
	assert_true(crew._empty_work[HOME].has("clear_land"))
	# A bulk restore bypasses the normal single-cell event.
	crew.cells.junk[island] = 0.7
	crew.run_far(3.25, 0.25)
	assert_eq(bot.idle, "islands")
	assert_false(crew._empty_work[HOME].has("clear_land"))


func test_empty_yard_rechecks_the_cells_without_rebuilding_the_search() -> void:
	var first := grid.neighbors(AWAY)[0]
	var second := grid.neighbors(AWAY)[1]
	for role: String in ["clean", "skim"]:
		crew._inside.clear()  # a cold search: the yard disc is cached across searches
		grid.distances = 0
		assert_eq(crew.claim_dirty(AWAY, AWAY, -1, role), -1)
		assert_gt(grid.distances, 100)
		crew._t += 5.0
		grid.distances = 0
		assert_eq(crew.claim_dirty(first, AWAY, -1, role), -1)
		assert_lt(grid.distances, 3, "no new flood when the yard is empty")
		# Bulk terrain edits can bypass the wake signal. The retry must find
		# them and use the new worker's position for the nearest job.
		if role == "skim":
			crew.cells.state[first] = 5
			crew.cells.state[second] = 5
		crew.cells.junk[first] = 0.8
		crew.cells.junk[second] = 0.7
		crew._t += 5.0
		assert_eq(crew.claim_dirty(second, AWAY, -1, role), second)
		crew.cells.junk[first] = 0.0
		crew.cells.junk[second] = 0.0
		crew.release(second)


func test_finished_paint_keeps_the_order_without_repeating_the_zone_search() -> void:
	var cell := grid.neighbors(AWAY)[0]
	crew.set_zone_cell("clean", cell, true)
	assert_eq(crew.claim_dirty(AWAY, AWAY), -1)
	grid.distances = 0
	for i: int in 12:
		assert_eq(crew.claim_dirty(AWAY, AWAY, -1, "clean", "worker", i % 2 == 0), -1)
	assert_lt(grid.distances, 3)
	assert_true(crew.zone_for("clean", AWAY).has(cell))
	crew.cells.set_junk(AWAY, 0.9)
	crew.cells.set_junk(cell, 0.2)
	assert_eq(crew.claim_dirty(AWAY, AWAY), cell, "paint still wins over nearer jobs")
	assert_eq(crew.claim_dirty(AWAY, AWAY), AWAY)
	crew.release(cell)
	crew.release(AWAY)
	assert_eq(crew.claim_dirty(cell, AWAY, -1, "clean", "other", false), AWAY,
		"a worker outside the call leaves the closer painted job to the called crew")
	assert_eq(crew.claim_dirty(AWAY, AWAY), cell)
