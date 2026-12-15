extends RefCounted
## [F058] Turns a walkable hex-by-hex path on the round planet into the fewest straight legs a
## guide can show. Domain code only: no drawing, no camera, no input. Not wired into the game yet
## (docs/fable/F058.md "Integration").
##
## Input: the path as unit directions in walking order (hex centres from SpherePath, bridge lane
## points, street corners), and for each point what it is:
##   PLAIN     may be dropped;
##   JUNCTION  a street junction: kept when the route changes street there, dropped when the route
##             runs straight through it;
##   BRIDGE    a bridge approach or deck end: always kept, in order. The leg between two BRIDGE
##             points next to each other is the deck or its approach and is never re-routed.
## Output: world points only ("points"), made by the `ground` callable from each kept direction.
##
## A leg between two kept points is a great-circle arc. It is allowed only when every point of it
## keeps `clearance_m` from blocked hexes (water, buildings): the arc is walked in small steps and
## a ring of probes at the clearance distance is tested wherever blocked ground is near. Legs of
## the original path are trusted as walkable even where they are tighter than the clearance (a
## path squeezed along a wall stays as it was; "tight" counts those legs).
##
## Among the points of the path the result has the fewest legs possible under those rules, and the
## shortest length among equally few (a search over every allowed leg, not a greedy scan).

const PLAIN := 0
const JUNCTION := 1
const BRIDGE := 2

const RING: int = 12  # probes round each step where blocked ground is near

var grid: SphereGrid
## cell -> bool: true where Lumi cannot walk.
var blocked: Callable
var clearance_m: float = 1.5
## A junction where the route's heading changes by at least this much is a change of street.
var junction_turn_deg: float = 25.0
## How far along the path the heading before and after a junction is read.
var junction_look_m: float = 30.0
## Longest leg considered, in path points (bounds the search on long routes).
var max_skip: int = 64
## Arc checks done by the last simplify() (for cost reports).
var checks: int = 0

var _near: Dictionary = {}   # cell -> bool: it or a neighbour is blocked
var _legs: Dictionary = {}   # Vector2i(i, j) -> bool, for one simplify() call


func _init(p_grid: SphereGrid, p_blocked: Callable) -> void:
	grid = p_grid
	blocked = p_blocked


## Forget what was learned about blocked ground (call after the ground changes).
func reset() -> void:
	_near.clear()


func _near_blocked(c: int) -> bool:
	var v: Variant = _near.get(c)
	if v != null:
		return v
	var hit: bool = blocked.call(c)
	if not hit:
		for n: int in grid.cells_around(c, 1 + int(clearance_m / 6.0)):
			if blocked.call(n):
				hit = true
				break
	_near[c] = hit
	return hit


## Whether the arc from a to b keeps the clearance from every blocked hex.
func arc_clear(a: Vector3, b: Vector3, hint: int = -1) -> bool:
	checks += 1
	var length: float = a.angle_to(b) * grid.radius_m
	# Half a clearance per step: a hex corner cannot slip between two rings of probes.
	var steps: int = maxi(1, ceili(length / clampf(clearance_m * 0.5, 0.25, 2.0)))
	var cell: int = grid.cell_at_from(a, hint)
	var along: Vector3 = (b - a).normalized() if length > 0.001 else Vector3.ZERO
	for i: int in steps + 1:
		var p: Vector3 = a.slerp(b, float(i) / steps) if i < steps else b
		cell = grid.walk(p, cell)
		if not _near_blocked(cell):
			continue
		if blocked.call(grid.cell_at_exact(p)):
			return false
		if clearance_m <= 0.0:
			continue
		var side: Vector3 = p.cross(along).normalized() if along != Vector3.ZERO else p.cross(Vector3.UP).normalized()
		var fwd: Vector3 = side.cross(p).normalized()
		var r: float = clearance_m / grid.radius_m
		for k: int in RING:
			var ang: float = TAU * k / RING
			var q: Vector3 = (p + (side * cos(ang) + fwd * sin(ang)) * r).normalized()
			if blocked.call(grid.cell_at_exact(q)):
				return false
	return true


func _heading_change_deg(dirs: Array[Vector3], i: int) -> float:
	var before: int = i
	var walked: float = 0.0
	while before > 0 and walked < junction_look_m:
		walked += dirs[before].angle_to(dirs[before - 1]) * grid.radius_m
		before -= 1
	var after: int = i
	walked = 0.0
	while after < dirs.size() - 1 and walked < junction_look_m:
		walked += dirs[after].angle_to(dirs[after + 1]) * grid.radius_m
		after += 1
	if before == i or after == i:
		return 0.0
	var up: Vector3 = dirs[i]
	var into: Vector3 = (dirs[i] - dirs[before]).slide(up)
	var out: Vector3 = (dirs[after] - dirs[i]).slide(up)
	if into.length_squared() < 1e-18 or out.length_squared() < 1e-18:
		return 0.0
	return rad_to_deg(into.angle_to(out))


