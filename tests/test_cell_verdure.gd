extends GutTest
## [v6life] Clean ground greens over: SphereCells.green and CellVerdure's growth rules.


func _cells() -> SphereCells:
	var c := SphereCells.new(64)
	return c


func _verdure(c: SphereCells) -> CellVerdure:
	var v := CellVerdure.new()
	v.cells = c
	c.cell_changed.connect(v._on_cell)
	autofree(v)
	return v


func test_targets_rise_with_level_and_skip_junk_water_and_hub_ground() -> void:
	assert_eq(CellVerdure.target_of(0, 0, 0), 0.0, "junk")
	assert_eq(CellVerdure.target_of(5, 0, 0), 0.0, "water")
	assert_eq(CellVerdure.target_of(1, 3, SphereCells.F_HUB), 0.0, "hub ground")
	var last: float = 0.0
	for lv: int in range(1, 6):
		var t: float = CellVerdure.target_of(1, lv, 0)
		assert_gt(t, last, "level %d is greener" % lv)
		last = t
	assert_eq(CellVerdure.target_of(1, 0, 0), CellVerdure.target_of(1, 1, 0), "an untracked clean cell counts as Clean")
	# [light] The garden moves a clean cell on to planted, growing and restored as its plants grow
	# (by itself now that planting is removed): the cell must keep its green and its plants.
	for state: int in [2, 3, 4]:
		for lv: int in range(1, 6):
			assert_eq(CellVerdure.target_of(state, lv, 0), CellVerdure.target_of(1, lv, 0), "state %d at level %d greens as a clean cell does" % [state, lv])
	for st: int in [2, 3, 4]:
		assert_eq(CellVerdure.target_of(st, 3, 0), CellVerdure.target_of(1, 3, 0), "clean ground with plants on it (state %d) greens like clean ground" % st)
	assert_eq(last, 1.0)


func test_a_cleaned_cell_grows_in_over_minutes_and_a_level_adds_more() -> void:
	var c: SphereCells = _cells()
	var v: CellVerdure = _verdure(c)
	c.set_junk(3, 0.0)  # junk -> clean
	assert_true(v.growing(3))
	assert_eq(c.green[3], 0, "bare at first")
	v.step(20.0)
	var early: int = c.green[3]
	assert_gt(early, 0)
	assert_lt(early, int(CellVerdure.TARGET[1] * 255.0))
	for k: int in 40:
		v.step(10.0)
	assert_eq(c.green[3], int(CellVerdure.TARGET[1] * 255.0 + 0.5), "full for a clean cell")
	assert_false(v.growing(3))
	c.set_level(3, 2)
	assert_true(v.growing(3), "planting grows it further")
	for k: int in 40:
		v.step(10.0)
	assert_eq(c.green[3], int(CellVerdure.TARGET[2] * 255.0 + 0.5))


func test_green_is_derived_never_saved_and_comes_back_full_on_load() -> void:
	var c: SphereCells = _cells()
	var v: CellVerdure = _verdure(c)
	c.set_junk(5, 0.0)
	c.set_level(5, 3)
	c.set_junk(6, 0.0)
	c.set_flag(6, SphereCells.F_HUB)
	v.step(5.0)
	var d: Dictionary = c.to_dict()
	assert_false(d.has("green"))
	var c2: SphereCells = _cells()
	assert_true(c2.apply_dict(d))
	var v2: CellVerdure = _verdure(c2)
	assert_eq(v2.seed_all(), 1, "one clean land cell")
	assert_eq(c2.green[5], int(CellVerdure.TARGET[3] * 255.0 + 0.5))
	assert_eq(c2.green[6], 0, "hub ground stays bare")
	assert_eq(c2.green[7], 0, "junk stays bare")


func test_hub_ground_and_redirtied_cells_lose_their_green() -> void:
	var c: SphereCells = _cells()
	var v: CellVerdure = _verdure(c)
	c.set_junk(8, 0.0)
	for k: int in 50:
		v.step(10.0)
	assert_gt(c.green[8], 0)
	c.set_flag(8, SphereCells.F_HUB)
	assert_eq(c.green[8], 0)
	assert_false(v.growing(8))


func test_set_green_is_quiet_and_rides_in_the_red_channel_of_clean_cells() -> void:
	var c: SphereCells = _cells()
	var seen: Array = []
	c.cell_changed.connect(func(i: int) -> void: seen.append(i))
	var greens: Array = []
	c.green_changed.connect(func(i: int) -> void: greens.append(i))
	c.set_junk(2, 0.0)
	seen.clear()
	c.set_green(2, 128)
	assert_eq(seen.size(), 0, "no cell_changed")
	assert_eq(greens, [2])
	assert_eq(int(round(c.image.get_pixel(2, 0).r * 255.0)), 128)
	c.set_green(9, 200)  # a junk cell: R stays junk left
	assert_eq(int(round(c.image.get_pixel(9, 0).r * 255.0)), 255)


func test_mask_is_smooth_bounded_and_cover_follows_green() -> void:
	var lo: float = 1.0
	var hi: float = 0.0
	var p := Vector3(1200.0, -300.0, 1300.0)
	var prev: float = CellVerdure.mask(p)
	for k: int in 400:
		p += Vector3(0.21, 0.13, -0.17)
		var m: float = CellVerdure.mask(p)
		assert_lt(absf(m - prev), 0.12, "no jumps between near points")
		prev = m
		lo = minf(lo, m)
		hi = maxf(hi, m)
	assert_between(lo, 0.0, 0.45)
	assert_between(hi, 0.55, 1.0)
	assert_lt(CellVerdure.cover(0.0, 0.0), 0.0, "bare ground has no grass")
	assert_gt(CellVerdure.cover(1.0, 1.0), 0.25, "a thriving cell is covered everywhere")
	var share: Array[int] = [0, 0]
	p = Vector3(900.0, 900.0, 1300.0)
	for k: int in 600:
		p += Vector3(1.7, -0.9, 0.4)
		var m: float = CellVerdure.mask(p)
		if CellVerdure.cover(CellVerdure.TARGET[1], m) > 0.0:
			share[0] += 1
		if CellVerdure.cover(CellVerdure.TARGET[2], m) > 0.0:
			share[1] += 1
	assert_between(share[0] / 600.0, 0.2, 0.6, "a clean cell is patchy")
	assert_gt(share[1] / 600.0, 0.7, "a planted cell is mostly grass")


