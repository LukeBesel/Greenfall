extends RefCounted
## [late] The line of The Ice Run (ice_run.gd): from the start house on its tower, 30 m up, down through nine banked
## bends to the long run-out by the yard. Local metres, the origin in the middle of the work.
## The plan is laid out like a road, in straights and arcs (PLAN), and their curvature is smoothed, so that every bend
## comes and goes softly; the height comes from SLOPES, scaled to end on the deck. A place on the line is a distance
## `s` along it.

const START := Vector3(-40.0, 30.3, 12.4)
const END_Y: float = 1.1
const DS: float = 0.5
## [metres straight on, 0] or [degrees (+ = right), radius].
const PLAN: Array[Vector2] = [Vector2(26, 0), Vector2(90, 14.5), Vector2(6.5, 0), Vector2(-12, 28), Vector2(24, 28), Vector2(-12, 28), Vector2(6.5, 0),
	Vector2(90, 13), Vector2(90, 13), Vector2(22, 0), Vector2(-180, 11), Vector2(4, 0), Vector2(-28, 17), Vector2(56, 17), Vector2(-28, 17),
	Vector2(2, 0), Vector2(-90, 14), Vector2(14, 0), Vector2(-90, 14), Vector2(37, 0), Vector2(-180, 13.4), Vector2(34, 0), Vector2(180, 12), Vector2(52, 0)]
## [metres along, degrees down] before scaling. The big drop is at 240 to 275 m, the last one at 375 to 405 m.
const SLOPES: Array[Vector2] = [Vector2(0, 0), Vector2(4, 0), Vector2(12, 21), Vector2(24, 21), Vector2(36, 5), Vector2(70, 4), Vector2(100, 3),
	Vector2(130, 3), Vector2(170, 2.5), Vector2(200, 2.5), Vector2(224, 2), Vector2(233, 3), Vector2(243, 21), Vector2(259, 21), Vector2(272, 2),
	Vector2(330, 2), Vector2(366, 2), Vector2(378, 9), Vector2(392, 9), Vector2(404, 2), Vector2(428, 1.2), Vector2(444, -0.8), Vector2(476, -0.8),
	Vector2(484, 0), Vector2(900, 0)]
const SCALED := Vector2(9.0, 430.0)   # the slopes between these are scaled to meet the deck
const BANK_MAX: float = 1.05          # radians: about 60 degrees
## The ride's own sum (late_ride.gd): share of 9.8, 1/m, m/s2, slowest and fastest m/s.
const GRAVITY: float = 2.15
const DRAG: float = 0.0036
const FRICTION: float = 0.3
const V_MIN: float = 6.0
const V_MAX: float = 20.5
const V_END: float = 2.4

static var _data: Dictionary = {}


## {pos, tan, right, up: PackedVector3Array every `ds` m; bank, bend, speed: PackedFloat32Array (radians; 1/m,
##  + = right; m/s); ds, length, curve: Curve3D}
static func data() -> Dictionary:
	if _data.is_empty():
		_data = _make()
	return _data


static func length() -> float:
	return data()["length"]


## The line's frame at `s`: x right, y up (banked), z back, origin on the ice under the sled.
static func frame(s: float) -> Transform3D:
	var d: Dictionary = data()
	var pos: PackedVector3Array = d["pos"]
	var up: PackedVector3Array = d["up"]
	var tn: PackedVector3Array = d["tan"]
	var x: float = clampf(s / float(d["ds"]), 0.0, pos.size() - 1.001)
	var i: int = int(x)
	var f: float = x - i
	var t: Vector3 = tn[i].lerp(tn[i + 1], f).normalized()
	var r: Vector3 = t.cross(up[i].lerp(up[i + 1], f)).normalized()
	return Transform3D(Basis(r, r.cross(t).normalized(), -t), pos[i].cubic_interpolate(pos[i + 1], pos[maxi(i - 1, 0)], pos[mini(i + 2, pos.size() - 1)], f))


static func bank(s: float) -> float:
	return _at(data()["bank"], s)


static func _at(v: PackedFloat32Array, s: float) -> float:
	var x: float = clampf(s / float(data()["ds"]), 0.0, v.size() - 1.001)
	return lerpf(v[int(x)], v[int(x) + 1], x - int(x))


