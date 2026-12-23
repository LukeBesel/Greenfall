extends RefCounted
## [f031] Routes round machine footprints for a robot of a given size.
##
## The crew's own routes run hex to hex (17 m) and then pull straight runs, clearing every wall by
## one fixed margin whatever the robot. This planner works in metres inside one yard: obstacle
## groups (a site, the home machines, the telescope) are set by key and can be replaced at any
## time; a route is searched on a fine grid, every step and every pulled run is tested as a swept
## segment against the footprints grown by the robot's body radius, and a gap is open or shut per
## robot size. Standalone geometry: it reads only the lists SphereObstacles makes.
##
## Plane: gnomonic at `origin` (great arcs are straight lines), metres. At 160 m from the origin
## on Verdance (radius 1840 m) lengths read 0.8% long, 3 cm on a 4 m clearance: SLACK_M holds it.

const FP_DISC: int = 1
## Grid steps tried in turn (m). A gap wider than 2 x body + 1.5 x the last step is always found.
const RES_STEPS: Array[float] = [0.5]
const SLACK_M: float = 0.03
const BUCKET_M: float = 4.0
## Ground searched round the straight line from start to goal (m), tried in turn.
const MARGINS: Array[float] = [14.0]
const MAX_EXPAND: int = 2400
const POCKET_EXPAND: int = 500
## How far a start or goal standing inside a grown footprint is moved to open ground (m).
const SNAP_M: float = 3.0

var origin: Vector3
var radius: float
## Goes up with every change to the obstacle groups: a held route older than this needs holds().
var version: int = 0
## Cells looked at before a search gives up, and metres looked at beyond the straight line: more for a
## robot that stands (YardDrive's way out, on a worker thread).
var max_expand: int = MAX_EXPAND
var margins: Array[float] = MARGINS
var _x: Vector3
var _y: Vector3
var _groups: Dictionary = {}  # key -> Array[PackedFloat64Array]
var _shapes: Array[PackedFloat64Array] = []  # [kind, cx, cy, ux, uy, hx, hy]; a disc: [1, cx, cy, r]
var _buckets: Dictionary = {}  # Vector2i -> PackedInt32Array
var _stamp: PackedInt32Array = PackedInt32Array()
var _tick: int = 0
var _dirty: bool = false


func _init(p_origin: Vector3, p_radius: float) -> void:
	origin = p_origin.normalized()
	radius = p_radius
	_x = SphereMath.any_perpendicular(origin).normalized()
	_y = origin.cross(_x).normalized()


func to_plane(d: Vector3) -> Vector2:
	var q: Vector3 = d / maxf(d.dot(origin), 1e-6) - origin
	return Vector2(q.dot(_x), q.dot(_y)) * radius


func to_dir(p: Vector2) -> Vector3:
	return (origin + (_x * p.x + _y * p.y) / radius).normalized()


# --- Obstacle groups --------------------------------------------------------------------------

## Steering circles ([[dir, radius_m], ...], SphereObstacles.circles) under `key`. [] clears.
func set_circles(key: Variant, circles: Array) -> void:
	var list: Array[PackedFloat64Array] = []
	for ob: Array in circles:
		var c: Vector2 = to_plane(ob[0])
		list.append(PackedFloat64Array([1.0, c.x, c.y, float(ob[1])]))
	_put(key, list)


## True footprints (SphereObstacles.footprints) under `key`. [] clears.
func set_footprints(key: Variant, fps: Array) -> void:
	var list: Array[PackedFloat64Array] = []
	for fp: Array in fps:
		var c: Vector2 = to_plane(fp[0])
		var a: Vector3 = fp[1]
		if int(fp[3]) == FP_DISC:
			list.append(PackedFloat64Array([1.0, c.x, c.y, a.length()]))
			continue
		var u: Vector2 = (to_plane((fp[0] as Vector3 + a / radius).normalized()) - c)
		var ha: float = a.length()
		u = u.normalized() if u.length() > 1e-9 else Vector2.RIGHT
		list.append(PackedFloat64Array([0.0, c.x, c.y, u.x, u.y, ha, (fp[2] as Vector3).length()]))
	_put(key, list)


func clear(key: Variant) -> void:
	_put(key, [] as Array[PackedFloat64Array])


func has_group(key: Variant) -> bool:
	return _groups.has(key)


func shape_count() -> int:
	_index()
	return _shapes.size()


func _put(key: Variant, list: Array[PackedFloat64Array]) -> void:
	if list.is_empty():
		if not _groups.erase(key):
			return
	else:
		_groups[key] = list
	version += 1
	_dirty = true


