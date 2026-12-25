class_name OchreHinter
extends Node3D
## [ochre-land] The desert between Ochre's eight bases: what the miners left along the way.
## Ochre's own version of Verdance's Hinterland (planet/sites/hinterland.gd); OrbitSites builds it
## when the planet's data names it (data/planets.json ochre `hinter_script`) and gives it the same
## setup arguments and junk hooks.
##   haul roads   graded tracks between neighbouring bases (the shortest set that joins all eight,
##                plus a few short cuts), routed round the lakes over the hex grid, sharing a
##                trunk where two run the same way. Tyre ruts, a marker post every 40 m, a culvert
##                in each dip, a sign where the road meets a base's pad.
##   stops        every 150-300 m of road something stands beside it: a camp (two or three tin
##                shacks, a machine shed, the water tank, a windbreak), a machine half under the
##                sand (a dozer blade, an ore cart, a pipe stack, a haul tyre), a drill site, a
##                run of ore conveyor, stores, now and then a curiosity.
##   power lines  pylons march from Mirror Field and Bench Cut to the home depot; one in eight
##                has come down and its lines hang.
##   open desert  cairns, survey lines of stakes, a tripod, a lone wreck of a machine.
##   the rest     what stands tall and what lies by the road: rock spires, arches, headframes,
##                draglines, ore bins, scrub and fallen stone (OchreHinterWide);
##                cacti that flower on clean ground (OchreHinterCacti, planned last of all).
##   the air      sand that runs over the roads in wind (OchreLandAir), the furrow Lumi leaves for
##                a moment (OchreLandMarks), the cactus flowers (OchreLandBlooms).
## Everything is decided once, at setup, from the planet seed (the same world every load,
## nothing saved): a few thousand things filed by hex. Drawing: one MultiMesh per kind and look
## over the ring round Lumi (each kind to its own distance, OchreHinterProps.KINDS), refilled when
## he has moved REBUILD_M; road strips are fitted to the ground mesh a few a frame and kept.
## Colliders only within COLLIDE_M. Every solid footprint goes into the junk keep-out at setup and
## the road's lane is kept clear (soft), so no junk lies inside a shack and none can be cut off.
## Ruined and tidy: each thing has two looks (OchreHinterProps). It shows the tidy one, standing
## straight and dug out, once its own hex and all but one of the hexes round it are clean; a
## fallen pylon stands again and its lines are strung.
## Dev: --ochre-land-report[=s], --ochre-land-goto=camp|road|machine|pylon|<kind>[,back_m[,side_m]],
## --ochre-land-tidy (everything shown tidy), --ochre-land-walk (tools/ochre_hinter_walk.gd).

const VIEW_M: float = 820.0
const COLLIDE_M: float = 70.0
const REBUILD_M: float = 40.0
const LATE_KEEP_M: float = 110.0
const HOME_PAD_M: float = 146.0   # OrbitPlanet.START_SITE_M + a margin: roads and props stop here
const HUB_PAD_M: float = 88.0     # OrbitPlanet.HUB_SITE_M + a margin
const PROP_CLEAR_M: float = 34.0  # props keep this much further off a pad than the road's end
const ROAD_W: float = 5.6
const DRAW_W: float = 7.0         # as drawn: the last bit on each side thins out into the sand
const VERGE_M: float = 1.0                       # beside a road, bare of trees and planting
const SEG_M: float = 4.0
const MIN_GAP_M: float = 2.6
const WATER: int = 5
const BUDGET_US: int = 2500
const WRECK_CLEAR_M: float = 0.6   # a big junk wreck keeps this far off a solid thing
const FAR_KEY: int = 4096         # added to a mesh key (kind * 2 + tidy) for the kind's far mesh
const LOW_NO_SHADOW: Array[String] = ["cactus_pear", "tripod"]  # on Low: too slight for a pass of their own

signal rebuilt
signal keep_out_late(cells: PackedInt32Array)

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var keep_out: YardKeepOut
var hub_dirs: Array[Vector3] = []
var seed_value: int = 4471
var focus: Node3D
var stats: Dictionary = {}
var all_tidy: bool = false

var _kinds: PackedStringArray = []
var _kind_i: Dictionary = {}
# Items (parallel arrays): what stands where.
var _kr := PackedInt32Array()      # kind while ruined (-1: nothing)
var _kt := PackedInt32Array()      # kind once tidy
var _xr: Array[Transform3D] = []
var _xt: Array[Transform3D] = []
var _cell := PackedInt32Array()
var _dep_a := PackedInt32Array()   # a wire is tidy when both its pylons are
var _dep_b := PackedInt32Array()
var _tidy := PackedByteArray()
var _by_chunk: Dictionary = {}     # grid chunk -> PackedInt32Array of item ids
var _solid_by_cell: Dictionary = {}
# Roads.
var roads: Array = []              # [PackedVector3Array of unit directions SEG_M apart]
var road_ends: Array = []          # the two bases each of `roads` was laid between: Vector2i
var _seg_a := PackedVector3Array()
var _seg_b := PackedVector3Array()
var _seg_at := PackedFloat32Array()  # metres along its road
var _seg_cell := PackedInt32Array()
var _seg_xf: Dictionary = {}       # segment -> Transform3D (fitted to the ground mesh on first sight)
var _segs_by_chunk: Dictionary = {}
var _pts_by_cell: Dictionary = {}  # cell -> PackedVector3Array of road centre points (unit)
var _track_cells: Dictionary = {}
var _road_cells: Dictionary = {}
var _groups: Array = []            # [what, Vector3 dir, Vector3 toward-the-road] for the dev hooks and the walk check

var _mm: Dictionary = {}           # kind * 2 + tidy -> MultiMeshInstance3D
var _road_mm: MultiMeshInstance3D
var _body: StaticBody3D
var _body_pos := Vector3.INF
var _last_pos := Vector3.INF
var _last_eye := Vector3.INF      # where the camera was at the last fill (it decides near or far meshes)
var _chunks := PackedInt32Array()
var _want_segs := PackedInt32Array()
var _want_at: int = 0
var _phase: int = 0                # 0 idle, 1 fitting road strips, 2 making meshes, 3 filling
var _lists: Dictionary = {}
var _need: PackedInt32Array = []
var _warm: PackedStringArray = []
var _late_done: bool = false
var _thread: Thread                # the plan is pure data: made on a thread while the world loads
var _planned: bool = false
var _reg_cells: Array = []
var _reg_at: int = 0
var _registered: bool = false
var _power_from: Array[int] = []
var _report: bool = false
var _hidden: bool = false  # dev: planned but not there (no junk keep-out, nothing drawn, no colliders)
var _budget: int = BUDGET_US  # per frame; a dev render (a frame every few seconds) takes it all at once
var _poll: float = 0.0
var _cost := FastNoiseLite.new()
var _field: SphereField            # the junk field, for _wreck_clear
var _wreck_discs: Array = []       # our discs in its pile_clear just now
var _lod2 := PackedFloat32Array()  # per kind: its far-mesh distance, squared
var _see2 := PackedFloat32Array()  # per kind: how far it is drawn, squared
var _still := PackedByteArray()    # per kind: 1 when it looks the same ruined and tidy (rock)


## The junk keep-out of a planet with no start-yard one: only this land's footprints. Whoever
## asks about ground past the pads (junk being laid, an outpost looking for a site, the reach
## check) gets the finished plan: the question waits for the planning thread.
class LandKeepOut:
	extends YardKeepOut
	var land: OchreHinter

	func blocks(dir: Vector3) -> bool:
		land.need_plan(dir)
		return super(dir)

	func in_building(dir: Vector3) -> bool:
		land.need_plan(dir)
		return super(dir)


# --- Setup: the whole plan ---------------------------------------------------------------------

func setup(p_grid: SphereGrid, p_terrain: SphereTerrain, p_cells: SphereCells, p_hubs: Array[Vector3], p_seed: int, p_keep_out: YardKeepOut) -> void:
	grid = p_grid
	terrain = p_terrain
	cells = p_cells
	hub_dirs = p_hubs
	seed_value = p_seed
	keep_out = p_keep_out
	if keep_out == null:  # a prefab planet has no start-yard keep-out: this one holds only our footprints
		var own := LandKeepOut.new()
		own.land = self
		own.radius = terrain.R
		keep_out = own
	all_tidy = DevHooks.has("ochre-land-tidy")
	_report = DevHooks.has("ochre-land-report")
	_cost.seed = seed_value + 4409
	_cost.frequency = 1.0 / 260.0
	_cost.noise_type = FastNoiseLite.TYPE_SIMPLEX
	for k: String in OchreHinterProps.KINDS:
		_kind_i[k] = _kinds.size()
		_kinds.append(k)
	for k2: String in ["wire", "wire_down"]:
		_kind_i[k2] = _kinds.size()
		_kinds.append(k2)
	var entries: Array = PlanetCfg.value("ochre", "hubs", []) if PlanetCfg.has("ochre") else []
	for e: Variant in entries:
		if e is Dictionary and str((e as Dictionary).get("id", "")) in ["mirror_field", "bench_cut"]:
			_power_from.append(int((e as Dictionary).get("site", -1)))
	if _power_from.is_empty():
		_power_from = [4, 3]
	_body = StaticBody3D.new()
	_body.name = "Colliders"
	add_child(_body)
	_warm = PackedStringArray(["marker", "shack_a", "tank", "pylon", "wire", "stores", "cairn", "stake", "sign", "fence", "shack_b", "shed",
		"pylon~", "shack_a~", "tank~", "marker~", "stores~", "cairn~", "sign~", "fence~", "shack_b~", "shed~",
		"scrub_a", "scrub_b", "stones", "rocks_a", "rocks_b", "spire_a~", "spire_b~", "butte~", "spire_c~", "spire_a", "spire_b", "butte",
		"cactus_tall", "cactus_pear", "cactus_tall~", "cactus_pear~"])  # "~": the kind's far mesh
	_hidden = DevHooks.has("ochre-land-hide")
	var blooms := OchreLandBlooms.make(self)
	var air := OchreLandAir.make(self, blooms)
	for part: Node in [blooms, air, OchreLandMarks.make(self, air)]:
		add_child(part)
	if DevHooks.has("ochre-land-sync") or DevHooks.has("ochre-land-goto") or DevHooks.has("ochre-land-tour"):
		_budget = 1 << 30
	if DevHooks.has("ochre-land-sync"):
		_plan()
		_planned = true
		_register_all()
	else:
		_thread = Thread.new()
		_thread.start(_plan)


