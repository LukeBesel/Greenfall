extends Node3D
## The track of Engine Nine on the globe (docs/planets/ANVIL_CHAPTERS.md): the shed with three sidings
## at Roundhouse End, 2.0 km to Kiln Street with its loop and platform, 3.1 km to Slagback Quarry with
## the turntable and five garden tracks. It gives rail_line.gd its tracks and joins, stands what belongs
## beside the rails, streams the track near Lumi and keeps the rails free.
##
## THE WAY. Every base is level out to 82 m and its own things end at 58 m, so each yard lies on that
## ring or on the even ground just past it, given below in the base's own metres (x east, z south).
## Between the bases the track runs down the middle that AnvilOutskirts leaves free (side 0). Straights
## and arcs only, no arc tighter than MIN_R. Heights: the ground as it is drawn (mesh_ground), evened
## out over a few metres. Rail tops lie RAIL over it.
##
##   "main"          the shed (0 m), Roundhouse End, Kiln Street, Slagback Quarry, the neck behind it
##   "A" "B" "C"     the sidings, 0 m at the buffer; they branch off behind an engine that faces the main line
##   "loop"          at Kiln Street, left of the main line, with the potters' platform beyond it
##   "spur"          at the quarry, a dead end left of the main line: the wrong way at the second signal
##   "turn"          from the turntable (0 m) up to the main line; the train backs down it from the neck
##   "garden_0".."4" 0 m at the buffer, the far end on the turntable
##
## The way over the turntable bends in its middle (up to 30 degrees): there the deck turns under the
## wagon (ride()). Everywhere else the track runs on without a kink.
##
## THE RAILS STAY FREE. A lane (LANE_HALF to each side) is cleared in lengths of SEG_M: at once in the
## yards, and by plough() on the way. The junk in it is pushed aside within its own hex. So a hex keeps
## all its junk: nothing is paid, nothing counts as cleaned, and a save needs only the list of cleared
## lengths (to_state). Their ground is in the junk keep-out, so junk laid later keeps off it. Heaps and
## wrecks on the lane go. Wild plants and planting keep off it too (grows_at, Garden._paving).

const SITE_SHED: int = 17
const SITE_KILN: int = 12
const SITE_QUARRY: int = 4

const RAIL: float = 0.32          # rail top over the ground
const MIN_R: float = 30.0         # the tightest arc
const STEP_WAY: float = 4.0       # points of the track on the way, in yards and in arcs
const STEP_YARD: float = 2.0
const STEP_ARC: float = 1.0
const SMOOTH_M: float = 2.6       # heights are evened out over this much track

# Roundhouse End: the shed's end of the track, its heading (degrees, 0 east, 90 south), the straight.
const SHED_AT := Vector2(-62.0, 88.0)
const SHED_HEAD: float = -14.0
const SHED_LEN: float = 116.0
const SHED_R: float = 40.0        # the bends from there onto the way
## id -> [metres of the points on the main line, offset (+ right), start of the siding, radius of its arcs]
const SIDINGS: Dictionary = {"A": [78.0, -6.0, 17.0, 30.0], "B": [93.0, 6.0, 18.0, 30.0], "C": [108.0, 12.0, 20.0, 30.0]}
const WAY_FROM: float = 128.0     # the free middle between the bases begins this far from their middles
# Kiln Street: the straight lies square to this bearing from the base's middle, this far out. So it runs
# between two rows of hexes there: the potters' brick stacks (foundry_jobs.gd) stand in hex middles.
const KILN_BEAR: float = -64.0
const KILN_OUT: float = 65.2
const KILN_BACK: float = 48.0
const KILN_LEN: float = 102.0
const KILN_FROM: float = 150.0    # the track leaves the way here, round the base's ruined outpost that stands on it
const KILN_ASIDE: float = -10.0
const LOOP: Array[float] = [4.0, 98.0, -6.0]  # from, to (metres of the straight), offset
# Slagback Quarry: a straight north of the base, the neck at its end, the turntable north of the straight.
const QUARRY_AT := Vector2(-40.0, -77.0)
const QUARRY_LEN: float = 96.0
const NECK_LEN: float = 56.0
const TURN_AT: float = 96.0       # the turntable's points, metres of the straight
const TURN_MID := Vector2(-14.0, -110.0)
const TURN_HEAD: float = 190.0    # the way a train backs onto the turntable
const TURN_STRAIGHT: float = 9.0
const GARDENS: Array[float] = [-30.0, -15.0, 0.0, 15.0, 30.0]
const GARDEN_LEN: float = 30.0
const SPUR: Array[float] = [4.0, -7.0, 14.0]  # points on the straight, offset, straight past the bend

const TABLE_D: float = 10.0       # the turntable
const SHED_MID: float = 5.6       # metres of the main line in the middle of the shed
const EDGE_M: float = 1.5         # sizes of rail_yard_props.gd: the platform's edge from the track, its top,
const PLATFORM_Y: float = 1.12
const PLATFORM_LEN: float = 26.0
const LOADER_X: float = 3.15      # its crane's post, the hook then hangs over the track; the water crane's too
const CRANE_X: float = 2.6
const LEVER_X: float = 2.15
const PIECE_M: float = 12.0       # one drawn length of track
const SHOW_M: float = 170.0
const DROP_M: float = 230.0
const STAND_M: float = 280.0      # things beside the rails are made this near
const SEG_M: float = 6.0          # one cleared length
const LANE_HALF: float = 2.4
const ASIDE_M: float = 2.6        # junk is pushed this much past the lane's edge at most
const CLEAR_US: int = 1500        # a frame's share for clearing lengths that nobody ploughs
const TOSS_S: float = 0.55

const Props := preload("res://planet/planets/anvil/rail_props.gd")

var trail: Node
var line: RefCounted              # what line_script made of the tracks, null without one
var marks: Dictionary = {}        # name -> {"track", "m"}
var stats: Dictionary = {"setup_ms": 0.0, "piece_max_ms": 0.0, "stand_max_ms": 0.0, "clear_max_ms": 0.0, "tossed": 0, "dropped": 0}
var radius: float = 0.0           # for CellVerdure: this node says where wild plants may stand

var _grid: SphereGrid
var _terrain: SphereTerrain
var _keep: YardKeepOut
var _hubs: Array = []
var _tracks: Dictionary = {}      # id -> PackedVector3Array on rail top
var _cum: Dictionary = {}         # id -> PackedFloat64Array, metres at each point
var _joins: Array[Dictionary] = []
var _gates: Dictionary = {}
var _open: bool = false
var _field: SphereField
var _view: SphereJunkView
var _globe: Object

var _pieces: Array[Dictionary] = []   # {"track", "a", "b", "mid", "node"}
var _want: Array[int] = []
var _look_t: float = 0.0
var _shown: Dictionary = {}           # index -> true
var _stands: Dictionary = {}          # name -> {"make", "args", "xf", "boxes", "node"}
var _deck: Node3D
var _deck_yaw: float = 0.0
var _deck_goal: float = 0.0
var _deck_ridden: bool = false
var _way: Dictionary = {}             # join id -> way shown

var _segs: Array[Dictionary] = []     # {"track", "k", "xf", "half"}
var _seg_from: Dictionary = {}        # track -> index of its first length
var _seg_done := PackedByteArray()
var _seg_saved := PackedByteArray()   # cleared by the plough (the yards' lengths are not saved)
var _by_cell: Dictionary = {}         # cell -> PackedInt32Array of lengths near it
var _clear_q: Array[int] = []
var _planted: Dictionary = {}         # cells whose garden slots on the lane are barred


