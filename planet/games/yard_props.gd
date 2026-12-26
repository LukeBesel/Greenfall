extends RefCounted
## What the yard games are played with (planet/games/): the crew built it from what lay around.

const Reg := preload("res://planet/planets/tidewell/fun_regatta_props.gd")
const RIM_HIGH: float = 1.76     # the basket's rim over the ground, on a Scoopie's head
const RIM_R: float = 0.68
const BASKET_FOOT: float = 1.13
const CLOTH: Array = ["pad:#2f8f9d", "pad:#e8743b", "pad:#8a5a9e"]


static func _builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, "restored")


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 160.0) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	mesh.set_meta("no_collide", true)
	root.add_child(mesh)
	return root


## A woven basket to wear, with its points on a tag to every side.
static func basket(points: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6400 + points)
	var high: float = RIM_HIGH - BASKET_FOOT
	var cloth: String = CLOTH[(points - 1) % CLOTH.size()]
	b.cyl("wood:#7f6350", 0.4, 0.05, KitMesh.xf(Vector3(0, 0.02, 0)), 0.01, 18)
	for i: int in 18:  # the staves lean outward
		var a: float = TAU * i / 18.0
		b.rod(["wood:#a27a55", "wood:#8f6a47"][i % 2], Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4), Vector3(cos(a) * RIM_R, high, sin(a) * RIM_R), 0.034, 6)
	for k: int in 3:  # and bands of cloth hold them
		var t: float = [0.16, 0.52, 1.0][k]
		var r: float = lerpf(0.4, RIM_R, t) + 0.025
		var ring := PackedVector3Array()
		for i: int in 29:
			ring.append(Vector3(cos(TAU * i / 28.0) * r, high * t, sin(TAU * i / 28.0) * r))
		b.tube(cloth if k != 1 else "pad:#f1ead8", ring, 0.045 if k == 2 else 0.034, 7)
	_done(root, b)
	for s: int in 2:  # the points, read from the line and from behind
		var l: Label3D = Reg.words(str(points), Vector3(0, high * 0.5, 0), 0.62, 0.7, Color("#f6ead0"))
		l.position = Vector3((RIM_R + 0.06) * (1.0 if s == 0 else -1.0), high * 0.56, 0)
		l.rotation.y = PI * 0.5 * (1.0 if s == 0 else -1.0)
		l.outline_size = 3
		l.outline_modulate = Color("#27424d")
		root.add_child(l)
	return root


