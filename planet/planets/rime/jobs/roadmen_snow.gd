extends RefCounted
## The snow round one marker stand and the balls rolled on it (roadmen.gd), without the world: flat
## metres in the stand's own frame (x along the road, y of a Vector2 = the frame's z, toward the road),
## heights read once from the ground. A ball is pushed by whoever walks into it, turns as far as it
## goes, takes up fresh snow and leaves it cleared; left alone it always stops within some metres.

const HALF_M: float = 12.6  # the square of known heights and snow
const N: int = 29  # heights a side
const CELLS: int = 100  # snow a side, a quarter metre each: also the picture the ground shows
const PLAY_M: float = 10.6  # a ball, all of it, stays this near the ring: there is room to get behind it
const LUMI_R: float = 0.62  # his body and a hand's breadth: he never quite touches the solid ball
const ROLL_GRIP: float = 1.1  # m/s2 a rolling ball loses at once, and more the longer nobody pushes it
const GRIP_MORE: float = 1.6
const DOWNHILL: float = 5.5
const FLAT_ENOUGH: float = 0.07  # a gentler slope than this moves no ball
const PRESSED: float = 0.76  # set and patted down, a ball is this flat: a cairn's block of snow
const TOP_MS: float = 5.6


class Ball extends RefCounted:
	var p: Vector2
	var v: Vector2
	var r: float = 0.26
	var turn: Basis = Basis.IDENTITY
	var left_s: float = 9.0  # since the last push
	var rolled: float = 0.0
	var dry: float = 0.0  # metres rolled over cleared snow in a row
	var pushed: bool = false


var heights := PackedFloat32Array()
var cleared := PackedByteArray()  # 0 fresh .. 255 rolled bare
var solids: Array[Vector3] = []  # things a ball stops at: x, z, radius
var grow: float = 0.024  # metres of radius for a metre of fresh snow
var most: float = 0.92
var changed: bool = false


func _init() -> void:
	heights.resize(N * N)
	cleared.resize(CELLS * CELLS)


func height(at: Vector2) -> float:
	var g: Vector2 = ((at + Vector2.ONE * HALF_M) / (HALF_M * 2.0) * (N - 1)).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
	var i := int(g.x)
	var j := int(g.y)
	var f := Vector2(g.x - i, g.y - j)
	var k: int = j * N + i
	return lerpf(lerpf(heights[k], heights[k + 1], f.x), lerpf(heights[k + N], heights[k + N + 1], f.x), f.y)


## Which way is up, as rise per metre along x and z.
func rise(at: Vector2) -> Vector2:
	const D := 0.6
	return Vector2(height(at + Vector2(D, 0)) - height(at - Vector2(D, 0)), height(at + Vector2(0, D)) - height(at - Vector2(0, D))) / (2.0 * D)


## How fast Lumi can push it: a big ball is heavier, and out by the banks the snow is deep.
func pace(b: Ball) -> float:
	return lerpf(5.0, 3.3, clampf((b.r - 0.26) / 0.6, 0.0, 1.0))


## One tick. lumi / going: where he is and how he moves; INF when he is not on the ground here.
func step(b: Ball, dt: float, lumi: Vector2, going: Vector2) -> void:
	b.pushed = false
	var reach: float = LUMI_R + b.r
	var d: Vector2 = b.p - lumi
	var far: float = d.length()
	if far < reach + 0.06 and far > 0.001:
		var n: Vector2 = d / far
		var s: float = going.length()
		var into: float = going.dot(n)
		if into > 0.08:
			b.pushed = true
			b.left_s = 0.0
			var f: Vector2 = going / s
			var want: Vector2 = n * minf(into, pace(b))
			if n.dot(f) > 0.35:
				# Kept in front of him: it swings back to the way he goes, so it can be steered.
				var aside: Vector2 = d - f * d.dot(f)
				want = f * minf(s, pace(b)) - aside * 3.4 * minf(s * 0.5, 1.0)
			b.v = b.v.move_toward(want, 34.0 * dt)
			var short: float = minf(into, pace(b)) - b.v.dot(n)
			if short > 0.0:
				b.v += n * short
		elif b.v.dot(n) < 0.0:
			b.v -= n * b.v.dot(n)  # it rolled against him
		if far < reach:
			b.p += n * minf(reach - far, 5.0 * dt)
	if not b.pushed:
		b.left_s += dt
		var up: Vector2 = rise(b.p)
		if up.length() > FLAT_ENOUGH and b.v.length() > 0.05:
			b.v -= up * DOWNHILL * maxf(0.0, 1.0 - b.left_s * 0.75) * dt
		b.v = b.v.move_toward(Vector2.ZERO, (ROLL_GRIP + GRIP_MORE * b.left_s) * dt)
	b.v = b.v.limit_length(TOP_MS)
	_move(b, dt)


