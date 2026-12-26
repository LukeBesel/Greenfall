extends RefCounted
## "The small turtles": the sandbar where the Ore Barge lies on Tidewell, long before anybody came.
## One night the sand stirs and the small ones climb out. A cloud covers the moon, and the last of them
## sets out the wrong way, up the beach. Then the cloud moves on, it turns to the light, and a wave
## comes to fetch it. Far out an old one has come back to look.

const SKY := "res://art/shaders/visions/tidewell_turtles_sky.gdshader"
const SAND := "res://art/shaders/visions/tidewell_turtles_sand.gdshader"
const SEA := "res://art/shaders/visions/tidewell_turtles_sea.gdshader"
const LIFE := "res://art/shaders/visions/tidewell_turtles_life.gdshader"
const TRACKS := "res://art/shaders/visions/tidewell_turtles_tracks.gdshader"
const GLOW := "res://art/shaders/visions/tidewell_turtles_glow.gdshader"

const BEDS: Array = [["tidewell_turtles_waves", -7.0, false], ["tidewell_turtles_walk", -8.0, false], ["v_wind", -20.0, true]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([SKY, SAND, SEA, LIFE, TRACKS, GLOW, VisionKit.FROND])


# --- Sound ------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"tidewell_turtles_waves": return StorySfx.wav(_waves(rng))
		"tidewell_turtles_walk": return StorySfx.wav(_walk(rng))
	return null


## The waves of the picture: each falls over, runs up the sand and slides back with a fine hiss.
static func _waves(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var lo: float = 0.0
	var mid: float = 0.0
	var hi: float = 0.0
	var fall: float = 0.0
	var run: float = 0.0
	var back: float = 0.0
	for i: int in b.size():
		if i % 64 == 0:
			var t: float = float(i) / StorySfx.RATE
			fall = 0.0
			run = 0.0
			back = 0.0
			for k: int in 5:
				var u: float = t - 5.0 * k + 0.9  # 0 as this crest begins to lean over
				if u < 0.0 or u > 6.4:
					continue
				var big: float = Set.REACH[mini(k + 1, 4)] / 0.16
				fall += smoothstep(0.0, 1.7, u) * (1.0 - smoothstep(1.7, 3.2, u)) * (0.5 + 0.5 * big)
				run += smoothstep(1.3, 2.6, u) * (1.0 - smoothstep(2.8, 4.4, u)) * (0.45 + 0.55 * big)
				back += smoothstep(3.0, 3.9, u) * (1.0 - smoothstep(4.4, 6.4, u))
		var n: float = rng.randf_range(-1.0, 1.0)
		lo += (n - lo) * 0.035
		mid += (n - mid) * 0.16
		hi += (n - hi) * 0.55
		b[i] = lo * (0.18 + 0.95 * fall) + (mid - lo) * (0.03 + 0.2 * fall + 0.3 * run) + (n - hi) * (0.06 * run + 0.045 * back)
	return b


## Small flippers on sand, one soft note for each of them that reaches the water, and the slow
## breath of the old one far out.
static func _walk(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var rate: float = StorySfx.RATE
	var brood: Array[Dictionary] = Set.brood()
	for d: Dictionary in brood:
		var t: float = float(d["start"]) + rng.randf_range(0.0, 0.2)
		var to: float = float(d["wet"])
		while t < to:
			if not (d["last"] and t > 8.0 and t < 10.2):  # it stands still and looks
				_scratch(b, rng, t, 0.05 if d["last"] else 0.02)
			t += rng.randf_range(0.2, 0.34)
	const TUNE: Array[float] = [293.7, 329.6, 392.0, 440.0, 493.9, 587.3, 659.3, 784.0]
	var last_at: float = -1.0
	for i: int in brood.size():
		var at: float = float(brood[i]["wet"])
		if brood[i]["last"]:
			for f: float in [196.0, 293.7, 392.0, 587.3]:  # the wave takes the last one
				_note(b, at + 0.1, f, 0.05)
		elif absf(at - last_at) > 0.22 and at < 19.0:
			_note(b, at, TUNE[(i * 5) % TUNE.size()], 0.026)
			last_at = at
	var a: float = 0.0
	var from: int = int(14.4 * rate)
	for i: int in int(1.5 * rate):
		var s: float = i / rate
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.2
		b[from + i] += a * (smoothstep(0.0, 0.12, s) * exp(-s * 5.0) + 0.35 * smoothstep(0.55, 0.9, s) * (1.0 - smoothstep(1.0, 1.5, s))) * 0.16
	return b


static func _scratch(b: PackedFloat32Array, rng: RandomNumberGenerator, at: float, amp: float) -> void:
	var from: int = int(at * StorySfx.RATE)
	var n: int = int(rng.randf_range(0.03, 0.07) * StorySfx.RATE)
	var a: float = 0.0
	for i: int in mini(n, b.size() - from):
		var x: float = rng.randf_range(-1.0, 1.0)
		a += (x - a) * 0.3
		b[from + i] += (x - a) * sin(PI * float(i) / n) * amp


static func _note(b: PackedFloat32Array, at: float, f: float, amp: float) -> void:
	var from: int = int(at * StorySfx.RATE)
	for i: int in mini(int(1.9 * StorySfx.RATE), b.size() - from):
		var s: float = float(i) / StorySfx.RATE
		b[from + i] += (sin(TAU * f * s) + 0.3 * sin(TAU * f * 2.0 * s) * exp(-s * 2.0)) * smoothstep(0.0, 0.09, s) * exp(-s * 1.7) * (1.0 - smoothstep(1.5, 1.9, s)) * amp


# --- The set ----------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const NEST := Vector2(0.12, 0.2)
	const MOON := Vector3(0.12, 0.155, -1.0)
	const REACH: Array[float] = [0.075, 0.09, 0.07, 0.095, 0.16]  # how high each wave runs up, metres
	const SMALL: int = 62           # the last of them is the one that goes the wrong way
	const SHELL: float = 0.082      # its shell in metres
	const STRIDE: float = 0.15      # metres for one round of the flippers
	const SWIM: float = 0.55        # metres a second in the water
	const WAY_DT: float = 0.05
	const BANK := Vector3(-12.5, -0.5, -23.0)

	var _brood: Array[Dictionary] = []
	var _young: MultiMesh
	var _glow: MultiMesh
	var _old: MultiMesh
	var _timed: Array[ShaderMaterial] = []   # those that know the time
	var _lit: Array[ShaderMaterial] = []     # those that know the moonlight
	var _leaf: ShaderMaterial
	var _bleached: StandardMaterial3D

	func _init() -> void:
		super()
		_rng.seed = 91
		cam.near = 0.05
		_brood = brood()
		light_from(MOON, Color(0.82, 0.9, 1.0), 2.4)
		sun.directional_shadow_max_distance = 14.0
		sun.shadow_bias = 0.015
		sun.shadow_normal_bias = 0.4
		ambient(Color(0.33, 0.43, 0.6), 0.6)
		fog(Color(0.16, 0.24, 0.33), 0.0035)
		env.background_color = Color(0.1, 0.15, 0.22)
		env.adjustment_contrast = 1.06
		env.tonemap_exposure = 1.3
		env.glow_intensity = 0.6

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _sand, _sea, _isles, _bank, _palms, _grass, _wood, _shells, _hatch, _old_one, _lights]
		for i: int in 4:
			out.append(_tracks.bind(i))
		return out

	# --- Where everything is at a moment. The shaders have the same beach and the same waves. ---

	static func shore(x: float, z: float) -> float:
		return 0.085 * (z + 2.8) + 0.018 * sin(x * 0.9 + 0.6) + 0.01 * sin(x * 2.3 + z * 0.8)

	static func lay(x: float, z: float) -> float:
		var q: float = Vector2(x - NEST.x, (z - NEST.y) * 1.25).length() / 0.2
		return shore(x, z) - 0.045 * exp(-q * q * 1.4) + 0.016 * exp(-(q - 1.35) * (q - 1.35) * 9.0)

	static func _beat(x: float, t: float) -> float:
		return (t - 0.9) / 5.0 + 0.03 * sin(x * 0.5) + 0.018 * sin(x * 1.3 + 1.0)

	static func swash(x: float, t: float) -> float:
		var q: float = _beat(x, t)
		var k: float = floorf(q)
		q -= k
		return REACH[clampi(int(k) + 1, 0, 4)] * smoothstep(0.0, 0.3, q) * (1.0 - smoothstep(0.34, 1.0, q)) - 0.02

	## The water's height at a place, as the sea's shader has it.
	static func level(x: float, z: float, t: float) -> float:
		var q: float = _beat(x, t) + 0.9
		var u: float = q - floorf(q)
		var o: float = z - (lerpf(-15.0, -2.9, u) + 0.35 * sin(x * 0.45 + floorf(q)))
		var w: float = 0.42 if o > 0.0 else 1.1
		var high: float = 0.15 * smoothstep(0.12, 0.6, u) * (1.0 - smoothstep(0.84, 1.0, u))
		var far: float = (1.0 - smoothstep(-14.0, -7.0, z)) * (1.0 - smoothstep(60.0, 200.0, -z))
		return swash(x, t) * smoothstep(-9.0, -4.0, z) + high * exp(-o * o / (w * w)) \
			+ 0.035 * far * (sin(z * 0.9 - t * 1.1 + 0.8 * sin(x * 0.2)) + 0.6 * sin(x * 0.5 + z * 0.37 - t * 0.7))

	## How much of the moon the cloud leaves, 0..1.
	static func moonlight(t: float) -> float:
		var az: float = (t - 4.5) * 0.036
		return 1.0 - 0.82 * smoothstep(0.24, 0.62, exp(-az * az / 0.03))

	## All the small ones: when each comes out, which way it goes, and when the water has it. The last
	## one's way is a table, because it changes its mind.
	static func brood() -> Array[Dictionary]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 407
		var out: Array[Dictionary] = []
		for i: int in SMALL - 1:
			var a: float = rng.randf() * TAU
			var q: float = sqrt(rng.randf()) * 0.15
			var d: Dictionary = {"last": false, "start": 0.7 + 6.9 * float(i) / SMALL + rng.randf_range(-0.2, 0.2), "from": NEST + Vector2(cos(a), sin(a) * 0.8) * q,
				"fan": clampf(rng.randfn(0.0, 0.3), -0.62, 0.62) + cos(a) * 0.12, "speed": rng.randf_range(0.33, 0.45), "own": rng.randf() * TAU, "size": rng.randf_range(0.92, 1.08), "wet": 99.0}
			_find_water(d)
			out.append(d)
		var way := PackedVector4Array()  # x, z, which way it faces, metres walked
		var p := Vector2(0.17, 0.3)
		var walked: float = 0.0
		for i: int in int(20.0 / WAY_DT) + 1:
			var t: float = i * WAY_DT
			var turn: float = 0.16 + 0.22 * sin(t * 1.3) * (1.0 - smoothstep(7.0, 8.0, t)) + (PI - 0.1) * smoothstep(9.5, 11.3, t) + 0.1 * sin(t * 1.7) * smoothstep(11.3, 12.5, t)
			way.append(Vector4(p.x, p.y, turn, walked))
			var v: float = 0.17 * smoothstep(3.0, 3.6, t) * (1.0 - smoothstep(7.5, 8.1, t)) + 0.05 * smoothstep(9.5, 10.0, t) * (1.0 - smoothstep(10.9, 11.3, t)) + 0.43 * smoothstep(10.9, 11.6, t)
			p += Vector2(sin(turn), cos(turn)) * v * WAY_DT
			walked += v * WAY_DT
		var last: Dictionary = {"last": true, "start": 3.0, "way": way, "own": 0.0, "size": 1.12, "wet": 99.0}
		_find_water(last)
		out.append(last)
		return out

	static func _find_water(d: Dictionary) -> void:
		var t: float = float(d["start"]) + 1.7
		var st: float = 0.24
		while t < 20.0:
			var s: Vector4 = at(d, t)
			if s.y < -0.6 and level(s.x, s.y, t) - shore(s.x, s.y) > 0.012:
				if st < 0.1:
					d["wet"] = t
					return
				t -= st  # once more over the last bit, in small steps
				st = 0.03
			t += st

	## Where one is at t: x, z, which way it faces, how far it has walked.
	static func at(d: Dictionary, t: float) -> Vector4:
		var wet: float = float(d["wet"])
		var dry_t: float = minf(t, wet)
		var out: Vector4
		if d["last"]:
			var way: PackedVector4Array = d["way"]
			var x: float = clampf(dry_t / WAY_DT, 0.0, way.size() - 1.001)
			out = way[int(x)].lerp(way[int(x) + 1], x - floorf(x))
		else:
			var u: float = maxf(dry_t - float(d["start"]), 0.0)
			var own: float = d["own"]
			var far: float = float(d["speed"]) * (u - 0.35 * (sin(1.7 * u + own) - sin(own)) / 1.7)
			var yaw: float = PI - float(d["fan"])
			var ahead := Vector2(sin(yaw), cos(yaw))
			var side: float = 0.045 * sin(far * 3.4 + own) * smoothstep(0.0, 0.3, far)
			var p: Vector2 = (d["from"] as Vector2) + ahead * far + Vector2(ahead.y, -ahead.x) * side
			out = Vector4(p.x, p.y, yaw + 0.15 * cos(far * 3.4 + own) * smoothstep(0.0, 0.3, far), far)
		if t > wet:
			var swum: float = SWIM * (t - wet)
			out += Vector4(sin(out.z) * swum, cos(out.z) * swum, 0.0, swum)
		return out

	# --- Sky, sand and sea ---

	func _known(m: ShaderMaterial, timed: bool, lit: bool) -> ShaderMaterial:
		if timed:
			_timed.append(m)
		if lit:
			_lit.append(m)
		return m

	func _sky() -> void:
		add_child(VisionKit.dome(_known(VisionKit.mat(SKY, {"moon_dir": MOON}), true, true)))

	## A flat net; the shader lifts it. It spreads by `fan` for every metre away from the beach.
	func _net(xs: PackedFloat32Array, zs: PackedFloat32Array, fan: float) -> ArrayMesh:
		var v := PackedVector3Array()
		var nr := PackedVector3Array()
		var idx := PackedInt32Array()
		var w: int = xs.size()
		v.resize(w * zs.size())
		nr.resize(v.size())
		nr.fill(Vector3.UP)
		var i: int = 0
		for z: float in zs:
			var s: float = 1.0 + fan * maxf(-z, 0.0)
			for x: float in xs:
				v[i] = Vector3(x * s, 0.0, z)
				i += 1
		idx.resize((w - 1) * (zs.size() - 1) * 6)
		var k: int = 0
		for row: int in zs.size() - 1:
			for p: int in range(row * w, row * w + w - 1):  # rows run away from the eye, so this way round is up
				idx[k] = p
				idx[k + 1] = p + w
				idx[k + 2] = p + 1
				idx[k + 3] = p + 1
				idx[k + 4] = p + w
				idx[k + 5] = p + w + 1
				k += 6
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nr
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

	## From a to b in steps that start at `first` and grow.
	func _marks(a: float, b: float, first: float, grow: float) -> PackedFloat32Array:
		var out := PackedFloat32Array([a])
		var st: float = first
		while absf(out[-1] - a) < absf(b - a):
			out.append(out[-1] + signf(b - a) * st)
			st *= grow
		return out

	func _sand() -> void:
		var xs: PackedFloat32Array = _marks(0.0, 15.0, 0.07, 1.05)
		var left := PackedFloat32Array()
		for i: int in range(xs.size() - 1, 0, -1):
			left.append(-xs[i])
		left.append_array(xs)
		var zs := PackedFloat32Array([5.0, 4.0, 3.2])
		zs.append_array(_marks(2.6, -8.0, 0.06, 1.012))
		var mi := VisionKit.node(_net(left, zs, 0.0), _known(VisionKit.mat(SAND, {"moon_dir": MOON, "reach": PackedFloat32Array(REACH)}), true, true))
		mi.extra_cull_margin = 2.0
		add_child(mi)

	func _sea() -> void:
		var xs := PackedFloat32Array()
		for i: int in 57:
			xs.append(lerpf(-6.5, 6.5, i / 56.0))
		var zs: PackedFloat32Array = _marks(-0.6, -16.0, 0.06, 1.012)
		zs.append_array(_marks(-17.0, -1400.0, 0.8, 1.13))
		var mi := VisionKit.node(_net(xs, zs, 0.19), _known(VisionKit.mat(SEA, {"moon_dir": MOON, "reach": PackedFloat32Array(REACH)}), true, true))
		mi.extra_cull_margin = 2.0
		add_child(mi)

	## Low islands on the horizon, with the night in front of them.
	func _isles() -> void:
		var s := VisionKit.Soup.new()
		for i: Array in [[-250.0, 420.0, 170.0, 17.0, 0.4], [-420.0, 800.0, 260.0, 34.0, 2.2], [330.0, 760.0, 210.0, 25.0, 4.1], [150.0, 950.0, 90.0, 9.0, 5.6]]:
			var n: int = 26
			var first: int = s.v.size()
			for k: int in n + 1:
				var u: float = float(k) / n
				var h: float = float(i[3]) * pow(sin(PI * u), 0.8) * (0.72 + 0.28 * sin(u * 9.0 + float(i[4])) + 0.1 * sin(u * 31.0 + float(i[4])))
				var x: float = float(i[0]) + (u - 0.5) * float(i[2])
				s.vert(Vector3(x, -1.0, -float(i[1])), Vector3.BACK, Color.WHITE)
				s.vert(Vector3(x, maxf(h, 0.0), -float(i[1])), Vector3.BACK, Color.WHITE)
				if k > 0:
					s._quad(first + k * 2 - 2, first + k * 2, first + k * 2 + 1, first + k * 2 - 1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.albedo_color = Color(0.11, 0.17, 0.25)
		add_child(VisionKit.node(s.mesh(), m))

	# --- The end of the sandbar, with palms ---

	func _bank() -> void:
		var sp := SphereMesh.new()
		sp.radius = 1.0
		sp.height = 2.0
		sp.radial_segments = 40
		sp.rings = 12
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.42, 0.36)
		m.roughness = 1.0
		for k: Array in [[Vector3.ZERO, Vector3(9.5, 1.35, 3.4)], [Vector3(-7.0, 0.0, 3.0), Vector3(8.0, 1.6, 4.5)]]:
			var mi := VisionKit.node(sp, m, BANK + (k[0] as Vector3))
			mi.scale = k[1]
			add_child(mi)

	func _palms() -> void:
		_leaf = VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.16, 0.24, 0.17), "leaf_b": Color(0.27, 0.32, 0.2), "stem": Color(0.26, 0.23, 0.2), "sway": 0.14, "sway_hz": 0.08, "glow": 0.5, "shine": 0.25})
		var crowns: Array[Transform3D] = []
		var trunks: Array[Transform3D] = []
		for p: Array in [[2.6, 0.4, 6.0, 0.3], [0.4, -0.6, 7.4, -0.12], [-1.7, 0.5, 5.2, 0.24], [-4.4, 0.0, 7.0, 0.1], [-6.5, 1.8, 6.1, -0.2], [-9.0, 2.6, 7.9, 0.16]]:
			var lean := Vector3(float(p[3]), 1.0, r(-0.1, 0.1)).normalized()
			var b := Basis(Quaternion(Vector3.UP, lean))
			var foot := BANK + Vector3(float(p[0]), 1.0, float(p[1]))
			var h: float = p[2]
			trunks.append(Transform3D(b * Basis.from_scale(Vector3(0.13, h, 0.13)), foot))
			crowns.append(Transform3D(b * Basis(Vector3.UP, r(0, TAU)) * Basis.from_scale(Vector3.ONE * r(0.85, 1.1)), foot + lean * (h - 0.05)))
		add_child(VisionKit.many(VisionKit.fern_crown(12, 2.9, 6, 12, 1.15), _leaf, crowns))
		add_child(VisionKit.many(VisionKit.fern_trunk(), _leaf, trunks))

	# --- Close by ---

	## A tuft of beach grass: thin blades that bend over.
	func _tuft(seed_v: int) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		for k: int in 34:
			var a: float = rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a))
			var sd := Vector3(-o.z, 0, o.x)
			var h: float = rng.randf_range(0.24, 0.52)
			var bend: float = rng.randf_range(0.1, 0.45)
			var foot: Vector3 = o * rng.randf_range(0.0, 0.06)
			var own: float = rng.randf()
			var prev: int = -1
			for i: int in 6:
				var u: float = i / 5.0
				var p: Vector3 = foot + (Vector3.UP * (u - 0.45 * bend * u * u * u) + o * bend * u * u) * h
				var w: float = 0.0042 * (1.0 - u * u) + 0.0004
				var nn: Vector3 = (o + Vector3.UP * 0.4).normalized()
				var c := Color(u * u * 0.4, lerpf(0.5, 1.0, u), own, 1.0)
				var q: int = s.vert(p - sd * w, nn, c)
				s.vert(p + sd * w, nn, c)
				if prev >= 0:
					s.tri(prev, prev + 1, q + 1)
					s.tri(prev, q + 1, q)
				prev = q
		return s.mesh()

	func _grass() -> void:
		var xfs: Array[Transform3D] = []
		for p: Array in [[-1.18, 0.42, 1.0], [-1.42, 0.1, 1.25], [-1.75, 0.35, 1.1], [-2.0, -0.25, 1.3], [-1.05, 0.72, 0.7], [1.75, -0.15, 1.05], [2.1, 0.1, 1.35], [2.5, -0.5, 1.2], [-2.7, -0.4, 1.4], [3.1, -0.3, 1.5]]:
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * float(p[2])), Vector3(p[0], lay(p[0], p[1]) - 0.01, p[1])))
		var m := VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.34, 0.4, 0.27), "leaf_b": Color(0.5, 0.5, 0.33), "stem": Color(0.4, 0.36, 0.25), "sway": 0.12, "sway_hz": 0.16, "glow": 0.8, "shine": 0.3})
		add_child(VisionKit.many(_tuft(5), m, xfs, PackedColorArray(), true))

	## A branch the sea has bleached, at the foot of the grass.
	func _wood() -> void:
		_bleached = StandardMaterial3D.new()
		_bleached.vertex_color_use_as_albedo = true
		_bleached.vertex_color_is_srgb = true
		_bleached.roughness = 0.9
		var s := VisionKit.Soup.new()
		var c := Color(0.56, 0.53, 0.48)
		var on := func(x: float, z: float, up: float) -> Vector3: return Vector3(x, lay(x, z) + up, z)
		s.loft([[on.call(1.12, 0.6, 0.012), 0.012, 0.012], [on.call(1.32, 0.46, 0.022), 0.024, 0.026], [on.call(1.62, 0.2, 0.05), 0.033, 0.036], [on.call(1.95, -0.02, 0.06), 0.044, 0.046], [on.call(2.4, -0.12, 0.03), 0.055, 0.06]],
			Vector3(0.6, 0.0, 0.8), 10, Vector2.ZERO, Vector2.ZERO, 0.0, c, true)
		s.loft([[on.call(1.6, 0.2, 0.05), 0.016, 0.016], [on.call(1.52, 0.06, 0.12), 0.012, 0.012], [on.call(1.37, 0.0, 0.17), 0.006, 0.006]], Vector3(0.6, 0.0, 0.8), 7, Vector2.ZERO, Vector2.ZERO, 0.0, c * 0.95, true)
		add_child(VisionKit.node(s.mesh(), _bleached, Vector3.ZERO, true))

	## Pebbles and small shells, and the white bits of the eggs around the hollow.
	func _shells() -> void:
		var stone := SphereMesh.new()
		stone.radius = 1.0
		stone.height = 2.0
		stone.radial_segments = 10
		stone.rings = 5
		var xfs: Array[Transform3D] = []
		for k: int in 46:
			var x: float = r(-2.4, 2.4)
			var z: float = r(-2.4, 1.5)
			if Vector2(x, z).distance_to(NEST) < 0.4 or absf(x - 0.2) < 0.13:
				continue
			var q: float = r(0.005, 0.016) * (1.5 if k % 9 == 0 else 1.0)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)) * Basis.from_scale(Vector3(q * 1.3, q * 0.6, q)), Vector3(x, lay(x, z) + q * 0.2, z)))
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color(0.5, 0.48, 0.45)
		grey.roughness = 0.6
		add_child(VisionKit.many(stone, grey, xfs, PackedColorArray(), true))
		var cup := SphereMesh.new()
		cup.radius = 0.019
		cup.height = 0.019
		cup.is_hemisphere = true
		cup.radial_segments = 12
		cup.rings = 4
		var bits: Array[Transform3D] = []
		for k: int in 13:
			var a: float = TAU * k / 13.0 + r(-0.2, 0.2)
			var q: float = r(0.17, 0.36)
			var p := Vector2(NEST.x + cos(a) * q, NEST.y + sin(a) * q * 0.8)
			bits.append(Transform3D(Basis(Vector3(cos(a), 0, sin(a)), r(0.6, 2.8)) * Basis(Vector3.UP, a), Vector3(p.x, lay(p.x, p.y) + 0.006, p.y)))
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.85, 0.84, 0.8)
		white.roughness = 0.7
		white.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(VisionKit.many(cup, white, bits, PackedColorArray(), true))

	# --- The turtles ---

	## A sea turtle, its shell one metre long, head towards +z. `up`: how high it holds its head.
	func _turtle(head: float, up: float) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		s.loft([[Vector3(0, 0.1, -0.54), 0.03, 0.02, 0.02], [Vector3(0, 0.12, -0.44), 0.17, 0.07, 0.05], [Vector3(0, 0.14, -0.2), 0.34, 0.14, 0.08], [Vector3(0, 0.15, 0.05), 0.41, 0.17, 0.09],
			[Vector3(0, 0.15, 0.27), 0.36, 0.14, 0.08], [Vector3(0, 0.14, 0.42), 0.2, 0.08, 0.06], [Vector3(0, 0.13, 0.48), 0.07, 0.04, 0.04]], Vector3.RIGHT, 18, Vector2.ZERO, Vector2.ZERO, 0.8, Color(0, 0, 1))
		var skin := Color(0, 0.5, 1)
		for sd: float in [-1.0, 1.0]:
			var front := Vector2(1.0 if sd < 0.0 else 2.0, 0.0)
			s.loft([[Vector3(0.26 * sd, 0.1, 0.27), 0.07, 0.045], [Vector3(0.48 * sd, 0.09, 0.34), 0.09, 0.03], [Vector3(0.7 * sd, 0.07, 0.27), 0.082, 0.02], [Vector3(0.88 * sd, 0.055, 0.12), 0.055, 0.013], [Vector3(0.98 * sd, 0.05, -0.02), 0.018, 0.008]],
				Vector3(0.0, 0.0, 1.0), 9, front, Vector2(0.28 * sd, 0.28), 0.9, skin)
			var back := Vector2(3.0 if sd < 0.0 else 4.0, 0.0)
			s.loft([[Vector3(0.18 * sd, 0.09, -0.34), 0.06, 0.04], [Vector3(0.33 * sd, 0.07, -0.49), 0.075, 0.022], [Vector3(0.42 * sd, 0.055, -0.63), 0.052, 0.012], [Vector3(0.46 * sd, 0.05, -0.72), 0.018, 0.007]],
				Vector3(0.7 * sd, 0.0, 0.7), 8, back, Vector2(0.22 * sd, -0.36), 0.9, skin)
			var eye := Vector3(0.093 * head * sd, 0.15 + up + 0.03 * head, 0.5 + 0.2 * head)
			s.loft([[eye - Vector3(0, 0, 0.022) * head, 0.012 * head, 0.014 * head], [eye, 0.024 * head, 0.028 * head], [eye + Vector3(0, 0, 0.022) * head, 0.012 * head, 0.014 * head]],
				Vector3.RIGHT, 7, Vector2(5, 0), Vector2(0, 0.42), 0.0, Color(0, 1, 1), true)
		s.loft([[Vector3(0, 0.12, 0.38), 0.09, 0.07, 0.07], [Vector3(0, 0.14 + up * 0.55, 0.5), 0.1 * head, 0.085 * head, 0.08 * head], [Vector3(0, 0.15 + up, 0.5 + 0.13 * head), 0.118 * head, 0.105 * head, 0.09 * head],
			[Vector3(0, 0.145 + up, 0.5 + 0.24 * head), 0.09 * head, 0.082 * head, 0.075 * head], [Vector3(0, 0.125 + up, 0.5 + 0.33 * head), 0.04 * head, 0.04 * head, 0.045 * head]], Vector3.RIGHT, 12, Vector2(5, 0), Vector2(0, 0.42), 0.75, skin)
		return s.mesh()

	func _herd(mesh: Mesh, m: Material, n: int, room: AABB) -> MultiMesh:
		var xfs: Array[Transform3D] = []
		var custom := PackedColorArray()
		for i: int in n:
			xfs.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3(0, -1, 0)))
			custom.append(Color(0, 0, 0, 0))
		var mi := VisionKit.many(mesh, m, xfs, custom, true)
		mi.custom_aabb = room
		add_child(mi)
		return mi.multimesh

	func _hatch() -> void:
		_young = _herd(_turtle(1.0, 0.03), _known(VisionKit.mat(LIFE), false, true), _brood.size(), AABB(Vector3(-12, -2, -14), Vector3(24, 4, 18)))

	func _old_one() -> void:
		var m := VisionKit.mat(LIFE, {"shell": Color(0.36, 0.3, 0.22), "seam": Color(0.52, 0.46, 0.34), "skin": Color(0.33, 0.35, 0.3)})
		_old = _herd(_turtle(0.72, 0.2), _known(m, false, true), 1, AABB(Vector3(-6, -3, -20), Vector3(14, 5, 14)))

	func _lights() -> void:
		var card := PlaneMesh.new()
		card.size = Vector2.ONE
		var m := VisionKit.mat(GLOW)
		m.render_priority = 5
		_glow = _herd(card, m, _brood.size(), AABB(Vector3(-12, -2, -14), Vector3(24, 4, 18)))

	## A ribbon under every fourth of them, from the hollow to the water.
	func _tracks(which: int) -> void:
		var s := VisionKit.Soup.new()
		for i: int in range(which, _brood.size(), 4):
			var d: Dictionary = _brood[i]
			var until: float = minf(float(d["wet"]) + 0.3, 20.0)
			var t: float = float(d["start"])
			var prev: int = -1
			while t < until:
				var p: Vector4 = at(d, t)
				var side := Vector3(cos(p.z), 0, -sin(p.z)) * 0.062
				var mid := Vector3(p.x, 0.0, p.y)
				var q: int = s.v.size()
				for sd: float in [-1.0, 1.0]:
					var e: Vector3 = mid + side * sd
					e.y = lay(e.x, e.z)
					s.vert(e, Vector3.UP, Color.WHITE, Vector2(p.w, sd), Vector2(t, 0))
				if prev >= 0:
					s.tri(prev, prev + 1, q + 1)
					s.tri(prev, q + 1, q)
				prev = q
				t += 0.16
		var m := _known(VisionKit.mat(TRACKS), true, false)
		m.render_priority = -5
		add_child(VisionKit.node(s.mesh(), m))

	# --- Time ---

	func tick(t: float) -> void:
		var g: float = glide(t)
		var z: float = lerpf(2.45, 1.5, g)
		var eye := Vector3(lerpf(-0.06, 0.1, g), lay(0.0, z) + 0.34, z)
		var pitch: float = lerpf(-0.17, -0.05, smoothstep(0.1, 0.95, g))
		view(eye, eye + Vector3(lerpf(0.03, 0.045, g), tan(pitch), -1.0), lerpf(42.0, 34.0, g))
		var moon: float = moonlight(t)
		sun.light_energy = 2.4 * moon
		for m: ShaderMaterial in _timed:
			m.set_shader_parameter("now", t)
		for m: ShaderMaterial in _lit:
			m.set_shader_parameter("moon", moon)
		for i: int in _brood.size():
			_go(i, t)
		if _old:
			_look(t)

	func _go(i: int, t: float) -> void:
		var d: Dictionary = _brood[i]
		var p: Vector4 = at(d, t)
		var out: float = smoothstep(float(d["start"]) - 0.9, float(d["start"]) + 0.15, t)
		var land: float = lay(p.x, p.y)
		var sea: float = level(p.x, p.y, t)
		var swim: float = smoothstep(0.004, 0.045, sea - land)
		var size: float = SHELL * float(d["size"])
		var up: Vector3 = Vector3.UP.lerp(Vector3(0.0, 1.0, -0.085), 1.0 - swim).normalized()
		var ahead := Vector3(sin(p.z), 0.0, cos(p.z))
		ahead = (ahead - up * ahead.dot(up)).normalized()
		var side: Vector3 = up.cross(ahead)
		var turn := Basis(side, up, ahead).rotated(side, -0.75 * (1.0 - out))
		var y: float = maxf(land, sea - 0.012) - 0.075 * (1.0 - out)
		if _young:
			var look: float = 0.0
			var busy: float = out
			if d["last"]:
				busy *= 1.0 - smoothstep(7.6, 8.2, t) * (1.0 - smoothstep(9.4, 9.9, t))
				look = 0.55 * smoothstep(7.8, 8.4, t) * (1.0 - smoothstep(8.6, 9.2, t)) - 0.6 * smoothstep(8.7, 9.4, t) * (1.0 - smoothstep(9.9, 10.9, t))
			_young.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), Vector3(p.x, y, p.y)))
			_young.set_instance_custom_data(i, Color(p.w / STRIDE * TAU + float(d["own"]), busy, swim, look))
		if _glow:
			var on: float = smoothstep(float(d["wet"]), float(d["wet"]) + 1.3, t) * smoothstep(0.0, 0.03, sea - land)
			var k: float = 1.35 if d["last"] else 1.0
			var flat := Basis(Vector3(cos(p.z), 0, -sin(p.z)), Vector3.UP, Vector3(sin(p.z), 0, cos(p.z)))
			_glow.set_instance_transform(i, Transform3D(flat * Basis.from_scale(Vector3(0.62, 1.0, 1.25) * k), Vector3(p.x, maxf(sea, land) + 0.012, p.y) - ahead * 0.22 * k))
			_glow.set_instance_custom_data(i, Color(on * 0.75 * k, 0, 0, 0))

	## The old one comes up in the moon's path, breathes, and lies there looking at the beach.
	func _look(t: float) -> void:
		var z: float = lerpf(-12.6, -11.0, smoothstep(9.0, 20.0, t))
		var x: float = 1.45
		var up: float = smoothstep(11.2, 14.2, t)
		var turn := Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.12 * up)
		var y: float = level(x, z, t) - 0.95 + 0.76 * up + 0.015 * sin(t * 0.9)
		_old.set_instance_transform(0, Transform3D(turn.scaled(Vector3.ONE * 1.15), Vector3(x, y, z)))
		_old.set_instance_custom_data(0, Color(t * 1.1, 0.45, 1.0, 0.25 * sin(t * 0.55)))
