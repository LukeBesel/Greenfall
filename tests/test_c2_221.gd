extends GutTest
## C221-C225 planet topology stress (docs/claude2/C221.md). Production calls: SphereGrid,
## SiteManager, SphereCrew, SphereWork, SpherePath, OrbitPlanet. Oracles: tools/claude2/c221/topo.gd.
## Findings print as [c221]..[c225] lines.

const T := preload("res://tools/claude2/c221/topo.gd")
const COUNT_RINGS: int = SiteManager.REGION_RINGS


class StubGlobe extends Node3D:
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells


## Real globes, built once per run (fresh-game settings, the planet's shipped seed unless given).
var _globes: Dictionary = {}


func _globe(pid: String, seed_value: int = -1) -> OrbitPlanet:
	var spec: Dictionary = GlobeSpec.of(pid)
	var sd: int = seed_value if seed_value >= 0 else int(spec.get("seed", 4471))
	var key: String = "%s:%d" % [pid, sd]
	if _globes.has(key):
		return _globes[key]
	var g := OrbitPlanet.new()
	add_child(g)
	g.shore_v = JourneyGround.VERSION
	g.bellford_v = BellfordRiver.VERSION
	await g.build(sd, spec)
	_globes[key] = g
	return g


func _drop_globe(pid: String, seed_value: int) -> void:
	var key: String = "%s:%d" % [pid, seed_value]
	if _globes.has(key):
		(_globes[key] as Node).queue_free()
		_globes.erase(key)


func _site_manager(g: OrbitPlanet, pid: String) -> SiteManager:
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.set_process(false)
	sm.setup(g, pid, g.sites, g.seed_value)
	for i: int in g.sites.size():
		sm.built[i] = 1
	return sm


func after_all() -> void:
	for k: String in _globes:
		(_globes[k] as Node).queue_free()
	_globes.clear()
	BellfordRiver.live = {}


# ---------------------------------------------------------------- C221 -------------------------

## Every hub position within 24 rings of a pentagon (all positions relative to the seams of the
## five faces round it), plus every other pentagon, seam midpoints and face centres, on each
## planet's real grid. The counted region is a ring ball (SiteManager, 18 rings); the live crew
## range is a metric disc (SphereCrew.region_m). Compare them exactly.
func test_c221_region_ball_against_crew_disc_round_pentagons() -> void:
	for pid: String in T.PLANETS:
		var t0: int = Time.get_ticks_msec()
		var grid: SphereGrid = T.grid_of(pid)
		var pents: PackedInt32Array = T.pentagons(grid)
		assert_eq(pents.size(), 12, pid + " pentagons")
		var edges: Array[Vector2i] = T.ico_edges(grid, pents)
		assert_eq(edges.size(), 30, pid + " seams")
		var crew_rings: int = SphereWork.rings_for(grid, pid)
		var lim_crew: float = (crew_rings + 0.5) * T.RING_M
		var lim_count: float = (COUNT_RINGS + 0.5) * T.RING_M
		var near: Dictionary = T.bfs(grid, pents[0], 24)
		var hubs: Dictionary = near.duplicate()  # cell -> rings to the nearest pentagon
		for p: int in pents:
			hubs[p] = 0
		var far_ref: Array[int] = []
		for e: Vector2i in edges:  # seam midpoints: on a seam, far from any pentagon
			far_ref.append(grid.cell_at((grid.centers[e.x] + grid.centers[e.y]).normalized()))
		var tri_n: int = 0
		for i: int in 12:  # face centres: the widest cells
			for j: int in range(i + 1, 12):
				for k: int in range(j + 1, 12):
					var a: Vector3 = grid.centers[pents[i]]
					var b: Vector3 = grid.centers[pents[j]]
					var c: Vector3 = grid.centers[pents[k]]
					if a.angle_to(b) < 1.2 and b.angle_to(c) < 1.2 and a.angle_to(c) < 1.2:
						far_ref.append(grid.cell_at((a + b + c).normalized()))
						tri_n += 1
		assert_eq(tri_n, 20, pid + " faces")
		for c: int in far_ref:
			hubs[c] = 99
		var formula_miss: int = 0
		var by_d: Dictionary = {}  # pentagon rings -> [n, ballmin, ballmax, count_only_max, crew_only_max, same_ring_miss_max, same_ring_extra_max, catch_only_max, live_only_max]
		var worst_cell: int = -1
		var worst_n: int = -1
		for hub: int in hubs:
			var d: int = int(hubs[hub])
			var ball: Dictionary = T.bfs(grid, hub, COUNT_RINGS)
			var n18: int = ball.size()
			if d < 99:
				var gap: int = maxi(0, COUNT_RINGS - d)
				@warning_ignore("integer_division")
				var expect: int = T.flat_ball(COUNT_RINGS) - gap * (gap + 1) / 2
				if n18 != expect:
					formula_miss += 1
			elif n18 != T.flat_ball(COUNT_RINGS):
				formula_miss += 1
			var disc_crew: Dictionary = T.disc_flood(grid, hub, lim_crew)
			var disc_count: Dictionary = T.disc_flood(grid, hub, lim_count)
			var count_only: int = 0   # counted for the planet %, outside the live crew range
			var same_miss: int = 0    # counted, outside a disc of the SAME ring count (18.5 rings)
			var catch_only: int = 0   # in the catch-up ball (crew rings), outside the live disc
			for c: int in ball:
				if not disc_crew.has(c):
					count_only += 1
				if not disc_count.has(c):
					same_miss += 1
				if int(ball[c]) <= crew_rings and not disc_crew.has(c):
					catch_only += 1
			var crew_only: int = 0    # live crew range, never counted by this hub
			var live_only: int = 0    # live disc, outside the catch-up ball
			var cball: Dictionary = ball if crew_rings <= COUNT_RINGS else T.bfs(grid, hub, crew_rings)
			for c: int in disc_crew:
				if not ball.has(c):
					crew_only += 1
				if not cball.has(c) or int(cball[c]) > crew_rings:
					live_only += 1
			var same_extra: int = 0
			for c: int in disc_count:
				if not ball.has(c):
					same_extra += 1
			if not by_d.has(d):
				by_d[d] = [0, n18, n18, 0, 0, 0, 0, 0, 0]
			var row: Array = by_d[d]
			row[0] += 1
			row[1] = mini(row[1], n18)
			row[2] = maxi(row[2], n18)
			row[3] = maxi(row[3], count_only)
			row[4] = maxi(row[4], crew_only)
			row[5] = maxi(row[5], same_miss)
			row[6] = maxi(row[6], same_extra)
			row[7] = maxi(row[7], catch_only)
			row[8] = maxi(row[8], live_only)
			if same_miss > worst_n:
				worst_n = same_miss
				worst_cell = hub
			assert_between(n18, 856, 1027, "%s hub %d ball" % [pid, hub])
		print("[c221] %s f=%d R=%.1f m crew_rings=%d (%.0f m) counted=%d rings; hubs tried %d; ball-size formula misses %d; worst same-ring miss %d at hub cell %d; %d ms" % [
			pid, int(GlobeSpec.of(pid)["frequency"]), grid.radius_m, crew_rings, lim_crew, COUNT_RINGS, hubs.size(), formula_miss, worst_n, worst_cell, Time.get_ticks_msec() - t0])
		var ds: Array = by_d.keys()
		ds.sort()
		for d: int in ds:
			if d in [0, 1, 2, 4, 6, 9, 12, 15, 17, 18, 19, 21, 24, 99]:
				var r: Array = by_d[d]
				print("[c221]   pent_rings=%s hubs=%d ball18=%d..%d counted_not_crew<=%d crew_not_counted<=%d | disc18.5: miss<=%d extra<=%d | catchup_only<=%d live_only<=%d" % [
					"far" if d == 99 else str(d), r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8]])
		assert_eq(formula_miss, 0, pid + ": ball size = flat ball minus the pentagon's wedge")


