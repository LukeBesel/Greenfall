extends GutTest
## A restored planet has one counted block left. Junk beyond the survey
## still exists but clearing it would not advance the Homeward rocket.

const HOME := 100

class Pilot extends Patch:
	func _ready() -> void:
		pass

class Yard extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var field: SphereField
	var objectives: Objectives
	var goals: Goals
	var contracts: Contracts
	var depot: Depot
	var interactables: Interactables

	func bench_pos() -> Vector3:
		return field.hex_center(HOME)

var _prev: Array
var _world: Yard
var _grid: SphereGrid
var _far: int
var _path: PackedInt32Array
var _site: OrbitSites
var _field: SphereField
var _ob: Objectives


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_far = _grid.cell_at(-_grid.centers[HOME])
	_path = SpherePath.astar_grid(_grid, HOME, _far)


func before_each() -> void:
	_prev = [GameState.to_dict(), CradleMode.profile, CradleMode.persist, Homeward.hud_override,
		PlanetCfg.current, HubPlan.active_planet, SphereCrew.active, Bellford.inst]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	PlanetCfg.current = "verdance"
	HubPlan.active_planet = "verdance"
	Homeward.make_planet_world(1)
	Homeward.state().drive = 6
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
		Homeward.state().pct[Homeward.planet_def(k).id] = 1.0
	Homeward.state().pct.verdance = 0.99
	Homeward.techs().append_array(["deep_drill", "heat_core", "tide_pump", "cryo_beacon"])
	GameState.orbit["rocket_owned"] = true
	GameState.flags["rocket_tier"] = 3
	GameState.flags["goals_done"] = ["home_land_1"]
	GameState.upgrades[Pace.UP_LIFT] = 2
	Bellford.inst = null
	Glim.st()["found"] = true
	for i: int in range(1, 10):
		HubPlan.state(i).woken = true
	_world = Yard.new()
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_world)
	_world.patch = Pilot.new()
	_world.add_child(_world.patch)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_ob = autofree(Objectives.new())
	_ob.world = _world
	_ob.revealed = true
	_world.objectives = _ob


func after_each() -> void:
	CradleMode.profile = _prev[1]
	CradleMode.persist = _prev[2]
	Homeward.hud_override = _prev[3]
	PlanetCfg.current = _prev[4]
	HubPlan.active_planet = _prev[5]
	SphereCrew.active = _prev[6]
	Bellford.inst = _prev[7]
	GameState.from_dict(_prev[0])


func _prepare(dirty: Array[int], planet: String = "verdance", extra_site: int = -1) -> void:
	var g: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = g
	g.grid = _grid
	g.terrain = SphereTerrain.new(_grid, 7)
	g.cells = SphereCells.new(_grid.cell_count())
	g.cells.junk.fill(0.0)
	for c: int in dirty:
		g.cells.set_junk(c, 1.0)
	var pads: Array[int] = [HOME, _far]
	if extra_site >= 0:
		pads.append(extra_site)
	for h: int in pads:
		var p := g.terrain.ground(_grid.centers[h])
		g.sites.append({"cell": h, "transform": Transform3D(SphereGrid.frame(p.normalized()), p)})
		g.cells.flags[h] |= SphereCells.F_HUB
	g.field = SphereField.new(_grid, g.terrain, g.cells, 7)
	_field = g.field
	_world.field = _field
	g.site_manager = autofree(SiteManager.new())
	g.site_manager.setup(g, planet, g.sites)
	g.site_manager.built.fill(1)
	_site = autofree(OrbitSites.new())
	_world.orbit.sites = _site
	_site.so = _world.orbit
	_site.sm = g.site_manager
	_site.purpose = autofree(HubPurpose.new())
	_site.purpose.so = _world.orbit
	_site.purpose.sm = _site.sm
	_site.purpose.sites = _site
	_site.rocket_spot = Node3D.new()
	_world.add_child(_site.rocket_spot)
	_park(0)
	Homeward.hud_override = _site.planet_fraction()
	if planet != "verdance":
		_site.purpose.planet = planet
		return
	_ob._refresh_route()
	assert_eq(_ob.current().get("id"), "home_restore")
	_ob._set_survey(_ob.current())


func _park(i: int) -> void:
	_site.sm.nearest = i
	_site.purpose.site = i
	GameState.orbit["rocket_site"] = i
	_site.rocket_spot.global_transform = _site.sm.pad_xf(i)
	_world.patch.global_position = _field.hex_center(int(_site.sm.sites[i].cell))


func _save_for_drive() -> Dictionary:
	# This fixture rewinds the 99% return visit to before first departure.
	# Clear its saved threshold too or the 10–15% jobs are already earned.
	Homeward.state().pct.verdance = 0.0
	Homeward.state().drive = 0
	GameState.flags["goals_done"] = []
	GameState.flags["bench_tier"] = 4
	GameState.currencies["cubes"] = BigNum.from_float(110302.0)
	GameState.currencies["parts"] = BigNum.from_float(5992.0)
	_world.contracts = autofree(Contracts.new())
	_world.contracts.world = _world
	var order := Contracts.make_offer(Contracts.template("scoop"), 3)
	Contracts.accept_slot(order, _world.contracts.live_value(order))
	Contracts.slots().append(order)
	var g: Goals = autofree(Goals.new())
	g.world = _world
	_world.goals = g
	g.load_chain()
	g.chain = g.chain.filter(func(row: Dictionary) -> bool: return row.id == "home_drive_5")
	_ob._refresh_route()
	_ob._set_survey(_ob.current())
	assert_eq(_ob.current().get("id"), "home_drive_5")
	assert_eq(_ob.step_price(), Homeward.next_drive().cost)
	return order


