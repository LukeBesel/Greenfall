extends Node3D
## [rime] The land between Rime's bases: an abandoned core-mining moon worth crossing.
##   RimeOutskirts.build(host, ctx) -> Node3D   (planet/planets/rime/hooks.gd calls it once when
##   the globe is ready; ctx: planet, grid, terrain, cells, hubs, seed, keep_out, focus)
## What the player gets:
##   the heat main: an insulated pipeline on steel trestles from base to base. The bases are
##     joined as one tree (the shortest set of runs that reaches every base), so any pipe followed
##     far enough leads to every base, Melt Works included. It winds a little, never a ruled line.
##     Every 250 m or so a valve station with a lamp; at each base it drops into the ground.
##   the snowcat trail beside it: flagged marker poles on alternate sides, a lane the junk keeps
##     off, and what the crews left along it: fuel and cargo sledges, drum pallets, a snowcat
##     frozen into a drift, and an ice camp halfway along every run (a hut or two on skids, a drum
##     fire ring, a sledge, a lamp).
##   the open ice away from the trail: fields of ice spires, pressure ridges of shoved-up slabs,
##     and lone survey drill pylons.
##   what stands alone (rime_land.gd): rock crags and tall horns, glacier blocks, ice arches and the
##     mine's worn-out works. A ring of them round every base and a line beside every run, so there is
##     always something on the near horizon, more of them out where no pipe runs, and glacier blocks and
##     ridges frozen into the lakes. Boulders between. Snow at their feet is as sooty as the ground
##     until it is clean; then lichen shows on the rock.
##   warmth: where the ground round a lamp or valve has been cleaned, the lamp is lit and the
##     valve breathes a little steam. Nothing else moves.
## Cost: every kind is one baked mesh in one MultiMesh, filled for the ring round Lumi and
## refilled when Lumi has moved REBUILD_M (far trestles and pipe are bare low-poly stand-ins).
## The pipeline is planned once over a few frames; the open ice is decided a chunk at a time
## under a per-frame budget and cached. Box colliders only within COLLIDE_M of Lumi. Footprints
## and the trail's lane go into the junk keep-out. Nothing stands within HUB_FREE_M of a base
## except the pipe's own end, HUB_END_M out; trestle legs are 3 m apart with 3 m of headroom, so
## the pipe is never a wall.
## Members the shared code may use, as planet/sites/hinterland.gd: signal keep_out_late(cells),
## is_track_cell(cell), ensure_decided(cell).

const SELF_PATH := "res://planet/planets/rime/rime_outskirts.gd"
const Land := preload("res://planet/planets/rime/rime_land.gd")
const Trails := preload("res://planet/planets/rime/rime_trails.gd")
const ICE_SHADER := preload("res://planet/planets/rime/rime_outskirts_ice.gdshader")

const VIEW_M: float = 520.0        # props and the open ice
const VIEW_LINE_M: float = 1000.0  # the pipeline (a guide line, also from the air)
const NEAR_M: float = 230.0        # past this the pipeline is drawn with its stand-ins
const POLE_M: float = 330.0
const PROP_M: float = 300.0        # huts, sledges, snowcats, drums, lamps (many surfaces each: near only)
const COLLIDE_M: float = 60.0
const REBUILD_M: float = 40.0
const LATE_KEEP_M: float = 110.0
const HUB_END_M: float = 72.0      # the pipe ends this far from a base's centre
const HUB_FREE_M: float = 125.0    # nothing else nearer a base than this
const SPAN_M: float = 9.0          # trestle spacing
const PIPE_H: float = 3.7          # pipe centre above the ground
const PIPE_R: float = 0.42
const TRACK_OFF: float = 9.5       # the trail's centre, to the right of the pipe
const VALVE_EVERY: int = 28
const BUDGET_US: int = 3000
const WATER: int = 5

const ROUTE_M: float = 18.0        # the router's station spacing along a run
const ROUTE_STEP_M: float = 6.0    # one sideways step of the router
const ROUTE_STEPS: int = 20        # steps either side: a detour of up to 120 m

enum {K_TRESTLE, K_PIPE, K_TRESTLE_FAR, K_PIPE_FAR, K_PIER, K_VALVE, K_RISER, K_POLE, K_LAMP, K_LENS_OFF, K_LENS_ON,
	K_HUT_A, K_HUT_B, K_FIRE, K_SLEDGE_FUEL, K_SLEDGE_CARGO, K_SNOWCAT, K_DRUMS, K_PYLON,
	K_SPIRE_A, K_SPIRE_B, K_SPIRE_C, K_SLAB_A, K_SLAB_B, K_SLAB_C, K_DRIFT, K_POND,
	K_CRAG_A, K_CRAG_B, K_CRAG_C, K_HORN_A, K_HORN_B, K_BERG_A, K_BERG_B, K_ARCH, K_ROCKS_A, K_ROCKS_B,
	K_DERRICK, K_TANKS, K_CUTTER, K_DOME, K_BOXES, K_SPARE, K_FENCE, K_COUNT}
const NAMES: PackedStringArray = ["Trestle", "Pipe", "TrestleFar", "PipeFar", "Pier", "Valve", "Riser", "Pole", "Lamp", "LensOff", "LensOn",
	"HutA", "HutB", "FireRing", "SledgeFuel", "SledgeCargo", "Snowcat", "Drums", "Pylon",
	"SpireA", "SpireB", "SpireC", "SlabA", "SlabB", "SlabC", "Drift", "Pond",
	"CragA", "CragB", "CragC", "HornA", "HornB", "BergA", "BergB", "Arch", "RocksA", "RocksB",
	"Derrick", "Tanks", "Cutter", "Dome", "Boxes", "SparePipe", "Fence"]
const HUT_SIZE := Vector3(4.4, 2.3, 3.0)

## What stands alone between the bases (rime_land.gd): kind -> [metres from its middle to its edge, how
## uneven the ground under it may be, how far off it is drawn, how far to the next of its kind].
const LAND: Dictionary = {
	K_CRAG_A: [9.0, 4.0, 520.0, 240.0], K_CRAG_B: [8.0, 4.0, 520.0, 240.0], K_CRAG_C: [9.0, 4.0, 520.0, 240.0],
	K_HORN_A: [8.0, 5.0, 900.0, 260.0], K_HORN_B: [8.0, 5.0, 900.0, 260.0],
	K_BERG_A: [8.0, 4.0, 520.0, 220.0], K_BERG_B: [8.5, 4.0, 520.0, 220.0], K_ARCH: [8.0, 2.4, 520.0, 420.0],
	K_DERRICK: [6.5, 2.4, 900.0, 560.0], K_TANKS: [7.5, 2.4, 520.0, 420.0], K_CUTTER: [12.0, 2.4, 520.0, 480.0],
	K_DOME: [8.5, 2.2, 520.0, 480.0], K_BOXES: [6.5, 2.2, 420.0, 360.0], K_SPARE: [6.0, 2.0, 360.0, 360.0],
}
const LAND_TALL: Array[int] = [K_HORN_A, K_HORN_B, K_DERRICK]
const LAND_NEAR: Array[int] = [K_CRAG_A, K_BERG_A, K_CRAG_B, K_ARCH, K_BERG_B, K_CRAG_C]
const LAND_WORKS: Array[int] = [K_BOXES, K_CUTTER, K_TANKS, K_DOME, K_SPARE]
const LAND_FAR_M: float = 120.0    # past this the heavy ones are drawn with a simpler version
const SMALL_M: float = 240.0       # boulders

signal keep_out_late(cells: PackedInt32Array)
signal rebuilt

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var keep_out: YardKeepOut
var hub_dirs: Array[Vector3] = []
var seed_value: int = 4471
var focus: Node3D
var R: float = 1.0
var stats: Dictionary = {"edges": 0, "pipe_m": 0, "trestles": 0, "camps": 0, "roadside": 0, "chunks": 0, "scatter": 0, "plan_ms": 0.0, "mesh_ms": 0.0, "decide_ms": 0.0, "rebuilds": 0, "last_ms": 0, "drawn": 0, "line_near_hub": 0, "piers": 0, "wet_straight": 0, "detours": 0, "camps_moved": 0, "camps_dropped": 0}

var _edges: Array[Dictionary] = []
var _edge_at: int = 0
var _planned: bool = false
var _mesh_jobs: Array[Callable] = []
var _meshes_done: bool = false
var _mm: Array[MultiMeshInstance3D] = []
var _shadow: Dictionary = {}       # kind -> MultiMeshInstance3D: its shadow caster (one surface, near Lumi only)
var _dev_warm: bool = false
var _col: Dictionary = {}          # kind -> Array of [offset: Vector3, size: Vector3]
var _line: Dictionary = {}         # chunk -> Array of [kind, Transform3D, cell]
var _scat: Dictionary = {}         # chunk -> Array of [kind, Transform3D, cell]
var _lanes: Dictionary = {}        # chunk -> Array of [Transform3D, Rect2]
var _done: Dictionary = {}         # chunk -> true (open ice decided, keep-out registered)
var _track: Dictionary = {}        # cell -> true: the trail runs through it
var _line_cells: Dictionary = {}   # cell -> true: pipe, trail or camp
var _warm_cells: Dictionary = {}   # cell -> true: a lamp or valve reads its junk
var _pending := PackedInt32Array()
var _pending_at: int = 0
var _last_pos := Vector3.INF
var _body: StaticBody3D
var _body_pos := Vector3.INF
var _late := PackedInt32Array()
var _ensuring: bool = false
var _warm_dirty: bool = false
var _warm_wait: float = 0.0
var _valves_near: Array = []       # [Transform3D, cell] within reach of the steam
var _steam: Array[CPUParticles3D] = []
var _zone := FastNoiseLite.new()
var _angle := FastNoiseLite.new()
var _land_at: int = 0              # bases and runs whose surroundings are planned
var _land: Array = []              # [direction, kind, radius] of what stands alone
var _far: Dictionary = {}          # kind -> MultiMeshInstance3D: its simpler far version
var _drawn_cells: Dictionary = {}  # rock and ice kinds: the hex of each drawn one, in drawing order
var _far_cells: Dictionary = {}    # the same for the far versions
var _land_dirty: bool = false
var _land_wait: float = 0.0
var _site: RimeHubSite             # a scratch site: lends the bases' own builders, never in the tree
var _scratch: Node3D


static func build(host: Node3D, ctx: Dictionary) -> Node3D:
	if host == null or ctx.get("grid") == null or ctx.get("terrain") == null or ctx.get("cells") == null:
		return null
	var n: Node3D = (load(SELF_PATH) as GDScript).new()
	n.name = "RimeOutskirts"
	host.add_child(n)
	n.call("setup", ctx)
	var trails := Trails.new()  # marks in the loose snow behind Lumi and the robots
	trails.setup(ctx)
	n.add_child(trails)
	print("[rimeout] built: %d runs between %d bases" % [(n.get("_edges") as Array).size(), (n.get("hub_dirs") as Array).size()])
	return n


func setup(ctx: Dictionary) -> void:
	grid = ctx["grid"]
	terrain = ctx["terrain"]
	cells = ctx["cells"]
	keep_out = ctx.get("keep_out") as YardKeepOut
	focus = ctx.get("focus") as Node3D
	seed_value = int(ctx.get("seed", 4471))
	for h: Variant in ctx.get("hubs", []):
		hub_dirs.append((h as Vector3).normalized())
	R = terrain.R
	_zone.seed = seed_value + 911
	_zone.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_zone.frequency = 1.0 / 520.0
	_angle.seed = seed_value + 912
	_angle.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_angle.frequency = 1.0 / 700.0
	_body = StaticBody3D.new()
	_body.name = "Colliders"
	add_child(_body)
	_plan_tree()
	_queue_meshes()
	if not cells.cell_changed.is_connected(_on_cell_changed):
		cells.cell_changed.connect(_on_cell_changed)
	_dev_warm = DevHooks.has("rimeout-warm")  # dev: every lamp lit and every valve steaming (to look at them)
	if DevHooks.has("rimeout-report"):  # dev: --rimeout-report prints the stats and where things are, each time the land is redrawn
		rebuilt.connect(_dev_report)


func _dev_report() -> void:
	print("[rimeout] ", stats)
	if focus != null and is_instance_valid(focus) and not hub_dirs.is_empty():
		print("[rimeout] nearest (as --orbit-spawn=x,z): ", debug_nearest(hub_dirs[0], focus.global_position))


func _exit_tree() -> void:
	if _site != null and is_instance_valid(_site):
		_site.free()
	if _scratch != null and is_instance_valid(_scratch):
		_scratch.free()


# --- The pipeline's plan --------------------------------------------------------------------

