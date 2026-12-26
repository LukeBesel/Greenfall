extends RefCounted
## Anvil's oldest vision, at Twin Flues: long before the two chimneys, two towers stood here that no
## people built. Small shelled builders pass grains of iron from one to the next, up both towers and
## out over the gap. We follow the last grain, brought by the smallest of them, to its place in the
## middle; then the suns go down and every small door is lit, from the bridge outward.

const IRON := "res://art/shaders/visions/anvil_bridge.gdshader"
const SOIL := "red_laterite_soil_stones"
const BEDS: Array = [["anvil_bridge_air", -11.0, true], ["anvil_bridge_grains", -8.0, false], ["anvil_bridge_song", -11.0, false]]

const MEET: float = 12.0   # the second the last grain is set
const EVERY: float = 1.9   # seconds between two grains of one side
const GRAINS: int = 6      # that each side sets while we watch


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([IRON, VisionKit.SKY, VisionKit.GROUND, VisionKit.FROND, VisionKit.SHAFT])
	for m: String in ["diff", "nor_gl"]:
		out.append(AssetLib.TEX_DIR % [SOIL, SOIL, m])
	return out


class Set extends VisionScenes.Stage:
	const AXIS: Array[float] = [-4.6, 4.6]   # the middles of the two towers
	const TALL: Array[float] = [11.0, 9.6]
	const RIBS: Array = [[0.62, 0.45, 0.78, 0.5, 0.7, 0.4], [0.5, 0.74, 0.42, 0.66, 0.48, 0.8]]  # how far up each buttress goes
	const DECK := 5.8       # where the bridge leaves the towers
	const RISE := 0.8       # how much higher its middle is
	const MID := Vector3(0, DECK + RISE, 0)
	const GAP := 0.78       # half of what is still open at first
	const REACH := 0.4      # how far behind the edge the first one stands
	const SPACE := 0.6      # from one builder to the next
	const CARRY := 9.6      # seconds a grain takes from the ground to the middle
	const ROWS: int = 45
	const ROUND: int = 64
	const STEP := 0.05
	const WATCH: Array = [[-2.3, 4.6, 1.0], [-1.2, 5.6, 0.6], [-0.6, 5.3, 0.55], [1.1, 4.4, 1.05], [2.0, 5.9, 0.95], [3.0, 4.9, 0.6], [0.4, 7.0, 1.0], [-3.6, 6.6, 0.95], [4.9, 6.4, 0.9]]  # those on the ground: x, z, size
	const SUN_X := -0.153   # the suns go down right behind the middle of the bridge
	var _noise := FastNoiseLite.new()
	var _mats: Array[ShaderMaterial] = []    # everything that reads the vision's second
	var _line: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]  # the way up each tower and out to the middle
	var _v := PackedVector3Array()
	var _crew: MultiMesh
	var _count: Array[int] = [0, 0]
	var _load: MultiMesh
	var _sky: ShaderMaterial
	var _haze: Array[ShaderMaterial] = []
	var _stars: StandardMaterial3D
	var _glow: Array[OmniLight3D] = []

	func _init() -> void:
		super()
		_rng.seed = 1409
		_noise.seed = 31
		_noise.frequency = 0.9
		light_from(Vector3(-0.9, 0.42, 0.18), Color(1.0, 0.7, 0.44), 2.3)
		sun.directional_shadow_max_distance = 48.0
		env.fog_enabled = true
		env.fog_density = 0.0018
		env.fog_sky_affect = 0.0
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.05
		env.tonemap_exposure = 1.15

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_heaven, _earth, _earth_far]
		for side: int in 2:
			out.append(_way.bind(side))
			for part: int in 5:
				out.append(_points.bind(side, part * 9, part * 9 + 9, ROWS, ROUND))
			out.append(_tower.bind(side))
		out.append_array([_ledge.bind(0), _ledge.bind(1), _span, _others, _builders, _grains, _red.bind(0), _red.bind(1), _air, _night, _lamps])
		return out

	## When a side (0 left, 1 right) sets its k-th grain: they take turns, and the left one has the last.
	static func lands(side: int, k: int) -> float:
		return MEET - (GRAINS - 1 - k) * EVERY - side * EVERY * 0.5

	func _iron(part: int, more: Dictionary = {}) -> ShaderMaterial:
		var p: Dictionary = {"part": part, "meet": MEET, "mid": MID, "high": VisionScenes.LIFT.y}
		p.merge(more)
		var m := VisionKit.mat(IRON, p)
		_mats.append(m)
		return m

	# --- The land

	func _heaven() -> void:
		_sky = VisionKit.mat(VisionKit.SKY, {"sun_col": Color(1.0, 0.82, 0.56), "sun2_col": Color(1.0, 0.5, 0.26), "sun_size": 0.026, "cloud": 0.55})
		add_child(VisionKit.dome(_sky))

	## Level where the towers stand; low hills far out, but none before the suns.
	func _land(x: float, z: float) -> float:
		var d: float = Vector2(x, z).length()
		var near: float = smoothstep(9.0, 26.0, d) * (0.5 * sin(x * 0.11 + 0.4) * cos(z * 0.09) + 0.25 * sin(x * 0.31 + z * 0.2))
		if d < 150.0:
			return near
		var open: float = smoothstep(0.05, 0.22, absf(x / -z - SUN_X)) if z < -1.0 else 1.0
		return near + smoothstep(150.0, 900.0, d) * 60.0 * open * (0.5 + 0.7 * _noise.get_noise_2d(x * 0.0035, z * 0.0035))

	func _earth_mat() -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex(SOIL, "diff"), "nrm": AssetLib.tex(SOIL, "nor_gl"), "tex_m": 3.2, "tint": Color(0.95, 0.72, 0.66), "tint_b": Color(0.66, 0.42, 0.4),
			"steep": Color(0.36, 0.2, 0.17), "steep_at": 0.4, "patch_m": 7.0})

	func _earth() -> void:
		add_child(VisionKit.node(VisionKit.ground(150.0, 72, _land, Vector2(0, -35)), _earth_mat()))

	func _earth_far() -> void:
		var low := func(x: float, z: float) -> float:
			return _land(x, z) - (3.0 if absf(x) < 74.0 and z > -109.0 and z < 39.0 else 0.0)
		add_child(VisionKit.node(VisionKit.ground(2400.0, 64, low, Vector2(0, -1000)), _earth_mat()))

	## Low red ferns: what will be Anvil's meadows one day.
	func _red(part: int) -> void:
		var xfs: Array[Transform3D] = []
		while xfs.size() < 230:
			var z: float = r(-34, 13) if part == 0 else r(-70, 12)
			var x: float = r(-1, 1) * (13.0 + absf(z - 12.0) * 0.5)
			var clear: float = minf(Vector2(x + 4.6, z).length(), Vector2(x - 4.6, z).length())
			if clear < 3.7 or (absf(x) < 6.0 and z > 3.4 and z < 8.0) or (x < -4.0 and x > -9.0 and z > 0.0 and z < 6.0):
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.5, 1.3)), Vector3(x, _land(x, z) + 0.02, z)))
		add_child(VisionKit.many(VisionKit.fern_crown(9, 0.75, 61 + part, 8, 0.7), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.42, 0.08, 0.07), "leaf_b": Color(0.62, 0.26, 0.1), "stem": Color(0.24, 0.1, 0.07),
			"sway": 0.05, "sway_hz": 0.16, "glow": 0.8, "shine": 0.1}), xfs))

	# --- The towers

	func _core(y: float, tall: float) -> float:
		var u: float = clampf(y / tall, 0.0, 1.0)
		var top: float = clampf((u - 0.92) / 0.08, 0.0, 1.0)
		return (0.32 + 1.95 * pow(1.0 - u, 1.35) + 0.5 * exp(-maxf(y, 0.0) * 1.1)) * sqrt(maxf(1.0 - top * top, 0.0))

	## How wide a tower is at height y, looking along a: a core with buttresses that end at different heights.
	func _wide(side: int, a: float, y: float) -> float:
		var tall: float = TALL[side]
		var out: float = _core(y, tall)
		var ribs: Array = RIBS[side]
		for k: int in ribs.size():
			var top: float = tall * float(ribs[k])
			if y < top:
				var d: float = angle_difference(a, TAU * k / ribs.size() + side * 0.4) / 0.36
				out += 0.42 * exp(-d * d) * smoothstep(top, top - 2.0, y) * (0.45 + 0.55 * (1.0 - y / top))
		return out + 0.16 * _noise.get_noise_3d(cos(a) * out + side * 30.0, y, sin(a) * out) * minf(out / 0.6, 1.0)

	## Rows `from` to `to` of a tower's points, closer together towards its top.
	func _points(side: int, from: int, to: int, rows: int, round_: int) -> void:
		for i: int in range(from, to):
			var y: float = -0.4 + (TALL[side] + 0.4) * (1.0 - pow(1.0 - float(i) / (rows - 1), 1.4))
			for k: int in round_ + 1:
				var a: float = TAU * (k % round_) / round_
				var d: float = _wide(side, a, y)
				_v.append(Vector3(cos(a) * d, y, sin(a) * d))

	func _skin(side: int, rows: int, round_: int) -> ArrayMesh:
		var w: int = round_ + 1
		var nr := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var idx := PackedInt32Array()
		for i: int in rows:
			for k: int in w:
				var p: Vector3 = _v[i * w + k]
				var up: Vector3 = _v[mini(i + 1, rows - 1) * w + k] - _v[maxi(i - 1, 0) * w + k]
				var along: Vector3 = _v[i * w + (k + 1 if k < round_ else 1)] - _v[i * w + (k - 1 if k > 0 else round_ - 1)]
				var n: Vector3 = up.cross(along)
				nr.append(n.normalized() if n.length_squared() > 1e-12 else Vector3.UP)
				uv.append(Vector2(float(k) / round_, p.y))
				uv2.append(Vector2(Vector2(p.x, p.z).length(), side))
				if i < rows - 1 and k < round_:
					var q: int = i * w + k
					for at: int in [q, q + 1, q + w, q + 1, q + w + 1, q + w]:
						idx.append(at)
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v
		arr[Mesh.ARRAY_NORMAL] = nr
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_v = PackedVector3Array()
		return m

	func _tower(side: int) -> void:
		add_child(VisionKit.node(_skin(side, ROWS, ROUND), _iron(0), Vector3(AXIS[side], 0, 0), true))

	## Others stand all over the plain, each by itself. No bridge between any of them yet.
	func _others() -> void:
		_points(0, 0, 13, 13, 16)
		var mesh: ArrayMesh = _skin(0, 13, 16)
		var xfs: Array[Transform3D] = []
		for i: int in 60:
			var z: float = -lerpf(42.0, 470.0, pow(i / 59.0, 1.5))
			var x: float = r(-1, 1) * (26.0 + absf(z) * 0.85)
			if absf(x - 0.55 + SUN_X * z) < 7.0 + absf(z) * 0.07:
				continue  # the suns' own place stays open
			var big: float = r(0.7, 1.6)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(big * r(0.9, 1.1), big, big)), Vector3(x, _land(x, z) - 0.1, z)))
		add_child(VisionKit.many(mesh, _iron(0, {"door_k": 2.6}), xfs))

	# --- The way up, and what it is made of

	func _deck(x: float) -> float:
		var u: float = minf(absf(x), 3.0) / 3.0
		return DECK + RISE * (1.0 - u * u)

	## Round the front of a tower on its ledge, then out over the gap: a point every STEP metres.
	func _way(side: int) -> void:
		var p := PackedVector3Array()
		for i: int in 101:
			var u: float = i / 100.0
			var a: float = deg_to_rad(lerpf(165.0, 25.0, u))
			var d: float = _core(DECK * u, TALL[side]) + 0.6
			p.append(Vector3(AXIS[0] + cos(a) * d, DECK * u, sin(a) * d))
		for i: int in 25:
			var x: float = -2.4 + 0.1 * i
			p.append(Vector3(x, _deck(x), 0))
		p = _even(p)
		for turn: int in 3:  # its corners rounded off
			var soft := p.duplicate()
			for i: int in range(1, p.size() - 1):
				var n: int = mini(mini(i, p.size() - 1 - i), 6)
				var sum := Vector3.ZERO
				for k: int in range(i - n, i + n + 1):
					sum += p[k]
				soft[i] = sum / (2 * n + 1)
			p = soft
		p = _even(p)
		if side == 1:
			for i: int in p.size():
				p[i] = Vector3(-p[i].x, p[i].y, p[i].z)
		_line[side] = p

	func _even(p: PackedVector3Array) -> PackedVector3Array:
		var out := PackedVector3Array([p[0]])
		var left: float = STEP
		for i: int in range(1, p.size()):
			var a: Vector3 = p[i - 1]
			var d: float = a.distance_to(p[i])
			while d >= left:
				a = a.move_toward(p[i], left)
				out.append(a)
				d = a.distance_to(p[i])
				left = STEP
			left -= d
		return out

	func _long(side: int) -> float:
		return (_line[side].size() - 1) * STEP

	func _at(side: int, q: float) -> Vector3:
		var p: PackedVector3Array = _line[side]
		var x: float = clampf(q / STEP, 0.0, p.size() - 1.001)
		return p[int(x)].lerp(p[int(x) + 1], x - int(x))

	## The way a builder on the ledge looks: out from its tower, and on the bridge towards us.
	func _facing(side: int, p: Vector3) -> Vector3:
		var out: Vector3 = Vector3(p.x - AXIS[side], 0, p.z).normalized()
		return out.lerp(Vector3.BACK, smoothstep(3.3, 2.2, absf(p.x))).normalized()

	func _lump(xfs: Array[Transform3D], born: PackedColorArray, p: Vector3, size: float, at: float = -100.0) -> void:
		var b := Basis(Vector3(r(-0.6, 0.6), 1.0, r(-0.6, 0.6)).normalized(), r(0, TAU))
		xfs.append(Transform3D(b.scaled(Vector3(1.12, 0.86, 1.05) * size * r(0.8, 1.25)), p))
		born.append(Color(at, 0, 0, 0))

	func _heap(xfs: Array[Transform3D], born: PackedColorArray) -> void:
		var one := SphereMesh.new()
		one.radius = 1.0
		one.height = 2.0
		one.radial_segments = 10
		one.rings = 5
		add_child(VisionKit.many(one, _iron(1), xfs, born, true))

	func _ledge(side: int) -> void:
		var xfs: Array[Transform3D] = []
		var born := PackedColorArray()
		var q: float = 0.0
		while q < _long(side):
			var p: Vector3 = _at(side, q)
			if absf(p.x) < 2.5:
				break
			var out: Vector3 = _facing(side, p)
			for off: float in [-0.42, -0.1, 0.2]:
				_lump(xfs, born, p + out * (off + r(-0.05, 0.05)) + Vector3(0, -0.18, 0), 0.22)
			_lump(xfs, born, p + out * -0.32 + Vector3(0, -0.42, 0), 0.25)
			q += 0.17
		_heap(xfs, born)

	## The bridge: whole at both ends, and the last of it set grain by grain.
	func _span() -> void:
		var xfs: Array[Transform3D] = []
		var born := PackedColorArray()
		for side: int in 2:
			var sg: float = -1.0 if side == 0 else 1.0
			for i: int in 31:
				var x: float = 0.05 + i * 0.115
				var top: float = _deck(x)
				var foot: float = top - 0.26 - 0.95 * pow(x / 3.3, 2.4)
				var at: float = -100.0
				if x < GAP:
					at = lands(side, mini(int((GAP - x) / (GAP / GRAINS)), GRAINS - 1))
				for z: float in [-0.25, 0.0, 0.25]:
					_lump(xfs, born, Vector3(sg * x, top - 0.14, z + r(-0.03, 0.03)), 0.17, at + (r(0.0, 0.5) if at > 0.0 else 0.0))
				var y: float = top - 0.33
				while y > foot:
					for z: float in [-0.12, 0.13]:
						_lump(xfs, born, Vector3(sg * x + r(-0.03, 0.03), y, z), 0.19, at + (r(0.0, 0.5) if at > 0.0 else 0.0))
					y -= 0.2
		_heap(xfs, born)

	# --- The builders

	## One of them, half a metre long, looking along +z: a dark shell with a copper rim over a pale
	## soft body, six short legs, two arms to hold a grain with, two feelers.
	func _builder() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var R := Vector3.RIGHT
		var none := Vector2.ZERO
		var shell := Color(0.36, 0.33, 0.38)
		var rim := Color(0.72, 0.46, 0.3)
		var pale := Color(0.9, 0.8, 0.67)
		var leg := Color(0.72, 0.6, 0.49)
		s.loft([[Vector3(0, 0.15, -0.25), 0.03, 0.02], [Vector3(0, 0.16, -0.21), 0.11, 0.07, 0.05], [Vector3(0, 0.165, -0.12), 0.165, 0.125, 0.05], [Vector3(0, 0.17, 0.0), 0.185, 0.155, 0.05],
			[Vector3(0, 0.165, 0.1), 0.165, 0.13, 0.05], [Vector3(0, 0.155, 0.17), 0.11, 0.08, 0.04], [Vector3(0, 0.15, 0.2), 0.05, 0.04, 0.03]], R, 16, none, none, 0.0, shell, true)
		s.loft([[Vector3(0, 0.125, -0.26), 0.03, 0.015], [Vector3(0, 0.125, -0.21), 0.13, 0.02], [Vector3(0, 0.125, -0.1), 0.19, 0.022], [Vector3(0, 0.125, 0.02), 0.205, 0.024],
			[Vector3(0, 0.125, 0.12), 0.175, 0.022], [Vector3(0, 0.125, 0.2), 0.08, 0.015]], R, 14, none, none, 0.0, rim, true)
		s.loft([[Vector3(0, 0.1, -0.2), 0.07, 0.03], [Vector3(0, 0.1, 0.0), 0.14, 0.05], [Vector3(0, 0.11, 0.18), 0.09, 0.05]], R, 10, none, none, 0.0, pale, true)
		var head := Vector2(1, 0)
		var neck := Vector2(0.14, 0.17)
		s.loft([[Vector3(0, 0.145, 0.14), 0.05, 0.045], [Vector3(0, 0.158, 0.2), 0.086, 0.078, 0.062], [Vector3(0, 0.162, 0.25), 0.093, 0.086, 0.068], [Vector3(0, 0.156, 0.3), 0.068, 0.06, 0.052], [Vector3(0, 0.15, 0.325), 0.034, 0.03]],
			R, 14, head, neck, 0.0, pale, true)
		for sd: float in [-1.0, 1.0]:
			s.loft([[Vector3(0.054 * sd, 0.188, 0.272), 0.01, 0.01], [Vector3(0.056 * sd, 0.188, 0.288), 0.019, 0.022], [Vector3(0.056 * sd, 0.187, 0.302), 0.01, 0.012]], R, 8, head, neck, 0.0, Color(0.09, 0.07, 0.08), true)
			var feel := Vector2(0.22, 0.24)
			s.loft([[Vector3(0.035 * sd, 0.22, 0.24), 0.012, 0.012], [Vector3(0.062 * sd, 0.3, 0.27), 0.009, 0.009], [Vector3(0.072 * sd, 0.365, 0.33), 0.007, 0.007]], R, 6, Vector2(3, 0), feel, 0.0, leg, true)
			s.loft([[Vector3(0.072 * sd, 0.35, 0.335), 0.008, 0.008], [Vector3(0.073 * sd, 0.37, 0.34), 0.023, 0.023], [Vector3(0.074 * sd, 0.39, 0.345), 0.008, 0.008]], R, 8, Vector2(4, 0), feel, 0.0, rim, true)
			s.loft([[Vector3(0.09 * sd, 0.11, 0.17), 0.022, 0.022], [Vector3(0.125 * sd, 0.095, 0.26), 0.018, 0.018], [Vector3(0.062 * sd, 0.115, 0.35), 0.02, 0.018]], R, 6, head, neck, 0.0, leg, true)
			for z: float in [-0.14, 0.0, 0.12]:
				s.loft([[Vector3(0.11 * sd, 0.1, z), 0.026, 0.026], [Vector3(0.2 * sd, 0.105, z + 0.005), 0.022, 0.022], [Vector3(0.226 * sd, 0.0, z + 0.015), 0.018, 0.018]], Vector3.BACK, 6, Vector2(2, 0), none, 0.0, leg, true)
		return s.mesh()

	func _builders() -> void:
		var all: int = WATCH.size()
		for side: int in 2:
			_count[side] = roundi((_long(side) - REACH - GAP * 0.5) / SPACE) + 1
			all += _count[side]
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in all:
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var mi := VisionKit.many(_builder(), _iron(2), xfs, cu, true)
		mi.custom_aabb = AABB(Vector3(-12, -1, -6), Vector3(24, 14, 18))
		add_child(mi)
		_crew = mi.multimesh

	func _grains() -> void:
		var one := SphereMesh.new()
		one.radius = 0.075
		one.height = 0.13
		one.radial_segments = 8
		one.rings = 4
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in GRAINS * 2:
			xfs.append(Transform3D())
			cu.append(Color(i * 1.7, 0, 0, 0))
		var mi := VisionKit.many(one, _iron(3), xfs, cu)
		mi.custom_aabb = AABB(Vector3(-12, -1, -6), Vector3(24, 14, 18))
		add_child(mi)
		_load = mi.multimesh

	## Half of the gap that this side still has to close.
	func _open(side: int, t: float) -> float:
		var g: float = GAP
		for k: int in GRAINS:
			g -= GAP / GRAINS * smoothstep(0.0, 0.7, t - lands(side, k))
		return g

	## Everyone on one tower at second t. A grain goes from arms to arms; whoever is next to it turns
	## to take it, and then to hand it on.
	func _pass(side: int, t: float) -> void:
		var n: int = _count[side]
		var sg: float = 1.0 if side == 0 else -1.0  # which way is on, seen from in front
		var first: int = side * _count[0]
		var tip: float = _long(side) - _open(side, t) - REACH
		var done: float = smoothstep(MEET + 1.0, MEET + 2.6, t)
		var w: Array[float] = []  # how far along the row each grain is
		for k: int in GRAINS:
			w.append(maxf((t - lands(side, k) + CARRY) / CARRY, 0.0) * (n - 1))
		var hold: Array[Vector3] = []
		for j: int in n:
			var q: float = tip * j / (n - 1)
			var p: Vector3 = _at(side, q)
			var ph: float = fmod(j * 2.4 + side, TAU)
			var turn: float = 0.0
			var take: float = 0.0
			var set_: float = 0.0
			for k: int in GRAINS:
				var x: float = w[k] - j
				if absf(x) < 1.1 and w[k] <= n - 1.0:
					turn += clampf(x * 2.2, -1.0, 1.0) * smoothstep(1.1, 0.6, absf(x))
				if j == n - 1:
					take = maxf(take, sin(PI * clampf(x + 1.1, 0.0, 1.0)))
					set_ = maxf(set_, sin(PI * clampf((t - lands(side, k) + 0.15) / 0.9, 0.0, 1.0)))
			turn = clampf(turn, -1.0, 1.0) * (1.0 - done)
			var to: Vector3 = _facing(side, p)
			var look: float = sg * (turn * 0.85 + done * 0.6)
			var feel: float = 0.1 * sin(t * 0.7 + ph) - 0.25 * done
			if j == n - 1:  # the first of the row looks over the edge, and at last at the one from over there
				var b: float = lerpf(deg_to_rad(62.0), deg_to_rad(14.0), take)
				b = lerpf(b, PI * 0.5, smoothstep(MEET + 0.2, MEET + 1.1, t))
				to = Vector3(sg * sin(b), 0, cos(b))
				look = sg * turn * 0.5
				feel = 0.75 * smoothstep(MEET + 0.7, MEET + 1.7, t) - 0.3 * smoothstep(MEET + 3.5, MEET + 5.0, t)
			var big: float = 0.62 if j == 0 and side == 0 else 0.94 + 0.03 * sin(ph * 5.0)
			var bs := Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.UP, sg * turn * 0.2) * Basis(Vector3.RIGHT, 0.32 * set_ + 0.03 * sin(t * 1.3 + ph))
			_crew.set_instance_transform(first + j, Transform3D(bs.scaled(Vector3.ONE * big), p + Vector3(0, 0.012 * sin(t * 2.1 + ph), 0)))
			_crew.set_instance_custom_data(first + j, Color(look, _lit(t, (tip - q) * 0.24), feel, ph))
			hold.append(p + (to * 0.4 + Vector3(0, 0.15, 0)) * big)
		for k: int in GRAINS:
			var at: Vector3
			var big: float = 1.0
			if t < lands(side, k):
				var j: int = mini(int(w[k]), n - 2)
				var e: float = smoothstep(0.3, 0.9, w[k] - j)
				at = hold[j].lerp(hold[j + 1], e) + Vector3(0, 0.12 * sin(PI * e), 0)
			else:  # down into its place
				var s: float = t - lands(side, k)
				var x: float = GAP - GAP / GRAINS * (k + 0.5)
				at = hold[n - 1].lerp(Vector3(-sg * x, _deck(x) - 0.06, 0.0), smoothstep(0.0, 0.4, s))
				big = 1.0 - smoothstep(0.35, 0.6, s)
			_load.set_instance_transform(side * GRAINS + k, Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), t * 0.6 + k).scaled(Vector3.ONE * maxf(big, 0.001)), at))

	## How far a light is on that is lit `late` seconds after the bridge is whole.
	func _lit(t: float, late: float) -> float:
		return smoothstep(0.0, 1.3, t - MEET - 1.0 - late)

	func _watch(t: float) -> void:
		var first: int = _count[0] + _count[1]
		for i: int in WATCH.size():
			var p := Vector3(float(WATCH[i][0]), 0, float(WATCH[i][1]))
			var to: Vector3 = Vector3(MID.x - p.x, 0, MID.z - p.z).normalized()
			var bs := Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.UP, 0.12 * sin(t * 0.5 + i * 2.0)) * Basis(Vector3.RIGHT, -0.2)
			_crew.set_instance_transform(first + i, Transform3D(bs.scaled(Vector3.ONE * float(WATCH[i][2])), p + Vector3(0, 0.04, 0)))
			_crew.set_instance_custom_data(first + i, Color(0.3 * sin(t * 0.6 + i * 1.7), _lit(t, 2.0 + 0.15 * i), 0.1 * sin(t * 0.8 + i), i * 1.3))

	# --- Air, stars and lamps

	func _air() -> void:
		for g: Array in [[-16.0, 3.0, Vector2(110, 9)], [-40.0, 4.0, Vector2(220, 14)], [-90.0, 7.0, Vector2(460, 26)]]:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "speed": 0.008, "seed": r(0, 1), "near_m": 12.0, "far_m": 900.0})
			_haze.append(m)
			add_child(VisionKit.card(g[2], m, Transform3D(Basis(), Vector3(0, float(g[1]), float(g[0])))))

	func _night() -> void:
		var q := QuadMesh.new()
		_stars = StandardMaterial3D.new()
		_stars.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_stars.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stars.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_stars.cull_mode = BaseMaterial3D.CULL_DISABLED
		_stars.disable_fog = true
		_stars.albedo_texture = VisionScenes.soft_dot()
		var xfs: Array[Transform3D] = []
		for i: int in 320:
			var d: Vector3 = Vector3(r(-1, 1), r(0.12, 0.85), -1.0).normalized()
			xfs.append(Transform3D(Basis.looking_at(d, Vector3.UP).scaled(Vector3.ONE * (3.6 + 6.5 * pow(_rng.randf(), 4.0))), d * 1250.0))
		add_child(VisionKit.many(q, _stars, xfs))

	func _lamps() -> void:
		for g: Array in [[MID + Vector3(0, 1.0, 1.1), 6.0], [Vector3(-3.4, 2.6, 4.2), 7.0], [Vector3(3.6, 2.4, 4.0), 7.0]]:
			var l := OmniLight3D.new()
			l.position = g[0]
			l.omni_range = g[1]
			l.omni_attenuation = 1.2
			l.light_color = Color(1.0, 0.62, 0.3)
			l.light_energy = 0.0
			add_child(l)
			_glow.append(l)

	func _dusk(t: float) -> void:
		var k: float = smoothstep(4.0, 18.5, t)
		_sky.set_shader_parameter("sky_top", Color(0.24, 0.33, 0.55).lerp(Color(0.04, 0.055, 0.14), k))
		_sky.set_shader_parameter("sky_mid", Color(0.78, 0.56, 0.47).lerp(Color(0.17, 0.13, 0.26), k))
		_sky.set_shader_parameter("sky_low", Color(1.0, 0.66, 0.38).lerp(Color(0.6, 0.27, 0.22), k))
		_sky.set_shader_parameter("cloud_lit", Color(1.0, 0.78, 0.6).lerp(Color(0.42, 0.2, 0.24), k))
		_sky.set_shader_parameter("cloud_dark", Color(0.58, 0.42, 0.45).lerp(Color(0.1, 0.085, 0.16), k))
		var low: float = lerpf(0.13, 0.058, smoothstep(0.0, MEET + 0.5, t)) - 0.018 * maxf(t - MEET - 0.5, 0.0)  # on the horizon once the light has gone round
		_sky.set_shader_parameter("sun_dir", Vector3(SUN_X, low, -1.0))
		_sky.set_shader_parameter("sun2_dir", Vector3(SUN_X + 0.2, low + 0.055, -1.0))
		_sky.set_shader_parameter("sun_power", 6.0 * (1.0 - smoothstep(MEET + 1.5, MEET + 5.5, t)))
		env.fog_light_color = Color(0.9, 0.6, 0.44).lerp(Color(0.26, 0.15, 0.2), k)
		ambient(Color(0.66, 0.54, 0.6).lerp(Color(0.3, 0.32, 0.52), k), lerpf(0.75, 0.5, k))
		sun.light_energy = 2.3 * (1.0 - smoothstep(5.0, 16.0, t)) + 0.12
		for m: ShaderMaterial in _haze:
			m.set_shader_parameter("color", Color(1.0, 0.72, 0.52, 0.32).lerp(Color(0.3, 0.17, 0.24, 0.3), k))
		_stars.albedo_color = Color(0.75, 0.82, 1.0) * 0.75 * smoothstep(14.0, 18.0, t)
		_glow[0].light_energy = 1.5 * _lit(t, 0.0)
		_glow[1].light_energy = 1.3 * _lit(t, 1.4)
		_glow[2].light_energy = 1.3 * _lit(t, 1.6)

	## As far along as the last grain is (0..1), but it sets off and comes to rest gently.
	func _along(s: float) -> float:
		if s < 0.15:
			return pow(maxf(s + 0.15, 0.0), 2.0) / 0.6
		s = minf(s, 1.2)
		return s - pow(maxf(s - 0.8, 0.0), 2.0) / 0.8

	func _eye(t: float) -> void:
		if calm:  # both towers and the bridge between them from one place
			var c: float = glide(t)
			view(Vector3(lerpf(0.8, 0.3, c), 5.7, lerpf(12.6, 11.4, c)), Vector3(0.0, 5.3, 0.0), 50.0)
			return
		# With the last grain, all the way up; then back, to see what it was for.
		var u: float = _along((t - MEET + CARRY) / CARRY)
		var way: float = _long(0) - _open(0, t) - REACH
		var g: Vector3 = _at(0, way * u).lerp((_at(0, way * u - 0.7) + _at(0, way * u + 0.7)) * 0.5, 0.5)
		var k: float = smoothstep(0.0, 1.0, u)
		var eye: Vector3 = g + Vector3(0.95, lerpf(0.95, 0.15, k), lerpf(4.3, 3.6, k))
		var to: Vector3 = g + Vector3(lerpf(0.7, 0.4, k), lerpf(1.5, 0.12, k), 0.0)
		var back: float = smoothstep(MEET + 1.3, length_s - 0.5, t)
		view(eye.lerp(Vector3(1.2, 4.6, 16.5), back), to.lerp(Vector3(0.1, 4.3, 0.0), back), lerpf(lerpf(50.0, 42.0, k), 48.0, back))

	func tick(t: float) -> void:
		if _glow.size() < 3:
			return
		_eye(t)
		_dusk(t)
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("now", t)
		_pass(0, t)
		_pass(1, t)
		_watch(t)


