extends GutTest
## F042: two Skimmers keep landing net loads on one bank while a Haul Bug only comes by
## now and then. Once SphereCrew._shore_slot's three rows are full it returns the shore
## anchor for every further bale. systems/fable/f042/shore_overflow.gd is the proposed
## placement after that point; this file measures both on the same seeded workload.

const ShoreOverflow := preload("res://systems/fable/f042/shore_overflow.gd")
const HOME := 100
const DROPS := 720

var crew: SphereCrew
var lake: Array[int] = []
var ramps: Array[Vector3] = []
var _old: Array


func before_each() -> void:
	_old = [GameState.stats, SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	var origin := grid.centers[HOME]
	var mid := grid.cell_at(SphereMath.advance(origin, SphereGrid.frame(origin).x, 90.0 / grid.radius_m)[0])
	lake.clear()
	for c: int in grid.cells_around(mid, 3):
		cells.state[c] = 5
		lake.append(c)
	# Two "ramp" points on the bank the boats use, standing in for the bridge ramps.
	var bank := crew._shore_of(lake[lake.size() - 1], HOME)
	var side := SphereMath.any_perpendicular(bank)
	ramps = [SphereMath.advance(bank, side, 6.0 / grid.radius_m)[0], SphereMath.advance(bank, -side, 6.0 / grid.radius_m)[0]]


func after_each() -> void:
	GameState.stats = _old[0]
	SphereCrew.active = _old[1]
	JunkCube.planet_radius = _old[2]


## The same seeded shift with the shipped placement or with the overflow module doing
## what the pending diff would do. Returns the measurements.
func _shift(overflow: bool, haul_every: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var boats: Array[Dictionary] = []
	for k: int in 2:
		var boat := crew.spawn("scoopie", 0, lake[lake.size() - 1 - k], HOME)
		boat["role"] = "skim"
		boats.append(boat)
	var anchors: Dictionary = {}
	var worst_usec := 0
	var at_anchor := 0
	for n: int in DROPS:
		var boat := boats[n % 2]
		boat["hopper"] = 10.0
		var cell := crew.grid.cell_at(crew.unit_dir(boat))
		var anchor := crew._shore_of(cell, HOME)
		anchors[anchor] = true
		crew._drop_bale(boat)
		var bale: Dictionary = crew.bales[-1]
		if (bale["dir"] as Vector3).is_equal_approx(anchor):
			at_anchor += 1
			if overflow:
				crew.bales.pop_back()
				var t0 := Time.get_ticks_usec()
				var p := ShoreOverflow.slot(crew, anchor, HOME, ramps)
				worst_usec = maxi(worst_usec, Time.get_ticks_usec() - t0)
				bale["dir"] = p
				bale["cell"] = crew.grid.cell_at(p)
				crew.bales.append(bale)
		if haul_every > 0 and n % haul_every == haul_every - 1 and not crew.bales.is_empty():
			crew.bales.remove_at(rng.randi() % crew.bales.size())  # an intermittent pickup
	var r := crew.surface.radius
	var closest := INF
	var stacked := 0
	var wet := 0
	var cut_off := 0
	var furthest := 0.0
	for i: int in crew.bales.size():
		var p: Vector3 = crew.bales[i]["dir"]
		var c := crew.grid.cell_at(p)
		wet += 1 if crew.cells.state[c] == 5 else 0
		cut_off += 0 if crew.can_haul(HOME, c) and not crew._no_land_way(c) else 1
		for j: int in range(i + 1, crew.bales.size()):
			var d := p.angle_to(crew.bales[j]["dir"]) * r
			closest = minf(closest, d)
			stacked += 1 if d < 0.5 else 0
	for b: Dictionary in crew.bales:
		var nearest := INF
		for a: Vector3 in anchors:
			nearest = minf(nearest, (b["dir"] as Vector3).angle_to(a) * r)
		furthest = maxf(furthest, nearest)
	return {"bales": crew.bales.size(), "sent_to_anchor": at_anchor, "closest_m": closest, "stacked_pairs": stacked,
		"wet": wet, "cut_off": cut_off, "furthest_m": furthest, "worst_ms": worst_usec / 1000.0}


func test_the_shipped_rows_fill_and_then_stack_on_the_anchor() -> void:
	var m := _shift(false, 3)
	gut.p("F042 shipped placement, haul 1 in 3: %s" % str(m))
	assert_gt(int(m["sent_to_anchor"]), 0, "the workload does fill the three rows")
	assert_gt(int(m["stacked_pairs"]), 0, "reproduced: bales share one point")
	assert_eq(int(m["wet"]), 0)


func test_overflow_keeps_every_bale_dry_spaced_reachable_and_off_the_ramps(haul_every: int = use_parameters([0, 3, 2])) -> void:
	var m := _shift(true, haul_every)
	gut.p("F042 overflow module, haul every %d: %s" % [haul_every, str(m)])
	assert_gt(int(m["sent_to_anchor"]), 0, "the overflow was used")
	assert_eq(int(m["stacked_pairs"]), 0)
	assert_gt(float(m["closest_m"]), SphereCrew.SHORE_GAP_M - 0.05, "the rows' own gap holds everywhere")
	assert_eq(int(m["wet"]), 0)
	assert_eq(int(m["cut_off"]), 0)
	assert_lt(float(m["worst_ms"]), 16.0, "inside one frame")


func test_overflow_slots_keep_clear_of_both_ramps() -> void:
	var boat := crew.spawn("scoopie", 0, lake[lake.size() - 1], HOME)
	boat["role"] = "skim"
	var anchor := crew._shore_of(lake[lake.size() - 1], HOME)
	var r := crew.surface.radius
	for n: int in 300:
		var p := ShoreOverflow.slot(crew, anchor, HOME, ramps)
		for ramp: Vector3 in ramps:
			assert_gt(p.angle_to(ramp) * r, ShoreOverflow.RAMP_CLEAR_M - 0.01)
		if is_failing():
			return
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": crew.grid.cell_at(p), "dir": p, "value": 1.0, "units": 10.0, "claimed": ""})
	assert_eq(crew.bales.size(), 300)


func test_the_module_changes_nothing_in_the_crew() -> void:
	var anchor := crew._shore_of(lake[lake.size() - 1], HOME)
	var before := crew.to_dict()
	ShoreOverflow.slot(crew, anchor, HOME, ramps)
	assert_eq_deep(crew.to_dict(), before)
