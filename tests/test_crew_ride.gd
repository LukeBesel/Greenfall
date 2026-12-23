extends GutTest
## Manual flights and optional dispatches move paid workers from finished
## ground to real work at another open Bot Bay.

const Ride := preload("res://robots/sphere/crew_ride.gd")
const HOME := 100
const DONE := 3000

class Yard extends Node3D:
	var fleet: SphereFleet
	var patch: Patch
	var launching := false


class TwoStops extends OrbitSites:
	func destinations() -> Array:
		return [{"site": 1, "robots": "2 waiting"}] if rocket_site() == 0 else [{"site": 0, "robots": "No robots here yet"}]


var grid: SphereGrid
var sites: OrbitSites
var sm: SiteManager
var crew: SphereCrew
var fleet: SphereFleet
var cleaner: Dictionary
var hauler: Dictionary
var _keep: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_keep = [GameState.orbit, GameState.flags, GameState.stats, GameState.currencies, GameState._income_log, SphereCrew.active]
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}, "bot_bays": {"1": true}}
	GameState.flags = {"bench_tier": 2}
	GameState.stats = {}
	GameState.currencies = {}
	GameState._income_log = []
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = autofree(SphereCrew.new())
	crew.visuals = false
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, DONE])
	crew.rings = 8
	crew.cells.junk.fill(0.0)
	sm = autofree(SiteManager.new())
	sm.grid = grid
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": DONE}]
	sm.built = PackedByteArray([1, 1])
	sm.regions = [grid.cells_around(HOME, 5), grid.cells_around(DONE, 5)]
	sites = autofree(OrbitSites.new())
	sites.sm = sm
	sites.so = autofree(SliceOrbit.new())
	sites.so.crews = autofree(OrbitCrews.new())
	sites.so.crews.crew = crew
	var yard := Yard.new()
	sites.so.w = autofree(yard)
	fleet = autofree(SphereFleet.new())
	yard.fleet = fleet
	fleet.crew = crew
	crew.cells.set_junk(HOME, 1.0)
	crew.bales.append({"id": 1, "cell": HOME, "value": 20.0, "claimed": ""})
	cleaner = crew.spawn("scoopie", 1, DONE, DONE, "Tack")
	hauler = crew.spawn("haulbug", 1, DONE, DONE, "Tin")
	crew.run_far(2.0, 0.25)


func after_each() -> void:
	GameState.orbit = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.currencies = _keep[3]
	GameState._income_log = _keep[4]
	SphereCrew.active = _keep[5]


func test_one_existing_passenger_starts_work_at_the_destination(driver: bool = use_parameters([true, false])) -> void:
	var passenger := hauler if driver else cleaner
	var other := cleaner if driver else hauler
	var start := crew.to_dict()
	assert_eq(Ride.options(sites, 1, 0), [cleaner, hauler])
	assert_eq(crew.to_dict(), start, "opening the list reserves nothing")
	assert_false(crew.is_claimed(HOME))
	var unit := Ride.board(sites, 1, 0, passenger)
	assert_true(is_same(passenger, unit))
	crew.run_far(12.0, 0.25)
	assert_eq(passenger.hub, DONE)
	assert_eq(passenger.mode, "passenger")
	assert_eq(crew.to_dict().robots.back().hub, DONE)
	assert_true(Ride.finish(sites, 1, 0, unit, true))
	assert_false(Ride.finish(sites, 1, 0, unit, true))
	assert_true(is_same(crew.hub_robots(HOME).front(), passenger))
	assert_eq(crew.hub_robots(DONE), [other])
	assert_eq(passenger.tier, 1)
	assert_eq(passenger.mode, "hello")
	assert_eq(fleet.robot_total(), 2)
	assert_eq(GameState.currencies, {})
	assert_eq(GameState.stats.get("robots_built", 0), 0)
	crew.run_far(60.0, 0.25)
	if driver:
		assert_eq(passenger.log.hauled, 1.0)
		assert_true(crew.bales.is_empty())
	else:
		assert_lt(crew.cells.junk[HOME], 1.0)
		assert_gt(float(passenger.log.junk), 0.0)
	assert_eq(other.hub, DONE)


