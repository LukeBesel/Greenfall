extends RefCounted
## One cable of the night shift chapter (night_shift.gd), as numbers: pure, flat metres (x east, y south
## of the base), no scene. It comes off a drum at `start`, hangs on pylons in the order Lumi chose and
## ends at his hand, or on the ground where he laid it. Between two of these it is pulled straight and
## runs round the corners of the big obstacles on the side he walked.
##
##   take(at)      he has the end in his hand          move(to)       and walks with it
##   hang(id)      over a pylon's hook, he keeps on     take_down()    off the last pylon, back in his hand
##   lay()         the end lies on the ground           room()         metres he can still go
##
## Two limits, both soft for him (the caller slows him by room()): the metres on the drum, and `drag`,
## the most that will slide over the ground behind him. A pylon takes the weight of all before it.
## plan() is the shortest way on to the goal from here with what is left on the drum; empty: only
## taking down helps. Taking all of it down always leads back to the start, so nothing can be lost.
##
## THE CORNERS. While the end moves from one place to the next the straight piece sweeps a triangle. The
## first corner of an obstacle it meets becomes a new corner of the cable, the sweep goes on from there.
## A corner the cable turns back over is let go in the same way. So no step is too long for it.

const EPS: float = 0.0001
const HAND_M: float = 1.2         # what may lack at a pylon and still be hung: he stretches it

var start := Vector2.ZERO
var goal: String = ""
var metres: float = 100.0
var drag: float = 34.0
var pylons: Dictionary = {}       # id -> Vector2
var blocks: Array[PackedVector2Array] = []  # convex

var hung: Array[String] = []
var spans: Array[PackedVector2Array] = []   # for each of them the corners on the way to it
var tail := PackedVector2Array()  # corners since then
var end := Vector2.ZERO
var held: bool = false

var _turns := PackedInt32Array()  # how the cable bends at each corner of the tail
var _far: Dictionary = {}         # "a>b" -> metres round the obstacles


## d: start, goal, metres, drag, pylons, blocks.
func setup(d: Dictionary) -> void:
	start = d["start"]
	goal = d["goal"]
	metres = float(d["metres"])
	drag = float(d["drag"])
	pylons = d["pylons"]
	blocks.assign(d["blocks"])
	reset()


func reset() -> void:
	hung.clear()
	spans.clear()
	tail.clear()
	_turns.clear()
	end = start
	held = false


# --- What he does ------------------------------------------------------------------------------------

func take(at: Vector2) -> void:
	held = true
	move(at)


func lay() -> void:
	held = false


## False: it doesn't reach. Hung already, or finished: false too.
func hang(id: String) -> bool:
	if not held or done() or hung.has(id) or not pylons.has(id):
		return false
	var was: Array = [tail.duplicate(), _turns.duplicate(), end]
	move(pylons[id])
	if room() < -HAND_M:
		tail = was[0]
		_turns = was[1]
		end = was[2]
		return false
	hung.append(id)
	spans.append(tail.duplicate())
	tail.clear()
	_turns.clear()
	if done():
		held = false
	return true


## The last pylon lets go; he holds the end where the pylon stands. "" when there is none.
func take_down() -> String:
	if hung.is_empty():
		return ""
	var id: String = hung.pop_back()
	var corners: PackedVector2Array = spans.pop_back()
	tail.clear()
	_turns.clear()
	end = pylons[id]
	for i: int in corners.size():
		var before: Vector2 = _anchor() if i == 0 else corners[i - 1]
		var after: Vector2 = corners[i + 1] if i + 1 < corners.size() else end
		tail.append(corners[i])
		_turns.append(_side(before, corners[i], after))
	held = true
	return id


func done() -> bool:
	return not hung.is_empty() and hung[hung.size() - 1] == goal


# --- Metres -------------------------------------------------------------------------------------------

func _anchor() -> Vector2:
	return pylons[hung[hung.size() - 1]] if not hung.is_empty() else start


## The last point the cable hangs on or bends round: he is pulled towards it.
func bend() -> Vector2:
	return tail[tail.size() - 1] if not tail.is_empty() else _anchor()


static func _length(from: Vector2, corners: PackedVector2Array, to: Vector2) -> float:
	var m: float = 0.0
	for p: Vector2 in corners:
		m += from.distance_to(p)
		from = p
	return m + from.distance_to(to)


func tail_m() -> float:
	return _length(_anchor(), tail, end)


func hung_m() -> float:
	var m: float = 0.0
	var from: Vector2 = start
	for i: int in hung.size():
		m += _length(from, spans[i], pylons[hung[i]])
		from = pylons[hung[i]]
	return m


func used() -> float:
	return hung_m() + (tail_m() if not done() else 0.0)


## On the drum.
func left() -> float:
	return maxf(metres - used(), 0.0)


