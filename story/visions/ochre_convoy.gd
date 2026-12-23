extends RefCounted
## "The last convoy", the third vision of Ochre: Truck Stop OH-7 on the evening the miners left. The
## haul trucks drive away over the rise into two low suns, one behind the other. OH-7 stays parked
## with its lights on. When they are gone a lizard crosses the light and lies down under its bumper.

const BEDS: Array = [["v_wind", -5.0, true], ["ochre_convoy_engines", -7.0, false], ["ochre_convoy_after", -5.0, false]]
const ROAD := "res://planet/planets/ochre/ochre_haul_road.gdshader"
const BEAM := "res://planet/planets/ochre/ochre_lamp_beam.gdshader"
const FUR := "res://art/shaders/fauna.gdshader"
const RATE: int = 22050


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([VisionKit.GROUND, VisionKit.SKY, VisionKit.PUFF, VisionKit.FROND, ROAD, BEAM, FUR, OchreHaulTruck.GLB])
	for t: String in ["terrain_red_01", "quarry_wall"]:
		for m: String in ["diff", "nor_gl", "arm"]:
			out.append(AssetLib.TEX_DIR % [t, t, m])
	return out


static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"ochre_convoy_engines": return FaunaSounds.wav(_engines(rng))
		"ochre_convoy_after": return FaunaSounds.wav(_after(rng))
	return null


## Heavy diesels pulling away: each a low uneven beat, duller and softer the further it is, over
## the crunch of the road. The last is gone with the last truck.
static func _engines(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(20 * RATE)
	for k: int in 3:
		var f: float = [41.0, 46.5, 37.0][k]
		var gone: float = [16.5, 12.5, 8.5][k]
		var ph: float = rng.randf() * TAU
		for i: int in int(gone * RATE):
			var t: float = float(i) / RATE
			var far: float = 1.0 - t / gone
			ph += TAU * f * (1.0 + 0.05 * sin(t * 0.7 + k) + 0.012 * sin(t * 9.0 + k * 2.0)) / RATE
			var v: float = sin(ph) + 0.55 * sin(ph * 2.0 + 0.4) + far * (0.4 * sin(ph * 3.0) + 0.3 * sin(ph * 4.5) + 0.2 * sin(ph * 6.0 + 1.0))
			b[i] += v * (0.8 + 0.2 * sin(ph * 0.5)) * far * far * minf(t * 1.5, 1.0) * 0.13
	var lp: float = 0.0
	var low: float = 0.0
	var grain: float = 1.0
	for i: int in int(14.0 * RATE):
		var t: float = float(i) / RATE
		var far: float = 1.0 - t / 14.0
		if i % 420 == 0:
			grain = rng.randf_range(0.5, 1.4)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.05 + 0.16 * far)
		low += (lp - low) * 0.02
		b[i] += (lp - low) * grain * far * far * minf(t * 1.5, 1.0) * 0.2
	return b