func _index() -> void:
	if not _dirty:
		return
	_dirty = false
	_shapes.clear()
	_buckets.clear()
	for key: Variant in _groups:
		_shapes.append_array(_groups[key])
	_stamp.resize(_shapes.size())
	_stamp.fill(0)
	_tick = 0
	for i: int in _shapes.size():
		var s: PackedFloat64Array = _shapes[i]
		var reach: float = s[3] if s[0] == 1.0 else Vector2(s[5], s[6]).length()
		var lo: Vector2i = _bucket(Vector2(s[1] - reach, s[2] - reach))
		var hi: Vector2i = _bucket(Vector2(s[1] + reach, s[2] + reach))
		for bx: int in range(lo.x, hi.x + 1):
			for by: int in range(lo.y, hi.y + 1):
				var k := Vector2i(bx, by)
				var pa: PackedInt32Array = _buckets.get(k, PackedInt32Array())
				pa.append(i)
				_buckets[k] = pa


static func _bucket(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / BUCKET_M), floori(p.y / BUCKET_M))


# --- Distances (plane metres) -----------------------------------------------------------------

## Metres from `p` to the nearest footprint, at most `cap` (negative inside one).
func clearance(p: Vector2, cap: float = 8.0) -> float:
	return segment_clearance(p, p, cap)


## The least clearance along the straight run a -> b (a great arc on the globe), at most `cap`.
func segment_clearance(a: Vector2, b: Vector2, cap: float = 8.0) -> float:
	_index()
	var best: float = cap
	if _shapes.is_empty():
		return best
	_tick += 1
	var len_m: float = a.distance_to(b)
	var n: int = maxi(1, ceili(len_m / (BUCKET_M * 0.5)))
	var span: int = ceili((cap + BUCKET_M * 0.25) / BUCKET_M)
	var last := Vector2i(1 << 30, 0)
	for i: int in n + 1:
		var k: Vector2i = _bucket(a.lerp(b, float(i) / float(n)))
		if k == last:
			continue
		last = k
		for bx: int in range(k.x - span, k.x + span + 1):
			for by: int in range(k.y - span, k.y + span + 1):
				var pa: Variant = _buckets.get(Vector2i(bx, by))
				if pa == null:
					continue
				for si: int in pa:
					if _stamp[si] == _tick:
						continue
					_stamp[si] = _tick
					best = minf(best, _seg_shape(a, b, _shapes[si]))
	return best


static func _seg_point(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 1e-12:
		return a.distance_to(p)
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0))


static func _seg_shape(a: Vector2, b: Vector2, s: PackedFloat64Array) -> float:
	var c := Vector2(s[1], s[2])
	if s[0] == 1.0:
		return _seg_point(a, b, c) - s[3]
	var u := Vector2(s[3], s[4])
	var v := Vector2(-u.y, u.x)
	var la := Vector2((a - c).dot(u), (a - c).dot(v))
	var lb := Vector2((b - c).dot(u), (b - c).dot(v))
	var h := Vector2(s[5], s[6])
	# Inside, or crossing: slab test of the run against the box.
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = lb - la
	var hit: bool = true
	for ax: int in 2:
		if absf(d[ax]) < 1e-12:
			if absf(la[ax]) > h[ax]:
				hit = false
				break
		else:
			var e0: float = (-h[ax] - la[ax]) / d[ax]
			var e1: float = (h[ax] - la[ax]) / d[ax]
			t0 = maxf(t0, minf(e0, e1))
			t1 = minf(t1, maxf(e0, e1))
			if t0 > t1:
				hit = false
				break
	if hit:
		# How deep the deepest point of the run sits (negative).
		var m: Vector2 = la.lerp(lb, (t0 + t1) * 0.5)
		return -minf(h.x - absf(m.x), h.y - absf(m.y)) - 1e-6
	# Apart: the nearest pair is an end of the run against the box, or a corner against the run.
	var best: float = minf(_box_point(la, h), _box_point(lb, h))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			best = minf(best, _seg_point(la, lb, Vector2(h.x * sx, h.y * sy)))
	return best


static func _box_point(p: Vector2, h: Vector2) -> float:
	return Vector2(maxf(absf(p.x) - h.x, 0.0), maxf(absf(p.y) - h.y, 0.0)).length()


# --- Routes -----------------------------------------------------------------------------------

