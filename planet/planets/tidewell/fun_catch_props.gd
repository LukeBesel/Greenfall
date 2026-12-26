extends RefCounted
## The odd things the water robots haul up, the driftwood shelf they end up on and the small prize
## for a full one (fun_catch.gd). y = 0 is what a thing stands on, its front looks along +Z, and
## each fits a shelf place: 0.6 wide, 0.8 high.

const TIMBER := "wood:#a58a68"
const TIMBER_GREY := "wood:#9a8f7e"
const TIMBER_DARK := "wood:#6d543c"
const ROPE := "paint:#a08a60"
const BRASS := "paint:#c4933a"
const BRASS_DARK := "paint:#8a6428"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const BLUE := "paint:#2f5f86"
const NAVY := "paint:#22303c"
const GREEN := "paint:#4f7d58"
const STONE := "paint:#b3ab99"
const BLACK := "paint:#1d2124"

const THIN: float = 0.004
const PLACES: int = 14
const PER_ROW: int = 7
const STEP_M: float = 0.72
const ROW_Y: Array[float] = [1.36, 0.42]     # upper boards, lower boards
const ROW_Z: Array[float] = [-0.18, 0.12]
const SHELF_W: float = 5.3

static var _made: Dictionary = {}  # id -> its mesh, while Lumi is on the island: hand, shore and shelf share it


static func board() -> Array:
	var out: Array = []
	for id: String in ["trophy", "light", "wetsuit", "bagpipes", "noswim", "mermaid", "tuba", "meter", "plug", "anchor", "cuckoo", "can", "helmet", "deckchair", "prize"]:
		out.append([thing(id), id])
	if DevHooks.get_s("props-only", "") == "shelf":
		var full: Node3D = shelf()
		for k: int in PLACES:
			full.add_child(out[k][0])
			(out[k][0] as Node3D).position = place(k)
		out = [[full, "shelf"]]
	return out


static func thing(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id.to_pascal_case()
	var mesh := MeshInstance3D.new()
	if not _made.has(id):
		_made[id] = _build(id)
	mesh.mesh = _made[id]
	KitMat.apply(mesh, "restored", true)
	mesh.visibility_range_end = 130.0
	root.add_child(mesh)
	return root


static func forget_meshes() -> void:
	_made.clear()


static func _build(id: String) -> ArrayMesh:
	var b := KitMesh.Builder.new(hash("catch_" + id) % 9000, {}, "restored")
	match id:
		"trophy": _trophy(b)
		"light": _light(b)
		"wetsuit": _wetsuit(b)
		"bagpipes": _bagpipes(b)
		"noswim": _noswim(b)
		"mermaid": _mermaid(b)
		"tuba": _tuba(b)
		"meter": _meter(b)
		"plug": _plug(b)
		"anchor": _anchor(b)
		"cuckoo": _cuckoo(b)
		"can": _can(b)
		"helmet": _helmet(b)
		"deckchair": _deckchair(b)
		"prize": _prize(b)
	return b.commit()


# --- Shapes -------------------------------------------------------------------------------------

static func _r(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in points:
		out.append(Vector3(p[0], p[1], 0))
	return out


## A round body from [[radius, height]..].
static func _turn(b: KitMesh.Builder, key: String, points: Array, t: Transform3D = Transform3D.IDENTITY, sides: int = 18) -> void:
	b.add(key, KitMesh.lathe(_r(points), sides), t)


## A ball, or an egg with a scale.
static func _ball(b: KitMesh.Builder, key: String, at: Vector3, r: float, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, sides: int = 14) -> void:
	var pts: Array = []
	for k: int in 9:
		var a: float = lerpf(-PI * 0.5, PI * 0.5, k / 8.0)
		pts.append([maxf(cos(a), 0.0), sin(a)])
	b.add(key, KitMesh.lathe(_r(pts), sides), KitMesh.xf(at, rot) * Transform3D(Basis.from_scale(scale * r), Vector3.ZERO))


## A limb: a tube through the points whose thickness runs along radii.
static func _limb(b: KitMesh.Builder, key: String, pts: PackedVector3Array, radii: Array, sides: int = 12, flat: float = 1.0) -> void:
	var a: Array = KitMesh.sweep(pts, THIN, sides)  # thin: in a tight bend a thick one turns its faces round
	var v: PackedVector3Array = a[0]
	var ring: int = sides + 1
	for i: int in v.size():
		var k: int = i / ring
		if k >= pts.size():  # the caps: a middle and a ring each
			k = 0 if i - pts.size() * ring < sides + 2 else pts.size() - 1
		var off: Vector3 = (v[i] - pts[k]) * (float(radii[k]) / THIN)
		off.z *= flat
		v[i] = pts[k] + off
	a[0] = v
	b.add(key, a)


static func _curve(points: Array, steps: int = 5) -> PackedVector3Array:
	var c := Curve3D.new()
	for i: int in points.size():
		var before: Vector3 = points[maxi(i - 1, 0)]
		var after: Vector3 = points[mini(i + 1, points.size() - 1)]
		var h: Vector3 = (after - before) / 6.0
		c.add_point(points[i], -h, h)
	var out := PackedVector3Array()
	for i: int in points.size() - 1:
		for k: int in steps:
			out.append(c.sample(i, float(k) / steps))
	out.append(points[-1])
	return out


static func _spread(radii: Array, steps: int = 5) -> Array:
	var out: Array = []
	for i: int in radii.size() - 1:
		for k: int in steps:
			out.append(lerpf(radii[i], radii[i + 1], float(k) / steps))
	out.append(radii[-1])
	return out


static func _ring(centre: Vector3, r: float, axis: Vector3, n: int = 20) -> PackedVector3Array:
	var x: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var y: Vector3 = axis.cross(x).normalized()
	var out := PackedVector3Array()
	for k: int in n + 1:
		out.append(centre + (x * cos(TAU * k / n) + y * sin(TAU * k / n)) * r)
	return out


static func _facing(at: Vector3) -> Transform3D:
	return KitMesh.xf(at, Vector3(90, 0, 0))  # a cylinder's axis along +Z


## A bit of weed that came up with it.
static func _weed(b: KitMesh.Builder, from: Vector3, down: float, k: int = 0) -> void:
	var s: float = 1.0 if k % 2 == 0 else -1.0
	_limb(b, "paint:#5d6b2c", _curve([from, from + Vector3(0.03 * s, -down * 0.35, 0.025), from + Vector3(-0.02 * s, -down * 0.7, 0.03), from + Vector3(0.025 * s, -down, 0.02)], 4), _spread([0.014, 0.022, 0.018, 0.004], 4), 6, 0.4)


# --- The catches --------------------------------------------------------------------------------

## A silver cup with a small, disappointed fish on the lid.
static func _trophy(b: KitMesh.Builder) -> void:
	const SILVER := "paint:#87929a"
	b.box("wood:#5a3a26", Vector3(0.3, 0.11, 0.3), KitMesh.xf(Vector3(0, 0.055, 0)), 0.015)
	b.box("wood:#5a3a26", Vector3(0.23, 0.06, 0.23), KitMesh.xf(Vector3(0, 0.14, 0)), 0.012)
	b.box(SILVER, Vector3(0.18, 0.06, 0.01), KitMesh.xf(Vector3(0, 0.055, 0.152)), 0.003)
	_turn(b, SILVER, [[0, 0.17], [0.09, 0.17], [0.095, 0.185], [0.04, 0.215], [0.022, 0.25], [0.034, 0.275], [0.022, 0.3], [0.06, 0.33], [0.12, 0.39], [0.146, 0.47], [0.15, 0.53], [0.162, 0.545], [0.15, 0.555], [0, 0.55]], Transform3D.IDENTITY, 22)
	for s: float in [-1.0, 1.0]:
		_limb(b, SILVER, _curve([Vector3(s * 0.14, 0.5, 0), Vector3(s * 0.22, 0.52, 0), Vector3(s * 0.235, 0.44, 0), Vector3(s * 0.17, 0.375, 0), Vector3(s * 0.11, 0.38, 0)]), _spread([0.012, 0.014, 0.014, 0.012, 0.01]), 8)
	_turn(b, SILVER, [[0.145, 0.555], [0.12, 0.58], [0.05, 0.6], [0, 0.605]], Transform3D.IDENTITY, 22)
	# The fish: mouth down.
	_ball(b, SILVER, Vector3(0, 0.665, 0), 0.06, Vector3(1.75, 1.0, 0.6))
	_limb(b, SILVER, PackedVector3Array([Vector3(-0.09, 0.665, 0), Vector3(-0.12, 0.68, 0), Vector3(-0.155, 0.7, 0)]), [0.02, 0.035, 0.06], 8, 0.25)
	_limb(b, SILVER, PackedVector3Array([Vector3(-0.09, 0.665, 0), Vector3(-0.12, 0.65, 0), Vector3(-0.155, 0.63, 0)]), [0.02, 0.035, 0.06], 8, 0.25)
	for s: float in [-1.0, 1.0]:
		_ball(b, NAVY, Vector3(0.06, 0.68, s * 0.031), 0.01)
	b.tube(NAVY, _curve([Vector3(0.104, 0.65, 0.012), Vector3(0.09, 0.656, 0.026), Vector3(0.076, 0.642, 0.031)], 3), 0.004, 5)
	# A big 2 on the bowl.
	var two: PackedVector3Array = _curve([Vector3(-0.035, 0.485, 0.148), Vector3(0.0, 0.51, 0.151), Vector3(0.034, 0.482, 0.147), Vector3(0.0, 0.44, 0.144), Vector3(-0.036, 0.41, 0.133)], 4)
	b.tube(NAVY, two, 0.008, 6)
	b.rod(NAVY, Vector3(-0.036, 0.41, 0.133), Vector3(0.038, 0.41, 0.133), 0.008, 6)


## A traffic light on a stump of its post. Only the red one glows.
static func _light(b: KitMesh.Builder) -> void:
	b.cyl("dark_steel", 0.15, 0.04, Transform3D.IDENTITY, 0.012, 18)
	b.cyl("steel", 0.04, 0.16, KitMesh.xf(Vector3(0, 0.03, 0)), 0.008, 12)
	b.box("paint:#2f3a34", Vector3(0.25, 0.58, 0.17), KitMesh.xf(Vector3(0, 0.46, 0)), 0.03)
	b.box("paint:#d9a92e", Vector3(0.31, 0.64, 0.02), KitMesh.xf(Vector3(0, 0.46, -0.06)), 0.01)
	var keys: Array[String] = ["paint:#1c3527", "paint:#4d3b17", "trim:#b80d06"]
	for k: int in 3:
		var at := Vector3(0, 0.28 + k * 0.18, 0.085)
		b.cyl(BLACK, 0.082, 0.02, _facing(at), 0.005, 20)
		b.add(keys[k], KitMesh.lathe(_r([[0.068, 0.0], [0.06, 0.012], [0.035, 0.022], [0, 0.026]]), 20), _facing(at + Vector3(0, 0, 0.018)))
		# The hood: half a tube over the lamp.
		var hood: Array = KitMesh.lathe(_r([[0.084, 0.0], [0.084, 0.11], [0.076, 0.11], [0.076, 0.0]]), 14, 180.0)
		b.add("paint:#2f3a34", hood, Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, 1, 0)), at + Vector3(0, 0, 0.012)))
	_weed(b, Vector3(-0.1, 0.76, 0.09), 0.3)
	b.cyl("paint:#c9b9a4", 0.022, 0.03, _facing(Vector3(0.12, 0.2, 0.08)), 0.01, 8)
	b.cyl("paint:#c9b9a4", 0.016, 0.026, _facing(Vector3(0.09, 0.185, 0.085)), 0.008, 8)


