extends GutTest
## The centre of each block has a building. Their streets are open.
## A visible hauler must be able to use those streets without taking
## the same shortcut across a real lake.

const TOWN := 100
var crew: SphereCrew
var driver: Dictionary
var start: Vector3
var pile: Vector3
var _old: Array


func before_each() -> void:
	_old = [GameState.upgrades, GameState.stats, GameState.currencies, GameState._income_log, SphereCrew.active]
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var g := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(g.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(g.radius_m)
	start = g.centers[TOWN]
	pile = SphereMath.advance(start, SphereGrid.frame(start).x, 64.0 / surface.radius)[0]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 200
	crew.hubs = PackedInt32Array([crew.hub_cell, TOWN])
	crew.depot_points[TOWN] = start
	crew.focus = Node3D.new()
	crew.add_child(crew.focus)
	crew.focus.global_position = surface.ground(start)
	driver = crew.spawn("haulbug", 0, TOWN, TOWN)
	crew.bales.append({"id": 1, "dir": pile, "cell": g.cell_at(pile), "value": 7.0, "claimed": ""})


func after_each() -> void:
	GameState.upgrades = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState._income_log = _old[3]
	SphereCrew.active = _old[4]


func _start_route(lake: bool) -> SphereBot:
	var g := crew.grid
	var across := SphereGrid.frame(start)
	var mid := start.slerp(pile, 0.5)
	var walls := [[mid, 2.0]]
	for h: int in g.cells_within(mid, 112.0):
		var x := across.x.dot(g.centers[h]) * g.radius_m
		if x > 20.0 and x < 44.0:
			walls.append([g.centers[h], 1.0])
			if lake:
				crew.cells.state[h] = 5
	crew.set_obstacles("town", walls)
	crew._refresh_swarm_obstacles(2.0)
	var route := crew.route(TOWN, g.cell_at(pile), "haul")
	assert_gt(route.size(), 10, "the full block route really is a detour")
	assert_true(crew._find_haul(driver, TOWN))
	return driver.bot


func test_hauler_uses_the_open_street_for_a_real_sale() -> void:
	var bot := _start_route(false)
	assert_false(crew._dry_street(start, pile), "the straight line goes through a building")
	assert_lt(bot.distance_to_goal(), 90.0)
	assert_eq(bot.path.size(), 1, "one turn around the wall")
	assert_true(crew._dry_street(start, bot.goal))
	assert_true(crew._dry_street(bot.goal, pile))
	var elapsed := 0.0
	for step: int in 1200:
		bot.step(0.05)
		crew.tick(0.05)
		elapsed += 0.05
		if crew.cashed > 0.0:
			break
	assert_lt(elapsed, 60.0, "including the loaded drive back")
	assert_eq(driver.log.hauled, 1.0)
	assert_true(driver.carry.is_empty())
	assert_almost_eq(crew.cashed, 7.0 * Hub.trade_mult(), 0.001)


func test_the_same_gap_over_water_keeps_the_ground_route() -> void:
	var bot := _start_route(true)
	assert_gt(bot.distance_to_goal(), 180.0)
	assert_eq(driver.mode, "to_bale")
	assert_eq(crew.cashed, 0.0)


## The first Haul Bug has rolled to the edge of its block. One bale
## is in reach, another sits right on the way home at the block centre.
func _yard_pile() -> void:
	crew.hub_cell = TOWN
	crew.hubs = PackedInt32Array([TOWN])
	var across := SphereGrid.frame(start).x
	var at: Vector3 = SphereMath.advance(start, across, 4.5 / crew.surface.radius)[0]
	var side: Vector3 = SphereMath.advance(start, across, 6.5 / crew.surface.radius)[0]
	(driver.bot as SphereBot).setup(crew.surface, at)
	assert_eq(crew.unit_cell(driver), TOWN)
	assert_eq(crew.grid.cell_at(side), TOWN)
	crew.bales.clear()
	crew.bales.append({"id": 1, "dir": start, "cell": TOWN, "value": 4.0, "claimed": ""})
	crew.bales.append({"id": 2, "dir": side, "cell": TOWN, "value": 7.0, "claimed": ""})


func test_visible_driver_takes_the_bale_in_reach_before_going_home(loaded: bool = use_parameters([false, true])) -> void:
	_yard_pile()
	if loaded:
		driver.carry.append(2.0)
	var here := crew.unit_dir(driver)
	crew.tick(0.05)
	assert_eq(driver.bale, 2)
	crew.tick(0.05)
	assert_eq(crew.unit_dir(driver), here)
	assert_eq(driver.carry.size(), 2 if loaded else 1)
	assert_eq(crew.cashed, 0.0)
	for i: int in 300:
		(driver.bot as SphereBot).step(0.05)
		crew.tick(0.05)
		if crew.cashed > 0.0:
			break
	assert_eq(driver.log.hauled, 3.0 if loaded else 2.0)
	assert_true(crew.bales.is_empty())
	assert_almost_eq(crew.cashed, (13.0 if loaded else 11.0) * Hub.trade_mult(), 0.001)


func test_first_dispatch_leaves_a_player_pickup_and_another_drivers_claim_alone() -> void:
	_yard_pile()
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	crew._bale_seq = 2
	crew.bales[1].claimed = "Other"
	var cube := JunkCube.create(BigNum.from_float(17.0), SphereBales.bale_info(10.0))
	crew.add_child(cube)
	cube.global_position = driver.bot.global_position
	view.adopt(cube)
	cube.set_carried(true)  # Lumi picked up before this frame's crew dispatch
	assert_true(crew._find_haul(driver, TOWN))
	assert_eq(driver.bale, 1)
	view.sync()
	assert_eq(driver.bale, 1, "no cancelled trip when the display catches up")
	assert_eq(crew.bales[1].claimed, "Other")
	assert_false(cube.is_queued_for_deletion())
	assert_true(driver.carry.is_empty())


func test_an_empty_driver_approaches_the_closer_pile_from_its_actual_position() -> void:
	_yard_pile()
	var next: Vector3 = SphereMath.advance(start, SphereGrid.frame(start).x, 8.0 / crew.surface.radius)[0]
	crew.bales[1].dir = next
	crew.bales[1].cell = crew.grid.cell_at(next)
	assert_true(crew._find_haul(driver, TOWN))
	assert_eq(driver.bale, 2)
	assert_gt((driver.bot as SphereBot).distance_to_goal(), SphereCrew.ARRIVE_M)
	crew.tick(0.05)
	assert_true(driver.carry.is_empty(), "drive into reach before collecting")


func test_a_bale_that_rolls_out_of_reach_needs_a_new_pickup(sync: String = use_parameters(["before", "after", "retired"])) -> void:
	_yard_pile()
	crew.bales.pop_front()  # only the one two metres from the forks
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	view.sync()
	var cube := view.cube_of(2)
	var bot: SphereBot = driver.bot
	crew.tick(0.05)
	assert_eq(driver.bale, 2)
	assert_lt(bot.distance_to_goal(), SphereCrew.ARRIVE_M)
	var moved: Vector3 = SphereMath.advance(start, SphereGrid.frame(start).x, 16.0 / crew.surface.radius)[0]
	cube.global_position = crew.surface.ground(moved)
	if sync == "retired":
		# The driver is still visible when Lumi walks beyond the cube's drawing range.
		crew.focus.global_position = crew.surface.ground(SphereMath.advance(start, SphereGrid.frame(start).x, -180.0 / crew.surface.radius)[0])
	if sync != "before":
		view.sync()
	crew.tick(0.05)
	assert_true(driver.carry.is_empty(), "nothing was at the original stop")
	assert_eq(crew.bales_waiting(TOWN), 1)
	assert_eq(crew.cashed, 0.0)
	if sync != "retired":
		assert_same(view.cube_of(2), cube, "Lumi can still pick it up")
		assert_false(cube.is_queued_for_deletion())
	crew.tick(0.05)
	assert_eq(driver.bale, 2)
	assert_gt(bot.distance_to_goal(), SphereCrew.ARRIVE_M)
	for i: int in 600:
		bot.step(0.05)
		crew.tick(0.05)
		if not driver.carry.is_empty():
			break
	assert_lte(bot.dir.angle_to(moved) * crew.surface.radius, SphereCrew.ARRIVE_M)
	assert_eq(driver.carry, [7.0])
	assert_true(crew.bales.is_empty())
	assert_eq(crew.cashed, 0.0)
	for i: int in 600:
		bot.step(0.05)
		crew.tick(0.05)
	assert_eq(driver.log.hauled, 1.0)
	assert_almost_eq(crew.cashed, 7.0 * Hub.trade_mult(), 0.001)


func test_offscreen_hauler_keeps_its_cell_route() -> void:
	_yard_pile()
	crew._demote(driver)
	assert_true(crew._find_haul(driver, TOWN))
	assert_eq(driver.bale, 1)