## The runs: a minimum spanning tree over the bases (great-circle metres), grown from base 0.
func _plan_tree() -> void:
	var n: int = hub_dirs.size()
	if n < 2:
		_planned = true
		return
	var in_tree: Array[bool] = []
	var best: Array[float] = []
	var from: Array[int] = []
	for i: int in n:
		in_tree.append(false)
		best.append(INF)
		from.append(-1)
	best[0] = 0.0
	for step: int in n:
		var pick: int = -1
		for i: int in n:
			if not in_tree[i] and (pick < 0 or best[i] < best[pick]):
				pick = i
		in_tree[pick] = true
		if from[pick] >= 0:
			var a: Vector3 = hub_dirs[from[pick]]
			var b: Vector3 = hub_dirs[pick]
			var len_m: float = a.angle_to(b) * R
			if len_m > HUB_END_M * 2.0 + SPAN_M * 6.0 and not a.cross(b).is_zero_approx():
				_edges.append({"a": from[pick], "b": pick, "A": a, "axis": a.cross(b).normalized(), "len": len_m,
					"ph": float(hash([seed_value, from[pick], pick]) & 0xFFFF) / 65535.0 * TAU})
		for i: int in n:
			if not in_tree[i]:
				var d: float = hub_dirs[pick].angle_to(hub_dirs[i]) * R
				if d < best[i]:
					best[i] = d
					from[i] = pick
	stats["edges"] = _edges.size()


## The run's sideways wander (m) at s metres from its first base: none near either end.
func _wander(e: Dictionary, s: float) -> float:
	var ln: float = e["len"]
	var taper: float = smoothstep(HUB_END_M, HUB_END_M + 160.0, s) * smoothstep(HUB_END_M, HUB_END_M + 160.0, ln - s)
	return (15.0 * sin(s / 150.0 + float(e["ph"])) + 6.0 * sin(s / 61.0 + float(e["ph"]) * 2.3)) * taper + _detour(e, s)


## The run's detour round open water (m, to the right) at s metres along: see _route.
func _detour(e: Dictionary, s: float) -> float:
	var off: PackedFloat32Array = e.get("off", PackedFloat32Array())
	if off.is_empty():
		return 0.0
	var t: float = clampf((s - HUB_END_M) / float(e["off_m"]), 0.0, float(off.size() - 1))
	var k: int = mini(int(t), off.size() - 2)
	return lerpf(off[k], off[k + 1], smoothstep(0.0, 1.0, t - float(k)))


func _wet(d: Vector3, hint: int = -1) -> bool:
	return cells.state[grid.cell_at_from(d, hint) if hint >= 0 else grid.cell_at(d)] == WATER


## Routes run e round open water. The run is cut into stations ROUTE_M apart; each may stand up
## to ROUTE_STEPS sideways steps off the plain line, one step more or less than its neighbour
## (so the line bends gently). The cheapest chain wins: a station on water costs a great deal,
## one beside water or on another base's ground a fair bit, a sideways step a little. So the
## line goes round a pond or along a shore where a short detour exists, and where water has to
## be crossed it crosses at the narrowest place within reach (those spans get piers). It reads
## the ground it is given: nothing is tied to a place on the globe.
func _route(e: Dictionary) -> void:
	e["off"] = PackedFloat32Array()
	var ln: float = e["len"]
	var m: int = maxi(2, int(ceil((ln - HUB_END_M * 2.0) / ROUTE_M)))
	var sm: float = (ln - HUB_END_M * 2.0) / float(m)
	var hint: int = grid.cell_at(_dir(e, HUB_END_M))
	var hint0: int = hint
	var any: bool = false
	for k: int in m + 1:
		hint = grid.cell_at_from(_dir(e, HUB_END_M + sm * k), hint)
		if cells.state[hint] == WATER:
			stats["wet_straight"] += 1
			any = true
		else:
			for o: int in grid.neighbors(hint):
				if cells.state[o] == WATER:
					any = true
	if not any:
		return
	hint = hint0
	var w: int = ROUTE_STEPS * 2 + 1
	var cost := PackedFloat32Array()
	cost.resize(w)
	cost.fill(INF)
	cost[ROUTE_STEPS] = 0.0
	var back: Array[PackedByteArray] = []
	var wet := PackedByteArray()
	wet.resize(w)
	var own_a: Vector3 = hub_dirs[int(e["a"])]
	var own_b: Vector3 = hub_dirs[int(e["b"])]
	for k: int in range(1, m + 1):
		var s: float = HUB_END_M + sm * k
		var reach: int = mini(mini(k, m - k), ROUTE_STEPS)  # (both ends stand on the plain line)
		hint = grid.cell_at_from(_dir(e, s), hint)
		for sgn: int in [1, -1]:
			var h2: int = hint
			for a: int in range(0 if sgn == 1 else 1, reach + 3):
				var j: int = a * sgn
				if absi(j) > ROUTE_STEPS:
					break
				var d: Vector3 = _dir(e, s, j * ROUTE_STEP_M)
				h2 = grid.cell_at_from(d, h2)
				var v: int = 1 if cells.state[h2] == WATER else 0
				if v == 0 and (cells.has_flag(h2, SphereCells.F_SITE) or cells.has_flag(h2, SphereCells.F_HUB)) \
						and own_a.angle_to(d) * R > HUB_FREE_M and own_b.angle_to(d) * R > HUB_FREE_M:
					v = 2  # another base's ground
				wet[j + ROUTE_STEPS] = v
		var nxt := PackedFloat32Array()
		nxt.resize(w)
		nxt.fill(INF)
		var bk := PackedByteArray()
		bk.resize(w)
		for j: int in range(-reach, reach + 1):
			var ji: int = j + ROUTE_STEPS
			var node: float = 0.03 * absf(j)
			if wet[ji] == 1:
				node += 1000.0
			elif wet[ji] == 2:
				node += 400.0
			else:
				for dj: int in [-2, -1, 1, 2]:
					if ji + dj >= 0 and ji + dj < w and wet[ji + dj] == 1:
						node += 60.0 / absf(dj)
			for dj: int in [0, -1, 1]:
				var pi: int = ji + dj
				if pi < 0 or pi >= w or cost[pi] == INF:
					continue
				var cst: float = cost[pi] + node + (0.0 if dj == 0 else 0.8)
				if cst < nxt[ji]:
					nxt[ji] = cst
					bk[ji] = pi
		cost = nxt
		back.append(bk)
	var path := PackedFloat32Array()
	path.resize(m + 1)
	var at: int = ROUTE_STEPS
	var moved: bool = false
	for k: int in range(m, 0, -1):
		path[k] = float(at - ROUTE_STEPS) * ROUTE_STEP_M
		moved = moved or at != ROUTE_STEPS
		at = back[k - 1][at]
	if not moved:
		return
	var off := PackedFloat32Array()
	off.resize(m + 1)
	for k: int in range(1, m):  # (ease the steps into a curve)
		off[k] = (path[k - 1] + path[k] * 2.0 + path[k + 1]) * 0.25
	e["off_m"] = sm
	e["off"] = off
	stats["detours"] += 1


## Unit direction s metres along run e, `lat` metres to the right of the pipe.
func _dir(e: Dictionary, s: float, lat: float = 0.0) -> Vector3:
	var axis: Vector3 = e["axis"]
	var p: Vector3 = (e["A"] as Vector3).rotated(axis, s / R)
	return (p - axis * ((_wander(e, s) + lat) / R)).normalized()


func _fwd(e: Dictionary, s: float) -> Vector3:
	return (e["axis"] as Vector3).cross((e["A"] as Vector3).rotated(e["axis"], s / R)).normalized()


## A ground frame at d: y up, z along `fwd` (flattened), turned `yaw` about up.
static func _frame(d: Vector3, fwd: Vector3, yaw: float = 0.0) -> Basis:
	var z: Vector3 = (fwd - d * fwd.dot(d)).normalized()
	var b := Basis(d.cross(z).normalized(), d, z)
	return b.rotated(d, yaw) if yaw != 0.0 else b


func _ground(d: Vector3, lift: float = 0.0) -> Vector3:
	return d * (R + terrain.height(d) + lift)


func _add(store: Dictionary, kind: int, xf: Transform3D, cell: int) -> void:
	var ch: int = grid.cell_chunk[cell]
	if not store.has(ch):
		store[ch] = []
	(store[ch] as Array).append([kind, xf, cell])


## Something standing beside the trail of run e: s metres along, lat metres right of the pipe.
func _put(e: Dictionary, kind: int, s: float, lat: float, yaw: float, sink: float = 0.0, tilt := Vector3.ZERO) -> int:
	var d: Vector3 = _dir(e, s, lat)
	var c: int = grid.cell_at(d)
	if cells.state[c] == WATER:
		return -1
	var b: Basis = _frame(d, _fwd(e, s), yaw)
	if tilt != Vector3.ZERO:
		b = b * Basis.from_euler(tilt)
	_add(_line, kind, Transform3D(b, _ground(d, -sink)), c)
	_line_cells[c] = true
	return c


func _lamp(e: Dictionary, s: float, lat: float) -> void:
	var c: int = _put(e, K_LAMP, s, lat, 0.0)
	if c >= 0:
		_warm_cells[c] = true
		for o: int in grid.neighbors(c):
			_warm_cells[o] = true


func _plan_edge(e: Dictionary) -> void:
	var ln: float = e["len"]
	_route(e)
	var n: int = maxi(4, int(round((ln - HUB_END_M * 2.0) / SPAN_M)))
	var span: float = (ln - HUB_END_M * 2.0) / float(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, int(e["a"]), int(e["b"]), 77])
	var dirs := PackedVector3Array()
	var hs := PackedFloat32Array()
	for i: int in n + 1:
		var d: Vector3 = _dir(e, HUB_END_M + span * i)
		dirs.append(d)
		hs.append(terrain.height(d))
	var tops := PackedVector3Array()
	for i: int in n + 1:
		var h: float = (hs[maxi(i - 1, 0)] + hs[i] * 2.0 + hs[mini(i + 1, n)]) * 0.25
		tops.append(dirs[i] * (R + maxf(h, hs[i] - 0.4) + PIPE_H))
	var valve_at: int = rng.randi_range(6, VALVE_EVERY - 1)
	var hint: int = grid.cell_at(dirs[0])
	var prev_track := Vector3.ZERO
	var want_valve: bool = false
	for i: int in n + 1:
		var s: float = HUB_END_M + span * i
		var d: Vector3 = dirs[i]
		hint = grid.cell_at_from(d, hint)
		var c: int = hint
		_line_cells[c] = true
		var wet: bool = cells.state[c] == WATER
		if not wet:  # a leg is 1.5 m out: a frame at the water's edge is a pier too
			wet = _wet(_dir(e, s, 2.5), c) or _wet(_dir(e, s, -2.5), c)
		if i % VALVE_EVERY == valve_at:
			want_valve = true
		for third: Vector3 in hub_dirs:
			if third.angle_to(d) * R < HUB_END_M - 2.0:
				stats["line_near_hub"] += 1
		var along: Vector3 = tops[mini(i + 1, n)] - tops[maxi(i - 1, 0)]
		var fb: Basis = _frame(d, along)
		if i == 0 or i == n:
			_add(_line, K_RISER, Transform3D(fb if i == 0 else fb.rotated(d, PI), tops[i]), c)
		elif wet:
			_add(_line, K_PIER, Transform3D(fb, tops[i]), c)
			stats["piers"] += 1
		elif want_valve and i < n - 2:
			want_valve = false
			_add(_line, K_VALVE, Transform3D(fb, tops[i]), c)
			_warm_cells[c] = true
			for o: int in grid.neighbors(c):
				_warm_cells[o] = true
			_lamp(e, s + 1.2, 4.2)
		else:
			_add(_line, K_TRESTLE, Transform3D(fb, tops[i]), c)
			stats["trestles"] += 1
		if i < n:
			var seg: Vector3 = tops[i + 1] - tops[i]
			var z: Vector3 = seg.normalized()
			var x: Vector3 = d.cross(z).normalized()
			_add(_line, K_PIPE, Transform3D(Basis(x, z.cross(x), z * seg.length()), tops[i]), c)
		# The trail: a lane the junk keeps off, flagged poles on alternate sides every third span.
		var td: Vector3 = _dir(e, s, TRACK_OFF)
		var tc: int = grid.cell_at_from(td, c)
		_track[tc] = true
		_line_cells[tc] = true
		var tp: Vector3 = _ground(td)
		if i > 0:
			var lane: Vector3 = tp - prev_track
			var lch: int = grid.cell_chunk[tc]
			if not _lanes.has(lch):
				_lanes[lch] = []
			(_lanes[lch] as Array).append([Transform3D(_frame((prev_track).normalized(), lane), prev_track), Rect2(-1.6, 0.0, 3.2, lane.length())])
		prev_track = tp
		if i % 3 == 1:
			_put(e, K_POLE, s, TRACK_OFF + (3.3 if (i / 3) % 2 == 0 else -3.3), rng.randf() * TAU, 0.0, Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)))
	stats["pipe_m"] += int(ln - HUB_END_M * 2.0)
	# Ice camps: halfway along; a long run has two, at the thirds.
	var camps: Array[float] = [0.5]
	if ln >= 1700.0:
		camps = [0.34, 0.67]
	var busy: Array[float] = []
	for f: float in camps:
		var cs: float = snappedf(ln * f + rng.randf_range(-40.0, 40.0), 1.0)
		# A camp stands on firm ground: the nearest stretch of the trail that has it.
		var found: bool = false
		for shift: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 130.0, -130.0, 180.0, -180.0, 240.0, -240.0]:
			var s3: float = cs + shift
			if s3 < HUB_FREE_M + 40.0 or s3 > ln - HUB_FREE_M - 40.0:
				continue
			if _camp_dry(e, s3):
				if shift != 0.0:
					stats["camps_moved"] += 1
				busy.append(s3)
				_camp(e, s3, rng)
				found = true
				break
		if not found:
			stats["camps_dropped"] += 1
	# What the crews left along the trail, every 170 to 300 m, clear of the camps.
	var s2: float = HUB_FREE_M + rng.randf_range(40.0, 160.0)
	while s2 < ln - HUB_FREE_M - 30.0:
		var clear: bool = true
		for b2: float in busy:
			if absf(b2 - s2) < 70.0:
				clear = false
		if clear:
			_roadside(e, s2, rng)
		s2 += rng.randf_range(170.0, 300.0)


