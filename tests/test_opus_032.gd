extends GutTest
## O032 (docs/opus/O032.md): pentagons and icosahedron face seams on every planet's real grid.
## Each planet's own frequency (data/planets.json globe.frequency through GlobeSpec): adjacency
## symmetry and order, shared corners, point lookup at edges and corners, chunk partition, cell
## size spread, routes through and round pentagons (SpherePath.astar_grid, the crew's router),
## and junk laid on pentagons and the smallest seam cells (SphereField.materialize).
## Findings print as [o032] lines; asserts fail only on a broken invariant.

const PLANETS := ["verdance", "ochre", "tidewell", "rime", "anvil"]

var _grids: Dictionary = {}


func _grid(pid: String) -> SphereGrid:
	if not _grids.has(pid):
		var f := int(GlobeSpec.of(pid)["frequency"])
		_grids[pid] = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	return _grids[pid]


func after_all() -> void:
	_grids.clear()


func _pentagons(g: SphereGrid) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in g.cell_count():
		if g.nbr_count[c] == 5:
			out.append(c)
	return out


## Every planet: degree 5 or 6, exactly 12 pentagons, no self or duplicate neighbour, symmetric
## adjacency, and neighbour k and k+1 adjacent to each other (a closed CCW fan round every cell).
func test_adjacency_is_symmetric_and_closed_on_every_planet() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var n := g.cell_count()
		var bad_deg := 0
		var asym := 0
		var dup := 0
		var open_fan := 0
		var samples: PackedStringArray = []
		for c: int in n:
			var k: int = g.nbr_count[c]
			if k != 5 and k != 6:
				bad_deg += 1
				continue
			var nb := g.neighbors(c)
			var seen := {}
			for j: int in k:
				var o := nb[j]
				if o == c or seen.has(o) or o < 0 or o >= n:
					dup += 1
				seen[o] = true
				if not g.neighbors(o).has(c):
					asym += 1
					if samples.size() < 5:
						samples.append("%d->%d" % [c, o])
				if not g.neighbors(o).has(nb[(j + 1) % k]):
					open_fan += 1
					if samples.size() < 5:
						samples.append("fan %d: %d,%d" % [c, o, nb[(j + 1) % k]])
		var pent := _pentagons(g).size()
		print("[o032] %s f=%d cells=%d pentagons=%d bad_degree=%d asym=%d dup=%d open_fan=%d %s" % [pid, g.freq, n, pent, bad_deg, asym, dup, open_fan, " ".join(samples)])
		assert_eq(n, 10 * g.freq * g.freq + 2, "%s cell count" % pid)
		assert_eq(pent, 12, "%s has 12 pentagons" % pid)
		assert_eq(bad_deg + asym + dup + open_fan, 0, "%s adjacency is a clean triangulation" % pid)


## Corner k of a cell is the same point as one corner of neighbour k and of neighbour k+1
## (the cells share exact corners, so the drawn hex edges meet with no gap or overlap).
func test_corners_are_shared_with_both_neighbours() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var miss := 0
		var worst := 0.0
		for c: int in g.cell_count():
			var k: int = g.nbr_count[c]
			var nb := g.neighbors(c)
			for j: int in k:
				var t: int = g.cell_tri[c * SphereGrid.MAX_N + j]
				for o: int in [nb[j], nb[(j + 1) % k]]:
					var found := false
					for m: int in g.nbr_count[o]:
						if g.cell_tri[o * SphereGrid.MAX_N + m] == t:
							found = true
							break
					if not found:
						miss += 1
		print("[o032] %s corners not shared: %d" % [pid, miss])
		assert_eq(miss, 0, "%s every corner is shared by its three cells" % pid)