## Metres he can still pull it on; a little below 0 when it is stretched.
func room() -> float:
	return minf(metres - hung_m(), drag) - tail_m()


## Whether it is the drum that holds him, not the weight on the ground.
func empty() -> bool:
	return metres - hung_m() <= drag


# --- Round corners ---------------------------------------------------------------------------------------

static func _side(a: Vector2, b: Vector2, c: Vector2) -> int:
	return 1 if (b - a).cross(c - b) >= 0.0 else -1


func move(to: Vector2) -> void:
	to = _outside(to)
	var from: Vector2 = end
	for guard: int in 64:
		var a: Vector2 = bend()
		var till: Vector2 = to
		var lets_go: bool = false
		if not tail.is_empty():  # does it turn back over the last corner on the way?
			var before: Vector2 = tail[tail.size() - 2] if tail.size() > 1 else _anchor()
			var way: Vector2 = a - before
			var turn: int = _turns[_turns.size() - 1]
			if way.cross(to - a) * turn < -EPS:
				lets_go = true
				var c0: float = way.cross(from - a) * turn
				var c1: float = way.cross(to - a) * turn
				till = from.lerp(to, clampf(c0 / maxf(c0 - c1, EPS), 0.0, 1.0)) if c0 > 0.0 else from
		var hit: Array = _first_hit(a, from, till)
		if not hit.is_empty():
			tail.append(hit[0])
			_turns.append(hit[1])
			from = hit[2]
		elif lets_go:
			tail.remove_at(tail.size() - 1)
			_turns.remove_at(_turns.size() - 1)
			from = till
		else:
			break
	end = to
	if not _is_free(bend(), end):
		_lay_anew()  # he was set down somewhere else, or hopped over a corner


## The first corner of an obstacle that the piece from a meets as its end goes from p to q:
## [corner, turn, where the end is then], or [].
func _first_hit(a: Vector2, p: Vector2, q: Vector2) -> Array:
	var turn: float = (p - a).cross(q - a)
	if absf(turn) < EPS:
		return []
	var s: float = signf(turn)
	var best := Vector2.ZERO
	var least: float = INF
	for b: PackedVector2Array in blocks:
		for v: Vector2 in b:
			var d: Vector2 = v - a
			if d.length_squared() < EPS or (p - a).cross(d) * s <= EPS or d.cross(q - a) * s < -EPS or (q - p).cross(v - p) * s <= EPS:
				continue
			var angle: float = absf((p - a).angle_to(d)) + d.length() * 0.0000001
			if angle < least:
				least = angle
				best = v
	if least == INF:
		return []
	var at: Variant = Geometry2D.line_intersects_line(a, best - a, p, q - p)
	return [best, int(s), at if at is Vector2 else p]


## Nothing solid between two points. Along a side, or past a corner, is free.
func _is_free(a: Vector2, b: Vector2) -> bool:
	for k: PackedVector2Array in blocks:
		if _cuts(k, a, b):
			return false
	return true


## Whether a to b runs through the inside of a convex block.
static func _cuts(k: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	var lo: float = 0.0
	var hi: float = 1.0
	var d: Vector2 = b - a
	var s: float = signf(_area(k))
	for i: int in k.size():
		var e: Vector2 = k[(i + 1) % k.size()] - k[i]
		var n: Vector2 = Vector2(e.y, -e.x).normalized() * s  # outward
		var off: float = n.dot(a - k[i]) + 0.004
		var by: float = n.dot(d)
		if absf(by) < 0.0000001:
			if off >= 0.0:
				return false
		elif by > 0.0:
			hi = minf(hi, -off / by)
		else:
			lo = maxf(lo, -off / by)
		if lo >= hi:
			return false
	return true


static func _area(k: PackedVector2Array) -> float:
	var a: float = 0.0
	for i: int in k.size():
		a += k[i].cross(k[(i + 1) % k.size()])
	return a


## A point inside an obstacle goes to its nearest side. Where obstacles overlap that may lie in the next one:
## then it goes on from there.
func _outside(p: Vector2) -> Vector2:
	for guard: int in 6:
		var inside: bool = false
		for k: PackedVector2Array in blocks:
			if not Geometry2D.is_point_in_polygon(p, k):
				continue
			inside = true
			var best: Vector2 = p
			var free: bool = false
			var least: float = INF
			for i: int in k.size():
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, k[i], k[(i + 1) % k.size()])
				q += (q - p).normalized() * 0.01
				var open: bool = not _in_any(q)
				var m: float = q.distance_squared_to(p)
				if (open and not free) or (open == free and m < least):
					free = open
					least = m
					best = q
			p = best
		if not inside:
			break
	return p


func _in_any(p: Vector2) -> bool:
	for k: PackedVector2Array in blocks:
		if Geometry2D.is_point_in_polygon(p, k):
			return true
	return false


