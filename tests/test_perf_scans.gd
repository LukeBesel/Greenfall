extends GutTest
## [perf] Scans that run several times a second in play were made cheaper (packed arrays in locals,
## early exits). These pin that the faster code gives the same answer as the plain loop it replaced.


class FakeGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: Variant = null
	var lumi: Node3D = null


func _ref_counts(sm: SiteManager, cells: Array) -> Vector2i:
	var n: int = 0
	var ok: int = 0
	for c: int in cells:
		if sm.cells.state[c] == 5:
			continue
		if sm.cells.flags[c] & SphereCells.F_HUB:
			continue
		n += 1
		if not sm.cells.is_dirty(c):
			ok += 1
	return Vector2i(ok, n)


func test_planet_fraction_and_region_counts_match_the_plain_scan() -> void:
	var g := FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(4, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	add_child_autofree(g)
	var sites: Array[Dictionary] = []
	for c: int in [0, g.grid.cell_count() / 3, g.grid.cell_count() / 2]:
		var s: Dictionary = g.terrain.reserve_site(c, 30.0, 10.0)
		if not s.is_empty():
			sites.append(s)
	assert_gt(sites.size(), 1)
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	var far: Dictionary = Hub._hub_cfg()["far_hub"]
	var was_over: Variant = far.get("pct_over", "built_regions")
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for round_i: int in 4:
		# Water, hub ground, clean, nearly clean (around SphereCells.CLEAN_LEFT) and dirty cells.
		for c: int in g.cells.n:
			var roll: float = rng.randf()
			g.cells.state[c] = 5 if roll < 0.08 else (1 if roll < 0.3 else 0)
			g.cells.junk[c] = [0.0, SphereCells.CLEAN_LEFT, SphereCells.CLEAN_LEFT + 0.001, 0.5, 1.0][rng.randi() % 5]
			g.cells.flags[c] = SphereCells.F_HUB if rng.randf() < 0.1 else 0
		for i: int in sites.size():
			sm.set_built(i, i == 0 or rng.randf() < 0.5)
		for over: String in ["built_regions", "all_regions"]:
			far["pct_over"] = over
			var union: Array = []
			var seen: Dictionary = {}
			for i: int in sites.size():
				if sm.built[i] == 0 and over == "built_regions":
					continue
				for c: int in sm.regions[i]:
					if not seen.has(c):
						seen[c] = true
						union.append(c)
			# A cell in two regions belongs to the first hub: drop the ones whose first hub is not counted.
			var counted: Array = []
			for c: int in union:
				var first: int = -1
				for i: int in sites.size():
					if c in sm.regions[i]:
						first = i
						break
				if over == "all_regions" or sm.built[first] == 1:
					counted.append(c)
			var rc: Vector2i = _ref_counts(sm, counted)
			assert_almost_eq(sm.planet_fraction(), float(rc.x) / maxf(1.0, float(rc.y)), 0.000001, "round %d %s" % [round_i, over])
		for i: int in sites.size():
			assert_eq(sm.region_counts(i), _ref_counts(sm, Array(sm.regions[i])), "region %d round %d" % [i, round_i])
	far["pct_over"] = was_over


func _ref_clearable(f: HexField, h: int, lc: int) -> bool:
	var heavy: float = 0.0
	for pid: int in f.hex_pieces[h]:
		if f.piece_alive[pid] == 1 and Pace.piece_size(f, pid) > lc:
			heavy += f.piece_vol[pid]
	return heavy <= (1.0 - f.clean_threshold) * f.hex_total[h] + 0.001


func test_hex_clearable_matches_the_full_sum() -> void:
	var f := HexField.new(4, 3.2, 4471)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	f.generate(types, Vector2i(20, 30))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	f.clean_threshold = 0.95
	var n: int = f.piece_alive.size()
	assert_gt(n, 100)
	var checked: int = 0
	var both: Dictionary = {}
	for round_i: int in 6:
		f.piece_size.resize(n)
		for pid: int in n:
			f.piece_alive[pid] = 1 if rng.randf() < 0.7 else 0
			f.piece_size[pid] = [Pace.SIZE_SMALL, Pace.SIZE_SMALL, Pace.SIZE_SMALL, Pace.SIZE_MEDIUM, Pace.SIZE_LARGE][rng.randi() % 5]
		if round_i == 5:
			f.piece_size.resize(n / 2)  # pieces past piece_size fall back to Pace.piece_size's model test
		for h: int in f.hex_pieces.size():
			for lc: int in [Pace.SIZE_SMALL, Pace.SIZE_MEDIUM]:
				var want: bool = _ref_clearable(f, h, lc)
				assert_eq(Pace.hex_clearable(f, h, lc), want, "hex %d lift %d round %d" % [h, lc, round_i])
				both[want] = true
				checked += 1
	assert_gt(checked, 50)
	assert_eq(both.size(), 2, "both answers came up")


# The A* SpherePath.astar_grid used before its book-keeping moved to stamped packed arrays.
func _ref_astar(grid: SphereGrid, from: int, to: int, passable: Callable, max_expand: int) -> PackedInt32Array:
	if from == to:
		return PackedInt32Array([to])
	var goal: Vector3 = grid.centers[to]
	var g := {from: 0.0}
	var came := {}
	var closed := {}
	var heap_f := PackedFloat32Array([grid.centers[from].angle_to(goal)])
	var heap_c := PackedInt32Array([from])
	var expanded: int = 0
	while not heap_c.is_empty():
		var cur: int = SpherePath._pop(heap_f, heap_c)
		if cur == to:
			return SpherePath._rebuild(came, to)
		if closed.has(cur):
			continue
		closed[cur] = true
		expanded += 1
		if expanded > max_expand:
			break
		var gc: float = g[cur]
		var cdir: Vector3 = grid.centers[cur]
		for k: int in grid.nbr_count[cur]:
			var nb: int = grid.nbr[cur * SphereGrid.MAX_N + k]
			if closed.has(nb):
				continue
			if passable.is_valid() and nb != to and not passable.call(nb):
				continue
			var ng: float = gc + cdir.angle_to(grid.centers[nb])
			if g.has(nb) and ng >= g[nb]:
				continue
			g[nb] = ng
			came[nb] = cur
			SpherePath._push(heap_f, heap_c, ng + grid.centers[nb].angle_to(goal), nb)
	return PackedInt32Array()


func test_astar_grid_gives_the_same_paths_as_before() -> void:
	var grid := SphereGrid.for_hex_size(4, 10.0)
	var n: int = grid.cell_count()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var wall := PackedByteArray()
	wall.resize(n)
	for c: int in n:
		wall[c] = 1 if rng.randf() < 0.3 else 0
	var pass_fn: Callable = func(c: int) -> bool: return wall[c] == 0
	var found: int = 0
	var failed: int = 0
	for i: int in 60:
		var a: int = rng.randi() % n
		var b: int = grid.cells_around(a, 12)[rng.randi() % grid.cells_around(a, 12).size()] if i % 3 != 0 else rng.randi() % n
		var cap: int = [200, 1500, 6000][i % 3]
		var fn: Callable = pass_fn if i % 4 != 0 else Callable()
		var want: PackedInt32Array = _ref_astar(grid, a, b, fn, cap)
		var got: PackedInt32Array = SpherePath.astar_grid(grid, a, b, fn, cap)
		assert_eq(got, want, "search %d: %d -> %d cap %d" % [i, a, b, cap])
		if want.is_empty():
			failed += 1
		else:
			found += 1
	assert_gt(found, 5, "some searches find a path")
	assert_gt(failed, 5, "some run into the cap or a wall")


func test_hub_plan_entries_cache_follows_the_data() -> void:
	var was: Dictionary = HubPlan._data
	HubPlan.reload()
	var first: Array = HubPlan.entries("verdance")
	assert_gt(first.size(), 1)
	first.clear()  # a caller changing its copy does not change the next answer
	var again: Array = HubPlan.entries("verdance")
	assert_gt(again.size(), 1)
	for k: int in again.size() - 1:
		assert_true(int(again[k].get("order", 99)) <= int(again[k + 1].get("order", 99)), "sorted by order")
	HubPlan._data = {"verdance": {"hubs": [{"site": 3, "order": 2}, {"site": 1, "order": 1}]}}
	var swapped: Array = HubPlan.entries("verdance")
	assert_eq(swapped.size(), 2, "new data, new list")
	assert_eq(int(swapped[0]["site"]), 1)
	(HubPlan._data["verdance"]["hubs"] as Array).append({"site": 5, "order": 0})
	assert_eq(int(HubPlan.entries("verdance")[0]["site"]), 5, "a hub added to the same list shows")
	HubPlan.reload()
	HubPlan._data = was


func test_obstacles_near_matches_the_linear_scan() -> void:
	var surface := SphereSurface.new()
	var sw := SphereSwarm.new(surface)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var centre := Vector3(0.3, 0.8, -0.5).normalized()
	var obs: Array = []
	for i: int in 400:  # building circles within ~300 m of a town centre, a few big ones
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (300.0 / surface.radius)
		obs.append([(centre + off).normalized(), rng.randf_range(0.5, 6.0) if i % 25 != 0 else rng.randf_range(15.0, 40.0)])
	sw.obstacles = obs
	var hits: int = 0
	for q: int in 300:
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (320.0 / surface.radius)
		var d: Vector3 = (centre + off).normalized()
		if q % 10 == 0:
			d *= surface.radius  # a caller passing a point, not a direction
		var r: float = [0.4, 2.5, 6.0, 12.0, 30.0][q % 5]
		var want: Array = []
		for o: Array in obs:
			if d.angle_to(o[0]) < r / surface.radius + float(o[1]) / surface.radius:
				want.append(o)
		var got: Array = sw.obstacles_near(d, r)
		assert_eq(got, want, "query %d r %.1f" % [q, r])
		hits += want.size()
	assert_gt(hits, 100, "the queries meet obstacles")
	sw.obstacles = obs.slice(0, 200)  # a new list from the crew: the index follows it
	var d2: Vector3 = (obs[150][0] as Vector3)
	assert_true(obs[150] in sw.obstacles_near(d2, 1.0))
	assert_false(obs[300] in sw.obstacles_near(obs[300][0], 1.0) and not (obs[300] in sw.obstacles), "dropped obstacles are gone")
