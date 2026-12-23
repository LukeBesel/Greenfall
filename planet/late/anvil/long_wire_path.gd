extends RefCounted
## [late] The line of The Long Wire (long_wire.gd): from the winch tower round four pylons, one and a half times, down
## through the old gantry crane and along the slag channel to the landing. Local metres.
## The cable comes first: straight, sagging spans between great wheels that it goes round on their outside. Lumi's
## feet hang HANG metres under it, straight down on the spans and swung outward round a wheel. A place on the line is a
## distance `s` along the path of his feet.

const HANG: float = 3.0
const DS: float = 0.5
const WHEEL_R: float = 8.2       # the cable's turn, before it is smoothed
const START := Vector2(-15.0, 11.0)
const START_Y: float = 34.7      # the cable over the start deck
const START_LEVEL: float = 5.6   # m of level cable, over the deck and its boom
const CRANE_Z: float = 7.0       # the shoe under the crane's girder
const CRANE_Y: float = 9.4
const END_Z: float = 32.6
const END_LEVEL: float = 6.0
const END_Y: float = 3.45        # the cable over the landing: his feet at 0.45
## The wheels in the order he meets them: x, z, height of the cable; all turned to the left.
const WHEELS: Array[Vector3] = [Vector3(30.0, 20.0, 32.4), Vector3(11.0, -28.0, 30.4), Vector3(-26.0, -26.0, 28.4), Vector3(-26.6, 18.0, 26.2),
	Vector3(30.0, 20.0, 23.2), Vector3(11.0, -28.0, 20.6)]
## How far the cable hangs through on each span: more each time.
const SAG: Array[float] = [3.0, 3.2, 3.5, 4.0, 5.2, 4.8, 2.2, 0.5]
## What the ride's sum is made with (systems/late/late_ride.gd).
const SPEED := {"min": 7.0, "max": 17.4, "gravity": 1.1, "drag": 0.0014, "friction": 0.06, "end": 2.4}

static var _data: Dictionary = {}


## {pos: his feet, wire: the cable over them, tan, PackedVector3Array every `ds` m; bank, speed: PackedFloat32Array;
##  ds, length, curve: Curve3D, wheels: [{at: Vector3, r, from, to: metres along}]}
static func data() -> Dictionary:
	if _data.is_empty():
		_data = _make()
	return _data


static func length() -> float:
	return data()["length"]


static func bank(s: float) -> float:
	return _num(data()["bank"], s)


static func _num(b: PackedFloat32Array, s: float) -> float:
	var x: float = clampf(s / float(data()["ds"]), 0.0, b.size() - 1.001)
	return lerpf(b[int(x)], b[int(x) + 1], x - int(x))


static func _at(p: PackedVector3Array, s: float) -> Vector3:
	var x: float = clampf(s / float(data()["ds"]), 0.0, p.size() - 1.001)
	var i: int = int(x)
	return p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], x - i)


## Where his feet are at `s`.
static func feet(s: float) -> Vector3:
	return _at(data()["pos"], s)


## The cable over him at `s`: x right, y up, z back, origin in the middle of the cable. Upright, never banked.
static func wire(s: float) -> Transform3D:
	var w: PackedVector3Array = data()["wire"]
	var p: Vector3 = _at(w, s)
	var t: Vector3 = (_at(w, s + 0.4) - _at(w, s - 0.4)).normalized()
	var r: Vector3 = t.cross(Vector3.UP).normalized()
	return Transform3D(Basis(r, r.cross(t).normalized(), -t), p)


static func _right(t: Vector2) -> Vector2:
	return Vector2(-t.y, t.x)