func _lay_anew() -> void:
	var way: PackedVector2Array = way_round(_anchor(), end)
	tail.clear()
	_turns.clear()
	for i: int in range(1, way.size() - 1):
		tail.append(way[i])
		_turns.append(_side(way[i - 1], way[i], way[i + 1]))


# --- The shortest way ----------------------------------------------------------------------------------------

## From a to b round the obstacles, both ends in it.
func way_round(a: Vector2, b: Vector2) -> PackedVector2Array:
	var p: PackedVector2Array = [a, b]
	if _is_free(a, b):
		return p
	for k: PackedVector2Array in blocks:
		p.append_array(k)
	var n: int = p.size()
	var cost := PackedFloat64Array()
	var from := PackedInt32Array()
	var shut := PackedByteArray()
	cost.resize(n)
	cost.fill(INF)
	from.resize(n)
	shut.resize(n)
	cost[0] = 0.0
	while true:
		var at: int = -1
		for i: int in n:
			if shut[i] == 0 and cost[i] < INF and (at < 0 or cost[i] < cost[at]):
				at = i
		if at < 0 or at == 1:
			break
		shut[at] = 1
		for i: int in n:
			if shut[i] == 0:
				var c: float = cost[at] + p[at].distance_to(p[i])
				if c < cost[i] - EPS and _is_free(p[at], p[i]):
					cost[i] = c
					from[i] = at
	if cost[1] == INF:
		return PackedVector2Array([a, b])
	var out := PackedVector2Array([b])
	var k2: int = 1
	while k2 != 0:
		k2 = from[k2]
		out.append(p[k2])
	out.reverse()
	return out


func way_m(a: Vector2, b: Vector2) -> float:
	var key: String = "%s>%s" % [a, b]
	if not _far.has(key):
		var w: PackedVector2Array = way_round(a, b)
		_far[key] = _length(w[0], w.slice(1, w.size() - 1), w[w.size() - 1])
	return _far[key]


## The pylons still to come on the shortest way to the goal, [] when the drum is too short for any.
func plan() -> Array[String]:
	var out: Array[String] = []
	if done():
		return out
	var have: float = metres - hung_m()
	var ids: Array = pylons.keys().filter(func(id: String) -> bool: return not hung.has(id))
	var cost: Dictionary = {"": 0.0}
	var from: Dictionary = {}
	var shut: Dictionary = {}
	while true:
		var at: Variant = null
		for id: String in cost:
			if not shut.has(id) and (at == null or float(cost[id]) < float(cost[at])):
				at = id
		if at == null:
			return out
		if str(at) == goal:
			break
		shut[at] = true
		var here: Vector2 = pylons[at] if str(at) != "" else _anchor()
		for id: String in ids:
			if shut.has(id):
				continue
			var m: float = way_m(here, pylons[id])
			var c: float = float(cost[at]) + m
			if m <= drag and c <= have and c < float(cost.get(id, INF)):
				cost[id] = c
				from[id] = at
	var k: String = goal
	while k != "":
		out.append(k)
		k = from[k]
	out.reverse()
	return out


## Metres of the shortest way from the drum to the goal, whatever is on it.
func least() -> float:
	var c: RefCounted = (get_script() as GDScript).new()
	c.call("setup", {"start": start, "goal": goal, "metres": INF, "drag": drag, "pylons": pylons, "blocks": blocks})
	var m: float = 0.0
	var at: Vector2 = start
	for id: String in c.call("plan"):
		m += way_m(at, pylons[id])
		at = pylons[id]
	return m


# --- Saves ------------------------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	return {"hung": hung.duplicate(), "spans": spans.map(_flat), "tail": _flat(tail), "end": [end.x, end.y], "held": held}


static func _flat(p: PackedVector2Array) -> Array:
	var out: Array = []
	for v: Vector2 in p:
		out.append([v.x, v.y])
	return out


static func _points(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Array in a:
		out.append(Vector2(float(v[0]), float(v[1])))
	return out


## False (and an empty drum's worth of nothing) when it doesn't fit these pylons.
func from_state(d: Dictionary) -> bool:
	reset()
	if d.is_empty():
		return false
	for id: Variant in d.get("hung", []):
		if not pylons.has(str(id)):
			reset()
			return false
		hung.append(str(id))
	for s: Variant in d.get("spans", []):
		spans.append(_points(s))
	if spans.size() != hung.size():
		reset()
		return false
	var e: Array = d.get("end", [start.x, start.y])
	end = Vector2(float(e[0]), float(e[1]))
	held = bool(d.get("held", false)) and not done()
	var before: Vector2 = _anchor()
	tail = _points(d.get("tail", []))
	for i: int in tail.size():
		_turns.append(_side(before, tail[i], tail[i + 1] if i + 1 < tail.size() else end))
		before = tail[i]
	return true
