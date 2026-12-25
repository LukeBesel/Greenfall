extends RefCounted
## "The bell in the fog": the Bell Moorings on Tidewell, when the bell buoy still brought the boats home.
## A small boat in white fog. The oar rests, they listen, a child points: there. The buoy grows dark out
## of the fog and rocks its bell, the fog turns to gold, and other boats come from all sides to the same
## sound, with the houses behind it.

const Ferry := preload("res://story/visions/tidewell_ferry.gd")  # its building parts: hulls, stilt houses
const PAINT := "res://art/shaders/visions/tidewell_ferry_paint.gdshader"
const DOME := "res://art/shaders/visions/tidewell_bell_dome.gdshader"
const WATER := "res://art/shaders/visions/tidewell_bell_water.gdshader"
const GULLS := "res://art/shaders/fauna.gdshader"

const BEDS: Array = [["tidewell_bell_toll", -5.0, false], ["tidewell_bell_boat", -9.0, false], ["v_wind", -22.0, true]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	return PackedStringArray([PAINT, DOME, WATER, GULLS, VisionKit.SHAFT, FaunaModels.SKIN % "gull_fly",
		"res://art/models/fauna/gull_fly_skin_col.png", "res://art/models/fauna/gull_fly_skin_nrm.png"])


# --- Sound ------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"tidewell_bell_toll": return StorySfx.wav(_tolls())
		"tidewell_bell_boat": return StorySfx.wav(_boat(rng))
	return null


## The great bell each time the buoy has rocked over: far and soft at first, then nearer and brighter.
static func _tolls() -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var k: int = 0
	var t: float = Set.FIRST
	while t < 19.5:
		var near: float = smoothstep(0.0, 17.0, t)
		_toll(b, t, lerpf(0.055, 0.15, near) * (1.0 if k % 2 == 0 else 0.82), near, 7)
		_toll(b, t + 0.62, lerpf(0.02, 0.012, near), 0.0, 2)  # its echo from the fog
		t += Set.EVERY
		k += 1
	return b


## One stroke: the first `count` tones of the bell, each fading by itself. The far bell has no bright ones.
static func _toll(b: PackedFloat32Array, at: float, amp: float, near: float, count: int) -> void:
	var from: int = int(at * StorySfx.RATE)
	var tones: Array = [[116.5, 0.55, 0.5], [233.1, 0.8, 0.75], [277.2, 0.42, 1.1], [349.2, 0.2, 1.5], [466.2, 0.5 * (0.35 + 0.65 * near), 1.6], [622.0, 0.24 * near, 2.6], [932.0, 0.12 * near, 4.0]]
	var sharp: float = lerpf(60.0, 260.0, near) / StorySfx.RATE
	for k: int in count:
		var turn: float = TAU * float(tones[k][0]) / StorySfx.RATE
		var gain: float = float(tones[k][1]) * amp
		var fade: float = float(tones[k][2]) / StorySfx.RATE
		var n: int = int(minf(3.6 / float(tones[k][2]), 3.4) * StorySfx.RATE)
		for i: int in mini(n, b.size() - from):
			b[from + i] += sin(turn * i) * exp(-fade * i) * minf(sharp * i, 1.0) * (1.0 - float(i) / n) * gain


## Water along the planks, the oar in its notch, drops from it while they listen, and gulls at the end.
static func _boat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var a: float = 0.0
	var c: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.07
		c += (a - c) * 0.012
		b[i] = (a - c) * (0.11 + 0.06 * sin(TAU * t / 4.1) + 0.03 * sin(TAU * t / 1.7))
	var way: PackedVector4Array = Set.way()
	for i: int in range(1, way.size()):
		if floorf(way[i].w / PI) > floorf(way[i - 1].w / PI):
			_swish(b, rng, i * Set.WAY_DT, 0.55, 0.1)
			StorySfx._v_call(b, i * Set.WAY_DT + 0.05, 0.16, [142.0, 168.0, 151.0], 0.02, 0.8, 0.09)
	for k: int in 9:
		var f: float = rng.randf_range(900.0, 1500.0)
		StorySfx._v_call(b, 3.0 + k * 0.36 + rng.randf_range(-0.08, 0.08), 0.07, [f, f * 1.5], 0.014 * (1.0 - k * 0.07), 0.1, 0.12)
	for g: Array in [[13.1, 0.5], [13.6, 0.4], [16.4, 0.9], [16.9, 0.8], [18.7, 0.6]]:
		StorySfx._v_call(b, float(g[0]), 0.4, [840.0, 1180.0, 990.0, 770.0], 0.016 * float(g[1]), 0.6, 0.3)
	return b


static func _swish(b: PackedFloat32Array, rng: RandomNumberGenerator, at: float, dur: float, amp: float) -> void:
	var from: int = int(at * StorySfx.RATE)
	var n: int = int(dur * StorySfx.RATE)
	var lo: float = 0.0
	var bp: float = 0.0
	for i: int in mini(n, b.size() - from):
		var u: float = float(i) / n
		var g: float = TAU * lerpf(360.0, 760.0, sin(PI * u)) / StorySfx.RATE
		lo += g * bp
		bp += g * (rng.randf_range(-1.0, 1.0) - lo - 0.9 * bp)
		b[from + i] += bp * pow(sin(PI * u), 1.7) * amp


# --- The set ----------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const FIRST: float = 2.0        # when the bell is heard first
	const EVERY: float = 3.2        # and again: half of the buoy's slow rocking
	const WAY_DT: float = 0.05
	const SUN := Vector3(-0.33, 0.18, -1.0)
	const GOLD := Color(1.0, 0.82, 0.55)
	const LAMP := Color(1.0, 0.72, 0.4)
	const BUOY := Vector3(4.6, 0.0, -30.0)
	const BUOY_SIZE: float = 1.7
	const WOOD := Color(0.56, 0.48, 0.4)
	const SHOULDER := Vector3(0.2, 1.38, 0.0)   # of VisionKit.settler
	# In the boat, bow towards +z: where the oar rests, where the hands are, who sits and stands where.
	const NOTCH := Vector3(-0.12, 0.68, -2.2)
	const GRIP := Vector3(0.0, 1.38, -1.0)
	const ADULT := Vector3(0.36, 0.5, -1.35)
	const CHILD := Vector3(-0.12, 0.2, 0.72)
	const CHILD_SIZE: float = 0.68
	const BOW_LAMP := Vector3(0.0, 1.72, 1.95)  # over the child's cap, seen from the stern
	# The other boats: where each is when the picture ends, how it heads, how fast it comes.
	const OTHERS: Array = [[Vector2(-3.2, -33.0), Vector2(0.95, 0.25), 0.75], [Vector2(12.0, -33.0), Vector2(-0.9, 0.35), 0.7], [Vector2(15.5, -47.0), Vector2(-0.95, 0.3), 0.8], [Vector2(-10.0, -46.0), Vector2(0.95, 0.3), 0.8]]

	var _way: PackedVector4Array
	var _airs: Array[ShaderMaterial] = []
	var _paint: ShaderMaterial
	var _twin: Node3D                  # the same set upside down under the water: its mirror image
	var _boats: Array[Node3D] = []     # ours, and its mirror image; the same order in the next three
	var _oars: Array[Node3D] = []
	var _grown: Array[Node3D] = []
	var _small: Array[Node3D] = []
	var _arms: Array[Node3D] = []      # four for each boat: the adult's two, the child's two
	var _buoys: Array[Node3D] = []
	var _claps: Array[Node3D] = []
	var _floats: Array[Dictionary] = []
	var _others: MultiMesh
	var _halo: MultiMesh
	var _gulls: MultiMesh
	var _mist: Array[ShaderMaterial] = []

	func _init() -> void:
		super()
		_rng.seed = 233
		cam.near = 0.2
		light_from(SUN, GOLD, 0.15)
		sun.shadow_enabled = false  # there are no shadows in fog
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 1.05
		env.glow_intensity = 0.55
		env.glow_hdr_threshold = 1.15
		_way = way()
		_paint = VisionKit.mat(PAINT, {"sheen": Color(0.86, 0.84, 0.76)})
		_twin = Node3D.new()
		_twin.scale = Vector3(1, -1, 1)
		add_child(_twin)
		for i: int in 2:
			var n := Node3D.new()
			(self as Node3D if i == 0 else _twin).add_child(n)
			_boats.append(n)

	func steps() -> Array[Callable]:
		return [_dome, _water, _hull, _oar, _adult, _child, _bell, _moorings, _homes.bind(0), _homes.bind(1), _homes.bind(2), _jetty, _visitors, _lights, _birds, _banks, _hills]

	# --- Where the boat is ---

	## How far the oar rests, 0..1: they have heard something.
	static func rest(t: float) -> float:
		return smoothstep(2.3, 3.3, t) * (1.0 - smoothstep(6.1, 7.2, t))

	## The boat every WAY_DT seconds: x, z, which way it heads (0 is -z, right is more), how far the oar has swung.
	static func way() -> PackedVector4Array:
		var out := PackedVector4Array()
		var p := Vector2(-0.6, 0.0)
		var swing: float = 0.0
		for i: int in int(20.0 / WAY_DT) + 1:
			var t: float = i * WAY_DT
			var head: float = -0.16 + 0.34 * smoothstep(6.3, 10.5, t)
			out.append(Vector4(p.x, p.y, head, swing))
			var on: float = 1.0 - rest(t)
			p += Vector2(sin(head), -cos(head)) * (0.22 + 0.83 * on) * WAY_DT
			swing += TAU * 0.52 * on * WAY_DT
		return out

	func _boat_at(t: float) -> Vector4:
		var x: float = clampf(t / WAY_DT, 0.0, _way.size() - 1.001)
		var p: Vector4 = _way[int(x)].lerp(_way[int(x) + 1], x - floorf(x))
		if calm:  # with reduced motion the boat, and the eye behind it, hardly travel
			var mid: Vector4 = _way[floori(_way.size() * 0.55)]
			p.x = lerpf(mid.x, p.x, 0.3)
			p.y = lerpf(mid.y, p.y, 0.3)
		return p

	## The way the buoy leans, -1..1. The bell is struck each time it is right over.
	static func rock(t: float) -> float:
		return cos(PI * (t - FIRST) / EVERY)

	# --- Fog and water ---

	func _dome() -> void:
		var m := VisionKit.mat(DOME, {"sun_at": SUN, "gold": GOLD})
		_airs.append(m)
		add_child(VisionKit.dome(m))

	func _water() -> void:
		var m := VisionKit.mat(WATER, {"sun_at": SUN, "gold": GOLD, "bell": Vector2(BUOY.x, BUOY.z)})
		m.render_priority = -10  # under the mist and every glow
		_airs.append(m)
		var q := PlaneMesh.new()
		q.size = Vector2(2400, 2400)
		add_child(VisionKit.node(q, m))

	## Adds a part, and its mirror image under the water.
	func _put(n: Node3D) -> Array[Node3D]:
		var m: Node3D = n.duplicate() as Node3D
		add_child(n)
		_twin.add_child(m)
		return [n, m]

	func _built(p: Ferry.Parts) -> Array[Node3D]:
		return _put(VisionKit.node(p.mesh(), _paint))

	static func _disc(p: Ferry.Parts, y: float, r0: float, col: Color, n: int = 18) -> void:
		var pts: Array[Vector3] = []
		for i: int in n:
			pts.append(Vector3(cos(TAU * i / n) * r0, y, sin(TAU * i / n) * r0))
		p.sheet(pts, col)

	# --- Our boat ---

	## The same part in the boat and in its mirror image.
	func _aboard(mesh: Mesh, into: Array[Node3D]) -> Array[Node3D]:
		var out: Array[Node3D] = []
		for n: Node3D in into:
			var mi := VisionKit.node(mesh, _paint)
			n.add_child(mi)
			out.append(mi)
		return out

	func _hull() -> void:
		var p := Ferry.Parts.new()
		p.hull(4.6, 1.7, 0.56, 2.6, Color(0.3, 0.47, 0.5), Color(0.86, 0.8, 0.68), Color(0.48, 0.39, 0.31))
		for z: float in [-0.45, 0.72]:
			p.box(Vector3(0, 0.77, z), Vector3(1.46, 0.06, 0.3), WOOD, 1.0, 0.0, Basis(), true)
		p.box(Vector3(-0.12, 0.62, -2.18), Vector3(0.34, 0.1, 0.12), WOOD * 0.85)  # the notch for the oar
		# A coil of rope, a basket of floats, and a lantern on its post in the bow.
		for k: int in 3:
			for i: int in 12:
				var a: float = TAU * i / 12.0
				var a2: float = TAU * (i + 1) / 12.0
				var o := Vector3(0.36, 0.55 + k * 0.06, 0.12)
				p.rod(o + Vector3(cos(a), 0, sin(a)) * 0.2, o + Vector3(cos(a2), 0, sin(a2)) * 0.2, 0.034, 0.034, Color(0.66, 0.56, 0.42), 5)
		for k: int in 4:
			p.rod(Vector3(-0.38, 0.5 + k * 0.07, 0.05), Vector3(-0.38, 0.565 + k * 0.07, 0.05), 0.17 + k * 0.012, 0.18 + k * 0.012, Color(0.64, 0.52, 0.38) * (1.0 if k % 2 == 0 else 0.85), 12)
		for k: int in 6:
			var f := Vector3(-0.38 + 0.09 * cos(k * 2.4), 0.77 + 0.02 * (k % 3), 0.05 + 0.09 * sin(k * 2.4))
			p.rod(f, f + Vector3(0, 0.08, 0), 0.055, 0.03, Color(0.82, 0.42, 0.26) if k % 2 == 0 else Color(0.88, 0.83, 0.72), 7)
		p.rod(Vector3(0, 0.55, 1.95), BOW_LAMP - Vector3(0, 0.1, 0), 0.03, 0.025, WOOD * 0.8, 6)
		p.box(BOW_LAMP - Vector3(0, 0.1, 0), Vector3(0.16, 0.03, 0.16), Color(0.2, 0.19, 0.18), 0.0, 0.0, Basis(), true)
		p.box(BOW_LAMP, Vector3(0.1, 0.16, 0.1), LAMP, 0.0, 2.2)
		p.rod(BOW_LAMP + Vector3(0, 0.08, 0), BOW_LAMP + Vector3(0, 0.17, 0), 0.1, 0.02, Color(0.2, 0.19, 0.18), 8)
		_aboard(p.mesh(), _boats)

	## One long oar over the stern. What of it is under water is not in the mirror.
	func _oar() -> void:
		var up: float = GRIP.distance_to(NOTCH)
		var wet: float = -up * NOTCH.y / (GRIP.y - NOTCH.y)  # along it, where the water begins
		var p := Ferry.Parts.new()
		p.rod(Vector3(0, 0, wet), Vector3(0, 0, up + 0.12), 0.028, 0.024, Color(0.68, 0.56, 0.42), 7)
		_oars = _aboard(p.mesh(), _boats)
		var low := Ferry.Parts.new()
		low.rod(Vector3(0, 0, wet - 0.35), Vector3(0, 0, wet), 0.03, 0.028, Color(0.68, 0.56, 0.42), 7)
		low.box(Vector3(0, 0, wet - 0.75), Vector3(0.03, 0.17, 0.85), Color(0.68, 0.56, 0.42), 0.0, 0.0, Basis(), true)
		_oars[0].add_child(VisionKit.node(low.mesh(), _paint))

	## A settler taken apart, so that the arms can do something: which 0 the body, 3 and 4 the arms, their
	## shoulder at the middle. The paint shader reads both UVs, so they start empty.
	func _limb(who: Array, which: int, off: Vector3) -> Ferry.Parts:
		var v: PackedVector3Array = who[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = who[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = who[Mesh.ARRAY_COLOR]
		var limb: PackedVector2Array = who[Mesh.ARRAY_TEX_UV2]
		var out := Ferry.Parts.new()
		var seen: Dictionary = {}
		for i: int in (who[Mesh.ARRAY_INDEX] as PackedInt32Array):
			var own: int = roundi(limb[i].x)
			if (own if own >= 3 else 0) != which:
				continue
			if not seen.has(i):
				seen[i] = out.vert(v[i] - off, nr[i], c[i])
			out.idx.append(int(seen[i]))
		return out

	func _person(kind: int, coat: Color, low: Color, hair: Color, hat: Callable, into: Array[Node3D]) -> void:
		var who: Array = VisionKit.settler(kind, coat, low, hair).surface_get_arrays(0)
		var body: Ferry.Parts = _limb(who, 0, Vector3.ZERO)
		hat.call(body)
		_aboard(body.mesh(), into)
		for sd: float in [1.0, -1.0]:
			_arms.append_array(_aboard(_limb(who, 3 if sd > 0.0 else 4, Vector3(SHOULDER.x * sd, SHOULDER.y, 0.0)).mesh(), into))

	func _roots(at_: Vector3, size: float) -> Array[Node3D]:
		var out: Array[Node3D] = []
		for n: Node3D in _boats:
			var root := Node3D.new()
			root.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at_)
			n.add_child(root)
			out.append(root)
		return out

	func _adult() -> void:
		_grown = _roots(ADULT, 1.0)
		_person(0, Color(0.72, 0.56, 0.3), Color(0.24, 0.27, 0.33), Color(0.24, 0.17, 0.12), func(p: Ferry.Parts) -> void:
			var straw := Color(0.8, 0.68, 0.45)  # a straw hat
			p.rod(Vector3(0, 1.69, -0.01), Vector3(0, 1.715, -0.01), 0.23, 0.12, straw, 16)
			p.rod(Vector3(0, 1.71, -0.01), Vector3(0, 1.8, -0.01), 0.115, 0.085, straw, 14)
			p.rod(Vector3(0, 1.8, -0.01), Vector3(0, 1.825, -0.01), 0.085, 0.01, straw * 0.95, 14), _grown)

	func _child() -> void:
		_small = _roots(CHILD, CHILD_SIZE)
		_person(3, Color(0.7, 0.28, 0.22), Color(0.33, 0.36, 0.4), Color(0.36, 0.25, 0.16), func(p: Ferry.Parts) -> void:
			var wool := Color(0.88, 0.82, 0.7)  # a knitted cap
			p.rod(Vector3(0, 1.665, -0.015), Vector3(0, 1.74, -0.015), 0.107, 0.092, wool, 14)
			p.rod(Vector3(0, 1.74, -0.015), Vector3(0, 1.79, -0.02), 0.092, 0.03, wool, 14)
			p.rod(Vector3(0, 1.785, -0.02), Vector3(0, 1.84, -0.02), 0.035, 0.02, Color(0.7, 0.28, 0.22), 8), _small)

	# --- The bell buoy and the moorings ---

	func _bell() -> void:
		var p := Ferry.Parts.new()
		var red := Color(0.72, 0.25, 0.2)
		var cream := Color(0.88, 0.83, 0.72)
		var iron := Color(0.24, 0.25, 0.27)
		var brass := Color(0.83, 0.64, 0.29)
		p.rod(Vector3(0, -0.15, 0), Vector3(0, 0.12, 0), 0.98, 1.0, Color(0.19, 0.24, 0.29), 22)
		p.rod(Vector3(0, 0.12, 0), Vector3(0, 0.4, 0), 1.05, 1.05, red, 22)
		_disc(p, 0.4, 1.05, red, 22)
		p.rod(Vector3(0, 0.4, 0), Vector3(0, 0.48, 0), 0.8, 0.78, cream, 20)
		_disc(p, 0.48, 0.78, cream, 20)
		for k: int in 4:
			var a: float = TAU * (k + 0.5) / 4.0
			var out := Vector3(cos(a), 0, sin(a))
			p.rod(out * 0.7 + Vector3(0, 0.44, 0), out * 0.24 + Vector3(0, 2.32, 0), 0.05, 0.042, red, 8)
			p.rod(out * 0.92 + Vector3(0, 0.4, 0), out * 0.92 + Vector3(0, 0.56, 0), 0.035, 0.035, iron, 6)
		for y: float in [1.0, 1.72]:
			var rr: float = lerpf(0.7, 0.24, (y - 0.44) / 1.88)
			for k: int in 12:
				p.rod(Vector3(cos(TAU * k / 12.0) * rr, y, sin(TAU * k / 12.0) * rr), Vector3(cos(TAU * (k + 1) / 12.0) * rr, y, sin(TAU * (k + 1) / 12.0) * rr), 0.028, 0.028, red, 6)
		# The bell on its bar.
		p.rod(Vector3(-0.38, 1.72, 0), Vector3(0.38, 1.72, 0), 0.036, 0.036, iron, 7)
		p.rod(Vector3(0, 1.58, 0), Vector3(0, 1.74, 0), 0.05, 0.05, iron, 7)
		var round_: Array = [[1.04, 0.385], [1.09, 0.37], [1.17, 0.305], [1.3, 0.25], [1.46, 0.22], [1.55, 0.165], [1.6, 0.04]]
		for k: int in round_.size() - 1:
			p.rod(Vector3(0, float(round_[k][0]), 0), Vector3(0, float(round_[k + 1][0]), 0), float(round_[k][1]), float(round_[k + 1][1]), brass * (0.86 if k == 1 else 1.0), 18)
		# The lamp on top.
		p.rod(Vector3(0, 2.3, 0), Vector3(0, 2.38, 0), 0.3, 0.3, red, 14)
		_disc(p, 2.38, 0.3, red, 14)
		p.rod(Vector3(0, 2.38, 0), Vector3(0, 2.64, 0), 0.15, 0.15, LAMP, 10, 1.9)
		p.rod(Vector3(0, 2.64, 0), Vector3(0, 2.84, 0), 0.24, 0.02, red, 12)
		_buoys = _built(p)
		var c := Ferry.Parts.new()
		c.rod(Vector3(0, 0, 0), Vector3(0, -0.5, 0), 0.02, 0.02, iron, 6)
		c.rod(Vector3(0, -0.47, 0), Vector3(0, -0.53, 0), 0.03, 0.07, iron, 9)
		c.rod(Vector3(0, -0.53, 0), Vector3(0, -0.6, 0), 0.07, 0.03, iron, 9)
		var ball: ArrayMesh = c.mesh()
		for n: Node3D in _buoys:
			var mi := VisionKit.node(ball, _paint, Vector3(0, 1.55, 0))
			n.add_child(mi)
			_claps.append(mi)

	## Rows of mooring floats: red ones and green ones, each with a ring to tie up to.
	func _moorings() -> void:
		for col: int in 2:
			var p := Ferry.Parts.new()
			var c: Color = [Color(0.74, 0.32, 0.24), Color(0.24, 0.48, 0.44)][col]
			p.rod(Vector3(0, -0.08, 0), Vector3(0, 0.16, 0), 0.3, 0.31, c, 14)
			p.rod(Vector3(0, 0.16, 0), Vector3(0, 0.25, 0), 0.31, 0.2, Color(0.88, 0.83, 0.72), 14)
			_disc(p, 0.25, 0.2, Color(0.88, 0.83, 0.72), 14)
			p.rod(Vector3(0, 0.25, 0), Vector3(0, 0.4, 0), 0.03, 0.03, Color(0.25, 0.25, 0.27), 6)
			for k: int in 8:
				p.rod(Vector3(cos(TAU * k / 8.0) * 0.07, 0.46 + sin(TAU * k / 8.0) * 0.07, 0), Vector3(cos(TAU * (k + 1) / 8.0) * 0.07, 0.46 + sin(TAU * (k + 1) / 8.0) * 0.07, 0), 0.016, 0.016, Color(0.25, 0.25, 0.27), 4)
			var spots: Array[Vector3] = []
			var xfs: Array[Transform3D] = []
			for k: int in 11:
				var z: float = 1.5 - k * 5.2 - col * 2.4 + r(-0.7, 0.7)
				var x: float = (-3.6 if col == 0 else 3.9) + (k % 2) * (-5.0 if col == 0 else 5.4) + r(-0.6, 0.6)
				if Vector2(x - BUOY.x, z - BUOY.z).length() < 3.4:
					x += 4.5
				spots.append(Vector3(x, 0, z))
				xfs.append(Transform3D(Basis(), spots[-1]))
			var mi := VisionKit.many(p.mesh(), _paint, xfs)
			mi.multimesh.custom_aabb = AABB(Vector3(-30, -1, -80), Vector3(60, 3, 90))
			_put(mi)
			_floats.append({"mm": mi.multimesh, "at": spots})

	# --- The town ---

	const WALLS: Array[Color] = [Color(0.8, 0.74, 0.62), Color(0.38, 0.55, 0.56), Color(0.76, 0.46, 0.34), Color(0.7, 0.7, 0.66), Color(0.72, 0.6, 0.4)]
	const ROOFS: Array[Color] = [Color(0.46, 0.27, 0.23), Color(0.34, 0.32, 0.36), Color(0.4, 0.3, 0.27)]
	const HOMES: Array = [
		[Vector3(-13.5, 0, -64), 0.3, 6.2, 2.7], [Vector3(-4.5, 0, -70), 0.12, 5.4, 2.6], [Vector3(16.5, 0, -63), -0.25, 6.4, 2.8], [Vector3(26.5, 0, -70), -0.4, 5.6, 2.6], [Vector3(7.5, 0, -76), -0.05, 6.8, 3.4], [Vector3(-23.5, 0, -74), 0.45, 5.8, 2.6]]

	func _homes(which: int) -> void:
		var p := Ferry.Parts.new()
		for i: int in range(which * 2, which * 2 + 2):
			var h: Array = HOMES[i]
			p.at = Transform3D(Basis(Vector3.UP, float(h[1])), h[0])
			p.stilt_house(float(h[2]), 4.4, float(h[3]), WALLS[i % 5], ROOFS[i % 3], Color(0.78, 0.74, 0.65), 1.7)
		_built(p)

	## The landing before the houses, and the boats that are home already.
	func _jetty() -> void:
		var p := Ferry.Parts.new()
		for w: Array in [[Vector3(-12.0, 1.7, -60.5), Vector3(-3.5, 1.7, -66.0)], [Vector3(-3.0, 1.7, -66.0), Vector3(7.5, 1.7, -71.5)], [Vector3(8.0, 1.7, -71.5), Vector3(16.0, 1.7, -59.8)], [Vector3(16.8, 1.7, -59.8), Vector3(25.5, 1.7, -66.4)]]:
			var a: Vector3 = w[0]
			var d: Vector3 = (w[1] as Vector3) - a
			p.box(a + d * 0.5, Vector3(1.4, 0.12, d.length() + 0.5), WOOD * 0.9, 1.0, 0.0, Basis(Vector3.UP, atan2(d.x, d.z)), true)
			var n: int = ceili(d.length() / 2.6)
			for i: int in n + 1:
				var f: Vector3 = a + d * (float(i) / n)
				p.rod(Vector3(f.x, 0, f.z), f + Vector3(0, 0.85, 0), 0.09, 0.07, WOOD * 0.7, 5)
		for m: Array in [[Vector3(-7.5, 0, -60.0), 0.9, Color(0.74, 0.4, 0.28)], [Vector3(2.6, 0, -66.0), -0.5, Color(0.3, 0.45, 0.5)], [Vector3(20.0, 0, -58.0), 0.6, Color(0.82, 0.72, 0.5)]]:
			p.at = Transform3D(Basis(Vector3.UP, float(m[1])), m[0])
			p.hull(4.6, 1.7, 0.56, 2.6, m[2], Color(0.86, 0.8, 0.68), Color(0.48, 0.39, 0.31))
			p.rod(Vector3(0, 0.5, 0.4), Vector3(0.1, 4.6, 0.3), 0.05, 0.035, WOOD * 0.85, 6)
		_built(p)

	## The other boats that steer by the bell, one at the oar in each.
	func _visitors() -> void:
		var p := Ferry.Parts.new()
		p.hull(4.4, 1.65, 0.55, 2.6, Color(0.52, 0.36, 0.28), Color(0.86, 0.8, 0.68), Color(0.48, 0.39, 0.31))
		p.box(Vector3(0, 0.76, 0.5), Vector3(1.4, 0.06, 0.3), WOOD, 1.0)
		var coat := Color(0.33, 0.4, 0.46)
		p.loft([[Vector3(0.3, 0.5, -1.3), 0.14, 0.12], [Vector3(0.3, 1.1, -1.3), 0.17, 0.13], [Vector3(0.3, 1.62, -1.26), 0.2, 0.13], [Vector3(0.3, 1.95, -1.24), 0.08, 0.08], [Vector3(0.3, 2.14, -1.22), 0.09, 0.1], [Vector3(0.3, 2.24, -1.22), 0.05, 0.06]],
			Vector3.RIGHT, 9, Vector2.ZERO, Vector2.ZERO, 0.0, coat, true)
		p.loft([[Vector3(0.12, 1.78, -1.26), 0.055, 0.055], [Vector3(0.05, 1.55, -1.1), 0.045, 0.045], [Vector3(0.0, 1.38, -0.95), 0.035, 0.035]], Vector3.RIGHT, 6, Vector2.ZERO, Vector2.ZERO, 0.0, coat, true)
		p.rod(Vector3(-0.23, 0.0, -3.4), Vector3(0.0, 1.42, -0.9), 0.03, 0.025, Color(0.68, 0.56, 0.42), 6)
		p.rod(Vector3(0, 0.55, 1.85), Vector3(0, 1.15, 1.85), 0.03, 0.025, WOOD * 0.8, 5)
		p.box(Vector3(0, 1.24, 1.85), Vector3(0.12, 0.18, 0.12), LAMP, 0.0, 2.2)
		var xfs: Array[Transform3D] = []
		for i: int in OTHERS.size():
			xfs.append(Transform3D())
		var mi := VisionKit.many(p.mesh(), _paint, xfs)
		_others = mi.multimesh
		_others.custom_aabb = AABB(Vector3(-60, -1, -80), Vector3(120, 5, 90))
		_put(mi)

	# --- What is soft ---

	## A glow round every lamp: ours, the buoy's, the other boats'.
	func _lights() -> void:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.albedo_texture = VisionScenes.soft_dot()
		_halo = MultiMesh.new()
		_halo.transform_format = MultiMesh.TRANSFORM_3D
		_halo.use_colors = true
		_halo.mesh = QuadMesh.new()
		_halo.instance_count = 2 + OTHERS.size()
		_halo.custom_aabb = AABB(Vector3(-60, -1, -80), Vector3(120, 12, 90))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _halo
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _birds() -> void:
		var coats := PackedVector3Array()
		for i: int in 8:
			coats.append(Vector3(0.86, 0.85, 0.83))
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 7:
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		var m := VisionKit.mat(GULLS, {"coats": coats})
		FaunaModels.dress(m, FaunaModels.mesh("gull_fly"))
		var mi := VisionKit.many(FaunaModels.mesh("gull_fly"), m, xfs, cu)
		_gulls = mi.multimesh
		_gulls.custom_aabb = AABB(Vector3(-60, 0, -90), Vector3(120, 40, 90))
		add_child(mi)

	## Upright sheets of fog that drift by themselves.
	func _banks() -> void:
		for b: Array in [[Vector3(-5, 2.2, -9), Vector2(30, 5.0), 0.1], [Vector3(8, 2.6, -21), Vector2(42, 6.5), 0.5], [Vector3(-3, 3.4, -38), Vector2(80, 9.0), 0.8], [Vector3(5, 4.5, -56), Vector2(130, 12.0), 0.3]]:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "speed": 0.02, "scale": 8.0, "seed": b[2], "near_m": 7.0, "far_m": 300.0})
			_mist.append(m)
			add_child(VisionKit.card(b[1], m, Transform3D(Basis(), b[0])))

	func _hills() -> void:
		var half := SphereMesh.new()
		half.radius = 1.0
		half.height = 1.0
		half.is_hemisphere = true
		half.radial_segments = 40
		half.rings = 10
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.38, 0.3)
		m.roughness = 1.0
		for h: Array in [[Vector3(-46, 0, -118), Vector3(44, 13, 18)], [Vector3(-14, 0, -132), Vector3(36, 9, 16)], [Vector3(58, 0, -126), Vector3(40, 15, 20)]]:
			var mi := VisionKit.node(half, m, h[0])
			mi.scale = h[1]
			_put(mi)

	# --- Time ---

	func tick(t: float) -> void:
		var clear: float = smoothstep(6.5, 19.5, t)
		var warm: float = smoothstep(9.0, 19.0, t)
		var density: float = lerpf(0.085, 0.013, clear)
		var haze: Color = Color(0.66, 0.71, 0.72).lerp(Color(0.93, 0.82, 0.66), warm)
		fog(haze, density)
		ambient(Color(0.74, 0.79, 0.8).lerp(Color(0.88, 0.83, 0.77), warm), lerpf(0.95, 0.8, warm))
		sun.light_energy = lerpf(0.15, 1.6, clear)
		var b: Vector4 = _boat_at(t)
		for m: ShaderMaterial in _airs:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("thin", clear)
			m.set_shader_parameter("haze", haze)
			m.set_shader_parameter("top", Color(0.8, 0.84, 0.85).lerp(Color(0.56, 0.72, 0.84), warm))
			m.set_shader_parameter("density", density)
			m.set_shader_parameter("boat", Vector3(b.x, b.y, b.z))
		for i: int in _mist.size():
			_mist[i].set_shader_parameter("color", Color(haze.r, haze.g, haze.b, lerpf(0.5, 0.12, clear)))
		_eye(t, b)
		_row(t, b)
		_swing(t)
		_come(t, density)

	## Behind the boat, a little to its right, so that both of them and the buoy have room.
	func _eye(t: float, b: Vector4) -> void:
		var turn: float = lerpf(-0.06, 0.1, smoothstep(5.0, 14.0, t))
		var ahead := Vector3(sin(turn), 0, -cos(turn))
		var side := Vector3(cos(turn), 0, sin(turn))
		var u: float = smoothstep(0.0, 20.0, t) * (0.3 if calm else 1.0)
		var at_: Vector3 = Vector3(b.x, lerpf(2.0, 2.35, u), b.y) - ahead * lerpf(5.0, 5.9, u) + side * lerpf(0.35, 0.7, u)
		view(at_, at_ + ahead * 10.0 + Vector3(0, lerpf(-1.1, -0.35, u), 0), 44.0)

	func _reach(n: Node3D, sd: float, d: Vector3) -> void:
		var hang: Vector3 = Vector3(0.05 * sd, -0.51, 0.1).normalized()
		n.transform = Transform3D(Basis(Quaternion(hang, d.normalized())) * Basis.from_scale(Vector3.ONE * clampf(d.length() / 0.6, 0.85, 1.3)), Vector3(SHOULDER.x * sd, SHOULDER.y, 0.0))

	func _row(t: float, b: Vector4) -> void:
		var on: float = 1.0 - rest(t)
		var swing: float = sin(b.w)
		var hull := Transform3D(Basis(Vector3.UP, PI - b.z) * Basis(Vector3.BACK, 0.018 * swing * on + 0.008 * sin(t * 1.1)) * Basis(Vector3.RIGHT, 0.01 * sin(t * 0.8)), Vector3(b.x, 0.015 * sin(t * 0.9), b.y))
		for n: Node3D in _boats:
			n.transform = hull
		var grip: Vector3 = GRIP + Vector3(0.15 * swing, 0.03 * cos(b.w * 2.0), 0.0)
		for n: Node3D in _oars:
			n.transform = Transform3D(Basis.looking_at(NOTCH - grip, Vector3.UP) * Basis(Vector3.BACK, 0.5 * cos(b.w) * on), NOTCH)
		if _arms.size() < 8:  # still being built
			return
		var stand := Transform3D(Basis(Vector3.UP, lerpf(-0.42, -0.6, on)) * Basis(Vector3.RIGHT, 0.06 + 0.04 * swing * on), ADULT)
		var low: Vector3 = NOTCH.lerp(grip, 0.86)
		# The child: hands in its lap, then "there!", and later it waves to the houses.
		var sit := Transform3D(Basis(Vector3.UP, -0.12) * Basis(Vector3.RIGHT, 0.05) * Basis.from_scale(Vector3.ONE * CHILD_SIZE), CHILD)
		var there: float = smoothstep(5.6, 6.3, t) * (1.0 - smoothstep(9.8, 10.8, t))
		var hello: float = smoothstep(14.6, 15.4, t)
		var from := Vector3(-SHOULDER.x, SHOULDER.y, 0.0)
		var point: Vector3 = ((hull * sit).affine_inverse() * (BUOY + Vector3(0, 2.4, 0)) - from).normalized() * 0.64
		var wave := Vector3(-0.12 + 0.26 * sin(t * 4.4), 0.6, 0.12)
		for i: int in 2:
			_grown[i].transform = stand
			_reach(_arms[i], 1.0, stand.affine_inverse() * grip - SHOULDER)
			_reach(_arms[2 + i], -1.0, stand.affine_inverse() * low - from)
			_small[i].transform = sit
			_reach(_arms[4 + i], 1.0, Vector3(-0.1, -0.4, 0.3))
			_reach(_arms[6 + i], -1.0, Vector3(0.1, -0.4, 0.3).lerp(point, there).lerp(wave, hello))

	func _swing(t: float) -> void:
		var lean: float = 0.085 * rock(t)
		for i: int in _buoys.size():
			var slim := Vector3(0.985, 1.0, 0.985) if i == 1 else Vector3.ONE  # so that the two do not share a skin where they meet
			_buoys[i].transform = Transform3D(Basis(Vector3.BACK, lean) * Basis(Vector3.UP, 0.4) * Basis.from_scale(slim * BUOY_SIZE), BUOY + Vector3(0, 0.05 * sin(t * 0.7), 0))
		for n: Node3D in _claps:
			n.basis = Basis(Vector3.UP, -0.4) * Basis(Vector3.BACK, -0.5 * clampf(1.3 * rock(t), -1.0, 1.0))  # it hangs, the bell tips over to it
		for f: Dictionary in _floats:
			var spots: Array[Vector3] = f["at"]
			for i: int in spots.size():
				var o: float = i * 1.9
				(f["mm"] as MultiMesh).set_instance_transform(i, Transform3D(Basis(Vector3.BACK, 0.07 * sin(t * 0.9 + o)) * Basis(Vector3.RIGHT, 0.06 * sin(t * 0.7 + o * 1.3)), spots[i] + Vector3(0, 0.03 * sin(t * 0.8 + o), 0)))

	func _come(t: float, density: float) -> void:
		if _others:
			for i: int in OTHERS.size():
				var way_: Vector2 = (OTHERS[i][1] as Vector2).normalized()
				var p: Vector2 = (OTHERS[i][0] as Vector2) - way_ * float(OTHERS[i][2]) * (20.0 - t) * (0.5 if calm else 1.0)
				_others.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(way_.x, way_.y)) * Basis(Vector3.BACK, 0.025 * sin(t * 1.9 + i * 1.7)), Vector3(p.x, 0.015 * sin(t * 0.9 + i), p.y)))
		if _halo and _others:
			_glow(0, _boats[0].transform * BOW_LAMP, 1.5, 0.42)
			_glow(1, BUOY + Basis(Vector3.BACK, 0.085 * rock(t)) * Vector3(0, 2.52 * BUOY_SIZE, 0), 4.6, 0.75 * _seen(BUOY, density))
			for i: int in OTHERS.size():
				var o: Vector3 = _others.get_instance_transform(i) * Vector3(0, 1.24, 1.85)
				_glow(2 + i, o, 2.4, 0.6 * _seen(o, density))
		if _gulls:
			for i: int in 7:
				var s: float = t * (0.2 + 0.015 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0) + i * 1.1
				var rr: float = 8.0 + 2.2 * (i % 4)
				var p: Vector3 = BUOY + Vector3(cos(s) * rr * 1.3, 8.0 + 1.3 * (i % 4) + 0.8 * sin(s * 1.7 + i), sin(s) * rr)
				var v: Vector3 = (Vector3(-sin(s) * 1.3, 0, cos(s)) * (1.0 if i % 2 == 0 else -1.0)).normalized()
				var flap: float = smoothstep(-0.2, 0.5, sin(t * 0.5 + i * 2.2))
				_gulls.set_instance_transform(i, Transform3D((Basis.looking_at(-v, Vector3.UP) * Basis(Vector3.BACK, -0.25 if i % 2 == 0 else 0.25)).scaled(Vector3.ONE * 1.6), p))
				_gulls.set_instance_custom_data(i, Color(t * 5.5 + i * 1.9, 0.08 + 0.4 * flap, floorf(2.0 * 50.0) + 0.4 * 0.99, float(i % 3) * 2.0 + 0.6))

	## How much of a light comes through the fog: more than of a thing.
	func _seen(p: Vector3, density: float) -> float:
		return exp(-cam.position.distance_to(p) * density * 0.55)

	func _glow(i: int, p: Vector3, size: float, bright: float) -> void:
		_halo.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), p))
		_halo.set_instance_color(i, Color(LAMP.r * bright, LAMP.g * bright, LAMP.b * bright))
