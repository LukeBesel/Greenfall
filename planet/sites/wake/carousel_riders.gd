extends RefCounted
## Who rides past in the carousel act (act_carousel.gd), and the pail they ride in. A rider sits on
## y = 0 looking at -z, about half a metre tall.

const FUR := "pad:#80552f"
const FUR_PALE := "pad:#c39a68"


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"gnome":
			var g: Node3D = EggProps.gnome(0)
			g.rotation.y = PI
			g.scale = Vector3.ONE * 1.12
			g.position.y = 0.02
			root.add_child(g)
		"cone":
			root.add_child(_mesh("wake:cone", _cone))
		_:
			root.add_child(_mesh("wake:teddy", _teddy))
	return root


## How deep each sits in the pail: the teddy's legs hang over the rim.
static func sits_at(kind: String) -> float:
	return {"gnome": -0.98, "cone": -0.93}.get(kind, -0.79)


static func pail() -> Node3D:
	return _mesh("wake:pail", _pail)


static func _mesh(key: String, make: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached(key, make) as Mesh
	KitMat.apply(mi, "repaired", true)
	return mi


## An egg of a body part: r across, long along +y of t, fatter below when low > 0.
static func _egg(b: KitMesh.Builder, key: String, r: float, long: float, t: Transform3D, low: float = 0.0, sides: int = 16) -> void:
	var p := PackedVector3Array()
	for k: int in 11:
		var a: float = -PI * 0.5 + PI * k / 10.0
		p.append(Vector3(maxf(0.0, cos(a) * r * (1.0 - low * sin(a))), sin(a) * long * 0.5, 0))
	b.add(key, KitMesh.lathe(p, sides), t, 0.5, 0.35)


static func _limb(b: KitMesh.Builder, key: String, from: Vector3, to: Vector3, r: float) -> void:
	_egg(b, key, r, from.distance_to(to) + r, Transform3D(KitMesh.look_y(from, to - from).basis, (from + to) * 0.5), 0.0, 12)


static func _teddy() -> Mesh:
	var b := KitMesh.Builder.new(331, {}, "repaired")
	_egg(b, FUR, 0.135, 0.31, KitMesh.xf(Vector3(0, 0.15, 0.02)), 0.16)
	_egg(b, FUR_PALE, 0.092, 0.2, KitMesh.xf(Vector3(0, 0.145, -0.058)), 0.1)
	_egg(b, FUR, 0.128, 0.235, KitMesh.xf(Vector3(0.008, 0.385, -0.005), Vector3(0, 0, -7)), 0.06, 18)
	_egg(b, FUR_PALE, 0.06, 0.095, KitMesh.xf(Vector3(0.004, 0.352, -0.105), Vector3(-80, 0, 0)))
	b.add("paint:#1d1715", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.022, 0.018, 0.016)), Vector3(0.004, 0.368, -0.153)))
	b.tube("paint:#2a211c", PackedVector3Array([Vector3(-0.022, 0.334, -0.143), Vector3(0.004, 0.327, -0.149), Vector3(0.004, 0.364, -0.155)]), 0.0035, 4)
	for s: float in [-1.0, 1.0]:
		# Ears: one stands, one has had a hard life.
		var ear: Transform3D = KitMesh.xf(Vector3(s * 0.098 + 0.008, 0.488 - (0.02 if s > 0.0 else 0.0), 0.0), Vector3(0, 0, s * (-28.0 if s < 0.0 else -62.0)))
		b.add(FUR, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.018, 0), Vector3(0.045, -0.014, 0), Vector3(0.054, 0.0, 0), Vector3(0.045, 0.014, 0), Vector3(0, 0.018, 0)]), 14), ear * KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)), 0.5, 0.2)
		b.add(FUR_PALE, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.006, 0), Vector3(0.032, -0.003, 0), Vector3(0, 0.006, 0)]), 12), ear * KitMesh.xf(Vector3(0, 0, -0.017), Vector3(90, 0, 0)), 0.5, 0.2)
		# Arms up on the rim, legs out in front.
		_limb(b, FUR, Vector3(s * 0.115, 0.255, 0.0), Vector3(s * 0.2, 0.225, -0.115), 0.045)
		_limb(b, FUR, Vector3(s * 0.075, 0.05, -0.03), Vector3(s * 0.125, 0.045, -0.2), 0.054)
		b.add(FUR_PALE, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.006, 0), Vector3(0.036, -0.004, 0), Vector3(0.036, 0.004, 0), Vector3(0, 0.008, 0)]), 12), KitMesh.xf(Vector3(s * 0.134, 0.045, -0.248), Vector3(-90, 0, 0)), 0.5, 0.2)
	# Eyes that never matched: one bead, one shirt button.
	b.add("paint:#17120f", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.012, 0), Vector3(0.016, 0, 0), Vector3(0, 0.012, 0)]), 10), KitMesh.xf(Vector3(-0.044, 0.418, -0.114), Vector3(-75, 0, 0)))
	b.add("paint:#3f6a78", KitMesh.bevel_cylinder(0.021, 0.008, 0.002, 12), KitMesh.xf(Vector3(0.056, 0.412, -0.112), Vector3(-72, -20, 0)))
	# A patch with its stitches, and a bow somebody tied in a hurry.
	b.box("pad:#5c6f8c", Vector3(0.07, 0.065, 0.012), KitMesh.xf(Vector3(0.068, 0.19, -0.115), Vector3(6, -32, 9)), 0.005)
	for k: int in 4:
		b.box("paint:#e3d6b8", Vector3(0.016, 0.004, 0.004), KitMesh.xf(Vector3(0.042 + 0.017 * k, 0.224 + 0.002 * k, -0.127 + 0.007 * k), Vector3(0, -32, 80)), 0.001)
	var neck := PackedVector3Array()
	for k: int in 15:
		neck.append(Vector3(cos(TAU * k / 14.0) * 0.092, 0.285 + 0.004 * sin(k * 2.0), sin(TAU * k / 14.0) * 0.092))
	b.tube("pad:#9c2f2a", neck, 0.016, 6)
	for s: float in [-1.0, 1.0]:
		_egg(b, "pad:#9c2f2a", 0.028, 0.085, KitMesh.xf(Vector3(s * 0.042, 0.287 + 0.006 * s, -0.112), Vector3(0, 0, 82 * s)), 0.3, 10)
	return b.commit(null, true)


