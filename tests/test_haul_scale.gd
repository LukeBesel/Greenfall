extends GutTest
## A mixed fork of Lumi's and a Scoopie's bales. The scale at the end
## of the drive sets the price, even if it changed after the pickup.

const HOME := 100
const MANUAL_VALUE := 20.0


class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts := Outposts.new()
	var orbit: SliceOrbit


class Pilot extends Node3D:
	var stack: Array[JunkCube] = []

	func pop_carried_cube() -> JunkCube:
		return null if stack.is_empty() else stack.pop_back()


var crew: SphereCrew
var yard: Yard
var station: Outpost
var pickup: int
var robot_value: float
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active, JunkCube.planet_radius, GameState.world]
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.bale_view = SphereBales.new()
	crew.bale_view.crew = crew
	crew.add_child(crew.bale_view)
	yard = Yard.new()
	add_child_autofree(yard)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.hub.level = 2
	yard.depot.bare = true
	yard.depot.world = yard
	yard.depot.value_bonus = 0.25  # distinct from the station price
	yard.add_child(yard.depot)
	var origin := grid.centers[HOME]
	var road := SphereGrid.frame(origin).x
	yard.depot.global_position = surface.ground(origin)
	yard.add_child(yard.outposts)
	station = Outpost.new()
	yard.outposts.add_child(station)
	yard.outposts.items.append(station)
	station.global_position = surface.ground(SphereMath.advance(origin, road, 110.0 / grid.radius_m)[0])
	station.world = yard
	station.level = 1
	station._make_scale()
	pickup = grid.cell_at(SphereMath.advance(origin, road, 165.0 / grid.radius_m)[0])


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]


func _load_fork() -> void:
	var hauler := crew.spawn("haulbug", 0, pickup, HOME)
	var manual := SphereBales.bale_info(18.0)
	manual["perfect"] = true
	manual["volume"] = 18.0
	manual["dominant"] = "metal"
	var cube := JunkCube.create(BigNum.from_float(MANUAL_VALUE), manual)
	yard.add_child(cube)
	cube.freeze = true
	cube.global_position = crew.surface.ground(crew.grid.centers[pickup])
	crew.bale_view.adopt(cube)
	assert_gt(float(crew.bales[0].value), MANUAL_VALUE, "the home quote includes the bin bonus")
	var cleaner := crew.spawn("scoopie", 0, pickup, HOME)
	cleaner.hopper = 10.0
	crew._drop_bale(cleaner)
	robot_value = float(crew.bales[1].value)
	crew.units.erase(cleaner)
	for tick: int in 60:
		crew.run_far(0.5)
		if hauler.mode == "to_depot":
			break
	assert_eq(hauler.mode, "to_depot")
	assert_eq(hauler.carry.size(), 2)
	assert_eq(crew.cashed, 0.0)
	assert_eq(station.scale_depot.cashed, 0)
	assert_false(GameState.stats.has("outpost_bales"))


func _reload() -> void:
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))


## The original bin remains at the landing yard on the opposite side
## of the globe. HOME is now the local, second yard.
func _second_yard() -> Depot:
	var origin := crew.grid.centers[HOME]
	var landing := crew.grid.cell_at(-origin)
	crew.hub_cell = landing
	crew.depot_cell = landing
	crew.rings = SphereWork.REGION_RINGS  # full yard radius on the small test globe
	crew.hubs = PackedInt32Array([landing, HOME])
	yard.depot.global_position = crew.surface.ground(crew.grid.centers[landing])
	yard.outposts.hub_index = 1
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = OrbitSites.new()
	yard.orbit.add_child(yard.orbit.sites)
	var far := FarYard.attach(yard.orbit.sites)
	var local := Depot.new()
	local.bare = true
	local.world = yard
	yard.add_child(local)
	local.global_position = crew.surface.ground(SphereMath.advance(origin, SphereGrid.frame(origin).x, 13.0 / crew.grid.radius_m)[0])
	far._depots[1] = local
	return local


