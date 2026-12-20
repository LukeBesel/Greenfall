extends RefCounted
## C221-C225 (docs/claude2/C221.md): one small topology harness over the production SphereGrid.
## Everything here is an independent oracle (plain BFS, plain great-circle metres): it never calls the
## function under test to produce the expected value.

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const RING_M: float = 17.35  # SphereCrew.region_m's metres per ring


static func grid_of(pid: String) -> SphereGrid:
	return SphereGrid.for_freq(int(GlobeSpec.of(pid)["frequency"]), GlobeSpec.HEX_M)


static func pentagons(grid: SphereGrid) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in grid.cell_count():
		if grid.nbr_count[c] == 5:
			out.append(c)
	return out


## The 30 icosahedron edges as pairs of pentagon cells (edge angle 63.43 deg).
static func ico_edges(grid: SphereGrid, pents: PackedInt32Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in pents.size():
		for j: int in range(i + 1, pents.size()):
			if grid.centers[pents[i]].angle_to(grid.centers[pents[j]]) < 1.2:
				out.append(Vector2i(pents[i], pents[j]))
	return out


## Is unit direction d on the face seam a-b (the great arc between two adjacent pentagons)?
static func on_seam(d: Vector3, a: Vector3, b: Vector3, eps: float = 1e-5) -> bool:
	var n: Vector3 = a.cross(b).normalized()
	if absf(d.dot(n)) > eps:
		return false
	return a.cross(d).dot(n) >= -eps and d.cross(b).dot(n) >= -eps


## Rings (BFS steps) from a cell to its nearest face seam, and to its nearest pentagon.
## Returns [seam_rings, pent_rings, pent_cell]; searches at most `cap` rings (-1 when farther).
static func seam_distance(grid: SphereGrid, cell: int, edges: Array[Vector2i], cap: int = 64) -> Array:
	var seam: int = -1
	var pent: int = -1
	var pent_cell: int = -1
	var seen: Dictionary = {cell: true}
	var front := PackedInt32Array([cell])
	var near: Array[Vector2i] = []
	var d0: Vector3 = grid.centers[cell]
	for e: Vector2i in edges:  # only the seams of the faces round this cell can be nearest
		var mid: Vector3 = (grid.centers[e.x] + grid.centers[e.y]).normalized()
		if mid.angle_to(d0) < 1.25:
			near.append(e)
	for r: int in cap + 1:
		var nxt := PackedInt32Array()
		for c: int in front:
			if pent < 0 and grid.nbr_count[c] == 5:
				pent = r
				pent_cell = c
			if seam < 0:
				for e: Vector2i in near:
					if on_seam(grid.centers[c], grid.centers[e.x], grid.centers[e.y]):
						seam = r
						break
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if not seen.has(j):
					seen[j] = true
					nxt.append(j)
		if seam >= 0 and pent >= 0:
			break
		front = nxt
	return [seam, pent, pent_cell]


## Plain BFS: cell -> ring, out to `rings`.
static func bfs(grid: SphereGrid, src: int, rings: int) -> Dictionary:
	var dist: Dictionary = {src: 0}
	var front := PackedInt32Array([src])
	for r: int in range(1, rings + 1):
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if not dist.has(j):
					dist[j] = r
					nxt.append(j)
		front = nxt
	return dist


## Full-grid BFS as a packed array (-1 = not reached). `blocked` (cell -> true) cells are walls.
static func bfs_all(grid: SphereGrid, src: int, blocked: Dictionary = {}) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(grid.cell_count())
	dist.fill(-1)
	dist[src] = 0
	var front := PackedInt32Array([src])
	var r: int = 0
	while not front.is_empty():
		r += 1
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if dist[j] < 0 and not blocked.has(j):
					dist[j] = r
					nxt.append(j)
		front = nxt
	return dist


## The cells a crew's search can enter for a hub: the flood SphereCrew._free_target runs from the
## hub, which only steps onto cells nearer than `lim` metres (great circle) to the hub.
static func disc_flood(grid: SphereGrid, hub: int, lim: float) -> Dictionary:
	var seen: Dictionary = {hub: true}
	var front := PackedInt32Array([hub])
	var hd: Vector3 = grid.centers[hub]
	var cos_lim: float = cos(lim / grid.radius_m)
	while not front.is_empty():
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if not seen.has(j) and grid.centers[j].dot(hd) > cos_lim:
					seen[j] = true
					nxt.append(j)
		front = nxt
	return seen


## Ring-ball (counted or catch-up region) against the metric disc (live crew range) for one hub.
## {ball, disc, ball_only: cells, disc_only: cells}
static func ball_vs_disc(grid: SphereGrid, hub: int, rings: int, lim: float) -> Dictionary:
	var ball: Dictionary = bfs(grid, hub, rings)
	var disc: Dictionary = disc_flood(grid, hub, lim)
	var ball_only := PackedInt32Array()
	var disc_only := PackedInt32Array()
	for c: int in ball:
		if not disc.has(c):
			ball_only.append(c)
	for c: int in disc:
		if not ball.has(c):
			disc_only.append(c)
	return {"ball": ball.size(), "disc": disc.size(), "ball_only": ball_only, "disc_only": disc_only}


static func flat_ball(rings: int) -> int:
	return 1 + 3 * rings * (rings + 1)


static func median(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s: Array = v.duplicate()
	s.sort()
	return float(s[s.size() / 2])


static func pctl(v: Array, p: float) -> float:
	if v.is_empty():
		return 0.0
	var s: Array = v.duplicate()
	s.sort()
	return float(s[mini(s.size() - 1, int(ceil(p * s.size())) - 1)])


## A SphereCrew over a bare grid (the fixture tests/test_crew_ride.gd uses): production search code,
## flat ground, no visuals. The caller frees it.
static func bare_crew(grid: SphereGrid, cells: SphereCells, hubs: PackedInt32Array, planet_id: String) -> SphereCrew:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface), null, planet_id)
	crew.hub_cell = hubs[0]
	crew.depot_cell = hubs[0]
	crew.hubs = hubs
	return crew


