extends GutTest
## O027 (docs/opus/O027.md): Haul Bug capacity, queue starvation, idle time and lost cargo.
## Fixture grid (level 5) with the production SphereCrew driven by run_far, as tests/test_crew_scale.gd.
## The real-planet sweep is tools/opus/o027/haul_stress.gd (it uses the same bench).

const Bench := preload("res://tools/opus/o027/haul_bench.gd")
const HOME := 100
const AWAY := 3000

var grid: SphereGrid
var _currency: Dictionary
var _stats: Dictionary
var _flags: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_currency = GameState.currencies
	_stats = GameState.stats
	_flags = GameState.flags
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _currency
	GameState.stats = _stats
	GameState.flags = _flags
	GameState._income_log = _income
	SphereCrew.active = _active


func _surface() -> SphereSurface:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	return surface


func _bench(cells: SphereCells) -> RefCounted:
	var b: RefCounted = Bench.new()
	b.grid = grid
	b.src_cells = cells
	b.surface = _surface()
	b.planet = "verdance"
	b.hubs = PackedInt32Array([HOME, AWAY])
	b.rings = 8
	b.home_hub = HOME
	return b


func _crew(cells: SphereCells) -> SphereCrew:
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, cells, null, _surface(), null)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.rings = 8
	return crew


# --- Capacity -----------------------------------------------------------------------------------

func test_fork_limit_by_tier_and_upgrades() -> void:
	# Bales a Haul Bug takes per trip: speed past 6 m/s turns into load, at most twice the fork.
	var limits: Array[int] = []
	for tier: int in 4:
		limits.append(SphereRobotKinds.bale_limit("haulbug", tier, {}))
	assert_eq(limits, [6, 6, 8, 12] as Array[int], "Mk I-IV, no upgrades")
	var maxed := {"bot_haulbug_speed": 15, "bot_haulbug_carry": 5}
	assert_eq(SphereRobotKinds.bale_limit("haulbug", 0, maxed), 18, "Mk I maxed: 11 forks x 1.68 (10.1 m/s over the 6 m/s top)")
	assert_eq(SphereRobotKinds.bale_limit("haulbug", 3, maxed), 22, "Mk IV maxed is capped at 2x the fork")
	for tier: int in 4:
		assert_lte(SphereRobotKinds.speed("haulbug", tier, maxed), 6.0, "road speed stays at the calm top")


func test_one_hauler_saturates_and_nothing_is_lost() -> void:
	var cells := SphereCells.new(grid.cell_count())
	var b := _bench(cells)
	var light: Dictionary = b.run({"hub": HOME, "cleaners": 1, "haulers": 1, "seconds": 1800.0, "step": 0.25, "seed": 3})
	var heavy: Dictionary = b.run({"hub": HOME, "cleaners": 8, "haulers": 1, "seconds": 1800.0, "step": 0.25, "seed": 3})
	gut.p("1:1 %s" % _line(light))
	gut.p("8:1 %s" % _line(heavy))
	for r: Dictionary in [light, heavy]:
		assert_almost_eq(float(r.conservation_err), 0.0, 1e-6, "pressed = delivered + aboard + lying")
		assert_eq(int(r.claim_orphan_samples), 0, "no bale claimed by a driver not going for it")
		assert_eq(int(r.stranded_end), 0, "every bale lies where a driver of its base can reach")
		assert_eq(int(r.bales_made), int(r.hauled) + int(r.waiting_end) + int(r.aboard_end))
		assert_lt(float(r.max_stuck_s), 5.0, "no far driver stands still on a goal")
	assert_lt(int(light.waiting_end), 6, "one cleaner never outruns one Mk I driver")
	assert_gt(int(heavy.waiting_end), 100, "eight cleaners bury one driver")
	assert_gt(float(heavy.fill), 0.95, "a buried driver leaves with a full fork")
	assert_eq(float(heavy.cleaner_idle_frac), 0.0, "cleaners never wait for a driver: bales go on the ground")
	assert_gt(float(heavy.oldest_waiting_s), 1200.0, "nearest-first leaves far bales lying while near ones keep coming")


func _line(r: Dictionary) -> String:
	return "made %d hauled %d waiting %d fill %.2f wait med %.0f p90 %.0f max %.0f oldest %.0f idle %.2f" % [r.bales_made, r.hauled,
		r.waiting_end, r.fill, r.wait_med_s, r.wait_p90_s, r.wait_max_s, r.oldest_waiting_s, r.haul_idle_frac]


# --- D1: a cleaner sweeping a painted strip works ground its drivers may never collect ------------