## Production SiteManager on hubs placed against a pentagon and its five seams: each counted cell
## has one owner, the planet % counts it once, region_at agrees with an independent union.
func test_c221_site_manager_ownership_on_seams() -> void:
	var grid: SphereGrid = T.grid_of("ochre")
	var pents: PackedInt32Array = T.pentagons(grid)
	var p0: int = pents[0]
	var from_p: Dictionary = T.bfs(grid, p0, 40)
	var ring: Dictionary = {}  # rings from the pentagon -> cells
	for want: int in [12, 18, 19, 36]:
		var list := PackedInt32Array()
		for c: int in from_p:
			if int(from_p[c]) == want:
				list.append(c)
		ring[want] = list
	var layouts: Array = []
	layouts.append(["hub on the pentagon", PackedInt32Array([p0])])
	layouts.append(["five hubs, one per face, 18 rings out (pentagon on every boundary)", _spread(grid, ring[18], 5)])
	layouts.append(["five hubs 19 rings out (pentagon one ring outside every region)", _spread(grid, ring[19], 5)])
	layouts.append(["two hubs 12 rings out on opposite sides", _spread(grid, ring[12], 2)])
	layouts.append(["three hubs 36 rings out", _spread(grid, ring[36], 3)])
	layouts.append(["pentagon and its five neighbours", PackedInt32Array([p0]) + grid.neighbors(p0)])
	var seeds: Array[int] = [4471, 1, 2, 3]
	for s: int in seeds:  # random hubs within 30 rings of the pentagon
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var keys: Array = from_p.keys()
		var pick := PackedInt32Array()
		while pick.size() < 6:
			var c: int = int(keys[rng.randi_range(0, keys.size() - 1)])
			if int(from_p[c]) <= 30 and not pick.has(c):
				pick.append(c)
		layouts.append(["seed %d: six random hubs within 30 rings" % s, pick])
	var cases: int = 0
	for lay: Array in layouts:
		var hubs: PackedInt32Array = lay[1]
		var globe := StubGlobe.new()
		add_child(globe)
		globe.grid = grid
		globe.cells = SphereCells.new(grid.cell_count())
		globe.cells.junk.fill(100.0)
		var sm := SiteManager.new()
		globe.add_child(sm)
		sm.set_process(false)
		var sites: Array[Dictionary] = []
		for h: int in hubs:
			sites.append({"cell": h})
		sm.setup(globe, "ochre", sites)
		for i: int in hubs.size():
			sm.built[i] = 1
		# Oracle: union of plain BFS balls, owner = lowest hub index.
		var owner: Dictionary = {}
		var members: int = 0
		var shared: int = 0
		for i: int in hubs.size():
			var ball: Dictionary = T.bfs(grid, hubs[i], COUNT_RINGS)
			members += ball.size()
			for c: int in ball:
				if owner.has(c):
					shared += 1
				else:
					owner[c] = i
		var bad_owner: int = 0
		var bad_pref: int = 0
		for c: int in owner:
			if sm.region_at(c) != int(owner[c]):
				bad_owner += 1
			if hubs.size() <= 3:
				for i: int in hubs.size():
					if sm.region_at(c, i) != (i if sm.regions[i].has(c) else int(owner[c])):
						bad_pref += 1
		var pc: Vector2i = sm.planet_counts()
		var sum_regions: int = 0
		for i: int in hubs.size():
			sum_regions += sm.region_counts(i).y
		# Clean one cell that several hubs share (if any): the planet count moves by exactly one.
		var shared_cell: int = -1
		for k: Variant in sm._extra_regions:
			shared_cell = (k as Vector2i).x
			break
		var moved: int = -1
		if shared_cell >= 0:
			globe.cells.set_junk(shared_cell, 0.0)
			globe.cells.set_state(shared_cell, 1)
			moved = sm.planet_counts().x - pc.x
		print("[c221] SiteManager %s: hubs %d, counted %d (oracle union %d), sum of region counts %d, shared memberships %d (oracle %d), owner mismatches %d, preferred mismatches %d, shared cell cleaned moves planet count by %d" % [
			lay[0], hubs.size(), pc.y, owner.size(), sum_regions, sm._extra_regions.size(), shared, bad_owner, bad_pref, moved])
		assert_eq(pc.y, owner.size(), str(lay[0]) + ": each cell counted once")
		assert_eq(pc.x, 0, "all dirty")
		assert_eq(sum_regions, members, "regions are whole balls")
		assert_eq(sm._extra_regions.size(), shared, "shared memberships")
		assert_eq(bad_owner, 0, "owner = first hub")
		assert_eq(bad_pref, 0, "preferred owner")
		if shared_cell >= 0:
			assert_eq(moved, 1, "a shared cell counts once")
		cases += 1
		globe.queue_free()
	await get_tree().process_frame
	print("[c221] SiteManager layouts checked: %d" % cases)


## n cells of a ring spread evenly by direction round the pentagon.
func _spread(grid: SphereGrid, cells: PackedInt32Array, n: int) -> PackedInt32Array:
	var out := PackedInt32Array([cells[0]])
	while out.size() < n:
		var best: int = -1
		var best_a: float = -1.0
		for c: int in cells:
			var a: float = INF
			for o: int in out:
				a = minf(a, grid.centers[c].angle_to(grid.centers[o]))
			if a > best_a:
				best_a = a
				best = c
		out.append(best)
	return out