## Everything that will ever stand out there. No nodes, no meshes: only the grid, the terrain's
## noise and the hexes' water, which nobody changes (as SphereChunkJob reads them off the main
## thread).
func _plan() -> void:
	var t0: int = Time.get_ticks_usec()
	_plan_roads()
	var t1: int = Time.get_ticks_usec()
	_plan_power()
	_plan_stops()
	_plan_scatter()
	OchreHinterWide.plan(self)
	OchreHinterCacti.plan(self)
	stats["roads"] = roads.size()
	stats["road_m"] = int(_seg_a.size() * SEG_M)
	stats["items"] = _kr.size()
	stats["plan_ms"] = int((Time.get_ticks_usec() - t0) / 1000.0)
	stats["route_ms"] = int((t1 - t0) / 1000.0)


## The plan, now: something asks about ground it may cover before the thread is done.
func _finish_plan() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
		_planned = true
	if not _registered:
		_register_all()


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _hash01(a: int, salt: int) -> float:
	return float(hash([seed_value, a, salt]) & 0xFFFFFF) / float(0xFFFFFF)


func _pad_m(hub: int) -> float:
	return HOME_PAD_M if hub == 0 else HUB_PAD_M


func _is_water(c: int) -> bool:
	return cells.state[c] == WATER


## Water or a hex beside it: nothing is built on a shore.
func _is_shore(c: int) -> bool:
	if cells.state[c] == WATER:
		return true
	var b6: int = c * SphereGrid.MAX_N
	for k: int in grid.nbr_count[c]:
		if cells.state[grid.nbr[b6 + k]] == WATER:
			return true
	return false


## Metres from the nearest base's pad edge (negative inside a pad).
func _pad_gap(dir: Vector3) -> float:
	var best: float = INF
	for i: int in hub_dirs.size():
		best = minf(best, hub_dirs[i].angle_to(dir) * terrain.R - _pad_m(i))
	return best


# --- Roads -------------------------------------------------------------------------------------

## Which bases a road joins: the shortest tree over all of them, then each base's short cut to a
## near neighbour it is not already joined to (at most three roads at a base).
func _road_pairs() -> Array:
	var n: int = hub_dirs.size()
	var pairs: Array = []
	if n < 2:
		return pairs
	var in_tree: Array[bool] = []
	in_tree.resize(n)
	in_tree[0] = true
	var deg := PackedInt32Array()
	deg.resize(n)
	for _k: int in n - 1:
		var best: float = INF
		var ba: int = -1
		var bb: int = -1
		for a: int in n:
			if not in_tree[a]:
				continue
			for b: int in n:
				if in_tree[b]:
					continue
				var d: float = hub_dirs[a].angle_to(hub_dirs[b])
				if d < best:
					best = d
					ba = a
					bb = b
		in_tree[bb] = true
		pairs.append([ba, bb])
		deg[ba] += 1
		deg[bb] += 1
	for a2: int in n:
		var near: float = INF
		for b2: int in n:
			if b2 != a2:
				near = minf(near, hub_dirs[a2].angle_to(hub_dirs[b2]))
		for b3: int in range(a2 + 1, n):
			if deg[a2] >= 3 or deg[b3] >= 3 or pairs.has([a2, b3]) or pairs.has([b3, a2]):
				continue
			if hub_dirs[a2].angle_to(hub_dirs[b3]) < near * 1.3:
				pairs.append([a2, b3])
				deg[a2] += 1
				deg[b3] += 1
	return pairs


func _plan_roads() -> void:
	for pr: Array in _road_pairs():
		var path: PackedInt32Array = _route(int(pr[0]), int(pr[1]))
		if path.size() < 6:
			stats["no_route"] = int(stats.get("no_route", 0)) + 1
			continue
		# The stretches that are not already somebody else's road, each with the hex it joins at.
		var i: int = 0
		var fresh_cells := PackedInt32Array()
		var fresh_pts: Array = []
		while i < path.size():
			if _road_cells.has(path[i]):
				i += 1
				continue
			var j: int = i
			while j < path.size() and not _road_cells.has(path[j]):
				j += 1
			if j - i >= 3:
				var pts := PackedVector3Array()
				if i > 0:
					pts.append(_join_point(path[i - 1]))
				for k: int in range(i, j):
					pts.append(grid.centers[path[k]])
				if j < path.size():
					pts.append(_join_point(path[j]))
				var line: PackedVector3Array = _trim(_resample(_smooth(pts)), int(pr[0]), int(pr[1]))
				if line.size() >= 8:
					fresh_pts.append(line)
					for k2: int in range(i, j):
						fresh_cells.append(path[k2])
			i = j
		for c: int in fresh_cells:
			_road_cells[c] = true
		for line2: PackedVector3Array in fresh_pts:
			_add_road(line2)
			road_ends.append(Vector2i(int(pr[0]), int(pr[1])))


## Where a new road meets an old one in hex c: the old road's own centre line there.
func _join_point(c: int) -> Vector3:
	var ctr: Vector3 = grid.centers[c]
	var best: Vector3 = ctr
	var bd: float = INF
	for o: int in grid.cells_around(c, 1):
		var pts: Variant = _pts_by_cell.get(o)
		if pts == null:
			continue
		for p: Vector3 in pts:
			var d: float = p.distance_squared_to(ctr)
			if d < bd:
				bd = d
				best = p
	return best


## Hexes from base a to base b round the water (weighted A* over the grid). Steep steps and soft
## ground cost more, so the road winds a little; a hex that is already road costs less, so roads
## share a trunk.
func _route(a: int, b: int) -> PackedInt32Array:
	var start: int = grid.cell_at(hub_dirs[a])
	var goal: int = grid.cell_at(hub_dirs[b])
	var gdir: Vector3 = hub_dirs[b]
	var R: float = terrain.R
	var n_cells: int = grid.cell_count()
	var g := PackedFloat32Array()
	g.resize(n_cells)
	g.fill(INF)
	g[start] = 0.0
	var from := PackedInt32Array()
	from.resize(n_cells)
	var mark := PackedByteArray()  # 0 not looked at, 1 open ground, 2 blocked, 3 done
	mark.resize(n_cells)
	var hk := PackedFloat32Array([0.0])
	var hv := PackedInt32Array([start])
	var elev: PackedFloat32Array = terrain.cell_elevation
	var has_elev: bool = elev.size() == n_cells
	var e_scale: float = terrain.elevation_scale
	var cos_a: float = cos((_pad_m(a) + 30.0) / R)
	var cos_b: float = cos((_pad_m(b) + 30.0) / R)
	var nbr: PackedInt32Array = grid.nbr
	var nbr_count: PackedByteArray = grid.nbr_count
	var centers: PackedVector3Array = grid.centers
	var steps: int = 0
	var found: bool = false
	while not hv.is_empty() and steps < 60000:
		# Pop the smallest (a binary heap in two packed arrays).
		var c: int = hv[0]
		var last: int = hv.size() - 1
		hk[0] = hk[last]
		hv[0] = hv[last]
		hk.resize(last)
		hv.resize(last)
		var i: int = 0
		while true:
			var l: int = i * 2 + 1
			var r: int = l + 1
			var m: int = i
			if l < last and hk[l] < hk[m]:
				m = l
			if r < last and hk[r] < hk[m]:
				m = r
			if m == i:
				break
			var tk: float = hk[i]
			hk[i] = hk[m]
			hk[m] = tk
			var tv: int = hv[i]
			hv[i] = hv[m]
			hv[m] = tv
			i = m
		if mark[c] == 3:
			continue
		mark[c] = 3
		steps += 1
		if c == goal:
			found = true
			break
		var cd: Vector3 = centers[c]
		var gc: float = g[c]
		var b6: int = c * SphereGrid.MAX_N
		for k: int in nbr_count[c]:
			var o: int = nbr[b6 + k]
			var mo: int = mark[o]
			if mo >= 2:
				continue
			var od: Vector3 = centers[o]
			if mo == 0:
				var own: bool = od.dot(hub_dirs[a]) > cos_a or od.dot(gdir) > cos_b
				var bl: bool = _is_water(o) if own else (_is_shore(o) or _pad_gap(od) < 30.0)
				mark[o] = 2 if bl else 1
				if bl:
					continue
			var cost: float = cd.distance_to(od) * R * (1.0 + 0.55 * _cost.get_noise_3dv(od * R))
			if has_elev:
				cost += absf(elev[o] - elev[c]) * e_scale * 9.0
			if _road_cells.has(o):
				cost *= 0.4
			var ng: float = gc + cost
			if g[o] <= ng:
				continue
			g[o] = ng
			from[o] = c
			# Push.
			hk.append(ng + od.distance_to(gdir) * R * 1.4)
			hv.append(o)
			var j: int = hv.size() - 1
			while j > 0:
				@warning_ignore("integer_division")
				var p: int = (j - 1) / 2
				if hk[p] <= hk[j]:
					break
				var tk2: float = hk[p]
				hk[p] = hk[j]
				hk[j] = tk2
				var tv2: int = hv[p]
				hv[p] = hv[j]
				hv[j] = tv2
				j = p
	var out := PackedInt32Array()
	if _report:
		print("[ochre-land] route %d-%d: %d m apart, %d hexes looked at, %s" % [a, b, int(hub_dirs[a].angle_to(gdir) * R), steps, "found" if found else "NO WAY"])
	if not found:
		return out
	var c2: int = goal
	while c2 != start:
		out.append(c2)
		c2 = from[c2]
	out.append(start)
	out.reverse()
	return out