func _move(b: Ball, dt: float) -> void:
	var from: Vector2 = b.p
	var to: Vector2 = from + b.v * dt
	for s: Vector3 in solids:
		var out: Vector2 = to - Vector2(s.x, s.y)
		if out.length() < s.z + b.r and out.length() > 0.001:
			out = out.normalized()
			to = Vector2(s.x, s.y) + out * (s.z + b.r)
			b.v -= out * minf(b.v.dot(out), 0.0)
	if to.length() > PLAY_M - b.r:
		var out: Vector2 = to.normalized()
		to = out * (PLAY_M - b.r)
		b.v -= out * maxf(b.v.dot(out), 0.0)
	b.p = to
	var way: Vector2 = to - from
	var m: float = way.length()
	if m < 0.0001:
		return
	b.rolled += m
	b.turn = (Basis(Vector3(way.y, 0.0, -way.x) / m, m / b.r) * b.turn).orthonormalized()
	var fresh: float = _fresh_ahead(b, way / m)
	b.dry = 0.0 if fresh > 0.4 else b.dry + m
	b.r = minf(b.r + grow * m * fresh, most)
	_clear(b.p, b.r * 0.72)


## 0 to 1: the snow it is just about to roll over.
func _fresh_ahead(b: Ball, ahead: Vector2) -> float:
	var at: Vector2 = b.p + ahead * (b.r * 0.72 + 0.3)
	var side := Vector2(-ahead.y, ahead.x) * b.r * 0.5
	return 1.0 - (_bare(at) * 2.0 + _bare(at + side) + _bare(at - side)) / 4.0


func _bare(at: Vector2) -> float:
	var c: Vector2 = (at + Vector2.ONE * HALF_M) / (HALF_M * 2.0) * CELLS
	if c.x < 0.0 or c.y < 0.0 or c.x >= CELLS or c.y >= CELLS:
		return 1.0
	return minf(cleared[int(c.y) * CELLS + int(c.x)] / 160.0, 1.0)


func _clear(at: Vector2, r: float) -> void:
	const M := HALF_M * 2.0 / CELLS
	var c: Vector2 = (at + Vector2.ONE * HALF_M) / M - Vector2.ONE * 0.5
	var reach: float = r / M + 1.0
	for j: int in range(maxi(int(c.y - reach), 0), mini(int(c.y + reach) + 2, CELLS)):
		for i: int in range(maxi(int(c.x - reach), 0), mini(int(c.x + reach) + 2, CELLS)):
			var in_m: float = r - Vector2(i - c.x, j - c.y).length() * M
			var v: int = int(clampf(in_m / M + 0.5, 0.0, 1.0) * 255.0)
			var k: int = j * CELLS + i
			if v > cleared[k]:
				cleared[k] = v
				changed = true


## Two balls never lie in one another.
func part(a: Ball, b: Ball) -> void:
	var d: Vector2 = b.p - a.p
	var gap: float = a.r + b.r - d.length()
	if gap <= 0.0 or d.length() < 0.001:
		return
	var n: Vector2 = d.normalized()
	var hit: float = (a.v - b.v).dot(n)
	if hit > 0.0:
		b.v += n * hit * 0.9
		b.left_s = minf(b.left_s, 0.4)
		if not a.pushed:
			a.v -= n * hit * 0.6
	(b if not b.pushed else a).p += n * gap * (1.0 if not b.pushed else -1.0)


# --- The rules of a marker ---------------------------------------------------------------------------

## The radius a ball has once it is up: what is too much is patted off, so the marker stands well.
static func trimmed(r: float, need: float) -> float:
	return clampf(r, need, need * 1.14)


## Whether a ball lies in the ring, or against what already stands there.
static func in_ring(b: Ball, ring: Vector2, foot_r: float) -> bool:
	return b.p.distance_to(ring) < (1.2 if foot_r <= 0.0 else foot_r + b.r + 0.4)


## Where the balls of one column sit: heights of their middles over the ground, from the bottom.
static func seats(radii: Array) -> Array[float]:
	var out: Array[float] = []
	var y: float = 0.0
	for k: int in radii.size():
		var r: float = float(radii[k])
		y = r * PRESSED * 0.92 if k == 0 else y + (float(radii[k - 1]) + r) * PRESSED * 0.9 + 0.03
		out.append(y)
	return out


static func top_of(radii: Array) -> float:
	return 0.0 if radii.is_empty() else seats(radii)[-1] + float(radii[-1]) * PRESSED * 0.95


## The place to fill next: [column, place in it], or [] when all are up. The bottoms first.
static func next_place(cols: Array, up: Array) -> Array:
	var k: int = up.size()
	var n: int = 0
	var most_: int = 0
	for c: Array in cols:
		most_ = maxi(most_, c.size())
	for level: int in most_:
		for c: int in cols.size():
			if level < (cols[c] as Array).size():
				if n == k:
					return [c, level]
				n += 1
	return []


## The radii that are up, column by column.
static func columns(cols: Array, up: Array) -> Array:
	var out: Array = []
	for c: Array in cols:
		out.append([])
	for k: int in up.size():
		var at: Array = next_place(cols, up.slice(0, k))
		if not at.is_empty():
			(out[at[0]] as Array).append(float(up[k]))
	return out