func test_drive_funding_keeps_live_work_in_reach_when_the_current_yard_runs_out() -> void:
	var edge := _grid.cells_around(HOME, 18)[-1]
	var distant := _grid.cells_around(_far, 17)[-1]
	_prepare([edge, distant])
	var job := _save_for_drive()
	assert_string_contains(_ob.current().desc, Contracts.text_of(job))
	assert_eq(_ob.guide_target(), _field.hex_center(edge))
	_field.cells.set_junk(edge, 0.0)
	var hop := _ob.current()
	assert_eq(hop.id, "home_drive_5")
	assert_eq(_ob.step_price(hop), Homeward.next_drive().cost)
	assert_string_contains(hop.desc, _site.site_name(1))
	assert_false(hop.desc.contains(Contracts.text_of(job)), "there is no more work on this block")
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	_park(1)
	assert_eq(_ob.guide_target(), _field.hex_center(distant))
	assert_eq(job.state, "active", "a free flight leaves the same order in place")


func test_last_mk_v_part_routes_from_the_outer_ring_to_a_working_yard() -> void:
	var edge := _grid.cells_around(HOME, 18)[-1]
	var distant := _grid.cells_around(_far, 17)[-1]
	_prepare([edge, distant])
	_save_for_drive()
	var cost: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(float(cost.parts) - 1.0)
	_ob._set_survey(_ob.current())
	assert_eq(_ob.guide_target(), _field.hex_center(edge), "a local clear can pay the last Part")
	_field.cells.set_junk(edge, 0.0)
	_world.patch.carried.append(autofree(JunkCube.new()))
	assert_false(_ob.current().has("_survey_stop"), "finish carrying before travel")
	_world.patch.carried.clear()
	var flight := _ob.current()
	assert_eq(flight.id, "home_drive_5")
	assert_eq(_ob.step_price(flight), cost)
	assert_eq(flight.get("_survey_stop"), _site.site_name(1))
	assert_string_contains(flight.desc, _site.site_name(1))
	assert_false(flight.desc.contains(tr("Fly to %s for more trash to burn.") % _site.site_name(1)))
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	_world.interactables = autofree(Interactables.new())
	_site.hop = autofree(HubHop.new())
	assert_true(_site._register_rocket())
	assert_eq(OrbitSites.boarding_prompt(_world, _site.rocket_spot.global_position), _site.rocket_prompt())
	var row: Dictionary = _site._picker_destinations()[0]
	assert_eq(row.site, 1)
	assert_true(row.get("preferred", false), "the rocket selects the yard on the card")
	_park(1)
	assert_eq(_ob.guide_target(), _field.hex_center(distant))
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	assert_false(_ob.current().has("_launch_work"))
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position, "crew income can finish the bill")


func test_drive_parts_skip_paid_blocks_and_follow_ready_parts_claims_only() -> void:
	var paid := _grid.cells_around(HOME, 16)[-1]
	var distant := _grid.cells_around(_far, 17)[-1]
	var fresh := _grid.cells_around(HOME, 18)[-1]
	_prepare([paid, fresh, distant])
	var job := _save_for_drive()
	var cost: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(float(cost.parts) - 1.0)
	GameState.orbit["hexes_paid"] = {str(paid): true}
	_field.materialize(paid)
	_ob._set_survey(_ob.current())
	assert_false(_ob._hex_ok(paid), "a second cleanup pays no Parts")
	_ob.target_hex = paid
	assert_eq(_ob.guide_target(), _field.hex_center(fresh))
	_field.cells.set_junk(fresh, 0.0)
	job.state = "done"
	job.pay = "cubes"
	assert_eq(_ob.current().get("_survey_stop"), _site.site_name(1))
	var due := job.duplicate(true)
	due.pay = "parts"
	Contracts.slots().append(due)
	assert_false(_ob.current().has("_survey_stop"))
	assert_eq(_ob.current()._launch_work.get("claim_slot"), 1)
	assert_eq(_ob.bench_row(), ["contracts", "claim"])
	assert_eq(_ob.guide_target(), _world.bench_pos())


func test_departure_percentages_keep_their_price_and_follow_the_last_counted_work() -> void:
	var edge := _grid.cells_around(HOME, 18)[-1]
	var remote := _grid.cells_around(_far, 17)
	var dirty: Array[int] = [edge]
	for i: int in 20:
		dirty.append(remote[-1 - i])
	_prepare(dirty)
	_save_for_drive()
	# Leave twenty-one counted blocks in the test survey. A single finished
	# block then leaves the planet below even the first ten-percent target.
	for region: PackedInt32Array in _site.sm.regions:
		for h: int in region:
			if h not in dirty:
				_field.cells.set_state(h, 5)
	var g := _world.goals
	for id: String in ["pct_17", "pct_21", "pct_25"]:
		_park(0)
		_field.cells.set_state(edge, 0)
		_field.cells.set_junk(edge, 1.0)
		g.load_chain()
		g.chain = g.chain.filter(func(row: Dictionary) -> bool: return row.id == id)
		_ob._refresh_route()
		var task := _ob.current()
		_ob._set_survey(task)
		assert_eq(task.id, id)
		assert_eq(_ob.guide_target(), _field.hex_center(edge), "reach the outer rings first")
		_field.cells.set_junk(edge, 0.0)
		var trip := _ob.current()
		assert_eq(trip.text, task.text)
		assert_string_contains(trip.desc, _site.site_name(1))
		assert_eq(_ob.step_price(trip), _ob.step_price(task))
		assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
		_world.patch.carried.append(autofree(JunkCube.new()))
		assert_false(_ob.current().has("_survey_stop"), "finish carrying before travel")
		_world.patch.carried.clear()
		_park(1)
		assert_false(_ob.current().has("_survey_stop"))
		var next: Variant = _ob.guide_target()
		assert_true(next is Vector3 and _grid.cell_at(next) in dirty, "the next leg points to dirty ground")
	_park(0)
	_field.cells.set_junk(dirty[1], 0.0)
	_field.cells.set_junk(dirty[2], 0.0)
	_field.cells.set_junk(dirty[3], 0.0)
	assert_null(_ob.guide_target(), "the crew finished the survey before takeoff")