## Point lookup at the hard places: every centre maps to its own cell, the midpoint of every
## pentagon edge and every seam-like edge maps to one of its two cells, a point just inside each
## corner maps to that cell. cell_at (32-bit walk) vs cell_at_exact (64-bit) disagreements are
## counted (expected only within millimetres of an edge).
func test_lookup_at_centres_edges_and_corners() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var bad_centre := 0
		var bad_mid := 0
		var bad_corner := 0
		var split := 0
		var probes := 0
		var step: int = maxi(1, g.cell_count() / 40000)
		var cells := PackedInt32Array()
		for c: int in range(0, g.cell_count(), step):
			cells.append(c)
		cells.append_array(_pentagons(g))
		for pc: int in _pentagons(g):
			cells.append_array(g.cells_around(pc, 3))
		for c: int in cells:
			var ctr: Vector3 = g.centers[c]
			if g.cell_at_exact(ctr) != c or g.cell_at(ctr) != c:
				bad_centre += 1
			var nb := g.neighbors(c)
			for j: int in nb.size():
				var o := nb[j]
				var mid: Vector3 = (ctr + g.centers[o]).normalized()
				var e := g.cell_at_exact(mid)
				if e != c and e != o:
					bad_mid += 1
				probes += 1
				var a := g.cell_at(mid)
				if a != e:
					split += 1
				# The true Voronoi corner (circumcentre of c, nb j, nb j+1): a point just inside it
				# must be c's. The drawn corner (tri_center, a centroid) is measured separately.
				var vc := _circumcentre(ctr, g.centers[o], g.centers[nb[(j + 1) % nb.size()]])
				var inside: Vector3 = (vc * 0.98 + ctr * 0.02).normalized()
				if g.cell_at_exact(inside) != c:
					bad_corner += 1
		print("[o032] %s lookup: centres bad %d, edge midpoints bad %d (32/64-bit split %d of %d), near-corner bad %d" % [pid, bad_centre, bad_mid, split, probes, bad_corner])
		assert_eq(bad_centre, 0, "%s centres" % pid)
		assert_eq(bad_mid, 0, "%s edge midpoints" % pid)
		assert_eq(bad_corner, 0, "%s near corners" % pid)


## Chunks (the streamer's unit) partition the cells exactly once.
func test_chunks_partition_every_cell_once() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var count := PackedInt32Array()
		count.resize(g.cell_count())
		var wrong := 0
		for ch: int in g.chunk_count():
			for c: int in g.cells_in_chunk(ch):
				count[c] += 1
				if g.cell_chunk[c] != ch:
					wrong += 1
		var missing := 0
		var twice := 0
		for c: int in g.cell_count():
			if count[c] == 0:
				missing += 1
			elif count[c] > 1:
				twice += 1
		print("[o032] %s chunks=%d missing=%d twice=%d wrong_owner=%d" % [pid, g.chunk_count(), missing, twice, wrong])
		assert_eq(missing + twice + wrong, 0, "%s chunk partition" % pid)


## Cell size spread: centre spacing and polygon area (m, m2). A 10 m hex is ~260 m2. Reports
## the smallest and largest cells and where they lie (pentagon ring, or elsewhere: face seams).
func test_cell_size_spread() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var R := g.radius_m
		var amin := INF
		var amax := 0.0
		var cmin := -1
		var cmax := -1
		var smin := INF
		var smax := 0.0
		var near_pent := {}
		for pc: int in _pentagons(g):
			for c: int in g.cells_around(pc, 2):
				near_pent[c] = true
		for c: int in g.cell_count():
			var ctr: Vector3 = g.centers[c]
			var cs := g.corners(c)
			var a := 0.0
			for j: int in cs.size():
				var p: Vector3 = cs[j]
				var q: Vector3 = cs[(j + 1) % cs.size()]
				a += 0.5 * ((p - ctr).cross(q - ctr)).length()
			a *= R * R
			if a < amin:
				amin = a
				cmin = c
			if a > amax:
				amax = a
				cmax = c
			for o: int in g.neighbors(c):
				var s: float = ctr.angle_to(g.centers[o]) * R
				smin = minf(smin, s)
				smax = maxf(smax, s)
		print("[o032] %s area m2 min %.1f (cell %d, deg %d, by pentagon %s) max %.1f (cell %d, by pentagon %s) ratio %.3f; spacing m %.2f..%.2f" % [pid,
			amin, cmin, g.nbr_count[cmin], str(near_pent.has(cmin)), amax, cmax, str(near_pent.has(cmax)), amax / amin, smin, smax])
		assert_gt(amin, 100.0, "%s no sliver cell" % pid)


