extends RefCounted
## A way over the sea as a line of unit directions with the metres along it (mail_lane.gd finds it).

const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")

var pts: PackedVector3Array
var along := PackedFloat32Array([0.0])
var radius: float


func _init(grid: SphereGrid, cells: Array, p_radius: float) -> void:
	radius = p_radius
	pts = Lane.line(grid, cells)
	for i: int in range(1, pts.size()):
		along.append(along[i - 1] + pts[i - 1].angle_to(pts[i]) * radius)


func length_m() -> float:
	return along[along.size() - 1]


func at(m: float) -> Vector3:
	if pts.size() < 2:
		return pts[0]
	var hi: int = clampi(along.bsearch(m), 1, along.size() - 1)
	return pts[hi - 1].slerp(pts[hi], clampf((m - along[hi - 1]) / maxf(along[hi] - along[hi - 1], 0.001), 0.0, 1.0)).normalized()


## The metres along the way of its point nearest to a place.
func nearest_m(p: Vector3) -> float:
	var dir: Vector3 = p.normalized()
	var best: int = 0
	for i: int in pts.size():
		if pts[i].distance_squared_to(dir) < pts[best].distance_squared_to(dir):
			best = i
	return along[best]


## How far a place lies beside the way.
func off_m(p: Vector3) -> float:
	return at(nearest_m(p)).angle_to(p.normalized()) * radius