static func _make() -> Dictionary:
	var k := PackedFloat32Array()
	for q: Vector2 in PLAN:
		if q.y == 0.0:
			var m0: int = roundi(q.x / DS)
			for i: int in m0:
				k.append(0.0)
		else:
			var m1: int = roundi(absf(deg_to_rad(q.x)) * q.y / DS)
			for i: int in m1:
				k.append(deg_to_rad(q.x) / (m1 * DS))
	for i: int in 2:
		k = _smooth(k, 11)
	var n: int = k.size()
	var px := PackedFloat64Array()
	var pz := PackedFloat64Array()
	var x: float = START.x
	var z: float = START.z
	var h: float = 0.0
	for i: int in n:
		px.append(x)
		pz.append(z)
		var a: float = h + k[i] * DS * 0.5
		x += sin(a) * DS
		z -= cos(a) * DS
		h += k[i] * DS
	# The slopes, scaled to land on the deck.
	var free := PackedFloat32Array()
	var fixed := PackedFloat32Array()
	for i: int in n:
		var s: float = i * DS
		var g: float = tan(deg_to_rad(_slope(s)))
		var w: float = smoothstep(SCALED.x - 3.0, SCALED.x + 3.0, s) * (1.0 - smoothstep(SCALED.y - 4.0, SCALED.y + 4.0, s))
		free.append(g * w)
		fixed.append(g * (1.0 - w))
	for i: int in 2:
		free = _smooth(free, 8)
		fixed = _smooth(fixed, 8)
	var sa: float = 0.0
	var sb: float = 0.0
	for i: int in n - 1:
		sa += (free[i] + free[i + 1]) * 0.5 * DS
		sb += (fixed[i] + fixed[i + 1]) * 0.5 * DS
	var m: float = (START.y - END_Y - sb) / sa
	var pos := PackedVector3Array()
	var y: float = START.y
	for i: int in n:
		if i > 0:
			y -= (free[i - 1] * m + fixed[i - 1] + free[i] * m + fixed[i]) * 0.5 * DS
		pos.append(Vector3(px[i], y, pz[i]))
	pos = _even(pos, DS)
	n = pos.size()
	var ds: float = 0.0
	for i: int in n - 1:
		ds += pos[i].distance_to(pos[i + 1]) / (n - 1)
	var tn := PackedVector3Array()
	for i: int in n:
		tn.append((pos[mini(i + 1, n - 1)] - pos[maxi(i - 1, 0)]).normalized())
	tn[0] = Vector3(0, 0, -1)
	tn[n - 1] = Vector3(-1, 0, 0)
	var bend := PackedFloat32Array()
	for i: int in n:
		var dt: Vector3 = tn[mini(i + 1, n - 1)] - tn[maxi(i - 1, 0)]
		bend.append(dt.dot(tn[i].cross(Vector3.UP).normalized()) / (2.0 * ds))
	bend = _smooth(bend, 5)
	# How fast the sled comes through says how far the ice leans in.
	var bk := PackedFloat32Array()
	var sp := PackedFloat32Array()
	var v: float = V_MIN * 0.6
	for i: int in n:
		var left: float = (n - 1 - i) * ds
		v = sqrt(clampf(v * v + 2.0 * ds * (GRAVITY * 9.8 * -tn[i].y - FRICTION - DRAG * v * v), V_MIN * V_MIN, minf(V_MAX * V_MAX, V_END * V_END + 7.2 * left)))
		sp.append(v)
		var g: float = atan(v * v * bend[i] / 9.8) 
		bk.append(BANK_MAX * tanh(g / BANK_MAX * 1.3) * smoothstep(2.0, 12.0, i * ds) * smoothstep(12.0, 26.0, left))
	for i: int in 2:
		bk = _smooth(bk, 13)
	var up := PackedVector3Array()
	var rt := PackedVector3Array()
	for i: int in n:
		var r: Vector3 = tn[i].cross(Vector3.UP).normalized()
		var u: Vector3 = r.cross(tn[i]).normalized()
		up.append(u * cos(bk[i]) + r * sin(bk[i]))
		rt.append(r * cos(bk[i]) - u * sin(bk[i]))
	var c := Curve3D.new()
	c.bake_interval = 0.25
	var i2: int = 0
	while true:
		var next: int = i2 + 4 if i2 + 8 <= n - 1 else n - 1
		var before: float = c.get_point_position(c.point_count - 1).distance_to(pos[i2]) / 3.0 if c.point_count > 0 else 0.0
		c.add_point(pos[i2], -tn[i2] * before, tn[i2] * pos[i2].distance_to(pos[next]) / 3.0)
		if i2 == n - 1:
			break
		i2 = next
	return {"pos": pos, "tan": tn, "up": up, "right": rt, "bank": bk, "bend": bend, "speed": sp, "ds": ds, "length": (n - 1) * ds, "curve": c}


static func _slope(s: float) -> float:
	for i: int in SLOPES.size() - 1:
		if s <= SLOPES[i + 1].x:
			return lerpf(SLOPES[i].y, SLOPES[i + 1].y, inverse_lerp(SLOPES[i].x, SLOPES[i + 1].x, s))
	return 0.0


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
		out.append(p[j].cubic_interpolate(p[j + 1], p[maxi(j - 1, 0)], p[mini(j + 2, p.size() - 1)], clampf((s - at[j]) / maxf(at[j + 1] - at[j], 1e-9), 0.0, 1.0)))
	return out


## A soft running mean over k steps either side.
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
			a += v[clampi(i + j, 0, n - 1)] * w[j + k]
		out[i] = a / sum
	return out