func test_funding_never_abandons_cargo_or_a_paid_order_to_make_another_trip() -> void:
	_prepare([_grid.cells_around(_far, 17)[-1]])
	var job := _save_for_drive()
	assert_true(_ob.current().has("_survey_stop"))
	_world.patch.carried.append(autofree(JunkCube.new()))
	assert_false(_ob.current().has("_survey_stop"))
	_world.patch.carried.clear()
	_world.patch.prompt = "pick_up"
	assert_false(_ob.current().has("_survey_stop"), "a loose bale is already at hand")
	_world.patch.prompt = ""
	job.state = "done"
	assert_eq(_ob.bench_row(), ["contracts", "claim"])
	assert_eq(_ob.guide_target(), _world.bench_pos())
	GameState.currencies.cubes = BigNum.from_float(float(Homeward.next_drive().cost.cubes))
	assert_false(_ob.current().has("_survey_stop"))
	assert_false(_ob.current().has("_launch_work"))
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)


func test_funding_rechecks_the_last_liftable_piece_without_waiting_for_a_full_clear() -> void:
	var mixed := _grid.cells_around(HOME, 16)[-1]
	_prepare([mixed, _grid.cells_around(_far, 15)[-1]])
	GameState.upgrades[Pace.UP_LIFT] = 1
	_save_for_drive()
	assert_eq(_ob.guide_target(), _field.hex_center(mixed))
	var pieces := _field.materialize(mixed)
	assert_gt(pieces.size(), 1)
	_field.piece_size.fill(Pace.SIZE_LARGE)
	_field.piece_size[pieces[0]] = Pace.SIZE_SMALL
	assert_false(Pace.hex_clearable(_field, mixed))
	assert_eq(_ob.guide_target(), _field.hex_center(mixed), "the small piece can still be sold")
	var before := _field.cells.survey_revision
	_field.remove_piece(pieces[0])
	assert_eq(_field.cells.survey_revision, before)
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	GameState.upgrades[Pace.UP_LIFT] = 2
	assert_eq(_ob.guide_target(), _field.hex_center(mixed), "a better Lift restores local work")


func test_an_unclaimed_bale_in_a_cleared_yard_can_fund_departure_before_a_flight() -> void:
	_prepare([_grid.cells_around(_far, 15)[-1]])
	var origin := _world.patch.global_position
	var east := SphereGrid.frame(origin.normalized()).x
	var depot := Depot.new()
	depot.bare = true
	_world.depot = depot
	_world.add_child(depot)
	depot.global_transform = Transform3D(SphereGrid.frame(origin.normalized()), origin - east * 6.0)
	var reserved := JunkCube.create(BigNum.from_float(5.0), {})
	reserved.set_meta("reserved", true)
	_world.add_child(reserved)
	reserved.global_position = origin + east * 4.0
	var loose := JunkCube.create(BigNum.from_float(7.0), {})
	_world.add_child(loose)
	loose.global_position = origin + east * 8.0
	var job := _save_for_drive()
	assert_eq(_ob.guide_target(), loose.global_position, "leave the hauler's delivery alone")
	assert_false(_ob.current().desc.contains(Contracts.text_of(job)))
	loose.carried = true
	_world.patch.carried.append(loose)
	assert_eq(_ob.guide_target(), depot.global_position)
	_world.patch.carried.clear()
	loose.carried = false
	loose.claimed = true
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	var cost := float(Homeward.next_drive().cost.cubes)
	GameState.currencies["cubes"] = BigNum.from_float(cost - 1.0)
	depot._cash(loose)
	assert_false(_ob.current().has("_survey_stop"))
	assert_false(_ob.current().has("_launch_work"), "the sale closed the gap")
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	loose.free()
	GameState.currencies["cubes"] = BigNum.from_float(cost - 1.0)
	assert_true(_ob.current().has("_survey_stop"), "the sold bale has left the scene")


func test_unsurveyed_scrap_can_pay_for_the_drive_without_giving_extra_credit() -> void:
	var beyond := _grid.cells_around(HOME, 19)[-1]
	var remote := _grid.cells_around(_far, 16)[-1]
	_prepare([remote, beyond])
	_save_for_drive()
	_field.cells.set_junk(remote, 0.0)  # the crew finished the last surveyed block
	var survey := _site.sm.live_counts()
	assert_eq(survey.x, survey.y)
	assert_eq(_ob.guide_target(), _field.hex_center(beyond), "the outskirts can still supply a sale")
	assert_eq(_field.materialized[beyond], 0)
	_field.cells.set_junk(beyond, 0.0)
	assert_eq(_site.sm.live_counts(), survey)
	assert_null(_ob.guide_target())
	assert_ne(_ob.current()._launch_work.cue, "request", "the board still has a job but no local scrap")


func test_last_local_block_outside_the_beam_search_still_has_a_route() -> void:
	var edge := _grid.cells_around(HOME, 18)[-1]
	var beyond := _grid.cells_around(HOME, 19)[-1]
	_prepare([edge, beyond])
	assert_eq(_ob._pick_hex(), -1)
	assert_eq(_ob.guide_target(), _field.hex_center(edge))
	assert_eq(_ob.waypoint_target(), _field.hex_center(edge))
	assert_eq(_field.materialized[edge], 0)
	_field.cells.set_junk(edge, 0.0)
	assert_null(_ob.guide_target(), "the remaining unsurveyed block has no effect")
	assert_null(_ob.waypoint_target())