## Routes: between every pair of a pentagon's neighbours, through the pentagon and with it
## blocked; every step is a real neighbour and the route is no longer than the BFS optimum + 1.
func test_routes_cross_and_skirt_every_pentagon() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var bad := 0
		var longer := 0
		var fails := 0
		var n := 0
		for pc: int in _pentagons(g):
			var ring := g.neighbors(pc)
			for i: int in ring.size():
				for j: int in range(i + 1, ring.size()):
					for blocked: bool in [false, true]:
						var pass_fn := func(c: int) -> bool: return not (blocked and c == pc)
						var path := SpherePath.astar_grid(g, ring[i], ring[j], pass_fn, 2000)
						n += 1
						if path.is_empty():
							fails += 1
							continue
						for s: int in range(1, path.size()):
							if not g.neighbors(path[s - 1]).has(path[s]) or not g.neighbors(path[s]).has(path[s - 1]):
								bad += 1
							if blocked and path[s] == pc:
								bad += 1
						if path.size() - 1 > _bfs(g, ring[i], ring[j], pc if blocked else -1) + 1:
							longer += 1
		print("[o032] %s pentagon routes %d: failed %d, bad steps %d, longer than optimum+1 %d" % [pid, n, fails, bad, longer])
		assert_eq(fails + bad, 0, "%s routes round pentagons" % pid)


func _bfs(g: SphereGrid, a: int, b: int, skip: int) -> int:
	var dist := {a: 0}
	var q: Array[int] = [a]
	while not q.is_empty():
		var c: int = q.pop_front()
		if c == b:
			return dist[c]
		for o: int in g.neighbors(c):
			if o == skip or dist.has(o):
				continue
			dist[o] = int(dist[c]) + 1
			q.append(o)
	return 1 << 20


## Junk laid on every pentagon and the 24 smallest cells of each planet: every piece lies in its
## own cell (the exact lookup), none falls back to the dead centre (into_cell's last resort),
## and every piece can be scooped to clean the cell by hand.
func test_junk_on_pentagons_and_smallest_cells_stays_home_and_cleans() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var terrain := SphereTerrain.new(g, 4471)
		var cells := SphereCells.new(g.cell_count())
		var f := SphereField.new(g, terrain, cells, 4471)
		var targets := _pentagons(g)
		targets.append_array(_smallest(g, 24))
		var stray := 0
		var centred := 0
		var pieces := 0
		var not_clean := 0
		var min_n := 1 << 20
		for c: int in targets:
			var laid := f.materialize(c)
			min_n = mini(min_n, laid.size())
			var ctr: Vector3 = g.centers[c]
			for pid_: int in laid:
				pieces += 1
				var d: Vector3 = f.piece_pos[pid_].normalized()
				if g.cell_at_exact(d) != c:
					stray += 1
				if d.angle_to(ctr) * g.radius_m < 0.005:
					centred += 1
			for pid_: int in laid:
				f.remove_piece(pid_)
			f.check_clean(c)
			if f.hex_clean[c] != 1:
				not_clean += 1
		print("[o032] %s junk on %d pentagon/small cells: pieces %d (fewest in a cell %d), outside own cell %d, at dead centre %d, not clean after scooping all %d" % [pid,
			targets.size(), pieces, min_n, stray, centred, not_clean])
		assert_eq(stray, 0, "%s pieces stay in their cell" % pid)
		assert_eq(not_clean, 0, "%s every such cell cleans by hand" % pid)


func _smallest(g: SphereGrid, k: int) -> PackedInt32Array:
	var best: Array = []
	for c: int in g.cell_count():
		if g.nbr_count[c] == 5:
			continue
		var s := INF
		for o: int in g.neighbors(c):
			s = minf(s, g.centers[c].angle_to(g.centers[o]))
		best.append([s, c])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := PackedInt32Array()
	for i: int in mini(k, best.size()):
		out.append(int(best[i][1]))
	return out