## Production SphereCrew.claim_dirty on the adversarial hubs: a single dirty counted cell outside
## the metric disc is never claimed; a single dirty uncounted cell inside it is.
func test_c221_crew_search_matches_the_disc_model() -> void:
	var keep: Array = [GameState.orbit, GameState.flags, SphereCrew.active]
	GameState.orbit = {}
	var total: int = 0
	var wrong: int = 0
	for pid: String in ["ochre", "tidewell"]:
		var grid: SphereGrid = T.grid_of(pid)
		var pents: PackedInt32Array = T.pentagons(grid)
		var from_p: Dictionary = T.bfs(grid, pents[0], 18)
		var hub_list: Array[int] = [pents[0]]
		for c: int in from_p:
			if int(from_p[c]) in [5, 18] and hub_list.size() < 4 and (hub_list.size() < 2 or int(from_p[c]) == 18):
				hub_list.append(c)
		for hub: int in hub_list:
			var cells := SphereCells.new(grid.cell_count())
			cells.junk.fill(0.0)
			cells.state.fill(1)
			var crew: SphereCrew = T.bare_crew(grid, cells, PackedInt32Array([hub]), pid)
			add_child(crew)
			crew.set_process(false)
			crew.set_physics_process(false)
			var lim: float = crew.region_m()
			var cmp: Dictionary = T.ball_vs_disc(grid, hub, COUNT_RINGS, lim)
			var probes: Array = []  # [cell, expected claimable]
			var ball_only: PackedInt32Array = cmp["ball_only"]
			var disc_only: PackedInt32Array = cmp["disc_only"]
			for k: int in range(0, ball_only.size(), maxi(1, ball_only.size() / 12)):
				probes.append([ball_only[k], false])
			for k: int in range(0, disc_only.size(), maxi(1, disc_only.size() / 12)):
				probes.append([disc_only[k], true])
			probes.append([grid.neighbors(hub)[0], true])
			var miss: int = 0
			for pr: Array in probes:
				var c: int = pr[0]
				cells.state[c] = 0
				cells.junk[c] = 100.0
				crew._empty_work.clear()
				crew._claimed.clear()
				crew._skip.clear()
				var got: int = crew.claim_dirty(hub, hub, -1, "clean", "probe")
				if (got == c) != bool(pr[1]) or (got >= 0 and got != c):
					miss += 1
				cells.state[c] = 1
				cells.junk[c] = 0.0
				total += 1
			wrong += miss
			print("[c221] crew %s hub %d (pentagon rings %d): crew rings %d = %.0f m; counted-not-in-range %d, in-range-not-counted %d; claim_dirty probes %d, model mismatches %d" % [
				pid, hub, int(from_p[hub]), crew.rings, lim, ball_only.size(), disc_only.size(), probes.size(), miss])
			crew.queue_free()
	GameState.orbit = keep[0]
	GameState.flags = keep[1]
	SphereCrew.active = keep[2]
	await get_tree().process_frame
	assert_gt(total, 60, "probes ran")
	assert_eq(wrong, 0, "claim_dirty takes exactly the cells of the metric disc")


## The shipped planets: where each real hub sits against the pentagons and seams, and how much
## counted land lies outside every crew's live range (metric disc) and catch-up range (ring ball).
func test_c221_real_hubs_against_seams() -> void:
	for pid: String in T.PLANETS:
		var t0: int = Time.get_ticks_msec()
		var g: OrbitPlanet = await _globe(pid)
		var build_ms: int = Time.get_ticks_msec() - t0
		var grid: SphereGrid = g.grid
		var sm: SiteManager = _site_manager(g, pid)
		var pents: PackedInt32Array = T.pentagons(grid)
		var edges: Array[Vector2i] = T.ico_edges(grid, pents)
		var crew_rings: int = SphereWork.rings_for(grid, pid)
		var lim: float = (crew_rings + 0.5) * T.RING_M
		var live: Dictionary = {}     # in some hub's live disc
		var away: Dictionary = {}     # in some hub's catch-up ball (crew rings)
		var live_woken: Dictionary = {}  # Verdance: woken far yards search their whole survey
		var rows: Array[String] = []
		var min_pent: int = 9999
		var min_seam: int = 9999
		var seam_inside: int = 0
		var pent_inside: int = 0
		for i: int in g.sites.size():
			var hub: int = int(g.sites[i]["cell"])
			var sd: Array = T.seam_distance(grid, hub, edges, 110)
			var disc: Dictionary = T.disc_flood(grid, hub, lim)
			var ball: Dictionary = T.bfs(grid, hub, maxi(crew_rings, COUNT_RINGS))
			var land: int = 0
			var miss: int = 0
			for c: int in ball:
				if int(ball[c]) <= crew_rings:
					away[c] = true
				if int(ball[c]) <= COUNT_RINGS:
					if i > 0:
						live_woken[c] = true
					if sm.counts_for_pct(c, true):
						land += 1
						if not disc.has(c):
							miss += 1
			for c: int in disc:
				live[c] = true
				live_woken[c] = true
			var s: int = int(sd[0])
			var p: int = int(sd[1])
			if s >= 0:
				min_seam = mini(min_seam, s)
				if s <= COUNT_RINGS:
					seam_inside += 1
			if p >= 0:
				min_pent = mini(min_pent, p)
				if p <= COUNT_RINGS:
					pent_inside += 1
			rows.append("%d:%s/%s/%d/%d/%d" % [i, str(s) if s >= 0 else ">110", str(p) if p >= 0 else ">110", sm.regions[i].size(), land, miss])
		var all_regions: bool = sm.all_regions_count()
		var counted: int = 0
		var not_live: int = 0
		var not_away: int = 0
		var neither: int = 0
		var not_live_woken: int = 0
		for c: Variant in sm._region_of:
			if not sm.counts_for_pct(int(c), true):
				continue
			counted += 1
			var a: bool = live.has(c)
			var b: bool = away.has(c)
			if not a:
				not_live += 1
			if not b:
				not_away += 1
			if not a and not b:
				neither += 1
			if not live_woken.has(c):
				not_live_woken += 1
		var pc: Vector2i = sm.planet_counts()
		assert_eq(pc.y, counted, pid + ": planet_counts counts each counted cell once")
		print("[c221] real %s seed %d: hubs %d, crew rings %d (%.0f m), all_regions=%s, counted land %d (planet_counts %s), shared memberships %d; outside every live disc %d (%.1f%%), outside every catch-up ball %d (%.1f%%), outside both %d (%.1f%%)%s; hubs with a seam inside their region %d, with a pentagon inside %d (nearest seam %d rings, nearest pentagon %s rings); build %d ms" % [
			pid, g.seed_value, g.sites.size(), crew_rings, lim, str(all_regions), counted, str(pc), sm._extra_regions.size(),
			not_live, 100.0 * not_live / maxf(1.0, counted), not_away, 100.0 * not_away / maxf(1.0, counted), neither, 100.0 * neither / maxf(1.0, counted),
			(", with every far yard woken %d (%.1f%%)" % [not_live_woken, 100.0 * not_live_woken / maxf(1.0, counted)]) if pid == "verdance" else "",
			seam_inside, pent_inside, min_seam, str(min_pent) if min_pent < 9999 else ">110", build_ms])
		print("[c221]   hub:seam_rings/pent_rings/ball/counted_land/counted_outside_own_disc  " + "  ".join(rows))
		sm.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- C222 -------------------------