## Walk away from a landing until the location line changes to a clean town.
## All three remaining blocks are in the yard behind Lumi, past the pickup scan.
func test_last_three_blocks_across_the_yard_boundary(planet: String = use_parameters(["verdance", "ochre", "tidewell", "rime", "anvil"])) -> void:
	var foot := _path[floori(_path.size() * 0.5) - 2]
	var dirty: Array[int] = [_path[-19], _path[-18], _path[-17]]
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	_prepare(dirty, planet)
	_field.terrain.set_noise(0.0, 0.01, 0.0, 0.01)
	_park(1)
	_world.patch.global_position = _field.hex_center(foot)
	_site.purpose.site = -1
	_site.sm.nearest = 0
	_site.rocket_spot.visible = false
	_ob._home_route = {}
	var g: Goals = autofree(Goals.new())
	g.world = _world
	_world.goals = g
	if planet == "verdance":
		g.chain = [{"id": "verdance_return_100", "type": "planet_pct", "target": 1.0, "text": "Clean Verdance to 100%"}]
	else:
		g.chain = PlanetSteps.goals([], planet).filter(func(d: Dictionary) -> bool:
			return d.get("type") == "planet_pct" and d.get("target") == 1.0)
	assert_eq(g.chain.size(), 1, planet)
	_ob._set_survey(_ob.current())
	_ob.situation = _ob.situation_hint(Objectives.EMPTY_S)
	assert_eq(_ob.situation_kind, "scoop", "the card has reached its empty-ground hint")
	assert_false(_ob.situation.is_empty())
	var counts := _site.sm.live_counts()
	assert_eq(counts.y - counts.x, 3)
	var nearby := _grid.cells_around(foot, Objectives.HEX_FAR_RINGS)
	var beam: Waypoint = autofree(Waypoint.new())
	beam.world = _world
	var reach := TargetReach.for_world(_world)
	for h: int in dirty:
		assert_false(nearby.has(h))
		assert_eq(_ob.current().get("_survey_cell"), h, planet)
		assert_false(_ob.current().has("_survey_stop"), "no flight to the yard holding the ship")
		var point := _field.hex_center(h)
		assert_eq(_ob.guide_target(), point)
		beam.set_target(_ob.marker_target())
		assert_true(beam.wants())
		assert_true(beam.points_to(point))
		assert_eq(reach.reach(point), "", "open ground with an exit")
		assert_eq(_field.materialized[h], 0, "do not stream pieces just for the beam")
		_field.cells.set_junk(h, 0.0)  # the crew got there first
	beam.set_target(_ob.marker_target())
	assert_false(beam.wants(), "no stale block or flight after the final clear")
	assert_null(_ob.guide_target())


func test_final_walk_skips_an_island_and_rechecks_an_unlock_without_a_cleanup() -> void:
	var island := _path[15]
	var land := _path[18]
	_prepare([island, land])
	for h: int in _grid.neighbors(island):
		_field.cells.set_state(h, 5)
		_field.hex_water[h] = 1
	_field.locked[land] = true
	assert_null(_ob.waypoint_target())
	_field.unlock(land)
	assert_eq(_ob.waypoint_target(), _field.hex_center(land))
	_world.patch.world = _world
	_world.set_meta("hover_water", true)
	assert_eq(_ob.waypoint_target(), _field.hex_center(island), "the hover makes the nearer block reachable")


func test_last_flight_uses_the_nearer_dirty_yard_even_when_home_heads_the_list() -> void:
	var extra := _path[32]
	var nearer := _path[33]
	_prepare([_path[1], nearer], "verdance", extra)
	_park(1)
	assert_eq(_site.destinations()[0].site, 0)
	assert_eq(_ob.current().get("_survey_stop"), _site.site_name(2))
	assert_eq(_ob.waypoint_target(), _site.rocket_spot.global_position)
	_park(2)
	assert_eq(_ob.waypoint_target(), _field.hex_center(nearer))


func test_last_optional_yard_has_a_named_rocket_marker_and_a_destination_on_the_map() -> void:
	var edge := _grid.cells_around(_far, 18)[-1]
	_prepare([edge])
	var name_on_pad := HubPlan.hub_name("verdance", 1)
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	assert_eq(_ob.waypoint_target(), _site.rocket_spot.global_position)
	assert_string_contains(_ob.current().text, name_on_pad)
	assert_string_contains(_ob.current().desc, "Verdance", "keep the original restoration objective")
	var layers: OrbitLayers = autofree(OrbitLayers.new())
	layers.so = _world.orbit
	_world.orbit.layers = layers
	var map := GlobeView.new()
	layers.survey = map
	map.areas_fn = layers.map_areas
	map.survey_fn = layers.map_survey
	_world.add_child(map)
	map._refresh_progress()
	var data := map.read_progress()
	assert_eq(data.pct, 99)
	assert_eq(data.here_pct, 100)
	assert_string_contains(data.planet, name_on_pad)
	var chart: SystemMap = autofree(SystemMap.new())
	chart.world = _world
	var info: VBoxContainer = autofree(VBoxContainer.new())
	chart._left_to_do(info)
	assert_eq(info.get_child_count(), 4)
	assert_eq(info.get_child(2).text, _ob.current().text)
	_park(1)
	assert_eq(_ob.guide_target(), _field.hex_center(edge))
	assert_false(_ob.current().has("_survey_stop"))
	map._refresh_progress()
	assert_false(map.read_progress().planet.contains(name_on_pad))
	var arrived: VBoxContainer = autofree(VBoxContainer.new())
	chart._left_to_do(arrived)
	assert_string_contains(arrived.get_child(2).text, name_on_pad)
	assert_string_contains(arrived.get_child(2).text, "99%")
	assert_false(arrived.get_child(2).text.contains("rocket"))
	await get_tree().process_frame  # GlobeView retires the previous map row at frame end.


