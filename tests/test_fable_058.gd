extends GutTest
## [F058] The route simplifier (systems/fable/f058/route_simplifier.gd) on a real new game's
## Bellford (the Wend as blocked ground, the bridge as the only crossing) and on a small planet
## with seeded blocked ground, a pentagon and laid-out streets.

const RouteSimplifier := preload("res://systems/fable/f058/route_simplifier.gd")
const Check := preload("res://tools/fable/f058/route_check.gd")
const BellfordRoute := preload("res://robots/sphere/bellford_route.gd")

var _globe: OrbitPlanet
var _town: Bellford
var _road: BellfordRoute
var _home: int
var _water: Callable
var _mini: SphereGrid


func before_all() -> void:
	var spec: Dictionary = GlobeSpec.of("verdance")
	_globe = OrbitPlanet.new()
	_globe.shore_v = JourneyGround.VERSION  # a new game, as scenes/slice_orbit.gd sets it
	_globe.bellford_v = BellfordRiver.VERSION
	add_child(_globe)
	_town = Bellford.new()
	_globe.build(int(spec.get("seed", 4471)), spec, -1, {}, {}, PackedInt32Array(), func(p: OrbitPlanet) -> void:
		_home = int(p.sites[0]["cell"])
		_town.so = SliceOrbit.new()
		_town.so.globe = p
		_town.geo = p.bellford
		_town._split_banks())
	if _globe.surface == null:
		_globe.surface = SphereSurface.new(_globe.grid.radius_m)
		_globe.surface.height_fn = _globe.terrain.height
	_town.bridge = BellfordBridge.new()
	add_child(_town.bridge)
	_town.bridge.setup(_globe, _town.geo, true)
	_road = BellfordRoute.new(_globe.grid, _home, _town)
	var state: PackedByteArray = _globe.cells.state.duplicate()
	_water = func(c: int) -> bool: return state[c] == 5
	_mini = SphereGrid.for_hex_size(5, 10.0)


func after_all() -> void:
	_town.bridge.free()
	_town.so.free()
	_town.free()
	_globe.queue_free()


func _land_path(from: int, to: int) -> Array[Vector3]:
	var land := func(c: int) -> bool: return not _water.call(c)
	var out: Array[Vector3] = []
	for c: int in SpherePath.astar_grid(_globe.grid, from, to, land, 6000):
		out.append(_globe.grid.centers[c])
	return out


