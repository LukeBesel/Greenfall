extends GutTest
## An order may wait for work, but a preview must leave every real job free.

const HOME := 100
const HOME_ONLY := [{"cell": HOME}]

class CountingCrew extends SphereCrew:
	var probes := 0
	var releases := 0

	func wants(role: String, c: int) -> bool:
		probes += 1
		return super.wants(role, c)

	func release(c: int) -> void:
		releases += 1
		super.release(c)


var grid: SphereGrid
var far: int
var crew: CountingCrew
var _previous: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	far = grid.cell_at(-grid.centers[HOME])


func before_each() -> void:
	_previous = [GameState.orbit, SphereCrew.active]
	GameState.orbit = {}
	crew = autofree(CountingCrew.new())
	crew.visuals = false
	crew.max_near = 0
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, SphereSurface.new(grid.radius_m))
	crew.hubs = PackedInt32Array([HOME, far])
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.rings = 8
	crew.cells.junk.fill(0.0)


func after_each() -> void:
	GameState.orbit = _previous[0]
	SphereCrew.active = _previous[1]


func test_only_eligible_yards_and_free_jobs_count_without_reserving_anything() -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	var edge := grid.cells_around(far, SiteManager.REGION_RINGS)[-1]
	crew.cells.set_junk(edge, 1.0)
	assert_false(crew.can_employ(sites, "scoopie"))
	HubPlan.state(1)["woken"] = true
	assert_false(crew.can_employ(HOME_ONLY, "scoopie"))
	assert_true(crew.can_employ(sites, "scoopie"))
	assert_eq(crew.releases, 0)
	assert_false(crew.is_claimed(edge))
	assert_eq(crew.claim_dirty(far, far, -1, "clean", "Juno"), edge)
	assert_false(crew.can_employ(sites, "scoopie"))
	assert_eq(crew._claimed[edge], "Juno")
	crew.release(edge)
	assert_true(crew.can_employ(sites, "scoopie"))


func test_an_empty_search_is_shared_until_a_new_job_appears() -> void:
	assert_false(crew.can_employ(HOME_ONLY, "scoopie"))
	var first := crew.probes
	assert_gt(first, 0)
	assert_false(crew.can_employ(HOME_ONLY, "scoopie"))
	assert_eq(crew.claim_dirty(HOME, HOME), -1)
	assert_eq(crew.probes, first)
	crew.cells.set_junk(HOME, 0.7)
	assert_true(crew.can_employ(HOME_ONLY, "scoopie"))
	assert_eq(crew.claim_dirty(HOME, HOME), HOME)


func test_a_driver_needs_a_source_or_an_unclaimed_reachable_bale() -> void:
	crew.cells.set_junk(HOME, 0.7)
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"))
	assert_true(crew.can_employ(HOME_ONLY, "multibot"))
	var cleaner := crew.spawn("scoopie", 0, HOME, HOME)
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))
	cleaner.job = crew.claim_dirty(HOME, HOME, -1, "clean", cleaner.name)
	assert_false(crew.can_employ(HOME_ONLY, "scoopie"))
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))
	assert_true(crew.can_employ(HOME_ONLY, "multibot"), "the first driver can meet the final load")
	crew.cells.set_junk(HOME, 0.0)
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"), "Lumi got there first")
	cleaner.hopper = 0.25
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))
	cleaner.hopper = 0.0
	crew.bales.append({"cell": HOME, "claimed": ""})
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))
	assert_eq(crew.bales[0].claimed, "")
	crew.bales[0].claimed = "Tin"
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"))
	assert_eq(crew.bales[0].claimed, "Tin")


func test_islands_and_floating_junk_need_different_jobs() -> void:
	var island := grid.cells_around(HOME, 4)[-1]
	var second := grid.neighbors(island)[0]
	for c: int in [island, second]:
		for nb: int in grid.neighbors(c):
			if nb != island and nb != second:
				crew.cells.set_state(nb, 5)
	crew.cells.set_junk(island, 1.0)
	crew.bales.append({"cell": island, "claimed": ""})
	assert_false(crew.can_employ(HOME_ONLY, "scoopie"))
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"))
	assert_false(crew.can_employ(HOME_ONLY, "multibot"))
	var lake := grid.neighbors(island)[1]
	crew.cells.set_junk(lake, 0.7)
	assert_true(crew.can_employ(HOME_ONLY, "skimmer"))
	assert_false(crew.is_claimed(lake))
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"))
	crew.spawn("skimmer", 0, HOME, HOME)
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))


func test_an_existing_driver_covers_the_final_load_but_not_an_extra_queue() -> void:
	crew.cells.set_junk(HOME, 0.7)
	var cleaner := crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"), "unclaimed work for the crew")
	cleaner.job = crew.claim_dirty(HOME, HOME, -1, "clean", cleaner.name)
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"), "one driver covers the last claimed block")
	crew.cells.set_junk(HOME, 0.0)
	cleaner.hopper = 0.25
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"), "one driver covers the partial load")
	cleaner.hopper = 0.0
	crew.bales.append({"cell": HOME, "claimed": ""})
	assert_false(crew.can_employ(HOME_ONLY, "haulbug"), "the driver is free to collect it")
	crew.bales.append({"cell": HOME, "claimed": ""})
	assert_true(crew.can_employ(HOME_ONLY, "haulbug"))


