extends GutTest
## Drive both directions over the actual starter survey and bridge, including a far robot
## and a visible one. Cleaning and hauling still use the ordinary crew rates and ledger.

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var target: int
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


class PlayerPickups extends SliceOrbit:
	var cleared: Array[int] = []

	func on_hex_clean(hid: int, _quiet: bool = false, _report: Dictionary = {}, _by_lumi: bool = false) -> void:
		cleared.append(hid)


class BridgeYard extends Node3D:
	var _cubes_root := Node3D.new()
	var depot: Depot
	var orbit: SliceOrbit
	var patch: Patch
	var outposts: Outposts


class Carrier extends Patch:
	func _ready() -> void:
		pass


func before_all() -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)
	var center := BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo))
	var best := INF
	for c: int in town.east_cells:
		var d := center.angle_to(globe.grid.centers[c])
		if d < best and globe.grid.distance_m(c, home) > 348.0:
			best = d
			target = c


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe.cells.junk.fill(0.0)
	globe.cells.state[target] = 0
	globe.cells.junk[target] = 0.15
	town.shares = {"west": 0.25, "east": 0.0}
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active


func test_repair_opens_home_work_and_invalidates_the_haul_map() -> void:
	assert_gt(globe.grid.distance_m(target, home), crew.region_m() + 60.0)
	assert_eq(crew.claim_dirty(home, home), -1)
	assert_false(crew._island_junk(home), "a closed bridge is a repair job")
	assert_true(crew.route(home, target).is_empty())
	assert_false(crew.can_haul(home, target))
	crew.bales.append({"id": 1, "cell": target, "claimed": ""})
	assert_eq(crew.bales_waiting(home), 0, "crews cannot collect across a broken bridge")
	GameState.flags[Bellford.FLAG_FIXED] = true
	globe.cells.state[home] = 0
	globe.cells.junk[home] = 1.0
	assert_eq(crew.claim_dirty(home, home), target, "the new bank takes priority over nearby work")
	assert_true(crew.can_haul(home, target))
	assert_eq(crew.bales_waiting(home), 1, "the Bot Bay now counts east-bank bales")
	var road := crew.route(home, target)
	assert_true(road.has(crew.crossing.west_end))
	assert_true(road.has(crew.crossing.east_end))
	assert_eq(road.find(crew.crossing.west_end) + 1, road.find(crew.crossing.east_end))
	for c: int in road:
		assert_ne(globe.cells.state[c], 5, "no water hex is converted to a land route")


func test_bale_watch_uses_the_repaired_route_and_actual_cargo() -> void:
	crew.bales.append({"id": 1, "cell": target, "claimed": "", "raw": 5.0})
	crew.bales.append({"id": 2, "cell": home, "claimed": ""})
	var bug := crew.spawn("haulbug", 0, home, home)
	bug.carry = [2.0, 3.0, 4.0]
	var before := BaleWatch.haul_summary(crew)
	assert_string_contains(before, "queued 2 (1 adopted), aboard 3")
	assert_string_contains(before, "hub cell %d: 1 in reach, 1 out" % home)
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_string_contains(BaleWatch.haul_summary(crew), "hub cell %d: 2 in reach, 0 out" % home)


func _near_ramp(ramp: int, bank: Dictionary) -> int:
	for c: int in globe.grid.cells_around(ramp, 3):
		if bank.has(c) and globe.grid.distance_m(ramp, c) > 22.0:
			var leg := SpherePath.astar_grid(globe.grid, ramp, c, _dry, SphereCrew.LOCAL_EXPANSIONS)
			if not leg.is_empty() and _dry(c):
				return c
	return -1


func _dry(c: int) -> bool:
	return globe.cells.state[c] != 5


func test_first_short_trip_from_either_bank_takes_both_ramps_in_order() -> void:
	var w := crew.crossing.west_end
	var e := crew.crossing.east_end
	var west := _near_ramp(w, crew.crossing.west)
	var east := _near_ramp(e, crew.crossing.east)
	assert_gte(west, 0)
	assert_gte(east, 0)
	if west < 0 or east < 0:
		return
	assert_true(crew.route(west, east).is_empty())
	assert_true(crew.route(east, west, "haul").is_empty())
	GameState.flags[Bellford.FLAG_FIXED] = true
	var outgoing := SpherePath.astar_grid(globe.grid, west, w, _dry, 6000)
	outgoing.append_array(SpherePath.astar_grid(globe.grid, e, east, _dry, 6000))
	var returning := SpherePath.astar_grid(globe.grid, east, e, _dry, 6000)
	returning.append_array(SpherePath.astar_grid(globe.grid, w, west, _dry, 6000))
	assert_eq(crew.route(west, east), outgoing)
	assert_eq(crew.route(east, west, "haul"), returning)
	assert_true(crew._pocket.is_empty(), "both bridge approaches use short land searches")


func test_far_crew_crosses_in_real_time_and_returns_payment() -> void:
	var cleaner := crew.spawn("scoopie", 0, home)
	crew.spawn("haulbug", 0, home)
	crew.run_far(4.0, 0.5)
	assert_true(globe.cells.is_dirty(target))
	GameState.flags[Bellford.FLAG_FIXED] = true
	var samples := 0
	var previous := crew.unit_dir(cleaner)
	var farthest_step := 0.0
	for i: int in 1200:
		crew.run_far(0.5, 0.5)
		var now := crew.unit_dir(cleaner)
		farthest_step = maxf(farthest_step, previous.angle_to(now) * globe.surface.radius)
		previous = now
		if crew.crossing.on_deck(now):
			samples += 1
		if crew.cashed > 0.0:
			break
	assert_gt(samples, 5)
	assert_lte(farthest_step, SphereRobotKinds.speed("scoopie", 0) * 0.5 + 0.02)
	assert_false(globe.cells.is_dirty(target))
	assert_gt(crew.cashed, 0.0)