## Rounds the hex zigzag off (the ends stay where they are).
func _smooth(pts: PackedVector3Array) -> PackedVector3Array:
	var p: PackedVector3Array = pts
	for _pass: int in 6:
		var q: PackedVector3Array = p.duplicate()
		for i: int in range(1, p.size() - 1):
			q[i] = (p[i - 1] + p[i] * 2.0 + p[i + 1]).normalized()
		p = q
	return p


## The same line as points SEG_M apart.
func _resample(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var step: float = SEG_M / terrain.R
	var need: float = step
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l: float = a.distance_to(b)
		var at: float = 0.0
		while l - at >= need:
			at += need
			out.append(a.lerp(b, at / l).normalized())
			need = step
		need -= l - at
	return out


## Without the stretch inside the two bases' own pads.
func _trim(pts: PackedVector3Array, a: int, b: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector3 in pts:
		if hub_dirs[a].angle_to(p) * terrain.R >= _pad_m(a) and hub_dirs[b].angle_to(p) * terrain.R >= _pad_m(b):
			out.append(p)
	return out


func _add_road(line: PackedVector3Array) -> void:
	var road_i: int = roads.size()
	roads.append(line)
	var heights := PackedFloat32Array()
	for i: int in line.size():
		var p: Vector3 = line[i]
		var c: int = grid.cell_at(p)
		_pts_by_cell[c] = _appended_v3(_pts_by_cell.get(c), p)
		# No junk mounds on a hex the road runs through (its middle within 9 m of the centre line).
		_track_cells[c] = true
		var b6: int = c * SphereGrid.MAX_N
		for k: int in grid.nbr_count[c]:
			var o: int = grid.nbr[b6 + k]
			if grid.centers[o].distance_to(p) * terrain.R < 9.0:
				_track_cells[o] = true
		heights.append(terrain.height(p) if i % 5 == 0 else 0.0)
		if i + 1 < line.size():
			var s: int = _seg_a.size()
			_seg_a.append(p)
			_seg_b.append(line[i + 1])
			_seg_at.append(i * SEG_M)
			_seg_cell.append(c)
			_segs_by_chunk[grid.cell_chunk[c]] = _appended_i(_segs_by_chunk.get(grid.cell_chunk[c]), s)
	# Furniture: a marker post every 40 m on alternate sides (some gone), a culvert in each dip,
	# a sign at each end.
	var last_culvert: int = -1000
	for i2: int in range(3, line.size() - 3):
		var p2: Vector3 = line[i2]
		var along: Vector3 = (line[i2 + 1] - line[i2 - 1]).normalized()
		var side: Vector3 = p2.cross(along).normalized()
		if i2 % 10 == 5:
			@warning_ignore("integer_division")
			var sgn: float = 1.0 if (i2 / 10) % 2 == 0 else -1.0
			if _hash01(road_i * 100000 + i2, 31) > 0.22:
				_add_item("marker", _frame(_off(p2, side * sgn * (ROAD_W * 0.5 + 0.7)), along), road_i * 100000 + i2)
		if i2 % 5 == 0 and i2 >= 30 and i2 < line.size() - 30 and i2 - last_culvert > 70:
			var h0: float = heights[i2]
			if heights[i2 - 15] - h0 > 0.7 and heights[i2 + 15] - h0 > 0.7 and heights[i2 - 5] >= h0 and heights[i2 + 5] >= h0:
				last_culvert = i2
				_add_item("culvert", _frame(p2, along), road_i * 100000 + i2)
				_groups.append(["culvert", p2, side])
	for e: Array in [[2, 1.0], [line.size() - 3, -1.0]]:
		var i3: int = int(e[0])
		var p3: Vector3 = line[i3]
		var al3: Vector3 = (line[i3 + 1] - line[i3 - 1]).normalized() * float(e[1])
		if _pad_gap(p3) < 30.0:  # the road meets a base here (not another road)
			_add_item("sign", _frame(_off(p3, p3.cross(al3).normalized() * (ROAD_W * 0.5 + 1.6)), -al3), road_i * 100000 + i3, true)
	@warning_ignore("integer_division")
	var mid: int = line.size() / 2
	_groups.append(["road", line[mid], line[mid].cross((line[mid + 1] - line[mid]).normalized()).normalized()])


## A unit direction `off` metres (a tangent vector) from p.
func _off(p: Vector3, off: Vector3) -> Vector3:
	return (p + off / terrain.R).normalized()


## A frame standing at `dir` on the ground, its front (+Z) along `front` (a tangent).
func _frame(dir: Vector3, front: Vector3) -> Transform3D:
	var z: Vector3 = (front - dir * front.dot(dir)).normalized()
	return Transform3D(Basis(dir.cross(z).normalized(), dir, z).orthonormalized(), dir * (terrain.R + terrain.height(dir)))


# --- Items -------------------------------------------------------------------------------------

## Files one thing. Ruined it leans and sits low (OchreHinterProps.KINDS); tidy it stands as built.
func _add_item(kind: String, xf: Transform3D, salt: int, solid: bool = false, tidy_kind: String = "", tidy_xf: Variant = null) -> int:
	var id: int = _kr.size()
	var info: Array = OchreHinterProps.KINDS.get(kind, [0, 0, 0, 0, 0.0, 0.0])
	var lean: float = deg_to_rad(float(info[4])) * (0.35 + 0.65 * _hash01(salt, 41))
	var axis: Vector3 = Vector3(cos(_hash01(salt, 42) * TAU), 0, sin(_hash01(salt, 42) * TAU))
	var sc: float = float(info[6]) if info.size() > 6 else 1.0
	if sc != 1.0:
		xf = Transform3D(xf.basis.scaled_local(Vector3.ONE * sc), xf.origin)
	var xr := Transform3D(xf.basis * Basis(axis, lean), xf.origin - xf.basis.y.normalized() * float(info[5]) * (0.5 + 0.5 * _hash01(salt, 43)))
	var c: int = grid.cell_at(xf.origin)
	_kr.append(int(_kind_i[kind]))
	_kt.append(int(_kind_i[tidy_kind if tidy_kind != "" else kind]))
	_xr.append(xr)
	_xt.append(tidy_xf if tidy_xf != null else xf)
	_cell.append(c)
	_dep_a.append(-1)
	_dep_b.append(-1)
	_tidy.append(0)
	_by_chunk[grid.cell_chunk[c]] = _appended_i(_by_chunk.get(grid.cell_chunk[c]), id)
	if solid:
		_solid_by_cell[c] = _appended_i(_solid_by_cell.get(c), id)
	return id


func _appended_i(arr: Variant, v: int) -> PackedInt32Array:
	var a: PackedInt32Array = arr if arr != null else PackedInt32Array()
	a.append(v)
	return a


func _appended_v3(arr: Variant, v: Vector3) -> PackedVector3Array:
	var a: PackedVector3Array = arr if arr != null else PackedVector3Array()
	a.append(v)
	return a


func _size(id: int) -> Vector2:
	return OchreHinterProps.footprint(_kinds[_kr[id]])


## Whether `kind` may stand in frame xf: dry level ground off every pad, clear of the roads, and
## MIN_GAP_M from everything solid already placed (so nothing wedges Lumi or a robot).
func _fits(kind: String, xf: Transform3D, road_gap: float = 1.2) -> bool:
	var size: Vector2 = OchreHinterProps.footprint(kind)
	var dir: Vector3 = xf.origin.normalized()
	var c: int = grid.cell_at(dir)
	if _is_shore(c) or _pad_gap(dir) < PROP_CLEAR_M:
		return false
	var lo: float = INF
	var hi: float = -INF
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var q: Vector3 = (xf.origin + xf.basis.x * s.x * size.x * 0.5 + xf.basis.z * s.y * size.y * 0.5).normalized()
		if _is_water(grid.cell_at(q)):
			return false
		var h: float = terrain.height(q)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if hi - lo > 0.35 + maxf(size.x, size.y) * 0.16:
		return false
	var reach: int = 2 if maxf(size.x, size.y) > 5.5 else 1
	var hx: float = size.x * 0.5 + ROAD_W * 0.5 + road_gap
	var hz: float = size.y * 0.5 + ROAD_W * 0.5 + road_gap
	for o: int in grid.cells_around(c, reach):
		var pts: Variant = _pts_by_cell.get(o)
		if pts != null:
			for p: Vector3 in pts:
				var w: Vector3 = p * xf.origin.length() - xf.origin
				if absf(w.dot(xf.basis.x)) < hx and absf(w.dot(xf.basis.z)) < hz:
					return false
		var ids: Variant = _solid_by_cell.get(o)
		if ids != null:
			for id: int in ids:
				if Hinterland.rect_gap(xf, size, _xt[id], _size(id)) < MIN_GAP_M:
					return false
	return true


## Places `kind` if it fits. Returns the item, or -1.
func _try(kind: String, xf: Transform3D, salt: int, road_gap: float = 1.2) -> int:
	if not _fits(kind, xf, road_gap):
		return -1
	return _add_item(kind, xf, salt, true)


# --- Power lines -------------------------------------------------------------------------------

## Pylons from Mirror Field and Bench Cut (the two bases that make power) to the home depot, 70 m
## apart, straight over the desert; where a lake or a road is in the way the line steps aside or
## spans it. One in eight has fallen.
func _plan_power() -> void:
	var from: Array[int] = _power_from
	for line_i: int in from.size():
		var h: int = from[line_i]
		if h <= 0 or h >= hub_dirs.size():
			continue
		var a: Vector3 = hub_dirs[h]
		var b: Vector3 = hub_dirs[0]
		var total: float = a.angle_to(b) * terrain.R
		var axis: Vector3 = a.cross(b).normalized()
		var n: int = int((total - HUB_PAD_M - HOME_PAD_M - 24.0) / 70.0)
		var prev: int = -1
		var prev_gap: int = 0
		for k: int in n + 1:
			var m: float = HUB_PAD_M + 12.0 + k * 70.0
			var dir: Vector3 = a.rotated(axis, m / terrain.R)
			var along: Vector3 = axis.cross(dir).normalized()
			var side: Vector3 = axis
			var salt: int = 700000 + line_i * 10000 + k
			var placed: int = -1
			for step: float in [0.0, 11.0, -11.0, 22.0, -22.0]:
				var xf: Transform3D = _frame(_off(dir, side * step), along)
				if _fits("pylon", xf, 2.5):
					var down: bool = _hash01(salt, 51) < 0.125 and k > 0 and k < n
					if down and _fits("pylon_down", _down_frame(xf), 2.5):
						placed = _add_item("pylon_down", _down_frame(xf), salt, true, "pylon", xf)
					else:
						placed = _add_item("pylon", xf, salt, true)
					break
			if placed < 0:
				prev_gap += 1
				continue
			if prev >= 0 and prev_gap <= 3:
				_string(prev, placed, salt)
			prev = placed
			prev_gap = 0
		_groups.append(["pylon", a.rotated(axis, (HUB_PAD_M + 12.0 + 140.0) / terrain.R), axis])


## A fallen pylon lies along its own +Z from where its feet were: the lying mesh's middle is 6 m on.
func _down_frame(xf: Transform3D) -> Transform3D:
	return Transform3D(xf.basis, xf.origin + xf.basis.z * 6.0)


## The three lines between two pylons. A fallen pylon holds none: the lines hang from the
## standing one to the ground (until both are tidy, when they are strung again).
func _string(a: int, b: int, salt: int) -> void:
	var xa: Transform3D = _xt[a]
	var xb: Transform3D = _xt[b]
	var a_down: bool = _kr[a] != _kt[a]
	var b_down: bool = _kr[b] != _kt[b]
	var up: Vector3 = (xa.basis.y + xb.basis.y).normalized()
	var ax: Vector3 = (xa.basis.x + xb.basis.x).normalized()
	for at: Vector3 in OchreHinterProps.WIRE_AT:
		var pa: Vector3 = xa * at
		var pb: Vector3 = xb * at
		var whole := Transform3D(Basis(ax, up, pb - pa), pa)
		var id: int
		if not a_down and not b_down:
			id = _add_item("wire", whole, salt)
		elif a_down and b_down:
			id = _add_item("wire", whole, salt)
			_kr[id] = -1
		else:
			var top: Vector3 = pb if a_down else pa
			var to: Vector3 = (pa - pb) if a_down else (pb - pa)
			var hang := Transform3D(Basis(ax * (1.0 if at.x >= 0.0 else -1.0), up * (at.y - 0.1), to), top)
			id = _add_item("wire_down", hang, salt, false, "wire", whole)
		_dep_a[id] = a
		_dep_b[id] = b


# --- Stops along the roads ---------------------------------------------------------------------

func _plan_stops() -> void:
	for r: int in roads.size():
		var line: PackedVector3Array = roads[r]
		var i: int = 18 + int(_hash01(r, 60) * 30.0)
		var n: int = 0
		while i < line.size() - 12:
			var salt: int = r * 100000 + i
			var p: Vector3 = line[i]
			var along: Vector3 = (line[i + 1] - line[i - 1]).normalized()
			var side: Vector3 = p.cross(along).normalized() * (1.0 if _hash01(salt, 61) < 0.5 else -1.0)
			_stop(p, along, side, salt, n)
			n += 1
			i += int((150.0 + 150.0 * _hash01(salt, 62)) / SEG_M)


## One stop: p on the road's centre line, `along` the road, `side` the way off it.
func _stop(p: Vector3, along: Vector3, side: Vector3, salt: int, n: int) -> void:
	var roll: float = _hash01(salt, 63)
	var what: String
	if n % 5 == 1 or roll < 0.24:
		what = "camp"
	elif roll < 0.5:
		what = "machine"
	elif roll < 0.6:
		what = "drill"
	elif roll < 0.7:
		what = "conveyor"
	elif roll < 0.82:
		what = "stores"
	elif roll < 0.9:
		what = "curio"
	else:
		what = "cairn"
	var before: int = _kr.size()
	match what:
		"camp":
			_camp(p, along, side, salt)
		"machine":
			_machine(_at(p, along, side, 0.0, 7.5 + 5.0 * _hash01(salt, 64)), along, side, salt, true)
		"drill":
			_drill_site(_at(p, along, side, 0.0, 13.0 + 6.0 * _hash01(salt, 64)), along, side, salt)
		"conveyor":
			_conveyor_run(_at(p, along, side, 0.0, 8.0), side.rotated(p, (_hash01(salt, 65) - 0.5) * 0.5), salt)
		"stores":
			_try("stores", _frame(_at(p, along, side, 0.0, 5.6), -side.rotated(p, (_hash01(salt, 65) - 0.5) * 0.8)), salt)
			if _hash01(salt, 66) < 0.5:
				_try("fence", _frame(_at(p, along, side, 1.0, 8.6), -side), salt + 1)
		"curio":
			_curio(_at(p, along, side, 0.0, 5.8 + 3.0 * _hash01(salt, 64)), -side, salt)
		"cairn":
			_try("cairn", _frame(_at(p, along, side, 0.0, 5.4), -side), salt)
			for k: int in 3:
				_add_item("stake", _frame(_at(p, along, side, 0.0, 9.0 + 6.0 * k), along), salt + 10 + k)
	if _kr.size() > before:
		_groups.append([what, _xt[before].origin.normalized(), -side])


## p moved `a` metres along the road and `o` metres off it.
func _at(p: Vector3, along: Vector3, side: Vector3, a: float, o: float) -> Vector3:
	return _off(p, along * a + side * o)


## A miners' camp: shacks in a loose row facing the track, the shed at one end, the tank
## between, a windbreak behind, stores by the road, the outhouse a decent walk away.
func _camp(p: Vector3, along: Vector3, side: Vector3, salt: int) -> void:
	var flip: float = 1.0 if _hash01(salt, 70) < 0.5 else -1.0
	var al: Vector3 = along * flip
	var n_shacks: int = 2 + int(_hash01(salt, 72) * 2.2)
	var got: int = 0
	var slots: Array = [[-6.4, 12.4, "shack_a"], [4.6, 13.4, "shack_b"], [-16.6, 13.8, "shack_a"], [15.6, 14.6, "shack_a"]]
	for k: int in mini(n_shacks, slots.size()):
		var s: Array = slots[k]
		if _try(str(s[2]), _frame(_at(p, al, side, float(s[0]) + _j(salt, k, 1.2), float(s[1]) + _j(salt, k + 4, 1.6)), _turn(p, side, salt, k, 0.36)), salt + k) >= 0:
			got += 1
	if got == 0:
		_machine(_at(p, along, side, 0.0, 8.0), along, side, salt, true)
		return
	_try("tank", _frame(_at(p, al, side, -1.0 + _j(salt, 8, 1.0), 21.8), _turn(p, side, salt, 8, 0.2)), salt + 8)
	if _hash01(salt, 73) < 0.75:
		_try("shed", _frame(_at(p, al, side, 29.0 if n_shacks >= 4 else (-28.5 if n_shacks == 3 else 17.5), 16.0), _turn(p, side, salt, 9, 0.3)), salt + 9)
	_try("fence", _frame(_at(p, al, side, -10.0, 21.0 + _j(salt, 10, 1.0)), _turn(p, side, salt, 10, 0.3)), salt + 10)
	if _hash01(salt, 74) < 0.6:
		_try("fence", _frame(_at(p, al, side, 9.4, 22.6), _turn(p, side, salt, 11, 0.3)), salt + 11)
	_try("stores", _frame(_at(p, al, side, -11.0 + _j(salt, 12, 2.0), 6.0), _turn(p, side, salt, 12, 0.8)), salt + 12)
	if _hash01(salt, 75) < 0.7:
		_try("outhouse", _frame(_at(p, al, side, 4.0 + _j(salt, 13, 3.0), 30.5), _turn(p, side, salt, 13, 0.5)), salt + 13)
	if _hash01(salt, 76) < 0.3:
		_try(["boots", "bathtub", "foreman"][int(_hash01(salt, 77) * 2.99)], _frame(_at(p, al, side, -1.0, 6.4 + 1.5 * _hash01(salt, 78)), _turn(p, side, salt, 14, 0.6)), salt + 14)
	if _hash01(salt, 79) < 0.45:
		_try("tyre", _frame(_at(p, al, side, 11.0, 6.6), al), salt + 15)


func _j(salt: int, k: int, amt: float) -> float:
	return (_hash01(salt, 71 + k) - 0.5) * amt


func _turn(p: Vector3, side: Vector3, salt: int, k: int, amt: float) -> Vector3:
	return (-side).rotated(p, (_hash01(salt, 80 + k) - 0.5) * amt)


func _machine(at: Vector3, along: Vector3, side: Vector3, salt: int, by_road: bool) -> void:
	var kinds: Array[String] = ["dozer_blade", "ore_cart", "pipe_stack", "tyre", "bucket", "dump_body", "boiler"]
	var kind: String = kinds[int(_hash01(salt, 90) * 6.99)]
	var front: Vector3 = along.rotated(at, (_hash01(salt, 91) - 0.5) * (0.9 if by_road else TAU))
	if _try(kind, _frame(at, front), salt) < 0:
		return
	if _hash01(salt, 92) < 0.5:
		_add_item("stake", _frame(_off(at, side * 4.2 + along * 3.0), along), salt + 1)
	if _hash01(salt, 93) < 0.35:
		_try("stores", _frame(_off(at, along * -6.5 + side * 1.0), -side), salt + 2)


## A drill site: the rig, its pipe stack, a tripod where the surveyor stood, a line of stakes
## out to the next hole.
func _drill_site(at: Vector3, along: Vector3, side: Vector3, salt: int) -> void:
	var front: Vector3 = (-side).rotated(at, (_hash01(salt, 95) - 0.5) * 0.8)
	if _try("drill_rig", _frame(at, front), salt) < 0:
		return
	_try("pipe_stack", _frame(_off(at, along * 8.6 + side * 1.0), along.rotated(at, 0.2)), salt + 1)
	_try("tripod", _frame(_off(at, along * -7.5 - side * 3.0), along), salt + 2)
	for k: int in 4:
		_add_item("stake", _frame(_off(at, side * (9.0 + 9.0 * k) + along * 1.5 * k), along), salt + 10 + k)
	if _hash01(salt, 96) < 0.4:
		_try("shack_a", _frame(_off(at, along * -13.5 + side * 4.0), -side), salt + 3)


## A run of ore conveyor climbing away from the road: a low length, then a high one, ore spilled
## at the head; a cart waits at the foot.
func _conveyor_run(at: Vector3, away: Vector3, salt: int) -> void:
	var z: Vector3 = (away - at * away.dot(at)).normalized()
	var a: int = _try("conveyor", _frame(_off(at, z * 4.5), z), salt)
	if a < 0:
		return
	var b: int = _try_touching("conveyor_high", _frame(_off(at, z * 13.5), z), salt + 1, a)
	if b >= 0 and _hash01(salt, 97) < 0.6:
		_try("ore_cart", _frame(_off(at, z * 22.0), z.rotated(at, 1.2)), salt + 2)
	_try("ore_cart", _frame(_off(at, z * -0.5 + at.cross(z).normalized() * 4.2), z), salt + 3)


## As _try, for a part that joins item `to` end to end (the gap rule skips that one).
func _try_touching(kind: String, xf: Transform3D, salt: int, to: int) -> int:
	var c: int = _cell[to]
	var held: PackedInt32Array = _solid_by_cell[c]
	var without: PackedInt32Array = held.duplicate()
	without.remove_at(without.find(to))
	_solid_by_cell[c] = without
	var ok: bool = _fits(kind, xf)
	_solid_by_cell[c] = held
	return _add_item(kind, xf, salt, true) if ok else -1


func _curio(at: Vector3, front: Vector3, salt: int) -> void:
	var kinds: Array[String] = ["foreman", "flamingos", "boots", "bathtub"]
	_try(kinds[int(_hash01(salt, 98) * 3.99)], _frame(at, front.rotated(at, (_hash01(salt, 99) - 0.5) * 0.7)), salt)


# --- The open desert ---------------------------------------------------------------------------

## Away from the roads: a point every ~170 m (an even spiral over the globe, jittered), most of
## them a cairn or a survey line, some a machine the sand is taking, a rare lone shack.
func _plan_scatter() -> void:
	var n: int = int(4.0 * PI * terrain.R * terrain.R / (170.0 * 170.0))
	var golden: float = PI * (3.0 - sqrt(5.0))
	for i: int in n:
		var y: float = 1.0 - 2.0 * (i + 0.5) / n
		var rad: float = sqrt(1.0 - y * y)
		var dir := Vector3(cos(golden * i) * rad, y, sin(golden * i) * rad)
		var salt: int = 900000 + i
		var f: Basis = SphereGrid.frame(dir)
		dir = _off(dir, f.x * (_hash01(salt, 1) - 0.5) * 90.0 + f.z * (_hash01(salt, 2) - 0.5) * 90.0)
		f = SphereGrid.frame(dir)
		var front: Vector3 = f.x.rotated(dir, _hash01(salt, 3) * TAU)
		var side: Vector3 = dir.cross(front).normalized()
		var roll: float = _hash01(salt, 4)
		var before: int = _kr.size()
		var what: String = "cairn"
		if roll < 0.3:
			if _try("cairn", _frame(dir, front), salt, 4.0) >= 0:
				for k: int in int(_hash01(salt, 5) * 3.0):
					_add_item("stake", _frame(_off(dir, front * (5.0 + 7.0 * k)), side), salt + 1 + k)
		elif roll < 0.52:
			what = "stakes"
			if _fits("cairn", _frame(dir, front), 4.0):
				for k2: int in 3 + int(_hash01(salt, 5) * 4.0):
					var q: Vector3 = _off(dir, front * 11.0 * k2 + side * (_hash01(salt, 10 + k2) - 0.5) * 1.5)
					if not _is_shore(grid.cell_at(q)):
						_add_item("stake", _frame(q, side), salt + 1 + k2)
		elif roll < 0.74:
			what = "machine"
			_machine(dir, front, side, salt, false)
		elif roll < 0.8:
			what = "tripod"
			if _try("tripod", _frame(dir, front), salt, 4.0) >= 0:
				_add_item("stake", _frame(_off(dir, front * 14.0), side), salt + 1)
		elif roll < 0.87:
			what = "shack"
			if _try("shack_a", _frame(dir, front), salt, 4.0) >= 0:
				_try("fence", _frame(_off(dir, front * -4.8), front), salt + 1)
				_try("stores", _frame(_off(dir, side * 5.0 + front * 1.0), front), salt + 2)
		elif roll < 0.9:
			what = "curio"
			_curio(dir, front, salt)
		elif roll < 0.94:
			what = "drill"
			_drill_site(dir, front, side, salt)
		if _kr.size() > before and what in ["machine", "shack", "drill", "curio"]:
			_groups.append([what, dir, front])


# --- Junk keep-out -----------------------------------------------------------------------------

func _register_all() -> void:
	_reg_cells = _solid_by_cell.keys()
	_reg_at = 0
	_register_some(1 << 30)


## Footprints into the junk keep-out, `budget_us` worth; then the lanes.
func _register_some(budget_us: int) -> void:
	var t0: int = Time.get_ticks_usec()
	if _hidden:
		_registered = true
		return
	while _reg_at < _reg_cells.size():
		var c: int = _reg_cells[_reg_at]
		_reg_at += 1
		var items: Array = []
		for id: int in _solid_by_cell[c]:
			var sz: Vector2 = _size(id)
			var fx: Transform3D = _xr[id] if _kr[id] != _kt[id] else _xt[id]
			items.append([Transform3D(fx.basis.orthonormalized(), fx.origin), Rect2(-sz * 0.5, sz)])
			if _kr[id] != _kt[id]:  # a fallen pylon: where it will stand too
				var st: Vector2 = OchreHinterProps.footprint(_kinds[_kt[id]])
				items.append([_xt[id], Rect2(-st * 0.5, st)])
		keep_out.add_world("ochre_land%d" % c, items)
		if Time.get_ticks_usec() - t0 > budget_us:
			return
	# The road's lane stays clear of junk (soft: Lumi and the reach check walk on it).
	var lanes: Array = []
	for s: int in range(0, _seg_a.size(), 3):
		var a: Vector3 = _seg_a[s]
		var e: int = mini(s + 2, _seg_a.size() - 1)
		while e > s and _seg_at[e] < _seg_at[s]:
			e -= 1  # the next road's segments start here
		var b: Vector3 = _seg_b[e]
		lanes.append([_frame(a, b - a), Rect2(-1.8, 0.0, 3.6, a.distance_to(b) * terrain.R)])
	if not lanes.is_empty():
		keep_out.add_world("ochre_lanes", lanes, true)
	_registered = true


## For the junk field (SphereField.pile_block): no mounds on a hex the road runs through.
func is_track_cell(c: int) -> bool:
	if not _registered:
		ensure_decided(c)
	return _track_cells.has(c) and not _hidden


## SphereField.before_lay: junk is about to be laid on hex c. Everything is decided in one go
## (on a thread at the start); a hex out past the pads waits for that, a hex on a pad never
## holds any of it.
func ensure_decided(c: int) -> void:
	if not _registered and grid != null:
		need_plan(grid.centers[c])
	_wreck_clear(c)


## The junk field rolls a hex's big wreck (a car, a tree trunk, road barriers) right after it asks
## ensure_decided, and only keeps it off its "pile_clear" discs, not off the junk keep-out: so the
## solid things on this hex and the ones round it are handed over as such discs, for this roll
## only (the ones of the hex before are taken back; a planet's worth would slow every roll).
func _wreck_clear(c: int) -> void:
	if _hidden or grid == null or not _registered:
		return
	if _field == null:
		var sites: OrbitSites = OrbitSites.of(get_parent()) if is_inside_tree() else null
		if sites != null and sites.so != null and sites.so.globe != null:
			_field = sites.so.globe.get("field") as SphereField
		if _field == null:
			return
	for old: Array in _wreck_discs:
		_field.pile_clear.erase(old)
	_wreck_discs.clear()
	for o: int in grid.cells_around(c, 1):
		if not _solid_by_cell.has(o):
			continue
		for id: int in _solid_by_cell[o]:
			var sz: Vector2 = _size(id)
			var fx: Transform3D = _xr[id] if _kr[id] != _kt[id] else _xt[id]
			var along: Vector3 = (fx.basis.z if sz.y >= sz.x else fx.basis.x).normalized()
			var long_m: float = maxf(sz.x, sz.y)
			var r: float = minf(sz.x, sz.y) * 0.5 + WRECK_CLEAR_M
			var n: int = maxi(1, int(ceil(long_m / maxf(r * 1.4, 0.5))))
			for k: int in n:  # a row of discs along its length
				var at: float = 0.0 if n == 1 else lerpf(-0.5, 0.5, float(k) / (n - 1)) * (long_m - r)
				var disc: Array = [(fx.origin + along * at).normalized(), r]
				_wreck_discs.append(disc)
				_field.pile_clear.append(disc)


func need_plan(dir: Vector3) -> void:
	if not _registered and _pad_gap(dir.normalized()) > -24.0:
		_finish_plan()


# --- Tidy --------------------------------------------------------------------------------------

## Clean ground round hex c: it and all but one of its neighbours.
func _clean_round(c: int) -> bool:
	if all_tidy:
		return true
	if cells.is_dirty(c):
		return false
	var dirty: int = 0
	var b6: int = c * SphereGrid.MAX_N
	for k: int in grid.nbr_count[c]:
		if cells.is_dirty(grid.nbr[b6 + k]):
			dirty += 1
	return dirty <= 1


func _item_tidy(id: int) -> bool:
	if _dep_a[id] >= 0:
		return _clean_round(_cell[_dep_a[id]]) and _clean_round(_cell[_dep_b[id]])
	return _clean_round(_cell[id])


# --- Streaming ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if grid == null or focus == null or not is_instance_valid(focus) or not focus.is_inside_tree():
		return
	if not _planned:
		if _thread != null and _thread.is_alive():
			return
		if _thread != null:
			_thread.wait_to_finish()
			_thread = null
		_planned = true
		_reg_cells = _solid_by_cell.keys()
	if not _registered:
		var h0: int = Hitch.t()
		_register_some(_budget)
		Hitch.mark("ochre land keep-out", h0)
		return
	var pos: Vector3 = focus.global_position
	if not _late_done:
		_late_done = true
		_emit_late(pos)
		_bar_plants()
	if _phase > 0:
		var h: int = Hitch.t()
		_fill_step()
		Hitch.mark("ochre land fill", h)
		return
	if _last_pos == Vector3.INF or pos.distance_to(_last_pos) > REBUILD_M or _eye(pos).distance_to(_last_eye) > REBUILD_M:
		_begin_fill(pos)
		return
	if _body_pos == Vector3.INF or pos.distance_to(_body_pos) > 12.0:
		var h2: int = Hitch.t()
		_colliders(pos)
		Hitch.mark("ochre land colliders", h2)
		return
	if not _warm.is_empty():  # one mesh a frame, ahead of need
		var h3: int = Hitch.t()
		var k: String = _warm[0]
		_warm.remove_at(0)
		_mmi(int(_kind_i[k.trim_suffix("~")]), false, k.ends_with("~"))
		Hitch.mark("ochre land mesh", h3)
		return
	_poll += delta
	if _poll > 1.5:
		_poll = 0.0
		var h4: int = Hitch.t()
		if _tidy_changed(pos):
			_begin_fill(pos)
		Hitch.mark("ochre land tidy", h4)


## Junk made before this existed (the ring round Lumi at a load) moves off the footprints near him.
func _emit_late(pos: Vector3) -> void:
	var late := PackedInt32Array()
	for c: int in grid.cells_within(pos.normalized(), LATE_KEEP_M):
		if _solid_by_cell.has(c) or _pts_by_cell.has(c):
			late.append(c)
	if not late.is_empty():
		keep_out_late.emit(late)


## Trees, grass and planting keep off the roads: CellVerdure asks each of its _own_ground, the garden its
## keep_off. Cells that chose their plants before the roads were known choose again.
func _bar_plants() -> void:
	var host: Node = get_parent()
	while host != null and not host.has_node("CellVerdure"):
		host = host.get_parent()
	if host == null:
		return
	var garden: Garden = host.get("garden") as Garden
	if garden != null:
		garden.keep_off = func(p: Vector3) -> bool: return on_road(p)
	var wild := host.get_node("CellVerdure") as CellVerdure
	if wild._own_ground.has(self):
		return
	wild._own_ground.append(self)
	for c: int in wild._cache.keys():
		if Array(grid.cells_around(c, 1)).any(func(o: int) -> bool: return _pts_by_cell.has(o)):
			wild._cache.erase(c)
			wild._release(c)
			wild._todo[c] = true


func grows_at(p: Vector3) -> bool:
	return not on_road(p)


## Whether p (world) lies on a road or on its verge, where a trunk would still lean into the lane.
func on_road(p: Vector3) -> bool:
	var dir: Vector3 = p.normalized()
	var c: int = grid.cell_at(dir)
	# The road's points stand SEG_M apart: a disc round each covers the lane between two.
	var reach: float = Vector2(ROAD_W * 0.5 + VERGE_M, SEG_M * 0.5).length() / terrain.R
	for o: int in grid.cells_around(c, 1):
		for q: Vector3 in _pts_by_cell.get(o, PackedVector3Array()):
			if q.distance_squared_to(dir) < reach * reach:
				return true
	return false


## A fill in steps, each a frame: which road strips are new (1: fit them to the ground, a few a
## frame), which things are in sight and which meshes they need (2: make one a frame), then the
## MultiMeshes (3).
func _begin_fill(pos: Vector3) -> void:
	_last_pos = pos
	_chunks = grid.chunks_within(pos.normalized(), VIEW_M)
	_want_segs = PackedInt32Array()
	for ch: int in _chunks:
		var segs: Variant = _segs_by_chunk.get(ch)
		if segs != null:
			for s: int in segs:
				if not _seg_xf.has(s):
					_want_segs.append(s)
	_want_at = 0
	_phase = 1


func _fill_step() -> void:
	var t0: int = Time.get_ticks_usec()
	if _phase == 1:
		while _want_at < _want_segs.size():
			var s: int = _want_segs[_want_at]
			_seg_xf[s] = _strip(s)
			_want_at += 1
			if Time.get_ticks_usec() - t0 > _budget:
				return
		_gather(_last_pos)
		_phase = 2
		return
	if _phase == 2:
		while not _need.is_empty():
			var key: int = _need[_need.size() - 1]
			_need.resize(_need.size() - 1)
			if not _mm.has(key):
				@warning_ignore("integer_division")
				_mmi((key % FAR_KEY) / 2, key % 2 == 1, key >= FAR_KEY)
				if Time.get_ticks_usec() - t0 > _budget:  # cheap ones share a frame
					return
		_phase = 3
		return
	_apply(_last_pos)
	_phase = 0


## One road strip a -> b on the ground mesh: the origin at a, Z the whole way to b, X the road's
## width across, tilted with the ground's crossfall.
func _strip(s: int) -> Transform3D:
	var da: Vector3 = _seg_a[s]
	var db: Vector3 = _seg_b[s]
	var a: Vector3 = mesh_ground(da)
	var b: Vector3 = mesh_ground(db)
	var mid: Vector3 = ((da + db) * 0.5).normalized()
	var across: Vector3 = mid.cross(db - da).normalized()
	var l: Vector3 = mesh_ground(_off(mid, across * -ROAD_W * 0.5))
	var r: Vector3 = mesh_ground(_off(mid, across * ROAD_W * 0.5))
	var along: Vector3 = b - a
	var len_m: float = along.length()
	along /= len_m
	var x: Vector3 = r - l
	x = (x - along * x.dot(along)).normalized()
	var y: Vector3 = along.cross(x)
	if y.dot(mid) < 0.0:
		y = -y
		x = -x
	# The middle of a planar strip can dip under a ridge between its four samples: sit on the
	# highest of them, plus a hand's width (two neighbours on slightly different levels).
	var lift: float = 0.07 + 0.012 * (s % 2) + maxf(0.0, ((l + r) * 0.5 - (a + b) * 0.5).dot(mid))
	return Transform3D(Basis(x * DRAW_W, y, along * (len_m + 0.12)), a + mid * lift - along * 0.06)


## The ground as it is drawn near Lumi (SphereChunkJob LOD 0: each hex a fan of 24 triangles
## over its centre, spoke mids, corners and edge mids), not the noise under it.
func mesh_ground(dir: Vector3) -> Vector3:
	var cell: int = grid.cell_at(dir)
	var r: float = terrain.R
	var center: Vector3 = grid.centers[cell]
	var base: int = cell * SphereGrid.MAX_N
	var n: int = grid.nbr_count[cell]
	for i: int in n:
		var a: Vector3 = grid.tri_center[grid.cell_tri[base + i]]
		var b: Vector3 = grid.tri_center[grid.cell_tri[base + (i + 1) % n]]
		if Geometry3D.ray_intersects_triangle(Vector3.ZERO, dir, center * r, a * r, b * r) == null:
			continue
		var s0: Vector3 = (center + a).normalized()
		var s1: Vector3 = (center + b).normalized()
		var e: Vector3 = (a + b).normalized()
		for face: Array in [[center, s1, s0], [s0, e, a], [s0, s1, e], [s1, b, e]]:
			if Geometry3D.ray_intersects_triangle(Vector3.ZERO, dir, face[0] * r, face[1] * r, face[2] * r) == null:
				continue
			var p0: Vector3 = (face[0] as Vector3) * (r + terrain.height(face[0]))
			var p1: Vector3 = (face[1] as Vector3) * (r + terrain.height(face[1]))
			var p2: Vector3 = (face[2] as Vector3) * (r + terrain.height(face[2]))
			var plane := Plane(p0, p1, p2)
			return dir * (plane.d / plane.normal.dot(dir))
	return terrain.ground(dir)


func _mmi(kind: int, tidy: bool, far: bool = false) -> MultiMeshInstance3D:
	var key: int = kind * 2 + (1 if tidy else 0) + (FAR_KEY if far else 0)
	if _mm.has(key):
		return _mm[key]
	var name_: String = _kinds[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = OchreHinterProps.mesh_far(name_, tidy) if far else OchreHinterProps.mesh(name_, tidy)
	var mi := MultiMeshInstance3D.new()
	mi.name = name_ + ("_tidy" if tidy else "_ruined") + ("_far" if far else "")
	mi.multimesh = mm
	var small: bool = far or name_ in ["marker", "stake", "wire", "wire_down", "boots", "scrub_a", "scrub_b", "stones"] or (Settings.quality <= 0 and name_ in LOW_NO_SHADOW)  # a far thing's shadow is past the shadow distance anyway
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.set_meta("no_collide", true)
	add_child(mi)
	_mm[key] = mi
	return mi


func _road_mmi() -> MultiMeshInstance3D:
	if _road_mm != null:
		return _road_mm
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 6
	var nz: int = 2
	for iz: int in nz:
		for ix: int in nx:
			var x0: float = float(ix) / nx
			var x1: float = float(ix + 1) / nx
			var z0: float = float(iz) / nz
			var z1: float = float(iz + 1) / nz
			for v: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x * 2.0 - 1.0, v.y))
				st.add_vertex(Vector3(v.x - 0.5, 0.0, v.y))
	var m: ArrayMesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/ochre/ochre_haul_road.gdshader")
	mat.set_shader_parameter("bed_tex", AssetLib.tex("red_laterite_soil_stones", "diff"))
	mat.set_shader_parameter("half_width", DRAW_W * 0.5)
	m.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	_road_mm = MultiMeshInstance3D.new()
	_road_mm.name = "HaulRoads"
	_road_mm.multimesh = mm
	_road_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_road_mm.set_meta("no_collide", true)
	add_child(_road_mm)
	return _road_mm


## Where the picture is taken from: the camera, or Lumi when there is none. A thing further than
## its kind's OchreHinterProps.lod_m from here is drawn as its far mesh.
func _eye(pos: Vector3) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam != null else pos


## What is in sight from pos, by mesh: _lists (kind * 2 + tidy -> transforms), and the meshes
## not made yet.
func _gather(pos: Vector3) -> void:
	_lists = {}
	_need = PackedInt32Array()
	if _hidden:
		return
	var n_items: int = 0
	var n_far: int = 0
	var eye: Vector3 = _eye(pos)
	_last_eye = eye
	var no_far: bool = DevHooks.has("ochre-land-no-far")  # dev: full meshes at any distance (the "before" of a measurement)
	if _lod2.is_empty():
		for k: int in _kinds.size():
			var lod: float = OchreHinterProps.lod_m(_kinds[k])
			_lod2.append(lod * lod)
		for k: int in _kinds.size():
			var see: float = float(OchreHinterProps.KINDS[_kinds[k]][3]) if k < _kinds.size() - 2 else 760.0
			_see2.append(see * see)
			_still.append(1 if _kinds[k] in OchreHinterProps.STILL else 0)
	var lod2: PackedFloat32Array = _lod2
	var see2: PackedFloat32Array = _see2
	for ch: int in _chunks:
		var ids: Variant = _by_chunk.get(ch)
		if ids == null:
			continue
		for id: int in ids:
			var want: int = _kt[id]
			var d2: float = _xt[id].origin.distance_squared_to(pos)
			if d2 > see2[want] and want == _kr[id]:  # out of sight whichever way it looks
				continue
			var tidy: bool = _still[want] == 0 and _item_tidy(id)
			_tidy[id] = 1 if tidy else 0
			var kind: int = want if tidy else _kr[id]
			if kind < 0 or d2 > see2[kind]:
				continue
			var xf: Transform3D = _xt[id] if tidy else _xr[id]
			var key: int = kind * 2 + (1 if tidy else 0)
			if not no_far and kind < lod2.size() and xf.origin.distance_squared_to(eye) > lod2[kind]:
				key += FAR_KEY
				n_far += 1
			if not _lists.has(key):
				_lists[key] = []
				if not _mm.has(key):
					_need.append(key)
			(_lists[key] as Array).append(xf)
			n_items += 1
	stats["drawn"] = n_items
	stats["drawn_far"] = n_far


func _apply(pos: Vector3) -> void:
	var t0: int = Time.get_ticks_usec()
	for key2: int in _mm:
		if not _lists.has(key2):
			(_mm[key2] as MultiMeshInstance3D).multimesh.instance_count = 0
	for key3: int in _lists:
		@warning_ignore("integer_division")
		var mm: MultiMesh = _mmi((key3 % FAR_KEY) / 2, key3 % 2 == 1, key3 >= FAR_KEY).multimesh
		var xfs: Array = _lists[key3]
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
	var rmm: MultiMesh = _road_mmi().multimesh
	var n: int = 0
	var lim2: float = (VIEW_M + 60.0) * (VIEW_M + 60.0)
	var seg_ids := PackedInt32Array()
	for ch: int in _chunks:
		var segs: Variant = _segs_by_chunk.get(ch)
		if segs != null and not _hidden:
			for s: int in segs:
				if (_seg_xf[s] as Transform3D).origin.distance_squared_to(pos) < lim2:
					seg_ids.append(s)
	rmm.instance_count = seg_ids.size()
	for s2: int in seg_ids:
		rmm.set_instance_transform(n, _seg_xf[s2])
		rmm.set_instance_custom_data(n, Color(_seg_at[s2], SEG_M, 1.0 if _clean_round(_seg_cell[s2]) else 0.0, float(s2 % 97) / 97.0))
		n += 1
	_lists = {}
	stats["strips"] = n
	stats["fills"] = int(stats.get("fills", 0)) + 1
	stats["fill_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	_colliders(pos)
	rebuilt.emit()


## Whether anything within 260 m of Lumi has changed its look since the last fill.
func _tidy_changed(pos: Vector3) -> bool:
	var see2: PackedFloat32Array = _see2
	if see2.is_empty():
		return false
	for ch: int in grid.chunks_within(pos.normalized(), 260.0):
		var ids: Variant = _by_chunk.get(ch)
		if ids == null:
			continue
		for id: int in ids:
			if _still[_kt[id]] == 0 and _xt[id].origin.distance_squared_to(pos) < see2[_kt[id]] and (_tidy[id] == 1) != _item_tidy(id):
				return true
	return false


## Every hex in view of the focus is drawn.
func is_planned() -> bool:
	return _planned


func is_settled() -> bool:
	return _registered and _last_pos != Vector3.INF and _phase == 0 and focus != null and focus.global_position.distance_to(_last_pos) <= REBUILD_M


func refresh_colliders(pos: Vector3) -> void:
	_colliders(pos)


## Box colliders for the solid things near Lumi (one body).
func _colliders(pos: Vector3) -> void:
	_body_pos = pos
	for ch: Node in _body.get_children():
		ch.free()
	if _hidden:
		return
	var lim2: float = COLLIDE_M * COLLIDE_M
	for c: int in grid.cells_within(pos.normalized(), COLLIDE_M + 20.0):
		var ids: Variant = _solid_by_cell.get(c)
		if ids == null:
			continue
		for id: int in ids:
			var tidy: bool = _item_tidy(id)
			var kind: int = _kt[id] if tidy else _kr[id]
			var xf: Transform3D = _xt[id] if tidy else _xr[id]
			if kind < 0 or xf.origin.distance_squared_to(pos) > lim2:
				continue
			var info: Array = OchreHinterProps.KINDS[_kinds[kind]]
			var h: float = float(info[2])
			if h <= 0.0:
				continue
			if _kinds[kind] == "culvert":
				continue
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var sc: float = float(info[6]) if info.size() > 6 else 1.0
			h *= sc
			box.size = Vector3(float(info[0]) * sc, h + 1.2, float(info[1]) * sc)
			cs.shape = box
			cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin) * Transform3D(Basis(), Vector3(0, h * 0.5 - 0.6, 0))
			_body.add_child(cs)


# --- For the checks and the dev hooks ----------------------------------------------------------

## Every solid thing in hex c: [kind name, Transform3D, footprint].
func solids(c: int) -> Array:
	var out: Array = []
	var ids: Variant = _solid_by_cell.get(c)
	if ids != null:
		for id: int in ids:
			out.append([_kinds[_kr[id]], _xr[id], _size(id)])
	return out


func solid_cells() -> Array:
	return _solid_by_cell.keys()


## Places of one sort ("camp", "machine", "drill", "conveyor", "curio", "road", "pylon", ...),
## nearest `from` first: [Vector3 dir, Vector3 toward the road or the front].
func places(what: String, from: Vector3) -> Array:
	var out: Array = []
	for g: Array in _groups:
		if what == "" or str(g[0]) == what:
			out.append([g[1], g[2], g[0]])
	var f: Vector3 = from.normalized()
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).dot(f) > (b[0] as Vector3).dot(f))
	return out