func _check_delivery(expected: float, outpost_bales: int) -> void:
	crew.run_far(90.0, 0.5)
	assert_eq(crew.units[0].log.hauled, 2.0)
	assert_true(crew.units[0].carry.is_empty())
	assert_eq(station.scale_depot.cashed, outpost_bales)
	assert_eq(int(GameState.stats.get("outpost_bales", 0)), outpost_bales)
	assert_almost_eq(crew.cashed, expected, 0.001)
	assert_almost_eq(float(crew.hub_log[HOME].cubes), expected, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.001)
	_reload()
	crew.run_far(10.0, 0.5)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.001)
	assert_eq(int(GameState.stats.get("outpost_bales", 0)), outpost_bales)


func test_workshop_quote_matches_crew_capacity_and_the_scale_share_of_a_mixed_load() -> void:
	yard.hub.level = 1
	GameState.world["hub_level"] = 1
	var fleet := autofree(SphereFleet.new()) as SphereFleet
	fleet.world = yard
	assert_eq(fleet.crew_cap(), 3)
	_load_fork()
	yard.outposts = null
	_reload()
	var before := yard.depot.sell_factor()
	var cost: Dictionary = yard.hub.level_def(2).cost
	for id: String in cost:
		GameState.currencies[id] = BigNum.from_float(cost[id])
	var rows := BenchLists._base(yard)
	var index := rows.find_custom(func(item: Dictionary) -> bool: return item.id == "hub_level")
	assert_gte(index, 0)
	var item: Dictionary = rows[index]
	assert_eq(item.price, cost)
	var shown := ListDetail.squeeze_table(item.table)
	assert_eq(shown[1], tr("Scale +%d%%") % 0)
	assert_eq(shown[2], tr("Scale +%d%%") % 10)
	assert_eq(shown[3][0], [tr("Robots per crew"), "3 → 5"])
	assert_eq((shown[3] as Array).map(func(r: Array) -> String: return r[0]), [tr("Robots per crew"), tr("Opens"), tr("Research")])
	assert_true(item.act.call())
	assert_eq(fleet.crew_cap(), 5)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	assert_almost_eq(yard.depot.sell_factor(), before * 1.1, 0.0001)
	_check_delivery(MANUAL_VALUE * before * 1.1 + robot_value * Hub.trade_mult(), 0)


func test_weigh_station_takes_both_bales_at_its_own_price_after_continue() -> void:
	_load_fork()
	_reload()
	_check_delivery((MANUAL_VALUE + robot_value) * station.scale_depot.sell_factor(), 2)


func test_offscreen_driver_delivers_its_load_when_lumi_takes_the_last_bale() -> void:
	_load_fork()
	_reload()
	var driver := crew.units[0]
	var origin := crew.grid.centers[HOME]
	var across: Vector3 = SphereMath.advance(origin, -SphereGrid.frame(origin).x, 180.0 / crew.surface.radius)[0]
	crew.focus = Node3D.new()
	yard.add_child(crew.focus)
	crew.focus.global_position = crew.surface.ground(across)
	assert_gt(crew._focus_dist(crew.unit_dir(driver)), SphereCrew.DEMOTE_M)
	var cube := JunkCube.create(BigNum.from_float(17.0), SphereBales.bale_info(10.0))
	yard.add_child(cube)
	cube.global_position = crew.focus.global_position
	crew.bale_view.adopt(cube)
	assert_true(crew.can_haul(HOME, crew.bales[0].cell))
	cube.set_carried(true)  # Lumi beat the driver to the last pickup between display updates.
	crew.tick(crew.far_every)
	assert_eq(crew.bales[0].claimed, "")
	assert_eq(driver.mode, "to_depot")
	crew.bale_view.sync()
	assert_eq(driver.mode, "to_depot")
	assert_false(cube.is_queued_for_deletion())
	_check_delivery((MANUAL_VALUE + robot_value) * station.scale_depot.sell_factor(), 2)