## The indices of `dirs` that must stay: both ends, every BRIDGE point, and each JUNCTION where
## the route changes street.
func pinned(dirs: Array[Vector3], kinds: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in dirs.size():
		var kind: int = kinds[i] if i < kinds.size() else PLAIN
		if i == 0 or i == dirs.size() - 1 or kind == BRIDGE or (kind == JUNCTION and _heading_change_deg(dirs, i) >= junction_turn_deg):
			out.append(i)
	return out


func _leg_ok(dirs: Array[Vector3], kinds: PackedInt32Array, i: int, j: int) -> bool:
	if j == i + 1:
		return true  # the path's own step
	var key := Vector2i(i, j)
	var v: Variant = _legs.get(key)
	if v == null:
		v = arc_clear(dirs[i], dirs[j])
		_legs[key] = v
	return v


## Fewest legs from point a to point b of the path (no pinned point between them), shortest among
## equals. Returns the kept indices after a, ending with b.
func _span(dirs: Array[Vector3], kinds: PackedInt32Array, a: int, b: int) -> PackedInt32Array:
	var n: int = b - a + 1
	var legs := PackedInt32Array()
	legs.resize(n)
	legs.fill(1 << 30)
	var length := PackedFloat64Array()
	length.resize(n)
	var back := PackedInt32Array()
	back.resize(n)
	legs[0] = 0
	for j: int in range(1, n):
		for i: int in range(maxi(0, j - max_skip), j):
			if legs[i] + 1 > legs[j]:
				continue
			if not _leg_ok(dirs, kinds, a + i, a + j):
				continue
			var l: float = length[i] + dirs[a + i].angle_to(dirs[a + j])
			if legs[i] + 1 < legs[j] or l < length[j] - 1e-12:
				legs[j] = legs[i] + 1
				length[j] = l
				back[j] = i
	var out := PackedInt32Array()
	var k: int = n - 1
	while k > 0:
		out.append(a + k)
		k = back[k]
	out.reverse()
	return out


## Simplifies a path. dirs: unit directions in walking order. kinds: PLAIN / JUNCTION / BRIDGE per
## point (shorter or empty: the rest are PLAIN). ground: direction -> world point (default: on the
## base sphere). Returns {"points": PackedVector3Array (world), "kept": indices into dirs,
## "tight": legs of the original path kept although tighter than the clearance}.
func simplify(dirs: Array[Vector3], kinds: PackedInt32Array = PackedInt32Array(), ground: Callable = Callable()) -> Dictionary:
	_legs.clear()
	checks = 0
	var clean: Array[Vector3] = []
	var from: PackedInt32Array = PackedInt32Array()  # clean index -> index in dirs
	var ckinds := PackedInt32Array()
	for i: int in dirs.size():
		var d: Vector3 = dirs[i]
		if not d.is_finite() or d.length_squared() < 1e-12:
			continue
		d = d.normalized()
		var kind: int = kinds[i] if i < kinds.size() else PLAIN
		if not clean.is_empty() and clean[clean.size() - 1].distance_squared_to(d) < 1e-16:
			ckinds[ckinds.size() - 1] = maxi(ckinds[ckinds.size() - 1], kind)  # a repeated point: one point
			continue
		clean.append(d)
		from.append(i)
		ckinds.append(kind)
	var kept := PackedInt32Array()
	var tight: int = 0
	if not clean.is_empty():
		kept.append(0)
		var pins: PackedInt32Array = pinned(clean, ckinds)
		for p: int in range(1, pins.size()):
			var a: int = pins[p - 1]
			var b: int = pins[p]
			if b == a + 1 or (ckinds[a] == BRIDGE and ckinds[b] == BRIDGE):
				# Next to each other, or a deck / approach between two bridge points: as given.
				for k: int in range(a + 1, b + 1):
					kept.append(k)
				continue
			kept.append_array(_span(clean, ckinds, a, b))
		for k: int in range(1, kept.size()):
			if kept[k] == kept[k - 1] + 1 and not (ckinds[kept[k]] == BRIDGE and ckinds[kept[k - 1]] == BRIDGE) \
					and not arc_clear(clean[kept[k - 1]], clean[kept[k]]):
				tight += 1
	var points := PackedVector3Array()
	var idx := PackedInt32Array()
	for k: int in kept:
		points.append(ground.call(clean[k]) if ground.is_valid() else clean[k] * grid.radius_m)
		idx.append(from[k])
	return {"points": points, "kept": idx, "tight": tight}


## Turns of at least `min_deg` in a list of world points (the legs seen from above the planet).
static func turns(points: PackedVector3Array, min_deg: float = 5.0) -> int:
	var n: int = 0
	for i: int in range(1, points.size() - 1):
		var up: Vector3 = points[i].normalized()
		var into: Vector3 = (points[i] - points[i - 1]).slide(up)
		var out: Vector3 = (points[i + 1] - points[i]).slide(up)
		if into.length_squared() > 1e-9 and out.length_squared() > 1e-9 and rad_to_deg(into.angle_to(out)) >= min_deg:
			n += 1
	return n


static func length_m(points: PackedVector3Array) -> float:
	var l: float = 0.0
	for i: int in range(1, points.size()):
		l += points[i].distance_to(points[i - 1])
	return l
