extends GutTest
## The survey around a woken Verdance yard includes two more rings of land
## than a normal crew search. Both active and away crews can finish it.

const HOME := 100

class CountingCrew extends SphereCrew:
	var probes := 0

	func wants(role: String, c: int) -> bool:
		probes += 1
		return super.wants(role, c)

var _grid: SphereGrid
var _hub: int
var _globe: OrbitPlanet
var _sites: SiteManager
var _crews: OrbitCrews
var _team: CountingCrew
var _previous: Array


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_hub = _grid.cell_at(-_grid.centers[HOME])


func before_each() -> void:
	_previous = [GameState.orbit, SphereCrew.active, GameState.currencies, GameState.stats, GameState._income_log]
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.stats = {}
	GameState._income_log = []
	GameState.orbit = {}
	_globe = autofree(OrbitPlanet.new())
	_globe.grid = _grid
	_globe.cells = SphereCells.new(_grid.cell_count())
	_globe.cells.junk.fill(0.0)
	_globe.sites = [{"cell": HOME}, {"cell": _hub}]
	_sites = autofree(SiteManager.new())
	_sites.setup(_globe, "verdance", _globe.sites)
	_globe.site_manager = _sites
	_crews = autofree(OrbitCrews.new())
	_crews.setup(_globe)
	_team = autofree(CountingCrew.new())
	_team.visuals = false
	_team.max_near = 0
	_team.setup(_grid, _globe.cells, null, SphereSurface.new(_grid.radius_m))
	_team.hubs = PackedInt32Array([HOME, _hub])
	_team.hub_cell = HOME
	_team.rings = SphereWork.REGION_RINGS
	_crews.crew = _team


func after_each() -> void:
	GameState.orbit = _previous[0]
	SphereCrew.active = _previous[1]
	GameState.currencies = _previous[2]
	GameState.stats = _previous[3]
	GameState._income_log = _previous[4]


func _wake() -> void:
	HubPlan.state(1)["woken"] = true
	_sites.set_built(1)


func _forecast(seconds: float) -> Dictionary:
	var saved := {"planet_id": "verdance", "robots": _team.to_dict(), "crew_regions": _crews.region_summary(_sites)}
	return RemoteProgress.estimate(RemoteProgress.globe_snapshot({}, saved), {"away_s": seconds})


func test_wake_opens_the_last_two_survey_rings_with_the_same_forecast_and_rate() -> void:
	var inside := _grid.cells_around(_hub, 16)[-1]
	var next := _grid.cells_around(_hub, 17)[-1]
	var edge := _grid.cells_around(_hub, 18)[-1]
	var outside := _grid.cells_around(_hub, 19)[-1]
	for c: int in [inside, next, edge, outside]:
		_globe.cells.set_junk(c, 1.0)
	_team.spawn("scoopie", 0, _hub, _hub)
	_team.spawn("haulbug", 0, _hub, _hub)
	assert_eq(_forecast(3600).cells, 1.0, "an unfinished yard keeps its normal crew range")
	_wake()
	var all := _forecast(3600)
	assert_eq(all.cells, 3.0, "the forecast expands even after a pre-wake save")
	var seconds := 1.5 * SphereWork.UNITS_PER_CELL / (RemoteProgress.factor() * CrewRate.unit_rate("scoopie", 0))
	var first := _crews.catch_up(seconds, RemoteProgress.factor())
	assert_eq(first.cleaned_land, PackedInt32Array([inside]))
	assert_almost_eq(float(_globe.cells.junk[next]), 0.5, 0.00001)
	assert_true(_globe.cells.is_dirty(edge))
	var last := _crews.catch_up(3600, RemoteProgress.factor())
	assert_eq(last.cleaned_land, PackedInt32Array([next, edge]))
	assert_almost_eq(float(first.cubes + last.cubes) * RemoteProgress.away_trade_mult("verdance", []), float(all.cubes), 0.001)  # [O021]
	assert_eq(_sites.planet_fraction(), 1.0)
	assert_true(_globe.cells.is_dirty(outside))
	assert_eq(_crews.catch_up(3600, RemoteProgress.factor()).cells, 0)


