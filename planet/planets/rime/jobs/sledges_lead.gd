extends RefCounted
## The yard of Derrick Nine's sledges (sledges.gd) as plain numbers: where the dock, the sledges, the old
## posts and the ridges are, and which way a sledge comes home when the cable is laid round some of the
## posts. x along the dock, z out into the snow, in metres; the dock's middle is 0, 0. No nodes in here.

const BAYS: Array[float] = [-1.9, 5.7, -5.7, 1.9]  # each round's own place at the dock
const ROLLER_Z: float = -3.3
const BAY_IN_Z: float = 9.5  # from here a sledge runs straight into its place
const HALF: float = 2.3  # half a sledge
const WIDE: float = 1.2
const COUPLED: float = 6.0  # from the front sledge of the pair to the one behind it
const ROUND_POST: float = 2.3  # a sledge goes round a post this far out
const TRIM: float = 5.0  # how far before and after a bend it turns
const STEP: float = 0.5

const WINCH := Vector2(-11.2, -2.2)
const LEVER := Vector2(-11.2, 0.6)
const SLEDGES: Array[Vector2] = [Vector2(-5, 30), Vector2(17, 41), Vector2(-24, 44), Vector2(5, 47)]
## Nearest to the dock first: so the cable runs, in whatever order Lumi lays it.
const POSTS: Array[Vector2] = [Vector2(-19, 18), Vector2(20, 20), Vector2(-10, 34)]
const RIDGES: Array[Vector3] = [Vector3(12, 23, 3.8), Vector3(-21.5, 31.5, 3.2), Vector3(-8, 21.5, 2.8), Vector3(4, 31, 3.3)]  # x, z, radius
const ROADS: Array = [[], [1], [0, 2], [1]]  # the old road each sledge came by: round these posts


static func roller(k: int) -> Vector2:
	return Vector2(BAYS[k], ROLLER_Z)


## The way a waiting sledge points: along its old road.
static func facing(k: int) -> Vector2:
	var road: Array = ROADS[k]
	var to: Vector2 = _corner(SLEDGES[k], POSTS[road[-1]], POSTS[road[-2]] if road.size() > 1 else Vector2(BAYS[k], BAY_IN_Z)) if not road.is_empty() else Vector2(BAYS[k], BAY_IN_Z)
	return (to - SLEDGES[k]).normalized()


static func _corner(from: Vector2, post: Vector2, to: Vector2) -> Vector2:
	var a: Vector2 = (post - from).normalized()
	var b: Vector2 = (to - post).normalized()
	var out: Vector2 = a - b
	return post + out.normalized() * (ROUND_POST + 0.25 * TRIM * out.length())


## The posts of a lead in the order the cable meets them, from the winch out.
static func in_order(lead: Array) -> Array:
	var out: Array = []
	for p: int in POSTS.size():
		for v: Variant in lead:
			if int(v) == p and not out.has(p):
				out.append(p)
	return out


## Where the sledge's tail starts to where its nose ends, a point each STEP metres. Its middle is at
## s = start_s(k) at first, and in its place at the dock HALF metres before the end.
static func path(k: int, lead: Array) -> PackedVector2Array:
	var from: Vector2 = SLEDGES[k]
	var home := Vector2(BAYS[k], BAY_IN_Z)
	var posts: Array = in_order(lead)
	posts.reverse()
	var pts := PackedVector2Array([from - facing(k) * start_s(k), from])
	for i: int in posts.size():
		var before: Vector2 = from if i == 0 else POSTS[posts[i - 1]]
		var after: Vector2 = home if i == posts.size() - 1 else POSTS[posts[i + 1]]
		pts.append(_corner(before, POSTS[posts[i]], after))
	pts.append(home)
	pts.append(Vector2(BAYS[k], -HALF))
	# Rounded at every point between.
	var fine := PackedVector2Array([pts[0]])
	for i: int in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1] - pts[i]
		var b: Vector2 = pts[i + 1] - pts[i]
		var t: float = minf(TRIM, minf(a.length(), b.length()) * 0.48)
		if i == 1:
			t = minf(t, 1.5)
		var p0: Vector2 = pts[i] + a.normalized() * t
		var p1: Vector2 = pts[i] + b.normalized() * t
		for j: int in 9:
			var u: float = j / 8.0
			fine.append(p0.lerp(pts[i], u).lerp(pts[i].lerp(p1, u), u))
	fine.append(pts[-1])
	var out := PackedVector2Array([fine[0]])
	var left: float = STEP
	for i: int in fine.size() - 1:
		var ln: float = fine[i].distance_to(fine[i + 1])
		var at: float = left
		while at <= ln:
			out.append(fine[i].lerp(fine[i + 1], at / ln))
			at += STEP
		left = at - ln
	out.append(fine[-1])
	return out


static func start_s(k: int) -> float:
	return HALF + 0.4 + (COUPLED if k == 3 else 0.0)


static func at_s(way: PackedVector2Array, s: float) -> Vector2:
	var i: int = clampi(int(s / STEP), 0, way.size() - 2)
	var part: float = STEP if i < way.size() - 2 else maxf(way[i].distance_to(way[i + 1]), 0.001)
	return way[i].lerp(way[i + 1], clampf((s - i * STEP) / part, 0.0, 1.0))


static func length(way: PackedVector2Array) -> float:
	return (way.size() - 2) * STEP + way[-2].distance_to(way[-1])


## What stands in the sledge's way on this path: [x, z] of the first thing met and how far along it is
## met, or {} when it is free. waiting: rounds whose sledges still stand out there.
static func in_the_way(k: int, lead: Array, waiting: Array) -> Dictionary:
	var way: PackedVector2Array = path(k, lead)
	for i: int in range(int(start_s(k) / STEP), way.size()):
		var p: Vector2 = way[i]
		for r: Vector3 in RIDGES:
			if p.distance_to(Vector2(r.x, r.y)) < r.z + WIDE:
				return {"at": Vector2(r.x, r.y), "r": r.z, "s": i * STEP, "ridge": true}
		for o: Variant in waiting:
			if int(o) != k and p.distance_to(SLEDGES[int(o)]) < HALF + WIDE:
				return {"at": SLEDGES[int(o)], "r": HALF, "s": i * STEP, "ridge": false}
		for j: int in POSTS.size():
			if p.distance_to(POSTS[j]) < WIDE + 0.3:
				return {"at": POSTS[j], "r": 0.4, "s": i * STEP, "ridge": false}
	return {}


## The next post to lay the cable round, or to take it off, as a hint: [post, true to lay]; [] when it lies
## as the old road runs.
static func next_post(k: int, lead: Array) -> Array:
	var now: Array = in_order(lead)
	for p: int in now:
		if not (ROADS[k] as Array).has(p):
			return [p, false]
	for p: int in ROADS[k]:
		if not now.has(p):
			return [p, true]
	return []


## The points that must be open ground for the yard to stand somewhere: the roads, the dock and the winch.
static func needs() -> PackedVector2Array:
	var out := PackedVector2Array([WINCH, LEVER, Vector2(-8, -4), Vector2(0, -4), Vector2(8, -4), Vector2(8, 3), Vector2(-8, 3), Vector2(-13, -4)])
	for k: int in SLEDGES.size():
		var way: PackedVector2Array = path(k, ROADS[k])
		for i: int in range(0, way.size(), 7):
			out.append(way[i])
	for p: Vector2 in POSTS:
		out.append(p)
	for r: Vector3 in RIDGES:
		out.append(Vector2(r.x, r.y))
	return out
