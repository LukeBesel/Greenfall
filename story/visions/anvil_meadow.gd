extends RefCounted
## Anvil's first vision: Stillwater before the towers. Red meadows roll down to a round, still lake
## (its basins stand there today), the wind goes through the grass in long waves, cloud shadows cross
## the hills, and out of a flock of white wading birds two take off towards the suns.
## The lake mirrors for real: hills, trees and birds are drawn once more, upside down under the
## water, and the water itself is one thin clear sheet.

const LAND := "res://art/shaders/visions/anvil_meadow_land.gdshader"
const TREE := "res://art/shaders/visions/anvil_meadow_tree.gdshader"

const BEDS: Array = [["anvil_meadow_grass", -6.0, true], ["anvil_meadow_birds", -6.0, false], ["v_wind", -10.0, true]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([LAND, TREE, VisionKit.SKY, FloraKit.GLB, FloraKit.ATLAS])


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"anvil_meadow_grass": return StorySfx.wav(FaunaSounds.loopify(_grass(rng), 1.5), true)
		"anvil_meadow_birds": return StorySfx.wav(_birds(rng))
	return null


## Dry grass in the wind: a soft hiss that swells and falls as each wave goes by.
static func _grass(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(11.5 * StorySfx.RATE))
	var lo: float = 0.0
	var hi: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		lo += (n - lo) * 0.34
		hi += (lo - hi) * 0.09
		var g: float = 0.5 + 0.32 * sin(TAU * t / 5.0) + 0.18 * sin(TAU * t / 3.33 + 1.0)
		b[i] = (lo - hi) * (0.03 + 0.11 * g * g)
	return b


## Low, soft calls over the water, and the wing beats of the two that leave.
static func _birds(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(20 * StorySfx.RATE)
	for c: Array in [[2.6, 262.0, 0.05], [3.3, 247.0, 0.04], [5.9, 294.0, 0.06], [6.35, 277.0, 0.05], [11.2, 262.0, 0.03], [15.8, 233.0, 0.025]]:
		var f: float = c[1]
		StorySfx._v_call(b, float(c[0]), 0.42, [f * 0.94, f * 1.1, f], float(c[2]), 0.5, 0.31)
	for w: int in 2:
		var ph: float = 0.0
		var t: float = Set.LEAVE[w]
		while t < Set.LEAVE[w] + 6.0:
			var gone: float = (t - Set.LEAVE[w]) / 6.0
			var lp: float = 0.0
			for i: int in int(0.24 * StorySfx.RATE):
				var u: float = float(i) / (0.24 * StorySfx.RATE)
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.1
				b[int(t * StorySfx.RATE) + i] += lp * pow(sin(PI * u), 2.0) * 0.3 * pow(1.0 - gone, 1.6)
			ph += 1.0
			t += TAU / Set.BEAT
	return b


class Set extends VisionScenes.Stage:
	const MID := Vector2(0, -72)   # the lake
	const RAD := 48.0
	const RINGS: int = 56
	const SPOKES: int = 152
	const WIND := Vector2(-0.75, 0.66)
	const LEAVE: Array[float] = [6.6, 8.3]   # when the two take off
	const BEAT := 9.5                        # radians of wing beat a second
	const SUNK := 0.42                       # how deep they stand
	const SUN := Vector3(-0.2, 0.262, -1.0)
	const SUN2 := Vector3(0.03, 0.2, -1.0)
	var _noise := FastNoiseLite.new()
	var _mats: Array[ShaderMaterial] = []   # everything that reads the vision's second
	var _under := Node3D.new()              # the mirrored world
	var _v := PackedVector3Array()           # the hills' points and slopes
	var _n := PackedVector3Array()
	var _flock: MultiMesh
	var _stand: Array[Vector4] = []         # x, z, yaw, phase
	var _leaf: MultiMesh
	var _drift: Array[Vector4] = []
	var _rings: Array[MeshInstance3D] = []

	func _init() -> void:
		super()
		_rng.seed = 5
		_noise.seed = 12
		_noise.frequency = 0.0052
		_noise.fractal_octaves = 2
		_under.scale = Vector3(1, -1, 1)
		add_child(_under)
		ambient(Color(0.68, 0.74, 0.88), 0.6)
		fog(Color(0.78, 0.77, 0.82), 0.00065, 0.1)
		light_from(Vector3(-0.3, 0.52, -1.0), Color(1.0, 0.93, 0.8), 2.5)
		sun.directional_shadow_max_distance = 170.0
		env.adjustment_contrast = 1.1
		# The big renderers' film curve greys the reds more than the small one's.
		env.adjustment_saturation = 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.35
		env.tonemap_exposure = 1.1

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky]
		for k: int in 4:
			out.append(_heights.bind(k))
		out.append_array([_slopes.bind(0), _slopes.bind(1), _hills, _grass_near.bind(0), _grass_near.bind(1), _grass_mid.bind(0), _grass_mid.bind(1), _grass_mid.bind(2), _trees_a, _trees_b, _birds, _leaves])
		return out

	func _land(x: float, z: float) -> float:
		var o: float = Vector2(x - MID.x, z - MID.y).length() - RAD
		if o < 0.0:
			return o * 0.6
		var near: float = 5.4 * smoothstep(-6.0, 34.0, o) - 0.42
		var n: float = _noise.get_noise_2d(x, z)
		var roll: float = 2.2 * _noise.get_noise_2d(x * 5.0, z * 5.0) * smoothstep(3.0, 26.0, o)
		var far: float = smoothstep(26.0, 330.0, o)
		return near + roll + far * (10.0 + 52.0 * (0.5 + 0.5 * n)) + far * far * 26.0

	func _mat(path: String, params: Dictionary) -> ShaderMaterial:
		var m := VisionKit.mat(path, params)
		_mats.append(m)
		return m

	func _sky() -> void:
		var m := VisionKit.mat(VisionKit.SKY, {"sky_top": Color(0.17, 0.42, 0.76), "sky_mid": Color(0.44, 0.66, 0.88), "sky_low": Color(0.86, 0.86, 0.86), "sun_dir": SUN, "sun2_dir": SUN2,
			"sun_col": Color(1.0, 0.92, 0.76), "sun2_col": Color(1.0, 0.76, 0.56), "sun_power": 7.0, "sun_size": 0.026, "cloud": 0.5, "cloud_lit": Color(1.0, 0.98, 0.95), "cloud_dark": Color(0.7, 0.75, 0.84)})
		add_child(VisionKit.dome(m))
		var half := VisionKit.Soup.new()   # and the same sky in the water, without the half below it
		for i: int in 11:
			for k: int in 33:
				var up: float = PI * 0.5 * i / 10.0
				var a: float = TAU * k / 32.0
				half.vert(Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * 1400.0, Vector3.DOWN, Color.WHITE)
				if i > 0 and k > 0:
					var p: int = i * 33 + k
					half.tri(p, p - 1, p - 34)
					half.tri(p, p - 34, p - 33)
		_under.add_child(VisionKit.node(half.mesh(), m))
		var q := PlaneMesh.new()
		q.size = Vector2(110, 110)
		var w := StandardMaterial3D.new()
		w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		w.albedo_color = Color(0.09, 0.15, 0.18, 0.22)
		add_child(VisionKit.node(q, w, Vector3(MID.x, 0, MID.y)))

	## The ground is a fan of rings round the lake, tight at the shore: a round hole, no lake bed.
	func _spot(i: int, k: int) -> Vector2:
		var d: float = RAD - 0.4 + 900.0 * pow(float(i) / (RINGS - 1), 2.5)
		var a: float = TAU * k / SPOKES
		return MID + Vector2(sin(a), cos(a)) * d

	func _heights(part: int) -> void:
		for i: int in range(part * 14, (part + 1) * 14):
			for k: int in SPOKES + 1:
				var p: Vector2 = _spot(i, k)
				_v.append(Vector3(p.x, _land(p.x, p.y), p.y))

	func _slopes(part: int) -> void:
		var w: int = SPOKES + 1
		for i: int in range(part * 28, (part + 1) * 28):
			for k: int in w:
				var at: int = _n.size()
				var out_: Vector3 = _v[mini(i + 1, RINGS - 1) * w + k] - _v[maxi(i - 1, 0) * w + k]
				var round_: Vector3 = _v[at + 1 if k < SPOKES else i * w + 1] - _v[at - 1 if k > 0 else i * w + SPOKES - 1]
				_n.append(out_.cross(round_).normalized())

	func _hills() -> void:
		var idx := PackedInt32Array()
		var w: int = SPOKES + 1
		idx.resize((RINGS - 1) * SPOKES * 6)
		var at: int = 0
		for i: int in RINGS - 1:
			for k: int in SPOKES:
				var p: int = i * w + k
				for q: int in [p, p + 1, p + w, p + 1, p + w + 1, p + w]:
					idx[at] = q
					at += 1
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v
		arr[Mesh.ARRAY_NORMAL] = _n
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		add_child(VisionKit.node(m, _mat(LAND, {"part": 0})))
		_under.add_child(VisionKit.node(m, _mat(LAND, {"part": 0, "mirror": true})))

	## A tuft of arching blades, 1 m tall, some with a feathery seed head above them.
	func _tuft(blades: int, heads: int, bends: int, wide: float, seed_v: int) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var g := RandomNumberGenerator.new()
		g.seed = seed_v
		for b: int in blades + heads:
			var head: bool = b >= blades
			var yaw: float = g.randf_range(0, TAU)
			var out := Vector3(cos(yaw), 0, sin(yaw))
			var side := Vector3(-out.z, 0, out.x)
			var root: Vector3 = Vector3(g.randf_range(-1, 1), 0, g.randf_range(-1, 1)) * 0.3
			var tall: float = g.randf_range(1.05, 1.35) if head else g.randf_range(0.55, 1.0)
			var arch: float = g.randf_range(0.05, 0.16) if head else g.randf_range(0.12, 0.5)
			var tn: float = g.randf()
			var ph: float = g.randf()
			var wd: float = wide * (0.32 if head else g.randf_range(0.7, 1.2))
			var last: Array[int] = []
			for i: int in bends + 1:
				var u: float = float(i) / bends
				var p: Vector3 = root + out * arch * u * u + Vector3.UP * tall * (u - 0.12 * arch * u * u)
				var c := Color(u * tall * 0.9, tn, ph, 0.25 if head else 0.0)
				var hw: float = wd * (1.0 - u * u * (0.4 if head else 1.0))
				if i == bends and not head:
					var tip: int = s.vert(p, Vector3.UP, c)
					s.tri(last[0], last[1], tip)
					break
				var a0: int = s.vert(p - side * hw, Vector3.UP, c)
				var a1: int = s.vert(p + side * hw, Vector3.UP, c)
				if not last.is_empty():
					s.tri(last[0], last[1], a1)
					s.tri(last[0], a1, a0)
				last = [a0, a1]
			if head:   # the plume: small spikelets up the last quarter of the stem
				var top: Vector3 = root + out * arch + Vector3.UP * tall
				var many_: int = 16 if bends > 2 else 5
				for i: int in many_:
					var u: float = float(i) / many_
					var at: Vector3 = top + Vector3.UP * (u - 0.45) * 0.34 + out * (u - 0.45) * arch * 0.7
					var a: float = i * 2.4 + yaw
					var o := Vector3(cos(a), 0, sin(a))
					var ln: float = (0.06 if many_ > 5 else 0.085) * (1.0 - 0.55 * u)
					var c := Color(tall, tn, ph, 1.0)
					var q := Vector3(-o.z, 0, o.x) * (0.008 if many_ > 5 else 0.028)
					s.tri(s.vert(at - q, Vector3.UP, c), s.vert(at + q, Vector3.UP, c), s.vert(at + o * ln + Vector3.UP * ln * 1.25, Vector3.UP, c))
		return s.mesh()

	func _sow(mesh: ArrayMesh, spots: PackedVector3Array, low: float, high: float) -> void:
		var xfs: Array[Transform3D] = []
		for p: Vector3 in spots:
			var hgt: float = r(low, high) * lerpf(0.55, 1.0, p.z)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(hgt * 0.9 + 0.2, hgt, hgt * 0.9 + 0.2)), Vector3(p.x, _land(p.x, p.y) - 0.04, p.y)))
		var mi := VisionKit.many(mesh, _mat(LAND, {"part": 1}), xfs)
		mi.extra_cull_margin = 2.0
		add_child(mi)

	func _grass_near(part: int) -> void:
		var spots := PackedVector3Array()   # x, z, how tall
		while spots.size() < 520:
			var d: float = lerpf(1.6, 15.0, pow(_rng.randf(), 1.15))
			var x: float = r(-1, 1) * (2.0 + d * 0.95)
			var z: float = 1.5 - d
			var room: float = Vector2(x - clampf(x, -2.2, 1.6), z + 0.8 + x * 0.3).length()
			if room > 0.9:   # the camera's way stays free
				spots.append(Vector3(x, z, smoothstep(0.5, 2.2, room)))
		_sow(_tuft(13, 2 + part, 3, 0.016, 40 + part), spots, 0.55, 1.05)

	func _grass_mid(part: int) -> void:
		var spots := PackedVector3Array()   # x, z, how tall
		while spots.size() < 1000:
			var d: float = lerpf(12.0, 62.0, pow(_rng.randf(), 0.85))
			var x: float = r(-1, 1) * (3.0 + d * 0.92)
			var p := Vector2(x, 1.5 - d)
			if part == 2:   # a ring of it round the whole shore
				var a: float = r(0, TAU)
				p = MID + Vector2(sin(a), cos(a)) * (RAD + absf(r(-1, 1) * r(0, 1)) * 9.0 + 0.1)
			if p.distance_to(MID) > RAD:
				spots.append(Vector3(p.x, p.y, 1.0))
		_sow(_tuft(9, 2, 2, 0.032, 50 + part), spots, 0.6, 1.1)

	func _wood(nm: String, spots: Array[Vector4], glass: bool, shade: bool) -> void:   # x, z, size, yaw
		var xfs: Array[Transform3D] = []
		for s: Vector4 in spots:
			xfs.append(Transform3D(Basis(Vector3.UP, s.w).scaled(Vector3.ONE * s.z), Vector3(s.x, _land(s.x, s.y) - 0.15, s.y)))
		var atlas: Texture2D = load(FloraKit.ATLAS)
		var mi := VisionKit.many(FloraKit.mesh(nm), _mat(TREE, {"atlas": atlas}), xfs, PackedColorArray(), shade)
		add_child(mi)
		if glass:
			var dn := MultiMeshInstance3D.new()
			dn.multimesh = mi.multimesh
			dn.material_override = _mat(TREE, {"atlas": atlas, "mirror": true})
			dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_under.add_child(dn)

	func _trees_a() -> void:
		_wood("tree_oak_2", [Vector4(12.6, -17.5, 1.45, 0.6)], false, true)
		var by: Array[Vector4] = []
		for a: Array in [[-2.05, 7.0, 1.25], [-2.2, 12.0, 1.0], [-1.75, 9.0, 0.95], [-2.62, 8.0, 1.2], [2.5, 7.0, 1.35], [2.36, 13.0, 1.1], [2.62, 14.0, 0.9], [2.0, 9.0, 1.2], [1.8, 15.0, 1.3], [-1.45, 14.0, 1.1]]:
			var p: Vector2 = MID + Vector2(sin(float(a[0])), cos(float(a[0]))) * (RAD + float(a[1]))
			by.append(Vector4(p.x, p.y, a[2], r(0, TAU)))
		_wood("tree_oak_2", by, true, true)
		var bi: Array[Vector4] = []
		for i: int in 12:
			var a: float = [-2.35, 2.15, -1.6][i % 3] + r(-0.16, 0.16)
			var p: Vector2 = MID + Vector2(sin(a), cos(a)) * (RAD + r(5, 26))
			bi.append(Vector4(p.x, p.y, r(0.9, 1.4), r(0, TAU)))
		_wood("tree_birch_2", bi, true, true)

	func _trees_b() -> void:
		var far: Array[Vector4] = []
		for g: int in 24:   # in groves, with open hillside between them
			var d: float = lerpf(145.0, 480.0, pow(float(g) / 23.0, 1.2))
			var x: float = sin(g * 2.4) * d * 0.85
			var wide: float = r(9, 26)
			for i: int in int(wide * 0.45):
				far.append(Vector4(x + r(-1, 1) * wide * 1.4, -d + r(-1, 1) * wide * 0.7, r(0.8, 1.5), r(0, TAU)))
		_wood("tree_oak_2_lod", far, true, false)

	## A tall white wading bird, 1.5 m, looking along +z; the shader folds and beats the wings.
	func _bird() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var white := Color(0.86, 0.85, 0.82)
		var dark := Color(0.24, 0.17, 0.13)
		var R := Vector3.RIGHT
		s.loft([[Vector3(0, 0.76, -0.5), 0.03, 0.015], [Vector3(0, 0.8, -0.34), 0.07, 0.05], [Vector3(0, 0.86, -0.12), 0.115, 0.11], [Vector3(0, 0.93, 0.1), 0.11, 0.115], [Vector3(0, 0.99, 0.24), 0.055, 0.06]], R, 9, Vector2.ZERO, Vector2.ZERO, 0.0, white, true)
		var nb := Vector2(0.97, 0.2)
		s.loft([[Vector3(0, 0.95, 0.16), 0.06, 0.07], [Vector3(0, 1.07, 0.3), 0.036, 0.042], [Vector3(0, 1.2, 0.27), 0.028, 0.03], [Vector3(0, 1.33, 0.2), 0.024, 0.026], [Vector3(0, 1.45, 0.24), 0.026, 0.028], [Vector3(0, 1.49, 0.33), 0.034, 0.036], [Vector3(0, 1.47, 0.4), 0.018, 0.018]], R, 7, Vector2(1, 0), nb, 0.0, white, true)
		s.loft([[Vector3(0, 1.475, 0.39), 0.016, 0.017], [Vector3(0, 1.45, 0.5), 0.011, 0.011], [Vector3(0, 1.42, 0.63), 0.004, 0.004]], R, 5, Vector2(1, 0), nb, 0.0, Color(0.5, 0.24, 0.06), true)
		var hip := Vector2(0.8, -0.04)
		for sd: float in [-1.0, 1.0]:
			s.loft([[Vector3(0.05 * sd, 0.82, -0.04), 0.035, 0.045], [Vector3(0.055 * sd, 0.62, -0.02), 0.017, 0.019], [Vector3(0.055 * sd, 0.38, -0.05), 0.013, 0.014], [Vector3(0.055 * sd, 0.0, -0.01), 0.011, 0.012]], R, 5, Vector2(2, 0), hip, 0.0, dark, true)
			var last: Array[int] = []
			for i: int in 9:   # the wing, stretched out: leading edge, middle, trailing edge
				var u: float = i / 8.0
				var x: float = sd * (0.05 + 1.1 * u)
				var fore: float = 0.17 + 0.07 * sin(u * PI) - 0.24 * u * u
				var chord: float = 0.4 * (1.0 - pow(u, 3.0)) + 0.03
				var tip: Color = white.lerp(Color(0.6, 0.56, 0.55), smoothstep(0.62, 1.0, u))
				var row: Array[int] = []
				for k: int in 3:
					row.append(s.vert(Vector3(x, 0.98 + (0.025 if k == 1 else 0.0), fore - chord * k * 0.5), Vector3.UP, tip, Vector2(0.98, 0.17), Vector2(3, 0)))
				for k: int in 2:
					if i > 0:
						s.tri(last[k], last[k + 1], row[k + 1])
						s.tri(last[k], row[k + 1], row[k])
				last = row
		return s.mesh()

	func _birds() -> void:
		_stand = [Vector4(2.4, -31.5, 1.9, 0.0), Vector4(4.6, -34.0, 1.5, 1.3),   # the two that leave
			Vector4(-3.6, -29.5, -0.7, 2.2), Vector4(-1.6, -32.5, 0.9, 3.7), Vector4(-6.4, -33.5, 2.2, 0.8), Vector4(0.2, -38.0, -1.7, 5.1),
			Vector4(-9.5, -37.0, -0.4, 4.4), Vector4(7.2, -38.5, -1.3, 2.9), Vector4(-4.0, -42.0, 1.2, 1.9), Vector4(9.6, -45.0, 2.6, 0.3), Vector4(-13.0, -45.0, 1.0, 3.3)]
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in _stand.size():
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var mi := VisionKit.many(_bird(), _mat(LAND, {"part": 2}), xfs, cu, true)
		mi.custom_aabb = AABB(Vector3(-80, -2, -180), Vector3(160, 60, 180))
		_flock = mi.multimesh
		add_child(mi)
		var dn := MultiMeshInstance3D.new()
		dn.multimesh = _flock
		dn.material_override = _mat(LAND, {"part": 2, "mirror": true})
		dn.custom_aabb = mi.custom_aabb
		dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_under.add_child(dn)
		var tor := TorusMesh.new()   # the rings the two leave on the water
		tor.inner_radius = 0.96
		tor.outer_radius = 1.0
		tor.rings = 40
		tor.ring_segments = 3
		var feet: Array[Transform3D] = []   # and the small ones round the legs of those that stay
		for b: Vector4 in _stand.slice(2):
			for k: int in 2:
				feet.append(Transform3D(Basis.from_scale(Vector3(0.22 + 0.3 * k, 0.01, 0.22 + 0.3 * k)), Vector3(b.x, 0.01, b.y)))
		var pale := StandardMaterial3D.new()
		pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pale.albedo_color = Color(0.9, 0.93, 1.0, 0.35)
		add_child(VisionKit.many(tor, pale, feet))
		for i: int in 6:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var n := VisionKit.node(tor, m)
			_rings.append(n)
			add_child(n)

	func _leaves() -> void:
		var s := VisionKit.Soup.new()   # a small pointed leaf, folded along its rib
		var c := Color.WHITE
		var a: int = s.vert(Vector3(0, 0, -0.5), Vector3.UP, c)
		var b: int = s.vert(Vector3(0, 0, 0.5), Vector3.UP, c)
		s.tri(a, s.vert(Vector3(-0.27, 0.12, 0.05), Vector3(0.4, 0.9, 0), c), b)
		s.tri(a, b, s.vert(Vector3(0.27, 0.12, 0.05), Vector3(-0.4, 0.9, 0), c))
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 90:
			_drift.append(Vector4(r(0, 34), r(-19, -3), r(-1.0, 6.0), r(0, TAU)))
			xfs.append(Transform3D())
			cu.append(Color(0.55, 0.05, 0.03).lerp(Color(0.7, 0.22, 0.05), _rng.randf()))
		var mi := VisionKit.many(s.mesh(), _mat(LAND, {"part": 3}), xfs, cu)
		mi.custom_aabb = AABB(Vector3(-30, -5, -40), Vector3(60, 30, 60))
		_leaf = mi.multimesh
		add_child(mi)

	## Where a leaving bird is s seconds after its first step.
	func _flight(i: int, s: float) -> Vector3:
		var from := Vector3(_stand[i].x, 0, _stand[i].y)
		var u: float = maxf(s, 0.0)
		u = u * u / (u + 2.4) * 0.092   # it gathers way slowly
		var a: Vector3 = from + Vector3(17, 0.6, -13)
		var b := Vector3(19, 8, -52) + Vector3(3, -2, 5) * i
		var c := Vector3(-25, 17.5, -66) + Vector3(5, -3.5, 7) * i
		return from.bezier_interpolate(a, b, c, u)

	func tick(t: float) -> void:
		var u: float = glide(t)
		var eye := Vector3(lerpf(-2.0, 1.4, u), 0, lerpf(1.2, -2.2, u))
		eye.y = _land(0.0, 0.0) + lerpf(1.25, 2.6, u)
		view(eye, Vector3(lerpf(-4.0, -1.0, u), lerpf(3.2, 3.0, u), -60.0), 50.0)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("now", t)
		if _flock:
			for i: int in _stand.size():
				_pose(i, t)
		for i: int in _rings.size():
			@warning_ignore("integer_division")
			var w: int = i / 3
			var s: float = t - LEAVE[w] - 0.5 - (i % 3) * 0.75
			var n: MeshInstance3D = _rings[i]
			n.visible = s > 0.0 and s < 6.0
			if n.visible:
				var p: Vector3 = _flight(w, 0.5 + (i % 3) * 0.75)
				n.transform = Transform3D(Basis.from_scale(Vector3(0.3 + s * 0.75, 0.01, 0.3 + s * 0.75)), Vector3(p.x, 0.012, p.z))
				(n.material_override as StandardMaterial3D).albedo_color = Color(0.92, 0.95, 1.0, 0.4 * smoothstep(0.0, 0.5, s) * (1.0 - smoothstep(1.5, 6.0, s)))
		if _leaf:
			for i: int in _drift.size():
				var d: Vector4 = _drift[i]
				var go: float = fposmod(d.x + t * (1.5 + 0.35 * sin(d.w)), 34.0)
				var p := Vector3(19.0 - go, 6.3 + d.z - go * 0.13 + 0.35 * sin(t * 1.3 + d.w), d.y + go * 0.28 + 0.4 * sin(t * 0.9 + d.w * 2.0))
				var b := Basis(Vector3(sin(d.w), 0.4, cos(d.w)).normalized(), t * (1.4 + 0.8 * sin(d.w * 3.0)) + d.w)
				_leaf.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.13 + 0.05 * sin(d.w * 5.0))), p))

	func _pose(i: int, t: float) -> void:
		var b: Vector4 = _stand[i]
		var s: float = t - LEAVE[i] if i < 2 else -1.0
		if s <= 0.0:   # still, but for a slow turn and now and then a look into the water
			var near: float = smoothstep(-1.6, 0.0, s) if i < 2 else 0.0
			var dip: float = smoothstep(0.55, 0.95, sin(t * 0.42 + b.w)) * 1.5 * (1.0 - near)
			var yaw: float = b.z + 0.25 * sin(t * 0.21 + b.w)
			if i < 2:
				yaw = lerp_angle(yaw, _heading(i), near)
			_flock.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (1.6 + 0.14 * sin(b.w * 3.0))), Vector3(b.x, -SUNK, b.y)))
			_flock.set_instance_custom_data(i, Color(0, 0.0, 0.0, dip))
			return
		var p: Vector3 = _flight(i, s)
		var way: Vector3 = _flight(i, s + 0.1) - p
		var turn: float = angle_difference(atan2(way.x, way.z), atan2(_flight(i, s + 0.6).x - _flight(i, s + 0.5).x, _flight(i, s + 0.6).z - _flight(i, s + 0.5).z))
		var bs := Basis.looking_at(-way, Vector3.UP) * Basis(Vector3.BACK, clampf(-turn * 2.0, -0.45, 0.45))
		var up: float = smoothstep(0.4, 2.2, s)
		p.y += (1.0 - up) * absf(sin(s * 6.0)) * 0.08 - SUNK * (1.0 - up) + up * 0.7
		_flock.set_instance_transform(i, Transform3D(bs.scaled(Vector3.ONE * (1.6 + 0.14 * sin(b.w * 3.0))), p))
		_flock.set_instance_custom_data(i, Color(s * BEAT, smoothstep(0.0, 0.55, s), up, 0.0))

	func _heading(i: int) -> float:
		var way: Vector3 = _flight(i, 0.2) - _flight(i, 0.0)
		return atan2(way.x, way.z)
