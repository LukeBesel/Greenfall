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