# --- Sounds (made on a worker thread) ------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"anvil_bridge_air": return StorySfx.wav(FaunaSounds.loopify(_wind(rng), 1.5), true)
		"anvil_bridge_grains": return StorySfx.wav(_notes(rng))
		"anvil_bridge_song": return StorySfx.wav(_song())
	return null


## Evening air over a wide plain.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(12.5)
	var a: float = 0.0
	var c: float = 0.0
	var low: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.08
		c += (a - c) * 0.05
		low += (c - low) * 0.01
		b[i] = (c - low) * 1.7 * (0.65 + 0.25 * sin(TAU * t / 11.0) + 0.1 * sin(TAU * t / 3.7 + 1.0))
	return b


## Every grain that is set rings a little, and together they climb; between them the small clicks of
## the row at work. Then it is quiet, because everybody looks.
static func _notes(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var tones: Array[float] = [196.0, 220.0, 246.9, 293.7, 329.6, 392.0, 329.6, 392.0, 440.0, 493.9, 440.0, 587.3]
	for k: int in GRAINS:
		for side: int in 2:
			var f: float = tones[k * 2 + (1 - side)]
			var last: bool = k == GRAINS - 1 and side == 0
			for part: Array in [[1.0, 1.0, 1.7], [2.76, 0.35, 4.0], [5.4, 0.12, 8.0]]:
				_ring(b, Set.lands(side, k) + 0.3, f * float(part[0]), (0.17 if last else 0.09) * float(part[1]), float(part[2]) * (0.55 if last else 1.0))
	var t: float = 0.2
	while t < MEET - 0.4:
		_ring(b, t, rng.randf_range(1150.0, 2300.0), rng.randf_range(0.004, 0.012), 55.0)
		t += rng.randf_range(0.12, 0.34)
	return b


static func _ring(b: PackedFloat32Array, at_s: float, f: float, amp: float, fade: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	for i: int in mini(int(6.0 / fade * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		b[at + i] += sin(TAU * f * s) * exp(-s * fade) * minf(s * 400.0, 1.0) * amp


## The wind in the two towers: each hums a note of its own, by turns. Once there is a bridge they
## sound together, and the others on the plain join in.
static func _song() -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for v: Array in [[98.0, 0.3, 0.3, 4.6], [146.8, 2.4, 0.26, 5.3], [196.0, MEET + 1.0, 0.36, 0.0], [246.9, MEET + 1.8, 0.24, 0.0], [293.7, MEET + 2.6, 0.2, 0.0], [392.0, MEET + 3.4, 0.12, 0.0], [587.3, MEET + 4.0, 0.05, 0.0]]:
		var from: float = v[1]
		var breath: float = v[3]
		for d: float in [-0.3, 0.35]:
			var ph: float = 0.0
			var step: float = TAU * (float(v[0]) + d) / StorySfx.RATE
			for i: int in range(int(from * StorySfx.RATE), b.size()):
				var t: float = float(i) / StorySfx.RATE
				ph += step
				var g: float = smoothstep(from, from + 2.5, t) * (1.0 - smoothstep(17.6, 19.9, t))
				if breath > 0.0:  # by itself it comes and goes
					g *= lerpf(0.35 + 0.35 * sin(TAU * t / breath), 1.0, smoothstep(MEET, MEET + 2.0, t))
				b[i] += (sin(ph) + 0.16 * sin(ph * 2.0)) * g * float(v[2]) * 0.2
	return b
