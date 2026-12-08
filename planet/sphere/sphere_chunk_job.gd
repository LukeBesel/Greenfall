class_name SphereChunkJob
extends RefCounted
## [sgrid] Builds one ground chunk's arrays (mesh, collision faces, hex outlines) off the main
## thread. Reads only immutable data: the grid, the terrain (sites are copy-on-write) and a
## copy-on-write reference to the per-cell state array taken when the job was made.
##
## LOD 0: each hex is a 24-triangle fan (centre, spoke mids, corners, edge mids); every vertex
##        carries its noise-warped owner cell in UV2.x, so ground borders wander instead of
##        tracing hex edges. Corners and edge mids are shared between hexes (computed once).
## LOD 1: each hex is a 12-triangle fan (centre, corners, edge mids), owner = the hex. Same
##        border vertices as LOD 0, so neighbouring chunks of LOD 0 and 1 meet without cracks.
## LOD 2: each hex is a 6-triangle fan (centre, corners); far ground only (the edge-mid cracks
##        against LOD 1 are millimetres and the far shell lies under them anyway).

const WATER: int = 5
const SHORE_B_M: float = SphereWater.SHORE_B_M  # [water] metres to land past which the lake surface counts it all deep

var chunk: int
var lod: int
var stamp: int
var want_collision: bool
var want_outlines: bool
var grid: SphereGrid
var terrain: SphereTerrain
var state: PackedByteArray
var warp: Array  # 3 FastNoiseLite (x, y, z warp), or empty for no warp
var warp_amount: float = 0.55  # of a hex circumradius
# Results
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var uv2 := PackedVector2Array()
var indices := PackedInt32Array()
var faces := PackedVector3Array()   # collision triangles (when want_collision)
var lines := PackedVector3Array()   # outline segments (when want_outlines)
var build_us: int = 0
var done: bool = false
var _cell_ang: float = 0.0
# [water] The far water's depth and body (sphere_ground.gdshader), as the near lake surface has them.
var _water: bool = false  # water in or next to this chunk
var _inr: float = 0.0  # hex inradius, m (SphereWater._inradius)
var _land_lab: Dictionary = {}  # water cell -> nearest land cell by centre (none past the reach)
var _cell_w: Dictionary = {}  # cell -> _cell_water(cell)
var _sea_c: Dictionary = {}  # water cell -> 0 lake .. 1 ocean
static var _sea_mx := Mutex.new()
static var _sea_map := PackedFloat32Array()  # cell -> SphereWater._sea_of, -1 not filled yet (shared by all jobs)
static var _sea_for: int = 0  # instance id of the terrain the map belongs to


func run() -> void:
	var t0: int = Time.get_ticks_usec()
	var R: float = terrain.R
	var c0: int = mini(12, grid.cell_count() - 1)
	_cell_ang = grid.centers[c0].angle_to(grid.tri_center[grid.cell_tri[c0 * SphereGrid.MAX_N]])
	var corner_v: Dictionary = {}  # triangle id -> vertex
	var edge_v: Dictionary = {}    # (min cell << 32 | max cell) -> vertex
	var cells: PackedInt32Array = grid.cells_in_chunk(chunk)
	var full: bool = lod == 0
	_water = _prep_water(cells)
	for cell: int in cells:
		var k: int = grid.nbr_count[cell]
		var b6: int = cell * SphereGrid.MAX_N
		var ctr: Vector3 = grid.centers[cell]
		var vc: int = _vertex(ctr, cell, full)
		var cv := PackedInt32Array()
		cv.resize(k)
		var ev := PackedInt32Array()
		ev.resize(k)
		var cdir := PackedVector3Array()
		cdir.resize(k)
		for i: int in k:
			var t: int = grid.cell_tri[b6 + i]
			cdir[i] = grid.tri_center[t]
			var v: Variant = corner_v.get(t)
			if v == null:
				v = _vertex(cdir[i], cell, full)
				corner_v[t] = v
			cv[i] = v
		if lod == 2:
			for i: int in k:
				indices.append_array(PackedInt32Array([vc, cv[(i + 1) % k], cv[i]]))
			continue
		for i: int in k:
			var j: int = (i + 1) % k
			var nb: int = grid.nbr[b6 + j]  # the edge corner i -> corner i+1 is shared with neighbour i+1
			var key: int = (mini(cell, nb) << 32) | maxi(cell, nb)
			var v: Variant = edge_v.get(key)
			if v == null:
				v = _vertex((cdir[i] + cdir[j]).normalized(), cell, full)
				edge_v[key] = v
			ev[i] = v
			if want_outlines and (cell < nb or grid.cell_chunk[nb] != chunk):
				var up: Vector3 = ctr * 0.14
				lines.append(verts[cv[i]] + up)
				lines.append(verts[ev[i]] + up)
				lines.append(verts[ev[i]] + up)
				lines.append(verts[cv[j]] + up)
		if full:
			var sv := PackedInt32Array()
			sv.resize(k)
			for i: int in k:
				sv[i] = _vertex((ctr + cdir[i]).normalized(), cell, true)
			for i: int in k:
				var j: int = (i + 1) % k
				var s0: int = sv[i]
				var s1: int = sv[j]
				var e: int = ev[i]
				# Clockwise from outside (Godot front faces); corners run counter-clockwise.
				indices.append_array(PackedInt32Array([vc, s1, s0, s0, e, cv[i], s0, s1, e, s1, cv[j], e]))
		else:
			for i: int in k:
				var j: int = (i + 1) % k
				indices.append_array(PackedInt32Array([vc, ev[i], cv[i], vc, cv[j], ev[i]]))
	if want_collision:
		faces.resize(indices.size())
		for i: int in indices.size():
			faces[i] = verts[indices[i]]
	build_us = Time.get_ticks_usec() - t0
	done = true