## Least clearance (m) of the drive `from` -> each waypoint, at most `cap`. Less than the robot's
## body radius: it would clip.
func path_clearance(from: Vector3, path: Array, cap: float = 8.0) -> float:
	var best: float = cap
	var at: Vector2 = to_plane(from)
	for wp: Vector3 in path:
		var q: Vector2 = to_plane(wp)
		best = minf(best, segment_clearance(at, q, cap))
		at = q
	return best


## Is a route planned at an older `version` still clear for this robot? Cheap: one swept test a leg.
func holds(from: Vector3, path: Array, body_m: float) -> bool:
	return path_clearance(from, path, body_m + 1.0) >= body_m


func reachable(from: Vector3, to: Vector3, body_m: float) -> bool:
	return bool(plan(from, to, body_m)["ok"])


## Waypoints of a drive path are at most this far apart (m): see drive().
const WP_STEP_M: float = 0.75


## The room a route must keep so a SphereBot of body radius `body_m` clears it while driving.
## The bot turns for its next waypoint `lookahead_m` early (max(1.5, speed x 0.5) in
## SphereBot.step), so across a corner it drives a chord about that long: round a post it has to
## start this far out for the chord's middle to miss it by the body.
static func drive_room(body_m: float, lookahead_m: float) -> float:
	var chord: float = lookahead_m + WP_STEP_M * 0.5
	return sqrt(body_m * body_m + chord * chord * 0.25)


## A route to drive: planned with drive_room() and cut into WP_STEP_M steps, so the bot's early
## turns and corner blending (it aims up to half way to the waypoint after next from 6 m out)
## stay within a step of the planned line. When only the bare body fits, that route with
## "tight": true: the caller should slow the robot (a shorter lookahead) or expect it to brush.
func drive(from: Vector3, to: Vector3, body_m: float, lookahead_m: float) -> Dictionary:
	var out: Dictionary = plan(from, to, drive_room(body_m, lookahead_m))
	out["tight"] = false
	if not bool(out["ok"]):
		out = plan(from, to, body_m)
		out["tight"] = true
	if not bool(out["ok"]):
		return out
	var dense: Array[Vector3] = []
	var at: Vector2 = to_plane(from)
	for wp: Vector3 in out["path"]:
		var q: Vector2 = to_plane(wp)
		var n: int = maxi(1, ceili(at.distance_to(q) / WP_STEP_M))
		for i: int in range(1, n + 1):
			dense.append(to_dir(at.lerp(q, float(i) / float(n))))
		at = q
	out["path"] = dense
	return out


## A route for a point keeping `body_m` (a robot's body radius, or drive_room()) off every
## footprint, from `from` to `to` (unit directions).
## Returns {ok, why ("", "unreachable", "budget", "start_inside", "goal_inside"), path:
## Array[Vector3] (waypoints after `from`, the last is the goal or its nearest open spot),
## length_m, min_clear_m, res_m, expanded, start_moved_m, goal_moved_m, version}.
func plan(from: Vector3, to: Vector3, body_m: float) -> Dictionary:
	_index()
	var a: Vector2 = to_plane(from)
	var b: Vector2 = to_plane(to)
	var need: float = body_m + SLACK_M
	var out: Dictionary = {"ok": false, "why": "unreachable", "path": [] as Array[Vector3], "length_m": 0.0, "min_clear_m": 0.0,
		"res_m": 0.0, "expanded": 0, "start_moved_m": 0.0, "goal_moved_m": 0.0, "version": version}
	# Nothing in the way: the straight run.
	if segment_clearance(a, b, need + 0.5) >= need:
		return _finish(out, a, [b], body_m, 0.0, 0)
	var expanded: int = 0
	for margin: float in margins:
		for res: float in RES_STEPS:
			var r: Dictionary = _search(a, b, need, res, margin)
			expanded += int(r["expanded"])
			out["expanded"] = expanded
			if not (r["pts"] as Array).is_empty():
				out["start_moved_m"] = r["start_moved_m"]
				out["goal_moved_m"] = r["goal_moved_m"]
				return _finish(out, a, _pull(a, r["pts"], need, bool(r["start_inside"])), body_m, res, expanded)
			if str(r["why"]) != "closed":  # budget: too much open ground to settle. *_inside: deep in a footprint.
				out["why"] = r["why"]
				return out
			# Shut at this step inside this margin: a finer step or more room may still find a way.
	return out


