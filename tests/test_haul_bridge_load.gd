extends GutTest
## The landing crew has just picked up its first bale east of the Wend.
## A west-bank bale appears on the way back. Exercise actual pickup routes,
## cargo and deposits on a small grid with the normal bridge and fork rules.

const HOME := 100
var crew: SphereCrew
var east: int
var west: int
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active]
	GameState.flags = {Bellford.FLAG_FIXED: true}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	var town := Bellford.new()
	autofree(town)
	town.bridge = BellfordBridge.new()
	add_child_autofree(town.bridge)
	var home := grid.centers[HOME]
	var ramp := SphereMath.advance(home, SphereGrid.frame(home).x, 140.0 / grid.radius_m)
	var start: Vector3 = ramp[0]
	var forward: Vector3 = ramp[1]
	town.bridge.global_transform = Transform3D(Basis(forward, start, forward.cross(start)), surface.ground(start))
	east = grid.cell_at(SphereMath.advance(start, forward, 75.0 / grid.radius_m)[0])
	west = grid.cell_at(home.slerp(start, 0.5))
	town.east_cells = grid.cells_around(east, 2)
	town.west_cells = grid.cells_around(west, 2)
	crew.set_banks(5, town)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]


## A Haul Bug has just stopped beside the next bale in the same block.
## Even when Lumi leaves, it must reach both the load and the drop slot.
func test_a_distant_driver_crosses_a_clear_pile_without_doubling_back() -> void:
	var g := crew.grid
	var home := g.centers[HOME]
	var middle: Vector3 = SphereMath.advance(home, SphereMath.any_perpendicular(home), 4.0 / g.radius_m)[0]
	var side := home.cross(middle).normalized()
	var at: Vector3 = SphereMath.advance(middle, side, 3.0 / g.radius_m)[0]
	var bale: Vector3 = SphereMath.advance(middle, -side, 3.0 / g.radius_m)[0]
	crew.set_obstacles("site0", [[g.centers[west], 1.0]])
	crew.depot_points[HOME] = home
	var bug := crew.spawn("haulbug", 0, HOME, HOME, "", "", at)
	crew.bales.append({"id": 1, "cell": HOME, "dir": bale, "claimed": "", "value": 11.0})
	assert_true(crew._find_haul(bug, HOME))
	assert_eq(bug.rec.goal, bale)
	assert_true(bug.rec.path.is_empty())
	crew.run_far(3.0 / bug.rec.speed, 0.25)
	assert_true(bug.carry.is_empty(), "the driver still has to travel six metres")
	assert_almost_eq(crew.unit_dir(bug).angle_to(middle) * g.radius_m, 0.0, 0.01)
	crew.run_far(3.1 / bug.rec.speed, 0.25)
	assert_eq(bug.carry, [11.0])
	crew.run_far(0.25)
	assert_eq(bug.rec.goal, crew._drop_spot(bug))
	assert_true(bug.rec.path.is_empty())
	assert_eq(crew.cashed, 0.0)
	crew.run_far(10.0, 0.25)
	assert_eq(bug.log.hauled, 1.0)
	assert_almost_eq(crew.cashed, 11.0 * Hub.trade_mult(), 0.001)


func test_a_short_pickup_keeps_the_original_turn_when_the_street_is_not_safe(reason: String = use_parameters(["wall", "shore", "legacy", "no walls"])) -> void:
	var g := crew.grid
	var home := g.centers[HOME]
	var next := g.neighbors(HOME)[0]
	var middle := home.slerp(g.centers[next], 0.47)
	var side := home.cross(middle).normalized()
	var at: Vector3 = SphereMath.advance(middle, side, 3.0 / g.radius_m)[0]
	var bale: Vector3 = SphereMath.advance(middle, -side, 3.0 / g.radius_m)[0]
	assert_eq(g.cell_at(at), HOME)
	assert_eq(g.cell_at(bale), HOME)
	if reason != "no walls":
		crew.set_obstacles("site0", [[middle if reason == "wall" else g.centers[west], 1.0]])
	if reason == "shore":
		crew.cells.state[next] = 5
	if reason == "legacy":
		crew.crossing = null
	var bug := crew.spawn("haulbug", 0, HOME, HOME, "", "", at)
	crew.bales.append({"id": 1, "cell": HOME, "dir": bale, "claimed": "", "value": 11.0})
	assert_true(crew._find_haul(bug, HOME))
	assert_eq(bug.rec.goal, home)
	assert_eq(bug.rec.path, [bale])