func test_lumis_bridge_bales_reappear_on_the_deck_and_sell_once() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var yard := BridgeYard.new()
	add_child_autofree(yard)
	yard.add_child(yard._cubes_root)
	crew.world = yard
	crew.focus = town.bridge
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	crew.spawn("haulbug", 0, home)
	for fraction: float in [0.37, 0.68]:
		var x := town.bridge.length * fraction
		var cube := JunkCube.create(BigNum.from_float(10.0), SphereBales.bale_info(10.0))
		yard._cubes_root.add_child(cube)
		cube.freeze = true
		cube.global_position = town.bridge.to_global(Vector3(x, town.bridge.deck_h(x) + cube.size * 0.5, -0.8))
	assert_eq(view.adopt_loose(SphereBales.ADOPT_REST_S), 2)
	crew.world = null
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	view.sync()
	assert_eq(crew.bales.size(), 2)
	for b: Dictionary in crew.bales:
		var restored := view.cube_of(int(b.id))
		assert_not_null(restored)
		var at := town.bridge.to_local(restored.global_position)
		assert_almost_eq(at.y, town.bridge.deck_h(at.x) + restored.size * 0.5, 0.1)
	var unit: Dictionary = crew.units[0]
	var bot: SphereBot = unit.bot
	var furthest := 0.0
	var off_deck := 0
	for i: int in 2200:
		bot.step(0.1)
		crew.tick(0.1)
		var local := town.bridge.to_local(bot.global_position)
		furthest = maxf(furthest, local.x)
		if local.x > town.bridge.water_a and local.x < town.bridge.water_b and not town.bridge.on_deck(bot.global_position):
			off_deck += 1
		if crew.cashed > 0.0:
			break
	assert_eq(off_deck, 0)
	assert_lt(furthest, town.bridge.length * 0.83, "turn back at the second bale instead of running to the far shore")
	assert_eq(unit.log.hauled, 2.0)
	assert_eq(unit.log.unstuck, 0.0)
	assert_almost_eq(crew.cashed, 20.0 * Hub.trade_mult(), 0.001)
	assert_true(crew.bales.is_empty())
	assert_true((unit.carry as Array).is_empty())
	await get_tree().process_frame


func test_adding_a_hauler_or_increasing_fork_capacity_reduces_the_same_backlog() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var upgrades := GameState.upgrades
	var pile := []
	for i: int in 95:
		pile.append({"cell": crew.crossing.east_end, "value": 10.0, "raw": 10.0})
	var delivered: Array[int] = []
	for trial: Array in [[1, 0], [2, 0], [1, 1]]:
		GameState.upgrades = {"bot_haulbug_carry": trial[1]}
		crew.from_dict({"bales": pile})
		for i: int in int(trial[0]):
			crew.spawn("haulbug", 0, home)
		crew.run_far(480.0, 0.5)
		var sold := 0
		var loaded := 0
		for unit: Dictionary in crew.units:
			sold += int(unit.log.hauled)
			loaded += (unit.carry as Array).size()
		assert_eq(sold + loaded + crew.bales.size(), pile.size())
		delivered.append(sold)
	GameState.upgrades = upgrades
	assert_gt(delivered[0], 0)
	assert_gt(delivered[1], delivered[0], "two haulers sell more")
	assert_gt(delivered[2], delivered[0], "an extra slot sells more")
	print("[bellford-haul] Sold in eight minutes (one, two, one with longer forks) ", delivered)


func test_visible_hauler_tracks_both_lanes_at_deck_height() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	crew.focus = town.bridge
	var unit := crew.spawn("haulbug", 0, home)
	var bot: SphereBot = unit["bot"]
	crew.bales.append({"id": 1, "cell": target, "dir": globe.grid.centers[target], "value": 10.0, "claimed": ""})
	var lanes := {}
	var height_error := 0.0
	var outside := 0
	for i: int in 4000:
		bot.step(0.1)
		crew.tick(0.1)
		var local := town.bridge.to_local(bot.global_position)
		if local.x > town.bridge.water_a and local.x < town.bridge.water_b:
			if not town.bridge.on_deck(bot.global_position):
				outside += 1
			lanes[signf(local.z)] = true
			height_error = maxf(height_error, absf(local.y - town.bridge.deck_h(local.x)))
		if crew.cashed > 0.0:
			break
	assert_eq(outside, 0)
	assert_true(lanes.has(-1.0) and lanes.has(1.0))
	assert_lt(height_error, 0.02)
	assert_eq(unit["log"]["unstuck"], 0.0)
	assert_almost_eq(crew.cashed, 10.0 * Hub.trade_mult(), 0.001)


func test_away_work_sees_the_same_repair_and_preserves_previous_layouts() -> void:
	var orbit := OrbitCrews.new()
	add_child_autofree(orbit)
	orbit.setup(globe)
	orbit.crew = crew
	crew.spawn("scoopie", 0, home)
	assert_eq(orbit.catch_up(600.0)["cells"], 0)
	assert_true(globe.cells.is_dirty(target))
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(orbit.catch_up(600.0)["cleaned_land"], PackedInt32Array([target]))
	crew.crossing = null
	crew.set_banks(4, town)
	assert_null(crew.crossing)
	assert_false((orbit._region_lists(home)[0] as PackedInt32Array).has(target))


func test_earned_hover_jets_clear_the_four_small_island_hexes_off_the_road_network() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var roads := crew.haul_land(home)
	var islands := PackedInt32Array()
	var counted := globe.grid.cells_around(home, SiteManager.REGION_RINGS)
	for c: int in crew.crossing.region(PackedInt32Array()):
		if not roads.has(c) and globe.cells.state[c] != 5:
			islands.append(c)
			globe.cells.state[c] = 0
			globe.cells.junk[c] = 1.0
			assert_false(counted.has(c), "the starter's completion percentage cannot stall here")
	assert_eq(islands.size(), 4)
	globe.cells.junk[target] = 0.0
	var u := crew.spawn("scoopie", 0, home)
	crew.run_far(2.0, 0.5)
	assert_eq(CrewTalk.line(crew, u), tr("Use Hover Jets to clean the islands."))
	var orbit: OrbitCrews = autofree(OrbitCrews.new())
	orbit.setup(globe)
	orbit.crew = crew
	assert_eq(orbit.catch_up(3600.0)["cells"], 0, "a different planet cannot clear these for Lumi")
	for c: int in islands:
		crew.order(u, c)
		assert_eq(int(u["job"]), -1, "a direct order cannot scoop across the water")
	var old_world := GameState.world
	var old_upgrades := GameState.upgrades
	GameState.world = {"hub_level": 2}
	GameState.upgrades = {}
	GameState.currencies["cubes"] = BigNum.from_float(3000.0)
	var lumi: Patch = autofree(Patch.new())
	assert_false(lumi.can_hover_water())
	assert_eq(Economy.buy_upgrade("tread_speed"), 1)
	assert_eq(Economy.buy_upgrade("hover_jets"), 1)
	assert_eq(Economy.buy_upgrade("lift_strength", 2), 2)
	assert_true(lumi.can_hover_water())
	var scene: PlayerPickups = autofree(PlayerPickups.new())
	scene.globe = globe
	globe.field = SphereField.new(globe.grid, globe.terrain, globe.cells, 4471)
	globe.junk_view = autofree(SphereJunkView.new())
	for c: int in islands:
		globe.field.materialize(c)
		for pid: int in globe.field.hex_pieces[c]:
			if not Pace.can_lift(globe.field, pid):
				continue
			while globe.field.piece_alive[pid] != 0:
				var vol := globe.field.bite(pid, SphereField.FLAT_BITE_VOL)
				if globe.field.is_whole_take(pid, vol):
					scene.collect_piece(pid)
				else:
					scene.piece_bitten(pid)
		assert_false(globe.cells.is_dirty(c))
	assert_eq(scene.cleared.size(), islands.size())
	crew.run_far(2.0, 0.5)
	assert_eq(str(u["idle"]), "zone clean")
	globe.junk_view = null
	globe.field = null
	GameState.upgrades = old_upgrades
	GameState.world = old_world