# --- Setting up ---------------------------------------------------------------------------------

func _init() -> void:
	name = "RailLand"


## trail: foundry_trail.gd (its ctx: grid, terrain, hubs, keep_out; land; world). With a line script the
## tracks go into `line`. Nothing is seen and nothing is cleared before open().
func setup(p_trail: Node, line_script: GDScript = null) -> void:
	var t0: int = Time.get_ticks_usec()
	trail = p_trail
	var ctx: Dictionary = trail.get("ctx")
	_grid = ctx["grid"]
	_terrain = ctx["terrain"]
	_keep = ctx.get("keep_out")
	_hubs = ctx["hubs"]
	radius = _terrain.R
	_build_tracks()
	_cut()
	_plan_stands()
	if line_script != null:
		line = line_script.new()
		line.call("setup", _tracks, _joins, _terrain.R)
	# No junk heap is ever laid on a hex the track crosses (AnvilOutskirtsField.is_track_cell).
	var used: Variant = trail.get("land").get("_used") if trail.get("land") != null else null
	if used is Dictionary:
		for c: int in _by_cell:
			(used as Dictionary)[c] = true
	visible = false
	stats["setup_ms"] = float(Time.get_ticks_usec() - t0) / 1000.0


## The chapter is near: the track is there, the yards are clear. Once; after from_state() on a load.
func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	var world: Node = trail.get("world")
	if world != null:
		_field = world.get("field") as SphereField
		_view = world.get("view") as SphereJunkView
		_globe = (world.get("orbit") as Object).get("globe") if world.get("orbit") != null else null
		_bar_plants(world)
	for nm: String in _stands:
		var s: Dictionary = _stands[nm]
		if _keep != null:
			_keep.add_world("rail:" + nm, [[s["xf"], (s["ground"] as Rect2).grow(-YardKeepOut.FOOT_GROW_M)]], true)
	for i: int in _segs.size():
		if _seg_saved[i] == 1 or _in_yard(i):
			_bar_junk(i)
			_clear_q.append(i)
	var at: Vector3 = _lumi_pos()
	_clear_q.sort_custom(func(a: int, b: int) -> bool:
		return (_segs[a]["xf"] as Transform3D).origin.distance_squared_to(at) > (_segs[b]["xf"] as Transform3D).origin.distance_squared_to(at))


func is_open() -> bool:
	return _open


func tracks() -> Dictionary:
	return _tracks


func joins() -> Array:
	return _joins


func to_state() -> Dictionary:
	return {"lanes": Marshalls.raw_to_base64(_seg_saved), "v": _segs.size()}


## Before open(). A list of another length is another map's: the way is ploughed again.
func from_state(d: Dictionary) -> void:
	var b: PackedByteArray = Marshalls.base64_to_raw(str(d.get("lanes", "")))
	if b.size() == _segs.size():
		_seg_saved = b


# --- The plan of the tracks -----------------------------------------------------------------------

## A base's own ground: x east, z south, the plane its prefab stands on.
func _site_frame(site: int) -> Transform3D:
	var d: Vector3 = (_hubs[site] as Vector3).normalized()
	for s: Dictionary in _terrain.sites:
		if (s["dir"] as Vector3).dot(d) > 0.9999999:
			return _terrain.site_transform(s)
	return Transform3D(SphereGrid.frame(d), _terrain.ground(d))


static func _dir(f: Transform3D, p: Vector2) -> Vector3:
	return (f * Vector3(p.x, 0.0, p.y)).normalized()


## Where the way to another base is, `m` metres out, in this base's metres: [place, heading outward].
func _way_at(site: int, to: int, m: float) -> Array:
	var f: Transform3D = _site_frame(site)
	var up: Vector3 = f.basis.y
	var t: Vector3 = (_hubs[to] as Vector3).normalized().slide(up).normalized()
	var a: float = atan2(t.dot(f.basis.z), t.dot(f.basis.x))
	return [Vector2.from_angle(a) * tan(m / _terrain.R) * f.origin.length(), a]


