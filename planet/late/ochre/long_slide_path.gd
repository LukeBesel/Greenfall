extends RefCounted
## [late] The line of The Long Slide (long_slide.gd): from the gallery of the Night Sun's tower round it about
## one and three quarter times and out along +Z to the landing deck. Local metres, the tower's own origin.
## The plan is a spline through POINTS, smoothed; the height comes from the slopes in SLOPES (scaled so that it
## ends exactly on the deck). A place on the line is a distance `s` along it.

const START := Vector3(0.0, 58.2, 6.0)
const END_Y: float = 0.45
const DS: float = 0.5
## The tower's side of the plan, turning points as [angle from +Z toward +X (degrees), metres from the axis].
const ROUND: Array[Vector2] = [Vector2(46, 17.6), Vector2(76, 16.7), Vector2(108, 16.0), Vector2(140, 15.7), Vector2(170, 15.7), Vector2(200, 15.8),
	Vector2(230, 16.5), Vector2(260, 17.6), Vector2(290, 19.2), Vector2(318, 20.8), Vector2(345, 21.9), Vector2(370, 22.0), Vector2(395, 21.2),
	Vector2(420, 19.8), Vector2(448, 18.2), Vector2(478, 17.2), Vector2(508, 16.8), Vector2(540, 16.8), Vector2(570, 17.1), Vector2(598, 17.4)]
const OUT: Array[Vector2] = [Vector2(-17.0, 0.0), Vector2(-16.2, 7.6), Vector2(-13.6, 14.8), Vector2(-9.8, 21.4), Vector2(-5.9, 27.8), Vector2(-2.7, 34.3),
	Vector2(-0.7, 40.8), Vector2(0.0, 47.0)]
## [metres along the plan, degrees down]. The airy drop is at 110 to 131 m, the hump at 229 m.
const SLOPES: Array[Vector2] = [Vector2(0, 0), Vector2(2.2, 0), Vector2(9, 15), Vector2(20, 17), Vector2(45, 12), Vector2(75, 9.5), Vector2(97, 10), Vector2(110, 27),
	Vector2(119, 32), Vector2(131, 32), Vector2(147, 15), Vector2(168, 10), Vector2(182, 13), Vector2(196, 18.5), Vector2(206, 14), Vector2(216, 8), Vector2(223, 0),
	Vector2(229, -7), Vector2(233, -6), Vector2(239, 6), Vector2(244, 7.5), Vector2(249, 0), Vector2(400, 0)]
const SCALED := Vector2(9.0, 212.0)  # the slopes between these are scaled to meet the deck

static var _data: Dictionary = {}


## {pos, tan, right, up: PackedVector3Array every `ds` m; bank, bend: PackedFloat32Array (radians; 1/m, + = right);
##  ds, length, curve: Curve3D}
static func data() -> Dictionary:
	if _data.is_empty():
		_data = _make()
	return _data


static func length() -> float:
	return data()["length"]


## The line's frame at `s`: x right, y up (banked), z back, origin on the glass where Lumi's feet are.
static func frame(s: float) -> Transform3D:
	var d: Dictionary = data()
	var pos: PackedVector3Array = d["pos"]
	var up: PackedVector3Array = d["up"]
	var tn: PackedVector3Array = d["tan"]
	var x: float = clampf(s / float(d["ds"]), 0.0, pos.size() - 1.001)
	var i: int = int(x)
	var f: float = x - i
	var t: Vector3 = tn[i].lerp(tn[i + 1], f).normalized()
	var u: Vector3 = up[i].lerp(up[i + 1], f)
	var r: Vector3 = t.cross(u).normalized()
	return Transform3D(Basis(r, r.cross(t).normalized(), -t), pos[i].cubic_interpolate(pos[i + 1], pos[maxi(i - 1, 0)], pos[mini(i + 2, pos.size() - 1)], f))


static func bank(s: float) -> float:
	var d: Dictionary = data()
	var b: PackedFloat32Array = d["bank"]
	var x: float = clampf(s / float(d["ds"]), 0.0, b.size() - 1.001)
	return lerpf(b[int(x)], b[int(x) + 1], x - int(x))


