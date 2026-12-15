extends GutTest
## [f032] The bridge route against a shortest-reachable reference over both banks
## (systems/fable/f032/bank_oracle.gd), on the real Verdance survey, river and bridge
## (the setup of tests/test_bellford_crew.gd). docs/fable/F032.md has the numbers.

const Oracle := preload("res://systems/fable/f032/bank_oracle.gd")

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
var _oracle: Oracle
var _pool: Array[int] = []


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


func _ready_oracle() -> void:
	var x := crew.crossing
	if _oracle == null:
		_oracle = Oracle.new(globe.grid, globe.cells.state, x.west_end, x.east_end, x.lanes, globe.grid.centers[x.west_end], 1500.0)
		var seen: Dictionary = _oracle.distances(home, true)
		for c: int in globe.grid.cells_within(globe.grid.centers[home], 900.0):
			if globe.cells.state[c] != 5 and seen.has(c):
				_pool.append(c)


func _east_side(c: int) -> bool:
	return not BellfordRiver.west(town.geo, BellfordRiver.to_site(town.geo, globe.grid.centers[c]))


## crosses() as it was before F032: the surveyed lists only.
func _old_crosses(a: int, b: int) -> bool:
	var x := crew.crossing
	return (x.east.has(a) and (x.west.has(b) or x._pad.has(b))) or (x.east.has(b) and (x.west.has(a) or x._pad.has(a)))


func test_the_two_banks_are_one_piece_of_land() -> void:
	# The Wend ends: every east cell can be walked to round it. That is why "no route" was a
	# search that ran out, not a wall, and why a walk needs comparing with the bridge.
	_ready_oracle()
	var walk: Dictionary = _oracle.distances(home, false)
	var road: Dictionary = _oracle.distances(home, true)
	var least: float = INF
	for c: int in town.east_cells:
		assert_true(walk.has(c), "east cell %d can be walked to with the bridge shut" % c)
		least = minf(least, float(walk[c]) / float(road[c]))
	assert_gt(least, 4.0, "but the walk round is over 4 times the bridge road for every one of them (least %.1f)" % least)


func test_listed_cells_cross_exactly_as_before() -> void:
	var x := crew.crossing
	var listed: Array[int] = []
	listed.append_array(Array(town.west_cells))
	listed.append_array(Array(town.east_cells))
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	var differ: int = 0
	for i: int in 4000:
		var a: int = listed[rng.randi() % listed.size()]
		var b: int = listed[rng.randi() % listed.size()]
		differ += 0 if x.crosses(a, b) == _old_crosses(a, b) else 1
	assert_eq(differ, 0, "4000 pairs inside the surveyed town: the same answer")
	assert_true(x._from_west.is_empty(), "and the far maps were never built for them")


func test_cells_past_the_lists_cross_when_the_bridge_is_their_road() -> void:
	_ready_oracle()
	var x := crew.crossing
	var far_east: int = 0
	for c: int in _pool:
		far_east += 1 if not x._listed(c) and _east_side(c) else 0
	assert_gt(far_east, 2000, "thousands of dry cells east of the river lie outside the lists (%d)" % far_east)
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	var pairs: int = 0
	var agree: int = 0
	var old_agree: int = 0
	var bridge_best: int = 0
	for i: int in 160:
		var a: int = home if i % 4 == 0 else (town.west_cells[rng.randi() % town.west_cells.size()] if i % 4 == 1 else _pool[rng.randi() % _pool.size()])
		var b: int = _pool[rng.randi() % _pool.size()]
		if a == b or (x._listed(a) and x._listed(b)):
			continue
		var road: Dictionary = _oracle.distances(a, true)
		var walk: Dictionary = _oracle.distances(a, false)
		var needs: bool = float(road[b]) + 1.0 < float(walk.get(b, INF))
		pairs += 1
		bridge_best += 1 if needs else 0
		agree += 1 if x.crosses(a, b) == needs else 0
		old_agree += 1 if _old_crosses(a, b) == needs else 0
	gut.p("%d pairs with a cell outside the lists, the bridge is the shortest road for %d: crosses() right on %d, the lists alone on %d" % [pairs, bridge_best, agree, old_agree])
	assert_gt(bridge_best, 20)
	assert_eq(agree, pairs, "crosses() matches the shortest reachable road on every pair")
	assert_lt(old_agree, pairs, "the lists alone did not")


