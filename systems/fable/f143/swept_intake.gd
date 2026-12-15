extends RefCounted
## F143 prototype. Deciding whether a thrown or bouncing bale went INTO the intake, from the
## path it swept between two physics frames instead of from where it happened to be on a frame.
##
## Today (automation/depot.gd `pad_contains`, called each physics frame for every loose bale):
## a bale is swallowed the first frame its centre is inside a cylinder of the plate's radius
## (1.7 m) reaching 3 m above and below the pad. So a bale arcing 2.9 m over the plate is taken
## out of the air, and a bale clipping the rim is taken or not depending on where the frames fall.
##
## Here the intake is a low slab over the inner part of the plate: within `radius - rim` of the
## axis and between `floor_y` and `catch_y` above the pad. A bale is accepted when the straight
## path between two consecutive positions passes through that slab. Every crossing of the same
## bale is judged the same way and the first accepted one claims it, so a ricochet that crosses
## the plate three times is taken once, or never.
##
## All points are in the depot's own frame (Depot._local): y is height above the pad.

var radius: float = 1.7     # Depot.PAD_RADIUS
var rim: float = 0.3        # a bale's half width: its centre must be this far inside the edge
var catch_y: float = 1.2    # how high above the pad a bale can pass and still be caught
var floor_y: float = -0.3


## True when the segment a -> b passes through the intake slab.
func crosses(a: Vector3, b: Vector3) -> bool:
	return not span(a, b).is_empty()


## The part of the segment inside the slab as [t0, t1] with 0 <= t0 <= t1 <= 1, or [].
func span(a: Vector3, b: Vector3) -> Array:
	var r: float = maxf(radius - rim, 0.0)
	var t0: float = 0.0
	var t1: float = 1.0
	# Height: floor_y <= y(t) <= catch_y.
	var dy: float = b.y - a.y
	if absf(dy) < 1e-9:
		if a.y < floor_y or a.y > catch_y:
			return []
	else:
		var ta: float = (floor_y - a.y) / dy
		var tb: float = (catch_y - a.y) / dy
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 > t1:
			return []
	# Horizontal: |p(t)| <= r, a quadratic in t.
	var p := Vector2(a.x, a.z)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var qa: float = d.length_squared()
	var qc: float = p.length_squared() - r * r
	if qa < 1e-12:
		return [t0, t1] if qc <= 0.0 else []
	var qb: float = 2.0 * p.dot(d)
	var disc: float = qb * qb - 4.0 * qa * qc
	if disc < 0.0:
		return []
	var root: float = sqrt(disc)
	t0 = maxf(t0, (-qb - root) / (2.0 * qa))
	t1 = minf(t1, (-qb + root) / (2.0 * qa))
	return [t0, t1] if t0 <= t1 else []


## Follows one bale through its positions (one per physics frame). Returns the index of the
## frame at which it is accepted, or -1. A bale is accepted at most once.
func first_accept(points: PackedVector3Array) -> int:
	for i: int in range(1, points.size()):
		if crosses(points[i - 1], points[i]):
			return i
	return -1