static func _cone() -> Mesh:
	var b := KitMesh.Builder.new(332, {}, "repaired")
	b.box("rubber", Vector3(0.36, 0.035, 0.36), KitMesh.xf(Vector3(0, 0.02, 0)), 0.014, 2)
	var orange := PackedVector3Array([Vector3(0, 0.03, 0), Vector3(0.155, 0.03, 0), Vector3(0.15, 0.06, 0), Vector3(0.032, 0.54, 0), Vector3(0.024, 0.555, 0), Vector3(0.015, 0.55, 0), Vector3(0, 0.45, 0)])
	b.add("paint:#d2521b", KitMesh.lathe(orange, 24), Transform3D.IDENTITY)
	for y: Vector2 in [Vector2(0.15, 0.225), Vector2(0.4, 0.45)]:
		var r0: float = lerpf(0.15, 0.032, (y.x - 0.06) / 0.48) + 0.003
		var r1: float = lerpf(0.15, 0.032, (y.y - 0.06) / 0.48) + 0.003
		b.add("paint:#dedbd0", KitMesh.lathe(PackedVector3Array([Vector3(r0 - 0.004, y.x, 0), Vector3(r0, y.x, 1), Vector3(r1, y.y, 1), Vector3(r1 - 0.004, y.y, 0)]), 24), Transform3D.IDENTITY)
	# The scarf: two turns of thick knitting in stripes, one end long, one end lost to something.
	for q: Array in [[0.3, 0.115, 0.03], [0.335, 0.103, 0.027]]:
		var stripes: int = 10
		for s: int in stripes:
			var arc := PackedVector3Array()
			for k: int in 5:
				var a: float = TAU * (s + k / 4.0) / stripes
				arc.append(Vector3(cos(a) * float(q[1]), float(q[0]) + 0.012 * sin(a * 2.0), sin(a) * float(q[1])))
			b.tube("pad:#a83a30" if s % 2 == 0 else "pad:#e2d3ae", arc, float(q[2]), 8)
	for tail: Array in [[Vector3(0.05, 0.3, -0.12), 5, 9.0], [Vector3(-0.02, 0.295, -0.125), 2, -13.0]]:
		for k: int in int(tail[1]):
			var t: Transform3D = KitMesh.xf(tail[0], Vector3(14, 0, float(tail[2]))) * KitMesh.xf(Vector3(0, -0.028 - k * 0.046, -0.004 * k))
			b.box("pad:#a83a30" if k % 2 == 0 else "pad:#e2d3ae", Vector3(0.062, 0.049, 0.02), t, 0.008, 2)
			if k == int(tail[1]) - 1:
				for f: int in 4:
					b.rod("pad:#e2d3ae", t * Vector3(-0.022 + f * 0.015, -0.02, 0), t * Vector3(-0.026 + f * 0.017, -0.062, 0.003), 0.004, 4)
	return b.commit(null, true)


