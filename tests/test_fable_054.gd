extends GutTest
## [F054] Command destinations with reasons and suggested alternatives
## (systems/fable/f054/destinations.gd), checked against a real crew on the real Bellford river
## and bridge (fixture as tests/test_bellford_crew.gd builds it). docs/fable/F054.md.

const Destinations := preload("res://systems/fable/f054/destinations.gd")
const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var _area: PackedInt32Array
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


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
	_area = globe.grid.cells_within(globe.grid.centers[home], 560.0, home)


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
	# Work everywhere: junk on every land hex and floaters on every lake hex of the area.
	globe.cells.junk.fill(0.0)
	for c: int in _area:
		globe.cells.junk[c] = 0.5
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


func _water(c: int) -> bool:
	return globe.cells.state[c] == 5


## What the crew itself would do: a walker's route ends on the cell and a hauler can get there.
func _crew_can(c: int, role: String) -> bool:
	if role == "skim":
		return crew.can_haul(home, c)
	var way: PackedInt32Array = crew.route(crew.land_cell(crew.depot_of(home)), c, role)
	return not way.is_empty() and way[way.size() - 1] == c and crew.can_haul(home, c)


# --- Against the crew's own routing ------------------------------------------------------------

func test_verdicts_agree_with_the_crew_bridge_closed_and_open() -> void:
	for open: bool in [false, true]:
		GameState.flags[Bellford.FLAG_FIXED] = open
		var d: RefCounted = Destinations.from_crew(crew, home)
		assert_eq(d.bridge_open, open)
		var reasons: Dictionary = {}
		var compared: int = 0
		var wrong: Array = []
		for n: int in range(0, _area.size(), 3):
			var c: int = _area[n]
			for role: String in ["clean", "skim"]:
				var v: Dictionary = d.judge(c, role)
				reasons[v["reason"]] = int(reasons.get(v["reason"], 0)) + 1
				if str(v["reason"]) in [Destinations.R_WATER, Destinations.R_LAND, Destinations.R_NO_WORK, Destinations.R_RANGE]:
					continue  # not a question of getting there
				compared += 1
				if bool(v["ok"]) != _crew_can(c, role):
					wrong.append([c, role, v["reason"]])
		assert_eq(wrong.size(), 0, "bridge %s: verdicts that differ from the crew: %s" % ["open" if open else "closed", str(wrong.slice(0, 8))])
		assert_gt(compared, 500)
		if open:
			assert_false(reasons.has(Destinations.R_BRIDGE))
		else:
			assert_gt(int(reasons.get(Destinations.R_BRIDGE, 0)), 50, "the east bank is refused by name")
		gut.p("[F054] bridge %s: %d verdicts compared with the crew, %d differ; reasons %s" % ["open" if open else "closed", compared, wrong.size(), str(reasons)])


func test_each_reason_is_the_specific_one() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = false
	var d: RefCounted = Destinations.from_crew(crew, home)
	var x: Variant = crew.crossing
	var east: int = -1
	var west: int = -1
	var river: int = -1
	for c: int in _area:
		if east < 0 and x.east.has(c) and not _water(c):
			east = c
		if west < 0 and x.west.has(c) and not _water(c) and globe.grid.distance_m(c, home) > 60.0:
			west = c
		if river < 0 and _water(c):
			river = c
	assert_true(east >= 0 and west >= 0 and river >= 0)
	assert_eq(d.judge(-1, "clean")["reason"], Destinations.R_OFF_GRID)
	assert_eq(d.judge(globe.grid.cell_count(), "clean")["reason"], Destinations.R_OFF_GRID)
	assert_eq(d.judge(west, "clean"), {"ok": true, "reason": "", "alt": -1})
	assert_eq(d.judge(river, "clean")["reason"], Destinations.R_WATER)
	assert_eq(d.judge(west, "skim")["reason"], Destinations.R_LAND)
	assert_eq(d.judge(east, "clean")["reason"], Destinations.R_BRIDGE)
	globe.cells.junk[west] = 0.0
	assert_eq(d.judge(west, "clean")["reason"], Destinations.R_NO_WORK)
	globe.cells.junk[west] = 0.5
	# Far outside the yard's range and not part of either bank.
	var far: int = -1
	for c: int in _area:
		if not x.includes(c) and not _water(c) and globe.grid.distance_m(c, home) > crew.region_m() + 80.0:
			far = c
			break
	assert_gt(far, -1)
	assert_eq(d.judge(far, "clean")["reason"], Destinations.R_RANGE)
	# The suggestion for the east bank is on the west bank, and is itself accepted.
	var alt: int = int(d.judge(east, "clean")["alt"])
	if alt >= 0:
		assert_false(x.east.has(alt))
		assert_true(d.judge(alt, "clean")["ok"])
	# Repaired: the same cell is accepted, no new object needed.
	d.bridge_open = true
	assert_true(d.judge(east, "clean")["ok"])
	d.bridge_open = false
	assert_eq(d.judge(east, "clean")["reason"], Destinations.R_BRIDGE)