func _camp_dry(e: Dictionary, s: float) -> bool:
	for p: Vector2 in [Vector2(0, 15), Vector2(11.5, 16.5), Vector2(4.5, 7), Vector2(-9.5, 11), Vector2(-3, 19.5), Vector2(1, 4.2), Vector2(0, 0), Vector2(0, 24), Vector2(-16, 6)]:
		if _wet(_dir(e, s + p.x, TRACK_OFF + p.y)):
			return false
	return true


## An ice camp beyond the trail: a hut or two with their doors to the trail, a drum fire ring,
## a sledge, a lamp at the trail's edge and a short flag line.
func _camp(e: Dictionary, s: float, rng: RandomNumberGenerator) -> void:
	var out: float = TRACK_OFF
	var c0: int = _put(e, K_HUT_A if rng.randf() < 0.5 else K_HUT_B, s, out + 15.0, PI * 0.5 + rng.randf_range(-0.12, 0.12), 0.1)
	if c0 < 0:
		return
	if rng.randf() < 0.6:
		_put(e, K_HUT_B if rng.randf() < 0.5 else K_HUT_A, s + 11.5, out + 16.5, PI * 0.5 + rng.randf_range(0.1, 0.35), 0.1)
	_put(e, K_FIRE, s + 4.5, out + 7.0, rng.randf() * TAU)
	_put(e, K_SLEDGE_CARGO if rng.randf() < 0.6 else K_SLEDGE_FUEL, s - 9.5, out + 11.0, rng.randf_range(-0.5, 0.5), 0.05)
	if rng.randf() < 0.5:
		_put(e, K_DRUMS, s - 3.0, out + 19.5, rng.randf() * TAU)
	_lamp(e, s + 1.0, out + 4.2)
	for k: int in 3:
		_put(e, K_POLE, s - 16.0 - k * 4.0, out + 6.0 + k * 3.5, rng.randf() * TAU)
	stats["camps"] += 1


func _roadside(e: Dictionary, s: float, rng: RandomNumberGenerator) -> void:
	var lat: float = TRACK_OFF + rng.randf_range(7.5, 10.0)
	var roll: float = rng.randf()
	if roll < 0.22:
		_put(e, K_SNOWCAT, s, lat, rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0), 0.32, Vector3(deg_to_rad(rng.randf_range(-3.0, 3.0)), 0, deg_to_rad(rng.randf_range(3.0, 7.0))))
	elif roll < 0.46:
		_put(e, K_SLEDGE_FUEL, s, lat, rng.randf_range(-0.4, 0.4), 0.08)
	elif roll < 0.7:
		_put(e, K_SLEDGE_CARGO, s, lat, rng.randf_range(-0.4, 0.4), 0.08)
		if rng.randf() < 0.5:
			_put(e, K_DRUMS, s + 7.6, lat + 1.0, rng.randf() * TAU)  # (a clear walk between it and the sledge)
	elif roll < 0.88:
		_put(e, K_DRUMS, s, lat, rng.randf() * TAU)
	else:
		_put(e, K_PYLON, s, lat + 6.0, rng.randf() * TAU)
	stats["roadside"] += 1


func _plan_all() -> void:
	var t0: int = Time.get_ticks_usec()
	while _edge_at < _edges.size():
		_plan_edge(_edges[_edge_at])
		_edge_at += 1
	while _land_at < hub_dirs.size() + _edges.size():
		_plan_land(_land_at)
		_land_at += 1
	_planned = true
	stats["plan_ms"] += float(Time.get_ticks_usec() - t0) / 1000.0


# --- What stands alone ------------------------------------------------------------------------

## The land round base i, or beside run i - bases. Round a base: a near belt of the mine's old works and
## of rock and ice, that closes the view from its yard, and tall ones behind that show over the near horizon. Beside a run:
## something every 120 to 170 m on alternate sides, a tall one now and then further out.
func _plan_land(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, i, 501])
	if i < hub_dirs.size():
		var h: Vector3 = hub_dirs[i]
		var f: Basis = SphereGrid.frame(h)
		var turn: float = rng.randf() * TAU
		var next: Array[int] = [rng.randi() % LAND_WORKS.size(), rng.randi() % LAND_NEAR.size(), rng.randi() % LAND_TALL.size()]
		for k: int in 21:
			var belt: int = k % 3
			var deck: Array[int] = [LAND_WORKS, LAND_NEAR, LAND_TALL][belt]
			for attempt: int in 6:
				var a: float = turn + TAU * (k + rng.randf_range(-0.4, 0.4)) / 21.0
				var m: float = [rng.randf_range(155.0, 250.0), rng.randf_range(175.0, 310.0), rng.randf_range(290.0, 420.0)][belt]
				var d: Vector3 = (h * cos(m / R) + (f.x * cos(a) + f.z * sin(a)) * sin(m / R)).normalized()
				var took: int = _stand_one(d, deck, next[belt], rng)
				if took >= 0:
					next[belt] = took + 1
					break
		return
	var e: Dictionary = _edges[i - hub_dirs.size()]
	var ln: float = e["len"]
	var s: float = HUB_FREE_M + rng.randf_range(60.0, 120.0)
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	var at: int = rng.randi() % LAND_NEAR.size()
	var n: int = 0
	while s < ln - HUB_FREE_M - 50.0:
		for attempt: int in 4:
			var lat: float = side * rng.randf_range(44.0, 85.0) + (TRACK_OFF if side > 0.0 else 0.0)
			var took: int = _stand_one(_dir(e, s + rng.randf_range(-18.0, 18.0), lat), LAND_WORKS if n % 3 == 1 else LAND_NEAR, at, rng)
			if took >= 0:
				at = took + 1
				break
		if n % 2 == 0:
			for attempt: int in 4:
				if _stand_one(_dir(e, s + rng.randf_range(-50.0, 50.0), -side * rng.randf_range(120.0, 210.0)), LAND_TALL, rng.randi() % 3, rng) >= 0:
					break
		# Snow fences on the pipe's other side, two or three panels end to end.
		if n % 2 == 1:
			var fs: float = s + 40.0
			for k: int in rng.randi_range(2, 3):
				if fs + k * 10.1 < ln - HUB_FREE_M - 20.0:
					_put(e, K_FENCE, fs + k * 10.1, -13.0, -PI * 0.5)
		side = -side
		n += 1
		s += rng.randf_range(120.0, 170.0)


## Stands the first of `deck` (from place `from` on) that suits the ground at d. Returns its place in the
## deck, or -1 when nothing may stand here.
func _stand_one(d: Vector3, deck: Array[int], from: int, rng: RandomNumberGenerator) -> int:
	var c: int = grid.cell_at(d)
	# Its middle goes to the corner of three hexes, so no hex is lost under it.
	var nb: PackedInt32Array = grid.neighbors(c)
	var one: int = nb[0]
	var two: int = -1
	for o: int in nb:
		if grid.centers[o].dot(d) > grid.centers[one].dot(d):
			one = o
	for o: int in grid.neighbors(one):
		if nb.has(o) and (two < 0 or grid.centers[o].dot(d) > grid.centers[two].dot(d)):
			two = o
	if two < 0:
		return -1
	d = (grid.centers[c] + grid.centers[one] + grid.centers[two]).normalized()
	var hub_m: float = _hub_m(d)
	for o: int in grid.cells_around(c, 2):
		if cells.state[o] == WATER or cells.has_flag(o, SphereCells.F_SITE) or cells.has_flag(o, SphereCells.F_HUB) or _line_cells.has(o):
			return -1
	var f: Basis = SphereGrid.frame(d)
	var lo: float = INF
	var hi: float = -INF
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var y: float = terrain.height((d + (f.x * cos(a) + f.z * sin(a)) * (6.0 / R)).normalized())
		lo = minf(lo, y)
		hi = maxf(hi, y)
	for step: int in deck.size():
		var at: int = (from + step) % deck.size()
		var kind: int = deck[at]
		var info: Array = LAND[kind]
		if hi - lo > float(info[1]) or hub_m < HUB_FREE_M + 12.0 + float(info[0]):
			continue
		var clear: bool = true
		for o: Array in _land:
			var m: float = (o[0] as Vector3).angle_to(d) * R
			if m < float(o[2]) + float(info[0]) + 8.0 or (int(o[1]) == kind and m < float(info[3])):
				clear = false
				break
		if not clear:
			continue
		var works: bool = kind >= K_DERRICK
		var sc: float = rng.randf_range(0.95, 1.05) if works else rng.randf_range(0.85, 1.18)
		# Rock and ice lie along the wind, their drifts to leeward; the works stand as they were left.
		var yaw: float = rng.randf() * TAU if works else _wind(d) + rng.randf_range(-0.3, 0.3)
		var b: Basis = f.rotated(d, yaw) * Basis.from_scale(Vector3(sc, sc * (1.0 if works else rng.randf_range(0.9, 1.15)), sc))
		_add(_line, kind, Transform3D(b, d * (R + lerpf(lo, terrain.height(d), 0.5))), grid.cell_at(d))
		_land.append([d, kind, info[0]])
		for o: int in grid.cells_around(c, 1):
			_line_cells[o] = true
		stats["land"] = int(stats.get("land", 0)) + 1
		return at
	return -1


## Which way the wind blows over the snow at d: the turn about up that lays +X along it.
func _wind(d: Vector3) -> float:
	return _angle.get_noise_3dv(d * R * 0.5) * PI


## A few boulders on an otherwise empty hex.
func _small(c: int, out: Array) -> void:
	if _hash01(c, 21) < 0.88 or _line_cells.has(c):
		return
	var d: Vector3 = grid.centers[c]
	if _hub_m(d) < HUB_FREE_M + 12.0:
		return
	for o: int in grid.neighbors(c):
		if _hash01(o, 1) >= 0.9 or cells.state[o] == WATER or _line_cells.has(o):
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, c, 22])
	var f: Basis = SphereGrid.frame(d)
	d = (d + (f.x * rng.randf_range(-3.0, 3.0) + f.z * rng.randf_range(-3.0, 3.0)) / R).normalized()
	f = SphereGrid.frame(d)
	var sc: float = rng.randf_range(0.7, 1.25)
	var kind: int = K_ROCKS_A if rng.randf() < 0.5 else K_ROCKS_B
	var up: Vector3 = d
	var hx: float = terrain.height((d + f.x * (3.0 / R)).normalized()) - terrain.height((d - f.x * (3.0 / R)).normalized())
	var hz: float = terrain.height((d + f.z * (3.0 / R)).normalized()) - terrain.height((d - f.z * (3.0 / R)).normalized())
	up = (d - f.x * (hx / 6.0) - f.z * (hz / 6.0)).normalized()
	var yaw: float = _wind(d) + rng.randf_range(-0.2, 0.2)
	out.append([kind, Transform3D(_frame(up, f.z, yaw) * Basis.from_scale(Vector3(sc, sc, sc)), _ground(d, 0.02)), c])


# --- Meshes ---------------------------------------------------------------------------------

func _queue_meshes() -> void:
	for k: int in K_COUNT:
		_mm.append(null)
	_mesh_jobs = [_m_pipeline, _m_far, _m_valve, _m_riser, _m_small, _m_hut.bind(K_HUT_A, "orange"), _m_hut.bind(K_HUT_B, "teal"),
		_m_fire, _m_sledges, _m_snowcat, _m_pylon, _m_ice]
	for k: int in range(K_CRAG_A, K_COUNT):
		_mesh_jobs.append(_m_land.bind(k))