func test_both_bays_and_a_finished_source_are_required() -> void:
	assert_eq(Ride.options(sites, 1, 0).size(), 2)
	assert_true(Ride.options(sites, 1, 1).is_empty())
	GameState.orbit.hub_plan["1"].woken = false
	assert_true(Ride.options(sites, 1, 0).is_empty())
	GameState.orbit.hub_plan["1"].woken = true
	GameState.orbit.bot_bays["1"] = false
	assert_true(Ride.options(sites, 1, 0).is_empty())
	GameState.orbit.bot_bays["1"] = true
	GameState.flags.bench_tier = 1
	assert_true(Ride.options(sites, 1, 0).is_empty())
	GameState.flags.bench_tier = 2
	crew.cells.set_junk(DONE, 0.5)
	assert_true(Ride.options(sites, 1, 0).is_empty())
	assert_true(Ride.board(sites, 1, 0, hauler).is_empty())
	assert_eq(hauler.mode, "idle")


func test_dispatch_respects_zone_calls_and_leaves_each_role_staffed() -> void:
	assert_true(Ride.redeploy(sites).is_empty(), "no spare crew")
	var spare := crew.spawn("scoopie", 1, DONE, DONE, "Dot")
	crew.run_far(2.0, 0.25)
	crew.set_zone_cell("clean", DONE, true)
	crew._assign_zones()
	assert_true(Ride.redeploy(sites).is_empty(), "both cleaners were called to the zone")
	crew.set_zone_count("clean", 1, DONE)
	crew._assign_zones()
	var free := spare if crew.is_called(cleaner) else cleaner
	assert_eq(Ride.options(sites, 1, 0), [cleaner, hauler], "manual seats are unchanged")
	assert_eq(Ride.redeploy(sites), {"from": 1, "site": 0, "type": "scoopie", "name": free.name, "slot": free.slot, "hub": HOME})
	assert_true(is_same(crew.hub_robots(HOME).front(), free))
	assert_eq(free.mode, "hello")
	assert_eq(crew.hub_robots(DONE).size(), 2)
	assert_eq(hauler.hub, DONE)
	assert_true(Ride.redeploy(sites).is_empty(), "the last cleaner and driver stay")
	assert_eq(fleet.robot_total(), 3)
	assert_eq(GameState.currencies, {})
	crew.run_far(60.0, 0.25)
	assert_lt(crew.cells.junk[HOME], 1.0)


func test_dispatch_sends_one_driver_to_a_real_queue_then_stops_at_a_finished_yard() -> void:
	crew.spawn("scoopie", 1, DONE, DONE)
	crew.spawn("haulbug", 1, DONE, DONE)
	crew.run_far(2.0, 0.25)
	crew.bales.append({"id": 2, "cell": HOME, "value": 21.0, "claimed": ""})
	assert_eq(Ride.redeploy(sites), {"from": 1, "site": 0, "type": "haulbug", "name": "Tin", "slot": 1, "hub": HOME})
	assert_eq(crew.hub_robots(HOME), [hauler], "only one worker moves per dispatch")
	crew.cells.set_junk(HOME, 0.0)
	crew.spawn("haulbug", 1, DONE, DONE)
	crew.run_far(0.25)
	assert_false(Ride.options(sites, 1, 0).is_empty(), "Lumi can still fly a driver to the waiting bales")
	assert_true(Ride.redeploy(sites).is_empty(), "automatic transfers end when the survey is complete")


