extends GutTest
## [frame-cpu] The per-frame shortcuts give the same answers as the plain code they replace:
## the swarm's bucketed obstacle query, HubPlan's kept hub list and defaults, SiteManager's kept
## counts (and that a cell change refreshes them), Pace.hex_clearable's inlined size table and the
## change-only theme overrides.


func _brute(sw: SphereSwarm, d: Vector3, radius_m: float) -> Array:
	var out: Array = []
	var lim: float = radius_m / sw.surface.radius
	for o: Array in sw.obstacles:
		if d.angle_to(o[0]) < lim + float(o[1]) / sw.surface.radius:
			out.append(o)
	return out


func test_bucketed_obstacles_match_the_plain_walk() -> void:
	var surf := SphereSurface.new(1840.0)
	var sw := SphereSwarm.new(surf)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var c: Vector3 = Vector3(0.3, 0.8, -0.5).normalized()
	var list: Array = []
	for i: int in 400:  # a town's circles round c, small to building-sized
		var side: Vector3 = SphereMath.any_perpendicular(c).rotated(c, rng.randf() * TAU)
		var d: Vector3 = SphereMath.advance(c, side, rng.randf_range(0.0, 260.0) / surf.radius)[0]
		list.append([d * rng.randf_range(0.98, 1.02), rng.randf_range(0.5, 14.0)])  # dirs a little off unit, as angle_to allows
	sw.obstacles = list
	for k: int in 600:
		var side2: Vector3 = SphereMath.any_perpendicular(c).rotated(c, rng.randf() * TAU)
		var q: Vector3 = SphereMath.advance(c, side2, rng.randf_range(0.0, 300.0) / surf.radius)[0]
		var r: float = [0.4, 2.5, 6.0, 12.0, 40.0, 400.0][k % 6]
		assert_eq(sw.obstacles_near(q, r), _brute(sw, q, r), "query %d (r %.1f)" % [k, r])
	# The list replaced by one of the same circles keeps the buckets; a new list makes new ones.
	sw.obstacles = list.duplicate()
	assert_eq(sw.obstacles_near(c, 12.0), _brute(sw, c, 12.0))
	var fewer: Array = list.slice(0, 200)
	fewer.reverse()
	sw.obstacles = fewer
	for k: int in 100:
		var q2: Vector3 = SphereMath.advance(c, SphereMath.any_perpendicular(c).rotated(c, k * 0.37), (k * 2.5) / surf.radius)[0]
		assert_eq(sw.obstacles_near(q2, 12.0), _brute(sw, q2, 12.0), "after a new list, query %d" % k)


func test_hub_plan_kept_lists_match_the_data() -> void:
	HubPlan.reload()
	var es: Array = HubPlan.entries("verdance")
	assert_gt(es.size(), 1)
	for i: int in range(1, es.size()):
		assert_true(int(es[i - 1].get("order", 99)) <= int(es[i].get("order", 99)), "main-path order")
	es.clear()  # a caller's copy: clearing it leaves the plan alone
	assert_gt(HubPlan.entries("verdance").size(), 1)
	var d: Dictionary = HubPlan.defaults("verdance")
	d["main_path"] = 99  # a caller's copy again
	assert_ne(int(HubPlan.defaults("verdance")["main_path"]), 99)
	assert_eq(HubPlan.main_total("verdance"), mini(int(HubPlan.defaults("verdance").get("main_path", 6)), HubPlan.entries("verdance").size()))
	# New data (a test swapping it) is seen at once.
	var was: Dictionary = HubPlan._data
	HubPlan._data = {"zz": {"hubs": [{"site": 3, "order": 2, "name": "B"}, {"site": 0, "order": 1, "home": true, "name": "A"}], "hub_defaults": {"main_path": 2}}}
	assert_eq(int(HubPlan.entries("zz")[0]["site"]), 0)
	assert_eq(HubPlan.main_total("zz"), 2)
	var orbit_was: Dictionary = GameState.orbit.duplicate(true)
	var active_was: String = HubPlan.active_planet
	HubPlan.active_planet = "zz"
	HubPlan.all_state()
	assert_almost_eq(HubPlan.stat_mod("cube_value_mult", 2.0), 2.0, 0.0001, "no hub has boosts: the value as it is")
	HubPlan.active_planet = active_was
	GameState.orbit = orbit_was
	HubPlan._data = was
	HubPlan.reload()