func test_loose_delivery_waits_for_an_aborted_launch_before_paying() -> void:
	var pad := station.scale_depot
	var bale := JunkCube.create(BigNum.from_float(MANUAL_VALUE), {})
	yard.add_child(bale)
	bale.global_position = pad.global_position
	bale.set_meta("crew_delivery", true)
	yard.launching = true
	pad._physics_process(1.0)
	assert_eq(pad.cashed, 0)
	assert_false(bale.claimed)
	assert_true(GameState.get_currency("cubes").is_zero())
	yard.launching = false
	var previous := Loader.active
	Loader.active = true
	for i in 80:
		pad._physics_process(0.1)
	Loader.active = previous
	assert_eq(pad.cashed, 0, "the screen is still covering the incoming yard")
	assert_false(bale.claimed)
	assert_true(GameState.get_currency("cubes").is_zero())
	pad._physics_process(0.1)
	pad._physics_process(0.1)
	assert_eq(pad.cashed, 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), MANUAL_VALUE * pad.sell_factor(), 0.001)


func test_a_paid_scale_takes_the_next_bale_sooner_and_pays_its_listed_rate(level: int = use_parameters([1, 2, 3])) -> void:
	yard.hub.level = 5
	var pad := station.scale_depot
	var basic := pad.sell_factor()
	var bonus := float(Outposts.level_def(level).sell_bonus)
	station.level = level
	station._make_scale()
	var pilot := Pilot.new()
	yard.add_child(pilot)
	pilot.global_position = pad.global_position
	pad.patch = pilot
	for i: int in 2:
		var bale := JunkCube.create(BigNum.from_float(MANUAL_VALUE), {})
		yard.add_child(bale)
		bale.set_carried(true)
		pilot.stack.append(bale)
	var price := basic * (1.0 + bonus) * MANUAL_VALUE
	pad._physics_process(0.0)
	assert_eq(pad.cashed, 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), price, 0.001)
	pad._physics_process(0.11)
	assert_eq(pad.cashed, 1, "a stack feeds one bale at a time")
	pad._physics_process(0.02)
	assert_eq(pad.cashed, 1 if level == 1 else 2, "the Big Skip's shorter interval survives the Recharge Pad")
	pad._physics_process(0.04)
	assert_eq(pad.cashed, 2)
	assert_eq(GameState.stats.outpost_bales, 2.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2.0 * price, 0.001)


func test_an_upgrade_during_the_drive_applies_to_the_whole_load() -> void:
	_load_fork()
	var old_factor := station.scale_depot.sell_factor()
	station.level = 2
	station._make_scale()
	assert_almost_eq(station.scale_depot.sell_factor(), old_factor * 1.15, 0.0001)
	_check_delivery((MANUAL_VALUE + robot_value) * old_factor * 1.15, 2)


func test_big_skip_keeps_the_original_bale_prices_across_continue() -> void:
	var basic := station.scale_depot.sell_factor()
	station.level = 2
	station._make_scale()
	_load_fork()
	_reload()
	_check_delivery((MANUAL_VALUE + robot_value) * basic * 1.15, 2)


func test_a_sleeping_outpost_keeps_both_bales_aboard_until_the_home_drop() -> void:
	_load_fork()
	yard.outposts = null
	for tick: int in 120:
		crew.run_far(0.5)
		if crew.units[0].mode == "idle":
			break
	assert_eq(crew.units[0].carry.size(), 2)
	assert_eq(crew.units[0].log.hauled, 0.0)
	assert_eq(crew.cashed, 0.0)
	_reload()
	_check_delivery(MANUAL_VALUE * yard.depot.sell_factor() + robot_value * Hub.trade_mult(), 0)
	assert_eq(yard.depot.cashed, 2)