func test_shuttle_receipt_follows_the_right_driver_through_continue_and_stops_after_transfer() -> void:
	var fab: BotFabricator = autofree(BotFabricator.new())
	fab.world = sites.so.w
	var spare := crew.spawn("haulbug", 1, DONE, DONE, "Tin")
	crew.run_far(2.0, 0.25)
	hauler.carry = [17.5]  # The earlier driver with the same name stays behind.
	var slip := Ride.redeploy(sites)
	assert_eq(slip.get("slot"), 2)
	assert_eq(spare.mode, "hello")
	assert_eq(fab.delivery_line(slip), tr("On my way to work."))
	crew.transfer(hauler, HOME)
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(slip))
	crew.units[1].mode = "to_depot"
	crew.units[2].mode = "to_bale"
	assert_eq(fab.delivery_line(restored), CrewTalk.line(crew, crew.units[2]))
	assert_ne(fab.delivery_line(restored), CrewTalk.line(crew, crew.units[1]))
	crew.transfer(crew.units[2], DONE)
	assert_eq(fab.delivery_line(restored), "", "the other Tin is still here")
	assert_eq(fab.delivery_line({"from": 1, "site": 0, "type": "haulbug", "name": "Tin"}), "")


func test_dispatch_balances_unfinished_ground_per_cleaner() -> void:
	crew.spawn("scoopie", 1, DONE, DONE)
	crew.run_far(2.0, 0.25)
	var third := 5000
	crew.hubs.append(third)
	sm.sites.append({"cell": third})
	sm.built.append(1)
	sm.regions.append(grid.cells_around(third, 5))
	GameState.orbit.hub_plan["2"] = {"woken": true}
	GameState.orbit.bot_bays["2"] = true
	# Three blocks at home already have two cleaners. The smaller queue
	# in the third yard has no crew at all.
	for i: int in 2:
		crew.spawn("scoopie", 1, HOME, HOME)
		crew.cells.set_junk(grid.neighbors(HOME)[i], 1.0)
		crew.cells.set_junk(grid.neighbors(third)[i], 1.0)
	assert_eq(Ride.redeploy(sites), {"from": 1, "site": 2, "type": "scoopie", "name": "Tack", "slot": 0, "hub": third})
	assert_eq(cleaner.hub, third)
	assert_eq(crew.hub_robots(HOME).size(), 2)


func test_dispatch_rechecks_the_planet_bays_claims_and_passenger_state() -> void:
	var spare := crew.spawn("scoopie", 1, DONE, DONE)
	crew.run_far(2.0, 0.25)
	crew.planet_id = "ochre"
	assert_true(Ride.redeploy(sites).is_empty(), "a crew from another planet than the map's")
	crew.planet_id = "test_planet"
	sm.planet_id = "test_planet"
	assert_true(Ride.redeploy(sites).is_empty(), "no planet data, no shuttle")
	crew.planet_id = "verdance"
	sm.planet_id = "verdance"
	sm.built[0] = 0
	assert_true(Ride.redeploy(sites).is_empty())
	sm.built[0] = 1
	crew.cells.set_junk(DONE, 0.5)
	assert_true(Ride.redeploy(sites).is_empty(), "the source needs its own workers")
	crew.cells.set_junk(DONE, 0.0)
	assert_eq(crew.claim_dirty(HOME, HOME), HOME)
	assert_true(Ride.redeploy(sites).is_empty(), "the last reachable block is claimed")
	crew.release(HOME)
	cleaner.hopper = 0.5
	spare.mode = "go"
	assert_true(Ride.redeploy(sites).is_empty())
	for i: int in fleet.crew_cap():
		crew.spawn("scoopie", 1, HOME, HOME)
	spare.mode = "idle"
	assert_true(Ride.redeploy(sites).is_empty(), "the destination is full for cleaners")
	assert_eq(crew.hub_robots(DONE).size(), 3)