static func _make() -> Dictionary:
	# The plan: tangents from wheel to wheel, with the height along each piece.
	var fine := PackedVector3Array()
	var marks: Array[Dictionary] = []
	var n: int = WHEELS.size()
	var dirs := PackedVector2Array()   # the way along each span
	for i: int in n + 1:
		if i == 0:
			var d: Vector2 = Vector2(WHEELS[0].x, WHEELS[0].y) - START
			var a: float = sqrt(d.length_squared() - WHEEL_R * WHEEL_R)
			dirs.append((d * a + _right(d) * WHEEL_R).normalized())
		elif i == n:
			dirs.append(Vector2(0, 1))
		else:
			dirs.append((Vector2(WHEELS[i].x, WHEELS[i].y) - Vector2(WHEELS[i - 1].x, WHEELS[i - 1].y)).normalized())
	var from: Vector2 = START
	var y: float = START_Y
	fine.append(Vector3(from.x, y, from.y))
	from += dirs[0] * START_LEVEL
	for i: int in n:
		var c := Vector2(WHEELS[i].x, WHEELS[i].y)
		_span(fine, from, c + _right(dirs[i]) * WHEEL_R, y, WHEELS[i].z, SAG[i])
		y = WHEELS[i].z
		var a0: float = _right(dirs[i]).angle()
		var turn: float = fposmod(a0 - _right(dirs[i + 1]).angle(), TAU)
		for k: int in range(1, 33):
			var q: Vector2 = c + Vector2.from_angle(a0 - turn * k / 32.0) * WHEEL_R
			fine.append(Vector3(q.x, y, q.y))
		from = c + _right(dirs[i + 1]) * WHEEL_R
	var x: float = from.x
	_span(fine, from, Vector2(x, CRANE_Z), y, CRANE_Y, SAG[n])
	_span(fine, Vector2(x, CRANE_Z), Vector2(x, END_Z - END_LEVEL), CRANE_Y, END_Y, SAG[n + 1])
	fine.append(Vector3(x, END_Y, END_Z))
	var w: PackedVector3Array = _even(fine, DS)
	var m: int = w.size()
	w = _smooth3(w, 7, 2)
	# How fast he comes through (the ride's own sum, near enough) says how far he swings out.
	var bk := PackedFloat32Array()
	var v: float = 3.6
	for i: int in m:
		var t: Vector3 = w[mini(i + 1, m - 1)] - w[maxi(i - 1, 0)]
		var t0: Vector3 = (w[i] - w[maxi(i - 2, 0)]) * Vector3(1, 0, 1)
		var t1: Vector3 = (w[mini(i + 2, m - 1)] - w[i]) * Vector3(1, 0, 1)
		var bend: float = 0.0
		if i > 2 and i < m - 3:
			bend = t0.normalized().signed_angle_to(t1.normalized(), Vector3.DOWN) / (2.0 * DS)
		v = sqrt(clampf(v * v + 2.0 * DS * (float(SPEED["gravity"]) * 9.8 * -t.normalized().y - float(SPEED["friction"]) - float(SPEED["drag"]) * v * v), 42.0, 302.0))
		bk.append(clampf(atan(v * v * bend / 9.8) * 0.68, -0.52, 0.52))
	for k: int in 2:
		bk = _smooth(bk, 11)
	var pos := PackedVector3Array()
	for i: int in m:
		var t: Vector3 = ((w[mini(i + 1, m - 1)] - w[maxi(i - 1, 0)]) * Vector3(1, 0, 1)).normalized()
		var r: Vector3 = t.cross(Vector3.UP)
		pos.append(w[i] - (Vector3.UP * cos(bk[i]) + r * sin(bk[i])) * HANG)
	# From here on in steps along the path of his feet.
	var at := PackedFloat64Array([0.0])
	for i: int in m - 1:
		at.append(at[i] + pos[i].distance_to(pos[i + 1]))
	var total: float = at[m - 1]
	var cnt: int = int(total / DS)
	var ds: float = total / cnt
	var f2 := PackedVector3Array()
	var w2 := PackedVector3Array()
	var b2 := PackedFloat32Array()
	var j: int = 0
	for i: int in cnt + 1:
		var s: float = ds * i
		while j < m - 2 and at[j + 1] < s:
			j += 1
		var u: float = clampf((s - at[j]) / (at[j + 1] - at[j]), 0.0, 1.0)
		var p0: int = maxi(j - 1, 0)
		var p1: int = mini(j + 2, m - 1)
		f2.append(pos[j].cubic_interpolate(pos[j + 1], pos[p0], pos[p1], u))
		w2.append(w[j].cubic_interpolate(w[j + 1], w[p0], w[p1], u))
		b2.append(lerpf(bk[j], bk[j + 1], u))
	for q: int in n:  # where the finished cable goes round each wheel
		var c := Vector3(WHEELS[q].x, WHEELS[q].z, WHEELS[q].y)
		var near: float = INF
		var a: int = -1
		var b: int = 0
		for i: int in cnt + 1:
			if absf(w2[i].y - c.y) < 2.0:
				var d: float = Vector2(w2[i].x - c.x, w2[i].z - c.z).length()
				near = minf(near, d)
				if d < WHEEL_R + 0.25:
					a = i if a < 0 else a
					b = i
		marks.append({"at": c, "r": near, "from": a * ds, "to": b * ds})
	var tn := PackedVector3Array()
	for i: int in cnt + 1:
		tn.append((f2[mini(i + 1, cnt)] - f2[maxi(i - 1, 0)]).normalized())
	var c := Curve3D.new()
	c.bake_interval = 0.25
	var i2: int = 0
	var last: int = 0
	while true:
		var nxt: int = i2 + 4 if i2 + 8 <= cnt else cnt
		var h0: Vector3 = tn[i2] * ((i2 - last) * ds / 3.0)
		var h1: Vector3 = tn[i2] * ((nxt - i2) * ds / 3.0)
		c.add_point(f2[i2], -h0, h1)
		if i2 == cnt:
			break
		last = i2
		i2 = nxt
	return {"pos": f2, "wire": w2, "tan": tn, "bank": b2, "ds": ds, "length": total, "curve": c, "wheels": marks}


