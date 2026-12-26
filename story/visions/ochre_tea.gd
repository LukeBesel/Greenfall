extends RefCounted
## Mirror Field in the miners' days, just after sunrise. The rows of sun mirrors turn to face the day,
## and one of them is lent to B shift: they hand its sunbeam across the yard, from one hand mirror to
## the next, as far as the tea boiler. Whoever holds the last mirror cannot leave it, and so gets the
## first cup.

const MIRROR := "res://art/shaders/visions/ochre_tea_mirror.gdshader"
const BEAM := "res://art/shaders/visions/ochre_tea_beam.gdshader"

const BEDS: Array = [["v_wind", -15.0, true], ["ochre_tea_yard", -6.0, false], ["ochre_tea_kettle", -7.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([MIRROR, BEAM, VisionKit.GROUND, VisionKit.SKY, VisionKit.PUFF, VisionKit.BEAST,
		AssetLib.TEX_DIR % ["terrain_red_01", "terrain_red_01", "diff"], AssetLib.TEX_DIR % ["terrain_red_01", "terrain_red_01", "nor_gl"]])


# --- Sounds ----------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"ochre_tea_yard": return StorySfx.wav(_yard(rng))
		"ochre_tea_kettle": return StorySfx.wav(_kettle(rng))
	return null


## Eighty small motors turn the mirrors; then a soft note each time the light is caught, a little
## higher every time, and boots on the grit.
static func _yard(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var ph: float = 0.0
	for i: int in int(7.5 * StorySfx.RATE):
		var t: float = float(i) / StorySfx.RATE
		ph += TAU * (66.0 + 16.0 * smoothstep(0.3, 3.0, t) - 12.0 * smoothstep(4.5, 7.0, t)) / StorySfx.RATE
		var env: float = smoothstep(0.1, 1.4, t) * (1.0 - smoothstep(4.6, 7.2, t))
		b[i] = (sin(ph) + 0.5 * sin(ph * 2.0 + 0.4) + 0.2 * sin(ph * 3.02) + 0.1 * sin(ph * 5.1)) * env * 0.05
	for k: int in 4:
		var f: float = [392.0, 440.0, 523.3, 659.3][k]
		var at: int = int(Set.CAUGHT[k] * StorySfx.RATE)
		for i: int in int(2.2 * StorySfx.RATE):
			var s: float = float(i) / StorySfx.RATE
			b[at + i] += (sin(TAU * f * s) + 0.3 * sin(TAU * f * 2.003 * s) * exp(-s * 3.0) + 0.12 * sin(TAU * f * 3.01 * s) * exp(-s * 6.0)) * exp(-s * 2.2) * minf(s * 40.0, 1.0) * 0.06
	var on_grit: float = 10.8
	while on_grit < 18.4:
		var lp: float = 0.0
		var amp: float = rng.randf_range(0.03, 0.08)
		for i: int in int(0.09 * StorySfx.RATE):
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.22
			b[int(on_grit * StorySfx.RATE) + i] += lp * exp(-float(i) / StorySfx.RATE * 48.0) * amp
		on_grit += rng.randf_range(0.16, 0.34)
	return b


## The water begins to talk, then to sing. Tin cups, and people who have not said much yet today.
static func _kettle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var t: float = 10.2
	while t < 19.5:
		var f: float = rng.randf_range(150.0, 310.0)
		var ph: float = 0.0
		var amp: float = rng.randf_range(0.015, 0.05) * smoothstep(10.0, 12.5, t)
		for i: int in int(0.06 * StorySfx.RATE):
			var u: float = float(i) / (0.06 * StorySfx.RATE)
			ph += TAU * f * (1.0 + 0.8 * u) / StorySfx.RATE
			b[int(t * StorySfx.RATE) + i] += sin(ph) * sin(PI * u) * amp
		t += rng.randf_range(0.05, 0.16)
	var whistle: float = 0.0
	var air: float = 0.0
	for i: int in range(int(12.0 * StorySfx.RATE), int(16.4 * StorySfx.RATE)):
		var s: float = float(i) / StorySfx.RATE - 12.0
		var env: float = smoothstep(0.0, 1.6, s) * (1.0 - smoothstep(2.8, 4.4, s))
		whistle += TAU * (760.0 + 190.0 * smoothstep(0.0, 2.2, s) + 5.0 * sin(s * 30.0)) / StorySfx.RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.4
		b[i] += (sin(whistle) * 0.03 + 0.008 * sin(whistle * 2.0) + air * 0.012) * env
	for c: Array in [[14.9, 2350.0], [16.6, 2780.0], [17.4, 2510.0], [18.7, 2640.0]]:
		for i: int in int(0.22 * StorySfx.RATE):
			var s: float = float(i) / StorySfx.RATE
			var f: float = c[1]
			b[int(float(c[0]) * StorySfx.RATE) + i] += (sin(TAU * f * s) + 0.5 * sin(TAU * f * 1.57 * s) + 0.3 * sin(TAU * f * 2.4 * s)) * exp(-s * 26.0) * minf(s * 900.0, 1.0) * 0.022
	for v: Array in [[15.3, 128.0, 4], [16.9, 176.0, 3], [18.0, 112.0, 5]]:
		for k: int in int(v[2]):
			StorySfx._v_syll(b, float(v[0]) + k * 0.19, 0.15, float(v[1]) * rng.randf_range(0.92, 1.1), rng.randf_range(420.0, 700.0), 0.022)
	return b


# --- The set ---------------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const SUN_AT := Vector3(-0.79, 0.3, 0.53)
	## The way of the light: a mirror of the field, three people, the boiler.
	const LINE: Array[Vector3] = [Vector3(9.0, 2.4, -22.0), Vector3(-7.0, 1.6, -14.0), Vector3(5.5, 1.6, -11.0), Vector3(-3.0, 1.6, -7.5), Vector3(2.3, 1.25, -5.33)]
	## The second it reaches each of them after the first.
	const CAUGHT: Array[float] = [3.0, 5.2, 7.4, 9.6]
	const GROWS := 0.6
	const BOILER := Vector3(2.6, 0.0, -5.2)
	## Who walks: coat, the way there (x, z), from when, until when.
	const WALKS: Array = [
		[1, [Vector2(3.5, -4.6), Vector2(2.5, -4.0), Vector2(-3.7, -6.25)], 12.6, 18.7],  # carries the first cup back along the light
		[2, [Vector2(10.3, -8.2), Vector2(3.9, -6.7)], 10.6, 16.3],
		[0, [Vector2(10.6, -7.6), Vector2(4.3, -5.5)], 11.3, 17.0],
		[3, [Vector2(10.9, -7.0), Vector2(3.85, -4.35)], 12.0, 18.0],
	]
	const COATS: Array[Color] = [Color(0.42, 0.28, 0.18), Color(0.23, 0.29, 0.36), Color(0.5, 0.4, 0.25), Color(0.4, 0.2, 0.15)]
	const LOWS: Array[Color] = [Color(0.3, 0.29, 0.31), Color(0.38, 0.31, 0.25)]
	const HATS: Array[Color] = [Color(0.68, 0.52, 0.2), Color(0.6, 0.56, 0.48), Color(0.68, 0.52, 0.2), Color(0.52, 0.24, 0.15)]
	const STEEL := Color(0.44, 0.46, 0.5)
	const DARK := Color(0.2, 0.19, 0.2)
	const COPPER := Color(0.82, 0.46, 0.28)
	const PLANK := Color(0.55, 0.43, 0.32)
	const TIN := Color(0.76, 0.78, 0.8)
	const PIVOT_Y := 2.4

	var _noise := FastNoiseLite.new()
	var _painted: StandardMaterial3D
	var _field: Array[Dictionary] = []
	var _panes: MultiMesh
	var _frames: MultiMesh
	var _folk: ShaderMaterial
	var _holders: Array[Dictionary] = []
	var _walkers: Array[Dictionary] = []
	var _cups: MultiMesh
	var _beams: Array[ShaderMaterial] = []
	var _glows: Array[StandardMaterial3D] = []
	var _steam: ShaderMaterial
	var _warm: OmniLight3D

	func _init() -> void:
		super()
		_rng.seed = 907
		_noise.seed = 4
		_noise.frequency = 0.02
		ambient(Color(0.62, 0.7, 0.84), 0.8)
		fog(Color(0.95, 0.81, 0.66), 0.0022, 0.1)
		env.background_color = Color(0.95, 0.81, 0.66)
		light_from(SUN_AT, Color(1.0, 0.82, 0.6), 2.2)
		sun.directional_shadow_max_distance = 80.0
		env.tonemap_exposure = 1.05
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.04
		_painted = StandardMaterial3D.new()
		_painted.vertex_color_use_as_albedo = true
		_painted.vertex_color_is_srgb = true
		_painted.roughness = 0.6
		_painted.metallic_specular = 0.45

	func steps() -> Array[Callable]:
		return [_sky, _earth, _earth_far, _pits, _tower, _rows, _panes_in, _frames_in, _hut, _boiler, _crate,
			_holder.bind(0), _holder.bind(1), _holder.bind(2), _walker.bind(0), _walker.bind(1), _walker.bind(2), _walker.bind(3), _cups_in, _light, _steam_in, _stones]

	func _sky_params() -> Dictionary:
		return {"sky_top": Color(0.2, 0.42, 0.68), "sky_mid": Color(0.7, 0.77, 0.8), "sky_low": Color(1.0, 0.82, 0.6), "sun_dir": SUN_AT, "sun2_dir": SUN_AT + Vector3(0.12, -0.07, 0.16),
			"sun_col": Color(1.0, 0.86, 0.62), "sun2_col": Color(1.0, 0.58, 0.34), "sun_power": 5.0, "sun_size": 0.04, "cloud": 0.35, "cloud_lit": Color(1.0, 0.88, 0.76), "cloud_dark": Color(0.72, 0.68, 0.72)}

	func _sky() -> void:
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, _sky_params())))

	# --- The yard and what lies behind it ---

	func _land(x: float, z: float) -> float:
		return 0.05 * _noise.get_noise_2d(x * 5.0, z * 5.0) * (1.0 - smoothstep(40.0, 52.0, maxf(absf(x), absf(z + 30.0))))

	func _soil(m: float) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("terrain_red_01", "diff"), "nrm": AssetLib.tex("terrain_red_01", "nor_gl"), "tex_m": m,
			"tint": Color(1.4, 1.14, 0.92), "tint_b": Color(1.62, 1.36, 1.1), "steep_at": 0.2, "patch_m": 10.0})

	func _earth() -> void:
		add_child(VisionKit.node(VisionKit.ground(110.0, 44, _land, Vector2(0, -30)), _soil(4.2)))

	func _earth_far() -> void:
		var far := func(x: float, z: float) -> float:
			return -0.5 if maxf(absf(x), absf(z + 30.0)) < 54.0 else 0.0
		add_child(VisionKit.node(VisionKit.ground(1800.0, 60, far, Vector2(0, -700)), _soil(13.0)))

	## The rims of the pits, in the steps the miners cut.
	func _pits() -> void:
		var s := VisionKit.Soup.new()
		var tones: Array[Color] = [Color(0.6, 0.38, 0.28), Color(0.72, 0.5, 0.37)]
		for g: Array in [[-520.0, -560.0, 170.0, 58.0, 4], [-210.0, -760.0, 150.0, 82.0, 5], [90.0, -840.0, 130.0, 48.0, 3], [350.0, -700.0, 170.0, 74.0, 5], [640.0, -520.0, 160.0, 54.0, 4]]:
			var n: int = g[4]
			for k: int in n:
				var first: int = s.v.size()
				var y0: float = float(g[3]) * k / n - 2.0
				var y1: float = float(g[3]) * (k + 1) / n - 2.0
				for j: int in 3:
					for i: int in 32:
						var a: float = TAU * i / 32.0
						var wide: float = float(g[2]) * (1.0 - 0.13 * k - 0.03 * float(j > 0)) * (1.0 + 0.5 * _noise.get_noise_2d(cos(a) * 45.0 + float(g[0]), sin(a) * 45.0 + float(g[1])))
						if j == 2:
							wide *= 0.6
						s.vert(Vector3(float(g[0]) + cos(a) * wide, y0 if j == 0 else y1, float(g[1]) + sin(a) * wide), Vector3.UP if j == 2 else Vector3(cos(a), 0.3, sin(a)).normalized(), tones[1] if j == 2 else tones[k % 2])
				for j: int in 2:
					for i: int in 32:
						var p: int = first + j * 32 + i
						var q: int = first + j * 32 + (i + 1) % 32
						s._quad(p, q, q + 32, p + 32)
			var top: int = s.vert(Vector3(g[0], float(g[3]) - 2.0, g[1]), Vector3.UP, tones[1])
			for i: int in 32:
				s._face(s.v.size() - 33 + i, s.v.size() - 33 + (i + 1) % 32, top, Vector3.UP)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		add_child(VisionKit.node(s.mesh(), m))

	func _rod(s: VisionKit.Soup, a: Vector3, b: Vector3, rad: float, col: Color, sides: int = 6, rad_b: float = -1.0) -> void:
		var d: Vector3 = (b - a).normalized()
		var x: Vector3 = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var z: Vector3 = d.cross(x)
		var first: int = s.v.size()
		for i: int in sides:
			var o: Vector3 = x * cos(TAU * i / sides) + z * sin(TAU * i / sides)
			s.vert(a + o * rad, o, col)
			s.vert(b + o * (rad if rad_b < 0.0 else rad_b), o, col)
		for i: int in sides:
			var p: int = first + i * 2
			var q: int = first + ((i + 1) % sides) * 2
			s._quad(p, q, q + 1, p + 1)

	## A flat round lid, looking along `out`.
	func _lid(s: VisionKit.Soup, at: Vector3, out: Vector3, rad: float, col: Color, sides: int = 14) -> void:
		var x: Vector3 = out.cross(Vector3.RIGHT if absf(out.x) < 0.8 else Vector3.UP).normalized()
		var z: Vector3 = out.cross(x)
		var mid: int = s.vert(at, out, col)
		for i: int in sides:
			s.vert(at + (x * cos(TAU * i / sides) + z * sin(TAU * i / sides)) * rad, out, col)
		for i: int in sides:
			s._face(mid, mid + 1 + i, mid + 1 + (i + 1) % sides, out)

	func _box(s: VisionKit.Soup, xf: Transform3D, size: Vector3, col: Color) -> void:
		for ax: int in 3:
			for sd: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[ax] = sd
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var w := Vector3.ZERO
				w[(ax + 2) % 3] = 1.0
				var nn: Vector3 = (xf.basis * o).normalized()
				var q: Array[int] = []
				for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					q.append(s.vert(xf * ((o + u * e.x + w * e.y) * size * 0.5), nn, col))
				s._quad(q[0], q[1], q[2], q[3])

	func _put(s: VisionKit.Soup, at: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
		var n := VisionKit.node(s.mesh(), _painted, at, shadow)
		add_child(n)
		return n

	## The tower the field works for, far back on the left: still dark, it has the day before it.
	func _tower() -> void:
		var s := VisionKit.Soup.new()
		var corner := func(i: int, y: float) -> Vector3:
			var w: float = lerpf(2.6, 1.0, y / 24.0)
			return Vector3(w if i % 4 == 1 or i % 4 == 2 else -w, y, w if i % 4 > 1 else -w)
		for i: int in 4:
			_rod(s, corner.call(i, 0.0), corner.call(i, 24.0), 0.2, STEEL)
			for k: int in 6:
				_rod(s, corner.call(i, k * 4.0 + 4.0), corner.call(i + 1, k * 4.0 + 4.0), 0.1, STEEL, 4)
				_rod(s, corner.call(i + k % 2, k * 4.0), corner.call(i + 1 - k % 2, k * 4.0 + 4.0), 0.08, STEEL, 4)
		_rod(s, Vector3(0, 23.6, 0), Vector3(0, 24.2, 0), 2.1, DARK, 14)
		_rod(s, Vector3(0, 24.2, 0), Vector3(0, 27.0, 0), 1.5, Color(0.7, 0.68, 0.64), 14)
		_rod(s, Vector3(0, 27.0, 0), Vector3(0, 27.6, 0), 1.7, DARK, 14, 0.05)
		_put(s, Vector3(-29.0, 0.0, -108.0), false)

	# --- The field of mirrors ---

	## A mirror lies flat for the night and stands up to its place: `n` is where it looks by day.
	func _add_mirror(at: Vector3, n: Vector3, from: float, takes: float) -> void:
		var h := Vector3(n.x, 0.0, n.z).normalized()
		_field.append({"at": at, "h": h, "x": Vector3.UP.cross(h), "to": acos(clampf(n.normalized().y, -1.0, 1.0)), "from": from, "takes": takes})

	func _rows() -> void:
		# The first is the one they borrow: it looks half-way between the sun and the first of them.
		_add_mirror(LINE[0], SUN_AT.normalized() + (LINE[1] - LINE[0]).normalized(), 0.0, 2.3)
		var z: float = -27.0
		for row: int in 6:
			for i: int in 14:
				var x: float = (i - 6.5) * 8.6 + (4.3 if row % 2 == 1 else 0.0) + r(-0.3, 0.3)
				if row == 0 and absf(x - LINE[0].x) < 5.5:
					continue
				_add_mirror(Vector3(x, PIVOT_Y, z), Vector3(-0.5 - x * 0.002, 0.36, 0.79), 0.2 + 1.7 * (x + 65.0) / 130.0 + row * 0.12, 4.4)
			z -= 9.0 + row * 2.6
		var s := VisionKit.Soup.new()  # the posts never move
		_rod(s, Vector3(0, -0.1, 0), Vector3(0, PIVOT_Y, 0), 0.13, STEEL, 8, 0.1)
		_box(s, Transform3D(Basis(), Vector3(0, 0.12, 0)), Vector3(0.9, 0.3, 0.9), Color(0.62, 0.58, 0.54))
		var xfs: Array[Transform3D] = []
		for m: Dictionary in _field:
			xfs.append(Transform3D(Basis(), Vector3(m["at"].x, 0.0, m["at"].z)))
		add_child(VisionKit.many(s.mesh(), _painted, xfs, PackedColorArray(), true))

	func _mirror_xf(m: Dictionary, t: float) -> Transform3D:
		var a: float = lerpf(0.06, float(m["to"]), smoothstep(float(m["from"]), float(m["from"]) + float(m["takes"]), t))
		var n: Vector3 = Vector3.UP * cos(a) + Vector3(m["h"]) * sin(a)
		var x: Vector3 = m["x"]
		return Transform3D(Basis(x, n.cross(x), n), m["at"])

	func _field_many(mesh: Mesh, m: Material, shadow: bool) -> MultiMesh:
		var xfs: Array[Transform3D] = []
		for d: Dictionary in _field:
			xfs.append(_mirror_xf(d, 0.0))
		var mi := VisionKit.many(mesh, m, xfs, PackedColorArray(), shadow)
		mi.custom_aabb = AABB(Vector3(-80, -1, -110), Vector3(160, 8, 100))
		add_child(mi)
		return mi.multimesh

	func _glass(seams: Vector2) -> ShaderMaterial:
		var m := VisionKit.mat(MIRROR, _sky_params())
		m.set_shader_parameter("seams", seams)
		return m

	func _panes_in() -> void:
		var s := VisionKit.Soup.new()
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			s.vert(Vector3(e.x * 2.3, e.y * 1.6, 0.06), Vector3.BACK, Color.WHITE, Vector2(e.x * 0.5 + 0.5, 0.5 - e.y * 0.5))
		s._quad(0, 1, 2, 3)
		_panes = _field_many(s.mesh(), _glass(Vector2(4, 3)), false)

	func _frames_in() -> void:
		var s := VisionKit.Soup.new()
		_box(s, Transform3D(), Vector3(4.72, 3.32, 0.07), STEEL)
		_rod(s, Vector3(-2.2, 0, -0.14), Vector3(2.2, 0, -0.14), 0.09, STEEL.darkened(0.2), 8)
		for x: float in [-1.5, 0.0, 1.5]:
			_box(s, Transform3D(Basis(), Vector3(x, 0, -0.08)), Vector3(0.08, 3.1, 0.1), STEEL.darkened(0.2))
		_frames = _field_many(s.mesh(), _painted, true)

	# --- Where the tea is made ---

	func _hut() -> void:
		var s := VisionKit.Soup.new()
		var wall := Color(0.62, 0.52, 0.43)
		_box(s, Transform3D(Basis(), Vector3(0, 1.25, 0)), Vector3(4.6, 2.5, 3.4), wall)
		_box(s, Transform3D(Basis(Vector3.RIGHT, 0.11), Vector3(0, 2.66, 0.1)), Vector3(5.4, 0.1, 4.4), Color(0.56, 0.27, 0.19))
		_box(s, Transform3D(Basis(), Vector3(-2.31, 1.0, 0.4)), Vector3(0.05, 2.0, 0.95), DARK)
		_box(s, Transform3D(Basis(), Vector3(-0.4, 1.45, 1.71)), Vector3(1.3, 0.8, 0.05), Color(0.36, 0.44, 0.5))
		_box(s, Transform3D(Basis(), Vector3(-0.4, 1.0, 1.76)), Vector3(1.5, 0.08, 0.16), PLANK)
		_box(s, Transform3D(Basis(), Vector3(-0.4, 0.42, 2.1)), Vector3(1.9, 0.07, 0.36), PLANK)
		for x: float in [-1.2, 0.4]:
			_box(s, Transform3D(Basis(), Vector3(x, 0.2, 2.1)), Vector3(0.08, 0.42, 0.3), PLANK.darkened(0.2))
		_put(s, Vector3(13.4, 0.0, -8.4))

	## A copper boiler on three legs, with a black plate on the side the light comes from.
	func _boiler() -> void:
		var s := VisionKit.Soup.new()
		for k: int in 3:
			var o := Vector3(cos(TAU * k / 3.0 + 0.5), 0, sin(TAU * k / 3.0 + 0.5))
			_rod(s, o * 0.36, o * 0.25 + Vector3(0, 0.74, 0), 0.028, DARK)
		_rod(s, Vector3(0, 0.68, 0), Vector3(0, 0.74, 0), 0.34, DARK, 18)
		s.loft([[Vector3(0, 0.72, 0), 0.3, 0.3], [Vector3(0, 0.86, 0), 0.355, 0.355], [Vector3(0, 1.2, 0), 0.36, 0.36], [Vector3(0, 1.48, 0), 0.33, 0.33], [Vector3(0, 1.6, 0), 0.24, 0.24], [Vector3(0, 1.67, 0), 0.1, 0.1]],
			Vector3.RIGHT, 20, Vector2.ZERO, Vector2.ZERO, 0.0, COPPER, true)
		for y: float in [0.88, 1.44]:
			_rod(s, Vector3(0, y, 0), Vector3(0, y + 0.035, 0), 0.368, COPPER.darkened(0.45), 20)
		_rod(s, Vector3(0, 1.66, 0), Vector3(0, 1.76, 0), 0.035, DARK, 8, 0.05)
		_lid(s, Vector3(0, 1.76, 0), Vector3.UP, 0.05, DARK, 8)
		_rod(s, Vector3(0.14, 1.55, 0.0), Vector3(0.14, 1.95, 0.0), 0.03, COPPER.darkened(0.2), 8)
		_rod(s, Vector3(0.2, 0.92, 0.3), Vector3(0.27, 0.92, 0.42), 0.022, COPPER.darkened(0.3))
		_rod(s, Vector3(0.265, 0.92, 0.41), Vector3(0.265, 0.84, 0.41), 0.018, COPPER.darkened(0.3))
		_box(s, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.24, 0.965, 0.37)), Vector3(0.12, 0.02, 0.03), DARK)
		var plate: Vector3 = LINE[4] - BOILER
		var out: Vector3 = (LINE[3] - LINE[4]).normalized()
		_rod(s, plate - out * 0.1, plate, 0.2, DARK, 16)
		_lid(s, plate, out, 0.2, DARK.darkened(0.3), 16)
		_put(s, BOILER)

	func _cup_into(s: VisionKit.Soup, at: Vector3) -> void:
		_rod(s, at, at + Vector3(0, 0.095, 0), 0.042, TIN, 10, 0.047)
		_lid(s, at + Vector3(0, 0.08, 0), Vector3.UP, 0.044, Color(0.36, 0.17, 0.08), 10)
		_box(s, Transform3D(Basis(), at + Vector3(0.062, 0.05, 0)), Vector3(0.03, 0.055, 0.01), TIN)

	func _crate() -> void:
		var s := VisionKit.Soup.new()
		for k: int in 4:
			_box(s, Transform3D(Basis(), Vector3(0, 0.08 + k * 0.155, 0)), Vector3(0.92, 0.14, 0.52), PLANK.darkened(0.1 * (k % 2)))
		for x: float in [-0.44, 0.44]:
			_box(s, Transform3D(Basis(), Vector3(x, 0.31, 0)), Vector3(0.07, 0.62, 0.56), PLANK.darkened(0.25))
		for k: int in 4:
			_cup_into(s, Vector3(-0.3 + 0.17 * k, 0.62, 0.07 * sin(k * 2.4)))
		_put(s, Vector3(3.15, 0.0, -6.15)).rotation.y = 0.25

	# --- B shift ---

	## A settler with a miner's round hat on.
	func _miner(k: int, arms: float) -> ArrayMesh:
		var arr: Array = VisionKit.settler(1 if k == 3 else 0, COATS[k], LOWS[k % 2], HATS[k].darkened(0.3), arms).surface_get_arrays(0)
		var s := VisionKit.Soup.new()
		s.v = arr[Mesh.ARRAY_VERTEX]
		s.n = arr[Mesh.ARRAY_NORMAL]
		s.c = arr[Mesh.ARRAY_COLOR]
		s.uv = arr[Mesh.ARRAY_TEX_UV]
		s.uv2 = arr[Mesh.ARRAY_TEX_UV2]
		s.idx = arr[Mesh.ARRAY_INDEX]
		_rod(s, Vector3(0, 1.665, 0), Vector3(0, 1.69, 0), 0.148, HATS[k], 14, 0.122)
		_rod(s, Vector3(0, 1.69, 0), Vector3(0, 1.775, 0), 0.12, HATS[k], 12, 0.1)
		_rod(s, Vector3(0, 1.775, 0), Vector3(0, 1.82, 0), 0.1, HATS[k], 12, 0.004)
		return s.mesh()

	func _person(k: int, arms: float) -> MultiMesh:
		if _folk == null:
			_folk = VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 1.7, "back": VisionKit.tone(Color(1.15, 1.1, 1.05)), "mottle": 0.0, "rough": 0.9, "rim": 0.8})
		var one: Array[Transform3D] = [Transform3D()]
		var mi := VisionKit.many(_miner(k, arms), _folk, one, PackedColorArray([Color(r(0, TAU), 0.0, 0.004, 0.0)]), true)
		mi.custom_aabb = AABB(Vector3(-16, -1, -24), Vector3(34, 5, 26))
		add_child(mi)
		return mi.multimesh

	## One who holds a mirror: they turn with it until it hands the light on to the next.
	func _holder(i: int) -> void:
		var at: Vector3 = LINE[i + 1]
		var n: Vector3 = (LINE[i] - at).normalized() + (LINE[i + 2] - at).normalized()
		var s := VisionKit.Soup.new()
		_lid(s, Vector3(0, 0, 0.012), Vector3.BACK, 0.32, Color.WHITE, 28)
		for k: int in s.v.size():
			s.uv[k] = Vector2(s.v[k].x, -s.v[k].y) / 0.64 + Vector2(0.5, 0.5)
		var glass := _glass(Vector2.ZERO)
		var face := VisionKit.node(s.mesh(), glass)
		var f := VisionKit.Soup.new()
		_lid(f, Vector3(0, 0, -0.02), Vector3.FORWARD, 0.34, PLANK, 28)
		_rod(f, Vector3(0, 0, -0.02), Vector3(0, 0, 0.02), 0.34, COPPER.darkened(0.25), 28)
		_rod(f, Vector3(0, -0.32, 0), Vector3(0.1, -0.5, -0.04), 0.02, PLANK)
		var frame := VisionKit.node(f.mesh(), _painted, Vector3.ZERO, true)
		add_child(face)
		add_child(frame)
		_holders.append({"who": _person([3, 0, 2][i], 0.75), "at": at, "yaw": atan2(n.x, n.z), "rise": asin(clampf(n.normalized().y, -1.0, 1.0)), "off": [0.6, -0.55, 0.6][i], "face": face, "frame": frame, "glass": glass})

	func _walker(i: int) -> void:
		var w: Array = WALKS[i]
		var way := Curve3D.new()
		for p: Vector2 in w[1]:
			way.add_point(Vector3(p.x, 0, p.y))
		_walkers.append({"who": _person(w[0], 0.45), "way": way, "from": float(w[2]), "till": float(w[3]), "ph": r(0, TAU)})

	func _cups_in() -> void:
		var s := VisionKit.Soup.new()
		_cup_into(s, Vector3.ZERO)
		var xfs: Array[Transform3D] = []
		xfs.resize(WALKS.size())
		xfs.fill(Transform3D())
		var mi := VisionKit.many(s.mesh(), _painted, xfs)
		mi.custom_aabb = AABB(Vector3(-16, -1, -24), Vector3(34, 5, 26))
		add_child(mi)
		_cups = mi.multimesh

	# --- The light ---

	func _light() -> void:
		for i: int in 4:
			var a: Vector3 = LINE[i]
			var b: Vector3 = LINE[i + 1]
			var s := VisionKit.Soup.new()
			var up := Vector3(0, 0.1, 0)
			for k: int in 13:
				var p: Vector3 = a.lerp(b, k / 12.0)
				s.vert(p - up, Vector3.UP, Color.WHITE, Vector2(-1, k / 12.0))
				s.vert(p + up, Vector3.UP, Color.WHITE, Vector2(1, k / 12.0))
				if k > 0:
					s._quad(k * 2 - 2, k * 2 - 1, k * 2 + 1, k * 2)
			var m := VisionKit.mat(BEAM, {"from": a, "to": b, "width": 0.3 if i == 0 else 0.22})
			_beams.append(m)
			var n := VisionKit.node(s.mesh(), m)
			n.extra_cull_margin = 1.0
			add_child(n)
			var g := StandardMaterial3D.new()
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			g.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			g.disable_fog = true
			g.albedo_texture = VisionScenes.soft_dot()
			g.albedo_color = Color(1.0, 0.8, 0.5, 0.0)
			_glows.append(g)
			var q := QuadMesh.new()
			q.size = Vector2.ONE * (1.5 if i < 3 else 1.2)
			var back: Vector3 = (a - b).normalized() * 0.2
			add_child(VisionKit.node(q, g, b + back))
		_warm = OmniLight3D.new()  # what the plate throws on the people round it
		_warm.light_color = Color(1.0, 0.76, 0.46)
		_warm.light_energy = 0.0
		_warm.omni_range = 5.0
		_warm.light_specular = 0.3
		_warm.position = LINE[4] + Vector3(-0.35, 0.25, 0.5)
		add_child(_warm)

	func _steam_in() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		var t: float = 10.6
		while t < 20.0:
			var full: float = smoothstep(10.4, 13.5, t)
			xfs.append(Transform3D(Basis(), BOILER + Vector3(0.14 + r(-0.02, 0.02), 1.97, r(-0.02, 0.02))))
			cu.append(Color(t, r(2.2, 3.4), lerpf(0.25, 0.75, full) * r(0.8, 1.15), _rng.randf()))
			t += lerpf(0.4, 0.17, full)
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_steam = VisionKit.mat(VisionKit.PUFF, {"wind": Vector3(0.1, 0.42, -0.04), "lit": Color(1.0, 0.96, 0.9), "shade": Color(0.82, 0.8, 0.82), "fire": Color(0.66, 0.65, 0.64)})
		var mi := VisionKit.many(q, _steam, xfs, cu)
		mi.custom_aabb = AABB(BOILER + Vector3(-1.5, 1.0, -1.5), Vector3(3, 4, 3))
		add_child(mi)

	func _stones() -> void:
		var s := VisionKit.Soup.new()
		s.loft([[Vector3(0, -0.1, -1.0), 0.25, 0.2], [Vector3(0.05, 0.0, -0.7), 0.72, 0.5], [Vector3(-0.08, 0.06, -0.1), 0.95, 0.72], [Vector3(0.1, 0.0, 0.5), 0.75, 0.5], [Vector3(0, -0.1, 0.95), 0.25, 0.2]],
			Vector3.RIGHT, 10, Vector2.ZERO, Vector2.ZERO, 0.0)
		var xfs: Array[Transform3D] = []
		for i: int in 150:
			var z: float = r(-50, 4)
			var x: float = r(-1, 1) * (9.0 + absf(z) * 0.7)
			if z > -16.0 and absf(x - 1.0) < 8.0:  # the yard is swept where they walk
				continue
			var big: float = r(0.04, 0.2)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.15, 0.75, 1.0) * big), Vector3(x, _land(x, z) + big * 0.1, z)))
		var m := _soil(1.3)
		m.set_shader_parameter("tint", Color(0.95, 0.72, 0.58))
		m.set_shader_parameter("tint_b", Color(0.8, 0.6, 0.5))
		add_child(VisionKit.many(s.mesh(), m, xfs, PackedColorArray(), true))

	# --- Second by second ---

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-0.6, 0.5, u), lerpf(4.8, 1.75, u), lerpf(8.0, 0.7, u)), Vector3(lerpf(0.5, 0.55, u), lerpf(1.0, 1.25, u), lerpf(-14.0, -6.8, u)), 50.0)
		if _panes and _frames:
			for i: int in _field.size():
				var xf: Transform3D = _mirror_xf(_field[i], t)
				_panes.set_instance_transform(i, xf)
				_frames.set_instance_transform(i, xf)
		for i: int in _holders.size():
			_hold(i, t)
		for i: int in _walkers.size():
			_walk(i, t)
		for i: int in _beams.size():
			var on: float = _reached(i, t)
			_beams[i].set_shader_parameter("now", t)
			_beams[i].set_shader_parameter("reach", on)
			_glows[i].albedo_color.a = 0.5 * smoothstep(CAUGHT[i] - 0.1, CAUGHT[i] + 0.8, t)
		if _warm:
			_warm.light_energy = 1.3 * smoothstep(CAUGHT[3], CAUGHT[3] + 2.0, t)
		if _steam:
			_steam.set_shader_parameter("now", t)

	## How far stretch i of the light has come, 0 to 1.
	func _reached(i: int, t: float) -> float:
		return smoothstep(CAUGHT[i] - GROWS, CAUGHT[i], t)

	func _hold(i: int, t: float) -> void:
		var h: Dictionary = _holders[i]
		var found: float = smoothstep(CAUGHT[i] + 0.1, CAUGHT[i + 1] - GROWS, t)
		var yaw: float = float(h["yaw"]) + float(h["off"]) * (1.0 - found) + 0.006 * sin(t * 1.7 + i * 2.0)
		var turned := Basis(Vector3.UP, yaw)
		var glass := Transform3D(turned * Basis(Vector3.RIGHT, -float(h["rise"])), h["at"])
		(h["face"] as MeshInstance3D).transform = glass
		(h["frame"] as MeshInstance3D).transform = glass
		(h["glass"] as ShaderMaterial).set_shader_parameter("lit", 0.8 * smoothstep(CAUGHT[i] - 0.1, CAUGHT[i] + 0.8, t))
		var feet: Vector3 = Vector3(h["at"]) - turned * Vector3(0.12, 0.0, 0.42)
		feet.y = _land(feet.x, feet.z)
		(h["who"] as MultiMesh).set_instance_transform(0, Transform3D(turned, feet))

	func _walk(i: int, t: float) -> void:
		var w: Dictionary = _walkers[i]
		var way: Curve3D = w["way"]
		var from: float = w["from"]
		var till: float = w["till"]
		var k: float = clampf((t - from) / (till - from), 0.0, 1.0)
		var long: float = way.get_baked_length()
		var gone: float = lerpf(k, smoothstep(0.0, 1.0, k), 0.35) * long
		var at: Vector3 = way.sample_baked(gone)
		var ahead: Vector3 = way.sample_baked(minf(gone + 0.5, long)) - way.sample_baked(maxf(gone - 0.5, 0.0))
		var looks: Vector3 = (LINE[3] if i == 0 else BOILER) - at  # at the one they bring it to, or at the tea
		var yaw: float = lerp_angle(atan2(ahead.x, ahead.z), atan2(looks.x, looks.z), smoothstep(till - 0.6, till + 0.6, t))
		if i == 0:  # until then, at the boiler
			yaw = lerp_angle(atan2(BOILER.x - at.x, BOILER.z - at.z), yaw, smoothstep(from - 0.5, from + 0.5, t))
		at.y = _land(at.x, at.z)
		var xf := Transform3D(Basis(Vector3.UP, yaw), at)
		var who: MultiMesh = w["who"]
		who.set_instance_transform(0, xf)
		who.set_instance_custom_data(0, Color(float(w["ph"]) + gone * 5.2, 0.32 * smoothstep(0.0, 0.5, minf(t - from, till - t)), 0.004, 0.0))
		if _cups:
			_cups.set_instance_transform(i, xf * Transform3D(Basis(), Vector3(0.25, 1.17, 0.33)))
