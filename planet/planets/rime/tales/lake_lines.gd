extends RefCounted
## The ice of "What a lake sounds like" as plain geometry (lake.gd plays it): where the ferrymen's lines
## run, which ice is dead, what Lumi's blades have cut of a line, and a way round the white ice. All of
## it in metres on a sheet, x and z from its middle; the numbers are lake.json's. No nodes, so the tests
## hold every rule of it (tests/test_rime_lake.gd).

const STEP_M: float = 0.5       # between two points of a line
const PIECE_M: float = 8.0      # the card counts a line in pieces of about this
const NEAR_LINE_M: float = 1.15 # the blade finds the line from this far
const ALONG: float = 0.64       # ... when he goes along it, not across (cosine)
const WHITE_EDGE: float = 0.3   # a patch's ragged edge still lets the blade in this far
const GRID_M: float = 1.0       # for way()

static var _data: Dictionary = {}
static var _grids: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planets/rime/tales/lake.json"))
	return _data


## A smooth curve through the points, sampled every STEP_M or so.
static func curve(ctrl: Array, closed: bool = false) -> PackedVector2Array:
	var n: int = ctrl.size()
	var p := PackedVector2Array()
	for c: Array in ctrl:
		p.append(Vector2(c[0], c[1]))
	var fine := PackedVector2Array()
	for i: int in (n if closed else n - 1):
		var b: Vector2 = p[i]
		var c: Vector2 = p[(i + 1) % n]
		var a: Vector2 = p[(i - 1 + n) % n] if closed or i > 0 else 2.0 * b - c
		var d: Vector2 = p[(i + 2) % n] if closed or i < n - 2 else 2.0 * c - b
		for k: int in 16:
			fine.append(b.cubic_interpolate(c, a, d, k / 16.0))
	fine.append(p[0] if closed else p[n - 1])
	return even(fine, STEP_M)