## Then only OH-7: its lamps hum, warm metal ticks as it cools, and small feet cross the grit.
static func _after(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(20 * RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] = (sin(TAU * 100.0 * t) + 0.4 * sin(TAU * 200.0 * t + 0.5) + 0.12 * sin(TAU * 300.0 * t)) * 0.012 * smoothstep(5.0, 14.0, t) * (1.0 - smoothstep(18.6, 20.0, t))
	var at: float = 9.0
	while at < 19.0:
		var f: float = rng.randf_range(1900.0, 2700.0)
		var amp: float = rng.randf_range(0.02, 0.05)
		for i: int in int(0.09 * RATE):
			var s: float = float(i) / RATE
			b[int(at * RATE) + i] += (sin(TAU * f * s) + 0.5 * sin(TAU * f * 1.61 * s)) * exp(-s * 70.0) * minf(s * 1500.0, 1.0) * amp
		at += rng.randf_range(0.7, 1.7)
	var step: float = 0.0
	at = Set.WALK[0].x
	while at < Set.WALK[-1].x:
		var on: float = Set.walked(at + 0.05) - Set.walked(at)
		step += on
		if step > 0.012:  # a pair of feet
			step = 0.0
			var lp: float = 0.0
			var amp: float = rng.randf_range(0.05, 0.11)
			for i: int in int(0.035 * RATE):
				var n: float = rng.randf_range(-1.0, 1.0)
				lp += (n - lp) * 0.35
				b[int(at * RATE) + i] += (n - lp) * exp(-float(i) / RATE * 130.0) * amp
		at += 0.05
	return b


class Set extends VisionScenes.Stage:
	const S := 1.6                               # OH-7 and the rest, against the file's truck
	const NOSE := Vector3(-1.5, 0.0, -30.0)       # the ground under its bumper
	const HEAD := Vector3(0.669, 0.0, -0.743)   # the way it looks: down the road after them
	const CREST_Z := -150.0
	const TRUCKS := 6
	const GAP := 25.0
	const SPEED := 9.0
	const FIRST := 31.0                          # metres from OH-7's nose to the last truck's middle, at 0 s
	const HEADLAMP := Vector3(5.62, 2.12, 1.88)
	## The lizard's way: x seconds, y how far along it is by then. It stops to look, as they do.
	const WALK: Array[Vector2] = [Vector2(11.6, 0.0), Vector2(13.0, 0.36), Vector2(13.9, 0.36), Vector2(15.2, 0.7), Vector2(16.1, 0.7), Vector2(17.5, 1.0)]

	var _truck_file: Resource  # held until its parts are read
	var _road := Curve3D.new()
	var _nose_m: float = 0.0
	var _road_x := PackedFloat32Array()  # where it runs, every 4 m of depth from z -30
	var _convoy: Array[Node3D] = []
	var _tails: MultiMeshInstance3D
	var _ahead: MultiMeshInstance3D
	var _ground: ShaderMaterial
	var _sky_mat: ShaderMaterial
	var _dust: ShaderMaterial
	var _beam: ShaderMaterial
	var _lens: StandardMaterial3D
	var _spot: SpotLight3D
	var _under: OmniLight3D
	var _fill: OmniLight3D
	var _lizard: MultiMeshInstance3D
	var _shade: MeshInstance3D
	var _noise := FastNoiseLite.new()

	func _init() -> void:
		super()
		_rng.seed = 42
		_noise.seed = 9
		_noise.frequency = 0.012
		_noise.fractal_octaves = 3
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.0
		env.tonemap_exposure = 1.2
		sun.directional_shadow_max_distance = 110.0
		var pts: Array[Vector3] = [NOSE - HEAD * 60.0, NOSE - HEAD * 20.0, NOSE + HEAD * 6.0, Vector3(20, 0, -51), Vector3(33, 0, -72), Vector3(29, 0, -98), Vector3(13, 0, -124), Vector3(8, 0, -150), Vector3(4, 0, -205), Vector3(0, 0, -260)]
		for i: int in pts.size():
			var a: Vector3 = pts[maxi(i - 1, 0)]
			var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
			_road.add_point(pts[i], (a - b).normalized() * pts[i].distance_to(a) * 0.33, (b - a).normalized() * pts[i].distance_to(b) * 0.33)
		_nose_m = _road.get_closest_offset(NOSE)
		for p: Vector3 in _road.get_baked_points():
			while _road_x.size() * 4.0 <= -p.z - 30.0:
				_road_x.append(p.x)

	func _land(x: float, z: float) -> float:
		var way: float = absf(x - 8.0)  # from the saddle the road goes over
		var top: float = 8.5 + 7.0 * smoothstep(26.0, 95.0, way) + 5.0 * _noise.get_noise_2d(x * 1.3, 40.0) * smoothstep(14.0, 60.0, way)
		var past: float = CREST_Z + 12.0 * _noise.get_noise_2d(x * 0.8, 200.0) - z
		var h: float = top * smoothstep(-100.0, 6.0, past) - 24.0 * smoothstep(-2.0, 95.0, past)
		return h + 1.1 * _noise.get_noise_2d(x * 2.2, z * 2.2) * smoothstep(9.0, 30.0, _from_road(x, z))

	## Roughly how far a spot is from the road: near it the ground is graded flat.
	func _from_road(x: float, z: float) -> float:
		if z > -36.0:
			return absf((x - NOSE.x) * HEAD.z - (z - NOSE.z) * HEAD.x)
		var i: float = clampf((-z - 30.0) / 4.0, 0.0, _road_x.size() - 1.001)
		return absf(x - lerpf(_road_x[int(i)], _road_x[int(i) + 1], i - int(i))) * 0.8

	func _on_road(m: float) -> Vector3:
		var p: Vector3 = _road.sample_baked(clampf(_nose_m + m, 0.0, _road.get_baked_length()), true)
		p.y = _land(p.x, p.z)
		return p

	## A truck's place with its middle m metres down the road.
	func _truck_at(m: float) -> Transform3D:
		var f: Vector3 = (_on_road(m + 5.5) - _on_road(m - 5.5)).normalized()
		var side: Vector3 = f.cross(Vector3.UP).normalized()
		return Transform3D(Basis(f, side.cross(f), side).scaled_local(Vector3.ONE * S), (_on_road(m + 5.5) + _on_road(m - 5.5)) * 0.5)

	func steps() -> Array[Callable]:
		return [_earth, _earth_far, _sky, _way, _mesas, _file, _file_parts, _oh7, _line, _dust_puffs, _lamps, _stones.bind(0), _stones.bind(1), _stones.bind(2), _grass, _small_life, _posts, _tyres]

	func _soil(tint: Color, tint_b: Color, m: float) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("terrain_red_01", "diff"), "nrm": AssetLib.tex("terrain_red_01", "nor_gl"), "tex_m": m, "tint": tint, "tint_b": tint_b,
			"steep": Color(0.45, 0.22, 0.13), "steep_at": 0.7, "patch_m": 11.0})

	func _earth() -> void:
		_ground = _soil(Color(1.45, 1.16, 0.92), Color(1.7, 1.42, 1.12), 4.2)
		add_child(VisionKit.node(VisionKit.ground(200.0, 40, _land, Vector2(0, -60)), _ground))

	func _earth_far() -> void:
		var far := func(x: float, z: float) -> float:
			return _land(x, z) - (3.0 if absf(x) < 95.0 and z > -155.0 else 0.0)
		add_child(VisionKit.node(VisionKit.ground(420.0, 50, far, Vector2(0, -160)), _ground))

	func _sky() -> void:
		_sky_mat = VisionKit.mat(VisionKit.SKY, {"sun_power": 2.6, "sun_size": 0.05, "sun_col": Color(1.0, 0.76, 0.46), "sun2_col": Color(1.0, 0.5, 0.26), "cloud": 0.42})
		add_child(VisionKit.dome(_sky_mat))

	## The haul road: one long strip that follows the ground.
	func _way() -> void:
		var s := VisionKit.Soup.new()
		var n: int = 84
		var long: float = _road.get_baked_length()
		for i: int in n + 1:
			var m: float = long * i / n - _nose_m
			var p: Vector3 = _on_road(m)
			var side: Vector3 = (_on_road(m + 1.0) - _on_road(m - 1.0)).cross(Vector3.UP).normalized()
			for k: int in 5:
				var e: float = k * 0.5 - 1.0
				var q: Vector3 = p + side * e * 7.6
				q.y = _land(q.x, q.z) + 0.07
				s.vert(q, Vector3.UP, Color.WHITE, Vector2(e, float(i) / n))
				if i > 0 and k > 0:
					var at: int = i * 5 + k
					s._quad(at - 6, at - 5, at, at - 1)
		var m := VisionKit.mat(ROAD, {"bed_tex": AssetLib.tex("terrain_red_01", "diff"), "bed": Color(0.5, 0.35, 0.26), "dust": Color(0.74, 0.54, 0.4)})
		var xfs: Array[Transform3D] = [Transform3D()]
		add_child(VisionKit.many(s.mesh(), m, xfs, PackedColorArray([Color(0.0, long / 2.7, 0.75, 0.3)])))

	## The benches of the old pits far off, stepped as the miners left them.
	func _mesas() -> void:
		var s := VisionKit.Soup.new()
		for g: Array in [[-560.0, -700.0, 150.0, 74.0], [-300.0, -900.0, 120.0, 88.0], [-30.0, -1000.0, 90.0, 52.0], [150.0, -820.0, 130.0, 96.0], [430.0, -760.0, 170.0, 84.0], [700.0, -640.0, 160.0, 110.0], [-820.0, -520.0, 150.0, 100.0]]:
			var c := Vector3(g[0], -24.0, g[1])
			var rows: Array = [[1.55, 0.0], [1.3, 0.22], [1.14, 0.26], [1.08, 0.52], [0.94, 0.55], [0.88, 0.8], [0.74, 0.83], [0.69, 1.0], [0.0, 1.02]]
			var first: int = s.v.size()
			for j: int in rows.size():
				for k: int in 24:
					var a: float = TAU * k / 24.0
					var w: float = float(g[2]) * float(rows[j][0]) * (1.0 + 0.45 * _noise.get_noise_2d(cos(a) * 70.0 + c.x, sin(a) * 70.0 + j * 4.0))
					var lift: float = 1.0 + 0.16 * _noise.get_noise_2d(c.x + cos(a) * 60.0, c.z + sin(a) * 60.0)
					s.vert(c + Vector3(cos(a) * w, float(rows[j][1]) * float(g[3]) * lift, sin(a) * w), Vector3(cos(a), 0.9 if j % 2 == 0 else 0.25, sin(a)).normalized(), Color.WHITE)
			for j: int in rows.size() - 1:
				for k: int in 24:
					var p: int = first + j * 24 + k
					var q: int = first + j * 24 + (k + 1) % 24
					s._quad(p, q, q + 24, p + 24)
		var m := StandardMaterial3D.new()  # plain: so far off, grain would only glitter
		m.albedo_color = Color(0.42, 0.26, 0.2)
		m.roughness = 1.0
		m.metallic_specular = 0.0
		add_child(VisionKit.node(s.mesh(), m))

	## The truck's file: on Ochre the game has it already.
	func _file() -> void:
		_truck_file = load(OchreHaulTruck.GLB)

	func _file_parts() -> void:
		YardModels.mesh(OchreHaulTruck.GLB, "Truck")

	func _oh7() -> void:
		var n := VisionKit.node(YardModels.mesh(OchreHaulTruck.GLB, "Truck"), null)
		n.transform = _truck_at(-5.8 * S)
		add_child(n)
		var low := VisionKit.node(YardModels.mesh(OchreHaulTruck.GLB, "TruckFar"), null)
		low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		low.transform = n.transform
		add_child(low)

	func _line() -> void:
		for i: int in TRUCKS:
			var n := VisionKit.node(YardModels.mesh(OchreHaulTruck.GLB, "TruckLow" if i < 2 else "TruckFar"), null, Vector3.ZERO, i < 3)
			add_child(n)
			_convoy.append(n)

	## What their wheels raise hangs over the road behind them and drifts off to the left.
	func _dust_puffs() -> void:
		var seeds: Array = []
		for i: int in TRUCKS:
			var m: float = 172.0
			while m > 12.0:
				var born: float = (m - FIRST - i * GAP + 5.0 * S) / SPEED
				m -= r(6.5, 10.0)
				if born > -10.0 and born < 20.0:
					seeds.append([m, born])
		seeds.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))  # far ones first
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for g: Array in seeds:
			xfs.append(Transform3D(Basis(), _on_road(g[0]) + Vector3(r(-3.5, 3.5), r(0.6, 1.8), r(-2, 2))))
			cu.append(Color(g[1], r(5.5, 9.0), r(6.0, 12.0), _rng.randf()))
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_dust = VisionKit.mat(VisionKit.PUFF, {"wind": Vector3(-0.5, 0.28, 0.12)})
		var mi := VisionKit.many(q, _dust, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-120, -30, -260), Vector3(200, 80, 260))
		add_child(mi)

	func _glow_mat(col: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.disable_fog = true
		m.albedo_color = col
		m.albedo_texture = _halo()
		return m

	## A light seen through dust: bright in the middle, with no edge where it ends.
	func _halo() -> Texture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.25, 0.5, 0.75, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		return tex

	func _lamps() -> void:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var none: Array[Transform3D] = []
		none.resize(TRUCKS * 2 + 2)
		none.fill(Transform3D())
		var red := _glow_mat(Color(1.0, 0.1, 0.04))
		red.blend_mode = BaseMaterial3D.BLEND_MODE_MIX  # red against a bright sky
		_tails = VisionKit.many(q, red, none)
		none.resize(TRUCKS)
		_ahead = VisionKit.many(q, _glow_mat(Color(1.0, 0.72, 0.36, 0.9)), none)
		for mi: MultiMeshInstance3D in [_tails, _ahead]:
			mi.custom_aabb = AABB(Vector3(-120, -30, -260), Vector3(200, 80, 280))
			add_child(mi)
		# OH-7's own: two beams, a bright spot at each lamp, the light they throw on the ground.
		var at: Transform3D = _truck_at(-5.8 * S)
		_beam = VisionKit.mat(BEAM, {"on": 1.0, "warm": Color(1.4, 1.1, 0.7)})
		var cone := VisionKit.Soup.new()
		for j: int in 9:
			var u: float = j / 8.0
			for k: int in 24:
				var a: float = TAU * k / 24.0
				var o := Vector3(0.0, cos(a), sin(a))
				cone.vert(Vector3(u * 21.0, 0, 0) + o * lerpf(0.35, 3.7, u), o, Color.WHITE, Vector2(k / 24.0, 1.0 - u))
		for j: int in 8:
			for k: int in 24:
				var p: int = j * 24 + k
				var p1: int = j * 24 + (k + 1) % 24
				cone._quad(p, p1, p1 + 24, p + 24)
		var beams: Array[Transform3D] = []
		var spots: Array[Transform3D] = []
		for sd: float in [-1.0, 1.0]:
			var lamp: Vector3 = at * Vector3(HEADLAMP.x, HEADLAMP.y, HEADLAMP.z * sd)
			beams.append(Transform3D(at.basis.orthonormalized() * Basis(Vector3.BACK, -0.07), lamp))
			spots.append(Transform3D(Basis.from_scale(Vector3.ONE * 6.5), lamp + HEAD * 0.25))
		add_child(VisionKit.many(cone.mesh(), _beam, beams))
		_lens = _glow_mat(Color(1.35, 1.05, 0.68))
		add_child(VisionKit.many(q, _lens, spots))
		_spot = SpotLight3D.new()
		_spot.light_color = Color(1.0, 0.8, 0.52)
		_spot.spot_range = 46.0
		_spot.spot_angle = 52.0
		_spot.spot_angle_attenuation = 0.7
		_spot.spot_attenuation = 0.8
		_spot.position = at * Vector3(HEADLAMP.x - 0.4, HEADLAMP.y + 0.3, 0)
		_spot.basis = Basis.looking_at(HEAD + Vector3(0.12, -0.26, 0.2), Vector3.UP)
		add_child(_spot)
		_under = OmniLight3D.new()  # what the ground gives back, under the bumper
		_under.light_color = Color(1.0, 0.7, 0.42)
		_under.omni_range = 9.0
		_under.position = NOSE + Vector3(3.2, 2.0, 2.6)
		add_child(_under)
		_fill = OmniLight3D.new()  # the evening sky on the side turned to us
		_fill.light_color = Color(0.86, 0.76, 0.86)
		_fill.omni_range = 40.0
		_fill.omni_attenuation = 0.6
		_fill.light_specular = 0.2
		_fill.position = Vector3(9.0, 8.0, -7.0)
		add_child(_fill)

	func _stones(kind: int) -> void:
		var xfs: Array[Transform3D] = []
		for i: int in 60:
			var z: float = r(-70, 1) if i % 3 == 0 else r(-26, 1)
			var x: float = r(-1, 1) * (9.0 + absf(z) * 0.9) + 4.0
			var big: float = r(0.05, 0.22) if i % 9 != 0 else r(0.4, 1.0)
			if _from_road(x, z) < 8.5 or (big > 0.3 and absf(x - 5.0) < 5.0):
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.2, 0.8, 1.0) * big), Vector3(x, _land(x, z) - big * 0.12, z)))
		add_child(VisionKit.many(OchreProps.boulder(4 + kind), null, xfs, PackedColorArray(), true))

	## Dry grass, in tufts.
	func _grass() -> void:
		var s := VisionKit.Soup.new()
		for i: int in 26:
			var a: float = i * 2.4
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * 0.011
			var h: float = r(0.28, 0.62)
			var lean: float = r(0.12, 0.42)
			var foot: Vector3 = out * r(0.0, 0.1)
			var mid: Vector3 = foot + out * lean * 0.35 + Vector3(0, h * 0.65, 0)
			var tip: Vector3 = foot + out * lean + Vector3(0, h, 0)
			var ph: float = _rng.randf()
			var nn: Vector3 = (Vector3.UP + out * 0.6).normalized()
			var p0: int = s.vert(foot - side, nn, Color(0, 0.4, ph, 1))
			var p1: int = s.vert(foot + side, nn, Color(0, 0.4, ph, 1))
			var p2: int = s.vert(mid - side * 0.8, nn, Color(0.35, 0.8, ph, 1))
			var p3: int = s.vert(mid + side * 0.8, nn, Color(0.35, 0.8, ph, 1))
			var p4: int = s.vert(tip, nn, Color(1, 1, ph, 1))
			s.tri(p0, p1, p2)
			s.tri(p1, p3, p2)
			s.tri(p2, p3, p4)
		var xfs: Array[Transform3D] = []
		for i: int in 900:
			var z: float = r(-60, 1) if i % 2 == 0 else r(-22, 1)
			var x: float = r(-1, 1) * (8.0 + absf(z) * 0.9) + 4.0
			if _from_road(x, z) < 8.0 or _noise.get_noise_2d(x * 9.0, z * 9.0) < 0.02:
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.45, 1.25)), Vector3(x, _land(x, z) - 0.02, z)))
		add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.42, 0.32, 0.18), "leaf_b": Color(0.58, 0.47, 0.29), "sway": 0.07, "sway_hz": 0.3, "glow": 0.5, "shine": 0.1}), xfs))

	func _small_life() -> void:
		var m := VisionKit.mat(FUR, {"coats": PackedVector3Array([Vector3(0.6, 0.45, 0.33), Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE])})
		var one: Array[Transform3D] = [Transform3D()]
		_lizard = VisionKit.many(FaunaModels.mesh("lizard"), m, one, PackedColorArray([Color()]), true)
		_lizard.custom_aabb = AABB(Vector3(-20, -2, -50), Vector3(40, 8, 60))
		add_child(_lizard)
		var q := QuadMesh.new()  # its shadow, long in the light of the lamps
		q.size = Vector2.ONE
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.09, 0.045, 0.04, 0.85)
		sm.albedo_texture = VisionScenes.soft_dot()
		sm.disable_fog = true
		_shade = VisionKit.node(q, sm)
		add_child(_shade)

	## The lamp posts along the road, dark already.
	func _posts() -> void:
		var s := VisionKit.Soup.new()
		var tone := Color(0, 0.6, 0.5, 1)
		s.loft([[Vector3.ZERO, 0.16, 0.16], [Vector3(0, 4, 0), 0.11, 0.11], [Vector3(0, 8.6, 0), 0.08, 0.08], [Vector3(0.5, 9.3, 0), 0.07, 0.07], [Vector3(2.0, 9.5, 0), 0.06, 0.06]], Vector3.BACK, 6, Vector2.ZERO, Vector2.ZERO, 0.0, tone, true)
		s.loft([[Vector3(1.7, 9.42, 0), 0.2, 0.1], [Vector3(2.8, 9.42, 0), 0.26, 0.1]], Vector3.BACK, 6, Vector2.ZERO, Vector2.ZERO, 0.0, tone, true)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.22, 0.18)
		m.roughness = 0.8
		var xfs: Array[Transform3D] = []
		for i: int in 6:
			var d: float = 26.0 + i * 24.0
			var p: Vector3 = _on_road(d)
			var side: Vector3 = (_on_road(d + 1.0) - p).cross(Vector3.UP).normalized()
			p += side * 10.0
			xfs.append(Transform3D(Basis(-side, Vector3.UP, -side.cross(Vector3.UP)), Vector3(p.x, _land(p.x, p.z) - 0.1, p.z)))
		add_child(VisionKit.many(s.mesh(), m, xfs))

	## The truck stop's spare tyres, each far taller than a doorway across.
	func _tyres() -> void:
		var s := VisionKit.Soup.new()
		var prof: Array[Vector2] = [Vector2(0.84, 0.36), Vector2(0.92, 0.46), Vector2(1.25, 0.5), Vector2(1.45, 0.42), Vector2(1.52, 0.3), Vector2(1.52, -0.3), Vector2(1.45, -0.42), Vector2(1.25, -0.5), Vector2(0.92, -0.46), Vector2(0.84, -0.36)]
		for j: int in prof.size():
			var d: Vector2 = prof[mini(j + 1, prof.size() - 1)] - prof[maxi(j - 1, 0)]
			for k: int in 88:
				var a: float = TAU * k / 88.0
				var lug: float = 0.07 if j > 2 and j < 7 and (k + (2 if j > 4 else 0)) % 4 < 2 else 0.0
				var o := Vector3(cos(a), 0, sin(a))
				s.vert(o * (prof[j].x + lug) + Vector3(0, prof[j].y, 0), (o * -d.y + Vector3(0, d.x, 0)).normalized(), Color.WHITE)
		for j: int in prof.size() - 1:
			for k: int in 88:
				var p: int = j * 88 + k
				var q: int = j * 88 + (k + 1) % 88
				s._quad(p, q, q + 88, p + 88)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.17, 0.15, 0.15)
		m.roughness = 0.75
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var at := Vector3(21.0, _land(21.0, -21.0), -21.0)
		var xfs: Array[Transform3D] = []
		for g: Array in [[Vector3(0, 0.78, 0), 0.0, 0.0], [Vector3(0.25, 2.38, -0.15), 0.6, 0.0], [Vector3(-3.1, 2.25, 0.9), 0.4, 1.2]]:
			xfs.append(Transform3D((Basis(Vector3.UP, g[1]) * Basis(Vector3.BACK, g[2])).scaled(Vector3.ONE * S), at + g[0]))
		add_child(VisionKit.many(s.mesh(), m, xfs, PackedColorArray(), true))

	static func walked(t: float) -> float:
		for i: int in WALK.size() - 1:
			if t < WALK[i + 1].x:
				return lerpf(WALK[i].y, WALK[i + 1].y, smoothstep(WALK[i].x, WALK[i + 1].x, t))
		return 1.0

	func _lizard_at(u: float) -> Vector3:
		var a := Vector3(12.0, 0, -36.0)
		var b: Vector3 = NOSE + Vector3(1.9, 0, 1.2)
		var p: Vector3 = a.bezier_interpolate(Vector3(8.0, 0, -31.5), Vector3(4.0, 0, -31.2), b, u)
		p.y = _land(p.x, p.z) + 0.07
		return p

	func tick(t: float) -> void:
		var u: float = glide(t)
		var k: float = clampf(t / length_s, 0.0, 1.0)
		var dusk: float = smoothstep(0.1, 0.95, k)
		view(Vector3(lerpf(4.2, 5.0, u), lerpf(3.4, 2.1, u), lerpf(4.0, -13.5, u)), Vector3(lerpf(5.0, 5.0, u), lerpf(5.4, 2.7, u), -34.0), lerpf(50.0, 39.0, u))
		# The suns go down, the big one last.
		var a := Vector3(0.11, lerpf(0.17, 0.045, k), -1.0)
		var b := Vector3(0.41, lerpf(0.14, 0.02, k), -1.0)
		light_from(Vector3(0.16, lerpf(0.22, 0.12, k), -1.0), Color(1.0, 0.76, 0.52).lerp(Color(1.0, 0.56, 0.4), dusk), lerpf(2.6, 0.5, dusk))
		ambient(Color(0.72, 0.6, 0.62).lerp(Color(0.44, 0.44, 0.62), dusk), lerpf(0.75, 0.8, dusk))
		fog(Color(0.86, 0.56, 0.38).lerp(Color(0.38, 0.26, 0.31), dusk), 0.0021, 0.08)
		if _sky_mat:
			_sky_mat.set_shader_parameter("sun_dir", a)
			_sky_mat.set_shader_parameter("sun2_dir", b)
			_sky_mat.set_shader_parameter("sky_top", Color(0.2, 0.24, 0.42).lerp(Color(0.07, 0.08, 0.2), dusk))
			_sky_mat.set_shader_parameter("sky_mid", Color(0.74, 0.46, 0.4).lerp(Color(0.32, 0.2, 0.32), dusk))
			_sky_mat.set_shader_parameter("sky_low", Color(1.0, 0.62, 0.3).lerp(Color(0.82, 0.34, 0.2), dusk))
			_sky_mat.set_shader_parameter("cloud_lit", Color(1.0, 0.7, 0.46).lerp(Color(0.85, 0.38, 0.3), dusk))
			_sky_mat.set_shader_parameter("cloud_dark", Color(0.5, 0.34, 0.4).lerp(Color(0.2, 0.14, 0.26), dusk))
		if _dust:
			_dust.set_shader_parameter("now", t)
			_dust.set_shader_parameter("lit", Color(0.92, 0.62, 0.4).lerp(Color(0.66, 0.34, 0.27), dusk))
			_dust.set_shader_parameter("shade", Color(0.66, 0.42, 0.31).lerp(Color(0.3, 0.18, 0.22), dusk))
			_dust.set_shader_parameter("fire", Color(0.62, 0.42, 0.3).lerp(Color(0.42, 0.18, 0.13), dusk))
		if _convoy.size() == TRUCKS:
			for i: int in TRUCKS:
				_convoy[i].transform = _truck_at(FIRST + i * GAP + SPEED * t)
				_convoy[i].rotate_object_local(Vector3.RIGHT, 0.008 * sin(t * 2.3 + i * 1.9))
		if _under == null:
			return
		var lamp: float = lerpf(0.45, 1.0, dusk)
		for i: int in TRUCKS + 1:
			var at: Transform3D = _truck_at(FIRST + i * GAP + SPEED * t if i < TRUCKS else -5.8 * S)
			var far: float = cam.position.distance_to(at.origin)
			for sd: int in 2:
				_tails.multimesh.set_instance_transform(i * 2 + sd, Transform3D(Basis.from_scale(Vector3.ONE * (0.9 + far * 0.016)), at * Vector3(-5.75, 1.98, sd * 1.44 - 0.72)))
			if i < TRUCKS:
				_ahead.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 15.0), at * Vector3(9.0, 1.8, 0)))
		_beam.set_shader_parameter("dark", lamp)
		_lens.albedo_color.a = lamp
		_spot.light_energy = 70.0 * lamp
		_fill.light_energy = lerpf(2.4, 2.8, dusk)
		_under.light_energy = 3.4 * lamp
		if _shade == null:
			return
		var w: float = walked(t)
		var p: Vector3 = _lizard_at(w)
		var f: Vector3 = _lizard_at(minf(w + 0.02, 1.0)) - _lizard_at(minf(w + 0.02, 1.0) - 0.02)
		f.y = 0.0
		var going: float = clampf((walked(t + 0.04) - walked(t - 0.04)) * 25.0, 0.0, 1.0)
		var rest: float = smoothstep(17.6, 18.6, t)
		var bs := Basis.looking_at(f, Vector3.UP) * Basis(Vector3.UP, 0.16 * sin(w * 62.0) * going)
		_lizard.visible = t > WALK[0].x - 0.5
		_shade.visible = _lizard.visible
		_lizard.multimesh.set_instance_transform(0, Transform3D(bs.scaled(Vector3(1, 1.35 - 0.35 * rest, 1) * 3.0), p))
		var look: float = 0.5 * sin(t * 1.3) * (1.0 - going) * (1.0 - rest)
		_lizard.multimesh.set_instance_custom_data(0, Color(w * 90.0, 0.75 * going, floorf((look + 2.0) * 50.0) + (1.0 - 0.15 * rest) / 2.5 * 0.99, 0.04 + 0.12 * going))
		var from: Vector3 = p - _spot.position
		from.y = 0.0
		var away: Vector3 = from.normalized() * (1.0 - smoothstep(0.75, 1.0, w))
		var x: Vector3 = (f.normalized() + away * 0.4).normalized()
		_shade.transform = Transform3D(Basis(x * 1.25, Vector3.UP.cross(x).normalized() * 0.42, Vector3.UP), p + away * 0.18 + Vector3(0, 0.012, 0))