func _finish(out: Dictionary, a: Vector2, pts: Array, body_m: float, res: float, expanded: int) -> Dictionary:
	var path: Array[Vector3] = []
	var at: Vector2 = a
	var length: float = 0.0
	for p: Vector2 in pts:
		length += at.distance_to(p)
		at = p
		path.append(to_dir(p))
	out["ok"] = true
	out["why"] = ""
	out["path"] = path
	out["length_m"] = length
	out["res_m"] = res
	out["expanded"] = expanded
	# The first leg of a start inside a footprint is the way out: judged from where it is clear.
	var from_i: int = 1 if float(out["start_moved_m"]) > 0.0 and pts.size() > 1 else 0
	var clear_m: float = body_m + 4.0
	at = a if from_i == 0 else pts[0]
	for i: int in range(from_i, pts.size()):
		clear_m = minf(clear_m, segment_clearance(at, pts[i], body_m + 4.0))
		at = pts[i]
	out["min_clear_m"] = clear_m
	return out


## Skips every waypoint a clear straight run can reach (swept, at the robot's size).
func _pull(a: Vector2, pts: Array, need: float, start_inside: bool) -> Array:
	var cur: Array = pts
	for _pass: int in 3:
		var out: Array = []
		var at: Vector2 = a
		var i: int = 0
		if start_inside and not cur.is_empty():  # the way out of a footprint stays as searched
			out.append(cur[0])
			at = cur[0]
			i = 1
		while i < cur.size():
			var j: int = i
			# Gallop, then step back: runs grow long on open ground without a test per waypoint.
			var jump: int = 1
			while j + jump < cur.size() and segment_clearance(at, cur[j + jump], need + 0.5) >= need:
				j += jump
				jump *= 2
			while jump > 1:
				jump /= 2
				if j + jump < cur.size() and segment_clearance(at, cur[j + jump], need + 0.5) >= need:
					j += jump
			out.append(cur[j])
			at = cur[j]
			i = j + 1
		if out.size() == cur.size():
			break
		cur = out
	return cur


## Weighted A* favors progress toward the goal within a fixed expansion budget.
## Search a `res` grid over the ground `margin` round the line a-b. {pts, why, expanded, ...}.
func _search(a: Vector2, b: Vector2, need: float, res: float, margin: float) -> Dictionary:
	var lo := Vector2(minf(a.x, b.x) - margin, minf(a.y, b.y) - margin)
	var w: int = ceili((absf(a.x - b.x) + 2.0 * margin) / res) + 1
	var h: int = ceili((absf(a.y - b.y) + 2.0 * margin) / res) + 1
	var cap: float = need + res * 1.5
	var clr := PackedFloat32Array()
	clr.resize(w * h)
	clr.fill(-1e9)
	var out: Dictionary = {"pts": [], "why": "closed", "expanded": 0, "start_moved_m": 0.0, "goal_moved_m": 0.0, "start_inside": false}
	var cell_clear: Callable = func(id: int) -> float:
		var v: float = clr[id]
		if v < -1e8:
			v = clearance(lo + Vector2(id % w, id / w) * res, cap)
			clr[id] = v
		return v
	var s_id: int = _open_cell(a, lo, w, h, res, need, cell_clear)
	var g_id: int = _open_cell(b, lo, w, h, res, need, cell_clear)
	if s_id < 0 or g_id < 0:
		out["why"] = "start_inside" if s_id < 0 else "goal_inside"
		return out
	var s_pt: Vector2 = lo + Vector2(s_id % w, s_id / w) * res
	var g_pt: Vector2 = lo + Vector2(g_id % w, g_id / w) * res
	var a_open: bool = clearance(a, need + 0.1) >= need and segment_clearance(a, s_pt, need + 0.1) >= need
	var b_open: bool = clearance(b, need + 0.1) >= need and segment_clearance(g_pt, b, need + 0.1) >= need
	out["start_inside"] = not a_open
	out["start_moved_m"] = 0.0 if a_open else a.distance_to(s_pt)
	out["goal_moved_m"] = 0.0 if b_open else b.distance_to(g_pt)
	var g := PackedFloat32Array()
	g.resize(w * h)
	g.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(w * h)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(w * h)
	var heap_f := PackedFloat32Array()
	var heap_i := PackedInt32Array()
	g[s_id] = 0.0
	_push(heap_f, heap_i, s_pt.distance_to(g_pt), s_id)
	var gx: int = g_id % w
	var gy: int = g_id / w
	var expanded: int = 0
	var found: bool = false
	while not heap_i.is_empty():
		var id: int = _pop(heap_f, heap_i)
		if closed[id] == 1:
			continue
		closed[id] = 1
		if id == g_id:
			found = true
			break
		expanded += 1
		if expanded > max_expand:
			out["why"] = "budget"
			break
		var cx: int = id % w
		var cy: int = id / w
		var c0: float = clr[id]
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var nx: int = cx + dx
				var ny: int = cy + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var nid: int = ny * w + nx
				if closed[nid] == 1:
					continue
				var c1: float = cell_clear.call(nid)
				if c1 < need:
					continue
				var step: float = res * (1.41421356 if dx != 0 and dy != 0 else 1.0)
				# Clearance changes by at most a metre a metre: only a tight step needs the swept test.
				if (c0 + c1 - step) * 0.5 < need and segment_clearance(lo + Vector2(cx, cy) * res, lo + Vector2(nx, ny) * res, cap) < need:
					continue
				var ng: float = g[id] + step
				if ng < g[nid]:
					g[nid] = ng
					parent[nid] = id
					_push(heap_f, heap_i, ng + Vector2(nx - gx, ny - gy).length() * res * 1.2, nid)
	out["expanded"] = expanded
	if not found:
		# The start's ground ran out, or the goal stands in a closed pocket the search never met.
		if str(out["why"]) != "budget" or _pocket(g_id, w, h, res, lo, need, cap, cell_clear, closed):
			out["why"] = "closed"
		return out
	var pts: Array = []
	if b_open:
		pts.append(b)
	var at: int = g_id
	while at != -1:
		pts.append(lo + Vector2(at % w, at / w) * res)
		at = parent[at]
	pts.reverse()
	if a_open:
		pts.pop_front()  # the run starts at `a` itself
	out["pts"] = pts
	return out