func test_loaded_busy_and_claimed_workers_stay_and_real_work_is_required() -> void:
	cleaner.hopper = 0.1
	hauler.carry = [17.5]
	assert_true(Ride.options(sites, 1, 0).is_empty())
	cleaner.hopper = 0.0
	hauler.carry = []
	for mode: String in ["hello", "go", "work", "to_bale", "to_depot"]:
		hauler.mode = mode
		assert_true(Ride.board(sites, 1, 0, hauler).is_empty())
	hauler.mode = "idle"
	hauler.bale = 1
	cleaner.job = HOME
	assert_true(Ride.options(sites, 1, 0).is_empty())
	hauler.bale = -1
	cleaner.job = -1
	assert_eq(crew.claim_dirty(HOME, HOME), HOME)
	crew.bales.front().claimed = "Another driver"
	assert_true(Ride.options(sites, 1, 0).is_empty())
	crew.bales.front().cell = DONE
	crew.bales.front().claimed = ""
	crew.bales.append({"id": 2, "cell": HOME, "value": 21.0, "claimed": ""})
	assert_true(Ride.options(sites, 1, 0).is_empty(), "local pickups have first call")


func test_uncounted_islands_let_an_idle_home_cleaner_fly_to_the_last_yard() -> void:
	# The crew searches eight rings here, but only five count toward the survey.
	var island := grid.cells_around(HOME, 7)[-1]
	for nb: int in grid.neighbors(island):
		crew.cells.set_state(nb, 5)
	crew.cells.set_junk(HOME, 0.0)
	crew.cells.set_junk(island, 0.7)
	var helper := crew.spawn("scoopie", 0, HOME, HOME)
	crew.run_far(2.0, 0.25)
	assert_eq(helper.idle, "islands")
	crew.cells.set_junk(DONE, 0.7)
	assert_eq(Ride.options(sites, 0, 1), [helper])
	sm.regions[0] = grid.cells_around(HOME, 7)
	assert_true(Ride.board(sites, 0, 1, helper).is_empty(), "a counted island keeps the source unfinished")
	sm.regions[0] = grid.cells_around(HOME, 5)
	assert_true(is_same(Ride.board(sites, 0, 1, helper), helper))
	assert_true(Ride.finish(sites, 0, 1, helper, true))
	assert_eq(helper.hub, DONE)
	assert_true(crew.cells.is_dirty(island))


func test_a_finished_crew_is_not_sent_to_stranded_work() -> void:
	var island := grid.cells_around(HOME, 5)[-1]
	crew.cells.set_junk(HOME, 0.0)
	crew.cells.set_junk(island, 0.7)
	# A lone islet's bale can be picked up from the shore. Two cells
	# surrounded by water need a different route.
	var second := grid.neighbors(island)[0]
	for c: int in [island, second]:
		for nb: int in grid.neighbors(c):
			if nb != island and nb != second:
				crew.cells.set_state(nb, 5)
	crew.bales[0].cell = island
	crew._forget_roads(HOME)
	assert_false(crew.can_haul(HOME, island))
	assert_true(Ride.options(sites, 1, 0).is_empty())


func test_a_full_destination_rejects_only_that_role_and_rechecks_at_landing() -> void:
	for i: int in fleet.crew_cap():
		crew.spawn("scoopie", 0, HOME, HOME)
	assert_eq(Ride.options(sites, 1, 0), [hauler])
	var unit := Ride.board(sites, 1, 0, hauler)
	for i: int in fleet.crew_cap():
		crew.spawn("haulbug", 0, HOME, HOME)
	assert_false(Ride.finish(sites, 1, 0, unit, true))
	assert_eq(hauler.hub, DONE)
	assert_eq(hauler.mode, "idle")
	assert_true(Ride.options(sites, 1, 0).is_empty())