## A painted strip from the yard out past the zone limit (region + 60 m): an edge-connected patch.
func _strip(cells: SphereCells, crew: SphereCrew, out_m: float) -> Array[int]:
	cells.junk.fill(0.0)
	cells.state.fill(1)
	var strip: Array[int] = []
	var c: int = grid.neighbors(HOME)[0]
	while grid.distance_m(c, HOME) < out_m:
		strip.append(c)
		var best := c
		for nb: int in grid.neighbors(c):
			if grid.distance_m(nb, HOME) > grid.distance_m(best, HOME):
				best = nb
		c = best
	for s: int in strip:
		cells.junk[s] = 1.0
		cells.state[s] = 0
	cells.refresh_all()
	for s: int in strip:
		crew.set_zone_cell("clean", s, true)
	return strip


func _stranded(crew: SphereCrew) -> int:
	var n := 0
	for b: Dictionary in crew.bales:
		var any := false
		for h: int in crew.hubs:
			if crew.can_haul(h, int(b["cell"])):
				any = true
		n += 0 if any else 1
	return n


func test_d1_patch_sweep_strands_bales_beyond_haul_reach() -> void:
	var cells := SphereCells.new(grid.cell_count())
	var crew := _crew(cells)
	var limit := crew.region_m() + 60.0
	var strip := _strip(cells, crew, limit + 80.0)
	crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(7200.0, 0.5)
	var outside := 0
	for s: int in strip:
		if grid.distance_m(s, HOME) > limit and not cells.is_dirty(s):
			outside += 1
	var stranded := _stranded(crew)
	gut.p("strip %d cells, %d cleaned beyond the %.0f m haul limit, %d bales nobody can haul, %d delivered" % [strip.size(), outside,
		limit, stranded, int(crew.units[1]["log"]["hauled"])])
	# Base 6762a034: the cleaner follows the painted patch out of its region and leaves bales that
	# can_haul refuses for every base. Flip to assert_eq(stranded, 0) with the O027 D1 patch.
	assert_gt(outside, 0, "D1 reproduces: the cleaner worked painted ground past the haul limit")
	assert_gt(stranded, 0, "D1 reproduces: those bales lie where no Haul Bug may collect them")


# --- D2: a cleaner's nearest-first search walks across a lake ------------------------------------

## S = the yard. A lies three hexes out across a small lake (the road goes round it); B lies four
## hexes out the other way over dry land. Returns [A, B].
func _lake_between(cells: SphereCells, crew: SphereCrew) -> Array[int]:
	cells.junk.fill(0.0)
	cells.state.fill(1)
	var to_a := crew.route(HOME, _far_toward(grid.neighbors(HOME)[0]), "clean")
	var to_b := crew.route(HOME, _far_toward(grid.neighbors(HOME)[3]), "clean")
	var a: int = to_a[3]
	var b: int = to_b[4]
	for c: int in [to_a[1], to_a[2]]:
		for w: int in grid.cells_around(c, 1):
			if w != HOME and w != a and w != b:
				cells.state[w] = 5
	for c: int in [a, b]:
		cells.junk[c] = 1.0
		cells.state[c] = 0
	cells.refresh_all()
	crew._forget_roads(HOME)
	return [a, b]


## The cell eight rings out in the direction of `toward` (a neighbour of the yard).
func _far_toward(toward: int) -> int:
	var best := -1
	for c: int in grid.cells_around(HOME, 8):
		if grid.distance_m(c, HOME) < 100.0:
			continue
		var off := grid.centers[c].angle_to(grid.centers[toward]) - grid.centers[c].angle_to(grid.centers[HOME])
		if best < 0 or off < grid.centers[best].angle_to(grid.centers[toward]) - grid.centers[best].angle_to(grid.centers[HOME]):
			best = c
	return best


func _land_steps(crew: SphereCrew, from: int, to: int) -> int:
	return crew.route(from, to, "clean").size() - 1


func test_d2_nearest_first_crosses_a_lake_before_dry_ground() -> void:
	var cells := SphereCells.new(grid.cell_count())
	var crew := _crew(cells)
	var ab := _lake_between(cells, crew)
	var a: int = ab[0]
	var b: int = ab[1]
	var road_a := _land_steps(crew, HOME, a)
	var road_b := _land_steps(crew, HOME, b)
	gut.p("A %d: %.0f m straight, %d land steps; B %d: %.0f m straight, %d land steps" % [a, grid.distance_m(HOME, a), road_a, b,
		grid.distance_m(HOME, b), road_b])
	assert_true(crew.haul_land(HOME, a).has(a), "A is joined to the yard by land (round the lake)")
	assert_gt(road_a, road_b, "B is nearer by road")
	var pick := crew.claim_dirty(HOME, HOME, -1, "clean", "probe")
	# Base 6762a034: the search steps across the lake and takes A. Flip to assert_eq(pick, b) with
	# the O027 D2 patch.
	assert_eq(pick, a, "D2 reproduces: the hex-nearest cell across the lake wins over dry ground nearer by road")