## True when the open ground round `g_id` is a small closed pocket that holds no searched cell.
func _pocket(g_id: int, w: int, h: int, res: float, lo: Vector2, need: float, cap: float, cell_clear: Callable, searched: PackedByteArray) -> bool:
	var seen: Dictionary = {g_id: true}
	var queue: PackedInt32Array = PackedInt32Array([g_id])
	var head: int = 0
	while head < queue.size():
		if queue.size() > POCKET_EXPAND:
			return false
		var id: int = queue[head]
		head += 1
		if searched[id] == 1:
			return false
		var cx: int = id % w
		var cy: int = id / w
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				var nx: int = cx + dx
				var ny: int = cy + dy
				if (dx == 0 and dy == 0) or nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var nid: int = ny * w + nx
				if seen.has(nid) or float(cell_clear.call(nid)) < need:
					continue
				if segment_clearance(lo + Vector2(cx, cy) * res, lo + Vector2(nx, ny) * res, cap) < need:
					continue
				seen[nid] = true
				queue.append(nid)
	return true


## The grid cell at `p`, or the nearest open one within SNAP_M when `p` is inside a grown footprint.
func _open_cell(p: Vector2, lo: Vector2, w: int, h: int, res: float, need: float, cell_clear: Callable) -> int:
	var cx: int = clampi(roundi((p.x - lo.x) / res), 0, w - 1)
	var cy: int = clampi(roundi((p.y - lo.y) / res), 0, h - 1)
	var reach: int = ceili(SNAP_M / res)
	var best: int = -1
	var best_d: float = INF
	for ring: int in reach + 1:
		if best >= 0 and float(ring - 1) * res > best_d:
			break
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var nx: int = cx + dx
				var ny: int = cy + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var id: int = ny * w + nx
				if float(cell_clear.call(id)) < need:
					continue
				var d: float = p.distance_to(lo + Vector2(nx, ny) * res)
				if d < best_d:
					best_d = d
					best = id
	return best


static func _push(hf: PackedFloat32Array, hi: PackedInt32Array, f: float, id: int) -> void:
	hf.append(f)
	hi.append(id)
	var i: int = hf.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if hf[p] <= f:
			break
		hf[i] = hf[p]
		hi[i] = hi[p]
		i = p
	hf[i] = f
	hi[i] = id


static func _pop(hf: PackedFloat32Array, hi: PackedInt32Array) -> int:
	var top: int = hi[0]
	var n: int = hf.size() - 1
	var f: float = hf[n]
	var id: int = hi[n]
	hf.resize(n)
	hi.resize(n)
	if n == 0:
		return top
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		if l >= n:
			break
		var r: int = l + 1
		var m: int = r if r < n and hf[r] < hf[l] else l
		if hf[m] >= f:
			break
		hf[i] = hf[m]
		hi[i] = hi[m]
		i = m
	hf[i] = f
	hi[i] = id
	return top