func test_fly_to_collect_a_worker_then_choose_who_leaves_on_the_return_trip() -> void:
	var route: TwoStops = autofree(TwoStops.new())
	route.so = sites.so
	route.sm = sm
	GameState.orbit.rocket_site = 0
	assert_eq(route.destinations()[0].robots, "2 waiting", "ordinary guidance doesn't scan for rides")
	var visit: Dictionary = route._picker_destinations()[0]
	assert_eq(visit.robots, "2 waiting · Pick up a robot here")
	assert_true(visit.get("pickup", false))
	assert_false(visit.has("rides"))
	crew.bales.front().claimed = "Another driver"
	assert_eq(crew.claim_dirty(HOME, HOME), HOME)
	assert_eq(route._picker_destinations()[0].robots, "2 waiting", "nothing to do on the return trip")
	crew.release(HOME)
	GameState.orbit.rocket_site = 1
	var back: Dictionary = route._picker_destinations()[0]
	assert_eq(back.robots, "No robots here yet")
	assert_eq(back.rides, [cleaner])
	assert_false(back.has("pickup"))
	var blocked := {"site": 0, "robots": "No robots here yet", "locked": "Upgrade the rocket first"}
	Ride.offer(sites, 1, blocked)
	assert_false(blocked.has("rides"))


func test_matching_names_cannot_substitute_a_different_robot_for_a_busy_one() -> void:
	hauler.name = cleaner.name
	var spare := crew.spawn("scoopie", 0, DONE, DONE, cleaner.name)
	crew.run_far(2.0, 0.25)
	var choices := Ride.options(sites, 1, 0)
	assert_eq(choices.size(), 2)
	assert_true(is_same(choices[0], cleaner))
	assert_true(is_same(choices[1], hauler))
	# While the picker is open the displayed cleaner takes another job.
	cleaner.mode = "go"
	assert_true(Ride.options(sites, 1, 0).has(spare))
	assert_true(Ride.board(sites, 1, 0, choices[0]).is_empty())
	assert_eq(spare.mode, "idle")
	assert_eq(hauler.mode, "idle")
	assert_true(is_same(Ride.board(sites, 1, 0, choices[1]), hauler))


func test_a_reassigned_crew_finishes_its_work_and_stays_until_chosen_again() -> void:
	crew.bales.front().id = 900
	for u: Dictionary in [cleaner, hauler]:
		var rider := Ride.board(sites, 1, 0, u)
		assert_true(Ride.finish(sites, 1, 0, rider, true))
	crew.run_far(240.0, 0.25)
	assert_false(crew.cells.is_dirty(HOME))
	assert_true(crew.bales.is_empty())
	assert_gt(float(hauler.log.hauled), 1.0, "the final partial hopper also made it to the scale")
	assert_eq(cleaner.idle, "zone clean")
	assert_eq(hauler.idle, "no bales")
	assert_true(Ride.options(sites, 0, 1).is_empty(), "no empty return trip")
	var paid := crew.cashed
	crew.bales.append({"id": 901, "cell": DONE, "value": 16.0, "claimed": ""})
	crew.run_far(10.0, 0.25)
	assert_eq(crew.cashed, paid, "no long-distance sale")
	assert_eq(crew.hub_robots(HOME).size(), 2)
	assert_eq(Ride.options(sites, 0, 1), [hauler])


func test_canceled_flight_leaves_the_original_crew_available() -> void:
	# Random names can repeat. The live passenger must be an eligible worker.
	cleaner.name = "Tin"
	cleaner.hopper = 0.5
	var rider := Ride.board(sites, 1, 0, hauler)
	assert_true(is_same(rider, hauler))
	assert_false(Ride.finish(sites, 1, 0, rider, false))
	assert_eq(hauler.hub, DONE)
	assert_eq(hauler.mode, "idle")
	assert_eq(cleaner.hopper, 0.5)
	crew.bales[0].cell = DONE
	crew.run_far(45.0, 0.25)
	assert_gt(float(hauler.log.hauled), 0.0)


## The real local flight writes the roster at takeoff and again after
## touchdown. The two-pad fixture only needs that part of SliceOrbit.
func persist_save() -> void:
	GameState.orbit["robots"] = sites.so.crews.save_crew()