func _dirs_of(points: PackedVector3Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector3 in points:
		out.append(p.normalized())
	return out


func _raw_points(grid: SphereGrid, dirs: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for d: Vector3 in dirs:
		out.append(d * grid.radius_m)
	return out


func _pick(dirs: Array[Vector3], kept: PackedInt32Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: int in kept:
		out.append(dirs[k])
	return out


## "" when every leg of a result is sound: in order, both ends kept, and each new leg keeps 90% of
## the clearance by the dense reference scan; a leg of the original path must not touch blocked ground.
func _unsound(grid: SphereGrid, blocked: Callable, dirs: Array[Vector3], kinds: PackedInt32Array, res: Dictionary, clearance: float) -> String:
	var kept: PackedInt32Array = res["kept"]
	if kept.is_empty() or kept[0] != 0 or kept[kept.size() - 1] != dirs.size() - 1:
		return "ends not kept: %s" % str(kept)
	if (res["points"] as PackedVector3Array).size() != kept.size():
		return "points and kept differ"
	for k: int in range(1, kept.size()):
		var i: int = kept[k - 1]
		var j: int = kept[k]
		if j <= i:
			return "out of order at %d" % k
		var bridge: bool = i < kinds.size() and j < kinds.size() and kinds[i] == RouteSimplifier.BRIDGE and kinds[j] == RouteSimplifier.BRIDGE
		if bridge:
			if j != i + 1:
				return "a bridge leg skipped a bridge point (%d to %d)" % [i, j]
			continue
		var got: float = Check.leg_clearance_m(grid, blocked, dirs[i], dirs[j], [0.9 * clearance])
		if j == i + 1:
			if got < 0.0:
				return "an original step touches blocked ground (%d to %d)" % [i, j]
		elif got < 0.9 * clearance:
			return "leg %d to %d comes within %.2f m of blocked ground" % [i, j, clearance]
	return ""


# --- Real ground: the Wend's bends -------------------------------------------------------------

func test_routes_round_the_real_river_are_clear_and_beat_the_games_lookahead() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5800
	var simp := RouteSimplifier.new(_globe.grid, _water)
	var bank: PackedInt32Array = _town.west_cells
	var routes: int = 0
	var raw_turns: int = 0
	var look_turns: int = 0
	var new_turns: int = 0
	var raw_len: float = 0.0
	var new_len: float = 0.0
	var bent: int = 0
	var tries: int = 0
	var spent_us: int = 0
	var worst_us: int = 0
	var arc_checks: int = 0
	var ground := func(d: Vector3) -> Vector3: return _globe.terrain.ground(d)
	while routes < 40 and tries < 6000:
		tries += 1
		var a: int = bank[rng.randi_range(0, bank.size() - 1)]
		var b: int = bank[rng.randi_range(0, bank.size() - 1)]
		if _globe.grid.distance_m(a, b) < 150.0:
			continue
		# Half the routes are ones where the straight line is not walkable (water in the way).
		if routes % 2 == 0 and simp.arc_clear(_globe.grid.centers[a], _globe.grid.centers[b]):
			continue
		var dirs: Array[Vector3] = _land_path(a, b)
		if dirs.size() < 10:
			continue
		routes += 1
		var t0: int = Time.get_ticks_usec()
		var res: Dictionary = simp.simplify(dirs, PackedInt32Array(), ground)
		spent_us += Time.get_ticks_usec() - t0
		worst_us = maxi(worst_us, Time.get_ticks_usec() - t0)
		arc_checks += simp.checks
		var bad: String = _unsound(_globe.grid, _water, dirs, PackedInt32Array(), res, simp.clearance_m)
		if bad != "":
			fail_test("route %d (%d to %d): %s" % [routes, a, b, bad])
			return
		var look: PackedInt32Array = Check.lookahead(simp, dirs, PackedInt32Array([0, dirs.size() - 1]))
		var kept: PackedInt32Array = res["kept"]
		if kept.size() > look.size():
			fail_test("route %d: %d points against the lookahead's %d" % [routes, kept.size(), look.size()])
			return
		for p: Vector3 in res["points"]:
			if absf(p.length() - _globe.terrain.ground(p.normalized()).length()) > 0.01:
				fail_test("an output point is not on the ground")
				return
		raw_turns += RouteSimplifier.turns(_raw_points(_globe.grid, dirs))
		look_turns += RouteSimplifier.turns(_raw_points(_globe.grid, _pick(dirs, look)))
		new_turns += RouteSimplifier.turns(_raw_points(_globe.grid, _pick(dirs, kept)))
		raw_len += RouteSimplifier.length_m(_raw_points(_globe.grid, dirs))
		new_len += RouteSimplifier.length_m(_raw_points(_globe.grid, _pick(dirs, kept)))
		if kept.size() > 2:
			bent += 1
	print("[f058] %d West Bank routes on the real map (%d need a bend round water): turns raw %d, game lookahead %d, simplifier %d; length raw %.0f m, simplified %.0f m" % [routes, bent, raw_turns, look_turns, new_turns, raw_len, new_len])
	print("[f058] cost: %.1f ms a route on average, %.1f ms the worst, %d arc checks a route" % [spent_us / 1000.0 / routes, worst_us / 1000.0, arc_checks / routes])
	assert_eq(routes, 40)
	assert_gt(bent, 0, "some routes really bend round water")
	assert_lt(new_turns, look_turns, "fewer guide turns than the game's lookahead")
	assert_lt(look_turns, raw_turns)
	assert_lte(new_len, raw_len + 0.5)


# --- Real ground: over the bridge ------------------------------------------------------------------

func _bridge_route(from: int, to: int) -> Array:
	# West bank to the bridge, the lane the crews drive (entry and exit), on to the east bank.
	var lane: Array = _road.lanes[_road.east_end]
	var dirs: Array[Vector3] = _land_path(from, _road.west_end)
	var kinds := PackedInt32Array()
	kinds.resize(dirs.size())
	kinds[dirs.size() - 1] = RouteSimplifier.BRIDGE
	for d: Vector3 in lane:
		dirs.append(d)
		kinds.append(RouteSimplifier.BRIDGE)
	var east: Array[Vector3] = _land_path(_road.east_end, to)
	for k: int in east.size():
		dirs.append(east[k])
		kinds.append(RouteSimplifier.BRIDGE if k == 0 else RouteSimplifier.PLAIN)
	return [dirs, kinds]


func test_a_crossing_keeps_the_bridge_approach_and_deck_exactly() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5801
	var simp := RouteSimplifier.new(_globe.grid, _water)
	var lane: Array = _road.lanes[_road.east_end]
	var crossings: int = 0
	var saved: int = 0
	for _n: int in 12:
		var a: int = _town.west_cells[rng.randi_range(0, _town.west_cells.size() - 1)]
		var b: int = _town.east_cells[rng.randi_range(0, _town.east_cells.size() - 1)]
		var route: Array = _bridge_route(a, b)
		var dirs: Array[Vector3] = route[0]
		var kinds: PackedInt32Array = route[1]
		if dirs.size() < 8:
			continue
		crossings += 1
		var res: Dictionary = simp.simplify(dirs, kinds, func(d: Vector3) -> Vector3: return _road.ground(d) if lane.has(d) else _globe.terrain.ground(d))
		var bad: String = _unsound(_globe.grid, _water, dirs, kinds, res, simp.clearance_m)
		if bad != "":
			fail_test("crossing %d: %s" % [crossings, bad])
			return
		var kept: PackedInt32Array = res["kept"]
		var bridge_kept: Array[int] = []
		for k: int in kept:
			if kinds[k] == RouteSimplifier.BRIDGE:
				bridge_kept.append(k)
		var bridge_all: Array[int] = []
		for i: int in kinds.size():
			if kinds[i] == RouteSimplifier.BRIDGE:
				bridge_all.append(i)
		assert_eq(bridge_kept, bridge_all, "west end, lane entry, lane exit, east end: all four, in order")
		# The deck points come out at deck height, the rest on the ground: world points only.
		var at: int = Array(kept).find(bridge_all[1])
		assert_almost_eq((res["points"] as PackedVector3Array)[at].distance_to(_road.ground(lane[0])), 0.0, 0.001)
		saved += dirs.size() - kept.size()
		# Without the bridge marks the same search would leave the lane.
		var loose: PackedInt32Array = simp.simplify(dirs)["kept"]
		assert_lte(loose.size(), kept.size())
	print("[f058] %d crossings: the four bridge points kept every time, %d other points dropped" % [crossings, saved])
	assert_gt(crossings, 8)
	assert_gt(saved, 0)


# --- Junctions -----------------------------------------------------------------------------------------

func _street(points: int, turn_at: int) -> Array[Vector3]:
	# A straight street of 12 m steps on open ground that turns 90 degrees at one point.
	var out: Array[Vector3] = []
	var step: float = 12.0 / _mini.radius_m
	var d := Vector3(0, 1, 0)
	var east := Vector3(1, 0, 0)
	var north := Vector3(0, 0, -1)
	for i: int in points:
		out.append(d)
		var along: Vector3 = east if i < turn_at else north
		d = (d + along.slide(d).normalized() * step).normalized()
	return out


func test_a_junction_is_kept_where_the_route_changes_street_and_dropped_where_it_runs_through() -> void:
	var open := func(_c: int) -> bool: return false
	var simp := RouteSimplifier.new(_mini, open)
	var dirs: Array[Vector3] = _street(20, 9)
	var kinds := PackedInt32Array()
	kinds.resize(20)
	kinds[5] = RouteSimplifier.JUNCTION   # passed straight through
	kinds[9] = RouteSimplifier.JUNCTION   # the corner
	kinds[15] = RouteSimplifier.JUNCTION  # passed straight through
	assert_eq(Array(simp.simplify(dirs, kinds)["kept"]), [0, 9, 19], "one turn, at the junction where the street changes")
	assert_eq(Array(simp.simplify(dirs)["kept"]), [0, 19], "unmarked, open ground lets the route cut the corner")
	assert_eq(RouteSimplifier.turns(simp.simplify(dirs, kinds)["points"]), 1)
	# A gentle bend at a junction (under the threshold) is not a change of street.
	var bend: Array[Vector3] = _street(20, 40)
	kinds[9] = RouteSimplifier.JUNCTION
	assert_eq(Array(simp.simplify(bend, kinds)["kept"]), [0, 19])


# --- A small planet: fewest legs, a pentagon, both directions ---------------------------------------

func _blocked_map(rng: RandomNumberGenerator, share: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_mini.cell_count())
	for c: int in _mini.cell_count():
		if rng.randf() < share:
			out[c] = 1
			for n: int in _mini.neighbors(c):  # clumps, so there are real walls to round
				if rng.randf() < 0.5:
					out[n] = 1
	return out


func test_the_result_has_the_fewest_legs_possible_and_is_sound_near_a_pentagon() -> void:
	var rng := RandomNumberGenerator.new()
	var pent: int = -1
	for c: int in _mini.cell_count():
		if _mini.is_pentagon(c):
			pent = c
			break
	assert_gt(pent, -1)
	var area: PackedInt32Array = _mini.cells_around(pent, 14)
	var exact: int = 0
	var sound: int = 0
	var fewer: int = 0
	for seed_value: int in 70:
		rng.seed = 5820 + seed_value
		var map: PackedByteArray = _blocked_map(rng, 0.12)
		var blocked := func(c: int) -> bool: return map[c] == 1
		var free := func(c: int) -> bool: return map[c] == 0
		var a: int = area[rng.randi_range(0, area.size() - 1)]
		var b: int = area[rng.randi_range(0, area.size() - 1)]
		for _retry: int in 30:
			if map[a] == 0 and map[b] == 0 and a != b:
				break
			a = area[rng.randi_range(0, area.size() - 1)]
			b = area[rng.randi_range(0, area.size() - 1)]
		if map[a] == 1 or map[b] == 1 or a == b:
			continue
		var dirs: Array[Vector3] = []
		for c: int in SpherePath.astar_grid(_mini, a, b, free, 4000):
			dirs.append(_mini.centers[c])
		if dirs.size() < 4:
			continue
		var simp := RouteSimplifier.new(_mini, blocked)
		simp.clearance_m = 1.0 + 2.0 * rng.randf()
		var res: Dictionary = simp.simplify(dirs)
		var bad: String = _unsound(_mini, blocked, dirs, PackedInt32Array(), res, simp.clearance_m)
		if bad != "":
			fail_test("seed %d: %s" % [seed_value, bad])
			return
		sound += 1
		var kept: PackedInt32Array = res["kept"]
		var back: Array[Vector3] = dirs.duplicate()
		back.reverse()
		if (simp.simplify(back)["kept"] as PackedInt32Array).size() != kept.size():
			fail_test("seed %d: walking the route the other way gives a different number of legs" % seed_value)
			return
		if str(simp.simplify(dirs)) != str(res):
			fail_test("seed %d: the same route gave two answers" % seed_value)
			return
		var look: PackedInt32Array = Check.lookahead(simp, dirs, PackedInt32Array([0, dirs.size() - 1]))
		if kept.size() < look.size():
			fewer += 1
		if dirs.size() <= 13:
			exact += 1
			var best: int = Check.fewest_legs(dirs.size(), PackedInt32Array(), func(i: int, j: int) -> bool: return simp.arc_clear(dirs[i], dirs[j]))
			if kept.size() - 1 != best:
				fail_test("seed %d: %d legs, the true minimum is %d" % [seed_value, kept.size() - 1, best])
				return
	print("[f058] small planet round a pentagon: %d seeded routes sound, %d checked against every subset (all at the true minimum), %d with fewer legs than the lookahead" % [sound, exact, fewer])
	assert_gt(sound, 40)
	assert_gt(exact, 15)
	assert_gt(fewer, 0)


func test_odd_input_is_handled() -> void:
	var simp := RouteSimplifier.new(_mini, func(_c: int) -> bool: return false)
	assert_eq((simp.simplify([])["points"] as PackedVector3Array).size(), 0)
	var one: Dictionary = simp.simplify([Vector3(0, 2, 0)])
	assert_eq(Array(one["kept"]), [0])
	assert_almost_eq((one["points"] as PackedVector3Array)[0].length(), _mini.radius_m, 0.01, "a world point, not a direction")
	var d: Array[Vector3] = _street(6, 99)
	var messy: Array[Vector3] = [d[0], d[0], Vector3.ZERO, d[1], Vector3(NAN, 0, 0), d[2], d[2], d[5]]
	assert_eq(Array(simp.simplify(messy)["kept"]), [0, 7], "repeats, a zero and a NaN are skipped; indices refer to the input")
	# A path through blocked ground is passed on as it was, never straightened through it.
	var wall := RouteSimplifier.new(_mini, func(_c: int) -> bool: return true)
	var res: Dictionary = wall.simplify(d)
	assert_eq(Array(res["kept"]), [0, 1, 2, 3, 4, 5])
	assert_eq(int(res["tight"]), 5)
