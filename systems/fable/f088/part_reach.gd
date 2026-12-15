extends RefCounted
## [F088] Two ways to take a buried part without a digging action, compared on the real
## layout of a SphereField (its junk pieces and its buried parts), at every reach level:
##
##   proximity pickup    a part comes up by itself when Lumi's cleaning walk passes
##                       within `pickup_m` of it;
##   focused retrieval   the scanner shows a part inside its range; the player walks off
##                       the cleaning line until the part is within `retrieve_m`, holds
##                       the scanner on it, and walks back.
##
## Lumi's cleaning walk is modelled from the hex's own pieces: he heads for the nearest
## piece left and stops as soon as it is within scoop reach, then the next. That gives a
## polyline per hex; everything else is distances to that line. Nothing here is wired.

## Seconds the scanner is held on a part to pull it up (a tuning value of the proposal).
const FOCUS_S: float = 0.6


## Flat metres between two points on the globe near `up`.
static func _flat(a: Vector3, b: Vector3) -> float:
	var up := a.normalized()
	var v := b - a
	return (v - up * v.dot(up)).length()


## The cleaning walk through one made hex: points Lumi stands on, in order.
static func walk(field: SphereField, cell: int, reach_m: float, from: Vector3) -> PackedVector3Array:
	var left: Array[Vector3] = []
	for p: int in field.pieces_in(cell):
		left.append(field.piece_xf[p].origin)
	var path := PackedVector3Array([from])
	var at := from
	while not left.is_empty():
		var best := 0
		var best_d := INF
		for i: int in left.size():
			var d := _flat(at, left[i])
			if d < best_d:
				best_d = d
				best = i
		var target: Vector3 = left[best]
		if best_d > reach_m:
			at = at.lerp(target, (best_d - reach_m * 0.9) / best_d)
			path.append(at)
		# Everything now within reach goes in the same stop.
		var keep: Array[Vector3] = []
		for q: Vector3 in left:
			if _flat(at, q) > reach_m:
				keep.append(q)
		if keep.size() == left.size():
			keep.remove_at(keep.find(target))  # numerical edge: never loop
		left = keep
	return path


static func length_m(path: PackedVector3Array) -> float:
	var m := 0.0
	for i: int in range(1, path.size()):
		m += _flat(path[i - 1], path[i])
	return m


## Flat distance from a point to the walked line.
static func off_line_m(path: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	if path.size() == 1:
		return _flat(path[0], p)
	for i: int in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, _flat(a + ab * t, p))
	return best


## One hex under one rule set. Returns Parts and effort:
##   near      Parts that came up by proximity alone
##   focused   Parts the scanner added (only parts it can see from the line)
##   missed    Parts left in the ground
##   detour_s  seconds off the cleaning line for the focused ones
##   walk_m    metres of the cleaning walk itself
## `auto_max_rarity`: proximity only takes parts up to this rarity (4 = all).
static func hex(field: SphereField, cell: int, from: Vector3, scoop_reach_m: float, pickup_m: float, scan_m: float,
		retrieve_m: float, speed: float, auto_max_rarity: int = 4) -> Dictionary:
	var path := walk(field, cell, scoop_reach_m, from)
	var out := {"near": 0.0, "focused": 0.0, "missed": 0.0, "detour_s": 0.0, "walk_m": length_m(path), "end": path[path.size() - 1],
		"near_n": 0, "focused_n": 0, "missed_n": 0}
	for i: int in field.parts_in(cell):
		var rarity: int = field.part_rarity[i]
		var value := RobotParts.value(rarity)
		var d := off_line_m(path, field.part_pos[i])
		var signal_mult := float(Economy.rarity(rarity).get("signal", 1.0))
		if d <= pickup_m and rarity <= auto_max_rarity:
			out["near"] += value
			out["near_n"] += 1
		elif scan_m > 0.0 and d <= scan_m * signal_mult:
			out["focused"] += value
			out["focused_n"] += 1
			out["detour_s"] += 2.0 * maxf(0.0, d - retrieve_m) / speed + FOCUS_S
		else:
			out["missed"] += value
			out["missed_n"] += 1
	return out