func _ensure_site() -> RimeHubSite:
	if _site == null:
		_site = RimeHubSite.new()
		_scratch = Node3D.new()
		_site._groups["always"] = _scratch
		_site._flat.append(Vector3(0.0, 0.0, 4000.0))  # level ground under everything it builds
		_site._rng.seed = seed_value + 31
	return _site


func _b(state: String = "ruin") -> KitMesh.Builder:
	return TideProps.builder(_ensure_site(), state)


static func M(k: String) -> String:
	return TideProps.m(null, k)


## Commits a builder into kind k's MultiMesh, with the kit's materials for a ruined site baked in.
func _bake(k: int, b: KitMesh.Builder, shadow: bool, state: String = "broken", powered: bool = false, land: bool = false) -> void:
	var mi: MeshInstance3D = KitMesh.instance(b, state, powered)
	var m: ArrayMesh = mi.mesh
	for s: int in m.get_surface_count():
		var mat: Material = mi.get_surface_override_material(s)
		m.surface_set_material(s, Land.material("heap") if land and mat != null and mat.resource_name == "snow" else mat)
	mi.free()
	_set_mesh(k, m, null, shadow, land)
	for ch: Node in _scratch.get_children():  # the builders' own colliders are not wanted here
		ch.free()


func _set_mesh(k: int, mesh: Mesh, mat: Material, shadow: bool, land: bool = false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = land  # (custom data without colours draws black)
	mm.use_custom_data = land
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = NAMES[k]
	mi.multimesh = mm
	if mat != null:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	mi.visible = false
	add_child(mi)
	_mm[k] = mi
	if shadow:
		# The shadow is cast by a copy with every surface joined into one, holding only what stands
		# within the sun's shadow range of Lumi: one draw per kind, not one per surface per split
		# for everything in view.
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.mesh = _joined(mesh)
		var si := MultiMeshInstance3D.new()
		si.name = NAMES[k] + "Shadow"
		si.multimesh = sm
		si.material_override = _shadow_mat()
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		si.set_meta("no_collide", true)
		si.visible = false
		add_child(si)
		_shadow[k] = si


var _sh_mat: StandardMaterial3D


func _shadow_mat() -> StandardMaterial3D:
	if _sh_mat == null:
		_sh_mat = StandardMaterial3D.new()
		_sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _sh_mat


## Every surface of `mesh` as one surface: positions and triangles only.
static func _joined(mesh: Mesh) -> ArrayMesh:
	var pts := PackedVector3Array()
	var idx := PackedInt32Array()
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var base: int = pts.size()
		pts.append_array(v)
		if arr[Mesh.ARRAY_INDEX] != null:
			for i: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
				idx.append(base + i)
		else:
			for i: int in v.size():
				idx.append(base + i)
	var out := ArrayMesh.new()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pts
	a[Mesh.ARRAY_INDEX] = idx
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## A strip of an arc over the top of a pipe along +Z (0..1): the snow that lies on it.
static func _top_strip(r: float, half_deg: float, z0: float, z1: float) -> Array:
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	const N := 6
	for row: int in 2:
		for col: int in N + 1:
			var a: float = deg_to_rad(lerpf(-half_deg, half_deg, float(col) / N))
			var edge: float = 1.0 - 0.06 * absf(float(col) / N - 0.5) * 2.0
			pts.append(Vector3(sin(a) * r * edge, cos(a) * r * (1.0 if col > 0 and col < N else 0.985), z0 if row == 0 else z1))
			nrm.append(Vector3(sin(a), cos(a), 0.0))
			if row == 1 and col > 0:
				var d: int = pts.size() - 1
				var q: int = d - (N + 1) - 1
				idx.append_array([q, q + 1, d, q, d, d - 1])
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(Color.WHITE)
	var uvs := PackedVector2Array()
	uvs.resize(pts.size())
	return [pts, nrm, cols, uvs, idx]


const Z_UP := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))  # a +Y kit cylinder laid along +Z


## (Few surfaces on purpose: every surface of a shadow-casting batch is drawn again per shadow
## split. The pipeline's feet, saddles and snow are kit paint, so a trestle is steel + paint.)
## The trestle (an H-frame: two legs 3 m apart, a crossbeam, a saddle and clamp) and one unit
## length of the insulated pipe with snow lying on it. Origin: the pipe's centre line.
func _m_pipeline() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H * 0.5 - 1.05, 0), Vector3(0.2, PIPE_H + 1.0, 0.2), M("steel"), Vector3.ZERO, 0.03)
		TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H - 0.3, 0), Vector3(0.7, 1.2, 0.7), M("#8d8f8c"), Vector3.ZERO, 0.05)
		TideProps.pipe(a, o, bs, Vector3(sd * 1.5, -2.5, 0), Vector3(sd * 0.55, -0.62, 0), 0.05, M("steel"), 6)
		TideProps.box(a, o, bs, Vector3(sd * 1.05, -0.43, 0), Vector3(0.9, 0.07, 0.22), M("white"), Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, -0.56, 0), Vector3(3.5, 0.2, 0.26), M("steel"), Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, -0.43, 0), Vector3(0.95, 0.1, 0.5), M("slate"), Vector3.ZERO, 0.02)
	a.add(M("slate"), KitMesh.bevel_cylinder(PIPE_R + 0.045, 0.2, 0.015, 14), Transform3D(Z_UP, Vector3(0, 0, -0.1)))
	_bake(K_TRESTLE, a, true)
	_col[K_TRESTLE] = [[Vector3(-1.5, -PIPE_H * 0.5 - 0.5, 0), Vector3(0.36, PIPE_H + 1.0, 0.36)], [Vector3(1.5, -PIPE_H * 0.5 - 0.5, 0), Vector3(0.36, PIPE_H + 1.0, 0.36)]]
	var p := _b()
	p.add(M("orange"), KitMesh.bevel_cylinder(PIPE_R, 1.0, 0.001, 12), Transform3D(Z_UP, Vector3.ZERO))
	p.add(M("white"), _top_strip(PIPE_R + 0.035, 52.0, 0.0, 1.0))
	_bake(K_PIPE, p, true)
	# The pier, where a span stands in water: each leg on a round concrete caisson sunk through
	# the ice to the bed, a collar of ice frozen round it, the frame cross-braced.
	var w := _b()
	for sd: float in [-1.0, 1.0]:
		TideProps.box(w, o, bs, Vector3(sd * 1.5, -PIPE_H * 0.5 + 0.25, 0), Vector3(0.22, PIPE_H - 1.5, 0.22), M("steel"), Vector3.ZERO, 0.03)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -PIPE_H - 1.6, 0), Vector3(sd * 1.5, -PIPE_H + 1.15, 0), 0.62, M("#8d8f8c"), 12)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -PIPE_H + 1.15, 0), Vector3(sd * 1.5, -PIPE_H + 1.27, 0), 0.5, M("steel"), 12)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -PIPE_H - 0.5, 0), Vector3(sd * 1.5, -PIPE_H - 0.12, 0), 1.0, M("white"), 9)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -PIPE_H - 0.12, 0), Vector3(sd * 1.5, -PIPE_H + 0.02, 0), 0.78, M("white"), 9)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -PIPE_H + 1.3, 0), Vector3(-sd * 1.5, -0.75, 0), 0.04, M("steel"), 6)
		TideProps.pipe(w, o, bs, Vector3(sd * 1.5, -2.0, 0), Vector3(sd * 0.55, -0.62, 0), 0.05, M("steel"), 6)
		TideProps.box(w, o, bs, Vector3(sd * 1.05, -0.43, 0), Vector3(0.9, 0.07, 0.22), M("white"), Vector3.ZERO, 0.03)
	TideProps.box(w, o, bs, Vector3(0, -0.56, 0), Vector3(3.5, 0.2, 0.26), M("steel"), Vector3.ZERO, 0.03)
	TideProps.box(w, o, bs, Vector3(0, -0.43, 0), Vector3(0.95, 0.1, 0.5), M("slate"), Vector3.ZERO, 0.02)
	w.add(M("slate"), KitMesh.bevel_cylinder(PIPE_R + 0.045, 0.2, 0.015, 14), Transform3D(Z_UP, Vector3(0, 0, -0.1)))
	_bake(K_PIER, w, true)
	_col[K_PIER] = [[Vector3(-1.5, -PIPE_H * 0.5 - 0.5, 0), Vector3(1.3, PIPE_H + 1.0, 1.3)], [Vector3(1.5, -PIPE_H * 0.5 - 0.5, 0), Vector3(1.3, PIPE_H + 1.0, 1.3)]]


## Stand-ins past NEAR_M: bare legs and beam, a six-sided pipe.
func _m_far() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H * 0.5 - 1.05, 0), Vector3(0.24, PIPE_H + 1.0, 0.24), M("steel"), Vector3.ZERO, 0.0)
	TideProps.box(a, o, bs, Vector3(0, -0.56, 0), Vector3(3.5, 0.22, 0.28), M("steel"), Vector3.ZERO, 0.0)
	_bake(K_TRESTLE_FAR, a, false)
	var p := _b()
	p.add(M("orange"), KitMesh.bevel_cylinder(PIPE_R, 1.0, 0.001, 6), Transform3D(Z_UP, Vector3.ZERO))
	p.add(M("white"), _top_strip(PIPE_R + 0.05, 50.0, 0.0, 1.0))
	_bake(K_PIPE_FAR, p, false)


## A valve station: a heavier frame, flanges, a gate valve with its handwheel and a vent stack
## (where the steam shows once the ground round it is clean).
func _m_valve() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	for sd: float in [-1.0, 1.0]:
		for dz: float in [-0.7, 0.7]:
			TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H * 0.5 - 1.05, dz), Vector3(0.22, PIPE_H + 1.0, 0.22), M("steel"), Vector3.ZERO, 0.03)
			TideProps.pipe(a, o, bs, Vector3(sd * 1.5, -2.6, dz), Vector3(sd * 0.55, -0.62, dz), 0.05, M("steel"), 6)
		TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H - 0.3, 0), Vector3(0.8, 1.2, 2.2), M("#8d8f8c"), Vector3.ZERO, 0.05)
		TideProps.pipe(a, o, bs, Vector3(sd * 1.5, -1.6, -0.7), Vector3(sd * 1.5, -2.9, 0.7), 0.045, M("steel"), 6)
		TideProps.box(a, o, bs, Vector3(sd * 1.1, -0.42, 0), Vector3(0.8, 0.08, 1.5), M("white"), Vector3.ZERO, 0.03)
	for dz: float in [-0.7, 0.7]:
		TideProps.box(a, o, bs, Vector3(0, -0.56, dz), Vector3(3.5, 0.2, 0.26), M("steel"), Vector3.ZERO, 0.03)
		a.add(M("slate"), KitMesh.bevel_cylinder(PIPE_R + 0.12, 0.14, 0.02, 14), Transform3D(Z_UP, Vector3(0, 0, dz - 0.07)))
	a.add(M("ledger"), KitMesh.bevel_cylinder(PIPE_R + 0.06, 1.0, 0.03, 14), Transform3D(Z_UP, Vector3(0, 0, -0.5)))
	TideProps.pipe(a, o, bs, Vector3(0, 0.3, 0), Vector3(0, 1.05, 0), 0.2, M("ledger"), 10)
	TideProps.pipe(a, o, bs, Vector3(0, 1.05, 0), Vector3(0, 1.45, 0), 0.05, M("steel"), 6)
	TideProps.pipe(a, o, bs, Vector3(0, 1.4, 0), Vector3(0, 1.46, 0), 0.42, M("red"), 14)
	TideProps.pipe(a, o, bs, Vector3(0, 1.36, 0), Vector3(0, 1.5, 0), 0.09, M("steel"), 8)
	TideProps.pipe(a, o, bs, Vector3(0.3, 0.2, 0.45), Vector3(0.3, 2.3, 0.45), 0.07, M("steel"), 8)
	TideProps.pipe(a, o, bs, Vector3(0.3, 2.3, 0.45), Vector3(0.3, 2.42, 0.45), 0.13, M("slate"), 8)
	TideProps.box(a, o, bs, Vector3(0, -0.2, 0), Vector3(0.5, 0.5, 0.9), M("slate"), Vector3.ZERO, 0.05)
	_bake(K_VALVE, a, false)
	var legs: Array = []
	for sd: float in [-1.0, 1.0]:
		legs.append([Vector3(sd * 1.5, -PIPE_H * 0.5 - 0.5, 0), Vector3(0.5, PIPE_H + 1.0, 1.9)])
	_col[K_VALVE] = legs