func _vertex(d: Vector3, hint: int, full: bool) -> int:
	var own: int = hint
	if full and not warp.is_empty():
		var p: Vector3 = d * terrain.R
		var w := Vector3((warp[0] as FastNoiseLite).get_noise_3dv(p), (warp[1] as FastNoiseLite).get_noise_3dv(p), (warp[2] as FastNoiseLite).get_noise_3dv(p))
		own = grid.walk((d + w * (_cell_ang * warp_amount)).normalized(), hint)
	var R: float = terrain.R
	var h: float = terrain.height(d)
	# [v1world] Shorelines: the lake bed is a smooth bank, not a step on the warped cell border. Wetness
	# blends the water state of the nearest cell and its neighbours by distance (unwarped, so it is the
	# same for every chunk and LOD), with a little noise so the shore wanders. The bank meets the lake
	# surface (SphereWater, 0.25 m below the land) inside the water cell; at the hex edge the ground is
	# back at land height, so the surface's own edge always hides under the bank (no z-fight, no wall).
	var c0: int = own if not full else grid.walk(d, hint)
	var wetf: float = _wetness(d, c0)
	var off: float = -terrain.water_drop * smoothstep(0.55, 0.85, wetf)
	h += off
	var p0: Vector3 = d * (R + h)
	# Normal from the height field (forward differences, 1.5 m), water stays flat.
	var f: Basis = SphereGrid.frame(d)
	var e: float = 1.5 / R
	var dx: Vector3 = (d + f.x * e).normalized()
	var dz: Vector3 = (d + f.z * e).normalized()
	var px: Vector3 = dx * (R + terrain.height(dx) + off)
	var pz: Vector3 = dz * (R + terrain.height(dz) + off)
	var nrm: Vector3 = (pz - p0).cross(px - p0).normalized()
	if nrm.dot(d) < 0.0:
		nrm = -nrm
	verts.append(p0)
	normals.append(nrm)
	# [v1world] y: wetness (sphere_ground.gdshader's water tint). [water] With the metres to land and the
	# sea packed in, for the far water's depth and body: wetness (0..1 in 1/1000 steps) + 1024 x the
	# metres to land (0..SHORE_B_M in 255 steps, as the lake surface's 8-bit COLOR.b) + 262144 x the
	# sea (x 15). Whole numbers under 2^22, exact in a float; the shader unpacks them per vertex.
	var y: int = roundi(clampf(wetf, 0.0, 1.0) * 1000.0)
	if _water and wetf > 0.0:
		var cw: Variant = _cell_w.get(c0)
		if cw == null:
			cw = _cell_water(c0)
		# Metres to land as SphereWater._shore_col measures them: the nearest land cell's centre
		# distance less the hex inradius, SHORE_B_M when no land centre is that near. c0 is the cell
		# nearest d (on LOD 1/2 its own hex, as near a corner as the others; its candidates hold theirs).
		var lm: float = SHORE_B_M
		if state[c0] != WATER:
			lm = maxf(0.0, d.angle_to(grid.centers[c0]) * R - _inr)  # the nearest cell is the nearest land
		else:
			var best: int = -1
			var bd: float = -2.0
			for o: int in (cw[0] as PackedInt32Array):
				var dd: float = d.dot(grid.centers[o])
				if dd > bd:
					bd = dd
					best = o
			if best >= 0:
				var m: float = d.angle_to(grid.centers[best]) * R
				if m <= SHORE_B_M:
					lm = maxf(0.0, m - _inr)
		y += 1024 * (clampi(roundi(lm / SHORE_B_M * 255.0), 0, 255) + 256 * clampi(roundi(float(cw[1]) * 15.0), 0, 15))
	uv2.append(Vector2(float(own), float(y)))
	return verts.size() - 1


