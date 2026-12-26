extends RefCounted
## Rime, long before anyone built a boat: "The slow crossing". A still morning at what will be Ferry
## Cut, the warm lake steaming in the low sun. Something large and patient comes gliding in to a flat
## stone, grass and a crooked little tree growing on its back, and lays its chin on the edge. One after
## another small round animals hop over its brow and find their places in the grass. The smallest gets as
## far as the edge, and turns back. So the big one lays its head down lower, and waits; and only when the
## last one sits between its ears does it glide off again, into the light. Far out, another is crossing.

const LIFE := "res://art/shaders/visions/rime_crossing_life.gdshader"
const WATER := "res://art/shaders/visions/rime_crossing_water.gdshader"
const BEDS: Array = [["rime_crossing_air", -15.0, true], ["rime_crossing_lap", -6.0, true], ["rime_crossing_life", -4.0, false]]

const HERE := 6.2          # it lies still at the stone
const FIRST := 6.5         # the first small one sets off
const GAP := 0.72          # and the others behind it
const HOP := 0.46          # seconds from one place to the next
const DARE := 11.3         # the smallest comes up to the edge ...
const DOUBT := 12.2        # ... and goes back
const LOW := [12.7, 13.8]  # the big one lays its head down lower
const UP := 14.1           # the smallest hops
const GO := 15.7           # all aboard


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([LIFE, WATER, VisionKit.SKY, VisionKit.GROUND, VisionKit.FROND, VisionKit.SHAFT, VisionKit.PUFF,
		AssetLib.TEX_DIR % ["snow_02", "snow_02", "diff"], AssetLib.TEX_DIR % ["snow_02", "snow_02", "nor_gl"]])


# --- Sound -----------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"rime_crossing_air": return StorySfx.wav(FaunaSounds.loopify(_air(rng), 1.5), true)
		"rime_crossing_lap": return StorySfx.wav(FaunaSounds.loopify(_lap(rng), 1.0), true)
		"rime_crossing_life": return StorySfx.wav(_life(rng))
	return null


## A wide, still morning: hardly any wind, and the hush of the hot springs on the far shore.
static func _air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.5)
	var a: float = 0.0
	var c: float = 0.0
	var lo: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var w: float = rng.randf_range(-1.0, 1.0)
		a += (w - a) * 0.05
		c += (a - c) * 0.05
		lo += (c - lo) * 0.01
		b[i] = (c - lo) * 1.7 * (0.75 + 0.25 * sin(TAU * t / 5.0)) + (w - a) * 0.004 * (0.5 + 0.5 * sin(TAU * t / 10.0 + 1.0))
	return b


static func _lap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(12.0)
	var t: float = 0.2
	while t < 10.6:
		_wash(b, rng, t, rng.randf_range(0.8, 1.5), rng.randf_range(0.08, 0.16))
		for k: int in rng.randi_range(1, 3):
			_drop(b, t + rng.randf_range(0.2, 1.1), rng.randf_range(300.0, 640.0), rng.randf_range(0.015, 0.04))
		t += rng.randf_range(0.9, 1.8)
	return b


