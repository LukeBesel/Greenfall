extends RefCounted
## Ochre after its river and long before anybody dug: the bed has dried and cracked, and great snails
## cross it in the cool of the morning. Each leaves a wet road, and along the wet something grows.
## When the sun is high enough they draw in and wait for the evening, like so many round stones; the
## smallest has hurried along the big one's road to sleep in its shade.

const BODY := "res://art/shaders/visions/ochre_snails_body.gdshader"
const TRAIL := "res://art/shaders/visions/ochre_snails_trail.gdshader"
const BLOOM := "res://art/shaders/visions/ochre_snails_bloom.gdshader"

const BEDS: Array = [["v_wind", -12.0, true], ["ochre_snails_life", -6.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([BODY, TRAIL, BLOOM, VisionKit.GROUND, VisionKit.SKY, VisionKit.SHAFT, VisionKit.FROND,
		AssetLib.TEX_DIR % ["mud_cracked_dry_03", "mud_cracked_dry_03", "diff"], AssetLib.TEX_DIR % ["mud_cracked_dry_03", "mud_cracked_dry_03", "nor_gl"]])


# --- Sounds ----------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"ochre_snails_life": return StorySfx.wav(_life(rng))
	return null


## A broad wet foot sliding over dry ground until they stop, a soft note here and there as something
## opens, and at the end one low call and its small answer.
static func _life(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var a: float = 0.0
	var c: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.09
		c += (a - c) * 0.03
		b[i] = (a - c) * smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(11.5, 15.0, t)) * (0.13 + 0.08 * sin(TAU * t / 2.7))
	var at: float = 3.0
	while at < 18.2:
		var f: float = [523.3, 587.3, 659.3, 784.0, 880.0, 1046.5][rng.randi_range(0, 5)]
		var amp: float = rng.randf_range(0.012, 0.034)
		for i: int in int(0.9 * StorySfx.RATE):
			var s: float = float(i) / StorySfx.RATE
			b[int(at * StorySfx.RATE) + i] += (sin(TAU * f * s) + 0.25 * sin(TAU * f * 2.01 * s) * exp(-s * 9.0)) * exp(-s * 5.5) * minf(s * 90.0, 1.0) * amp
		at += rng.randf_range(0.35, 1.1)
	StorySfx._v_call(b, 13.0, 2.2, [70.0, 92.0, 84.0, 74.0], 0.1, 0.4, 0.4)
	StorySfx._v_call(b, 15.4, 0.9, [226.0, 268.0, 240.0], 0.035, 0.3, 0.3)
	return b


# --- The set ---------------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	## The roads they take, x and z, from behind us out over the plain.
	const ROADS: Array = [
		[Vector2(2.2, 6.0), Vector2(3.0, 1.5), Vector2(4.4, -3.0), Vector2(3.9, -7.2), Vector2(0.6, -9.8), Vector2(-4.0, -11.0), Vector2(-9.0, -11.8), Vector2(-14.0, -12.5)],
		[Vector2(-3.2, 7.0), Vector2(-3.9, 0.5), Vector2(-5.2, -7.0), Vector2(-8.8, -14.0), Vector2(-14.0, -20.5), Vector2(-21.0, -26.0), Vector2(-30.0, -30.0)],
		[Vector2(34.0, -2.0), Vector2(29.0, -10.0), Vector2(24.5, -18.0), Vector2(19.0, -25.5), Vector2(11.5, -31.0), Vector2(3.0, -34.0), Vector2(-6.0, -36.0)],
		[Vector2(38.0, -44.0), Vector2(26.0, -52.0), Vector2(13.0, -58.0), Vector2(0.0, -62.0), Vector2(-14.0, -65.0)],
	]
	## Which road, metres along it at first, metres a second, the second it stops, size.
	const SNAILS: Array = [[0, 14.0, 0.5, 13.0, 1.0], [0, 6.7, 0.7, 15.5, 0.32], [1, 20.0, 0.45, 14.5, 0.86], [2, 30.0, 0.5, 12.0, 1.06], [3, 21.5, 0.5, 11.0, 0.94]]
	## Asleep already, far out: x, z, size.
	const ASLEEP: Array = [[-30.0, -42.0, 0.9], [-22.0, -60.0, 1.1], [-46.0, -72.0, 1.0], [31.0, -76.0, 0.95], [49.0, -62.0, 1.1], [-9.0, -92.0, 1.05], [23.0, -104.0, 0.9], [62.0, -98.0, 1.0]]
	const TAIL := 3.3      # from a snail's middle back to the end of its foot, at size 1
	const CARRIED := 1.98  # the shell's middle above the ground, awake and asleep
	const SET_DOWN := 1.6
	const PETALS: Array[Color] = [Color(0.99, 0.92, 0.88), Color(0.96, 0.64, 0.62), Color(0.87, 0.56, 0.77), Color(1.0, 0.82, 0.52)]

	var _noise := FastNoiseLite.new()
	var _ways: Array[Curve3D] = []
	var _shell := VisionKit.Soup.new()
	var _shell_mesh: ArrayMesh
	var _shell_mat: StandardMaterial3D
	var _soft: ArrayMesh
	var _snails: Array[Dictionary] = []
	var _wet: Array[ShaderMaterial] = []
	var _bloom: ShaderMaterial
	var _sky_mat: ShaderMaterial
	var _mist: Array[ShaderMaterial] = []

	func _init() -> void:
		super()
		_rng.seed = 83
		_noise.seed = 21
		_noise.frequency = 0.02
		fog(Color(0.84, 0.82, 0.79), 0.0024, 0.1)
		env.background_color = Color(0.84, 0.82, 0.79)
		env.tonemap_exposure = 1.05
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.05
		sun.directional_shadow_max_distance = 70.0
		for pts: Array in ROADS:
			var way := Curve3D.new()
			for i: int in pts.size():
				var p := _flat(pts[i])
				var a := _flat(pts[maxi(i - 1, 0)])
				var b := _flat(pts[mini(i + 1, pts.size() - 1)])
				var along: Vector3 = (b - a).normalized()
				way.add_point(p, -along * p.distance_to(a) * 0.33, along * p.distance_to(b) * 0.33)
			_ways.append(way)

	func _flat(p: Vector2) -> Vector3:
		return Vector3(p.x, 0.0, p.y)

	func steps() -> Array[Callable]:
		return [_sky, _earth, _earth_far, _bluffs, _wind_shell, _shell_done, _soft_parts, _place, _sleepers,
			_road.bind(0), _road.bind(1), _road.bind(2), _road.bind(3), _flowers, _stones, _grass, _haze]

	# --- The dry bed ---

	## Low swells near us that run out flat, so that the plain behind meets them.
	func _land(x: float, z: float) -> float:
		var near: float = 1.0 - smoothstep(34.0, 52.0, maxf(absf(x), absf(z + 35.0)))
		return near * 0.24 * sin(x * 0.17 + 0.6) * cos(z * 0.13 + 0.3)

	func _on_road(way: Curve3D, m: float) -> Vector3:
		var p: Vector3 = way.sample_baked(clampf(m, 0.0, way.get_baked_length()), true)
		p.y = _land(p.x, p.z)
		return p

	## Which way a road runs at m metres.
	func _heading(way: Curve3D, m: float) -> Vector3:
		var f: Vector3 = _on_road(way, m + 0.8) - _on_road(way, m - 0.8)
		f.y = 0.0
		return f.normalized()

	func _off_roads(x: float, z: float) -> float:
		var best: float = 1000.0
		for way: Curve3D in _ways:
			best = minf(best, way.get_closest_point(Vector3(x, 0, z)).distance_to(Vector3(x, 0, z)))
		return best

	func _soil(m: float) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("mud_cracked_dry_03", "diff"), "nrm": AssetLib.tex("mud_cracked_dry_03", "nor_gl"), "tex_m": m,
			"tint": Color(1.0, 0.99, 1.06), "tint_b": Color(0.86, 0.82, 0.9), "steep_at": 0.2, "patch_m": 13.0})

	func _earth() -> void:
		add_child(VisionKit.node(VisionKit.ground(110.0, 74, _land, Vector2(0, -35)), _soil(3.4)))

	func _earth_far() -> void:
		var far := func(x: float, z: float) -> float:
			return -0.6 if maxf(absf(x), absf(z + 35.0)) < 54.0 else 0.0
		add_child(VisionKit.node(VisionKit.ground(1800.0, 80, far, Vector2(0, -700)), _soil(11.0)))

	## The banks of the old river, a long way off: layered, worn round, without a single straight cut.
	func _bluffs() -> void:
		var s := VisionKit.Soup.new()
		var layers: Array[Color] = [Color(0.72, 0.58, 0.49), Color(0.66, 0.49, 0.41), Color(0.78, 0.65, 0.55), Color(0.62, 0.46, 0.4), Color(0.74, 0.61, 0.52), Color(0.7, 0.58, 0.5)]
		for g: Array in [[-640.0, -760.0, 210.0, 62.0], [-330.0, -930.0, 170.0, 78.0], [-90.0, -1040.0, 120.0, 44.0], [170.0, -900.0, 150.0, 70.0], [440.0, -980.0, 210.0, 86.0], [760.0, -700.0, 200.0, 74.0]]:
			var first: int = s.v.size()
			for j: int in 7:
				var u: float = j / 6.0
				for k: int in 30:
					var a: float = TAU * k / 30.0
					var wide: float = float(g[2]) * lerpf(1.35, 0.72, pow(u, 0.7)) * (1.0 + 0.5 * _noise.get_noise_2d(cos(a) * 55.0 + float(g[0]), sin(a) * 55.0 + j * 5.0))
					var high: float = float(g[3]) * u * (1.0 + 0.25 * _noise.get_noise_2d(cos(a) * 40.0, sin(a) * 40.0 + float(g[1])))
					s.vert(Vector3(float(g[0]) + cos(a) * wide, high - 3.0, float(g[1]) + sin(a) * wide), Vector3(cos(a), 0.55, sin(a)).normalized(), layers[mini(j, 5)])
			for j: int in 6:
				for k: int in 30:
					var p: int = first + j * 30 + k
					var q: int = first + j * 30 + (k + 1) % 30
					s._quad(p, q, q + 30, p + 30)
			var top: int = s.vert(Vector3(g[0], float(g[3]) * 1.02 - 3.0, g[1]), Vector3.UP, layers[5])
			for k: int in 30:
				s._face(first + 180 + k, first + 180 + (k + 1) % 30, top, Vector3.UP)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		add_child(VisionKit.node(s.mesh(), m))

	func _sky() -> void:
		_sky_mat = VisionKit.mat(VisionKit.SKY, {"sun_power": 5.0, "sun_size": 0.04, "sun_col": Color(1.0, 0.9, 0.74), "sun2_col": Color(1.0, 0.72, 0.52), "cloud": 0.4,
			"cloud_lit": Color(1.0, 0.93, 0.86), "cloud_dark": Color(0.72, 0.74, 0.78)})
		add_child(VisionKit.dome(_sky_mat))

	# --- The snails ---

	## The shell: one tube wound three times round itself, every turn half as wide as the one before,
	## with its point standing out towards us. In metres round its own middle, the mouth low in front.
	func _wind_shell() -> void:
		const RINGS := 84
		const SEGS := 20
		var s := _shell
		var cream := Color(0.93, 0.85, 0.72)
		var rust := Color(0.64, 0.36, 0.24)
		for i: int in RINGS + 1:
			var th: float = TAU * 3.1 * i / RINGS
			var k: float = pow(2.1, -th / TAU)
			var out := Vector3(0, -cos(0.5 - th), sin(0.5 - th))
			var c: Vector3 = Vector3(1.1 * (1.0 - pow(k, 1.15)), 0, 0) + out * 1.08 * k
			var wide: float = 0.67 * k * (1.0 + 0.1 * exp(-th * 6.0))  # its lip turns out a little
			var line: float = 1.0 + 0.3 * _noise.get_noise_2d(i * 37.0, 11.0)  # a line for every season
			for j: int in SEGS:
				var t: float = TAU * j / SEGS
				var stripe: float = smoothstep(0.15, 0.75, sin(t * 3.0 + 0.7))
				var shade: float = lerpf(0.5, 1.0, smoothstep(-0.7, 0.2, cos(t)))
				var col: Color = cream.lerp(rust, stripe * 0.85) * (line * shade)
				s.vert(c + (out * cos(t) + Vector3.RIGHT * sin(t) * 1.22) * wide, (out * cos(t) * 1.22 + Vector3.RIGHT * sin(t)).normalized(), Color(col.r, col.g, col.b))
		for i: int in RINGS:
			for j: int in SEGS:
				var p: int = i * SEGS + j
				var q: int = i * SEGS + (j + 1) % SEGS
				s._quad(p, q, q + SEGS, p + SEGS)
		# The point, and the dark of the mouth.
		var last: int = RINGS * SEGS
		var tip: int = s.vert(Vector3(1.09, 0, 0), Vector3.RIGHT, cream)
		var mouth_out := Vector3(0, sin(0.5), cos(0.5))
		var mouth: int = s.vert(Vector3(0, -cos(0.5), sin(0.5)) * 1.08, mouth_out, Color(0.2, 0.14, 0.12))
		for j: int in SEGS:
			s._face(last + j, last + (j + 1) % SEGS, tip, Vector3.RIGHT)
			s._face(j, (j + 1) % SEGS, mouth, mouth_out)

	func _shell_done() -> void:
		_shell_mesh = _shell.mesh()
		_shell_mat = StandardMaterial3D.new()
		_shell_mat.vertex_color_use_as_albedo = true
		_shell_mat.vertex_color_is_srgb = true
		_shell_mat.roughness = 0.48
		_shell_mat.metallic_specular = 0.4

	## Everything that is not shell: the foot, the head, two long stalks with an eye on each, and two
	## short feelers. The snail looks along +z.
	func _soft_parts() -> void:
		var s := VisionKit.Soup.new()
		var skin := Color(0.76, 0.64, 0.58)
		var dark := Color(0.5, 0.41, 0.41)
		var R := Vector3.RIGHT
		s.loft([[Vector3(0, 0.05, -TAIL), 0.08, 0.04, 0.05], [Vector3(0, 0.12, -2.7), 0.42, 0.14, 0.12], [Vector3(0, 0.22, -1.6), 0.8, 0.3, 0.22], [Vector3(0, 0.32, -0.2), 0.95, 0.5, 0.32],
			[Vector3(0, 0.35, 1.2), 0.92, 0.55, 0.35], [Vector3(0, 0.42, 2.3), 0.72, 0.52, 0.42], [Vector3(0, 0.64, 3.1), 0.52, 0.46, 0.52], [Vector3(0, 0.88, 3.75), 0.4, 0.38, 0.52],
			[Vector3(0, 0.96, 4.2), 0.27, 0.25, 0.36], [Vector3(0, 0.9, 4.42), 0.1, 0.1, 0.14]], R, 18, Vector2.ZERO, Vector2.ZERO, 0.0, skin, true)
		s.loft([[Vector3(0, 0.5, 0.95), 0.62, 0.7], [Vector3(0, 1.1, 0.75), 0.58, 0.62], [Vector3(0, 1.7, 0.5), 0.45, 0.45]], R, 12, Vector2.ZERO, Vector2.ZERO, 0.0, skin, true)
		for i: int in s.v.size():  # darker along the back
			s.c[i] = skin.lerp(dark, smoothstep(0.2, 0.95, s.n[i].y) * 0.8)
		for sd: float in [-1.0, 1.0]:
			_feeler(s, [[Vector3(0.18 * sd, 1.0, 3.9), 0.11, 0.11], [Vector3(0.27 * sd, 1.6, 4.15), 0.07, 0.07], [Vector3(0.36 * sd, 2.2, 4.35), 0.052, 0.052], [Vector3(0.41 * sd, 2.6, 4.46), 0.05, 0.05]], 1.0, skin)
			_feeler(s, [[Vector3(0.41 * sd, 2.56, 4.45), 0.05, 0.05], [Vector3(0.415 * sd, 2.65, 4.47), 0.1, 0.1], [Vector3(0.42 * sd, 2.74, 4.5), 0.05, 0.05]], -1.0, Color(0.16, 0.12, 0.13))
			_feeler(s, [[Vector3(0.15 * sd, 0.78, 4.2), 0.07, 0.07], [Vector3(0.21 * sd, 0.66, 4.55), 0.045, 0.045], [Vector3(0.26 * sd, 0.5, 4.8), 0.035, 0.035]], 0.45, skin)
		_soft = s.mesh()

	## A stalk that sways more the further out it is; `sway` below 0 rides on the end of one.
	func _feeler(s: VisionKit.Soup, rings: Array, sway: float, col: Color) -> void:
		var from: int = s.v.size()
		var foot: Vector3 = rings[0][0]
		s.loft(rings, Vector3.RIGHT, 8, Vector2(1.0, 3.95), Vector2.ZERO, 0.0, col, true)
		var long: float = foot.distance_to(rings[-1][0])
		for i: int in range(from, s.v.size()):
			var u: float = 1.0 if sway < 0.0 else clampf(s.v[i].distance_to(foot) / long, 0.05, 1.0) * sway
			s.uv[i] = Vector2(u, 0.0)

	func _place() -> void:
		for i: int in SNAILS.size():
			var d: Array = SNAILS[i]
			var m := VisionKit.mat(BODY, {"phase": i * 1.9})
			var body := VisionKit.node(_soft, m, Vector3.ZERO, true)
			var shell := VisionKit.node(_shell_mesh, _shell_mat, Vector3.ZERO, true)
			body.extra_cull_margin = 1.0
			add_child(body)
			add_child(shell)
			_snails.append({"way": _ways[d[0]], "from": float(d[1]), "v": float(d[2]), "stop": float(d[3]), "size": float(d[4]), "body": body, "shell": shell, "mat": m})

	func _sleepers() -> void:
		var xfs: Array[Transform3D] = []
		for p: Array in ASLEEP:
			var b := Basis(Vector3.UP, r(0, TAU)) * Basis(Vector3.BACK, 0.22)
			xfs.append(Transform3D(b.scaled(Vector3.ONE * float(p[2])), Vector3(p[0], _land(p[0], p[1]) + SET_DOWN * float(p[2]), p[1])))
		add_child(VisionKit.many(_shell_mesh, _shell_mat, xfs, PackedColorArray(), true))

	## How far a snail has come along its road by second t: at one pace, then slowly to a stop.
	func _gone(i: int, t: float) -> float:
		var d: Array = SNAILS[i]
		var stop: float = d[3]
		var u: float = minf(t, stop)
		var late: float = maxf(u - (stop - 2.0), 0.0)
		return float(d[1]) + float(d[2]) * (u - late * late * 0.25)

	# --- Their roads ---

	## The snail that lays road i.
	func _layer(i: int) -> int:
		return [0, 2, 3, 4][i]

	func _road(i: int) -> void:
		var way: Curve3D = _ways[i]
		var size: float = SNAILS[_layer(i)][4]
		var long: float = minf(_gone(_layer(i), 20.0) + 0.5, way.get_baked_length())
		var n: int = int(long * 2.5)
		var s := VisionKit.Soup.new()
		for j: int in n + 1:
			var m: float = long * j / n
			var p: Vector3 = _on_road(way, m)
			var side: Vector3 = _heading(way, m).cross(Vector3.UP).normalized()
			for k: int in 5:
				var e: float = k * 0.5 - 1.0
				var q: Vector3 = p + side * e * 1.05 * size
				q.y = _land(q.x, q.z) + 0.03
				s.vert(q, Vector3.UP, Color.WHITE, Vector2(e, m))
				if j > 0 and k > 0:
					var at: int = j * 5 + k
					s._quad(at - 6, at - 5, at, at - 1)
		var mat := VisionKit.mat(TRAIL, {"head": 0.0, "dries": Vector2(22.0, -0.24 * 17.0 / long)})
		_wet.append(mat)
		add_child(VisionKit.node(s.mesh(), mat))

	## One flower, 55 cm: a stem, two leaves, six petals and a heart. The shader opens it.
	func _flower() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		const HIGH := 0.55
		for k: int in 3:
			var a: float = TAU * k / 3.0
			var d := Vector3(cos(a), 0, sin(a))
			s.vert(d * 0.014 - Vector3(0, 0.04, 0), d, Color.WHITE, Vector2(0, 0))
			s.vert(d * 0.009 + Vector3(0, HIGH, 0), d, Color.WHITE, Vector2(0, 1))
		for k: int in 3:
			var p: int = k * 2
			var q: int = ((k + 1) % 3) * 2
			s._quad(p, q, q + 1, p + 1)
		for k: int in 2:
			var a: float = 0.7 + PI * k
			var d := Vector3(cos(a), 0, sin(a))
			var w := Vector3(-d.z, 0, d.x) * 0.035
			var foot := Vector3(0, 0.06 + 0.1 * k, 0)
			var nn: Vector3 = (Vector3.UP - d * 0.4).normalized()
			var l0: int = s.vert(foot, nn, Color.WHITE, Vector2(0, 0.2))
			var l1: int = s.vert(foot + d * 0.12 + Vector3(0, 0.1, 0) - w, nn, Color.WHITE, Vector2(0, 0.7))
			var l2: int = s.vert(foot + d * 0.12 + Vector3(0, 0.1, 0) + w, nn, Color.WHITE, Vector2(0, 0.7))
			var l3: int = s.vert(foot + d * 0.26 + Vector3(0, 0.13, 0), nn, Color.WHITE, Vector2(0, 1))
			s._face(l0, l1, l2, nn)
			s._face(l1, l3, l2, nn)
		var head := Vector3(0, HIGH, 0)
		for k: int in 6:
			var a: float = TAU * k / 6.0
			var d := Vector3(cos(a), 0, sin(a))
			var w := Vector3(-d.z, 0, d.x)
			var to := Vector2(d.x, d.z)
			var p0: int = s.vert(head - w * 0.02, Vector3.UP, Color.WHITE, Vector2(1, 0), to)
			var p1: int = s.vert(head + w * 0.02, Vector3.UP, Color.WHITE, Vector2(1, 0), to)
			var p2: int = s.vert(head - w * 0.075, Vector3.UP, Color.WHITE, Vector2(1, 0.62), to)
			var p3: int = s.vert(head + w * 0.075, Vector3.UP, Color.WHITE, Vector2(1, 0.62), to)
			var p4: int = s.vert(head, Vector3.UP, Color.WHITE, Vector2(1, 1), to)
			s.tri(p0, p1, p2)
			s.tri(p1, p3, p2)
			s.tri(p2, p3, p4)
		var crown: int = s.vert(head + Vector3(0, 0.05, 0), Vector3.UP, Color.WHITE, Vector2(2, 0))
		for k: int in 5:
			var a: float = TAU * k / 5.0
			s.vert(head + Vector3(cos(a) * 0.045, 0.012, sin(a) * 0.045), Vector3(cos(a), 0.6, sin(a)).normalized(), Color.WHITE, Vector2(2, 0))
		for k: int in 5:
			s._face(crown, crown + 1 + k, crown + 1 + (k + 1) % 5, Vector3.UP)
		return s.mesh()

	## The second a flower m metres along the road of a snail opens. It needs 2.6 s to come up before that.
	func _opens(who: int, m: float, dice: float) -> float:
		var d: Array = SNAILS[who]
		var passed: float = (m + TAIL * float(d[4]) - float(d[1])) / float(d[2])
		return maxf(2.8 + 6.5 * m / float(d[1]) + dice * 2.6, passed + 3.2 + dice * 1.6)

	## They open from our end of a road towards the snail, and none before it has passed. The middle is
	## left free: the small one still has to come through.
	func _flowers() -> void:
		var xfs: Array[Transform3D] = []
		var when := PackedColorArray()
		for g: Array in [[0, 560], [1, 420], [2, 170], [3, 90]]:
			var who: int = _layer(g[0])
			var way: Curve3D = _ways[g[0]]
			var size: float = SNAILS[who][4]
			var end: float = _gone(who, 20.0) - TAIL * size
			for i: int in int(g[1]):
				var m: float = r(0.4, end)
				var dice: float = _rng.randf()
				var opens: float = _opens(who, m, dice)
				if opens > 19.5:
					continue
				var side: Vector3 = _heading(way, m).cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
				var p: Vector3 = _on_road(way, m) + side * lerpf(0.44, 1.2, pow(_rng.randf(), 0.8)) * size
				p.y = _land(p.x, p.z)
				var lean := Basis(Vector3(r(-1, 1), 0, r(-1, 1)).normalized(), r(0.0, 0.22))
				xfs.append(Transform3D((lean * Basis(Vector3.UP, r(0, TAU))).scaled(Vector3.ONE * r(0.5, 1.0)), p))
				when.append(Color(opens, dice, 0.0, 0.0))
		_bloom = VisionKit.mat(BLOOM)
		var mi := VisionKit.many(_flower(), _bloom, xfs, when)
		for i: int in xfs.size():
			mi.multimesh.set_instance_color(i, PETALS[mini(int(_rng.randf() * _rng.randf() * 6.0), 3)])
		mi.extra_cull_margin = 1.0
		add_child(mi)

	# --- What lies about ---

	func _stones() -> void:
		var s := VisionKit.Soup.new()
		s.loft([[Vector3(0, -0.1, -1.0), 0.25, 0.2], [Vector3(0.05, 0.0, -0.7), 0.72, 0.5], [Vector3(-0.08, 0.06, -0.1), 0.95, 0.72], [Vector3(0.1, 0.0, 0.5), 0.75, 0.5], [Vector3(0, -0.1, 0.95), 0.25, 0.2]],
			Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0)
		var xfs: Array[Transform3D] = []
		for i: int in 130:
			var z: float = r(-60, 1) if i % 2 == 0 else r(-18, 1)
			var x: float = r(-1, 1) * (8.0 + absf(z) * 0.8)
			var big: float = r(0.04, 0.16) if i % 8 != 0 else r(0.2, 0.42)
			if _off_roads(x, z) < 1.6:
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.15, 0.75, 1.0) * big), Vector3(x, _land(x, z) + big * 0.1, z)))
		var m := _soil(1.3)
		m.set_shader_parameter("tint", Color(0.7, 0.62, 0.6))
		m.set_shader_parameter("tint_b", Color(0.58, 0.5, 0.5))
		add_child(VisionKit.many(s.mesh(), m, xfs, PackedColorArray(), true))

	## What is left of the river's grass: dry tufts, away from the wet.
	func _grass() -> void:
		var s := VisionKit.Soup.new()
		for i: int in 22:
			var a: float = i * 2.4
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * 0.01
			var h: float = r(0.25, 0.55)
			var foot: Vector3 = out * r(0.0, 0.09)
			var mid: Vector3 = foot + out * h * 0.2 + Vector3(0, h * 0.65, 0)
			var ph: float = _rng.randf()
			var nn: Vector3 = (Vector3.UP + out * 0.6).normalized()
			var p0: int = s.vert(foot - side, nn, Color(0, 0.4, ph, 1))
			var p1: int = s.vert(foot + side, nn, Color(0, 0.4, ph, 1))
			var p2: int = s.vert(mid - side * 0.8, nn, Color(0.35, 0.8, ph, 1))
			var p3: int = s.vert(mid + side * 0.8, nn, Color(0.35, 0.8, ph, 1))
			var p4: int = s.vert(foot + out * h * 0.55 + Vector3(0, h, 0), nn, Color(1, 1, ph, 1))
			s.tri(p0, p1, p2)
			s.tri(p1, p3, p2)
			s.tri(p2, p3, p4)
		var xfs: Array[Transform3D] = []
		for i: int in 420:
			var z: float = r(-55, 1) if i % 2 == 0 else r(-20, 1)
			var x: float = r(-1, 1) * (8.0 + absf(z) * 0.8)
			if _noise.get_noise_2d(x * 9.0, z * 9.0) < 0.05 or _off_roads(x, z) < 1.7:
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.4, 1.1)), Vector3(x, _land(x, z) - 0.02, z)))
		add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.5, 0.42, 0.3), "leaf_b": Color(0.66, 0.57, 0.42), "sway": 0.06, "sway_hz": 0.25, "glow": 0.4, "shine": 0.1}), xfs))

	## The cool of the night, lying low until the sun has it.
	func _haze() -> void:
		for i: int in 3:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(0.9, 0.93, 0.96, 0.0), "speed": 0.008, "scale": 12.0, "seed": 0.2 + i * 0.31, "near_m": 18.0, "far_m": 900.0})
			_mist.append(m)
			add_child(VisionKit.card(Vector2(150 + i * 130, 5 + i * 4), m, Transform3D(Basis(), Vector3(-8.0 + i * 14.0, 1.6 + i * 1.4, -44.0 - i * 60.0))))

	# --- Second by second ---

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-0.2, -0.8, u), lerpf(2.6, 1.55, u), lerpf(5.2, 1.6, u)), Vector3(lerpf(1.3, -1.1, u), lerpf(0.8, 1.3, u), lerpf(-8.0, -10.4, u)), 47.0)
		var day: float = smoothstep(1.0, 16.0, t)
		var from := Vector3(-0.94, lerpf(0.15, 0.4, day), -0.42)
		light_from(from, Color(1.0, 0.8, 0.62).lerp(Color(1.0, 0.92, 0.8), day), lerpf(1.1, 2.4, day))
		ambient(Color(0.6, 0.7, 0.84).lerp(Color(0.74, 0.78, 0.84), day), lerpf(0.75, 0.85, day))
		if _sky_mat:
			_sky_mat.set_shader_parameter("sun_dir", from)
			_sky_mat.set_shader_parameter("sun2_dir", from + Vector3(0.1, -0.06, -0.2))
			_sky_mat.set_shader_parameter("sky_top", Color(0.3, 0.44, 0.6).lerp(Color(0.34, 0.55, 0.72), day))
			_sky_mat.set_shader_parameter("sky_mid", Color(0.66, 0.73, 0.78).lerp(Color(0.74, 0.82, 0.84), day))
			_sky_mat.set_shader_parameter("sky_low", Color(0.95, 0.8, 0.74).lerp(Color(0.94, 0.88, 0.8), day))
		for i: int in _mist.size():
			_mist[i].set_shader_parameter("color", Color(0.9, 0.93, 0.96, (0.5 - i * 0.08) * (1.0 - smoothstep(4.0, 17.0, t))))
		for i: int in _snails.size():
			_move(i, t)
		for i: int in _wet.size():
			_wet[i].set_shader_parameter("now", t)
			_wet[i].set_shader_parameter("head", _gone(_layer(i), t) - 0.4)
		if _bloom:
			_bloom.set_shader_parameter("now", t)

	func _move(i: int, t: float) -> void:
		var h: Dictionary = _snails[i]
		var size: float = h["size"]
		var m: float = _gone(i, t)
		var f: Vector3 = _heading(h["way"], m)
		var at: Vector3 = _on_road(h["way"], m)
		var pull: float = smoothstep(0.4, 3.0, t - float(h["stop"]))
		var turned := Basis(Vector3.UP.cross(f), Vector3.UP, f)
		(h["body"] as MeshInstance3D).transform = Transform3D(turned.scaled(Vector3.ONE * size), at)
		var mat: ShaderMaterial = h["mat"]
		mat.set_shader_parameter("now", t)
		mat.set_shader_parameter("pull", pull)
		# The shell rides on it, rocking a little, and is set down at the end.
		var rock: float = 0.03 * sin(t * 1.1 + i * 2.0) * (1.0 - pull)
		var b: Basis = turned * Basis(Vector3.BACK, 0.22 + rock) * Basis(Vector3.RIGHT, rock * 0.6)
		(h["shell"] as MeshInstance3D).transform = Transform3D(b.scaled(Vector3.ONE * size), at + Vector3.UP * lerpf(CARRIED, SET_DOWN, smoothstep(0.35, 1.0, pull)) * size)