## A ring of blocked hex centres can send the home hauler round the
## outskirts. Keep the detour deliberately long, independent of A* ties.
func _town_route(visible: bool, returning: bool) -> Array[Vector3]:
	var g := crew.grid
	var frame := BellfordRiver.frame(g.centers[HOME], g.radius_m)
	var around := g.cell_at(BellfordRiver.to_dir(frame, Vector2(0, -150)))
	var cells := PackedInt32Array([HOME, around, crew.crossing.west_end, crew.crossing.east_end, east])
	if returning:
		cells.reverse()
	var bug := crew.spawn("haulbug", 0, cells[0], HOME)
	if visible:
		crew._promote(bug)
	crew._go(bug, cells)
	crew._append_goal(bug, g.centers[cells[-1]])
	var points: Array[Vector3] = [crew.unit_dir(bug)]
	if visible:
		points.append(bug.bot.goal)
		points.append_array(bug.bot.path)
	else:
		points.append(bug.rec.goal)
		points.append_array(bug.rec.path)
	return points


func _length(points: Array[Vector3]) -> float:
	var length := 0.0
	for i: int in range(1, points.size()):
		length += points[i - 1].angle_to(points[i]) * crew.grid.radius_m
	return length


func test_haulers_take_the_open_street_without_skipping_either_bridge_ramp() -> void:
	var g := crew.grid
	var frame := BellfordRiver.frame(g.centers[HOME], g.radius_m)
	var block := BellfordRiver.to_dir(frame, Vector2(72, 0))
	crew.swarm = SphereSwarm.new(crew.surface)
	crew.set_obstacles("site0", [[block, 6.0]])
	for visible: bool in [false, true]:
		if visible:
			crew._refresh_swarm_obstacles(2.5)
		else:
			# [o042] set_obstacles now builds the swarm's walls at once so a re-plan can pull round them.
			# With Lumi away from town no near body reads them: clear them so the record route is planned alone.
			crew.swarm.obstacles = []
		for returning: bool in [false, true]:
			var route := _town_route(visible, returning)
			var lane: Array = crew.crossing.lanes[crew.crossing.west_end if returning else crew.crossing.east_end]
			assert_true(route.has(lane[0]))
			assert_eq(route.find(lane[1]), route.find(lane[0]) + 1)
			assert_lt(_length(route), 290.0, "use the street beside the blocks")
			for i: int in range(1, route.size()):
				assert_gt(crew.arc_dist_m(route[i - 1], route[i], block), 7.1)


func test_rebuilt_walls_and_water_both_rule_out_a_yard_shortcut() -> void:
	var g := crew.grid
	var frame := BellfordRiver.frame(g.centers[HOME], g.radius_m)
	var block := BellfordRiver.to_dir(frame, Vector2(72, 0))
	var lane: Array = crew.crossing.lanes[crew.crossing.east_end]
	var side := signf(BellfordRiver.to_site(frame, lane[0]).y)
	var street := BellfordRiver.to_dir(frame, Vector2(72, side * CityLayout.PITCH * 0.5))
	var a := BellfordRiver.to_dir(frame, Vector2(0, side * CityLayout.PITCH * 0.5))
	var b := BellfordRiver.to_dir(frame, Vector2(144, side * CityLayout.PITCH * 0.5))
	assert_lt(crew.arc_dist_m(a, b, a.slerp(b, 0.5)), 0.01, "an obstacle on the surface path has no clearance")
	assert_almost_eq(crew.arc_dist_m(a, a, b), a.angle_to(b) * g.radius_m, 0.01)
	crew.set_obstacles("site0", [[block, 6.0]])
	assert_lt(_length(_town_route(false, false)), 290.0)
	crew.set_obstacles("site0", [[block, 6.0], [street, 3.0]])
	assert_gt(_length(_town_route(false, false)), 360.0, "a rebuilt wall blocks the lane")
	crew.set_obstacles("site0", [[block, 6.0]])
	crew.cells.state[g.cell_at(street)] = 5
	assert_gt(_length(_town_route(false, false)), 360.0, "keep the dry land route")


func _bale(cell: int, price: float, offset_m := 0.0) -> void:
	var direction := crew.grid.centers[cell]
	if offset_m > 0.0:
		# Beside the pickup rather than on the straight road to the depot.
		var side := direction.cross(crew.grid.centers[HOME]).normalized()
		direction = SphereMath.advance(direction, side, offset_m / crew.surface.radius)[0]
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "cell": crew.grid.cell_at(direction),
		"dir": direction, "value": price, "claimed": ""})