func test_empty_driver_leaves_the_bridge_when_lumi_takes_the_last_deck_bale() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	crew.focus = town.bridge
	var lane: Array = crew.crossing.lanes[crew.crossing.east_end]
	var start := (lane[0] as Vector3).slerp(lane[1], 0.3)
	var pickup := (lane[0] as Vector3).slerp(lane[1], 0.7)
	var unit := crew.spawn("haulbug", 0, globe.grid.cell_at(start), home, "", "", start)
	var bot: SphereBot = unit.bot
	var bale := {"id": 1, "cell": globe.grid.cell_at(pickup), "dir": pickup, "value": 10.0, "claimed": ""}
	crew.bales.append(bale)
	crew.tick(0.1)
	assert_eq(bale.claimed, unit.name)
	assert_eq(bot.goal, pickup)
	crew.bale_taken(bale)
	crew.tick(0.1)
	assert_eq(bot.goal, crew.crossing.lanes[crew.crossing.west_end][1])
	assert_almost_eq(bot.dir.angle_to(start) * globe.surface.radius, 0.0, 0.01)
	for i: int in 300:
		bot.step(0.1)
		crew.tick(0.1)
	assert_lt(town.bridge.to_local(bot.global_position).x, -0.5)
	assert_true(_dry(crew.unit_cell(unit)))
	assert_false(bot.has_goal())
	assert_eq(unit.idle, "no bales")
	assert_eq(unit.log.hauled, 0.0)
	assert_eq(crew.cashed, 0.0)


func test_continue_midspan_without_a_bale_keeps_the_driver_available() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var lane: Array = crew.crossing.lanes[crew.crossing.east_end]
	var mid := (lane[0] as Vector3).slerp(lane[1], 0.5)
	var unit := crew.spawn("haulbug", 0, globe.grid.cell_at(mid), home, "", "", mid)
	var bale := {"id": 1, "cell": target, "dir": globe.grid.centers[target], "value": 10.0, "claimed": ""}
	crew.bales.append(bale)
	crew.run_far(0.25)
	assert_eq(bale.claimed, unit.name)
	crew.bale_taken(bale)
	assert_eq(unit.rec.goal, lane[1], "the original trip still leads to shore")
	crew.from_dict(crew.to_dict())
	unit = crew.units[0]
	crew.run_far(0.25)
	assert_eq(unit.rec.goal, crew.crossing.lanes[crew.crossing.west_end][1])
	assert_almost_eq(crew.unit_dir(unit).angle_to(mid) * globe.surface.radius, 0.0, 0.01)
	crew.run_far(0.25)
	assert_lt(crew.unit_dir(unit).angle_to(mid) * globe.surface.radius, float(unit.rec.speed) * 0.25 + 0.01)
	assert_eq(crew.cashed, 0.0)
	crew.bales.append({"id": 2, "cell": target, "dir": globe.grid.centers[target], "value": 13.0, "claimed": ""})
	crew.run_far(1.25, 0.25)
	assert_eq(unit.mode, "to_bale", "a real pickup can interrupt the empty return")
	assert_eq(unit.rec.goal, lane[1])
	crew.run_far(300.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_true(unit.carry.is_empty())
	assert_eq(unit.log.hauled, 1.0)
	assert_almost_eq(crew.cashed, 13.0 * Hub.trade_mult(), 0.001)


func test_continue_parks_empty_drivers_apart_on_the_dry_west_approach() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var lane: Array = crew.crossing.lanes[crew.crossing.east_end]
	for fraction: float in [0.3, 0.7]:
		var at := (lane[0] as Vector3).slerp(lane[1], fraction)
		crew.spawn("haulbug", 0, globe.grid.cell_at(at), home, "", "", at)
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	crew.run_far(60.0, 0.5)
	for u: Dictionary in crew.units:
		assert_eq(u.rec.goal, Vector3.ZERO)
		assert_eq(u.idle, "no bales")
		assert_true(_dry(crew.unit_cell(u)))
		assert_lt(town.bridge.to_local(crew.unit_dir(u) * globe.surface.radius).x, -0.5)
	var separation := crew.unit_dir(crew.units[0]).angle_to(crew.unit_dir(crew.units[1])) * globe.surface.radius
	assert_gte(separation, SphereCrew.DROP_CLEAR_M)
	assert_eq(crew.cashed, 0.0)


func test_reloading_a_loaded_hauler_midspan_finishes_the_trip_once() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var unit := crew.spawn("haulbug", 0, home)
	var lane: Array = crew.crossing.lanes[crew.crossing.west_end]
	var mid := (lane[0] as Vector3).slerp(lane[1], 0.5)
	unit["rec"]["dir"] = mid
	unit["carry"] = [13.0]
	crew.from_dict(crew.to_dict())
	crew.focus = town.bridge
	crew.tick(0.3)
	var restored: Dictionary = crew.units[0]
	var bot: SphereBot = restored["bot"]
	assert_true(town.bridge.on_deck(bot.global_position))
	assert_eq(bot.goal, lane[1], "head for the correct ramp, not the nearest water hex")
	assert_almost_eq(bot.dir.angle_to(mid) * globe.surface.radius, 0.0, 0.01)
	crew._demote(restored)
	crew.run_far(160.0, 0.5)
	assert_almost_eq(crew.cashed, 13.0 * Hub.trade_mult(), 0.001)
	assert_true((restored["carry"] as Array).is_empty())


func test_home_orders_and_measured_bank_targets_have_priority() -> void:
	town.shares["west"] = town.west_needed() * 0.5
	assert_eq(crew.crossing.preferred(), crew.crossing.west)
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(crew.crossing.preferred(), crew.crossing.east)
	town.shares["east"] = town.bank_goal()
	assert_eq(crew.crossing.preferred(), crew.crossing.west)
	town.shares["west"] = town.bank_goal()
	assert_true(crew.crossing.preferred().is_empty())
	crew.set_zone_cell("clean", target, true)
	assert_true(crew.zone_for("clean", home).has(target), "orders can reach the east town")


func test_a_ten_town_crew_finishes_counted_blocks_then_returns_to_outer_bellford() -> void:
	var prior := GameState.orbit
	GameState.orbit = {}
	GameState.flags[Bellford.FLAG_FIXED] = true
	var block := -1
	for c: int in globe.grid.cells_around(home, 5):
		if crew.crossing.west.has(c) and globe.grid.distance_m(c, home) > 55.0 and globe.cells.state[c] == 0:
			block = c
			break
	assert_gte(block, 0)
	if block >= 0:
		globe.cells.set_junk(block, 0.25)
		assert_false(globe.grid.cells_around(home, SiteManager.REGION_RINGS).has(target))
		assert_eq(crew.claim_dirty(target, home), target, "the early bank task still comes first")
		crew.release(target)
		for entry: Dictionary in HubPlan.entries("verdance"):
			HubPlan.state(int(entry.site))["woken"] = true
		crew.set_zone_cell("clean", target, true)
		assert_eq(crew.claim_dirty(target, home), target, "explicit work still has priority")
		crew.release(target)
		crew.set_zone_cell("clean", target, false)
		assert_eq(HubPlan.next_site("verdance"), -1)
		assert_true(crew.zone_for("clean", home).is_empty())
		assert_eq(crew.claim_dirty(target, home, crew.rings, "clean", "Dot", false), block, "a closer uncounted job waits")
		assert_eq(crew.claim_dirty(target, home), target, "the second cleaner can take the outer street")
		crew.release(block)
		crew.release(target)
		crew.run_far(11.0)
		crew.spawn("scoopie", 0, target, home)
		crew.spawn("haulbug", 0, home, home)
		for i: int in 120:
			crew.run_far(5.0, 0.5)
			if not globe.cells.is_dirty(block) or not globe.cells.is_dirty(target):
				break
		assert_false(globe.cells.is_dirty(block), "the distant cleaner came back across the river")
		assert_true(globe.cells.is_dirty(target), "the outer street waits")
		crew.run_far(900.0, 0.5)
		assert_false(globe.cells.is_dirty(target), "the worker returns after finishing counted land")
		assert_gt(crew.cashed, 0.0)
	GameState.orbit = prior


func test_a_finished_painted_zone_on_continue_leaves_the_survey_next_for_both_crews() -> void:
	var prior := GameState.orbit
	GameState.orbit = {}
	GameState.flags[Bellford.FLAG_FIXED] = true
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site))["woken"] = true
	var block := crew.crossing.west_end
	globe.cells.state[block] = 0
	globe.cells.set_junk(block, 0.25)
	crew.set_zone_cell("clean", home, true)
	crew.from_dict(crew.to_dict())
	assert_true(crew.zone_for("clean", home).has(home))
	for called: bool in [true, false]:
		assert_eq(crew.claim_dirty(target, home, crew.rings, "clean", "Dot", called), block,
			"the old paint is clean and the closer job lies outside the survey")
		crew.release(block)
	crew.set_zone_cell("clean", target, true)
	assert_eq(crew.claim_dirty(block, home), target, "a new brush stroke can still direct a cleaner outside the survey")
	assert_eq(crew.claim_dirty(target, home), block, "another called cleaner can return to counted work")
	crew.release(target)
	crew.release(block)
	crew.set_zone_cell("clean", target, false)
	crew.set_zone_cell("clean", block, true)
	assert_eq(crew.claim_dirty(block, home, crew.rings, "clean", "Dot", false), target,
		"an uncalled cleaner leaves the painted block for the assigned crew")
	assert_eq(crew.claim_dirty(target, home), block)
	GameState.orbit = prior