## Where the main reaches a base: a last frame, an elbow down into a lagged ground box.
func _m_riser() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	# The pipe runs toward +Z from here; the elbow drops behind it (-Z).
	a.add(M("orange"), KitMesh.bevel_cylinder(PIPE_R, 0.75, 0.02, 12), Transform3D(Z_UP, Vector3(0, 0, -0.7)))
	a.add(M("slate"), KitMesh.bevel_cylinder(PIPE_R + 0.1, 0.16, 0.02, 14), Transform3D(Z_UP, Vector3(0, 0, -0.08)))
	TideProps.pipe(a, o, bs, Vector3(0, 0.1, -0.75), Vector3(0, -PIPE_H + 0.5, -0.75), PIPE_R, M("orange"), 12)
	a.add(M("orange"), KitMesh.bevel_cylinder(PIPE_R + 0.01, 0.86, 0.2, 12), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-45.0)), Vector3(0, -0.36, -0.82)))
	TideProps.pipe(a, o, bs, Vector3(0, -PIPE_H + 0.9, -0.75), Vector3(0, -PIPE_H + 1.04, -0.75), PIPE_R + 0.12, M("slate"), 14)
	TideProps.box(a, o, bs, Vector3(0, -PIPE_H + 0.3, -0.75), Vector3(1.9, 1.1, 1.9), M("#8d8f8c"), Vector3.ZERO, 0.08)
	TideProps.box(a, o, bs, Vector3(0, -PIPE_H + 0.88, -0.75), Vector3(1.7, 0.1, 1.7), M("white"), Vector3.ZERO, 0.04)
	TideProps.box(a, o, bs, Vector3(0, -PIPE_H + 0.5, 0.26), Vector3(1.0, 0.7, 0.06), "hazard", Vector3.ZERO, 0.01)
	TideProps.pipe(a, o, bs, Vector3(0.75, -PIPE_H + 0.8, -0.2), Vector3(0.75, -PIPE_H + 1.7, -0.2), 0.05, M("steel"), 6)
	TideProps.pipe(a, o, bs, Vector3(0.75, -PIPE_H + 1.66, -0.2), Vector3(0.75, -PIPE_H + 1.72, -0.2), 0.3, M("red"), 12)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(sd * 1.5, -PIPE_H * 0.5 - 1.05, 0.9), Vector3(0.2, PIPE_H + 1.0, 0.2), M("steel"), Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, -0.56, 0.9), Vector3(3.5, 0.2, 0.26), M("steel"), Vector3.ZERO, 0.03)
	a.add(M("orange"), KitMesh.bevel_cylinder(PIPE_R, 0.02, 0.001, 12), Transform3D(Z_UP, Vector3.ZERO))
	_bake(K_RISER, a, false)
	_col[K_RISER] = [[Vector3(0, -PIPE_H * 0.5 - 0.5, -0.75), Vector3(2.0, PIPE_H + 1.6, 2.0)],
		[Vector3(-1.5, -PIPE_H * 0.5 - 0.5, 0.9), Vector3(0.36, PIPE_H + 1.0, 0.36)], [Vector3(1.5, -PIPE_H * 0.5 - 0.5, 0.9), Vector3(0.36, PIPE_H + 1.0, 0.36)]]


## Marker pole with its flag, the lamp post with its lantern (lens dark or lit), a drum pallet.
func _m_small() -> void:
	var o := Vector3.ZERO
	var bs := Basis()
	var a := _b()
	TideProps.pipe(a, o, bs, Vector3(0, -0.6, 0), Vector3(0, 2.6, 0), 0.045, M("orange"), 6)
	TideProps.box(a, o, bs, Vector3(0.25, 2.36, 0), Vector3(0.46, 0.3, 0.02), M("red"), Vector3.ZERO, 0.005)
	TideProps.pipe(a, o, bs, Vector3(0, 1.5, 0), Vector3(0, 1.72, 0), 0.052, M("white"), 6)
	_bake(K_POLE, a, false)
	var l := _b()
	TideProps.pipe(l, o, bs, Vector3(0, -0.6, 0), Vector3(0, 3.3, 0), 0.075, M("timber2"), 6)
	TideProps.box(l, o, bs, Vector3(0.28, 3.12, 0), Vector3(0.7, 0.07, 0.07), M("timber2"), Vector3.ZERO, 0.01)
	TideProps.pipe(l, o, bs, Vector3(0.28, 3.12, 0), Vector3(0.52, 2.78, 0), 0.02, M("dark"), 4)
	TideProps.pipe(l, o, bs, Vector3(0.55, 2.95, 0), Vector3(0.55, 3.09, 0), 0.012, M("dark"), 4)
	TideProps.box(l, o, bs, Vector3(0.55, 2.94, 0), Vector3(0.3, 0.04, 0.3), M("dark"), Vector3.ZERO, 0.01)
	TideProps.box(l, o, bs, Vector3(0.55, 2.55, 0), Vector3(0.26, 0.04, 0.26), M("dark"), Vector3.ZERO, 0.01)
	for cx: float in [-0.11, 0.11]:
		for cz: float in [-0.11, 0.11]:
			TideProps.pipe(l, o, bs, Vector3(0.55 + cx, 2.56, cz), Vector3(0.55 + cx, 2.93, cz), 0.012, M("dark"), 4)
	TideProps.box(l, o, bs, Vector3(0, 3.37, 0), Vector3(0.2, 0.08, 0.2), M("snow"), Vector3.ZERO, 0.03)
	_bake(K_LAMP, l, false)
	_col[K_LAMP] = [[Vector3(0, 1.4, 0), Vector3(0.3, 3.8, 0.3)]]
	var off := _b()
	TideProps.box(off, o, bs, Vector3(0.55, 2.75, 0), Vector3(0.2, 0.34, 0.2), M("glass"), Vector3.ZERO, 0.02)
	_bake(K_LENS_OFF, off, false)
	var on := _b("green")
	TideProps.box(on, o, bs, Vector3(0.55, 2.75, 0), Vector3(0.2, 0.34, 0.2), M("lamp_warm"), Vector3.ZERO, 0.02)
	_bake(K_LENS_ON, on, false, "restored", true)
	var d := _b()
	RimeBases._drums(_ensure_site(), d, d, 0.0, 0.0, 4, "ledger")  # (its tipped drum too)
	_bake(K_DRUMS, d, false)
	_col[K_DRUMS] = [[Vector3(0.3, 0.3, 0.15), Vector3(2.9, 1.9, 2.5)]]


func _m_hut(k: int, paint: String) -> void:
	var a := _b()
	_ensure_site()._cabin(a, _b("green"), _b("future"), Vector3.ZERO, 0.0, HUT_SIZE, paint)
	_site._decks.clear()
	_bake(k, a, true)
	_col[k] = [[Vector3(0, 1.4, 0), Vector3(HUT_SIZE.x + 0.9, 4.4, HUT_SIZE.z + 0.4)],
		[Vector3(HUT_SIZE.x * 0.225, 0.2, HUT_SIZE.z * 0.5 + 1.4), Vector3(1.9, 1.6, 2.8)]]


## A drum fire ring: a cut-down drum on stones, crates and a plank bench round it.
func _m_fire() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	TideProps.pipe(a, o, bs, Vector3(0, 0.12, 0), Vector3(0, 0.78, 0), 0.34, M("slate"), 14)
	TideProps.pipe(a, o, bs, Vector3(0, 0.74, 0), Vector3(0, 0.8, 0), 0.3, M("dark"), 12)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.4
		TideProps.box(a, o, bs, Vector3(cos(ang) * 0.3, 0.06, sin(ang) * 0.3), Vector3(0.3, 0.16, 0.22), M("concrete"), Vector3(0, -rad_to_deg(ang), 0), 0.04)
	for k: int in 3:
		TideProps.pipe(a, o, bs, Vector3(-0.2 + k * 0.2, 0.76, -0.26), Vector3(-0.1 + k * 0.13, 0.9, 0.28), 0.035, M("timber2"), 5)
	KitProps.crate(a, Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.25, 0, 0.2)), Vector3(0.8, 0.45, 0.6), M("timber"))
	KitProps.crate(a, Transform3D(Basis(Vector3.UP, -0.9), Vector3(-0.7, 0, 1.1)), Vector3(0.7, 0.42, 0.55), M("timber2"))
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(-0.55 + sd * 0.75, 0.17, -1.2 + sd * 0.12), Vector3(0.3, 0.34, 0.3), M("timber2"), Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(-0.55, 0.38, -1.2), Vector3(2.0, 0.07, 0.34), M("timber"), Vector3(0, -9.0, 0), 0.02)
	KitProps.barrel(a, Transform3D(Basis(Vector3.UP, 1.0), Vector3(-1.35, 0, 0.1)), M("red"), true)
	_bake(K_FIRE, a, false)
	_col[K_FIRE] = [[Vector3(0, 0.3, 0), Vector3(3.4, 1.6, 3.2)]]


func _m_sledges() -> void:
	var s: RimeHubSite = _ensure_site()
	var a := _b()
	RimeBases._sledge(s, a, 0.0, 0.0, 0.0, 4.6, "fuel")
	_bake(K_SLEDGE_FUEL, a, true)
	_col[K_SLEDGE_FUEL] = [[Vector3(0, 0.8, 0.1), Vector3(2.1, 2.8, 5.0)]]
	var c := _b()
	RimeBases._sledge(s, c, 0.0, 0.0, 0.0, 3.8, "crates")
	TideProps.add_mesh(c, M("snow"), s._lumpy(2, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(0.75, 0.16, 1.3)), Vector3(0, 0.66, -0.5)))
	_bake(K_SLEDGE_CARGO, c, true)
	_col[K_SLEDGE_CARGO] = [[Vector3(0, 0.8, 0.1), Vector3(2.1, 2.8, 4.2)]]
	s._decks.clear()


## A snowcat left where it stopped: a drift has climbed one track and the bonnet, snow on the roof.
func _m_snowcat() -> void:
	var s: RimeHubSite = _ensure_site()
	var a := _b()
	s._snowcat(a, _b("green"), Vector3.ZERO, 0.0, "orange")
	TideProps.add_mesh(a, M("snow"), s._lumpy(1, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(1.5, 0.85, 2.7)), Vector3(-1.5, 0.25, 0.5)))
	TideProps.add_mesh(a, M("snow"), s._lumpy(3, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(1.9, 0.55, 1.3)), Vector3(-0.2, 0.3, 2.5)))
	TideProps.add_mesh(a, M("snow"), s._lumpy(2, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(1.0, 0.13, 1.0)), Vector3(0, 2.66, -0.62)))
	TideProps.add_mesh(a, M("snow"), s._lumpy(4, 0.25, 1.4), Transform3D(Basis.from_scale(Vector3(0.5, 0.1, 0.42)), Vector3(0, 1.6, 1.05)))
	_bake(K_SNOWCAT, a, true)
	_col[K_SNOWCAT] = [[Vector3(-0.3, 1.0, 0.3), Vector3(4.2, 3.4, 5.6)]]


## A survey drill pylon: a three-legged lattice mast over a capped bore, a winch box, a flag.
func _m_pylon() -> void:
	var a := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	TideProps.tower(a, o, bs, Vector3.ZERO, -0.5, 8.2, 1.25, 0.22, 3, M("orange"), 0.07, 1.7)
	TideProps.pipe(a, o, bs, Vector3(0, -0.4, 0), Vector3(0, 7.6, 0), 0.07, M("steel"), 8)
	TideProps.pipe(a, o, bs, Vector3(0, 0.0, 0), Vector3(0, 0.5, 0), 0.24, M("slate"), 12)
	TideProps.pipe(a, o, bs, Vector3(0, 0.5, 0), Vector3(0, 0.58, 0), 0.34, M("steel"), 12)
	TideProps.box(a, o, bs, Vector3(0, 8.3, 0), Vector3(0.6, 0.3, 0.6), M("ledger"), Vector3.ZERO, 0.04)
	TideProps.box(a, o, bs, Vector3(0, 8.48, 0), Vector3(0.56, 0.08, 0.56), M("snow"), Vector3.ZERO, 0.03)
	TideProps.pipe(a, o, bs, Vector3(0, 8.4, 0), Vector3(0, 9.5, 0), 0.025, M("steel"), 5)
	TideProps.box(a, o, bs, Vector3(0.24, 9.3, 0), Vector3(0.46, 0.3, 0.02), M("red"), Vector3.ZERO, 0.005)
	TideProps.box(a, o, bs, Vector3(0.95, 0.4, 0.5), Vector3(0.9, 0.8, 0.7), M("ledger"), Vector3(0, 20, 0), 0.06)
	TideProps.box(a, o, bs, Vector3(0.95, 0.84, 0.5), Vector3(0.84, 0.1, 0.64), M("snow"), Vector3(0, 20, 0), 0.04)
	TideProps.pipe(a, o, bs, Vector3(0.6, 0.55, 0.38), Vector3(0.05, 4.4, 0.0), 0.012, M("dark"), 4)
	_bake(K_PYLON, a, true)
	_col[K_PYLON] = [[Vector3(0.2, 3.6, 0.1), Vector3(2.9, 8.2, 2.9)]]


