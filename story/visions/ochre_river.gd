extends RefCounted
## Ochre, long before the pits: a broad river through golden grass, the stepped bluffs the terraces
## of today's base are cut from, and a herd that comes down to drink under the two suns. The thin
## fall on the bluffs is the spring that is left of it all.
##
## The water is a real mirror without a second camera: everything near it is drawn once more upside
## down below y = 0, and the river (ochre_river_water.gdshader) is a thin sheet over that.

const GRASS := "res://art/shaders/visions/ochre_river_grass.gdshader"
const WATER := "res://art/shaders/visions/ochre_river_water.gdshader"

const BEDS: Array = [["ochre_river_air", -8.0, true], ["ochre_river_water", -8.0, true], ["ochre_river_life", -6.0, false]]
const LIFT_S := 13.2  # when the small birds go up


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([GRASS, WATER, VisionKit.BEAST, VisionKit.SKY, VisionKit.FROND, VisionKit.SHAFT,
		AssetLib.TEX_DIR % ["withered_grass", "withered_grass", "diff"], AssetLib.TEX_DIR % ["brown_mud_dry", "brown_mud_dry", "diff"]])


# --- Sounds ----------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"ochre_river_air": return StorySfx.wav(FaunaSounds.loopify(_air(rng), 1.5), true)
		"ochre_river_water": return StorySfx.wav(FaunaSounds.lapping(rng), true)
		"ochre_river_life": return StorySfx.wav(_life(rng))
	return null


## Wind through dry grass: a soft low push and a long hiss that follows it.
static func _air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(13.5)
	var lo: float = 0.0
	var mid: float = 0.0
	var hi: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var g: float = 0.5 + 0.5 * sin(TAU * t / 6.0)
		var late: float = 0.5 + 0.5 * sin(TAU * (t - 0.6) / 6.0)
		var n: float = rng.randf_range(-1.0, 1.0)
		lo += (n - lo) * 0.018
		hi += (n - hi) * 0.42
		mid += (hi - mid) * 0.1
		b[i] = lo * (0.35 + 0.75 * g) + (hi - mid) * (0.012 + 0.07 * late * late)
	return b


