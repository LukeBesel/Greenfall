extends RefCounted
## The crate of act_crate.gd and what can be in it. Everything stands on y = 0 and faces +Z; what
## moves is a node of its own, posed by the act through open() and pose().

const PINE := "wood:#a9854f"
const PINE_DARK := "wood:#7d5c36"
const STRAW: Array[String] = ["paint:#cfae66", "paint:#b8954d", "paint:#dcc284"]
const CREAM := "paint:#eadfc6"
const BRASS := "paint:#b58a3c"
const WALNUT := "wood:#6e432a"
const WALNUT_DARK := "wood:#4d2d1c"
const DUCK := "rubber_duck_toy"

const KINDS: Array[String] = ["ducks", "gnome", "sock", "clock", "umbrellas", "armchair"]
## Inside width, height and depth per kind: the closed crate hides what it holds.
const SIZES: Dictionary = {
	"ducks": Vector3(2.1, 1.25, 1.6), "gnome": Vector3(1.9, 1.75, 1.5), "sock": Vector3(1.7, 1.5, 1.5),
	"clock": Vector3(1.35, 2.75, 1.1), "umbrellas": Vector3(2.3, 1.45, 1.5), "armchair": Vector3(2.1, 1.75, 1.7)}
const FLOOR: float = 0.24


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _put(parent: Node3D, b: KitMesh.Builder, name_: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mi.visibility_range_end = 220.0
	if name_ != "":
		mi.name = name_
	parent.add_child(mi)
	return mi


static func _pivot(parent: Node3D, name_: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = at
	parent.add_child(n)
	return n


# --- The crate ----------------------------------------------------------------------------------

## A slatted pine crate on skids: a lid hinged at the back, and a front that folds down as a
## ramp (a tall crate's opens like a door).
static func crate(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Crate"
	var s: Vector3 = SIZES[kind]
	var b := KitMesh.Builder.new(4100 + KINDS.find(kind), {}, "repaired")
	for sx: float in [-0.36, 0.0, 0.36]:
		b.box(PINE_DARK, Vector3(0.16, 0.14, s.z + 0.1), _x(Vector3(sx * s.x, 0.07, 0)), 0.012)
	var n: int = roundi(s.z / 0.26)
	for k: int in n:
		b.box(PINE, Vector3(s.x + 0.08, 0.05, s.z / n - 0.015), _x(Vector3(0, 0.165, (k + 0.5) * s.z / n - s.z * 0.5)), 0.008)
	_slats(b, Vector2(s.x, s.y - 0.2), _x(Vector3(0, 0.2, -s.z * 0.5), Vector3(0, 180, 0)))
	for sd: float in [-1.0, 1.0]:
		_slats(b, Vector2(s.z, s.y - 0.2), _x(Vector3(sd * s.x * 0.5, 0.2, 0), Vector3(0, sd * 90.0, 0)))
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sd * (s.x * 0.5 - 0.02), 0, sz * (s.z * 0.5 - 0.02))
			b.box(PINE_DARK, Vector3(0.12, s.y - 0.16, 0.12), _x(c + Vector3(0, s.y * 0.5 + 0.08, 0)), 0.012)
			for y: float in [0.28, s.y - 0.12]:  # steel shoes on the corners
				b.box("dark_steel", Vector3(0.18, 0.2, 0.18), _x(c + Vector3(sd * 0.01, y, sz * 0.01)), 0.015)
			b.tube("steel", PackedVector3Array([c + Vector3(sd * 0.1, s.y - 0.1, -0.05), c + Vector3(sd * 0.17, s.y - 0.02, 0), c + Vector3(sd * 0.1, s.y - 0.1, 0.05)]), 0.016, 6, 0.04)
		# A rope handle on each side.
		var hx: float = sd * (s.x * 0.5 + 0.07)
		b.tube("paint:#a08a60", PackedVector3Array([Vector3(hx, s.y * 0.62, -0.2), Vector3(hx + sd * 0.05, s.y * 0.62 - 0.14, -0.1), Vector3(hx + sd * 0.05, s.y * 0.62 - 0.14, 0.1), Vector3(hx, s.y * 0.62, 0.2)]), 0.02, 6, 0.06)
	_put(root, b, "Body")
	var lid: Node3D = _pivot(root, "Lid", Vector3(0, s.y, -s.z * 0.5))
	var lb := KitMesh.Builder.new(4200, {}, "repaired")
	var ln: int = roundi(s.z / 0.27)
	for k: int in ln:
		lb.box(PINE, Vector3(s.x + 0.14, 0.045, s.z / ln - 0.014), _x(Vector3(0, 0.03, (k + 0.5) * s.z / ln)), 0.008)
	for sx: float in [-0.38, 0.38]:
		lb.box(PINE_DARK, Vector3(0.13, 0.04, s.z - 0.04), _x(Vector3(sx * s.x, 0.07, s.z * 0.5)), 0.01)
		lb.box(PINE_DARK, Vector3(0.1, 0.04, s.z - 0.2), _x(Vector3(sx * s.x, -0.012, s.z * 0.5)), 0.01)
		lb.box("dark_steel", Vector3(0.09, 0.02, 0.34), _x(Vector3(sx * s.x, 0.098, 0.17)), 0.005)
		lb.cyl("dark_steel", 0.03, 0.16, _x(Vector3(sx * s.x - 0.08, 0.02, -0.03), Vector3(0, 0, -90)), 0.006, 8)
	_put(lid, lb)
	var door: bool = kind == "clock"
	var front: Node3D = _pivot(root, "Door" if door else "Flap", Vector3(-s.x * 0.5 if door else 0.0, 0.2, s.z * 0.5 + 0.03))
	var fb := KitMesh.Builder.new(4300 + KINDS.find(kind), {}, "repaired")
	var ft: Transform3D = _x(Vector3(s.x * 0.5 if door else 0.0, 0, 0))
	_slats(fb, Vector2(s.x, s.y - 0.22), ft)
	fb.decal("arrow", Vector2(0.4, 0.4), ft * _x(Vector3(-s.x * 0.28, (s.y - 0.2) * 0.5, 0.062)))
	fb.decal("logo", Vector2(0.46, 0.46), ft * _x(Vector3(s.x * 0.22, (s.y - 0.2) * 0.5, 0.062)))
	_put(front, fb)
	return root


## One wall of boards with two battens, standing on t, its good side to +Z.
static func _slats(b: KitMesh.Builder, size: Vector2, t: Transform3D) -> void:
	var n: int = maxi(3, roundi(size.y / 0.25))
	for k: int in n:
		b.box(PINE, Vector3(size.x, size.y / n - 0.016, 0.045), t * _x(Vector3(0, (k + 0.5) * size.y / n, 0)), 0.008)
	for y: float in [0.13, size.y - 0.13]:
		b.box(PINE_DARK, Vector3(size.x - 0.12, 0.12, 0.035), t * _x(Vector3(0, y, 0.038)), 0.008)
		for sx: float in [-0.42, 0.0, 0.42]:
			b.add("dark_steel", KitMesh.bolt(0.02, 0.016), t * _x(Vector3(sx * size.x, y, 0.055), Vector3(90, 0, 0)))


## How far it is open, 0..1: the lid first, then the front.
static func open(root: Node3D, k: float) -> void:
	var a: float = clampf(k / 0.6, 0.0, 1.0)
	var c: float = clampf((k - 0.35) / 0.65, 0.0, 1.0)
	(root.get_node("Lid") as Node3D).rotation.x = deg_to_rad(-108.0) * (a * a * (3.0 - 2.0 * a))
	var flap: Node3D = root.get_node_or_null("Flap") as Node3D
	if flap:
		flap.rotation.x = deg_to_rad(97.0) * c * c  # it falls
	else:
		(root.get_node("Door") as Node3D).rotation.y = deg_to_rad(-124.0) * smoothstep(0.0, 1.0, c)


static func _straw(b: KitMesh.Builder, s: Vector3, thick: float = 0.12) -> void:
	b.box(STRAW[1], Vector3(s.x - 0.14, thick, s.z - 0.14), _x(Vector3(0, 0.19 + thick * 0.5, 0)), 0.04, 2)
	for k: int in 70:
		var at := Vector3(b.rng.randf_range(-0.44, 0.44) * s.x, 0.19 + thick + b.rng.randf_range(-0.02, 0.05), b.rng.randf_range(-0.4, 0.44) * s.z)
		var d := Vector3(b.rng.randf_range(-1, 1), b.rng.randf_range(-0.1, 0.5), b.rng.randf_range(-1, 1)).normalized() * 0.17
		b.tube(STRAW[k % 3], PackedVector3Array([at - d, at + Vector3(0, 0.04, 0), at + d]), 0.011, 3)


# --- What is in it ------------------------------------------------------------------------------

static func inside(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Inside"
	var b := KitMesh.Builder.new(4400 + KINDS.find(kind), {}, "restored")
	_straw(b, SIZES[kind])
	match kind:
		"ducks": _ducks(root)
		"gnome": _gnome(root, b)
		"sock": _sock(root)
		"clock": _clock(root, b)
		"umbrellas": _umbrellas(root)
		"armchair": _armchair(root, b)
	_put(root, b, "Bed")
	return root


## What it does once the crate is open: `s` seconds after. A large `s` is how it stays.
static func pose(root: Node3D, kind: String, s: float) -> void:
	match kind:
		"ducks":
			for n: Node in root.get_children():
				if not n.has_meta("to"):
					continue
				var d: Node3D = n as Node3D
				var u: float = s - float(d.get_meta("at"))
				var from: Transform3D = d.get_meta("from")
				var to: Transform3D = d.get_meta("to")
				if from == to:  # the ones that stay in only bob
					var h: float = clampf(u / 0.45, 0.0, 1.0)
					d.position = to.origin + Vector3(0, 0.16 * sin(h * PI), 0)
				else:
					var k: float = clampf(u / 0.9, 0.0, 1.0)
					var e: float = k * k * (3.0 - 2.0 * k)
					d.transform = from.interpolate_with(to, e)
					d.position.y += 0.5 * sin(minf(k * 1.6, 1.0) * PI) * (1.0 - k) + 0.06 * absf(sin(k * TAU)) * (1.0 - k)
		"gnome", "umbrellas":
			for n: Node in root.get_children():
				if n.has_meta("brolly"):
					var u: float = clampf((s - float(n.get_meta("at"))) / 0.55, 0.0, 1.0)
					brolly_open(n as Node3D, u)
		"sock":
			var k: float = clampf(s / 1.1, 0.0, 1.0)
			var spring: float = 1.0 - exp(-4.5 * k) * cos(9.0 * k) * (1.0 - k)
			var sock: Node3D = root.get_node("Sock") as Node3D
			sock.scale = Vector3(1.0, lerpf(0.42, 1.0, spring), lerpf(0.42, 1.0, minf(k * 1.5, 1.0)))
			sock.rotation.z = 0.05 * sin(s * 5.0) * exp(-1.6 * s)
		"clock":
			var hang: Node3D = root.get_node("Pendulum") as Node3D
			hang.rotation.z = 0.17 * sin(s * 4.2) * smoothstep(0.0, 0.5, s) * (1.0 - smoothstep(1.8, 2.9, s))
		"armchair":
			var c: Node3D = root.get_node("Cushion") as Node3D
			var u: float = clampf(s / 0.7, 0.0, 1.0)
			c.position = (c.get_meta("home") as Vector3) + Vector3(0, 0.5 * sin(u * PI), 0.1 * sin(u * PI))
			c.rotation.z = deg_to_rad(8.0) + 0.5 * sin(u * TAU) * (1.0 - u)
			var v: float = maxf(0.0, s - 0.7)
			c.scale.y = 1.0 - 0.22 * exp(-7.0 * v) * cos(16.0 * v) * (1.0 if s > 0.7 else 0.0)


static func duck(size: float) -> MeshInstance3D:
	var d := MeshInstance3D.new()
	d.mesh = AssetLib.model_mesh(DUCK)
	d.scale = Vector3.ONE * size
	d.visibility_range_end = 160.0
	return d


static func _ducks(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var i: int = 0
	for layer: int in 2:
		var nx: int = 4 - layer
		for iz: int in 3 - layer:
			for ix: int in nx:
				var at := Vector3((ix - (nx - 1) * 0.5) * 0.48, 0.3 + layer * 0.36, (iz - (2 - layer) * 0.5) * 0.44)
				_duck_at(root, at, rng.randf_range(-0.7, 0.7), rng.randf_range(1.55, 1.85), 0.1 + 0.09 * i, null)
				i += 1
	# Three hop out over the front.
	for k: int in 3:
		var out := Vector3(-0.62 + k * 0.66, 0.0, 2.35 + 0.22 * (k % 2))
		_duck_at(root, Vector3(-0.5 + k * 0.5, 0.66, 0.42), 0.0, 1.8, 0.5 + 0.42 * k, Transform3D(Basis(Vector3.UP, [-0.5, 0.15, 0.6][k]).scaled(Vector3.ONE * 1.8), out))


static func _duck_at(root: Node3D, at: Vector3, yaw: float, size: float, when: float, to: Variant) -> void:
	var d: MeshInstance3D = duck(size)
	d.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	d.set_meta("from", d.transform)
	d.set_meta("to", to if to is Transform3D else d.transform)
	d.set_meta("at", when)
	root.add_child(d)


static func _gnome(root: Node3D, b: KitMesh.Builder) -> void:
	var g: Node3D = EggProps.gnome(0)
	g.scale = Vector3.ONE * 2.35
	g.position = Vector3(-0.22, FLOOR + 0.08, 0.12)
	g.rotation.y = 0.12
	root.add_child(g)
	# His towel, a side table, and something cold with a straw in it.
	for k: int in 6:
		b.box("pad:#c9503c" if k % 2 == 0 else "pad:#eadfc6", Vector3(0.17, 0.03, 1.1), _x(Vector3(-0.64 + k * 0.17, FLOOR + 0.095, 0.06), Vector3(0, 0, 1.5 * (k % 2))), 0.01)
	var tb := Vector3(0.58, FLOOR + 0.06, 0.34)
	b.cyl(WALNUT, 0.2, 0.04, _x(tb + Vector3(0, 0.5, 0)), 0.012, 18)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(WALNUT_DARK, tb + Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), tb + Vector3(cos(a) * -0.08, 0.5, sin(a) * -0.08), 0.017, 6)
	b.add("paint:#e08a3a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.045, 0, 0.5), Vector3(0.065, 0.17, 0.5), Vector3(0, 0.17, 0)]), 14), _x(tb + Vector3(0.03, 0.54, 0.02)))
	b.rod("paint:#c8402f", tb + Vector3(0.03, 0.6, 0.02), tb + Vector3(0.09, 0.82, 0.02), 0.009, 5)
	b.add("paint:#e9c84a", KitMesh.bevel_cylinder(0.045, 0.012, 0.003, 12), _x(tb + Vector3(-0.03, 0.72, 0.02), Vector3(90, 0, 0)))
	var p: Node3D = brolly("#c9503c", "#eadfc6", 1.12, 2.3, false)
	p.position = Vector3(0.3, FLOOR, -0.34)
	p.set_meta("rest", p.position)
	p.set_meta("rise", 0.95)
	p.set_meta("tilt", Vector3(4, 0, 5))
	p.set_meta("at", 0.35)
	root.add_child(p)


# An umbrella or a parasol: stick, ribs and a canopy in two colours. Folded, the canopy hangs
# round the stick; brolly_open() spreads it from its tip.
static func brolly(one: String, two: String, r: float, tall: float, crook: bool) -> Node3D:
	var root := Node3D.new()
	root.set_meta("brolly", true)
	var b := KitMesh.Builder.new(4500 + one.hash() % 97, {}, "restored")
	b.rod(WALNUT if not crook else "dark_steel", Vector3(0, 0.0, 0), Vector3(0, tall - 0.02, 0), 0.022 if crook else 0.035, 8)
	b.rod("steel", Vector3(0, tall - 0.03, 0), Vector3(0, tall + 0.1, 0), 0.014, 6)
	if crook:  # it stands on its tip-side up, the crook in the straw
		b.tube(WALNUT, PackedVector3Array([Vector3(0, 0.22, 0), Vector3(0, 0.0, 0), Vector3(0.06, -0.07, 0), Vector3(0.13, -0.02, 0), Vector3(0.13, 0.05, 0)]), 0.03, 8, 0.05)
	_put(root, b, "Stick")
	var top: Node3D = _pivot(root, "Canopy", Vector3(0, tall, 0))
	var c := KitMesh.Builder.new(4600, {}, "restored")
	const GORES: int = 8
	var h: float = r * 0.42
	for k: int in GORES:
		var a0: float = TAU * k / GORES
		c.add("pad:" + (one if k % 2 == 0 else two), _gore(r, h, a0, a0 + TAU / GORES, 1.0))
		c.add("pad:" + (one if k % 2 == 0 else two), _gore(r, h, a0, a0 + TAU / GORES, -1.0))
		var rib := PackedVector3Array()
		for j: int in 5:
			var f: float = j / 4.0
			rib.append(Vector3(cos(a0) * r * f, -h * f * f - 0.014, sin(a0) * r * f))
		c.tube("dark_steel", rib, 0.008, 4)
	_put(top, c)
	return root


## One panel of a canopy, its tip at the origin; the hem sags between the ribs. side -1: its underside.
static func _gore(r: float, h: float, a0: float, a1: float, side: float) -> Array:
	const U: int = 6
	const W: int = 4
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i: int in U + 1:
		var f: float = float(i) / U
		for j: int in W + 1:
			var g: float = float(j) / W
			var a: float = lerpf(a0, a1, g)
			var bow: float = sin(g * PI)  # cloth pulled in between two ribs
			var rr: float = r * f * (1.0 - 0.075 * bow * f)
			var p := Vector3(cos(a) * rr, -h * f * f - 0.05 * bow * f * (1.0 - f) * r + 0.02 * bow * f, sin(a) * rr)
			v.append(p - Vector3(0, 0.006 if side < 0.0 else 0.0, 0))
			n.append(Vector3(cos(a) * 2.0 * h * f, r, sin(a) * 2.0 * h * f).normalized() * side)
			c.append(Color(0.0, 1.0 if side > 0.0 else 0.72, 0.5, 1.0))
			uv.append(Vector2(g, f))
	for i: int in U:
		for j: int in W:
			var o: int = i * (W + 1) + j
			var q: int = o + W + 1
			if i > 0:
				KitMesh._emit_tri(idx, o, o + 1, q + 1, v[o], v[o + 1], v[q + 1], n[q])
			KitMesh._emit_tri(idx, o, q + 1, q, v[o], v[q + 1], v[q], n[q])
	return [v, n, c, uv, idx]


static func brolly_open(n: Node3D, u: float) -> void:
	var up: float = smoothstep(0.0, 0.45, u)
	var k: float = clampf((u - 0.35) / 0.65, 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - 2.2 * k) if k < 1.0 else 1.0  # a small overshoot, like cloth on ribs
	var c: Node3D = n.get_node("Canopy") as Node3D
	var wide: float = lerpf(0.1, 1.0, k)
	c.scale = Vector3(wide, lerpf(2.2, 1.0, k), wide)
	n.position = (n.get_meta("rest") as Vector3) - Vector3(0, float(n.get_meta("rise")) * (1.0 - up), 0)
	n.rotation_degrees = (n.get_meta("tilt") as Vector3) * up


static func _umbrellas(root: Node3D) -> void:
	var looks: Array = [["#2f5f86", "#2f5f86"], ["#c9a03a", "#eadfc6"], ["#a8402f", "#a8402f"], ["#3f7a62", "#eadfc6"], ["#6a4a72", "#6a4a72"]]
	var spots: Array[Vector3] = [Vector3(-0.8, 0, 0.12), Vector3(0.72, 0, 0.3), Vector3(0.05, 0, -0.42), Vector3(-0.28, 0, 0.42), Vector3(0.5, 0, -0.18)]
	var lean: Array[Vector3] = [Vector3(6, 0, 27), Vector3(16, 0, -30), Vector3(-10, 0, 2), Vector3(38, 0, 9), Vector3(-4, 0, -13)]
	var tall: Array[float] = [1.45, 1.35, 2.15, 1.2, 1.8]
	for k: int in 5:
		var p: Node3D = brolly(str(looks[k][0]), str(looks[k][1]), 0.72 if k != 2 else 0.86, tall[k], true)
		p.position = spots[k] + Vector3(0, FLOOR + 0.1, 0)
		p.set_meta("rest", p.position)
		p.set_meta("rise", tall[k] - 0.95)
		p.set_meta("tilt", lean[k])
		p.set_meta("at", 0.1 + 0.42 * k)
		root.add_child(p)


# --- The sock

static func _sock(root: Node3D) -> void:
	var n: Node3D = _pivot(root, "Sock", Vector3(0, FLOOR + 0.02, -0.18))
	var b := KitMesh.Builder.new(4701, {}, "restored")
	# Down the leg, round the heel, out along the foot: [y, z, half width, half depth].
	var keys: Array = [[2.32, -0.2, 0.4, 0.36], [2.0, -0.16, 0.38, 0.34], [1.5, -0.2, 0.34, 0.31], [1.0, -0.19, 0.36, 0.33],
		[0.66, -0.12, 0.38, 0.37], [0.42, 0.06, 0.39, 0.4], [0.34, 0.36, 0.38, 0.33], [0.31, 0.8, 0.39, 0.29],
		[0.3, 1.2, 0.38, 0.27], [0.28, 1.46, 0.31, 0.22], [0.26, 1.6, 0.17, 0.12], [0.26, 1.64, 0.02, 0.02]]
	const STEPS: int = 66
	var at := PackedVector3Array()
	var rad := PackedVector2Array()
	for i: int in STEPS + 1:
		var f: float = float(i) / STEPS * (keys.size() - 1)
		var k: int = mini(int(f), keys.size() - 2)
		var w: float = f - k
		var out: Array[float] = []
		for c: int in 4:
			out.append(cubic_interpolate(float(keys[k][c]), float(keys[k + 1][c]), float(keys[maxi(k - 1, 0)][c]), float(keys[mini(k + 2, keys.size() - 1)][c]), w))
		var rumple: float = 1.0 + 0.035 * sin(i * 0.9) * (1.0 if i > 8 and i < 34 else 0.3)  # slack in the leg
		at.append(Vector3(0.03 * sin(i * 0.35), out[0], out[1]))
		rad.append(Vector2(out[2], out[3]) * rumple)
	var i0: int = 0
	var bands: Array = [[9, "#eadfc6"], [14, "#b5452f"], [18, "#eadfc6"], [23, "#b5452f"], [26, "#eadfc6"], [34, "#2f6f73"], [38, "#eadfc6"], [43, "#b5452f"], [47, "#eadfc6"], [52, "#b5452f"], [54, "#eadfc6"], [STEPS, "#2f6f73"]]
	for bd: Array in bands:
		b.add("pad:" + str(bd[1]), _loft(at, rad, i0, int(bd[0])))
		i0 = int(bd[0])
	# The cuff's rolled hem, ribbing below it, and a dark inside with straw looking out.
	var rim := PackedVector3Array()
	for k: int in 25:
		var a: float = TAU * k / 24.0
		rim.append(at[0] + Vector3(cos(a) * rad[0].x, 0.0, sin(a) * rad[0].y))
	b.tube("pad:#eadfc6", rim, 0.05, 8)
	for k: int in 22:
		var a: float = TAU * k / 22.0
		var o := Vector3(cos(a), 0, sin(a))
		b.rod("pad:#eadfc6", at[0] + o * Vector3(rad[0].x, 0, rad[0].y), at[8] + o * Vector3(rad[8].x, 0, rad[8].y), 0.024, 5)
	b.cyl("paint:#3a2f28", 0.35, 0.03, _x(at[0] - Vector3(0, 0.06, 0)), 0.01, 20)
	for k: int in 16:
		var a: float = k * 2.4
		var q: Vector3 = at[0] + Vector3(cos(a), 0, sin(a)) * 0.055 * sqrt(k) - Vector3(0, 0.05, 0)
		b.rod(STRAW[k % 3], q, q + Vector3(cos(a) * 0.1, 0.17 + 0.05 * (k % 3), sin(a) * 0.1), 0.01, 3)
	# Somebody darned it: a square patch with big stitches on the foot.
	var pt: Transform3D = _x(Vector3(0.12, 0.605, 0.72), Vector3(2, 14, -13))
	b.box("pad:#2f4f7a", Vector3(0.32, 0.03, 0.32), pt, 0.012)
	for k: int in 3:
		for e: float in [-0.15, 0.15]:
			var u: float = -0.1 + k * 0.1
			b.box("pad:#eadfc6", Vector3(0.018, 0.016, 0.085), pt * _x(Vector3(u, 0.016, e)), 0.004)
			b.box("pad:#eadfc6", Vector3(0.085, 0.016, 0.018), pt * _x(Vector3(e, 0.016, u)), 0.004)
	_put(n, b)


## A tube of changing width along a path in the YZ plane, rings i0..i1, open at both ends.
static func _loft(at: PackedVector3Array, rad: PackedVector2Array, i0: int, i1: int) -> Array:
	const SIDES: int = 22
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i: int in range(i0, i1 + 1):
		var along: Vector3 = (at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]).normalized()
		var other: Vector3 = Vector3.RIGHT.cross(along).normalized()
		for k: int in SIDES + 1:
			var a: float = TAU * k / SIDES
			v.append(at[i] + Vector3.RIGHT * cos(a) * rad[i].x + other * sin(a) * rad[i].y)
			n.append((Vector3.RIGHT * cos(a) / maxf(rad[i].x, 0.01) + other * sin(a) / maxf(rad[i].y, 0.01)).normalized())
			c.append(Color(0.0, 1.0, 0.5, 1.0))
			uv.append(Vector2(float(k) / SIDES, i * 0.1))
	for i: int in i1 - i0:
		for k: int in SIDES:
			var o: int = i * (SIDES + 1) + k
			var q: int = o + SIDES + 1
			KitMesh._emit_tri(idx, o, o + 1, q + 1, v[o], v[o + 1], v[q + 1], n[o])
			KitMesh._emit_tri(idx, o, q + 1, q, v[o], v[q + 1], v[q], n[o])
	return [v, n, c, uv, idx]


# --- The clock

static func _clock(root: Node3D, b: KitMesh.Builder) -> void:
	var o: Transform3D = _x(Vector3(0, FLOOR + 0.06, -0.12), Vector3(-1.5, 0, 0))
	for sx: float in [-0.3, 0.3]:
		for sz: float in [-0.14, 0.14]:
			b.add(WALNUT_DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0, 0.4), Vector3(0.065, 0.05, 0), Vector3(0.04, 0.09, 0.4), Vector3(0, 0.09, 0)]), 12), o * _x(Vector3(sx, 0, sz)))
	b.box(WALNUT_DARK, Vector3(0.8, 0.09, 0.48), o * _x(Vector3(0, 0.13, 0)), 0.02)
	b.box(WALNUT, Vector3(0.7, 0.42, 0.4), o * _x(Vector3(0, 0.38, 0)), 0.02)
	b.box(WALNUT_DARK, Vector3(0.5, 0.26, 0.03), o * _x(Vector3(0, 0.38, 0.2)), 0.012)
	b.box(WALNUT, Vector3(0.42, 0.18, 0.03), o * _x(Vector3(0, 0.38, 0.213)), 0.012)
	b.box(WALNUT_DARK, Vector3(0.76, 0.06, 0.45), o * _x(Vector3(0, 0.62, 0)), 0.018)
	# The trunk: an open case with the pendulum and two weights in it.
	b.box(WALNUT_DARK, Vector3(0.5, 0.98, 0.04), o * _x(Vector3(0, 1.13, -0.15)), 0.008)
	for sx: float in [-0.23, 0.23]:
		b.box(WALNUT, Vector3(0.08, 0.98, 0.34), o * _x(Vector3(sx, 1.13, 0)), 0.014)
		b.rod(BRASS, o * Vector3(sx * 0.55, 1.6, -0.02), o * Vector3(sx * 0.55, 1.24 + sx * 0.4, -0.02), 0.006, 4)
		b.cyl(BRASS, 0.042, 0.24, o * _x(Vector3(sx * 0.55, 1.0 + sx * 0.4, -0.02)), 0.012, 12)
	for y: float in [0.68, 1.58]:
		b.box(WALNUT, Vector3(0.54, 0.07, 0.34), o * _x(Vector3(0, y, 0)), 0.014)
	b.box(WALNUT_DARK, Vector3(0.74, 0.06, 0.44), o * _x(Vector3(0, 1.65, 0)), 0.018)
	# The hood: dial, numerals as strokes, one o'clock, two columns, a broken pediment with a ball.
	b.box(WALNUT, Vector3(0.64, 0.6, 0.38), o * _x(Vector3(0, 1.97, 0)), 0.018)
	b.add(BRASS, KitMesh.bevel_cylinder(0.265, 0.03, 0.01, 32), o * _x(Vector3(0, 1.98, 0.185), Vector3(90, 0, 0)))
	b.add("paint:#f2ead6", KitMesh.bevel_cylinder(0.238, 0.03, 0.006, 32), o * _x(Vector3(0, 1.98, 0.192), Vector3(90, 0, 0)))
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.box("paint:#26211c", Vector3(0.02 if k % 3 == 0 else 0.011, 0.045, 0.006), o * _x(Vector3(sin(a) * 0.195, 1.98 + cos(a) * 0.195, 0.224), Vector3(0, 0, -rad_to_deg(a))), 0.001)
	b.box("paint:#26211c", Vector3(0.014, 0.18, 0.006), o * _x(Vector3(0, 2.06, 0.236)), 0.002)
	b.box("paint:#26211c", Vector3(0.022, 0.12, 0.006), o * _x(Vector3(sin(TAU / 12.0) * 0.05, 1.98 + cos(TAU / 12.0) * 0.05, 0.23), Vector3(0, 0, -30)), 0.002)
	b.add(BRASS, KitMesh.bevel_cylinder(0.018, 0.02, 0.005, 10), o * _x(Vector3(0, 1.98, 0.226), Vector3(90, 0, 0)))
	for sx: float in [-0.33, 0.33]:
		b.cyl(WALNUT_DARK, 0.032, 0.52, o * _x(Vector3(sx, 1.71, 0.19)), 0.008, 12)
		b.cyl(BRASS, 0.042, 0.035, o * _x(Vector3(sx, 1.69, 0.19)), 0.008, 12)
		b.cyl(BRASS, 0.042, 0.035, o * _x(Vector3(sx, 2.22, 0.19)), 0.008, 12)
	b.box(WALNUT_DARK, Vector3(0.78, 0.07, 0.48), o * _x(Vector3(0, 2.29, 0)), 0.02)
	for sx: float in [-1.0, 1.0]:
		b.tube(WALNUT, PackedVector3Array([o * Vector3(sx * 0.36, 2.35, 0.17), o * Vector3(sx * 0.22, 2.37, 0.17), o * Vector3(sx * 0.12, 2.45, 0.17), o * Vector3(sx * 0.08, 2.48, 0.17)]), 0.036, 8, 0.07)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.045, 0, 0.3), Vector3(0.02, 0.035, 0), Vector3(0.045, 0.07, 0), Vector3(0.045, 0.1, 0), Vector3(0.012, 0.14, 0), Vector3(0, 0.18, 0)]), 14), o * _x(Vector3(0, 2.32, 0.15)))
	var hang: Node3D = _pivot(root, "Pendulum", o * Vector3(0, 1.58, 0.06))
	var p := KitMesh.Builder.new(4801, {}, "restored")
	p.rod(BRASS, Vector3.ZERO, Vector3(0, -0.62, 0), 0.009, 6)
	p.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.022, 0), Vector3(0.07, -0.016, 0), Vector3(0.098, 0, 0.5), Vector3(0.07, 0.016, 0), Vector3(0, 0.022, 0)]), 24), _x(Vector3(0, -0.66, 0), Vector3(90, 0, 0)))
	_put(hang, p)