## Glassy ice: three faceted spires and three split floes (the bases' own floe meshes).
func _m_ice() -> void:
	var s: RimeHubSite = _ensure_site()
	var deep := ShaderMaterial.new()
	deep.shader = ICE_SHADER
	deep.set_shader_parameter("snow_top", 0.3)
	deep.set_shader_parameter("glow", 0.12)
	var frost := ShaderMaterial.new()
	frost.shader = ICE_SHADER
	frost.set_shader_parameter("rough_add", 0.3)
	for m: ShaderMaterial in [deep, frost]:
		m.set_shader_parameter("tone", 0.6)  # (toward the bases' own ice: paler and greyer in daylight)
	# A snow drift: a long low hump with a tail, lying along the wind. Soft: nothing to walk round.
	var dr := _b()
	TideProps.add_mesh(dr, M("snow"), s._lumpy(1, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(1.5, 0.42, 3.4)), Vector3(0, -0.12, 0)))
	TideProps.add_mesh(dr, M("snow"), s._lumpy(3, 0.3, 1.4), Transform3D(Basis(Vector3.UP, 0.25) * Basis.from_scale(Vector3(1.0, 0.27, 2.6)), Vector3(0.9, -0.09, 3.3)))
	_bake(K_DRIFT, dr, false, "broken", false, true)
	# A frozen pond: a pale sheet of cracked ice lying in the snow (walked over like the ground).
	var pond := ShaderMaterial.new()
	pond.shader = ICE_SHADER
	pond.set_shader_parameter("ice_col", Color(0.6, 0.78, 0.88))
	pond.set_shader_parameter("ice_deep", Color(0.2, 0.42, 0.6))
	pond.set_shader_parameter("snow_top", 0.0)
	pond.set_shader_parameter("rough_add", 0.06)
	pond.set_shader_parameter("tone", 0.25)
	pond.set_shader_parameter("flat_cracks", 1.0)
	_set_mesh(K_POND, _pond_mesh(), pond, false)
	for v: int in 3:
		_set_mesh(K_SPIRE_A + v, _spire(v), deep if v != 1 else frost, true)
		_col[K_SPIRE_A + v] = [[Vector3(0, 0.42, 0), Vector3(0.36, 1.0, 0.36)]]
		_set_mesh(K_SLAB_A + v, s._floe(v * 2 + 1), frost if v == 0 else deep, v == 0)
		_col[K_SLAB_A + v] = [[Vector3(0, -0.05, 0), Vector3(0.86, 0.8, 0.86)]]


## One of the things that stand alone (rime_land.gd), its solid slices and its far version.
func _m_land(k: int) -> void:
	var m: ArrayMesh = null
	match k:
		K_CRAG_A:
			m = Land.crag(11, Vector2(7.0, 3.6), 7.5, 5, 0.3, 0.12)
		K_CRAG_B:
			m = Land.crags([[23, Vector2(4.2, 3.2), 9.5, -2.0, 0.0, 0.4], [29, Vector2(3.4, 2.6), 5.2, 3.0, 1.0, -0.3]], 5, 0.25, 0.45)
		K_CRAG_C:
			m = Land.crags([[37, Vector2(3.6, 2.8), 4.6, -4.2, -0.6, 0.2], [41, Vector2(4.4, 3.4), 6.6, 0.6, 0.2, -0.2], [43, Vector2(2.6, 2.2), 3.2, 5.0, 0.8, 0.5]], 4, 0.45, 0.2, 28)
		K_HORN_A:
			m = Land.crags([[53, Vector2(6.4, 4.8), 26.0, 0.0, 0.0, 0.0], [59, Vector2(3.9, 3.2), 11.0, 4.6, 1.2, 0.5]], 4, 0.3, 0.8, 40)
		K_HORN_B:
			m = Land.crags([[61, Vector2(5.8, 4.8), 23.0, -1.4, 0.0, 0.3], [67, Vector2(4.4, 3.8), 14.0, 3.4, -0.6, -0.2]], 4, 0.3, 0.62, 40)
		K_BERG_A:
			m = Land.crags([[71, Vector2(5.0, 3.6), 9.0, -1.4, 0.0, 0.0], [72, Vector2(3.2, 2.8), 5.4, 3.6, 0.8, 0.4]], 2, 0.34, 0.2, 40)
		K_BERG_B:
			m = Land.crags([[73, Vector2(3.8, 3.4), 11.0, -2.4, 0.2, 0.3], [79, Vector2(3.8, 3.0), 7.2, 2.6, -0.4, -0.2]], 3, 0.3, 0.42)
		K_ARCH:
			m = Land.arch(83, 9.5, 7.0)
		K_ROCKS_A:
			m = Land.boulders(89, 5, 1.15)
		K_ROCKS_B:
			m = Land.boulders(97, 4, 0.8)
	if m != null:
		var ice: bool = k in [K_BERG_A, K_BERG_B, K_ARCH]
		m.surface_set_material(0, Land.material("ice" if ice else "rock"))
		_set_mesh(k, m, null, true, true)
		if k == K_ARCH:  # (walked through)
			_col[k] = [[Vector3(-4.75, 1.4, 0), Vector3(3.6, 5.0, 4.4)], [Vector3(4.75, 1.4, 0), Vector3(3.2, 5.0, 4.0)]]
		elif k == K_ROCKS_A or k == K_ROCKS_B:
			_col[k] = Land.solids(m, 3, 0.35, 1.2)
		else:
			_col[k] = Land.solids(m, 5, 1.0, 7.0)
		return
	var b := _b("ruin")
	var s: RimeHubSite = _ensure_site()
	match k:
		K_DERRICK:
			Land.derrick(b, s)
		K_TANKS:
			Land.tanks(b, s)
		K_CUTTER:
			Land.cutter(b, s)
		K_DOME:
			Land.dome(b, s)
		K_BOXES:
			Land.boxes(b, s)
		K_SPARE:
			Land.spare_pipe(b, s)
		K_FENCE:
			Land.fence(b, s)
	_bake(k, b, true, "broken", false, true)
	_col[k] = Land.solids(_mm[k].multimesh.mesh, 1 if k == K_FENCE else 5, 0.7, 2.0 if k == K_FENCE else 5.0)
	_far_version(k)


## Kind k's simpler version, drawn past LAND_FAR_M (a batch is drawn at one level of detail throughout).
func _far_version(k: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var full: Mesh = _mm[k].multimesh.mesh
	var m := ArrayMesh.new()
	for s: int in full.get_surface_count():
		var a: Array = full.surface_get_arrays(s)
		var tris: int = AutoLod.triangles(a)
		if tris > 60:
			var levels: Dictionary = AutoLod.lods(a)
			var edges: Array = levels.keys()
			edges.sort()
			for e: float in edges:
				if e > 0.3:  # (metres off: past this whole panels and masts vanish)
					break
				a[Mesh.ARRAY_INDEX] = levels[e]
				if AutoLod.triangles(a) * 6 < tris:
					break
		var mat: Material = full.surface_get_material(s)
		if mat != null and mat.resource_name.begins_with("paint") and a[Mesh.ARRAY_COLOR] != null:
			# Its bevels are gone, so every corner left is an edge: the paint must not chip all over.
			var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
			for i: int in cols.size():
				cols[i].r *= 0.3
			a[Mesh.ARRAY_COLOR] = cols
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, full.surface_get_format(s) & (0x1FF << Mesh.ARRAY_FORMAT_CUSTOM_BASE))
		m.surface_set_material(s, full.surface_get_material(s))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = m
	var mi := MultiMeshInstance3D.new()
	mi.name = NAMES[k] + "Far"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	mi.visible = false
	add_child(mi)
	_far[k] = mi


## A pond's sheet, radius about 1: an uneven outline, flat on top, a skirt down into the snow.
static func _pond_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8123
	const N := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for k: int in N:
		var a: float = TAU * k / N
		var r: float = 0.82 + 0.16 * sin(a * 2.0 + 0.7) + 0.07 * sin(a * 5.0) + rng.randf_range(-0.04, 0.04)
		rim.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for k: int in N:
		var a: Vector3 = rim[k]
		var b: Vector3 = rim[(k + 1) % N]
		st.set_normal(Vector3.UP)
		for p: Vector3 in [Vector3.ZERO, a, b]:
			st.add_vertex(p)
		var nrm: Vector3 = ((a + b) * 0.5).normalized()
		st.set_normal((nrm + Vector3.UP * 0.6).normalized())
		for p: Vector3 in [a, b * 1.04 + Vector3.DOWN, b, a, a * 1.04 + Vector3.DOWN, b * 1.04 + Vector3.DOWN]:
			st.add_vertex(p)
	return st.commit()


## A faceted ice spire one unit tall (its base a little under the ground), flat shaded.
static func _spire(v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5501 + v * 97
	const SIDES := 5
	var levels: Array = [[-0.12, 0.27], [0.16, 0.2], [0.5, 0.15], [0.8, 0.085]]
	var rings: Array = []
	var lean := Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
	for lv: Array in levels:
		var ring := PackedVector3Array()
		for k: int in SIDES:
			var ang: float = TAU * (k + rng.randf_range(-0.22, 0.22)) / SIDES
			var rr: float = float(lv[1]) * rng.randf_range(0.62, 1.25)
			ring.append(Vector3(cos(ang) * rr, float(lv[0]), sin(ang) * rr) + lean * float(lv[0]) * 2.0)
		rings.append(ring)
	var tip: Vector3 = Vector3(rng.randf_range(-0.05, 0.05), 1.0, rng.randf_range(-0.05, 0.05)) + lean * 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: int in rings.size() - 1:
		var r0: PackedVector3Array = rings[l]
		var r1: PackedVector3Array = rings[l + 1]
		for k: int in SIDES:
			var j: int = (k + 1) % SIDES
			for p: Vector3 in [r0[k], r1[k], r1[j], r0[k], r1[j], r0[j]]:
				st.add_vertex(p)
	var top: PackedVector3Array = rings[rings.size() - 1]
	for k: int in SIDES:
		for p: Vector3 in [top[k], tip, top[(k + 1) % SIDES]]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


# --- The open ice ---------------------------------------------------------------------------

func _hash01(c: int, salt: int) -> float:
	return float(hash([seed_value, c, salt]) & 0xFFFFFF) / float(0xFFFFFF)


func _hub_m(dir: Vector3) -> float:
	var best: float = INF
	for h: Vector3 in hub_dirs:
		best = minf(best, h.angle_to(dir) * R)
	return best


## Decides the open ice of chunk ch (once) and puts the chunk's footprints into the junk keep-out.
func _decide_chunk(ch: int) -> void:
	if _done.has(ch):
		return
	_done[ch] = true
	stats["chunks"] += 1
	var out: Array = []
	for c: int in grid.cells_in_chunk(ch):
		_decide_cell(c, out)
		if _hash01(c, 1) < 0.9 and cells.state[c] != WATER and not cells.has_flag(c, SphereCells.F_SITE) and not cells.has_flag(c, SphereCells.F_HUB):
			_small(c, out)
	out = out.filter(_outside_discs)
	if not out.is_empty():
		_scat[ch] = out
		stats["scatter"] += out.size()
	_register(ch)


## Ground a story chapter lays its ice on (tales/ice.gd): no spires, drifts or sledges within r_m of dir.
var _discs: Array[Array] = []


func clear_disc(dir: Vector3, r_m: float) -> void:
	_discs.append([dir.normalized() * R, r_m])
	for ch: int in grid.chunks_within(dir, r_m + 20.0):
		if _scat.has(ch):
			_scat[ch] = (_scat[ch] as Array).filter(_outside_discs)
	_last_pos = Vector3.INF  # drawn again without them


func _outside_discs(e: Array) -> bool:
	for disc: Array in _discs:
		if ((e[1] as Transform3D).origin.normalized() * R).distance_to(disc[0]) < float(disc[1]):
			return false
	return true


## The pipe, its trail or a camp runs within r_m of dir (nothing may be built there).
func line_near(dir: Vector3, r_m: float) -> bool:
	if not _planned:
		_plan_all()
	for c: int in grid.cells_within(dir, r_m):
		if _line_cells.has(c):
			return true
	return false


## The frozen lakes: glacier blocks caught in the ice, now and then an arch, and ridges of broken floes.
## Only well out from the shore, off bases and off the heat main's crossings.
func _lake_cell(c: int, out: Array) -> void:
	var v: float = _hash01(c, 1)
	if v < 0.94:
		return
	var d: Vector3 = grid.centers[c]
	if _hub_m(d) < HUB_FREE_M + 22.0:
		return
	for o: int in grid.cells_around(c, 2):
		if cells.state[o] != WATER or _line_cells.has(o) or cells.has_flag(o, SphereCells.F_SITE) or cells.has_flag(o, SphereCells.F_HUB) or (o != c and _hash01(o, 1) >= v):
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, c, 31])
	var f: Basis = SphereGrid.frame(d)
	var roll: float = rng.randf()
	if roll < 0.5:
		var kind: int = K_ARCH if roll < 0.07 else (K_BERG_A if roll < 0.28 else K_BERG_B)
		var sc: float = rng.randf_range(0.6, 1.25)
		var b: Basis = f.rotated(d, rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.75, 1.15), sc))
		out.append([kind, Transform3D(b, _ground(d, -terrain.water_drop)), c])
	elif roll < 0.85:
		var from: int = out.size()
		_ridge(c, d, f, rng, out)
		for i: int in range(from, out.size()):
			var xf: Transform3D = out[i][1]
			out[i][1] = Transform3D(xf.basis, xf.origin - d * terrain.water_drop)