func test_the_return_job_obeys_the_actual_list_and_an_unloaded_rocket_still_has_a_pad() -> void:
	HubPlan.state(1).woken = false
	GameState.flags.rocket_tier = 1
	_prepare([_grid.cells_around(_far, 18)[-1]])
	assert_true(_site.destinations()[0].has("locked"))
	assert_null(_ob.guide_target())
	GameState.flags.rocket_tier = 3
	_site.rocket_spot.visible = false
	assert_eq(_ob.guide_target(), _site.sm.pad_xf(0).origin)
	GameState.orbit.rocket_site = 1
	assert_null(_ob.guide_target(), "the ship is not at this yard")
	_ob._home_route = {"id": "home_return", "_home_route": true, "type": "ending", "_ending": true}
	assert_false(_ob.current().has("_survey_stop"))


func test_drill_flight_on_continue_points_to_the_parked_pad_before_the_town_loads() -> void:
	_prepare([_grid.cells_around(HOME, 17)[-1]])
	Homeward.techs().clear()
	Homeward.state().drive = 5
	Homeward.state().beats.clear()
	Homeward.state().pct.clear()
	Homeward.state().pct.verdance = 0.68
	Homeward.state().pct.ochre = 0.0
	GameState.orbit.rocket_site = 1
	_site.rocket_spot.visible = false
	_site.rocket_spot.global_position = Vector3.ZERO
	_ob._refresh_route()
	assert_true(_ob.current().has("_tool_trip"))
	var pad := _site.sm.pad_xf(1).origin
	assert_eq(_ob.waypoint_target(), pad)
	assert_eq(_ob.guide_target(), pad)
	_site.rocket_spot.global_position = pad + Vector3.UP
	_site.rocket_spot.visible = true
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position, "use the boarding point once it loads")


func test_a_pending_return_survey_keeps_its_reward_and_finishes_the_local_yard_first() -> void:
	var local := _grid.cells_around(HOME, 17)[-1]
	var distant := _grid.cells_around(_far, 17)[-1]
	_prepare([local, distant])
	var g: Goals = autofree(Goals.new())
	g.world = _world
	_world.goals = g
	g.load_chain()
	g.chain = [{"id": "verdance_return_100", "type": "planet_pct", "target": 1.0,
		"text": "Clean Verdance to 100%", "reward": g.cfg.verdance_return_reward}]
	_ob._refresh_route()
	var first := _ob.current()
	assert_eq(first.id, "verdance_return_100")
	assert_eq(_ob.guide_target(), _field.hex_center(local))
	_field.cells.set_junk(local, 0.0)
	var follow := _ob.current()
	assert_eq(follow.id, first.id)
	assert_eq(follow.reward, first.reward)
	assert_eq(follow.desc, first.desc)
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	_park(1)
	assert_eq(_ob.current().text, first.text)
	assert_eq(_ob.guide_target(), _field.hex_center(distant))


func test_a_full_crew_clearing_the_block_off_planet_removes_the_flight() -> void:
	var edge := _grid.cells_around(_far, 18)[-1]
	_prepare([edge])
	var orbit: OrbitCrews = autofree(OrbitCrews.new())
	_world.orbit.crews = orbit
	orbit.setup(_world.orbit.globe)
	var team: SphereCrew = autofree(SphereCrew.new())
	team.max_near = 0
	team.visuals = false
	team.setup(_grid, _field.cells, _field, SphereSurface.new(_grid.radius_m))
	team.rings = SphereWork.REGION_RINGS
	team.hub_cell = HOME
	team.hubs = PackedInt32Array([HOME, _far])
	orbit.crew = team
	var fleet: SphereFleet = autofree(SphereFleet.new())
	fleet.crew = team
	for i: int in fleet.crew_cap():
		team.spawn("scoopie", 3, _far, _far)
		team.spawn("haulbug", 2, _far, _far)
	assert_eq(_ob.waypoint_target(), _site.rocket_spot.global_position)
	assert_eq(orbit.catch_up(3600, RemoteProgress.factor()).cleaned_land, PackedInt32Array([edge]))
	assert_false(_ob.current().has("_survey_stop"), "no stale recommendation between survey refreshes")
	assert_null(_ob.guide_target())
	assert_null(_ob.waypoint_target())


func test_the_last_block_across_the_wend_uses_the_ramp_then_the_deck() -> void:
	var edge := _grid.cells_around(HOME, 18)[-1]
	_prepare([edge])
	var geo := BellfordRiver.frame(_grid.centers[HOME], _grid.radius_m)
	var n := BellfordRiver.to_site(geo, _grid.centers[edge]).normalized()
	geo.merge({"D": 145.0, "N": n, "T": n.orthogonal(), "L": 500.0, "A": 0.0,
		"hw": 14.0, "bridge": {"a": 105.0, "b": 180.0}})
	var town: Bellford = autofree(Bellford.new())
	town.so = _world.orbit
	town.geo = geo
	town.bridge = BellfordBridge.new()
	_world.add_child(town.bridge)
	town.bridge.setup(_world.orbit.globe, geo, true)
	Bellford.inst = town
	GameState.flags[Bellford.FLAG_FIXED] = true
	_field.cells.set_state(_grid.cell_at(BellfordRiver.to_dir(geo, n * 145.0)), 5)
	var ramp := town.world_at(n * 102.0)
	assert_eq(_ob.guide_target(), ramp, "approach on the near bank")
	_world.patch.global_position = ramp
	var exit := town.world_at(n * (180.0 + Bellford.EXIT_RADIUS + 2.0 * GlobeSpec.HEX_M))
	assert_eq(_ob.guide_target(), exit, "leave the deck in line with the road")
	_world.patch.global_position = exit
	assert_eq(_ob.guide_target(), _field.hex_center(edge))