static func _circumcentre(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	return n if n.dot(a) > 0.0 else -n


## The drawn corner (SphereGrid.corners: normalised triangle centroid) vs the true corner of the
## lookup's cell (the Voronoi vertex, circumcentre of the three centres). Ground lines, the far
## shell and any per-cell polygon are drawn through the first; which cell a point belongs to
## (cell_at, piece_hex, Lumi's hex) follows the second. Reports the gap in metres per planet,
## its worst cells and how much of a cell's drawn area the lookup gives to a neighbour.
func test_drawn_corners_vs_lookup_corners() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var R := g.radius_m
		var worst := 0.0
		var worst_c := -1
		var sum := 0.0
		var n := 0
		var over10 := 0
		var over25 := 0
		var near_pent := {}
		for pc: int in _pentagons(g):
			for c: int in g.cells_around(pc, 3):
				near_pent[c] = true
		var worst_far := 0.0
		for c: int in g.cell_count():
			var nb := g.neighbors(c)
			var k := nb.size()
			for j: int in k:
				var drawn: Vector3 = g.tri_center[g.cell_tri[c * SphereGrid.MAX_N + j]]
				var vc := _circumcentre(g.centers[c], g.centers[nb[j]], g.centers[nb[(j + 1) % k]])
				var d := drawn.angle_to(vc) * R
				sum += d
				n += 1
				if d > 0.10:
					over10 += 1
				if d > 0.25:
					over25 += 1
				if d > worst:
					worst = d
					worst_c = c
				if not near_pent.has(c):
					worst_far = maxf(worst_far, d)
		# Share of the drawn polygon the lookup gives away, on the worst cell (sampled).
		var give := _given_away(g, worst_c)
		print("[o032] %s drawn vs lookup corner gap m: mean %.3f, max %.3f (cell %d, deg %d, by pentagon %s), max away from pentagons %.3f, corners over 0.10 m %d, over 0.25 m %d of %d; worst cell's drawn area given to neighbours %.1f%%" % [pid,
			sum / n, worst, worst_c, g.nbr_count[worst_c], str(near_pent.has(worst_c)), worst_far, over10, over25, n, 100.0 * give])
		assert_true(true)


func _given_away(g: SphereGrid, c: int) -> float:
	var ctr: Vector3 = g.centers[c]
	var cs := g.corners(c)
	var tot := 0
	var away := 0
	for j: int in cs.size():
		var p: Vector3 = cs[j]
		var q: Vector3 = cs[(j + 1) % cs.size()]
		for u: int in 20:
			for v: int in 20 - u:
				var a := (float(u) + 0.33) / 20.0
				var b := (float(v) + 0.33) / 20.0
				var x: Vector3 = (ctr + (p - ctr) * a + (q - ctr) * b).normalized()
				tot += 1
				if g.cell_at_exact(x) != c:
					away += 1
	return float(away) / maxf(1.0, tot)


static func _in_drawn(g: SphereGrid, c: int, x: Vector3) -> bool:
	var cs := g.corners(c)
	for j: int in cs.size():
		if cs[j].cross(cs[(j + 1) % cs.size()]).dot(x) < 0.0:
			return false
	return true


## What the gap means in play, on a sample of ordinary cells per planet: the share of a cell's
## drawn polygon (ground tint, lake surface mesh, objective outline) that the lookup gives to a
## neighbour, and the share of laid junk pieces that lie outside their own cell's drawn polygon
## (they count for a hex whose outline they are not in).
func test_gap_in_play_area_and_pieces() -> void:
	for pid: String in PLANETS:
		var g := _grid(pid)
		var terrain := SphereTerrain.new(g, 4471)
		var cells := SphereCells.new(g.cell_count())
		var f := SphereField.new(g, terrain, cells, 4471)
		var rng := RandomNumberGenerator.new()
		rng.seed = 31032
		var give := 0.0
		var give_max := 0.0
		var pieces := 0
		var outside := 0
		var cells_with_out := 0
		var k := 300
		for i: int in k:
			var c := rng.randi_range(12, g.cell_count() - 1)
			var gv := _given_away(g, c)
			give += gv
			give_max = maxf(give_max, gv)
			var laid := f.materialize(c)
			var any := false
			for p: int in laid:
				pieces += 1
				if not _in_drawn(g, c, f.piece_pos[p].normalized()):
					outside += 1
					any = true
			if any:
				cells_with_out += 1
		print("[o032] %s sample %d cells (seed 31032): drawn area given to a neighbour mean %.2f%% max %.2f%%; pieces outside their drawn hex %d of %d (%.2f%%), in %d cells" % [pid,
			k, 100.0 * give / k, 100.0 * give_max, outside, pieces, 100.0 * outside / maxf(1.0, pieces), cells_with_out])
		assert_true(true)
