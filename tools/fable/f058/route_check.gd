extends RefCounted
## [F058] Reference checks for the route simplifier, written to share nothing with it:
## - leg_clearance_m: how near a leg really comes to blocked ground, by a dense scan (every 0.25 m
##   along the leg, 16 directions at four radii) instead of the simplifier's ring;
## - fewest_legs: the true minimum number of legs over every subset of a short path;
## - lookahead: the game's current way of straightening a path (Bellford._bank_target: the
##   farthest of the next six hexes with a clear line), as the baseline to beat.

const RouteSimplifier := preload("res://systems/fable/f058/route_simplifier.gd")


## The largest of `radii` (metres, ascending) that stays clear of blocked ground along the whole
## arc, or -1.0 when the arc itself touches blocked ground.
static func leg_clearance_m(grid: SphereGrid, blocked: Callable, a: Vector3, b: Vector3, radii: Array[float]) -> float:
	var length: float = a.angle_to(b) * grid.radius_m
	var steps: int = maxi(1, ceili(length / 0.25))
	var ok: int = radii.size()
	for i: int in steps + 1:
		var p: Vector3 = a.slerp(b, float(i) / steps)
		if blocked.call(grid.cell_at_exact(p)):
			return -1.0
		var e1: Vector3 = p.cross(Vector3(0.31, 0.77, -0.55)).normalized()
		var e2: Vector3 = p.cross(e1).normalized()
		for k: int in ok:
			var r: float = radii[k] / grid.radius_m
			for s: int in 16:
				var q: Vector3 = (p + (e1 * cos(TAU * s / 16.0) + e2 * sin(TAU * s / 16.0)) * r).normalized()
				if blocked.call(grid.cell_at_exact(q)):
					ok = k
					break
			if ok == k:
				break
		if ok == 0:
			return 0.0
	return radii[ok - 1] if ok > 0 else 0.0


## The true fewest legs for a short path: every subset of the inner points is tried. A leg is
## allowed when it is a step of the path itself or `clear.call(i, j)`.
static func fewest_legs(count: int, pins: PackedInt32Array, clear: Callable) -> int:
	var inner: int = count - 2
	var best: int = count - 1
	for bits: int in 1 << maxi(inner, 0):
		var keep: Array[int] = [0]
		for i: int in inner:
			if bits & (1 << i):
				keep.append(i + 1)
		keep.append(count - 1)
		if keep.size() - 1 >= best:
			continue
		var ok: bool = true
		for p: int in pins:
			if not keep.has(p):
				ok = false
				break
		for k: int in range(1, keep.size()):
			if not ok:
				break
			if keep[k] != keep[k - 1] + 1 and not clear.call(keep[k - 1], keep[k]):
				ok = false
		if ok:
			best = keep.size() - 1
	return best


## The game's current straightening as a whole route: from each point, the farthest of the next
## `window` points with a clear line (never past a pinned point).
static func lookahead(simp: RouteSimplifier, dirs: Array[Vector3], pins: PackedInt32Array, window: int = 6) -> PackedInt32Array:
	var kept := PackedInt32Array([0])
	var i: int = 0
	while i < dirs.size() - 1:
		var limit: int = mini(i + window, dirs.size() - 1)
		for p: int in pins:
			if p > i:
				limit = mini(limit, p)
				break
		var nxt: int = i + 1
		for j: int in range(limit, i + 1, -1):
			if simp.arc_clear(dirs[i], dirs[j]):
				nxt = j
				break
		kept.append(nxt)
		i = nxt
	return kept