## Ring distance (production SphereGrid.cells_around, the rule behind every region) against an
## exhaustive whole-sphere BFS, and against metres (the crew range rule), from all 62 reference
## cells of Ochre's grid; the same within 40 rings on the other four grids.
func test_c222_rings_against_exhaustive_bfs() -> void:
	for pid: String in T.PLANETS:
		var t0: int = Time.get_ticks_msec()
		var grid: SphereGrid = T.grid_of(pid)
		var whole: bool = pid == "ochre"
		var refs: PackedInt32Array = T.reference_cells(grid)
		assert_eq(refs.size(), 62, pid + " reference cells")
		var mismatch: int = 0
		var order_bad: int = 0
		var checked: int = 0
		var ecc_min: int = 1 << 30
		var ecc_max: int = 0
		var unreached: int = 0
		# metres per ring, by ring band: [min, max] of distance_m / ring over every (source, cell)
		var bands: Array[int] = [1, 2, 4, 8, 16, 18, 23, 40, 100, 400]
		var mmin: Array[float] = []
		var mmax: Array[float] = []
		for _b: int in bands:
			mmin.append(INF)
			mmax.append(0.0)
		var rule_low: int = 0   # cell at ring r farther than (r + 0.5) * 17.35 m
		var rule_high: int = 0  # cell at ring r nearer than (r - 0.5) * 17.35 m
		var pairs: int = 0
		var all_cells := PackedInt32Array()
		if whole:
			all_cells.resize(grid.cell_count())
			for c: int in grid.cell_count():
				all_cells[c] = c
		var dist_sparse := PackedInt32Array()
		dist_sparse.resize(grid.cell_count())
		dist_sparse.fill(-1)
		for src: int in refs:
			var dist: PackedInt32Array
			var limit: int = 40
			if whole:
				dist = T.bfs_all(grid, src)
				limit = 1 << 30
			else:
				var d: Dictionary = T.bfs(grid, src, 40)
				for c: int in d:
					dist_sparse[c] = int(d[c])
				dist = dist_sparse
			var ecc: int = 0
			var sd: Vector3 = grid.centers[src]
			var scope: PackedInt32Array = all_cells if whole else grid.cells_around(src, 41)
			for c: int in scope:
				var r: int = dist[c]
				if r < 0:
					if whole:
						unreached += 1
					continue
				ecc = maxi(ecc, r)
				if r == 0:
					continue
				var m: float = sd.angle_to(grid.centers[c]) * grid.radius_m
				pairs += 1
				if m >= (r + 0.5) * T.RING_M:
					rule_low += 1
				if m < (r - 0.5) * T.RING_M:
					rule_high += 1
				var per: float = m / r
				for b: int in bands.size():
					if r <= bands[b]:
						mmin[b] = minf(mmin[b], per)
						mmax[b] = maxf(mmax[b], per)
						break
			if whole:
				ecc_min = mini(ecc_min, ecc)
				ecc_max = maxi(ecc_max, ecc)
			for rings: int in [1, 5, 15, 18, 23, 40]:
				var got: PackedInt32Array = grid.cells_around(src, rings)
				var want: int = 0
				for c: int in got:
					if dist[c] < 0 or dist[c] > rings:
						mismatch += 1
				var prev: int = 0
				for c: int in got:
					if dist[c] < prev:
						order_bad += 1
					prev = dist[c]
				if whole or rings <= limit:
					for c: int in scope:
						if dist[c] >= 0 and dist[c] <= rings:
							want += 1
					if want != got.size():
						mismatch += 1
				checked += 1
			if not whole:
				for c: int in scope:
					dist_sparse[c] = -1
		var rows: Array[String] = []
		var lo: int = 1
		for b: int in bands.size():
			if mmin[b] < INF:
				rows.append("rings %d-%d: %.2f..%.2f" % [lo, bands[b], mmin[b], mmax[b]])
			lo = bands[b] + 1
		print("[c222] %s f=%d cells %d: sources %d (%s), cells_around calls %d, set mismatches %d, order breaks %d%s; (source,cell) pairs %d: farther than (r+0.5)*17.35 m %d (%.2f%%), nearer than (r-0.5)*17.35 m %d (%.2f%%); %d ms" % [
			pid, int(GlobeSpec.of(pid)["frequency"]), grid.cell_count(), refs.size(), "whole sphere" if whole else "40 rings", checked, mismatch, order_bad,
			("; eccentricity %d..%d rings, unreached %d" % [ecc_min, ecc_max, unreached]) if whole else "",
			pairs, rule_low, 100.0 * rule_low / maxf(1.0, pairs), rule_high, 100.0 * rule_high / maxf(1.0, pairs), Time.get_ticks_msec() - t0])
		print("[c222]   metres per ring (min..max): " + "; ".join(rows))
		assert_eq(mismatch, 0, pid + ": cells_around is the BFS ball")
		assert_eq(order_bad, 0, pid + ": cells_around lists rings in order")
		assert_eq(unreached, 0, pid + ": the grid is one component")


