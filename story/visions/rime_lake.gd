extends RefCounted
## Rime, long before the miners: "The lake that never froze". A clear night at what will be Lantern
## Lake. Warm water steams under the stars, the aurora and the pale giant; the forest comes down to
## the point where the Lantern Tower will stand, and the herd comes out to drink. A fish rises once.

const SKY := "res://art/shaders/visions/rime_lake_sky.gdshader"
const BEDS: Array = [["rime_lake_air", -18.0, true], ["rime_lake_lap", -3.0, true], ["rime_lake_life", -5.0, false]]
const FISH_AT := 10.6
## When each animal has its mouth in the water: [from, to] in seconds.
const DRINKS: Array = [[[5.8, 10.7], [16.2, 30.0]], [[10.4, 17.4]], [[12.6, 30.0]], []]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([SKY, VisionKit.GROUND, VisionKit.BEAST, VisionKit.FROND, VisionKit.SHAFT, VisionKit.PUFF,
		AssetLib.TEX_DIR % ["snow_02", "snow_02", "diff"], AssetLib.TEX_DIR % ["snow_02", "snow_02", "nor_gl"]])


# --- Sound -----------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"rime_lake_air": return StorySfx.wav(FaunaSounds.loopify(_air(rng), 1.5), true)
		"rime_lake_lap": return StorySfx.wav(FaunaSounds.loopify(_lap(rng), 1.0), true)
		"rime_lake_life": return StorySfx.wav(_life(rng))
	return null


## Cold air standing over the forest: hardly a wind, with a breath in it.
static func _air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.5)
	var a: float = 0.0
	var c: float = 0.0
	var lo: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.06
		c += (a - c) * 0.05
		lo += (c - lo) * 0.012
		b[i] = (c - lo) * 1.6 * (0.7 + 0.3 * sin(TAU * t / 5.0))
	return b


## Small water at the edge: soft washes, and the round drops between stones.
static func _lap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(12.0)
	var t: float = 0.2
	while t < 10.6:
		_wash(b, rng, t, rng.randf_range(0.7, 1.3), rng.randf_range(0.10, 0.2))
		for k: int in rng.randi_range(1, 4):
			_drop(b, t + rng.randf_range(0.2, 1.1), rng.randf_range(290.0, 620.0), rng.randf_range(0.02, 0.055))
		t += rng.randf_range(0.8, 1.7)
	return b


