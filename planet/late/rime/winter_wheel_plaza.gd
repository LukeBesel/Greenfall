extends RefCounted
## [late] The Winter Wheel's stage 4 on the ground: the lantern plaza, its evergreens in tubs, its benches, and
## the icicle-glass that hangs from the bars of the A-frames.

const Geo := preload("winter_wheel_geo.gd")
const Frame := preload("winter_wheel_frame.gd")
const Cabin := preload("winter_wheel_cabin.gd")

const POSTS: PackedVector2Array = [Vector2(4.6, 10.0), Vector2(9.0, 10.0), Vector2(-4.6, 10.0), Vector2(-9.0, 10.0), Vector2(6.4, -9.6), Vector2(-6.4, -9.6)]
const TALL: PackedVector2Array = [Vector2(6.8, 10.0), Vector2(-6.8, 10.0), Vector2(10.0, 4.6), Vector2(-10.0, 4.6), Vector2(3.6, -9.6), Vector2(-3.6, -9.6), Vector2(9.0, -9.6), Vector2(-9.0, -9.6)]
const SMALL: PackedVector2Array = [Vector2(3.1, 8.0), Vector2(-3.1, 8.0), Vector2(5.1, 7.0), Vector2(-5.1, 7.0)]
const BENCHES: PackedVector2Array = [Vector2(7.4, 7.3), Vector2(-7.4, 7.3)]
const POST_H: float = 3.7


static func plaza(b: Geo, low: bool) -> void:
	for p: Vector2 in POSTS:
		var t: Transform3D = KitMesh.xf(Vector3(p.x, Frame.TOP, p.y))
		b.box("stone", Vector3(0.7, 0.4, 0.7), t * KitMesh.xf(Vector3(0, 0.2, 0)), 0.05)
		b.add(Frame.DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0.4, 1), Vector3(0.15, 0.95, 0), Vector3(0.1, 1.05, 1), Vector3(0.075, 1.15, 0), Vector3(0.065, POST_H, 0)]), 10), t)
		b.beam(Frame.DARK, t * Vector3(-0.62, POST_H - 0.25, 0), t * Vector3(0.62, POST_H - 0.25, 0), 0.08, 0.08, Vector3.BACK)
		Cabin.lantern(b, t * KitMesh.xf(Vector3(0, POST_H, 0)), 1.25, low)
		for s: float in [-0.58, 0.58]:
			b.crystal(t * Vector3(s, POST_H - 0.27, 0), t * Vector3(s, POST_H - 1.0, 0), 0.1)
	for i: int in TALL.size() + SMALL.size():
		var tall: bool = i < TALL.size()
		var p: Vector2 = TALL[i] if tall else SMALL[i - TALL.size()]
		tub(b, KitMesh.xf(Vector3(p.x, Frame.TOP, p.y), Vector3(0, i * 37.0, 0)), 0.62 if tall else 0.45)
	for p: Vector2 in BENCHES:
		bench(b, KitMesh.xf(Vector3(p.x, Frame.TOP, p.y), Vector3(0, -12.0 * signf(p.x), 0)))
	# Strings of small lamps between the posts of a side, and up to the legs.
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 4.6, Frame.TOP + POST_H - 0.2, 10.0)
		var c := Vector3(s * 9.0, Frame.TOP + POST_H - 0.2, 10.0)
		string(b, a, c, 0.7, 7)
		string(b, c, Frame.leg_point(Frame.leg_xf(s, 1.0), 0.12) + Vector3(-s * 1.2, 0, 1.2), 0.5, 5)
		string(b, Vector3(s * 6.4, Frame.TOP + POST_H - 0.2, -9.6), Frame.leg_point(Frame.leg_xf(s, -1.0), 0.12) + Vector3(-s * 1.2, 0, -1.2), 0.7, 8)


## A drooping wire with little lamps on it.
static func string(b: Geo, a: Vector3, c: Vector3, sag: float, n: int) -> void:
	var last: Vector3 = a
	for k: int in range(1, n + 1):
		var f: float = float(k) / n
		var p: Vector3 = a.lerp(c, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		b.bar(Frame.DARK, last, p, 0.018, 4)
		if k < n:
			bulb(b, p - Vector3(0, 0.12, 0), 0.1)
		last = p


static func bulb(b: Geo, p: Vector3, r: float) -> void:
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.95, 0), Vector3(0.88, -0.45, 0), Vector3(0.88, 0.45, 0), Vector3(0, 0.95, 0)]), 6), Transform3D(Basis.from_scale(Vector3.ONE * r), p))