func test_missing_one_launch_part_directs_lumi_to_scrap_even_before_thirteen_percent() -> void:
	_prepare([HOME + 1])
	_save_for_drive()
	var cost: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(float(cost.parts) - 1.0)
	for stage: String in ["pct_17", "pct_21", "pct_25"]:
		var job := _ob._launch_work(stage)
		assert_eq(job.get("cue"), "parts", stage)
		assert_eq(job.get("price"), cost)
		assert_false(job.has("bay"))


func _departure_survey(clean: int, ids: Array) -> Array[int]:
	var cells := _grid.cells_around(HOME, 18)
	var dirty: Array[int] = []
	for i: int in range(1, 101 - clean):
		dirty.append(cells[i])
	_prepare(dirty)
	_save_for_drive()
	# Each block in the test survey is worth one percentage point.
	var counted := cells.slice(1, 101)
	for region: PackedInt32Array in _site.sm.regions:
		for h: int in region:
			if h not in counted:
				_field.cells.set_state(h, 5)
	assert_eq(_site.sm.live_counts(), Vector2i(clean, 100))
	Homeward.hud_override = float(clean) / 100.0
	Contracts.slots().clear()
	GameState.currencies.cubes = BigNum.from_float(Homeward.next_drive().cost.cubes)
	_world.goals.load_chain()
	_world.goals.chain = _world.goals.chain.filter(func(row: Dictionary) -> bool: return row.id in ids)
	_ob._set_survey(_ob.current())
	_ob.waypoint = autofree(Waypoint.new())
	return dirty


func _start_block(h: int) -> void:
	var pieces := _field.materialize(h)
	_field.remove_piece(pieces[0])
	_world.patch._focus_hex = h
	_ob._refresh()
	assert_eq(_ob.target_hex, h)


func _crew_clears(h: int) -> void:
	_field.cells.set_junk(h, 0.0)
	Homeward.hud_override = _site.planet_fraction()
	_ob._refresh()


func _assert_survey_continues(goal: String, h: int) -> void:
	assert_eq(_ob.current().id, goal)
	assert_gt(_ob._hold, 0.0)
	assert_eq(_ob.target_hex, h, "the payout keeps the local outline")
	_ob._refresh()
	assert_eq(_ob.target_hex, h, "the completion pause keeps it too")
	_ob._hold = 0.0
	_ob._refresh()
	assert_eq(_ob.target_hex, h)


func test_earned_survey_steps_keep_the_partial_block_until_the_drive_takes_over() -> void:
	var dirty := _departure_survey(9, ["pct_17", "tier_1", "pct_21", "pct_25", "home_drive_5"])
	GameState.flags["tier_scoopie"] = 1
	GameState.currencies.cubes = BigNum.from_float(Homeward.next_drive().cost.cubes - 1)
	_start_block(dirty[0])
	assert_eq(_ob.current().id, "pct_17")
	_crew_clears(dirty[-1])
	_assert_survey_continues("pct_21", dirty[0])
	for i: int in [2, 3, 4]:
		_crew_clears(dirty[-i])
	_assert_survey_continues("pct_25", dirty[0])
	_crew_clears(dirty[-5])
	_crew_clears(dirty[-6])
	assert_eq(_ob.current().id, "home_drive_5")
	assert_eq(_ob.target_hex, -1)


func test_crew_reaching_35_percent_keeps_the_partial_block_until_it_is_clear() -> void:
	var dirty := _departure_survey(34, ["cash_10"])
	# Back from Ochre with ten yards awake and the return survey paid.
	Homeward.state().drive = 5
	Homeward.state().pct.clear()
	Homeward.state().beats.clear()
	Homeward.techs().clear()
	GameState.flags.goals_done = ["home_land_1", "verdance_return_68"]
	GameState.flags.verdance_return_job = {"id": "verdance_return_68", "target": 16}
	GameState.stats.cubes_cashed = 8
	assert_eq(_ob.current().get("id"), "cash_10")
	_ob._catch_up()
	assert_eq(_ob.current().get("id"), "home_restore", "the first card on Continue precedes the first process tick")
	assert_eq(GameState.stats.cubes_cashed, 8)
	assert_false(GameState.flags.goals_done.has("cash_10"))
	_start_block(dirty[0])
	assert_eq(_ob.current().id, "home_restore")
	assert_eq(_ob.current().target, 0.35)
	_field.materialize(dirty[1])
	_world.patch._focus_hex = dirty[1]
	_ob._refresh()
	assert_eq(_ob.target_hex, dirty[0], "looking at a fresh block keeps the partial one")
	_crew_clears(dirty.back())
	assert_eq(_ob.current().target, 0.40)
	assert_eq(_ob.target_hex, dirty[0], "a higher target keeps the same outline")
	_field.force_clean(dirty[0])
	_crew_clears(dirty[0])
	assert_eq(_ob.target_hex, dirty[1])
	Homeward.state().pct.verdance = 0.68
	_ob._refresh()
	assert_true(_ob.current().has("_tool_trip"))
	assert_eq(_ob.target_hex, -1, "the required flight retires the outline")


func test_unearned_mk_ii_interrupts_the_survey_outline() -> void:
	var dirty := _departure_survey(9, ["pct_17", "tier_1", "pct_21"])
	_start_block(dirty[0])
	_crew_clears(dirty.back())
	assert_eq(_ob.current().id, "tier_1")
	assert_eq(_ob.target_hex, -1)