func test_cleaners_and_haulers_pick_by_road_in_both_directions() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	globe.cells.junk[target] = 0.0
	var axis: Vector2 = town.geo["N"]
	# This bend runs alongside the homes the starter crew reaches during the crossing.
	var bend := BellfordRiver.mid_point(town.geo, -118.0)
	var west := globe.grid.cell_at(BellfordRiver.to_dir(town.geo, bend - axis * 30.0))
	var east := globe.grid.cell_at(BellfordRiver.to_dir(town.geo, bend + axis * 30.0))
	assert_true(crew.crossing.crosses(west, east))
	for eastbound: bool in [true, false]:
		town.shares = {"west": 0.0, "east": 0.0 if eastbound else town.bank_goal()}
		var start := west if eastbound else east
		var opposite := east if eastbound else west
		var ramp := crew.crossing.east_end if eastbound else crew.crossing.west_end
		for cell: int in [ramp, opposite]:
			globe.cells.state[cell] = 0
			globe.cells.junk[cell] = 1.0
		assert_lt(globe.grid.distance_m(start, opposite), globe.grid.distance_m(start, ramp))
		var direct := crew.route(start, ramp)
		var detour := crew.route(start, opposite)
		assert_true(direct.has(crew.crossing.west_end) and direct.has(crew.crossing.east_end))
		assert_gt(detour.size(), direct.size() + 4)
		assert_eq(crew.claim_dirty(start, home), ramp, "clean the first block off the bridge")
		assert_eq(crew.claim_dirty(start, home), opposite, "the second cleaner takes a distinct job")
		var taken: Array[Vector3] = []
		for aboard: int in [0, 1]:
			var nearby := crew._haul_score({"hub": home}, start, {"cell": ramp}, aboard, taken)
			var distant := crew._haul_score({"hub": home}, start, {"cell": opposite}, aboard, taken)
			assert_lt(nearby, distant, "collect along the actual road to the scale")
		crew.release(ramp)
		crew.release(opposite)


func test_finish_nearby_west_block_before_starting_a_full_sweep() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	town.shares = {"west": town.west_needed(), "east": town.bank_goal()}
	var exit := crew.crossing.west_end
	var partial := -1
	for c: int in globe.grid.neighbors(exit):
		if town.west_cells.has(c):
			partial = c
			break
	assert_ne(partial, -1)
	globe.cells.state[exit] = 0
	globe.cells.state[partial] = 0
	globe.cells.junk[exit] = 1.0
	globe.cells.junk[partial] = 0.07
	crew.set_zone_cell("clean", exit, true)
	assert_eq(crew.claim_dirty(exit, home), exit, "player orders override automatic triage")
	crew.release(exit)
	crew.clear_zone("clean")
	var bot := crew.spawn("scoopie", 0, crew.crossing.east_end)
	var lane: Array = crew.crossing.lanes[exit]
	bot.rec.dir = (lane[0] as Vector3).slerp(lane[1], 0.5)
	crew.from_dict(crew.to_dict())
	bot = crew.units[0]
	crew.run_far(0.5, 0.5)
	assert_eq(bot.job, partial)
	assert_eq(bot.rec.goal, lane[1], "continue to the west exit from a save on the bridge")
	crew.run_far(95.0, 0.5)
	assert_false(globe.cells.is_dirty(partial))
	assert_true(globe.cells.is_dirty(exit))
	assert_eq(bot.log.cells, 1.0, "one actual clear during a short trip")
	assert_eq(bot.job, exit, "then take the full block")