## The line to stand behind: a plank painted in stripes, held by a tyre at each end.
static func mark(half: float) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6410)
	var n: int = 9
	for i: int in n:
		b.box("pad:#f1ead8" if i % 2 else "pad:#2f8f9d", Vector3(half * 2.0 / n - 0.01, 0.07, 0.2), KitMesh.xf(Vector3(lerpf(-half, half, (i + 0.5) / n), 0.07, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.cyl("rubber", 0.3, 0.2, KitMesh.xf(Vector3(s * (half + 0.28), 0, 0)), 0.06, 18)
		b.cyl("pad:#e8743b", 0.15, 0.22, KitMesh.xf(Vector3(s * (half + 0.28), 0.0, 0)), 0.02, 14)
	return _done(root, b)


## Nothing to see: it keeps Lumi behind the line.
static func fence(wide: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, 2.4, 0.2)
	c.shape = box
	c.position.y = 1.2
	body.add_child(c)
	return body


## The crate a stack of tins stands on: solid, its top at 0.95 m.
static func crate(seed_: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6430 + seed_)
	var wood: Array = ["wood:#8f6a47", "wood:#a27a55", "wood:#7f6350"]
	for s: float in [-1.0, 1.0]:
		for i: int in 5:
			b.box(wood[(i + int(s) + 1) % 3], Vector3(1.3, 0.16, 0.04), KitMesh.xf(Vector3(0, 0.1 + i * 0.178, s * 0.34)), 0.01)
		for x: float in [-1.0, 1.0]:
			b.box(wood[2], Vector3(0.08, 0.93, 0.08), KitMesh.xf(Vector3(x * 0.6, 0.465, s * 0.3)), 0.012)
	for x: float in [-1.0, 1.0]:
		for i: int in 5:
			b.box(wood[i % 3], Vector3(0.04, 0.16, 0.66), KitMesh.xf(Vector3(x * 0.65, 0.1 + i * 0.178, 0)), 0.01)
	for i: int in 4:
		b.box(wood[(i * 2) % 3], Vector3(1.36, 0.04, 0.17), KitMesh.xf(Vector3(0, 0.93, -0.262 + i * 0.175)), 0.008)
	b.box(CLOTH[(seed_ / 6) % 3], Vector3(1.38, 0.2, 0.012), KitMesh.xf(Vector3(0, 0.82, 0.368)), 0.004)  # a strip of cloth toward the line
	_done(root, b)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.36, 0.95, 0.72)
	c.shape = box
	c.position.y = 0.475
	body.add_child(c)
	root.add_child(body)
	return root


## An old food tin, its label in one of the yard's colours. Its middle is the origin.
static func tin(seed_: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6460 + seed_ % 3)
	b.cyl("pad:#a9b3b7", 0.15, 0.34, KitMesh.xf(Vector3(0, -0.17, 0)), 0.012, 18)
	b.cyl(CLOTH[seed_ % 3], 0.1525, 0.22, KitMesh.xf(Vector3(0, -0.11, 0)), 0.003, 18)
	b.cyl("pad:#f1ead8", 0.154, 0.06, KitMesh.xf(Vector3(0, -0.03, 0)), 0.002, 18)
	return _done(root, b)


## A wide old pipe out of the ground: solid, its mouth at PIPE_HIGH and dark inside.
const PIPE_R: float = 0.62
const PIPE_HIGH: float = 0.34

static func pipe(seed_: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6480 + seed_)
	b.cyl("steel", PIPE_R, PIPE_HIGH, KitMesh.xf(Vector3.ZERO), 0.03, 28)
	b.cyl("pad:#0d0b0a", PIPE_R - 0.075, 0.03, KitMesh.xf(Vector3(0, PIPE_HIGH - 0.015, 0)), 0.002, 28)  # its dark inside, just under the rim
	var ring := PackedVector3Array()
	for i: int in 29:
		ring.append(Vector3(cos(TAU * i / 28.0) * (PIPE_R - 0.03), PIPE_HIGH, sin(TAU * i / 28.0) * (PIPE_R - 0.03)))
	b.tube(CLOTH[seed_ % 3], ring, 0.06, 8)
	_done(root, b)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = PIPE_R
	shape.height = PIPE_HIGH
	c.shape = shape
	c.position.y = PIPE_HIGH * 0.5
	body.add_child(c)
	root.add_child(body)
	return root


const BALE := Vector3(1.5, 0.8, 1.1)

## A pressed bale for the tower: scraps of colour, two straps. Its middle is the origin.
static func bale(seed_: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6500 + seed_ % 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + seed_ % 6
	b.box("pad:#7d8687", BALE * 0.96, KitMesh.xf(Vector3.ZERO), 0.05)
	var tints: Array = ["pad:#e8743b", "pad:#2f8f9d", "pad:#8a5a9e", "pad:#f1ead8", "pad:#c9a13b", "pad:#a9b3b7"]
	for i: int in 26:  # crushed pieces that show on its sides
		var size := Vector3(rng.randf_range(0.16, 0.42), rng.randf_range(0.1, 0.24), BALE.z + rng.randf_range(-0.02, 0.03))
		var at := Vector3(rng.randf_range(-0.5, 0.5) * (BALE.x - size.x), rng.randf_range(-0.5, 0.5) * (BALE.y - size.y), 0)
		b.box(tints[i % 6], size, KitMesh.xf(at, Vector3(0, 0, rng.randf_range(-4, 4))), 0.012)
	for x: float in [-0.42, 0.42]:
		b.box("pad:#17130f", Vector3(0.07, BALE.y + 0.02, BALE.z + 0.06), KitMesh.xf(Vector3(x, 0, 0)), 0.01)
	return _done(root, b)


## A crane's mast, and its arm with the trolley's rail: the arm's middle is over the origin.
static func mast(side: float, high: float) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6510)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.22, 0.22]:
			b.rod("pad:#c9a13b", Vector3(side + x, 0, z), Vector3(side + x, high, z), 0.045, 8)
	for i: int in int(high / 0.8):
		var y: float = i * 0.8
		for z: float in [-0.22, 0.22]:
			b.rod("pad:#c9a13b", Vector3(side - 0.22, y, z), Vector3(side + 0.22, y + 0.8, z), 0.024, 6)
	b.box("steel", Vector3(1.4, 0.16, 1.4), KitMesh.xf(Vector3(side, 0.08, 0)), 0.03)
	return _done(root, b)


static func jib(side: float) -> Node3D:
	var root := Node3D.new()
	var b := _builder(6511)
	var long_: float = absf(side) * 2.0
	b.box("pad:#c9a13b", Vector3(long_ + 0.6, 0.2, 0.2), KitMesh.xf(Vector3.ZERO), 0.02)
	b.box("steel", Vector3(0.75, 0.75, 0.75), KitMesh.xf(Vector3(side, 0, 0)), 0.04)
	return _done(root, b)


## The trolley with its hook, the bale hangs HOOK_M under it.
const HOOK_M: float = 1.3

static func hook() -> Node3D:
	var root := Node3D.new()
	var b := _builder(6512)
	b.box("pad:#e8743b", Vector3(0.55, 0.26, 0.42), KitMesh.xf(Vector3(0, -0.12, 0)), 0.03)
	b.rod("steel", Vector3(0, -0.2, 0), Vector3(0, -HOOK_M + 0.65, 0), 0.025, 8)
	for x: float in [-0.42, 0.42]:
		b.rod("steel", Vector3(0, -HOOK_M + 0.67, 0), Vector3(x, -HOOK_M + 0.4, 0), 0.02, 6)
	return _done(root, b)