func test_near_the_second_yard_only_its_pad_gets_the_sale_after_continue() -> void:
	var local := _second_yard()
	var origin := crew.grid.centers[HOME]
	pickup = crew.grid.cell_at(SphereMath.advance(origin, SphereGrid.frame(origin).x, 36.0 / crew.grid.radius_m)[0])
	_load_fork()
	assert_ne(crew.units[0].drop, "outpost")
	var at := crew.unit_dir(crew.units[0])
	_reload()
	assert_lt(crew.unit_dir(crew.units[0]).angle_to(at), 0.00001)
	assert_eq(crew.units[0].carry.size(), 2)
	assert_eq(local.cashed, 0)
	_check_delivery(MANUAL_VALUE * local.sell_factor() + robot_value * Hub.trade_mult(), 0)
	assert_eq(local.cashed, 2)
	assert_eq(yard.depot.cashed, 0)
	assert_false(crew.hub_log.has(crew.hub_cell))


func test_the_far_stations_own_receipt_does_not_credit_either_pad() -> void:
	var local := _second_yard()
	_load_fork()
	assert_eq(crew.units[0].drop, "outpost")
	_reload()
	_check_delivery((MANUAL_VALUE + robot_value) * station.scale_depot.sell_factor(), 2)
	assert_eq(local.cashed, 0)
	assert_eq(yard.depot.cashed, 0)


func test_an_island_scale_cannot_hide_the_next_closest_working_station() -> void:
	_second_yard()
	var g := crew.grid
	var origin := g.centers[HOME]
	var here: Vector3 = SphereMath.advance(origin, SphereGrid.frame(origin).x, 200.0 / g.radius_m)[0]
	var island := g.cell_at(SphereMath.advance(here, SphereGrid.frame(here).z, 60.0 / g.radius_m)[0])
	var shore := g.cells_around(island, 1)
	for c: int in g.cells_around(island, 2):
		if not shore.has(c):
			crew.cells.state[c] = 5
	var other := Outpost.new()
	yard.outposts.add_child(other)
	yard.outposts.items.push_front(other)
	other.global_position = crew.surface.ground(g.centers[island])
	other.world = yard
	other.level = 1
	other._make_scale()
	other.scale_depot.global_position = other.global_position
	assert_true(other.working())
	assert_true(crew.can_haul(HOME, g.cell_at(here)))
	assert_false(crew.can_haul(HOME, island))
	assert_lt(here.angle_to(g.centers[island]), here.angle_to(station.scale_depot.global_position.normalized()))
	assert_eq(crew._nearest_scale(HOME, here), station.scale_depot)