func test_survey_pause_drops_a_finished_block_and_waits_to_pick_again() -> void:
	var dirty := _departure_survey(12, ["pct_21", "pct_25"])
	_start_block(dirty[0])
	_crew_clears(dirty.back())
	assert_eq(_ob.target_hex, dirty[0])
	_field.materialize(dirty[1])
	_world.patch._focus_hex = dirty[1]
	_field.force_clean(dirty[0])
	_crew_clears(dirty[0])
	assert_eq(_ob.target_hex, -1)
	_ob._hold = 0.0
	_ob._refresh()
	assert_eq(_ob.target_hex, dirty[1])


func test_survey_pause_rechecks_lift_before_keeping_an_outline() -> void:
	var dirty := _departure_survey(12, ["pct_21", "pct_25"])
	_start_block(dirty[0])
	_crew_clears(dirty.back())
	_field.piece_size.fill(Pace.SIZE_LARGE)
	GameState.upgrades[Pace.UP_LIFT] = 1
	_ob._refresh()
	assert_eq(_ob.target_hex, -1)


func test_survey_pause_yields_to_delivery_without_reviving_the_outline() -> void:
	var dirty := _departure_survey(12, ["pct_21", "pct_25"])
	_start_block(dirty[0])
	_crew_clears(dirty.back())
	_world.patch.carried.append(autofree(JunkCube.new()))
	_ob._refresh()
	assert_eq(_ob.target_hex, -1)
	_world.patch.carried.clear()
	_ob._refresh()
	assert_eq(_ob.target_hex, -1)


func _last_survey() -> Treasures:
	var dirty := _departure_survey(13, ["pct_25"])
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	var frame := HubFrame.new()
	frame.hub = 0
	_world.add_child(frame)
	_world.orbit.hub_frame = frame
	var finds := Treasures.new()
	finds.world = _world
	finds.name = "Treasures"
	finds._named = true
	frame.add_child(finds)
	var spot := int(dirty.back())
	finds._spawn({"id": "tin_rocket", "hex": spot, "pos": _field.hex_center(spot), "yaw": 0.0}, Treasures.def("tin_rocket"))
	finds._refresh()
	return finds


func test_funded_last_survey_follows_one_buried_find_through_the_real_pickup_prompt() -> void:
	var finds := _last_survey()
	var item := finds.placed[0]
	var h := int(item.hex)
	var clue := _ob.current()
	assert_eq(clue.id, "pct_25")
	assert_eq(clue._launch_work.cue, "keepsake")
	assert_string_contains(clue.desc, tr(str(item.def.name)))
	var guide := GlimDirector.GuideVoice.new()
	assert_eq(guide.task_cue(clue, _ob.step_target(clue), _ob).text, clue.desc)
	assert_eq(_ob.guide_target(), _field.hex_center(h))
	assert_eq(_field.materialized[h], 0, "the distant marker never loads pieces")
	_field.materialize(h)
	_ob._refresh()
	assert_eq(_ob.target_hex, h)
	assert_true(_ob.waypoint.points_to(_field.hex_center(h)))
	var prop: Node3D = item.node
	assert_false(prop.visible)
	_world.patch.global_position = prop.global_position + Vector3.RIGHT * 6.0
	assert_true(_world.interactables.prompt(prop.global_position).is_empty())
	_field.force_clean(h)
	_field.cells.set_junk(h, 0.0)
	finds._refresh()
	assert_eq(_site.sm.live_counts(), Vector2i(14, 100))
	assert_eq(_ob.guide_target(), prop.global_position, "now point at the object itself")
	_world.patch.global_position = prop.global_position
	_world.patch.prompt = _world.interactables.prompt(prop.global_position)
	assert_eq(_world.patch.prompt, finds._prompt(item))
	assert_false(_ob.current().has("_survey_point"), "the normal pickup button takes over")
	assert_false(Treasures.is_found(item.id), "the hint never collects the find")
	assert_true(Homeward.cost_ok(Homeward.next_drive().cost))


func test_local_find_yields_to_the_drive_board_delivery_and_existing_outline() -> void:
	var finds := _last_survey()
	var item := finds.placed[0]
	var h := int(item.hex)
	var bill: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(bill.cubes - 1)
	assert_eq(_ob.step_price(), bill)
	assert_false(_ob.current().has("_buried"))
	GameState.currencies.cubes = BigNum.from_float(bill.cubes)
	var order := Contracts.make_offer(Contracts.template("scoop"), 3)
	Contracts.accept_slot(order, _world.contracts.live_value(order))
	Contracts.slots().append(order)
	assert_eq(_ob.current()._launch_work.cue, "request")
	order.state = "done"
	assert_eq(_ob.current()._launch_work.cue, "claim")
	Contracts.slots().clear()
	_world.patch.carried.append(autofree(JunkCube.new()))
	assert_false(_ob.current().has("_buried"))
	_world.patch.carried.clear()
	var near := _grid.neighbors(HOME)[0]
	_field.materialize(near)
	_ob._set_hex(near)
	assert_false(_ob.current().has("_buried"))
	_ob._set_hex(-1)
	_field.locked[h] = true
	assert_false(_ob.current().has("_buried"))
	_field.locked.erase(h)
	_field.cells.set_state(h, 5)
	assert_false(_ob.current().has("_buried"), "water cannot advance the survey")
	_field.cells.set_state(h, 0)
	finds.hub_index = 1
	assert_false(_ob.current().has("_buried"))
	finds.hub_index = 0
	GameState.upgrades[Pace.UP_LIFT] = 1
	assert_false(_ob.current().has("_buried"), "no guess about unlaid heavy pieces")
	GameState.upgrades[Pace.UP_LIFT] = 2
	assert_true(_ob.current().has("_buried"))
	Treasures.keep(item.id)
	assert_false(_ob.current().has("_buried"), "Continue or pickup beats the next display poll")