func test_a_cell_the_garden_plants_stays_green_and_loads_green() -> void:
	# The garden's self-sown plants turn a clean cell's state to 2 (planted), 3 (growing) or 4
	# (restored). Its green must keep growing (it fell to 0 with the first plant, so cleaned land
	# never showed its grass, flowers or trees in play), and a load seeds those cells too.
	for st: int in [2, 3, 4]:
		assert_eq(CellVerdure.target_of(st, 3, 0), CellVerdure.TARGET[3], "state %d is clean land" % st)
		assert_eq(CellVerdure.target_of(st, 3, SphereCells.F_HUB), 0.0, "but never on hub ground")
	assert_eq(CellVerdure.target_of(5, 3, 0), 0.0, "water")
	var c: SphereCells = _cells()
	var v: CellVerdure = _verdure(c)
	c.set_junk(4, 0.0)
	v.step(20.0)
	var before: int = c.green[4]
	assert_gt(before, 0)
	c.set_state(4, 2)  # the first plant came up
	assert_gte(c.green[4], before, "the green stays")
	assert_true(v.growing(4), "and keeps growing")
	for k: int in 60:
		v.step(10.0)
	assert_eq(c.green[4], int(CellVerdure.TARGET[1] * 255.0 + 0.5))
	var d: Dictionary = c.to_dict()
	var c2: SphereCells = _cells()
	assert_true(c2.apply_dict(d))
	var v2: CellVerdure = _verdure(c2)
	v2.seed_all()
	assert_eq(c2.green[4], int(CellVerdure.TARGET[1] * 255.0 + 0.5), "a planted cell loads green")


func test_newly_cleaned_cell_can_resume_vegetation_spots_after_a_frame_budget() -> void:
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var v := _verdure(SphereCells.new(grid.cell_count()))
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	v.cells.set_junk(3, 0.0)
	var unfinished := v._make_cache(3, true, 0)
	assert_false(unfinished.get("done", true))
	v._cache[3] = unfinished
	var spots := v._make_cache(3, true)
	assert_true(spots.get("done", false))
	assert_gt(spots["xf"].size(), 0)
	assert_eq(spots["dr"].size(), spots["xf"].size(), "every spot has a drift sample")


func test_returning_growth_keeps_the_wend_ramps_clear_without_moving_other_plants() -> void:
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var v := _verdure(SphereCells.new(grid.cell_count()))
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	var span := BellfordBridge.new()
	add_child_autofree(span)
	var f := SphereGrid.frame(grid.centers[3])
	var centre := v.terrain.ground(grid.centers[3])
	span.global_transform = Transform3D(f, centre - f.x * span.length)
	var original := v._make_cache(3, true)
	v._bridge = span
	var after := v._make_cache(3, true)
	assert_lt(after["xf"].size(), original["xf"].size(), "the east ramp is reserved outside the town")
	assert_gt(after["xf"].size(), 0, "the riverbank can still flower")
	for xf: Transform3D in after["xf"]:
		assert_true(original["xf"].has(xf), "the same seed keeps plants on either side in place")
		assert_false(span.on_deck(xf.origin))
	var verge := centre + f.z * (span.width * 0.5 + 2.0)
	assert_true(v._on_span(verge, CellVerdure.C_TREE, 1.0, 0.5), "reserve the crown from sapling stage")
	assert_false(v._on_span(verge, CellVerdure.C_GRASS, 1.0, 0.5))
	for x: float in [-7.0, span.length + 7.0]:
		assert_true(v._on_span(span.to_global(Vector3(x, 0, 1.0)), CellVerdure.C_GRASS, 1.0, 0.5), "keep the approach open")
		assert_false(v._on_span(span.to_global(Vector3(x, 0, 4.5)), CellVerdure.C_GRASS, 1.0, 0.5), "keep the verge planted")
	var beyond := span.length + BellfordBridge.APPROACH_M + 1.0
	assert_false(v._on_span(span.to_global(Vector3(beyond, 0, 0)), CellVerdure.C_GRASS, 1.0, 0.5))
	span.fixed = true
	assert_eq(v._make_cache(3, true)["xf"], after["xf"], "repair never regrows a tree through the road")


## The base's site is freed when Lumi flies on: its plant rule went with an error for every spot, and no
## plants grew anywhere after the first flight.
func test_a_base_that_was_left_no_longer_decides_where_plants_stand() -> void:
	var v: CellVerdure = _verdure(_cells())
	var island := NoPlants.new()
	add_child(island)
	v._own_ground = [island]
	assert_false(v._spot_ok(3, Vector3(1, 0, 0), [], PackedInt32Array(), null), "the island's own ground")
	assert_true(v._spot_ok(3, Vector3(60, 0, 0), [], PackedInt32Array(), null), "past its shore")
	island.free()
	assert_true(v._spot_ok(3, Vector3(1, 0, 0), [], PackedInt32Array(), null), "the island was left")


class NoPlants:
	extends Node3D
	func grows_at(p: Vector3) -> bool:
		return p.length() > 50.0