static func _make() -> Dictionary:
	var ctl := PackedVector2Array([Vector2(0, START.z), Vector2(0, START.z + 1.6)])
	for deg: float in [24.0, 48.0, 72.0]:
		ctl.append(Vector2(8.6 * (1.0 - cos(deg_to_rad(deg))), START.z + 1.6 + 8.6 * sin(deg_to_rad(deg))))
	for p: Vector2 in ROUND:
		ctl.append(Vector2(sin(deg_to_rad(p.x)), cos(deg_to_rad(p.x))) * p.y)
	for p: Vector2 in OUT:
		ctl.append(p)
	# The plan at even steps.
	var fine: PackedVector2Array = _spline(ctl, Vector2(0, 1), Vector2(0, 1))
	var plan: PackedVector2Array = _even2(fine, DS)
	var px := PackedFloat32Array()
	var pz := PackedFloat32Array()
	for p: Vector2 in plan:
		px.append(p.x)
		pz.append(p.y)
	for k: int in 2:
		px = _smooth(px, 14)
		pz = _smooth(pz, 14)
	# The slopes, scaled to land on the deck.
	var n: int = px.size()
	var free := PackedFloat32Array()
	var fixed := PackedFloat32Array()
	for i: int in n:
		var s: float = i * DS
		var g: float = _slope(s)
		var k: float = smoothstep(SCALED.x - 3.0, SCALED.x + 3.0, s) * (1.0 - smoothstep(SCALED.y - 4.0, SCALED.y + 4.0, s))
		free.append(tan(deg_to_rad(g)) * k)
		fixed.append(tan(deg_to_rad(g)) * (1.0 - k))
	for k: int in 2:
		free = _smooth(free, 8)
		fixed = _smooth(fixed, 8)
	var a: float = 0.0
	var b: float = 0.0
	for i: int in n - 1:
		a += (free[i] + free[i + 1]) * 0.5 * DS
		b += (fixed[i] + fixed[i + 1]) * 0.5 * DS
	var m: float = (START.y - END_Y - b) / a
	var line := PackedVector3Array()
	var y: float = START.y
	for i: int in n:
		if i > 0:
			y -= (free[i - 1] * m + fixed[i - 1] + free[i] * m + fixed[i]) * 0.5 * DS
		line.append(Vector3(px[i], y, pz[i]))
	# Even steps along the line itself, then its frames.
	var pos: PackedVector3Array = _even3(line, DS)
	n = pos.size()
	var ds: float = 0.0  # DS or a hair more
	for i: int in n - 1:
		ds += pos[i].distance_to(pos[i + 1]) / (n - 1)
	var tn := PackedVector3Array()
	for i: int in n:
		tn.append((pos[mini(i + 1, n - 1)] - pos[maxi(i - 1, 0)]).normalized())
	tn[0] = (tn[1] * 2.0 - tn[2]).normalized()
	tn[n - 1] = Vector3(0, 0, 1)
	var bend := PackedFloat32Array()
	for i: int in n:
		var dt: Vector3 = tn[mini(i + 1, n - 1)] - tn[maxi(i - 1, 0)]
		var r: Vector3 = tn[i].cross(Vector3.UP).normalized()
		bend.append(dt.dot(r) / (2.0 * DS))
	bend = _smooth(bend, 6)
	# How fast he comes through (the ride's own sum, near enough) says how far the glass leans in.
	var bk := PackedFloat32Array()
	var v: float = 3.0
	for i: int in n:
		v = sqrt(clampf(v * v + 2.0 * DS * (0.6 * 9.8 * -tn[i].y - 0.35 - 0.009 * v * v), 9.0, 256.0))
		bk.append(clampf(atan(v * v * bend[i] / 9.8) * 0.72, -0.56, 0.56) * smoothstep(1.0, 8.0, i * DS) * (1.0 - smoothstep((n - 1) * DS - 16.0, (n - 1) * DS - 7.0, i * DS)))
	for k: int in 2:
		bk = _smooth(bk, 10)
	var up := PackedVector3Array()
	var rt := PackedVector3Array()
	for i: int in n:
		var r: Vector3 = tn[i].cross(Vector3.UP).normalized()
		var u: Vector3 = r.cross(tn[i]).normalized()
		up.append(u * cos(bk[i]) + r * sin(bk[i]))
		rt.append(r * cos(bk[i]) - u * sin(bk[i]))
	var c := Curve3D.new()
	c.bake_interval = 0.25
	var step: int = 4
	var i2: int = 0
	while i2 < n:
		var h: Vector3 = tn[i2] * (step * ds / 3.0)
		c.add_point(pos[i2], -h, h)
		if i2 == n - 1:
			break
		i2 = i2 + step if i2 + step * 2 <= n - 1 else n - 1
	if c.point_count > 1:  # the last piece may be longer than the rest: its handles too
		var z: int = c.point_count - 1
		var l: float = c.get_point_position(z - 1).distance_to(c.get_point_position(z)) / 3.0
		c.set_point_out(z - 1, c.get_point_out(z - 1).normalized() * l)
		c.set_point_in(z, c.get_point_in(z).normalized() * l)
	return {"pos": pos, "tan": tn, "up": up, "right": rt, "bank": bk, "bend": bend, "ds": ds, "length": (n - 1) * ds, "curve": c}