## A hanging span: a parabola `sag` under the straight line in the middle.
static func _span(out: PackedVector3Array, a: Vector2, b: Vector2, y0: float, y1: float, sag: float) -> void:
	for k: int in 41:
		var u: float = k / 40.0
		var p: Vector2 = a.lerp(b, u)
		out.append(Vector3(p.x, lerpf(y0, y1, u) - 4.0 * sag * u * (1.0 - u), p.y))


## The same line at even steps of `ds` or a hair more, first and last point kept.
static func _even(p: PackedVector3Array, ds: float) -> PackedVector3Array:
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


static func _weights(k: int) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	var sum: float = 0.0
	for i: int in range(-k, k + 1):
		w.append(0.5 + 0.5 * cos(PI * i / (k + 1.0)))
		sum += w[i + k]
	for i: int in w.size():
		w[i] /= sum
	return w


static func _smooth3(v: PackedVector3Array, k: int, times: int) -> PackedVector3Array:
	var w: PackedFloat32Array = _weights(k)
	var n: int = v.size()
	for t: int in times:
		var e := PackedVector3Array()  # carried on past both ends, turned over
		for i: int in range(k, 0, -1):
			e.append(v[0] * 2.0 - v[i])
		e.append_array(v)
		for i: int in range(1, k + 1):
			e.append(v[n - 1] * 2.0 - v[n - 1 - i])
		var out := PackedVector3Array()
		out.resize(n)
		for i: int in n:
			var a := Vector3.ZERO
			for j: int in 2 * k + 1:
				a += e[i + j] * w[j]
			out[i] = a
		v = out
	return v


static func _smooth(v: PackedFloat32Array, k: int) -> PackedFloat32Array:
	var w: PackedFloat32Array = _weights(k)
	var n: int = v.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		var a: float = 0.0
		for j: int in 2 * k + 1:
			a += v[clampi(i + j - k, 0, n - 1)] * w[j]
		out[i] = a
	return out