## The nearest thing of a kind: [dir, front].
func nearest_kind(kind: String, from: Vector3) -> Array:
	var best: Array = []
	var bd: float = -2.0
	var f: Vector3 = from.normalized()
	if not _kind_i.has(kind):
		return best
	var ki: int = _kind_i[kind]
	for id: int in _kr.size():
		if _kr[id] == ki:
			var d: float = _xr[id].origin.normalized().dot(f)
			if d > bd:
				bd = d
				best = [_xt[id].origin.normalized(), _xt[id].basis.z]
	return best


## What the land hands the renderer right now: things and triangles, full meshes and far ones.
## These are all the things within their view range of Lumi, in front of the camera or not.
func drawn_line() -> String:
	var n: Array[int] = [0, 0]
	var tris: Array[int] = [0, 0]
	for key: int in _mm:
		var mm: MultiMesh = (_mm[key] as MultiMeshInstance3D).multimesh
		var t: int = 0
		for s: int in mm.mesh.get_surface_count():
			@warning_ignore("integer_division")
			t += mm.mesh.surface_get_array_index_len(s) / 3
		var f: int = 1 if key >= FAR_KEY else 0
		n[f] += mm.instance_count
		tris[f] += mm.instance_count * t
	return "props handed to the renderer: %d full (%d triangles), %d far (%d triangles), %d meshes" % [n[0], tris[0], n[1], tris[1], _mm.size()]