func test_scooping_somewhere_else_passes_the_optional_find() -> void:
	_last_survey()
	assert_true(_ob.current().has("_buried"))
	_world.patch._scoop_busy = 0.2
	_world.patch._focus_hex = _grid.neighbors(HOME)[0]
	assert_false(_ob.current().has("_buried"))
	_world.patch._scoop_busy = 0.0
	assert_eq(_ob.current()._launch_work.cue, "funded", "the skipped hint stays off")


func test_a_robot_finishing_far_away_cannot_send_lumi_after_a_keepsake() -> void:
	var item := _last_survey().placed[0]
	assert_true(_ob.current().has("_buried"))
	_field.force_clean(item.hex)
	_field.cells.set_junk(item.hex, 0.0)
	item.node.visible = true
	assert_false(_ob.current().has("_survey_point"))
	assert_ne(_ob.guide_target(), item.node.global_position)
	_field.cells.set_junk(_grid.neighbors(HOME)[0], 0.0)
	assert_eq(_site.sm.live_counts(), Vector2i(15, 100))
	assert_null(_ob.guide_target())


func _survey_with_tv(clean: int) -> VisionTvs:
	_departure_survey(clean, ["pct_17", "pct_21", "pct_25"])
	var frame := HubFrame.new()
	frame.hub = 0
	_world.add_child(frame)
	_world.orbit.hub_frame = frame
	var host := VisionTvs.new()
	host.name = VisionTvs.HOST_KEY
	host.hub_index = 0
	host.vision_id = "sea"
	host.tv = Node3D.new()
	host.add_child(host.tv)
	frame.add_child(host)
	host.tv.global_position = _field.hex_center(_grid.neighbors(HOME)[0])
	return host


func test_the_long_survey_leads_once_to_an_unwatched_tv_and_then_back_to_cleaning() -> void:
	var host := _survey_with_tv(8)
	var stop := _ob.current()
	assert_eq(stop.id, "pct_17")
	assert_eq(stop._launch_work.cue, "vision")
	assert_string_contains(stop.desc, "Tune in the old TV")
	assert_eq(_ob.step_target(stop).pos, host.tv.global_position)
	assert_eq(_ob.progress()[1], "8.00% / 10%", "the survey keeps its own meter")
	assert_true(VisionTvs.keep("sea"))
	assert_ne(_ob.current()._launch_work.cue, "vision", "watched: back to the survey")
	assert_false(_ob.current().has("_survey_point"))


func test_the_tv_waits_for_eight_percent() -> void:
	_survey_with_tv(7)
	assert_ne(_ob.current()._launch_work.cue, "vision")


func test_the_tv_stop_gives_up_if_lumi_would_rather_clean() -> void:
	_survey_with_tv(9)
	var stop := _ob.current()
	assert_eq(stop._launch_work.cue, "vision")
	_ob._tip_tick(Objectives.BREAK_S + 1.0, stop)
	assert_ne(_ob.current()._launch_work.cue, "vision", "an optional stop never nags")
	assert_false(_ob.current().has("_survey_point"))


func test_a_buried_keepsake_breaks_up_the_survey_from_ten_to_thirteen_percent() -> void:
	var finds := _last_survey()
	_world.goals.load_chain()
	_world.goals.chain = _world.goals.chain.filter(func(row: Dictionary) -> bool: return row.id in ["pct_21", "pct_25"])
	Homeward.hud_override = 0.12
	_field.cells.set_junk(_grid.cells_around(HOME, 18)[90], 1.0)
	_world.patch._scoop_busy = 0.2
	_world.patch._focus_hex = _grid.neighbors(HOME)[0]
	var clue := _ob.current()
	assert_eq(clue._launch_work.get("cue"), "keepsake", "a busy scoop does not hide it")
	assert_eq(int(clue._survey_cell), int(finds.placed[0].hex))
	_ob._tip_tick(Objectives.BREAK_S + 1.0, clue)
	assert_ne(_ob.current()._launch_work.get("cue"), "keepsake")


## [planet-guide] Another planet's own percent step gets the same planet-wide marker.
func test_a_percent_step_on_another_planet_leads_to_the_next_base_with_work() -> void:
	var edge := _grid.cells_around(HOME, 12)[-1]
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"
	_prepare([edge, _grid.cells_around(_far, 12)[-1]], "ochre")
	HubPlan.state(1).merge({"seen": true, "woken": true}, true)
	_ob.chain = [{"id": "ochre_exit", "type": "planet_pct", "target": 0.9999999, "text": "Clean 15% of Ochre", "desc": "Help the crews.", "_planet": "ochre"}]
	var counts := _site.sm.live_counts()
	_ob.chain[0].target = float(counts.x + 1) / counts.y
	_ob._set_survey(_ob.current())
	assert_eq(_ob.current().get("_survey_cell"), edge, "the last block here, past the beam's own search")
	assert_eq(_ob.current().desc, "Help the crews.", "the step keeps its own words")
	assert_eq(_ob.guide_target(), _field.hex_center(edge))
	_field.cells.set_junk(edge, 0.0)
	_ob.chain[0].target = float(_site.sm.live_counts().x + 1) / counts.y
	var flight := _ob.current()
	assert_eq(flight.get("_survey_stop"), HubPlan.hub_name("ochre", 1))
	assert_eq(_ob.guide_target(), _site.rocket_spot.global_position)
	assert_false(str(flight.text).contains("Verdance"))
	_park(1)
	assert_false(_ob.current().has("_survey_stop"), "there is work at this base")