## The same way with its points the same distance apart, close to `step` metres.
static func even(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var gap: float = total / maxi(1, roundi(total / step))
	var out := PackedVector2Array([pts[0]])
	var left: float = gap
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var m: float = a.distance_to(pts[i])
		while m >= left and m > 0.0:
			a = a.move_toward(pts[i], left)
			m -= left
			left = gap
			out.append(a)
		left -= m
	if left < gap * 0.5:
		out.append(pts[pts.size() - 1])
	return out


## Metres from the nearest white ice: under 0 on it.
static func to_white(ice: String, q: Vector2) -> float:
	var best: float = INF
	for w: Array in data()["ices"][ice]["white"]:
		best = minf(best, q.distance_to(Vector2(w[0], w[1])) - float(w[2]))
	return best


static func is_white(ice: String, q: Vector2) -> bool:
	return to_white(ice, q) < -WHITE_EDGE


## The lines of a card step, as they lie on its ice. A round of the reading: read_1 .. read_3.
static func lines_of(id: String, ice: String) -> Array[Line]:
	var out: Array[Line] = []
	if id.begins_with("read_"):
		for ctrl: Array in data()["rounds"][int(id) - 1]["lines"]:
			out.append(line(curve(ctrl), ice))
		return out
	for d: Dictionary in data()["lines"].get(id, []):
		out.append(line(curve(d["points"], d.get("closed", false)), ice, d.get("closed", false)))
	return out


static func line(points: PackedVector2Array, ice: String, closed: bool = false) -> Line:
	var l := Line.new(points, closed)
	for i: int in l.dead.size():
		l.dead[i] = int(is_white(ice, (points[i] + points[i + 1]) * 0.5))
	return l


static func pieces_of(id: String, ice: String) -> int:
	var n: int = 0
	for l: Line in lines_of(id, ice):
		n += l.pieces()
	return n


## Where a line runs over itself: pairs of its points.
static func crossings(l: Line) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n: int = l.points.size() - 1
	for i: int in n:
		for j: int in range(i + 12, n):
			if l.closed and i + n - j < 12:
				continue
			if Geometry2D.segment_intersects_segment(l.points[i], l.points[i + 1], l.points[j], l.points[j + 1]) != null:
				out.append(Vector2i(i, j))
	return out


## A way over the ice that keeps off white ice (and what stands on it): corners from a to b, a left out.
static func way(ice: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	if clear(ice, a, b):
		return PackedVector2Array([b])
	var r: int = int(data()["ices"][ice]["radius"])
	if not _grids.has(ice):
		var g := AStarGrid2D.new()
		g.region = Rect2i(-r, -r, r * 2 + 1, r * 2 + 1)
		g.cell_size = Vector2.ONE * GRID_M
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var q := Vector2(x, y)
				g.set_point_solid(Vector2i(x, y), q.length() > r - 1.5 or to_white(ice, q) < 1.1)
		_grids[ice] = g
	var grid: AStarGrid2D = _grids[ice]
	var path: PackedVector2Array = grid.get_point_path(_free(grid, a), _free(grid, b))
	if path.is_empty():
		return PackedVector2Array([b])
	if path[0].distance_to(a) < GRID_M:  # he stands on it
		path.remove_at(0)
	path.append(b)
	var out := PackedVector2Array()
	var from: Vector2 = a
	var i: int = 0
	while i < path.size():
		var far: int = i
		for k: int in range(i, path.size()):
			if clear(ice, from, path[k]):
				far = k
		from = path[far]
		out.append(from)
		i = far + 1
	return out


## Whether he can go straight from a to b and keep a body's width off the white ice.
static func clear(ice: String, a: Vector2, b: Vector2) -> bool:
	for w: Array in data()["ices"][ice]["white"]:
		var c := Vector2(w[0], w[1])
		# (standing nearer than that already, he may go away from it)
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < minf(float(w[2]) + 0.8, a.distance_to(c) - 0.02):
			return false
	return true


static func _free(g: AStarGrid2D, q: Vector2) -> Vector2i:
	var at := Vector2i(q.round())
	for r: int in 9:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and g.is_in_boundsv(c) and not g.is_point_solid(c):
					return c
	return at


## One old line and what is cut of it. It can be cut from either end, or from the middle, in any order.
class Line extends RefCounted:
	var points: PackedVector2Array
	var done := PackedByteArray()  # for each stretch between two points
	var dead := PackedByteArray()  # ... 1 = it lies on white ice
	var closed: bool = false
	var need: float = 0.0          # m/s: slower than this the ice does not let go

	func _init(p_points: PackedVector2Array, p_closed: bool = false) -> void:
		points = p_points
		closed = p_closed
		done.resize(points.size() - 1)
		dead.resize(points.size() - 1)

	func length() -> float:
		return points[0].distance_to(points[1]) * done.size()

	func way_at(i: int) -> Vector2:
		return (points[i + 1] - points[i]).normalized()

	## The stretch under `p` for someone going `along` (a unit vector, or zero: any way); -1: none.
	## Where two parts cross, the one that goes his way.
	func at(p: Vector2, along: Vector2 = Vector2.ZERO, reach: float = NEAR_LINE_M) -> int:
		var best: int = -1
		var cost: float = INF
		var i: int = 0
		while i < done.size():
			var d: float = points[i].distance_to(p)
			if d > reach + 2.0:
				i += maxi(1, int((d - reach) / (STEP_M * 1.1)))  # it cannot come nearer sooner
				continue
			d = Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1]).distance_to(p)
			var turn: float = 0.0 if along == Vector2.ZERO else 1.0 - absf(way_at(i).dot(along))
			if d < reach and turn < 1.0 - ALONG and d + turn * 2.0 < cost:
				cost = d + turn * 2.0
				best = i
			i += 1
		return best

	## He went from a to b at `speed`. Gives {"at": the stretch under him (-1: not on the line), "cut": how
	## many stretches the ice let go of, "why": "" | "slow" | "white" when it did not}.
	func carve(a: Vector2, b: Vector2, speed: float) -> Dictionary:
		var out: Dictionary = {"at": -1, "cut": 0, "why": ""}
		var m: float = a.distance_to(b)
		if m < 0.0005:
			return out
		var along: Vector2 = (b - a) / m
		var n: int = ceili(m / 0.4)
		for k: int in range(1, n + 1):
			var i: int = at(a.lerp(b, float(k) / n), along)
			if i < 0:
				continue
			out["at"] = i
			if dead[i] == 1:
				out["why"] = "white"
			elif speed < need:
				out["why"] = "slow"
			else:
				out["why"] = ""
				for j: int in [i - 1, i, i + 1]:
					var s: int = posmod(j, done.size()) if closed else j
					if s >= 0 and s < done.size() and done[s] == 0 and dead[s] == 0:
						done[s] = 1
						out["cut"] += 1
		if int(out["cut"]) > 0:
			_round_up()
		return out

	func pieces() -> int:
		return maxi(1, roundi(length() / PIECE_M))

	func _span(k: int) -> Vector2i:
		@warning_ignore("integer_division")
		return Vector2i(k * done.size() / pieces(), (k + 1) * done.size() / pieces())

	## Nobody has to come back for half a metre: a piece nearly cut goes by itself.
	func _round_up() -> void:
		for k: int in pieces():
			var s: Vector2i = _span(k)
			if dead.slice(s.x, s.y).has(1):
				continue
			var n: int = done.slice(s.x, s.y).count(1)
			if n < s.y - s.x and n >= (s.y - s.x) * 0.8:
				for i: int in range(s.x, s.y):
					done[i] = 1

	func pieces_done() -> int:
		var n: int = 0
		for k: int in pieces():
			var s: Vector2i = _span(k)
			n += int(not done.slice(s.x, s.y).has(0))
		return n

	func is_done() -> bool:
		return not done.has(0)

	## The next stretch not cut from `i` on, going up (1) or down (-1); -1: none that way.
	func next(i: int, way_: int) -> int:
		for k: int in done.size():
			var j: int = i + k * way_
			if closed:
				j = posmod(j, done.size())
			if j < 0 or j >= done.size():
				return -1
			if done[j] == 0:
				return j
		return -1

	func bits() -> String:
		var s: String = ""
		for b: int in done:
			s += str(b)
		return s

	func from_bits(s: String) -> void:
		for i: int in mini(s.length(), done.size()):
			done[i] = int(s[i] == "1")