func test_a_haul_is_not_scored_on_a_straight_line_over_the_river() -> void:
	_ready_oracle()
	var x := crew.crossing
	var road: Dictionary = _oracle.distances(home, true)
	var worst_old: float = INF
	var worst: float = INF
	var most: float = 0.0
	var n: int = 0
	for i: int in range(0, _pool.size(), 5):
		var c: int = _pool[i]
		if float(road[c]) < 60.0 or not _oracle.line_over_water(home, c):
			continue
		n += 1
		var line: float = globe.grid.centers[home].angle_to(globe.grid.centers[c]) * globe.grid.radius_m
		var est: float = x.distance_m(home, globe.grid.centers[home], c, globe.grid.centers[c])
		if not _old_crosses(home, c):
			worst_old = minf(worst_old, line / float(road[c]))
		worst = minf(worst, est / float(road[c]))
		most = maxf(most, est / float(road[c]))
	gut.p("%d cells whose straight line from the yard is over water: estimate / true road at worst %.2f (the straight line: %.2f), at most %.2f" % [n, worst, worst_old, most])
	assert_gt(n, 300)
	assert_lt(worst_old, 0.5, "the straight line read under half the real road for some")
	assert_gt(worst, 0.75, "the estimate is now within a quarter of it")
	assert_lt(most, 1.2, "and never far over")


func test_a_shut_bridge_answers_at_once_for_a_far_east_cell() -> void:
	_ready_oracle()
	var x := crew.crossing
	var far: int = -1
	for c: int in _pool:
		if not x._listed(c) and _east_side(c) and x.crosses(home, c) and globe.grid.distance_m(c, x.east_end) > 300.0:
			far = c
			break
	assert_ne(far, -1)
	crew.route(home, far, "haul")  # builds the maps
	var t0: int = Time.get_ticks_usec()
	var shut: PackedInt32Array = crew.route(home, far, "haul")
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	assert_true(shut.is_empty(), "no road while the bridge is down")
	assert_lt(ms, 5.0, "said without searching for a walk round the river (%.2f ms; the search took 75 to 185 ms)" % ms)


func test_open_bridge_routes_match_the_reference_in_both_directions() -> void:
	_ready_oracle()
	GameState.flags[Bellford.FLAG_FIXED] = true
	var x := crew.crossing
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var back: int = 0
	var out_live: int = 0
	var tried: int = 0
	for i: int in 400:
		if tried >= 12:
			break
		var c: int = _pool[rng.randi() % _pool.size()]
		if x._listed(c) or not _east_side(c) or not x.crosses(home, c):
			continue
		tried += 1
		var best: float = float(_oracle.distances(c, true)[home])
		# East to west (a bale coming home): SphereCrew.route already takes the right ramps.
		var home_run: PackedInt32Array = crew.route(c, home, "haul")
		assert_false(home_run.is_empty(), "far east cell %d has a road home" % c)
		if not home_run.is_empty():
			back += 1
			assert_almost_eq(_oracle.length_m(home_run) / best, 1.0, 0.03, "and it is the shortest (cell %d)" % c)
			assert_eq(home_run.find(x.east_end) + 1, home_run.find(x.west_end), "over the deck")
		# West to east: SphereCrew.route picks the ramp with crossing.east.has(to) (docs/fable/F032.md,
		# "Integration"). With bank_of() in its place the same two legs give the shortest road.
		var approach: PackedInt32Array = crew._land_route(home, x.west_end if x.bank_of(c) == 1 else x.east_end, "haul")
		var leave: PackedInt32Array = crew._land_route(x.east_end if x.bank_of(c) == 1 else x.west_end, c, "haul")
		assert_false(approach.is_empty() or leave.is_empty(), "both legs exist for cell %d" % c)
		approach.append_array(leave)
		assert_almost_eq(_oracle.length_m(approach) / best, 1.0, 0.03, "ramps chosen by bank_of(): the shortest road out (cell %d)" % c)
		out_live += 0 if crew.route(home, c, "haul").is_empty() else 1
	assert_eq(tried, 12)
	assert_eq(back, 12)
	gut.p("west -> far east through SphereCrew.route as it stands: %d of %d routed (needs the one-line change in sphere_crew.gd)" % [out_live, tried])


func test_bank_of_follows_the_ground() -> void:
	_ready_oracle()
	var x := crew.crossing
	var wrong: int = 0
	var n: int = 0
	for i: int in range(0, _pool.size(), 3):
		var c: int = _pool[i]
		if globe.grid.distance_m(c, x.west_end) > 700.0:
			continue
		n += 1
		wrong += 0 if (x.bank_of(c) == 1) == _east_side(c) else 1
	gut.p("bank_of against the river's own side test within 700 m of the bridge: %d of %d differ (cells nearer the other ramp round the river's end)" % [wrong, n])
	assert_lt(float(wrong) / float(n), 0.02)
	for c: int in town.east_cells:
		assert_eq(x.bank_of(c), 1)
	assert_eq(x.bank_of(home), -1)