## [water] Per cell, once: [the land cells that can be nearest to a point in it, its sea value]
## (a land cell: no candidates, the sea of the water beside it).
func _cell_water(c: int) -> Array:
	var out: Array = [PackedInt32Array(), 0.0]
	var b: int = c * SphereGrid.MAX_N
	if state[c] == WATER:
		out = [_candidates(c), float(_sea_c.get(c, 0.0))]
	else:
		var s: float = 0.0
		for k: int in grid.nbr_count[c]:
			s = maxf(s, float(_sea_c.get(grid.nbr[b + k], 0.0)))
		out[1] = s
	_cell_w[c] = out
	return out


## The nearest land cells of a water cell and of its neighbours (its land neighbours are their
## own), and the coast cells beside those: the nearest land to any point of the cell is among them
## (a corner can be nearer another stretch of a straight coast than the centres are).
func _candidates(c: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b: int = c * SphereGrid.MAX_N
	for k: int in grid.nbr_count[c] + 1:
		var o: int = c if k == 0 else grid.nbr[b + k - 1]
		var l: int = o if state[o] != WATER else int(_land_lab.get(o, -1))
		if l >= 0 and not out.has(l):
			out.append(l)
	var n0: int = out.size()
	for i: int in n0:
		var bl: int = out[i] * SphereGrid.MAX_N
		for k: int in grid.nbr_count[out[i]]:
			var o2: int = grid.nbr[bl + k]
			if state[o2] != WATER and _land_lab.has(o2) and not out.has(o2):
				out.append(o2)  # a coast cell (it seeded the labels)
	return out


## [water] Before the vertices: for the water cells in and next to the chunk, the nearest land cell
## (labels spread out from the coast cells through the water, each cell keeping the nearest land
## centre a neighbour knows: one pass over the chunk and a margin, not a search per vertex) and the
## body's sea value. False when the chunk has no water near it (then every vertex is land).
func _prep_water(cells: PackedInt32Array) -> bool:
	if state.size() < grid.cell_count():
		return false
	var any: bool = false
	for c: int in cells:
		var b: int = c * SphereGrid.MAX_N
		if state[c] == WATER:
			any = true
			break
		for k: int in grid.nbr_count[c]:
			if state[grid.nbr[b + k]] == WATER:
				any = true
				break
		if any:
			break
	if not any:
		return false
	var R: float = terrain.R
	var c1: int = mini(1000, grid.cell_count() - 1)  # as SphereWater._inradius: not one of the 12 pentagons
	var m0: Vector3 = (grid.tri_center[grid.cell_tri[c1 * SphereGrid.MAX_N]].normalized() + grid.tri_center[grid.cell_tri[c1 * SphereGrid.MAX_N + 1]].normalized()) * 0.5
	_inr = m0.normalized().angle_to(grid.centers[c1]) * R
	# Region: the chunk, the ring of cells a vertex's nearest cell can be in, its neighbours, and
	# every cell whose centre can be the nearest land to them within the reach.
	var spacing: float = _inr * 2.0
	var lim_m: float = SHORE_B_M + _cell_ang * R * 2.0
	var rings: int = 2 + ceili(lim_m / (spacing * 0.86))
	var ring: Dictionary = {}
	var order := PackedInt32Array()
	for c: int in cells:
		ring[c] = 0
		order.append(c)
	var a: int = 0
	for r: int in range(1, rings + 1):
		var e: int = order.size()
		for i: int in range(a, e):
			var c: int = order[i]
			var b: int = c * SphereGrid.MAX_N
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[b + k]
				if not ring.has(j):
					ring[j] = r
					order.append(j)
		a = e
	# Labels from the coast: land cells with a water neighbour seed; a water cell takes a label
	# from a neighbour when that land centre is nearer than the one it has.
	var lim: float = cos(lim_m / R)
	var bestd: Dictionary = {}
	var q := PackedInt32Array()
	var lab: Dictionary = {}
	for c: int in order:
		if state[c] == WATER:
			continue
		var b: int = c * SphereGrid.MAX_N
		for k: int in grid.nbr_count[c]:
			if state[grid.nbr[b + k]] == WATER:
				lab[c] = c
				q.append(c)
				break
	var i2: int = 0
	while i2 < q.size():
		var u: int = q[i2]
		i2 += 1
		var lu: int = lab[u]
		var cl: Vector3 = grid.centers[lu]
		var b: int = u * SphereGrid.MAX_N
		for k: int in grid.nbr_count[u]:
			var v: int = grid.nbr[b + k]
			if state[v] != WATER or not ring.has(v):
				continue
			var dv: float = grid.centers[v].dot(cl)
			if dv < lim or dv <= float(bestd.get(v, -2.0)):
				continue
			bestd[v] = dv
			lab[v] = lu
			q.append(v)
	_land_lab = lab
	# The sea: one capped fill per body (SphereWater._sea_of), shared by every job of this planet.
	_sea_mx.lock()
	var tid: int = terrain.get_instance_id()
	if _sea_for != tid or _sea_map.size() != state.size():
		_sea_map = PackedFloat32Array()
		_sea_map.resize(state.size())
		_sea_map.fill(-1.0)
		_sea_for = tid
	var known: PackedFloat32Array = _sea_map  # a copy-on-write reference: read it unlocked
	_sea_mx.unlock()
	var found: Dictionary = {}
	for c: int in order:
		if int(ring[c]) > 2:
			break  # order runs ring by ring
		if state[c] != WATER:
			continue
		if known[c] >= 0.0:
			_sea_c[c] = known[c]
			continue
		if found.has(c):
			_sea_c[c] = found[c]
			continue
		var body: PackedInt32Array = _water_body(c, SphereWater.SEA_CELLS)
		var v: float = smoothstep(float(SphereWater.LAKE_CELLS), float(SphereWater.SEA_CELLS), float(body.size()))
		for o: int in body:
			found[o] = v
		_sea_c[c] = v
	if not found.is_empty():
		_sea_mx.lock()
		if _sea_for == tid:
			for o: int in found:
				_sea_map[o] = found[o]
		_sea_mx.unlock()
	return true


## SphereWater.water_body on this job's state snapshot (the same fill, so the same size).
func _water_body(c: int, cap: int) -> PackedInt32Array:
	var out := PackedInt32Array([c])
	var seen := PackedByteArray()
	seen.resize(state.size())
	seen.fill(0)
	seen[c] = 1
	var i: int = 0
	while i < out.size() and out.size() < cap:
		var a: int = out[i]
		for k: int in grid.nbr_count[a]:
			var o: int = grid.nbr[a * SphereGrid.MAX_N + k]
			if seen[o] == 0 and state[o] == WATER:
				seen[o] = 1
				out.append(o)
		i += 1
	return out


## [v1world] 0 (land) .. 1 (open water): water cells near d, weighted by distance from their centres.
func _wetness(d: Vector3, c0: int) -> float:
	if state.size() <= c0:
		return 0.0
	var span: float = _cell_ang * 1.75  # about one centre-to-centre spacing
	var ws: float = 0.0
	var wet: float = 0.0
	var any: bool = state[c0] == WATER
	var nb: PackedInt32Array = grid.neighbors(c0)
	if not any:
		for o: int in nb:
			if state.size() > o and state[o] == WATER:
				any = true
				break
	if not any:
		return 0.0
	for k: int in nb.size() + 1:
		var c: int = c0 if k == 0 else nb[k - 1]
		var w: float = maxf(0.0, 1.0 - d.angle_to(grid.centers[c]) / span)
		w *= w
		ws += w
		if state.size() > c and state[c] == WATER:
			wet += w
	var f: float = wet / maxf(ws, 0.000001)
	if not warp.is_empty() and f > 0.0 and f < 1.0:
		f += (warp[0] as FastNoiseLite).get_noise_3dv(d * terrain.R * 1.4) * 0.22
	return clampf(f, 0.0, 1.0)