## Four short legs, a zip and a tail hole, on a wooden stand.
static func _wetsuit(b: KitMesh.Builder) -> void:
	const SUIT := "paint:#23323b"
	const STRIPE := "paint:#e8782f"
	b.box(TIMBER, Vector3(0.56, 0.035, 0.24), KitMesh.xf(Vector3(0, 0.018, 0)), 0.01)
	b.rod(TIMBER_DARK, Vector3(-0.02, 0.03, 0), Vector3(-0.02, 0.32, 0), 0.02, 8)
	_limb(b, SUIT, _curve([Vector3(-0.23, 0.37, 0), Vector3(-0.17, 0.385, 0), Vector3(-0.02, 0.37, 0), Vector3(0.13, 0.38, 0), Vector3(0.2, 0.43, 0), Vector3(0.245, 0.51, 0)]), _spread([0.085, 0.112, 0.105, 0.125, 0.1, 0.07]), 16)
	b.tube(STRIPE, _ring(Vector3(0.246, 0.512, 0), 0.071, Vector3(0.5, 0.86, 0).normalized()), 0.012, 6)
	b.cyl(BLACK, 0.056, 0.006, KitMesh.look_y(Vector3(0.246, 0.512, 0), Vector3(0.5, 0.86, 0)), 0.002, 16)
	for x: float in [-0.17, 0.12]:
		for s: float in [-1.0, 1.0]:
			_limb(b, SUIT, PackedVector3Array([Vector3(x, 0.34, s * 0.06), Vector3(x + 0.005, 0.22, s * 0.075), Vector3(x + 0.01, 0.12, s * 0.078)]), [0.062, 0.05, 0.042], 12)
			b.tube(STRIPE, _ring(Vector3(x + 0.01, 0.123, s * 0.078), 0.042, Vector3.UP, 14), 0.009, 6)
			b.cyl(BLACK, 0.034, 0.004, KitMesh.xf(Vector3(x + 0.01, 0.117, s * 0.078)), 0.001, 12)
	# Side stripe, the zip along the back with its long pull, the hole for the tail.
	for s: float in [-1.0, 1.0]:
		b.tube(STRIPE, _curve([Vector3(-0.2, 0.385, s * 0.104), Vector3(-0.02, 0.375, s * 0.107), Vector3(0.12, 0.39, s * 0.126)], 5), 0.01, 6)
	b.tube("steel", _curve([Vector3(-0.17, 0.498, 0), Vector3(-0.02, 0.477, 0), Vector3(0.12, 0.503, 0), Vector3(0.17, 0.53, 0)], 5), 0.007, 5)
	b.tube(STRIPE, _curve([Vector3(0.17, 0.532, 0), Vector3(0.13, 0.56, 0.03), Vector3(0.08, 0.5, 0.09)], 5), 0.006, 5)
	b.tube(STRIPE, _ring(Vector3(-0.235, 0.405, 0), 0.028, Vector3(-0.9, 0.4, 0).normalized(), 12), 0.008, 6)
	# A bone on the chest, where a brand would be.
	b.rod(CREAM, Vector3(0.09, 0.33, 0.12), Vector3(0.155, 0.33, 0.12), 0.01, 6)
	for x: float in [0.088, 0.157]:
		for y: float in [0.322, 0.34]:
			_ball(b, CREAM, Vector3(x, y, 0.12), 0.013)


