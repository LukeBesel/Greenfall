extends RefCounted
## Rime, Thaw Springs: "The first snow". Evening at the hot pools, and everybody comes out of the
## bathhouse to look up. The banks turn white, the steam grows thin, and the pool at the back goes still.

const COVER := "res://art/shaders/visions/rime_snow_cover.gdshader"
const POOL := "res://art/shaders/visions/rime_snow_pool.gdshader"
const BEDS: Array = [["v_wind", -9.0, true], ["rime_snow_water", -8.0, false], ["rime_snow_folk", -2.5, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([COVER, POOL, VisionKit.SKY, VisionKit.PUFF, VisionKit.BEAST, AssetLib.TEX_DIR % ["leafy_grass", "leafy_grass", "diff"]])


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"rime_snow_water": return StorySfx.wav(_water(rng))
		"rime_snow_folk": return StorySfx.wav(_folk(rng))
	return null


## The springs: water turning over and bubbles rising, fewer and fewer as the warmth goes.
static func _water(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var rate: int = StorySfx.RATE
	var b := PackedFloat32Array()
	b.resize(20 * rate)
	var a: float = 0.0
	var c: float = 0.0
	var slow: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / rate
		var n: float = rng.randf_range(-1.0, 1.0)
		a += (n - a) * 0.16
		c += (a - c) * 0.045
		slow += (n - slow) * 0.0009
		b[i] = (a - c) * (0.1 + 1.6 * absf(slow)) * lerpf(1.0, 0.3, smoothstep(5.0, 18.0, t)) * minf(t, 1.0)
	var at: float = 0.3
	while at < 19.4:
		var f: float = rng.randf_range(230.0, 620.0)
		var len_s: float = rng.randf_range(0.05, 0.12)
		var amp: float = rng.randf_range(0.02, 0.075)
		var ph: float = 0.0
		var from: int = int(at * rate)
		for i: int in int(len_s * rate):
			var u: float = float(i) / (len_s * rate)
			ph += TAU * f * (1.0 + 0.7 * u) / rate
			b[from + i] += sin(ph) * sin(PI * u) * amp
		at += rng.randf_range(0.04, 0.24) * lerpf(1.0, 6.0, smoothstep(5.0, 18.0, at))
	return b


## The door, feet on boards, low voices without words that fall quiet, and one small laugh.
static func _folk(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var rate: int = StorySfx.RATE
	var b := PackedFloat32Array()
	b.resize(20 * rate)
	for v: int in 5:
		var f0: float = rng.randf_range(115.0, 225.0)
		var t: float = rng.randf_range(0.2, 1.6)
		while t < 9.0:
			for w: int in rng.randi_range(3, 7):
				StorySfx._v_syll(b, t, rng.randf_range(0.1, 0.2), f0 * rng.randf_range(0.9, 1.18), rng.randf_range(400.0, 760.0), 0.02 * (1.0 - t / 11.0))
				t += rng.randf_range(0.13, 0.25)
			t += rng.randf_range(0.7, 2.6)
	var step: float = 0.4
	while step < 9.5:
		var lp: float = 0.0
		var amp: float = rng.randf_range(0.03, 0.08) * (1.0 - step / 14.0)
		var f: float = rng.randf_range(120.0, 170.0)
		for i: int in int(0.11 * rate):
			var s: float = float(i) / rate
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
			b[int(step * rate) + i] += (sin(TAU * f * s) + lp) * exp(-s * 42.0) * minf(s * 300.0, 1.0) * amp
		step += rng.randf_range(0.2, 0.55)
	for l: Array in [[9.4, 215.0, 0.5], [10.1, 172.0, 0.6]]:  # a breath of wonder
		StorySfx._v_syll(b, l[0], l[2], l[1], 620.0, 0.02)
	for k: int in 4:  # the child, when the flake comes down
		StorySfx._v_syll(b, 13.5 + k * 0.16, 0.11, 390.0 * (1.1 - 0.04 * k), 900.0, 0.034 * pow(0.85, k))
	return b


class Set extends VisionScenes.Stage:
	const DECK := 0.75  # the boardwalks' height
	# x, z, half widths, water level, number: front, left, middle, and the far one that cools.
	const POOLS: Array = [[-2.8, -9.8, 5.7, 3.9, 0.0, 0.3], [-12.2, -14.5, 4.6, 3.3, 0.4, 1.7], [-1.4, -20.8, 5.6, 3.7, 0.5, 2.9], [-9.5, -28.0, 6.6, 4.4, 0.95, 4.1]]
	# Small basins the water steps down through.
	const STEPS: Array = [[-7.6, -13.6, 1.5, 1.0, 0.28, 5.0], [-6.9, -11.9, 1.0, 0.8, 0.14, 6.1], [-6.6, -18.4, 1.5, 1.0, 0.44, 7.3], [-8.4, -17.0, 1.2, 0.9, 0.4, 8.2], [-4.4, -24.6, 1.7, 1.1, 0.75, 9.1], [-3.0, -26.2, 1.3, 1.0, 0.85, 10.4], [-14.4, -20.2, 1.7, 1.2, 0.7, 11.2], [-12.4, -21.8, 1.4, 1.0, 0.82, 12.5]]
	const HOUSE := Vector3(11.6, 0.55, -19.0)
	const HOUSE_YAW := -0.55
	const TANK := Vector3(-14.0, 0.8, -36.0)
	const SKY: Dictionary = {"sky_top": Color(0.13, 0.2, 0.34), "sky_mid": Color(0.42, 0.43, 0.56), "sky_low": Color(0.95, 0.66, 0.52), "sun_dir": Vector3(-0.35, 0.05, -1.0), "sun2_dir": Vector3(-0.24, 0.075, -1.0),
		"sun_power": 2.4, "sun_size": 0.018, "cloud": 0.55, "cloud_lit": Color(0.86, 0.68, 0.66), "cloud_dark": Color(0.33, 0.35, 0.46)}
	var _covers: Array[ShaderMaterial] = []
	var _bank: ShaderMaterial
	var _warm: ShaderMaterial
	var _cool: ShaderMaterial
	var _steam: Array[Dictionary] = []
	var _flakes: Array[Dictionary] = []
	var _folk: Array[Dictionary] = []
	var _one: MeshInstance3D  # the flake that comes down into the child's hand
	var _bulbs: Array[Vector3] = []

	func _init() -> void:
		super()
		_rng.seed = 163
		ambient(Color(0.46, 0.53, 0.72), 0.95)
		fog(Color(0.46, 0.47, 0.58), 0.0065, 0.1)
		light_from(Vector3(-0.6, 0.3, -1.0), Color(1.0, 0.74, 0.58), 0.9)
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.05
		env.tonemap_exposure = 1.2

	func steps() -> Array[Callable]:
		return [_sky, _near_ground, _far_ground, _rims, _basins, _water, _decks, _rails, _house, _house_front, _tank, _derricks, _firs, _tufts, _stones, _cushions, _lamps,
			_steam_puffs, _snowfall, _child, _child_waits, _parent, _guests_a, _guests_b, _guests_c]

	# --- Making things ---

	func _cover(params: Dictionary) -> ShaderMaterial:
		var m := VisionKit.mat(COVER, params)
		_covers.append(m)
		return m

	## A box with its own colour, shine and hold on the snow.
	func _box(s: VisionKit.Soup, xf: Transform3D, size: Vector3, col: Color, keep: float = 1.0, shine: float = 0.0) -> void:
		var lin: Color = col.srgb_to_linear()
		var h: Vector3 = size * 0.5
		for ax: int in 3:
			for sd: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				var a := Vector3.ZERO
				var b := Vector3.ZERO
				o[ax] = sd
				a[(ax + 1) % 3] = 1.0
				b[(ax + 2) % 3] = 1.0
				var nn: Vector3 = (xf.basis * o).normalized()
				var q: Array[int] = []
				for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					q.append(s.vert(xf * ((o + a * e.x + b * e.y) * h), nn, lin, Vector2(shine, keep), Vector2(0.85, 0)))
				s._quad(q[0], q[1], q[2], q[3])

	## A straight round bar from a to b; `cap` closes the end at b.
	func _bar(s: VisionKit.Soup, a: Vector3, b: Vector3, ra: float, rb: float, segs: int, col: Color, keep: float = 1.0, cap: bool = false, shine: float = 0.0) -> void:
		var lin: Color = col.srgb_to_linear()
		var up: Vector3 = (b - a).normalized()
		var x: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
		var z: Vector3 = x.cross(up)
		var first: int = s.v.size()
		for k: int in segs:
			var t: float = TAU * k / segs
			var o: Vector3 = x * cos(t) + z * sin(t)
			s.vert(a + o * ra, o, lin, Vector2(shine, keep), Vector2(0.7, 0))
			s.vert(b + o * rb, o, lin, Vector2(shine, keep), Vector2(0.7, 0))
		for k: int in segs:
			var p: int = first + k * 2
			var q: int = first + ((k + 1) % segs) * 2
			s._quad(p, q, q + 1, p + 1)
		if cap:
			var mid: int = s.vert(b, up, lin, Vector2(shine, keep), Vector2(0.7, 0))
			var ring: int = s.v.size()
			for k: int in segs:
				s.vert(s.v[first + k * 2 + 1], up, lin, Vector2(shine, keep), Vector2(0.7, 0))
			for k: int in segs:
				s._face(ring + k, ring + (k + 1) % segs, mid, up)

	## How far a pool's edge reaches at angle a, as a share of its half width.
	func _reach(a: float, seed_v: float) -> float:
		return 1.0 + 0.075 * sin(a * 2.0 + seed_v) + 0.05 * sin(a * 3.0 + seed_v * 2.3) + 0.028 * sin(a * 7.0 + seed_v * 4.1) + 0.014 * sin(a * 13.0 + seed_v)

	func _land(x: float, z: float) -> float:
		var y: float = 0.1 + 0.022 * maxf(-z - 6.0, 0.0) + 0.16 * sin(x * 0.33 + 1.0) * cos(z * 0.27) + 0.06 * sin(x * 1.1 + z * 0.8)
		y += 1.5 * smoothstep(-3.4, 1.5, z) * smoothstep(3.0, -2.0, x)  # the bank we stand on
		y += 2.4 * smoothstep(-15.5, -27.0, x) + 1.4 * smoothstep(17.0, 30.0, x)
		for p: Array in POOLS:
			var d: float = Vector2((x - float(p[0])) / float(p[2]), (z - float(p[1])) / float(p[3])).length()
			if d < 1.7:
				y = lerpf(float(p[4]) - 0.5, y, smoothstep(1.05, 1.7, d))
		return y

	# --- The place ---

	func _sky() -> void:
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, SKY)))
		# The giant, faint behind the evening: added light only, so its night side is the sky.
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.33, 0.42, 0.5, 0.58, 0.7, 0.82, 1.0])
		g.colors = PackedColorArray([Color(0.3, 0.36, 0.42), Color(0.42, 0.44, 0.46), Color(0.32, 0.38, 0.44), Color(0.55, 0.49, 0.43), Color(0.43, 0.42, 0.44), Color(0.58, 0.51, 0.44), Color(0.36, 0.41, 0.45), Color(0.46, 0.44, 0.44), Color(0.3, 0.35, 0.42)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 128
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.albedo_color = Color(0.95, 0.92, 0.98)
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		m.disable_ambient_light = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		var sp := SphereMesh.new()
		sp.radius = 135.0
		sp.height = 270.0
		sp.radial_segments = 40
		sp.rings = 20
		var n := VisionKit.node(sp, m, Vector3(-60, 285, -1150))
		n.rotation = Vector3(0.25, 0, 0.3)
		add_child(n)

	func _near_ground() -> void:
		var pv: Array[Vector4] = []
		for p: Array in POOLS:
			pv.append(Vector4(p[0], p[1], p[2], p[3]))
		_bank = _cover({"ground": true, "tex": AssetLib.tex("leafy_grass", "diff"), "pools": pv, "moss": Color(0.25, 0.31, 0.12), "moss_b": Color(0.13, 0.24, 0.13)})
		add_child(VisionKit.node(VisionKit.ground(54.0, 50, _land, Vector2(0, -21)), _bank))

	## Two folds of dark hills; the nearer one carries the derricks.
	func _ridge(x: float, k: int) -> float:
		if k == 0:
			return 8.5 + 3.0 * sin(x * 0.034 + 0.6) + 1.3 * sin(x * 0.09 + 2.0) + 0.5 * sin(x * 0.27)
		return 25.0 + 11.0 * sin(x * 0.013 + 2.2) + 6.0 * sin(x * 0.031) + 2.6 * sin(x * 0.083 + 1.0) + 1.2 * sin(x * 0.21)

	func _far_ground() -> void:
		var s := VisionKit.Soup.new()
		for k: int in 2:
			var z0: float = [-44.0, -170.0][k]
			var z1: float = [-104.0, -300.0][k]
			var wide: float = [150.0, 420.0][k]
			var lin: Color = [Color(0.2, 0.27, 0.2), Color(0.27, 0.33, 0.4)][k].srgb_to_linear()
			for i: int in 61:
				var u: float = i / 60.0 * 2.0 - 1.0
				for j: int in 6:
					var w: float = j / 5.0
					var x: float = u * wide
					var y: float = lerpf(0.6, _ridge(x, k), smoothstep(0.0, 1.0, w)) + (0.5 * sin(x * 0.4 + j * 2.0) if j in [1, 2, 3, 4] else 0.0)
					s.vert(Vector3(x, y, lerpf(z0, z1, w)), Vector3(-0.3 * sin(x * 0.2 + j), 1.0, 0.45).normalized(), lin, Vector2(0, 0.9), Vector2(0.95, 0))
					if i > 0 and j > 0:
						var p: int = s.v.size() - 1
						s._quad(p, p - 1, p - 7, p - 6)
		add_child(VisionKit.node(s.mesh(), _cover({"grain": 0.2})))
		var q := PlaneMesh.new()  # the flat between the springs and the hills
		q.size = Vector2(320, 80)
		add_child(VisionKit.node(q, _bank, Vector3(0, 0.45, -82)))

	## A sinter lip round a basin: over the water's edge, rounded, then down in worn ledges.
	func _rim(s: VisionKit.Soup, p: Array, segs: int) -> void:
		var small: float = 1.0 if float(p[2]) > 3.0 else 0.6
		var prof: Array = [[-0.5, -0.25], [-0.12, -0.02], [0.02, 0.07], [0.17, 0.1], [0.33, 0.03], [0.4, -0.14], [0.62, -0.2], [0.7, -0.42], [0.98, -0.5], [1.1, -1.3]]
		var cols: Array[Color] = [Color(0.45, 0.68, 0.64), Color(0.68, 0.76, 0.7), Color(0.84, 0.81, 0.72), Color(0.82, 0.76, 0.65), Color(0.74, 0.62, 0.48), Color(0.58, 0.44, 0.33), Color(0.72, 0.63, 0.51), Color(0.5, 0.38, 0.29), Color(0.6, 0.5, 0.4), Color(0.36, 0.3, 0.24)]
		var first: int = s.v.size()
		var rows: int = prof.size()
		for i: int in segs:
			var a: float = TAU * i / segs
			var e: float = _reach(a, p[5])
			var out := Vector3(cos(a) * float(p[3]), 0, sin(a) * float(p[2])).normalized()
			var at := Vector3(float(p[0]) + cos(a) * float(p[2]) * e, float(p[4]), float(p[1]) + sin(a) * float(p[3]) * e)
			var wob: float = 1.0 + 0.3 * sin(a * 11.0 + float(p[5])) + 0.2 * sin(a * 23.0)
			for j: int in rows:
				var o: float = float(prof[j][0]) * small * (wob if j > 3 else 1.0)
				var j0: Array = prof[maxi(j - 1, 0)]
				var j1: Array = prof[mini(j + 1, rows - 1)]
				var nn: Vector3 = (out * -(float(j1[1]) - float(j0[1])) + Vector3.UP * (float(j1[0]) - float(j0[0]))).normalized()
				s.vert(at + out * o + Vector3(0, float(prof[j][1]) * small + (0.03 * sin(a * 9.0 + float(p[5])) if j in [2, 3] else 0.0), 0), nn, cols[j].srgb_to_linear() * lerpf(0.8, 1.05, 0.5 + 0.5 * sin(a * 17.0 + j)),
					Vector2(0, 0.0 if j < 2 else 0.86), Vector2(0.55, 0))
		for i: int in segs:
			for j: int in rows - 1:
				var a0: int = first + i * rows + j
				var b0: int = first + ((i + 1) % segs) * rows + j
				s._quad(a0, b0, b0 + 1, a0 + 1)

	var _rim_mat: ShaderMaterial

	func _rims() -> void:
		var s := VisionKit.Soup.new()
		for p: Array in POOLS:
			_rim(s, p, 44)
		_rim_mat = _cover({"grain": 3.5})
		add_child(VisionKit.node(s.mesh(), _rim_mat))

	func _basins() -> void:
		var s := VisionKit.Soup.new()
		for p: Array in STEPS:
			_rim(s, p, 20)
		add_child(VisionKit.node(s.mesh(), _rim_mat))

	func _sheet(s: VisionKit.Soup, p: Array) -> void:
		var segs: int = 40
		var mid: int = s.vert(Vector3(p[0], p[4], p[1]), Vector3.UP, Color.WHITE, Vector2(0, p[5]))
		for i: int in segs:
			var a: float = TAU * i / segs
			var e: float = _reach(a, p[5])
			s.vert(Vector3(float(p[0]) + cos(a) * float(p[2]) * e, p[4], float(p[1]) + sin(a) * float(p[3]) * e), Vector3.UP, Color.WHITE, Vector2(1, p[5]))
		for i: int in segs:
			s._face(mid + 1 + i, mid + 1 + (i + 1) % segs, mid, Vector3.UP)

	func _water() -> void:
		var a := VisionKit.Soup.new()
		var b := VisionKit.Soup.new()
		for i: int in POOLS.size():
			_sheet(b if i == 3 else a, POOLS[i])
		for p: Array in STEPS:
			_sheet(a, p)
		_warm = VisionKit.mat(POOL, SKY)
		_cool = VisionKit.mat(POOL, SKY)
		add_child(VisionKit.node(a.mesh(), _warm))
		add_child(VisionKit.node(b.mesh(), _cool))

	# --- The boardwalks ---

	const WALK: Array[Vector3] = [Vector3(5.6, 0, 6.0), Vector3(4.3, 0, -1.5), Vector3(4.6, 0, -8.0), Vector3(6.4, 0, -13.2), Vector3(8.6, 0, -15.6)]
	const CROSS: Array[Vector3] = [Vector3(6.6, 0, -15.0), Vector3(0.5, 0, -15.35), Vector3(-5.2, 0, -15.6)]

	func _decks() -> void:
		var planks: Array[Transform3D] = []
		for w: Array[Vector3] in [WALK, CROSS]:
			for i: int in w.size() - 1:
				var a: Vector3 = w[i]
				var b: Vector3 = w[i + 1]
				var n: int = int(a.distance_to(b) / 0.27)
				var yaw: float = atan2(b.x - a.x, b.z - a.z)
				for k: int in n:
					planks.append(Transform3D(Basis(Vector3.UP, yaw + r(-0.02, 0.02)) * Basis.from_scale(Vector3(1.9 + r(-0.06, 0.06), 0.07, 0.245)), a.lerp(b, (k + 0.5) / n) + Vector3(0, DECK - 0.035 + r(-0.012, 0.012), 0)))
		for k: int in 13:  # the look-out over the front pool
			planks.append(Transform3D(Basis.from_scale(Vector3(3.3 + r(-0.06, 0.06), 0.07, 0.245)), Vector3(1.9, DECK - 0.03 + r(-0.012, 0.012), -5.75 + k * 0.27)))
		var front := Basis(Vector3.UP, HOUSE_YAW)  # and the porch
		for k: int in 9:
			planks.append(Transform3D(front * Basis.from_scale(Vector3(10.6, 0.08, 0.25)), HOUSE + front * Vector3(0, 0, 2.85 + k * 0.27) + Vector3(0, DECK - HOUSE.y - 0.03, 0)))
		add_child(VisionKit.many(_unit(Color(0.43, 0.4, 0.36)), _cover({"vary": 0.5, "grain": 6.0}), planks, PackedColorArray(), true))

	func _unit(col: Color, keep: float = 1.0) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		_box(s, Transform3D(), Vector3.ONE, col, keep)
		return s.mesh()

	## Posts and two rails along `line`, posts down into the ground.
	func _rail(s: VisionKit.Soup, line: Array[Vector3]) -> void:
		var col := Color(0.46, 0.36, 0.27)
		for i: int in line.size() - 1:
			var a: Vector3 = line[i]
			var b: Vector3 = line[i + 1]
			var n: int = maxi(int(a.distance_to(b) / 1.7), 1)
			var bs := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
			for k: int in n + (1 if i == line.size() - 2 else 0):
				var p: Vector3 = a.lerp(b, float(k) / n)
				_box(s, Transform3D(bs, p + Vector3(0, DECK * 0.5 + 0.2, 0)), Vector3(0.11, DECK + 1.5, 0.11), col)
			var mid: Vector3 = (a + b) * 0.5
			_box(s, Transform3D(bs, mid + Vector3(0, DECK + 0.98, 0)), Vector3(0.15, 0.06, a.distance_to(b) + 0.12), col.lightened(0.08))
			_box(s, Transform3D(bs, mid + Vector3(0, DECK + 0.52, 0)), Vector3(0.05, 0.09, a.distance_to(b)), col)

	func _rails() -> void:
		var s := VisionKit.Soup.new()
		var right: Array[Vector3] = [Vector3(6.6, 0, 5.9), Vector3(5.25, 0, -1.5), Vector3(5.55, 0, -7.8), Vector3(7.2, 0, -12.6)]
		_rail(s, right)
		var left: Array[Vector3] = [Vector3(3.65, 0, -6.0), Vector3(3.7, 0, -8.2), Vector3(5.5, 0, -13.9)]
		_rail(s, left)
		var look: Array[Vector3] = [Vector3(3.5, 0, -5.95), Vector3(0.3, 0, -5.95), Vector3(0.3, 0, -2.5)]
		_rail(s, look)
		var over: Array[Vector3] = [Vector3(5.2, 0, -16.05), Vector3(0.5, 0, -16.3), Vector3(-5.3, 0, -16.6)]
		_rail(s, over)
		for z: float in [-5.6, -4.2, -2.7]:  # legs under the look-out
			_box(s, Transform3D(Basis(), Vector3(0.45, 0.1, z)), Vector3(0.16, 1.2, 0.16), Color(0.3, 0.23, 0.17))
		add_child(VisionKit.node(s.mesh(), _timber(), Vector3.ZERO, true))

	var _wood: ShaderMaterial

	func _timber() -> ShaderMaterial:
		if _wood == null:
			_wood = _cover({"grain": 5.0})
		return _wood

	# --- The bathhouse ---

	const HX := 5.0
	const HZ := 2.7
	const HY := 3.3

	func _house() -> void:
		var s := VisionKit.Soup.new()
		var wall := Color(0.48, 0.32, 0.22)
		var trim := Color(0.83, 0.77, 0.66)
		_box(s, Transform3D(Basis(), Vector3(0, HY * 0.5, 0)), Vector3(HX * 2.0, HY, HZ * 2.0), wall, 0.0)
		_box(s, Transform3D(Basis(), Vector3(0, -0.25, 0)), Vector3(HX * 2.0 + 0.2, 0.7, HZ * 2.0 + 0.2), Color(0.4, 0.38, 0.35), 0.4)
		for i: int in 26:  # battens
			_box(s, Transform3D(Basis(), Vector3(-HX + 0.2 + i * 0.384, HY * 0.5, HZ + 0.02)), Vector3(0.05, HY, 0.05), wall.darkened(0.25), 0.0)
		for i: int in 11:
			_box(s, Transform3D(Basis(), Vector3(-HX - 0.02, HY * 0.5, -HZ + 0.3 + i * 0.48)), Vector3(0.05, HY, 0.05), wall.darkened(0.25), 0.0)
		for x: float in [-HX, HX]:
			_box(s, Transform3D(Basis(), Vector3(x, HY * 0.5, HZ)), Vector3(0.2, HY, 0.2), trim, 0.0)
		var roof := Color(0.42, 0.2, 0.16)
		var pitch: float = 0.56
		for sd: float in [-1.0, 1.0]:
			var ln: float = (HZ + 0.75) / cos(pitch)
			var bs := Basis(Vector3.RIGHT, pitch * sd)
			_box(s, Transform3D(bs, Vector3(0, HY + 1.72 - 0.5 * ln * sin(pitch), sd * 0.5 * (HZ + 0.75))), Vector3(HX * 2.0 + 1.1, 0.14, ln), roof)
			for i: int in 15:  # standing seams
				_box(s, Transform3D(bs, Vector3(-HX - 0.5 + i * 0.787, HY + 1.8 - 0.5 * ln * sin(pitch), sd * 0.5 * (HZ + 0.75))), Vector3(0.05, 0.08, ln), roof.darkened(0.2))
			for x: float in [-HX - 0.56, HX + 0.56]:
				_box(s, Transform3D(bs, Vector3(x, HY + 1.7 - 0.5 * ln * sin(pitch), sd * 0.5 * (HZ + 0.75))), Vector3(0.08, 0.26, ln), trim)
		for sd: float in [-1.0, 1.0]:  # the gables
			var q: Array[int] = []
			for p: Vector3 in [Vector3(sd * HX, HY, -HZ), Vector3(sd * HX, HY, HZ), Vector3(sd * HX, HY + 1.65, 0)]:
				q.append(s.vert(p, Vector3(sd, 0, 0), wall.srgb_to_linear(), Vector2.ZERO, Vector2(0.85, 0)))
			s._face(q[0], q[1], q[2], Vector3(sd, 0, 0))
		_box(s, Transform3D(Basis(), Vector3(2.6, HY + 1.9, -0.6)), Vector3(0.8, 1.9, 0.8), Color(0.45, 0.4, 0.37), 0.8)  # chimney
		_box(s, Transform3D(Basis(), Vector3(2.6, HY + 2.9, -0.6)), Vector3(0.98, 0.14, 0.98), Color(0.36, 0.33, 0.31))
		var n := VisionKit.node(s.mesh(), _timber(), HOUSE, true)
		n.rotation.y = HOUSE_YAW
		add_child(n)

	func _house_front() -> void:
		var s := VisionKit.Soup.new()
		var trim := Color(0.83, 0.77, 0.66)
		var glow := Color(1.0, 0.68, 0.34)
		for x: float in [-3.9, -2.2, 2.0, 3.7]:
			_box(s, Transform3D(Basis(), Vector3(x, 1.75, HZ + 0.02)), Vector3(1.05, 1.3, 0.04), glow, 0.0, 1.9)
			_box(s, Transform3D(Basis(), Vector3(x, 1.27, HZ + 0.035)), Vector3(1.05, 0.34, 0.03), Color(1.0, 0.56, 0.24), 0.0, 1.2)
			for e: float in [-0.55, 0.0, 0.55]:
				_box(s, Transform3D(Basis(), Vector3(x + e, 1.75, HZ + 0.07)), Vector3(0.09 if e != 0.0 else 0.05, 1.42, 0.07), trim, 0.0)
			for e: float in [-0.68, 0.12, 0.68]:
				_box(s, Transform3D(Basis(), Vector3(x, 1.75 + e, HZ + 0.075)), Vector3(1.2, 0.09 if absf(e) > 0.2 else 0.05, 0.08 if e > -0.6 else 0.2), trim, 1.0 if e < -0.6 else 0.0)
		# The open double door, and the light inside.
		_box(s, Transform3D(Basis(), Vector3(-0.1, 1.27, HZ + 0.02)), Vector3(1.5, 2.15, 0.05), Color(1.0, 0.72, 0.4), 0.0, 1.6)
		for e: float in [-0.82, 0.82]:
			_box(s, Transform3D(Basis(), Vector3(-0.1 + e, 1.3, HZ + 0.08)), Vector3(0.14, 2.3, 0.12), trim, 0.0)
			_box(s, Transform3D(Basis(Vector3.UP, 0.3 * signf(e)), Vector3(-0.1 + e * 1.75, 1.25, HZ + 0.22)), Vector3(0.78, 2.1, 0.06), Color(0.22, 0.4, 0.4), 0.0)
		_box(s, Transform3D(Basis(), Vector3(-0.1, 2.44, HZ + 0.08)), Vector3(1.8, 0.14, 0.12), trim, 0.0)
		# The porch roof on its posts.
		var bs := Basis(Vector3.RIGHT, 0.2)
		_box(s, Transform3D(bs, Vector3(0, 2.92, HZ + 1.2)), Vector3(10.7, 0.1, 2.55), Color(0.42, 0.2, 0.16))
		_box(s, Transform3D(Basis(), Vector3(0, 2.62, HZ + 2.3)), Vector3(10.4, 0.16, 0.12), trim, 0.6)
		for x: float in [-5.1, -2.55, 2.55, 5.1]:
			_box(s, Transform3D(Basis(), Vector3(x, 1.4, HZ + 2.3)), Vector3(0.15, 2.5, 0.15), trim, 0.6)
			for e: float in [-1.0, 1.0]:
				_box(s, Transform3D(Basis(Vector3.BACK, 0.78 * e), Vector3(x + e * 0.26, 2.36, HZ + 2.3)), Vector3(0.08, 0.7, 0.08), trim, 0.4)
		for k: int in 3:  # towels over the porch rail
			_box(s, Transform3D(Basis(), Vector3(3.2 + k * 0.62, 0.95, HZ + 2.37)), Vector3(0.5, 0.62, 0.05), [Color(0.62, 0.22, 0.17), Color(0.86, 0.8, 0.68), Color(0.2, 0.46, 0.46)][k], 0.8)
		_box(s, Transform3D(Basis(), Vector3(3.83, 1.2, HZ + 2.3)), Vector3(2.55, 0.08, 0.1), trim)
		var n := VisionKit.node(s.mesh(), _timber(), HOUSE, true)
		n.rotation.y = HOUSE_YAW
		add_child(n)

	# --- The Spring Tank, the derricks ---

	func _tank() -> void:
		var s := VisionKit.Soup.new()
		var frame := Color(0.32, 0.37, 0.41)
		var steel := Color(0.5, 0.53, 0.55)
		var cream := Color(0.8, 0.75, 0.64)
		var feet: Array[Vector3] = []
		var tops: Array[Vector3] = []
		for k: int in 4:
			var a: float = PI * 0.25 + PI * 0.5 * k
			feet.append(Vector3(cos(a), 0, sin(a)) * 2.9)
			tops.append(Vector3(cos(a), 0, sin(a)) * 1.85 + Vector3(0, 7.4, 0))
			_bar(s, feet[k], tops[k], 0.13, 0.12, 6, frame)
		for k: int in 4:
			var j: int = (k + 1) % 4
			for l: int in 3:
				var u0: float = l / 3.0
				var u1: float = (l + 1) / 3.0
				_bar(s, feet[k].lerp(tops[k], u0), feet[j].lerp(tops[j], u1), 0.05, 0.05, 4, frame)
				_bar(s, feet[j].lerp(tops[j], u0), feet[k].lerp(tops[k], u1), 0.05, 0.05, 4, frame)
				_bar(s, feet[k].lerp(tops[k], u1), feet[j].lerp(tops[j], u1), 0.07, 0.07, 4, frame)
		_bar(s, Vector3.ZERO, Vector3(0, 7.4, 0), 0.32, 0.32, 10, Color(0.7, 0.74, 0.76))  # the riser
		_bar(s, Vector3(0, 7.35, 0), Vector3(0, 7.6, 0), 3.1, 3.1, 24, steel, 1.0, true)
		_bar(s, Vector3(0, 7.6, 0), Vector3(0, 11.6, 0), 2.05, 2.05, 24, cream, 0.5)
		_bar(s, Vector3(0, 9.8, 0), Vector3(0, 10.45, 0), 2.08, 2.08, 24, Color(0.24, 0.35, 0.45), 0.5)
		for y: float in [8.0, 9.4, 11.2]:
			_bar(s, Vector3(0, y, 0), Vector3(0, y + 0.08, 0), 2.1, 2.1, 24, steel, 0.5)
		_bar(s, Vector3(0, 11.6, 0), Vector3(0, 13.3, 0), 2.35, 0.08, 24, frame)
		_bar(s, Vector3(0, 13.2, 0), Vector3(0, 14.0, 0), 0.09, 0.09, 6, steel)
		for k: int in 16:
			var a: float = TAU * k / 16.0
			var b: float = TAU * (k + 1) / 16.0
			var p := Vector3(cos(a), 0, sin(a)) * 3.03
			var q := Vector3(cos(b), 0, sin(b)) * 3.03
			_bar(s, p + Vector3(0, 7.6, 0), p + Vector3(0, 8.55, 0), 0.03, 0.03, 4, steel)
			for y: float in [8.1, 8.55]:
				_bar(s, p + Vector3(0, y, 0), q + Vector3(0, y, 0), 0.028, 0.028, 4, steel)
		_box(s, Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.72, 9.6, 1.98)), Vector3(0.5, 3.2, 0.07), Color(0.88, 0.89, 0.88), 0.0, 0.12)  # the gauge
		# The lagged pipe on its trestles, down to the pools.
		var run: Array[Vector3] = [Vector3(0, 0.9, 0), Vector3(1.2, 0.8, 2.6), Vector3(3.2, 0.75, 4.6), Vector3(5.6, 0.6, 5.6)]
		for i: int in run.size() - 1:
			_bar(s, run[i], run[i + 1], 0.2, 0.2, 10, Color(0.56, 0.24, 0.19))
			_box(s, Transform3D(Basis(), run[i + 1] - Vector3(0, 0.6, 0)), Vector3(0.3, 1.0, 0.5), steel)
		add_child(VisionKit.node(s.mesh(), _timber(), TANK))

	## A core drill on the ridge: a lattice tower, its crown, its floor and its shed. 24 m.
	func _derricks() -> void:
		var s := VisionKit.Soup.new()
		var col := Color(0.24, 0.25, 0.28)
		var half := func(y: float) -> float: return lerpf(3.4, 0.9, y / 22.0)
		for l: int in 7:
			var y0: float = l * 22.0 / 7.0
			var y1: float = (l + 1) * 22.0 / 7.0
			var a: float = half.call(y0)
			var b: float = half.call(y1)
			for k: int in 4:
				var c0 := Vector3(1 if k in [0, 3] else -1, 0, 1 if k < 2 else -1)
				var c1 := Vector3(1 if k in [3, 2] else -1, 0, 1 if k in [3, 0] else -1)
				_bar(s, c0 * a + Vector3(0, y0, 0), c0 * b + Vector3(0, y1, 0), 0.2, 0.2, 3, col)
				_bar(s, c0 * a + Vector3(0, y0, 0), c1 * b + Vector3(0, y1, 0), 0.1, 0.1, 3, col)
				_bar(s, c1 * a + Vector3(0, y0, 0), c0 * b + Vector3(0, y1, 0), 0.1, 0.1, 3, col)
				_bar(s, c0 * b + Vector3(0, y1, 0), c1 * b + Vector3(0, y1, 0), 0.12, 0.12, 3, col)
		_box(s, Transform3D(Basis(), Vector3(0, 22.4, 0)), Vector3(2.6, 0.8, 2.6), col)
		_box(s, Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(9.5, 1.6, 9.5), col)
		_box(s, Transform3D(Basis(), Vector3(7.5, 1.4, 0.5)), Vector3(6.0, 3.6, 5.0), Color(0.33, 0.3, 0.28))
		_box(s, Transform3D(Basis(), Vector3(7.0, 1.7, 3.05)), Vector3(1.0, 0.9, 0.1), Color(1.0, 0.7, 0.4), 0.0, 2.4)
		_bar(s, Vector3(0, 1, 0), Vector3(0, 22, 0), 0.16, 0.16, 4, col)
		var xfs: Array[Transform3D] = []
		var lit: Array[Transform3D] = []
		for d: Array in [[-46.0, -97.0, 1.0, 0.3], [3.0, -100.0, 1.12, -0.2], [30.0, -98.0, 0.86, 0.5], [-20.0, -150.0, 0.95, 0.9]]:
			var at := Vector3(d[0], _ridge(d[0], 0) - 0.6 if float(d[1]) > -120.0 else 9.0, d[1])
			var xf := Transform3D(Basis(Vector3.UP, d[3]).scaled(Vector3.ONE * float(d[2])), at)
			xfs.append(xf)
			for p: Vector3 in [Vector3(0, 23.2, 0), Vector3(1.9, 11.0, 2.2), Vector3(-3.6, 3.4, 3.6), Vector3(4.0, 3.2, 3.6)]:
				lit.append(Transform3D(Basis.from_scale(Vector3.ONE * (9.0 if p.y > 5.0 else 11.0)), xf * p))
		add_child(VisionKit.many(s.mesh(), _timber(), xfs))
		_glow_dots(lit, Color(1.0, 0.7, 0.4) * 2.2)

	func _glow_dots(xfs: Array[Transform3D], col: Color) -> void:
		var sp := SphereMesh.new()
		sp.radius = 0.06
		sp.height = 0.13
		sp.radial_segments = 8
		sp.rings = 5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		add_child(VisionKit.many(sp, m, xfs))

	# --- What grows and lies there ---

	## A dark fir, 1 m tall to scale: tiers of drooping boughs.
	func _fir(seed_v: int) -> ArrayMesh:
		var g := RandomNumberGenerator.new()
		g.seed = seed_v
		var s := VisionKit.Soup.new()
		_bar(s, Vector3.ZERO, Vector3(0, 0.95, 0), 0.02, 0.004, 5, Color(0.25, 0.19, 0.15), 0.0)
		for i: int in 12:
			var u: float = i / 11.0
			var y: float = lerpf(0.13, 0.95, pow(u, 0.9))
			var ln: float = lerpf(0.25, 0.035, pow(u, 0.85))
			var n: int = 9 if i < 7 else 6
			for k: int in n:
				var a: float = TAU * (k + g.randf_range(-0.3, 0.3)) / n + i * 0.7
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-out.z, 0, out.x)
				var l: float = ln * g.randf_range(0.78, 1.15)
				var c: Color = Color(0.12, 0.2, 0.14).lerp(Color(0.19, 0.28, 0.17), g.randf()).srgb_to_linear()
				var p: Array[int] = []
				for e: Array in [[0.0, 0.0, 0.02], [0.45, 0.3, -0.1], [0.45, -0.3, -0.1], [0.78, 0.24, -0.27], [0.78, -0.24, -0.27], [1.06, 0.0, -0.36], [0.5, 0.0, 0.0]]:
					p.append(s.vert(Vector3(0, y, 0) + out * l * float(e[0]) + side * l * float(e[1]) + Vector3(0, l * float(e[2]), 0), (Vector3.UP + out * 0.5 + side * float(e[1])).normalized(), c * lerpf(0.55, 1.15, float(e[0])), Vector2(0, 0.86), Vector2(0.95, 0)))
				for f: Array in [[0, 1, 6], [0, 6, 2], [1, 3, 6], [6, 4, 2], [3, 5, 6], [6, 5, 4]]:
					s._face(p[f[0]], p[f[1]], p[f[2]], Vector3.UP)
		return s.mesh()

	func _firs() -> void:
		var xfs: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, 1.0).scaled(Vector3(1.1, 1.0, 1.1) * 10.5), Vector3(-14.6, 0.7, -9.5)),
			Transform3D(Basis(Vector3.UP, 2.0).scaled(Vector3.ONE * 7.5), Vector3(-17.0, 0.6, -13.0)),
			Transform3D(Basis(Vector3.UP, 4.0).scaled(Vector3.ONE * 12.0), Vector3(19.5, 0.4, -27.0))]
		for i: int in 74:
			var left: bool = i % 2 == 0
			var z: float = r(-66, -20)
			var x: float = (-19.0 - r(0, 24)) if left else (15.0 + r(0, 26) - minf(z + 20.0, 0.0) * 0.12)
			if i % 5 == 0:
				z = r(-70, -46)
				x = r(-34, 34)
			if absf(x - TANK.x) < 5.0 and z > TANK.z - 3.0:
				continue
			var k: float = r(5.5, 11.5)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(r(0.9, 1.2), 1.0, r(0.9, 1.2)) * k), Vector3(x, maxf(_land(x, z), 0.3) - 0.2, z)))
		for i: int in 60:  # and small, along the ridge
			var x: float = r(-90, 90)
			var w: float = r(0.45, 0.98)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(5, 9)), Vector3(x, lerpf(0.6, _ridge(x, 0), smoothstep(0.0, 1.0, w)) - 0.5, lerpf(-44.0, -104.0, w))))
		add_child(VisionKit.many(_fir(5), _cover({"vary": 0.5, "grain": 3.0, "leafy": true}), xfs, PackedColorArray(), true))

	## A tussock: thin arching blades.
	func _tufts() -> void:
		var s := VisionKit.Soup.new()
		for k: int in 22:
			var a: float = k * 2.4
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * r(0.012, 0.02)
			var h: float = r(0.14, 0.34)
			var c: Color = Color(0.3, 0.42, 0.16).lerp(Color(0.5, 0.56, 0.24), _rng.randf()).srgb_to_linear()
			var last: Array[int] = []
			for j: int in 4:
				var u: float = j / 3.0
				var p: Vector3 = out * (0.05 + 0.5 * u * u) * h * 1.7 + Vector3(0, h * (u - 0.32 * u * u * u), 0)
				var w: float = 1.0 - 0.9 * u
				var q0: int = s.vert(p - side * w, (Vector3.UP + out * 0.4).normalized(), c * lerpf(0.6, 1.2, u), Vector2(0, 0.85), Vector2(0.9, 0))
				var q1: int = s.vert(p + side * w, (Vector3.UP + out * 0.4).normalized(), c * lerpf(0.6, 1.2, u), Vector2(0, 0.85), Vector2(0.9, 0))
				if j > 0:
					s._quad(last[0], last[1], q1, q0)
				last = [q0, q1]
		var xfs: Array[Transform3D] = []
		for i: int in 900:
			var x: float = r(-9, 1.5) if i % 3 == 0 else r(-22, 19)
			var z: float = r(-6, 2.0) if i % 3 == 0 else r(-34, -2)
			if not _open(x, z):
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.45, 1.15)), Vector3(x, _land(x, z) - 0.03, z)))
		add_child(VisionKit.many(s.mesh(), _cover({"vary": 0.6, "leafy": true}), xfs))

	## Free bank: not in a pool, under a deck or in the house.
	func _open(x: float, z: float) -> bool:
		for p: Array in POOLS + STEPS:
			if Vector2((x - float(p[0])) / (float(p[2]) + 0.9), (z - float(p[1])) / (float(p[3]) + 0.9)).length() < 1.05:
				return false
		return not ((x > 3.2 and x < 6.6 and z > -14.0) or (x > 0.1 and x < 4.0 and z > -6.1 and z < -2.2) or (x > 5.0 and z < -13.0 and z > -26.0) or (z < -14.4 and z > -16.9 and x > -5.6))

	func _stones() -> void:
		var s := VisionKit.Soup.new()  # a worn boulder
		var rows: int = 7
		for j: int in rows:
			for k: int in 11:
				var la: float = PI * j / (rows - 1)
				var a: float = TAU * k / 11.0
				var d := Vector3(sin(la) * cos(a), cos(la), sin(la) * sin(a))
				var w: float = 1.0 + 0.16 * sin(d.x * 4.0 + 1.0) * cos(d.z * 3.4) + 0.1 * sin(d.y * 6.0 + d.x * 5.0)
				s.vert(Vector3(d.x, d.y * 0.62, d.z) * w, Vector3(d.x * 0.8, d.y * 1.3, d.z * 0.8).normalized(), Color(0.4, 0.4, 0.37).lerp(Color(0.27, 0.36, 0.18), clampf(d.y * 1.4, 0.0, 1.0)).srgb_to_linear(), Vector2(0, 1), Vector2(0.9, 0))
		for j: int in rows - 1:
			for k: int in 11:
				var p: int = j * 11 + k
				var q: int = j * 11 + (k + 1) % 11
				s._quad(p, q, q + 11, p + 11)
		var xfs: Array[Transform3D] = []
		for i: int in 90:
			var x: float = r(-20, 18)
			var z: float = r(-33, 1)
			var k: float = r(0.12, 0.55)
			if i < 40:  # most lie round the pools
				var p: Array = POOLS[i % 4]
				var a: float = r(0, TAU)
				x = float(p[0]) + cos(a) * (float(p[2]) + r(1.2, 2.0))
				z = float(p[1]) + sin(a) * (float(p[3]) + r(1.2, 2.0))
			if _open(x, z):
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(r(0.8, 1.4), 1, r(0.8, 1.3)) * k), Vector3(x, _land(x, z) + k * 0.1, z)))
		_boulder = s.mesh()
		add_child(VisionKit.many(_boulder, _cover({"vary": 0.5, "grain": 4.0}), xfs, PackedColorArray(), true))

	var _boulder: ArrayMesh

	## The same shape, low and soft, as cushions of moss in drifts.
	func _cushions() -> void:
		var soft: Array[Transform3D] = []
		for i: int in 420:
			var near: bool = i % 2 == 0
			var x: float = r(-9, 3.0) if near else r(-22, 18)
			var z: float = r(-5.5, 1.5) if near else r(-32, -3)
			if sin(x * 0.9 + 0.5) * cos(z * 0.8) < -0.15 or not _open(x, z):
				continue
			var k: float = r(0.14, 0.42)
			soft.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(r(1.0, 1.5), r(0.5, 0.9), r(1.0, 1.4)) * k), Vector3(x, _land(x, z) - k * 0.12, z)))
		add_child(VisionKit.many(_boulder, _cover({"vary": 0.7, "mossy": true, "grain": 9.0}), soft))

	# --- Light ---

	func _lamps() -> void:
		var posts: Array[Vector3] = [Vector3(5.25, 0, -1.5), Vector3(5.5, 0, -6.6), Vector3(7.2, 0, -12.6), Vector3(3.55, 0, -5.95), Vector3(5.2, 0, -16.05), Vector3(0.5, 0, -16.3), Vector3(-5.3, 0, -16.6)]
		var s := VisionKit.Soup.new()
		var col := Color(0.42, 0.34, 0.27)
		var top := Vector3(0, DECK + 2.75, 0)
		for p: Vector3 in posts:
			_box(s, Transform3D(Basis(), p + Vector3(0, DECK * 0.5 + 1.3, 0)), Vector3(0.12, DECK + 3.0, 0.12), col)
		var front := Basis(Vector3.UP, HOUSE_YAW)
		var eave: Vector3 = HOUSE + front * Vector3(-5.1, 2.7, HZ + 2.3)
		var bulbs: Array[Transform3D] = []
		for w: Array in [[posts[0] + top, posts[1] + top], [posts[1] + top, posts[2] + top], [posts[2] + top, eave], [posts[3] + top, posts[1] + top], [eave, posts[4] + top], [posts[4] + top, posts[5] + top], [posts[5] + top, posts[6] + top], [HOUSE + front * Vector3(-5.1, 2.5, HZ + 2.36), HOUSE + front * Vector3(5.1, 2.5, HZ + 2.36)]]:
			var a: Vector3 = w[0]
			var b: Vector3 = w[1]
			var n: int = int(a.distance_to(b) / 0.62) + 1
			var prev: Vector3 = a
			for k: int in range(1, n + 1):
				var u: float = float(k) / n
				var p: Vector3 = a.lerp(b, u) - Vector3(0, 0.075 * a.distance_to(b) * 4.0 * u * (1.0 - u), 0)
				_bar(s, prev, p, 0.012, 0.012, 3, Color(0.1, 0.1, 0.1), 0.4)
				if k < n:
					bulbs.append(Transform3D(Basis(), p - Vector3(0, 0.07, 0)))
				prev = p
		for k: int in 4:  # under the tank's gallery
			bulbs.append(Transform3D(Basis.from_scale(Vector3.ONE * 2.6), TANK + Vector3(cos(PI * 0.5 * k + 0.6) * 2.7, 7.2, sin(PI * 0.5 * k + 0.6) * 2.7)))
		add_child(VisionKit.node(s.mesh(), _timber(), Vector3.ZERO, true))
		_glow_dots(bulbs, Color(1.0, 0.7, 0.38) * 4.0)
		_bulbs = [posts[1] + top, posts[4] + top, posts[5] + top, posts[6] + top, HOUSE + front * Vector3(-3.9, 1.7, HZ), HOUSE + front * Vector3(-2.2, 1.7, HZ), HOUSE + front * Vector3(-0.1, 1.4, HZ), TANK + Vector3(0, 7.2, 2.6)]
		var at := PackedVector3Array()
		for p: Vector3 in _bulbs:
			at.append(LIFT + p)
		_warm.set_shader_parameter("lamps", at)
		_cool.set_shader_parameter("lamps", at)
		for l: Array in [[HOUSE + front * Vector3(-1.0, 2.2, HZ + 2.6), 11.0, 3.2], [Vector3(4.6, DECK + 2.5, -4.6), 8.0, 1.7], [Vector3(-0.5, DECK + 2.4, -15.2), 9.0, 1.7]]:
			var o := OmniLight3D.new()
			o.light_color = Color(1.0, 0.66, 0.36)
			o.omni_range = l[1]
			o.light_energy = l[2]
			o.omni_attenuation = 1.1
			o.position = l[0]
			add_child(o)

	# --- Steam and snow ---

	## One soft, torn puff.
	func _wisp() -> ImageTexture:
		var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		var ns := FastNoiseLite.new()
		ns.frequency = 0.055
		ns.fractal_octaves = 3
		for y: int in 48:
			for x: int in 48:
				var d: float = Vector2(x - 23.5, y - 23.5).length() / 23.5
				var a: float = smoothstep(1.0, 0.1, d + 0.55 * ns.get_noise_2d(x, y))
				im.set_pixel(x, y, Color(1, 1, 1, a * smoothstep(1.0, 0.75, d)))
		return ImageTexture.create_from_image(im)

	func _steam_puffs() -> void:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = _wisp()
		var q := QuadMesh.new()
		for e: Array in [
			# where, half widths, puffs, size, climb, strength at first and at the end
			[Vector3(-9.5, 0.95, -28.0), Vector2(5.6, 3.4), 16, 4.2, 3.6, 0.62, 0.0],
			[Vector3(-1.4, 0.5, -20.8), Vector2(4.8, 2.8), 15, 3.4, 3.0, 0.55, 0.2],
			[Vector3(-12.2, 0.4, -14.5), Vector2(3.8, 2.4), 11, 3.2, 2.8, 0.5, 0.17],
			[Vector3(-3.0, 0.0, -10.0), Vector2(4.8, 2.9), 16, 2.4, 2.0, 0.4, 0.13],
			[TANK + Vector3(0, 14.0, 0), Vector2(0.1, 0.1), 7, 2.6, 4.2, 0.6, 0.15],
			[HOUSE + Basis(Vector3.UP, HOUSE_YAW) * Vector3(2.6, HY + 3.0, -0.6), Vector2(0.1, 0.1), 6, 2.0, 4.0, 0.34, 0.3],
		]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = q
			mm.instance_count = int(e[2])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB((e[0] as Vector3) - Vector3(9, 1, 6), Vector3(20, 12, 12))
			add_child(mi)
			var list: Array[Vector4] = []
			for i: int in int(e[2]):
				list.append(Vector4(r(-1, 1), r(-1, 1), (i + _rng.randf()) / float(e[2]), _rng.randf()))
			_steam.append({"mm": mm, "e": e, "l": list})

	func _snowfall() -> void:
		var q := QuadMesh.new()
		for k: int in 4:  # four depths, each with its own drift
			var xfs: Array[Transform3D] = []
			var cu := PackedColorArray()
			var fall: float = [0.72, 0.88, 0.62, 0.95][k]
			for i: int in [110, 300, 340, 300][k]:
				var z: float = [r(-3.0, 2.2), r(-12, -2), r(-26, -8), r(-48, -18)][k]
				var wide: float = 3.0 + (5.5 - z) * 0.95
				var life: float = r(11, 15)
				var born: float = lerpf(-1.5, 19.0, pow(_rng.randf(), 0.62))
				xfs.append(Transform3D(Basis(), Vector3(r(-wide, wide), r(3.5, 8.5) + (5.0 - z) * 0.16, z)))
				cu.append(Color(born, life, [0.085, 0.16, 0.22, 0.32][k] * r(0.7, 1.35), _rng.randf()))
			var m := VisionKit.mat(VisionKit.PUFF, {"lit": Color(0.95, 0.96, 1.0), "shade": Color(0.72, 0.77, 0.88), "fire": Color(0.6, 0.62, 0.66)})
			var mi := VisionKit.many(q, m, xfs, cu)
			mi.custom_aabb = AABB(Vector3(-60, -12, -60), Vector3(120, 40, 80))
			add_child(mi)
			_flakes.append({"m": m, "v": fall, "k": k})
		var dot := StandardMaterial3D.new()
		dot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dot.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dot.albedo_texture = VisionScenes.soft_dot()
		dot.albedo_color = Color(1.25, 1.25, 1.3)
		var one := QuadMesh.new()
		one.size = Vector2(0.13, 0.13)
		_one = VisionKit.node(one, dot)
		add_child(_one)

	# --- The people ---

	const COATS: Array[Color] = [Color(0.5, 0.2, 0.15), Color(0.2, 0.33, 0.42), Color(0.72, 0.66, 0.55), Color(0.24, 0.38, 0.33), Color(0.58, 0.44, 0.24), Color(0.4, 0.25, 0.33)]
	const LOWS: Array[Color] = [Color(0.17, 0.17, 0.21), Color(0.28, 0.22, 0.17), Color(0.15, 0.19, 0.24)]
	const HAIRS: Array[Color] = [Color(0.1, 0.075, 0.06), Color(0.24, 0.15, 0.09), Color(0.5, 0.48, 0.45), Color(0.38, 0.22, 0.1)]

	## A settler with the head tipped back to look up. `reach`: only the right arm answers to the gait.
	func _looker(kind: int, k: int, tip: float, reach: bool = false) -> ArrayMesh:
		var src: ArrayMesh = VisionKit.settler(kind, COATS[k % 6], LOWS[k % 3], HAIRS[k % 4])
		var arr: Array = src.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var limb: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var h: float = 0.66 if kind == 2 else 1.0
		var neck := Vector3(0, 1.5 * h, 0)
		var turn := Basis(Vector3.RIGHT, -tip)
		for i: int in v.size():
			if v[i].y > neck.y + 0.02 and absf(v[i].x) < 0.13:
				v[i] = neck + turn * (v[i] - neck)
				nr[i] = turn * nr[i]
			if reach and absf(limb[i].x - 3.0) > 0.4:
				limb[i] = Vector2.ZERO
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nr
		arr[Mesh.ARRAY_TEX_UV2] = limb
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out

	## Someone who comes along `path` from second `go` at `speed` m/s, then turns to `yaw` and stays.
	func _guest(mesh: Mesh, path: Array[Vector3], go: float, speed: float, yaw: float) -> void:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true  # without it the Compatibility renderer multiplies the coats by nothing: black
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 1.7, "back": VisionKit.tone(Color(0.7, 0.66, 0.66)), "mottle": 0.0, "rough": 0.9, "rim": 0.5})
		mi.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
		add_child(mi)
		_folk.append({"n": mi, "p": path, "go": go, "v": speed, "yaw": yaw, "ph": r(0, 6)})

	func _on(x: float, z: float) -> Vector3:
		return Vector3(x, DECK, z)

	## The two in front: a child running ahead to the look-out, and who came with it.
	func _child() -> void:
		_guest(_looker(2, 0, 0.42), [_on(4.2, -0.4), _on(3.3, -3.4), _on(1.75, -5.2)], -0.6, 1.25, PI + 0.12)

	func _child_waits() -> void:
		_guest(_looker(2, 0, 0.42, true), [_on(1.75, -5.2)], 99.0, 1.0, PI + 0.12)

	func _parent() -> void:
		_guest(_looker(1, 2, 0.32), [_on(4.6, 1.6), _on(3.9, -2.6), _on(2.65, -4.9)], -0.4, 0.95, PI - 0.1)

	func _porch(x: float, z: float) -> Vector3:
		var p: Vector3 = HOUSE + Basis(Vector3.UP, HOUSE_YAW) * Vector3(x, 0, z)
		return Vector3(p.x, DECK, p.z)

	func _guests_a() -> void:
		_guest(_looker(0, 1, 0.3), [_on(-1.6, -15.3)], 0.0, 1.0, PI + 0.5)
		_guest(_looker(1, 5, 0.34), [_porch(-0.1, 2.75), _porch(-0.6, 4.8), _on(6.4, -14.9), _on(2.2, -15.2)], 0.6, 1.1, PI - 0.35)

	func _guests_b() -> void:
		_guest(_looker(0, 4, 0.36), [_porch(-0.1, 2.75), _porch(-0.4, 4.4), _porch(-2.9, 5.6)], 3.2, 0.95, -0.4)
		_guest(_looker(1, 3, 0.3), [_porch(-0.1, 2.75), _porch(0.9, 4.3)], 5.0, 0.8, -0.75)

	func _guests_c() -> void:
		_guest(_looker(0, 2, 0.38), [_porch(-0.1, 2.75), _porch(-0.5, 4.6), _on(5.6, -13.0), _on(4.75, -9.6)], 2.0, 1.15, PI + 0.25)
		_guest(_looker(2, 4, 0.4), [_porch(-0.1, 2.75), _porch(-0.5, 4.9), _on(6.2, -14.7), _on(3.2, -15.2)], 4.2, 1.5, PI - 0.1)

	func _place(g: Dictionary, t: float) -> void:
		var path: Array[Vector3] = g["p"]
		var v: float = g["v"]
		var total: float = 0.0
		for i: int in path.size() - 1:
			total += path[i].distance_to(path[i + 1])
		var gone: float = clampf((t - float(g["go"])) * v, 0.0, total)
		var last: float = total / v + float(g["go"])
		var pos: Vector3 = path[-1]
		var yaw: float = g["yaw"]
		var left: float = gone
		for i: int in path.size() - 1:
			var d: float = path[i].distance_to(path[i + 1])
			if left < d:
				pos = path[i].lerp(path[i + 1], left / d)
				var dir: Vector3 = path[i + 1] - path[i]
				yaw = atan2(dir.x, dir.z)
				if i < path.size() - 2 and d - left < 0.5:  # round the corner, not on the spot
					var nx: Vector3 = path[i + 2] - path[i + 1]
					yaw = lerp_angle(yaw, atan2(nx.x, nx.z), 0.5 - (d - left))
				elif i > 0 and left < 0.5:
					var pv: Vector3 = path[i] - path[i - 1]
					yaw = lerp_angle(yaw, atan2(pv.x, pv.z), 0.5 - left)
				break
			left -= d
		if path.size() > 1 and t >= last:
			var dir: Vector3 = path[-1] - path[-2]
			yaw = lerp_angle(atan2(dir.x, dir.z), float(g["yaw"]), smoothstep(0.0, 1.3, t - last))
		var walk: float = smoothstep(0.0, 0.3, gone) * smoothstep(0.0, 0.45, total - gone)
		var n: MultiMeshInstance3D = g["n"]
		n.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.012 * sin(t * 0.7 + float(g["ph"]))), pos)
		n.visible = path.size() == 1 or t >= float(g["go"])
		n.multimesh.set_instance_custom_data(0, Color(gone * 5.2 / minf(v, 1.1), 0.34 * walk, 0.0, 0.0))

	# --- Second by second ---

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(0.9, -0.2, u), lerpf(3.3, 4.15, u), lerpf(4.6, 2.6, u)), Vector3(lerpf(-0.2, -0.6, u), lerpf(1.75, 1.9, u), -20.0), 48.0)
		var white: float = 0.96 * pow(clampf((t - 1.5) / 18.5, 0.0, 1.0), 1.15)
		for m: ShaderMaterial in _covers:
			m.set_shader_parameter("snow", white)
		# The light goes with the warmth: a little less gold, a little more blue.
		var dusk: float = smoothstep(3.0, 20.0, t)
		sun.light_energy = lerpf(0.95, 0.42, dusk)
		env.ambient_light_energy = lerpf(0.95, 0.68, dusk)
		sun.light_color = Color(1.0, 0.74, 0.58).lerp(Color(0.86, 0.78, 0.86), dusk)
		if _warm:
			_warm.set_shader_parameter("now", t)
			_cool.set_shader_parameter("now", t)
			_cool.set_shader_parameter("still", smoothstep(7.0, 14.0, t))
			_cool.set_shader_parameter("ice", smoothstep(11.0, 20.0, t))
		_tick_steam(t)
		for f: Dictionary in _flakes:
			var k: float = float(f["k"])
			var m: ShaderMaterial = f["m"]
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("wind", Vector3(0.1 + 0.035 * sin(t * 0.5 + k * 1.7), -float(f["v"]), 0.03 * sin(t * 0.37 + k)))
		for g: Dictionary in _folk:
			_place(g, t)
		if _folk.size() > 1:
			_tick_child(t)

	func _tick_steam(t: float) -> void:
		var eye: Basis = cam.transform.basis
		var fade: float = smoothstep(4.0, 17.0, t)
		for s: Dictionary in _steam:
			var e: Array = s["e"]
			var l: Array[Vector4] = s["l"]
			var mm: MultiMesh = s["mm"]
			var amt: float = lerpf(e[5], e[6], fade)
			var half: Vector2 = e[1]
			for i: int in l.size():
				var p: Vector4 = l[i]
				var w: float = fposmod(t * 0.095 * (0.8 + 0.4 * p.w) + p.z, 1.0)
				var k: float = float(e[3]) * (0.45 + 0.75 * w) * (0.8 + 0.4 * p.w)
				var pos: Vector3 = (e[0] as Vector3) + Vector3(p.x * half.x + w * 1.3 + 0.3 * sin(w * 5.0 + p.w * 6.0), k * 0.3 + w * float(e[4]) * lerpf(1.0, 0.6, fade), p.y * half.y)
				mm.set_instance_transform(i, Transform3D(eye * Basis(Vector3.BACK, p.w * TAU + w * 0.8) * Basis.from_scale(Vector3(k * 1.15, k, 1.0)), pos))
				mm.set_instance_color(i, Color(0.86, 0.87, 0.92, amt * sin(PI * w) * (1.0 - 0.3 * w)))

	## The child stops, waits, and holds out a hand; one flake comes down into it.
	func _tick_child(t: float) -> void:
		var here: bool = t > 5.6
		var runs: Node3D = _folk[0]["n"]
		var waits: MultiMeshInstance3D = _folk[1]["n"]
		runs.visible = not here
		waits.visible = here
		var up: float = smoothstep(7.2, 9.6, t)
		waits.multimesh.set_instance_custom_data(0, Color(PI * 0.5 - PI - 0.55, 1.5 * up, 0.0, 0.0))
		var hand: Vector3 = waits.transform * Vector3(0.16, 0.95, 0.44)
		var fall: float = minf(t - 13.2, 0.0)
		_one.position = hand + Vector3(0.12 * sin(fall * 1.7), 0.05 - fall * 0.42, 0.08 * sin(fall * 1.1))
		_one.visible = t > 5.0
