extends RefCounted
## Rime, Glasshouse Ridge, when the cold had come to stay: "The green winter". Three nights in one glasshouse. In
## the first the keeper carries a lantern along the beds, and behind it the beans begin to climb. In the second the
## panes are white at the edges and the beans are as high as the keeper. In the third there is ice on every pane:
## the keeper's coat goes round the smallest seedlings, the lantern on a hook above them, and the keeper walks home in
## shirt sleeves. When the door has closed the sunflowers turn to the light, and the seedlings open.

const GREEN := "res://art/shaders/visions/rime_garden_green.gdshader"
const GLASS := "res://art/shaders/visions/rime_garden_glass.gdshader"
const NIGHT := "res://art/shaders/visions/rime_lake_sky.gdshader"
const BEDS: Array = [["rime_garden_wind", -17.0, true], ["rime_garden_nights", 3.0, false]]

const DARK: Array[float] = [5.0, 10.0]  # between two nights the picture goes dark for a moment
const WRAP := [10.7, 12.3]              # the coat goes round the seedlings
const LIFTS := [13.1, 14.1]             # the lantern goes up on its hook
const LEAVES := 14.4                    # the keeper turns to go
const DOOR := [17.8, 18.6, 19.3, 20.2]  # it opens, is open, begins to close, is shut


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([GREEN, GLASS, NIGHT])


# --- Sound -----------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"rime_garden_wind": return StorySfx.wav(FaunaSounds.loopify(_wind(rng), 1.5), true)
		"rime_garden_nights": return StorySfx.wav(_nights(rng))
	return null


## The winter, outside the glass.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.5)
	var a: float = 0.0
	var c: float = 0.0
	var lo: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * (0.045 + 0.02 * sin(TAU * t / 10.0))
		c += (a - c) * 0.045
		lo += (c - lo) * 0.012
		b[i] = (c - lo) * 2.6 * (0.7 + 0.3 * sin(TAU * t / 5.0 + 0.8))
	return b