func test_full_survey_still_needs_a_cleaner_and_a_dry_route() -> void:
	var island := _grid.cells_around(_hub, 18)[-1]
	for c: int in _grid.neighbors(island):
		_globe.cells.set_state(c, 5)
	var reachable := _grid.cells_around(_hub, 18)[-20]
	_globe.cells.set_junk(island, 1.0)
	_globe.cells.set_junk(reachable, 1.0)
	_wake()
	assert_eq(_crews.catch_up(3600).cells, 0, "no hires")
	_team.spawn("haulbug", 0, _hub, _hub)
	assert_eq(_crews.catch_up(3600).cells, 0, "empty forks cannot clean")
	_team.spawn("scoopie", 0, _hub, _hub)
	assert_eq(_forecast(3600).cells, 1.0)
	assert_eq(_crews.catch_up(3600).cleaned_land, PackedInt32Array([reachable]))
	assert_true(_globe.cells.is_dirty(island))


func test_local_work_in_the_outer_rings_leaves_only_the_unscooped_share_to_the_crew() -> void:
	var one := _grid.cells_around(_hub, 17)[-1]
	var two := _grid.cells_around(_hub, 18)[-1]
	_globe.cells.set_junk(one, 1.0)
	_globe.cells.set_junk(two, 1.0)
	_globe.field = SphereField.new(_grid, SphereTerrain.new(_grid, 4471), _globe.cells)
	_team.spawn("scoopie", 0, _hub, _hub)
	_team.spawn("haulbug", 0, _hub, _hub)
	_wake()
	var before := _forecast(3600)
	assert_eq(before.cells, 2.0)
	_crews.work_cell(one, 0.0)
	_crews.work_cell(two, 0.5)
	var after := _forecast(3600)
	assert_eq(after.cells, 1.0)
	assert_almost_eq(float(after.units), float(before.units) * 0.25, 0.001)
	var arrival := _crews.catch_up(3600, RemoteProgress.factor())
	assert_eq(arrival.cleaned_land, PackedInt32Array([two]))
	assert_almost_eq(float(arrival.cubes) * RemoteProgress.away_trade_mult("verdance", []), float(after.cubes), 0.001)  # [O021]


## [o039] Robots stay on their own planet, so every world's crews reach every counted cell of their sections
## (18 rings), the home section too when it has no Bellford crossing (Ochre, pre-river Verdance saves).
## Was Verdance-only: Ochre's crews worked 15 rings and its away % stopped at 68% (docs/opus/O039.md).
## Water inside the rings (the lake) is never claimed.
func test_the_extra_land_reaches_every_counted_section_on_every_planet_but_not_the_lake() -> void:
	var shore := _grid.cells_around(_hub, 18)[-1]
	var lake := _grid.cells_around(_hub, 18)[-20]
	var home_edge := _grid.cells_around(HOME, 18)[-1]
	_globe.cells.set_state(lake, 5)
	_wake()
	_team.spawn("scoopie", 0, HOME, HOME)
	_team.spawn("scoopie", 0, _hub, _hub)
	_team.spawn("skimmer", 0, _hub, _hub)
	for pid: String in ["ochre", "verdance"]:
		for c: int in [shore, home_edge]:
			_globe.cells.set_state(c, 0)  # dirty again for the second world
		for c: int in [shore, lake, home_edge]:
			_globe.cells.set_junk(c, 1.0)
		_sites.planet_id = pid
		_globe.planet_id = pid
		_team.planet_id = pid
		var got: Array = Array(_crews.catch_up(3600).cleaned_land)
		got.sort()
		var want: Array = [shore, home_edge]
		want.sort()
		assert_eq(got, want, "%s: the woken yard's and the home section's ring-18 land" % pid)
		assert_eq(_globe.cells.junk[lake], 1.0, "%s: the lake stays" % pid)
	_sites.planet_id = "verdance"
	_globe.planet_id = "verdance"
	_team.planet_id = "verdance"