## Hooves on damp ground, noses in the water, one low contented call, and the birds going up.
static func _life(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var t: float = 0.3
	while t < 9.5:
		var amp: float = rng.randf_range(0.04, 0.12) * (1.0 - smoothstep(4.0, 9.5, t) * 0.7)
		var lp: float = 0.0
		var f: float = rng.randf_range(70.0, 105.0)
		for i: int in int(0.16 * StorySfx.RATE):
			var s: float = float(i) / StorySfx.RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.16
			b[int(t * StorySfx.RATE) + i] += (sin(TAU * f * s) * 0.6 * exp(-s * 34.0) + lp * exp(-s * 42.0)) * minf(s * 200.0, 1.0) * amp
		t += rng.randf_range(0.1, 0.36)
	t = 4.6
	while t < 19.3:  # sips: small rising blips in twos and threes
		for k: int in rng.randi_range(2, 4):
			var f: float = rng.randf_range(330.0, 620.0)
			var ph: float = 0.0
			var amp: float = rng.randf_range(0.02, 0.05)
			for i: int in int(0.07 * StorySfx.RATE):
				var u: float = float(i) / (0.07 * StorySfx.RATE)
				ph += TAU * f * (1.0 + 0.7 * u) / StorySfx.RATE
				b[mini(int(t * StorySfx.RATE) + i, b.size() - 1)] += sin(ph) * pow(sin(PI * u), 1.5) * amp
			t += rng.randf_range(0.16, 0.24)
		t += rng.randf_range(0.3, 1.1)
	StorySfx._v_call(b, 8.6, 1.5, [128.0, 158.0, 140.0, 116.0], 0.05, 0.7, 0.3)
	for k: int in 7:  # wings, near and then further off
		var wing: PackedFloat32Array = FaunaSounds.flutter(rng, rng.randf_range(0.9, 1.25))
		var at: int = int((LIFT_S - 0.1 + k * 0.27) * StorySfx.RATE)
		for i: int in wing.size():
			if at + i < b.size():
				b[at + i] += wing[i] * 0.75 * pow(0.76, k)
	t = LIFT_S + 0.2
	while t < 18.6:
		var f: float = rng.randf_range(2300.0, 3300.0)
		FaunaSounds._syll(b, rng, t, rng.randf_range(0.05, 0.1), f, f * rng.randf_range(0.75, 1.2), 0.035 * (1.0 - smoothstep(LIFT_S + 1.0, 19.0, t) * 0.85))
		t += rng.randf_range(0.1, 0.42)
	return b


# --- The set ---------------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const FAR := 640
	const SUN_AT := Vector3(-0.44, 0.135, -1.0)
	const SUN2_AT := Vector3(-0.235, 0.088, -1.0)
	# Metres ahead of the first eye, where the right and the left bank run.
	const RIGHT: Array = [[-20, 14.0], [0, 8.6], [6, 6.2], [12, 3.0], [19, -1.6], [27, -5.0], [38, -2.0], [54, 13.0], [76, 27.0], [105, 22.0], [150, -18.0], [220, -72.0], [320, -120.0], [640, -240.0]]
	const LEFT: Array = [[-20, -26.0], [0, -30.0], [20, -35.0], [40, -30.0], [62, -14.0], [85, -4.0], [112, -10.0], [150, -46.0], [220, -98.0], [320, -146.0], [640, -275.0]]
	# Metres back from the water at which the land has a row of points.
	const BACK: Array[float] = [0.0, 0.35, 0.8, 1.5, 2.4, 3.6, 5.0, 7.0, 9.5, 13.0, 18.0, 25.0, 35.0, 50.0, 75.0, 110.0, 170.0, 280.0, 480.0]
	const PIVOT := Vector2(1.2, 0.72)  # the root of the neck, height and forward
	const REACH := 1.42                # from there to the lips, stretched out

	var _xr := PackedFloat32Array()
	var _xl := PackedFloat32Array()
	var _noise := FastNoiseLite.new()
	var _moving: Array[ShaderMaterial] = []  # everything that reads `now`
	var _water: ShaderMaterial
	var _herd: Array[Dictionary] = []
	var _tree := VisionKit.Soup.new()
	var _pads: Array[Vector3] = []
	var _body := VisionKit.Soup.new()
	var _bodies: Array[MultiMesh] = []  # the herd, and the drinkers once more in the water
	var _necks: Array[MultiMesh] = []
	var _perch: MultiMesh
	var _wing: MultiMesh
	var _birds: Array[Dictionary] = []

	func _init() -> void:
		super()
		_rng.seed = 61
		_noise.seed = 9
		_noise.frequency = 0.02
		_xr = _bank_line(RIGHT)
		_xl = _bank_line(LEFT)
		ambient(Color(0.7, 0.67, 0.72), 0.88)
		fog(Color(0.97, 0.74, 0.5), 0.0021, 0.25)
		light_from(Vector3(-1.0, 0.42, 0.3), Color(1.0, 0.8, 0.54), 2.0)
		sun.directional_shadow_max_distance = 80.0
		env.tonemap_exposure = 0.9
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 1.06

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _land_right, _land_left, _river]
		out.append_array(_bluff(Vector2(210, -70), Vector2(-20, -520), 150, 5, 12.5, 15.0, 0.0))
		out.append_array(_bluff(Vector2(-60, -900), Vector2(-620, -760), 70, 4, 17.0, 26.0, 40.0))
		out.append_array([_tree_wood, _tree_pads.bind(0), _tree_pads.bind(2), _tree_pads.bind(4), _trees, _body_mesh, _body_coat, _body_legs, _neck_mesh, _place_herd,
			_grass_near, _grass_mid, _grass_far, _grass_left, _reeds, _small_birds, _haze])
		return out

	# --- The lie of the land ---

	func _bank_line(pts: Array) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		var k: int = 0
		for i: int in range(-20, FAR + 1):
			while k < pts.size() - 2 and i > int(pts[k + 1][0]):
				k += 1
			var a: Array = pts[k]
			var b: Array = pts[k + 1]
			var span: float = float(b[0]) - float(a[0])
			var u: float = (i - float(a[0])) / span
			out.append(hermite(a[1], b[1], _lean(pts, k) * span, _lean(pts, k + 1) * span, u))
		return out

	## How fast a bank runs sideways at its point k.
	func _lean(pts: Array, k: int) -> float:
		var a: Array = pts[maxi(k - 1, 0)]
		var b: Array = pts[mini(k + 1, pts.size() - 1)]
		return (float(b[1]) - float(a[1])) / (float(b[0]) - float(a[0]))

	func hermite(a: float, b: float, ta: float, tb: float, u: float) -> float:
		var u2: float = u * u
		var u3: float = u2 * u
		return a * (2.0 * u3 - 3.0 * u2 + 1.0) + ta * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + tb * (u3 - u2)

	func _shore(line: PackedFloat32Array, z: float) -> float:
		var u: float = clampf(20.0 - z, 0.0, FAR + 19.0)
		var i: int = int(u)
		return lerpf(line[i], line[i + 1], u - i) + 0.22 * sin(z * 0.9) + 0.12 * sin(z * 2.3 + 1.0)

	## Height of the land d metres back from the water's edge.
	func _rise(d: float, x: float, z: float) -> float:
		var e: float = maxf(d, 0.0)
		return 0.34 * smoothstep(0.0, 4.5, e) + 1.0 * smoothstep(3.0, 24.0, e) + 2.6 * smoothstep(20.0, 130.0, e) + 1.5 * _noise.get_noise_2d(x, z) * smoothstep(6.0, 40.0, e)

	func _right_y(x: float, z: float) -> float:
		return _rise(x - _shore(_xr, z), x, z)

	func _bank(side: float, line: PackedFloat32Array) -> void:
		var s := VisionKit.Soup.new()
		var rows: int = 78
		var w: int = BACK.size()
		for j: int in rows + 1:
			var z: float = 18.0 - 640.0 * pow(float(j) / rows, 2.1) - 0.4 * j
			z = maxf(z, -FAR + 2.0)
			var x0: float = _shore(line, z)
			for d: float in BACK:
				var x: float = x0 + side * d
				s.vert(Vector3(x, _rise(d, x, z), z), Vector3.UP, Color(minf(d / 12.0, 1.0), 0.5, 0.0))
		for j: int in rows + 1:
			for i: int in w:
				var a: Vector3 = s.v[j * w + mini(i + 1, w - 1)] - s.v[j * w + maxi(i - 1, 0)]
				var b: Vector3 = s.v[mini(j + 1, rows) * w + i] - s.v[maxi(j - 1, 0) * w + i]
				var nn: Vector3 = a.cross(b).normalized()
				s.n[j * w + i] = nn if nn.y > 0.0 else -nn
		for j: int in rows:
			for i: int in w - 1:
				var p: int = j * w + i
				s._quad(p, p + 1, p + w + 1, p + w)
		_twice(VisionKit.node(s.mesh(), _grass_mat(true, 0.0)), _grass_mat(true, 0.0))

	func _land_right() -> void:
		_bank(1.0, _xr)

	func _land_left() -> void:
		_bank(-1.0, _xl)

	func _grass_mat(land: bool, bend: float, up_y: float = 1.0) -> ShaderMaterial:
		var m := VisionKit.mat(GRASS, {"land": land, "bend": bend, "up_y": up_y, "root": Color(0.36, 0.23, 0.1), "tip": Color(0.76, 0.52, 0.2), "green": Color(0.5, 0.49, 0.2)})
		if land:
			m.set_shader_parameter("grass_tex", AssetLib.tex("withered_grass", "diff"))
			m.set_shader_parameter("mud_tex", AssetLib.tex("brown_mud_dry", "diff"))
		_moving.append(m)
		return m

	## Adds a part and, under the water, the same part on its head.
	func _twice(n: GeometryInstance3D, other: Material = null) -> void:
		add_child(n)
		var m := n.duplicate() as GeometryInstance3D
		m.transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.ZERO) * n.transform
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if other:
			m.material_override = other
		add_child(m)

	# --- Sky and water ---

	func _sky_params() -> Dictionary:
		return {"sky_top": Color(0.2, 0.44, 0.72), "sky_mid": Color(0.78, 0.76, 0.7), "sky_low": Color(1.0, 0.74, 0.46), "sun_dir": SUN_AT, "sun2_dir": SUN2_AT,
			"sun_col": Color(1.0, 0.87, 0.62), "sun2_col": Color(1.0, 0.56, 0.32), "sun_power": 6.0, "sun_size": 0.04, "cloud": 0.62, "cloud_lit": Color(1.0, 0.86, 0.7), "cloud_dark": Color(0.74, 0.62, 0.6)}

	func _sky() -> void:
		var m := VisionKit.mat(VisionKit.SKY, _sky_params())
		add_child(VisionKit.dome(m))
		var half := VisionKit.Soup.new()  # the sky the river holds: the same dome's upper half, on its head
		for j: int in 13:
			var up: float = PI * 0.5 * pow(j / 12.0, 1.5)
			for i: int in 33:
				var a: float = TAU * i / 32.0
				var p := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * 1300.0
				half.vert(p, -p.normalized(), Color.WHITE)
				if i > 0 and j > 0:
					var q: int = j * 33 + i
					half.tri(q, q - 1, q - 34)
					half.tri(q, q - 34, q - 33)
		var low := VisionKit.node(half.mesh(), m)
		low.scale.y = -1.0
		add_child(low)

	func _river() -> void:
		_water = VisionKit.mat(WATER, _sky_params())
		_moving.append(_water)
		var q := PlaneMesh.new()
		q.size = Vector2(900, 700)
		add_child(VisionKit.node(q, _water, Vector3(0, 0, -320)))

	# --- The bluffs ---

	## A line of stepped cliffs from a to b: walls of layered rock with a grassy bench on each. One
	## call for each step, and one to hang the finished mesh.
	func _bluff(a: Vector2, b: Vector2, cols: int, steps_n: int, high: float, deep: float, seed_f: float) -> Array[Callable]:
		var s := VisionKit.Soup.new()
		var out: Array[Callable] = []
		for k: int in steps_n:
			out.append(_bluff_step.bind(s, a, b, cols, k, steps_n, high, deep, seed_f))
		out.append(func() -> void:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = 1.0
			m.metallic_specular = 0.1
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_twice(VisionKit.node(s.mesh(), m)))
		return out

	const FALL := 98  # the column of the near bluffs the spring comes down

	# Up the step, back into it, the rock from here to the next row; the last two are the bench.
	const LEDGE: Array = [[0.0, -0.4, Color(0.7, 0.45, 0.25)], [0.28, 0.0, Color(0.6, 0.31, 0.18)], [0.52, 0.05, Color(0.82, 0.6, 0.38)], [0.6, 0.07, Color(0.7, 0.4, 0.22)],
		[0.82, 0.14, Color(0.52, 0.28, 0.19)], [1.0, 0.18, Color(0.6, 0.5, 0.24)], [1.02, 2.4, Color(0.6, 0.5, 0.24)]]

	func _bluff_step(s: VisionKit.Soup, a: Vector2, b: Vector2, cols: int, k: int, steps_n: int, high: float, deep: float, seed_f: float) -> void:
		var along: Vector2 = (b - a).normalized()
		var out := Vector2(-along.y, along.x)
		if out.dot(-a) < 0.0:
			out = -out
		var w: int = cols + 1
		var pts := PackedVector3Array()
		pts.resize(w * LEDGE.size())
		var long: float = a.distance_to(b)
		for i: int in w:
			var u: float = float(i) / cols
			var m: float = u * long
			# It runs out in single steps at both ends.
			var full: float = (smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.6, 1.0, u)) * 1.15 + 0.3 * _noise.get_noise_2d(m * 0.35 + seed_f, 3.0)) * steps_n
			var y: float = 1.5
			for q: int in k:
				y += clampf(full - q, 0.0, 1.0) * high
			var here: float = clampf(full - k, 0.0, 1.0) * high
			var bay: float = _noise.get_noise_2d(m * 0.16, 90.0 + seed_f) * 75.0 + _noise.get_noise_2d(m * 0.5 + seed_f, k * 31.0) * deep * 1.1
			var gully: float = absf(_noise.get_noise_2d(m * 1.7 + seed_f, k * 23.0 + 200.0)) * 17.0
			for j: int in LEDGE.size():
				var back: float = (k + float(LEDGE[j][1])) * deep + bay + gully * (1.0 if j > 0 and j < 6 else 0.35)
				var p: Vector2 = a + along * m - out * back
				pts[j * w + i] = Vector3(p.x, y + here * float(LEDGE[j][0]), p.y)
		for j: int in LEDGE.size() - 1:
			var first: int = s.v.size()
			var c0: Color = (LEDGE[j][2] as Color).lerp(LEDGE[(j + 2) % 5][2] if j < 5 else LEDGE[j][2], 0.7 * (k % 2))  # every other step in its own order
			for e: int in 2:
				for i: int in w:
					var nn: Vector3 = (pts[j * w + mini(i + 1, cols)] - pts[j * w + maxi(i - 1, 0)]).cross(pts[(j + 1) * w + i] - pts[j * w + i])
					nn = nn.normalized() if nn.length_squared() > 1e-6 else Vector3.UP
					if nn.dot(Vector3(out.x, 1.0, out.y)) < 0.0:
						nn = -nn
					var wet: bool = seed_f == 0.0 and i == FALL
					s.vert(pts[(j + e) * w + i], nn, Color(1.0, 0.98, 0.94) if wet else c0.darkened(0.1 + 0.16 * _noise.get_noise_2d(i * 1.3, (k * 7 + j) * 40.0)))
			for i: int in cols:
				s._quad(first + i, first + i + 1, first + w + i + 1, first + w + i)

	# --- Trees ---

	## A flat-crowned tree, 8 m: a stem that forks low, and wide pads of small leaves.
	func _tree_wood() -> void:
		var s := _tree
		var bark := Color(0.0, 0.9, 0.4, 0.0)
		var fork := Vector3(0.25, 2.3, 0.1)
		s.loft([[Vector3(0, -0.3, 0), 0.42, 0.42], [Vector3(0.05, 0.5, 0), 0.27, 0.27], [fork * 0.6 + Vector3(0.1, 0, 0), 0.23, 0.23], [fork, 0.21, 0.21]], Vector3.RIGHT, 7, Vector2.ZERO, Vector2.ZERO, 0.0, bark, true)
		for k: int in 5:
			var a: float = TAU * k / 5.0 + r(-0.35, 0.35)
			var far: float = r(1.9, 3.5)
			var top := Vector3(cos(a) * far, r(5.6, 6.7), sin(a) * far)
			_pads.append(top)
			s.loft([[fork, 0.15, 0.15], [fork.lerp(top, 0.4) + Vector3(0, -0.25, 0), 0.1, 0.1], [top, 0.03, 0.03]], Vector3(-sin(a), 0, cos(a)), 5, Vector2.ZERO, Vector2.ZERO, 0.0, bark, true)

	func _tree_pads(from: int) -> void:
		for top: Vector3 in _pads.slice(from, from + 2):
			var wide: float = r(1.7, 2.6)
			for i: int in 112:
				var q: float = sqrt(_rng.randf()) * wide
				var b: float = r(0, TAU)
				var h: float = r(-0.18, 1.0)
				var out := Vector3(cos(b), 0, sin(b)) * q
				var c: Vector3 = top + out + Vector3.UP * 0.55 * (1.0 - pow(q / wide, 2.0)) * h
				var dir := Vector3(r(-1, 1), r(-0.25, 0.35), r(-1, 1)).normalized() * r(0.3, 0.55)
				var across: Vector3 = dir.cross(Vector3.UP).normalized() * r(0.12, 0.2)
				var nn: Vector3 = (out / wide * 0.7 + Vector3.UP * (0.4 + h)).normalized()
				var col := Color(0.25, clampf(0.45 + 0.55 * h, 0.2, 1.0), _rng.randf(), 1.0)
				var p0: int = _tree.vert(c - dir, nn, col)
				var p1: int = _tree.vert(c + across, nn, col)
				var p2: int = _tree.vert(c + dir, nn, col)
				var p3: int = _tree.vert(c - across, nn, col)
				_tree.tri(p0, p1, p2)
				_tree.tri(p0, p2, p3)

	func _trees() -> void:
		var m := VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.27, 0.31, 0.11), "leaf_b": Color(0.46, 0.44, 0.16), "stem": Color(0.3, 0.2, 0.13), "sway": 0.16, "sway_hz": 0.12, "glow": 0.7, "shine": 0.08})
		var spots: Array[Vector3] = [Vector3(16.5, 1.0, -31), Vector3(33, 1.15, -47), Vector3(27, 0.8, -66), Vector3(52, 1.1, -84), Vector3(40, 1.2, -112), Vector3(70, 1.0, -120), Vector3(12, 1.1, -150), Vector3(48, 1.2, -170),
			Vector3(-41, 1.05, -62), Vector3(-30, 0.8, -92), Vector3(-58, 1.2, -110), Vector3(-90, 1.1, -170), Vector3(90, 1.2, -200), Vector3(-10, 1.2, -230)]
		var xfs: Array[Transform3D] = []
		for p: Vector3 in spots:
			var y: float = _right_y(p.x, p.z) if p.x > _shore(_xl, p.z) else _rise(_shore(_xl, p.z) - p.x, p.x, p.z)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.12, r(0.88, 1.05), 1.12) * p.y), Vector3(p.x, y - 0.1, p.z)))
		_twice(VisionKit.many(_tree.mesh(), m, xfs, PackedColorArray(), true))

	# --- The herd ---

	const COAT := Color(0.8, 0.63, 0.46)
	const DARK := Color(0.38, 0.3, 0.25)
	const PALE := Color(1.0, 0.93, 0.8)

	func _blend(edge0: float, edge1: float, v: float, a: Color, b: Color) -> Color:
		return a.lerp(b, smoothstep(edge0, edge1, v))

	## 1.5 m at the shoulder: a round barrel, a fine step, pale bars over the haunch.
	func _body_mesh() -> void:
		var s := _body
		s.loft([[Vector3(0, 1.14, -1.03), 0.09, 0.12, 0.16], [Vector3(0, 1.15, -0.88), 0.23, 0.25, 0.3], [Vector3(0, 1.17, -0.56), 0.28, 0.3, 0.29], [Vector3(0, 1.12, -0.12), 0.3, 0.26, 0.33],
			[Vector3(0, 1.12, 0.28), 0.29, 0.36, 0.4], [Vector3(0, 1.16, 0.58), 0.24, 0.42, 0.42], [Vector3(0, 1.17, 0.82), 0.17, 0.25, 0.29], [Vector3(0, 1.14, 0.95), 0.08, 0.12, 0.14]], Vector3.RIGHT, 12)

	func _body_coat() -> void:
		var s := _body
		for i: int in s.v.size():
			var p: Vector3 = s.v[i]
			var c: Color = _blend(-0.35, -0.8, s.n[i].y, COAT, PALE)
			var bar: float = smoothstep(-0.1, 0.5, sin(p.z * 24.0 + p.y * 3.0)) * smoothstep(0.1, -0.15, p.z) * smoothstep(0.86, 1.0, p.y) * smoothstep(1.46, 1.38, p.y)
			c = c.lerp(PALE, bar * 0.9)
			c = _blend(0.985, 1.0, s.n[i].y, c, DARK)
			s.c[i] = c.darkened(0.25 * smoothstep(0.0, -1.0, s.n[i].y))

	func _body_legs() -> void:
		var s := _body
		s.loft([[Vector3(0, 1.3, -1.0), 0.035, 0.035], [Vector3(0, 1.1, -1.12), 0.03, 0.03], [Vector3(0, 0.85, -1.15), 0.03, 0.03], [Vector3(0, 0.68, -1.15), 0.06, 0.06], [Vector3(0, 0.52, -1.14), 0.015, 0.015]], Vector3.RIGHT, 5, Vector2.ZERO, Vector2.ZERO, 0.0, DARK, true)
		for l: Array in [[-0.17, 0.5, 1.0, true], [0.17, 0.5, 2.0, true], [-0.17, -0.7, 3.0, false], [0.17, -0.7, 4.0, false]]:
			var x: float = l[0]
			var z: float = l[1]
			var from: int = s.v.size()
			var rings: Array
			if l[3]:
				rings = [[Vector3(x * 0.8, 1.08, z), 0.1, 0.18], [Vector3(x, 0.86, z), 0.095, 0.14], [Vector3(x, 0.64, z + 0.01), 0.062, 0.078], [Vector3(x, 0.5, z + 0.02), 0.057, 0.062], [Vector3(x, 0.3, z), 0.036, 0.042], [Vector3(x, 0.1, z), 0.038, 0.044], [Vector3(x, 0.0, z + 0.03), 0.052, 0.07]]
			else:
				rings = [[Vector3(x * 0.8, 1.14, z + 0.02), 0.13, 0.26], [Vector3(x, 0.9, z), 0.12, 0.22], [Vector3(x, 0.7, z - 0.05), 0.075, 0.12], [Vector3(x, 0.5, z - 0.13), 0.05, 0.07], [Vector3(x, 0.3, z - 0.12), 0.037, 0.046], [Vector3(x, 0.1, z - 0.06), 0.039, 0.046], [Vector3(x, 0.0, z - 0.02), 0.052, 0.07]]
			s.loft(rings, Vector3.RIGHT, 5, Vector2(1.0, z), Vector2(l[2], 0.5), 0.0, COAT, true)
			for i: int in range(from, s.v.size()):
				var y: float = s.v[i].y
				var c: Color = _blend(0.8, 0.5, y, COAT, DARK)
				c = _blend(0.34, 0.28, y, c, PALE)
				s.c[i] = _blend(0.09, 0.05, y, c, DARK)
		_bodies = _many_beasts(s.mesh())

	## Neck and head, hanging straight down from the shoulder like one more leg, forehead forward:
	## the walking shader's "hip" lifts the neck and its "knee" bends the head (_nod).
	func _neck_mesh() -> void:
		var s := VisionKit.Soup.new()
		var piv := PIVOT
		var limb := Vector2(1.0, 0.6)
		s.loft([[Vector3(0, 1.32, 0.6), 0.17, 0.2, 0.26], [Vector3(0, 1.1, 0.72), 0.16, 0.19, 0.23], [Vector3(0, 0.85, 0.74), 0.105, 0.125, 0.15], [Vector3(0, 0.6, 0.73), 0.08, 0.1, 0.105], [Vector3(0, 0.43, 0.74), 0.082, 0.105, 0.1],
			[Vector3(0, 0.3, 0.72), 0.1, 0.11, 0.14], [Vector3(0, 0.12, 0.72), 0.072, 0.085, 0.09], [Vector3(0, -0.06, 0.735), 0.052, 0.068, 0.06], [Vector3(0, -0.16, 0.73), 0.058, 0.064, 0.06], [Vector3(0, -0.22, 0.725), 0.04, 0.04, 0.04]], Vector3.RIGHT, 9, piv, limb)
		for i: int in s.v.size():
			var p: Vector3 = s.v[i]
			var c: Color = _blend(-0.5, -0.9, s.n[i].z, COAT, PALE) if p.y > 0.3 else COAT
			if p.y < 0.34:
				c = _blend(0.6, 0.85, s.n[i].z, c, PALE)
			c = _blend(-0.06, -0.13, p.y, c, DARK)
			s.c[i] = c
		s.loft([[Vector3(0, 0.4, 0.84), 0.02, 0.03], [Vector3(0, 0.6, 0.87), 0.03, 0.06], [Vector3(0, 0.85, 0.9), 0.035, 0.07], [Vector3(0, 1.1, 0.93), 0.035, 0.06], [Vector3(0, 1.28, 0.84), 0.02, 0.03]], Vector3.RIGHT, 5, piv, limb, 0.0, DARK, true)
		for sd: float in [-1.0, 1.0]:
			s.loft([[Vector3(0.07 * sd, 0.37, 0.78), 0.025, 0.02], [Vector3(0.17 * sd, 0.41, 0.8), 0.055, 0.02], [Vector3(0.27 * sd, 0.42, 0.81), 0.045, 0.014], [Vector3(0.34 * sd, 0.4, 0.81), 0.01, 0.008]], Vector3.BACK, 6, piv, limb, 0.0, COAT.darkened(0.2), true)
			s.loft([[Vector3(0.045 * sd, 0.31, 0.82), 0.022, 0.022], [Vector3(0.09 * sd, 0.33, 0.95), 0.019, 0.019], [Vector3(0.14 * sd, 0.39, 1.06), 0.014, 0.014], [Vector3(0.15 * sd, 0.47, 1.14), 0.005, 0.005]], Vector3.RIGHT, 5, piv, limb, 0.0, DARK, true)
			s.loft([[Vector3(0.086 * sd, 0.25, 0.755), 0.012, 0.012], [Vector3(0.094 * sd, 0.225, 0.755), 0.02, 0.016], [Vector3(0.084 * sd, 0.2, 0.755), 0.01, 0.01]], Vector3.BACK, 5, piv, limb, 0.0, Color(0.05, 0.04, 0.04), true)
		_necks = _many_beasts(s.mesh())

	func _many_beasts(mesh: ArrayMesh) -> Array[MultiMesh]:
		var out: Array[MultiMesh] = []
		var m := VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 2.2, "back": VisionKit.tone(Color(0.74, 0.6, 0.47)), "rough": 0.8, "rim": 0.9})
		for k: int in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = DRINK.size() + (GRAZE.size() if k == 0 else 0)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			mi.custom_aabb = AABB(Vector3(-60, -10, -160), Vector3(140, 24, 180))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.scale.y = 1.0 if k == 0 else -1.0
			add_child(mi)
			out.append(mm)
		return out

	func _paint(i: int, c: Color) -> void:
		for mm: MultiMesh in _bodies + _necks:
			if i < mm.instance_count:
				mm.set_instance_color(i, c)

	func _pose(parts: Array[MultiMesh], i: int, xf: Transform3D, how: Vector2) -> void:
		for mm: MultiMesh in parts:
			if i < mm.instance_count:
				mm.set_instance_transform(i, xf)
				mm.set_instance_custom_data(i, Color(how.x, how.y, 0.0, 0.0))

	# Down to the water: metres ahead where it drinks, second it gets there, size, turned from
	# square to the bank, looks up from .. to.
	const DRINK: Array = [
		[10.3, 5.2, 1.02, 0.42, 13.6, 16.8], [12.9, 2.6, 1.14, 0.08, 7.6, 10.2], [16.4, 4.0, 1.06, -0.12, 14.0, 17.4], [18.0, 7.2, 1.1, 0.2, 13.9, 16.2], [11.7, 9.8, 0.6, -0.1, 15.0, 16.6],
		[21.6, 1.4, 1.12, -0.3, 10.0, 12.4], [24.6, 6.0, 1.04, 0.35, 14.4, 18.0], [20.2, 10.4, 0.56, 0.1, 14.2, 15.9]]
	# On the grass behind: x, metres ahead, size, facing, speed, head down.
	const GRAZE: Array = [[15.0, 21.0, 1.1, -1.9, 0.0, true], [11.0, 27.0, 1.05, -1.2, 0.0, true], [22.0, 29.0, 1.14, -1.7, 0.45, false], [25.5, 30.5, 0.58, -1.7, 0.45, false],
		[30.0, 42.0, 1.1, -1.45, 0.0, true], [38.0, 55.0, 1.12, 1.4, 0.0, true], [23.0, 50.0, 1.05, -1.6, 0.4, false]]

	func _place_herd() -> void:
		var spots := PackedVector4Array()
		for i: int in DRINK.size():
			var d: Array = DRINK[i]
			var z: float = -float(d[0])
			var s: float = d[2]
			var run: float = _shore(_xr, z - 2.0) - _shore(_xr, z + 2.0)  # square to the bank here
			var yaw: float = -PI * 0.5 + atan2(-run, 4.0) + float(d[3])
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var lips := Vector3(_shore(_xr, z) - 0.42 * s, 0.0, z)
			# Stretched down, the lips just touch: the lean follows from how high it stands.
			var lean: float = 0.5
			var at := Vector3.ZERO
			for k: int in 3:
				at = lips - fwd * (PIVOT.y + sin(lean) * REACH) * s
				at.y = _right_y(at.x, at.z)
				lean = acos(clampf((PIVOT.x * s + at.y - 0.01) / (REACH * s), -1.0, 0.98))
			_herd.append({"at": at, "fwd": fwd, "yaw": yaw, "s": s, "come": float(d[1]), "low": lean, "up0": float(d[4]), "up1": float(d[5]), "v": 1.15 if s > 0.8 else 1.4, "ph": r(0, TAU)})
			spots.append(Vector4(lips.x, lips.z, float(d[1]) + 1.7, 0.2 if s > 0.8 else 0.12))
			_paint(i, Color.WHITE.darkened(r(0.0, 0.2)) if s > 0.8 else Color(1.12, 1.12, 1.1))
		_water.set_shader_parameter("rings", spots)
		for g: Array in GRAZE:
			var yaw: float = g[3]
			_herd.append({"at": Vector3(g[0], 0, -float(g[1])), "fwd": Vector3(sin(yaw), 0, cos(yaw)), "yaw": yaw, "s": float(g[2]), "walk": float(g[4]), "down": bool(g[5]), "ph": r(0, TAU)})
			_paint(_herd.size() - 1, Color.WHITE.darkened(r(0.0, 0.25)))

	func _move_herd(t: float) -> void:
		for i: int in _herd.size():
			var h: Dictionary = _herd[i]
			var s: float = h["s"]
			var ph: float = h["ph"]
			var fwd: Vector3 = h["fwd"]
			var at: Vector3 = h["at"]
			var gait: float = 0.0
			var gone: float = 0.0
			var lift: float = 2.05 + 0.05 * sin(t * 0.7 + ph)
			var bow: float = 1.0
			if h.has("come"):
				var left: float = float(h["come"]) - t
				gone = -float(h["v"]) * (left - 0.5 if left > 1.0 else 0.5 * maxf(left, 0.0) * maxf(left, 0.0))
				gait = 0.34 * smoothstep(0.0, 0.7, left)
				var up: float = smoothstep(float(h["up0"]), float(h["up0"]) + 1.1, t) * (1.0 - smoothstep(float(h["up1"]), float(h["up1"]) + 1.7, t))
				var low: float = smoothstep(0.1, 1.9, -left) * (1.0 - up)
				lift = lerpf(lift + 0.35 * up, float(h["low"]) + 0.012 * sin(t * 2.6 + ph), low)
				bow = lerpf(bow + 0.1 * up, 0.03, low)
			else:
				gone = float(h["walk"]) * (t - 10.0)
				gait = 0.24 if float(h["walk"]) > 0.0 else 0.0
				if h["down"]:
					var look: float = smoothstep(0.75, 0.95, sin(t * 0.33 + ph))
					lift = lerpf(0.72 + 0.06 * sin(t * 0.9 + ph), 2.1, look)
					bow = lerpf(0.45, 1.0, look)
			at += fwd * gone
			at.y = _right_y(at.x, at.z)
			var ahead: Vector3 = at + fwd * 0.6 * s
			var slope: float = (_right_y(ahead.x, ahead.z) - at.y) / (0.6 * s) * smoothstep(0.0, 1.0, gait * 4.0)
			var xf := Transform3D((Basis(Vector3.UP, float(h["yaw"])) * Basis(Vector3.RIGHT, -slope * 0.7)).scaled(Vector3.ONE * s), at)
			var pace: float = ph + gone / (0.34 * s) * (1.0 if h.has("come") else 1.4)
			_pose(_bodies, i, xf, Vector2(pace, gait))
			# The neck is one more leg to the shader: `lift` radians forward from hanging, the head
			# bent back by `bow`, both folded into its phase and gait.
			var nod := Vector2(maxf(bow, 0.0) / 1.5, lift + gait * 0.12 * sin(pace * 2.0))
			_pose(_necks, i, xf, Vector2(nod.angle(), nod.length()))

	# --- Grass ---

	## A tuft 1 m high; every third blade of a plumed one carries seed. `fine` blades have one more bend.
	func _tuft(blades: int, wide: float, plume: bool, seed_v: int, fine: bool = true) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		var ups := PackedFloat32Array([0.0, 0.45, 0.8] if fine else [0.0, 0.6])
		for b: int in blades:
			var a: float = rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var foot: Vector3 = out * sqrt(rng.randf()) * wide + Vector3.DOWN * 0.05
			var ear: bool = plume and b % 3 == 0
			var h: float = rng.randf_range(0.55, 1.0) * (1.12 if ear else 1.0)
			var lean: Vector3 = out * rng.randf_range(0.05, 0.4) * h
			var fa: float = rng.randf() * TAU
			var side := Vector3(cos(fa), 0, sin(fa)) * rng.randf_range(0.011, 0.02) * (1.0 if fine else 2.2)
			var g: float = rng.randf_range(0.6, 1.0) if ear else rng.randf()
			var pb: float = rng.randf()
			var last: int = -1
			for k: int in ups.size():
				var u: float = ups[k]
				var c: Vector3 = foot + Vector3.UP * h * u + lean * u * u
				var w: float = ([0.6, 0.45, 1.8] if ear else [1.0, 0.85, 0.55])[k]
				var i0: int = s.vert(c - side * w, Vector3.UP, Color(u, g, pb))
				s.vert(c + side * w, Vector3.UP, Color(u, g, pb))
				if last >= 0:
					s.tri(last, last + 1, i0 + 1)
					s.tri(last, i0 + 1, i0)
				last = i0
			s.tri(last, last + 1, s.vert(foot + Vector3.UP * h + lean, Vector3.UP, Color(1.0, g, pb)))
		return s.mesh()

	func _sow(mesh: ArrayMesh, count: int, side: float, near: float, far: float, d0: float, d1: float, high0: float, high1: float, mirror: bool = false) -> void:
		var line: PackedFloat32Array = _xr if side > 0.0 else _xl
		var xfs: Array[Transform3D] = []
		for i: int in count:
			var z: float = -lerpf(near, far, pow(_rng.randf(), 1.25))
			var d: float = lerpf(d0, d1, pow(_rng.randf(), 1.4))
			var x: float = _shore(line, z) + side * d
			var thin: float = _noise.get_noise_2d(x * 6.0, z * 6.0)
			if d < d0 + 2.0 and thin < 0.0:
				continue
			var s: float = r(high0, high1) * (1.0 + 0.5 * thin)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.0, s, 1.0)), Vector3(x, _rise(d, x, z), z)))
		var mi := VisionKit.many(mesh, _grass_mat(false, 0.42), xfs)
		if mirror:
			_twice(mi, _grass_mat(false, 0.42, -1.0))
		else:
			add_child(mi)

	func _grass_near() -> void:
		_sow(_tuft(22, 0.3, true, 3), 490, 1.0, 4.0, 30.0, 3.4, 15.0, 0.6, 1.0)

	func _grass_mid() -> void:
		_sow(_tuft(14, 0.42, false, 5, false), 700, 1.0, 18.0, 70.0, 3.6, 40.0, 0.6, 1.0)

	func _grass_far() -> void:
		_sow(_tuft(9, 0.7, false, 6, false), 560, 1.0, 45.0, 150.0, 2.0, 60.0, 0.8, 1.3)

	func _grass_left() -> void:
		_sow(_tuft(11, 0.6, false, 8, false), 440, -1.0, 28.0, 130.0, 0.5, 26.0, 0.7, 1.4, true)

	## Tall reeds close to the eye, at both lower corners.
	func _reeds() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in 46:
			var a: float = r(0, TAU)
			var q: float = sqrt(_rng.randf())
			var at := Vector3(-6.2 + cos(a) * q * 1.9, 0.0, -7.2 + sin(a) * q * 1.0)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(0.8, r(1.1, 2.0) * (1.1 - 0.4 * q), 0.8)), at))
		_twice(VisionKit.many(_tuft(20, 0.2, true, 12), _grass_mat(false, 0.3), xfs, PackedColorArray(), true), _grass_mat(false, 0.3, -1.0))
		var near: Array[Transform3D] = []
		for i: int in 60:
			var z: float = -r(4.6, 8.6)
			var d: float = r(0.4, 5.0)
			var x: float = _shore(_xr, z) + d
			near.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(0.9, r(0.7, 1.25), 0.9)), Vector3(x, _rise(d, x, z), z)))
		add_child(VisionKit.many(_tuft(24, 0.26, true, 14), _grass_mat(false, 0.4), near, PackedColorArray(), true))

	# --- The small birds ---

	func _small_birds() -> void:
		for i: int in 34:
			var close: bool = i % 3 == 0  # some on the near beach, most past the herd
			var z: float = -r(6.8, 9.6) if close else -r(23.0, 37.0)
			var d: float = r(0.4, 3.2) if close else r(0.3, 5.0)
			var x: float = _shore(_xr, z) + d
			_birds.append({"at": Vector3(x, _rise(d, x, z) + 0.02, z), "side": 2.0 if close else 0.6, "go": LIFT_S + 0.05 * i + r(-0.25, 0.35), "yaw": r(0, TAU), "ph": r(0, TAU), "off": Vector3(r(-1, 1), r(-1, 1), r(-1, 1))})
		_perch = _flock(_bird(false))
		_wing = _flock(_bird(true))

	## A bird the size of a hand, on its feet or with its wings out (the swimming shader beats them).
	func _bird(flying: bool) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var up: float = 0.0 if flying else 0.085
		var rise: float = 0.0 if flying else 0.065
		var brown := Color(0.5, 0.36, 0.25)
		s.loft([[Vector3(0, up - rise, -0.17), 0.018, 0.004], [Vector3(0, up - rise * 0.5, -0.08), 0.02, 0.018], [Vector3(0, up, 0.0), 0.038, 0.04], [Vector3(0, up + rise, 0.07), 0.028, 0.03], [Vector3(0, up + rise, 0.115), 0.006, 0.006]],
			Vector3.RIGHT, 6, Vector2.ZERO, Vector2.ZERO, 0.0, brown, true)
		for i: int in s.v.size():
			s.c[i] = brown.lerp(PALE, smoothstep(0.1, -0.6, s.n[i].y))
		for sd: float in [-1.0, 1.0]:
			var from: int = s.v.size()
			if flying:
				s.fin([[Vector3(0.02 * sd, 0.015, 0.03), 0.05, 0.008], [Vector3(0.12 * sd, 0.02, 0.04), 0.045, 0.005], [Vector3(0.24 * sd, 0.02, -0.03), 0.012, 0.003]], 0.0, 4)
			else:
				s.loft([[Vector3(0.012 * sd, 0.0, 0.0), 0.006, 0.006], [Vector3(0.012 * sd, 0.07, 0.0), 0.006, 0.006]], Vector3.RIGHT, 3)
			for i: int in range(from, s.v.size()):
				s.c[i] = Color(0.42, 0.3, 0.22)
		return s.mesh()

	func _flock(mesh: ArrayMesh) -> MultiMesh:
		var m := VisionKit.mat(VisionKit.BEAST, {"mode": 0, "many": true, "body_len": 0.3, "body_half": 0.03, "flap": 0.95, "back": Color.WHITE, "rim": 0.9})
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in _birds.size():
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var mi := VisionKit.many(mesh, m, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-120, -40, -200), Vector3(180, 80, 210))
		_twice(mi)
		return mi.multimesh

	## Up off the bank, over the river in one loose cloud, away towards the suns.
	func _bird_at(b: Dictionary, u: float) -> Vector3:
		var off: Vector3 = b["off"]
		var side: float = b["side"]  # the near ones slip out over the water first
		var away := Vector3(-0.4 * u * u - side * u, (1.3 + 0.35 * side) * u - 0.9 * smoothstep(3.0, 7.0, u), -0.6 * u * u - 0.2 * u)
		var sway := Vector3(sin(u * 1.3 + off.x * 2.0), 0.6 * sin(u * 1.9 + off.y * 3.0), cos(u * 1.1 + off.z * 2.0)) * minf(u * 0.4, 1.0)
		return Vector3(b["at"]) + away * (1.0 + 0.12 * off.x) + sway + off * Vector3(1.2, 0.8, 1.5) * minf(u * 0.5, 1.6)

	func _move_birds(t: float) -> void:
		for i: int in _birds.size():
			var b: Dictionary = _birds[i]
			var u: float = t - float(b["go"])
			var ph: float = b["ph"]
			var flying: bool = u > 0.0
			# On the bank it turns, stands, and dips to the ground now and then.
			var peck: float = smoothstep(0.55, 0.9, sin(t * 2.3 + ph * 3.0)) * smoothstep(-0.2, 0.4, sin(t * 0.6 + ph))
			var stand := Basis(Vector3.UP, float(b["yaw"]) + 0.5 * sin(t * 0.4 + ph)) * Basis(Vector3.RIGHT, 0.7 * peck)
			_perch.set_instance_transform(i, Transform3D(stand.scaled(Vector3.ONE * (0.0001 if flying else 1.3)), Vector3(b["at"])))
			var p: Vector3 = _bird_at(b, maxf(u, 0.0))
			var dir: Vector3 = (_bird_at(b, maxf(u, 0.0) + 0.08) - p).normalized()
			_wing.set_instance_transform(i, Transform3D(Basis.looking_at(-dir, Vector3.UP).scaled(Vector3.ONE * (1.75 if flying else 0.0001)), p))
			_wing.set_instance_custom_data(i, Color(maxf(u, 0.0) * (54.0 + 7.0 * sin(ph)), 0.0, 0.0, 0.0))

	# --- Haze ---

	func _haze() -> void:
		for i: int in 3:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(1.0, 0.86, 0.66, 0.34 - i * 0.05), "speed": 0.008, "scale": 12.0, "seed": 0.3 + i * 0.27, "near_m": 20.0, "far_m": 900.0})
			add_child(VisionKit.card(Vector2(220 + i * 160, 7 + i * 5), m, Transform3D(Basis(), Vector3(-10.0 + i * 20.0, 3.0 + i * 1.5, -80.0 - i * 75.0))))

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-1.4, 0.9, u), lerpf(1.7, 3.0, u), lerpf(1.6, 0.2, u)), Vector3(lerpf(0.4, 1.0, u), lerpf(2.3, 2.7, u), -20.0), 46.0)
		for m: ShaderMaterial in _moving:
			m.set_shader_parameter("now", t)
		if not _herd.is_empty():
			_move_herd(t)
		if _wing:
			_move_birds(t)