static func _slope(s: float) -> float:
	for i: int in SLOPES.size() - 1:
		if s <= SLOPES[i + 1].x:
			return lerpf(SLOPES[i].y, SLOPES[i + 1].y, inverse_lerp(SLOPES[i].x, SLOPES[i + 1].x, s))
	return 0.0


## A spline with even curvature through `p` (t0, t1: its directions at the ends), finely sampled.
static func _spline(p: PackedVector2Array, t0: Vector2, t1: Vector2) -> PackedVector2Array:
	var n: int = p.size()
	var h := PackedFloat64Array()
	for i: int in n - 1:
		h.append(p[i].distance_to(p[i + 1]))
	# The tangents: a tridiagonal system, solved by sweeping once down and once up.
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
		for k: int in 24:
			var u: float = k / 24.0
			out.append(p[i].bezier_interpolate(p[i] + m[i] * h[i] / 3.0, p[i + 1] - m[i + 1] * h[i] / 3.0, p[i + 1], u))
	out.append(p[n - 1])
	return out


static func _even2(p: PackedVector2Array, ds: float) -> PackedVector2Array:
	var q := PackedVector3Array()
	for v: Vector2 in p:
		q.append(Vector3(v.x, 0, v.y))
	var out := PackedVector2Array()
	for v: Vector3 in _even3(q, ds):
		out.append(Vector2(v.x, v.z))
	return out


## The same line at even steps of `ds` or a hair more, first and last point kept.
static func _even3(p: PackedVector3Array, ds: float) -> PackedVector3Array:
	var at := PackedFloat64Array([0.0])
	for i: int in p.size() - 1:
		at.append(at[i] + p[i].distance_to(p[i + 1]))
	var total: float = at[at.size() - 1]
	var n: int = int(total / ds)
	var out := PackedVector3Array()
	var j: int = 0
	for i: int in n + 1:
		var s: float = total * i / n
		while j < p.size() - 2 and at[j + 1] < s:
			j += 1
		out.append(p[j].lerp(p[j + 1], clampf((s - at[j]) / maxf(at[j + 1] - at[j], 1e-9), 0.0, 1.0)))
	return out


## A soft running mean over k steps either side; the ends stay where they are.
static func _smooth(v: PackedFloat32Array, k: int) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	var sum: float = 0.0
	for i: int in range(-k, k + 1):
		w.append(0.5 + 0.5 * cos(PI * i / (k + 1.0)))
		sum += w[i + k]
	var n: int = v.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		var a: float = 0.0
		for j: int in range(-k, k + 1):
			var q: int = i + j
			var x: float
			if q < 0:
				x = 2.0 * v[0] - v[mini(-q, n - 1)]
			elif q >= n:
				x = 2.0 * v[n - 1] - v[maxi(2 * (n - 1) - q, 0)]
			else:
				x = v[q]
			a += x * w[j + k]
		out[i] = a / sum
	return out