func _farthest(rings: int) -> int:
	var far := _hub
	for c: int in _grid.cells_around(_hub, rings):
		if _grid.distance_m(c, _hub) > _grid.distance_m(far, _hub):
			far = c
	return far


func test_active_crew_finishes_the_last_counted_street_and_sells_at_its_own_yard() -> void:
	var edge := _farthest(SiteManager.REGION_RINGS)
	var outside := _farthest(SiteManager.REGION_RINGS + 1)
	assert_gt(_grid.distance_m(edge, _hub), _team.region_m())
	_globe.cells.set_junk(edge, 0.15)
	_globe.cells.set_junk(outside, 1.0)
	_sites.nearest = 1  # keepers cannot finish this yard while Lumi is here
	var cleaner := _team.spawn("scoopie", 0, _hub, _hub)
	var driver := _team.spawn("haulbug", 0, _hub, _hub)
	_team.tick(0.25)
	assert_eq(cleaner.job, -1, "the unfinished landmark keeps its original range")
	_wake()
	_team.tick(1.0)
	assert_eq(cleaner.job, edge, "the wake invalidates even a recent empty search")
	assert_lt(_sites.planet_fraction(), 1.0, "the crew still has to drive and work")
	for i: int in 1200:
		_team.tick(0.5)
		if _team.cashed > 0.0:
			break
	assert_eq(_sites.planet_fraction(), 1.0)
	assert_eq(cleaner.log.cells, 1.0)
	assert_gt(driver.log.hauled, 0.0)
	assert_gt(_team.cashed, 0.0)
	assert_eq(_team.hub_log[_hub].cubes, _team.cashed)
	assert_true(_globe.cells.is_dirty(outside))
	assert_eq(_crews.catch_up(3600).cells, 0, "nothing left to credit twice")


func test_all_towns_awake_prioritizes_counted_streets_but_keeps_extra_work_and_orders() -> void:
	_wake()
	var counted := _grid.neighbors(_hub)[0]
	# Part of ring 19 lies inside the crew's ordinary pickup radius.
	var extra := -1
	for c: int in _grid.cells_around(_hub, SiteManager.REGION_RINGS + 1):
		if not _sites.counts_for_pct(c, true) and _grid.distance_m(c, _hub) < _team.region_m():
			extra = c
			break
	assert_gte(extra, 0, "a reachable street outside the survey")
	if extra < 0:
		return
	_globe.cells.set_junk(counted, 1.0)
	_globe.cells.set_junk(extra, 1.0)
	assert_true(_sites.counts_for_pct(counted, true))
	assert_eq(_team.claim_dirty(extra, _hub, -1, "clean", "Early"), extra,
		"keep taking nearby work while towns are still asleep")
	_team.release(extra)
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site))["woken"] = true
	assert_eq(_team.claim_dirty(extra, _hub, -1, "clean", "First"), counted,
		"drive back to the last counted street even when parked on other work")
	assert_eq(_team.claim_dirty(extra, _hub, -1, "clean", "Second"), extra,
		"the other cleaner can still work while the last street is claimed")
	_team.release(counted)
	_team.release(extra)
	_team.set_zone_cell("clean", extra, true)
	assert_eq(_team.claim_dirty(counted, _hub), extra, "an explicit order still wins")
	_team.release(extra)
	_team.clear_zone("clean")
	_globe.cells.set_flag(_hub, SphereCells.F_HUB)
	_globe.cells.set_junk(_hub, 1.0)
	assert_false(_sites.counts_for_pct(_hub, true))
	assert_eq(_team.claim_dirty(_hub, _hub), counted, "skip uncounted hub ground inside the survey")