func _decide_cell(c: int, out: Array) -> void:
	if cells.state[c] == WATER:
		_lake_cell(c, out)
		return
	if cells.has_flag(c, SphereCells.F_SITE) or cells.has_flag(c, SphereCells.F_HUB):
		return
	var v: float = _hash01(c, 1)
	if v < 0.9:
		return  # (an anchor out-rolls every cell within two rings: 50 m and more between anchors)
	var around: PackedInt32Array = grid.cells_around(c, 2)
	for o: int in around:
		if o != c and _hash01(o, 1) >= v:
			return
	var d: Vector3 = grid.centers[c]
	if _hub_m(d) < HUB_FREE_M + 12.0:
		return
	for o2: int in around:
		if _line_cells.has(o2) or cells.state[o2] == WATER:
			return
	var zone: float = _zone.get_noise_3dv(d * R)
	var roll: float = _hash01(c, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, c, 3])
	var f: Basis = SphereGrid.frame(d)
	if zone > 0.2:
		if roll < 0.62:
			_spires(c, d, f, rng, out)
		else:
			_lone(c, d, f, rng, out)
	elif zone < -0.2:
		if roll < 0.6:
			_ridge(c, d, f, rng, out)
		else:
			_lone(c, d, f, rng, out)
	elif roll < 0.07:
		out.append([K_PYLON, Transform3D(f.rotated(d, rng.randf() * TAU), _ground(d)), c])
	elif roll < 0.11:
		out.append([K_SNOWCAT, Transform3D(f.rotated(d, rng.randf() * TAU) * Basis.from_euler(Vector3(deg_to_rad(rng.randf_range(-3, 3)), 0, deg_to_rad(rng.randf_range(3, 7)))), _ground(d, -0.32)), c])
	elif roll < 0.16:
		out.append([K_SLEDGE_CARGO if roll < 0.135 else K_SLEDGE_FUEL, Transform3D(f.rotated(d, rng.randf() * TAU), _ground(d, -0.08)), c])
	elif roll < 0.24:
		_spires(c, d, f, rng, out, true)
	elif roll < 0.5:
		_drifts(c, d, f, rng, out)
	elif roll < 0.62:
		_pond(c, d, f, rng, out)
	else:
		_lone(c, d, f, rng, out)


## Far from bases and the heat main: a crag, a horn or a glacier block, seldom something the mine left,
## so there is always one on the horizon to walk towards.
func _lone(c: int, d: Vector3, f: Basis, rng: RandomNumberGenerator, out: Array) -> void:
	for o: int in grid.cells_around(c, 2):
		if cells.has_flag(o, SphereCells.F_SITE) or cells.has_flag(o, SphereCells.F_HUB):
			return
	var roll: float = rng.randf()
	var kind: int
	if roll < 0.36:
		kind = K_HORN_A if roll < 0.18 else K_HORN_B
	elif roll < 0.84:
		kind = LAND_NEAR[rng.randi() % LAND_NEAR.size()]
	else:
		kind = [K_DERRICK, K_BOXES, K_TANKS][rng.randi() % 3]
	# (on the corner of three hexes, as in _stand_one)
	var nb: PackedInt32Array = grid.neighbors(c)
	var one: int = nb[rng.randi() % nb.size()]
	for o: int in grid.neighbors(one):
		if nb.has(o):
			d = (d + grid.centers[one] + grid.centers[o]).normalized()
			break
	f = SphereGrid.frame(d)
	var lo: float = INF
	var hi: float = -INF
	for k: int in 6:
		var a: float = TAU * k / 6.0
		var y: float = terrain.height((d + (f.x * cos(a) + f.z * sin(a)) * (6.0 / R)).normalized())
		lo = minf(lo, y)
		hi = maxf(hi, y)
	if hi - lo > float(LAND[kind][1]):
		return
	var sc: float = 1.0 if kind >= K_DERRICK else rng.randf_range(0.8, 1.2)
	var yaw: float = rng.randf() * TAU if kind >= K_DERRICK else _wind(d) + rng.randf_range(-0.3, 0.3)
	out.append([kind, Transform3D(f.rotated(d, yaw) * Basis.from_scale(Vector3(sc, sc, sc)), d * (R + lerpf(lo, terrain.height(d), 0.5))), c])


## Two to four drifts lying one way (the wind's), staggered.
func _drifts(c: int, d: Vector3, f: Basis, rng: RandomNumberGenerator, out: Array) -> void:
	var yaw: float = _angle.get_noise_3dv(d * R * 0.5) * PI
	var along: Vector3 = f.x * cos(yaw) + f.z * sin(yaw)
	for k: int in rng.randi_range(2, 4):
		var dd: Vector3 = (d + (along * rng.randf_range(-9.0, 9.0) + d.cross(along) * (k * 4.5 - 6.0 + rng.randf_range(-1.0, 1.0))) / R).normalized()
		if _wet(dd, c):
			continue
		var sc: float = rng.randf_range(0.8, 1.5)
		out.append([K_DRIFT, Transform3D(_frame(dd, along, rng.randf_range(-0.15, 0.15)) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc * rng.randf_range(0.9, 1.3))), _ground(dd)), c])


## A frozen pond, laid to the lie of the ground it is on, a hand's width proud of it (its skirt
## goes down into the snow), so uneven ground laps over an edge here and there.
func _pond(c: int, d: Vector3, f: Basis, rng: RandomNumberGenerator, out: Array) -> void:
	var r: float = rng.randf_range(3.5, 6.0)
	var hx: float = terrain.height((d + f.x * (r / R)).normalized()) - terrain.height((d - f.x * (r / R)).normalized())
	var hz: float = terrain.height((d + f.z * (r / R)).normalized()) - terrain.height((d - f.z * (r / R)).normalized())
	if absf(hx) > r * 0.16 or absf(hz) > r * 0.16:
		return  # (a pond lies on level ground)
	var up: Vector3 = (d - f.x * (hx / (2.0 * r)) - f.z * (hz / (2.0 * r))).normalized()
	var b: Basis = _frame(up, f.z, rng.randf() * TAU) * Basis.from_scale(Vector3(r, 0.6, r * rng.randf_range(0.75, 1.0)))
	out.append([K_POND, Transform3D(b, _ground(d, 0.08)), c])


## A stand of spires: one tall core with shorter ones leaning out of its foot (they touch, so
## there is no gap to wedge into). small: a lone pair on the open snow.
func _spires(c: int, d: Vector3, f: Basis, rng: RandomNumberGenerator, out: Array, small: bool = false) -> void:
	var h0: float = rng.randf_range(2.6, 4.2) if small else rng.randf_range(4.5, 9.5)
	var w0: float = h0 * rng.randf_range(0.62, 0.8) + 1.0
	var core: Vector3 = _ground(d)
	out.append([K_SPIRE_A + rng.randi() % 3, Transform3D(f.rotated(d, rng.randf() * TAU) * Basis.from_scale(Vector3(w0, h0, w0)), core), c])
	var n: int = 1 if small else rng.randi_range(2, 4)
	var a0: float = rng.randf() * TAU
	for k: int in n:
		var ang: float = a0 + TAU * k / n + rng.randf_range(-0.4, 0.4)
		var h: float = h0 * rng.randf_range(0.3, 0.62)
		var w: float = h * rng.randf_range(0.7, 0.9) + 0.8
		var dist: float = (w0 + w) * 0.2
		var dd: Vector3 = (d + (f.x * cos(ang) + f.z * sin(ang)) * (dist / R)).normalized()
		var b: Basis = f.rotated(d, rng.randf() * TAU)
		b = Basis((f.x * sin(ang) - f.z * cos(ang)).normalized(), rng.randf_range(0.1, 0.3)) * b
		out.append([K_SPIRE_A + rng.randi() % 3, Transform3D(b * Basis.from_scale(Vector3(w, h, w)), _ground(dd, -0.1)), c])


## A pressure ridge: a short row of slabs shoved up on edge, overlapping, along the ice's grain.
func _ridge(c: int, d: Vector3, f: Basis, rng: RandomNumberGenerator, out: Array) -> void:
	var yaw: float = _angle.get_noise_3dv(d * R) * PI + rng.randf_range(-0.25, 0.25)
	var along: Vector3 = f.x * cos(yaw) + f.z * sin(yaw)
	var n: int = rng.randi_range(4, 7)
	for k: int in n:
		var t: float = (float(k) - (n - 1) * 0.5) * 2.1
		var side: float = rng.randf_range(-0.5, 0.5)
		var dd: Vector3 = (d + (along * t + d.cross(along) * side) / R).normalized()
		var mid: float = 1.0 - absf(float(k) - (n - 1) * 0.5) / float(n)
		var sz := Vector3(rng.randf_range(2.6, 4.2), rng.randf_range(0.5, 0.9), rng.randf_range(2.0, 3.2)) * (0.7 + 0.6 * mid)
		var b: Basis = _frame(dd, along, rng.randf_range(-0.35, 0.35)) * Basis.from_euler(Vector3(deg_to_rad(rng.randf_range(28.0, 62.0) * (1.0 if k % 2 == 0 else -1.0)), 0, deg_to_rad(rng.randf_range(-14.0, 14.0))))
		out.append([K_SLAB_A + rng.randi() % 3, Transform3D(b * Basis.from_scale(sz), _ground(dd, -0.25)), c])


## The collider boxes of an entry: [Transform3D (no scale), size].
func _boxes(e: Array) -> Array:
	var tpl: Variant = _col.get(e[0])
	if tpl == null:
		return []
	var xf: Transform3D = e[1]
	var sc: Vector3 = xf.basis.get_scale()
	var ob: Basis = xf.basis.orthonormalized()
	var out: Array = []
	for t: Array in tpl:
		out.append([Transform3D(ob, xf * (t[0] as Vector3)), (t[1] as Vector3) * sc])
	return out


func _register(ch: int) -> void:
	if keep_out == null:
		return
	var items: Array = []
	var near: bool = false
	var fpos: Vector3 = focus.global_position if focus != null and is_instance_valid(focus) and focus.is_inside_tree() else Vector3.INF
	for store: Dictionary in [_line, _scat]:
		for e: Array in store.get(ch, []):
			if int(e[0]) == K_TRESTLE or int(e[0]) == K_LAMP or int(e[0]) == K_PIER:
				continue  # legs and posts: junk may lie round them
			for bx: Array in _boxes(e):
				var sz: Vector3 = bx[1]
				items.append([bx[0], Rect2(-sz.x * 0.5, -sz.z * 0.5, sz.x, sz.z)])
				if fpos != Vector3.INF and (bx[0] as Transform3D).origin.distance_to(fpos) < LATE_KEEP_M:
					near = true
	if not items.is_empty():
		keep_out.add_world("rimeout%d" % ch, items)
	var lanes: Array = _lanes.get(ch, [])
	if not lanes.is_empty():
		keep_out.add_world("rimelane%d" % ch, lanes, true)
		if fpos != Vector3.INF and not near:
			for ln: Array in lanes:
				if (ln[0] as Transform3D).origin.distance_to(fpos) < LATE_KEEP_M:
					near = true
					break
	if near and not _ensuring:
		for c: int in grid.cells_in_chunk(ch):
			if (grid.centers[c] * fpos.length()).distance_to(fpos) < LATE_KEEP_M:
				_late.append(c)


# --- For the shared code (as planet/sites/hinterland.gd) -------------------------------------

## The snowcat trail runs through this cell: no junk mounds on it.
func is_track_cell(c: int) -> bool:
	if not _planned:
		_plan_all()
	return _track.has(c)