# --- The armchair

static func _armchair(root: Node3D, b: KitMesh.Builder) -> void:
	const CLOTH := "pad:#3f6a5c"
	const PIPING := "pad:#2c4c42"
	var o: Transform3D = _x(Vector3(0, FLOOR + 0.05, -0.1), Vector3(0, 7, 0))
	for sx: float in [-0.52, 0.52]:
		for sz: float in [-0.38, 0.42]:
			b.add(WALNUT_DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.03, 0, 0.4), Vector3(0.045, 0.06, 0), Vector3(0.03, 0.09, 0), Vector3(0.06, 0.18, 0.3), Vector3(0, 0.18, 0)]), 12), o * _x(Vector3(sx, 0, sz)))
	b.box(CLOTH, Vector3(1.24, 0.26, 1.0), o * _x(Vector3(0, 0.29, 0.02)), 0.07, 3)
	b.box(CLOTH, Vector3(1.02, 1.02, 0.26), o * _x(Vector3(0, 0.88, -0.4), Vector3(-9, 0, 0)), 0.12, 4)
	b.add(CLOTH, KitMesh.bevel_cylinder(0.14, 1.0, 0.06, 18), o * _x(Vector3(-0.5, 1.4, -0.5), Vector3(0, 0, -90)))
	for sx: float in [-1.0, 1.0]:
		b.box(CLOTH, Vector3(0.22, 0.5, 0.94), o * _x(Vector3(sx * 0.6, 0.48, 0.03)), 0.07, 3)
		b.add(CLOTH, KitMesh.bevel_cylinder(0.145, 0.98, 0.05, 20), o * _x(Vector3(sx * 0.62, 0.74, -0.46), Vector3(90, 0, 0)))
		b.add(PIPING, KitMesh.bevel_cylinder(0.105, 0.02, 0.008, 18), o * _x(Vector3(sx * 0.62, 0.74, 0.515), Vector3(90, 0, 0)))
		b.add(BRASS, KitMesh.bevel_cylinder(0.022, 0.02, 0.008, 10), o * _x(Vector3(sx * 0.62, 0.74, 0.53), Vector3(90, 0, 0)))
		b.box(CLOTH, Vector3(0.15, 0.62, 0.4), o * _x(Vector3(sx * 0.53, 1.12, -0.26), Vector3(-9, sx * -8.0, 0)), 0.07, 3)  # wings
	b.box("pad:#4c7c6c", Vector3(0.94, 0.2, 0.86), o * _x(Vector3(0, 0.5, 0.1)), 0.085, 4)
	var bt: Transform3D = o * _x(Vector3(0, 0.88, -0.4), Vector3(-9, 0, 0))
	for row: int in 3:
		for k: int in 4 - row % 2:
			b.add(PIPING, KitMesh.bevel_cylinder(0.026, 0.02, 0.009, 10), bt * _x(Vector3((k - (3 - row % 2) * 0.5) * 0.22, -0.06 + row * 0.19, 0.125), Vector3(90, 0, 0)))
	for k: int in 11:
		b.add(BRASS, KitMesh.bevel_cylinder(0.014, 0.012, 0.004, 8), o * _x(Vector3(-0.45 + k * 0.09, 0.21, 0.515), Vector3(90, 0, 0)))
	# A lace cloth where a head goes.
	b.box("pad:#eadfc6", Vector3(0.52, 0.3, 0.02), bt * _x(Vector3(0, 0.42, 0.135)), 0.008)
	for k: int in 7:
		b.add("pad:#eadfc6", KitMesh.bevel_cylinder(0.04, 0.016, 0.005, 10), bt * _x(Vector3(-0.225 + k * 0.075, 0.27, 0.127), Vector3(90, 0, 0)))
	var home: Vector3 = o * Vector3(0.12, 0.83, 0.02)
	var c: Node3D = _pivot(root, "Cushion", home)
	c.set_meta("home", home)
	var cb := KitMesh.Builder.new(4901, {}, "restored")
	cb.box("pad:#c9853a", Vector3(0.48, 0.46, 0.17), _x(Vector3.ZERO, Vector3(-16, 7, 0)), 0.08, 4)
	cb.add("pad:#8c5320", KitMesh.bevel_cylinder(0.03, 0.02, 0.009, 12), _x(Vector3.ZERO, Vector3(-16, 7, 0)) * _x(Vector3(0, 0, 0.078), Vector3(90, 0, 0)))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:  # tassels
			cb.add("pad:#8c5320", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.028, 0, 0), Vector3(0.022, 0.05, 0), Vector3(0.01, 0.065, 0), Vector3(0, 0.08, 0)]), 8), _x(Vector3.ZERO, Vector3(-16, 7, 0)) * _x(Vector3(sx * 0.225, sy * 0.215, 0), Vector3(0, 0, sx * (55.0 if sy < 0.0 else 125.0))))
	_put(c, cb)