## Boots on the flags, the lantern's handle, leaves that open; the coat, the hook, the door.
static func _nights(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var gone: float = 0.0
	for k: int in 200:
		var t: float = k * 0.1
		var now: float = Set.walked(t)
		if now < gone:
			gone = 0.0
		if int(now / Set.STEP_M) > int(gone / Set.STEP_M):
			_boot(b, rng, t, 0.2 * lerpf(1.0, 0.35, clampf(now / 6.5, 0.0, 1.0)))
			if t < LEAVES:
				_squeak(b, t + 0.18, 0.035 * lerpf(1.0, 0.4, clampf(now / 6.5, 0.0, 1.0)))
		gone = now
	for q: Array in [[0.6, 4.2, 0.05], [5.6, 4.0, 0.075], [15.0, 4.6, 0.045]]:
		_rustle(b, rng, q[0], q[1], q[2])
	_cloth(b, rng, WRAP[0] + 0.1, 1.5, 0.16)
	_cloth(b, rng, WRAP[1] + 0.15, 0.6, 0.1)
	_squeak(b, LIFTS[0] + 0.1, 0.05)
	for k: int in 3:
		_tink(b, LIFTS[1] - 0.05 + k * 0.19, 1850.0 + 240.0 * k, 0.07 / (k + 1.0))
	_squeak(b, LIFTS[1] + 0.55, 0.03)
	_creak(b, DOOR[0], 0.7, 0.06)
	_gust(b, rng, DOOR[0] + 0.1, 2.3, 0.3)
	_boot(b, rng, DOOR[3] - 0.32, 0.16)  # and shut
	return b


static func _boot(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, amp: float) -> void:
	for part: int in 2:  # heel, then sole
		var at: int = int((at_s + part * 0.07) * StorySfx.RATE)
		var lp: float = 0.0
		var ph: float = 0.0
		for i: int in mini(int(0.14 * StorySfx.RATE), b.size() - at):
			var s: float = float(i) / StorySfx.RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.24
			ph += TAU * (92.0 - 190.0 * s) / StorySfx.RATE
			b[at + i] += (lp * 0.5 + sin(ph) * 0.7 * (1.0 - part * 0.6)) * exp(-s * 38.0) * minf(s * 400.0, 1.0) * amp


## The wire handle turns in its eyes.
static func _squeak(b: PackedFloat32Array, at_s: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(0.16 * StorySfx.RATE)
	var ph: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		ph += TAU * (1130.0 + 210.0 * sin(PI * u)) / StorySfx.RATE
		b[at + i] += (sin(ph) + 0.35 * sin(ph * 2.02)) * pow(sin(PI * u), 2.0) * amp


static func _tink(b: PackedFloat32Array, at_s: float, hz: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	for i: int in mini(int(0.5 * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		b[at + i] += (sin(TAU * hz * s) + 0.5 * sin(TAU * hz * 2.76 * s)) * exp(-s * 13.0) * minf(s * 900.0, 1.0) * amp


## Many small leaves, each a breath of its own.
static func _rustle(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, dur: float, amp: float) -> void:
	var t: float = at_s
	while t < at_s + dur:
		var at: int = int(t * StorySfx.RATE)
		var n: int = int(rng.randf_range(0.05, 0.16) * StorySfx.RATE)
		var k: float = rng.randf_range(0.18, 0.4)
		var own: float = amp * rng.randf_range(0.3, 1.0) * sin(PI * clampf((t - at_s) / dur, 0.02, 0.98))
		var lp: float = 0.0
		for i: int in mini(n, b.size() - at):
			var w: float = rng.randf_range(-1.0, 1.0)
			lp += (w - lp) * k
			b[at + i] += (w - lp) * sin(PI * float(i) / n) * own
		t += rng.randf_range(0.04, 0.16)


static func _cloth(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, dur: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lp: float = 0.0
	var lo: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
		lo += (lp - lo) * 0.05
		b[at + i] += (lp - lo) * sin(PI * u) * (0.55 + 0.45 * sin(u * 21.0)) * amp


static func _creak(b: PackedFloat32Array, at_s: float, dur: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var ph: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		ph += TAU * (164.0 + 70.0 * u + 9.0 * sin(u * 40.0)) / StorySfx.RATE
		b[at + i] += (fposmod(ph / TAU, 1.0) - 0.5) * (0.5 + 0.5 * sin(u * 90.0)) * sin(PI * u) * amp


## The wind comes in as long as the door is open.
static func _gust(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, dur: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lp: float = 0.0
	var lo: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.05 + 0.05 * sin(PI * u))
		lo += (lp - lo) * 0.02
		b[at + i] += (lp - lo) * smoothstep(0.0, 0.4, u) * smoothstep(1.0, 0.7, u) * amp


# --- The set ---------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const HALF := 3.0       # the house: half its width, where its arch begins, how far that rises
	const FOOT := 0.6
	const RISE := 2.55
	const NEAR := 4.9       # from behind us ...
	const END := -7.0       # ... to the wall with the door
	const RIB := 1.7
	const SOIL := 0.52
	const PANES := 18       # round the arch
	const BED := Vector2(0.72, 2.6)   # a bed: from the path to the glass
	const TRAY := Vector3(1.06, 0.53, -0.85)   # the seedlings
	const STAND := Vector3(0.86, 0.9, -0.36)   # the lantern's handle while it stands on the bed's edge
	const HOOK := Vector3(1.0, 1.7, -0.78)     # and on its hook
	const BY_TRAY := Vector3(0.56, 0, -0.72)
	const STEP_M := 0.6     # one step
	const HIP := 0.92
	const ARM := Vector2(0.29, 0.27)
	const LEG := Vector2(0.45, 0.43)
	const WOOL := Color("6e4a17")
	const WOOL_LOW := Color("4a3015")
	const FLEECE := Color("eadfc8")
	const CREAM := Color(0.79, 0.76, 0.67)
	const FLAME := Color(1.0, 0.66, 0.34)
	## The sunflowers: x, z, height, how wide the head is.
	const SUNS: Array[Vector4] = [Vector4(1.72, -1.75, 1.42, 0.17), Vector4(1.4, -2.5, 1.55, 0.19), Vector4(-1.42, -1.3, 1.36, 0.18), Vector4(-1.75, -2.05, 1.5, 0.16), Vector4(-1.36, -3.0, 1.62, 0.18)]

	var _noise := FastNoiseLite.new()
	var _soup: VisionKit.Soup
	var _paint: StandardMaterial3D
	var _greens: Array[ShaderMaterial] = []
	var _sprouts: ShaderMaterial
	var _panes: Array[ShaderMaterial] = []
	var _sky: ShaderMaterial
	var _heads: Array[Node3D] = []
	var _man: Node3D
	var _coat: Array[Node3D] = []     # body, upper arms, lower arms: in the coat ...
	var _shirt: Array[Node3D] = []    # ... and without
	var _rest: Array[Node3D] = []     # head, thighs, shins, feet
	var _wrap: Node3D
	var _lantern: Node3D
	var _halo: StandardMaterial3D
	var _lamp: OmniLight3D
	var _bounce: OmniLight3D
	var _spill: OmniLight3D
	var _late: Array[Node3D] = []     # what is there in the third night only
	var _door: Node3D

	func _init() -> void:
		super()
		_rng.seed = 610
		_noise.seed = 11
		_noise.frequency = 0.01
		ambient(Color(0.36, 0.5, 0.66), 0.42)
		fog(Color(0.08, 0.13, 0.2), 0.012)
		env.background_color = Color(0.03, 0.05, 0.09)
		light_from(Vector3(-0.5, 1.0, 0.25), Color(0.55, 0.76, 0.88), 0.35)  # the night sky, through the glass
		sun.directional_shadow_max_distance = 16.0
		sun.light_specular = 0.2
		env.tonemap_exposure = 1.25
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.12
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.82
		_paint.metallic_specular = 0.3

	func steps() -> Array[Callable]:
		return [_outside, _hills, _firs, _ribs, _bars, _glass, _wall, _gable, _porch, _floor, _boards, _earth, _strings, _beans, _beans, _beans, _lettuces, _sunflowers, _sun_heads, _seedlings, _coat_round, _things, _light, _keeper, _keeper_coat, _keeper_shirt]

	# --- Its parts ---

	func _done(rough: float = 0.82, shadow: bool = false) -> MeshInstance3D:
		var m: StandardMaterial3D = _paint
		if rough != 0.82:
			m = _paint.duplicate()
			m.roughness = rough
		var n := VisionKit.node(_soup.mesh(), m, Vector3.ZERO, shadow)
		_soup = null
		return n

	func _new() -> VisionKit.Soup:
		_soup = VisionKit.Soup.new()
		return _soup

	func _box(xf: Transform3D, size: Vector3, col: Color) -> void:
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
					q.append(_soup.vert(xf * ((o + a * e.x + b * e.y) * h), nn, col))
				_soup._quad(q[0], q[1], q[2], q[3])

	func _at(p: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> void:
		_box(Transform3D(Basis(Vector3.UP, yaw), p), size, col)

	func _bar(a: Vector3, b: Vector3, ra: float, rb: float, segs: int, col: Color, cap: bool = false) -> void:
		var up: Vector3 = (b - a).normalized()
		var x: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
		var z: Vector3 = x.cross(up)
		var first: int = _soup.v.size()
		for k: int in segs:
			var t: float = TAU * k / segs
			var o: Vector3 = x * cos(t) + z * sin(t)
			_soup.vert(a + o * ra, o, col)
			_soup.vert(b + o * rb, o, col)
		for k: int in segs:
			var p: int = first + k * 2
			var q: int = first + ((k + 1) % segs) * 2
			_soup._quad(p, q, q + 1, p + 1)
		if cap:
			var mid: int = _soup.vert(b, up, col)
			var ring: int = _soup.v.size()
			for k: int in segs:
				_soup.vert(_soup.v[first + k * 2 + 1], up, col)
			for k: int in segs:
				_soup._face(ring + k, ring + (k + 1) % segs, mid, up)

	## A place on the arch: a from 0 (right foot) over PI / 2 (the top) to PI.
	func _arch(a: float, z: float, out: float = 0.0) -> Vector3:
		return Vector3(cos(a) * (HALF + out), FOOT + sin(a) * (RISE + out), z)

	## How high the glass is over a place beside the path.
	func roof(x: float) -> float:
		return FOOT + RISE * sqrt(maxf(1.0 - pow(x / HALF, 2.0), 0.0))

	func _tone(c: Color, by: float) -> Color:
		var k: float = 1.0 + r(-by, by)
		return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1))

	# --- Outside ---

	func _outside() -> void:
		_sky = VisionKit.mat(NIGHT, {"giant_dir": Vector3(0.05, 0.2, -1.0), "giant_r": 0.055, "aurora": 0.85, "zenith": Color(0.05, 0.09, 0.19), "low": Color(0.15, 0.27, 0.37)})
		add_child(VisionKit.dome(_sky))

	func _snow_h(x: float, z: float) -> float:
		var d: float = Vector2(x, z + 1.0).length()
		var n: float = _noise.get_noise_2d(x * 6.0, z * 6.0)
		return -0.12 + 0.5 * n * smoothstep(8.0, 20.0, d) + (5.5 + 6.0 * _noise.get_noise_2d(x * 1.3 + 70.0, z * 1.3)) * smoothstep(22.0, 95.0, d)

	func _hills() -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.79, 0.88)
		m.roughness = 0.9
		add_child(VisionKit.node(VisionKit.ground(230.0, 60, _snow_h, Vector2(0, -20)), m))

	func _firs() -> void:
		var s := _new()
		_bar(Vector3.ZERO, Vector3(0, 0.95, 0), 0.02, 0.004, 5, Color(0.2, 0.15, 0.12))
		for i: int in 11:
			var u: float = i / 10.0
			var y: float = lerpf(0.12, 0.95, pow(u, 0.9))
			var n: int = 9 if i < 7 else 6
			for k: int in n:
				var a: float = TAU * (k + r(-0.3, 0.3)) / n + i * 0.7
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-out.z, 0, out.x)
				var l: float = lerpf(0.24, 0.035, pow(u, 0.85)) * r(0.8, 1.15)
				var p: Array[int] = []
				for e: Array in [[0.0, 0.0, 0.02, 0.0], [0.5, 0.3, -0.1, 0.35], [0.5, -0.3, -0.1, 0.35], [1.05, 0.0, -0.36, 0.8], [0.5, 0.0, 0.0, 0.6]]:
					p.append(s.vert(Vector3(0, y, 0) + out * l * float(e[0]) + side * l * float(e[1]) + Vector3(0, l * float(e[2]), 0), (Vector3.UP + out * 0.5).normalized(), Color(0.1, 0.17, 0.16).lerp(Color(0.62, 0.7, 0.78), float(e[3]))))
				for f: Array in [[0, 1, 4], [0, 4, 2], [1, 3, 4], [4, 3, 2]]:
					s._face(p[f[0]], p[f[1]], p[f[2]], Vector3.UP)
		var tree: ArrayMesh = s.mesh()
		_soup = null
		var xfs: Array[Transform3D] = []
		for i: int in 90:
			var a: float = r(-2.2, 2.2)
			var d: float = r(17.0, 34.0) if i % 3 > 0 else r(36.0, 62.0)
			var at := Vector3(sin(a) * d, 0, -cos(a) * d - 1.0)
			var k: float = r(4.5, 9.0)
			at.y = _snow_h(at.x, at.z) - 0.2
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.1, 1.0, 1.1) * k), at))
		add_child(VisionKit.many(tree, _paint, xfs))

	# --- The house ---

	func _arc(z: float, deep: float, thick: float, col: Color, segs: int = 24) -> void:
		var last: Array[int] = []
		for i: int in segs + 1:
			var a: float = PI * i / segs
			var p: Vector3 = _arch(a, z)
			var o := Vector3(cos(a) / HALF, sin(a) / RISE, 0).normalized()
			var hz := Vector3(0, 0, thick * 0.5)
			var now: Array[int] = [
				_soup.vert(p - o * deep - hz, -o, col), _soup.vert(p - o * deep + hz, -o, col),
				_soup.vert(p - o * deep - hz, Vector3.FORWARD, col), _soup.vert(p - hz, Vector3.FORWARD, col),
				_soup.vert(p - o * deep + hz, Vector3.BACK, col), _soup.vert(p + hz, Vector3.BACK, col)]
			for k: int in ([0, 2, 4] if i > 0 else []):
				_soup._quad(last[k], last[k + 1], now[k + 1], now[k])
			last = now

	func _ribs() -> void:
		_new()
		for i: int in 8:
			_arc(NEAR - i * RIB, 0.13, 0.07, _tone(CREAM, 0.04))
		for sd: float in [-1.0, 1.0]:  # the low brick wall it stands on
			_at(Vector3(sd * (HALF + 0.02), FOOT * 0.5, (NEAR + END) * 0.5), Vector3(0.2, FOOT, NEAR - END), Color(0.42, 0.2, 0.15))
			_at(Vector3(sd * (HALF - 0.02), FOOT + 0.02, (NEAR + END) * 0.5), Vector3(0.28, 0.05, NEAR - END), CREAM)
		for a: float in [0.9, PI - 0.9, PI * 0.5]:  # and three beams along it
			var p: Vector3 = _arch(a, (NEAR + END) * 0.5, -0.11)
			_box(Transform3D(Basis(Vector3.BACK, a), p), Vector3(0.05, 0.05, NEAR - END), CREAM)
		add_child(_done(0.6, true))

	func _bars() -> void:
		_new()
		var col := Color(0.4, 0.43, 0.46)
		for i: int in 21:
			if i % 3 > 0:
				_arc(NEAR - i * RIB / 3.0, 0.035, 0.018, col, PANES)
		for k: int in range(1, PANES):
			var a: float = PI * k / PANES
			_box(Transform3D(Basis(Vector3.BACK, a), _arch(a, (NEAR + END) * 0.5, -0.015)), Vector3(0.03, 0.018, NEAR - END), col)
		add_child(_done(0.5))

	func _pane(more: Dictionary) -> ShaderMaterial:
		var m := VisionKit.mat(GLASS, more)
		_panes.append(m)
		return m

	func _glass() -> void:
		var s := _new()
		var rows: int = PANES * 2
		for i: int in rows + 1:
			var a: float = PI * i / rows
			for e: int in 2:
				var p: Vector3 = _arch(a, NEAR if e == 0 else END)
				s.vert(p, Vector3(-cos(a) / HALF, -sin(a) / RISE, 0).normalized(), Color.WHITE, Vector2((NEAR - END) / RIB * 3.0 * e, float(i) * 0.5), Vector2(p.y, 0))
			if i > 0:
				s._quad(i * 2 - 2, i * 2 - 1, i * 2 + 1, i * 2)
		var n := VisionKit.node(s.mesh(), _pane({"pane": Vector2(RIB / 3.0, 0.486)}))
		_soup = null
		add_child(n)

	const WALL := 2.25  # the brick goes up to here, then glass

	## The wall at the end, brick by brick, round the door.
	func _wall() -> void:
		var s := _new()
		var rows: int = 24
		var high: float = WALL / rows
		for j: int in rows:
			var y: float = (j + 0.5) * high
			var wide: float = HALF * sqrt(1.0 - pow(maxf(y + high * 0.5 - FOOT, 0.0) / RISE, 2.0)) - 0.04
			var x: float = -wide
			var first: float = 0.13 if j % 2 == 0 else 0.26
			while x < wide - 0.02:
				var l: float = minf(first, wide - x)
				first = 0.26
				if (x + l < -0.6 or x > 0.6) or y > 2.12:
					var c: Color = _tone(Color(0.5, 0.235, 0.18).lerp(Color(0.38, 0.19, 0.17), _rng.randf()), 0.08)
					_at(Vector3(x + l * 0.5, y, END + r(-0.004, 0.006)), Vector3(l - 0.014, high - 0.014, 0.1), c)
				x += l
			for sd: float in [-1.0, 1.0]:  # the mortar behind them
				var from: float = 0.0 if y > 2.12 else 0.56
				var q: Array[int] = []
				for e: Vector2 in [Vector2(from, -0.5), Vector2(wide + 0.04, -0.5), Vector2(wide + 0.04, 0.5), Vector2(from, 0.5)]:
					q.append(s.vert(Vector3(sd * e.x, y + e.y * high, END + 0.035), Vector3.BACK, Color(0.45, 0.4, 0.37)))
				s._quad(q[0], q[1], q[2], q[3])
		add_child(_done())

	func _gable() -> void:
		var s := _new()
		var from: float = asin((WALL - FOOT) / RISE)
		var mid: int = s.vert(Vector3(0, WALL, END + 0.02), Vector3.BACK, Color.WHITE, Vector2(10.0, 0.0), Vector2(WALL, 0))
		for i: int in 17:
			var a: float = lerpf(from, PI - from, i / 16.0)
			var p: Vector3 = _arch(a, END + 0.02)
			s.vert(p, Vector3.BACK, Color.WHITE, Vector2(10.0 + p.x / 0.5, (p.y - WALL) / 0.46), Vector2(p.y, 0))
			if i > 0:
				s._face(mid, mid + i, mid + i + 1, Vector3.BACK)
		add_child(VisionKit.node(s.mesh(), _pane({"pane": Vector2(0.5, 0.46)})))
		_new()
		for k: int in range(-4, 5):
			var x: float = k * 0.5
			_at(Vector3(x, (WALL + roof(x)) * 0.5, END + 0.03), Vector3(0.03, roof(x) - WALL, 0.04), CREAM)
		_at(Vector3(0, WALL + 0.46, END + 0.03), Vector3(HALF * 1.12, 0.025, 0.035), CREAM)
		_at(Vector3(0, WALL + 0.02, END + 0.04), Vector3(4.6, 0.07, 0.14), CREAM)
		add_child(_done(0.6))

	## The door with its frame; it opens outwards.
	func _porch() -> void:
		_new()
		for sd: float in [-1.0, 1.0]:
			_at(Vector3(sd * 0.56, 1.05, END + 0.03), Vector3(0.1, 2.1, 0.16), CREAM)
		_at(Vector3(0, 2.13, END + 0.03), Vector3(1.22, 0.1, 0.16), CREAM)
		_at(Vector3(0, 0.015, END), Vector3(1.02, 0.05, 0.24), Color(0.4, 0.4, 0.42))
		add_child(_done(0.6))
		_new()
		var navy := Color(0.13, 0.19, 0.3)
		for k: int in 5:  # boards, and a small window in the middle three
			var x: float = 0.1 + k * 0.2
			var mid: bool = k > 0 and k < 4
			_at(Vector3(x, 0.63 if mid else 1.03, 0), Vector3(0.19, 1.2 if mid else 2.0, 0.045), _tone(navy, 0.1))
			if mid:
				_at(Vector3(x, 1.87, 0), Vector3(0.19, 0.32, 0.045), _tone(navy, 0.1))
		for y: float in [0.25, 1.08]:
			_at(Vector3(0.5, y, 0.03), Vector3(0.94, 0.12, 0.03), _tone(navy, 0.06))
		_at(Vector3(0.5, 1.47, 0.0), Vector3(0.025, 0.5, 0.04), navy)
		_at(Vector3(0.9, 1.12, 0.06), Vector3(0.04, 0.16, 0.05), Color(0.7, 0.55, 0.3))
		_door = _done(0.55)
		_door.position = Vector3(-0.5, 0.0, END)
		add_child(_door)

	func _floor() -> void:
		var s := _new()
		for sd: int in 2:
			var q: Array[int] = []
			for e: Vector2 in [Vector2(-1, NEAR), Vector2(1, NEAR), Vector2(1, END - 1.0), Vector2(-1, END - 1.0)]:
				q.append(s.vert(Vector3(e.x * HALF, -0.02, e.y), Vector3.UP, Color(0.16, 0.14, 0.13)))
			s._quad(q[0], q[1], q[2], q[3])
			break
		var z: float = 4.4
		var row: int = 0
		while z > END + 0.25:
			var deep: float = r(0.42, 0.6)
			var cut: Array[float] = [-0.7, r(-0.22, 0.24), 0.7]
			if row % 3 == 1:
				cut = [-0.7, r(-0.36, -0.2), r(0.16, 0.34), 0.7]
			for i: int in cut.size() - 1:
				var wide: float = cut[i + 1] - cut[i]
				var c: Color = Color(0.36, 0.38, 0.42).lerp(Color(0.45, 0.42, 0.39), _rng.randf())
				_box(Transform3D(Basis(Vector3.UP, r(-0.012, 0.012)) * Basis(Vector3.BACK, r(-0.006, 0.006)), Vector3((cut[i] + cut[i + 1]) * 0.5, r(-0.035, -0.024), z - deep * 0.5)), Vector3(wide - 0.026, 0.06, deep - 0.026), _tone(c, 0.12))
			z -= deep
			row += 1
		add_child(_done(0.48))

	func _boards() -> void:
		_new()
		var wood := Color(0.45, 0.33, 0.21)
		for sd: float in [-1.0, 1.0]:
			for i: int in 7:
				var z: float = NEAR - (i + 0.5) * RIB
				var from: float = maxf(z - RIB * 0.5, END + 0.5)
				var l: float = z + RIB * 0.5 - from
				for j: int in 3:
					_at(Vector3(sd * (BED.x + 0.02 + r(-0.005, 0.005)), 0.09 + j * 0.175, from + l * 0.5), Vector3(0.035, 0.165, l - 0.01), _tone(wood, 0.16))
				_at(Vector3(sd * (BED.x + 0.05), 0.555, from + l * 0.5), Vector3(0.13, 0.035, l - 0.008), _tone(wood.lightened(0.08), 0.1))
				_at(Vector3(sd * (BED.x - 0.015), 0.27, from + 0.05), Vector3(0.05, 0.54, 0.08), _tone(wood.darkened(0.1), 0.1))
			_at(Vector3(sd * (BED.x + BED.y) * 0.5, 0.27, END + 0.5), Vector3(BED.y - BED.x, 0.54, 0.04), wood)
		add_child(_done())

	func _earth() -> void:
		var s := _new()
		for sd: float in [-1.0, 1.0]:
			var nx: int = 14
			var nz: int = 84
			var first: int = s.v.size()
			for j: int in nz + 1:
				for i: int in nx + 1:
					var x: float = lerpf(BED.x + 0.05, BED.y, float(i) / nx)
					var z: float = lerpf(NEAR, END + 0.52, float(j) / nz)
					var e: float = 0.012
					var h: float = _mound(x, z)
					var n := Vector3(h - _mound(x + e, z), e, h - _mound(x, z + e)).normalized()
					var c: Color = Color(0.15, 0.1, 0.075).lerp(Color(0.27, 0.19, 0.13), clampf(0.5 + (h - SOIL) * 14.0, 0.0, 1.0))
					s.vert(Vector3(sd * x, h, z), Vector3(n.x * sd, n.y, n.z), _tone(c, 0.12))
			for j: int in nz:
				for i: int in nx:
					var p: int = first + j * (nx + 1) + i
					s._quad(p, p + 1, p + nx + 2, p + nx + 1)
		add_child(_done(0.95))

	func _mound(x: float, z: float) -> float:
		return SOIL + 0.022 * sin(x * 9.0 + 0.6) + 0.03 * _noise.get_noise_2d(x * 420.0, z * 420.0) + 0.02 * _noise.get_noise_2d(x * 130.0, z * 130.0)

	# --- What grows ---

	var _rows: Array[Vector3] = []  # where a bean climbs: x, z, its string's length
	var _bean_no: int = 0

	func _strings() -> void:
		_new()
		for sd: float in [-1.0, 1.0]:
			for q: int in 2:
				var x: float = sd * (1.5 if q == 0 else 2.12)
				var z: float = 3.0 - q * 0.21
				while z > END + 0.75:
					var here := Vector2(x + r(-0.05, 0.05), z + r(-0.05, 0.05))
					var free: bool = true
					for f: Vector4 in SUNS:
						free = free and here.distance_to(Vector2(f.x, f.y)) > 0.3
					if free:
						var top: float = roof(here.x) - 0.06
						_rows.append(Vector3(here.x, here.y, top - SOIL))
						_bar(Vector3(here.x, SOIL, here.y), Vector3(here.x, top, here.y), 0.004, 0.004, 4, Color(0.62, 0.55, 0.42))
					z -= 0.43
		var h := HOOK + Vector3(0, 0.03, 0)
		_bar(h, Vector3(h.x, roof(h.x) - 0.05, h.z), 0.005, 0.005, 5, Color(0.3, 0.3, 0.32))
		add_child(_done())

	func _green(more: Dictionary) -> ShaderMaterial:
		return VisionKit.mat(GREEN, more)

	## A leaf from `at` along `way`, folded along its rib. All of it is kept as a way off the stem.
	func _leaf(at: Vector3, way: Vector3, up: Vector3, wide: float, col: Color, born: float, opens: float, droop: float = 0.25) -> void:
		var s := _soup
		var side: Vector3 = way.cross(up).normalized()
		var ln: float = way.length()
		var u2 := Vector2(born, opens)
		var deep: Color = col.darkened(0.12)
		deep.a = 0.6
		var root: int = s.vert(at, up, deep, Vector2(0.5, 0), u2)
		var rows: Array = [[0.22, 0.86], [0.5, 1.0], [0.78, 0.6]]
		for q: Array in rows:
			var c: Vector3 = at + way * float(q[0]) - up * ln * droop * float(q[0]) * float(q[0])
			for k: int in 3:
				var sd: float = k - 1.0
				s.vert(c + side * sd * wide * float(q[1]) + up * absf(sd) * wide * 0.28, (up - side * sd * 0.35).normalized(), col, Vector2(0.5 + 0.5 * sd, q[0]), u2)
		var tip: int = s.vert(at + way - up * ln * droop, up, col.lightened(0.06), Vector2(0.5, 1), u2)
		for k: int in 2:
			s.tri(root, root + 1 + k, root + 2 + k)
			s.tri(root + 7 + k, root + 8 + k, tip)
			for j: int in 2:
				var p: int = root + 1 + j * 3 + k
				s.tri(p, p + 3, p + 4)
				s.tri(p, p + 4, p + 1)

	## The stem itself, ring by ring up to where it has climbed.
	func _stalk(rings: int, thick: float, thin: float, col: Color) -> void:
		var first: int = _soup.v.size()
		for i: int in rings + 1:
			var u: float = float(i) / rings
			for k: int in 5:
				var a: float = TAU * k / 5.0
				var o := Vector3(cos(a), 0, sin(a))
				_soup.vert(o * lerpf(thick, thin, u), o, Color(col.r, col.g, col.b, 0.75), Vector2(0.5, 0), Vector2(u, 0.12))
		for i: int in rings:
			for k: int in 5:
				var p: int = first + i * 5 + k
				var q: int = first + i * 5 + (k + 1) % 5
				_soup._quad(p, q, q + 5, p + 5)

	const LEAF: Array[Color] = [Color(0.33, 0.52, 0.2), Color(0.27, 0.47, 0.2), Color(0.4, 0.57, 0.24), Color(0.3, 0.5, 0.26)]

	func _bean(seed_v: int) -> ArrayMesh:
		var g := RandomNumberGenerator.new()
		g.seed = seed_v
		_new()
		_stalk(40, 0.008, 0.004, Color(0.36, 0.5, 0.22))
		var n: int = 25
		for i: int in n:
			var u: float = 0.03 + 0.9 * float(i) / n
			var a: float = i * 2.4 + g.randf_range(-0.4, 0.4)
			var out := Vector3(cos(a), 0, sin(a))
			var k: float = lerpf(1.0, 0.62, u) * g.randf_range(0.85, 1.15)
			var stalk_end: Vector3 = (out * 0.085 + Vector3.UP * 0.03) * k
			var col: Color = LEAF[g.randi() % LEAF.size()]
			for q: float in [-1.0, 0.0, 1.0]:  # three leaflets to a leaf
				var way: Vector3 = (out.rotated(Vector3.UP, q * 1.15) * 0.105 + Vector3.DOWN * 0.03) * k
				_leaf(stalk_end * (1.0 if q == 0.0 else 0.9), way, (Vector3.UP + out * 0.35).normalized(), 0.045 * k, col, u, 0.13)
			if i > 5 and i % 3 == 1:  # a small spray of blossom, red or white
				var red: bool = i % 6 == 1
				for b: int in 5:
					var p: Vector3 = (out.rotated(Vector3.UP, 0.9) * (0.1 + 0.012 * b) + Vector3.UP * (0.02 + 0.026 * b)) * k
					var pc: Color = Color(0.85, 0.17, 0.12) if red else Color(0.93, 0.9, 0.82)
					for w: float in [-0.7, 0.7]:
						_leaf(p, (out.rotated(Vector3.UP, 0.9 + w) * 0.026 + Vector3.UP * 0.012), Vector3.UP, 0.012, pc, minf(u + 0.12, 0.84), 0.16, 0.0)
		var m: ArrayMesh = _soup.mesh()
		_soup = null
		return m

	## Every third bean each time it is called.
	func _beans() -> void:
		if _greens.is_empty():
			_greens.append(_green({}))
		var xfs: Array[Transform3D] = []
		var custom := PackedColorArray()
		for i: int in range(_bean_no, _rows.size(), 3):
			var q: Vector3 = _rows[i]
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)), Vector3(q.x, SOIL, q.y)))
			custom.append(Color(q.z, 0.02, r(3.0, 4.5), _rng.randf()))
		_plant(_bean(30 + _bean_no), _greens[0], xfs, custom)
		_bean_no += 1

	func _plant(mesh: ArrayMesh, m: ShaderMaterial, xfs: Array[Transform3D], custom: PackedColorArray) -> MultiMeshInstance3D:
		var mi := VisionKit.many(mesh, m, xfs, custom)
		mi.custom_aabb = AABB(Vector3(-HALF, 0, END), Vector3(HALF * 2.0, FOOT + RISE, NEAR - END))
		add_child(mi)
		return mi

	## Lettuces and other low green, along the edge of the beds.
	func _lettuces() -> void:
		_new()
		_stalk(3, 0.01, 0.006, Color(0.5, 0.6, 0.35))
		for i: int in 17:
			var a: float = i * 2.4
			var out := Vector3(cos(a), 0, sin(a))
			var u: float = i / 17.0
			var rise: float = lerpf(0.25, 1.5, u)
			var col: Color = Color(0.36, 0.55, 0.22).lerp(Color(0.62, 0.72, 0.34), u)
			_leaf(out * 0.01, (out + Vector3.UP * rise).normalized() * lerpf(0.17, 0.1, u), (Vector3.UP - out * rise * 0.7).normalized(), lerpf(0.07, 0.045, u), col, u * 0.7, 0.3, 0.12)
		var mesh: ArrayMesh = _soup.mesh()
		_soup = null
		var xfs: Array[Transform3D] = []
		var custom := PackedColorArray()
		for sd: float in [-1.0, 1.0]:
			var z: float = 3.2
			while z > END + 0.8:
				z -= r(0.26, 0.34)
				if sd > 0.0 and absf(z + 0.7) < 0.75:
					continue  # the seedlings' place
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.8, 1.2)), Vector3(sd * r(0.98, 1.1), SOIL, z)))
				custom.append(Color(0.05, 0.0, 0.0, _rng.randf()))
		_plant(mesh, _greens[0], xfs, custom)

	func _sunflowers() -> void:
		_new()
		_stalk(16, 0.017, 0.011, Color(0.42, 0.52, 0.26))
		for i: int in 11:
			var u: float = 0.12 + 0.76 * i / 11.0
			var a: float = i * 2.4
			var out := Vector3(cos(a), 0, sin(a))
			var k: float = lerpf(1.0, 0.55, u)
			_leaf(out * 0.05 + Vector3.UP * 0.02, (out * 0.24 + Vector3.UP * 0.03) * k, (Vector3.UP + out * 0.2).normalized(), 0.095 * k, LEAF[i % 4], u, 0.2, 0.4)
		var mesh: ArrayMesh = _soup.mesh()
		_soup = null
		var xfs: Array[Transform3D] = []
		var custom := PackedColorArray()
		for q: Vector4 in SUNS:
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)), Vector3(q.x, SOIL, q.y)))
			custom.append(Color(q.z, 0.0, 0.0, 0.5))
		_plant(mesh, _greens[0], xfs, custom)

	## Their heads, one metre across the petals and looking along +z; tick() turns them.
	func _sun_heads() -> void:
		var s := _new()
		for q: int in 2:
			for i: int in 17:
				var a: float = TAU * (i + 0.5 * q) / 17.0
				var out := Vector3(cos(a), sin(a), 0)
				var c: Color = Color(0.95, 0.7, 0.14) if q == 0 else Color(0.9, 0.58, 0.1)
				_leaf(out * 0.4, out * r(0.52, 0.62) + Vector3(0, 0, 0.12 - q * 0.1), Vector3.BACK, 0.1, _tone(c, 0.05), 0.0, 0.01, 0.12)
		for i: int in 8:  # the seeds: a low dome, dark in the middle
			for k: int in 20:
				var a: float = TAU * k / 20.0
				var w: float = sin(PI * 0.5 * i / 7.0)
				s.vert(Vector3(cos(a) * w * 0.46, sin(a) * w * 0.46, 0.1 * (1.0 - w * w)), Vector3(cos(a) * w * 0.5, sin(a) * w * 0.5, 1.0).normalized(), Color(0.24, 0.14, 0.07).lerp(Color(0.5, 0.33, 0.12), pow(w, 3.0)))
			if i > 0:
				for k: int in 20:
					var p: int = s.v.size() - 40 + k
					var o: int = s.v.size() - 40 + (k + 1) % 20
					s._quad(p, o, o + 20, p + 20)
		for i: int in 11:  # green behind
			var a: float = TAU * i / 11.0
			var out := Vector3(cos(a), sin(a), 0)
			_leaf(Vector3(0, 0, -0.1), out * 0.62 + Vector3(0, 0, 0.06), Vector3.FORWARD, 0.13, Color(0.34, 0.47, 0.2), 0.0, 0.01, -0.05)
		var mesh: ArrayMesh = s.mesh()
		_soup = null
		var m: StandardMaterial3D = _paint.duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.3, 0.2, 0.05)
		for q: Vector4 in SUNS:
			var n := VisionKit.node(mesh, m)
			_heads.append(n)
			add_child(n)

	func _seedlings() -> void:
		_new()
		_stalk(5, 0.004, 0.003, Color(0.55, 0.66, 0.4))
		for i: int in 4:
			var a: float = i * PI + (0.0 if i < 2 else PI * 0.5)
			var out := Vector3(cos(a), 0, sin(a))
			_leaf(Vector3.ZERO, out * (0.042 if i < 2 else 0.034) + Vector3.UP * 0.012, Vector3.UP, 0.015, Color(0.45, 0.63, 0.28), 0.5 if i < 2 else 0.68, 0.3, 0.1)
		var mesh: ArrayMesh = _soup.mesh()
		_soup = null
		_sprouts = _green({"shine": 0.7})
		var xfs: Array[Transform3D] = []
		var custom := PackedColorArray()
		for i: int in 9:
			for k: int in 5:
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)), TRAY + Vector3((k - 2.0) * 0.06 + r(-0.01, 0.01), 0.085, (i - 4.0) * 0.061 + r(-0.01, 0.01))))
				custom.append(Color(r(0.075, 0.105), 0.0, 0.0, _rng.randf()))
		_late.append(_plant(mesh, _sprouts, xfs, custom))
		_new()  # and their tray
		var wood := Color(0.56, 0.43, 0.28)
		for sd: float in [-1.0, 1.0]:
			_at(TRAY + Vector3(sd * 0.17, 0.05, 0), Vector3(0.018, 0.11, 0.6), _tone(wood, 0.08))
			_at(TRAY + Vector3(0, 0.05, sd * 0.3), Vector3(0.35, 0.11, 0.018), _tone(wood, 0.08))
		_at(TRAY + Vector3(0, 0.045, 0), Vector3(0.33, 0.08, 0.59), Color(0.17, 0.115, 0.08))
		_late.append(_done())
		add_child(_late[-1])

	# --- The coat round the tray ---

	## The way round the tray, a to TAU: a long round nest.
	func _round(a: float, wide: float) -> Vector3:
		var c: float = cos(a)
		var s: float = sin(a)
		return Vector3(signf(c) * pow(absf(c), 0.72) * (0.2 + wide), 0, signf(s) * pow(absf(s), 0.72) * (0.33 + wide))

	func _coat_round() -> void:
		var s := _new()
		var rows: Array = [[0.105, 0.0], [0.115, 0.05], [0.085, 0.13], [0.045, 0.175], [0.01, 0.16], [0.0, 0.09]]  # its wall: how far out, how high
		var turns: int = 56
		var first: int = s.v.size()
		for i: int in turns:
			var a: float = TAU * i / turns
			var fold: float = 0.018 * sin(a * 7.0 + 0.5) + 0.012 * sin(a * 13.0 + 2.0)
			for j: int in rows.size():
				var k: float = 1.0 - j / 5.0
				var p: Vector3 = _round(a, float(rows[j][0]) + fold * k + 0.02 * k * sin(a * 3.0))
				p.y = float(rows[j][1]) * (1.0 + 0.16 * sin(a * 2.0 + 1.0) + 0.1 * sin(a * 5.0))
				var c: Color = WOOL.lightened(0.1).lerp(WOOL_LOW, 0.35 + 0.35 * sin(a * 7.0 + 2.2)) if j < 4 else WOOL_LOW
				s.vert(p, Vector3.UP, c)
		for i: int in turns:
			for j: int in rows.size() - 1:
				var p: int = first + i * rows.size() + j
				var q: int = first + ((i + 1) % turns) * rows.size() + j
				var o: Vector3 = _round(TAU * (i + 0.5) / turns, 0.1).normalized() * (1.0 if j < 3 else -0.4) + Vector3.UP * (0.2 + j * 0.35)
				s._face(p, q, q + 1, o)
				s._face(p, q + 1, p + 1, o)
		_smooth(first)
		# The fleece of its collar lies round the far side and both ends, tuft by tuft.
		for i: int in 58:
			var a: float = lerpf(-0.75, PI * 0.82, i / 57.0) + PI
			var p: Vector3 = _round(a, 0.045 + r(-0.015, 0.02)) + Vector3(0, 0.172 + 0.028 * sin(a * 2.0 + 1.0) + r(-0.012, 0.012), 0)
			var k: float = r(0.026, 0.04)
			var tuft: Color = _tone(FLEECE, 0.06)
			s.loft([[p + Vector3(0, -k, 0), k * 0.7, k * 0.7], [p, k * 1.15, k * 1.15], [p + Vector3(0, k * 0.8, 0), k * 0.75, k * 0.75]], Vector3.RIGHT, 7, Vector2.ZERO, Vector2.ZERO, 0.0, tuft, true)
		# One sleeve lies across the front of it, on our side.
		for sd: float in [-1.0, 1.0]:
			var arm: Array = [[Vector3(-0.25 * sd, 0.17, 0.27), 0.062, 0.03], [Vector3(-0.17 * sd, 0.165 + 0.015 * sd, 0.4), 0.066, 0.034], [Vector3(-0.02 * sd, 0.13 + 0.025 * sd, 0.45), 0.062, 0.032], [Vector3(0.13 * sd, 0.095 + 0.03 * sd, 0.46), 0.058, 0.03]]
			s.loft(arm, Vector3.UP, 9, Vector2.ZERO, Vector2.ZERO, 0.0, WOOL.lightened(0.12) if sd > 0.0 else WOOL, true)
			var cuff: Vector3 = arm[3][0]
			s.loft([[cuff + Vector3(-0.01 * sd, 0, 0), 0.066, 0.038], [cuff + Vector3(0.035 * sd, 0, 0), 0.066, 0.038]], Vector3.UP, 9, Vector2.ZERO, Vector2.ZERO, 0.0, FLEECE, true)
		for i: int in 3:  # its buttons, down the side turned to the path
			var p: Vector3 = _round(PI + 0.42 - i * 0.34, 0.125) + Vector3(0, 0.075, 0)
			_bar(p, p + Vector3(-0.016, 0.004, 0), 0.017, 0.015, 9, Color("d2a645"), true)
		_wrap = Node3D.new()
		_wrap.add_child(_done(0.95))
		_late.append(_wrap)
		add_child(_wrap)

	## Normals from the faces, for what was laid out point by point from `first` on.
	func _smooth(first: int) -> void:
		var sum: Array[Vector3] = []
		sum.resize(_soup.v.size())
		sum.fill(Vector3.ZERO)
		for i: int in range(0, _soup.idx.size(), 3):
			var a: int = _soup.idx[i]
			var b: int = _soup.idx[i + 1]
			var d: int = _soup.idx[i + 2]
			var n: Vector3 = (_soup.v[d] - _soup.v[a]).cross(_soup.v[b] - _soup.v[a])
			for q: int in [a, b, d]:
				sum[q] += n
		for i: int in range(first, _soup.v.size()):
			if sum[i].length_squared() > 0.0:
				_soup.n[i] = sum[i].normalized()

	## Pots, a can, a crate: what stands about in a glasshouse.
	func _things() -> void:
		var s := _new()
		var clay := Color(0.62, 0.33, 0.21)
		for q: Array in [[Vector3(-0.95, 0.57, 0.35), 0.09], [Vector3(-0.98, 0.57, 0.6), 0.075], [Vector3(-1.2, 0.55, 0.45), 0.1], [Vector3(0.98, 0.57, 0.42), 0.085], [Vector3(-0.42, 0.0, -6.5), 0.14], [Vector3(-0.38, 0.0, -6.15), 0.1]]:
			var p: Vector3 = q[0]
			var k: float = q[1]
			_bar(p, p + Vector3(0, k * 1.5, 0), k * 0.68, k * 0.95, 14, _tone(clay, 0.08))
			_bar(p + Vector3(0, k * 1.45, 0), p + Vector3(0, k * 1.85, 0), k * 1.08, k * 1.1, 14, _tone(clay, 0.08))
			_bar(p + Vector3(0, k * 1.7, 0), p + Vector3(0, k * 1.72, 0), k * 1.0, k * 0.98, 12, Color(0.16, 0.11, 0.08), true)
		var can := Vector3(-0.52, 0.01, -0.15)  # the watering can
		var tin := Color(0.5, 0.55, 0.57)
		_bar(can, can + Vector3(0, 0.26, 0), 0.115, 0.105, 18, tin)
		_bar(can + Vector3(0, 0.24, 0), can + Vector3(0, 0.27, 0), 0.112, 0.07, 18, tin.lightened(0.1), true)
		_bar(can + Vector3(0.05, 0.05, 0.08), can + Vector3(0.14, 0.33, 0.25), 0.02, 0.013, 9, tin)
		_bar(can + Vector3(0.14, 0.33, 0.25), can + Vector3(0.155, 0.36, 0.28), 0.018, 0.045, 11, tin, true)
		for i: int in 9:
			var a: float = lerpf(-0.5, PI * 0.95, i / 9.0)
			var b: float = lerpf(-0.5, PI * 0.95, (i + 1) / 9.0)
			_bar(can + Vector3(0, 0.23 + 0.13 * sin(a), -0.04 - 0.12 * cos(a)), can + Vector3(0, 0.23 + 0.13 * sin(b), -0.04 - 0.12 * cos(b)), 0.008, 0.008, 6, tin)
		s.v.size()
		add_child(_done(0.6))

	# --- The lantern ---

	func _light() -> void:
		_new()
		var iron := Color(0.2, 0.2, 0.22)
		_bar(Vector3(0, -0.345, 0), Vector3(0, -0.31, 0), 0.075, 0.07, 14, iron, true)
		_bar(Vector3(0, -0.13, 0), Vector3(0, -0.07, 0), 0.078, 0.028, 14, iron, true)
		_bar(Vector3(0, -0.075, 0), Vector3(0, -0.05, 0), 0.024, 0.03, 10, iron, true)
		for k: int in 4:
			var a: float = TAU * (k + 0.5) / 4.0
			var o := Vector3(cos(a), 0, sin(a)) * 0.066
			_bar(o + Vector3(0, -0.32, 0), o + Vector3(0, -0.12, 0), 0.0045, 0.0045, 5, iron)
		for sd: float in [-1.0, 1.0]:
			_bar(Vector3(0.07 * sd, -0.12, 0), Vector3(0.05 * sd, -0.02, 0), 0.004, 0.004, 5, iron)
			_bar(Vector3(0.05 * sd, -0.02, 0), Vector3(0, 0.0, 0), 0.004, 0.004, 5, iron)
		_lantern = Node3D.new()
		_lantern.add_child(_done(0.45))
		var sp := SphereMesh.new()
		sp.radius = 0.045
		sp.height = 0.14
		sp.radial_segments = 14
		sp.rings = 8
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.36)
		m.emission_energy_multiplier = 4.5
		_lantern.add_child(VisionKit.node(sp, m, Vector3(0, -0.225, 0)))
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.albedo_texture = VisionScenes.soft_dot()
		_halo.albedo_color = Color(1.0, 0.6, 0.28, 0.3)
		_halo.disable_fog = true
		_halo.render_priority = 2
		_lantern.add_child(VisionKit.card(Vector2(1.3, 1.3), _halo, Transform3D(Basis(), Vector3(0, -0.225, 0))))
		_lamp = OmniLight3D.new()
		_lamp.light_color = FLAME
		_lamp.omni_range = 8.0
		_lamp.omni_attenuation = 1.15
		_lamp.light_specular = 0.6
		_lamp.position = Vector3(0, -0.2, 0)
		_lantern.add_child(_lamp)
		add_child(_lantern)
		_bounce = OmniLight3D.new()  # what the flags and the boards give back, on the keeper's back
		_bounce.light_color = Color(1.0, 0.72, 0.5)
		_bounce.light_specular = 0.0
		_bounce.omni_range = 2.6
		_bounce.omni_attenuation = 0.8
		add_child(_bounce)
		_spill = OmniLight3D.new()  # the blue night outside the door
		_spill.light_color = Color(0.55, 0.78, 1.0)
		_spill.omni_range = 5.0
		_spill.position = Vector3(0.1, 2.3, END - 1.9)
		add_child(_spill)

	# --- The keeper: seen from behind, always ---

	func _limb(rings: Array, col: Color) -> void:
		_soup.loft(rings, Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, col, true)

	func _part(to: Array[Node3D]) -> void:
		var n: MeshInstance3D = _done(0.9, true)
		_man.add_child(n)
		to.append(n)

	func _keeper() -> void:
		_man = Node3D.new()
		add_child(_man)
		var skin := Color(0.56, 0.4, 0.3)
		var wool := Color(0.4, 0.44, 0.36)
		_new()  # the head, from where the neck begins
		_limb([[Vector3(0, -0.04, 0), 0.052, 0.055], [Vector3(0, 0.07, 0.01), 0.05, 0.055]], skin)
		_limb([[Vector3(0, 0.04, 0.03), 0.045, 0.05], [Vector3(0, 0.11, 0.02), 0.074, 0.09], [Vector3(0, 0.2, 0.005), 0.079, 0.095], [Vector3(0, 0.27, 0.0), 0.05, 0.06]], skin)
		_limb([[Vector3(0, 0.07, -0.05), 0.066, 0.045], [Vector3(0, 0.14, -0.035), 0.083, 0.075]], Color(0.3, 0.26, 0.23))
		_limb([[Vector3(0, 0.165, -0.006), 0.094, 0.11], [Vector3(0, 0.195, -0.006), 0.099, 0.115], [Vector3(0, 0.225, -0.008), 0.094, 0.11]], wool.lightened(0.08))
		_limb([[Vector3(0, 0.215, -0.008), 0.089, 0.105], [Vector3(0, 0.27, -0.012), 0.078, 0.092], [Vector3(0, 0.315, -0.02), 0.03, 0.035]], wool)
		_part(_rest)
		var cloth := Color(0.2, 0.2, 0.25)
		for i: int in 2:
			_new()
			_limb([[Vector3(0, 0.03, 0), 0.088, 0.1], [Vector3(0, -0.2, 0), 0.075, 0.085], [Vector3(0, -LEG.x, 0), 0.06, 0.066]], cloth)
			_part(_rest)
		for i: int in 2:
			_new()
			_limb([[Vector3(0, 0.02, 0), 0.06, 0.066], [Vector3(0, -0.2, -0.008), 0.056, 0.064], [Vector3(0, -0.29, 0), 0.052, 0.058]], cloth)
			_limb([[Vector3(0, -0.24, 0), 0.06, 0.066], [Vector3(0, -LEG.y, 0), 0.054, 0.062]], Color(0.13, 0.1, 0.085))
			_part(_rest)
		for i: int in 2:
			_new()
			_soup.loft([[Vector3(0, 0.0, -0.075), 0.04, 0.05, 0.05], [Vector3(0, 0.0, 0.0), 0.05, 0.055, 0.06], [Vector3(0, -0.02, 0.11), 0.05, 0.035, 0.04], [Vector3(0, -0.028, 0.19), 0.036, 0.02, 0.03]], Vector3.RIGHT, 10, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.13, 0.1, 0.085), true)
			_part(_rest)

	## Both sleeves, upper and lower, with the hand on the lower one.
	func _sleeves(col: Color, cuff: Color, wide: float, to: Array[Node3D]) -> void:
		for i: int in 2:
			_new()
			_limb([[Vector3(0, 0.03, 0), wide * 0.95, wide], [Vector3(0, -0.12, 0), wide * 0.9, wide * 0.95], [Vector3(0, -ARM.x - 0.01, 0), wide * 0.78, wide * 0.82]], col)
			_part(to)
		for i: int in 2:
			_new()
			_limb([[Vector3(0, 0.02, 0), wide * 0.78, wide * 0.82], [Vector3(0, -ARM.y + 0.03, 0), wide * 0.68, wide * 0.7]], col)
			_limb([[Vector3(0, -ARM.y + 0.045, 0), wide * 0.78, wide * 0.8], [Vector3(0, -ARM.y - 0.005, 0), wide * 0.78, wide * 0.8]], cuff)
			_limb([[Vector3(0, -ARM.y - 0.01, 0), 0.026, 0.034], [Vector3(0, -ARM.y - 0.06, 0.004), 0.026, 0.042], [Vector3(0, -ARM.y - 0.1, 0.014), 0.017, 0.028]], Color(0.56, 0.4, 0.3))
			_part(to)

	func _keeper_coat() -> void:
		_new()
		_limb([[Vector3(0, -0.46, 0), 0.23, 0.2], [Vector3(0, -0.25, 0), 0.205, 0.17], [Vector3(0, -0.02, 0), 0.178, 0.14], [Vector3(0, 0.16, 0), 0.172, 0.132]], WOOL)
		_limb([[Vector3(0, 0.13, 0), 0.172, 0.132], [Vector3(0, 0.34, 0.005), 0.202, 0.138], [Vector3(0, 0.47, 0), 0.2, 0.118], [Vector3(0, 0.55, 0), 0.1, 0.085]], WOOL.lightened(0.03))
		_limb([[Vector3(0, 0.07, 0), 0.183, 0.143], [Vector3(0, 0.115, 0), 0.181, 0.141]], WOOL_LOW)  # a belt
		for i: int in 26:  # and a collar of fleece
			var a: float = TAU * i / 26.0
			var p := Vector3(cos(a) * 0.115, 0.545 + r(-0.012, 0.012) - 0.02 * sin(a), sin(a) * 0.1)
			var k: float = r(0.03, 0.04)
			_limb([[p + Vector3(0, -k, 0), k * 0.8, k * 0.8], [p, k * 1.1, k * 1.1], [p + Vector3(0, k, 0), k * 0.75, k * 0.75]], _tone(FLEECE, 0.05))
		_part(_coat)
		_sleeves(WOOL, FLEECE, 0.066, _coat)

	func _keeper_shirt() -> void:
		var linen := Color(0.74, 0.71, 0.62)
		_new()
		_limb([[Vector3(0, -0.07, 0), 0.158, 0.118], [Vector3(0, 0.08, 0), 0.15, 0.112]], Color(0.2, 0.2, 0.25))
		_limb([[Vector3(0, 0.06, 0), 0.152, 0.115], [Vector3(0, 0.2, 0), 0.16, 0.115], [Vector3(0, 0.36, 0.005), 0.184, 0.12], [Vector3(0, 0.475, 0), 0.182, 0.1], [Vector3(0, 0.545, 0), 0.085, 0.075]], linen)
		for sd: float in [-1.0, 1.0]:  # braces, crossed on the back
			var line: Array[Vector3] = [Vector3(0.085 * sd, 0.05, -0.115), Vector3(0.0, 0.27, -0.13), Vector3(-0.085 * sd, 0.45, -0.108), Vector3(-0.1 * sd, 0.52, -0.02), Vector3(-0.09 * sd, 0.4, 0.115), Vector3(-0.075 * sd, 0.05, 0.118)]
			for i: int in line.size() - 1:
				_bar(line[i], line[i + 1], 0.011, 0.011, 6, Color(0.33, 0.17, 0.12))
		_part(_shirt)
		_sleeves(linen, linen.darkened(0.12), 0.054, _shirt)

	# --- Second by second ---

	static func night(t: float) -> int:
		return 0 if t < DARK[0] else (1 if t < DARK[1] else 2)

	## Metres the keeper has walked in this night.
	static func walked(t: float) -> float:
		match night(t):
			0:
				return 1.05 * t
			1:
				var s: float = t - DARK[0]
				var on: float = maxf(s - 3.5, 0.0)
				return 1.6 * (1.0 - pow(1.0 - clampf(s / 2.0, 0.0, 1.0), 1.5)) + 1.1 * (on - 0.3 * (1.0 - exp(-on / 0.3)))
		var s: float = maxf(t - LEAVES, 0.0)
		return 1.62 * (s - 0.45 * (1.0 - exp(-s / 0.45)))

	## Where the keeper is, and which way they look (0 = towards us).
	static func keeper_at(t: float) -> Transform3D:
		var g: float = walked(t)
		match night(t):
			0:
				return Transform3D(Basis(Vector3.UP, PI), Vector3(0.02 * sin(g * 2.6), 0, -0.55 - g))
			1:
				var s: float = t - DARK[0]
				var look: float = smoothstep(1.4, 2.2, s) * (1.0 - smoothstep(3.3, 3.9, s))
				return Transform3D(Basis(Vector3.UP, PI + 0.75 * look), Vector3(0.05, 0, -0.95 - g))
		var turn: float = smoothstep(LEAVES - 0.25, LEAVES + 0.75, t)
		return Transform3D(Basis(Vector3.UP, lerpf(1.75, PI + 0.22 * (1.0 - smoothstep(0.5, 2.0, g)), turn)), Vector3(BY_TRAY.x * (1.0 - smoothstep(0.1, 2.3, g)), 0, BY_TRAY.z - g))

	## Where the lantern's handle is.
	static func lamp_at(t: float) -> Vector3:
		if night(t) == 2:
			var u: float = smoothstep(LIFTS[0], LIFTS[1], t)
			return STAND.lerp(HOOK, u) + Vector3(-0.16, 0.1, 0) * sin(PI * u)
		var k: Transform3D = keeper_at(t)
		var g: float = walked(t)
		var bob: float = 0.018 * sin(g / STEP_M * TAU)
		if night(t) == 0:
			return k.origin + Vector3(0.36, 1.1 + bob, -0.36)
		var s: float = t - DARK[0]
		var up: float = smoothstep(1.4, 2.4, s) * (1.0 - smoothstep(3.2, 4.0, s))
		return k.origin + Vector3(-0.36, 1.1 + bob, -0.34).lerp(Vector3(-0.5, 1.72, -0.18), up)

	## Halfway between two nights nothing can be seen: 0 there, 1 a little later.
	static func seen(t: float) -> float:
		var d: float = 9.0
		for m: float in DARK:
			d = minf(d, absf(t - m))
		return smoothstep(0.05, 0.75, d)

	## How grown the beans are before and behind the lantern.
	static func growth(t: float) -> Vector2:
		match night(t):
			0: return Vector2(0.09, 0.34)
			1: return Vector2(0.38, 0.7)
		var g: float = lerpf(0.88, 1.0, smoothstep(DARK[1], 19.0, t))
		return Vector2(g, g)

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-0.36, -0.22, u), lerpf(1.58, 1.46, u), lerpf(2.75, 1.75, u)), Vector3(lerpf(0.02, 0.22, u), lerpf(1.2, 1.12, u), -5.0), 52.0)
		var n: int = night(t)
		env.tonemap_exposure = 1.25 * seen(t)
		var handle: Vector3 = lamp_at(t)
		var swing: float = 0.07 * sin(t * 3.4) * (1.0 if n < 2 else exp(-maxf(t - LIFTS[1], 0.0) * 0.8) * smoothstep(LIFTS[0], LIFTS[1], t))
		_lantern.transform = Transform3D(Basis(Vector3.BACK, swing), handle)
		_lamp.light_energy = (2.5 if n < 2 else lerpf(1.5, 2.5, smoothstep(LIFTS[0], LIFTS[1] + 0.6, t))) * (1.0 + 0.03 * sin(t * 2.3) + 0.02 * sin(t * 3.7 + 1.0))
		var core: Vector3 = _lantern.transform * Vector3(0, -0.22, 0)
		var g: Vector2 = growth(t)
		for m: ShaderMaterial in _greens:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("before", g.x)
			m.set_shader_parameter("after", g.y)
			m.set_shader_parameter("lamp_z", handle.z)
		var opens: float = 0.46 + 0.54 * smoothstep(14.5, 19.5, t)
		_sprouts.set_shader_parameter("before", opens)
		_sprouts.set_shader_parameter("after", opens)
		_sprouts.set_shader_parameter("now", t)
		_sky.set_shader_parameter("now", t + n * 200.0)
		var cold: float = [0.18 + 0.012 * t, 0.42 + 0.015 * (t - 5.0), 0.84 + 0.008 * (t - 10.0)][n]
		for m: ShaderMaterial in _panes:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("lamp", LIFT + core)
			m.set_shader_parameter("frost", cold)
			m.set_shader_parameter("drift", [0.55, 0.85, 1.35][n])
			m.set_shader_parameter("falling", [0.0, 0.7, 1.0][n])
		_tick_heads(t, core)
		_tick_keeper(t)
		var open: float = smoothstep(DOOR[0], DOOR[1], t) * (1.0 - smoothstep(DOOR[2], DOOR[3], t))
		_door.basis = Basis(Vector3.UP, 1.75 * open)
		_spill.light_energy = 2.2 * smoothstep(0.0, 0.5, open)
		var down: float = smoothstep(WRAP[0], WRAP[1], t)
		for q: Node3D in _late:
			q.visible = n == 2
		_wrap.transform = Transform3D(Basis(Vector3.BACK, 0.16 * (1.0 - down)) * Basis.from_scale(Vector3(lerpf(0.86, 1.0, down), lerpf(1.35, 1.0, down), lerpf(0.9, 1.0, down))), TRAY + Vector3(-0.1 * (1.0 - down), 0.36 * (1.0 - down), 0))

	## The sunflowers: small and shut at first; in the third night they look for the light, and find it.
	func _tick_heads(t: float, core: Vector3) -> void:
		var n: int = night(t)
		for i: int in _heads.size():
			var q: Vector4 = SUNS[i]
			var grown: float = lerpf(growth(t).x, growth(t).y, smoothstep(-0.5, 1.9, q.y - lamp_at(t).z))
			var at := Vector3(q.x, SOIL + q.z * clampf(grown * 0.98, 0.0, 1.0), q.y)
			var up := Vector3(0.1 * signf(-q.x), 1.0, 0.25).normalized()
			var to: Vector3 = (core - at).normalized()
			var turn: float = smoothstep(12.8 + i * 0.5, 17.0 + i * 0.5, t)
			var look: Vector3 = Vector3(-0.3 * signf(q.x), 0.25, -0.8).normalized().slerp(to, turn) if n == 2 else up
			var wide: float = q.w * [0.0, 0.28, 1.0][n] * (1.0 if n < 2 else 1.0)
			_heads[i].visible = n > 0
			if n > 0:
				_heads[i].transform = Transform3D(Basis.looking_at(-look, Vector3.UP if absf(look.y) < 0.97 else Vector3.BACK).scaled(Vector3.ONE * wide), at + look * 0.03)

	## The joint between two bones from a to b, bent towards `hint`.
	static func joint(a: Vector3, b: Vector3, bones: Vector2, hint: Vector3) -> Vector3:
		var d: Vector3 = b - a
		var l: float = clampf(d.length(), 0.08, (bones.x + bones.y) * 0.999)
		var way: Vector3 = d.normalized()
		var x: float = (bones.x * bones.x - bones.y * bones.y + l * l) / (2.0 * l)
		return a + way * x + (hint - way * hint.dot(way)).normalized() * sqrt(maxf(bones.x * bones.x - x * x, 0.0))

	func _along(n: Node3D, a: Vector3, b: Vector3, front: Vector3) -> void:
		var y: Vector3 = (a - b).normalized()
		var x: Vector3 = y.cross(front).normalized()
		n.transform = Transform3D(Basis(x, y, x.cross(y)), a)

	## Where the wrists are, in the picture's own metres: the keeper's left, then the right.
	func _wrists(t: float) -> Array[Vector3]:
		var k: Transform3D = keeper_at(t)
		var g: float = walked(t)
		var sway: float = 0.2 * sin(g / STEP_M * PI)
		var lamp: Vector3 = lamp_at(t) + Vector3(0, 0.06, 0)
		match night(t):
			0:
				return [k * Vector3(0.26, 0.86, 0.06 + sway), lamp]
			1:
				return [lamp, k * Vector3(-0.26, 0.86, 0.06 - sway)]
		var down: float = smoothstep(WRAP[0], WRAP[1], t)
		var tuck: float = smoothstep(WRAP[1], WRAP[1] + 0.3, t) * (1.0 - smoothstep(LIFTS[0] - 0.4, LIFTS[0] - 0.05, t))
		var c: Vector3 = TRAY + Vector3(-0.24, 0.25 + 0.36 * (1.0 - down) + 0.03 * tuck * sin(t * 9.0), 0)
		var far_: Vector3 = c + Vector3(0, 0, -0.3)
		var near_: Vector3 = c + Vector3(0, 0, 0.3)
		var takes: float = smoothstep(LIFTS[0] - 0.4, LIFTS[0], t)
		near_ = near_.lerp(lamp, takes)
		far_ = far_.lerp(k * Vector3(0.27, 0.92, 0.12), takes)
		var home: float = smoothstep(LEAVES - 0.3, LEAVES + 0.5, t)
		# Arms folded against the cold.
		return [far_.lerp(k * Vector3(-0.1, 1.2, 0.2), home), near_.lerp(k * Vector3(0.1, 1.13, 0.22), home)]

	func _tick_keeper(t: float) -> void:
		var n: int = night(t)
		var k: Transform3D = keeper_at(t)
		_man.transform = k
		_man.visible = k.origin.z > END - 2.6
		_bounce.position = k * Vector3(-0.25, 0.75, -1.0)
		_bounce.light_energy = 0.75 if n < 2 else 0.75 * smoothstep(1.0, 4.0, walked(t)) * 0.4
		var g: float = walked(t)
		var walk: float = clampf((walked(minf(t + 0.04, DARK[n] - 0.001 if n < 2 else 99.0)) - walked(maxf(t - 0.04, DARK[n - 1] if n > 0 else 0.0))) / 0.08 / 0.9, 0.0, 1.0)
		var lean: float = 0.05 + 0.03 * walk
		if n == 2:
			var home: float = smoothstep(LEAVES - 0.4, LEAVES + 0.4, t)
			var takes: float = smoothstep(LIFTS[0] - 0.5, LIFTS[0] - 0.05, t) * (1.0 - smoothstep(LIFTS[0] + 0.2, LIFTS[1], t))
			var down: float = smoothstep(WRAP[0], WRAP[1], t) * (1.0 - smoothstep(LIFTS[0] + 0.1, LIFTS[1], t))
			lean = lerpf(0.2 + 0.42 * down + 0.08 * takes, 0.13, home)
		var hip := Vector3(0, HIP - 0.038 * walk - 0.012 * walk * cos(g / STEP_M * TAU), 0)
		var body := Transform3D(Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, 0.09 * walk * sin(g / STEP_M * PI)), hip)
		var wrists: Array[Vector3] = _wrists(t)
		var inv: Transform3D = k.affine_inverse()
		for dress: Array[Node3D] in [_coat, _shirt]:
			var on: bool = (dress == _coat) == (n < 2)
			for q: Node3D in dress:
				q.visible = on
			if on:
				dress[0].transform = body
				for i: int in 2:
					var sd: float = 1.0 if i == 0 else -1.0
					var sh: Vector3 = body * Vector3(0.195 * sd, 0.46, 0)
					var to: Vector3 = inv * wrists[i]
					var el: Vector3 = joint(sh, to, ARM, Vector3(0.45 * sd, -1.0, -0.5))
					_along(dress[1 + i], sh, el, Vector3.BACK)
					_along(dress[3 + i], el, el + (to - el).normalized() * ARM.y, Vector3.BACK)
		var nod: float = [0.06, -0.2 * smoothstep(6.4, 7.2, t) * (1.0 - smoothstep(8.3, 8.9, t)), 0.0][n]
		if n == 2:
			nod = lerpf(0.42 - 0.55 * smoothstep(LIFTS[0] + 0.1, LIFTS[1], t), 0.2, smoothstep(LEAVES - 0.2, LEAVES + 0.6, t))
		_rest[0].transform = Transform3D(Basis(Vector3.RIGHT, lean * 0.4 + nod), body * Vector3(0, 0.55, 0))
		for i: int in 2:
			var sd: float = 1.0 if i == 0 else -1.0
			var f: float = fposmod(g / (STEP_M * 2.0) + 0.5 * i, 1.0)
			var stride: float = STEP_M * 2.0
			var along: float = stride * (0.28 - f) if f < 0.56 else stride * lerpf(-0.28, 0.28, smoothstep(0.0, 1.0, (f - 0.56) / 0.44))
			var lift: float = 0.05 * smoothstep(0.42, 0.56, f) if f < 0.56 else 0.05 + 0.05 * sin(PI * (f - 0.56) / 0.44) - 0.05 * smoothstep(0.5, 1.0, (f - 0.56) / 0.44)
			var ankle := Vector3(0.095 * sd, 0.075 + lift * walk, along * walk + 0.03 * sd * (1.0 - walk))
			var top: Vector3 = hip + Vector3(0.09 * sd, 0, 0)
			var knee: Vector3 = joint(top, ankle, LEG, Vector3(0, 0, 1))
			_along(_rest[1 + i], top, knee, Vector3.BACK)
			_along(_rest[3 + i], knee, ankle, Vector3.BACK)
			_rest[5 + i].transform = Transform3D(Basis(Vector3.RIGHT, (0.9 * smoothstep(0.42, 0.6, f) * (1.0 - smoothstep(0.6, 0.85, f)) - 0.2 * smoothstep(0.85, 1.0, f)) * walk), ankle)