func _saved_roster() -> Array:
	SaveManager.finish_write()
	var d := SaveManager.read_save(SaveManager.slot_path())
	return d.get("orbit", {}).get("robots", {}).get("robots", [])


func test_only_touchdown_rehomes_the_passenger(skip: bool = use_parameters([false, true])) -> void:
	SaveManager.finish_write()
	var old := [SaveManager.dev_dir, CradleMode.profile, CradleMode.persist, HubPlan._data]
	SaveManager.dev_dir = "test_crew_flight_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	assert_eq(DirAccess.make_dir_recursive_absolute(SaveManager.save_dir()), OK)
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.persist = false
	HubPlan._data = {"_default": {"hub_defaults": {"hop": {"spool_s": 0.0, "leg_s": 0.65, "land_s": 0.2, "fade_s": 0.12}}}}
	add_to_group("persist")
	var hop: HubHop = add_child_autofree(HubHop.new())
	sites.hop = hop
	var cam: SphereCam = add_child_autofree(SphereCam.new())
	var lumi: Patch = add_child_autofree(Patch.new())
	lumi.set_physics_process(false)
	lumi.input = SphereInput.new()
	lumi.enable_sphere(cam.surface, cam)
	(sites.so.w as Yard).patch = lumi
	sites.so.cam = cam
	sites.so.globe = autofree(OrbitPlanet.new())
	var terrain := SphereTerrain.new(grid)
	terrain.macro_amp = 0.0
	terrain.detail_amp = 0.0
	sites.so.globe.terrain = terrain
	sm.planet_id = "verdance"
	sm.nearest = 1
	GameState.orbit.rocket_site = 1
	for i: int in 2:
		var yard: SitePrefab = add_child_autofree(SitePrefab.new())
		var up: Vector3 = grid.centers[int(sm.sites[i].cell)]
		yard.global_transform = Transform3D(SphereGrid.frame(up), terrain.ground(up))
		yard.is_built = true
		sm.sites[i].transform = yard.global_transform
		sm.prefabs.append(yard)
	lumi.global_position = sm.pad_xf(1).origin
	hauler.name = cleaner.name
	assert_false(await sites.hop_to(0, cleaner.duplicate()), "a stale selection never starts the engines")
	assert_false(SaveManager.has_save())
	var fare := HubHop.fare("verdance", 1, 0)
	assert_gt(fare, 0.0)
	GameState.currencies["cubes"] = BigNum.from_float(500.0)
	var view := sites.so.cam
	sites.so.cam = null
	assert_false(await sites.hop_to(0))
	assert_eq(GameState.get_currency("cubes").to_float(), 500.0, "a refused flight gives the fare back")
	sites.so.cam = view
	var check_flight := func() -> void:
		assert_eq(cleaner.mode, "passenger")
		assert_eq(GameState.get_currency("cubes").to_float(), 500.0 - fare, "paid at lift-off")
		assert_false(SaveManager.save_game(), "an interruption keeps the launch checkpoint")
		var before := _saved_roster()
		assert_eq(before.size(), 2)
		if before.size() == 2:
			assert_eq([before[0].type, int(before[0].hub)], ["scoopie", DONE])
			assert_eq([before[1].type, int(before[1].hub)], ["haulbug", DONE])
			assert_false(before[0].has("mode"), "Continue never restores a reservation")
	hop.approaching.connect(check_flight, CONNECT_ONE_SHOT)
	var advance := func() -> void:
		if skip and hop.flying and hop._skip_hint and hop._skip_in <= 0.0:
			Input.action_press("interact")
	get_tree().process_frame.connect(advance)
	assert_true(await sites.hop_to(0, cleaner))
	get_tree().process_frame.disconnect(advance)
	Input.action_release("interact")
	assert_false(hop.approaching.is_connected(check_flight))
	assert_eq(hop._skipped, skip)
	var arrival := _saved_roster()
	assert_eq(arrival.size(), 2)
	if arrival.size() == 2:
		assert_eq([arrival[0].name, int(arrival[0].tier), int(arrival[0].hub)], ["Tack", 1, HOME])
		assert_eq([arrival[0].type, arrival[1].type], ["scoopie", "haulbug"])
		assert_eq([arrival[1].name, int(arrival[1].hub)], ["Tack", DONE])
	remove_from_group("persist")
	SaveManager.delete_save()
	DirAccess.remove_absolute(SaveManager.save_dir())
	DirAccess.remove_absolute(SaveManager.root_dir())
	SaveManager.dev_dir = old[0]
	CradleMode.profile = old[1]
	CradleMode.persist = old[2]
	HubPlan._data = old[3]


