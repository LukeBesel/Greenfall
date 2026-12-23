extends RefCounted
## "The reef awake": the oldest vision of Tidewell, Coral Reach before anyone came. A warm night
## under water: moonlight, then the reef's own light, spreading from the foot of the tall coral
## pinnacle the Reef Beacon will one day stand on, up to its crown. A ray comes over to look.
## The corals are the ones of the game's reef garden (sites.gd): staghorn, brain, table and tubes.

const CORAL := "res://art/shaders/visions/tidewell_reef_coral.gdshader"
const DRIFT := "res://art/shaders/visions/tidewell_reef_drift.gdshader"

const BEDS: Array = [["v_deep", -19.0, true], ["tidewell_reef_breath", -18.0, false], ["tidewell_reef_shrimps", -4.0, true]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([CORAL, DRIFT, VisionKit.SURFACE, VisionKit.SHAFT])


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"tidewell_reef_breath": return StorySfx.wav(_breath())
		"tidewell_reef_shrimps": return StorySfx.wav(FaunaSounds.loopify(_shrimps(rng), 0.5), true)
	return null


## The reef's light, heard: soft low tones that swell and sink with it, one more as each colour wakes.
static func _breath() -> PackedFloat32Array:
	var n: int = 20 * StorySfx.RATE
	var b := PackedFloat32Array()
	b.resize(n)
	# Hz, first heard (s), loudness, slow beat (Hz)
	for v: Array in [[98.0, 0.6, 0.3, 0.11], [146.8, 2.4, 0.24, 0.17], [220.0, 5.0, 0.15, 0.13], [329.6, 8.0, 0.085, 0.19], [493.9, 11.0, 0.04, 0.23]]:
		var w: float = TAU * float(v[0]) / StorySfx.RATE
		var from: float = v[1]
		for i: int in range(int(from * StorySfx.RATE), n):
			var t: float = float(i) / StorySfx.RATE
			var env: float = smoothstep(from, from + 4.0, t) * (1.0 - smoothstep(16.5, 19.8, t)) * (0.72 + 0.28 * sin(0.8 * t - 1.0))
			b[i] += (sin(w * i) + 0.6 * sin(w * 1.0035 * i + float(v[3]) * 9.0)) * env * float(v[2]) * (0.85 + 0.15 * sin(TAU * float(v[3]) * t))
	return b


## A living reef at night: a thin, far crackle of small claws, now near, now away.
static func _shrimps(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(7.5 * StorySfx.RATE))
	for k: int in 420:
		var at: int = int(rng.randf_range(0.0, 7.45) * StorySfx.RATE)
		var near: float = pow(rng.randf(), 5.0)
		var f: float = TAU * rng.randf_range(1500.0, 3600.0) / StorySfx.RATE
		var amp: float = 0.02 + 0.13 * near
		for i: int in mini(200, b.size() - at):
			b[at + i] += sin(f * i) * exp(-i * 0.035) * minf(i * 0.12, 1.0) * amp
	return b


class Set extends VisionScenes.Stage:
	const TOP := 13.0
	const WATER := Color(0.012, 0.062, 0.105)
	const SPIRE := Vector3(3.0, 0.0, -14.5)
	const SPIRE_H := 9.0
	const FROM := Vector3(0.8, 0.2, -11.5)  # where the light begins
	const TEAL := Color(0.05, 0.86, 0.72)
	const VIOLET := Color(0.5, 0.2, 1.0)
	const AMBER := Color(1.0, 0.6, 0.16)

	const FAR := 10  # added to a kind: its plainer mesh, for those a long way off
	const FAR_Z := -8.0
	enum { STAG, STAG_B, TABLE, TUBES, FAN, WHIP, BRAIN, ANEMONE }
	var _spots: Dictionary = {}   # kind -> Array[Transform3D]
	var _tones: Dictionary = {}   # kind -> PackedColorArray
	var _halos: Array[Transform3D] = []
	var _halo_c := PackedColorArray()
	var _mats: Array[ShaderMaterial] = []
	var _fish: Array[Vector4] = []
	var _shoal: MultiMeshInstance3D
	var _jellies: MultiMeshInstance3D
	var _drift: Array[Dictionary] = []
	var _ray: MeshInstance3D
	var _lamps: Array[OmniLight3D] = []
	var _haze: float = 0.2  # how strong the halos are
	var _net: float = 0.45  # and the moonlight the waves draw on the bottom

	func _init() -> void:
		super()
		_rng.seed = 404
		ambient(Color(0.2, 0.42, 0.62), 0.8)
		fog(WATER, 0.034, 0.12)
		env.background_color = WATER
		light_from(Vector3(-0.3, 1.0, -0.42), Color(0.56, 0.8, 1.0), 2.1)
		sun.directional_shadow_max_distance = 34.0
		env.adjustment_saturation = 1.2
		env.adjustment_contrast = 1.06
		env.tonemap_exposure = 1.2
		# Forward+ and Mobile add light before the tone curve, not after it: the same night comes
		# out paler and milky there, so it gets less of everything but colour.
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			ambient(Color(0.1, 0.34, 0.7), 0.2)
			sun.light_energy = 0.75
			env.tonemap_exposure = 0.92
			env.adjustment_saturation = 1.36
			env.adjustment_contrast = 1.2
			env.glow_intensity = 0.4
			_haze = 0.055
			_net = 0.1

	func steps() -> Array[Callable]:
		return [_ground, _spire, _plan, _staghorn, _staghorn_b, _far_stags, _tables, _tubes, _fans, _whips, _brains, _anemones, _the_ray, _small, _jelly, _water, _light, _specks]

	func _coral(kind: int, more: Dictionary = {}) -> ShaderMaterial:
		var m := VisionKit.mat(CORAL, {"kind": kind, "from": VisionScenes.LIFT + FROM, "net_gain": _net})
		for k: String in more:
			m.set_shader_parameter(k, more[k])
		_mats.append(m)
		return m

	## How far a point is from the sandy way between the banks.
	func _side(x: float, z: float) -> float:
		return absf(x - 1.7 * sin(z * 0.27 + 0.2) - 0.2)

	func _floor(x: float, z: float) -> float:
		var s: float = _side(x, z)
		var bank: float = smoothstep(1.2, 8.5, s)
		return -0.5 + 2.7 * bank + (0.45 * sin(x * 0.9 + z * 0.35) * cos(z * 0.62) + 0.2 * sin(x * 1.9 - z * 1.3)) * smoothstep(0.8, 3.0, s) + 1.3 * smoothstep(-12.0, -36.0, z)

	func _ground() -> void:
		var mesh := VisionKit.ground(60.0, 40, _floor, Vector2(0, -24))
		var arr: Array = mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c := PackedColorArray()
		c.resize(v.size())
		for i: int in v.size():
			c[i] = Color(0, 1, 0, 1.0 - smoothstep(0.2, 1.9, _side(v[i].x, v[i].z)))
		arr[Mesh.ARRAY_COLOR] = c
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		add_child(VisionKit.node(am, _coral(2)))

	## A point on the pinnacle: angle, 0 foot .. 1 crown.
	func _spire_at(a: float, u: float) -> Vector3:
		var r: float = lerpf(3.3, 0.85, pow(u, 0.62)) + 0.5 * exp(-pow((u - 0.72) / 0.12, 2.0)) - 0.35 * exp(-pow((u - 0.52) / 0.1, 2.0))
		r *= 1.0 + 0.16 * sin(a * 3.0 + u * 7.0) + 0.1 * sin(a * 5.0 - u * 13.0 + 1.0)
		r *= sqrt(1.0 - pow(maxf(u - 0.86, 0.0) / 0.14, 2.0))
		return SPIRE + Vector3(cos(a) * r + 0.5 * sin(u * 3.0), -0.8 + u * SPIRE_H, sin(a) * r)

	func _spire() -> void:
		var s := VisionKit.Soup.new()
		const AROUND: int = 26
		const RINGS: int = 26
		for j: int in RINGS + 1:
			for i: int in AROUND + 1:
				var a: float = TAU * i / AROUND
				var u: float = float(j) / RINGS
				s.vert(_spire_at(a, u), _spire_out(a, u), Color(0, 1, 0, 0))
		for j: int in RINGS:
			for i: int in AROUND:
				var p: int = j * (AROUND + 1) + i
				s.tri(p, p + 1, p + AROUND + 2)
				s.tri(p, p + AROUND + 2, p + AROUND + 1)
		add_child(VisionKit.node(s.mesh(), _coral(2), Vector3.ZERO, true))

	func _spire_out(a: float, u: float) -> Vector3:
		var q: float = minf(u, 0.985)
		var n: Vector3 = (_spire_at(a, q + 0.01) - _spire_at(a, q)).cross(_spire_at(a + 0.05, q) - _spire_at(a - 0.05, q))
		return n.normalized()

	## Where every colony stands. Neighbours share a colour more often than not.
	func _plan() -> void:
		for k: int in ANEMONE + 1 + FAR:
			_spots[k] = [] as Array[Transform3D]
			_tones[k] = PackedColorArray()
		# The near ones by hand: they frame the picture.
		for g: Array in [
			# kind, x, z, size, hue, turn
			[FAN, -3.5, 0.9, 1.25, 0.42, 0.5], [STAG, -2.7, -0.6, 1.15, 0.05, 1.0], [BRAIN, -1.9, -0.9, 0.62, 0.9, 0.0], [TUBES, -3.0, -1.9, 1.1, 0.95, 0.4],
			[ANEMONE, 1.75, -0.4, 0.95, 0.5, 0.0], [BRAIN, 2.7, -0.5, 0.9, 0.1, 1.2], [STAG_B, 3.6, -0.2, 1.2, 0.48, 2.0], [TABLE, 4.2, -2.6, 1.35, 0.5, 0.3],
			[WHIP, 3.3, -1.9, 1.1, 0.95, 0.0], [ANEMONE, -1.6, -2.6, 0.7, 0.12, 0.0], [FAN, 5.4, -4.6, 1.5, 0.92, -0.4], [ANEMONE, 1.6, -3.6, 0.6, 0.95, 0.0],
			[FAN, -4.6, -5.6, 1.4, 0.1, 0.35], [STAG, 2.6, -6.0, 1.0, 0.95, 0.0], [BRAIN, -2.7, -5.4, 1.1, 0.5, 2.2],
		]:
			_stand(int(g[0]), Vector3(g[1], _floor(g[1], g[2]) - 0.06, g[2]), Vector3.UP, float(g[3]), float(g[4]), float(g[5]))
		var z: float = 1.0
		while z > -38.0:
			var step_x: float = 1.05 + absf(z) * 0.045
			var x: float = -(7.0 + absf(z) * 0.72)
			while x < 7.0 + absf(z) * 0.72:
				var px: float = x + r(-0.45, 0.45)
				var pz: float = z + r(-0.45, 0.45)
				x += step_x
				var sd: float = _side(px, pz)
				if sd < r(0.5, 1.5) or (pz > -3.4 and absf(px) < 5.4) or Vector2(px - SPIRE.x, pz - SPIRE.z).length() < 2.9:
					continue
				var pick: float = r(0.0, 1.0)
				var k: int = STAG if pick < 0.24 else STAG_B if pick < 0.44 else TABLE if pick < 0.56 else BRAIN if pick < 0.74 else TUBES if pick < 0.83 else FAN if pick < 0.92 else WHIP if pick < 0.96 else ANEMONE
				_stand(k, Vector3(px, _floor(px, pz) - 0.08, pz), Vector3.UP, r(0.7, 1.45), _tone(px, pz), r(0, TAU) if k != FAN else r(-0.6, 0.6))
			z -= 1.0 + absf(z) * 0.036
		# Up the pinnacle, thicker towards the crown.
		for i: int in 114:
			var u: float = pow(r(0.0, 1.0), 0.8) * 0.97
			var a: float = i * 2.4 + r(-0.3, 0.3)
			var o: Vector3 = _spire_out(a, u)
			if o.z < -0.35:
				continue  # nobody sees the far side
			var pick: float = r(0.0, 1.0)
			var k: int = STAG_B if u > 0.86 else STAG_B if pick < 0.3 else TABLE if pick < 0.5 else FAN if pick < 0.68 else BRAIN if pick < 0.85 else TUBES
			_stand(k, _spire_at(a, u) - o * 0.08, (o + Vector3.UP * 0.9).normalized(), r(0.6, 1.1), lerpf(_tone(a * 3.0, u * 20.0), 0.95, smoothstep(0.6, 0.9, u)), r(0, TAU))

		for i: int in 22:  # and small new ones on the bare rock close by
			var x: float = r(-5.0, 5.5)
			var pz: float = r(-4.5, 0.8)
			if _side(x, pz) > 0.9:
				_stand((STAG_B if i % 3 else BRAIN) + FAR, Vector3(x, _floor(x, pz) - 0.03, pz), Vector3.UP, r(0.22, 0.42), _tone(x, pz), r(0, TAU))
		_halos.append(Transform3D(Basis().scaled(Vector3.ONE * 3.2), SPIRE + Vector3(0.1, SPIRE_H - 0.6, 0.8)))
		_halo_c.append(Color(AMBER.r, AMBER.g, AMBER.b, 0.3))

	## Mostly teal, then violet, with amber here and there.
	func _tone(x: float, z: float) -> float:
		var n: float = sin(x * 0.42 + 1.0) * cos(z * 0.37) + r(-0.75, 0.75)
		return r(0.0, 0.2) if n < 0.15 else r(0.42, 0.55) if n < 0.75 else r(0.86, 1.0)

	func _stand(k: int, at: Vector3, grow: Vector3, size: float, tone: float, turn: float) -> void:
		var lean := Vector3(grow.x + r(-0.1, 0.1), grow.y, grow.z + r(-0.1, 0.1)).normalized()
		if at.z < FAR_Z and k in [STAG, STAG_B, TABLE, TUBES, FAN, BRAIN]:
			k += FAR
		var b := Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, turn)
		(_spots[k] as Array[Transform3D]).append(Transform3D(b.scaled(Vector3.ONE * size), at))
		var cc: PackedColorArray = _tones[k]
		cc.append(Color(tone, r(0, 1), r(0.6, 1.1), r(0, 1)))
		_tones[k] = cc
		if _rng.randf() < 0.42:
			var c: Color = TEAL if tone < 0.3 else VIOLET if tone < 0.7 else AMBER
			_halos.append(Transform3D(Basis().scaled(Vector3.ONE * size * r(1.3, 2.2)), at + lean * size * 0.6))
			_halo_c.append(Color(c.r, c.g, c.b, r(0, 1)))

	## VisionKit.many with a white of its own for each: without it the Compatibility renderer takes
	## the mesh's painted colours away from instances that carry custom data.
	static func _lots(mesh: Mesh, m: Material, xfs: Array[Transform3D], custom: PackedColorArray, shadow: bool = false) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, custom[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	func _grow(k: int, mesh: Mesh, m: ShaderMaterial) -> void:
		var xfs: Array[Transform3D] = _spots[k]
		add_child(_lots(mesh, m, xfs, _tones[k], k < FAR))

	## A round stem through points, thinner or thicker as `rad` says; glow and sway from foot to tip.
	static func _stem(s: VisionKit.Soup, pts: PackedVector3Array, rad: PackedFloat32Array, sides: int, tip_a: float, tip_b: float, sway_a: float, sway_b: float, fold: float = 0.0) -> void:
		var first: int = s.v.size()
		var last: int = pts.size() - 1
		var x := Vector3.RIGHT
		var along: float = 0.0
		for i: int in last + 1:
			var dir: Vector3 = (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]).normalized()
			x = (x - dir * x.dot(dir)).normalized() if absf(x.dot(dir)) < 0.95 else dir.cross(Vector3.BACK).normalized()
			var y: Vector3 = dir.cross(x)
			var u: float = float(i) / last
			if i > 0:
				along += pts[i].distance_to(pts[i - 1])
			var c := Color(lerpf(sway_a, sway_b, u), clampf(0.45 + pts[i].y * 1.3, 0.0, 1.0), lerpf(tip_a, tip_b, u), 0.0)
			for k: int in sides + 1:
				var a: float = TAU * k / sides
				var o: Vector3 = x * cos(a) + y * sin(a)
				s.vert(pts[i] + o * rad[i], o, c, Vector2(float(k) / sides, along), Vector2(fold, 0))
		for i: int in last:
			for k: int in sides:
				var p: int = first + i * (sides + 1) + k
				s.tri(p, p + 1, p + sides + 2)
				s.tri(p, p + sides + 2, p + sides + 1)

	func _fork(s: VisionKit.Soup, rng: RandomNumberGenerator, a: Vector3, dir: Vector3, ln: float, rad: float, depth: int, deep: int, spread: float, sides: int) -> void:
		var b: Vector3 = a + dir * ln
		var thin: float = rad * 0.8
		var g0: float = pow(1.0 - float(depth + 1) / (deep + 1), 1.6)
		var g1: float = pow(1.0 - float(depth) / (deep + 1), 1.6)
		if depth > 0:
			_stem(s, PackedVector3Array([a, b + dir * thin * 0.4]), PackedFloat32Array([rad, thin]), sides, g0, g1, 0.0, 0.0)
		else:
			_stem(s, PackedVector3Array([a, b, b + dir * thin * 0.7]), PackedFloat32Array([rad, thin * 0.75, 0.002]), sides, g0, 1.0, 0.0, 0.0)
			return
		for f: int in 2 if depth != deep - 1 else 3:
			var nd := (dir + Vector3(rng.randf_range(-spread, spread), 0.28, rng.randf_range(-spread, spread))).normalized()
			_fork(s, rng, b - dir * thin * 0.3, nd, ln * rng.randf_range(0.68, 0.86), thin, depth - 1, deep, spread, sides)

	func _stag_mesh(seed_v: int, stems: int, ln: float, rad: float, spread: float, deep: int = 3, sides: int = 4) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		for k: int in stems:
			var a: float = TAU * (k + rng.randf_range(-0.3, 0.3)) / stems
			var out := Vector3(cos(a), 0, sin(a))
			_fork(s, rng, out * 0.12, (out * 0.75 + Vector3.UP * rng.randf_range(0.6, 1.2)).normalized(), ln, rad, deep, deep, spread, sides)
		return s.mesh()

	func _staghorn() -> void:
		_grow(STAG, _stag_mesh(5, 6, 0.36, 0.06, 0.75), _coral(0))

	func _staghorn_b() -> void:  # a tighter, finer bush
		_grow(STAG_B, _stag_mesh(17, 7, 0.25, 0.05, 0.5), _coral(0))

	func _far_stags() -> void:
		_grow(STAG + FAR, _stag_mesh(5, 5, 0.5, 0.06, 0.75, 2, 3), _coral(0))
		_grow(STAG_B + FAR, _stag_mesh(17, 5, 0.33, 0.055, 0.5, 2, 3), _coral(0))

	func _tables() -> void:
		_table(TABLE, 22)
		_table(TABLE + FAR, 14)

	## Plates on a stalk, their rims alight.
	func _table(kind: int, around: int) -> void:
		var s := VisionKit.Soup.new()
		_stem(s, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.02, 0.3, 0), Vector3(0.05, 0.62, 0)]), PackedFloat32Array([0.2, 0.11, 0.24]), 9, 0.0, 0.1, 0.0, 0.0)
		for t: Array in [[Vector3(0.05, 0.6, 0), 0.95, 0.0], [Vector3(-0.3, 0.42, 0.25), 0.55, 2.0], [Vector3(0.3, 0.82, -0.15), 0.5, 4.0]]:
			var at: Vector3 = t[0]
			var first: int = s.v.size()
			for face: float in [1.0, -1.0] if kind == TABLE else [1.0]:
				for j: int in 6:
					for i: int in around + 1:
						var a: float = TAU * (i % around) / around
						var u: float = j / 5.0
						var rr: float = float(t[1]) * u * (1.0 + 0.12 * sin(a * 3.0 + float(t[2])) + 0.07 * sin(a * 7.0 + float(t[2]) * 2.0) + 0.05 * sin(a * 13.0))
						var y: float = 0.17 * u * u * float(t[1]) + 0.025 * sin(a * 7.0) * u + (0.018 if face > 0.0 else -0.03) * (1.0 - u * 0.8)
						s.vert(at + Vector3(cos(a) * rr, y, sin(a) * rr), Vector3(-cos(a) * 0.3 * u, face, -sin(a) * 0.3 * u).normalized(), Color(0, 1.0 if face > 0.0 else 0.4, pow(u, 5.0) * 0.9, 0), Vector2(float(i) / around, u * float(t[1])))
				for j: int in 5:
					for i: int in around:
						var p: int = first + (0 if face > 0.0 else 6 * (around + 1)) + j * (around + 1) + i
						s.tri(p, p + 1, p + around + 2)
						s.tri(p, p + around + 2, p + around + 1)
		_grow(kind, s.mesh(), _coral(0, {"ribs": 34.0}))

	## Tube sponges: open pipes, brightest at the mouth.
	func _tubes() -> void:
		_tube(TUBES, 10)
		_tube(TUBES + FAR, 6)

	func _tube(kind: int, sides: int) -> void:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 8
		for k: int in 8:
			var a: float = k * 2.4
			var o := Vector3(cos(a), 0, sin(a)) * (0.06 + 0.055 * k)
			var h: float = rng.randf_range(0.45, 1.15) * (1.15 - 0.07 * k)
			var d: Vector3 = Vector3(o.x * 0.8, 1.0, o.z * 0.8).normalized()
			var w: float = rng.randf_range(0.075, 0.11)
			_stem(s, PackedVector3Array([o - d * 0.1, o + d * h * 0.4, o + d * h * 0.85, o + d * h]), PackedFloat32Array([w * 0.75, w * 0.9, w * 1.25, w * 1.2]), sides, 0.0, 0.75, 0.0, 0.0)
			_stem(s, PackedVector3Array([o + d * h, o + d * (h - 0.03), o + d * h * 0.6]), PackedFloat32Array([w * 1.2, w * 0.85, w * 0.7]), sides, 1.0, 0.25, 0.0, 0.0)
		_grow(kind, s.mesh(), _coral(0, {"ribs": 11.0}))

	## Sea fans: one flat, finely forked net that leans with the water.
	func _fans() -> void:
		_fan(FAN, 6)
		_fan(FAN + FAR, 5)

	func _fan(kind: int, deep: int) -> void:
		var s := VisionKit.Soup.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for k: int in 5:
			_fan_fork(s, rng, Vector3(0, -0.05, 0), (k - 2) * 0.36, 0.3, 0.026, deep, deep)
		_grow(kind, s.mesh(), _coral(0, {"sway": 0.12, "dots": 2.0}))

	func _fan_fork(s: VisionKit.Soup, rng: RandomNumberGenerator, a: Vector3, lean: float, ln: float, w: float, depth: int, deep: int) -> void:
		var d := Vector3(sin(lean), cos(lean), 0)
		var b: Vector3 = a + d * ln + Vector3(0, 0, rng.randf_range(-0.012, 0.012))
		var sd := Vector3(d.y, -d.x, 0)
		var g: float = 1.0 - float(depth) / deep
		var c0 := Color(a.y * a.y * 0.5, 0.9, g * 0.7, 0)
		var c1 := Color(b.y * b.y * 0.5, 1.0, minf(g + 0.17, 1.0) * 0.8, 0)
		var w1: float = maxf(w * 0.78, 0.007)
		var p: int = s.vert(a - sd * w, (Vector3.BACK - sd * 0.7).normalized(), c0, Vector2(0, a.y))
		s.vert(a + sd * w, (Vector3.BACK + sd * 0.7).normalized(), c0, Vector2(1, a.y))
		s.vert(b + sd * w1, (Vector3.BACK + sd * 0.7).normalized(), c1, Vector2(1, b.y))
		s.vert(b - sd * w1, (Vector3.BACK - sd * 0.7).normalized(), c1, Vector2(0, b.y))
		s.tri(p, p + 1, p + 2)
		s.tri(p, p + 2, p + 3)
		if depth == 0:
			return
		for f: float in [-1.0, 1.0]:
			_fan_fork(s, rng, b, lean * 0.93 + f * rng.randf_range(0.12, 0.34), ln * rng.randf_range(0.66, 0.9), w1, depth - 1, deep)

	## Tall soft whips that bend slowly.
	func _whips() -> void:
		var s := VisionKit.Soup.new()
		for k: int in 9:
			var a: float = k * 2.4
			var o := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.03 * k)
			var h: float = 1.9 - 0.11 * k
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for i: int in 8:
				var u: float = i / 7.0
				pts.append(o + Vector3(o.x * 2.2 * u * u, h * u, o.z * 2.2 * u * u) + Vector3(sin(u * 4.0 + k), 0, cos(u * 3.0 + k)) * 0.07 * u)
				rad.append(lerpf(0.026, 0.012, u) if i < 7 else 0.002)
			_stem(s, pts, rad, 5, 0.15, 1.0, 0.0, 2.2)
		_grow(WHIP, s.mesh(), _coral(0, {"sway": 0.1, "dots": 3.0}))

	func _brains() -> void:
		_brain(BRAIN, 24, 12)
		_brain(BRAIN + FAR, 12, 8)

	func _brain(kind: int, around: int, rows: int) -> void:
		var s := VisionKit.Soup.new()
		for j: int in rows + 1:
			for i: int in around + 1:
				var a: float = TAU * (i % around) / around
				var e: float = PI * 0.62 * j / rows
				var rr: float = 1.0 + 0.07 * sin(a * 2.0 + e * 2.0) + 0.05 * sin(a * 3.0 - e * 4.0)
				var d := Vector3(sin(e) * cos(a), cos(e), sin(e) * sin(a))
				s.vert(Vector3(d.x * 0.62, d.y * 0.5 + 0.08, d.z * 0.62) * rr, (d * Vector3(1.0, 1.3, 1.0)).normalized(), Color(0, smoothstep(-0.6, 0.5, d.y), 0, 0))
		for j: int in rows:
			for i: int in around:
				var p: int = j * (around + 1) + i
				s.tri(p, p + 1, p + around + 2)
				s.tri(p, p + around + 2, p + around + 1)
		_grow(kind, s.mesh(), _coral(1))

	## Anemones: arms that open as the light reaches them.
	func _anemones() -> void:
		var s := VisionKit.Soup.new()
		_stem(s, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, 0.14, 0), Vector3(0, 0.26, 0), Vector3(0, 0.28, 0)]), PackedFloat32Array([0.26, 0.2, 0.27, 0.02]), 14, 0.0, 0.3, 0.0, 0.0)
		for k: int in 38:
			var u: float = sqrt((k + 0.5) / 38.0)
			var a: float = k * 2.39996
			var out := Vector3(cos(a), 0, sin(a))
			var foot: Vector3 = out * u * 0.25 + Vector3(0, 0.25, 0)
			var ln: float = 0.34 + 0.1 * sin(k * 5.0)
			var pts := PackedVector3Array()
			for i: int in 5:
				var t: float = i / 4.0
				pts.append(foot + out * ln * u * 1.15 * t + Vector3(0, ln * (t * (1.15 - 0.5 * u) - 0.45 * u * t * t), 0))
			_stem(s, pts, PackedFloat32Array([0.022, 0.019, 0.016, 0.02, 0.008]), 4, 0.1, 1.0, 0.0, 1.0, 1.0)
		_grow(ANEMONE, s.mesh(), _coral(0, {"sway": 0.07, "dots": 1.0}))

	## A broad ray, 4.6 m from tip to tip.
	func _the_ray() -> void:
		var s := VisionKit.Soup.new()
		const N: int = 28
		const M: int = 12
		for face: float in [1.0, -1.0]:
			for i: int in N + 1:
				var x: float = float(i) / N * 2.0 - 1.0
				var q: float = absf(x)
				var lead: float = 1.15 - 1.6 * pow(q, 1.65) + 0.12 * exp(-pow((q - 0.12) / 0.07, 2.0))
				var trail: float = -1.05 + 0.85 * pow(q, 0.7) - 0.25 * pow(q, 5.0)
				for j: int in M + 1:
					var u: float = float(j) / M
					var thick: float = 0.36 * pow(1.0 - q, 1.7) * pow(sin(PI * pow(u, 0.62)), 0.8) + 0.16 * exp(-pow(q / 0.17, 2.0)) * sin(PI * u)
					var nx: float = signf(x) * (0.25 * (1.0 - q) + 0.75 * exp(-pow((q - 0.17) / 0.1, 2.0)))
					s.vert(Vector3(x * 2.3, thick * (1.0 if face > 0.0 else -0.8), lerpf(lead, trail, u)), Vector3(nx, face, (0.5 - u) * 0.55 * (1.0 - q)).normalized(), Color(0, 1, 0, 0.0 if face > 0.0 else 1.0), Vector2(x, u))
			var first: int = 0 if face > 0.0 else (N + 1) * (M + 1)
			for i: int in N:
				for j: int in M:
					var p: int = first + i * (M + 1) + j
					s.tri(p, p + 1, p + M + 2)
					s.tri(p, p + M + 2, p + M + 1)
		_stem(s, PackedVector3Array([Vector3(0, 0.02, -0.9), Vector3(0, 0.03, -1.8), Vector3(0, 0.0, -2.9), Vector3(0, -0.03, -4.0)]), PackedFloat32Array([0.07, 0.035, 0.02, 0.006]), 6, 0.0, 0.0, 0.0, 0.0)
		for sd: float in [-1.0, 1.0]:  # two soft lobes beside the mouth
			_stem(s, PackedVector3Array([Vector3(0.3 * sd, 0, 0.9), Vector3(0.36 * sd, -0.03, 1.25), Vector3(0.3 * sd, -0.1, 1.5), Vector3(0.24 * sd, -0.14, 1.58)]), PackedFloat32Array([0.11, 0.075, 0.045, 0.004]), 6, 0.0, 0.0, 0.0, 0.0)
		_ray = VisionKit.node(s.mesh(), _coral(4), Vector3.ZERO, true)
		_ray.extra_cull_margin = 3.0
		add_child(_ray)

	func _fish_mesh() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var rings: Array[Vector3] = [Vector3(0.2, 0.008, 0.01), Vector3(0.12, 0.03, 0.05), Vector3(0.0, 0.036, 0.068), Vector3(-0.13, 0.014, 0.026), Vector3(-0.17, 0.007, 0.02), Vector3(-0.25, 0.003, 0.08)]
		for j: int in rings.size():
			for i: int in 7:
				var d := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
				s.vert(Vector3(d.x * rings[j].y, d.y * rings[j].z, rings[j].x), Vector3(d.x, d.y * 0.6, 0).normalized(), Color(smoothstep(0.2, -0.9, d.y), 1, 0, 0))
				if i < 6 and j > 0:
					var p: int = j * 7 + i
					s.tri(p, p - 7, p - 6)
					s.tri(p, p - 6, p + 1)
		return s.mesh()

	func _small() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 84:
			_fish.append(Vector4(r(-1, 1), r(-1, 1), r(-1, 1), r(0, TAU)))
			xfs.append(Transform3D())
			cu.append(Color(0.1 if i % 4 != 0 else 0.95, r(0, 1), 1.0, r(0, 1)))
		_shoal = _lots(_fish_mesh(), _coral(3, {"gain": 0.9}), xfs, cu)
		_shoal.custom_aabb = AABB(Vector3(-40, -2, -60), Vector3(80, 20, 80))
		add_child(_shoal)

	func _jelly() -> void:
		var s := VisionKit.Soup.new()
		for j: int in 9:
			for i: int in 21:
				var a: float = TAU * (i % 20) / 20.0
				var u: float = j / 8.0
				var e: float = u * PI * 0.56
				var d := Vector3(sin(e) * cos(a), cos(e), sin(e) * sin(a))
				s.vert(Vector3(d.x, d.y * 0.72, d.z) * 0.5, d, Color(u * u, 0, 0.8 + 0.2 * cos(a * 8.0), 0))
		for j: int in 8:
			for i: int in 20:
				var p: int = j * 21 + i
				s.tri(p, p + 1, p + 22)
				s.tri(p, p + 22, p + 21)
		for k: int in 13:  # fine arms from the rim, broader ones from the middle
			var a: float = TAU * k / 9.0
			var inner: bool = k >= 9
			var o := Vector3(cos(a), 0, sin(a)) * (0.1 if inner else 0.46)
			var sd := Vector3(-sin(a), 0, cos(a)) * (0.05 if inner else 0.011)
			var ln: float = 0.9 if inner else 1.5 + 0.3 * sin(k * 2.0)
			for i: int in 11:
				var t: float = i / 10.0
				var c := Color(1.0 - t, 0.01 + t * 0.99, 0.5 if inner else 0.8, 0)
				var m: Vector3 = o * (1.0 - 0.3 * t) + Vector3(0, -0.05 - ln * t, 0)
				var w: Vector3 = sd * (1.0 - 0.6 * t) * (1.0 + (0.4 * sin(t * 25.0) if inner else 0.0))
				var p: int = s.vert(m - w, Vector3.BACK, c)
				s.vert(m + w, Vector3.BACK, c)
				if i > 0:
					s.tri(p - 2, p - 1, p + 1)
					s.tri(p - 2, p + 1, p)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for g: Array in [
			# place, size, drift, colour
			[Vector3(-2.6, 3.7, -5.0), 0.62, Vector3(0.05, 0.035, 0.0), VIOLET], [Vector3(-6.0, 5.6, -11.0), 0.8, Vector3(0.05, 0.03, 0.02), TEAL], [Vector3(5.7, 4.6, -8.5), 0.7, Vector3(-0.04, 0.05, 0.0), AMBER],
			[Vector3(-3.8, 7.0, -17.0), 0.9, Vector3(0.05, 0.02, 0.0), VIOLET], [Vector3(8.5, 6.6, -16.0), 0.85, Vector3(-0.05, 0.03, 0.0), TEAL], [Vector3(-10.0, 6.0, -20.0), 0.95, Vector3(0.05, 0.03, 0.0), AMBER],
			[Vector3(0.2, 8.2, -23.0), 0.9, Vector3(0.03, 0.02, 0.0), TEAL], [Vector3(12.5, 7.5, -24.0), 1.1, Vector3(-0.04, 0.02, 0.0), VIOLET], [Vector3(-14.0, 8.0, -28.0), 1.1, Vector3(0.05, 0.02, 0.0), TEAL],
			[Vector3(3.6, 2.6, -7.5), 0.3, Vector3(-0.05, 0.05, 0.0), TEAL], [Vector3(-4.7, 3.3, -8.6), 0.35, Vector3(0.04, 0.05, 0.0), AMBER],
		]:
			var c: Color = g[3]
			_drift.append({"at": g[0], "s": g[1], "v": g[2], "ph": r(0, 1)})
			xfs.append(Transform3D())
			cu.append(Color(c.r, c.g, c.b, _drift[-1]["ph"]))
		var m := VisionKit.mat(DRIFT, {"mode": 0, "gain": 1.7})
		_mats.append(m)
		_jellies = _lots(s.mesh(), m, xfs, cu)
		_jellies.custom_aabb = AABB(Vector3(-40, -2, -60), Vector3(80, 20, 80))
		add_child(_jellies)

	func _water() -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(500, 500)
		add_child(VisionKit.node(q, VisionKit.mat(VisionKit.SURFACE, {"window": Color(0.3, 0.52, 0.66), "deep": Color(0.02, 0.09, 0.15), "sun_at": VisionScenes.LIFT + Vector3(-0.5, TOP, -27), "power": 1.5}), Vector3(0, TOP, -40)))
		for i: int in 6:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 0, "color": Color(0.42, 0.72, 0.95, 0.13), "speed": 0.03, "scale": 4.0, "seed": i * 0.37, "near_m": 7.0})
			add_child(VisionKit.card(Vector2(20, 17), m, Transform3D(Basis(Vector3.UP, r(-0.4, 0.4)) * Basis(Vector3.FORWARD, -0.26), Vector3(-5.0 + r(-4, 5), TOP - 7.5, -8.0 - i * 4.5))))

	func _light() -> void:
		_halos.append(Transform3D(Basis().scaled(Vector3.ONE * 13.0), Vector3(-0.5, TOP - 2.5, -30)))
		_halo_c.append(Color(0.2, 0.42, 0.6, 2.0))
		var card := QuadMesh.new()
		card.size = Vector2(2, 2)
		var hm := VisionKit.mat(DRIFT, {"mode": 1, "from": VisionScenes.LIFT + FROM, "gain": _haze})
		_mats.append(hm)
		var h := _lots(card, hm, _halos, _halo_c)
		h.custom_aabb = AABB(Vector3(-50, -5, -70), Vector3(100, 40, 90))
		add_child(h)
		for g: Array in [[Vector3(-3.6, 2.4, -4.5), TEAL], [Vector3(4.2, 2.6, -6.5), VIOLET], [SPIRE + Vector3(-0.6, 7.4, 3.0), AMBER]]:
			var l := OmniLight3D.new()
			l.position = g[0]
			l.light_color = g[1]
			l.omni_range = 9.0
			l.light_energy = 0.0
			add_child(l)
			_lamps.append(l)

	## Specks in the water, faintly alight, going nowhere much.
	func _specks() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 150:
			xfs.append(Transform3D(Basis().scaled(Vector3.ONE * r(0.012, 0.034)), Vector3(r(-9, 9), r(0.6, 7.5), r(-14, 1.5))))
			cu.append(Color(0.4, 0.85, 0.9, 1.0 + r(0.01, 1)))
		var card := QuadMesh.new()
		card.size = Vector2(2, 2)
		var m := VisionKit.mat(DRIFT, {"mode": 1, "wander": 0.5, "gain": 0.8})
		_mats.append(m)
		var n := _lots(card, m, xfs, cu)
		n.custom_aabb = AABB(Vector3(-12, -2, -18), Vector3(24, 14, 24))
		add_child(n)

	const WAY: Array[Vector3] = [Vector3(-21, 7.4, -29), Vector3(-14.5, 6.6, -24), Vector3(-8.8, 5.6, -16.5), Vector3(-3.4, 4.5, -8.2), Vector3(3.4, 4.6, -5.8), Vector3(9.6, 6.0, -9.0), Vector3(14, 7.4, -17)]

	## The ray's way: out of the dark on the left, towards us over the reef, and round to the right.
	func _ray_pos(t: float) -> Vector3:
		var x: float = clampf(t / 4.7 + 0.9, 0.0, 5.999)
		var i: int = int(x)
		return WAY[i].cubic_interpolate(WAY[i + 1], WAY[maxi(i - 1, 0)], WAY[mini(i + 2, 6)], x - i) + Vector3(0, 0.2 * sin(t * 0.6), 0)

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-0.9, 0.9, u), lerpf(1.55, 2.0, u), lerpf(4.6, 3.2, u)), Vector3(lerpf(-0.6, 1.2, u), lerpf(2.8, 3.3, u), -12.0), 54.0)
		var front: float = 3.0 + 1.75 * t
		var ray: Vector3 = _ray_pos(t)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("front", front)
			m.set_shader_parameter("ray_at", VisionScenes.LIFT + ray)
		for l: OmniLight3D in _lamps:
			var d: float = l.position.distance_to(FROM)
			l.light_energy = 1.6 * smoothstep(0.0, 8.0, front - d) * (0.75 + 0.25 * sin(t * 0.8 - d * 0.25))
		if _ray:
			var to: Vector3 = _ray_pos(t + 0.1) - ray
			_ray.transform = Transform3D((Basis.looking_at(-to, Vector3.UP) * Basis(Vector3.BACK, -0.1 - 0.42 * smoothstep(4.0, 10.0, t))).scaled(Vector3.ONE * 1.15), ray)
		if _shoal:
			for i: int in _fish.size():
				var a: Vector3 = _fish_pos(i, t)
				_shoal.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(a - _fish_pos(i, t + 0.05), Vector3.UP).scaled(Vector3.ONE * (1.0 + 0.25 * _fish[i].x)), a))
		if _jellies:
			for i: int in _drift.size():
				var g: Dictionary = _drift[i]
				var ph: float = float(g["ph"]) * TAU
				var at: Vector3 = (g["at"] as Vector3) + (g["v"] as Vector3) * t + Vector3(0, 0.09 * sin(t * 1.35 + ph - 1.2), 0)
				_jellies.multimesh.set_instance_transform(i, Transform3D((Basis(Vector3.BACK, 0.16 * sin(t * 0.3 + ph)) * Basis(Vector3.RIGHT, 0.12 * cos(t * 0.25 + ph))).scaled(Vector3.ONE * float(g["s"])), at))

	## Three loose companies: round the pinnacle, along the sandy way, and a few close by.
	func _fish_pos(i: int, t: float) -> Vector3:
		var f: Vector4 = _fish[i]
		var bob := Vector3(0.12 * sin(t * 0.9 + f.w), 0.14 * sin(t * 0.7 + f.w * 2.0), 0.0)
		if i % 7 == 0:
			var s: float = t * 0.11 + f.w
			return Vector3(0.3 + 3.2 * sin(s), 1.5 + 0.7 * f.y + 0.3 * sin(s * 2.0), -4.5 + 2.6 * cos(s) + f.z) + bob
		if i % 7 < 3:
			var s: float = t * 0.16 + f.x * 0.35
			return Vector3(-4.0 + 5.0 * sin(s - 0.6) + f.y * 0.9, 2.6 + f.z * 0.7 + 0.4 * sin(s * 2.0), -9.5 + 2.4 * cos(s - 0.6) + f.y * f.z) + bob
		var o: float = -t * 0.15 + f.x * 0.75
		var rr: float = 4.0 + 0.8 * f.y
		return SPIRE + Vector3(rr * cos(o + 1.6), 5.4 + 1.3 * f.z + 0.5 * sin(o * 2.0), rr * sin(o + 1.6)) + bob