static func _bagpipes(b: KitMesh.Builder) -> void:
	const PIPE := "paint:#33241c"
	b.box(TIMBER, Vector3(0.46, 0.035, 0.26), KitMesh.xf(Vector3(0, 0.018, 0)), 0.01)
	# The bag in its tartan cover, a little flat: it has breathed out.
	_limb(b, "paint:#9c2f2a", _curve([Vector3(-0.21, 0.12, 0), Vector3(-0.12, 0.15, 0), Vector3(0.02, 0.17, 0), Vector3(0.13, 0.2, 0), Vector3(0.19, 0.25, 0)]), _spread([0.03, 0.105, 0.13, 0.085, 0.035]), 18, 0.82)
	for x: Array in [[-0.13, 0.148, 0.107], [-0.03, 0.163, 0.128], [0.07, 0.182, 0.115]]:
		var band := PackedVector3Array()
		for k: int in 19:
			var a: float = TAU * k / 18.0
			band.append(Vector3(x[0], float(x[1]) + cos(a) * float(x[2]), sin(a) * float(x[2]) * 0.82))
		b.tube(GREEN, band, 0.0075, 5)
	for off: float in [-0.055, 0.0, 0.055]:
		b.tube("paint:#e0b64a", _curve([Vector3(-0.19, 0.13 + off * 0.6, 0.045), Vector3(-0.12, 0.15 + off, 0.079), Vector3(0.02, 0.17 + off * 1.2, 0.099), Vector3(0.12, 0.198 + off * 0.7, 0.07)], 5), 0.005, 5)
	# Three drones, leaning on one another.
	for k: int in 3:
		var foot := Vector3(-0.1 + k * 0.075, 0.25, -0.02)
		var tip: Vector3 = foot + Vector3(-0.09 + k * 0.03, 0.3 + (0.12 if k == 0 else 0.0), -0.05)
		b.rod(PIPE, foot, tip, 0.014, 8)
		for t: float in [0.12, 0.5, 0.86]:
			var p: Vector3 = foot.lerp(tip, t)
			b.cyl(CREAM, 0.022, 0.026, KitMesh.look_y(p, tip - foot), 0.006, 12)
		b.cyl(PIPE, 0.025, 0.05, KitMesh.look_y(tip - (tip - foot).normalized() * 0.03, tip - foot), 0.01, 12)
		b.cyl(CREAM, 0.027, 0.012, KitMesh.look_y(tip + (tip - foot).normalized() * 0.018, tip - foot), 0.004, 12)
	b.tube(ROPE, _curve([Vector3(-0.15, 0.4, -0.03), Vector3(-0.09, 0.36, 0.01), Vector3(-0.045, 0.4, -0.03), Vector3(0.0, 0.36, 0.0), Vector3(0.045, 0.4, -0.04)], 5), 0.006, 5)
	# The blowpipe, and the chanter hanging down in front.
	b.rod(PIPE, Vector3(0.1, 0.26, 0.02), Vector3(0.17, 0.42, 0.06), 0.013, 8)
	b.cyl(CREAM, 0.017, 0.03, KitMesh.look_y(Vector3(0.166, 0.41, 0.058), Vector3(0.07, 0.16, 0.04)), 0.005, 10)
	b.rod(PIPE, Vector3(0.19, 0.25, 0.0), Vector3(0.225, 0.07, 0.07), 0.013, 8)
	b.cyl(CREAM, 0.024, 0.02, KitMesh.look_y(Vector3(0.226, 0.066, 0.072), Vector3(-0.035, 0.18, -0.07)), 0.006, 12)
	for k: int in 4:
		_ball(b, BLACK, Vector3(0.199, 0.205, 0.03).lerp(Vector3(0.22, 0.1, 0.071), k / 3.0), 0.0045)


## The post still stands in its lump of sea floor.
static func _noswim(b: KitMesh.Builder) -> void:
	b.add(STONE, KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.17, 0.13, 0.15)), Vector3(0, 0, 0)))
	b.rod(TIMBER_DARK, Vector3(0, 0.03, -0.01), Vector3(0.015, 0.72, -0.01), 0.022, 8)
	var t: Transform3D = KitMesh.xf(Vector3(0.012, 0.5, 0.02), Vector3(0, 0, -4))
	b.box(CREAM, Vector3(0.42, 0.42, 0.025), t, 0.02)
	b.tube(RED, _moved(_ring(Vector3(0, 0.02, 0.016), 0.155, Vector3.BACK, 28), t), 0.014, 8)
	# The swimmer: head, arm, two waves.
	_ball(b, NAVY, t * Vector3(0.06, 0.055, 0.016), 0.028, Vector3(1, 1, 0.4))
	_limb(b, NAVY, _moved(_curve([Vector3(0.025, 0.02, 0.016), Vector3(-0.03, 0.065, 0.016), Vector3(-0.085, 0.015, 0.016)], 5), t), _spread([0.02, 0.018, 0.012], 5), 8, 0.4)
	for y: float in [-0.03, -0.07]:
		b.tube(BLUE, _moved(_curve([Vector3(-0.105, y, 0.016), Vector3(-0.055, y + 0.016, 0.016), Vector3(0.0, y, 0.016), Vector3(0.055, y + 0.016, 0.016), Vector3(0.105, y, 0.016)], 4), t), 0.008, 6)
	b.rod(RED, t * Vector3(-0.11, 0.13, 0.022), t * Vector3(0.11, -0.09, 0.022), 0.013, 8)
	for x: float in [-0.18, 0.18]:
		for y: float in [-0.18, 0.18]:
			b.cyl("steel", 0.01, 0.01, t * _facing(Vector3(x, y, 0.01)), 0.003, 8)
	for k: int in 5:  # barnacles
		_turn(b, "paint:#d9cdb8", [[0.018, 0], [0.011, 0.018], [0.006, 0.018], [0.004, 0.008]], KitMesh.xf(Vector3(-0.1 + k * 0.045, 0.085 + 0.01 * sin(k * 2.0), 0.09 - absf(k - 2.0) * 0.02), Vector3(35, 0, 0)), 8)
	_weed(b, t * Vector3(-0.16, -0.2, 0.01), 0.16, 1)


static func _moved(pts: PackedVector3Array, t: Transform3D) -> PackedVector3Array:
	return t * pts


