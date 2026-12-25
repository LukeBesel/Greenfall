extends RefCounted
## A race's way over the ground or the sea: a line of unit directions with the metres along it. What a
## rival follows, and what the test player steers by. `loop`: its end is its start.

var pts := PackedVector3Array()
var along := PackedFloat32Array()
var radius: float = 1.0


func _init(p_pts: PackedVector3Array, p_radius: float) -> void:
	radius = p_radius
	for p: Vector3 in p_pts:
		if not pts.is_empty() and pts[-1].angle_to(p) * radius < 0.05:
			continue
		along.append(along[-1] + pts[-1].angle_to(p) * radius if not pts.is_empty() else 0.0)
		pts.append(p)


func length_m() -> float:
	return along[-1] if not along.is_empty() else 0.0


func at(m: float) -> Vector3:
	if pts.size() < 2:
		return pts[0]
	var hi: int = clampi(along.bsearch(m), 1, along.size() - 1)
	return pts[hi - 1].slerp(pts[hi], clampf((m - along[hi - 1]) / maxf(along[hi] - along[hi - 1], 0.001), 0.0, 1.0)).normalized()


## The way on at `m` metres, along the ground.
func ahead(m: float) -> Vector3:
	var a: Vector3 = at(maxf(m - 1.5, 0.0))
	var b: Vector3 = at(minf(m + 1.5, length_m()))
	return (b - a).slide(at(m)).normalized()


## The metres along the way of its point nearest to a place, looked for between two marks only: a way
## that crosses itself has more than one.
func nearest_m(p: Vector3, from_m: float = 0.0, to_m: float = INF) -> float:
	var dir: Vector3 = p.normalized()
	var best: float = from_m
	var best_d: float = INF
	for i: int in range(1, pts.size()):
		if along[i] < from_m or along[i - 1] > to_m:
			continue
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(dir, pts[i - 1], pts[i])
		var d: float = on.distance_squared_to(dir)
		if d < best_d:
			best_d = d
			best = clampf(along[i - 1] + pts[i - 1].distance_to(on) * radius, from_m, to_m)
	return best


## Corners taken off, twice: a robot drives a curve, not a zigzag from hex to hex.
static func round_off(p_pts: PackedVector3Array, times: int = 2) -> PackedVector3Array:
	var out: PackedVector3Array = p_pts
	for t: int in times:
		if out.size() < 3:
			return out
		var next := PackedVector3Array([out[0]])
		for i: int in out.size() - 1:
			next.append(out[i].slerp(out[i + 1], 0.25))
			next.append(out[i].slerp(out[i + 1], 0.75))
		next.append(out[-1])
		out = next
	return out