## Independent metric shortest paths (Dijkstra over neighbour great-circle angles, 64-bit) from
## src, limited to cells within `rings` BFS rings. cell -> angle (radians).
static func dijkstra(grid: SphereGrid, src: int, rings: int) -> Dictionary:
	var allowed: Dictionary = bfs(grid, src, rings)
	var dist: Dictionary = {src: 0.0}
	var done: Dictionary = {}
	var hf: Array[float] = [0.0]
	var hc: Array[int] = [src]
	while not hc.is_empty():
		# pop min (binary heap)
		var top_f: float = hf[0]
		var top_c: int = hc[0]
		var last_f: float = hf.pop_back()
		var last_c: int = hc.pop_back()
		if not hc.is_empty():
			var i: int = 0
			var n: int = hc.size()
			while true:
				var l: int = 2 * i + 1
				if l >= n:
					break
				var m: int = l + 1 if l + 1 < n and hf[l + 1] < hf[l] else l
				if hf[m] >= last_f:
					break
				hf[i] = hf[m]
				hc[i] = hc[m]
				i = m
			hf[i] = last_f
			hc[i] = last_c
		if done.has(top_c):
			continue
		done[top_c] = true
		var cd: Vector3 = grid.centers[top_c]
		for k: int in grid.nbr_count[top_c]:
			var j: int = grid.nbr[top_c * SphereGrid.MAX_N + k]
			if done.has(j) or not allowed.has(j):
				continue
			var nd: float = top_f + angle64(cd, grid.centers[j])
			if not dist.has(j) or nd < float(dist[j]):
				dist[j] = nd
				var i2: int = hc.size()
				hf.append(nd)
				hc.append(j)
				while i2 > 0:
					@warning_ignore("integer_division")
					var p: int = (i2 - 1) / 2
					if hf[p] <= nd:
						break
					hf[i2] = hf[p]
					hc[i2] = hc[p]
					i2 = p
				hf[i2] = nd
				hc[i2] = j
	return dist


## Angle between two unit vectors in 64-bit (Vector3.angle_to works in 32-bit floats).
static func angle64(a: Vector3, b: Vector3) -> float:
	var ax: float = a.x
	var ay: float = a.y
	var az: float = a.z
	var bx: float = b.x
	var by: float = b.y
	var bz: float = b.z
	var cx: float = ay * bz - az * by
	var cy: float = az * bx - ax * bz
	var cz: float = ax * by - ay * bx
	return atan2(sqrt(cx * cx + cy * cy + cz * cz), ax * bx + ay * by + az * bz)


## Connected components of the cells in `set_` (cell -> anything) over the neighbour graph.
static func components(grid: SphereGrid, set_: Dictionary) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var seen: Dictionary = {}
	for s: int in set_:
		if seen.has(s):
			continue
		seen[s] = true
		var comp := PackedInt32Array([s])
		var i: int = 0
		while i < comp.size():
			var c: int = comp[i]
			i += 1
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if set_.has(j) and not seen.has(j):
					seen[j] = true
					comp.append(j)
		out.append(comp)
	return out


## The reference cells of a grid: 12 pentagons, 30 seam midpoints, 20 face centres.
static func reference_cells(grid: SphereGrid) -> PackedInt32Array:
	var pents: PackedInt32Array = pentagons(grid)
	var out: PackedInt32Array = pents.duplicate()
	for e: Vector2i in ico_edges(grid, pents):
		out.append(grid.cell_at((grid.centers[e.x] + grid.centers[e.y]).normalized()))
	for i: int in 12:
		for j: int in range(i + 1, 12):
			for k: int in range(j + 1, 12):
				var a: Vector3 = grid.centers[pents[i]]
				var b: Vector3 = grid.centers[pents[j]]
				var c: Vector3 = grid.centers[pents[k]]
				if a.angle_to(b) < 1.2 and b.angle_to(c) < 1.2 and a.angle_to(c) < 1.2:
					out.append(grid.cell_at((a + b + c).normalized()))
	return out