## Decides cell c's surroundings now (before junk is laid there).
func ensure_decided(c: int) -> void:
	if grid == null:
		return
	if not _planned:
		_plan_all()
	_ensuring = true
	_decide_chunk(grid.cell_chunk[c])
	for o: int in grid.neighbors(c):
		_decide_chunk(grid.cell_chunk[o])
	_ensuring = false


## Everything in view of the focus is decided and drawn.
func is_settled() -> bool:
	return _planned and _meshes_done and _last_pos != Vector3.INF and _pending_at >= _pending.size()


## Entries ([kind, Transform3D, cell]) of the chunks within r_m of dir (checks and previews).
func entries_near(dir: Vector3, r_m: float) -> Array:
	var out: Array = []
	for ch: int in grid.chunks_within(dir, r_m):
		out.append_array(_line.get(ch, []))
		out.append_array(_scat.get(ch, []))
	return out


## Dev: the nearest thing of each kind within r_m of `from`: its distance, its place as start-site
## metres (x east, z south; --orbit-spawn=x,z) from the unit direction `origin`, and its world
## point (--spot-probe=x,y,z).
func debug_nearest(origin: Vector3, from: Vector3, r_m: float = 700.0) -> String:
	var f: Basis = SphereGrid.frame(origin)
	var best: Dictionary = {}
	for e: Array in entries_near(from.normalized(), r_m):
		var p: Vector3 = (e[1] as Transform3D).origin
		var d: float = p.distance_to(from)
		var nm: String = NAMES[int(e[0])]
		if not best.has(nm) or d < float(best[nm][0]):
			best[nm] = [int(d), "%d,%d" % [int(p.dot(f.x)), int(p.dot(f.z))], "%.1f,%.1f,%.1f" % [p.x, p.y, p.z]]
	return str(best)


func collider_boxes(e: Array) -> Array:
	return _boxes(e)


# --- Streaming ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	if not _planned:
		while _edge_at < _edges.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
			_plan_edge(_edges[_edge_at])
			_edge_at += 1
		while _edge_at >= _edges.size() and _land_at < hub_dirs.size() + _edges.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
			_plan_land(_land_at)
			_land_at += 1
		_planned = _edge_at >= _edges.size() and _land_at >= hub_dirs.size() + _edges.size()
		stats["plan_ms"] += float(Time.get_ticks_usec() - t0) / 1000.0
		return
	if not _meshes_done:
		if _mesh_jobs.is_empty():
			_meshes_done = true
			_site.free()
			_scratch.free()
			_site = null
			_scratch = null
		else:
			(_mesh_jobs.pop_front() as Callable).call()
			stats["mesh_ms"] += float(Time.get_ticks_usec() - t0) / 1000.0
		return
	if focus == null or not is_instance_valid(focus) or not focus.is_inside_tree():
		return
	var pos: Vector3 = focus.global_position
	if _pending_at < _pending.size():
		while _pending_at < _pending.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
			_decide_chunk(_pending[_pending_at])
			_pending_at += 1
		stats["decide_ms"] += float(Time.get_ticks_usec() - t0) / 1000.0
		if not _late.is_empty():
			var late: PackedInt32Array = _late
			_late = PackedInt32Array()
			keep_out_late.emit(late)
		if _pending_at >= _pending.size():
			_rebuild(pos)
		return
	if _last_pos == Vector3.INF or pos.distance_to(_last_pos) > REBUILD_M:
		_last_pos = pos
		_pending = grid.chunks_within(pos.normalized(), VIEW_M)
		_pending_at = 0
		return
	if _body_pos == Vector3.INF or pos.distance_to(_body_pos) > 10.0:
		_colliders(pos)
	if _land_dirty:
		_land_wait -= delta
		if _land_wait <= 0.0:
			_tell_clean()
	if _warm_dirty:
		_warm_wait -= delta
		if _warm_wait <= 0.0:
			_warm_dirty = false
			_rebuild(pos)


func _on_cell_changed(c: int) -> void:
	if not _land_dirty:
		_land_dirty = true
		_land_wait = 1.0
	if _warm_cells.has(c) and not _warm_dirty:
		_warm_dirty = true
		_warm_wait = 1.5


## Most of the ground round cell c is clean: its lamp is lit, its valve steams.
func _warm(c: int) -> bool:
	if _dev_warm:
		return true
	var clean: int = 0 if cells.is_dirty(c) else 1
	var nb: PackedInt32Array = grid.neighbors(c)
	for o: int in nb:
		if not cells.is_dirty(o):
			clean += 1
	return clean * 2 > nb.size() + 1


func _rebuild(pos: Vector3) -> void:
	var t0: int = Time.get_ticks_msec()
	var lists: Array = []
	for k: int in K_COUNT:
		lists.append([])
	var view2: float = VIEW_M * VIEW_M
	var line2: float = VIEW_LINE_M * VIEW_LINE_M
	var near2: float = NEAR_M * NEAR_M
	var pole2: float = POLE_M * POLE_M
	var prop2: float = PROP_M * PROP_M
	_valves_near.clear()
	_drawn_cells.clear()
	_far_cells.clear()
	var small2: float = SMALL_M * SMALL_M
	for ch: int in grid.chunks_within(pos.normalized(), VIEW_LINE_M):
		for e: Array in _line.get(ch, []):
			var xf: Transform3D = e[1]
			var d2: float = xf.origin.distance_squared_to(pos)
			var k: int = e[0]
			if k == K_PIPE or k == K_TRESTLE or k == K_PIER:
				if d2 > line2:
					continue
				if d2 < near2:
					(lists[k] as Array).append(xf)
				else:
					(lists[K_PIPE_FAR if k == K_PIPE else K_TRESTLE_FAR] as Array).append(xf)
			elif k == K_POLE:
				if d2 < pole2:
					(lists[k] as Array).append(xf)
			elif LAND.has(k):
				var see: float = LAND[k][2]
				if d2 < see * see:
					(lists[k] as Array).append(xf)
					_note_cell(k, e[2])
			elif d2 < prop2 or (d2 < view2 and (k == K_VALVE or k == K_RISER or k == K_PYLON)):
				(lists[k] as Array).append(xf)
				_note_cell(k, e[2])
				if k == K_LAMP:
					(lists[K_LENS_ON if _warm(e[2]) else K_LENS_OFF] as Array).append(xf)
				elif k == K_VALVE and d2 < 140.0 * 140.0 and _warm(e[2]):
					_valves_near.append([d2, xf])
		if _done.has(ch):
			for e2: Array in _scat.get(ch, []):
				var k3: int = e2[0]
				if (e2[1] as Transform3D).origin.distance_squared_to(pos) < (small2 if k3 >= K_CRAG_A and not LAND.has(k3) else (view2 if k3 >= K_PYLON else prop2)):
					(lists[k3] as Array).append(e2[1])
					_note_cell(k3, e2[2])
	var drawn: int = 0
	var surfaces: int = 0
	var per_kind: Dictionary = {}
	var sh_m: float = float([35.0, 55.0, 80.0, 120.0][clampi(int(Settings.quality), 0, 3)]) + REBUILD_M + 12.0
	var shadows: int = 0
	for k2: int in K_COUNT:
		var mi: MultiMeshInstance3D = _mm[k2]
		if mi == null:
			continue
		var xfs: Array = lists[k2]
		if _far.has(k2):
			var close: Array = []
			var off: Array = []
			var close_c := PackedInt32Array()
			var off_c := PackedInt32Array()
			var all_c: PackedInt32Array = _drawn_cells.get(k2, PackedInt32Array())
			for i: int in xfs.size():
				if (xfs[i] as Transform3D).origin.distance_squared_to(pos) < LAND_FAR_M * LAND_FAR_M:
					close.append(xfs[i])
					close_c.append(all_c[i])
				else:
					off.append(xfs[i])
					off_c.append(all_c[i])
			_drawn_cells[k2] = close_c
			_far_cells[k2] = off_c
			var fi: MultiMeshInstance3D = _far[k2]
			fi.multimesh.instance_count = off.size()
			for i: int in off.size():
				fi.multimesh.set_instance_transform(i, off[i])
			fi.visible = not off.is_empty()
			drawn += off.size()
			xfs = close
		var mm: MultiMesh = mi.multimesh
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		mi.visible = not xfs.is_empty()
		drawn += xfs.size()
		if not xfs.is_empty():
			surfaces += mm.mesh.get_surface_count()
			per_kind[NAMES[k2]] = "%dx%d" % [xfs.size(), mm.mesh.get_surface_count()]
		if _shadow.has(k2):
			var si: MultiMeshInstance3D = _shadow[k2]
			var near: Array = []
			for xf2: Transform3D in xfs:
				if xf2.origin.distance_squared_to(pos) < sh_m * sh_m:
					near.append(xf2)
			si.multimesh.instance_count = near.size()
			for i: int in near.size():
				si.multimesh.set_instance_transform(i, near[i])
			si.visible = not near.is_empty()
			shadows += 1 if not near.is_empty() else 0
	_tell_clean()
	_place_steam()
	stats["drawn"] = drawn
	stats["surfaces"] = surfaces
	stats["shadow_draws"] = shadows
	stats["kinds"] = per_kind
	stats["rebuilds"] += 1
	stats["last_ms"] = Time.get_ticks_msec() - t0
	_colliders(pos)
	rebuilt.emit()


func _note_cell(k: int, c: int) -> void:
	if k >= K_CRAG_A or k == K_DRIFT:
		if not _drawn_cells.has(k):
			_drawn_cells[k] = PackedInt32Array()
		var l: PackedInt32Array = _drawn_cells[k]
		l.append(c)
		_drawn_cells[k] = l


## Tells each drawn rock, block of ice and drift how much of the ground round it is clean.
func _tell_clean() -> void:
	_land_dirty = false
	for k: int in _drawn_cells:
		if _mm[k] != null:
			_tell_batch(_mm[k].multimesh, _drawn_cells[k])
	for k: int in _far_cells:
		_tell_batch((_far[k] as MultiMeshInstance3D).multimesh, _far_cells[k])


func _tell_batch(mm: MultiMesh, l: PackedInt32Array) -> void:
	if mm.instance_count == l.size():
		for i: int in l.size():
			var clean: float = 0.0 if cells.is_dirty(l[i]) else 1.0
			var nb: PackedInt32Array = grid.neighbors(l[i])
			for o: int in nb:
				clean += 0.0 if cells.is_dirty(o) else 1.0
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(1.0 if _dev_warm else clean / (nb.size() + 1.0), 1.0 if cells.state[l[i]] == WATER else 0.0, 0, 0))


## A breath of steam at the vent of up to two warm valve stations near Lumi.
func _place_steam() -> void:
	stats["steam"] = mini(_valves_near.size(), 2)
	_valves_near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i: int in 2:
		if i >= _valves_near.size():
			if i < _steam.size():
				_steam[i].emitting = false
			continue
		if i >= _steam.size():
			_steam.append(_new_steam())
		var xf: Transform3D = _valves_near[i][1]
		_steam[i].global_transform = Transform3D(xf.basis.orthonormalized(), xf * Vector3(0.3, 2.5, 0.45))
		_steam[i].emitting = true


func _new_steam() -> CPUParticles3D:
	var st := CPUParticles3D.new()
	st.name = "ValveSteam"
	st.amount = 14
	st.lifetime = 5.5
	st.local_coords = true
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	st.emission_sphere_radius = 0.08
	st.direction = Vector3.UP
	st.spread = 10.0
	st.gravity = Vector3(0.12, 0.2, 0)
	st.initial_velocity_min = 0.45
	st.initial_velocity_max = 0.75
	st.scale_amount_min = 1.3
	st.scale_amount_max = 2.6
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.75))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	m.albedo_color = Color(0.96, 0.98, 1.0, 0.6)
	q.material = m
	st.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.35))
	cr.add_point(Vector2(1, 1.0))
	st.scale_amount_curve = cr
	st.emitting = false
	add_child(st)
	return st


## Box colliders for what stands within COLLIDE_M of Lumi (one body).
func _colliders(pos: Vector3) -> void:
	_body_pos = pos
	for ch: Node in _body.get_children():
		ch.free()
	var lim2: float = COLLIDE_M * COLLIDE_M
	for chunk: int in grid.chunks_within(pos.normalized(), COLLIDE_M + 12.0):
		for store: Dictionary in [_line, _scat]:
			for e: Array in store.get(chunk, []):
				if (e[1] as Transform3D).origin.distance_squared_to(pos) > lim2 or not _col.has(e[0]):
					continue
				for bx: Array in _boxes(e):
					var cs := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = bx[1]
					cs.shape = box
					cs.transform = bx[0]
					if int(e[0]) == K_RISER and box.size.x > 1.5:
						cs.add_to_group(&"view_wall")  # the ground box and its pipe: right behind Lumi it filled the picture
					_body.add_child(cs)
