extends RefCounted
## [late] The line of The Kite Flight (kite_flight.gd): off the rail towards -Z, a wide turn over the sea on the +X
## side, low over the water behind the mast, up a little and round on the -X side, past the foot of the mast and
## down on the landing deck. Local metres, the mast's own origin; Lumi's feet in the glider are on the line.
## PLAN is seen from above (x, z); HEIGHT is [metres along the plan, height], stretched to the plan's true length.

const START := Vector3(0.0, 32.65, -1.4)
const END := Vector3(16.0, 0.85, 26.9)
const DS: float = 1.0
const PLAN: Array[Vector2] = [Vector2(0, -1.4), Vector2(0, -9), Vector2(1, -17), Vector2(8.5, -29), Vector2(24, -36), Vector2(42, -34), Vector2(58, -31.5),
	Vector2(76, -37), Vector2(87.5, -54), Vector2(86, -76), Vector2(69, -91.5), Vector2(42, -94.5), Vector2(12, -91), Vector2(-20, -88), Vector2(-50, -88),
	Vector2(-75, -78.5), Vector2(-87, -57), Vector2(-82, -34), Vector2(-62, -21), Vector2(-38, -20.5), Vector2(-14, -24.5), Vector2(5.5, -20.5),
	Vector2(15, -5.5), Vector2(16, 11), Vector2(16, 26.9)]
const HEIGHT: Array[Vector2] = [Vector2(0, 32.65), Vector2(1.6, 32.6), Vector2(8, 31.1), Vector2(25, 27.2), Vector2(60, 22.5), Vector2(100, 19), Vector2(150, 14.5),
	Vector2(200, 8.7), Vector2(235, 5.5), Vector2(262, 4.7), Vector2(290, 5.7), Vector2(320, 7.7), Vector2(350, 8.7), Vector2(380, 8.7), Vector2(410, 7.9),
	Vector2(430, 7.2), Vector2(446, 6.2), Vector2(463, 3.9), Vector2(478, 1.6), Vector2(487, 0.93), Vector2(493, 0.85), Vector2(501, 0.85)]
const SPEED: Dictionary = {"min": 9.5, "max": 16.0, "gravity": 1.0, "drag": 0.0033, "friction": 0.1, "end": 2.0}
const MAX_BANK: float = 0.6

static var _data: Dictionary = {}


## {pos: PackedVector3Array, bank: PackedFloat32Array (+ right), speed, ds, length, curve: Curve3D}
static func data() -> Dictionary:
	if _data.is_empty():
		_data = _make()
	return _data


static func length() -> float:
	return data()["length"]


static func bank(s: float) -> float:
	var b: PackedFloat32Array = data()["bank"]
	var x: float = clampf(s / float(data()["ds"]), 0.0, b.size() - 1.001)
	return lerpf(b[int(x)], b[int(x) + 1], x - int(x))


## x right, y up (leaning into the bend), z back.
static func frame(s: float) -> Transform3D:
	var c: Curve3D = data()["curve"]
	var l: float = length()
	var t: Vector3 = (c.sample_baked(minf(s + 0.3, l), true) - c.sample_baked(maxf(s - 0.3, 0.0), true)).normalized()
	var r: Vector3 = t.cross(Vector3.UP).normalized()
	return Transform3D(Basis(r, r.cross(t).normalized(), -t) * Basis(Vector3.BACK, -bank(s)), c.sample_baked(clampf(s, 0.0, l), true))