## Sweep Lumi's footprint at the rail height over the real bridge colliders.
func _rail_clear(start: Vector3, finish: Vector3) -> bool:
	var span := town.bridge
	var a := span.to_local(start)
	var b := span.to_local(finish)
	a.y = span.deck_y + 0.7
	b.y = a.y
	var footprint := SphereShape3D.new()
	footprint.radius = Patch.BODY_R
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = footprint
	query.collision_mask = PhysLayers.PROP
	query.transform.origin = span.to_global(a)
	query.motion = span.to_global(b) - query.transform.origin
	return span.get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0


## The crew fixture above is the original survey. A new save chooses the
## other cut of the Wend to keep a dry road to Garden Row.
func _opening_town() -> Bellford:
	var live: OrbitPlanet = autofree(OrbitPlanet.new())
	live.grid = globe.grid
	live.shore_v = JourneyGround.VERSION
	var p := PlanetData.new(4471, live.grid.level, GlobeSpec.HEX_M)
	live.planet = p
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, live.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	live._prepare_wend(sea, n, live._shore_site(n), {})
	live.terrain = SphereTerrain.new(live.grid, 4471)
	live.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	live.cells = SphereCells.new(live.grid.cell_count())
	live.cells.state = p.state.duplicate()
	var opening: Bellford = autofree(Bellford.new())
	opening.so = autofree(SliceOrbit.new())
	opening.so.globe = live
	opening.geo = live.bellford
	opening.bridge = BellfordBridge.new()
	add_child_autofree(opening.bridge)
	opening.bridge.setup(live, opening.geo, true)
	return opening


func test_a_bend_between_dry_corners_keeps_the_way_to_the_north_pile_open() -> void:
	var opening := _opening_town()
	var live := opening.so.globe
	var bank: TownOutskirts = autofree(TownOutskirts.new())
	bank.grid = live.grid
	bank.site_xf = Transform3D(SphereGrid.frame(live.grid.centers[live.planet.hubs[0]]), Vector3.ZERO)
	bank.R = live.grid.radius_m
	bank.cells = live.cells
	var previous := BellfordRiver.live
	BellfordRiver.live = opening.geo
	# South-facing shops in block (7, -1). The first left a dead end
	# beside the tip of the river, below the pile in hex 152832.
	var shop := Rect2(241.1, -35.95, 9.0, 10.85)
	var edge := shop.grow(2.0)
	assert_false(bank._wet(edge.position.x, edge.position.y))
	assert_false(bank._wet(edge.position.x, edge.end.y))
	assert_true(bank._wet_setback(shop))
	assert_false(bank._wet_setback(Rect2(shop.end.x, shop.position.y, 12.0, shop.size.y)), "the next shop stays")
	BellfordRiver.live = previous


func _dry_segment(live: OrbitPlanet, a: Vector3, b: Vector3) -> bool:
	var steps := ceili(a.distance_to(b) * 2.0)
	for k: int in range(1, steps + 1):
		if live.cells.state[live.grid.cell_at_exact(a.lerp(b, float(k) / steps))] == 5:
			return false
	return true


func test_the_distant_bridge_approaches_follow_dry_land_on_both_banks() -> void:
	var previous := Bellford.inst
	var opening := _opening_town()
	var live := opening.so.globe
	Bellford.inst = opening
	GameState.currencies["parts"] = BigNum.from_float(25.0)
	var axis: Vector2 = opening.geo.N
	for bank: String in ["repair", "east", "west"]:
		GameState.flags[Bellford.FLAG_FIXED] = bank != "repair"
		var from_west := bank != "west"
		var cell := 2415 if from_west else 9610
		var start := live.terrain.ground(live.grid.centers[cell])
		var span: Dictionary = opening.geo.bridge
		var ramp := opening.world_at(axis * (float(span.a) - 3.0 if from_west else float(span.b) + 3.0))
		var turn := Bellford.repair_spot() if bank == "repair" else ramp
		assert_ne(int(live.cells.state[cell]), 5)
		assert_false(_dry_segment(live, start, turn), "a straight line from %d crosses the Wend" % cell)
		var task := {"bank": bank}
		var pos := start
		var first := opening.crossing_target(task, pos)
		var searches := SpherePath._gen
		for i: int in 6:
			assert_eq(opening.crossing_target(task, pos), first)
		assert_eq(SpherePath._gen, searches, "the map and Juno reuse the same detour")
		assert_ne(first.get("pos", turn), turn)
		var reached := false
		for i: int in 300:
			var guide := opening.crossing_target(task, pos)
			if not guide.has("pos"):
				break
			var step := live.terrain.ground(pos.move_toward(guide.pos, 1.5).normalized())
			if not _dry_segment(live, pos, step):
				fail_test("guided onto water from %d toward %s" % [cell, bank])
				break
			pos = step
			if pos.distance_to(turn) < 3.0 or (bank != "repair" and Bellford.deck_at(pos)):
				reached = true
				break
		assert_true(reached, "the dry route reaches the %s approach" % bank)
	Bellford.inst = previous