func dev_hooks(so: Node) -> void:
	if DevHooks.has("ochre-land-report"):
		get_tree().create_timer(DevHooks.get_f("ochre-land-report", 20.0)).timeout.connect(func() -> void:
			var per: Dictionary = {}
			for id: int in _kr.size():
				var k: String = _kinds[_kt[id]]
				per[k] = int(per.get(k, 0)) + 1
			var gs: Dictionary = {}
			for g: Array in _groups:
				gs[g[0]] = int(gs.get(g[0], 0)) + 1
			print("[ochre-land] %s" % str(stats))
			print("[ochre-land] %s" % drawn_line())
			print("[ochre-land] kinds %s" % str(per))
			print("[ochre-land] places %s, track hexes %d, meshes built %d" % [str(gs), _track_cells.size(), _mm.size()]))
	if DevHooks.has("ochre-land-tour"):
		rebuilt.connect(_dev_tour.bind(so), CONNECT_ONE_SHOT)
	elif DevHooks.has("ochre-land-goto"):
		rebuilt.connect(func() -> void: _dev_goto(so), CONNECT_ONE_SHOT)
	if DevHooks.has("ochre-land-walk"):
		var walk: Variant = load("res://tools/ochre_hinter_walk.gd")
		if walk != null:
			walk.call("run_dev", so, self)


