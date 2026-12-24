extends RefCounted
## The flagged track round Snowcat Depot (snowcat.gd), found once from the ground itself: one closed ring
## round the base, over dry, open and gentle snow. The place is cut into SPOKES directions and RINGS
## distances; the cheapest way round is the track. Looked for once per save, then only read back.

const SPOKES: int = 40
const RINGS: int = 16
const RING_M: float = 2.5
const NEAR_M: float = 41.0
const LIKE_M: float = 46.0      # the distance it keeps to where the ground does not matter
const STEP_M: float = 2.0       # between the points of the finished line
const WIDE_M: float = 3.2       # free on either side of the line
const WALL: float = 1.0e6


## The cheapest closed ring: a ring index for each spoke, [] when there is none. cost: SPOKES rows of
## RINGS numbers, WALL and more where the cat cannot go; high: the ground's height there, in metres.
static func round_way(cost: Array, high: Array) -> PackedInt32Array:
	var best := PackedInt32Array()
	var best_cost: float = WALL
	for first: int in RINGS:
		if float(cost[0][first]) >= WALL:
			continue
		var sum := PackedFloat32Array()
		sum.resize(RINGS)
		sum.fill(WALL * 2.0)
		sum[first] = cost[0][first]
		var from: Array[PackedInt32Array] = []
		for s: int in range(1, SPOKES + 1):
			var row: int = s % SPOKES
			var now := PackedFloat32Array()
			var back := PackedInt32Array()
			for r: int in RINGS:
				var low: float = WALL * 2.0
				var by: int = -1
				for q: int in range(maxi(0, r - 1), mini(RINGS, r + 2)):
					var c: float = sum[q] + absf(float(high[row][r]) - float(high[s - 1][q])) * 3.0 + absf(r - q) * 0.4
					if c < low:
						low = c
						by = q
				now.append(minf(low + float(cost[row][r]), WALL * 2.0))
				back.append(by)
			sum = now
			from.append(back)
		if sum[first] < best_cost:
			best_cost = sum[first]
			best = PackedInt32Array()
			best.resize(SPOKES)
			var r: int = first
			for s: int in range(SPOKES, 0, -1):
				r = from[s - 1][r]
				best[s - 1] = r
	return best


## The ring's distances, rounded off so that the cat's broad turns can follow them.
static func soften(way: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for r: int in way:
		out.append(NEAR_M + r * RING_M)
	for k: int in 2:
		var was: PackedFloat32Array = out.duplicate()
		for s: int in out.size():
			out[s] = was[s] * 0.5 + (was[s - 1] + was[(s + 1) % was.size()]) * 0.25
	return out


## Points STEP_M apart on the closed line through the spokes' distances, in the base's own x and z.
static func line(far: PackedFloat32Array) -> PackedVector2Array:
	var fine := PackedVector2Array()
	var n: int = far.size()
	for s: int in n:
		for k: int in 8:
			var t: float = k / 8.0
			var d: float = cubic_interpolate(far[s], far[(s + 1) % n], far[s - 1], far[(s + 2) % n], t)
			var a: float = TAU * (s + t) / n
			fine.append(Vector2(sin(a), cos(a)) * d)
	fine.append(fine[0])
	var length: float = 0.0
	for i: int in range(1, fine.size()):
		length += fine[i].distance_to(fine[i - 1])
	var want: int = roundi(length / STEP_M)
	var gap: float = length / want
	var out := PackedVector2Array([fine[0]])
	var left: float = gap
	for i: int in range(1, fine.size()):
		var a: Vector2 = fine[i - 1]
		var ln: float = a.distance_to(fine[i])
		var at: float = 0.0
		while ln - at >= left and out.size() < want:
			at += left
			out.append(a.lerp(fine[i], at / ln))
			left = gap
		left -= ln - at
	return out


## The point of a line nearest to p.
static func nearest(pts: PackedVector2Array, p: Vector2) -> int:
	var best: int = 0
	var low: float = INF
	for i: int in pts.size():
		var d: float = pts[i].distance_squared_to(p)
		if d < low:
			low = d
			best = i
	return best
