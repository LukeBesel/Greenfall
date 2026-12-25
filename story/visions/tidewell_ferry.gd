extends RefCounted
## "The evening ferry": what the old TV at Tidewell's Old Ferry Dock shows (story/vision_scenes.gd).
## Two suns have just set over a flat sea. Someone walks out along the pier and hangs a light on every
## post; a broad low ferry comes in between the islands with the small boats behind it.

const PAINT := "res://art/shaders/visions/tidewell_ferry_paint.gdshader"
const WATER := "res://art/shaders/visions/tidewell_ferry_water.gdshader"
const GULLS := "res://art/shaders/fauna.gdshader"

const BEDS: Array = [["tidewell_ferry_lap", -8.0, true], ["tidewell_ferry_boat", -8.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([PAINT, WATER, GULLS, VisionKit.SKY, VisionKit.FROND, VisionKit.BEAST, FaunaModels.SKIN % "gull_fly",
		"res://art/models/fauna/gull_fly_skin_col.png", "res://art/models/fauna/gull_fly_skin_nrm.png"])


# --- Sound ------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"tidewell_ferry_lap": return StorySfx.wav(FaunaSounds.loopify(_lap(rng), 1.2), true)
		"tidewell_ferry_boat": return StorySfx.wav(_boat(rng))
	return null


## Small waves under the planks: a slow wash, and drops against the piles.
static func _lap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.0)
	var a: float = 0.0
	var c: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var wash: float = pow(0.5 + 0.5 * sin(TAU * t / 3.7 + 0.8 * sin(TAU * t / 5.5)), 2.0)
		a += (rng.randf_range(-1.0, 1.0) - a) * (0.05 + 0.07 * wash)
		c += (a - c) * 0.012
		b[i] = (a - c) * (0.1 + 0.3 * wash)
	for k: int in 30:
		var at: int = int(rng.randf_range(0.0, 10.6) * StorySfx.RATE)
		var f: float = rng.randf_range(240.0, 520.0)
		var amp: float = rng.randf_range(0.015, 0.05)
		var ph: float = 0.0
		var n: int = int(rng.randf_range(0.06, 0.13) * StorySfx.RATE)
		for i: int in mini(n, b.size() - at):
			var u: float = float(i) / n
			ph += TAU * f * (1.0 + u * 0.7) / StorySfx.RATE
			b[at + i] += sin(ph) * sin(PI * u) * (1.0 - u) * amp
	return b


## The ferry's slow engine coming nearer, its horn across the water, the dock's bell in answer; a
## small tick of glass and iron each time a lantern is hung.
static func _boat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var lp: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		var near: float = smoothstep(1.0, 17.0, t) * (1.0 - smoothstep(18.5, 20.0, t))
		var beat: float = pow(0.5 + 0.5 * sin(TAU * 2.6 * t), 3.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		b[i] = (sin(TAU * 52.0 * t) * 0.05 + sin(TAU * 78.3 * t) * 0.022 + lp * 0.5) * (0.35 + 0.65 * beat) * near
	StorySfx._v_call(b, 9.6, 2.3, [138.0, 146.0, 146.0, 141.0], 0.055, 0.7, 0.55)
	StorySfx._v_call(b, 9.6, 2.3, [184.0, 195.0, 195.0, 189.0], 0.035, 0.6, 0.55)
	for s: Array in [[13.4, 0.075], [14.9, 0.06]]:
		_ring(b, float(s[0]), 622.0, float(s[1]), 1.7)
	for k: int in Set.POSTS:
		_ring(b, Set.lit_at(k), rng.randf_range(1900.0, 2300.0), 0.012, 14.0)
	for g: Array in [[3.1, 1.0], [3.65, 0.8], [7.4, 0.5], [16.6, 0.7], [17.1, 0.55]]:  # gulls, far off
		StorySfx._v_call(b, float(g[0]), 0.4, [820.0, 1160.0, 980.0, 760.0], 0.014 * float(g[1]), 0.6, 0.3)
	return b


static func _ring(b: PackedFloat32Array, at_s: float, f: float, amp: float, decay: float) -> void:
	var at: int = int(at_s * StorySfx.RATE)
	for i: int in mini(int(4.5 / decay * StorySfx.RATE), b.size() - at):
		var s: float = float(i) / StorySfx.RATE
		b[at + i] += (sin(TAU * f * s) + 0.5 * sin(TAU * f * 2.0 * s + 0.4) * exp(-s * decay) + 0.3 * sin(TAU * f * 2.74 * s) * exp(-s * decay * 2.0)) * exp(-s * decay) * minf(s * 400.0, 1.0) * amp


# --- Building ---------------------------------------------------------------------------------

## A pile of painted parts for the paint shader.
class Parts extends VisionKit.Soup:
	const AXES: Array = [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]
	var at := Transform3D()  # everything added next stands here

	## A box; `boards` paints planks along its longer sides, `shine` lights it from within.
	func box(mid: Vector3, size: Vector3, col: Color, boards: float = 0.0, shine: float = 0.0, turn: Basis = Basis(), under: bool = false) -> void:
		var xf: Transform3D = at * Transform3D(turn, mid)
		var s: Vector3 = size * 0.5
		var extra := Vector2(shine, boards)
		for f: int in (6 if under else 5):
			var n0: Vector3 = AXES[f][0]
			var u0: Vector3 = AXES[f][1]
			var w0: Vector3 = AXES[f][2]
			var lu: float = absf(u0.dot(s))
			var lw: float = absf(w0.dot(s))
			var nn: Vector3 = xf.basis * n0
			var c0: Vector3 = xf * (n0 * absf(n0.dot(s)))
			var du: Vector3 = xf.basis * u0 * lu
			var dw: Vector3 = xf.basis * w0 * lw
			var ta := Vector2(lu, 0) if lu > lw else Vector2(0, lu)
			var tb := Vector2(0, lw) if lu > lw else Vector2(lw, 0)
			var o := Vector2(mid.x + mid.z * 3.1, 0.0)
			var i: int = vert(c0 - du - dw, nn, col, o - ta - tb, extra)
			vert(c0 + du - dw, nn, col, o + ta - tb, extra)
			vert(c0 + du + dw, nn, col, o + ta + tb, extra)
			vert(c0 - du + dw, nn, col, o - ta + tb, extra)
			for q: int in [0, 2, 1, 0, 3, 2]:
				idx.append(i + q)

	## A round bar from a to b.
	func rod(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs: int = 6, shine: float = 0.0) -> void:
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(along)
		var first: int = v.size()
		for k: int in segs + 1:
			var t: float = TAU * k / segs
			var o: Vector3 = side * cos(t) + up * sin(t)
			var nn: Vector3 = at.basis * o
			vert(at * (a + o * r0), nn, col, Vector2(0, t * r0), Vector2(shine, 0))
			vert(at * (b + o * r1), nn, col, Vector2((b - a).length(), t * r0), Vector2(shine, 0))
		for k: int in segs:
			var p: int = first + k * 2
			for q: int in [0, 2, 1, 1, 2, 3]:
				idx.append(p + q)

	## A hanging rope.
	func rope(a: Vector3, b: Vector3, sag: float, r0: float, col: Color, n: int = 7) -> void:
		var prev: Vector3 = a
		for i: int in range(1, n + 1):
			var u: float = float(i) / n
			var p: Vector3 = a.lerp(b, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
			rod(prev, p, r0, r0, col, 4)
			prev = p

	## A flat piece with both sides showing.
	func sheet(pts: Array[Vector3], col: Color, shine: float = 0.0) -> void:
		var nn: Vector3 = (at.basis * (pts[2] - pts[0]).cross(pts[1] - pts[0])).normalized()
		var first: int = v.size()
		for p: Vector3 in pts:
			vert(at * p, nn, col, Vector2.ZERO, Vector2(shine, 0))
		for i: int in range(1, pts.size() - 1):
			tri(first, first + i, first + i + 1)

	## A boat's body, bow towards +z, standing on the water.
	func hull(length: float, beam: float, h: float, bluff: float, col: Color, band: Color, floor_col: Color) -> void:
		var rows: Array[int] = []
		var n: int = 12
		for i: int in n + 1:
			var u: float = sin((float(i) / n - 0.5) * PI)  # closer together where it curves in
			var w: float = _half_beam(u, beam, bluff)
			var turn: float = (_half_beam(maxf(u - 0.02, -1.0), beam, bluff) - _half_beam(minf(u + 0.02, 1.0), beam, bluff)) / (0.02 * length)
			var top: float = h * (1.0 + 0.45 * pow(maxf(u, 0.0), 2.0) + 0.15 * u * u)
			var z: float = u * length * 0.5
			rows.append(v.size())
			for sd: float in [-1.0, 1.0]:
				var nn: Vector3 = at.basis * Vector3(sd, -0.15, turn).normalized()
				vert(at * Vector3(sd * w * 0.86, 0.0, z * 0.95), nn, col * 0.6)
				vert(at * Vector3(sd * w * 0.98, top * 0.72, z), nn, col)
				vert(at * Vector3(sd * w * 0.98, top * 0.72, z), nn, band)
				vert(at * Vector3(sd * w, top, z), nn, band)
			vert(at * Vector3(-w * 0.97, top * 0.86, z), at.basis.y, floor_col, Vector2(z, -w), Vector2(0, 1))
			vert(at * Vector3(w * 0.97, top * 0.86, z), at.basis.y, floor_col, Vector2(z, w), Vector2(0, 1))
		for i: int in n:
			for k: int in [0, 2, 4, 6, 8]:
				var p: int = rows[i] + k
				var q: int = rows[i + 1] + k
				_quad(p, p + 1, q + 1, q)
		_quad(rows[0], rows[0] + 1, rows[0] + 5, rows[0] + 4)

	func _half_beam(u: float, beam: float, bluff: float) -> float:
		return beam * 0.5 * (1.0 - pow(absf(u), bluff) * (1.0 if u > 0.0 else 0.35))

	## A house on stilts, its porch towards +z. Its feet stand in the water at y 0.
	func stilt_house(w: float, d: float, h: float, wall: Color, roof: Color, trim: Color, lit: float) -> void:
		var y: float = 1.9
		var wood := Color(0.36, 0.3, 0.27)
		var hz: float = d * 0.5
		var hx: float = w * 0.5
		box(Vector3(0, y - 0.12, 0.9), Vector3(w + 1.4, 0.24, d + 3.0), wood, 1.0, 0.0, Basis(), true)
		for i: int in 4:
			for k: int in 3:
				var p := Vector3(lerpf(-hx - 0.4, hx + 0.4, i / 3.0), 0, lerpf(-hz - 0.3, hz + 2.1, k / 2.0))
				rod(p, p + Vector3(0, y - 0.2, 0), 0.15, 0.13, wood * 0.75)
				if i < 3 and k == 2:
					rod(p + Vector3(0, 0.25, 0), p + Vector3((w + 0.8) / 3.0, y - 0.4, 0), 0.05, 0.05, wood * 0.7, 4)
		box(Vector3(0, y + h * 0.5, 0), Vector3(w, h, d), wall, 0.8)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				box(Vector3(cx * hx, y + h * 0.5, cz * hz), Vector3(0.2, h, 0.2), trim)
		# The roof: two slopes with a deep overhang, and its gables.
		var rise: float = hz * 0.72
		var tilt: float = atan2(rise, hz)
		var ln: float = (hz + 0.7) / cos(tilt)
		for sd: float in [-1.0, 1.0]:
			var off := Vector3(0, y + h + rise - sin(tilt) * ln * 0.5 + 0.06, sd * cos(tilt) * ln * 0.5)
			box(off, Vector3(w + 1.1, 0.14, ln), roof, 0.9, 0.0, Basis(Vector3.RIGHT, sd * tilt), true)
			sheet([Vector3(sd * hx, y + h, -hz), Vector3(sd * hx, y + h, hz), Vector3(sd * hx, y + h + rise, 0)] as Array[Vector3], wall * 0.92)
		box(Vector3(0, y + h + rise + 0.1, 0), Vector3(w + 1.2, 0.16, 0.3), trim)
		rod(Vector3(-hx * 0.5, y + h, -hz * 0.4), Vector3(-hx * 0.5, y + h + rise + 0.9, -hz * 0.4), 0.13, 0.13, Color(0.25, 0.24, 0.26))
		# Door and windows, somebody home behind them.
		var glow := Color(1.0, 0.78, 0.48)
		box(Vector3(hx * 0.35, y + 1.02, hz + 0.02), Vector3(1.1, 2.1, 0.1), trim)
		box(Vector3(hx * 0.35, y + 1.0, hz + 0.05), Vector3(0.86, 1.9, 0.1), Color(0.9, 0.62, 0.4), 0.0, lit * 0.4)
		window(Vector3(-hx * 0.45, y + 1.45, hz), 0.0, 1.5, trim, glow, lit)
		for sd: float in [-1.0, 1.0]:
			window(Vector3(sd * hx, y + 1.45, hz * 0.05), sd * PI * 0.5, 1.2, trim, glow, lit * (1.0 if sd < 0.0 else 0.7))
		# Porch rail and a lamp's shelf.
		for i: int in 5:
			var x: float = lerpf(-hx - 0.6, hx + 0.6, i / 4.0)
			rod(Vector3(x, y, hz + 2.3), Vector3(x, y + 0.95, hz + 2.3), 0.045, 0.045, trim, 4)
		box(Vector3(0, y + 0.95, hz + 2.3), Vector3(w + 1.3, 0.08, 0.1), trim)
		box(Vector3(0, y + 0.5, hz + 2.3), Vector3(w + 1.3, 0.05, 0.06), trim)

	func window(p: Vector3, yaw: float, size: float, trim: Color, glow: Color, lit: float) -> void:
		var b := Basis(Vector3.UP, yaw)
		box(p + b * Vector3(0, 0, 0.03), Vector3(size + 0.24, size * 0.8 + 0.24, 0.1), trim, 0.0, 0.0, b)
		box(p + b * Vector3(0, 0, 0.06), Vector3(size, size * 0.8, 0.1), glow, 0.0, lit, b)
		box(p + b * Vector3(0, 0, 0.1), Vector3(0.07, size * 0.8, 0.08), trim, 0.0, 0.0, b)
		box(p + b * Vector3(0, 0.06 * size, 0.1), Vector3(size, 0.06, 0.08), trim, 0.0, 0.0, b)


# --- The set ----------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const DECK := 1.5           # the dock's boards above the water
	const POSTS: int = 7
	const POST_A := Vector3(-5.5, DECK, -3.6)
	const POST_B := Vector3(-8.0, DECK, -27.0)
	const EVERY := 2.8          # seconds from one lantern to the next
	const LAMP := Color(1.0, 0.68, 0.36)
	const WOOD := Color(0.6, 0.52, 0.47)
	const RIGHT := 2.1          # the landing's edge
	const FERRY_A := Vector3(54, 0, -158)
	const FERRY_B := Vector3(8.6, 0, -39)
	const TOWER := Vector3(14, 0, -330)

	var _paint: ShaderMaterial
	var _leaf: ShaderMaterial
	var _sea: ShaderMaterial
	var _skies: Array[ShaderMaterial] = []
	var _twin: Node3D             # the same set upside down under the water: its mirror image
	var _ferry: Array[Node3D] = []
	var _skiff: Array[Node3D] = []
	var _boats: MultiMesh
	var _walker: Array[Node3D] = []
	var _pole: Array[Node3D] = []
	var _glass: MultiMesh
	var _halo: MultiMesh
	var _beam: Node3D
	var _gulls: MultiMesh
	var _dock_lights: Array[OmniLight3D] = []

	func _init() -> void:
		super()
		_rng.seed = 707
		ambient(Color(0.46, 0.5, 0.72), 0.75)
		fog(Color(0.66, 0.46, 0.45), 0.0021)
		light_from(Vector3(-0.3, 0.8, 0.7), Color(0.6, 0.66, 1.0), 0.75)
		sun.shadow_enabled = false  # the suns are down: this is the high blue sky behind us
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 1.08
		env.tonemap_exposure = 1.1
		_twin = Node3D.new()
		_twin.scale = Vector3(1, -1, 1)
		add_child(_twin)
		_paint = VisionKit.mat(PAINT)

	static func lit_at(k: int) -> float:
		return 1.0 + EVERY * k

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _water, _dock_near, _dock_mid, _dock_edge, _dock_far, _dock_things, _clutter, _lanterns, _houses_right, _houses_left, _crane]
		for i: int in ISLES.size():
			out.append(_isle.bind(i))
		out.append_array([_palms, _bushes, _ferry_hull, _ferry_top] as Array[Callable])
		for k: int in 3:
			out.append(_ferry_folk.bind(k))
		for k: int in WAITING.size():
			out.append(_wait.bind(k))
		out.append_array([_small_boats, _lamplighter, _light_tower, _birds] as Array[Callable])
		return out

	## Adds a part, and its mirror image under the water.
	func _put(n: Node3D) -> Array[Node3D]:
		var m: Node3D = n.duplicate() as Node3D
		add_child(n)
		_twin.add_child(m)
		return [n, m]

	func _built(p: Parts) -> Array[Node3D]:
		return _put(VisionKit.node(p.mesh(), _paint))

	const SKY_LOOK: Dictionary = {"sun_dir": Vector3(0.2, -0.05, -1.0), "sun2_dir": Vector3(0.38, -0.06, -1.0), "sun_col": Color(1.0, 0.6, 0.34), "sun2_col": Color(1.0, 0.45, 0.3),
			"sun_power": 0.0, "cloud": 0.62, "cloud_lit": Color(0.98, 0.56, 0.46), "cloud_dark": Color(0.27, 0.27, 0.42)}

	func _sky() -> void:
		var half := _half_dome()
		for up: float in [1.0, -1.0]:
			var m := VisionKit.mat(VisionKit.SKY, SKY_LOOK)
			var d := VisionKit.node(half, m)
			d.extra_cull_margin = 1000.0
			(self as Node3D if up > 0.0 else _twin).add_child(d)
			_skies.append(m)

	func _water() -> void:
		_sea = VisionKit.mat(WATER, SKY_LOOK)
		_sea.set_shader_parameter("lift", LIFT)
		_sea.render_priority = -10  # under every glow
		var q := PlaneMesh.new()
		q.size = Vector2(2900, 2900)
		add_child(VisionKit.node(q, _sea))
		_skies.append(_sea)

	## The sky down to the horizon and no further: its own mirror image closes it below.
	func _half_dome() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		for j: int in 11:
			var e: float = PI * 0.5 * pow(j / 10.0, 1.4)
			for i: int in 33:
				var a: float = TAU * i / 32.0
				var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
				s.vert(d * 1500.0, -d, Color.WHITE)
		for j: int in 10:
			for i: int in 32:
				var p: int = j * 33 + i
				s.tri(p, p + 1, p + 34)
				s.tri(p, p + 34, p + 33)
		return s.mesh()

	func _edge(z: float) -> float:
		return lerpf(POST_A.x, POST_B.x, (z - POST_A.z) / (POST_B.z - POST_A.z)) - 0.35

	func _planks(from_z: float, to_z: float, right: float) -> void:
		var p := Parts.new()
		var z: float = from_z
		while z > to_z:
			var x: float = _edge(z) + r(-0.05, 0.05)
			var stop: float = (right if right < 90.0 else _edge(z) + 2.9) + r(-0.025, 0.025)
			while x < stop - 0.1:
				var ln: float = minf(r(2.6, 4.4), stop - x)
				if stop - x - ln < 0.9:
					ln = stop - x
				var tone: float = r(0.82, 1.12)
				p.box(Vector3(x + ln * 0.5, DECK - 0.05 + r(-0.008, 0.008), z), Vector3(ln - 0.02, 0.1, 0.225), Color(WOOD.r * tone, WOOD.g * tone * r(0.97, 1.03), WOOD.b * tone), 0.7, 0.0, Basis(Vector3.UP, r(-0.004, 0.004)))
				x += ln
			z -= 0.25
		_built(p)

	func _dock_near() -> void:
		_planks(4.0, -2.0, RIGHT)

	func _dock_mid() -> void:
		_planks(-2.0, -5.5, RIGHT)

	func _dock_edge() -> void:
		_planks(-5.5, -8.6, RIGHT)

	func _dock_far() -> void:
		_planks(-8.6, -29.0, 99.0)

	func _dock_things() -> void:
		var p := Parts.new()
		var dark: Color = WOOD * 0.8
		# Beams along the edges, and the piles.
		p.box(Vector3(RIGHT - 0.1, DECK - 0.25, -2.2), Vector3(0.24, 0.3, 13.0), dark)
		p.box(Vector3(-1.7, DECK - 0.25, -8.6), Vector3(7.8, 0.3, 0.24), dark)
		for x: float in [-3.6, -0.9, RIGHT + 0.05]:
			p.rod(Vector3(x, 0, -8.7), Vector3(x, DECK + (0.75 if x > 0.0 else 0.0), -8.7), 0.17, 0.15, dark, 9)
		for z: float in [-5.4, -1.6]:
			p.rod(Vector3(RIGHT + 0.15, 0, z), Vector3(RIGHT + 0.15, DECK + 0.6, z), 0.17, 0.15, dark, 9)
			p.box(Vector3(RIGHT + 0.15, DECK + 0.62, z), Vector3(0.3, 0.06, 0.3), WOOD)
		for k: int in 8:
			var z: float = -9.5 - k * 2.75
			for off: float in [0.15, 2.8]:
				var x: float = _edge(z) + off
				p.rod(Vector3(x, 0, z), Vector3(x, DECK - 0.05, z), 0.14, 0.13, dark, 7)
			p.rod(Vector3(_edge(z) + 2.8, 0.2, z), Vector3(_edge(z - 2.75) + 2.8, DECK - 0.2, z - 2.75), 0.05, 0.05, dark, 4)
		# Lantern posts with an arm over the boards, a rope from each to the next.
		for k: int in POSTS:
			var f: Vector3 = _post(k)
			p.rod(Vector3(f.x, 0, f.z), f + Vector3(0, 2.75, 0), 0.1, 0.075, WOOD * 0.85, 8)
			p.rod(f + Vector3(-0.05, 2.6, 0), f + Vector3(0.62, 2.6, 0), 0.04, 0.035, dark, 5)
			p.rod(f + Vector3(0.05, 2.2, 0), f + Vector3(0.38, 2.58, 0), 0.03, 0.03, dark, 4)
			if k > 0:
				p.rope(_post(k - 1) + Vector3(0, 0.95, 0), f + Vector3(0, 0.95, 0), 0.22, 0.022, Color(0.55, 0.47, 0.36))
		_built(p)

	func _clutter() -> void:
		var p := Parts.new()
		var dark: Color = WOOD * 0.8
		# What a dock collects: crates, a coil of rope, a bench, two baskets.
		for c: Array in [[Vector3(-3.2, 0.33, -2.0), 0.66, 0.2, Color(0.62, 0.5, 0.4)], [Vector3(-3.0, 0.27, -3.0), 0.54, 0.5, Color(0.54, 0.55, 0.49)], [Vector3(-2.45, 0.27, -2.35), 0.54, -0.3, Color(0.66, 0.5, 0.38)]]:
			var s: float = c[1]
			var at_: Vector3 = (c[0] as Vector3) + Vector3(0, DECK, 0)
			var b := Basis(Vector3.UP, float(c[2]))
			p.box(at_, Vector3(s, s, s) * 0.96, c[3], 1.0, 0.0, b)
			for sd: float in [-1.0, 1.0]:
				p.box(at_ + b * Vector3(0, sd * s * 0.44, 0), Vector3(s * 1.03, s * 0.12, s * 1.03), (c[3] as Color) * 0.8, 0.0, 0.0, b)
		for k: int in 4:
			for i: int in 14:
				var a: float = TAU * i / 14.0
				var a2: float = TAU * (i + 1) / 14.0
				var rr: float = 0.36 - 0.03 * k
				var o := Vector3(1.3, DECK + 0.05 + k * 0.075, -2.5)
				p.rod(o + Vector3(cos(a), 0, sin(a)) * rr, o + Vector3(cos(a2), 0, sin(a2)) * rr, 0.042, 0.042, Color(0.6, 0.5, 0.38), 5)
		for c: Vector3 in [Vector3(-1.7, DECK, -3.2), Vector3(-1.15, DECK, -2.95)]:  # baskets, one with net floats in it
			for k: int in 5:
				p.rod(c + Vector3(0, k * 0.075, 0), c + Vector3(0, k * 0.075 + 0.07, 0), 0.17 + k * 0.014, 0.185 + k * 0.014, Color(0.62, 0.5, 0.36) * (1.0 if k % 2 == 0 else 0.85), 12)
			p.rod(c + Vector3(0, 0.3, 0), c + Vector3(0, 0.31, 0), 0.22, 0.0, Color(0.3, 0.25, 0.22), 12)
		for k: int in 7:
			var o := Vector3(-1.15 + 0.12 * cos(k * 2.4), DECK + 0.31 + 0.03 * (k % 3), -2.95 + 0.12 * sin(k * 2.4))
			p.rod(o, o + Vector3(0, 0.09, 0), 0.055, 0.035, [Color(0.8, 0.45, 0.28), Color(0.8, 0.74, 0.62)][k % 2], 7)
		p.box(Vector3(-2.7, DECK + 0.46, -7.2), Vector3(2.2, 0.07, 0.42), WOOD * 1.1, 1.0)
		for sd: float in [-0.9, 0.9]:
			p.box(Vector3(-2.7 + sd, DECK + 0.22, -7.2), Vector3(0.08, 0.44, 0.36), dark)
		p.rope(Vector3(RIGHT + 0.15, DECK + 0.45, -1.6), Vector3(4.2, 0.62, -4.2), 0.25, 0.025, Color(0.55, 0.47, 0.36))
		var from := Vector3(0.95, DECK + 0.03, -2.6)
		for i: int in range(1, 13):  # its loose end
			var to := Vector3(0.95 - i * 0.11, DECK + 0.03, -2.6 + 0.24 * sin(i * 0.62))
			p.rod(from, to, 0.032, 0.032, Color(0.6, 0.5, 0.38), 5)
			from = to
		_built(p)
		# A skiff tied up beside it.
		var s2 := Parts.new()
		s2.hull(4.6, 1.7, 0.55, 2.6, Color(0.24, 0.44, 0.45), Color(0.78, 0.72, 0.62), Color(0.42, 0.33, 0.27))
		for z: float in [-1.0, 0.5]:
			s2.box(Vector3(0, 0.56, z), Vector3(1.5, 0.06, 0.32), WOOD, 1.0)
		s2.rod(Vector3(-0.3, 0.62, -1.7), Vector3(0.1, 0.66, 1.5), 0.03, 0.03, Color(0.6, 0.48, 0.36), 5)
		_skiff = _built(s2)

	func _post(k: int) -> Vector3:
		return POST_A.lerp(POST_B, float(k) / (POSTS - 1))

	func _lamp_spot(k: int) -> Vector3:
		return _post(k) + Vector3(0.6, 2.3, 0)

	## Lantern glass (one for each post, then the lamps on the boats, the crane and the tower) and a soft
	## glow round each. Their brightness is set in tick().
	func _lanterns() -> void:
		var p := Parts.new()
		for k: int in POSTS:
			var o: Vector3 = _lamp_spot(k)
			p.rod(o + Vector3(0, 0.14, 0), o + Vector3(0, 0.3, 0), 0.012, 0.012, Color(0.1, 0.1, 0.1), 4)
			p.rod(o + Vector3(0, 0.12, 0), o + Vector3(0, 0.2, 0), 0.13, 0.03, Color(0.16, 0.15, 0.15), 8)
			p.box(o - Vector3(0, 0.15, 0), Vector3(0.2, 0.04, 0.2), Color(0.16, 0.15, 0.15), 0.0, 0.0, Basis(), true)
			for i: int in 4:
				var c := Vector3(0.085 if i % 2 == 0 else -0.085, 0, 0.085 if i < 2 else -0.085)
				p.rod(o + c - Vector3(0, 0.14, 0), o + c + Vector3(0, 0.13, 0), 0.01, 0.01, Color(0.16, 0.15, 0.15), 4)
		_built(p)
		var g := SphereMesh.new()
		g.radius = 0.1
		g.height = 0.27
		g.radial_segments = 10
		g.rings = 5
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.vertex_color_use_as_albedo = true
		_glass = _coloured(g, 14)
		_put(_hung(_glass, gm))
		var q := QuadMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.albedo_texture = _glow_dot()
		_halo = _coloured(q, 14)
		add_child(_hung(_halo, m))
		for z: float in [-5.5, -17.5]:
			var l := OmniLight3D.new()
			l.light_color = LAMP
			l.omni_range = 13.0
			l.omni_attenuation = 1.2
			l.light_energy = 0.0
			l.position = Vector3(_edge(z) + 1.4, DECK + 2.3, z)
			add_child(l)
			_dock_lights.append(l)

	func _coloured(mesh: Mesh, n: int) -> MultiMesh:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = n
		mm.custom_aabb = AABB(Vector3(-200, -5, -400), Vector3(400, 80, 420))
		return mm

	func _hung(mm: MultiMesh, m: Material) -> MultiMeshInstance3D:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	## A glow that is mostly in its middle.
	func _glow_dot() -> Texture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.3, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.17), Color(1, 1, 1, 0.04), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		return t

	const WALLS: Array[Color] = [Color(0.72, 0.66, 0.56), Color(0.32, 0.5, 0.5), Color(0.7, 0.42, 0.3), Color(0.62, 0.62, 0.6), Color(0.66, 0.54, 0.36)]
	const ROOFS: Array[Color] = [Color(0.42, 0.23, 0.2), Color(0.3, 0.27, 0.3), Color(0.36, 0.26, 0.24)]

	func _houses_right() -> void:
		var p := Parts.new()
		var list: Array = [[Vector3(25.5, 0, -40), -0.35, 6.4, 4.6, 2.7, 1.7], [Vector3(35, 0, -46), -0.75, 5.2, 4.2, 2.5, 1.2], [Vector3(27.5, 0, -57), -0.1, 6.0, 4.4, 2.6, 1.5],
			[Vector3(39, 0, -62), -0.5, 7.0, 4.8, 3.6, 1.6], [Vector3(50, 0, -84), -0.3, 6.0, 4.4, 2.6, 1.3]]
		for i: int in list.size():
			var h: Array = list[i]
			p.at = Transform3D(Basis(Vector3.UP, float(h[1])), h[0])
			p.stilt_house(h[2], h[3], h[4], WALLS[i % 5], ROOFS[i % 3], Color(0.7, 0.66, 0.58), h[5])
		# Walkways from porch to porch.
		p.at = Transform3D()
		for w: Array in [[Vector3(28.5, 1.75, -41.5), Vector3(33, 1.75, -44)], [Vector3(27, 1.75, -44), Vector3(27.5, 1.75, -53)], [Vector3(30.5, 1.75, -55), Vector3(36, 1.75, -58.5)]]:
			_walkway(p, w[0], w[1])
		_built(p)

	func _walkway(p: Parts, a: Vector3, b: Vector3) -> void:
		var d: Vector3 = b - a
		p.box((a + b) * 0.5, Vector3(1.3, 0.12, d.length() + 0.6), WOOD * 0.85, 1.0, 0.0, Basis(Vector3.UP, atan2(d.x, d.z)), true)
		var n: int = ceili(d.length() / 2.6)
		for i: int in n + 1:
			var f: Vector3 = a.lerp(b, float(i) / n)
			p.rod(Vector3(f.x, 0, f.z), f + Vector3(0, 0.9, 0), 0.09, 0.07, WOOD * 0.65, 5)

	func _houses_left() -> void:
		var p := Parts.new()
		p.at = Transform3D(Basis(Vector3.UP, 0.75), Vector3(-19.5, 0, -21.5))
		p.stilt_house(6.2, 4.6, 2.7, WALLS[1], ROOFS[0], Color(0.72, 0.68, 0.6), 1.7)
		p.at = Transform3D(Basis(Vector3.UP, 0.45), Vector3(-30, 0, -36))
		p.stilt_house(5.6, 4.4, 2.6, WALLS[0], ROOFS[1], Color(0.45, 0.5, 0.5), 1.4)
		p.at = Transform3D(Basis(Vector3.UP, 0.2), Vector3(-78, 0, -150))
		p.stilt_house(7.0, 4.8, 3.0, WALLS[3], ROOFS[2], Color(0.6, 0.6, 0.58), 1.5)
		p.at = Transform3D(Basis(Vector3.UP, 0.1), Vector3(-64, 0, -158))
		p.stilt_house(6.0, 4.8, 2.8, WALLS[4], ROOFS[0], Color(0.6, 0.6, 0.58), 1.5)
		p.at = Transform3D()
		_walkway(p, Vector3(-22, 1.75, -24), Vector3(-28, 1.75, -33))
		_built(p)

	const CRANE := Vector3(-19, 0, -92)

	## The Ferry Crane on its own raft, when it still worked: two legs, one long girder, a trolley.
	func _crane() -> void:
		var p := Parts.new()
		p.at = Transform3D(Basis(Vector3.UP, 0.4), CRANE)
		var main := Color(0.68, 0.38, 0.22)
		var frame := Color(0.34, 0.36, 0.38)
		p.box(Vector3(0, 0.62, 0), Vector3(19, 0.3, 13), WOOD, 1.0)
		for z: float in [-5.0, 0.0, 5.0]:
			p.rod(Vector3(-9.4, 0.25, z), Vector3(9.4, 0.25, z), 0.42, 0.42, Color(0.42, 0.3, 0.26), 8)
		for sd: float in [-1.0, 1.0]:
			p.box(Vector3(sd * 7.5, 1.3, 0), Vector3(1.0, 0.8, 5.8), frame)
			p.box(Vector3(sd * 7.5, 6.8, 0), Vector3(0.8, 10.6, 1.9), frame)
			for y: float in [2.2, 6.9, 11.6]:
				p.box(Vector3(sd * 7.5, y, 0), Vector3(0.95, 0.45, 2.1), main)
			p.box(Vector3(sd * 8.6, 13.0, 0), Vector3(0.6, 1.8, 1.7), frame)
		p.box(Vector3(0, 13.0, 0), Vector3(17.6, 1.6, 1.5), main, 0.0, 0.0, Basis(), true)
		p.box(Vector3(0, 14.75, -0.6), Vector3(15, 0.14, 0.14), frame, 0.0, 0.0, Basis(), true)
		for i: int in 9:
			p.rod(Vector3(-7.5 + i * 1.875, 13.8, -0.6), Vector3(-7.5 + i * 1.875, 14.75, -0.6), 0.04, 0.04, frame, 4)
		p.box(Vector3(2.1, 11.6, 0), Vector3(2.3, 0.9, 1.9), Color(0.8, 0.72, 0.58), 0.0, 0.0, Basis(), true)
		p.box(Vector3(-5.7, 11.3, 0.1), Vector3(1.5, 1.4, 1.7), main, 0.0, 0.0, Basis(), true)
		p.box(Vector3(-5.7, 11.3, 1.0), Vector3(1.2, 0.7, 0.1), Color(1.0, 0.78, 0.5), 0.0, 1.4)
		for x: float in [1.5, 2.7]:
			p.rod(Vector3(x, 11.2, 0), Vector3(x, 6.0, 0), 0.04, 0.04, Color(0.15, 0.15, 0.16), 4)
		p.box(Vector3(2.1, 5.8, 0), Vector3(3.2, 0.4, 1.4), frame, 0.0, 0.0, Basis(), true)
		p.box(Vector3(-3.6, 1.6, 2.5), Vector3(2.6, 1.7, 2.0), Color(0.3, 0.46, 0.46), 0.6)
		p.box(Vector3(-0.6, 1.4, 3.2), Vector3(1.8, 1.3, 1.6), Color(0.66, 0.5, 0.32), 0.6)
		_built(p)

	## Low islands: a pale beach, a dark crown. [middle, half length, half depth, height]
	const ISLES: Array = [[Vector3(41, 0, -58), 17.0, 11.0, 3.4], [Vector3(-39, 0, -44), 13.0, 10.0, 3.0], [Vector3(-74, 0, -170), 34.0, 15.0, 9.0], [Vector3(92, 0, -210), 46.0, 20.0, 14.0],
		[Vector3(18, 0, -332), 26.0, 14.0, 7.0], [Vector3(-190, 0, -470), 90.0, 30.0, 34.0], [Vector3(230, 0, -560), 120.0, 40.0, 46.0], [Vector3(30, 0, -760), 90.0, 30.0, 22.0]]

	func _isle_h(i: Array, x: float, z: float) -> float:
		var o: Vector3 = i[0]
		var q := Vector2((x - o.x) / float(i[1]), (z - o.z) / float(i[2]))
		var d: float = q.length() + 0.13 * sin(atan2(q.y, q.x) * 3.0 + o.x) + 0.05 * sin(atan2(q.y, q.x) * 7.0 + o.z)
		return float(i[3]) * (1.0 - smoothstep(0.0, 1.0, d)) * (0.75 + 0.35 * sin(x * 4.0 / float(i[1]) + o.z) * cos(z * 3.0 / float(i[2])))

	## One island; the last of them hangs up the whole lot as one mesh.
	func _isle(which: int) -> void:
		if which == 0:
			_heap = Parts.new()
		var p: Parts = _heap
		var i: Array = ISLES[which]
		var o: Vector3 = i[0]
		var first: int = p.v.size()
		var rings: int = 7
		var segs: int = 28
		for k: int in rings:
			for s: int in segs:
				var a: float = TAU * s / segs
				var u: float = float(k) / (rings - 1)
				var x: float = o.x + cos(a) * float(i[1]) * u * 1.12
				var z: float = o.z + sin(a) * float(i[2]) * u * 1.12
				var e: float = float(i[1]) * 0.05
				var y: float = _isle_h(i, x, z)
				var nn := Vector3(_isle_h(i, x - e, z) - _isle_h(i, x + e, z), 2.0 * e, _isle_h(i, x, z - e) - _isle_h(i, x, z + e)).normalized()
				var green: float = smoothstep(0.35, 0.9, y + r(-0.15, 0.15))
				p.vert(Vector3(x, y - 0.02, z), nn, Color(0.62, 0.54, 0.44).lerp(Color(0.2, 0.27, 0.19) * r(0.85, 1.15), green))
		for k: int in rings - 1:
			for s: int in segs:
				var q0: int = first + k * segs + s
				var q1: int = first + k * segs + (s + 1) % segs
				p.tri(q0, q1, q1 + segs)
				p.tri(q0, q1 + segs, q0 + segs)
		if which == ISLES.size() - 1:
			_built(p)
			_heap = null

	var _heap: Parts  # a mesh that takes more than one step

	func _palms() -> void:
		_leaf = VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.13, 0.2, 0.12), "leaf_b": Color(0.25, 0.27, 0.13), "stem": Color(0.22, 0.17, 0.14), "sway": 0.16, "sway_hz": 0.09, "glow": 0.7, "shine": 0.1})
		var crowns: Array[Transform3D] = []
		var trunks: Array[Transform3D] = []
		for n: int in 5:
			var i: Array = ISLES[n]
			var o: Vector3 = i[0]
			for k: int in [9, 7, 13, 16, 4][n]:
				var a: float = r(0, TAU)
				var d: float = sqrt(_rng.randf()) * 0.62
				var x: float = o.x + cos(a) * d * float(i[1])
				var z: float = o.z + sin(a) * d * float(i[2])
				var h: float = r(4.5, 8.5)
				var lean := Vector3(r(-0.22, 0.22), 1.0, r(-0.15, 0.15)).normalized()
				var b := Basis(Quaternion(Vector3.UP, lean))
				var foot := Vector3(x, _isle_h(i, x, z) - 0.2, z)
				trunks.append(Transform3D(b * Basis.from_scale(Vector3(0.14, h, 0.14)), foot))
				crowns.append(Transform3D(b * Basis(Vector3.UP, r(0, TAU)) * Basis.from_scale(Vector3.ONE * r(0.8, 1.15)), foot + lean * (h - 0.05)))
		_put(VisionKit.many(VisionKit.fern_crown(12, 2.9, 9, 11, 1.15), _leaf, crowns))
		_put(VisionKit.many(VisionKit.fern_trunk(), _leaf, trunks))

	func _bushes() -> void:
		var low: Array[Transform3D] = []
		for n: int in 5:
			var i: Array = ISLES[n]
			var o: Vector3 = i[0]
			for k: int in [34, 26, 40, 46, 10][n]:
				var a: float = r(0, TAU)
				var d: float = sqrt(_rng.randf()) * 0.75
				var x: float = o.x + cos(a) * d * float(i[1])
				var z: float = o.z + sin(a) * d * float(i[2])
				low.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1, 1.5, 1) * r(0.7, 1.6)), Vector3(x, _isle_h(i, x, z) - 0.1, z)))
		add_child(VisionKit.many(VisionKit.fern_crown(11, 1.5, 4, 6, 0.7), _leaf, low))

	## Broad and low, a deck to stand on at each end, one long lit cabin, the wheelhouse on top.
	func _ferry_hull() -> void:
		_heap = Parts.new()
		var p: Parts = _heap
		var cream := Color(0.8, 0.74, 0.64)
		var teal := Color(0.2, 0.42, 0.44)
		var rust := Color(0.7, 0.36, 0.22)
		var warm := Color(1.0, 0.78, 0.48)
		p.hull(25.0, 9.4, 1.5, 7.0, teal, rust, WOOD)
		p.box(Vector3(0, 2.75, -1.0), Vector3(6.8, 2.7, 14.0), cream, 0.5)
		p.box(Vector3(0, 4.2, -1.0), Vector3(8.6, 0.2, 16.4), teal, 0.0, 0.0, Basis(), true)
		for sd: float in [-1.0, 1.0]:
			for i: int in 8:
				p.box(Vector3(sd * 3.42, 3.0, -7.0 + i * 1.72), Vector3(0.06, 1.15, 1.25), warm, 0.0, 1.8)
				p.rod(Vector3(sd * 4.15, 1.4, -8.6 + i * 2.18), Vector3(sd * 4.15, 4.15, -8.6 + i * 2.18), 0.07, 0.07, cream, 5)
			p.box(Vector3(sd * 4.3, 2.3, -1.0), Vector3(0.07, 0.08, 21.0), cream)
			p.box(Vector3(sd * 4.3, 1.9, -1.0), Vector3(0.05, 0.05, 21.0), cream)
			for i: int in 12:  # small lamps along the eaves
				p.box(Vector3(sd * 4.36, 4.02, -8.9 + i * 1.44), Vector3(0.14, 0.14, 0.14), Color(1.0, 0.8, 0.5), 0.0, 3.0, Basis(), true)
				if i < 4:
					p.box(Vector3(sd * (0.6 + i * 1.1), 4.02, 7.26), Vector3(0.14, 0.14, 0.14), Color(1.0, 0.8, 0.5), 0.0, 3.0, Basis(), true)
			for e: float in [-1.0, 1.0]:
				p.box(Vector3(sd * 2.1, 3.0, -1.0 + e * 7.02), Vector3(1.4, 1.15, 0.06), warm, 0.0, 1.8)
		p.box(Vector3(0, 2.5, 6.03), Vector3(1.3, 2.1, 0.06), Color(1.0, 0.66, 0.36), 0.0, 1.2)

	func _ferry_top() -> void:
		var p: Parts = _heap
		var cream := Color(0.8, 0.74, 0.64)
		var rust := Color(0.7, 0.36, 0.22)
		# Wheelhouse, funnel, mast.
		p.box(Vector3(0, 5.3, 2.6), Vector3(3.8, 2.0, 3.0), cream, 0.3)
		p.box(Vector3(0, 6.4, 2.6), Vector3(4.6, 0.18, 3.8), rust, 0.0, 0.0, Basis(), true)
		p.box(Vector3(0, 5.55, 4.12), Vector3(3.2, 0.85, 0.06), Color(1.0, 0.7, 0.42), 0.0, 0.8)
		for x: float in [-0.55, 0.55]:
			p.box(Vector3(x, 5.55, 4.16), Vector3(0.1, 0.9, 0.06), cream)
		for sd: float in [-1.0, 1.0]:
			p.box(Vector3(sd * 1.92, 5.55, 2.7), Vector3(0.06, 0.85, 2.2), Color(1.0, 0.7, 0.42), 0.0, 0.8)
		p.rod(Vector3(0, 4.3, -4.2), Vector3(0, 7.6, -4.6), 0.62, 0.55, rust, 12)
		p.rod(Vector3(0, 7.0, -4.53), Vector3(0, 7.65, -4.61), 0.66, 0.64, Color(0.2, 0.2, 0.22), 12)
		p.rod(Vector3(0, 6.4, 2.0), Vector3(0, 10.0, 1.8), 0.07, 0.05, cream, 5)
		p.rod(Vector3(-1.2, 8.9, 1.85), Vector3(1.2, 8.9, 1.85), 0.04, 0.04, cream, 4)
		p.rope(Vector3(0, 9.9, 1.8), Vector3(0, 2.7, 11.6), 0.5, 0.025, Color(0.2, 0.2, 0.2), 8)
		p.rope(Vector3(0, 9.9, 1.8), Vector3(0, 4.4, -8.8), 0.5, 0.025, Color(0.2, 0.2, 0.2), 8)
		# The ramp it lets down at a dock, still up.
		p.box(Vector3(0, 2.0, 12.1), Vector3(4.6, 0.9, 0.16), WOOD * 0.9, 1.0, 0.0, Basis(Vector3.RIGHT, 0.25), true)
		# The bow wave: two thin pale folds.
		for sd: float in [-1.0, 1.0]:
			p.sheet([Vector3(sd * 2.6, 0.04, 12.3), Vector3(sd * 5.1, 0.26, 9.0), Vector3(sd * 6.6, 0.05, 2.0), Vector3(sd * 4.6, 0.04, 9.0)] as Array[Vector3], Color(0.72, 0.68, 0.7), 0.1)
		_ferry = _built(p)
		_heap = null
		var glow := OmniLight3D.new()  # its windows on its own deck and the water's edge
		glow.light_color = LAMP
		glow.light_energy = 5.0
		glow.omni_range = 9.0
		glow.position = Vector3(0, 3.6, 9.0)
		_ferry[0].add_child(glow)

	## Three of those coming home, at the rail.
	func _ferry_folk(k: int) -> void:
		var who := _settler([0, 1, 2][k], k + 1, k, k, 0.0, 0.01)
		who.position = Vector3(-1.9 + k * 1.5, 1.42, 9.6 - k * 0.4)
		_ferry[0].add_child(who)

	const TRAIL: Array = [
		# metres behind the ferry, to its side, size, sail
		[17.0, -15.0, 1.0], [33.0, -29.0, 1.1], [36.0, 14.0, 1.0], [54.0, -42.0, 1.15], [66.0, -20.0, 1.0]]

	func _small_boats() -> void:
		var p := Parts.new()
		var sail := Color(0.86, 0.72, 0.6)
		p.hull(6.4, 2.1, 0.75, 2.4, Color(0.46, 0.3, 0.24), Color(0.8, 0.72, 0.6), WOOD)
		p.rod(Vector3(0, 0.6, 0.6), Vector3(0, 8.0, 0.5), 0.07, 0.045, Color(0.5, 0.4, 0.32), 5)
		p.rod(Vector3(0, 1.45, 0.55), Vector3(0.75, 1.4, -2.9), 0.045, 0.04, Color(0.5, 0.4, 0.32), 5)
		# The mainsail, bellied a little, and a jib.
		for k: int in 5:
			var a: float = k / 5.0
			var b: float = (k + 1) / 5.0
			p.sheet([_leech(a, 0.0), _leech(a, 0.5), _leech(b, 0.5), _leech(b, 0.0)] as Array[Vector3], sail, 0.16)
			p.sheet([_leech(a, 0.5), _leech(a, 1.0), _leech(b, 1.0), _leech(b, 0.5)] as Array[Vector3], sail * 0.95, 0.13)
		p.sheet([Vector3(0, 6.4, 0.62), Vector3(0.3, 1.3, 0.75), Vector3(0.05, 1.05, 3.1)] as Array[Vector3], sail * 0.96, 0.14)
		p.loft([[Vector3(-0.3, 0.8, -1.9), 0.2, 0.16], [Vector3(-0.3, 1.2, -1.9), 0.2, 0.15], [Vector3(-0.3, 1.45, -1.9), 0.09, 0.09], [Vector3(-0.3, 1.65, -1.88), 0.1, 0.1]], Vector3.RIGHT, 7, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.2, 0.22, 0.27), true)
		var xfs: Array[Transform3D] = []
		for i: int in TRAIL.size():
			xfs.append(Transform3D())
		var mi := VisionKit.many(p.mesh(), _paint, xfs)
		_boats = mi.multimesh
		_boats.custom_aabb = AABB(Vector3(-100, -1, -300), Vector3(250, 14, 300))
		_put(mi)

	## A point on the mainsail: u up the mast, w out to its free edge.
	func _leech(u: float, w: float) -> Vector3:
		var foot := Vector3(0.75, 1.55, -2.85)
		var mast := Vector3(0, lerpf(1.55, 7.8, u), 0.52)
		var free: Vector3 = foot.lerp(Vector3(0, 7.8, 0.45), u)
		return mast.lerp(free, w) + Vector3(0.45 * sin(PI * w) * sin(PI * (u * 0.8 + 0.1)), 0, 0)

	const COATS: Array[Color] = [Color(0.55, 0.3, 0.24), Color(0.28, 0.38, 0.48), Color(0.62, 0.52, 0.38), Color(0.3, 0.42, 0.38), Color(0.6, 0.56, 0.5)]
	const HAIR: Array[Color] = [Color(0.2, 0.15, 0.12), Color(0.34, 0.24, 0.16), Color(0.5, 0.48, 0.45)]

	## One Settler; the white instance colour lets the painted clothes through on every renderer.
	func _settler(kind: int, coat: int, low: int, hair: int, arm: float, sway: float) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = VisionKit.settler(kind, COATS[coat], COATS[low] * 0.7, HAIR[hair], arm)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color.WHITE)
		mm.set_instance_custom_data(0, Color(r(0, 6), 0.0, sway, 0.0))
		mm.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
		if _cloth == null:
			_cloth = VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 1.7, "back": Color(1, 1, 1), "mottle": 0.0, "rough": 0.9, "rim": 1.6})
		return _hung(mm, _cloth)

	var _cloth: ShaderMaterial

	## Waiting at the edge, their backs to us: [kind, coat, trousers or skirt, hair, place, turn]
	const WAITING: Array = [[1, 0, 2, 0, Vector3(0.85, 0, -7.5), -0.25], [2, 2, 1, 1, Vector3(0.3, 0, -7.6), -0.4], [0, 1, 3, 2, Vector3(-1.05, 0, -7.9), -0.3],
		[3, 4, 1, 2, Vector3(-2.35, -0.38, -7.2), -0.1], [1, 3, 4, 1, Vector3(-3.15, 0, -8.0), -0.7]]

	func _wait(k: int) -> void:
		var w: Array = WAITING[k]
		var who := _settler(w[0], w[1], w[2], w[3], 0.0, 0.012)
		who.transform = Transform3D(Basis(Vector3.UP, PI + float(w[5])), (w[4] as Vector3) + Vector3(0, DECK, 0))
		add_child(who)

	## The one with the lights: a long pole with a small flame on its end.
	func _lamplighter() -> void:
		_walker = _put(_settler(0, 2, 1, 0, 0.45, 0.0))
		var p := Parts.new()
		p.rod(Vector3(0, -0.45, 0), Vector3(0, 1.75, 0), 0.018, 0.014, Color(0.5, 0.4, 0.3), 5)
		p.box(Vector3(0, 1.78, 0), Vector3(0.05, 0.08, 0.05), Color(1.0, 0.75, 0.45), 0.0, 3.0)
		_pole = _built(p)

	func _light_tower() -> void:
		var p := Parts.new()
		p.at = Transform3D(Basis(), TOWER + Vector3(0, 5.5, 0))
		var white := Color(0.74, 0.7, 0.68)
		p.rod(Vector3(0, -1, 0), Vector3(0, 13, 0), 3.3, 2.7, white, 14)
		p.rod(Vector3(0, 13, 0), Vector3(0, 18, 0), 2.7, 2.45, Color(0.6, 0.26, 0.22), 14)
		p.rod(Vector3(0, 18, 0), Vector3(0, 25, 0), 2.45, 2.1, white, 14)
		p.rod(Vector3(0, 25, 0), Vector3(0, 25.6, 0), 3.2, 3.2, Color(0.25, 0.25, 0.28), 14)
		p.rod(Vector3(0, 25.6, 0), Vector3(0, 28.4, 0), 1.6, 1.6, Color(1.0, 0.85, 0.6), 12, 1.6)
		p.rod(Vector3(0, 28.4, 0), Vector3(0, 30.6, 0), 2.3, 0.2, Color(0.5, 0.22, 0.2), 14)
		p.box(Vector3(9, 0.6, 1), Vector3(7, 3.4, 5), white)
		p.box(Vector3(9, 2.9, 1), Vector3(7.8, 1.2, 5.8), Color(0.5, 0.22, 0.2))
		p.box(Vector3(8, 0.8, 3.55), Vector3(1.6, 1.4, 0.1), Color(1.0, 0.78, 0.48), 0.0, 1.8)
		_built(p)
		# Two long soft fans of light, thinner than the air they are in.
		var s := VisionKit.Soup.new()
		for sd: float in [-1.0, 1.0]:
			for q: int in 2:
				var w: Vector3 = Vector3.UP if q == 0 else Vector3.BACK
				var last: Array[int] = []
				for k: int in 9:
					var u: float = k / 8.0
					var bright: float = pow(1.0 - u, 1.8) * smoothstep(0.0, 0.06, u + 0.02)
					var mid := Vector3(sd * (2.0 + u * 150.0), 0, 0)
					var hw: float = 0.9 + u * 9.0
					var row: Array[int] = [s.vert(mid - w * hw, w, Color(0, 0, 0)), s.vert(mid, w, Color(bright, bright * 0.85, bright * 0.62)), s.vert(mid + w * hw, w, Color(0, 0, 0))]
					if k > 0:
						for e: int in 2:
							s.tri(last[e], last[e + 1], row[e + 1])
							s.tri(last[e], row[e + 1], row[e])
					last = row
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.albedo_color = Color(0.3, 0.3, 0.3)
		_beam = VisionKit.node(s.mesh(), m, TOWER + Vector3(0, 32.5, 0))
		add_child(_beam)

	func _birds() -> void:
		var m := ShaderMaterial.new()
		m.shader = load(GULLS) as Shader
		var coats := PackedVector3Array()
		for i: int in 8:
			coats.append(Vector3(0.75, 0.7, 0.72))
		m.set_shader_parameter("coats", coats)
		FaunaModels.dress(m, FaunaModels.mesh("gull_fly"))
		m.set_shader_parameter("look_tint", Vector3(0.75, 0.7, 0.72))
		m.set_shader_parameter("look_amt", 0.4)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 9:
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var mi := VisionKit.many(FaunaModels.mesh("gull_fly"), m, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-120, 0, -200), Vector3(260, 60, 200))
		_gulls = mi.multimesh
		add_child(mi)

	# --- Moving it ---

	## How bright lantern k burns.
	func _burn(k: int, t: float) -> float:
		return smoothstep(0.0, 1.6, t - lit_at(k)) * (0.94 + 0.06 * sin(t * 2.3 + k * 1.7))

	func _ferry_at(t: float) -> Vector3:
		var u: float = clampf(t / 20.0, -1.0, 1.1)
		return FERRY_A.lerp(FERRY_B, u * (1.22 - 0.22 * u))

	func _lamp(i: int, p: Vector3, bright: float, col: Color, glass: float, halo: float, path: float) -> void:
		_glass.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * glass), p))
		_glass.set_instance_color(i, Color(0.05, 0.05, 0.06).lerp(Color(col.r * 3.0, col.g * 3.0, col.b * 3.0), clampf(bright, 0.0, 1.0)))
		_halo.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * halo), p))
		_halo.set_instance_color(i, Color(col.r * bright, col.g * bright, col.b * bright))
		_at[i] = Vector4(p.x, p.y, p.z, bright * path)

	var _at: Array[Vector4] = []
	var _paths_set: bool = false

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(2.5, 1.3, u), lerpf(3.75, 3.45, u), lerpf(6.6, 4.4, u)), Vector3(lerpf(1.4, 2.2, u), 1.5, -40.0), 46.0)
		if _gulls == null:  # still being built
			return
		# The day goes: a little less light in the sky every second.
		var dusk: float = t / 20.0
		for m: ShaderMaterial in _skies:
			m.set_shader_parameter("sky_top", Color(0.13, 0.22, 0.38).lerp(Color(0.08, 0.14, 0.29), dusk))
			m.set_shader_parameter("sky_mid", Color(0.44, 0.42, 0.55).lerp(Color(0.34, 0.33, 0.49), dusk))
			m.set_shader_parameter("sky_low", Color(0.98, 0.6, 0.44).lerp(Color(0.86, 0.48, 0.38), dusk))
		ambient(Color(0.46, 0.5, 0.72), lerpf(0.8, 0.62, dusk))
		_sea.set_shader_parameter("now", t)
		if _at.is_empty():
			_at.resize(14)
		# The ferry and the boats behind it.
		var f: Vector3 = _ferry_at(t)
		var way: Vector3 = (FERRY_B - FERRY_A).normalized()
		var side := Vector3(way.z, 0, -way.x)
		var face := Basis(Vector3.UP, atan2(way.x, way.z))
		var fx := Transform3D(face * Basis(Vector3.BACK, 0.006 * sin(t * 0.7)) * Basis(Vector3.RIGHT, 0.004 * sin(t * 0.55)), f)
		for n: Node3D in _ferry:
			n.transform = fx
		for i: int in TRAIL.size():
			var b: Array = TRAIL[i]
			var p: Vector3 = _ferry_at(t * 0.92) - way * float(b[0]) + side * (float(b[1]) + 0.8 * sin(t * 0.13 + i))
			var bx := Transform3D((Basis(Vector3.UP, atan2(way.x, way.z) + 0.12 * sin(i * 2.1 + t * 0.1)) * Basis(Vector3.BACK, -0.05 + 0.025 * sin(t * 0.8 + i * 1.9))).scaled(Vector3.ONE * float(b[2])), p)
			_boats.set_instance_transform(i, bx)
		for n: Node3D in _skiff:
			n.transform = Transform3D(Basis(Vector3.UP, 0.12 + 0.03 * sin(t * 0.31)) * Basis(Vector3.BACK, 0.03 * sin(t * 0.9)), Vector3(4.15, 0.02 * sin(t * 0.8), -6.4))
		# The walk along the posts: slow at each one, the pole up to its lantern.
		var x: float = (t - lit_at(0)) / EVERY
		if x > POSTS - 1.0:  # and there it stays, at the last one
			x = POSTS - 1.0 + 0.25 * tanh((x - POSTS + 1.0) * 4.0)
		var step_: float = x - 0.12 * sin(TAU * x)
		var walk: float = 1.0 - 0.75 * cos(TAU * x)
		var gap: Vector3 = (POST_B - POST_A) / (POSTS - 1)
		var foot: Vector3 = POST_A + gap * step_ + Vector3(1.15, 0, 0.55)
		var turn: float = atan2(gap.x, gap.z)
		var reach: float = pow(0.5 + 0.5 * cos(TAU * x), 2.0)
		for n: Node3D in _walker:
			n.transform = Transform3D(Basis(Vector3.UP, turn), foot)
		(_walker[0] as MultiMeshInstance3D).multimesh.set_instance_custom_data(0, Color(step_ * gap.length() * 4.6, 0.3 * clampf(walk, 0.15, 1.0), 0.0, 0.0))
		var hand: Vector3 = foot + Basis(Vector3.UP, turn) * Vector3(0.22, 1.32, 0.3)
		var aim: Vector3 = (_post(clampi(roundi(x), 0, POSTS - 1)) + Vector3(0.6, 2.12, 0.12) - hand).normalized()
		var tip: Vector3 = Vector3(0.05, 1.0, -0.12).normalized().slerp(aim, reach)
		for n: Node3D in _pole:
			n.transform = Transform3D(Basis(Quaternion(Vector3.UP, tip)), hand)
		# Every lamp: its glass, its glow, its path on the water.
		var warm: float = 0.0
		var out: float = 0.0
		for k: int in POSTS:
			var b: float = _burn(k, t)
			_lamp(k, _lamp_spot(k), b, LAMP, 1.0, 2.8, 0.9)
			warm += b if k < 3 else 0.0
			out += b if k >= 2 else 0.0
		_dock_lights[0].light_energy = 2.0 * warm
		_dock_lights[1].light_energy = 1.1 * out
		_lamp(7, fx * Vector3(0, 8.9, 1.9), 1.0, Color(1.0, 0.86, 0.66), 1.6, 3.4, 0.5)
		_lamp(8, fx * Vector3(-3.4, 3.0, 5.0), 0.7, LAMP, 0.01, 6.0, 0.8)
		_lamp(9, fx * Vector3(3.4, 3.0, -1.0), 0.7, LAMP, 0.01, 6.0, 0.8)
		for i: int in 2:  # the two nearest boats carry a lantern
			_lamp(10 + i, _boats.get_instance_transform(i) * Vector3(0, 2.0, -3.0), 0.8, LAMP, 1.3, 2.2, 0.6)
		_lamp(12, CRANE + Vector3(0, 14.5, 0) + Basis(Vector3.UP, 0.4) * Vector3(8.6, 0, 0), 0.7, Color(1.0, 0.5, 0.36), 1.6, 3.0, 0.35)
		# The light on the far island turns once in 18 seconds; a little brighter when it looks this way.
		var a: float = TAU * t / 18.0 + 0.5
		_beam.rotation.y = a
		var look: float = pow(absf(sin(a)), 6.0)
		_lamp(13, TOWER + Vector3(0, 32.5, 1.8), 0.75 + 0.25 * look, Color(1.0, 0.88, 0.66), 10.0, 16.0 + 8.0 * look, 0.5)
		_sea.set_shader_parameter("lamp_at", _at)
		if not _paths_set:
			_paths_set = true
			var cols: Array[Vector4] = []
			for i: int in 14:
				var c: Color = Color(1.0, 0.55, 0.22) if i != 13 else Color(1.0, 0.75, 0.45)
				cols.append(Vector4(c.r, c.g, c.b, 0.011 if i < POSTS else [0.006, 0.02, 0.02, 0.005, 0.005, 0.005, 0.005][i - POSTS]))
			_sea.set_shader_parameter("lamp_col", cols)
		# Gulls going home, in no hurry.
		for i: int in 9:
			var s: float = t * (0.1 + 0.008 * (i % 3)) + i * 0.83
			var c := Vector3(-4.0 + 9.0 * sin(i * 2.4), 13.0 + 1.6 * (i % 4), -62.0 - 5.0 * (i % 5))
			var rr: float = 15.0 + 2.6 * (i % 4)
			var p: Vector3 = c + Vector3(cos(s) * rr * 1.6, 1.4 * sin(s * 1.7 + i), sin(s) * rr * 0.7) + Vector3(t * 0.5, 0, 0)
			var v := Vector3(-sin(s) * rr * 1.6, 0, cos(s) * rr * 0.7).normalized()
			var flap: float = smoothstep(-0.2, 0.5, sin(t * 0.5 + i * 2.2))
			_gulls.set_instance_transform(i, Transform3D((Basis.looking_at(-v, Vector3.UP) * Basis(Vector3.BACK, -0.28)).scaled(Vector3.ONE * 2.0), p))
			_gulls.set_instance_custom_data(i, Color(t * 5.5 + i * 1.9, 0.08 + 0.4 * flap, floorf(2.0 * 50.0) + 0.4 * 0.99, float(i % 3) * 2.0 + 0.6))