func _first_sale(hauler: Dictionary) -> void:
	for i: int in 600:
		crew.run_far(0.5)
		if crew.cashed > 0.0:
			print("[haul-bridge] first delivery %.1fs, %d bales, %.2f cubes, %d waiting" % [
				(i + 1) * 0.5, hauler.log.hauled, crew.cashed, crew.bales.size()])
			return
	fail_test("the first load never reached the depot")


func test_close_east_pile_fills_the_fork_before_crossing_back() -> void:
	var hauler := crew.spawn("haulbug", 0, east)
	_bale(east, 5.0)
	for i: int in 5:
		_bale(east, 30.0, 8.0 + i)
		_bale(west, 12.0)
	_first_sale(hauler)
	assert_eq(hauler.log.hauled, 6.0)
	assert_almost_eq(crew.cashed, 155.0 * Hub.trade_mult(), 0.01, "take the five nearby bales first")
	assert_eq(crew.bales_waiting(HOME), 5)
	crew.run_far(260.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_eq(hauler.log.hauled, 11.0)
	assert_almost_eq(crew.cashed, 215.0 * Hub.trade_mult(), 0.01)


func test_lone_east_bale_is_delivered_without_waiting_for_more() -> void:
	var hauler := crew.spawn("haulbug", 0, east)
	_bale(east, 5.0)
	_first_sale(hauler)
	assert_almost_eq(crew.cashed, 5.0 * Hub.trade_mult(), 0.01)
	assert_eq(hauler.log.hauled, 1.0)


func test_loaded_trip_can_collect_an_item_on_the_way_home() -> void:
	var hauler := crew.spawn("haulbug", 0, east)
	_bale(east, 5.0)
	_bale(west, 12.0)
	_first_sale(hauler)
	assert_almost_eq(crew.cashed, 17.0 * Hub.trade_mult(), 0.01)
	assert_eq(hauler.log.hauled, 2.0)


func test_failed_last_pickup_sends_a_partial_load_home(reason: String = use_parameters(["stall", "no path"])) -> void:
	var hauler := crew.spawn("haulbug", 0, west)
	hauler.carry.append_array([1.0, 2.0, 3.0, 4.0, 5.0])
	# Five different streets share the same approach. After five stalls
	# the first street would already be eligible again.
	_bale(east, 30.0)
	for cell: int in crew.grid.neighbors(east).slice(0, 4):
		_bale(cell, 30.0)
	if reason == "stall":
		crew._promote(hauler)
		assert_true(crew._find_haul(hauler, west))
		assert_eq(hauler.mode, "to_bale")
		crew._check_stall(hauler, 0.0)
		crew._check_stall(hauler, SphereCrew.STALL_S + 0.1)
		crew._demote(hauler)
	else:
		# The yard survey sees dry east streets, but the mandatory
		# west ramp has no dry approach.
		for cell: int in crew.grid.neighbors(crew.crossing.west_end):
			crew.cells.state[cell] = 5
		assert_true(crew.can_haul(HOME, east))
		assert_true(crew._find_haul(hauler, west))
	assert_eq(hauler.mode, "to_depot")
	assert_eq(hauler.bale, -1)
	assert_eq(crew._skip.size(), 1)
	for bale: Dictionary in crew.bales:
		assert_eq(bale.claimed, "")
	assert_eq(hauler.carry.size(), 5)
	assert_eq(crew.cashed, 0.0)
	_first_sale(hauler)
	assert_eq(hauler.log.hauled, 5.0)
	assert_almost_eq(crew.cashed, 15.0 * Hub.trade_mult(), 0.01)
	assert_eq(crew.bales.size(), 5)


func test_another_street_is_not_part_of_the_pickup() -> void:
	var hauler := crew.spawn("haulbug", 0, east)
	_bale(east, 5.0)
	_bale(east, 30.0, 24.0)
	for i: int in 5:
		_bale(west, 12.0)
	_first_sale(hauler)
	assert_almost_eq(crew.cashed, 65.0 * Hub.trade_mult(), 0.01)
	assert_eq(crew.bales_waiting(HOME), 1)



func _ready_trip() -> Dictionary:
	var hauler := crew.spawn("haulbug", 0, HOME)
	hauler.log.hauled = float(6 * (SphereCrew.EAST_LOAD_INTERVAL - 1))
	return hauler


func _pickup_cell(hauler: Dictionary) -> int:
	if not crew._find_haul(hauler, HOME):
		return -1
	var index := crew._bale_index(int(hauler.bale))
	return int(crew.bales[index].cell) if index != -1 else -1


func test_only_one_hauler_takes_the_old_load_after_continue() -> void:
	_ready_trip()
	_ready_trip()
	for i: int in 12:
		_bale(east, 30.0)
		_bale(west, 5.0)
	crew.from_dict(crew.to_dict())
	# A second worker can ask first, while the crossing has no reservations.
	assert_eq(_pickup_cell(crew.units[1]), west)
	assert_eq(_pickup_cell(crew.units[0]), east)


func test_only_another_home_hauler_can_cover_the_alternate_turn() -> void:
	var hauler := _ready_trip()
	hauler.log.hauled += 6 * SphereCrew.EAST_LOAD_INTERVAL
	crew.spawn("scoopie", 0, HOME)
	crew.spawn("haulbug", 0, west, west)
	for i: int in 6:
		_bale(east, 30.0)
	_bale(west, 5.0)
	assert_eq(_pickup_cell(hauler), west, "keep selling locally while alone")
	crew._drop_job(hauler)
	crew.spawn("haulbug", 0, HOME)
	assert_eq(_pickup_cell(hauler), east, "local work now has cover")


func test_extra_crossing_needs_four_eligible_loads_and_a_free_driver(
		scenario: String = use_parameters(["covered", "short", "solo", "claimed", "cooldown", "loaded", "newer", "third"])) -> void:
	var lead := crew.spawn("haulbug", 0, HOME)
	lead.log.hauled = 12.0 if scenario == "third" else 6.0
	if scenario == "loaded":
		lead.carry.append(5.0)
	if scenario == "newer":
		_bale(west, 5.0)
	# Exactly one full pile. The other three loads are spread across four blocks.
	for i: int in 6:
		_bale(east, 30.0)
	var side := crew.grid.neighbors(east)
	for i: int in (17 if scenario == "short" else 18):
		_bale(side[i % 4], 30.0)
	if scenario == "claimed":
		_bale(east, 30.0)  # still four available loads, but another driver is headed east
		crew.bales[0].claimed = "other"
	if scenario == "cooldown":
		crew._skip[side[0]] = crew._t + SphereCrew.SKIP_S
	for i: int in 6:
		_bale(west, 5.0)
	if scenario == "solo":
		crew.spawn("haulbug", 0, west, west)
	else:
		var other := crew.spawn("haulbug", 0, HOME)
		other.log.hauled = lead.log.hauled
		if scenario != "newer":
			assert_eq(_pickup_cell(other), west, "the second driver keeps the local route")
	assert_eq(_pickup_cell(lead), east if scenario == "covered" else west, scenario)


func test_four_scattered_loads_still_wait_for_the_fourth_trip(
		delivered: int = use_parameters([6, 18])) -> void:
	var lead := crew.spawn("haulbug", 0, HOME)
	lead.log.hauled = float(delivered)
	crew.spawn("haulbug", 0, HOME)
	var side := crew.grid.neighbors(east)
	for i: int in 24:
		_bale(side[i % 5], 30.0)
	_bale(west, 5.0)
	assert_eq(_pickup_cell(lead), west if delivered == 6 else side[0])


func test_small_skipped_or_blocked_piles_never_draw_the_hauler_away() -> void:
	var hauler := _ready_trip()
	for i: int in 5:
		_bale(east, 30.0)
	_bale(crew.grid.nbr[east * SphereGrid.MAX_N], 30.0)
	_bale(west, 5.0)
	assert_eq(_pickup_cell(hauler), west, "six bales spread across two streets")
	crew._drop_job(hauler)
	_bale(east, 30.0)
	crew._skip[east] = crew._t + SphereCrew.SKIP_S
	assert_eq(_pickup_cell(hauler), west, "let a failed route cool down")
	crew._drop_job(hauler)
	crew._skip.clear()
	GameState.flags[Bellford.FLAG_FIXED] = false
	assert_eq(_pickup_cell(hauler), west, "the road is closed")


func test_old_near_work_and_existing_east_reservations_are_respected() -> void:
	var hauler := _ready_trip()
	_bale(west, 5.0)
	for i: int in 7:
		_bale(east, 30.0)
	assert_eq(_pickup_cell(hauler), west, "the local group came first")
	crew._drop_job(hauler)
	crew.bales.push_back(crew.bales.pop_front())
	crew.bales[0].claimed = "other"
	assert_eq(_pickup_cell(hauler), west, "another hauler is already headed east")


func _scattered_load(center: int, count: int) -> void:
	var streets := crew.grid.cells_around(center, 2)
	for i: int in count:
		_bale(streets[i], 30.0)


func test_old_scattered_bales_get_a_turn_only_with_a_longer_queue() -> void:
	var hauler := _ready_trip()
	_scattered_load(east, 11)
	var oldest := int(crew.bales[0].cell)
	_bale(west, 5.0)
	assert_eq(_pickup_cell(hauler), west, "less than two older loads")
	crew._drop_job(hauler)
	_bale(east, 30.0)
	assert_eq(_pickup_cell(hauler), west, "the twelfth came after the nearby job")
	crew._drop_job(hauler)
	crew.bales.push_back(crew.bales.pop_at(11))
	crew.from_dict(crew.to_dict())
	hauler = crew.units[0]
	assert_eq(_pickup_cell(hauler), oldest, "the queue order survives Continue")
	crew._drop_job(hauler)
	hauler.log.hauled = 0.0
	assert_eq(_pickup_cell(hauler), west, "ordinary trips stay local")


func test_scattered_loads_respect_partial_forks_claims_and_failed_routes() -> void:
	var hauler := _ready_trip()
	_scattered_load(east, 12)
	_bale(west, 5.0)
	hauler.carry.append(6.0)
	assert_eq(_pickup_cell(hauler), west, "never send a loaded fork out to an older street")
	crew._drop_job(hauler)
	hauler.carry.clear()
	crew._skip[int(crew.bales[0].cell)] = crew._t + SphereCrew.SKIP_S
	assert_eq(_pickup_cell(hauler), west, "unreachable work does not count")
	crew._drop_job(hauler)
	crew._skip.clear()
	crew.bales[0].claimed = "other"
	_bale(east, 30.0)
	assert_eq(_pickup_cell(hauler), west, "a crossing is already reserved")


func test_older_west_streets_and_fresh_local_bales_both_reach_the_scale() -> void:
	var hauler := _ready_trip()
	_scattered_load(west, 12)
	for i: int in 18:
		_bale(HOME, 5.0)
	assert_eq(_pickup_cell(hauler), west, "farther streets on this bank also get a turn")
	assert_eq(crew.cashed, 0.0, "a reservation earns nothing")
	_first_sale(hauler)
	assert_gt(crew.cashed, 30.0 * Hub.trade_mult(), "the older bale was physically delivered")
	assert_eq(int(hauler.log.hauled), 24)
	crew.run_far(240.0, 0.5)
	var near_sold := 18
	for item: Dictionary in crew.bales:
		if int(item.cell) == HOME:
			near_sold -= 1
	for price: float in hauler.carry:
		if price == 5.0:
			near_sold -= 1
	assert_gte(near_sold, 6, "nearby work keeps selling")
	assert_eq(int(hauler.log.hauled) - 18 + hauler.carry.size() + crew.bales.size(), 30)


func test_continuous_west_production_leaves_room_for_an_older_east_load() -> void:
	for run: Vector2i in [Vector2i(1, 12), Vector2i(2, 12), Vector2i(2, 64)]:
		var drivers := run.x
		var east_count := run.y
		crew.from_dict({})
		for k: int in drivers:
			crew.spawn("haulbug", 0, HOME)
		if east_count == 64:
			# Six east-bank piles from the earned Signal Heights checkpoint.
			var counts := [5, 15, 11, 14, 6, 13]
			var streets := crew.grid.cells_around(east, 1)
			for i: int in counts.size():
				for j: int in counts[i]:
					_bale(streets[i], 30.0)
		else:
			for i: int in east_count:
				_bale(east, 30.0)
		for i: int in 24:
			_bale(west, 5.0)
		# One new bale every four seconds keeps a west backlog for both crews.
		for tick: int in 120:
			_bale(west, 5.0)
			crew.run_far(4.0, 0.5)
		var sold := 0
		var loaded := 0
		var west_left := 0
		var east_left := 0
		for driver: Dictionary in crew.units:
			sold += int(driver.log.hauled)
			loaded += driver.carry.size()
			for price: float in driver.carry:
				if price == 30.0:
					east_left += 1
				else:
					west_left += 1
		for bale: Dictionary in crew.bales:
			if crew.crossing.east.has(int(bale.cell)):
				east_left += 1
			else:
				west_left += 1
		var east_sold := east_count - east_left
		var west_sold := 144 - west_left
		if east_count == 64:
			assert_gte(east_sold, 12, "two full loads from the flooded queue reach the scale")
			assert_gte(west_sold, 48, "the second driver keeps at least half the normal local throughput")
		assert_gte(east_sold, 6, "an older full load reached the depot")
		assert_gte(west_sold, 12, "the near side keeps selling")
		assert_eq(sold + loaded + crew.bales.size(), east_count + 144)
		assert_eq(sold, east_sold + west_sold)
		assert_almost_eq(crew.cashed, (30.0 * east_sold + 5.0 * west_sold) * Hub.trade_mult(), 0.01)
		print("[haul-bridge] %d haulers in 8 min, started with %d east, sold %d east, %d west, %.2f cubes" % [
			drivers, east_count, east_sold, west_sold, crew.cashed])


## Real moving bodies share one depot. Continue during the approach while
## other loads are still on the ground. Keep the same obstacle field.
func test_four_haulers_share_the_depot_and_keep_every_load_on_continue(
		fps: int = use_parameters([60, 30, 15])) -> void:
	crew.set_process(false)
	crew.swarm = SphereSwarm.new(crew.surface)
	crew.focus = Node3D.new()
	add_child_autofree(crew.focus)
	var home := crew.grid.centers[HOME]
	crew.focus.global_position = crew.surface.ground(home)
	var axis := SphereGrid.frame(home).x
	var radius := crew.surface.radius
	var machine: Vector3 = SphereMath.advance(home, axis, 12.0 / radius)[0]
	crew.set_obstacles("bay", [[machine, 2.0]])
	for i: int in 4:
		var dir: Vector3 = SphereMath.advance(home, axis.rotated(home, (i - 1.5) * 0.13), 26.0 / radius)[0]
		var unit := crew.spawn("haulbug", 0, crew.grid.cell_at(dir), HOME, "", "", dir)
		# At fixed count, powers of two expose any duplicated or missing load.
		unit.carry = [float(1 << i)]
		for j: int in 2:
			var at: Vector3 = SphereMath.advance(home, axis.rotated(home, (i - 1.5) * 0.24), (32.0 + j * 5.0) / radius)[0]
			crew._bale_seq += 1
			crew.bales.append({"id": crew._bale_seq, "dir": at, "cell": crew.grid.cell_at(at),
				"value": float(1 << (4 + i * 2 + j)), "claimed": ""})
	var paid := [0.0]
	crew.bale_cashed.connect(func(value: float) -> void: paid[0] += value)
	var closest := INF
	var expected := float((1 << 12) - 1) * Hub.trade_mult()
	var reloaded := false
	var searches := 0
	var dt := 1.0 / fps
	var finished := -1
	for frame: int in 120 * fps:
		var previous: int = crew._yard_drive._task
		# Omit meshes in this fixture but use the live crew's detour hook.
		crew.tick(dt)
		crew._yard_drive.update(crew)
		if previous == -1 and crew._yard_drive._task >= 0:
			searches += 1
		crew.swarm._frame = -1
		for unit: Dictionary in crew.units:
			var bot: SphereBot = unit.bot
			bot.set_process(false)
			bot.step(dt)
			closest = minf(closest, bot.dir.angle_to(machine) * radius - bot.body_radius - 2.0)
		if frame == roundi(1.5 * fps):
			crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
			assert_eq(crew.swarm.bots.size(), 4)
			var aboard := 0
			for bot: SphereBot in crew.swarm.bots:
				bot.set_process(false)
			for unit: Dictionary in crew.units:
				aboard += unit.carry.size()
			assert_gt(aboard, 0)
			assert_gt(crew.bales.size(), 0)
			reloaded = true
		if crew._yard_drive._task >= 0:
			await get_tree().process_frame
		if crew.cashed >= expected - 0.001 and finished < 0:
			finished = frame
		if finished >= 0 and frame > finished + 2 * fps:
			break
	print("[busy-yard] %d fps, searches %d, clearance %.3f m, paid %.3f, finished frame %d" % [fps, searches, closest, paid[0], finished])
	assert_true(reloaded)
	assert_gt(searches, 0)
	assert_gte(closest, -0.01)
	assert_true(crew.bales.is_empty())
	var delivered := 0
	for unit: Dictionary in crew.units:
		assert_true(unit.carry.is_empty())
		delivered += int(unit.log.hauled)
	assert_eq(delivered, 12)
	assert_almost_eq(float(paid[0]), expected, 0.001)
	assert_almost_eq(crew.cashed, expected, 0.001)
