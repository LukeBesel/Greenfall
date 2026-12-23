extends RefCounted
## "The gardeners", North Quay on Tidewell: the day the last people planted the mangroves in the
## quay's lee. It rains; they bend, set the last seedlings and rise. Then the rain thins, a band of
## light opens over the sea, and they wade to the boat that waited for them.

const WATER := "res://art/shaders/visions/tidewell_mangroves_water.gdshader"
const BEDS: Array = [["tidewell_mangroves_rain", -11.0, false], ["tidewell_mangroves_boat", -9.0, false], ["v_wind", -14.0, true]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([WATER, VisionKit.SKY, VisionKit.FROND, VisionKit.PUFF, VisionKit.SHAFT])


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"tidewell_mangroves_rain": return StorySfx.wav(_rain(rng))
		"tidewell_mangroves_boat": return StorySfx.wav(_boat(rng))
	return null


## Rain on shallow water: a soft hiss and many small drops, thinning out as the sky opens.
static func _rain(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var rate: float = StorySfx.RATE
	var a: float = 0.0
	var c: float = 0.0
	for i: int in b.size():
		var t: float = i / rate
		var n: float = rng.randf_range(-1.0, 1.0)
		a += (n - a) * 0.45
		c += (a - c) * 0.09
		b[i] = (a - c) * 0.11 * (1.0 - 0.88 * smoothstep(9.5, 17.0, t)) * (0.9 + 0.1 * sin(TAU * t / 5.3))
	for k: int in 1100:
		var at: float = rng.randf_range(0.0, 19.8)
		if rng.randf() < 0.86 * smoothstep(9.5, 18.0, at):
			continue
		var f: float = rng.randf_range(700.0, 2300.0)
		var amp: float = rng.randf_range(0.01, 0.06) * rng.randf_range(0.4, 1.0)
		var ph: float = 0.0
		var from: int = int(at * rate)
		for i: int in mini(int(0.05 * rate), b.size() - from):
			var s: float = i / rate
			ph += TAU * f * (1.0 + s * 9.0) / rate
			b[from + i] += sin(ph) * exp(-s * 80.0) * minf(s * 1500.0, 1.0) * amp
	return b


## The boat's slow engine across the water, hands and feet in the shallows, and its bell, twice.
static func _boat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var rate: float = StorySfx.RATE
	var t: float = 0.1
	while t < 19.7:
		var amp: float = lerpf(0.09, 0.16, smoothstep(11.0, 18.0, t)) * rng.randf_range(0.85, 1.1)
		var from: int = int(t * rate)
		for i: int in mini(int(0.2 * rate), b.size() - from):
			var s: float = i / rate
			b[from + i] += (sin(TAU * 66.0 * s) + 0.5 * sin(TAU * 131.0 * s)) * exp(-s * 24.0) * minf(s * 150.0, 1.0) * amp
		t += 0.3
	for w: Array in [[2.7, 0.7], [4.2, 0.5], [5.9, 0.5], [9.1, 0.7], [11.0, 0.6]]:
		_slosh(b, rng, float(w[0]), 0.6, 0.16 * float(w[1]))
	for k: int in 9:  # they wade off
		_slosh(b, rng, 12.6 + k * 0.82, 0.62, 0.1 * (1.0 - k * 0.06))
		_slosh(b, rng, 13.35 + k * 0.76, 0.5, 0.06 * (1.0 - k * 0.06))
	for at: float in [11.3, 12.0]:
		for i: int in int(3.4 * rate):
			var s: float = i / rate
			b[int(at * rate) + i] += (sin(TAU * 587.0 * s) * exp(-s * 1.5) + 0.55 * sin(TAU * 1181.0 * s) * exp(-s * 2.4) + 0.3 * sin(TAU * 1623.0 * s) * exp(-s * 4.0)) * minf(s * 500.0, 1.0) * 0.045
	return b


static func _slosh(b: PackedFloat32Array, rng: RandomNumberGenerator, at: float, dur: float, amp: float) -> void:
	var from: int = int(at * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lo: float = 0.0
	var bp: float = 0.0
	for i: int in mini(n, b.size() - from):
		var u: float = float(i) / n
		var g: float = TAU * lerpf(420.0, 900.0, sin(PI * u)) / StorySfx.RATE
		lo += g * bp
		bp += g * (rng.randf_range(-1.0, 1.0) - lo - 0.8 * bp)
		b[from + i] += bp * pow(sin(PI * u), 1.6) * (0.75 + 0.25 * sin(u * 40.0)) * amp


## Triangles with a colour each, for things that people built.
class Solid extends VisionKit.Soup:
	func box(xf: Transform3D, size: Vector3, col: Color) -> void:
		for ax: int in 3:
			for sd: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[ax] = sd
				var a := Vector3.ZERO
				a[(ax + 1) % 3] = 1.0
				var d := Vector3.ZERO
				d[(ax + 2) % 3] = 1.0
				var h: Vector3 = size * 0.5
				face([xf * ((o - a - d) * h), xf * ((o + a - d) * h), xf * ((o + a + d) * h), xf * ((o - a + d) * h)], (xf.basis * o).normalized(), col)

	func face(p: Array, out: Vector3, col: Color) -> void:
		var q: Array[int] = []
		for x: Vector3 in p:
			q.append(vert(x, out, col))
		_face(q[0], q[1], q[2], out)
		if q.size() > 3:
			_face(q[0], q[2], q[3], out)

	func rod(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs: int = 8, cap: bool = false) -> void:
		var up: Vector3 = (b - a).normalized()
		var s: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		var w: Vector3 = up.cross(s)
		var first: int = v.size()
		for i: int in segs + 1:
			var n1: Vector3 = s * cos(TAU * i / segs) + w * sin(TAU * i / segs)
			vert(a + n1 * r0, n1, col)
			vert(b + n1 * r1, n1, col)
		for i: int in segs:
			_quad(first + i * 2, first + i * 2 + 2, first + i * 2 + 3, first + i * 2 + 1)
		if cap:
			var c: int = vert(b, up, col)
			for i: int in segs + 1:
				vert(v[first + i * 2 + 1], up, col)
				if i > 0:
					_face(c + i, c + i + 1, c, up)


class Set extends VisionScenes.Stage:
	const DEEP := 0.27          # they stand this far in the water
	const TURN := 0.17          # the quay runs a little away from us
	const QUAY := Vector3(-9.5, 0, -35)
	const BOAT := Vector3(15.5, 0, 5.4)  # on the quay's own axes
	const LAMP := Vector3(-0.35, 4.3, 0.0)   # on the boat's
	const TOP := 1.55
	const FALL := 9.0           # the rain repeats after this many metres
	# Where the rows end today (x, z): beyond it nothing is planted yet.
	const EDGE: Array[Vector2] = [Vector2(-16, -15), Vector2(-5.4, -12.4), Vector2(-1.7, -7.9), Vector2(2.4, -9.6), Vector2(6.2, -14.8), Vector2(16, -17)]

	var _sky: ShaderMaterial
	var _water: ShaderMaterial
	var _smoke: ShaderMaterial
	var _solid: StandardMaterial3D
	var _cloth: StandardMaterial3D
	var _dim: StandardMaterial3D
	var _folk: Array[Dictionary] = []
	var _last: MultiMesh            # the seedlings still in their hands
	var _held: Array[Dictionary] = []
	var _boat: Node3D
	var _boat_low: Node3D
	var _wheel: Array[Node3D] = []
	var _drops: Array[Dictionary] = []
	var _veils: Array[ShaderMaterial] = []

	func _init() -> void:
		super()
		_rng.seed = 63
		cam.near = 0.15
		sun.shadow_enabled = false  # a grey day: nothing here throws one
		env.adjustment_saturation = 0.95
		env.adjustment_contrast = 1.1
		env.tonemap_exposure = 1.2
		env.glow_intensity = 0.5
		_solid = StandardMaterial3D.new()
		_solid.vertex_color_use_as_albedo = true
		_solid.vertex_color_is_srgb = true
		_solid.roughness = 0.6
		_dim = _solid.duplicate() as StandardMaterial3D  # reflections: paler, as the ripples mix in the sky
		_dim.albedo_color = Color(0.35, 0.35, 0.35)
		_dim.emission_enabled = true
		_cloth = _solid.duplicate() as StandardMaterial3D
		_cloth.roughness = 0.42  # wet oilskin
		_cloth.rim_enabled = true
		_cloth.rim = 0.35
		_cloth.rim_tint = 0.6

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_air, _veil, _rows, _stakes, _wall, _quayside, _houses, _pump, _ship, _ship_low, _far]
		for i: int in PEOPLE.size():
			out.append(_person.bind(i))
			out.append(_poses.bind(0))
			out.append(_poses.bind(1))
		out.append_array([_last_ones, _fall, _funnel])
		return out

	func _quay_xf() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, TURN), QUAY)

	## A mesh and its reflection: the same shape upside down, nothing of it above the water.
	func _twice(s: VisionKit.Soup, parent: Node3D = self, low_parent: Node3D = self) -> void:
		parent.add_child(VisionKit.node(s.mesh(), _solid))
		for i: int in s.v.size():
			if s.v[i].y < 0.0:
				s.v[i].y = 0.0
		var low := VisionKit.node(s.mesh(), _dim)
		if low_parent == self:
			low.scale = Vector3(1, -1, 1)
		low_parent.add_child(low)

	# --- Sky and water ---

	func _air() -> void:
		_sky = VisionKit.mat(VisionKit.SKY)
		_water = VisionKit.mat(WATER)
		for m: ShaderMaterial in [_sky, _water]:
			for k: Array in [["sun_dir", Vector3(0.29, 0.03, -1.0)], ["sun2_dir", Vector3(0.42, 0.055, -1.0)], ["cloud", 0.95]]:
				m.set_shader_parameter(k[0], k[1])
		_sky.set_shader_parameter("sun_power", 0.0)
		var dome := SphereMesh.new()
		dome.radius = 1500.0
		dome.height = 1500.0
		dome.is_hemisphere = true
		dome.radial_segments = 32
		dome.rings = 10
		var d := VisionKit.node(dome, _sky, Vector3(0, -8, 0))
		d.extra_cull_margin = 1000.0
		add_child(d)
		var q := PlaneMesh.new()
		q.size = Vector2(2600, 1500)
		add_child(VisionKit.node(q, _water, Vector3(0, 0, -700)))

	func _veil() -> void:
		for i: int in 3:  # curtains of rain out over the sea
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "speed": 0.01, "scale": 9.0, "seed": 0.3 + i * 0.41, "near_m": 12.0, "far_m": 900.0})
			_veils.append(m)
			add_child(VisionKit.card(Vector2(150.0 + i * 160.0, 26.0 + i * 34.0), m, Transform3D(Basis(), Vector3(-6.0 + i * 24.0, 8.0 + i * 11.0, -50.0 - i * 75.0))))

	# --- The young mangroves ---

	func _edge(x: float) -> float:
		for i: int in EDGE.size() - 1:
			if x < EDGE[i + 1].x:
				return lerpf(EDGE[i].y, EDGE[i + 1].y, clampf((x - EDGE[i].x) / (EDGE[i + 1].x - EDGE[i].x), 0.0, 1.0))
		return EDGE[-1].y

	## A seedling: a thin stem, pairs of thick oval leaves, each pair across the last.
	func _seedling(h: float, pairs: int, seed_v: int, fine: bool) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var at := func(u: float) -> Vector3: return Vector3(0, h * u, 0) + lean * h * u * u
		var parts: int = 4 if fine else 2
		for i: int in parts:
			_twig(s, at.call(float(i) / parts), at.call(float(i + 1) / parts), lerpf(0.013, 0.006, float(i) / parts), lerpf(0.013, 0.006, float(i + 1) / parts), h)
		var turn: float = rng.randf() * TAU
		for k: int in pairs:
			var u: float = lerpf(0.5, 1.0, float(k) / maxf(pairs - 1, 1))
			for e: int in 2:
				var a: float = turn + k * PI * 0.5 + e * PI + rng.randf_range(-0.25, 0.25)
				_leaf(s, at.call(u), a, rng.randf_range(0.17, 0.23) * (0.72 if k == pairs - 1 else 1.0), lerpf(0.15, 0.95, u * u) + rng.randf_range(-0.15, 0.15), rng.randf(), u, 4 if fine else 2)
		return s.mesh()

	func _twig(s: VisionKit.Soup, a: Vector3, b: Vector3, r0: float, r1: float, h: float) -> void:
		var first: int = s.v.size()
		for i: int in 5:
			var n := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
			s.vert(a + n * r0, n, Color(pow(a.y / h, 2.0) * 0.5, 0.75, 0, 0))
			s.vert(b + n * r1, n, Color(pow(b.y / h, 2.0) * 0.5, 0.75, 0, 0))
		for i: int in 4:
			s._quad(first + i * 2, first + i * 2 + 2, first + i * 2 + 3, first + i * 2 + 1)

	func _leaf(s: VisionKit.Soup, from: Vector3, yaw: float, ln: float, rise: float, ph: float, u: float, n: int) -> void:
		var o := Vector3(cos(yaw), 0, sin(yaw))
		var sd := Vector3(-o.z, 0, o.x)
		var prev: int = -1
		for i: int in n + 1:
			var t: float = float(i) / n
			var p: Vector3 = from + (o * (t + 0.12) + Vector3.UP * (rise * t - 0.55 * t * t)) * ln
			var w: float = ln * 0.29 * pow(sin(PI * clampf(t * 0.92 + 0.05, 0.0, 1.0)), 0.7)
			var up: Vector3 = (Vector3.UP - o * (rise - 1.1 * t)).normalized()
			var c := Color(u * u * 0.5 + t * 0.1, lerpf(0.6, 1.0, t), ph, 1.0)
			var m: int = s.vert(p, up, Color(c.r, c.g * 0.8, ph, 0.85))
			s.vert(p + sd * w + up * w * 0.35, (up - sd * 0.35).normalized(), c)
			s.vert(p - sd * w + up * w * 0.35, (up + sd * 0.35).normalized(), c)
			if prev >= 0:
				for e: int in [1, 2]:
					s.tri(prev, prev + e, m + e)
					s.tri(prev, m + e, m)
			prev = m

	func _leaf_mat() -> ShaderMaterial:
		return VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.2, 0.36, 0.14), "leaf_b": Color(0.42, 0.5, 0.2), "stem": Color(0.3, 0.22, 0.15), "sway": 0.05, "sway_hz": 0.3, "glow": 0.9, "shine": 0.55})

	func _rows() -> void:
		var spots: Array = [[], [], [], []]
		for i: int in 24:
			for k: int in 36:
				var z: float = 1.3 - k * 0.56 + r(-0.07, 0.07)
				var x: float = -17.2 + i * 1.5 - z * 0.1 + r(-0.06, 0.06)
				if z < _edge(x) or absf(x) > 6.0 + absf(z - 3.0) * 1.0:
					continue
				var near: bool = z > -4.5
				var v: int = (0 if near else 2) + (i * 7 + k * 3 + (k * k) % 5) % 2
				(spots[v] as Array).append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.75, 1.2)), Vector3(x, 0, z)))
		var m := _leaf_mat()
		for v: int in 4:
			var xfs: Array[Transform3D] = []
			xfs.assign(spots[v])
			var mi := VisionKit.many(_seedling([0.62, 0.5, 0.6, 0.48][v], [4, 3, 4, 3][v], v * 5 + 2, v < 2), m, xfs)
			add_child(mi)
			_mirror(mi)

	func _mirror(mi: MultiMeshInstance3D) -> void:
		var low := MultiMeshInstance3D.new()
		low.multimesh = mi.multimesh
		low.material_override = mi.material_override
		low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		low.custom_aabb = mi.custom_aabb
		low.scale = Vector3(1, -1, 1)
		add_child(low)

	## A stick at every few plants, some with a strip of cloth, and bare ones where the last will stand.
	func _stakes() -> void:
		var s := Solid.new()
		var wood := Color(0.42, 0.36, 0.29)
		for i: int in 12:
			for k: int in 4:
				var z: float = -2.6 - k * 4.4 + (i % 3) * 1.1
				var x: float = -17.2 + i * 3.0 - z * 0.1 + 0.12
				if z < _edge(x) - 3.0:
					continue
				var top := Vector3(x + r(-0.06, 0.06), r(0.75, 1.0), z + r(-0.06, 0.06))
				s.rod(Vector3(x, 0.0, z), top, 0.017, 0.013, wood * r(0.8, 1.15), 5, true)
				if (i * 3 + k) % 4 == 0:
					var c := Color(0.72, 0.68, 0.6) if i % 2 == 0 else Color(0.62, 0.3, 0.22)
					s.box(Transform3D(Basis(Vector3.UP, r(0, 3)), top - Vector3(0, 0.07, 0)), Vector3(0.05, 0.05, 0.05), c)
					s.box(Transform3D(Basis(Vector3.UP, r(0, 3)) * Basis(Vector3.BACK, 0.2), top - Vector3(-0.03, 0.17, 0)), Vector3(0.045, 0.2, 0.008), c)
		_twice(s)

	# --- North Quay ---

	func _wall() -> void:
		var s := Solid.new()
		var q := _quay_xf()
		var x: float
		s.box(q * Transform3D(Basis(), Vector3(-9, TOP * 0.5 - 0.5, 0)), Vector3(53.6, TOP + 0.8, 6.3), Color(0.36, 0.36, 0.33))
		for c: int in 3:  # courses of dressed stone, darker where the tide stands
			x = -36.0
			while x < 17.8:
				var w: float = minf(r(1.3, 2.3), 17.9 - x)
				var tone := (Color(0.55, 0.54, 0.5) * r(0.82, 1.08)).lerp(Color(0.2, 0.25, 0.2), [0.0, 0.25, 0.75][c])
				s.box(q * Transform3D(Basis(), Vector3(x + w * 0.5, TOP - 0.36 - c * 0.56, 3.2)), Vector3(w - 0.06, 0.51, 0.24 + r(0, 0.06)), tone)
				x += w
			for k: int in 3:
				s.box(q * Transform3D(Basis(), Vector3(17.9, TOP - 0.36 - c * 0.56, -2.1 + k * 2.1)), Vector3(0.26, 0.51, 2.0), (Color(0.55, 0.54, 0.5) * r(0.82, 1.08)).lerp(Color(0.2, 0.25, 0.2), [0.0, 0.25, 0.75][c]))
		_twice(s)

	## Its coping, bollards, dark lamp posts, steps and fish boxes.
	func _quayside() -> void:
		var s := Solid.new()
		var q := _quay_xf()
		var x: float = -36.0
		while x < 17.8:
			var w: float = minf(r(2.0, 3.0), 18.05 - x)
			s.box(q * Transform3D(Basis(), Vector3(x + w * 0.5, TOP, 0)), Vector3(w - 0.03, 0.2, 6.8), Color(0.74, 0.72, 0.66) * r(0.9, 1.04))
			x += w
		for k: int in 8:
			var p := Vector3(-30.0 + k * 6.4, TOP + 0.1, 2.7)
			s.rod(q * p, q * (p + Vector3(0, 0.5, 0)), 0.17, 0.15, Color(0.13, 0.14, 0.16), 8)
			s.rod(q * (p + Vector3(0, 0.45, 0)), q * (p + Vector3(0, 0.62, 0)), 0.25, 0.22, Color(0.15, 0.16, 0.18), 8, true)
		for k: int in 4:  # lamp posts, dark
			var p := Vector3(-27.0 + k * 11.5, TOP + 0.1, 1.7)
			s.rod(q * p, q * (p + Vector3(0, 4.1, 0)), 0.075, 0.05, Color(0.15, 0.2, 0.26), 6)
			s.rod(q * (p + Vector3(0, 4.0, 0)), q * (p + Vector3(0, 4.15, 0.7)), 0.035, 0.035, Color(0.15, 0.2, 0.26), 5)
			s.rod(q * (p + Vector3(0, 4.12, 0.7)), q * (p + Vector3(0, 3.92, 0.7)), 0.06, 0.17, Color(0.2, 0.25, 0.3), 8)
		for k: int in 6:  # steps down to the water, by the boat
			s.box(q * Transform3D(Basis(), Vector3(5.6 + k * 0.42, TOP - 0.1 - k * 0.27, 4.0)), Vector3(0.46, 0.27, 1.5), Color(0.6, 0.58, 0.53) * (1.0 - k * 0.07))
			s.box(q * Transform3D(Basis(), Vector3(5.6 + k * 0.42, (TOP - 0.2 - k * 0.27) * 0.5 - 0.3, 4.0)), Vector3(0.44, TOP - 0.2 - k * 0.27 + 0.5, 1.45), Color(0.38, 0.38, 0.34))
		for b: Array in [[8.8, 0.0, 0.1], [9.7, 0.0, -0.2], [9.2, 0.62, 0.3], [-6.5, 0.0, 0.2], [-5.6, 0.0, 0.0], [1.2, 0.0, 0.4]]:
			s.box(q * Transform3D(Basis(Vector3.UP, float(b[2])), Vector3(float(b[0]), TOP + 0.4 + float(b[1]), 0.6)), Vector3(0.82, 0.6, 0.6), Color(0.5, 0.42, 0.32) * r(0.8, 1.1))
		_twice(s)

	## Two harbour houses, one tall and cream, one low and grey, shutters closed.
	func _houses() -> void:
		var s := Solid.new()
		var q := _quay_xf()
		for h: Array in [
			# x, width, wall height, depth, wall, trim
			[-7.9, 4.6, 4.6, 4.0, Color(0.76, 0.73, 0.65), Color(0.2, 0.36, 0.38)],
			[-1.9, 5.6, 3.0, 3.8, Color(0.6, 0.63, 0.64), Color(0.2, 0.33, 0.42)],
		]:
			var w: float = h[1]
			var ht: float = h[2]
			var d: float = h[3]
			var o: Transform3D = q * Transform3D(Basis(), Vector3(float(h[0]), TOP + 0.1, -1.0))
			var wall: Color = h[4]
			var trim: Color = h[5]
			s.box(o * Transform3D(Basis(), Vector3(0, ht * 0.5, 0)), Vector3(w, ht, d), wall)
			for k: int in int(w / 0.3):  # boards
				s.box(o * Transform3D(Basis(), Vector3(-w * 0.5 + 0.15 + k * 0.3, ht * 0.5, d * 0.5)), Vector3(0.035, ht, 0.05), wall * 0.8)
			s.box(o * Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(w + 0.14, 0.4, d + 0.14), Color(0.34, 0.33, 0.31))
			var peak: float = d * 0.36
			for sd: float in [-1.0, 1.0]:
				s.face([o * Vector3(sd * w * 0.5, ht, -d * 0.5), o * Vector3(sd * w * 0.5, ht, d * 0.5), o * Vector3(sd * w * 0.5, ht + peak, 0)], o.basis * Vector3(sd, 0, 0), wall * 0.95)
				var slope: float = atan2(peak, d * 0.5)
				s.box(o * Transform3D(Basis(Vector3.RIGHT, sd * slope), Vector3(0, ht + peak * 0.5 + 0.05, sd * d * 0.26)), Vector3(w + 0.6, 0.1, d * 0.5 / cos(slope) + 0.45), Color(0.33, 0.27, 0.25))
			s.box(o * Transform3D(Basis(), Vector3(w * 0.24, 1.05, d * 0.5 + 0.05)), Vector3(1.0, 2.1, 0.08), trim)
			for wx: float in [-0.28, 0.0]:
				for wy: float in ([1.5, 3.4] if ht > 4.0 else [1.6]):
					s.box(o * Transform3D(Basis(), Vector3(w * wx, wy, d * 0.5 + 0.04)), Vector3(0.95, 1.0, 0.07), trim)
					s.box(o * Transform3D(Basis(), Vector3(w * wx, wy, d * 0.5 + 0.07)), Vector3(0.72, 0.78, 0.06), Color(0.12, 0.15, 0.17))
			s.rod(o * Vector3(-w * 0.34, ht + 0.3, -0.4), o * Vector3(-w * 0.34, ht + peak + 0.8, -0.4), 0.13, 0.13, Color(0.2, 0.19, 0.18), 7, true)
		_twice(s)

	## The Quay Pump: four legs, the sealed head with its fin, the wheel in its ring.
	func _pump() -> void:
		var s := Solid.new()
		var o: Transform3D = _quay_xf() * Transform3D(Basis(), Vector3(-13.6, TOP + 0.1, -0.6))
		var pale := Color(0.8, 0.79, 0.73)
		var frame := Color(0.2, 0.29, 0.38)
		var h: float = 8.6
		var at := func(i: int, y: float) -> Vector3:
			var w: float = lerpf(1.7, 0.36, y / h)
			return o * Vector3([-w, w, w, -w][i % 4], y, [-w, -w, w, w][i % 4])
		for i: int in 4:
			s.box(o * Transform3D(Basis(), Vector3([-1.7, 1.7, 1.7, -1.7][i], 0.2, [-1.7, -1.7, 1.7, 1.7][i])), Vector3(0.8, 0.4, 0.8), Color(0.5, 0.5, 0.47))
			s.rod(at.call(i, 0.3), at.call(i, h), 0.15, 0.12, frame, 8)
			for y: float in [h * 0.3, h * 0.62]:
				s.rod(at.call(i, y), at.call(i + 1, y), 0.07, 0.07, frame, 6)
			s.rod(at.call(i, h * 0.3), at.call(i + 1, h * 0.62), 0.03, 0.03, frame, 4)
		s.rod(o * Vector3(0, 0.3, 0), o * Vector3(0, 1.7, 0), 0.42, 0.4, pale, 12, true)
		s.rod(o * Vector3(0, 1.6, 0), o * Vector3(0, h, 0), 0.08, 0.08, frame, 6)
		s.rod(o * Vector3(0, h - 0.8, 0), o * Vector3(0, h + 0.1, 0), 0.62, 0.5, pale, 12)
		s.rod(o * Vector3(3.6, 0, 0.8), o * Vector3(3.6, 1.15, 0.8), 1.45, 1.45, pale, 18, true)
		s.rod(o * Vector3(3.6, 0.2, 0.8), o * Vector3(3.6, 0.5, 0.8), 1.49, 1.49, frame, 18)
		s.rod(o * Vector3(0.3, 0.8, 0), o * Vector3(2.3, 0.8, 0.5), 0.13, 0.13, frame, 7)
		# The head looks into the wind, half towards us.
		var hd: Transform3D = o * Transform3D(Basis(Vector3.UP, 0.42), Vector3(0, h + 0.5, 0))
		s.rod(hd * Vector3(0, 0, -1.2), hd * Vector3(0, 0, 1.15), 0.42, 0.55, pale, 12, true)
		s.rod(hd * Vector3(0, 0, -1.2), hd * Vector3(0, 0.2, -2.9), 0.09, 0.07, frame, 6)
		s.box(hd * Transform3D(Basis(), Vector3(0, 0.45, -3.2)), Vector3(0.09, 1.5, 1.35), pale)
		var rad: float = 2.65
		for i: int in 30:
			var a := Vector3(cos(TAU * i / 30.0), sin(TAU * i / 30.0), 0)
			var b := Vector3(cos(TAU * (i + 1) / 30.0), sin(TAU * (i + 1) / 30.0), 0)
			for e: float in [-1.0, 1.0]:
				s.face([hd * (a * (rad + e * 0.05) + Vector3(0, 0, 0.98)), hd * (b * (rad + e * 0.05) + Vector3(0, 0, 0.98)), hd * (b * (rad + e * 0.05) + Vector3(0, 0, 1.62)), hd * (a * (rad + e * 0.05) + Vector3(0, 0, 1.62))], hd.basis * (a * e), pale)
			s.face([hd * (a * (rad - 0.05) + Vector3(0, 0, 1.62)), hd * (b * (rad - 0.05) + Vector3(0, 0, 1.62)), hd * (b * (rad + 0.05) + Vector3(0, 0, 1.62)), hd * (a * (rad + 0.05) + Vector3(0, 0, 1.62))], hd.basis * Vector3.BACK, pale)
		for k: int in 3:
			var a: float = TAU * k / 3.0 + 0.5
			s.rod(hd * Vector3(cos(a) * 0.4, sin(a) * 0.4, 1.05), hd * Vector3(cos(a) * rad, sin(a) * rad, 1.05), 0.05, 0.05, frame, 5)
		_twice(s)
		var w := Solid.new()
		for k: int in 7:
			var b := Basis(Vector3.BACK, TAU * k / 7.0) * Basis(Vector3.UP, 0.5)
			w.box(Transform3D(b, b * Vector3(0, 1.4, 0)), Vector3(0.5, 2.1, 0.04), Color(0.7, 0.7, 0.66))
		w.rod(Vector3(0, 0, -0.2), Vector3(0, 0, 0.35), 0.32, 0.14, frame, 10, true)
		for e: float in [1.0, -1.0]:
			var p := Node3D.new()
			p.scale = Vector3(1, e, 1)
			add_child(p)
			var n := VisionKit.node(w.mesh() if e > 0.0 else (_wheel[0] as MeshInstance3D).mesh, _solid)
			n.transform = hd * Transform3D(Basis(), Vector3(0, 0, 1.3))
			n.set_meta("home", n.transform)
			p.add_child(n)
			_wheel.append(n)

	# --- The last boat ---

	## Half its width at u (0 stern, 1 bow) and the height of its side there.
	func _hull(u: float, row: int) -> Vector3:
		var full: float = 2.05 * lerpf(0.8, 1.0, smoothstep(0.0, 0.3, u)) * pow(maxf(1.0 - pow(maxf((u - 0.42) / 0.58, 0.0), 2.3), 0.0), 0.75)
		var top: float = 1.35 + 1.15 * pow(u, 3.0) + 0.2 * pow(1.0 - u, 2.0)
		var y: float = [-0.5, 0.1, top - 0.42, top - 0.3, top][row]
		var w: float = full * [0.7, 0.86, 0.98, 0.99, 1.0][row]
		return Vector3(lerpf(-6.8, 6.4, u) + y * 0.42 * pow(u, 4.0) - y * 0.12 * (1.0 - u), y, w)

	func _ship() -> void:
		_boat = Node3D.new()
		_boat.name = "Boat"
		add_child(_boat)
		_boat_low = Node3D.new()
		add_child(_boat_low)
		var s := Solid.new()
		var navy := Color(0.15, 0.25, 0.36)
		var cream := Color(0.8, 0.77, 0.69)
		var cols: Array[Color] = [Color(0.36, 0.17, 0.13), navy, cream, navy]
		for i: int in 18:
			var u0: float = i / 18.0
			var u1: float = (i + 1) / 18.0
			for sd: float in [-1.0, 1.0]:
				var m := Vector3(1, 1, sd)
				for row: int in 4:
					var a: Vector3 = _hull(u0, row) * m
					var b: Vector3 = _hull(u1, row) * m
					var c: Vector3 = _hull(u1, row + 1) * m
					var d: Vector3 = _hull(u0, row + 1) * m
					var out: Vector3 = (b - a).cross(d - a).normalized()
					s.face([a, b, c, d], out if out.z * sd > 0.0 else -out, cols[row])
				var t0: Vector3 = _hull(u0, 4) * m
				var t1: Vector3 = _hull(u1, 4) * m
				var inn := Vector3(1, 1, 0.92)
				s.face([t0, t1, t1 * inn, t0 * inn], Vector3.UP, cream)
				s.face([t0 * inn, t1 * inn, t1 * inn - Vector3(0, 0.6, 0), t0 * inn - Vector3(0, 0.6, 0)], Vector3(0, 0, -sd), cream * 0.8)
			var d0: Vector3 = _hull(u0, 4) - Vector3(0, 0.6, 0)
			var d1: Vector3 = _hull(u1, 4) - Vector3(0, 0.6, 0)
			s.face([d0, d1, d1 * Vector3(1, 1, -1), d0 * Vector3(1, 1, -1)], Vector3.UP, Color(0.5, 0.42, 0.33))
		var st: Array = []
		for row: int in 5:
			st.append(_hull(0.0, row))
		for row: int in 4:
			s.face([st[row], st[row + 1], (st[row + 1] as Vector3) * Vector3(1, 1, -1), (st[row] as Vector3) * Vector3(1, 1, -1)], Vector3.LEFT, cols[row])
		# Wheelhouse, its dark windows, the funnel behind it.
		s.box(Transform3D(Basis(), Vector3(-2.0, 1.75, 0)), Vector3(4.6, 1.7, 2.7), cream)
		s.box(Transform3D(Basis(), Vector3(-2.0, 2.63, 0)), Vector3(4.9, 0.1, 3.0), navy)
		s.box(Transform3D(Basis(), Vector3(-1.1, 3.35, 0)), Vector3(2.1, 1.4, 2.1), cream)
		s.box(Transform3D(Basis(Vector3.BACK, -0.03), Vector3(-1.05, 4.1, 0)), Vector3(2.6, 0.11, 2.6), navy)
		for k: int in 3:
			s.box(Transform3D(Basis(), Vector3(-1.75 + k * 0.65, 3.55, 0)), Vector3(0.5, 0.62, 2.14), Color(0.13, 0.17, 0.2))
		s.box(Transform3D(Basis(), Vector3(-1.1, 3.55, 0)), Vector3(2.14, 0.62, 1.7), Color(0.13, 0.17, 0.2))
		for k: int in 4:
			s.rod(Vector3(-3.7 + k * 0.95, 1.95, -1.4), Vector3(-3.7 + k * 0.95, 1.95, 1.4), 0.19, 0.19, Color(0.14, 0.18, 0.21), 10, true)
		s.rod(Vector3(-3.3, 2.6, 0), Vector3(-3.42, 4.25, 0), 0.4, 0.36, navy, 12)
		s.rod(Vector3(-3.4, 3.75, 0), Vector3(-3.425, 4.05, 0), 0.4, 0.39, cream, 12)
		s.rod(Vector3(-3.42, 4.2, 0), Vector3(-3.43, 4.36, 0), 0.4, 0.4, Color(0.1, 0.1, 0.11), 12, true)
		# Mast, boom and stays; a lifebuoy; boxes under a sheet; tyres along the side.
		var line := Color(0.17, 0.17, 0.17)
		s.rod(Vector3(2.3, 1.2, 0), Vector3(2.15, 6.7, 0), 0.1, 0.06, Color(0.52, 0.4, 0.27), 8, true)
		s.rod(Vector3(2.25, 2.7, 0), Vector3(5.2, 4.6, 0), 0.06, 0.045, Color(0.52, 0.4, 0.27), 6, true)
		for l: Array in [[Vector3(2.15, 6.6, 0), Vector3(6.9, 2.5, 0)], [Vector3(2.15, 6.6, 0), Vector3(5.2, 4.6, 0)], [Vector3(2.15, 6.6, 0), Vector3(-0.1, 4.15, 0)], [Vector3(2.15, 6.4, 0), Vector3(1.4, 1.5, 1.9)], [Vector3(2.15, 6.4, 0), Vector3(1.4, 1.5, -1.9)], [Vector3(5.2, 4.6, 0), Vector3(5.2, 2.9, 0)]]:
			s.rod(l[0], l[1], 0.018, 0.018, line, 4)
		for i: int in 12:
			var a0 := Vector3(-3.6 + 0.3 * cos(TAU * i / 12.0), 3.05 + 0.3 * sin(TAU * i / 12.0), 1.42)
			var a1 := Vector3(-3.6 + 0.3 * cos(TAU * (i + 1) / 12.0), 3.05 + 0.3 * sin(TAU * (i + 1) / 12.0), 1.42)
			s.rod(a0, a1, 0.065, 0.065, Color(0.76, 0.36, 0.2) if i % 3 != 0 else Color(0.8, 0.78, 0.72), 6)
		s.box(Transform3D(Basis(Vector3.UP, 0.1), Vector3(3.6, 1.45, 0.1)), Vector3(1.5, 0.95, 1.5), Color(0.42, 0.43, 0.34))
		s.box(Transform3D(Basis(Vector3.UP, -0.1), Vector3(0.95, 1.4, -0.2)), Vector3(1.0, 0.8, 1.2), Color(0.46, 0.38, 0.29))
		for k: int in 5:
			var p := Vector3(-5.0 + k * 1.9, 0.78, 2.12)
			s.rod(p - Vector3(0, 0, 0.09), p + Vector3(0, 0, 0.1), 0.34, 0.31, Color(0.09, 0.09, 0.1), 12, true)
			s.rod(p, p + Vector3(0, 0.75, -0.02), 0.015, 0.015, line, 4)
		for k: int in 6:  # rail round the house top
			s.rod(Vector3(-4.3 + k * 0.42, 2.65, 1.42), Vector3(-4.3 + k * 0.42, 3.3, 1.42), 0.02, 0.02, cream, 4)
		s.rod(Vector3(-4.4, 3.3, 1.42), Vector3(-2.1, 3.3, 1.42), 0.022, 0.022, cream, 4)
		s.rod(Vector3(-0.35, 4.05, 0), Vector3(-0.35, 4.24, 0), 0.03, 0.03, line, 5)
		_parts = s

	var _parts: Solid

	func _ship_low() -> void:
		_twice(_parts, _boat, _boat_low)
		_parts = null
		var sp := SphereMesh.new()
		sp.radius = 0.13
		sp.height = 0.28
		sp.radial_segments = 10
		sp.rings = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.6, 0.24) * 2.6
		var q := QuadMesh.new()
		q.size = Vector2(2.7, 2.7)
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.disable_fog = true
		hm.albedo_color = Color(1.0, 0.66, 0.32, 0.62)
		hm.albedo_texture = VisionScenes.soft_dot()
		_boat.add_child(VisionKit.node(sp, m, LAMP))
		_boat_low.add_child(VisionKit.node(sp, m, LAMP))
		_boat.add_child(VisionKit.node(q, hm, LAMP + Vector3(0, 0, 0.4)))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.38)
		l.light_energy = 2.4
		l.omni_range = 9.0
		l.position = LAMP + Vector3(0.7, 0.3, 1.5)
		_boat.add_child(l)

	## Thin smoke from the funnel.
	func _funnel() -> void:
		var from: Vector3 = _quay_xf() * (BOAT + Vector3(-3.4, 4.4, 0))
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 74:
			xfs.append(Transform3D(Basis(), from + Vector3(r(-0.07, 0.07), 0, r(-0.07, 0.07))))
			cu.append(Color(-11.0 + i * 0.42, r(9, 12), r(2.0, 3.0), _rng.randf()))
		var q := QuadMesh.new()
		_smoke = VisionKit.mat(VisionKit.PUFF, {"lit": Color(0.62, 0.65, 0.65), "shade": Color(0.42, 0.45, 0.47), "fire": Color(0.2, 0.21, 0.22), "wind": Vector3(-0.42, 0.55, 0.0)})
		var mi := VisionKit.many(q, _smoke, xfs, cu)
		mi.custom_aabb = AABB(from - Vector3(12, 2, 4), Vector3(18, 16, 8))
		add_child(mi)

	## Out at sea: the drowned rigs and low islands, grey in the rain.
	func _far() -> void:
		var s := Solid.new()
		var dark := Color(0.3, 0.33, 0.34)
		for g: Array in [[Vector3(86, 0, -215), 1.0, 0.3], [Vector3(128, 0, -330), 1.1, -0.4], [Vector3(-12, 0, -380), 1.0, 0.8]]:
			var o := Transform3D(Basis(Vector3.UP, float(g[2])).scaled(Vector3.ONE * float(g[1])), g[0])
			for c: Vector2 in [Vector2(-9, -7), Vector2(9, -7), Vector2(9, 7), Vector2(-9, 7)]:
				s.rod(o * Vector3(c.x, -1, c.y), o * Vector3(c.x, 25, c.y), 0.9, 0.9, dark, 6)
			s.box(o * Transform3D(Basis(), Vector3(0, 13, 0)), Vector3(25, 3, 19), dark)
			s.box(o * Transform3D(Basis(), Vector3(-6, 17, 0)), Vector3(8, 6, 10), dark)
			s.rod(o * Vector3(6, 14, 2), o * Vector3(6, 31, 2), 1.5, 0.5, dark, 6)
			s.rod(o * Vector3(6, 20, 2), o * Vector3(25, 32, 2), 0.6, 0.3, dark, 5)
		for g: Array in [[Vector3(-150, -2, -330), 95.0, 26.0], [Vector3(-95, -2, -420), 70.0, 15.0], [Vector3(215, -2, -480), 120.0, 17.0]]:
			var c: Vector3 = g[0]
			var w: float = g[1]
			var ht: float = g[2]
			var ring: Array = []
			for i: int in 9:
				var u: float = i / 8.0
				ring.append([c + Vector3((u - 0.5) * 2.0 * w, 0, 0), 24.0 * sin(PI * clampf(u, 0.03, 0.97)), ht * pow(sin(PI * clampf(u, 0.03, 0.97)), 1.3) * (0.8 + 0.3 * sin(u * 9.0 + w)), 1.0])
			s.loft(ring, Vector3.BACK, 12, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.27, 0.33, 0.31), true)
		_twice(s)

	# --- The gardeners ---

	const YELLOW := Color(0.78, 0.58, 0.2)
	const PEOPLE: Array = [
		# kind, coat, trousers, hat (0 brim, 1 hood), stops [arrives, x, z, looks (yaw), plants], sets off, towards, speed
		{"kind": 0, "coat": YELLOW, "low": Color(0.22, 0.24, 0.26), "hat": 0, "stops": [[0.4, -1.75, -7.1, 2.75, true], [6.9, -0.55, -7.7, 2.95, true]], "go": 12.0, "to": Vector2(5.0, -25), "v": 0.85},
		{"kind": 1, "coat": Color(0.33, 0.39, 0.43), "low": Color(0.2, 0.22, 0.27), "hat": 0, "stops": [[3.6, 2.6, -8.9, 3.5, true]], "go": 13.6, "to": Vector2(6.3, -25), "v": 0.8},
		{"kind": 2, "coat": Color(0.66, 0.47, 0.36), "low": Color(0.2, 0.2, 0.23), "hat": 1, "stops": [[-9.0, 1.75, -8.1, 2.3, false], [8.6, 1.15, -7.8, 2.8, true]], "go": 13.9, "to": Vector2(7.2, -25), "v": 0.8},
		{"kind": 0, "coat": Color(0.36, 0.4, 0.29), "low": Color(0.2, 0.2, 0.18), "hat": 0, "stops": [[-1.6, -5.6, -11.6, 2.4, true], [4.7, -4.4, -12.0, 2.5, true]], "go": 11.0, "to": Vector2(3.6, -26), "v": 0.9},
		{"kind": 0, "coat": Color(0.5, 0.5, 0.47), "low": Color(0.23, 0.22, 0.2), "hat": 1, "stops": [[1.4, 6.6, -14.0, 3.7, true], [6.6, 5.6, -14.4, 3.6, true]], "go": 10.9, "to": Vector2(9.6, -28), "v": 0.85},
		{"kind": 1, "coat": Color(0.48, 0.33, 0.2), "low": Color(0.26, 0.2, 0.16), "hat": 0, "stops": [[-0.4, 0.9, -15.2, 2.2, true], [5.6, 1.9, -15.6, 2.4, true]], "go": 10.3, "to": Vector2(4.4, -27.5), "v": 0.8},
	]

	func _k(i: int) -> float:
		return 0.66 if int(PEOPLE[i]["kind"]) == 2 else 1.0

	## A Settler with an oilskin, a hat and a bag, and three more shapes of the same mesh: half bent,
	## bent right down, and one stride. tick() mixes them, so it also runs backwards.
	func _person(i: int) -> void:
		var d: Dictionary = PEOPLE[i]
		var k: float = _k(i)
		var hip: float = 0.9 * k
		var coat: Color = d["coat"]
		var s := VisionKit.Soup.new()
		var body: Array = VisionKit.settler(int(d["kind"]), coat, d["low"], Color(0.12, 0.09, 0.07)).surface_get_arrays(0)
		s.v = body[Mesh.ARRAY_VERTEX]
		s.n = body[Mesh.ARRAY_NORMAL]
		s.c = body[Mesh.ARRAY_COLOR]
		s.uv = body[Mesh.ARRAY_TEX_UV]
		s.uv2 = body[Mesh.ARRAY_TEX_UV2]
		s.idx = body[Mesh.ARRAY_INDEX]
		var R := Vector3.RIGHT
		var from: int = s.v.size()
		s.loft([[Vector3(0, hip + 0.61 * k, 0), 0.075, 0.08], [Vector3(0, hip + 0.5 * k, -0.005), 0.215 * k, 0.135 * k], [Vector3(0, hip + 0.3 * k, 0), 0.225 * k, 0.165 * k], [Vector3(0, hip + 0.02, 0), 0.215 * k, 0.17 * k],
			[Vector3(0, hip - 0.25 * k, 0), 0.265 * k, 0.225 * k], [Vector3(0, hip - 0.46 * k, 0), 0.31 * k, 0.275 * k]], R, 16, Vector2.ZERO, Vector2.ZERO, 0.0, coat, true)
		for j: int in range(from, s.v.size()):  # folds, deeper towards the hem
			var p: Vector3 = s.v[j]
			var f: float = sin(atan2(p.x, p.z) * 7.0 + p.y * 3.0) * smoothstep(hip + 0.5 * k, hip - 0.4 * k, p.y)
			s.v[j] = Vector3(p.x * (1.0 + 0.06 * f), p.y, p.z * (1.0 + 0.06 * f))
			s.c[j] = coat * (0.92 + 0.12 * f)
		for sd: float in [-1.0, 1.0]:  # sleeves, along the Settler's own arms
			var sh := Vector3(0.2 * sd * k, hip + 0.48 * k, 0)
			var el: Vector3 = sh + Vector3(0.05 * sd, -0.27, 0.03) * k
			var hd: Vector3 = el + Vector3(0, -0.2, 0.06) * k
			s.loft([[sh + Vector3(-0.03 * sd, 0.03, 0) * k, 0.07 * k, 0.07 * k], [el, 0.066 * k, 0.07 * k], [hd, 0.06 * k, 0.062 * k]], R, 8, Vector2(3.0 if sd > 0.0 else 4.0, -1.0), Vector2(sh.y, 0), 0.0, coat * 0.95, true)
		var hy: float = hip + 0.72 * k
		if int(d["hat"]) == 0:
			var hat: Color = coat.lerp(Color(0.5, 0.45, 0.34), 0.35) * 0.9
			s.loft([[Vector3(0, hy + 0.035, -0.03), 0.215, 0.235], [Vector3(0, hy + 0.07, -0.015), 0.16, 0.175], [Vector3(0, hy + 0.1, -0.005), 0.11, 0.125], [Vector3(0, hy + 0.17, 0), 0.098, 0.11], [Vector3(0, hy + 0.21, 0), 0.05, 0.055]], R, 14, Vector2.ZERO, Vector2.ZERO, 0.0, hat, true)
		else:
			s.loft([[Vector3(0, hy - 0.17, -0.02), 0.13, 0.12], [Vector3(0, hy - 0.06, -0.02), 0.115, 0.125], [Vector3(0, hy + 0.06, -0.015), 0.118, 0.13], [Vector3(0, hy + 0.15, -0.03), 0.07, 0.085], [Vector3(0, hy + 0.185, -0.05), 0.02, 0.025]], R, 12, Vector2.ZERO, Vector2.ZERO, 0.0, coat * 0.97, true)
		if int(d["kind"]) != 2:  # the bag with the seedlings
			s.loft([[Vector3(-0.27, hip + 0.1, -0.06), 0.055, 0.13], [Vector3(-0.29, hip - 0.02, -0.06), 0.085, 0.15], [Vector3(-0.29, hip - 0.18, -0.06), 0.07, 0.13]], R, 10, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.5, 0.44, 0.33), true)
		var hands: Array[Vector3] = []
		for e: Vector2 in [Vector2.ZERO, Vector2(0.5, 0), Vector2(1, 0)]:
			_bend(Vector3(0.24 * k, hip - 0.1 * k, 0.12 * k), Vector3.UP, Vector2(3, -1), k, e.x, e.y)
			hands.append(_to)
		_folk.append({"hands": hands})
		_shape = {"s": s, "k": k, "v": [], "n": []}

	var _shape: Dictionary

	const POSES: Array[Vector2] = [Vector2(0.5, 0), Vector2(1, 0), Vector2(0, 1)]

	func _poses(part: int) -> void:
		var s: VisionKit.Soup = _shape["s"]
		for e: Vector2 in ([POSES[0], POSES[1]] if part == 0 else [POSES[2]]):
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			v.resize(s.v.size())
			n.resize(s.v.size())
			for j: int in s.v.size():
				_bend(s.v[j], s.n[j], s.uv2[j], _shape["k"], e.x, e.y)
				v[j] = _to
				n[j] = _tilt
			(_shape["v"] as Array).append(v)
			(_shape["n"] as Array).append(n)
		if part == 1:
			_folk[-1]["n"] = _posed(s, 0.0)
			_folk[-1]["low"] = _posed(s, DEEP)
			_shape = {}

	## The mesh with its three poses, flattened below `cut` (a reflection has nothing under the water).
	func _posed(s: VisionKit.Soup, cut: float) -> MeshInstance3D:
		var sets: Array = [s.v]
		sets.append_array(_shape["v"])
		if cut > 0.0:
			for q: int in 4:
				var v: PackedVector3Array = (sets[q] as PackedVector3Array).duplicate()
				for j: int in v.size():
					if v[j].y < cut:
						v[j].y = cut
				sets[q] = v
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = sets[0]
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_COLOR] = s.c
		arr[Mesh.ARRAY_INDEX] = s.idx
		var m := ArrayMesh.new()
		m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		var shapes: Array = []
		for q: int in 3:
			m.add_blend_shape(["half", "down", "stride"][q])
			var b: Array = []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = sets[q + 1]
			b[Mesh.ARRAY_NORMAL] = (_shape["n"] as Array)[q]
			shapes.append(b)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes)
		var mi := VisionKit.node(m, _cloth)
		mi.extra_cull_margin = 1.0
		add_child(mi)
		return mi

	var _to: Vector3    # what _bend found: the place and the normal
	var _tilt: Vector3

	## Where a point of a person goes when they bend (0..1) or take a step.
	func _bend(p: Vector3, n: Vector3, limb: Vector2, k: float, bend: float, step: float) -> void:
		var hip: float = 0.9 * k
		var y0: float = p.y
		var th: float = bend * 1.36
		var a: float = 0.0
		if limb.x > 2.5:  # arms hang from the shoulder, a little forward
			var sd: float = 1.0 if limb.x < 3.5 else -1.0
			var sh := Vector3(0.2 * sd * k, hip + 0.48 * k, 0)
			a = -0.24 * bend + 0.34 * step * sd
			var q: Vector3 = (p - sh).rotated(Vector3.RIGHT, a)
			q.x -= sd * 0.24 * bend * clampf(-(p.y - sh.y), 0.0, 1.0)
			_to = Vector3(sh.x, hip, 0) + Vector3(0, sh.y - hip, 0).rotated(Vector3.RIGHT, th) + q
			y0 = hip
		elif limb.x > 0.5:
			a = 0.42 * step * (1.0 if limb.x < 1.5 else -1.0) * -1.0
			_to = Vector3(p.x, hip, 0) + Vector3(0, p.y - hip, p.z).rotated(Vector3.RIGHT, a)
		else:
			a = th * smoothstep(hip - 0.08 * k, hip + 0.28 * k, p.y)
			_to = Vector3(p.x, hip, 0) + Vector3(0, p.y - hip, p.z).rotated(Vector3.RIGHT, a)
			_to.z -= 0.3 * step * clampf(p.x / (0.2 * k), -1.0, 1.0) * maxf(hip - p.y, 0.0)
		_to.z -= 0.17 * k * bend * clampf(y0 / hip, 0.0, 1.0)
		_to.y -= 0.12 * k * bend * smoothstep(0.1 * hip, 0.9 * hip, y0)
		_tilt = n.rotated(Vector3.RIGHT, a)

	## Person i at second t: x, z, the way they look, how far they bend, their stride, how much they stir.
	func _where(i: int, t: float) -> Dictionary:
		var d: Dictionary = PEOPLE[i]
		var stops: Array = d["stops"]
		var a: Array = stops[0]
		var at := Vector2(a[1], a[2])
		var yaw: float = a[3]
		var bend: float = 0.0
		var gone: float = 0.0
		var stir: float = 0.25
		var pace: float = 0.62 * _k(i)
		for s: int in stops.size():
			var b: Array = stops[s]
			if s > 0:
				var leave: float = float(a[0]) + 4.3 if a[4] else float(b[0]) - 1.6
				var u: float = smoothstep(leave, float(b[0]), t)
				var from := Vector2(a[1], a[2])
				var to := Vector2(b[1], b[2])
				at = at.lerp(to, u)
				yaw = lerpf(yaw, float(b[3]), u)
				gone += from.distance_to(to) * u
				stir += 2.4 * u * (1.0 - u)
			if b[4]:
				var s0: float = t - float(b[0])
				bend = maxf(bend, smoothstep(0.0, 1.8, s0) * (1.0 - smoothstep(2.7, 4.4, s0)))
			a = b
		var go: float = t - float(d["go"])
		var dir: Vector2 = ((d["to"] as Vector2) - Vector2(a[1], a[2])).normalized()
		yaw = lerp_angle(yaw, atan2(dir.x, dir.y), smoothstep(-1.4, 0.7, go))
		if go > 0.0:
			var far: float = float(d["v"]) * (go * go / 3.0 if go < 1.5 else go - 0.75)
			at += dir * far
			gone += far
		var walk: float = smoothstep(0.0, 1.2, go)
		stir += bend * 0.35 + walk * 0.65
		# A stride ends at rest when they stop: the short moves are whole steps.
		return {"at": at, "yaw": yaw, "bend": bend, "stride": sin(PI * gone / pace) * (walk if go > 0.0 else minf(stir - 0.25, 0.6)), "stir": stir, "gone": gone}

	func _last_ones() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in PEOPLE.size():
			for st: Array in PEOPLE[i]["stops"]:
				if st[4]:
					var w: Dictionary = _where(i, float(st[0]) + 2.2)
					var p: Vector3 = _stand(w) * (_folk[i]["hands"] as Array[Vector3])[2]
					_held.append({"i": i, "t": float(st[0]) + 2.2, "p": Vector3(p.x, 0, p.z), "a": float(st[0]), "yaw": r(0, TAU), "s": r(0.9, 1.05)})
					xfs.append(Transform3D())
		var mi := VisionKit.many(_seedling(0.52, 3, 40, true), _leaf_mat(), xfs)
		mi.custom_aabb = AABB(Vector3(-12, -2, -22), Vector3(24, 6, 22))
		_last = mi.multimesh
		add_child(mi)
		_mirror(mi)

	func _stand(w: Dictionary) -> Transform3D:
		var at: Vector2 = w["at"]
		return Transform3D(Basis(Vector3.UP, float(w["yaw"])), Vector3(at.x, -DEEP, at.y))

	## The rain: streaks in a box that falls through itself, so it never ends and costs nothing.
	func _fall() -> void:
		for g: Array in [[170, -1.6, -7.0, 0.0045, 0.34, 8.6, 0.42], [420, -7.0, -26.0, 0.011, 0.5, 8.0, 0.3]]:
			var xfs: Array[Transform3D] = []
			for i: int in int(g[0]):
				var z: float = r(float(g[2]), float(g[1]))
				var p := Vector3(r(-1, 1) * (1.5 + absf(z - 3.0) * 0.85), r(0, FALL), z)
				var b := Basis.from_scale(Vector3(1, r(0.7, 1.4), 1))
				xfs.append(Transform3D(b, p))
				xfs.append(Transform3D(b, p + Vector3(0, FALL, 0)))
			var q := QuadMesh.new()
			q.size = Vector2(g[3], g[4])
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.82, 0.88, 0.88, g[6])
			m.disable_fog = true
			var mi := VisionKit.many(q, m, xfs)
			mi.custom_aabb = AABB(Vector3(-30, -20, -40), Vector3(60, 60, 50))
			mi.rotation.z = 0.05
			add_child(mi)
			_drops.append({"n": mi, "m": m, "v": g[5], "a": g[6], "c": g[0]})

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-0.75, 0.95, u), lerpf(1.75, 1.12, u), lerpf(3.3, 2.5, u)), Vector3(lerpf(-0.9, 0.9, u), lerpf(0.35, 0.8, u), -20.0), 46.0)
		var open: float = smoothstep(9.5, 17.5, t)
		var rain: float = 1.0 - 0.93 * smoothstep(9.5, 16.5, t)
		var low: Color = Color(0.6, 0.65, 0.64).lerp(Color(1.0, 0.86, 0.6), open)
		var mid: Color = Color(0.52, 0.58, 0.59).lerp(Color(0.47, 0.51, 0.54), open)
		var under: Color = Color(0.5, 0.56, 0.56).lerp(Color(0.72, 0.68, 0.6), open)
		env.background_color = under
		_dim.emission = under
		_dim.emission_energy_multiplier = 0.8
		ambient(Color(0.6, 0.68, 0.7).lerp(Color(0.66, 0.69, 0.7), open), 0.75)
		fog(Color(0.53, 0.59, 0.59).lerp(Color(0.74, 0.7, 0.62), open), lerpf(0.0085, 0.005, open))
		light_from(Vector3(0.45, lerpf(0.7, 0.3, open), -1.0), Color(0.86, 0.93, 0.96).lerp(Color(1.0, 0.82, 0.58), open), lerpf(0.55, 1.9, open))
		if _water == null:
			return
		for m: ShaderMaterial in [_sky, _water]:
			m.set_shader_parameter("sky_low", low)
			m.set_shader_parameter("sky_mid", mid)
			m.set_shader_parameter("sky_top", Color(0.36, 0.42, 0.45).lerp(Color(0.33, 0.4, 0.46), open))
			m.set_shader_parameter("cloud_lit", Color(0.6, 0.65, 0.66).lerp(Color(0.7, 0.67, 0.63), open))
			m.set_shader_parameter("cloud_dark", Color(0.4, 0.46, 0.49).lerp(Color(0.37, 0.42, 0.47), open))
			m.set_shader_parameter("sun_col", Color(0, 0, 0).lerp(Color(0.85, 0.66, 0.42), open))
			m.set_shader_parameter("sun2_col", Color(0, 0, 0).lerp(Color(0.8, 0.52, 0.3), open))
		_water.set_shader_parameter("now", t)
		_water.set_shader_parameter("rain", rain)
		_water.set_shader_parameter("under", under)
		for i: int in _veils.size():
			_veils[i].set_shader_parameter("color", Color(0.6, 0.66, 0.66, 0.5 * rain))
		for d: Dictionary in _drops:
			(d["n"] as Node3D).position.y = -fmod(t * float(d["v"]), FALL)
			(d["m"] as StandardMaterial3D).albedo_color.a = float(d["a"]) * minf(rain * 1.4, 1.0)
			(d["n"] as MultiMeshInstance3D).multimesh.visible_instance_count = int(float(d["c"]) * rain) * 2
		var over := Transform3D(Basis.from_scale(Vector3(1, -1, 1)))
		if _boat:
			var b: Transform3D = _quay_xf() * Transform3D(Basis(Vector3.RIGHT, 0.012 * sin(t * 0.7)) * Basis(Vector3.BACK, 0.007 * sin(t * 0.5 + 1.0)), BOAT + Vector3(0, 0.035 * sin(t * 0.6), 0))
			_boat.transform = b
			_boat_low.transform = over * b
			_water.set_shader_parameter("lamp_at", LIFT + b * LAMP)
		for n: Node3D in _wheel:
			n.transform = (n.get_meta("home") as Transform3D) * Transform3D(Basis(Vector3.BACK, t * 0.55), Vector3.ZERO)
		if _smoke:
			_smoke.set_shader_parameter("now", t)
		var stirred: Array[Vector4] = []
		var now: Array[Dictionary] = []
		for i: int in _folk.size():
			if not _folk[i].has("low"):
				break
			var w: Dictionary = _where(i, t)
			now.append(w)
			var xf: Transform3D = _stand(w)
			var bend: float = maxf(float(w["bend"]), 0.05)
			for e: Array in [[_folk[i]["n"], xf], [_folk[i]["low"], over * xf]]:
				var n: MeshInstance3D = e[0]
				n.transform = e[1]
				n.set_blend_shape_value(0, 1.0 - absf(2.0 * bend - 1.0))
				n.set_blend_shape_value(1, maxf(2.0 * bend - 1.0, 0.0))
				n.set_blend_shape_value(2, float(w["stride"]))
			stirred.append(Vector4((w["at"] as Vector2).x, (w["at"] as Vector2).y, float(w["stir"]), t * 4.2 + i * 1.7))
		_water.set_shader_parameter("waders", stirred)
		for j: int in _held.size():
			var h: Dictionary = _held[j]
			var p: Vector3 = h["p"]
			var s: float = h["s"]
			if t < float(h["t"]) and int(h["i"]) < now.size():
				var w: Dictionary = now[int(h["i"])]
				var hs: Array[Vector3] = _folk[int(h["i"])]["hands"]
				var bend: float = maxf(float(w["bend"]), 0.05)
				var hand: Vector3 = hs[0].lerp(hs[1], bend * 2.0) if bend < 0.5 else hs[1].lerp(hs[2], bend * 2.0 - 1.0)
				p = _stand(w) * hand
				p.y = maxf(p.y - 0.2, 0.0)
				s *= smoothstep(-1.5, -0.3, t - float(h["a"]))
			_last.set_instance_transform(j, Transform3D(Basis(Vector3.UP, float(h["yaw"])).scaled(Vector3.ONE * maxf(s, 0.001)), p))