func test_suggestions_are_the_nearest_accepted_cell_and_never_applied() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = false
	var d: RefCounted = Destinations.from_crew(crew, home)
	var g: SphereGrid = globe.grid
	var checked: int = 0
	var with_alt: int = 0
	for n: int in range(0, _area.size(), 11):
		var c: int = _area[n]
		var v: Dictionary = d.judge(c, "clean")
		if bool(v["ok"]):
			assert_eq(int(v["alt"]), -1, "an accepted cell needs no suggestion")
			continue
		var best: int = -1
		var best_d: float = INF
		for j: int in g.cells_around(c, Destinations.ALT_RINGS):
			if j != c and bool(d.judge(j, "clean")["ok"]):
				var dist: float = g.great_circle_m(g.centers[c], g.centers[j])
				if dist < best_d - 1e-6 or (absf(dist - best_d) <= 1e-6 and j < best):
					best_d = dist
					best = j
		if int(v["alt"]) != best:
			fail_test("cell %d (%s): suggested %d, nearest accepted is %d" % [c, v["reason"], int(v["alt"]), best])
			return
		with_alt += 1 if best >= 0 else 0
		checked += 1
	assert_gt(with_alt, 20)
	gut.p("[F054] %d refused cells: every suggestion is the nearest accepted cell (%d have one within %d rings)" % [checked, with_alt, Destinations.ALT_RINGS])


func test_a_stroke_is_split_never_moved() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = false
	var d: RefCounted = Destinations.from_crew(crew, home)
	var x: Variant = crew.crossing
	# A stroke from the west bank over the river onto the east bank: every cell along the way.
	var stroke := PackedInt32Array()
	for c: int in _area:
		if globe.grid.distance_m(c, x.west_end) < 70.0:
			stroke.append(c)
	var out: Dictionary = d.judge_cells(stroke, "clean")
	var ok: PackedInt32Array = out["ok"]
	var at: int = 0
	for c: int in ok:
		at = stroke.find(c, at)
		assert_gt(at, -1, "accepted cells are painted cells, in the painted order")
		at += 1
	assert_eq(ok.size() + (out["refused"] as Array).size(), stroke.size())
	for r: Dictionary in out["refused"]:
		assert_false(ok.has(int(r["cell"])))
		assert_false(ok.has(int(r["alt"])) and not stroke.has(int(r["alt"])), "a suggestion is not slipped into the stroke")
	assert_gt(ok.size(), 3, "the west side of the stroke is taken")
	assert_gt(int((out["reasons"] as Dictionary).get(Destinations.R_WATER, 0)), 0)
	assert_gt(int((out["reasons"] as Dictionary).get(Destinations.R_BRIDGE, 0)), 0)
	for c: int in ok:
		assert_false(x.east.has(c))
	gut.p("[F054] stroke of %d cells at the bridge: %d accepted, refused %s" % [stroke.size(), ok.size(), str(out["reasons"])])


func test_out_of_signal_says_nothing_else() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = false
	var mask := SignalMask.new(globe.grid)
	mask.add_level_source(globe.grid.centers[home], 2)
	var d: RefCounted = Destinations.from_crew(crew, home, mask.sees_cell)
	var hidden: int = 0
	for c: int in _area:
		if mask.sees_cell(c):
			var v: Dictionary = d.judge(c, "clean")
			if int(v["alt"]) >= 0:
				assert_true(mask.sees_cell(int(v["alt"])), "a suggestion never points out of signal")
			continue
		for role: String in ["clean", "skim"]:
			assert_eq(d.judge(c, role), {"ok": false, "reason": Destinations.R_SIGNAL, "alt": -1})
		hidden += 1
	assert_gt(hidden, 200)
	# Changing what lies on hidden ground changes no verdict on a hidden cell.
	var before: String = var_to_str(d.judge_cells(_area, "clean")["reasons"].get(Destinations.R_SIGNAL))
	for c: int in _area:
		if not mask.sees_cell(c):
			globe.cells.junk[c] = 0.0
	assert_eq(var_to_str(d.judge_cells(_area, "clean")["reasons"].get(Destinations.R_SIGNAL)), before)
	gut.p("[F054] %d hidden cells answer only 'out_of_signal'" % hidden)


# --- A second, different case: plain grid, a lake and an island --------------------------------

func test_an_island_and_a_lake_on_a_plain_grid() -> void:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var water: Dictionary = {}
	var island: int = g.cells_around(100, 4)[50]
	for c: int in g.neighbors(island):
		water[c] = true
	var dirty: Dictionary = {}
	for c: int in g.cells_around(100, 8):
		dirty[c] = true
	var d: RefCounted = Destinations.make(g, 100, 100, 120.0,
		func(c: int) -> bool: return water.has(c),
		func(role: String, c: int) -> bool: return dirty.has(c) and (water.has(c) == (role == "skim")))
	assert_true(d.judge(g.cells_around(100, 2)[9], "clean")["ok"])
	var v: Dictionary = d.judge(island, "clean")
	assert_eq(v["reason"], Destinations.R_CUT_OFF)
	assert_true(int(v["alt"]) >= 0 and not water.has(int(v["alt"])) and int(v["alt"]) != island)
	assert_true(d.judge(int(v["alt"]), "clean")["ok"])
	var lake: int = g.neighbors(island)[0]
	assert_true(d.judge(lake, "skim")["ok"], "the moat is served from the outer shore")
	assert_eq(d.judge(lake, "clean")["reason"], Destinations.R_WATER)
	assert_eq(d.judge(g.cell_at(-g.centers[100]), "clean")["reason"], Destinations.R_NO_WORK)
	dirty[g.cell_at(-g.centers[100])] = true
	assert_eq(d.judge(g.cell_at(-g.centers[100]), "clean")["reason"], Destinations.R_RANGE)
	# A yard standing in water has no joined land at all.
	var sunk: RefCounted = Destinations.make(g, lake, 100, 120.0, d.is_water, d.wants)
	assert_eq(sunk.judge(g.cells_around(100, 2)[9], "clean")["reason"], Destinations.R_CUT_OFF)