func test_a_hand_delivery_follows_the_dry_approach_and_deck_until_the_scale_is_reachable() -> void:
	var previous := Bellford.inst
	var radius := JunkCube.planet_radius
	var heavy := Pace.heavy_at
	Pace.heavy_at = 0
	var opening := _opening_town()
	var live := opening.so.globe
	Bellford.inst = opening
	JunkCube.planet_radius = live.grid.radius_m
	GameState.flags[Bellford.FLAG_FIXED] = true
	Glim.set_found()
	var yard: BridgeYard = add_child_autofree(BridgeYard.new())
	yard.add_child(yard._cubes_root)
	yard.orbit = opening.so
	yard.patch = Carrier.new()
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(yard.patch)
	yard.patch.carried.append(autofree(JunkCube.new()))
	yard.depot = Depot.new()
	yard.depot.bare = true
	yard.depot.patch = yard.patch
	yard.add_child(yard.depot)
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	var span := opening.bridge
	var mid := span.length * 0.5
	var axis: Vector2 = opening.geo.N
	for east: bool in [true, false]:
		# Mirror the sale so the approach must follow the actual scale,
		# even when the cleanup job points back to the opposite bank.
		var bank := "east" if east else "west"
		var work := "west" if east else "east"
		ob.chain = [{"id": "wend_" + work, "type": "river", "bank": work}]
		var start := live.terrain.ground(live.grid.centers[2415 if east else 9610])
		var end := float(opening.geo.bridge.b if east else opening.geo.bridge.a)
		var sign_x := 1.0 if east else -1.0
		var runout := end + sign_x * (Bellford.EXIT_RADIUS + 2.0 * GlobeSpec.HEX_M)
		var exit := opening.world_at(axis * runout)
		yard.depot.position = opening.world_at(axis * (runout + sign_x * 12.0))
		yard.patch.position = start
		ob.situation = ob.situation_hint()
		assert_eq(ob.situation_to, "depot")
		var turn: Vector3 = opening.crossing_target({"bank": bank}, start).pos
		assert_ne(turn, yard.depot.position)
		assert_true(_dry_segment(live, start, turn))
		assert_eq(ob.waypoint_target(), turn)
		assert_eq(ob.guide_target(), turn)
		yard.patch.position = span.to_global(Vector3(mid, span.deck_h(mid), 0.0))
		assert_eq(ob.waypoint_target(), exit, "stay between the rails")
		assert_eq(ob.guide_target(), exit)
		yard.patch.position = exit
		assert_eq(ob.guide_target(), yard.depot.position, "walk to the actual sale")
	# A working scale on this bank should beat the trip back over the deck.
	yard.patch.position = opening.world_at(BellfordRiver.east_core(opening.geo))
	yard.outposts = Outposts.new()
	yard.add_child(yard.outposts)
	var post := Outpost.new()
	yard.outposts.add_child(post)
	yard.outposts.items.append(post)
	post.level = 1
	post.position = yard.patch.position + Vector3.RIGHT * 8.0
	post.scale_depot = Depot.new()
	post.scale_depot.bare = true
	post.scale_depot.patch = yard.patch
	post.add_child(post.scale_depot)
	post.scale_depot.position = Outpost.PAD
	ob.situation = ob.situation_hint()
	assert_eq(ob.situation, tr("Walk onto the outpost scale to sell."))
	assert_eq(ob.waypoint_target(), post.scale_depot.global_position)
	assert_eq(ob.guide_target(), post.scale_depot.global_position)
	Bellford.inst = previous
	JunkCube.planet_radius = radius
	Pace.heavy_at = heavy


func test_junos_coast_walk_from_the_east_bank_returns_by_the_repaired_bridge() -> void:
	var previous := Bellford.inst
	var opening := _opening_town()
	var live := opening.so.globe
	Bellford.inst = opening
	GameState.flags[Bellford.FLAG_FIXED] = true
	GameState.flags[Bellford.FLAG_BANKS] = true
	var guide := preload("res://systems/glim/glim_route.gd").new()
	guide.field = SphereField.new(live.grid, live.terrain, live.cells)
	guide.terrain = live.terrain
	var pad := live.terrain.ground(live.grid.centers[live._shore_cell])
	var pos := live.terrain.ground(live.grid.centers[9610])
	assert_false(_dry_segment(live, pos, pad), "the straight bearing from the east bank crosses the Wend")
	assert_eq(guide.road_turn(pos, pad), Vector3.ZERO, "an older world without a road keeps its route")
	assert_eq(Waypoint.road_heading(guide, pos, pad, pad), pad, "no detour for old saves without a lane")
	live.terrain.service_road(live.grid.centers[home], pad, 6.0, 34.0)
	var first := opening.crossing_target({"bank": "west"}, pos)
	assert_eq(guide.road_turn(pos, pad), first.pos, "the same dry turn as the original crossing")
	assert_eq(Waypoint.road_heading(guide, pos, pad, pad), first.pos, "the top strip and command arrows turn to the ramp")
	var span := opening.bridge
	for x: float in [span.length - 1.0, span.length * 0.5, 1.0]:
		var deck := span.to_global(Vector3(x, span.deck_h(x), 0.0))
		var across := span.to_local(Waypoint.road_heading(guide, deck, pad, pad))
		assert_lt(across.x, -Bellford.EXIT_RADIUS, "stay on deck and walk clear of the west ramp")
		assert_almost_eq(across.z, 0.0, 0.2)
	# Last west clear on the paid walk. It's 40 m off the road's axis,
	# 115 m before the paint starts, with a clear approach on this bank.
	var west := Vector3(1248.678, 267.843, -1327.316)
	var toward := guide.road_turn(west, pad)
	var entry := live.terrain.service_mid.rotated(live.terrain.service_normal, -acos(live.terrain.service_limit))
	assert_lt(toward.distance_to(live.terrain.ground(entry)), 0.1, "aim ahead at the actual start of the lane")
	assert_true(_dry_segment(live, west, toward))
	Bellford.inst = previous


func test_crossing_waits_until_lumi_is_clear_before_a_story_film() -> void:
	var previous := Bellford.inst
	Bellford.inst = town
	GameState.flags[Bellford.FLAG_FIXED] = true
	var span := town.bridge
	var player := Patch.new()
	add_child_autofree(player)
	player.set_physics_process(false)
	var cc := CoreCharge.new()
	autofree(cc)
	cc._work_wait = CoreCharge.WORK_GRACE_S
	for x: float in [0.0, span.length * 0.5, span.length]:
		player.global_position = span.to_global(Vector3(x, span.deck_y, 0.0))
		assert_false(cc._can_film(player), "protect both ramps and the span even after a long haul")
	player.global_position = span.to_global(Vector3(span.length + 4.0, 0.0, 0.0))
	assert_true(cc._can_film(player))
	Bellford.inst = previous


func test_guide_lines_up_clear_of_both_rails_before_crossing() -> void:
	await get_tree().physics_frame
	var previous := Bellford.inst
	Bellford.inst = town
	GameState.flags[Bellford.FLAG_FIXED] = true
	var span := town.bridge
	var anchor := span.repair_anchor.position
	for east: bool in [true, false]:
		var task := {"bank": "east" if east else "west"}
		var start := anchor if east else Vector3(span.length - anchor.x, 0.0, -anchor.z)
		var controls := span.to_global(start)
		var line_up: Vector3 = town.crossing_target(task, controls).pos
		var local := span.to_local(line_up)
		assert_almost_eq(local.z, 0.0, 0.05, "centre of the approach")
		assert_lt(local.x if east else span.length - local.x, -2.0, "turn on dry land")
		var finish: Vector3 = town.crossing_target(task, line_up).pos
		assert_eq(Bellford.on_east(finish), east)
		assert_false(_rail_clear(controls, finish), "the shortcut cuts through a solid rail")
		assert_true(_rail_clear(controls, line_up))
		assert_true(_rail_clear(line_up, finish))
		assert_eq(town.crossing_target(task, finish).to, "hex")
		# A player who followed the old marker can already be outside the rail.
		var shoulder := Vector3(BellfordBridge.RAMP_M, 0, span.width * 0.5 + 0.7)
		if not east:
			shoulder = Vector3(span.length - shoulder.x, 0, -shoulder.z)
		var side := span.to_global(shoulder)
		var back: Vector3 = town.crossing_target(task, side).pos
		assert_true(_rail_clear(side, back))
		assert_eq(town.crossing_target(task, back).pos, line_up)
	Bellford.inst = previous


