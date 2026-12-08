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