## Production SpherePath.astar_grid against exhaustive shortest paths (independent Dijkstra in
## 64-bit over the same edge lengths, and plain BFS for hops), across pentagons and seams.
func test_c222_routes_against_exhaustive_shortest_paths() -> void:
	var grid: SphereGrid = T.grid_of("ochre")
	var refs: PackedInt32Array = T.reference_cells(grid)
	var srcs: Array[int] = [refs[0], grid.neighbors(refs[0])[0], refs[12], refs[13], refs[42], refs[43]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 222
	var n: int = 0
	var failed: int = 0
	var bad_step: int = 0
	var longer: int = 0
	var worst_excess_m: float = 0.0
	var extra_hops: Array = []
	var ms: Array = []
	for src: int in srcs:
		var dj: Dictionary = T.dijkstra(grid, src, 60)
		var hops: Dictionary = T.bfs(grid, src, 60)
		var keys: Array = dj.keys()
		for _i: int in 150:
			var to: int = int(keys[rng.randi_range(0, keys.size() - 1)])
			if to == src or int(hops[to]) > 56:
				continue  # the last rings' true shortest path may leave the 60-ring window
			var t0: int = Time.get_ticks_usec()
			var path: PackedInt32Array = SpherePath.astar_grid(grid, src, to)
			ms.append((Time.get_ticks_usec() - t0) / 1000.0)
			n += 1
			if path.is_empty() or path[0] != src or path[path.size() - 1] != to:
				failed += 1
				continue
			var cost: float = 0.0
			for k: int in range(1, path.size()):
				if not grid.neighbors(path[k - 1]).has(path[k]):
					bad_step += 1
				cost += T.angle64(grid.centers[path[k - 1]], grid.centers[path[k]])
			var excess: float = (cost - float(dj[to])) * grid.radius_m
			if excess > 0.01:
				longer += 1
			worst_excess_m = maxf(worst_excess_m, excess)
			extra_hops.append(path.size() - 1 - int(hops[to]))
	print("[c222] astar_grid vs exhaustive Dijkstra on ochre: routes %d from %d sources (pentagon, its neighbour, 2 seam midpoints, 2 face centres), failed %d, non-adjacent steps %d, longer than the optimum by > 1 cm %d (worst excess %.4f m); hops over BFS median %d, max %d; time ms median %.2f p95 %.2f peak %.2f" % [
		n, srcs.size(), failed, bad_step, longer, worst_excess_m, int(T.median(extra_hops)), int(extra_hops.max()), T.median(ms), T.pctl(ms, 0.95), float(ms.max())])
	assert_gt(n, 700, "routes ran")
	assert_eq(failed, 0, "every route found")
	assert_eq(bad_step, 0, "every step is a neighbour step")
	assert_lt(worst_excess_m, 0.5, "routes are metric shortest paths to within half a metre")


## How far open-ground routes go before the default expansion budgets give up (the route returns
## empty: the caller sees "no path"). Budgets: astar_grid default 20000, crew routes 6000.
func test_c222_route_budget_reach() -> void:
	for pid: String in ["ochre", "anvil"]:
		var grid: SphereGrid = T.grid_of(pid)
		var refs: PackedInt32Array = T.reference_cells(grid)
		for src: int in [refs[0], refs[42]]:  # a pentagon and a face centre
			var d: Dictionary = T.bfs(grid, src, 400)
			var by_ring: Dictionary = {}
			for c: int in d:
				var r: int = int(d[c])
				if r in [25, 50, 100, 150, 200, 300, 400]:
					if not by_ring.has(r):
						by_ring[r] = []
					(by_ring[r] as Array).append(c)
			var rows: Array[String] = []
			for r: int in [25, 50, 100, 150, 200, 300, 400]:
				if not by_ring.has(r):
					continue
				var ring: Array = by_ring[r]
				var tried: int = 0
				var ok6: int = 0
				var ok20: int = 0
				var ok_big: int = 0
				for k: int in range(0, ring.size(), maxi(1, ring.size() / 8)):
					var to: int = ring[k]
					tried += 1
					if not SpherePath.astar_grid(grid, src, to, Callable(), 6000).is_empty():
						ok6 += 1
					if not SpherePath.astar_grid(grid, src, to).is_empty():
						ok20 += 1
					if not SpherePath.astar_grid(grid, src, to, Callable(), 2000000).is_empty():
						ok_big += 1
				rows.append("%d rings (%.0f m): 6000 -> %d/%d, 20000 -> %d/%d, 2M -> %d/%d" % [r, r * T.RING_M, ok6, tried, ok20, tried, ok_big, tried])
				assert_eq(ok_big, tried, "%s: a route exists at %d rings" % [pid, r])
			print("[c222] route budget %s from %s cell %d: %s" % [pid, "pentagon" if grid.nbr_count[src] == 5 else "face centre", src, "; ".join(rows)])


# ---------------------------------------------------------------- C223 -------------------------

func _rotl32(v: int, k: int) -> int:
	return ((v << k) | (v >> (32 - k))) & 0x7fffffff


## Real globes built under rotations of the seed (digit and bit rotations of 4471, and the
## planet's own data/homeward.json seed, which the globe does not use). Per build: does any cell
## belong to two hub regions, does the planet count take a cell twice, is any hub inside another
## hub's region, and what the built-only rule (counts_for_pct(c, false)) would then lose.
func test_c223_ownership_under_seed_rotation() -> void:
	var home_seeds: Dictionary = {"verdance": 4471, "ochre": 51207, "tidewell": 66391, "rime": 70883, "anvil": 88019}
	var builds: int = 0
	var with_overlap: int = 0
	for pid: String in T.PLANETS:
		var seeds: Array[int] = [4471, 4714, 7144, 1447, _rotl32(4471, 8), _rotl32(4471, 16), _rotl32(4471, 24)]
		if not seeds.has(int(home_seeds[pid])):
			seeds.append(int(home_seeds[pid]))
		var rows: Array[String] = []
		for s: int in seeds:
			var t0: int = Time.get_ticks_msec()
			var g: OrbitPlanet = await _globe(pid, s)
			var grid: SphereGrid = g.grid
			var sm: SiteManager = _site_manager(g, pid)
			var hubs := PackedInt32Array()
			for site: Dictionary in g.sites:
				hubs.append(int(site["cell"]))
			# Oracle: membership count per cell from plain BFS balls.
			var member: Dictionary = {}
			for i: int in hubs.size():
				for c: int in T.bfs(grid, hubs[i], COUNT_RINGS):
					member[c] = int(member.get(c, 0)) + 1
			var shared: int = 0
			var shared_land: int = 0
			var excess_oracle: int = 0
			for c: int in member:
				if int(member[c]) > 1:
					shared += 1
					if sm.counts_for_pct(c, true):
						shared_land += 1
						excess_oracle += int(member[c]) - 1
			var counted: int = 0
			for c: int in member:
				if sm.counts_for_pct(c, true):
					counted += 1
			var pc: Vector2i = sm.planet_counts()
			var sum_regions: int = 0
			for i: int in hubs.size():
				sum_regions += sm.region_counts(i).y
			var dup_hub: int = 0
			var hub_in_other: int = 0
			var min_sep: int = 1 << 30
			for i: int in hubs.size():
				for j: int in range(i + 1, hubs.size()):
					if hubs[i] == hubs[j]:
						dup_hub += 1
				var near: Dictionary = T.bfs(grid, hubs[i], 2 * COUNT_RINGS + 2)
				for j: int in hubs.size():
					if j != i and near.has(hubs[j]):
						min_sep = mini(min_sep, int(near[hubs[j]]))
						if int(near[hubs[j]]) <= COUNT_RINGS:
							hub_in_other += 1
			# Crew ranges (metric discs): cells two crews can both claim.
			var lim: float = (SphereWork.rings_for(grid, pid) + 0.5) * T.RING_M
			var disc_n: Dictionary = {}
			for h: int in hubs:
				for c: int in T.disc_flood(grid, h, lim):
					disc_n[c] = int(disc_n.get(c, 0)) + 1
			var crew_shared: int = 0
			for c: int in disc_n:
				if int(disc_n[c]) > 1:
					crew_shared += 1
			# Built-only rule with each single far hub built: land of its region the first-wins
			# owner (an unbuilt lower hub) hides from the count.
			var hidden_max: int = 0
			if shared > 0:
				for i: int in range(1, hubs.size()):
					for k: int in hubs.size():
						sm.built[k] = 1 if (k == 0 or k == i) else 0
					var hidden: int = 0
					for c: int in sm.regions[i]:
						if g.cells.state[c] != 5 and not g.cells.has_flag(c, SphereCells.F_HUB) and not sm.counts_for_pct(c, false):
							hidden += 1
					hidden_max = maxi(hidden_max, hidden)
			builds += 1
			if shared > 0:
				with_overlap += 1
			rows.append("seed %d: hubs %d, min hub gap %s rings, cells in 2+ regions %d (land %d), SiteManager shared memberships %d, counted %d = planet_counts %d, sum of region counts %d (excess %d), duplicate hub cells %d, hubs inside another region %d, cells in 2+ crew discs %d, built-only rule hides up to %d; %d ms" % [
				s, hubs.size(), str(min_sep) if min_sep < (1 << 30) else ">38", shared, shared_land, sm._extra_regions.size(), counted, pc.y, sum_regions, sum_regions - pc.y,
				dup_hub, hub_in_other, crew_shared, hidden_max, Time.get_ticks_msec() - t0])
			assert_eq(pc.y, counted, "%s seed %d: planet_counts takes each counted cell once" % [pid, s])
			assert_eq(sum_regions - pc.y, excess_oracle, "%s seed %d: region sums exceed the planet count only by shared land" % [pid, s])
			assert_eq(dup_hub, 0, "%s seed %d: no two hubs on one cell" % [pid, s])
			sm.queue_free()
			if s != 4471:
				_drop_globe(pid, s)
				await get_tree().process_frame
		print("[c223] %s (%d builds):" % [pid, seeds.size()])
		for r: String in rows:
			print("[c223]   " + r)
	print("[c223] builds %d, with any cell in two regions %d" % [builds, with_overlap])
	assert_gt(builds, 34, "all seeds built")


## Rotating the hub order: the count must not move, the owner of a shared cell does.
func test_c223_ownership_under_hub_order_rotation() -> void:
	var grid: SphereGrid = T.grid_of("ochre")
	var p0: int = T.pentagons(grid)[0]
	var from_p: Dictionary = T.bfs(grid, p0, 12)
	var ring := PackedInt32Array()
	for c: int in from_p:
		if int(from_p[c]) == 12:
			ring.append(c)
	var base: PackedInt32Array = _spread(grid, ring, 5)
	var first_counts := Vector2i(-1, -1)
	var owner0: Dictionary = {}
	var rows: Array[String] = []
	for rot: int in base.size():
		var hubs := PackedInt32Array()
		for i: int in base.size():
			hubs.append(base[(i + rot) % base.size()])
		var globe := StubGlobe.new()
		add_child(globe)
		globe.grid = grid
		globe.cells = SphereCells.new(grid.cell_count())
		var rng := RandomNumberGenerator.new()
		rng.seed = 223
		for c: int in T.bfs(grid, p0, 32):
			if rng.randf() < 0.4:
				globe.cells.state[c] = 1
				globe.cells.junk[c] = 0.0
		var sm := SiteManager.new()
		globe.add_child(sm)
		sm.set_process(false)
		var sites: Array[Dictionary] = []
		for h: int in hubs:
			sites.append({"cell": h})
		sm.setup(globe, "ochre", sites)
		for i: int in hubs.size():
			sm.built[i] = 1
		var pc: Vector2i = sm.planet_counts()
		var moved: int = 0
		var shared: int = 0
		for c: Variant in sm._region_of:
			var own_cell: int = hubs[int(sm._region_of[c])]
			if rot == 0:
				owner0[c] = own_cell
			elif int(owner0[c]) != own_cell:
				moved += 1
		for k: Variant in sm._extra_regions:
			shared += 1
		# Built-only rule: only the hub at index 1 and hub 0 built.
		for k: int in hubs.size():
			sm.built[k] = 1 if k <= 1 else 0
		var two_union: Dictionary = {}
		for i: int in 2:
			for c: int in sm.regions[i]:
				two_union[c] = true
		var two_counted: int = 0
		for c: int in two_union:
			if sm.counts_for_pct(c, false):
				two_counted += 1
		# and the mirror: only the LAST hub built besides hub 0
		for k: int in hubs.size():
			sm.built[k] = 1 if (k == 0 or k == hubs.size() - 1) else 0
		var last_union: Dictionary = {}
		for i: int in [0, hubs.size() - 1]:
			for c: int in sm.regions[i]:
				last_union[c] = true
		var last_counted: int = 0
		for c: int in last_union:
			if sm.counts_for_pct(c, false):
				last_counted += 1
		rows.append("rotation %d: planet_counts %s, shared memberships %d, cells whose owner changed %d; built-only rule: hubs 0+1 built count %d of %d, hubs 0+last built count %d of %d" % [
			rot, str(pc), shared, moved, two_counted, two_union.size(), last_counted, last_union.size()])
		if rot == 0:
			first_counts = pc
		assert_eq(pc, first_counts, "rotation %d: the planet count does not depend on hub order" % rot)
		assert_eq(two_counted, two_union.size(), "hubs 0 and 1 built: every cell of their regions counts")
		globe.queue_free()
	for r: String in rows:
		print("[c223] order " + r)
	await get_tree().process_frame


# ---------------------------------------------------------------- C224 -------------------------

## Shoreline fragments: per shipped hub, the connected pieces of junk-carrying lake inside the
## hub's counted ball or its Skimmer disc. For each piece: is any of it in the hub's own Skimmer
## disc (the only Skimmers that can ever be eligible: opus/O149), does the production search
## (SphereCrew._free_target, role "skim") really hand out every disc cell of it, does a route
## exist, and does the bale get a land drop linked to the hub's depot (_shore_slot).
func test_c224_shoreline_fragments_and_home_skimmers() -> void:
	var keep: Array = [GameState.orbit, GameState.flags, SphereCrew.active]
	GameState.orbit = {}
	var orphan_total: int = 0
	var undrained_total: int = 0
	var bad_drop_total: int = 0
	var no_route_total: int = 0
	for pid: String in T.PLANETS:
		var t0: int = Time.get_ticks_msec()
		var g: OrbitPlanet = await _globe(pid)
		var grid: SphereGrid = g.grid
		var cells := SphereCells.new(grid.cell_count())
		cells.state = g.cells.state.duplicate()
		cells.junk = g.cells.junk.duplicate()
		cells.flags = g.cells.flags.duplicate()
		var hubs := PackedInt32Array()
		for site: Dictionary in g.sites:
			hubs.append(int(site["cell"]))
		var crew: SphereCrew = T.bare_crew(grid, cells, hubs, pid)
		add_child(crew)
		crew.set_process(false)
		crew.set_physics_process(false)
		var lim: float = crew.region_m()
		var frags: int = 0
		var frag_cells: int = 0
		var orphans: int = 0         # fragments with no cell in the hub's disc
		var orphan_cells: int = 0
		var partial: int = 0         # fragments partly outside the disc
		var partial_out_cells: int = 0
		var tiny: int = 0            # fragments of 1-3 cells
		var drained: int = 0
		var expected: int = 0
		var undrained: int = 0
		var calls: int = 0
		var drop_tests: int = 0
		var bad_drop: int = 0
		var far_shore: int = 0       # drop came from the fallback (no linked shore within 12 rings)
		var no_route: int = 0
		var worst_drop_m: float = 0.0
		var worst_row: String = ""
		for hub: int in hubs:
			var ball: Dictionary = T.bfs(grid, hub, COUNT_RINGS)
			var disc: Dictionary = T.disc_flood(grid, hub, lim)
			var wet: Dictionary = {}
			for c: int in ball:
				if cells.state[c] == 5 and cells.junk[c] > SphereCells.CLEAN_LEFT:
					wet[c] = true
			for c: int in disc:
				if cells.state[c] == 5 and cells.junk[c] > SphereCells.CLEAN_LEFT:
					wet[c] = true
			var comps: Array[PackedInt32Array] = T.components(grid, wet)
			var want: Dictionary = {}
			var comp_of: Dictionary = {}
			for ci: int in comps.size():
				var comp: PackedInt32Array = comps[ci]
				frags += 1
				frag_cells += comp.size()
				if comp.size() <= 3:
					tiny += 1
				var inside: int = 0
				for c: int in comp:
					comp_of[c] = ci
					if disc.has(c):
						inside += 1
						want[c] = true
				if inside == 0:
					orphans += 1
					orphan_cells += comp.size()
					if worst_row == "":
						worst_row = "hub %d: fragment of %d cells at %.0f m, none in the %.0f m disc" % [hub, comp.size(), grid.distance_m(comp[0], hub), lim]
				elif inside < comp.size():
					partial += 1
					partial_out_cells += comp.size() - inside
			expected += want.size()
			# Drain with the production search, the way a lone Skimmer would (hint = last pickup).
			var from: int = hub
			var got: Dictionary = {}
			var per_comp_first: Dictionary = {}
			while true:
				crew._empty_work.clear()
				var c: int = crew._free_target(from, hub, lim, "skim")
				calls += 1
				if c < 0 and from != hub:
					from = hub
					continue
				if c < 0:
					break
				if got.has(c) or not want.has(c):
					undrained += 1  # a cell outside the model, or handed out twice
					break
				got[c] = true
				if not per_comp_first.has(comp_of[c]):
					per_comp_first[comp_of[c]] = c
				cells.junk[c] = 0.0
				from = c
			drained += got.size()
			for c: int in want:
				if not got.has(c):
					undrained += 1
			# One route and one drop per fragment (its first pickup), plus the farthest cell.
			for ci: Variant in per_comp_first:
				var c: int = per_comp_first[ci]
				var far: int = c
				for k: int in comps[int(ci)]:
					if want.has(k) and grid.distance_m(k, hub) > grid.distance_m(far, hub):
						far = k
				for cell: int in [c, far]:
					drop_tests += 1
					if crew._land_route(hub, cell, "skim").is_empty():
						no_route += 1
					var near: bool = false
					for k: int in grid.cells_around(cell, SphereCrew.SHORE_RINGS):
						if not crew.blocked.has(k) and not crew._no_land_way(k) and crew.can_haul(hub, k):
							near = true
							break
					if not near:
						far_shore += 1
					var slot: Vector3 = crew._shore_slot(cell, hub)
					var sc: int = grid.cell_at(slot)
					var dm: float = grid.distance_m(sc, cell)
					if dm > worst_drop_m:
						worst_drop_m = dm
					if cells.state[sc] == 5 or crew._no_land_way(sc) or not crew.can_haul(hub, sc):
						bad_drop += 1
		print("[c224] %s: hubs %d, Skimmer disc %.0f m; fragments %d (%d cells; %d of 1-3 cells); wholly outside the hub's disc %d (%d cells); partly outside %d (%d cells outside); disc cells expected %d, handed out by _free_target %d in %d calls, missed or wrong %d; route+drop probes %d: no route %d, drop not on linked land %d, no linked shore within %d rings (fallback) %d, farthest drop %.0f m from the pickup; %s; %d ms" % [
			pid, hubs.size(), lim, frags, frag_cells, tiny, orphans, orphan_cells, partial, partial_out_cells, expected, drained, calls, undrained,
			drop_tests, no_route, bad_drop, SphereCrew.SHORE_RINGS, far_shore, worst_drop_m, worst_row if worst_row != "" else "no orphan fragment", Time.get_ticks_msec() - t0])
		orphan_total += orphans
		undrained_total += undrained
		bad_drop_total += bad_drop
		no_route_total += no_route
		crew.queue_free()
	GameState.orbit = keep[0]
	GameState.flags = keep[1]
	SphereCrew.active = keep[2]
	await get_tree().process_frame
	print("[c224] fragments with no eligible home Skimmer (all planets): %d" % orphan_total)
	assert_eq(undrained_total, 0, "the Skimmer search hands out exactly the junk lake cells of its disc")
	assert_eq(no_route_total, 0, "a Skimmer route exists to every fragment")
	assert_eq(bad_drop_total, 0, "every fragment's bale drop is on land linked to its hub")


# ---------------------------------------------------------------- C225 -------------------------

func _c225_recount(cells: SphereCells) -> Vector2i:
	var total: int = 0
	var clean: int = 0
	for i: int in cells.n:
		if cells.state[i] == 5 or (cells.flags[i] & SphereCells.F_HUB) != 0:
			continue
		total += 1
		if not (cells.state[i] == 0 and cells.junk[i] > SphereCells.CLEAN_LEFT):
			clean += 1
	return Vector2i(clean, total)


## One fixed list of per-cell operations (what the streamer, Lumi, crews and builds do to a cell:
## F_NEAR on/off, junk going down in steps, the 95% boundary, planting, hub ground on and off),
## applied in 24 different stream orders: cell by cell, reversed, by chunk both ways, ring-out and
## ring-in from a pentagon, and 18 seeded random interleavings. Each cell's own operations keep
## their order. The end counts, the incremental SphereCells.world_counts and a save round trip
## must not depend on the order.
func test_c225_final_counts_do_not_depend_on_stream_order() -> void:
	var grid: SphereGrid = T.grid_of("ochre")
	var p0: int = T.pentagons(grid)[0]
	var from_p: Dictionary = T.bfs(grid, p0, 34)
	var ring := PackedInt32Array()
	var area := PackedInt32Array()
	for c: int in from_p:
		area.append(c)
		if int(from_p[c]) == 12:
			ring.append(c)
	var hubs: PackedInt32Array = _spread(grid, ring, 5)  # overlapping regions round a pentagon
	# Start state and the per-cell operation lists, from one seed.
	var rng := RandomNumberGenerator.new()
	rng.seed = 225
	var start_state := PackedByteArray()
	start_state.resize(grid.cell_count())
	start_state.fill(0)
	var ops: Dictionary = {}  # cell -> Array of [kind, value]
	var total_ops: int = 0
	for c: int in area:
		if rng.randf() < 0.12:
			start_state[c] = 5
		var seq: Array = []
		var roll: float = rng.randf()
		seq.append(["flag", SphereCells.F_NEAR, true])
		if start_state[c] == 5:
			if roll < 0.5:
				seq.append(["junk", 0.5])
				seq.append(["junk", 0.0])  # a skimmed lake hex stays water
		elif roll < 0.15:
			pass  # only streamed past
		elif roll < 0.30:
			seq.append(["junk", 0.6])  # left part cleaned
		elif roll < 0.40:
			seq.append(["junk", 0.05])  # exactly the 95% boundary: counts as clean
		elif roll < 0.50:
			seq.append(["junk", 0.0500001])  # just over the boundary: still dirty
		elif roll < 0.75:
			seq.append(["junk", 0.4])
			seq.append(["junk", 0.0])
		elif roll < 0.88:
			seq.append(["junk", 0.0])
			seq.append(["state", 2])
			seq.append(["level", 3])
		elif roll < 0.94:
			seq.append(["flag", SphereCells.F_HUB, true])  # becomes hub ground: leaves the count
			seq.append(["junk", 0.0])
		else:
			seq.append(["flag", SphereCells.F_HUB, true])
			seq.append(["flag", SphereCells.F_HUB, false])  # an old save's pad refill
			seq.append(["junk", 0.3])
		if rng.randf() < 0.7:
			seq.append(["flag", SphereCells.F_NEAR, false])
		ops[c] = seq
		total_ops += seq.size()
	# The stream orders: each is a list of cells, a cell appears once per operation it has.
	var orders: Array = []
	var names: Array[String] = []
	var plain := PackedInt32Array()
	for c: int in area:
		for k: int in (ops[c] as Array).size():
			plain.append(c)
	orders.append(plain)
	names.append("cell by cell, ring-out")
	var rev: PackedInt32Array = plain.duplicate()
	rev.reverse()
	orders.append(rev)
	names.append("cell by cell, ring-in")
	var by_chunk: Array = Array(area)
	by_chunk.sort_custom(func(a: int, b: int) -> bool:
		return grid.cell_chunk[a] < grid.cell_chunk[b] or (grid.cell_chunk[a] == grid.cell_chunk[b] and a < b))
	for pass_i: int in 2:
		var o := PackedInt32Array()
		var src: Array = by_chunk.duplicate()
		if pass_i == 1:
			src.reverse()
		for c: int in src:
			for k: int in (ops[c] as Array).size():
				o.append(c)
		orders.append(o)
		names.append("by chunk, " + ("ascending" if pass_i == 0 else "descending"))
	# one operation per cell per sweep (the streamer passing several times)
	for pass_i: int in 2:
		var o := PackedInt32Array()
		var depth: int = 0
		var more: bool = true
		while more:
			more = false
			var src: Array = Array(area)
			if pass_i == 1:
				src.reverse()
			for c: int in src:
				if (ops[c] as Array).size() > depth:
					o.append(c)
					more = true
			depth += 1
		orders.append(o)
		names.append("one operation per sweep, " + ("ring-out" if pass_i == 0 else "ring-in"))
	for s: int in 18:
		var o: PackedInt32Array = plain.duplicate()
		var r2 := RandomNumberGenerator.new()
		r2.seed = 2250 + s
		for i: int in range(o.size() - 1, 0, -1):
			var j: int = r2.randi_range(0, i)
			var tmp: int = o[i]
			o[i] = o[j]
			o[j] = tmp
		orders.append(o)
		names.append("random %d" % s)
	var first: Dictionary = {}
	var differ: int = 0
	var stale: int = 0
	var reload_differ: int = 0
	var mid_stale: int = 0
	var t0: int = Time.get_ticks_msec()
	for oi: int in orders.size():
		var globe := StubGlobe.new()
		add_child(globe)
		globe.grid = grid
		var cells := SphereCells.new(grid.cell_count())
		cells.state = start_state.duplicate()
		cells.junk.fill(1.0)
		cells.refresh_all()
		globe.cells = cells
		var sm := SiteManager.new()
		globe.add_child(sm)
		sm.set_process(false)
		var sites: Array[Dictionary] = []
		for h: int in hubs:
			sites.append({"cell": h})
		sm.setup(globe, "ochre", sites)
		for i: int in hubs.size():
			sm.built[i] = 1
		var changed: Array[int] = [0]
		cells.cell_changed.connect(func(_c: int) -> void: changed[0] += 1)
		var at: Dictionary = {}
		var order: PackedInt32Array = orders[oi]
		var step: int = 0
		for c: int in order:
			var k: int = int(at.get(c, 0))
			at[c] = k + 1
			var op: Array = (ops[c] as Array)[k]
			match str(op[0]):
				"junk":
					cells.set_junk(c, float(op[1]))
				"state":
					cells.set_state(c, int(op[1]))
				"level":
					cells.set_level(c, int(op[1]))
				"flag":
					cells.set_flag(c, int(op[1]), bool(op[2]))
			step += 1
			if step % 4001 == 0 and cells.world_counts != _c225_recount(cells):
				mid_stale += 1
			if step % 2503 == 0:
				sm.planet_counts()  # the HUD reads mid-stream; it must not cache a stale answer
		var regs: Array = []
		for i: int in hubs.size():
			regs.append(sm.region_counts(i))
		var res: Dictionary = {
			"world": cells.world_counts, "planet": sm.planet_counts(), "regions": str(regs),
			"state": cells.state.to_byte_array() if false else hash(cells.state), "junk": hash(cells.junk), "flags": hash(cells.flags),
			"changed": changed[0], "fraction": snappedf(cells.clean_fraction(), 1e-9)}
		if cells.world_counts != _c225_recount(cells):
			stale += 1
		var loaded := SphereCells.new(grid.cell_count())
		if not loaded.apply_dict(cells.to_dict()) or loaded.world_counts != cells.world_counts:
			reload_differ += 1
		if oi == 0:
			first = res
			print("[c225] order 0 (%s): world_counts %s, planet_counts %s, region counts %s, cell_changed %d, operations %d on %d cells" % [
				names[0], str(res["world"]), str(res["planet"]), res["regions"], changed[0], total_ops, area.size()])
		elif res != first:
			differ += 1
			var keys: Array[String] = []
			for k: String in res:
				if res[k] != first[k]:
					keys.append("%s %s vs %s" % [k, str(res[k]), str(first[k])])
			print("[c225] order %d (%s) DIFFERS: %s" % [oi, names[oi], "; ".join(keys)])
		globe.queue_free()
		await get_tree().process_frame
	print("[c225] orders %d (%s ...): end results differing from order 0: %d; world_counts != recount at the end %d, mid-stream %d; save round trip changed world_counts %d; %d ms" % [
		orders.size(), ", ".join(names.slice(0, 6)), differ, stale, mid_stale, reload_differ, Time.get_ticks_msec() - t0])
	assert_eq(differ, 0, "end counts and cell arrays are the same in every stream order")
	assert_eq(stale, 0, "the incremental world_counts equals a recount")
	assert_eq(mid_stale, 0, "the incremental world_counts equals a recount mid-stream")
	assert_eq(reload_differ, 0, "a save round trip keeps world_counts")