func test_waiting_crew_shares_the_full_sweep_and_reclaims_a_released_edge_job() -> void:
	_wake()
	var edge := _farthest(SiteManager.REGION_RINGS)
	assert_eq(_team.claim_dirty(_hub, _hub), -1)
	var swept := _team.probes
	for i: int in 32:
		assert_eq(_team.claim_dirty(_hub, _hub), -1)
	assert_eq(_team.probes, swept, "one survey for every idle cleaner in this yard")
	assert_true(_team._land.is_empty(), "a clean yard needs no road map")
	_globe.cells.set_junk(edge, 0.5)
	assert_eq(_team.claim_dirty(_hub, _hub), edge)
	assert_eq(_team.claim_dirty(_hub, _hub), -1)
	_team.release(edge)
	assert_eq(_team.claim_dirty(_hub, _hub), edge)


func test_extra_range_keeps_ground_workers_off_islands_and_skimmers_in_their_old_range() -> void:
	var island := _farthest(SiteManager.REGION_RINGS)
	for c: int in _grid.neighbors(island):
		_globe.cells.set_state(c, 5)
		_globe.cells.set_junk(c, 1.0)
	_globe.cells.set_junk(island, 1.0)
	_team.rings = 12  # put the survey corners beyond even the extra 60 m for haulers
	_wake()
	var cleaner := _team.spawn("scoopie", 0, _hub, _hub)
	assert_false(_team._find_job(cleaner))
	assert_eq(cleaner.idle, "islands")
	assert_eq(_team.claim_dirty(_hub, _hub, -1, "skim"), -1)
	var shore := _farthest(SiteManager.REGION_RINGS - 2)
	assert_gt(_grid.distance_m(shore, _hub), _team.region_m() + 60.0)
	_globe.cells.set_junk(shore, 1.0)
	assert_true(_team.can_haul(_hub, shore))
	assert_eq(_team.claim_dirty(_hub, _hub), shore)


func test_builder_sends_the_cleaner_to_the_last_open_street_without_reserving_it() -> void:
	_wake()
	var edge := _farthest(SiteManager.REGION_RINGS)
	_globe.cells.set_junk(edge, 0.15)
	_team.spawn("haulbug", 0, HOME, HOME)
	_team.spawn("scoopie", 0, _hub, _hub)
	_team.spawn("haulbug", 0, _hub, _hub)
	assert_true(BotFabricator.spawn_on_globe(_team, _globe.sites, "scoopie", 0))
	assert_eq(_team.units.back().hub, _hub, "the empty home yard has a driver but no junk")
	assert_false(_team.is_claimed(edge))
	assert_eq(_team.claim_dirty(_hub, _hub, -1, "clean", "First"), edge)
	assert_true(BotFabricator.spawn_on_globe(_team, _globe.sites, "scoopie", 0))
	assert_eq(_team.units.back().hub, HOME, "if nothing is open the paid order still pairs with a driver")
	assert_true(_team.is_claimed(edge), "another cleaner keeps its job")


func test_builder_distinguishes_lake_work_from_a_last_bale_on_clean_ground() -> void:
	_wake()
	_team.spawn("scoopie", 0, HOME, HOME)
	_team.spawn("scoopie", 0, _hub, _hub)
	_team.spawn("haulbug", 0, _hub, _hub)
	var lake := _grid.neighbors(_hub)[0]
	_globe.cells.set_state(lake, 5)
	_globe.cells.set_junk(lake, 1.0)
	assert_true(BotFabricator.spawn_on_globe(_team, _globe.sites, "skimmer", 0))
	assert_eq(_team.units.back().hub, _hub)
	assert_false(_team.is_claimed(lake))
	_globe.cells.set_junk(lake, 0.0)
	_team.bales.append({"id": 1, "cell": _hub, "claimed": ""})
	assert_true(BotFabricator.spawn_on_globe(_team, _globe.sites, "haulbug", 0))
	assert_eq(_team.units.back().hub, _hub, "the small home yard has no load to sell")
	assert_eq(_team.bales[0].claimed, "")
	_team.bales[0].claimed = "First"
	_team.units[0].hopper = 0.5
	assert_true(BotFabricator.spawn_on_globe(_team, _globe.sites, "haulbug", 0))
	assert_eq(_team.units.back().hub, HOME, "a partial hopper will make one final load")