func test_the_guide_leads_past_the_ramp_but_its_clean_still_counts() -> void:
	var previous := Bellford.inst
	Bellford.inst = town
	GameState.flags[Bellford.FLAG_FIXED] = true
	var objectives := Objectives.new()
	var axis: Vector2 = town.geo["N"]
	var span: Dictionary = town.geo["bridge"]
	var middle := town.world_at(axis * ((float(span.a) + float(span.b)) * 0.5))
	for bank: String in ["east", "west"]:
		var east := bank == "east"
		objectives._river_id = "wend_" + bank
		var task := {"bank": bank}
		var end := float(span.b if east else span.a)
		var ramp := town.world_at(axis * end)
		var exit_spot := town.world_at(axis * (end + (7.0 if east else -7.0)))
		var along := town.crossing_target(task, middle)
		assert_eq(along.to, "place")
		assert_eq(town.crossing_target(task, exit_spot), along, "the old endpoint should still lead off the ramp")
		var finish: Vector3 = along.pos
		assert_gt(OrbitUp.ground_dist(finish, ramp), GlobeSpec.HEX_M)
		assert_eq(Bellford.on_east(finish), east)
		assert_eq(town.crossing_target(task, finish).to, "hex")
		var first := globe.grid.cell_at_exact(finish)
		assert_true(objectives._bank_allows(first), "the marker hands off to a selectable block")
		var mouth := globe.grid.cell_at_exact(ramp)
		var cells := town.east_cells if east else town.west_cells
		for c: int in globe.grid.cells_within(ramp.normalized(), Bellford.EXIT_RADIUS + 0.8 * GlobeSpec.HEX_M):
			if cells.has(c):
				assert_false(objectives._bank_allows(c), "block %d would lead back into the arrow's range" % c)
		assert_true(cells.has(mouth), "a real city block under the bridge ramp")
		assert_false(objectives._bank_allows(mouth), "the ramp does not pull the guide back onto the deck")
		globe.cells.junk[mouth] = 0.5
		town._measure_bank(bank, cells)
		var dirty: Vector2i = town.totals[bank]
		globe.cells.set_junk(mouth, 0.0)
		town._measure_bank(bank, cells)
		assert_eq(town.totals[bank], dirty + Vector2i.RIGHT, "the ramp block still counts towards the bank goal")
	objectives.free()
	Bellford.inst = previous


func test_bridge_keeps_both_ramps_clear_on_a_fresh_field_and_a_partial_save() -> void:
	var old_yard := globe._keep_out
	var home_up := globe.grid.centers[home]
	var xf := Transform3D(SphereGrid.frame(home_up), globe.terrain.ground(home_up))
	var axis: Vector2 = town.geo["N"]
	var span: Dictionary = town.geo["bridge"]
	var ends := PackedInt32Array()
	for along: float in [span.a, span.b]:
		ends.append(globe.grid.cell_at_exact(town.world_at(axis * along)))
	var cells := SphereCells.new(globe.grid.cell_count())
	cells.state = globe.planet.state.duplicate()
	var saved: Dictionary = {}
	for restored: bool in [false, true]:
		if restored:
			cells = SphereCells.new(globe.grid.cell_count())
			assert_true(cells.apply_dict(saved.cells))
		else:
			for c: int in ends:
				cells.set_junk(c, 1.0)
		globe._keep_out = YardKeepOut.for_site({"transform": xf}, globe.terrain)
		var bridge := BellfordBridge.new()
		add_child_autofree(bridge)
		bridge.setup(globe, town.geo, restored)
		var f := SphereField.new(globe.grid, globe.terrain, cells, 4471)
		f.keep_out = globe._keep_out.blocks
		f.part_avoid = globe._keep_out.near_e_point
		if restored:
			assert_true(f.apply_dict(saved.field))
		for c: int in ends:
			var expected := 0.4 if restored else 1.0
			var pieces := f.materialize(c)
			assert_gt(pieces.size(), 0)
			var hidden := 0
			var volume := 0.0
			for pid: int in pieces:
				if bridge.on_deck(f.piece_pos[pid]):
					hidden += 1
				volume += f.piece_vol[pid]
			assert_eq(hidden, 0, "cell %d must have no loose pieces under the ramp" % c)
			assert_almost_eq(volume, SphereField.FLAT_HEX_VOL * expected, 0.02, "all remaining volume stays in this hex")
			assert_almost_eq(float(cells.junk[c]), expected, 0.0001)
			if not restored:
				cells.set_junk(c, 0.4)
		for x: float in [2.0, bridge.length - 2.0]:
			var spot := bridge.to_global(Vector3(x, 0, 0))
			assert_true(globe._keep_out.near_e_point(spot.normalized()))
			assert_false(bridge.on_deck(f._part_ground(spot.normalized())), "a buried part moves to open ground")
		saved = {"cells": cells.to_dict(), "field": f.to_dict()}
	globe._keep_out = old_yard


func test_skimmer_lines_avoid_both_bridge_entrances() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	for end: int in [crew.crossing.west_end, crew.crossing.east_end]:
		var water := -1
		for cell: int in globe.grid.cells_around(end, 3):
			if globe.cells.state[cell] == 5:
				water = cell
				break
		assert_ne(water, -1)
		if water == -1:
			return
		var boat := crew.spawn("skimmer", 0, water, home)
		for i: int in 8:
			boat.hopper = 6.0
			crew._drop_bale(boat)
			var box: Dictionary = crew.bales.back()
			assert_ne(int(box.cell), crew.crossing.west_end)
			assert_ne(int(box.cell), crew.crossing.east_end)
			assert_false(crew.crossing.on_deck(box.dir))
			assert_ne(int(globe.cells.state[box.cell]), 5)
			assert_true(crew.can_haul(home, box.cell))