static func _straight(p: Vector2, a: float, length: float, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = maxi(1, roundi(length / step))
	for i: int in range(1, n + 1):
		out.append(p + Vector2.from_angle(a) * length * i / n)
	return out


## An arc from p heading a; turn > 0 is to the right. The points after p.
static func _arc(p: Vector2, a: float, r: float, turn: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s: float = signf(turn)
	var mid: Vector2 = p + Vector2.from_angle(a + PI * 0.5 * s) * r
	var n: int = maxi(1, ceili(absf(turn) * r / STEP_ARC))
	for i: int in range(1, n + 1):
		out.append(mid - Vector2.from_angle(a + turn * i / n + PI * 0.5 * s) * r)
	return out


## Off to the side by d (+ right) with two arcs, on in the same heading.
static func _shift(p: Vector2, a: float, d: float, r: float) -> PackedVector2Array:
	var t: float = acos(1.0 - absf(d) / (2.0 * r)) * signf(d)
	var out: PackedVector2Array = _arc(p, a, r, t)
	out.append_array(_arc(out[out.size() - 1], a + t, r, -t))
	return out


static func _shift_len(d: float, r: float) -> float:
	return 2.0 * r * sin(acos(1.0 - absf(d) / (2.0 * r)))


## The shortest arc, straight, arc from one place and heading to another.
static func _link(p0: Vector2, a0: float, p1: Vector2, a1: float, r: float) -> PackedVector2Array:
	var best: float = INF
	var t0: float = 0.0
	var t1: float = 0.0
	var run: float = 0.0
	for s0: float in [1.0, -1.0]:
		for s1: float in [1.0, -1.0]:
			var c0: Vector2 = p0 + Vector2.from_angle(a0 + PI * 0.5 * s0) * r
			var c1: Vector2 = p1 + Vector2.from_angle(a1 + PI * 0.5 * s1) * r
			var d: float = c0.distance_to(c1)
			var h: float = (c1 - c0).angle()
			var l: float = d
			if s0 != s1:
				if d < 2.0 * r:
					continue
				l = sqrt(d * d - 4.0 * r * r)
				h += s0 * asin(2.0 * r / d)
			var u0: float = _turn_left(fposmod((h - a0) * s0, TAU))
			var u1: float = _turn_left(fposmod((a1 - h) * s1, TAU))
			if (u0 + u1) * r + l < best:
				best = (u0 + u1) * r + l
				t0 = u0 * s0
				t1 = u1 * s1
				run = l
	var out := PackedVector2Array([p0])
	if absf(t0) > 0.0001:
		out.append_array(_arc(p0, a0, r, t0))
	if run > 0.05:
		out.append_array(_straight(out[out.size() - 1], a0 + t0, run, STEP_YARD))
	if absf(t1) > 0.0001:
		out.append_array(_arc(out[out.size() - 1], a0 + t0, r, t1))
	return out.slice(1)


static func _turn_left(a: float) -> float:
	return 0.0 if a > TAU - 0.0001 else a


func _build_tracks() -> void:
	var main := PackedVector3Array()   # directions
	var f: Transform3D = _site_frame(SITE_SHED)
	var a: float = deg_to_rad(SHED_HEAD)
	var out: Array = _way_at(SITE_SHED, SITE_KILN, WAY_FROM)
	var plan := PackedVector2Array([SHED_AT])
	plan.append_array(_straight(SHED_AT, a, SHED_LEN, STEP_YARD))
	plan.append_array(_link(plan[plan.size() - 1], a, out[0], out[1], SHED_R))
	_lay(main, f, plan)
	_lay_way(main, SITE_SHED, SITE_KILN, KILN_FROM)

	var fk: Transform3D = _site_frame(SITE_KILN)
	var into: Array = _way_at(SITE_KILN, SITE_SHED, KILN_FROM)
	out = _way_at(SITE_KILN, SITE_QUARRY, WAY_FROM)
	var ka: float = deg_to_rad(KILN_BEAR + 90.0)
	var ks: Vector2 = Vector2.from_angle(deg_to_rad(KILN_BEAR)) * KILN_OUT - Vector2.from_angle(ka) * KILN_BACK
	plan = _shift(into[0], float(into[1]) + PI, KILN_ASIDE, 36.0)
	plan.append_array(_link(plan[plan.size() - 1], float(into[1]) + PI, ks, ka, 36.0))
	_lay(main, fk, plan)
	var kiln: int = main.size() - 1
	plan = _straight(ks, ka, KILN_LEN, STEP_YARD)
	plan.append_array(_link(plan[plan.size() - 1], ka, out[0], out[1], 40.0))
	_lay(main, fk, plan)
	_lay_way(main, SITE_KILN, SITE_QUARRY, WAY_FROM)

	var fq: Transform3D = _site_frame(SITE_QUARRY)
	into = _way_at(SITE_QUARRY, SITE_KILN, WAY_FROM)
	_lay(main, fq, _link(into[0], float(into[1]) + PI, QUARRY_AT, 0.0, 50.0))
	var quarry: int = main.size() - 1
	_lay(main, fq, _straight(QUARRY_AT, 0.0, QUARRY_LEN + NECK_LEN, STEP_YARD))
	_add_track("main", main)
	var kiln_m: float = _cum["main"][kiln]
	var quarry_m: float = _cum["main"][quarry]

	for id: String in SIDINGS:
		var o: Array = SIDINGS[id]
		var p: Vector2 = SHED_AT + Vector2.from_angle(a) * float(o[0])
		plan = PackedVector2Array([p])
		plan.append_array(_shift(p, a + PI, -float(o[1]), float(o[3])))
		plan.append_array(_straight(plan[plan.size() - 1], a + PI, float(o[0]) - _shift_len(o[1], o[3]) - float(o[2]), STEP_YARD))
		plan.reverse()
		_branch(id, f, plan, "main", float(o[0]), 1, "left" if float(o[1]) < 0.0 else "right")
	plan = PackedVector2Array([ks + Vector2.from_angle(ka) * LOOP[0]])
	plan.append_array(_shift(plan[0], ka, LOOP[2], MIN_R))
	plan.append_array(_straight(plan[plan.size() - 1], ka, LOOP[1] - LOOP[0] - 2.0 * _shift_len(LOOP[2], MIN_R), STEP_YARD))
	plan.append_array(_shift(plan[plan.size() - 1], ka, -LOOP[2], MIN_R))
	_branch("loop", fk, plan, "main", kiln_m + LOOP[0], 0, "left", kiln_m + LOOP[1])
	plan = PackedVector2Array([QUARRY_AT + Vector2(SPUR[0], 0.0)])
	plan.append_array(_shift(plan[0], 0.0, SPUR[1], 40.0))
	plan.append_array(_straight(plan[plan.size() - 1], 0.0, SPUR[2], STEP_YARD))
	_branch("spur", fq, plan, "main", quarry_m + SPUR[0], 0, "left")
	var ta: float = deg_to_rad(TURN_HEAD)
	var from: Vector2 = QUARRY_AT + Vector2(TURN_AT, 0.0)
	var edge: Vector2 = TURN_MID - Vector2.from_angle(ta) * TURN_STRAIGHT
	plan = PackedVector2Array([from])
	plan.append_array(_link(from, PI, edge, ta, 36.0))
	plan.append_array(_straight(plan[plan.size() - 1], ta, TURN_STRAIGHT, STEP_ARC))
	plan.reverse()
	_branch("turn", fq, plan, "main", quarry_m + TURN_AT, 1, "left")
	for k: int in GARDENS.size():
		plan = PackedVector2Array([TURN_MID])
		plan.append_array(_straight(TURN_MID, ta + deg_to_rad(GARDENS[k]), GARDEN_LEN, STEP_ARC))
		plan.reverse()
		_branch("garden_%d" % k, fq, plan, "turn", 0.0, 1, "right" if GARDENS[k] < 0.0 else "left")
	_place_marks(kiln_m, quarry_m)


static func _lay(out: PackedVector3Array, f: Transform3D, plan: PackedVector2Array) -> void:
	for p: Vector2 in plan:
		out.append(_dir(f, p))


## The middle of the way between two bases, from where the last yard's track met it to the next one's.
func _lay_way(out: PackedVector3Array, from: int, to: int, end_m: float) -> void:
	var dist: float = AnvilOutskirts.distance(_hubs[from], _hubs[to], _terrain.R)
	var n: int = roundi((dist - WAY_FROM - end_m) / STEP_WAY)
	for i: int in range(1, n + 1):
		var m: float = lerpf(WAY_FROM, dist - end_m, float(i) / n)
		out.append(AnvilOutskirts.place(_hubs[from], _hubs[to], {"along": m, "side": 0.0}, _terrain.R).basis.y)


func _add_track(id: String, dirs: PackedVector3Array, height: Callable = Callable()) -> void:
	var n: int = dirs.size()
	var g := PackedFloat32Array()
	var s := PackedFloat32Array()
	g.resize(n)
	s.resize(n)
	for i: int in n:
		g[i] = mesh_ground(dirs[i]).length() - _terrain.R
		s[i] = s[i - 1] + dirs[i].distance_to(dirs[i - 1]) * _terrain.R if i > 0 else 0.0
	var pts := PackedVector3Array()
	var cum := PackedFloat64Array()
	pts.resize(n)
	cum.resize(n)
	for i: int in n:
		var sum: float = 0.0
		var weight: float = 0.0
		for way: int in [-1, 1]:
			var j: int = i if way > 0 else i - 1
			while j >= 0 and j < n and absf(s[j] - s[i]) < SMOOTH_M * 3.0:
				# (a point stands for as much track as it is far from its neighbours)
				var w: float = exp(-0.5 * pow((s[j] - s[i]) / SMOOTH_M, 2.0)) * (s[mini(j + 1, n - 1)] - s[maxi(j - 1, 0)])
				sum += g[j] * w
				weight += w
				j += way
		var h: float = sum / weight
		if height.is_valid():
			h = height.call(s[i], s[n - 1], h)
		pts[i] = dirs[i] * (_terrain.R + h + RAIL)
		cum[i] = cum[i - 1] + pts[i].distance_to(pts[i - 1]) if i > 0 else 0.0
	_tracks[id] = pts
	_cum[id] = cum


## A track whose end `to_end` lies on another one at `at` metres (the loop's other end at `back`). Beside
## the points it keeps the other track's height, then goes over to its own ground's.
func _branch(id: String, f: Transform3D, plan: PackedVector2Array, from: String, at: float, to_end: int, side: String, back: float = -1.0) -> void:
	var dirs := PackedVector3Array()
	_lay(dirs, f, plan)
	var ends: Array = [[to_end, at, -1.0 if to_end == 1 else 1.0]]
	if back >= 0.0:
		ends.append([1, back, -1.0])
	if from == "turn":
		ends[0][2] = 0.0  # over the turntable, level
	var rise: float = _table_rise(dirs[0]) if id == "turn" else 0.0
	var height := func(s: float, whole: float, own: float) -> float:
		own += rise * (1.0 - smoothstep(7.0, 22.0, s))
		for e: Array in ends:
			var away: float = s if int(e[0]) == 0 else whole - s
			if away < 24.0:
				var h: float = _pos(from, float(e[1]) + away * float(e[2])).length() - _terrain.R - RAIL
				own = lerpf(h, own, smoothstep(9.0 if float(e[2]) != 0.0 else 5.5, 24.0, away))
		return own
	_add_track(id, dirs, height)
	for e: Array in ends:
		var nm: String = id if back < 0.0 else ("loop_in" if int(e[0]) == 0 else "loop_out")
		_joins.append({"id": "table" if from == "turn" else nm, "from": from, "at": float(e[1]), "to": id, "to_end": int(e[0]),
			"dir": 1 if int(e[0]) == 0 else -1, "side": side})


## How much the turntable is raised, so that no ground shows through its floor (which lies 0.03 up).
func _table_rise(d: Vector3) -> float:
	var mid: Transform3D = Transform3D(SphereGrid.frame(d), mesh_ground(d))
	var top: float = 0.0
	for ring: float in [0.25, 0.5, 0.75, 1.0]:
		for k: int in 16:
			var p: Vector3 = mid * (Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (TABLE_D * 0.5 + 0.2) * ring)
			top = maxf(top, (mid.affine_inverse() * mesh_ground(p.normalized())).y)
	return minf(top, 0.24)


func _place_marks(kiln_m: float, quarry_m: float) -> void:
	var loop: float = length("loop")
	var way1: float = kiln_m - _nearest_m("main", _way_dir(SITE_SHED, SITE_KILN, WAY_FROM))
	marks = {
		"shed": {"track": "main", "m": 7.0}, "board": {"track": "main", "m": 21.0},
		"yard_end": {"track": "main", "m": float((SIDINGS["C"] as Array)[0]) + 60.0},
		"pipe": {"track": "main", "m": kiln_m - way1 * 0.45},
		"gate1": {"track": "main", "m": kiln_m + LOOP[0] - 26.0}, "kiln": {"track": "main", "m": kiln_m + LOOP[1] - 24.0},
		"pots": {"track": "loop", "m": loop * 0.5 - 9.0}, "loader": {"track": "loop", "m": loop * 0.5},
		"crane": {"track": "main", "m": _level_spot((kiln_m + quarry_m) * 0.5, 260.0)},
		"gate2": {"track": "main", "m": quarry_m + SPUR[0] - 26.0}, "quarry": {"track": "main", "m": quarry_m + TURN_AT + 48.0},
		"turntable": {"track": "turn", "m": 0.0},
	}
	for k: int in GARDENS.size():
		marks["garden_%d" % k] = {"track": "garden_%d" % k, "m": 5.0}


func _way_dir(from: int, to: int, m: float) -> Vector3:
	return AnvilOutskirts.place(_hubs[from], _hubs[to], {"along": m, "side": 0.0}, _terrain.R).basis.y


func _nearest_m(track: String, d: Vector3) -> float:
	var p: PackedVector3Array = _tracks[track]
	var best: int = 0
	for i: int in p.size():
		if p[i].normalized().distance_squared_to(d) < p[best].normalized().distance_squared_to(d):
			best = i
	return _cum[track][best]


## The most level 30 m of the main line within `reach` of m: a train stands there by itself.
func _level_spot(m: float, reach: float) -> float:
	var best: float = m
	var least: float = INF
	var at: float = m - reach
	while at <= m + reach:
		var lo: float = INF
		var hi: float = -INF
		for k: int in 9:
			var h: float = _pos("main", at - 16.0 + 4.0 * k).length()
			lo = minf(lo, h)
			hi = maxf(hi, h)
		if hi - lo < least - 0.02:
			least = hi - lo
			best = at
		at += 8.0
	return best


# --- Places on the tracks ------------------------------------------------------------------------

func length(track: String) -> float:
	var c: PackedFloat64Array = _cum[track]
	return c[c.size() - 1]


func _pos(track: String, m: float) -> Vector3:
	var c: PackedFloat64Array = _cum[track]
	var p: PackedVector3Array = _tracks[track]
	var i: int = clampi(c.bsearch(m, false) - 1, 0, p.size() - 2)
	return p[i].lerp(p[i + 1], clampf((m - c[i]) / maxf(c[i + 1] - c[i], 0.000001), 0.0, 1.0))


## A place on a track: +Y up, -Z along it with the metres, origin on rail top.
func frame(track: String, m: float) -> Transform3D:
	var o: Vector3 = _pos(track, m)
	var a: Vector3 = _pos(track, minf(m + 1.5, length(track)))
	var b: Vector3 = _pos(track, maxf(m - 1.5, 0.0))
	return _facing(o, a - b, o.normalized())


static func _facing(o: Vector3, fwd: Vector3, up: Vector3) -> Transform3D:
	var f: Vector3 = fwd.normalized()
	var x: Vector3 = f.cross(up).normalized()
	return Transform3D(Basis(x, x.cross(f), -f), o)


## Upright on the ground beside a track: x metres to its right, y metres on along it, turned by yaw.
func beside(track: String, m: float, x: float, y: float = 0.0, yaw: float = 0.0) -> Transform3D:
	var f: Transform3D = frame(track, m)
	var d: Vector3 = (f.origin + f.basis.x * x - f.basis.z * y).normalized()
	return _facing(mesh_ground(d), (-f.basis.z).slide(d).rotated(d, yaw), d)


## The frame of a mark, on rail top.
func mark_frame(nm: String) -> Transform3D:
	return frame(str(marks[nm]["track"]), float(marks[nm]["m"]))


## The ground as it is drawn near Lumi (SphereChunkJob: each hex a fan of 24 triangles), not the noise
## under it. As OchreHinter.mesh_ground.
func mesh_ground(dir: Vector3) -> Vector3:
	var cell: int = _grid.cell_at(dir)
	var r: float = _terrain.R
	var center: Vector3 = _grid.centers[cell]
	var base: int = cell * SphereGrid.MAX_N
	var n: int = _grid.nbr_count[cell]
	for i: int in n:
		var a: Vector3 = _grid.tri_center[_grid.cell_tri[base + i]]
		var b: Vector3 = _grid.tri_center[_grid.cell_tri[base + (i + 1) % n]]
		if Geometry3D.ray_intersects_triangle(Vector3.ZERO, dir, center * r, a * r, b * r) == null:
			continue
		var s0: Vector3 = (center + a).normalized()
		var s1: Vector3 = (center + b).normalized()
		var e: Vector3 = (a + b).normalized()
		for face: Array in [[center, s1, s0], [s0, e, a], [s0, s1, e], [s1, b, e]]:
			if Geometry3D.ray_intersects_triangle(Vector3.ZERO, dir, face[0] * r, face[1] * r, face[2] * r) == null:
				continue
			var plane := Plane(_terrain.ground(face[0]), _terrain.ground(face[1]), _terrain.ground(face[2]))
			return dir * (plane.d / plane.normal.dot(dir))
	return _terrain.ground(dir)


# --- Cut into drawn lengths and cleared lengths ----------------------------------------------------

func _cut() -> void:
	for id: String in _tracks:
		var c: PackedFloat64Array = _cum[id]
		var a: int = 0
		var last: int = c.size() - 1
		if id == "turn":  # over the turntable the deck has its own rails
			a = _nearest_i(c, TABLE_D * 0.5)
		elif id.begins_with("garden_"):
			last = _nearest_i(c, c[last] - TABLE_D * 0.5)
		while a < last:
			var b: int = a + 1
			while b < last and c[b] - c[a] < PIECE_M - 0.5:
				b += 1
			if c[last] - c[b] < PIECE_M * 0.35:
				b = last  # no stub at the end
			_pieces.append({"track": id, "a": a, "b": b, "mid": _pos(id, (c[a] + c[b]) * 0.5), "node": null})
			a = b
		_seg_from[id] = _segs.size()
		var n: int = maxi(1, ceili(length(id) / SEG_M))
		for k: int in n:
			var half: float = length(id) / n * 0.5
			_segs.append({"track": id, "k": k, "xf": frame(id, (k * 2 + 1) * half), "half": half})
	_seg_done.resize(_segs.size())
	_seg_saved.resize(_segs.size())
	for i: int in _segs.size():
		var xf: Transform3D = _segs[i]["xf"]
		var c0: int = _grid.cell_at(xf.origin.normalized())
		for x: float in [0.0, -LANE_HALF, LANE_HALF]:
			for z: float in [-1.0, 0.0, 1.0]:
				var c1: int = _grid.cell_at_from((xf * Vector3(x, 0.0, z * float(_segs[i]["half"]))).normalized(), c0)
				var list: PackedInt32Array = _by_cell.get(c1, PackedInt32Array())
				if not list.has(i):
					list.append(i)
					_by_cell[c1] = list


static func _nearest_i(c: PackedFloat64Array, m: float) -> int:
	var i: int = clampi(c.bsearch(m), 1, c.size() - 1)
	return i if c[i] - m < m - c[i - 1] else i - 1


## The sidings, the loop, the quarry's tracks and the yard's own stretch of the main line are clear from
## the start: only the way is ploughed.
func _in_yard(i: int) -> bool:
	var s: Dictionary = _segs[i]
	return str(s["track"]) != "main" or (int(s["k"]) + 1) * float(s["half"]) * 2.0 < float(marks["yard_end"]["m"])


# --- What stands beside the rails ------------------------------------------------------------------

## What Lumi bumps into, per model: [node it belongs to ("" the model), middle, size], in its metres.
const SOLID: Dictionary = {
	"shed": [["", Vector3(-3.1, 2.1, 0.0), Vector3(0.36, 4.2, 11.6)], ["", Vector3(3.1, 2.1, 0.0), Vector3(0.36, 4.2, 11.6)],
		["", Vector3(0.0, 2.1, 5.8), Vector3(6.2, 4.2, 0.3)], ["", Vector3(-2.5, 2.2, -5.8), Vector3(1.1, 4.4, 0.36)],
		["", Vector3(2.5, 2.2, -5.8), Vector3(1.1, 4.4, 0.36)], ["DoorL", Vector3(0.98, 2.0, 0.0), Vector3(1.94, 4.0, 0.12)],
		["DoorR", Vector3(-0.98, 2.0, 0.0), Vector3(1.94, 4.0, 0.12)]],
	"waybill_board": [["", Vector3(0.0, 1.3, -0.02), Vector3(3.7, 2.6, 0.2)]],
	"fuse_box": [["", Vector3(0.0, 0.9, -0.04), Vector3(0.6, 1.8, 0.34)]],
	"loader": [["", Vector3(0.0, 2.0, 0.0), Vector3(0.5, 4.0, 0.5)]],
	"water_crane": [["", Vector3(0.0, 2.0, 0.0), Vector3(0.6, 4.0, 0.6)]],
	"signal_post": [["", Vector3(0.0, 2.5, 0.0), Vector3(0.5, 5.0, 0.5)]],
	"switch_stand": [["", Vector3(0.0, 0.7, -0.1), Vector3(0.5, 1.4, 0.8)]],
	"buffer_stop": [["", Vector3(0.0, 0.75, -0.8), Vector3(2.4, 1.5, 1.5)]],
	"fallen_pipe": [["", Vector3(0.0, 0.57, 0.0), Vector3(7.2, 0.7, 0.8)]],
}


## name -> the model, where it stands (all of them have -Z along the track, see rail_yard_props.gd) and
## the ground it takes in its own metres, kept free of junk.
func _plan_stands() -> void:
	var load_m: float = float(marks["loader"]["m"])
	_stand("shed", "shed", [], _on_track("main", SHED_MID), Rect2(-3.7, -8.2, 7.4, 14.4))
	_stand("board", "waybill_board", [], beside("main", 21.0, 2.9, 0.0, -PI * 0.5), Rect2(-2.1, -0.4, 4.2, 1.6))
	_stand("fuse", "fuse_box", [], beside("main", 15.5, 3.6, 0.0, -PI * 0.5), Rect2(-0.8, -0.4, 1.6, 2.0))
	_stand("platform", "platform", [PLATFORM_LEN], beside("loop", load_m, -EDGE_M, 0.0, PI), Rect2(-0.2, -PLATFORM_LEN * 0.5 - 0.4, 3.9, PLATFORM_LEN + 2.4))
	var up: Transform3D = beside("loop", load_m, -LOADER_X, 0.0, PI)  # on the platform, which is level with its middle
	up.origin = (_stands["platform"]["xf"] as Transform3D) * Vector3(LOADER_X - EDGE_M, PLATFORM_Y, 0.0)
	_stand("loader", "loader", [], up, Rect2(-0.6, -0.6, 1.2, 1.2))
	_stand("crane", "water_crane", [], beside("main", float(marks["crane"]["m"]), CRANE_X), Rect2(-1.0, -1.0, 2.0, 2.0))
	_stand("turntable", "turntable", [TABLE_D], _on_track("turn", 0.0), Rect2(-6.8, -6.8, 13.6, 13.6))
	_stand("pipe", "fallen_pipe", [], _on_track("main", float(marks["pipe"]["m"])), Rect2(-4.0, -1.6, 8.0, 3.2))
	for g: String in ["gate1", "gate2"]:
		_stand(g, "signal_post", [], beside("main", float(marks[g]["m"]), 2.7), Rect2(-0.8, -0.8, 1.6, 1.6))
		_gates[g] = Gate.new(self, g)
	for k: int in GARDENS.size():
		_stand("garden_%d" % k, "garden_bed", [["soil", "water", "saplings", "glass", "pots"][k]], beside("garden_%d" % k, 0.0, 0.0, -4.6, PI), Rect2(-3.2, -2.6, 6.4, 5.2))
	# A buffer stop looks back along its track: at a track's start the other way round
	for id: String in ["A", "B", "C", "garden_0", "garden_1", "garden_2", "garden_3", "garden_4"]:
		_stand("buffer_" + id, "buffer_stop", [], _on_track(id, 0.0, PI), Rect2(-1.4, -2.2, 2.8, 2.8))
	for id: String in ["main", "spur"]:
		_stand("buffer_" + id, "buffer_stop", [], _on_track(id, length(id)), Rect2(-1.4, -2.2, 2.8, 2.8))
	for j: Dictionary in _joins:
		if str(j["id"]) == "table":
			continue
		# The lever stands on the side the points don't lead to, its rod to the rails. B runs close by there
		# at A's points, so that one stands on the other side, just ahead of where A begins.
		var left: bool = str(j["side"]) == "left"
		var right: bool = left and str(j["id"]) != "A"
		var nm: String = "points_" + str(j["id"])
		_stand(nm, "switch_stand", [], beside(str(j["from"]), float(j["at"]), LEVER_X if right else -LEVER_X, 0.6 * int(j["dir"]) * -1.0, 0.0 if right else PI), Rect2(-0.8, -0.8, 1.6, 1.6))
		_stands[nm]["branch"] = -1.0 if left == right else 1.0  # set_switch() of the way that branches off


func _stand(nm: String, make: String, args: Array, xf: Transform3D, ground: Rect2) -> void:
	_stands[nm] = {"make": make, "args": args, "xf": xf, "ground": ground, "node": null}


## Over a track: its frame, on the ground under it.
func _on_track(track: String, m: float, yaw: float = 0.0) -> Transform3D:
	var f: Transform3D = frame(track, m)
	return Transform3D(f.basis * Basis(Vector3.UP, yaw), f.origin - f.basis.y * RAIL)


## The node of a thing beside the rails ("shed", "board", "fuse", "platform", "loader", "crane",
## "turntable", "pipe", "gate1", "gate2", "garden_0".., "points_A", ..), made now if it isn't yet.
func thing(nm: String) -> Node3D:
	var s: Dictionary = _stands.get(nm, {})
	if s.is_empty():
		return null
	if is_instance_valid(s["node"]):
		return s["node"]
	var t0: int = Time.get_ticks_usec()
	var node: Node3D = _prop(str(s["make"]), s["args"]) as Node3D
	if node == null:
		node = Node3D.new()
	node.name = nm
	_make_solid(node, str(s["make"]))
	add_child(node)
	node.transform = s["xf"]
	s["node"] = node
	if nm == "turntable":
		_deck = node.get_node_or_null("Deck") as Node3D
		_turn_deck()
	elif nm.begins_with("points_"):
		_show_lever(nm.trim_prefix("points_"), false)
	elif _gates.has(nm):
		(_gates[nm] as Gate).show_arm(false)
	stats["stand_max_ms"] = maxf(float(stats["stand_max_ms"]), float(Time.get_ticks_usec() - t0) / 1000.0)
	return node


static func _make_solid(node: Node3D, make: String) -> void:
	for box: Array in SOLID.get(make, []):
		var on: Node = node if str(box[0]) == "" else node.get_node_or_null(str(box[0]))
		if on == null:
			continue
		var body: StaticBody3D = on.get_node_or_null("Solid") as StaticBody3D
		if body == null:
			body = StaticBody3D.new()
			body.name = "Solid"
			body.collision_layer = PhysLayers.WORLD
			body.collision_mask = 0
			on.add_child(body)
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = box[2]
		shape.shape = form
		shape.position = box[1]
		body.add_child(shape)


## A model of rail_props.gd, null where it has none of that name.
static func _prop(make: String, args: Array) -> Node:
	var props: GDScript = Props
	for m: Dictionary in props.get_script_method_list():
		if str(m["name"]) == make:
			return props.callv(make, args) as Node
	return null


class Gate:
	extends RefCounted
	## A stop signal by the track. The chapter tells the line (rail_line.gd set_gate); this shows it.
	var is_open: bool = false
	var _land: Node3D
	var _name: String

	func _init(land: Node3D, nm: String) -> void:
		_land = land
		_name = nm

	func open(animated: bool = true) -> void:
		is_open = true
		show_arm(animated)

	func close(animated: bool = true) -> void:
		is_open = false
		show_arm(animated)

	func show_arm(animated: bool) -> void:
		var node: Variant = _land.get("_stands")[_name]["node"]
		if is_instance_valid(node):
			_land.call("_move", node, "signal", 1.0 if is_open else 0.0, 1.1 if animated else 0.0)


func gate(nm: String) -> Gate:
	return _gates.get(nm)


## Shows the way of a set of points: the lever, or the turntable's deck ("table", way 1 to 5).
func throw_points(id: String, way: int, animated: bool = true) -> void:
	_way[id] = way
	if id == "table":
		_deck_goal = deg_to_rad(-GARDENS[clampi(way - 1, 0, GARDENS.size() - 1)]) if way > 0 else 0.0
		if not animated:
			_deck_yaw = _deck_goal
		_turn_deck()
	else:
		_show_lever(id, animated)


func _show_lever(id: String, animated: bool) -> void:
	var node: Variant = _stands["points_" + id]["node"] if _stands.has("points_" + id) else null
	if not is_instance_valid(node):
		return
	_move(node, "switch", float(_stands["points_" + id]["branch"]) * (1.0 if int(_way.get(id, 0)) != 0 else -1.0), 0.45 if animated else 0.0)


## Swings a signal's arm or a points lever (set_signal, set_switch of rail_props.gd) to `to`.
func _move(node: Node3D, what: String, to: float, seconds: float) -> void:
	var from: float = float(node.get_meta("shown", to))
	var old: Variant = node.get_meta("swing") if node.has_meta("swing") else null
	if old is Tween:
		(old as Tween).kill()
	if seconds <= 0.0 or from == to or not node.is_inside_tree():
		_show_part(to, node, what)
		return
	var tw: Tween = node.create_tween()
	tw.tween_method(_show_part.bind(node, what), from, to, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	node.set_meta("swing", tw)


static func _show_part(k: float, node: Node3D, what: String) -> void:
	node.set_meta("shown", k)
	if what == "signal" and node.has_node("Arm") and node.has_node("Lamp/Red"):
		Props.set_signal(node, k)
	elif what == "switch" and node.has_node("Lever") and node.has_node("Arrow"):
		Props.set_switch(node, k)


## The vehicles' frames, each frame while a train is near the turntable: the deck lines up for one that
## comes and turns under it as it rolls over.
func ride(vehicles: Array) -> void:
	var mid: Transform3D = _stands["turntable"]["xf"]
	_deck_ridden = false
	var near: float = TABLE_D * 0.5 + 4.6
	for xf: Transform3D in vehicles:
		var d: float = xf.origin.distance_to(mid.origin)
		if d < near:
			near = d
			var z: Vector3 = mid.basis.inverse() * xf.basis.z
			var yaw: float = atan2(z.x, z.z)
			_deck_yaw = lerp_angle(_deck_yaw, wrapf(yaw, -PI * 0.5, PI * 0.5), 1.0 if d < TABLE_D * 0.5 else 0.12)
			_deck_ridden = true
	if _deck_ridden:
		_turn_deck()


func _turn_deck() -> void:
	if is_instance_valid(_deck):
		_deck.rotation.y = _deck_yaw


# --- Near Lumi --------------------------------------------------------------------------------------

func _lumi_pos() -> Vector3:
	var world: Node = trail.get("world") if trail != null else null
	var lumi: Node3D = world.get("patch") as Node3D if world != null else null
	return lumi.global_position if lumi != null and lumi.is_inside_tree() else Vector3.ZERO


func _process(delta: float) -> void:
	if not _open:
		return
	var at: Vector3 = _lumi_pos()
	if at != Vector3.ZERO:
		_look_t -= delta
		show_near(at)
	if not _deck_ridden and absf(_deck_goal - _deck_yaw) > 0.0005:
		_deck_yaw = move_toward(_deck_yaw, _deck_goal, delta * 0.35)
		_turn_deck()
	_clear_some()


## The track round a place: one length or one thing is made a call, the nearest first.
func show_near(at: Vector3) -> void:
	if _look_t <= 0.0:
		_look_t = 0.25
		_look(at)
	if _want.is_empty():
		return
	var i: int = _want.pop_back()
	var t0: int = Time.get_ticks_usec()
	if i < 0:
		thing(_stands.keys()[-1 - i])
	elif not is_instance_valid(_pieces[i]["node"]):
		_pieces[i]["node"] = _draw_piece(i)
		_shown[i] = true
	stats["piece_max_ms"] = maxf(float(stats["piece_max_ms"]), float(Time.get_ticks_usec() - t0) / 1000.0)


func _look(at: Vector3) -> void:
	for i: int in _shown.keys():
		if (_pieces[i]["mid"] as Vector3).distance_to(at) > DROP_M:
			if is_instance_valid(_pieces[i]["node"]):
				(_pieces[i]["node"] as Node).queue_free()
			_pieces[i]["node"] = null
			_shown.erase(i)
	var near: Array = []
	for i: int in _pieces.size():
		if not _shown.has(i):
			var d: float = (_pieces[i]["mid"] as Vector3).distance_to(at)
			if d < SHOW_M:
				near.append([d, i])
	var k: int = 0
	for nm: String in _stands:
		k -= 1
		if not is_instance_valid(_stands[nm]["node"]):
			var d: float = (_stands[nm]["xf"] as Transform3D).origin.distance_to(at)
			if d < STAND_M:
				near.append([d * 0.5, k])  # they stand out: before the track under them
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_want.clear()
	for e: Array in near:
		_want.append(e[1])
	_tend(at)


func _draw_piece(i: int) -> Node3D:
	var p: Dictionary = _pieces[i]
	var id: String = p["track"]
	var pts: PackedVector3Array = _tracks[id]
	var c: PackedFloat64Array = _cum[id]
	var xf: Transform3D = frame(id, (c[int(p["a"])] + c[int(p["b"])]) * 0.5)
	var inv: Transform3D = xf.affine_inverse()
	var local := PackedVector3Array()
	var ups := PackedVector3Array()
	for k: int in range(int(p["a"]), int(p["b"]) + 1):
		local.append(inv * pts[k])
		ups.append(inv.basis * pts[k].normalized())
	var node: Node3D = _prop("piece", [local, ups, 0.25 if id == "main" else 0.4, i]) as Node3D
	if node == null:
		node = _plain_piece(local)
	node.set_meta("no_collide", true)
	add_child(node)
	node.transform = xf
	return node


## Stands in while rail_props.gd has no piece(): a bed of ballast and two rails.
static func _plain_piece(pts: PackedVector3Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	for strip: Array in [["ballast", 0.0, 2.0, -0.12, 0.5], ["iron", -0.755, 0.04, 0.0, 0.13], ["iron", 0.755, 0.04, 0.0, 0.13]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in pts.size() - 1:
			var q := PackedVector3Array()
			for e: int in [k, k + 1]:
				var along: Vector3 = (pts[mini(e + 1, pts.size() - 1)] - pts[maxi(e - 1, 0)]).normalized()
				var x: Vector3 = along.cross(Vector3.UP).normalized()
				var top: Vector3 = pts[e] + x * float(strip[1]) + Vector3.UP * float(strip[3])
				for s: float in [-1.0, 1.0]:
					q.append(top + x * s * float(strip[2]))
					q.append(top + x * s * float(strip[2]) * 1.2 + Vector3.DOWN * float(strip[4]))
			for t: Array in [[0, 4, 6, 2], [1, 5, 4, 0], [2, 6, 7, 3]]:
				for v: int in [0, 1, 2, 0, 2, 3]:
					st.set_uv(Vector2(q[t[v]].x, q[t[v]].z))
					st.add_vertex(q[t[v]])
		st.generate_normals()
		st.set_material(AnvilOutskirts.mat(str(strip[0]), true))
		mesh = st.commit(mesh)
	mi.mesh = mesh
	return mi


# --- The rails stay free ----------------------------------------------------------------------------

## The engine pushes on: every length of track the blade reaches is cleared, the junk rolls aside as it
## comes past. xf: a frame at the blade (-Z ahead). True when something was in the way.
func plough(xf: Transform3D, width: float, speed: float) -> bool:
	var hit: bool = false
	var c: int = _grid.cell_at(xf.origin.normalized())
	for c1: int in _grid.cells_around(c, 1):
		for i: int in _by_cell.get(c1, PackedInt32Array()):
			if _seg_done[i] == 1:
				continue
			var s: Dictionary = _segs[i]
			var q: Vector3 = (s["xf"] as Transform3D).affine_inverse() * xf.origin
			if absf(q.z) < float(s["half"]) + 3.0 and absf(q.x) < width * 0.5 + 0.6:
				_seg_saved[i] = 1
				_clear_q.erase(i)
				hit = _clear(i, xf, maxf(absf(speed), 2.0)) or hit
	return hit


## Whether a stretch of track is clear of junk.
func is_clear(track: String, m: float) -> bool:
	var n: int = _seg_count(track)
	return _seg_done[int(_seg_from[track]) + clampi(int(m / length(track) * n), 0, n - 1)] == 1


func _seg_count(track: String) -> int:
	return maxi(1, ceili(length(track) / SEG_M))


func _clear_some() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _clear_q.is_empty() and Time.get_ticks_usec() - t0 < CLEAR_US:
		var i: int = _clear_q.pop_back()
		if _seg_done[i] == 0:
			_clear(i)


func clearing() -> bool:
	return not _clear_q.is_empty()


## Junk laid from now on keeps off this length.
func _bar_junk(i: int) -> void:
	if _keep != null:
		var s: Dictionary = _segs[i]
		var half := Vector2(LANE_HALF, float(s["half"]) + 0.1) - Vector2.ONE * YardKeepOut.FOOT_GROW_M
		_keep.add_world("rail:%s:%d" % [s["track"], s["k"]], [[s["xf"], Rect2(-half, half * 2.0)]], true)


func _clear(i: int, blade: Variant = null, speed: float = 0.0) -> bool:
	var t0: int = Time.get_ticks_usec()
	_seg_done[i] = 1
	_bar_junk(i)
	if _field == null:
		return false
	var s: Dictionary = _segs[i]
	var xf: Transform3D = s["xf"]
	var cells: PackedInt32Array = _seg_cells(xf)
	var hit: bool = _clear_heaps(i, cells)
	for c: int in cells:
		if _field.materialized[c] == 0:
			if _field.get("_mz_cell") == c:
				_field.relocate_blocked(c)  # it is being laid: looked at again when its last piece is down
			continue
		hit = _push_aside(c, s, blade, speed) or hit
	var litter: Object = (trail.get("world") as Node).get("litter")
	if litter != null and litter.has_method("sweep_lane"):
		for x: float in [-1.4, 0.0, 1.4]:
			litter.call("sweep_lane", xf * Vector3(x, -RAIL, float(s["half"])), xf * Vector3(x, -RAIL, -float(s["half"])), 1.1)
	stats["clear_max_ms"] = maxf(float(stats["clear_max_ms"]), float(Time.get_ticks_usec() - t0) / 1000.0)
	return hit


func _seg_cells(xf: Transform3D) -> PackedInt32Array:
	return _grid.cells_around(_grid.cell_at(xf.origin.normalized()), 1)


## Heaps and wrecks that reach onto a cleared length go; the heap's junk lies on the ground again.
func _clear_heaps(i: int, cells: PackedInt32Array) -> bool:
	var xf: Transform3D = _segs[i]["xf"]
	var reach: float = Vector2(LANE_HALF, float(_segs[i]["half"])).length()
	var any: bool = false
	for c: int in cells:
		var wreck: Variant = _field._cell_landmark.get(c)
		if wreck != null:
			var lm: Dictionary = _field.landmarks[int(wreck)]
			any = any or _on_lane(xf, float(_segs[i]["half"]), lm["pos"], float(lm.get("clear", 2.2)))
		for pile: Vector4 in _field.hex_piles[c]:
			any = any or _on_lane(xf, float(_segs[i]["half"]), _field.pile_transform(c, pile).origin, pile.z * 1.1)
	if not any:
		return false
	for c: int in _field.clear_piles_near(xf.origin, reach):
		if _view != null:
			_view.piles_changed(c)
	return true


static func _on_lane(xf: Transform3D, half: float, p: Vector3, r: float) -> bool:
	var q: Vector3 = xf.affine_inverse() * p
	return absf(q.x) < LANE_HALF + r and absf(q.z) < half + r


## The cell's junk on this length goes to the nearer side of the lane, within its own hex. What finds no
## room there goes to another free spot of the hex (SphereField.relocate_blocked).
func _push_aside(c: int, s: Dictionary, blade: Variant, speed: float) -> bool:
	var xf: Transform3D = s["xf"]
	var inv: Transform3D = xf.affine_inverse()
	var half: float = float(s["half"]) + 0.1
	var left_over: bool = false
	var moved: bool = false
	for pid: int in _field.pieces_in(c):
		if _field.piece_alive[pid] == 0:
			continue
		var at: Vector3 = _field.piece_pos[pid]
		var q: Vector3 = inv * at
		if absf(q.x) >= LANE_HALF or absf(q.z) >= half:
			continue
		moved = true
		var d: Vector3 = _room_beside(c, xf, q, pid)
		if d == Vector3.ZERO:
			left_over = true
			continue
		var was: Transform3D = _view.piece_transform(pid) if _view != null else Transform3D()
		var turned: Transform3D = _field.piece_xf[pid]
		turned.basis = Basis(Quaternion(at.normalized(), d)) * turned.basis
		_field.piece_xf[pid] = turned
		var heap: TrashPiles.Pile = _field.pile_of(pid)
		if heap != null:
			heap.dirty = true
		_field.piece_embed[pid] = 0.0
		_field.call("_seat", pid, d)
		_show_moved(pid, was, blade, speed)
	if left_over:
		_send_off(c)
	if moved and _view != null:
		_view.refresh_hex(c)
	return moved


## A free spot beside the lane for a piece at q (metres in the length's frame), ZERO: none in its hex.
func _room_beside(c: int, xf: Transform3D, q: Vector3, pid: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pid, 9091])
	var side: float = signf(q.x) if q.x != 0.0 else 1.0
	for k: int in 8:
		var out: float = LANE_HALF + 0.35 + rng.randf() * ASIDE_M
		var d: Vector3 = (xf * Vector3(out * (side if k < 5 else -side), 0.0, q.z + rng.randf_range(-1.0, 1.0) * (0.4 + k * 0.4))).normalized()
		if _grid.cell_at_exact(d) == c and not (_keep != null and _keep.blocks(d)):
			return d
	return Vector3.ZERO


## Draws a moved piece in its new place; before a blade it rolls there as the blade comes past.
func _show_moved(pid: int, was: Transform3D, blade: Variant, speed: float) -> void:
	stats["tossed"] += 1
	if _view == null:
		return
	_view.move_piece(pid, _field.piece_pos[pid])
	if blade == null or Settings.reduced_motion:
		return
	var ahead: float = -((blade as Transform3D).affine_inverse() * was.origin).z
	(_view.get("_rolls") as Dictionary)[pid] = [was, -maxf(ahead - 0.6, 0.0) / speed, TOSS_S]


func _send_off(c: int) -> void:
	var r: Array = _field.relocate_blocked(c)
	if _view != null:
		for pid: int in r[0]:
			_view.move_piece(pid, _field.piece_pos[pid])
		for pid: int in r[1]:
			_view.hide_piece(pid)
	stats["tossed"] += (r[0] as PackedInt32Array).size()
	if (r[1] as PackedInt32Array).is_empty() or _globe == null:
		return
	# A piece without any free spot left in its hex: gone, out of the hex's total too, so its share of
	# junk holds. If that was the last of it, the hex is clean in every list, without pay.
	stats["dropped"] += (r[1] as PackedInt32Array).size()
	_globe.call("write_cell", c)
	if _field.check_clean(c):
		_globe.call("write_cell", c)
		if _view != null:
			_view.refresh_hex(c, true)


## What the game puts on the lane by itself goes again: a wreck of a hex laid just now (it asks no
## keep-out), and garden soil between the rails.
func _tend(at: Vector3) -> void:
	if _field == null:
		return
	var garden: Garden = (trail.get("world") as Node).get("garden") as Garden
	for c: int in _grid.cells_within(at.normalized(), 130.0):
		if not _by_cell.has(c):
			continue
		if _field._cell_landmark.has(c):
			for i: int in _by_cell[c]:
				if _seg_done[i] == 1 and _clear_heaps(i, PackedInt32Array([c])):
					break
		if garden != null and not _planted.has(c) and garden.hex_slots.has(c):
			_planted[c] = true
			for slot: int in garden.hex_slots[c]:
				if garden.slot_species[slot] < 0 and not grows_at(garden.slot_pos[slot], 0.6):
					garden._paving[slot] = [true, 0.0]


## Wild plants keep off the lane (CellVerdure asks every node in its _own_ground).
func _bar_plants(world: Node) -> void:
	for n: Node in world.get_children():
		if n is CellVerdure:
			var own: Array = n.get("_own_ground")
			if not own.has(self):
				own.append(self)
			for c: int in _by_cell:
				if (n.get("_cache") as Dictionary).has(c):
					(n.get("_cache") as Dictionary).erase(c)
					n.call("_release", c)
					(n.get("_todo") as Dictionary)[c] = true


func grows_at(p: Vector3, more: float = 0.0) -> bool:
	for i: int in _by_cell.get(_grid.cell_at(p.normalized()), PackedInt32Array()):
		var q: Vector3 = (_segs[i]["xf"] as Transform3D).affine_inverse() * p
		if absf(q.x) < 1.5 + more and absf(q.z) < float(_segs[i]["half"]) + 0.2:
			return false
	return true