func test_delivery_goes_where_a_bale_will_still_be_free_after_the_drivers_claim(kind: String = use_parameters(["haulbug", "multibot"])) -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.spawn("haulbug", 0, far, far)
	for hub: int in [HOME, far, far]:
		crew.bales.append({"id": crew.bales.size() + 1, "cell": hub, "claimed": "", "value": 12.0})
	assert_false(crew.can_employ(HOME_ONLY, kind))
	assert_true(crew.can_employ(sites, kind))
	var expected_role := "haul" if kind == "haulbug" else "clean"
	assert_eq(BotFabricator.dispatch_target(crew, sites, kind), {"hub": far, "role": expected_role})
	assert_true(BotFabricator.spawn_on_globe(crew, sites, kind, 0))
	var worker: Dictionary = crew.units.back()
	assert_eq(worker.hub, far, "the driver at home can take its only bale")
	assert_eq(worker.role, expected_role)
	assert_eq(crew.bales_waiting(far), 2, "dispatch does not reserve a bale")
	crew.run_far(0.25, 0.25)
	assert_eq(worker.mode, "to_bale")
	assert_eq(crew.bales[2].claimed, worker.name, "the two existing drivers took the first two loads")


func test_driver_follows_the_larger_queue_below_the_warning_until_pickup(changed: bool = use_parameters([false, true])) -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	for hub: int in [HOME, far]:
		crew.spawn("scoopie", 0, hub, hub)
		crew.spawn("haulbug", 0, hub, hub)
	crew.spawn("scoopie", 0, far, far)
	var busy := CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER - 1
	for i: int in 2 + busy:
		crew.bales.append({"id": i + 1, "cell": HOME if i < 2 else far, "claimed": "", "value": 12.0})
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
	assert_eq(crew.bales_waiting(far), busy, "the preview leaves all loads free")
	crew.from_dict(crew.to_dict())
	sites.reverse()
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far, "independent of site order after Continue")
	if changed:
		crew.bales.resize(5)  # Three left at the larger yard during assembly.
		assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
		crew.bales.back().claimed = "Tin"
	assert_true(BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0))
	assert_eq(crew.units.back().hub, HOME if changed else far, "equal loose loads favor the smaller crew")


func test_below_warning_extra_cleaners_do_not_outweigh_a_missing_driver() -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	for hub: int in [HOME, far, far, far]:
		crew.spawn("scoopie", 0, hub, hub)
	for hub: int in [HOME, HOME, far]:
		crew.spawn("haulbug", 0, hub, hub)
	for hub: int in [HOME, HOME, HOME, HOME, HOME, far, far]:
		crew.bales.append({"id": crew.bales.size() + 1, "cell": hub, "claimed": "", "value": 12.0})
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far, "one driver there, two here")


func test_a_waiting_driver_yields_to_uncovered_pickups_at_a_busier_yard() -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	for hub: int in [HOME, far]:
		crew.cells.set_junk(hub, 1.0)
		crew.cells.set_junk(grid.neighbors(hub)[0], 1.0)
		crew.spawn("scoopie", 0, hub, hub)
	var driver := crew.spawn("haulbug", 0, HOME, HOME)
	for i: int in 3:
		crew.spawn("haulbug", 0, far, far)
	# Bus Depot had one driver and no bales. Fairground had three and 21.
	for i: int in 21:
		crew.bales.append({"id": i + 1, "cell": far, "claimed": "", "value": 12.0})
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, HOME, "let the new arrival check first")
	crew.run_far(0.25, 0.25)
	assert_eq(driver.idle, "no bales")
	assert_eq(crew.bales_waiting(far), 18)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
	# A third yard with two fresh drivers would win a pairwise comparison
	# against the busy yard, but lose to the single waiting driver.
	var third := grid.cell_at(SphereMath.any_perpendicular(grid.centers[HOME]))
	crew.hubs.append(third)
	crew.cells.set_junk(third, 1.0)
	for model: String in ["scoopie", "haulbug", "haulbug"]:
		crew.spawn(model, 0, third, third)
	sites.append({"cell": third})
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
	sites.reverse()
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
	assert_eq(crew.bales_waiting(far), 18, "the preview leaves the pickups free")
	for i: int in 2:
		crew.bales.append({"id": 22 + i, "cell": HOME, "claimed": "", "value": 12.0})
		assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far if i == 0 else HOME,
			"one bale is covered, a second needs a driver")
	crew.bales.pop_back()
	crew.run_far(1.0, 1.0)
	assert_eq(driver.mode, "to_bale")
	assert_eq(crew.bales_waiting(HOME), 0)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far,
		"the first driver just claimed the last pickup")


func test_paid_worker_still_prefers_a_covered_bale_to_an_empty_yard(kind: String = use_parameters(["haulbug", "multibot"])) -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.spawn("haulbug", 0, far, far)
	crew.bales.append({"id": 1, "cell": far, "claimed": "", "value": 12.0})
	assert_false(crew.can_employ(sites, kind), "no fresh purchase")
	assert_true(BotFabricator.spawn_on_globe(crew, sites, kind, 0))
	assert_eq(crew.units.back().hub, far, "finish the order that was paid before work ran out")
	assert_eq(crew.bales[0].claimed, "")


func test_paid_driver_only_prefers_a_covered_partial_load_when_no_open_work_remains() -> void:
	var sites := [{"cell": HOME}, {"cell": far}]
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.spawn("haulbug", 0, far, far)
	var cleaner := crew.spawn("scoopie", 0, far, far)
	cleaner.hopper = 0.25
	assert_false(crew.can_employ(sites, "haulbug"))
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, far)
	# Now the larger crew has a spare bale. It should win despite its size.
	for i: int in 2:
		crew.spawn("scoopie", 0, HOME, HOME)
		crew.bales.append({"id": i + 1, "cell": HOME, "claimed": "", "value": 12.0})
	assert_true(crew.can_employ(sites, "haulbug"))
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, HOME)