## Compare the exact same local pile before and after hiring a starter
## driver. No player input, so the leftovers are available manual trips.
func test_starter_driver_local_backlog_and_manual_headroom() -> void:
	var upgrades := GameState.upgrades
	GameState.upgrades = {}
	var pile := []
	for cell: int in globe.grid.cells_around(home, 4):
		if globe.grid.distance_m(home, cell) < 35.0 or globe.cells.state[cell] == 5:
			continue
		pile.append({"cell": cell, "value": 10.0, "raw": 10.0})
		if pile.size() == 30:
			break
	assert_eq(pile.size(), 30)
	for drivers: int in [0, 1]:
		crew.from_dict({"bales": pile.duplicate(true)})
		if drivers:
			crew.spawn("haulbug", 0, home)
		crew.run_far(120.0, 0.5)
		var sold := int(crew.units[0].log.hauled) if drivers else 0
		var loaded := (crew.units[0].carry as Array).size() if drivers else 0
		print("[starter-driver] drivers=", drivers, " sales/min=", sold / 2.0, " cubes/min=", crew.cashed / 2.0, " uncollected=", crew.bales.size(), " carried=", loaded)
		assert_eq(sold + loaded + crew.bales.size(), pile.size())
		assert_almost_eq(crew.cashed, sold * 10.0 * Hub.trade_mult(), 0.001)
		if drivers:
			assert_gt(sold, 0)
			assert_gt(crew.bales.size(), 0)
	GameState.upgrades = upgrades


func test_section_names_follow_the_survey_and_stop_at_its_edges() -> void:
	for cell: int in town.west_cells:
		assert_eq(town.section_name(cell), tr("West Bank"))
	for cell: int in town.east_cells:
		assert_eq(town.section_name(cell), tr("East Bank"))
	assert_eq(town.section_name(-1), "")
	assert_eq(town.section_name(globe.planet.hubs[1]), "")


func test_bank_progress_follows_far_work_without_triggering_story() -> void:
	var previous := Bellford.inst
	Bellford.inst = town
	var old_totals := town.totals.duplicate()
	var old_shares := town.shares.duplicate()
	town._measure_bank("east", town.east_cells)
	town._measure_bank("west", town.west_cells)
	var before := Bellford.progress_at(globe.grid, target)
	assert_eq(before.get("name"), tr("East Bank"))
	assert_eq(before.get("n"), town.totals.east.y)
	assert_eq(before.get("ok"), town.totals.east.y - 1)
	var west := town.section_progress(town.west_cells[0])
	assert_eq(west.get("name"), tr("West Bank"))
	assert_eq(west.get("n"), town.totals.west.y)
	globe.cells.junk[target] = 0.0
	town._measure_bank("east", town.east_cells)
	assert_eq(Bellford.progress_at(globe.grid, target).get("frac"), 1.0)
	assert_eq(town.section_progress(town.west_cells[0]), west)
	assert_eq(Bellford.progress_at(globe.grid, globe.planet.hubs[1]), {})
	assert_eq(Bellford.progress_at(null, target), {})
	assert_false(GameState.flags.has(Bellford.FLAG_BANKS))
	town.totals = old_totals
	town.shares = old_shares
	Bellford.inst = previous


## F036. A save can strand a loaded driver on the wrong bank. It must
## preserve cargo without suppressing reachable work for the home crew.
func test_stranded_driver_waits_for_repair_without_hiding_home_bales() -> void:
	var lost := crew.spawn("haulbug", 0, target, home)
	lost.carry = [7.0]
	crew.spawn("haulbug", 0, home, home)
	var west: Array[int] = []
	for c: int in town.west_cells:
		if _dry(c):
			west.append(c)
	west.sort_custom(func(a: int, b: int) -> bool: return globe.grid.distance_m(a, home) < globe.grid.distance_m(b, home))
	for i: int in 2:
		var cell := west[20 + i * 7]
		crew.bales.append({"id": i + 1, "cell": cell, "dir": globe.grid.centers[cell], "value": 10.0, "units": 1.0, "claimed": ""})
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	crew.run_far(150.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_true(crew._skip.is_empty())
	assert_eq(crew.units[0].carry, [7.0])
	assert_almost_eq(crew.cashed, 20.0 * Hub.trade_mult(), 0.001)
	GameState.flags[Bellford.FLAG_FIXED] = true
	crew.run_far(600.0, 0.5)
	assert_true(crew.units[0].carry.is_empty())
	assert_almost_eq(crew.cashed, 27.0 * Hub.trade_mult(), 0.001)


func test_garden_row_bearing_finds_a_dry_way_from_east_before_repair() -> void:
	var previous := Bellford.inst
	var opening := _opening_town()
	var live := opening.so.globe
	Bellford.inst = opening
	GameState.flags[Bellford.FLAG_FIXED] = false
	var guide := preload("res://systems/glim/glim_route.gd").new()
	guide.field = SphereField.new(live.grid, live.terrain, live.cells)
	guide.terrain = live.terrain
	var pad := live.terrain.ground(live.grid.centers[live._shore_cell])
	live.terrain.service_road(live.grid.centers[home], pad, 6.0, 34.0)
	var pos := live.terrain.ground(live.grid.centers[9610])
	assert_true(Bellford.on_east(pos))
	var roadside := live.terrain.ground((live.terrain.service_mid + live.terrain.service_normal * (45.0 / live.terrain.R)).normalized())
	assert_false(live.terrain.on_service_road(roadside))
	assert_lt(guide.road_turn(roadside, pad).distance_to(roadside), 100.0, "rejoin the lane without backtracking")
	GameState.currencies["parts"] = BigNum.from_float(25.0)
	var repair := opening.crossing_target({"bank": "repair"}, pos)
	assert_eq(guide.road_turn(pos, pad), repair.pos, "both objectives give the same first turn")
	var controls := Bellford.repair_spot()
	var dry := true
	for i: int in 4000:
		if pos.distance_to(controls) < 3.0:
			break
		var aim := Waypoint.road_heading(guide, pos, pad, pad)
		pos = live.terrain.ground(pos.move_toward(aim, 1.0).normalized())
		if live.cells.state[live.grid.cell_at_exact(pos)] == 5:
			dry = false
			break
	assert_true(dry, "no step into the Wend")
	assert_lt(pos.distance_to(controls), 3.0, "reach the repair controls before the service road")
	GameState.flags[Bellford.FLAG_FIXED] = true
	for i: int in 1000:
		if live.terrain.on_service_road(pos):
			break
		var aim := Waypoint.road_heading(guide, pos, pad, pad)
		pos = live.terrain.ground(pos.move_toward(aim, 1.0).normalized())
		assert_ne(live.cells.state[live.grid.cell_at_exact(pos)], 5)
	assert_true(live.terrain.on_service_road(pos), "after repair, continue to the service lane")
	Bellford.inst = previous