## Dev: stands Lumi by a place of the land and turns the camera to it. Returns the place.
##   --ochre-land-goto=WHAT[,back_m[,side_m[,nth]]]   WHAT: camp, machine, drill, conveyor, curio,
##   road, pylon, culvert, stores, shack, or a prop kind (OchreHinterProps.KINDS); the nth nearest
##   the home depot; back_m toward the road (or its front), side_m to the right of that.
func _dev_goto(so: Node, spec: String = "") -> Vector3:
	var a: PackedStringArray = (spec if spec != "" else DevHooks.get_s("ochre-land-goto", "camp")).split(",")
	var back: float = float(a[1]) if a.size() > 1 else 16.0
	var side_m: float = float(a[2]) if a.size() > 2 else 0.0
	var nth: int = int(a[3]) if a.size() > 3 else 0
	var lumi: Node3D = so.get("w").get("patch")
	var home: Vector3 = hub_dirs[0]
	var spot: Array = nearest_kind(a[0], home) if OchreHinterProps.KINDS.has(a[0]) else []
	if spot.is_empty():
		var pl: Array = places(a[0], home)
		if pl.size() > nth:
			spot = pl[nth]
	if spot.is_empty():
		print("[ochre-land] goto: no %s" % a[0])
		return Vector3.ZERO
	var d: Vector3 = spot[0]
	var to: Vector3 = (spot[1] as Vector3).normalized()
	var at: Vector3 = _off(d, to * back + d.cross(to).normalized() * side_m)
	var look: Vector3 = d - at
	look = (look - at * look.dot(at)).normalized()
	print("[ochre-land] goto %s: %.0f m from home, start-site metres %s" % [a[0], hub_dirs[0].angle_to(d) * terrain.R, str(site_m(at))])
	if lumi != null and lumi.has_method("place_on_sphere"):
		lumi.call("place_on_sphere", at * (terrain.R + terrain.height(at) + 0.6), look)
		var cam: Object = so.get("cam")
		if cam != null:
			cam.call("reset_frame", look)
			cam.call("snap")
	return d


