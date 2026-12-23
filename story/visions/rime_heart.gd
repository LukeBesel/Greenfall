extends RefCounted
## Rime, The Borehole: the sea the drill was looking for, before anyone drilled. No light but the warm
## vents on its floor and the slow, clear creatures that rise from them; blue ice for a sky. One of them
## goes all the way up and lays its crown against the ice, and the ice takes a little of its light.

const CAVE := "res://art/shaders/visions/rime_heart_cave.gdshader"
const GLOW := "res://art/shaders/visions/rime_heart_glow.gdshader"
## When the big one reaches the ice: picture and sound both use it.
const TOUCH_S := 14.0
const BEDS: Array = [["rime_heart_warm", -14.0, true], ["rime_heart_ice", -10.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([CAVE, GLOW])


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"rime_heart_warm": return StorySfx.wav(FaunaSounds.loopify(_warm(rng), 1.5), true)
		"rime_heart_ice": return StorySfx.wav(_ice())
	return null


## The vents: a low, soft chord that breathes, and warm water running up through it.
static func _warm(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.5)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		lp2 += (lp - lp2) * 0.04
		var v: float = 0.0
		for k: Array in [[65.4, 0.1, 0.2], [98.2, 0.075, 0.1], [131.1, 0.04, 0.3], [164.9, 0.02, 0.2]]:
			v += sin(TAU * float(k[0]) * t) * float(k[1]) * (0.65 + 0.35 * sin(TAU * float(k[2]) * t + float(k[0])))
		b[i] = v + lp2 * 1.7 * (0.7 + 0.3 * sin(TAU * 0.2 * t))
	for k: int in 34:  # small bubbles from the chimneys, some near, most far
		var at: int = int(rng.randf_range(0.2, 10.6) * StorySfx.RATE)
		var f: float = rng.randf_range(300.0, 760.0)
		var amp: float = rng.randf_range(0.006, 0.03)
		var ph: float = 0.0
		var n: int = int(rng.randf_range(0.05, 0.12) * StorySfx.RATE)
		for i: int in mini(n, b.size() - at):
			var u: float = float(i) / n
			ph += TAU * f * (1.0 + u * 0.7) / StorySfx.RATE
			b[at + i] += sin(ph) * sin(PI * u) * amp
	return b


## The creatures' slow breaths of tone, and the ice, ringing very softly when it is touched.
static func _ice() -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	StorySfx._v_call(b, 2.2, 4.4, [196.0, 220.0, 220.0], 0.05, 0.12, 0.9)
	StorySfx._v_call(b, 7.4, 4.8, [164.8, 196.0, 185.0], 0.06, 0.12, 0.9)
	for k: Array in [[0.0, 392.0, 0.055], [0.35, 587.3, 0.04], [0.9, 784.0, 0.03], [1.6, 1174.7, 0.014], [2.3, 880.0, 0.018]]:
		var at: int = int((TOUCH_S + float(k[0])) * StorySfx.RATE)
		for i: int in b.size() - at:
			var s: float = float(i) / StorySfx.RATE
			var env: float = smoothstep(0.0, 0.7, s) * exp(-s * 0.42) * smoothstep(0.0, 0.8, 20.0 - float(at + i) / StorySfx.RATE)
			b[at + i] += (sin(TAU * float(k[1]) * s) + 0.5 * sin(TAU * (float(k[1]) + 0.7) * s)) * env * float(k[2])
	return b


class Set extends VisionScenes.Stage:
	const TOP := 46.0
	const VENTS: Array[Vector4] = [Vector4(4, 3, -27, 2.6), Vector4(-19, 3, -15, 0.9), Vector4(24, 3, -66, 2.4), Vector4(-30, 3, -62, 2.8), Vector4(4, 3, -100, 3.0), Vector4(56, 3, -112, 3.0)]
	var _bell: ArrayMesh
	var _bells: Array[Dictionary] = []
	var _ribbons: Array[Dictionary] = []
	var _ice: ShaderMaterial
	var _tiny: MultiMeshInstance3D
	var _tiny_at: Array[Vector4] = []

	func _init() -> void:
		super()
		_rng.seed = 47
		sun.visible = false  # the light comes from below, and the shaders carry it
		ambient(Color(0.1, 0.2, 0.3), 0.3)
		env.fog_enabled = false
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.16
		env.tonemap_exposure = 1.3

	func steps() -> Array[Callable]:
		return [_sheet.bind(0), _sheet.bind(1), _water, _chimneys.bind(0), _chimneys.bind(1), _chimneys.bind(2), _plumes, _big_mesh, _big, _ribbon, _small, _specks]

	func _stone(mode: int) -> ShaderMaterial:
		var v := PackedVector4Array(VENTS)
		return VisionKit.mat(CAVE, {"mode": mode, "base_y": LIFT.y, "top": TOP, "vents": v})

	func _light(params: Dictionary = {}) -> ShaderMaterial:
		var m := VisionKit.mat(GLOW, {"base_y": LIFT.y, "top": TOP})
		for k: String in params:
			m.set_shader_parameter(k, params[k])
		return m

	## The floor (0) and the ice (1).
	func _sheet(k: int) -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(600, 600)
		q.subdivide_width = 120
		q.subdivide_depth = 120
		var m := _stone(2 * k)
		if k == 1:
			_ice = m
		var n := VisionKit.node(q, m, Vector3(0, TOP * k, -30))
		n.extra_cull_margin = 14.0
		add_child(n)

	func _water() -> void:
		var far := SphereMesh.new()  # it closes behind everything
		far.radius = 800.0
		far.height = 1600.0
		far.radial_segments = 16
		far.rings = 8
		add_child(VisionKit.node(far, _stone(3)))

	func _chimneys(k: int) -> void:
		var m := _stone(1)
		var xfs: Array[Transform3D] = []
		for i: int in 22:
			var v: Vector4 = VENTS[i % 6]
			var a: float = r(0, TAU)
			var d: float = r(2.5, 13.0 if i < 13 else 24.0)
			var at := Vector3(v.x + cos(a) * d, -1.0, v.z + sin(a) * d)
			var h: float = r(6.0, 15.0) * (1.25 - d * 0.05)
			if i == 0:
				at = [Vector3(-13, -1, -3), Vector3(-16.5, -1, -8), Vector3(16, -1, -12)][k]
				h = [21.0, 14.0, 12.0][k]
			var w: float = r(0.075, 0.12)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)) * Basis.from_scale(Vector3(h * w, h, h * w)), at))
		add_child(VisionKit.many(_chimney(k), m, xfs))

	## A mineral chimney, 1 m tall and about 1 m across at the foot (its instance stretches it): a
	## few tubes grown together, ringed with ledges, open and warm at the top.
	func _chimney(seed_v: int) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var tubes: Array = [[0.0, 0.0, 1.0, 0.55], [0.5, 0.2, 0.62, 0.36], [-0.35, 0.42, 0.4, 0.34]]
		for t: Array in tubes:
			var first: int = s.v.size()
			var rings: int = 30
			for i: int in rings:
				var u: float = float(i) / (rings - 1)
				var wob := Vector2(sin(u * 6.0 + seed_v * 2.1 + float(t[0])), cos(u * 5.0 + seed_v * 1.3)) * 0.16 * u
				for k: int in 13:
					var a: float = TAU * k / 12.0
					var w: float = float(t[3]) * (lerpf(2.1, 0.32, pow(u, 0.4)) + 0.16 * sin(i * 1.9 + seed_v) * (1.0 - u * 0.6) + 0.14 * sin(a * 3.0 + u * 9.0 + seed_v))
					if i == rings - 1:
						w *= 0.1  # the mouth, closed a little way down
					var p := Vector3(float(t[0]) * (1.0 - 0.3 * u) + wob.x + cos(a) * w, (u if i < rings - 1 else 0.955) * float(t[2]), float(t[1]) + wob.y + sin(a) * w)
					s.vert(p, Vector3(cos(a), 0.12, sin(a)).normalized(), Color(smoothstep(0.6, 1.0, u), 0, 0))
			for i: int in rings - 1:
				for k: int in 12:
					var q: int = first + i * 13 + k
					s.tri(q, q + 13, q + 1)
					s.tri(q + 1, q + 13, q + 14)
		return s.mesh()

	## A bare grid for the glow shader: `cols` by `rows` quads of one part.
	func _grid(s: VisionKit.Soup, part: int, id: int, cols: int, rows: int) -> void:
		var first: int = s.v.size()
		for j: int in rows + 1:
			for i: int in cols + 1:
				s.vert(Vector3.ZERO, Vector3.UP, Color.WHITE, Vector2(float(i) / cols, float(j) / rows), Vector2(part, id))
		for j: int in rows:
			for i: int in cols:
				var q: int = first + j * (cols + 1) + i
				s.tri(q, q + cols + 1, q + 1)
				s.tri(q + 1, q + cols + 1, q + cols + 2)

	func _plumes() -> void:
		var px: Array[Transform3D] = []
		var hx: Array[Transform3D] = []
		var pc := PackedColorArray()
		var hc := PackedColorArray()
		for v: Vector4 in VENTS:
			for k: int in 3:
				px.append(Transform3D(Basis.from_scale(Vector3(r(5.0, 8.0), r(20, 38), 1)), Vector3(v.x + r(-3, 3), 1.5, v.z + r(-3, 3))))
				pc.append(Color(0, r(0.6, 1.0), r(0, 1), 0))
			hx.append(Transform3D(Basis.from_scale(Vector3.ONE * r(15, 19)), Vector3(v.x, 4.5, v.z)))
			hc.append(Color(0, 0.9, 0, 0))
		var ps := VisionKit.Soup.new()
		_grid(ps, 5, 0, 1, 14)
		var hs := VisionKit.Soup.new()
		_grid(hs, 6, 0, 1, 1)
		for g: Array in [[ps, px, pc], [hs, hx, hc]]:
			var xfs: Array[Transform3D] = []
			xfs.assign(g[1])
			var n := VisionKit.many((g[0] as VisionKit.Soup).mesh(), _light({"many": true}), xfs, g[2])
			n.custom_aabb = AABB(Vector3(-90, -5, -160), Vector3(190, 60, 190))
			add_child(n)

	func _big_mesh() -> void:
		var s := VisionKit.Soup.new()
		_grid(s, 1, 0, 20, 12)
		for i: int in 8:
			_grid(s, 1, i + 1, 7, 6)
		for i: int in 6:
			_grid(s, 2, i, 5, 40)
		for i: int in 18:
			_grid(s, 3, i, 1, 24)
		_grid(s, 0, 0, 72, 22)
		_bell = s.mesh()

	func _big() -> void:
		for g: Array in [
			# from, to, second it starts, second it arrives, size, phase, how its light is
			[Vector3(0.0, 9.0, -25.0), Vector3(2.0, TOP - 0.9, -17.0), 0.0, TOUCH_S, 7.4, 0.4, Color(1.0, 0.7, 0.4)],
			[Vector3(15.0, -8.0, -13.0), Vector3(11.5, 42.0, -9.0), 2.0, 24.0, 3.0, 2.0, Color(1.0, 0.6, 0.42)],
			[Vector3(-22.0, 10.0, -48.0), Vector3(-17.0, 42.0, -40.0), -4.0, 26.0, 6.0, 3.6, Color(1.0, 0.66, 0.36)],
			[Vector3(27.0, 15.0, -62.0), Vector3(21.0, 42.0, -50.0), -6.0, 28.0, 6.6, 5.0, Color(1.0, 0.72, 0.45)],
			[Vector3(-8.0, 20.0, -92.0), Vector3(-4.0, 40.0, -84.0), -4.0, 30.0, 7.0, 1.1, Color(1.0, 0.66, 0.4)],
		]:
			var m := _light({"heart": g[6]})
			var n := VisionKit.node(_bell, m)
			n.custom_aabb = AABB(Vector3(-2.2, -5.5, -2.2), Vector3(4.4, 6.0, 4.4))
			add_child(n)
			_bells.append({"n": n, "m": m, "a": g[0], "b": g[1], "t0": g[2], "t1": g[3], "s": g[4], "ph": g[5]})

	func _ribbon() -> void:
		var s := VisionKit.Soup.new()
		_grid(s, 4, 0, 8, 90)
		var band := s.mesh()
		for g: Array in [
			[Vector3(-36, 19, -36), Vector3(22, 30, -31), 5.2, 0.0], [Vector3(50, 25, -72), Vector3(-6, 34, -58), 6.4, 2.4],
		]:
			var m := _light({"heart": Color(1.0, 0.62, 0.36)})
			var n := VisionKit.node(band, m)
			n.custom_aabb = AABB(Vector3(-4, -2, -2), Vector3(8, 4, 4))
			add_child(n)
			_ribbons.append({"n": n, "m": m, "a": g[0], "b": g[1], "s": g[2], "ph": g[3]})

	func _small() -> void:
		var s := VisionKit.Soup.new()
		_grid(s, 1, 0, 8, 5)
		for i: int in 5:
			_grid(s, 3, i * 4, 1, 7)
		_grid(s, 0, 0, 18, 7)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 120:
			_tiny_at.append(Vector4(r(-1, 1), r(-1, 1), r(-1, 1), r(0, TAU)))
			xfs.append(Transform3D())
			cu.append(Color(r(0, TAU), 1.5, 0, 0))
		_tiny = VisionKit.many(s.mesh(), _light({"many": true, "heart": Color(1.0, 0.36, 0.08)}), xfs, cu)
		_tiny.custom_aabb = AABB(Vector3(-60, -5, -90), Vector3(120, 60, 120))
		add_child(_tiny)

	func _specks() -> void:
		var s := VisionKit.Soup.new()  # what drifts in any deep water, lit from below
		_grid(s, 6, 0, 1, 1)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 150:
			xfs.append(Transform3D(Basis.from_scale(Vector3.ONE * r(0.03, 0.07)), Vector3(r(-15, 15), r(4, 38), r(-18, 5))))
			cu.append(Color(0, r(0.5, 1.1), r(0.01, 1), 0))
		var n := VisionKit.many(s.mesh(), _light({"many": true}), xfs, cu)
		n.custom_aabb = AABB(Vector3(-17, 2, -20), Vector3(34, 39, 28))
		add_child(n)

	func _bell_at(g: Dictionary, t: float) -> Vector3:
		var k: float = (t - float(g["t0"])) / (float(g["t1"]) - float(g["t0"]))
		var ph: float = float(g["ph"])
		if k >= 1.0:
			return g["b"]
		var e: float = k if float(g["t1"]) > length_s else k + (k * (1.0 - k)) * 0.45 * k  # the big one slows as it nears the ice
		var p: Vector3 = (g["a"] as Vector3).lerp(g["b"], e)
		var free: float = smoothstep(1.0, 0.7, k)
		return p + Vector3(sin(t * 0.21 + ph) * 1.6, -0.22 * sin(t * 1.15 + ph + 0.6), cos(t * 0.17 + ph) * 1.2) * free

	func tick(t: float) -> void:
		var u: float = glide(t)
		var up: float = lerpf(0.36, 0.7, (u - 0.35) / 0.3) if calm else smoothstep(0.15, 0.85, u)
		view(Vector3(lerpf(-3.5, 1.0, u), lerpf(10.0, 21.0, up), lerpf(16.0, 8.5, u)), Vector3(lerpf(0.0, 1.5, u), lerpf(14.0, 43.0, up), lerpf(-30.0, -17.0, up)), 60.0)
		for g: Dictionary in _bells:
			var n: Node3D = g["n"]
			var m: ShaderMaterial = g["m"]
			var p: Vector3 = _bell_at(g, t)
			var d: Vector3 = _bell_at(g, t + 0.4) - _bell_at(g, t - 0.4)
			var still: float = smoothstep(float(g["t1"]) - 2.5, float(g["t1"]) + 0.5, t)
			var lean := Vector3(d.x, 2.6, d.z).normalized()
			n.transform = Transform3D((Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, t * 0.03 + float(g["ph"]))).scaled(Vector3.ONE * float(g["s"])), p)
			m.set_shader_parameter("phase", float(g["ph"]) + t * 1.15)
			m.set_shader_parameter("press", still)
		var s: float = maxf(t - TOUCH_S + 0.6, 0.0)
		var big: Vector3 = _bell_at(_bells[0], t)
		_ice.set_shader_parameter("touch", Vector4(big.x, big.z, 2.5 + 11.0 * (1.0 - exp(-s * 0.36)), smoothstep(0.0, 3.0, s)))
		for g: Dictionary in _ribbons:
			var n: Node3D = g["n"]
			n.transform = Transform3D(Basis.looking_at(((g["b"] as Vector3) - (g["a"] as Vector3)).cross(Vector3.UP), Vector3.UP).scaled(Vector3.ONE * float(g["s"])), (g["a"] as Vector3).lerp(g["b"], t / 20.0))
			(g["m"] as ShaderMaterial).set_shader_parameter("phase", float(g["ph"]) + t * 0.8)
		for i: int in _tiny_at.size():
			_tiny.multimesh.set_instance_transform(i, _tiny_xf(i, t, big))

	## The tiny ones: two in three keep the big one company, the rest rise by themselves.
	func _tiny_xf(i: int, t: float, big: Vector3) -> Transform3D:
		var f: Vector4 = _tiny_at[i]
		var p: Vector3
		if i % 3 != 0:
			var a: float = f.w + t * (0.05 + 0.03 * f.x)
			var d: float = 8.5 + 7.0 * absf(f.y)
			p = big + Vector3(cos(a) * d, -7.0 + 9.0 * f.z, sin(a) * d)
			p.y = minf(p.y, TOP - 1.6 - absf(f.x) * 2.5)
		else:
			p = Vector3(f.x * 20.0, 4.0 + fposmod((f.y + 1.0) * 19.0 + t * (0.7 + 0.3 * f.z), 38.0), -12.0 + f.z * 17.0)
		p += Vector3(sin(t * 0.5 + f.w * 3.0), 0.5 * sin(t * 0.8 + f.w * 5.0), cos(t * 0.43 + f.w * 2.0)) * 0.5
		return Transform3D(Basis(Vector3.RIGHT, 0.4 * sin(t * 0.3 + f.w)).scaled(Vector3.ONE * (0.17 + 0.07 * f.x)), p)