func _homes(hub: int) -> int:
	return crew.hub_robots(hub).size()


## [last-tenth] From 90% of a planet on, finished crews ride to where trash is left by themselves
## (CrewRide.move_on). DONE is clean, HOME is not.
func _survey() -> void:
	for i: int in sm.regions.size():
		for c: int in sm.regions[i]:
			sm._region_of[c] = i


## Enough trash at HOME for `n` more robots, still over 90% of the planet.
func _trash(n: int) -> void:
	for i: int in n:
		crew.cells.set_junk(sm.regions[0][i], 1.0)


func test_a_finished_crew_moves_on_by_itself() -> void:
	_survey()
	assert_gt(sm.planet_fraction(), 0.9)
	var moved := Ride.move_on(sites)
	assert_eq(moved.size(), 2, "the cleaner and, with bales waiting only over there, the hauler")
	assert_eq(moved[0].from, 1)
	assert_eq(moved[0].to, 0)
	assert_eq(_homes(DONE), 0, "nobody is kept back at a clean base")
	assert_eq(_homes(HOME), 2)
	assert_eq(GameState.currencies, {}, "the ride is free")
	crew.run_far(60.0, 0.25)
	assert_lt(crew.cells.junk[HOME], 1.0)


func test_before_ninety_percent_every_crew_stays() -> void:
	_survey()
	_trash(sm.regions[0].size() / 2)
	assert_lt(sm.planet_fraction(), 0.9)
	assert_true(Ride.move_on(sites).is_empty())
	assert_eq(_homes(DONE), 2)


func test_sweeping_uncounted_streets_does_not_hold_a_cleaner_back() -> void:
	_survey()
	var street := grid.cells_around(DONE, 7)[-1]
	assert_false(sm.counts_for_pct(street, sm.all_regions_count()))
	cleaner.job = street
	cleaner.mode = "go"
	assert_true(Ride.options(sites, 1, 0).filter(func(u: Dictionary) -> bool: return u.role == "clean").is_empty(), "the manual ride waits for it")
	assert_true(Ride.move_on(sites).any(func(m: Dictionary) -> bool: return is_same(m.unit, cleaner)))
	assert_eq(cleaner.job, -1)
	assert_false(crew.is_claimed(street))


func test_who_stays() -> void:
	_survey()
	_trash(12)
	var water := crew.spawn("skimmer", 1, DONE, DONE)
	var planter := crew.spawn("seedling", 1, DONE, DONE)
	var waterer := crew.spawn("drip", 1, DONE, DONE)
	hauler.carry = [17.5]
	crew.set_zone_cell("clean", DONE, true)
	crew._assign_zones()
	assert_true(Ride.move_on(sites).is_empty(), "a painted zone keeps its cleaners, a load is delivered first")
	hauler.carry = []
	crew.set_zone_cell("clean", DONE, false)
	crew._assign_zones()
	assert_eq(Ride.move_on(sites).size(), 2)
	for u: Dictionary in [water, planter, waterer]:
		assert_eq(u.hub, DONE, "%s stays with its base" % u.type)