## Dev (rendered): several stills from one load.
##   --ochre-land-tour="camp,20,4,0;dozer_blade,7,1,0;camp,60,0,0,90" --ochre-land-tour-out=/abs/prefix
##   [--ochre-land-tour-wait=70]   each stop as --ochre-land-goto, with a fifth number: a height in
##   metres for a view from the air (a camera of its own that high above Lumi, looking at the place).
## Saves <prefix>_<n>.png and quits. With --ochre-land-hide the same stops without the land (a
## "before" picture).
func _dev_tour(so: Node) -> void:
	var stops: PackedStringArray = DevHooks.get_s("ochre-land-tour", "camp").split(";")
	var out: String = DevHooks.get_s("ochre-land-tour-out", "screenshots/ochre_land_tour")
	var wait_s: float = DevHooks.get_f("ochre-land-tour-wait", 70.0)
	var air: Camera3D = null
	for i: int in stops.size():
		var a: PackedStringArray = stops[i].split(",")
		var d: Vector3 = _dev_goto(so, stops[i])
		if d == Vector3.ZERO:
			continue
		var h: float = float(a[4]) if a.size() > 4 else 0.0
		if air != null:
			air.queue_free()
			air = null
		if h > 0.0:
			var lumi: Node3D = so.get("w").get("patch")
			air = Camera3D.new()
			air.fov = 60.0
			air.far = 6000.0
			add_child(air)
			var eye: Vector3 = lumi.global_position + lumi.global_position.normalized() * h
			air.look_at_from_position(eye, d * (terrain.R + terrain.height(d)), eye.normalized())
			air.make_current()
		await get_tree().create_timer(wait_s, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
		print("[ochre-land] tour %d saved %s_%d.png (%s)" % [i, out, i, stops[i]])
		print("[ochre-land] tour %d %s; whole picture: %d triangles, %d draw calls" % [i, drawn_line(),
			get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## Start-site metres (x east, z south; as --orbit-spawn=x,z) of a direction.
func site_m(dir: Vector3) -> Vector2:
	var f: Basis = SphereGrid.frame(hub_dirs[0])
	var rel: Vector3 = dir * terrain.R - hub_dirs[0] * terrain.R
	return Vector2(rel.dot(f.x), rel.dot(f.z)).snappedf(1.0)