## Weathered garden stone. The snorkel is newer.
static func _mermaid(b: KitMesh.Builder) -> void:
	const HAIR := "paint:#8f9a86"
	b.add("paint:#8c8779", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3(0.21, 0.25, 0.17)), Vector3(-0.02, 0, 0)))
	# The tail comes round the rock to the front and turns up at the end.
	_limb(b, "paint:#93a698", _curve([Vector3(-0.02, 0.22, 0.02), Vector3(0.05, 0.215, 0.1), Vector3(0.13, 0.13, 0.13), Vector3(0.19, 0.06, 0.1), Vector3(0.24, 0.09, 0.07)]), _spread([0.078, 0.075, 0.055, 0.032, 0.018]), 14)
	for s: float in [-1.0, 1.0]:
		_limb(b, "paint:#93a698", PackedVector3Array([Vector3(0.24, 0.09, 0.07), Vector3(0.262 + s * 0.02, 0.13, 0.07 + s * 0.02), Vector3(0.27 + s * 0.045, 0.19, 0.07 + s * 0.03)]), [0.016, 0.034, 0.005], 8, 0.5)
	_limb(b, STONE, _curve([Vector3(-0.02, 0.22, 0.01), Vector3(-0.025, 0.3, 0.0), Vector3(-0.025, 0.37, 0.005), Vector3(-0.022, 0.41, 0.005), Vector3(-0.02, 0.44, 0.01)]), _spread([0.072, 0.05, 0.062, 0.05, 0.022]), 14, 0.8)
	_ball(b, STONE, Vector3(-0.018, 0.49, 0.015), 0.06, Vector3(0.92, 1.08, 0.95))
	for s: float in [-1.0, 1.0]:  # scallops
		_ball(b, "paint:#93a698", Vector3(-0.025 + s * 0.027, 0.362, 0.045), 0.024, Vector3(1, 1, 0.5))
	# One hand on the rock, one on her knee.
	_limb(b, STONE, _curve([Vector3(-0.08, 0.4, 0.0), Vector3(-0.13, 0.32, -0.01), Vector3(-0.14, 0.22, 0.03)]), _spread([0.022, 0.018, 0.015]), 8)
	_limb(b, STONE, _curve([Vector3(0.035, 0.4, 0.01), Vector3(0.08, 0.33, 0.04), Vector3(0.05, 0.28, 0.11)]), _spread([0.022, 0.018, 0.015]), 8)
	# Hair, down her back and over one shoulder.
	_ball(b, HAIR, Vector3(-0.02, 0.505, -0.008), 0.064, Vector3(1.05, 1.02, 0.95))
	for k: int in 7:
		var a: float = lerpf(-1.1, 1.1, k / 6.0)
		_limb(b, HAIR, _curve([Vector3(-0.02 + sin(a) * 0.05, 0.5, -0.02 - cos(a) * 0.03), Vector3(-0.02 + sin(a) * 0.075, 0.42, -0.035 - cos(a) * 0.03), Vector3(-0.02 + sin(a) * 0.06, 0.32, -0.03 - cos(a) * 0.04)], 4), _spread([0.024, 0.022, 0.006], 4), 7)
	# Mask and snorkel.
	b.box("paint:#1f8c92", Vector3(0.092, 0.044, 0.03), KitMesh.xf(Vector3(-0.018, 0.5, 0.07)), 0.012)
	b.box("glass", Vector3(0.074, 0.028, 0.008), KitMesh.xf(Vector3(-0.018, 0.5, 0.087)), 0.003)
	b.tube("paint:#1f8c92", _ring(Vector3(-0.018, 0.502, 0.01), 0.066, Vector3.UP, 20), 0.007, 6)
	b.tube(RED, _curve([Vector3(-0.005, 0.455, 0.075), Vector3(0.035, 0.45, 0.07), Vector3(0.058, 0.49, 0.04), Vector3(0.066, 0.57, 0.015), Vector3(0.062, 0.66, -0.005)], 6), 0.0095, 8)
	b.tube(CREAM, _curve([Vector3(0.0635, 0.63, 0.001), Vector3(0.062, 0.662, -0.005)], 2), 0.0115, 8)
	for k: int in 3:
		_ball(b, "paint:#6f7f4a", Vector3(-0.15 + k * 0.05, 0.1 + 0.03 * (k % 2), 0.13), 0.03, Vector3(1.2, 0.5, 0.7))


## The sock in the bell has a long green face.
static func _tuba(b: KitMesh.Builder) -> void:
	b.cyl(TIMBER, 0.17, 0.035, Transform3D.IDENTITY, 0.01, 20)
	var at := Vector3(0.03, 0.0, 0)
	# Bell and body in one flare.
	_turn(b, BRASS, [[0.0, 0.06], [0.045, 0.065], [0.062, 0.11], [0.068, 0.22], [0.076, 0.34], [0.09, 0.43], [0.125, 0.51], [0.19, 0.57], [0.197, 0.576], [0.19, 0.58], [0.12, 0.525], [0.075, 0.44], [0.055, 0.35], [0.0, 0.33]], KitMesh.xf(at, Vector3(0, 0, -7)), 26)
	# The loops of tube round it.
	for k: int in 3:
		var w: float = 0.1 + k * 0.032
		var h: float = 0.125 + k * 0.03
		var loop := PackedVector3Array()
		for j: int in 25:
			var a: float = TAU * j / 24.0
			loop.append(Vector3(-0.03 + cos(a) * w * 1.05, 0.23 + signf(sin(a)) * pow(absf(sin(a)), 0.7) * h, 0.062 + k * 0.004))
		b.tube(BRASS if k != 1 else BRASS_DARK, loop, 0.0145, 8)
	for k: int in 3:  # valves
		var x: float = -0.09 + k * 0.045
		b.cyl(BRASS_DARK, 0.018, 0.14, KitMesh.xf(Vector3(x, 0.17, 0.095)), 0.004, 12)
		b.rod("steel", Vector3(x, 0.31, 0.095), Vector3(x, 0.335, 0.095), 0.005, 6)
		b.cyl(CREAM, 0.015, 0.008, KitMesh.xf(Vector3(x, 0.335, 0.095)), 0.003, 12)
	_limb(b, BRASS, _curve([Vector3(-0.13, 0.3, 0.07), Vector3(-0.17, 0.38, 0.09), Vector3(-0.2, 0.42, 0.13)]), _spread([0.012, 0.01, 0.009]), 8)
	_turn(b, "steel", [[0.009, 0], [0.012, 0.015], [0.022, 0.03], [0.018, 0.031], [0.0, 0.015]], KitMesh.look_y(Vector3(-0.198, 0.418, 0.127), Vector3(-0.4, 0.5, 0.75)), 12)
	# The eel-shaped sock: striped, heel and toe, two buttons for eyes.
	var body: PackedVector3Array = _curve([Vector3(0.08, 0.46, 0.0), Vector3(0.09, 0.6, 0.03), Vector3(0.12, 0.7, 0.03), Vector3(0.19, 0.735, 0.05), Vector3(0.25, 0.69, 0.085), Vector3(0.275, 0.64, 0.1)], 6)
	var thick: Array = _spread([0.042, 0.042, 0.043, 0.045, 0.043, 0.026], 6)
	_limb(b, "paint:#4f8a63", body, thick, 14)
	for k: int in [7, 10, 13, 16, 19]:
		var ahead: Vector3 = (body[k + 1] - body[k - 1]).normalized()
		b.tube("paint:#e9d08a", _ring(body[k], float(thick[k]) + 0.0005, ahead, 16), 0.0055, 5)
	_ball(b, "paint:#e9d08a", Vector3(0.274, 0.642, 0.1), 0.029, Vector3(1, 1.1, 1))
	for s: float in [-1.0, 1.0]:
		_ball(b, CREAM, Vector3(0.232 + s * 0.026, 0.728, 0.1 - s * 0.022), 0.0125)
		_ball(b, BLACK, Vector3(0.237 + s * 0.026, 0.73, 0.1105 - s * 0.022), 0.0065)


static func _meter(b: KitMesh.Builder) -> void:
	b.add(STONE, KitMesh.pebble(0), Transform3D(Basis.from_scale(Vector3(0.15, 0.1, 0.14)), Vector3.ZERO))
	b.cyl("steel", 0.027, 0.4, KitMesh.xf(Vector3(0, 0.03, 0)), 0.005, 12)
	b.cyl("dark_steel", 0.04, 0.03, KitMesh.xf(Vector3(0, 0.41, 0)), 0.008, 14)
	b.box("paint:#6b7f86", Vector3(0.2, 0.2, 0.13), KitMesh.xf(Vector3(0, 0.53, 0)), 0.03, 2)
	# The round head with its window: a red flag that says the time is up.
	b.cyl("paint:#6b7f86", 0.1, 0.13, _facing(Vector3(0, 0.62, -0.065)), 0.02, 26)
	b.cyl(CREAM, 0.08, 0.006, _facing(Vector3(0, 0.625, 0.063)), 0.002, 26)
	b.box(RED, Vector3(0.09, 0.034, 0.006), KitMesh.xf(Vector3(0, 0.647, 0.07)), 0.002)
	for k: int in 7:
		var a: float = lerpf(-1.25, 1.25, k / 6.0)
		b.box(NAVY, Vector3(0.005, 0.014, 0.004), KitMesh.xf(Vector3(sin(a) * 0.066, 0.612 + cos(a) * 0.066, 0.069), Vector3(0, 0, -rad_to_deg(a))), 0.001)
	b.rod(NAVY, Vector3(0, 0.6, 0.073), Vector3(-0.05, 0.622, 0.073), 0.0035, 6)
	b.box("dark_steel", Vector3(0.075, 0.05, 0.012), KitMesh.xf(Vector3(-0.035, 0.49, 0.066)), 0.005)
	b.box(BLACK, Vector3(0.005, 0.03, 0.005), KitMesh.xf(Vector3(-0.035, 0.49, 0.073)), 0.001)
	b.cyl("steel", 0.022, 0.02, _facing(Vector3(0.055, 0.49, 0.062)), 0.005, 14)
	b.box("steel", Vector3(0.012, 0.045, 0.012), KitMesh.xf(Vector3(0.055, 0.49, 0.087), Vector3(0, 0, 25)), 0.003)
	# The ticket, under a clip.
	b.box("paint:#e9dfb0", Vector3(0.075, 0.12, 0.004), KitMesh.xf(Vector3(0.105, 0.42, 0.055), Vector3(8, -18, -9)), 0.001)
	b.rod("steel", Vector3(0.095, 0.48, 0.06), Vector3(0.115, 0.472, 0.062), 0.007, 6)
	for y: float in [0.44, 0.42, 0.4]:
		b.box(NAVY, Vector3(0.048, 0.004, 0.002), KitMesh.xf(Vector3(0.105 - (0.44 - y) * 0.15, y, 0.0585 + (0.42 - y) * -0.14), Vector3(8, -18, -9)), 0.0005)
	_weed(b, Vector3(-0.09, 0.56, 0.07), 0.24, 1)