## What the picture does: the water it pushes along, its breath and its two low words, and small feet.
static func _life(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for k: int in 6:
		_wash(b, rng, 0.1 + k * 0.95, 1.7, 0.34 * (1.0 - k * 0.13))
	for t: float in [1.6, 5.9, 9.4, 13.2, 17.6]:
		_wash(b, rng, t, 1.5, 0.22)  # it breathes out
	StorySfx._v_call(b, 4.7, 1.5, [62.0, 74.0, 66.0], 0.2, 0.3, 0.6)
	StorySfx._v_call(b, 12.9, 1.7, [58.0, 66.0, 70.0, 60.0], 0.2, 0.25, 0.6)  # do not worry, it says
	for i: int in 6:
		var n: int = 9 - i
		for k: int in n:
			_pat(b, rng, FIRST + i * GAP + (k + 0.86) * HOP, 0.2 if k < 2 else 0.12)
	for t: float in [DARE + 0.4, DARE + 0.86, DOUBT + 0.4, UP - 0.1, UP + 0.4, UP + 0.86]:
		_pat(b, rng, t, 0.13)
	for q: Array in [[FIRST - 0.5, 1180.0, 0.05], [DOUBT - 0.35, 1520.0, 0.07], [DOUBT - 0.12, 1380.0, 0.06], [UP + 1.35, 1620.0, 0.06]]:
		_peep(b, q[0], q[1], q[2])
	for k: int in 5:
		_wash(b, rng, GO + 0.1 + k * 0.85, 1.6, 0.13 + 0.05 * k)
	return b


static func _wash(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, dur: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lp: float = 0.0
	var lo: float = 0.0
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.13, 0.045, u)
		lo += (lp - lo) * 0.03
		b[at + i] += (lp - lo) * sin(PI * pow(u, 0.7)) * amp


static func _drop(b: PackedFloat32Array, at_s: float, hz: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var ph: float = 0.0
	for i: int in mini(int(0.16 * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		ph += TAU * hz * (1.0 + 4.0 * s) / StorySfx.RATE
		b[at + i] += sin(ph) * exp(-s * 26.0) * minf(s * 250.0, 1.0) * amp


## Small feet on stone, then on a wide warm back.
static func _pat(b: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, amp: float) -> void:
	for foot: int in 2:
		var at: int = int((at_s + foot * 0.035) * StorySfx.RATE)
		var lp: float = 0.0
		var ph: float = 0.0
		for i: int in mini(int(0.09 * StorySfx.RATE), b.size() - at):
			var s: float = float(i) / StorySfx.RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.18
			ph += TAU * (118.0 - 380.0 * s) / StorySfx.RATE
			b[at + i] += (lp * 0.7 + sin(ph) * 0.8) * exp(-s * 48.0) * minf(s * 500.0, 1.0) * amp


static func _peep(b: PackedFloat32Array, at_s: float, hz: float, amp: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	var ph: float = 0.0
	var n: int = int(0.13 * StorySfx.RATE)
	for i: int in mini(n, b.size() - at):
		var u: float = float(i) / n
		ph += TAU * hz * (0.92 + 0.16 * sin(PI * u)) / StorySfx.RATE
		b[at + i] += (sin(ph) + 0.2 * sin(ph * 2.0)) * pow(sin(PI * u), 2.0) * amp


# --- The set ---------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const SUN_AT := Vector3(-0.33, 0.118, -1.0)
	const HAZE := Color(0.97, 0.78, 0.64)
	const BIG := 0.8                                  # metres to one metre of the shape below
	const STONE_A := Vector2(-9.6, -3.4)              # the flat stone runs from the bank ...
	const STONE_B := Vector2(-2.9, -6.55)             # ... to here
	const STONE_H := 0.32
	const DOCK := Vector2(3.0, -10.3)                 # its middle, when it lies at the stone
	const AHEAD := Vector2(-0.951, 0.309)             # and where it looks
	const COMES := 8.5                                # metres it has still to come when we look in
	const NECK := Vector3(0, 0.5, 3.6)
	const NECK_Z := Vector2(2.6, 6.0)
	## The big one from tail to nose: middle, half width, height above and below the middle.
	const BODY: Array = [
		[Vector3(0, 0.1, -6.0), 0.35, 0.3, 0.35], [Vector3(0, 0.36, -5.3), 1.15, 0.62, 0.8], [Vector3(0, 0.62, -3.7), 1.9, 1.02, 1.4], [Vector3(0, 0.74, -1.5), 2.2, 1.22, 1.7],
		[Vector3(0, 0.7, 0.8), 2.1, 1.14, 1.7], [Vector3(0, 0.58, 2.6), 1.62, 0.92, 1.4], [Vector3(0, 0.52, 4.1), 1.16, 0.76, 1.0], [Vector3(0, 0.54, 5.4), 1.0, 0.72, 0.85],
		[Vector3(0, 0.6, 6.4), 1.06, 0.82, 0.86], [Vector3(0, 0.54, 7.3), 1.02, 0.72, 0.84], [Vector3(0, 0.5, 8.1), 1.0, 0.64, 0.8], [Vector3(0, 0.48, 8.7), 0.88, 0.54, 0.68], [Vector3(0, 0.48, 8.98), 0.5, 0.32, 0.42]]
	## Where each small one waits on the stone (metres back from its tip, metres aside), and where it will sit (x, z on the back).
	const WAITS: Array[Vector2] = [Vector2(0.75, 0.1), Vector2(1.45, -0.3), Vector2(1.75, 0.38), Vector2(2.5, -0.12), Vector2(3.1, 0.36), Vector2(3.6, -0.3), Vector2(4.5, 0.1)]
	const SEATS: Array[Vector2] = [Vector2(0.55, -3.3), Vector2(-0.45, -1.7), Vector2(0.75, -1.2), Vector2(-0.35, 0.2), Vector2(0.6, 1.0), Vector2(-0.1, 2.5), Vector2(0.0, 6.35)]
	const TINTS: Array[Color] = [Color(1.0, 0.97, 0.93), Color(0.88, 0.82, 0.76), Color(0.97, 0.93, 0.86), Color(0.8, 0.76, 0.73), Color(1.0, 0.95, 0.88), Color(0.9, 0.86, 0.82), Color(0.78, 0.66, 0.56)]

	var _noise := FastNoiseLite.new()
	var _soup: VisionKit.Soup
	var _mid: Array[Vector3] = []          # the line through the big one, and its measures there
	var _wide: Array[Vector3] = []
	var _up: ShaderMaterial                # the big one, and the same on its head
	var _low: ShaderMaterial
	var _still_up: ShaderMaterial          # everything that stays where it is
	var _still_low: ShaderMaterial
	var _big: Array[Node3D] = []
	var _head: Node3D
	var _eyes: Array[MeshInstance3D] = []
	var _far_one: Array[Node3D] = []
	var _small: MultiMesh
	var _lake: ShaderMaterial
	var _clouds: Array[ShaderMaterial] = []
	var _rings: Array[Vector4] = []

	func _init() -> void:
		super()
		_rng.seed = 1301
		_noise.seed = 4
		_noise.frequency = 0.01
		ambient(Color(0.66, 0.72, 0.8), 0.95)
		fog(HAZE, 0.005, 0.25)
		env.background_color = HAZE
		light_from(Vector3(-0.42, 0.34, -1.0), Color(1.0, 0.8, 0.58), 2.6)
		sun.light_specular = 0.4
		sun.directional_shadow_max_distance = 50.0
		var sky := DirectionalLight3D.new()  # the pale sky behind us lights the sides we see
		sky.look_at_from_position(Vector3(0.6, 1.0, 1.5), Vector3.ZERO)
		sky.light_color = Color(0.76, 0.84, 1.0)
		sky.light_energy = 0.55
		sky.light_specular = 0.0
		add_child(sky)
		env.tonemap_exposure = 1.1
		env.adjustment_contrast = 1.16
		env.adjustment_saturation = 1.2

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _giant, _measure, _coats, _bank, _stone, _far_land, _hide]
		for i: int in 8:
			out.append(_fur)
		out.append_array([_face, _garden, _garden, _tree, _done, _far_trees, _watch, _small_ones, _other, _water, _reeds, _steam, _springs])
		return out

	# --- Its shape ---

	## The turns of the neck at second t: to its left, and down.
	func neck_at(t: float) -> Vector2:
		var come: float = smoothstep(HERE - 2.6, HERE, t)
		var leave: float = smoothstep(GO - 0.3, GO + 2.2, t)
		var low: float = smoothstep(float(LOW[0]), float(LOW[1]), t) * (1.0 - smoothstep(UP + 0.9, UP + 2.2, t))
		var turn: float = lerpf(0.1, 0.42, come) * (1.0 - leave) - 0.22 * leave * (1.0 - smoothstep(GO + 2.0, GO + 4.0, t))
		var bow: float = lerpf(lerpf(-0.135, -0.085, come), -0.15, leave) + 0.085 * low + 0.008 * sin(t * 1.15)
		return Vector2(turn, bow)

	## A place on its body, in its own metres, with the neck as it is now.
	func bend(p: Vector3, neck: Vector2) -> Vector3:
		var k: float = smoothstep(NECK_Z.x, NECK_Z.y, p.z)
		return NECK + Basis(Vector3.UP, neck.x * k) * (Basis(Vector3.RIGHT, neck.y * k) * (p - NECK)) if k > 0.0 else p

	## How high its back is there.
	func _back(x: float, z: float) -> float:
		var i: int = 0
		while i < _mid.size() - 2 and _mid[i + 1].z < z:
			i += 1
		var u: float = clampf((z - _mid[i].z) / maxf(_mid[i + 1].z - _mid[i].z, 0.001), 0.0, 1.0)
		var w: Vector3 = _wide[i].lerp(_wide[i + 1], u)
		return lerpf(_mid[i].y, _mid[i + 1].y, u) + w.y * sqrt(maxf(1.0 - pow(x / w.x, 2.0), 0.0))

	## Metres it has gone since it set off, quicker and quicker, then even.
	func _gone(t: float) -> float:
		var s: float = maxf(t - GO, 0.0)
		return 1.55 * (s - 1.3 * (1.0 - exp(-s / 1.3)))

	## Where it is at second t: it comes in straight, and leaves in a wide bow away from the shore.
	func swim(t: float) -> Transform3D:
		var at: Vector2 = DOCK - AHEAD * COMES * pow(1.0 - clampf(t / HERE, 0.0, 1.0), 1.9)
		var dir: Vector2 = AHEAD
		var s: float = _gone(t)
		if s > 0.0:
			var a: float = s / 6.6
			var right := Vector2(-AHEAD.y, AHEAD.x)
			at = DOCK + (AHEAD * sin(a) + right * (1.0 - cos(a))) * 6.6
			dir = AHEAD * cos(a) + right * sin(a)
		var rest: float = 0.6 + 0.4 * smoothstep(0.0, 1.0, absf(t - (HERE + GO) * 0.5) / 5.0)
		var y: float = (0.045 * sin(t * 1.15) - 0.03 * smoothstep(FIRST, FIRST + 4.0, t)) * rest
		return Transform3D((Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis(Vector3.BACK, 0.014 * sin(t * 0.8) * rest)).scaled(Vector3.ONE * BIG), Vector3(at.x, y, at.y))

	func _measure() -> void:
		_soup = VisionKit.Soup.new()
		_mid = _soup._through(BODY)
		for i: int in _mid.size():
			var m: Array = _soup._ring(BODY, float(i) / (_mid.size() - 1))
			_wide.append(Vector3(m[0], m[1], m[2]))

	func _paint(side: float, more: Dictionary = {}) -> ShaderMaterial:
		var m := VisionKit.mat(LIFE, {"side": side, "water_y": LIFT.y})
		for k: String in more:
			m.set_shader_parameter(k, more[k])
		return m

	func _coats() -> void:
		var own := {"neck": NECK, "neck_z": NECK_Z, "wet": 0.42, "grain": 7.0}
		_up = _paint(1.0, own)
		_low = _paint(-1.0, own)
		_still_up = _paint(1.0, {"grain": 2.4, "rim": 0.0})
		_still_low = _paint(-1.0, {"grain": 2.4, "rim": 0.0})

	## A part, and the same part on its head below the water.
	func _twice(mesh: Mesh, up: Material, low: Material, shadow: bool, parent: Array[Node3D] = []) -> void:
		var a := VisionKit.node(mesh, up, Vector3.ZERO, shadow)
		var b := VisionKit.node(mesh, low)
		if parent.is_empty():
			b.scale = Vector3(1, -1, 1)
			add_child(a)
			add_child(b)
		else:
			parent[0].add_child(a)
			parent[1].add_child(b)

	## Colour of the coat: brown and grey, paler at the face, green where moss has settled.
	func _coat(p: Vector3, nrm: Vector3) -> Color:
		var n: float = 0.5 + 0.5 * _noise.get_noise_3d(p.x * 55.0, p.y * 55.0, p.z * 55.0)
		var c: Color = Color(0.5, 0.4, 0.32).lerp(Color(0.66, 0.56, 0.46), n)
		c = c.lerp(Color(0.72, 0.62, 0.52), smoothstep(5.6, 7.6, p.z) * 0.7)
		c = c.lerp(Color(0.25, 0.21, 0.21), smoothstep(8.72, 8.95, p.z) * smoothstep(0.2, 0.5, p.y))
		var green: float = smoothstep(0.35, 0.8, nrm.y + (n - 0.5) * 0.9) * smoothstep(4.6, 2.6, p.z)
		return c.lerp(Color(0.4, 0.47, 0.22).lerp(Color(0.55, 0.56, 0.28), n), green)

	func _hide() -> void:
		_soup.loft(BODY, Vector3.RIGHT, 26, Vector2.ZERO, Vector2.ZERO, 0.0, Color.WHITE, true)
		for i: int in _soup.v.size():
			var c: Color = _coat(_soup.v[i], _soup.n[i])
			c.a = 0.45
			_soup.c[i] = c

	## One lock: a leaf-shaped blade from `p` along `way`, dark at the root.
	func _lock(p: Vector3, way: Vector3, nrm: Vector3, wide: float, c: Color, wind: float, tip: float = 1.0) -> void:
		var side: Vector3 = way.cross(nrm).normalized() * wide
		var dark := Color(c.r, c.g, c.b, 0.35)
		var mid := Color(c.r, c.g, c.b, 0.8)
		var a: int = _soup.vert(p - side * 0.6, nrm, dark)
		_soup.vert(p + side * 0.6, nrm, dark)
		_soup.vert(p + way * 0.55 - side + nrm * wide * 0.7, nrm, mid, Vector2(wind * 0.35, 0))
		_soup.vert(p + way * 0.55 + side + nrm * wide * 0.7, nrm, mid, Vector2(wind * 0.35, 0))
		_soup.vert(p + way, nrm, Color(c.r, c.g, c.b, tip), Vector2(wind, 0))
		for q: Vector3i in [Vector3i(0, 1, 2), Vector3i(1, 3, 2), Vector3i(2, 3, 4)]:
			_soup.tri(a + q.x, a + q.y, a + q.z)

	## A place on the skin: how far along (0 tail .. 1 nose), and round it. [place, outwards]
	func _skin(u: float, a: float) -> Array[Vector3]:
		var x: float = clampf(u, 0.0, 0.9999) * (_mid.size() - 1)
		var i: int = int(x)
		var m: Vector3 = _mid[i].lerp(_mid[i + 1], x - i)
		var w: Vector3 = _wide[i].lerp(_wide[i + 1], x - i)
		var h: float = w.y if sin(a) > 0.0 else w.z
		return [m + Vector3(cos(a) * w.x, sin(a) * h, 0), Vector3(cos(a) * h, sin(a) * w.x, 0).normalized()]

	## Its long coat, lock by lock (called several times, some hundred each).
	func _fur() -> void:
		for i: int in 620:
			var u: float = r(0.03, 0.985)
			var a: float = r(-0.55, PI + 0.55)
			var q: Array[Vector3] = _skin(u, a)
			var n: Vector3 = q[1]
			var face: float = smoothstep(0.66, 0.8, u)
			var way: Vector3 = (Vector3(0, -1.0 + 0.5 * face, -0.75 - 0.6 * face) + Vector3(r(-0.25, 0.25), 0, r(-0.25, 0.25))).slide(n).normalized()
			var ln: float = r(0.3, 0.62) * lerpf(1.0, 0.4, face) * (1.0 + 0.35 * (1.0 - absf(sin(a))))
			var c: Color = _coat(q[0], n) * r(0.88, 1.14)
			_lock(q[0], (way + n * 0.22).normalized() * ln, n, r(0.035, 0.07) * lerpf(1.0, 0.7, face), c, 0.012)

	func _ball(p: Vector3, size: Vector3, c: Color, segs: int = 9) -> void:
		_soup.loft([[p - Vector3(0, 0, size.z), size.x * 0.25, size.y * 0.25], [p - Vector3(0, 0, size.z * 0.66), size.x * 0.75, size.y * 0.75], [p, size.x, size.y],
			[p + Vector3(0, 0, size.z * 0.66), size.x * 0.75, size.y * 0.75], [p + Vector3(0, 0, size.z), size.x * 0.25, size.y * 0.25]], Vector3.RIGHT, segs, Vector2.ZERO, Vector2.ZERO, 0.0, c, true)

	## Ears, nose and whiskers.
	func _face() -> void:
		for sd: float in [-1.0, 1.0]:
			_soup.loft([[Vector3(0.64 * sd, 1.12, 6.0), 0.17, 0.1], [Vector3(0.78 * sd, 1.32, 5.97), 0.24, 0.11], [Vector3(0.88 * sd, 1.49, 5.94), 0.21, 0.09], [Vector3(0.94 * sd, 1.59, 5.92), 0.1, 0.05]],
				Vector3(0.45 * sd, -0.2, 1.0).normalized(), 10, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.52, 0.42, 0.35), true)
			_ball(Vector3(0.27 * sd, 0.66, 8.96), Vector3(0.11, 0.075, 0.12), Color(0.1, 0.07, 0.07))
			for k: int in 5:
				var from := Vector3(0.7 * sd, 0.36 - 0.06 * k, 8.45 - 0.08 * k)
				_lock(from, Vector3(0.75 * sd, 0.05 - 0.11 * k, 0.12 - 0.12 * k), Vector3.UP, 0.012, Color(0.95, 0.9, 0.84), 0.02)
		for i: int in 40:  # a tuft between the ears
			var q := Vector3(r(-0.4, 0.4), 0, r(5.5, 6.2))
			q.y = _back(q.x, q.z)
			_lock(q, Vector3(r(-0.12, 0.12), r(0.1, 0.2), -0.2), Vector3.UP, 0.05, Color(0.62, 0.52, 0.42) * r(0.9, 1.1), 0.02)

	## Grass and small white flowers along its back.
	func _garden() -> void:
		for i: int in 420:
			var z: float = r(-4.7, 2.7)
			var x: float = r(-1.0, 1.0) * 1.15 * smoothstep(-5.6, -3.0, z)
			var p := Vector3(x, _back(x, z) - 0.02, z)
			var h: float = r(0.16, 0.42) * (0.7 + 0.5 * absf(_noise.get_noise_2d(x * 120.0, z * 120.0)))
			var way := Vector3(r(-0.13, 0.13), h, r(-0.16, 0.06))
			var c: Color = Color(0.46, 0.56, 0.24).lerp(Color(0.72, 0.68, 0.36), _rng.randf())
			_lock(p, way, Vector3(way.z, 0.35, 1.0).normalized(), r(0.012, 0.022), c, 0.05)
			if i % 14 == 0:
				_ball(p + way, Vector3(0.035, 0.028, 0.035), Color(0.97, 0.95, 0.9), 5)

	## The little tree near its tail, bent by all the winds it has crossed through.
	func _tree() -> void:
		var foot := Vector3(-0.25, _back(-0.25, -3.9) - 0.1, -3.9)
		var bark := Color(0.4, 0.3, 0.24)
		_soup.loft([[foot, 0.14, 0.14], [foot + Vector3(0.05, 0.4, -0.02), 0.09, 0.09], [foot + Vector3(-0.12, 0.8, -0.22), 0.075, 0.075], [foot + Vector3(-0.05, 1.2, -0.55), 0.055, 0.055], [foot + Vector3(0.06, 1.5, -0.95), 0.02, 0.02]],
			Vector3.RIGHT, 7, Vector2.ZERO, Vector2.ZERO, 0.0, bark, true)
		for q: Array in [[Vector3(-0.12, 0.8, -0.22), Vector3(-0.35, 0.95, 0.3)], [Vector3(-0.08, 1.05, -0.42), Vector3(0.5, 1.2, -0.35)]]:
			_soup.loft([[foot + (q[0] as Vector3), 0.045, 0.045], [foot + (q[1] as Vector3), 0.02, 0.02]], Vector3.UP, 5, Vector2.ZERO, Vector2.ZERO, 0.0, bark, true)
		for q: Array in [[Vector3(0.05, 1.55, -1.0), 0.5], [Vector3(-0.1, 1.36, -0.5), 0.62], [Vector3(-0.38, 1.0, 0.32), 0.42], [Vector3(0.5, 1.26, -0.36), 0.44]]:
			var at: Vector3 = foot + (q[0] as Vector3)
			var w: float = q[1]
			for k: int in 130:
				var d := Vector3(r(-1, 1), r(0.0, 1.0), r(-1, 1)).normalized()
				var p: Vector3 = at + d * Vector3(w, w * 0.4, w) * r(0.35, 1.0)
				_lock(p, (d + Vector3(0, 0.5, 0)).normalized() * r(0.12, 0.2), d, 0.03, Color(0.2, 0.34, 0.2).lerp(Color(0.42, 0.52, 0.26), clampf(d.y * 0.8 + r(-0.2, 0.3), 0.0, 1.0)), 0.02)

	func _pair() -> Array[Node3D]:
		var up := Node3D.new()
		var low := Node3D.new()
		low.scale = Vector3(1, -1, 1)
		var inner := Node3D.new()
		low.add_child(inner)
		add_child(up)
		add_child(low)
		return [up, inner]

	func _done() -> void:
		var mesh: ArrayMesh = _soup.mesh()
		_soup = null
		_big = _pair()
		_twice(mesh, _up, _low, true, _big)
		_far_one = _pair()
		_twice(mesh, _paint(1.0, {"neck": NECK, "neck_z": NECK_Z, "bow": -0.14, "wet": 0.4, "grain": 3.0}), _paint(-1.0, {"neck": NECK, "neck_z": NECK_Z, "bow": -0.14, "grain": 3.0}), false, _far_one)
		for n: Node3D in _big + _far_one:
			(n.get_child(0) as MeshInstance3D).custom_aabb = AABB(Vector3(-6, -3, -8), Vector3(12, 8, 19))

	## Its eyes, small and dark and slow to close.
	func _watch() -> void:
		_head = Node3D.new()
		_big[0].add_child(_head)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.045, 0.03, 0.03)
		dark.roughness = 0.16
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color(1.0, 0.93, 0.85)
		var ball := SphereMesh.new()
		ball.radius = 0.125
		ball.height = 0.25
		ball.radial_segments = 14
		ball.rings = 8
		for sd: float in [-1.0, 1.0]:
			var e := VisionKit.node(ball, dark, Vector3(0.87 * sd, 0.93, 7.02))
			_head.add_child(e)
			_eyes.append(e)
			var glint := VisionKit.node(ball, light, Vector3(0.07 * sd, 0.05, 0.075))
			glint.scale = Vector3.ONE * 0.24
			e.add_child(glint)

	# --- The small ones ---

	## Round and woolly, small round ears, big feet: half a metre from toes to ear tips, looking along +Z.
	func _hopper() -> ArrayMesh:
		_soup = VisionKit.Soup.new()
		var wool := Color(0.93, 0.89, 0.84)
		_soup.loft([[Vector3(0, 0.18, -0.25), 0.05, 0.05], [Vector3(0, 0.2, -0.19), 0.14, 0.14, 0.14], [Vector3(0, 0.22, -0.06), 0.19, 0.19, 0.19], [Vector3(0, 0.23, 0.07), 0.165, 0.17, 0.19], [Vector3(0, 0.25, 0.16), 0.09, 0.09, 0.12]],
			Vector3.RIGHT, 14, Vector2.ZERO, Vector2.ZERO, 0.0, wool, true)
		_soup.loft([[Vector3(0, 0.36, 0.0), 0.06, 0.06], [Vector3(0, 0.375, 0.07), 0.115, 0.11, 0.11], [Vector3(0, 0.37, 0.15), 0.11, 0.105, 0.105], [Vector3(0, 0.35, 0.22), 0.065, 0.06, 0.06], [Vector3(0, 0.345, 0.255), 0.02, 0.02]],
			Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, wool, true)
		_ball(Vector3(0, 0.22, -0.28), Vector3(0.065, 0.065, 0.06), Color(1.0, 0.98, 0.95), 7)
		for i: int in _soup.v.size():  # a darker saddle, a pale front
			var up: float = _soup.n[i].y
			var c: Color = _soup.c[i].lerp(Color(0.6, 0.52, 0.45), smoothstep(0.1, 0.9, up) * 0.75)
			_soup.c[i] = Color(c.r, c.g, c.b, lerpf(0.6, 1.0, smoothstep(-0.7, 0.2, up)))
		for i: int in 260:  # wool
			var d := Vector3(r(-1, 1), r(-0.5, 1), r(-1, 1)).normalized()
			var p: Vector3 = Vector3(0, 0.22, -0.05) + d * Vector3(0.175, 0.175, 0.2)
			var c: Color = wool.lerp(Color(0.6, 0.52, 0.45), smoothstep(0.1, 0.9, d.y) * 0.75) * r(0.94, 1.06)
			_lock(p, (Vector3(0, -0.5, -0.8).slide(d).normalized() + d * 0.5).normalized() * r(0.05, 0.085), d, 0.014, c, 0.0)
		for sd: float in [-1.0, 1.0]:
			_soup.loft([[Vector3(0.055 * sd, 0.445, 0.06), 0.035, 0.02], [Vector3(0.085 * sd, 0.49, 0.045), 0.058, 0.02], [Vector3(0.105 * sd, 0.53, 0.03), 0.042, 0.015], [Vector3(0.113 * sd, 0.545, 0.025), 0.02, 0.01]], Vector3(1, -0.3 * sd, 0.3).normalized(), 7, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.66, 0.56, 0.5), true)
			_soup.loft([[Vector3(0.1 * sd, 0.035, -0.12), 0.04, 0.035], [Vector3(0.105 * sd, 0.035, 0.03), 0.045, 0.036], [Vector3(0.105 * sd, 0.025, 0.14), 0.028, 0.024]], Vector3.RIGHT, 7, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.78, 0.7, 0.63), true)
			_ball(Vector3(0.093 * sd, 0.39, 0.165), Vector3(0.018, 0.024, 0.022), Color(0.03, 0.02, 0.02), 6)
		_ball(Vector3(0, 0.352, 0.262), Vector3(0.017, 0.013, 0.012), Color(0.3, 0.17, 0.16), 5)
		var m: ArrayMesh = _soup.mesh()
		_soup = null
		return m

	func _small_ones() -> void:
		_small = MultiMesh.new()
		_small.transform_format = MultiMesh.TRANSFORM_3D
		_small.use_colors = true
		_small.mesh = _hopper()
		_small.instance_count = WAITS.size()
		for i: int in WAITS.size():
			_small.set_instance_color(i, TINTS[i])
		for side: float in [1.0, -1.0]:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = _small
			mi.material_override = _paint(side, {"grain": 40.0, "rim": 0.6})
			mi.custom_aabb = AABB(Vector3(-14, -1, -22), Vector3(30, 6, 22))
			mi.scale.y = side
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if side > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		for i: int in 6:  # where feet come down close to the water, it trembles
			_rings.append(Vector4(-2.6, -7.2, FIRST + i * GAP + HOP * 2.0, 0.16))
		_rings.append(Vector4(-2.6, -7.2, UP + HOP, 0.14))
		_rings.append(Vector4(-2.5, -7.3, HERE - 0.3, 0.2))

	## A waiting place on the stone, in the world.
	func _wait_at(q: Vector2) -> Vector3:
		var f: Vector2 = (STONE_B - STONE_A).normalized()
		var p: Vector2 = STONE_B - f * q.x + Vector2(-f.y, f.x) * q.y
		return Vector3(p.x, _stone_h(p.x, p.y), p.y)

	## The places small one i touches on its way: on the stone (w) or on the big one's back (b).
	func _way(i: int) -> Array:
		var out: Array = [["w", _wait_at(WAITS[i])]]
		var steps_n: int = ceili((WAITS[i].x - 0.2) / 1.5)
		for k: int in range(1, steps_n + 1):
			out.append(["w", _wait_at(WAITS[i].lerp(Vector2(0.12, 0.0), float(k) / steps_n))])
		out.append(["b", Vector3(0, 0, 8.35)])
		if i == 6:
			out.append(["b", Vector3(0, 0, SEATS[6].y)])
			return out
		out.append(["b", Vector3(0, 0, 6.6)])
		out.append(["b", Vector3(0.1 * signf(SEATS[i].x), 0, 4.9)])
		var last := Vector2(0.1 * signf(SEATS[i].x), 4.9)
		var n: int = ceili(last.distance_to(SEATS[i]) / 1.7)
		for k: int in range(1, n + 1):
			var p: Vector2 = last.lerp(SEATS[i], float(k) / n)
			out.append(["b", Vector3(p.x, 0, p.y)])
		return out

	func _place(q: Array, body: Transform3D, neck: Vector2) -> Vector3:
		var p: Vector3 = q[1]
		return p if q[0] == "w" else body * bend(Vector3(p.x, _back(p.x, p.z) + 0.02, p.z), neck)

	## When small one i leaves its k-th place.
	func _leaves(i: int, k: int) -> float:
		if i < 6:
			return FIRST + i * GAP + k * HOP
		return DARE + k * HOP if k < 3 else UP + (k - 3) * HOP

	var _ways: Array = []

	## Small one i at second t: where it sits or flies, which way it looks, how much it stretches.
	func small_at(i: int, t: float) -> Transform3D:
		if _ways.is_empty():
			for k: int in WAITS.size():
				_ways.append(_way(k))
		var way: Array = _ways[i]
		var body: Transform3D = swim(t)
		var neck: Vector2 = neck_at(t)
		var k: int = 0
		while k < way.size() - 1 and t > _leaves(i, k):
			k += 1
		# It has set off for place k (0: it still sits where it waited).
		var from: Vector3 = _place(way[maxi(k - 1, 0)], body, neck)
		var to: Vector3 = _place(way[k], body, neck)
		var u: float = clampf((t - _leaves(i, k - 1)) / (HOP * 0.84), 0.0, 1.0) if k > 0 else 1.0
		var high: float = 0.16 + 0.32 * maxf(to.y - from.y, 0.0) + 0.05 * from.distance_to(to)
		if i == 6 and t > DOUBT and t < UP:  # not yet: two small hops back
			var back: float = clampf((t - DOUBT) / 0.75, 0.0, 1.0)
			from = _place(way[k], body, neck)
			to = _place(way[k - 1], body, neck).lerp(from, 0.35)
			from = from.lerp(to, floorf(back * 1.999) * 0.5)
			to = from.lerp(to, 0.5 if back < 0.5 else 1.0)
			u = clampf(fposmod(back * 2.0, 1.0001) / 0.86, 0.0, 1.0) if back < 1.0 else 1.0
			high = 0.1
		var p: Vector3 = from.lerp(to, u)
		p.y += high * 4.0 * u * (1.0 - u)
		var hop: float = sin(PI * u)
		# Between hops: a look about, a breath, and a stretch when the big one comes.
		var ph: float = i * 2.3
		var look: float = 0.35 * sin(t * 0.7 + ph) * smoothstep(0.3, 0.9, sin(t * 0.31 + ph * 1.7))
		var yaw: float = atan2(to.x - from.x, to.z - from.z) if from.distance_to(to) > 0.05 else 0.0
		if k == 0:
			var lies: Vector3 = body * bend(Vector3(0, 0.6, 8.0), neck)
			yaw = atan2(lies.x - p.x, lies.z - p.z) + look
		elif u >= 1.0 and way[k][0] == "b":
			var f: Vector3 = body.basis.z
			yaw = lerp_angle(yaw, atan2(f.x, f.z) + (0.5 * look if t < UP + 1.0 else look), smoothstep(0.1, 0.5, t - _leaves(i, k - 1) - HOP * 0.84))
		if i == 6 and t > DOUBT and t < UP:
			yaw = atan2(from.x - to.x, from.z - to.z) if u < 1.0 else atan2(body.origin.x - p.x, body.origin.z - p.z) + 1.0
			var ear: Vector3 = body * bend(Vector3(0, 0.6, 8.0), neck)
			yaw = lerp_angle(yaw, atan2(ear.x - p.x, ear.z - p.z), smoothstep(DOUBT + 0.9, DOUBT + 1.4, t))
		var tall: float = 1.0 + 0.16 * hop + 0.02 * sin(t * 5.0 + ph) - 0.14 * smoothstep(0.75, 1.0, u) * (1.0 - smoothstep(0.0, 0.16, t - _leaves(i, maxi(k - 1, 0)) - HOP * 0.84)) * (1.0 if k > 0 else 0.0)
		if k == 0:
			tall += 0.1 * smoothstep(0.7, 1.0, sin(t * 0.9 + ph)) + 0.09 * smoothstep(3.6, 5.4, t)
		var size: float = (0.82 if i == 6 else 1.2 + 0.1 * sin(i * 2.1))
		return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.5 * cos(PI * u) * hop) * Basis.from_scale(Vector3(size / sqrt(tall), size * tall, size / sqrt(tall))), p)

	# --- Land ---

	## Where the water ends in front of us.
	func _edge(x: float) -> float:
		return -2.5 + 0.5 * sin(x * 0.5 + 0.4) + 0.24 * sin(x * 1.6) - 0.03 * x * x * smoothstep(2.0, 9.0, x)

	func _bank_h(x: float, z: float) -> float:
		var d: float = z - _edge(x)
		return clampf(d * 0.2, -0.9, 0.5) + 0.06 * sin(x * 2.1 + z) * smoothstep(0.0, 1.0, d) + 0.05 * _noise.get_noise_2d(x * 60.0, z * 60.0)

	func _bank() -> void:
		var none := func(_p: Vector3, _level: float) -> Color: return Color.WHITE
		add_child(VisionKit.node(_sheet(_row(-14.0, 14.0, 80), _row(-0.12, 9.0, 34), func(x: float, d: float) -> float: return _bank_h(x, _edge(x) + d), none, _edge), VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("snow_02", "diff"), "nrm": AssetLib.tex("snow_02", "nor_gl"), "tex_m": 2.2,
			"tint": Color(0.86, 0.86, 0.9), "tint_b": Color(0.46, 0.5, 0.26), "steep": Color(0.36, 0.34, 0.32), "steep_at": 0.62, "patch_m": 1.5})))

	func _stone_h(x: float, z: float) -> float:
		var p := Vector2(x, z)
		var k: float = clampf((p - STONE_A).dot(STONE_B - STONE_A) / (STONE_B - STONE_A).length_squared(), 0.0, 1.0)
		var d: float = p.distance_to(STONE_A.lerp(STONE_B, k)) + 0.35 * _noise.get_noise_2d(x * 60.0, z * 60.0)
		return lerpf(STONE_H + 0.25 * (1.0 - k) + 0.03 * _noise.get_noise_2d(x * 130.0, z * 130.0), -0.5, smoothstep(0.62, 1.15 + 0.5 * (1.0 - k), d))

	## A piece of land as a sheet of points, painted by `tone` (place, how level it is). With `edge` its
	## rows follow that line: zs are metres behind it.
	func _sheet(xs: PackedFloat32Array, zs: PackedFloat32Array, height: Callable, tone: Callable, edge: Callable = Callable()) -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var w: int = xs.size()
		for z: float in zs:
			for x: float in xs:
				s.vert(Vector3(x, float(height.call(x, z)), z + (float(edge.call(x)) if edge.is_valid() else 0.0)), Vector3.UP, Color.WHITE)
		for j: int in zs.size():
			for i: int in w:
				var a: Vector3 = s.v[j * w + mini(i + 1, w - 1)] - s.v[j * w + maxi(i - 1, 0)]
				var b: Vector3 = s.v[mini(j + 1, zs.size() - 1) * w + i] - s.v[maxi(j - 1, 0) * w + i]
				var n: Vector3 = a.cross(b).normalized()
				s.n[j * w + i] = n if n.y > 0.0 else -n
				s.c[j * w + i] = tone.call(s.v[j * w + i], absf(n.y))
				if i > 0 and j > 0 and maxf(maxf(s.v[j * w + i].y, s.v[j * w + i - 1].y), maxf(s.v[j * w - w + i].y, s.v[j * w - w + i - 1].y)) > 0.0:
					s._quad(j * w + i, j * w + i - 1, j * w - w + i - 1, j * w - w + i)
		return s.mesh()

	func _row(from: float, to: float, n: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for i: int in n + 1:
			out.append(lerpf(from, to, float(i) / n))
		return out

	func _stone() -> void:
		var tone := func(p: Vector3, level: float) -> Color:
			var n: float = 0.5 + 0.5 * _noise.get_noise_2d(p.x * 90.0, p.z * 90.0)
			var c: Color = Color(0.5, 0.48, 0.47).lerp(Color(0.62, 0.58, 0.55), n)
			c = c.lerp(Color(0.5, 0.54, 0.28), smoothstep(0.8, 0.97, level) * smoothstep(0.4, 0.62, n))
			return c.lerp(Color(0.95, 0.96, 0.98), smoothstep(0.84, 0.98, level) * smoothstep(0.52, 0.36, n))
		_twice(_sheet(_row(-11.0, -1.0, 62), _row(-9.0, -1.2, 48), _stone_h, tone), _still_up, _still_low, true)

	func _far_h(x: float, z: float) -> float:
		var d: float = -z - 96.0 - 13.0 * sin(x * 0.019 + 1.9) - 5.0 * sin(x * 0.06)
		var hill: float = smoothstep(40.0, 330.0, d)
		var gap: float = 1.0 - 0.75 * exp(-pow((x + 122.0 * -z / 370.0) / 70.0, 2.0))  # lower where the sun comes up
		return clampf(d * 0.09, -1.0, 2.2) + hill * gap * (36.0 + 75.0 * maxf(_noise.get_noise_2d(x * 0.6 + 40.0, z * 0.35) + 0.2, 0.0)) + 6.0 * hill * _noise.get_noise_2d(x * 3.0, z * 3.0)

	func _far_land() -> void:
		var tone := func(p: Vector3, level: float) -> Color:
			var n: float = 0.5 + 0.5 * _noise.get_noise_2d(p.x * 4.0, p.z * 4.0)
			var c: Color = Color(0.5, 0.52, 0.36).lerp(Color(0.86, 0.87, 0.92), smoothstep(0.3, 0.6, n + p.y * 0.012))
			return c.lerp(Color(0.5, 0.47, 0.48), smoothstep(0.93, 0.8, level))
		var zs := PackedFloat32Array()
		for j: int in 27:
			zs.append(-84.0 - 30.0 * (j / 9.0) - 330.0 * pow(maxf(j - 6.0, 0.0) / 20.0, 1.4))
		_twice(_sheet(_row(-420.0, 420.0, 84), zs, _far_h, tone), _still_up, _still_low, false)

	func _far_trees() -> void:
		_soup = VisionKit.Soup.new()
		for k: int in 6:  # skirts of a spruce, one metre tall
			var u: float = k / 5.0
			var y: float = lerpf(0.12, 0.74, u)
			var w: float = lerpf(0.21, 0.07, u)
			var top: int = _soup.vert(Vector3(0, y + 0.27, 0), Vector3.UP, Color(0.5, 0.58, 0.55, 1.0))
			for i: int in 8:
				var a: float = TAU * (i + 0.5 * (k % 2)) / 7.0
				var o := Vector3(cos(a), 0, sin(a))
				_soup.vert(o * w * (1.0 + 0.2 * sin(i * 5.0 + k)) + Vector3(0, y - 0.03 * (i % 2), 0), (o + Vector3(0, 0.6, 0)).normalized(), Color(0.27, 0.36, 0.33, 0.7))
				if i > 0:
					_soup._face(top, top + i, top + i + 1, o)
		var xfs: Array[Transform3D] = []
		for i: int in 900:
			var x: float = r(-150.0, 150.0)
			var z: float = r(-160.0, -88.0)
			var y: float = _far_h(x, z)
			if y < 0.4 or _noise.get_noise_2d(x * 2.2 + 90.0, z * 2.2) < -0.06:
				continue
			var h: float = r(6.0, 12.5)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(h * 1.1, h, h * 1.1)), Vector3(x, y - 0.3, z)))
		var mi := VisionKit.many(_soup.mesh(), _paint(1.0, {"grain": 5.0, "rim": 0.0}), xfs)
		_soup = null
		add_child(mi)
		var low := MultiMeshInstance3D.new()
		low.multimesh = mi.multimesh
		low.material_override = _paint(-1.0, {"grain": 5.0, "rim": 0.0})
		low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		low.scale = Vector3(1, -1, 1)
		add_child(low)

	## Another of its kind, far out, on its way with small ones of its own.
	func _other() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in 5:
			var x: float = [0.5, -0.4, 0.3, -0.3, 0.0][i]
			var z: float = [-3.0, -1.6, -0.3, 1.2, 2.6][i]
			xfs.append(Transform3D(Basis(Vector3.UP, r(-0.6, 0.6)).scaled(Vector3.ONE * 1.35), Vector3(x, _back(x, z), z)))
		for i: int in 2:
			_far_one[i].add_child(VisionKit.many(_small.mesh, _paint(1.0 - 2.0 * i, {"grain": 20.0}), xfs))

	# --- Water and air ---

	func _params() -> Dictionary:
		return {"sky_top": Color(0.3, 0.56, 0.78), "sky_mid": Color(0.7, 0.78, 0.82), "sky_low": Color(1.0, 0.76, 0.54), "sun_dir": SUN_AT, "sun2_dir": SUN_AT,
			"sun_col": Color(1.0, 0.84, 0.62), "sun2_col": Color(1.0, 0.8, 0.6), "sun_power": 7.0, "sun_size": 0.036, "cloud": 0.5, "cloud_lit": Color(1.0, 0.86, 0.76), "cloud_dark": Color(0.76, 0.7, 0.76)}

	func _sky() -> void:
		var m := VisionKit.mat(VisionKit.SKY, _params())
		add_child(VisionKit.dome(m))
		var half := VisionKit.Soup.new()  # the sky the lake holds: the upper half, on its head
		for j: int in 11:
			var up: float = PI * 0.5 * pow(j / 10.0, 1.5)
			for i: int in 33:
				var a: float = TAU * i / 32.0
				var p := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * 1350.0
				half.vert(p, -p.normalized(), Color.WHITE)
				if i > 0 and j > 0:
					var q: int = j * 33 + i
					half.tri(q, q - 1, q - 34)
					half.tri(q, q - 34, q - 33)
		var low := VisionKit.node(half.mesh(), m)
		low.scale = Vector3(1, -1, 1)
		add_child(low)

	## The pale giant in the morning sky: added light only, so its night side is the sky.
	func _giant() -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.52, 0.5, 0.52)
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		m.disable_ambient_light = true
		m.disable_receive_shadows = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		var sp := SphereMesh.new()
		sp.radius = 150.0
		sp.height = 300.0
		sp.radial_segments = 40
		sp.rings = 20
		add_child(VisionKit.node(sp, m, Vector3(500, 300, -1080)))

	func _water() -> void:
		_lake = VisionKit.mat(WATER, _params())
		_lake.set_shader_parameter("haze", HAZE)
		_lake.set_shader_parameter("reach", Vector2(8.6, 5.6) * BIG)
		_lake.set_shader_parameter("rings", PackedVector4Array(_rings))
		var q := PlaneMesh.new()
		q.size = Vector2(1000, 560)
		add_child(VisionKit.node(q, _lake, Vector3(0, 0, -272)))

	func _reeds() -> void:
		var s := VisionKit.Soup.new()
		for i: int in 13:
			var a: float = r(0, TAU)
			var foot := Vector3(cos(a), 0, sin(a)) * r(0.0, 0.2)
			var lean := Vector3(cos(a + r(-0.7, 0.7)), 0, sin(a + r(-0.7, 0.7))) * r(0.1, 0.5)
			var h: float = r(0.5, 1.1)
			var side := Vector3(cos(a * 3.0), 0, sin(a * 3.0))
			var ph: float = r(0.0, 0.5)
			for k: int in 6:
				var u: float = k / 5.0
				var p: Vector3 = foot + lean * u * u + Vector3.UP * h * (u - 0.4 * u * u * lean.length())
				var w: float = 0.02 if i % 4 == 0 and k == 4 else 0.009 * (1.05 - u)
				var c := Color(u * u, lerpf(0.45, 1.0, u), ph + 0.5 * u, 1.0)
				var j: int = s.vert(p - side * w, side.cross(Vector3.UP), c)
				s.vert(p + side * w, side.cross(Vector3.UP), c)
				if k > 0:
					s.tri(j - 2, j - 1, j + 1)
					s.tri(j - 2, j + 1, j)
		var xfs: Array[Transform3D] = []
		for i: int in 130:
			var x: float = r(2.6, 7.5) if i % 3 > 0 else r(-7.0, -2.4)
			var z: float = _edge(x) + r(-0.5, 1.3)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.5, 0.95)), Vector3(x, _bank_h(x, z) - 0.03, z)))
		add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.52, 0.47, 0.26), "leaf_b": Color(0.7, 0.62, 0.38), "sway": 0.05, "sway_hz": 0.1, "glow": 0.7, "shine": 0.1}), xfs))

	func _puffs(xfs: Array[Transform3D], cu: PackedColorArray, wind: Vector3, box: AABB, lit: Color, shade: Color) -> void:
		var m := VisionKit.mat(VisionKit.PUFF, {"lit": lit, "shade": shade, "fire": shade * 0.6, "wind": wind})
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var mi := VisionKit.many(q, m, xfs, cu)
		mi.custom_aabb = box
		add_child(mi)
		_clouds.append(m)

	func _steam() -> void:
		for m: Array in [  # x, z, width, height, strength
			[7.0, -17.0, 40.0, 2.2, 0.26], [-12.0, -24.0, 40.0, 3.4, 0.4], [16.0, -31.0, 50.0, 4.2, 0.45], [-20.0, -44.0, 76.0, 5.0, 0.5], [24.0, -58.0, 90.0, 6.0, 0.5], [-34.0, -76.0, 120.0, 5.6, 0.5], [20.0, -92.0, 190.0, 5.0, 0.5]]:
			var mt := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(1.0, 0.88, 0.78, m[4]), "speed": 0.014, "seed": float(m[1]) * 0.037, "near_m": 7.0})
			add_child(VisionKit.card(Vector2(m[2], m[3]), mt, Transform3D(Basis(), Vector3(m[0], float(m[3]) * 0.46, m[1]))))
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 30:  # wisps that let go of the warm water
			var z: float = r(-44, -14)
			xfs.append(Transform3D(Basis(), Vector3(r(-0.75, 0.8) * absf(z), 0.25, z)))
			cu.append(Color(-13.0 + 32.0 * i / 30.0, r(10, 15), r(3.0, 6.0), _rng.randf()))
		_puffs(xfs, cu, Vector3(-0.08, 0.15, 0.0), AABB(Vector3(-45, -2, -48), Vector3(90, 14, 44)), Color(1.0, 0.86, 0.74), Color(0.86, 0.78, 0.78))
		xfs = []
		cu = PackedColorArray()
		for t: float in [0.6, 5.0, 8.4, 13.0, 17.2]:  # its breath
			for k: int in 4:
				var p: Vector3 = swim(t) * bend(Vector3(0.28 * (-1.0 if k % 2 == 0 else 1.0), 0.45, 9.25 + 0.16 * k), neck_at(t))
				xfs.append(Transform3D(Basis(), p))
				cu.append(Color(t + k * 0.12, 2.6 + 0.3 * k, 0.75 + 0.15 * k, _rng.randf()))
		_puffs(xfs, cu, Vector3(-0.16, 0.16, 0.03), AABB(Vector3(-14, -2, -22), Vector3(30, 8, 22)), Color(1.0, 0.92, 0.86), Color(0.86, 0.82, 0.84))

	## Two hot springs blow on the far shore.
	func _springs() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for q: Array in [[62.0, -118.0, 1.0], [84.0, -140.0, 0.7]]:
			for i: int in 34:
				xfs.append(Transform3D(Basis(), Vector3(q[0], 1.5, q[1])))
				cu.append(Color(-24.0 + 44.0 * i / 34.0 + r(-0.3, 0.3), r(20, 26), 17.0 * float(q[2]), _rng.randf()))
		_puffs(xfs, cu, Vector3(0.55, 1.55, 0.0), AABB(Vector3(30, -2, -160), Vector3(110, 60, 60)), Color(1.0, 0.9, 0.8), Color(0.84, 0.76, 0.76))

	# --- Second by second ---

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(1.1, -0.7, u), lerpf(1.75, 2.15, u), lerpf(2.9, 1.3, u)), Vector3(lerpf(-0.3, -0.9, u), lerpf(1.0, 0.95, u), -10.0), 45.0)
		for m: ShaderMaterial in _clouds:
			m.set_shader_parameter("now", t)
		if _lake == null or _head == null or _small == null:
			return
		var neck: Vector2 = neck_at(t)
		var body: Transform3D = swim(t)
		for n: Node3D in _big:
			n.transform = body
		for m: ShaderMaterial in [_up, _low]:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("turn", neck.x)
			m.set_shader_parameter("bow", neck.y)
		_head.transform = Transform3D(Basis(Vector3.UP, neck.x) * Basis(Vector3.RIGHT, neck.y), NECK - Basis(Vector3.UP, neck.x) * Basis(Vector3.RIGHT, neck.y) * NECK)
		var shut: float = 0.0
		for q: float in [2.4, 8.7, 13.6, 15.3, 18.6]:
			shut = maxf(shut, 1.0 - smoothstep(0.12, 0.32, absf(t - q)))
		for e: MeshInstance3D in _eyes:
			e.scale = Vector3(1.0, lerpf(1.0, 0.12, shut), 1.0)
		for i: int in WAITS.size():
			_small.set_instance_transform(i, small_at(i, t))
		for n: Node3D in _far_one:
			n.transform = Transform3D(Basis(Vector3.UP, 1.75).scaled(Vector3.ONE * BIG), Vector3(-20.0 + 0.5 * t, 0.0, -42.0))
		var f: Vector3 = body.basis.z.normalized()
		_lake.set_shader_parameter("now", t)
		_lake.set_shader_parameter("swimmer", Vector4(body.origin.x, body.origin.z, f.x, f.z))
		_lake.set_shader_parameter("speed", clampf(body.origin.distance_to(swim(minf(t, length_s) - 0.1).origin) * 10.0 if t > 0.1 else 2.2, 0.0, 2.2))
