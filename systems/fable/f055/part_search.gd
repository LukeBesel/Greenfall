extends RefCounted
## [F055] Juno narrowing down a buried Part. Domain code only: places and distances in, a search
## area out. No drawing, no input, no save keys, no changes to where Parts lie. Not wired in
## (docs/fable/F055.md).
##
## How it works. Each scan is one reading: how far the Part is from where Lumi stands, to the
## nearest band of the scanner's tier (PROPOSED_BAND_M: 10 m bands at first, 2 m at the top
## tier). The search keeps every spot on a 1 m lattice that fits all readings so far and is open
## ground. A second scan from somewhere else cuts the ring of the first; a few scans leave a
## small patch. A better scanner cuts thinner rings, so the patch is smaller after the same walk.
##
## What it guarantees:
## - The Part's own spot is never ruled out (every reading is true to within its band).
## - The area only ever shrinks, also when the scanner is upgraded mid-search.
## - No spot inside a building, in water or on ground too steep to stand on is ever part of the
##   area, and the area's centre is always one of its own open spots.
## - No randomness: the same scans give the same area, so reloading cannot reroll a hint.
## - A Part that lies where nobody can stand is never offered as a target; pick() lists it as
##   impossible instead (F084 owns moving it).

const PROPOSED_BAND_M: Array[float] = [10.0, 6.0, 3.5, 2.0]
const STEP_M: float = 1.0
## Half the lattice diagonal plus the flat-patch error over a 40 m search on the smallest planet.
const SLACK_M: float = 0.85

var planet_radius_m: float = 1.0
## (unit direction) -> bool: ground Lumi can stand on.
var open: Callable
var scans: int = 0
var range_m: float = 0.0

var _origin := Vector3.ZERO
var _frame := Basis.IDENTITY
var _alive := PackedVector2Array()   # lattice spots still possible
var _stand := PackedVector2Array()   # for each, a place in its 1 m square that is open ground
var _started: bool = false


func _init(p_planet_radius_m: float, p_open: Callable) -> void:
	planet_radius_m = p_planet_radius_m
	open = p_open


static func band_m(tier: int, table: Array[float] = PROPOSED_BAND_M) -> float:
	var best: float = INF
	for i: int in mini(maxi(tier, 0), table.size() - 1) + 1:
		if table[i] > 0.0:
			best = minf(best, table[i])  # a higher tier never reads coarser
	return best if best < INF else 10.0


## Metres east/south of the search origin for a direction (flat patch; fine for tens of metres).
func to_local(dir: Vector3) -> Vector2:
	var p: Vector3 = dir.normalized()
	var s: float = planet_radius_m / maxf(p.dot(_origin), 0.05)
	var v: Vector3 = p * s - _origin * planet_radius_m
	return Vector2(v.dot(_frame.x), v.dot(_frame.z))


func to_dir(q: Vector2) -> Vector3:
	return (_origin * planet_radius_m + _frame.x * q.x + _frame.z * q.y).normalized()


const _NO_SPOT := Vector2(INF, INF)