## What the picture does: the animals drinking and breathing, and the fish.
static func _life(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for who: int in DRINKS.size():
		for d: Array in DRINKS[who]:
			var t: float = float(d[0]) + 0.3
			while t < minf(float(d[1]), 19.0):
				_drop(b, t, rng.randf_range(210.0, 330.0), 0.05)
				_drop(b, t + 0.12, rng.randf_range(260.0, 400.0), 0.035)
				_wash(b, rng, t, 0.3, 0.09)
				t += rng.randf_range(0.62, 0.85)
	for t: float in [3.0, 8.6, 12.4, 15.2]:
		_wash(b, rng, t, 0.9, 0.2)  # a breath through the nose
	_wash(b, rng, FISH_AT - 0.05, 0.5, 0.3)
	_drop(b, FISH_AT, 180.0, 0.2)
	_wash(b, rng, FISH_AT + 0.75, 1.1, 0.5)
	_drop(b, FISH_AT + 0.8, 130.0, 0.3)
	_drop(b, FISH_AT + 1.0, 240.0, 0.12)
	return b


static func _wash(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, dur: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lp: float = 0.0
	var lo: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.16, 0.05, u)
		lo += (lp - lo) * 0.03
		b[at + i] += (lp - lo) * sin(PI * pow(u, 0.6)) * amp


static func _drop(b: PackedFloat32Array, at_s: float, hz: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var ph: float = 0.0
	for i: int in mini(int(0.16 * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		ph += TAU * hz * (1.0 + 4.0 * s) / StorySfx.RATE
		b[at + i] += sin(ph) * exp(-s * 26.0) * minf(s * 250.0, 1.0) * amp


# --- The set ---------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const GIANT := Vector3(-0.2, 0.27, -1.0)
	const EYE := Vector3(-0.4, 1.9, 2.4)      # the middle of the camera's path
	const FAR_M := 60.0                       # how far the painted shores stand
	const PANO := Vector2i(512, 160)
	const PANO_AT := Vector2(1.1, 0.7)
	const FISH := Vector3(-3.4, 0.0, -11.5)
	const POINT_A := Vector2(2.9, -14.9)      # the point runs from here ...
	const POINT_B := Vector2(38.0, -25.0)     # ... back into the forest
	# The animals' joints, in metres at the size of one: where each bone turns.
	const HIP := Vector3(0, 1.3, -0.6)
	const NECK: Array[Vector3] = [Vector3(0, 1.5, 0.7), Vector3(0, 1.8, 1.03), Vector3(0, 2.1, 1.3), Vector3(0, 2.36, 1.5)]
	const MUZZLE := Vector3(0, 2.18, 2.07)
	const LEGS: Array = [  # side, top, middle joint, foot (y, z), which way the joint bends, step phase
		[-0.17, Vector2(1.25, 0.6), Vector2(0.62, 0.66), Vector2(0.0, 0.6), 1.0, 0.0],
		[0.17, Vector2(1.25, 0.6), Vector2(0.62, 0.66), Vector2(0.0, 0.6), 1.0, 0.5],
		[-0.17, Vector2(1.3, -0.6), Vector2(0.62, -0.82), Vector2(0.0, -0.77), -1.0, 0.72],
		[0.17, Vector2(1.3, -0.6), Vector2(0.62, -0.82), Vector2(0.0, -0.77), -1.0, 0.22],
	]
	const STRIDE := 0.95
	const DUTY := 0.63

	var _sky: ShaderMaterial
	var _lake: ShaderMaterial
	var _steam: ShaderMaterial
	var _vapour: ShaderMaterial
	var _far_snow: ShaderMaterial
	var _noise := FastNoiseLite.new()
	var _pano: Image
	var _trees: Array[Vector4] = []           # x, z, height, turn: the far shore's, then the point's
	var _far_trees: int = 0
	var _herd: Array[Dictionary] = []
	var _rings: Array[Vector4] = []
	var _fish: MeshInstance3D
	var _part := VisionKit.Soup.new()
	var _bones := PackedInt32Array()
	var _weights := PackedFloat32Array()
	var _deer: Array[ArrayMesh] = []

	func _init() -> void:
		super()
		_rng.seed = 41
		_noise.seed = 9
		_noise.frequency = 0.01
		ambient(Color(0.46, 0.62, 0.72), 1.5)
		fog(Color(0.12, 0.2, 0.25), 0.0045)
		env.background_color = Color(0.06, 0.1, 0.14)
		light_from(GIANT, Color(0.86, 0.93, 1.0), 1.7)
		sun.light_specular = 0.2
		sun.directional_shadow_max_distance = 60.0
		var glow := DirectionalLight3D.new()  # the aurora and the snow give the near sides some light
		glow.look_at_from_position(Vector3(0.5, 1.1, 1.2), Vector3.ZERO)
		glow.light_color = Color(0.5, 0.86, 0.88)
		glow.light_energy = 0.55
		glow.light_specular = 0.0
		add_child(glow)
		env.tonemap_exposure = 1.25
		env.adjustment_contrast = 1.08

	func steps() -> Array[Callable]:
		return [_dome, _snow_in, _far_land, _point, _bank, _far_forest, _forest, _pano_far, _pano_near, _pano_point, _water, _reeds, _stones,
			_coat_body, _coat_legs, _coat_done, _antlers, _herd_in, _breath, _mist, _rise]

	# Land -----------------------------------------------------------------------------------

	func _shore(x: float) -> float:
		return -3.1 + 0.55 * sin(x * 0.55 + 0.7) + 0.25 * sin(x * 1.7) - 0.035 * x * x

	func _bank_h(x: float, z: float) -> float:
		var d: float = z - _shore(x)
		return clampf(d * 0.2, -0.8, 0.45) + 0.06 * sin(x * 2.1 + z) * smoothstep(0.0, 1.0, d) + 0.05 * _noise.get_noise_2d(x * 60.0, z * 60.0)

	func _point_h(x: float, z: float) -> float:
		var p := Vector2(x, z)
		var k: float = clampf((p - POINT_A).dot(POINT_B - POINT_A) / (POINT_B - POINT_A).length_squared(), 0.0, 1.0)
		var d: float = p.distance_to(POINT_A.lerp(POINT_B, k)) + 0.7 * _noise.get_noise_2d(x * 22.0, z * 22.0)
		var w: float = 1.6 + k * 13.0
		return lerpf(0.34 + 2.4 * k, -0.6, smoothstep(w * 0.35, w + 2.0, d)) + 0.05 * _noise.get_noise_2d(x * 70.0, z * 70.0)

	func _far_h(x: float, z: float) -> float:
		var d: float = -z - 88.0 - 14.0 * sin(x * 0.021 + 0.5) - 5.0 * sin(x * 0.07)
		var hill: float = smoothstep(120.0, 420.0, d)
		return clampf(d * 0.1, -1.5, 3.0) + hill * (34.0 + 95.0 * maxf(_noise.get_noise_2d(x * 0.55 + 160.0, z * 0.3) + 0.25, 0.0)) + 14.0 * hill * _noise.get_noise_2d(x * 2.4, z * 2.4)

	func _land(x: float, z: float) -> float:
		return maxf(_bank_h(x, z), _point_h(x, z))

	func _snow(tex_m: float, moss: Color, patch: float, white: float = 1.0) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("snow_02", "diff"), "nrm": AssetLib.tex("snow_02", "nor_gl"), "tex_m": tex_m,
			"tint": Color(0.6, 0.67, 0.74) * white, "tint_b": moss, "steep": Color(0.2, 0.25, 0.3), "steep_at": 0.62, "patch_m": patch})

	func _dome() -> void:
		_sky = VisionKit.mat(SKY, {"giant_dir": GIANT})
		add_child(VisionKit.dome(_sky))

	func _snow_in() -> void:
		_far_snow = _snow(40.0, Color(0.48, 0.56, 0.64), 60.0)

	func _far_land() -> void:
		add_child(VisionKit.node(VisionKit.ground(760.0, 46, _far_h, Vector2(0, -440)), _far_snow))

	func _point() -> void:
		add_child(VisionKit.node(VisionKit.ground(46.0, 52, _point_h, Vector2(22, -23)), _snow(3.0, Color(0.55, 0.57, 0.57), 2.4, 1.6)))

	func _bank() -> void:
		add_child(VisionKit.node(VisionKit.ground(26.0, 50, _bank_h, Vector2(0, 5)), _snow(2.2, Color(0.22, 0.29, 0.15), 1.3)))

	# Forest ---------------------------------------------------------------------------------

	## A spruce one metre tall: whorls of drooping boughs, dark below, snow lying on each.
	func _spruce(whorls: int, per: int, snow: float, seed_v: int, broad: float = 1.0) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		s.loft([[Vector3(0, -0.03, 0), 0.016, 0.016], [Vector3(0, 0.4, 0), 0.01, 0.01], [Vector3(0, 0.97, 0), 0.003, 0.003]], Vector3.RIGHT, 5, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.27, 0.24, 0.23), true)
		for i: int in whorls:
			var u: float = float(i) / (whorls - 1)
			var y: float = lerpf(0.1, 0.965, pow(u, 0.92))
			for k: int in maxi(int(per * (1.0 - u * 0.5)), 4):
				var a: float = TAU * (k + rng.randf_range(-0.35, 0.35)) / maxi(int(per * (1.0 - u * 0.5)), 4) + i * 1.9
				var ln: float = (0.2 * pow(1.0 - u, 0.85) + 0.014) * rng.randf_range(0.72, 1.18)
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-out.z, 0, out.x)
				var root := Vector3(0, y + 0.012, 0)
				var white: float = clampf(snow * rng.randf_range(0.1, 1.5), 0.0, 1.0)
				var dark := Color(0.24, 0.35, 0.33) * rng.randf_range(0.85, 1.15)
				var cap := dark.lerp(Color(0.86, 0.93, 0.98), white)
				# A feathered bough: a ridge of snow with needles hanging off both sides, dark beneath.
				var ridge: Array[int] = []
				for e: int in 5:
					var v: float = e / 4.0
					ridge.append(s.vert(root + out * ln * v - Vector3(0, ln * (0.1 * v + 0.42 * v * v), 0), (Vector3.UP + out * (0.2 + 0.5 * v)).normalized(), (dark * 0.75).lerp(cap, smoothstep(0.0, 0.5, v))))
				var under: int = s.vert(root + out * ln * 0.45 - Vector3(0, ln * 0.45, 0), (out * 0.5 - Vector3.UP).normalized(), dark * 0.7)
				for sd: float in [-1.0, 1.0]:
					var tip: int = 0
					for e: int in 4:
						var v: float = e / 4.0
						var w: float = ln * (0.36 - 0.27 * v) * broad * rng.randf_range(0.8, 1.2)
						tip = s.vert(root + out * ln * (v + 0.3) + side * sd * w - Vector3(0, ln * (0.12 + 0.12 * v + 0.42 * v * v) + w * 0.5, 0), (Vector3.UP * 0.8 + side * sd + out * 0.3).normalized(), dark.lerp(cap, 0.2))
						s._face(ridge[e], ridge[e + 1], tip, Vector3.UP + side * sd * 0.6 + out * 0.3)
						if e == 1:
							s._face(ridge[0], tip, under, -Vector3.UP + side * sd * 0.6)
							s._face(tip, ridge[4], under, -Vector3.UP + side * sd * 0.6)
		return s.mesh()

	func _painted(tone: Color = Color.WHITE, rim: float = 0.15, rough: float = 0.9) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 0.02, "gait": 0.0, "back": tone, "rough": rough, "rim": rim})

	func _stand(mesh: ArrayMesh, list: Array[Vector4], height: Callable, shadow: bool, wide: float = 1.05, tone: Color = Color.WHITE) -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for t: Vector4 in list:
			var lean := Basis(Vector3(cos(t.w), 0, sin(t.w)), 0.025)
			xfs.append(Transform3D((lean * Basis(Vector3.UP, t.w)).scaled(Vector3(t.z * wide, t.z, t.z * wide)), Vector3(t.x, float(height.call(t.x, t.y)) - 0.05, t.y)))
			cu.append(Color(0, 0, 0, 0))
		add_child(VisionKit.many(mesh, _painted(tone), xfs, cu, shadow))

	func _far_forest() -> void:
		var list: Array[Vector4] = []
		var tries: int = 0
		while list.size() < 235 and tries < 1200:
			tries += 1
			var x: float = r(-105, 105)
			var z: float = -92.0 - 48.0 * pow(_rng.randf(), 1.4)
			if _far_h(x, z) < 0.35:
				continue
			list.append(Vector4(x, z, r(9.0, 16.5) * (0.9 + 0.25 * sin(x * 0.11 + 1.0)), r(0, TAU)))
		_stand(_spruce(9, 7, 0.15, 5, 1.9), list, _far_h, false, 1.35, Color(0.62, 0.66, 0.7))
		_trees.append_array(list)
		_far_trees = list.size()

	func _forest() -> void:
		var list: Array[Vector4] = [Vector4(8.6, -18.6, 9.6, 0.3), Vector4(12.4, -15.0, 7.0, 4.1), Vector4(13.4, -20.0, 11.5, 0.9), Vector4(11.0, -21.8, 6.0, 5.0), Vector4(16.0, -17.4, 12.5, 2.2)]
		for i: int in 20:
			var k: float = r(0.4, 1.0)
			var p: Vector2 = POINT_A.lerp(POINT_B, k) + Vector2(r(-3, 3), r(-3.0 - 5.0 * k, 3.0 + 3.0 * k))
			list.append(Vector4(p.x, p.y, r(6.5, 13.5), r(0, TAU)))
		_stand(_spruce(23, 15, 0.62, 3), list, _land, true)
		_trees.append_array(list)

	# The mirror -----------------------------------------------------------------------------

	func _px(el: float) -> int:
		return int((1.0 - clampf(el / PANO_AT.y, 0.0, 1.0)) * PANO.y)

	## The shores as seen from under the water: one strip of land for each bearing ...
	func _strip(height: Callable, dists: Array[float], col: Color, top: Color) -> void:
		for i: int in 256:
			var az: float = ((i + 0.5) / 256.0 * 2.0 - 1.0) * PANO_AT.x
			var best: float = 0.0
			var foot: int = PANO.y
			for d: float in dists:
				var h: float = float(height.call(EYE.x + sin(az) * d, EYE.z - cos(az) * d))
				if h > 0.02:
					best = maxf(best, atan((h + EYE.y) / d))
					foot = _px(atan(EYE.y / d)) + 1  # the water behind a low point does not see it
			if best > 0.0:
				var y: int = _px(best)
				_pano.fill_rect(Rect2i(i * 2, y, 2, maxi(foot - y, 1)), col)
				_pano.fill_rect(Rect2i(i * 2, y, 2, 2), top)

	## ... and a small picture of a spruce wherever one stands.
	func _tree_stamp(dark: Color, snow: Color) -> Image:
		var im := Image.create(32, 72, false, Image.FORMAT_RGBA8)
		for y: int in 72:
			var u: float = 1.0 - y / 72.0
			var tier: float = fmod(u * 13.0, 1.0)
			var w: float = (1.0 - u) * 14.0 * (1.12 - 0.5 * tier) + 0.6
			for x: int in 32:
				var d: float = absf(x - 15.5) / w
				if d < 1.0 and u > 0.05:
					im.set_pixel(x, y, dark.lerp(snow, clampf(1.0 - tier * 2.2, 0.0, 1.0) * (0.35 + 0.5 * d)))
		return im

	func _stamp_trees(from: int, to: int, stamp: Image, height: Callable) -> void:
		var list: Array[Vector4] = _trees.slice(from, to)
		list.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y < b.y)
		for t: Vector4 in list:
			var o := Vector2(t.x - EYE.x, EYE.z - t.y)
			var d: float = o.length()
			var az: float = atan2(o.x, o.y)
			var foot: float = float(height.call(t.x, t.y)) + EYE.y
			var y0: int = _px(atan((foot + t.z) / d))
			var y1: int = _px(atan(foot / d))
			var w: int = maxi(int(t.z * 0.42 / d / PANO_AT.x * PANO.x * 0.5), 3)
			var x: int = int((az / PANO_AT.x * 0.5 + 0.5) * PANO.x) - floori(w * 0.5)
			var im: Image = stamp.duplicate()
			im.resize(w, maxi(y1 - y0, 3), Image.INTERPOLATE_BILINEAR)
			_pano.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y0))

	func _pano_far() -> void:
		_pano = Image.create(PANO.x, PANO.y, false, Image.FORMAT_RGBA8)
		_strip(_far_h, [230.0, 300.0, 370.0, 440.0, 520.0, 600.0], Color(0.27, 0.36, 0.42), Color(0.38, 0.48, 0.55))
		_stamp_trees(0, _far_trees, _tree_stamp(Color(0.16, 0.23, 0.26), Color(0.36, 0.45, 0.5)), _far_h)
		_strip(_far_h, [98.0, 108.0], Color(0.25, 0.33, 0.38), Color(0.4, 0.5, 0.56))

	func _pano_near() -> void:
		_stamp_trees(_far_trees, _trees.size(), _tree_stamp(Color(0.13, 0.21, 0.23), Color(0.36, 0.48, 0.53)), _land)

	func _pano_point() -> void:
		_strip(_point_h, [15.5, 17.0, 18.5, 20.0, 22.0, 25.0], Color(0.26, 0.38, 0.41), Color(0.42, 0.54, 0.58))

	func _water() -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(900, 460)
		_lake = VisionKit.mat(SKY, {"mirror": true, "giant_dir": GIANT, "shores": ImageTexture.create_from_image(_pano),
			"shores_at": Vector4(PANO_AT.x, PANO_AT.y, FAR_M, 0.0), "eye": LIFT + EYE})
		add_child(VisionKit.node(q, _lake, Vector3(0, 0, -200)))
		_pano = null

	# The near shore -------------------------------------------------------------------------

	func _reeds() -> void:
		var s := VisionKit.Soup.new()
		for i: int in 15:
			var a: float = r(0, TAU)
			var foot := Vector3(cos(a), 0, sin(a)) * r(0.0, 0.2)
			var lean := Vector3(cos(a + r(-0.7, 0.7)), 0, sin(a + r(-0.7, 0.7))) * r(0.1, 0.55)
			var h: float = r(0.55, 1.15)
			var side := Vector3(cos(a * 3.0), 0, sin(a * 3.0))
			var ph: float = r(0.0, 0.5)
			var w: float = r(0.007, 0.012)
			var last: Array[int] = []
			for k: int in 6:
				var u: float = k / 5.0
				var p: Vector3 = foot + lean * u * u + Vector3.UP * h * (u - 0.22 * u * u * lean.length() * 2.0)
				var c := Color(u * u, lerpf(0.4, 1.0, u), ph + 0.5 * u, 1.0)
				var ww: float = w * (1.05 - u)
				if i % 4 == 0 and k == 4:
					ww = 0.02  # a seed head
				var now_: Array[int] = [s.vert(p - side * ww, side.cross(Vector3.UP), c), s.vert(p + side * ww, side.cross(Vector3.UP), c)]
				if not last.is_empty():
					s.tri(last[0], last[1], now_[1])
					s.tri(last[0], now_[1], now_[0])
				last = now_
		var xfs: Array[Transform3D] = []
		for i: int in 150:
			var x: float = r(-7.5, 7.5)
			if i % 3 == 0:
				x = r(-5.2, -2.0) if i % 2 == 0 else r(3.6, 5.8)
			var big: float = smoothstep(1.2, 3.6, absf(x + 0.4))
			var z: float = _shore(x) + r(-0.5, 1.5)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.65, 1.0) * lerpf(0.28, 0.85 if x > 0.0 else 1.0, big)), Vector3(x, _bank_h(x, z) - 0.03, z)))
		for i: int in 60:
			var x: float = r(2.0, 20.0)
			var z: float = -12.4 - (x - 3.0) * 0.12 + r(-0.6, 0.6)
			if _point_h(x, z) > -0.15 and absf(x - 5.0) > 1.6:
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.5, 0.95)), Vector3(x, _point_h(x, z) - 0.03, z)))
		add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.4, 0.35, 0.22), "leaf_b": Color(0.52, 0.57, 0.57), "sway": 0.05, "sway_hz": 0.1, "glow": 0.45, "shine": 0.1}), xfs))

	func _stones() -> void:
		var s := VisionKit.Soup.new()
		var n: int = 14
		for j: int in 9:
			for i: int in n + 1:
				var a: float = TAU * (i % n) / n
				var b: float = PI * j / 8.0
				var d := Vector3(cos(a) * sin(b), cos(b), sin(a) * sin(b))
				var k: float = 1.0 + 0.45 * _noise.get_noise_3d(d.x * 90.0, d.y * 90.0, d.z * 90.0)
				var up: float = smoothstep(0.12, 0.4, d.y + 0.3 * _noise.get_noise_3d(d.x * 200.0, 5.0, d.z * 200.0))
				s.vert(d * k * Vector3(1, 0.62 + 0.1 * up, 0.85), d, Color(0.5, 0.53, 0.55).lerp(Color(0.86, 0.92, 0.97), up) * (0.6 + 0.4 * smoothstep(-0.4, 0.3, d.y)))
		for j: int in 8:
			for i: int in n:
				var p: int = j * (n + 1) + i
				s._quad(p, p + 1, p + n + 2, p + n + 1)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for q: Vector3 in [Vector3(-3.1, 0.42, -3.5), Vector3(-2.4, 0.2, -3.75), Vector3(3.7, 0.5, -3.0), Vector3(4.6, 0.3, -3.9), Vector3(1.2, 0.13, -3.0), Vector3(-0.6, 0.17, -3.6), Vector3(0.6, 0.1, -3.7),
				Vector3(10.9, 0.45, -13.3), Vector3(9.6, 0.55, -13.5), Vector3(3.3, 0.22, -16.0), Vector3(-5.6, 0.6, -4.9)]:
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * q.y), Vector3(q.x, maxf(_land(q.x, q.z), -0.12) + q.y * 0.12, q.z)))
			cu.append(Color(0, 0, 0, 0))
		add_child(VisionKit.many(s.mesh(), _painted(), xfs, cu, true))

	# The animals ----------------------------------------------------------------------------

	## A limb that bends: `on` names the bone of each stretch between two rings.
	func _limb(rings: Array, side: Vector3, segs: int, on: PackedInt32Array, tone: Color, white: float) -> void:
		var first: int = _part.v.size()
		_part.loft(rings, side, segs, Vector2.ZERO, Vector2.ZERO, 0.0, tone, true)
		var total: int = _part.v.size() - first
		for i: int in total:
			var ring: float = floorf(float(i) / segs) / _part.SUB
			if i >= total - 2:
				ring = 0.0 if i == total - 2 else float(on.size())
			var x: float = ring - 0.5
			var a: int = clampi(floori(x), 0, on.size() - 1)
			var b: int = clampi(floori(x) + 1, 0, on.size() - 1)
			var w: float = smoothstep(0.1, 0.9, x - floorf(x))
			_bones.append_array(PackedInt32Array([on[a], on[b], 0, 0]))
			_weights.append_array(PackedFloat32Array([1.0 - w, w, 0.0, 0.0]))
			var k: int = first + i
			var p: Vector3 = _part.v[k]
			var up: float = _part.n[k].y
			var grain: float = _noise.get_noise_3d(p.x * 260.0, p.y * 260.0, p.z * 260.0)
			var c: Color = tone * (0.86 + 0.22 * smoothstep(-0.8, 0.6, up) + 0.18 * grain)
			_part.c[k] = c.lerp(Color(0.88, 0.94, 0.99), white * smoothstep(0.2, 0.7, up + grain * 0.7))

	func _coat_body() -> void:
		var fur := Color(0.6, 0.5, 0.43)
		_limb([[Vector3(0, 1.42, -1.02), 0.08, 0.08], [Vector3(0, 1.42, -0.9), 0.21, 0.2, 0.24], [Vector3(0, 1.42, -0.62), 0.28, 0.25, 0.34], [Vector3(0, 1.38, -0.2), 0.3, 0.26, 0.35],
			[Vector3(0, 1.38, 0.25), 0.29, 0.29, 0.39], [Vector3(0, 1.44, 0.58), 0.26, 0.34, 0.42], [Vector3(0, 1.5, 0.82), 0.19, 0.27, 0.36], [Vector3(0, 1.54, 0.98), 0.1, 0.14, 0.2]],
			Vector3.RIGHT, 16, PackedInt32Array([0, 0, 0, 0, 0, 1, 1]), fur, 0.95)
		# The neck with its winter ruff, and the head.
		_limb([[Vector3(0, 1.42, 0.42), 0.2, 0.24, 0.3], [NECK[0], 0.2, 0.25, 0.34], [NECK[1], 0.145, 0.17, 0.25], [NECK[2], 0.11, 0.13, 0.18], [NECK[3], 0.09, 0.1, 0.12], [Vector3(0, 2.43, 1.58), 0.07, 0.07, 0.08]],
			Vector3.RIGHT, 14, PackedInt32Array([0, 1, 2, 3, 4]), Color(0.63, 0.54, 0.47), 0.75)
		_limb([[Vector3(0, 2.38, 1.44), 0.08, 0.09, 0.1], [Vector3(0, 2.42, 1.58), 0.118, 0.125, 0.15], [Vector3(0, 2.36, 1.74), 0.092, 0.085, 0.135], [Vector3(0, 2.28, 1.9), 0.062, 0.055, 0.085], [Vector3(0, 2.22, 2.02), 0.066, 0.055, 0.07], [Vector3(0, 2.19, 2.07), 0.045, 0.036, 0.045]],
			Vector3.RIGHT, 12, PackedInt32Array([4, 4, 4, 4, 4]), Color(0.6, 0.53, 0.49), 0.45)
		for sd: float in [-1.0, 1.0]:
			_limb([[Vector3(0.07 * sd, 2.48, 1.53), 0.03, 0.02], [Vector3(0.2 * sd, 2.58, 1.49), 0.085, 0.022], [Vector3(0.38 * sd, 2.65, 1.41), 0.012, 0.008]], Vector3(0.1 * sd, 0.3, 1).normalized(), 7, PackedInt32Array([4, 4]), Color(0.5, 0.46, 0.44), 0.4)
		_limb([[Vector3(0, 1.5, -0.98), 0.05, 0.05], [Vector3(0, 1.4, -1.1), 0.06, 0.05], [Vector3(0, 1.24, -1.14), 0.02, 0.02]], Vector3.RIGHT, 7, PackedInt32Array([0, 0]), Color(0.78, 0.78, 0.78), 0.2)

	func _coat_legs() -> void:
		for i: int in LEGS.size():
			var l: Array = LEGS[i]
			var x: float = l[0]
			var on := PackedInt32Array([5 + i * 2, 5 + i * 2, 6 + i * 2, 6 + i * 2, 6 + i * 2])
			var rings: Array
			if i < 2:
				rings = [[Vector3(x * 0.8, 1.42, 0.62), 0.1, 0.17], [Vector3(x, 1.02, 0.63), 0.075, 0.1], [Vector3(x, 0.62, 0.66), 0.05, 0.056], [Vector3(x, 0.35, 0.62), 0.034, 0.038], [Vector3(x, 0.1, 0.6), 0.036, 0.042], [Vector3(x, 0.0, 0.64), 0.05, 0.065]]
			else:
				rings = [[Vector3(x * 0.8, 1.4, -0.62), 0.13, 0.25], [Vector3(x, 0.98, -0.62), 0.09, 0.14], [Vector3(x, 0.62, -0.82), 0.046, 0.062], [Vector3(x, 0.35, -0.79), 0.034, 0.04], [Vector3(x, 0.1, -0.77), 0.036, 0.042], [Vector3(x, 0.0, -0.73), 0.05, 0.065]]
			_limb(rings, Vector3.RIGHT, 9, on, Color(0.56, 0.5, 0.47), 0.1)

	func _finish() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _part.v
		arr[Mesh.ARRAY_NORMAL] = _part.n
		arr[Mesh.ARRAY_COLOR] = _part.c
		arr[Mesh.ARRAY_INDEX] = _part.idx
		arr[Mesh.ARRAY_BONES] = _bones
		arr[Mesh.ARRAY_WEIGHTS] = _weights
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

	func _coat_done() -> void:
		_deer.append(_finish())

	## The old one also carries antlers, swept back and white with frost.
	func _antlers() -> void:
		var horn := Color(0.62, 0.58, 0.53)
		for sd: float in [-1.0, 1.0]:
			for q: Array in [
				[[Vector3(0.06, 2.5, 1.52), 0.032, 0.032], [Vector3(0.17, 2.72, 1.36), 0.026, 0.026], [Vector3(0.36, 2.96, 1.2), 0.023, 0.023], [Vector3(0.5, 3.24, 1.2), 0.019, 0.019], [Vector3(0.5, 3.5, 1.36), 0.007, 0.007]],
				[[Vector3(0.13, 2.65, 1.41), 0.02, 0.02], [Vector3(0.19, 2.76, 1.6), 0.015, 0.015], [Vector3(0.2, 2.92, 1.72), 0.005, 0.005]],
				[[Vector3(0.34, 2.93, 1.22), 0.02, 0.02], [Vector3(0.37, 3.08, 1.4), 0.015, 0.015], [Vector3(0.36, 3.26, 1.5), 0.005, 0.005]],
				[[Vector3(0.48, 3.18, 1.19), 0.017, 0.017], [Vector3(0.6, 3.32, 1.06), 0.013, 0.013], [Vector3(0.64, 3.5, 1.02), 0.005, 0.005]]]:
				var rings: Array = []
				for g: Array in q:
					rings.append([(g[0] as Vector3) * Vector3(sd, 1, 1), g[1], g[2]])
				_limb(rings, Vector3(sd, -0.4, 0.3).normalized(), 6, PackedInt32Array([4, 4, 4, 4] if rings.size() == 5 else [4, 4]), horn, 0.8)
		_deer.append(_finish())

	func _herd_in() -> void:
		for g: Array in [
			# mesh, size, from, to, first and last second of the walk, drinks
			[1, 1.12, Vector2(8.4, -14.6), Vector2(2.6, -13.5), -4.0, 5.2],
			[0, 1.0, Vector2(12.6, -17.2), Vector2(5.9, -12.7), -1.0, 9.6],
			[0, 0.64, Vector2(14.6, -17.6), Vector2(7.7, -13.0), 0.5, 11.6],
			[0, 0.98, Vector2(12.2, -18.4), Vector2(10.4, -17.3), 9.0, 15.5],
		]:
			var sk := Skeleton3D.new()
			var pivots: Array[Vector3] = [HIP]
			pivots.append_array(NECK)
			for l: Array in LEGS:
				pivots.append(Vector3(l[0], (l[1] as Vector2).x, (l[1] as Vector2).y))
				pivots.append(Vector3(l[0], (l[2] as Vector2).x, (l[2] as Vector2).y))
			for i: int in pivots.size():
				sk.add_bone("b%d" % i)
				sk.set_bone_rest(i, Transform3D(Basis(), pivots[i]))
			sk.reset_bone_poses()
			var mi := VisionKit.node(_deer[g[0]], _painted(Color(0.8, 0.8, 0.84) * VisionKit.tone(Color(0.66, 0.62, 0.6)), 0.5, 0.8), Vector3.ZERO, true)
			mi.custom_aabb = AABB(Vector3(-1.5, -0.5, -2), Vector3(3, 4.5, 5))
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
			add_child(sk)
			var d: Dictionary = {"sk": sk, "s": float(g[1]), "a": g[2], "b": g[3], "t0": float(g[4]), "t1": float(g[5]), "drinks": DRINKS[_herd.size()], "ph": _herd.size() * 1.7, "low": 0.0}
			_herd.append(d)
			for i: int in 6:  # how far this one has to bow for its mouth to meet the water
				if not (d["drinks"] as Array).is_empty():
					d["low"] = clampf(float(d["low"]) + 0.8 * (_pose(d, float(d["drinks"][0][0]) + 1.0)["muzzle"] as Vector3).y, -0.6, 0.6)
			for w: Array in d["drinks"]:
				var t: float = float(w[0]) + 0.1
				while t < minf(float(w[1]), length_s + 1.0):
					var m: Vector3 = _pose(d, t)["muzzle"]
					_rings.append(Vector4(m.x, m.z + LIFT.z, t, 0.8 * float(g[1])))
					t += 2.2 + 0.35 * sin(t * 3.0)
		for q: Array in [[2.5, -13.1, 3.4, 0.5], [2.1, -13.6, 4.6, 0.45], [5.4, -12.3, 8.8, 0.4], [FISH.x, FISH.z, FISH_AT, 0.9], [FISH.x - 0.75, FISH.z + 0.1, FISH_AT + 0.85, 1.5], [FISH.x - 0.8, FISH.z + 0.1, FISH_AT + 1.9, 0.8]]:
			_rings.append(Vector4(q[0], q[1], q[2], q[3]))

	func _window(t: float, spans: Array) -> float:
		var k: float = 0.0
		for w: Array in spans:
			k = maxf(k, smoothstep(float(w[0]) - 1.7, float(w[0]), t) * (1.0 - smoothstep(float(w[1]), float(w[1]) + 1.5, t)))
		return k

	func _pitch(yaw: float, a: float) -> Basis:
		return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, a)

	## Everything about one animal at second t: where it stands, its bones, where its mouth is.
	func _pose(d: Dictionary, t: float) -> Dictionary:
		var s: float = d["s"]
		var ph: float = d["ph"]
		var a: Vector2 = d["a"]
		var b: Vector2 = d["b"]
		var u: float = clampf((t - float(d["t0"])) / (float(d["t1"]) - float(d["t0"])), 0.0, 1.0)
		var ease_: float = (u if u < 0.6 else 0.6 + 0.2 * (1.0 - pow(1.0 - (u - 0.6) / 0.4, 2.0))) / 0.8
		if float(d["t0"]) > 0.0:
			ease_ = smoothstep(0.0, 1.0, u)  # seen setting off, too
		var walk: float = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
		var at: Vector2 = a.lerp(b, ease_)
		var gone: float = a.distance_to(b) * ease_ / s
		var f: Vector2 = (b - a).normalized()
		var ground: float = _land(at.x, at.y)
		var root := Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)).scaled(Vector3.ONE * s), Vector3(at.x, ground, at.y))
		var drink: float = _window(t, d["drinks"])
		var look: float = 0.32 * sin(t * 0.23 + ph) * (1.0 - drink)
		var nod: float = 0.05 * sin(gone / STRIDE * TAU * 2.0) * walk
		var bones: Array[Transform3D] = []
		var tilt := Basis(Vector3.RIGHT, 0.1 * drink + 0.012 * sin(t * 1.3 + ph))
		var body := Transform3D(tilt, HIP + Vector3(0, -0.045 * walk - 0.02 * drink + 0.012 * walk * sin(gone / STRIDE * TAU * 2.0), 0))
		bones.append(body)
		# The neck: each joint adds its share, and the last one keeps the nose ahead.
		var p: Vector3 = body * (NECK[0] - HIP)
		var sip: float = 0.035 * sin(t * 8.0) * smoothstep(0.95, 1.0, drink)
		var low: float = d["low"]
		var graze: float = 0.2 * walk
		var pitch: Array[float] = [lerpf(graze, 1.1 + low, drink) + nod, lerpf(graze * 1.2, 1.6 + low * 0.5, drink) + nod, lerpf(graze, 1.82, drink), lerpf(0.05 + 0.1 * walk, 0.95 + sip, drink) - nod]
		for i: int in 4:
			var bs: Basis = _pitch(look * (i + 1) * 0.32, pitch[i])
			bones.append(Transform3D(bs, p))
			p += bs * ((NECK[i + 1] if i < 3 else MUZZLE) - NECK[i])
		var feet: Array[Vector3] = []
		for l: Array in LEGS:
			var x: float = l[0]
			var top: Vector3 = body * (Vector3(x, (l[1] as Vector2).x, (l[1] as Vector2).y) - HIP)
			var foot := Vector3(x, 0.0, (l[3] as Vector2).y)
			var c: float = fposmod(gone / STRIDE + float(l[5]), 1.0)
			var step_: float = STRIDE * (DUTY * 0.5 - c)
			var lift: float = 0.0
			if c > DUTY:
				var w: float = (c - DUTY) / (1.0 - DUTY)
				step_ = STRIDE * DUTY * (smoothstep(0.0, 1.0, w) - 0.5)
				lift = 0.17 * sin(PI * w)
			foot.z += step_ * walk
			var under: Vector3 = root * foot
			foot.y = (_land(under.x, under.z) - ground) / s + lift * walk
			feet.append(foot)
			var mid0 := Vector2((l[2] as Vector2).x, (l[2] as Vector2).y)
			var up_len: float = mid0.distance_to(l[1])
			var low_len: float = mid0.distance_to(l[3])
			var to := Vector2(foot.y - top.y, foot.z - top.z)
			var ln: float = minf(to.length(), (up_len + low_len) * 0.999)
			var bend: float = acos(clampf((up_len * up_len + ln * ln - low_len * low_len) / (2.0 * up_len * ln), -1.0, 1.0)) * float(l[4])
			var a_top: float = atan2(to.y, -to.x) + bend
			var knee := Vector2(top.y, top.z) + Vector2(-cos(a_top), sin(a_top)) * up_len
			var a_low: float = atan2(foot.z - knee.y, -(foot.y - knee.x))
			var r_top: Vector2 = mid0 - (l[1] as Vector2)
			var r_low: Vector2 = (l[3] as Vector2) - mid0
			bones.append(Transform3D(Basis(Vector3.RIGHT, -(a_top - atan2(r_top.y, -r_top.x))), top))
			bones.append(Transform3D(Basis(Vector3.RIGHT, -(a_low - atan2(r_low.y, -r_low.x))), Vector3(x, knee.x, knee.y)))
		return {"root": root, "bones": bones, "muzzle": root * p, "nose": p, "feet": feet, "at": at, "f": f}

	func _breath() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in _herd.size():
			var t: float = -1.5 + i * 0.9
			while t < length_s:
				if _window(t, _herd[i]["drinks"]) < 0.1 and _window(t + 1.6, _herd[i]["drinks"]) < 0.3:
					var q: Dictionary = _pose(_herd[i], t)
					for k: int in 3:
						var dir := Vector3((q["f"] as Vector2).x, 0.1, (q["f"] as Vector2).y)
						xfs.append(Transform3D(Basis(), (q["muzzle"] as Vector3) + dir * (0.12 + 0.13 * k)))
						cu.append(Color(t + k * 0.13, 2.6 + 0.4 * k, (0.65 + 0.2 * k) * float(_herd[i]["s"]), _rng.randf()))
				t += r(3.0, 3.9)
		_steam = VisionKit.mat(VisionKit.PUFF, {"lit": Color(0.44, 0.55, 0.61), "shade": Color(0.27, 0.37, 0.43), "fire": Color(0.3, 0.37, 0.41), "wind": Vector3(-0.07, 0.13, 0.0)})
		var q2 := QuadMesh.new()
		q2.size = Vector2(1, 1)
		var mi := VisionKit.many(q2, _steam, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-10, -2, -25), Vector3(30, 10, 20))
		add_child(mi)

	func _mist() -> void:
		for m: Array in [  # x, z, width, height, strength
			[2.0, -9.5, 34.0, 1.8, 0.2], [-9.0, -20.5, 34.0, 3.4, 0.5], [16.0, -27.0, 44.0, 4.6, 0.5], [-24.0, -35.0, 60.0, 6.0, 0.5], [9.0, -48.0, 80.0, 7.5, 0.5], [-38.0, -66.0, 90.0, 6.0, 0.5], [40.0, -84.0, 110.0, 6.5, 0.45], [-10.0, -86.0, 220.0, 3.6, 0.45]]:
			var mt := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(0.44, 0.58, 0.64, m[4]), "speed": 0.016, "seed": float(m[1]) * 0.037, "near_m": 7.0})
			add_child(VisionKit.card(Vector2(m[2], m[3]), mt, Transform3D(Basis(), Vector3(m[0], float(m[3]) * 0.48, m[1]))))
		# Steam that lets go of the water here and there and climbs.
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 26:
			var z: float = r(-42, -20)
			var x: float = r(-0.62, 0.3) * absf(z)
			xfs.append(Transform3D(Basis(), Vector3(x, 0.3, z)))
			cu.append(Color(-13.0 + 32.0 * i / 26.0, r(11, 16), r(4.0, 7.0), _rng.randf()))
		_vapour = VisionKit.mat(VisionKit.PUFF, {"lit": Color(0.35, 0.48, 0.54), "shade": Color(0.24, 0.36, 0.42), "fire": Color(0.17, 0.26, 0.31), "wind": Vector3(-0.06, 0.16, 0.0)})
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var mi := VisionKit.many(q, _vapour, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-40, -2, -45), Vector3(80, 14, 40))
		add_child(mi)

	func _rise() -> void:
		_fish = VisionKit.node(VisionKit.small_fish(), VisionKit.mat(VisionKit.BEAST, {"mode": 0, "body_len": 0.44, "body_half": 5.0, "back": Color(0.2, 0.27, 0.3), "belly": Color(0.8, 0.88, 0.9), "mottle": 0.0, "rough": 0.3, "rim": 0.8}))
		_fish.extra_cull_margin = 1.0
		add_child(_fish)

	# Second by second -----------------------------------------------------------------------

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-1.3, 0.5, u), lerpf(2.05, 1.75, u), lerpf(3.2, 1.6, u)), Vector3(lerpf(-1.0, 0.6, u), 3.1, -20.0), 42.0)
		for m: ShaderMaterial in [_sky, _lake, _steam, _vapour]:
			if m:
				m.set_shader_parameter("now", t)
		if _lake == null or _herd.is_empty():
			return
		var place := PackedVector4Array()
		var limb := PackedVector4Array()
		var thick := PackedFloat32Array()
		for d: Dictionary in _herd:
			var q: Dictionary = _pose(d, t)
			var sk: Skeleton3D = d["sk"]
			sk.transform = q["root"]
			var bones: Array[Transform3D] = q["bones"]
			for i: int in bones.size():
				sk.set_bone_pose(i, bones[i])
			_limbs(d, q, place, limb, thick)
		_lake.set_shader_parameter("beast", place)
		_lake.set_shader_parameter("limb", limb)
		_lake.set_shader_parameter("thick", thick)
		_ring_now(t)
		if _fish:
			var k: float = (t - FISH_AT) / 0.95
			_fish.visible = k > -0.2 and k < 1.2
			var arc: float = PI * k
			_fish.transform = Transform3D((Basis(Vector3.UP, -PI * 0.5 + 0.2) * Basis(Vector3.RIGHT, -cos(arc) * 1.0)).scaled(Vector3.ONE * 2.0), FISH + Vector3(-0.8 * k, -0.25 + 0.62 * sin(arc), 0.1 * k))
			(_fish.material_override as ShaderMaterial).set_shader_parameter("phase", 2.0 + t * 1.5)

	## The same animal as a few lines, for the mirror: metres along its way, metres up.
	func _limbs(d: Dictionary, q: Dictionary, place: PackedVector4Array, limb: PackedVector4Array, thick: PackedFloat32Array) -> void:
		var root: Transform3D = q["root"]
		var bones: Array[Transform3D] = q["bones"]
		var s: float = d["s"]
		var at: Vector2 = q["at"]
		var f: Vector2 = q["f"]
		place.append(Vector4(at.x, at.y, f.x, f.y))
		var flat := func(p: Vector3) -> Vector2: return Vector2(p.z * s, root.origin.y + p.y * s)
		var pts: Array = [[bones[0] * (Vector3(0, 1.4, -0.7) - HIP), bones[0] * (Vector3(0, 1.36, 0.0) - HIP), 0.25], [bones[0] * (Vector3(0, 1.36, 0.1) - HIP), bones[0] * (Vector3(0, 1.4, 0.5) - HIP), 0.31], [bones[1].origin, bones[2].origin, 0.22], [bones[2].origin, bones[4].origin, 0.13], [bones[4].origin, q["nose"], 0.085]]
		var feet: Array[Vector3] = q["feet"]
		for i: int in 4:
			pts.append([bones[5 + i * 2].origin, bones[6 + i * 2].origin, 0.08])
			pts.append([bones[6 + i * 2].origin, feet[i], 0.04])
		for p: Array in pts:
			var a: Vector2 = flat.call(p[0])
			var b: Vector2 = flat.call(p[1])
			limb.append(Vector4(a.x, a.y, b.x, b.y))
			thick.append(float(p[2]) * s)

	## The strongest rings of this second; the shader fades each in and out by its age.
	func _ring_now(t: float) -> void:
		var on: Array[Vector4] = []
		for q: Vector4 in _rings:
			if t > q.z and t < q.z + 8.0:
				on.append(q)
		on.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w * exp(-(t - a.z) * 0.45) > b.w * exp(-(t - b.z) * 0.45))
		on.resize(12)
		_lake.set_shader_parameter("rings", PackedVector4Array(on))