func test_a_hauler_first_takes_the_bales_at_its_own_base() -> void:
	_survey()
	crew.bales.append({"id": 2, "cell": DONE, "value": 20.0, "claimed": ""})
	assert_eq(Ride.move_on(sites).size(), 1)
	assert_eq(hauler.hub, DONE)


func test_no_more_robots_than_blocks_and_no_ride_to_a_clean_or_closed_base() -> void:
	_survey()
	for i: int in 4:
		crew.spawn("scoopie", 1, DONE, DONE)
	for i: int in 5:
		Ride.move_on(sites)
	assert_eq(crew.hub_robots(HOME).filter(func(u: Dictionary) -> bool: return u.role == "clean").size(), 1, "one block, one cleaner")
	crew.cells.set_junk(HOME, 0.0)
	assert_true(Ride.move_on(sites).is_empty(), "nothing is left on the planet")
	crew.cells.set_junk(HOME, 1.0)
	_trash(6)
	GameState.flags.bench_tier = 1
	assert_true(Ride.move_on(sites).is_empty(), "HOME has no open Bot Bay")


func test_the_crew_limit_does_not_stop_them_and_the_need_is_shared_out() -> void:
	_survey()
	var third := 5000
	crew.hubs.append(third)
	sm.sites.append({"cell": third})
	sm.built.append(1)
	sm.regions.append(grid.cells_around(third, 5))
	GameState.orbit.hub_plan["2"] = {"woken": true}
	GameState.orbit.bot_bays["2"] = true
	_survey()
	for i: int in 8:
		crew.cells.set_junk(sm.regions[0][i], 1.0)
		crew.cells.set_junk(sm.regions[2][i], 1.0)
	for i: int in 7:
		crew.spawn("scoopie", 1, DONE, DONE)
	for i: int in 10:
		Ride.move_on(sites)
	var count := func(hub: int) -> int: return crew.hub_robots(hub).filter(func(u: Dictionary) -> bool: return u.role == "clean").size()
	assert_eq(count.call(DONE), 0)
	assert_eq(count.call(HOME), 4)
	assert_eq(count.call(third), 4)
	assert_gt(4, fleet.crew_cap(), "more than this base could hire")


## Tidewell's North Quay, Corran Rig and Far Rig have dirty blocks on islets no crew can walk to.
func test_blocks_on_an_islet_neither_call_a_crew_nor_keep_one() -> void:
	_survey()
	var islet := grid.cells_around(HOME, 4)[-1]
	for nb: int in grid.neighbors(islet):
		crew.cells.set_state(nb, 5)
	crew.cells.set_junk(islet, 1.0)
	for i: int in 3:
		crew.spawn("scoopie", 1, DONE, DONE)
	for i: int in 5:
		Ride.move_on(sites)
	var cleaners := func(hub: int) -> int: return crew.hub_robots(hub).filter(func(u: Dictionary) -> bool: return u.role == "clean").size()
	assert_eq(cleaners.call(HOME), 1, "one block on land, one cleaner: the islet's block is not counted")
	crew.cells.set_junk(HOME, 0.0)
	crew.cells.set_junk(DONE, 1.0)
	crew.cells.set_junk(grid.neighbors(DONE)[0], 1.0)
	for u: Dictionary in crew.hub_robots(DONE):
		crew.transfer(u, HOME)
	for i: int in 5:
		Ride.move_on(sites)
	assert_eq(cleaners.call(DONE), 2, "only the islet is left at HOME, so its crew leaves for the two blocks")


func test_crews_may_move_on_on_every_planet() -> void:
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_true(BotFabricator.feature(pid, "crew_shuttle"), pid)
	for own: String in ["sand_sifter", "frost_plow", "scrap_cutter"]:  # the Dredger works on water, so it stays
		assert_eq(SphereFleet.crew_of_type(own), "clean", own)