## A dented pail on a pulley: the origin is where the cord runs through the wheel.
static func _pail() -> Mesh:
	var b := KitMesh.Builder.new(333, {}, "repaired")
	b.add("paint:#4d6d70", KitMesh.lathe(PackedVector3Array([Vector3(0, -1.1, 0), Vector3(0.2, -1.1, 1), Vector3(0.27, -0.8, 1), Vector3(0.29, -0.795, 0), Vector3(0.29, -0.775, 0), Vector3(0.262, -0.77, 0), Vector3(0.245, -0.82, 1), Vector3(0.19, -1.03, 1), Vector3(0, -1.03, 0)]), 26), Transform3D.IDENTITY)
	for q: Vector2 in [Vector2(-1.06, 0.213), Vector2(-0.9, 0.251)]:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(q.y - 0.01, q.x, 0), Vector3(q.y + 0.006, q.x, 1), Vector3(q.y + 0.012, q.x + 0.03, 1), Vector3(q.y - 0.004, q.x + 0.03, 0)]), 26), Transform3D.IDENTITY)
	var bail := PackedVector3Array()
	for k: int in 13:
		var a: float = PI * k / 12.0
		bail.append(Vector3(cos(a) * 0.285, -0.8 + pow(sin(a), 0.8) * 0.62, 0))
	b.tube("dark_steel", bail, 0.012, 7)
	for s: float in [-1.0, 1.0]:
		b.add("dark_steel", KitMesh.bolt(0.03, 0.03), KitMesh.xf(Vector3(s * 0.27, -0.81, 0), Vector3(0, 0, -s * 90.0)))
	b.rod("dark_steel", Vector3(0, -0.2, 0), Vector3(0, -0.09, 0), 0.014, 7)
	for z: float in [-0.035, 0.035]:
		b.box("paint:#33302d", Vector3(0.055, 0.19, 0.012), KitMesh.xf(Vector3(0, 0.01, z)), 0.006)
	var wheel := PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0.072, -0.02, 1), Vector3(0.05, 0.0, 0), Vector3(0.072, 0.02, 1), Vector3(0, 0.02, 0)])
	b.add("paint:#8d6b2f", KitMesh.lathe(wheel, 18), KitMesh.xf(Vector3(0, 0.055, 0), Vector3(90, 0, 0)))
	b.rod("dark_steel", Vector3(0, 0.055, -0.05), Vector3(0, 0.055, 0.05), 0.012, 7)
	return b.commit(null, true)