func test_a_mixed_gantry_queue_sells_two_loads_here_before_driving_back_to_the_yard() -> void:
	var local := _second_yard()
	var outer := station.scale_depot.global_position.normalized()
	var inner := local.global_position.normalized()
	var driver := crew.spawn("haulbug", 0, crew.grid.cell_at(outer), HOME)
	# Nine player bales beside the station and three crew bales at the yard.
	# A six-slot fork needs one full and one partial sale at the station.
	for i: int in 12:
		var d := outer if i < 9 else inner
		var bale := {"id": i + 1, "dir": d, "cell": crew.grid.cell_at(d), "value": 4.0, "claimed": ""}
		if i < 9:
			bale["raw"] = MANUAL_VALUE
			bale["value"] = MANUAL_VALUE * yard.depot.sell_factor() / Hub.trade_mult()
		crew.bales.append(bale)
	for tick: int in 180:
		crew.run_far(0.5)
		if local.cashed > 0 or station.scale_depot.cashed >= 9:
			break
	assert_eq(station.scale_depot.cashed, 9)
	assert_eq(local.cashed, 0)
	assert_eq(driver.log.hauled, 9.0)
	var received := 9.0 * MANUAL_VALUE * station.scale_depot.sell_factor()
	assert_almost_eq(crew.cashed, received, 0.001)
	_reload()
	crew.run_far(90.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_eq(local.cashed, 3)
	assert_eq(crew.units[0].log.hauled, 12.0)
	assert_eq(GameState.stats.outpost_bales, 9.0)
	assert_eq(yard.depot.cashed, 0)
	assert_almost_eq(crew.cashed, received + 12.0 * Hub.trade_mult(), 0.001)


func test_changing_the_active_site_preserves_the_load_until_it_comes_back_to_its_yard() -> void:
	var local := _second_yard()
	_load_fork()
	assert_eq(crew.units[0].drop, "outpost")
	yard.outposts.hub_index = 0
	for tick: int in 120:
		crew.run_far(0.5)
		if crew.units[0].mode == "idle":
			break
	assert_eq(crew.units[0].mode, "idle", "the other yard cannot accept this load")
	assert_eq(crew.units[0].carry.size(), 2)
	assert_eq(crew.cashed, 0.0)
	var at := crew.unit_dir(crew.units[0])
	_reload()
	assert_lt(crew.unit_dir(crew.units[0]).angle_to(at), 0.00001)
	assert_eq(crew.units[0].carry.size(), 2)
	crew.run_far(1.0, 0.5)
	assert_eq(crew.units[0].mode, "to_depot")
	assert_ne(crew.units[0].drop, "outpost")
	assert_eq(local.cashed, 0)
	assert_eq(crew.cashed, 0.0)
	_check_delivery(MANUAL_VALUE * local.sell_factor() + robot_value * Hub.trade_mult(), 0)
	assert_eq(local.cashed, 2)
	assert_eq(yard.depot.cashed, 0)


func test_a_conveyor_handoff_transfers_raw_bales_without_paying_early() -> void:
	_load_fork()
	_reload()
	crew.run_far(0.1, 0.1)
	var u := crew.units[0]
	assert_eq(u.mode, "to_depot")
	crew._promote(u)
	GameState.world["stations"] = {"conveyor": true}
	var machines := Stations.new()
	machines.world = yard
	yard.add_child(machines)
	machines.global_position = (u.bot as SphereBot).global_position - Stations.HOPPER_POS
	var cubes: Array[JunkCube] = []
	crew.add_cube_fn = func(cube: JunkCube) -> void:
		yard.add_child(cube)
		cubes.append(cube)
	crew._haul_target(u)
	assert_eq(u.drop, "conveyor")
	crew._arrive(u)
	assert_eq(cubes.size(), 2)
	var total := 0.0
	for cube: JunkCube in cubes:
		total += cube.value.to_float()
		if cube.value.to_float() == MANUAL_VALUE:
			assert_true(cube.info.get("perfect", false))
			assert_eq(cube.info.get("volume", 0.0), 18.0)
			assert_eq(cube.info.get("dominant", ""), "metal")
	assert_false(u.has("manual_info"), "the next load starts clean")
	assert_almost_eq(total, MANUAL_VALUE + robot_value, 0.001)
	assert_eq(crew.cashed, 0.0)
	assert_false(GameState.stats.has("outpost_bales"))


func test_the_scale_leaves_a_loose_delivery_until_the_story_resumes() -> void:
	var sales := GameState._crew_sales
	GameState._crew_sales = []
	var pad := station.scale_depot
	var amount := Currencies.crew_pay(MANUAL_VALUE * pad.sell_factor())
	var bale := JunkCube.create(BigNum.from_float(MANUAL_VALUE), {})
	yard.add_child(bale)
	bale.global_position = pad.global_position
	bale.set_meta("crew_delivery", true)
	var pause := StoryPause.new()
	add_child_autofree(pause)
	pause.set_paused(true)
	pad._physics_process(0.0)
	pause.set_paused(false)
	assert_eq(pad.cashed, 0)
	assert_false(bale.claimed)
	assert_true(GameState.get_currency("cubes").is_zero())
	pad._physics_process(0.1)
	pad._physics_process(0.1)
	assert_eq(pad.cashed, 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), amount, 0.001)
	assert_false(GameState._crew_sales.is_empty())
	GameState._crew_sales = sales