func test_site_counts_follow_cell_changes() -> void:
	var g := SphereGrid.for_hex_size(6, 10.0)
	var cells := SphereCells.new(g.cell_count())
	var sm := SiteManager.new()
	sm.cells = cells
	sm.grid = g
	sm.built = PackedByteArray([1, 0])
	sm.regions = [g.cells_around(0, 3), g.cells_around(g.cell_count() / 2, 3)] as Array[PackedInt32Array]
	for i: int in 2:
		for c: int in sm.regions[i]:
			if not sm._region_of.has(c):
				sm._region_of[c] = i
	var n0: int = sm.regions[0].size()
	assert_eq(sm.region_counts(0), Vector2i(0, n0))
	assert_eq(sm.planet_fraction(), _plain_fraction(sm))
	var c0: int = sm.regions[0][0]
	cells.set_junk(c0, 0.0)
	assert_eq(sm.region_counts(0), Vector2i(1, n0), "a cleaned cell counts at once")
	assert_eq(sm.planet_fraction(), _plain_fraction(sm))
	assert_gt(sm.planet_fraction(), 0.0)
	cells.set_state(sm.regions[0][1], 5)  # water doesn't count
	assert_eq(sm.region_counts(0), Vector2i(1, n0 - 1))
	assert_eq(sm.planet_fraction(), _plain_fraction(sm))
	cells.set_flag(sm.regions[0][2], SphereCells.F_HUB)
	assert_eq(sm.region_counts(0), Vector2i(1, n0 - 2))
	cells.set_junk(sm.regions[1][5], 0.0)
	assert_eq(sm.planet_fraction(), _plain_fraction(sm))
	sm.set_built(1)
	assert_eq(sm.planet_fraction(), _plain_fraction(sm), "a built hub's region counts at once")
	var far: Dictionary = Hub._hub_cfg()["far_hub"]
	var was_over: Variant = far.get("pct_over", "built_regions")
	for over: String in ["built_regions", "all_regions"]:
		far["pct_over"] = over
		sm.set_built(1, false)
		assert_eq(sm.planet_fraction(), _plain_fraction(sm), over)
		sm.set_built(1)
		assert_eq(sm.planet_fraction(), _plain_fraction(sm), over)
	far["pct_over"] = was_over
	sm.free()


## SiteManager.planet_fraction as it was (a walk over the region map).
func _plain_fraction(sm: SiteManager) -> float:
	var all_regions: bool = str(Hub.far_cfg().get("pct_over", "built_regions")) == "all_regions"
	var n: int = 0
	var ok: int = 0
	for c: Variant in sm._region_of:
		var i: int = sm._region_of[c]
		if sm.built[i] == 0 and not all_regions:
			continue
		var ci: int = c
		if sm.cells.state[ci] == 5 or sm.cells.flags[ci] & SphereCells.F_HUB:
			continue
		n += 1
		if not sm.cells.is_dirty(ci):
			ok += 1
	return float(ok) / maxf(1.0, float(n))


func test_hex_clearable_inline_matches_piece_size() -> void:
	var f := HexField.new()
	f.hex_pieces = [PackedInt32Array([0, 1, 2, 3])] as Array[PackedInt32Array]
	f.piece_alive = PackedByteArray([1, 1, 0, 1])
	f.piece_vol = PackedFloat32Array([1.0, 0.04, 5.0, 2.0])
	f.piece_size = PackedByteArray([0, 2, 2, 1])
	f.hex_total = PackedFloat32Array([8.04])
	f.clean_threshold = 0.95
	for lc: int in [0, 1, 2]:
		var heavy: float = 0.0
		for pid: int in f.hex_pieces[0]:
			if f.piece_alive[pid] == 1 and Pace.piece_size(f, pid) > lc:
				heavy += f.piece_vol[pid]
		assert_eq(Pace.hex_clearable(f, 0, lc), lc >= Pace.SIZE_LARGE or heavy <= (1.0 - f.clean_threshold) * f.hex_total[0] + 0.001, "lift %d" % lc)


func test_theme_overrides_only_on_a_change() -> void:
	var l := Label.new()
	add_child_autofree(l)
	var hits: Array[int] = [0]
	l.theme_changed.connect(func() -> void: hits[0] += 1)
	UITheme.set_color(l, Color.RED)
	assert_eq(l.get_theme_color("font_color"), Color.RED)
	var n: int = hits[0]
	UITheme.set_color(l, Color.RED)
	assert_eq(hits[0], n, "the same colour again re-themes nothing")
	UITheme.set_color(l, Color.BLUE)
	assert_eq(l.get_theme_color("font_color"), Color.BLUE)
	var mc := MarginContainer.new()
	add_child_autofree(mc)
	UITheme.set_constant(mc, 7, &"margin_bottom")
	assert_eq(mc.get_theme_constant("margin_bottom"), 7)
	UITheme.set_constant(mc, 9, &"margin_bottom")
	assert_eq(mc.get_theme_constant("margin_bottom"), 9)