static func _make() -> Dictionary:
	var fine := PackedVector3Array()
	for p: Vector2 in _spline(PLAN, Vector2(0, -1), Vector2(0, 1)):
		fine.append(Vector3(p.x, 0, p.y))
	var plan: PackedVector3Array = _even(fine)
	var n: int = plan.size()
	var px := PackedFloat32Array()
	var pz := PackedFloat32Array()
	for p: Vector3 in plan:
		px.append(p.x)
		pz.append(p.z)
	for k: int in 2:
		px = _smooth(px, 8)
		pz = _smooth(pz, 8)
	var hs: PackedVector2Array = _spline(HEIGHT, Vector2(1, 0), Vector2(1, 0))
	var py := PackedFloat32Array()
	var j: int = 0
	for i: int in n:
		var s: float = float(i) / (n - 1) * HEIGHT[HEIGHT.size() - 1].x
		while j < hs.size() - 2 and hs[j + 1].x < s:
			j += 1
		py.append(lerpf(hs[j].y, hs[j + 1].y, clampf(inverse_lerp(hs[j].x, hs[j + 1].x, s), 0.0, 1.0)))
	py = _smooth(py, 4)
	var line := PackedVector3Array()
	for i: int in n:
		line.append(Vector3(px[i], py[i], pz[i]))
	var pos: PackedVector3Array = _even(line)
	n = pos.size()
	var c := Curve3D.new()
	c.bake_interval = 0.25
	for i: int in n:
		var h: Vector3 = (pos[mini(i + 1, n - 1)] - pos[maxi(i - 1, 0)]) / (6.0 if i > 0 and i < n - 1 else 3.0)
		c.add_point(pos[i], -h, h)
	var total: float = c.get_baked_length()
	var ds: float = total / (n - 1)
	# As fast as the ride will take him (its own sum), and so how far a glider leans to turn like that.
	var bk := PackedFloat32Array()
	var sp := PackedFloat32Array()
	var v: float = 5.7
	for i: int in n:
		var a: Vector3 = pos[maxi(i - 1, 0)]
		var b: Vector3 = pos[mini(i + 1, n - 1)]
		var bend: float = 0.0
		if i > 0 and i < n - 1:
			var t0: Vector3 = (pos[i] - a).normalized()
			var t1: Vector3 = (b - pos[i]).normalized()
			bend = (t1 - t0).dot((b - a).normalized().cross(Vector3.UP).normalized()) / ds
		bk.append(clampf(atan(v * v * bend / 9.8), -MAX_BANK, MAX_BANK))
		sp.append(v)
		var g: float = 9.8 * (a.y - b.y) / maxf(a.distance_to(b), 0.01) - 0.1 - 0.0033 * v * v
		v = sqrt(maxf(v * v + 2.0 * ds * (g if v > 9.5 else absf(g) + 1.6), 4.0))
		v = minf(minf(v, 16.0), sqrt(4.0 + 7.2 * (n - 1 - i) * ds))
	for k: int in 3:
		bk = _smooth(bk, 7)
	for i: int in n:
		bk[i] *= smoothstep(5.0, 14.0, i * ds) * (1.0 - smoothstep(total - 18.0, total - 9.0, i * ds))
	return {"pos": pos, "bank": bk, "speed": sp, "ds": ds, "length": total, "curve": c}


## A spline with even curvature through `p` (t0, t1: its directions at the ends), finely sampled.
static func _spline(p: Array[Vector2], t0: Vector2, t1: Vector2) -> PackedVector2Array:
	var n: int = p.size()
	var h := PackedFloat64Array()
	for i: int in n - 1:
		h.append(p[i].distance_to(p[i + 1]))
	var cp := PackedFloat64Array([0.0])
	var dp := PackedVector2Array([t0])
	for i: int in range(1, n - 1):
		var rhs: Vector2 = ((p[i] - p[i - 1]) * (h[i] / h[i - 1]) + (p[i + 1] - p[i]) * (h[i - 1] / h[i])) * 3.0
		var den: float = 2.0 * (h[i] + h[i - 1]) - h[i] * cp[i - 1]
		cp.append(h[i - 1] / den)
		dp.append((rhs - dp[i - 1] * h[i]) / den)
	var m := PackedVector2Array()
	m.resize(n)
	m[n - 1] = t1
	for i: int in range(n - 2, -1, -1):
		m[i] = dp[i] - m[i + 1] * cp[i]
	m[0] = t0
	var out := PackedVector2Array()
	for i: int in n - 1:
		for k: int in 20:
			out.append(p[i].bezier_interpolate(p[i] + m[i] * h[i] / 3.0, p[i + 1] - m[i + 1] * h[i] / 3.0, p[i + 1], k / 20.0))
	out.append(p[n - 1])
	return out


## The same line at even steps of about DS, first and last point kept.
static func _even(p: PackedVector3Array) -> PackedVector3Array:
	var total: float = 0.0
	for i: int in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	var n: int = roundi(total / DS)
	var out := PackedVector3Array([p[0]])
	var i2: int = 0
	var done: float = 0.0
	var l: float = p[0].distance_to(p[1])
	for k: int in range(1, n):
		var at: float = total * k / n
		while done + l < at and i2 < p.size() - 2:
			done += l
			i2 += 1
			l = p[i2].distance_to(p[i2 + 1])
		out.append(p[i2].lerp(p[i2 + 1], (at - done) / maxf(l, 1e-6)))
	out.append(p[p.size() - 1])
	return out


## A running mean over 2 w + 1 values; the ends stay where they are.
static func _smooth(a: PackedFloat32Array, w: int) -> PackedFloat32Array:
	var n: int = a.size()
	var sum := PackedFloat64Array([0.0])
	for x: float in a:
		sum.append(sum[sum.size() - 1] + x)
	var out := PackedFloat32Array()
	for i: int in n:
		var k: int = mini(w, mini(i, n - 1 - i))
		out.append((sum[i + k + 1] - sum[i - k]) / (2 * k + 1))
	return out