## As big as a dinner table's lazy Susan, with its chain and its small brass tag.
static func _plug(b: KitMesh.Builder) -> void:
	var t: Transform3D = KitMesh.xf(Vector3(0, 0.255, -0.06), Vector3(76, 0, 0))
	_turn(b, "paint:#33383b", [[0, -0.05], [0.17, -0.05], [0.185, -0.035], [0.2, 0.0], [0.235, 0.005], [0.24, 0.02], [0.23, 0.035], [0.19, 0.038], [0.175, 0.03], [0.05, 0.03], [0, 0.03]], t, 34)
	b.tube("steel", _moved(_ring(Vector3(0, 0.035, 0), 0.2, Vector3.UP, 34), t), 0.008, 8)
	_turn(b, "steel", [[0.045, 0.03], [0.04, 0.045], [0.02, 0.05], [0, 0.052]], t, 16)
	b.tube("steel", _moved(_ring(Vector3(0, 0.07, 0), 0.03, Vector3.RIGHT, 16), t), 0.007, 8)
	# The chain falls forward and lies in a heap.
	var line: PackedVector3Array = _curve([Vector3(0, 0.27, 0.03), Vector3(0.05, 0.2, 0.1), Vector3(0.1, 0.07, 0.14), Vector3(0.12, 0.014, 0.17), Vector3(0.04, 0.014, 0.21), Vector3(-0.06, 0.014, 0.17), Vector3(-0.13, 0.014, 0.2), Vector3(-0.19, 0.014, 0.16)], 4)
	for k: int in line.size() - 1:
		var mid: Vector3 = (line[k] + line[k + 1]) * 0.5
		var ahead: Vector3 = (line[k + 1] - line[k]).normalized()
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		var across: Vector3 = side if k % 2 == 0 else ahead.cross(side)
		var link := PackedVector3Array()
		var half: float = line[k].distance_to(line[k + 1]) * 0.62
		for j: int in 11:
			var a: float = TAU * j / 10.0
			link.append(mid + ahead * cos(a) * half + across * sin(a) * 0.011)
		b.tube("steel", link, 0.0045, 5)
	# A little stand, and the tag.
	b.box(TIMBER, Vector3(0.4, 0.03, 0.16), KitMesh.xf(Vector3(0, 0.015, -0.04)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.rod(TIMBER_DARK, Vector3(s * 0.13, 0.02, -0.12), Vector3(s * 0.1, 0.33, -0.1), 0.014, 8)
	b.cyl(BRASS, 0.032, 0.006, KitMesh.xf(Vector3(-0.205, 0.012, 0.175), Vector3(14, 0, 8)), 0.002, 16)


## Cork: you can see the grain, and it stands on its toes.
static func _anchor(b: KitMesh.Builder) -> void:
	const CORK := "paint:#b98d5e"
	const CORK_DARK := "paint:#8f683f"
	b.box(TIMBER, Vector3(0.34, 0.035, 0.2), KitMesh.xf(Vector3(0, 0.018, 0)), 0.01)
	b.rod("steel", Vector3(0, 0.03, -0.05), Vector3(0, 0.3, -0.05), 0.008, 6)
	_limb(b, CORK, _curve([Vector3(0, 0.1, 0), Vector3(0, 0.3, 0), Vector3(0, 0.56, 0)], 4), _spread([0.045, 0.036, 0.032], 4), 12)
	b.rod(CORK, Vector3(-0.15, 0.5, 0), Vector3(0.15, 0.5, 0), 0.026, 10)
	for s: float in [-1.0, 1.0]:
		_ball(b, CORK_DARK, Vector3(s * 0.155, 0.5, 0), 0.034)
		_limb(b, CORK, _curve([Vector3(0, 0.105, 0), Vector3(s * 0.12, 0.13, 0), Vector3(s * 0.2, 0.2, 0), Vector3(s * 0.235, 0.29, 0)]), _spread([0.045, 0.042, 0.034, 0.02]), 12)
		_limb(b, CORK_DARK, PackedVector3Array([Vector3(s * 0.165, 0.27, 0), Vector3(s * 0.215, 0.27, 0), Vector3(s * 0.243, 0.345, 0)]), [0.03, 0.05, 0.005], 10, 0.4)
	b.tube("steel", _ring(Vector3(0, 0.62, 0), 0.048, Vector3.BACK, 20), 0.011, 8)
	# Cork pores.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k: int in 26:
		var y: float = rng.randf_range(0.14, 0.54)
		var a: float = rng.randf_range(-1.2, 1.2)
		var r: float = lerpf(0.044, 0.032, (y - 0.1) / 0.46)
		_ball(b, CORK_DARK, Vector3(sin(a) * r, y, cos(a) * r), rng.randf_range(0.003, 0.0065), Vector3(1.5, 1, 1), Vector3.ZERO, 6)
	b.tube(ROPE, _curve([Vector3(0.03, 0.585, 0.02), Vector3(0.09, 0.56, 0.05), Vector3(0.06, 0.42, 0.06), Vector3(-0.05, 0.36, 0.05), Vector3(-0.055, 0.3, -0.03), Vector3(0.05, 0.25, -0.04), Vector3(0.07, 0.2, 0.05), Vector3(0.12, 0.05, 0.1), Vector3(0.2, 0.045, 0.08)], 6), 0.011, 7)


## The bird has goggles.
static func _cuckoo(b: KitMesh.Builder) -> void:
	const WOOD := "wood:#6b4527"
	const LEAF := "paint:#4f6a3c"
	b.box(TIMBER, Vector3(0.36, 0.035, 0.24), KitMesh.xf(Vector3(0, 0.018, 0)), 0.01)
	b.box(TIMBER_DARK, Vector3(0.05, 0.66, 0.03), KitMesh.xf(Vector3(0, 0.36, -0.085)), 0.008)
	b.box(WOOD, Vector3(0.28, 0.28, 0.15), KitMesh.xf(Vector3(0, 0.4, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.box("wood:#7f5532", Vector3(0.25, 0.028, 0.22), KitMesh.xf(Vector3(s * 0.093, 0.6, 0.01), Vector3(0, 0, -s * 40)), 0.008)
		for k: int in 3:
			_ball(b, LEAF, Vector3(s * (0.045 + k * 0.05), 0.655 - k * 0.043, 0.125), 0.027, Vector3(1.3, 0.75, 0.4), Vector3(0, 0, -s * 40.0))
	b.box(WOOD, Vector3(0.17, 0.12, 0.14), KitMesh.xf(Vector3(0, 0.565, 0)), 0.01)
	_ball(b, LEAF, Vector3(0, 0.685, 0.12), 0.034, Vector3(1, 0.8, 0.4))
	# Dial.
	b.cyl(CREAM, 0.085, 0.012, _facing(Vector3(0, 0.37, 0.075)), 0.003, 26)
	b.tube(WOOD, _ring(Vector3(0, 0.37, 0.084), 0.088, Vector3.BACK, 26), 0.009, 8)
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.box(NAVY, Vector3(0.006, 0.016, 0.004), KitMesh.xf(Vector3(sin(a) * 0.067, 0.37 + cos(a) * 0.067, 0.089), Vector3(0, 0, -rad_to_deg(a))), 0.001)
	b.rod(NAVY, Vector3(0, 0.37, 0.093), Vector3(0.03, 0.405, 0.093), 0.004, 6)
	b.rod(NAVY, Vector3(0, 0.37, 0.093), Vector3(-0.012, 0.428, 0.093), 0.003, 6)
	# The little door is open, the cuckoo is out.
	b.box(BLACK, Vector3(0.075, 0.085, 0.01), KitMesh.xf(Vector3(0, 0.545, 0.07)), 0.003)
	for s: float in [-1.0, 1.0]:
		b.box("paint:#9a4a32", Vector3(0.036, 0.085, 0.006), KitMesh.xf(Vector3(s * 0.052, 0.545, 0.092), Vector3(0, s * 66.0, 0)), 0.002)
	b.rod("steel", Vector3(0, 0.525, 0.06), Vector3(0, 0.525, 0.15), 0.006, 6)
	_ball(b, "paint:#6f93a8", Vector3(0, 0.548, 0.15), 0.031, Vector3(0.85, 0.95, 1.3), Vector3(-18, 0, 0))
	_ball(b, "paint:#6f93a8", Vector3(0, 0.584, 0.175), 0.023)
	b.add("paint:#e8a23a", KitMesh.lathe(_r([[0.009, 0], [0, 0.028]]), 8), _facing(Vector3(0, 0.58, 0.194)))
	for s: float in [-1.0, 1.0]:
		b.tube(RED, _ring(Vector3(s * 0.0125, 0.591, 0.194), 0.0105, Vector3(s * 0.3, 0.1, 1).normalized(), 12), 0.0035, 5)
		b.cyl("glass", 0.009, 0.003, KitMesh.look_y(Vector3(s * 0.0125, 0.591, 0.192), Vector3(s * 0.3, 0.1, 1)), 0.001, 10)
	b.tube(RED, _ring(Vector3(0, 0.589, 0.174), 0.0235, Vector3.UP, 14), 0.003, 5)
	# Pine cone weights.
	for s: float in [-1.0, 1.0]:
		var y: float = 0.13 if s < 0.0 else 0.17
		b.rod(BRASS, Vector3(s * 0.05, 0.26, 0.04), Vector3(s * 0.05, y + 0.05, 0.04), 0.003, 5)
		for k: int in 4:
			_ball(b, "paint:#5a3f2a", Vector3(s * 0.05, y - 0.025 + k * 0.021, 0.04), 0.022 - absf(k - 1.3) * 0.004, Vector3(1, 0.62, 1), Vector3(0, k * 30.0, 0), 8)


## Full to the brim.
static func _can(b: KitMesh.Builder) -> void:
	const TIN := "paint:#3f7f78"
	_turn(b, TIN, [[0, 0.0], [0.135, 0.0], [0.142, 0.012], [0.135, 0.03], [0.125, 0.29], [0.133, 0.3], [0.133, 0.312], [0.12, 0.312], [0.12, 0.295]], KitMesh.xf(Vector3(-0.05, 0, 0)), 24)
	_turn(b, "paint:#5aa3b4", [[0, 0.3], [0.08, 0.301], [0.121, 0.299]], KitMesh.xf(Vector3(-0.05, 0, 0)), 24)
	for y: float in [0.09, 0.22]:
		b.tube("paint:#2f625c", _ring(Vector3(-0.05, y, 0), 0.1325, Vector3.UP, 26), 0.006, 6)
	_limb(b, TIN, PackedVector3Array([Vector3(0.05, 0.07, 0), Vector3(0.13, 0.17, 0), Vector3(0.22, 0.34, 0)]), [0.034, 0.025, 0.019], 12)
	b.rod(TIN, Vector3(0.06, 0.29, 0), Vector3(0.18, 0.26, 0), 0.007, 6)
	var rose: Transform3D = KitMesh.look_y(Vector3(0.216, 0.332, 0), Vector3(0.6, 0.8, 0))
	_turn(b, BRASS, [[0.017, 0], [0.024, 0.015], [0.055, 0.045], [0.056, 0.052], [0.045, 0.058], [0, 0.066]], rose, 18)
	for k: int in 9:
		var a: float = TAU * k / 8.0
		var r: float = 0.028 if k < 8 else 0.0
		_ball(b, BLACK, rose * Vector3(cos(a) * r, 0.0625 if k < 8 else 0.066, sin(a) * r), 0.004, Vector3.ONE, Vector3.ZERO, 6)
	_limb(b, TIN, _curve([Vector3(-0.165, 0.08, 0), Vector3(-0.27, 0.16, 0), Vector3(-0.25, 0.32, 0), Vector3(-0.13, 0.41, 0), Vector3(0.0, 0.4, 0), Vector3(0.06, 0.31, 0)]), _spread([0.011, 0.013, 0.013, 0.013, 0.013, 0.011]), 9)
	# A daisy painted on the side.
	for k: int in 7:
		var a: float = TAU * k / 7.0
		_ball(b, CREAM, Vector3(-0.05 + cos(a) * 0.03, 0.155 + sin(a) * 0.03, 0.127), 0.014, Vector3(1.3, 0.75, 0.3), Vector3(0, 0, rad_to_deg(a)), 8)
	_ball(b, "paint:#e8b13a", Vector3(-0.05, 0.155, 0.13), 0.014, Vector3(1, 1, 0.4))


## A diver's helmet somebody has moved into: curtains, and a pot plant on the breastplate.
static func _helmet(b: KitMesh.Builder) -> void:
	const COPPER := "paint:#b0713f"
	_turn(b, COPPER, [[0, 0], [0.215, 0.0], [0.222, 0.012], [0.2, 0.05], [0.16, 0.095], [0.135, 0.115], [0.128, 0.13], [0, 0.13]], Transform3D.IDENTITY, 28)
	b.tube(BRASS, _ring(Vector3(0, 0.13, 0), 0.134, Vector3.UP, 28), 0.014, 8)
	_ball(b, COPPER, Vector3(0, 0.285, 0), 0.17, Vector3(1, 1.02, 1), Vector3.ZERO, 26)
	for k: int in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		b.cyl(BRASS, 0.011, 0.014, KitMesh.xf(Vector3(cos(a) * 0.19, 0.055, sin(a) * 0.19), Vector3(0, 0, 0)), 0.004, 8)
	# Side windows with bars, and the big one in front.
	for s: float in [-1.0, 1.0]:
		var port: Transform3D = KitMesh.look_y(Vector3(s * 0.135, 0.3, 0.07), Vector3(s * 0.88, 0.05, 0.46))
		b.cyl(BRASS, 0.058, 0.04, port, 0.008, 20)
		b.cyl("glass", 0.043, 0.006, port * KitMesh.xf(Vector3(0, 0.038, 0)), 0.001, 20)
		for k: int in 3:
			b.rod(BRASS, port * Vector3(-0.04, 0.05, -0.022 + k * 0.022), port * Vector3(0.04, 0.05, -0.022 + k * 0.022), 0.004, 5)
	var front: Transform3D = _facing(Vector3(0, 0.29, 0.135))
	b.cyl(BRASS, 0.088, 0.05, front, 0.01, 26)
	b.cyl("trim:warm", 0.068, 0.004, front * KitMesh.xf(Vector3(0, 0.049, 0)), 0.001, 26)
	b.tube(BRASS, _ring(Vector3(0, 0.29, 0.186), 0.076, Vector3.BACK, 26), 0.011, 8)
	for s: float in [-1.0, 1.0]:  # curtains, tied back
		for k: int in 3:
			_limb(b, "paint:#c65a4a" if k != 1 else "paint:#e6cfa8", _curve([Vector3(s * (0.012 + k * 0.02), 0.346 - k * 0.006, 0.19), Vector3(s * (0.034 + k * 0.013), 0.295, 0.19), Vector3(s * (0.05 + k * 0.006), 0.27, 0.19), Vector3(s * (0.036 + k * 0.012), 0.24 + k * 0.006, 0.19)], 3), _spread([0.011, 0.01, 0.006, 0.01], 3), 6, 0.45)
	b.rod(TIMBER_DARK, Vector3(-0.065, 0.348, 0.194), Vector3(0.065, 0.348, 0.194), 0.004, 5)
	b.cyl(BRASS, 0.03, 0.04, KitMesh.xf(Vector3(0, 0.45, 0)), 0.008, 14)
	# A chimney would be too much. A pot plant is not.
	_turn(b, "paint:#b5603c", [[0, 0], [0.024, 0], [0.032, 0.042], [0.036, 0.044], [0.036, 0.052], [0, 0.05]], KitMesh.xf(Vector3(0.12, 0.062, 0.135), Vector3(0, 0, 0)), 12)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		_limb(b, GREEN, _curve([Vector3(0.12, 0.11, 0.135), Vector3(0.12 + cos(a) * 0.02, 0.15, 0.135 + sin(a) * 0.02), Vector3(0.12 + cos(a) * 0.045, 0.165, 0.135 + sin(a) * 0.045)], 3), _spread([0.005, 0.009, 0.002], 3), 6)
	_ball(b, "paint:#e8a0b0", Vector3(0.12, 0.185, 0.135), 0.015)
	b.rod(GREEN, Vector3(0.12, 0.11, 0.135), Vector3(0.12, 0.18, 0.135), 0.004, 5)


## A very small deckchair with its towel on it.
static func _deckchair(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		b.rod(TIMBER, Vector3(s * 0.15, 0.012, 0.2), Vector3(s * 0.15, 0.6, -0.17), 0.015, 8)
		b.rod(TIMBER, Vector3(s * 0.172, 0.012, -0.16), Vector3(s * 0.172, 0.31, 0.2), 0.015, 8)
		b.rod(TIMBER_DARK, Vector3(s * 0.185, 0.012, -0.2), Vector3(s * 0.162, 0.42, -0.07), 0.011, 8)
		b.cyl("steel", 0.012, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(s * 0.16 + 0.025, 0.17, 0.05)), 0.003, 8)
	b.rod(TIMBER, Vector3(-0.17, 0.59, -0.165), Vector3(0.17, 0.59, -0.165), 0.015, 8)
	b.rod(TIMBER, Vector3(-0.19, 0.3, 0.19), Vector3(0.19, 0.3, 0.19), 0.015, 8)
	b.rod(TIMBER_DARK, Vector3(-0.185, 0.03, -0.195), Vector3(0.185, 0.03, -0.195), 0.011, 8)
	# Striped canvas, sagging between the two rails; the towel lies over it.
	var sag: Array = [Vector3(0, 0.595, -0.165), Vector3(0, 0.42, -0.11), Vector3(0, 0.26, -0.03), Vector3(0, 0.21, 0.07), Vector3(0, 0.305, 0.19)]
	for k: int in 7:
		_strip(b, "paint:#2f7f8c" if k % 2 == 0 else CREAM, sag, -0.12 + k * 0.04, 0.0405, 0.008, 0.0)
	var over: Array = [Vector3(0, 0.6, -0.185), Vector3(0, 0.616, -0.16), Vector3(0, 0.42, -0.097), Vector3(0, 0.275, -0.02), Vector3(0, 0.228, 0.065)]
	for k: int in 5:
		_strip(b, "paint:#e98a5a" if k % 2 == 0 else "paint:#f3dcae", over, -0.07 + k * 0.036, 0.0365, 0.012, 0.004)
	# Sunglasses left on the seat.
	for s: float in [-1.0, 1.0]:
		b.cyl(BLACK, 0.017, 0.005, KitMesh.xf(Vector3(0.02 + s * 0.021, 0.247, 0.045), Vector3(12, 0, 0)), 0.002, 12)
	b.rod(BLACK, Vector3(0.012, 0.25, 0.045), Vector3(0.028, 0.25, 0.045), 0.003, 5)


## A band of cloth `wide` across at x, following a line in the YZ plane.
static func _strip(b: KitMesh.Builder, key: String, line: Array, x: float, wide: float, thick: float, lift: float) -> void:
	var pts: PackedVector3Array = _curve(line, 4)
	var a: Array = KitMesh.sweep(pts, THIN, 4)
	var v: PackedVector3Array = a[0]
	var n: PackedVector3Array = a[1]
	var was: PackedVector3Array = v.duplicate()
	for i: int in v.size():
		var k: int = i / 5
		var cap: bool = k >= pts.size()
		if cap:
			k = 0 if i - pts.size() * 5 < 6 else pts.size() - 1
		var along: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var up: Vector3 = along.cross(Vector3.RIGHT).normalized()
		if up.z < 0.0 and up.y < 0.0:
			up = -up
		if cap and (i - pts.size() * 5) % 6 == 0:
			v[i] += Vector3(x, 0, 0) + up * lift
			continue
		# The sweep's square, turned onto its side, becomes a flat band.
		var corner: int = (i - pts.size() * 5) % 6 - 1 if cap else i % 5
		var off: Vector3 = (was[k * 5 + corner % 4] + was[k * 5 + (corner + 1) % 4]) * 0.5 - pts[k]
		var over: float = signf(off.dot(up))
		v[i] = pts[k] + Vector3(x + signf(off.x) * wide * 0.5, 0, 0) + up * (lift + over * thick * 0.5)
		if not cap:
			n[i] = up * over
	a[0] = v
	a[1] = n
	b.add(key, a)


## What a full shelf wins: a cup made of a tin, two spoons for handles, a rosette of net and cork.
static func _prize(b: KitMesh.Builder) -> void:
	b.box(TIMBER_DARK, Vector3(0.2, 0.06, 0.16), KitMesh.xf(Vector3(0, 0.03, 0)), 0.012)
	_turn(b, "steel", [[0, 0.06], [0.06, 0.06], [0.064, 0.068], [0.06, 0.075], [0.06, 0.2], [0.065, 0.207], [0.06, 0.213], [0.054, 0.213], [0.054, 0.08], [0, 0.08]], Transform3D.IDENTITY, 22)
	b.tube(RED, _ring(Vector3(0, 0.137, 0), 0.0605, Vector3.UP, 24), 0.013, 6)
	for s: float in [-1.0, 1.0]:
		_limb(b, "paint:#aeb5b8", _curve([Vector3(s * 0.062, 0.1, 0), Vector3(s * 0.11, 0.12, 0), Vector3(s * 0.115, 0.18, 0), Vector3(s * 0.085, 0.215, 0)]), _spread([0.006, 0.006, 0.007, 0.008]), 7)
		_ball(b, "paint:#aeb5b8", Vector3(s * 0.078, 0.228, 0), 0.022, Vector3(0.8, 1.2, 0.45), Vector3(0, 0, s * 30.0))
	for k: int in 10:
		var a: float = TAU * k / 10.0
		_ball(b, "paint:#3f7f98", Vector3(cos(a) * 0.027, 0.137 + sin(a) * 0.027, 0.074), 0.013, Vector3(1.2, 0.8, 0.5), Vector3(0, 0, rad_to_deg(a)), 8)
	b.cyl("paint:#c79a68", 0.022, 0.014, _facing(Vector3(0, 0.137, 0.072)), 0.004, 14)
	for s: float in [-1.0, 1.0]:
		b.box("paint:#3f7f98", Vector3(0.018, 0.06, 0.004), KitMesh.xf(Vector3(s * 0.014, 0.092, 0.072), Vector3(0, 0, s * 12.0)), 0.001)


# --- The shelf ----------------------------------------------------------------------------------

## Where place k is, in the shelf's own frame.
static func place(k: int) -> Vector3:
	var row: int = k / PER_ROW
	return Vector3((k % PER_ROW - (PER_ROW - 1) * 0.5) * STEP_M, ROW_Y[row], ROW_Z[row])


## Where the card of place k hangs: on the edge of its board.
static func card(k: int) -> Vector3:
	var row: int = k / PER_ROW
	return Vector3(place(k).x, ROW_Y[row] - 0.075, ROW_Z[row] + 0.3)


## The middle of the roof beam, where the prize stands.
static func top() -> Vector3:
	return Vector3(0, 2.46, -0.1)


## Driftwood posts, two rows of boards, an old oar as a beam and a bit of net. It looks along +Z.
static func shelf() -> Node3D:
	var root := Node3D.new()
	root.name = "Shelf"
	var b := KitMesh.Builder.new(5733, {}, "restored")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var half: float = SHELF_W * 0.5
	for x: float in [-half, 0.0, half]:
		var lean: float = rng.randf_range(-0.03, 0.03)
		_limb(b, TIMBER_GREY, _curve([Vector3(x, -0.5, -0.46), Vector3(x + 0.03, 0.7, -0.47), Vector3(x - 0.02, 1.5, -0.45), Vector3(x + lean, 2.42 if x != 0.0 else 2.4, -0.42)], 4), _spread([0.105, 0.09, 0.082, 0.07], 4), 10)
		_limb(b, TIMBER_GREY, _curve([Vector3(x, -0.5, 0.36), Vector3(x - 0.02, 0.05, 0.35), Vector3(x + 0.01, 0.37, 0.33)], 4), _spread([0.085, 0.078, 0.07], 4), 10)
		for row: int in 2:  # brackets, lashed with rope
			var y: float = ROW_Y[row] - 0.09
			b.rod(TIMBER_DARK, Vector3(x, y, -0.5), Vector3(x, y, ROW_Z[row] + 0.24), 0.04, 8)
			for k: int in 3:
				b.tube(ROPE, _ring(Vector3(x, y - 0.03 + k * 0.03, -0.462), 0.098, Vector3.UP, 12), 0.013, 6)
		b.rod(TIMBER_DARK, Vector3(x, 0.86, -0.44), Vector3(x, ROW_Y[0] - 0.1, 0.02), 0.032, 8)
	# Boards of three planks each, none quite as long as the next.
	for row: int in 2:
		for k: int in 3:
			var w: float = SHELF_W + 0.36 + rng.randf_range(-0.16, 0.12)
			b.box([TIMBER, TIMBER_GREY, "wood:#b09a78"][(k + row) % 3], Vector3(w, 0.05, 0.178), KitMesh.xf(Vector3(rng.randf_range(-0.04, 0.04), ROW_Y[row] - 0.026, ROW_Z[row] - 0.186 + k * 0.186), Vector3(0, rng.randf_range(-0.25, 0.25), 0)), 0.014)
		# The strip the cards are nailed to.
		b.box(TIMBER_DARK, Vector3(SHELF_W + 0.3, 0.12, 0.026), KitMesh.xf(Vector3(0, ROW_Y[row] - 0.075, ROW_Z[row] + 0.284)), 0.008)
		for k: int in PER_ROW:
			var c: Vector3 = card(row * PER_ROW + k)
			var t: Transform3D = KitMesh.xf(c, Vector3(0, 0, rng.randf_range(-1.6, 1.6)))
			b.box(CREAM, Vector3(0.56, 0.095, 0.012), t, 0.004)
			for s: float in [-1.0, 1.0]:
				b.cyl("dark_steel", 0.007, 0.008, t * _facing(Vector3(s * 0.262, 0.0, 0.004)), 0.002, 8)
	# A slatted back behind both rows, with gaps that the sea shows through.
	for k: int in 5:
		b.box([TIMBER_GREY, "wood:#b09a78", TIMBER][k % 3], Vector3(SHELF_W + rng.randf_range(-0.05, 0.25), 0.15, 0.03), KitMesh.xf(Vector3(rng.randf_range(-0.05, 0.05), 0.6 + k * 0.36, -0.5), Vector3(0, 0, rng.randf_range(-0.5, 0.5))), 0.01)
	# An old oar along the top.
	b.rod("wood:#b58a5a", Vector3(-half - 0.35, 2.4, -0.4), Vector3(half - 0.2, 2.44, -0.4), 0.038, 10)
	b.box("wood:#b58a5a", Vector3(0.72, 0.17, 0.03), KitMesh.xf(Vector3(half + 0.1, 2.445, -0.4), Vector3(8, 0, 0.5)), 0.012)
	b.box(RED, Vector3(0.18, 0.174, 0.033), KitMesh.xf(Vector3(half + 0.34, 2.447, -0.4), Vector3(8, 0, 0.5)), 0.012)
	b.box("wood:#b09a78", Vector3(0.4, 0.04, 0.3), KitMesh.xf(Vector3(0, 2.44, -0.2)), 0.012)
	b.rod(TIMBER_DARK, Vector3(0, 2.2, -0.42), Vector3(0, 2.42, -0.1), 0.02, 6)
	# Name board, a net draped over one end with its corks.
	b.box(BLUE, Vector3(2.0, 0.26, 0.045), KitMesh.xf(Vector3(-1.35, 2.2, -0.36), Vector3(-6, 0, 0.8)), 0.014)
	for x: float in [-2.2, -0.5]:
		b.tube(ROPE, PackedVector3Array([Vector3(x, 2.4, -0.39), Vector3(x + 0.02, 2.3, -0.33)]), 0.011, 6)
	for k: int in 9:
		var x: float = 0.75 + k * 0.2
		b.tube("paint:#6f7a6c", _curve([Vector3(x, 2.45, -0.38), Vector3(x + 0.05 * sin(k), 2.28, -0.35), Vector3(x + 0.03, 2.12 - 0.05 * cos(k * 1.3), -0.35)], 3), 0.0055, 5)
	for y: float in [0.0, 0.09, 0.18, 0.27]:
		var line := PackedVector3Array()
		for k: int in 17:
			line.append(Vector3(0.75 + k * 0.1, 2.39 - y - 0.035 * absf(sin(k * PI / 4.0)), -0.35))
		b.tube("paint:#6f7a6c", line, 0.0055, 5)
	for k: int in 5:
		b.cyl("paint:#e06a2c" if k % 2 == 0 else CREAM, 0.042, 0.09, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.83 + k * 0.4, 2.09, -0.335)), 0.018, 12)
	var mesh: MeshInstance3D = KitMesh.instance(b, "restored", true)
	mesh.visibility_range_end = 170.0
	root.add_child(mesh)
	return root