static func tub(b: Geo, t: Transform3D, r: float) -> void:
	b.add("wood:#7a5236", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.84, 0, 0), Vector3(r, r * 1.05, 1), Vector3(r * 0.88, r * 1.05, 1), Vector3(r * 0.86, r * 0.92, 0), Vector3(0, r * 0.95, 0)]), 14), t)
	for y: float in [0.22, 0.78]:
		b.add(Frame.DARK, KitMesh.lathe(PackedVector3Array([Vector3(r * (0.86 + 0.14 * y) + 0.02, r * y, 0), Vector3(r * (0.87 + 0.14 * y) + 0.02, r * y + 0.09, 0)]), 14), t)
	b.add("snow", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.9, r * 0.98, 0), Vector3(r * 0.5, r * 1.12, 0), Vector3(0, r * 1.16, 0)]), 12), t)


static func bench(b: Geo, t: Transform3D) -> void:
	for x: float in [-0.95, 0.95]:
		b.box(Frame.DARK, Vector3(0.1, 0.42, 0.5), t * KitMesh.xf(Vector3(x, 0.22, 0)), 0.02)
		b.beam(Frame.DARK, t * Vector3(x, 0.4, -0.22), t * Vector3(x, 0.98, -0.36), 0.1, 0.07, t.basis.z)
	for k: int in 4:
		b.box("wood:#a5713f", Vector3(2.3, 0.06, 0.12), t * KitMesh.xf(Vector3(0, 0.45, -0.18 + k * 0.135)))
	for k: int in 3:
		b.box("wood:#a5713f", Vector3(2.3, 0.13, 0.05), t * KitMesh.xf(Vector3(0, 0.6 + k * 0.16, -0.235 - k * 0.04), Vector3(-13, 0, 0)))


## A curtain of glass icicles and warm lamps under the lower bar of each A.
static func curtain(b: Geo, low: bool) -> void:
	for sz: float in [-1.0, 1.0]:
		var a: Vector3 = Frame.leg_point(Frame.leg_xf(-1.0, sz), 0.345)
		var n: int = 9 if low else 15
		for k: int in n:
			var x: float = lerpf(-7.2, 7.2, float(k) / (n - 1))
			var p := Vector3(x, a.y - 0.9, a.z + sz * 0.56)
			if k % 2 == 1:
				bulb(b, p - Vector3(0, 0.25, 0), 0.22)
			else:
				var ln: float = 1.5 + 1.5 * (0.5 + 0.5 * cos(x * 0.44)) + b.rng.randf() * 0.4
				b.bar(Frame.DARK, p, p - Vector3(0, 0.3, 0), 0.03, 4)
				b.crystal(p - Vector3(0, 0.25, 0), p - Vector3(0, 0.25 + ln, 0), 0.3)


## A small fir, 1 m tall and about 0.8 m wide: drooping tiers of twigs, their tips in snow.
static func fir() -> ArrayMesh:
	return KitMesh.cached("ww_fir", func() -> Resource:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var tiers: int = 11
		for t: int in tiers:
			var f: float = float(t) / tiers
			var y: float = 0.1 + f * 0.84
			var r: float = 0.44 * pow(1.0 - f, 0.85) + 0.03
			var m: int = 21 - t
			for k: int in m:
				var a: float = TAU * (k + 0.5 * (t % 2)) / m + rng.randf_range(-0.1, 0.1)
				var o := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-o.z, 0, o.x)
				var rr: float = r * rng.randf_range(0.82, 1.15)
				var w: float = rr * 0.21 + 0.02
				var root := Vector3(0, y + 0.1, 0)
				var tip: Vector3 = o * rr + Vector3(0, y - rr * 0.2, 0)
				var mid: Vector3 = o * rr * 0.62 + Vector3(0, y + 0.055, 0)
				var base: int = v.size()
				v.append_array([root, mid + s * w - Vector3(0, 0.035, 0), tip, mid - s * w - Vector3(0, 0.035, 0)])
				var up: Vector3 = (o + Vector3(0, 0.8, 0)).normalized()
				n.append_array([up, (up + s * 0.6).normalized(), up, (up - s * 0.6).normalized()])
				var g := Color(0.07, 0.17, 0.12).lerp(Color(0.13, 0.27, 0.16), rng.randf())
				var white := Color(0.78, 0.86, 0.94)
				c.append_array([g * 0.6, g, g.lerp(white, rng.randf_range(0.0, 0.55)), g.lerp(white, rng.randf_range(0.0, 0.2))])
				idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.85
		am.surface_set_material(0, mat)
		return am)


static func fir_xfs() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in TALL.size() + SMALL.size():
		var tall: bool = i < TALL.size()
		var p: Vector2 = TALL[i] if tall else SMALL[i - TALL.size()]
		var h: float = 2.7 + 0.35 * sin(i * 2.4) if tall else 1.15
		var w: float = 2.1 if tall else 1.45
		out.append(Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(w, h, w)), Vector3(p.x, Frame.TOP + (0.5 if tall else 0.36), p.y)))
	return out