## A lattice spot stands for a 1 m square. It is a candidate if any of five places in it is open
## ground; that place is returned (the square's middle when it is open), _NO_SPOT otherwise.
func _open_in(q: Vector2) -> Vector2:
	for off: Vector2 in [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
		if bool(open.call(to_dir(q + off))):
			return q + off
	return _NO_SPOT


## Begin a search where the first scan is made. Every open lattice spot within the scanner's
## range is a candidate.
func start(at: Vector3, p_range_m: float) -> void:
	_origin = at.normalized()
	_frame = SphereGrid.frame(_origin)
	range_m = maxf(p_range_m, STEP_M)
	scans = 0
	_started = true
	_alive = PackedVector2Array()
	_stand = PackedVector2Array()
	var n: int = int(ceil(range_m / STEP_M))
	for iy: int in range(-n, n + 1):
		for ix: int in range(-n, n + 1):
			var q := Vector2(ix, iy) * STEP_M
			if q.length() > range_m + SLACK_M:
				continue
			var place: Vector2 = _open_in(q)
			if place != _NO_SPOT:
				_alive.append(q)
				_stand.append(place)


## One scan: Lumi stands at `at`, the Part is `true_dist_m` away along the ground, the scanner
## is at `tier`. Returns area().
func scan(at: Vector3, true_dist_m: float, tier: int) -> Dictionary:
	if not _started:
		start(at, maxf(true_dist_m, STEP_M))
	var w: float = band_m(tier)
	var b: float = floor(maxf(true_dist_m, 0.0) / w)
	var lo: float = b * w - SLACK_M
	var hi: float = (b + 1.0) * w + SLACK_M
	var me: Vector2 = to_local(at)
	var keep := PackedVector2Array()
	var keep_stand := PackedVector2Array()
	for i: int in _alive.size():
		var d: float = _alive[i].distance_to(me)
		if d >= lo and d <= hi:
			keep.append(_alive[i])
			keep_stand.append(_stand[i])
	_alive = keep
	_stand = keep_stand
	scans += 1
	return area()


func spots() -> int:
	return _alive.size()


## The search area now: {spots, area_m2, centre (unit direction, Vector3.ZERO when empty),
## radius_m (from the centre to its furthest spot), scans}.
func area() -> Dictionary:
	var out: Dictionary = {"spots": _alive.size(), "area_m2": float(_alive.size()) * STEP_M * STEP_M, "centre": Vector3.ZERO, "radius_m": 0.0, "scans": scans}
	if _alive.is_empty():
		return out
	var mean := Vector2.ZERO
	for q: Vector2 in _alive:
		mean += q
	mean /= float(_alive.size())
	var best: Vector2 = _stand[0]
	var bd: float = INF
	for q: Vector2 in _stand:
		var d: float = q.distance_squared_to(mean)
		if d < bd:
			bd = d
			best = q
	var far: float = 0.0
	for q: Vector2 in _alive:
		far = maxf(far, q.distance_to(best))
	out["centre"] = to_dir(best)
	out["radius_m"] = far + STEP_M * 0.5
	return out


## How far a place is from the nearest spot still in the area (INF when the area is empty).
func gap_m(dir: Vector3) -> float:
	var p: Vector2 = to_local(dir)
	var best: float = INF
	for q: Vector2 in _alive:
		best = minf(best, q.distance_to(p))
	return best


## The area's spots as directions, each on open ground (for tools and tests; a screen would
## draw area()).
func spot_dirs() -> PackedVector3Array:
	var out := PackedVector3Array()
	for q: Vector2 in _stand:
		out.append(to_dir(q))
	return out


## Which Part to search for from `at`: the nearest one within range that is not found yet, is in
## signal and lies where Lumi can stand. `parts` is [{id, dir, found}]; `dist` is
## (part, at) -> metres along the ground; `in_signal` is an optional (dir) -> bool.
## Returns {id (-1 when there is nothing to find here), dist_m, impossible: [ids in range that
## lie where nobody can stand]}.
static func pick(parts: Array, at: Vector3, p_range_m: float, dist: Callable, p_open: Callable, in_signal: Callable = Callable()) -> Dictionary:
	var best: int = -1
	var bd: float = INF
	var bad: Array[int] = []
	for p: Dictionary in parts:
		if bool(p.get("found", false)):
			continue
		var d: float = float(dist.call(p, at))
		if d > p_range_m:
			continue
		if in_signal.is_valid() and not bool(in_signal.call(p["dir"])):
			continue
		if not bool(p_open.call((p["dir"] as Vector3).normalized())):
			bad.append(int(p["id"]))
			continue
		if d < bd or (d == bd and int(p["id"]) < best):
			bd = d
			best = int(p["id"])
	bad.sort()
	return {"id": best, "dist_m": bd if best >= 0 else -1.0, "impossible": bad}
