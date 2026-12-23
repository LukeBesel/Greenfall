extends RefCounted
## What belongs to the last mail (mail_run.gd): the mail boat, the bell buoys, the sacks, the
## landings with their letter boxes and the big bell. y = 0 is the sea.

const TideProps := preload("res://planet/planets/tidewell/tide_props.gd")
const GroveProps := preload("res://planet/planets/tidewell/grove_props.gd")
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "paint:#a08a60"
const CANVAS := "paint:#9c7f52"
const BLUE := "paint:#2f5f86"
const RED := "paint:#c8402f"
const CREAM := "paint:#f1e8d2"
const YELLOW := "paint:#f2b233"


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 420.0) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	root.add_child(mesh)
	return root


## The bow looks along +Z, the wheel stands aft. Before Lumi gets it going its paint is worn.
## nets: -1 has the mail aboard, else the song's deck with so many cut nets (song_props.gd).
static func boat(running: bool, plants: bool = false, nets: int = -1) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5201, {}, "restored" if running else "broken")
	var hull: Mesh = TideProps.hull_mesh(7.4, 2.7, 1.25, 0.6, 2.4, 0.42)
	var hx: Transform3D = KitMesh.xf(Vector3(0, -0.6, 0))
	TideProps.add_mesh(b, RED if running else "paint:#8d5a4c", hull, hx, 0)
	TideProps.add_mesh(b, "paint:#2c3a44", hull, hx, 1)
	var deck: float = 0.66
	b.box(TIMBER, Vector3(2.0, 0.06, 4.0), KitMesh.xf(Vector3(0, deck, -1.4)), 0.01)
	for x: float in [-1.0, 1.0]:  # coaming, open at the stern
		b.box(CREAM, Vector3(0.12, 0.34, 4.0), KitMesh.xf(Vector3(x * 1.14, deck + 0.15, -1.4)), 0.03)
	# A low cabin before the wheel: Lumi looks over it.
	b.box(CREAM, Vector3(1.9, 0.72, 1.9), KitMesh.xf(Vector3(0, deck + 0.36, 1.2)), 0.08)
	b.box(RED if running else "paint:#8d5a4c", Vector3(2.1, 0.09, 2.15), KitMesh.xf(Vector3(0, deck + 0.76, 1.2)), 0.04)
	for x: float in [-0.96, 0.96]:
		for z: float in [0.7, 1.6]:
			b.cyl("trim:warm" if running else "glass", 0.16, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x + 0.025, deck + 0.4, z)), 0.01, 12)
	# The post's sign on both cabin sides' ends: a cream envelope with a red flap.
	b.box("paint:navy", Vector3(0.9, 0.5, 0.05), KitMesh.xf(Vector3(0, deck + 0.4, 0.23)), 0.01)
	b.box(CREAM, Vector3(0.56, 0.34, 0.05), KitMesh.xf(Vector3(0, deck + 0.4, 0.2)), 0.006)
	for s: float in [-1.0, 1.0]:
		b.box(RED, Vector3(0.32, 0.03, 0.05), KitMesh.xf(Vector3(s * 0.13, deck + 0.49, 0.18), Vector3(0, 0, s * 28.0)), 0.003)
	# Wheel.
	b.cyl(TIMBER_DARK, 0.09, 0.62, KitMesh.xf(Vector3(0, deck, -0.55)), 0.02, 10)
	var hub := Vector3(0, deck + 0.68, -0.66)
	var ring := PackedVector3Array()
	for k: int in 13:
		var a: float = TAU * k / 12.0
		ring.append(hub + Vector3(cos(a) * 0.3, sin(a) * 0.3, 0))
	b.tube(TIMBER_DARK, ring, 0.028, 6, 0.0)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.rod(TIMBER, hub, hub + Vector3(cos(a), sin(a), 0) * 0.38, 0.016, 5)
	# Mast with a pennant, and the boat's bell.
	var foot := Vector3(0, deck + 0.8, 1.9)
	b.rod(YELLOW, foot, foot + Vector3(0, 2.3, 0), 0.05, 8)
	b.box(RED, Vector3(0.02, 0.34, 0.8), KitMesh.xf(foot + Vector3(0, 2.05, -0.42)), 0.004)
	b.box(CREAM, Vector3(0.026, 0.12, 0.8), KitMesh.xf(foot + Vector3(0, 2.05, -0.42)), 0.004)
	b.cyl("trim:warm" if running else "glass", 0.08, 0.14, KitMesh.xf(foot + Vector3(0, 2.3, 0)), 0.03, 8)
	# Sacks of old mail along the sides.
	if plants:
		GroveProps.cargo(b, deck)
	elif nets >= 0:
		load("res://planet/planets/tidewell/song_props.gd").call("cargo", b, deck, nets)
	for k: int in 0 if plants or nets >= 0 else 4:
		_sack(b, KitMesh.xf(Vector3(-0.72 if k % 2 == 0 else 0.72, deck + 0.03, -1.9 - 0.72 * floorf(k / 2.0)), Vector3(0, k * 71.0, 0)), 0.78)
	# The plough: two boards to a point at the waterline, and a rolled net over them.
	for s: float in [-1.0, 1.0]:
		b.box(YELLOW if running else "paint:#8a7a4e", Vector3(0.1, 0.72, 2.7), KitMesh.xf(Vector3(s * 0.92, 0.12, 3.5), Vector3(0, -s * 41.0, 0)), 0.03)
		b.box("dark_steel", Vector3(0.12, 0.1, 2.7), KitMesh.xf(Vector3(s * 0.94, 0.5, 3.52), Vector3(0, -s * 41.0, 0)), 0.02)
		b.rod("steel", Vector3(s * 0.8, 0.5, 2.5), Vector3(s * 1.3, 0.35, 3.0), 0.05, 6)
	for k: int in 7:  # rope fenders
		b.cyl(ROPE, 0.13, 0.42, KitMesh.xf(Vector3(1.42 if k % 2 == 0 else -1.42, 0.05, -2.6 + k * 0.62)), 0.06, 8)
	_done(root, b)
	if running:
		var lamp := OmniLight3D.new()
		lamp.position = foot + Vector3(0, 2.45, 0)
		lamp.light_color = Color(1.0, 0.8, 0.5)
		lamp.light_energy = 1.4
		lamp.omni_range = 11.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
	return root


static func _sack(b: KitMesh.Builder, at: Transform3D, size: float) -> void:
	# A tall bag, full at the bottom, tied under its ruffled top. Vector3(radius, height, edge).
	var bag := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0, 0), Vector3(0.4, 0.08, 0), Vector3(0.43, 0.22, 0),
		Vector3(0.4, 0.42, 0), Vector3(0.32, 0.6, 0), Vector3(0.2, 0.72, 0), Vector3(0.09, 0.79, 0),
		Vector3(0.11, 0.85, 0), Vector3(0.21, 0.96, 0.6), Vector3(0.15, 0.94, 0), Vector3(0, 0.84, 0)])
	var band := PackedVector3Array([Vector3(0.432, 0.27, 0), Vector3(0.436, 0.28, 0), Vector3(0.418, 0.4, 0), Vector3(0.405, 0.41, 0)])
	var fit: Transform3D = at * Transform3D(Basis().scaled(Vector3(size, size, size * 0.86)))
	b.add(CANVAS, KitMesh.lathe(bag, 12), fit)
	b.add(BLUE, KitMesh.lathe(band, 12), fit)
	b.cyl(ROPE, 0.115 * size, 0.06 * size, at * KitMesh.xf(Vector3(0, 0.76 * size, 0)), 0.02 * size, 8)
	b.box(CREAM, Vector3(0.22, 0.15, 0.02) * size, at * KitMesh.xf(Vector3(0, 0.54 * size, 0.315 * size), Vector3(-26, 0, 0)), 0.003)


## A mail sack afloat, kept up by two corks.
static func sack() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5202, {}, "restored")
	_sack(b, KitMesh.xf(Vector3(0, -0.3, -0.55), Vector3(62, 0, 0)), 1.7)
	for s: float in [-1.0, 1.0]:
		b.cyl("paint:#e06a2c", 0.2, 0.36, KitMesh.xf(Vector3(s * 0.75, -0.12, 0.15)), 0.09, 10)
	b.rod(ROPE, Vector3(-0.75, 0.1, 0.15), Vector3(0.75, 0.1, 0.15), 0.025, 5)
	return _done(root, b)


## A bell buoy: float, cage, bell and a top mark. It stands; mail_run.gd lays it on its side.
static func buoy(index: int, righted: bool, size: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5210 + index, {}, "restored" if righted else "broken")
	var col: String = RED if index % 2 == 0 else "paint:#2f7d6b"
	if not righted:
		col = "paint:#8d5a4c" if index % 2 == 0 else "paint:#5b7168"
	var t := Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO)
	b.cyl("paint:#2c3a44", 0.95, 0.4, t * KitMesh.xf(Vector3(0, -0.55, 0)), 0.12, 18)
	b.cyl(col, 1.05, 0.42, t * KitMesh.xf(Vector3(0, -0.18, 0)), 0.1, 18)
	b.cyl(CREAM, 0.8, 0.1, t * KitMesh.xf(Vector3(0, 0.24, 0)), 0.03, 16)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var foot := Vector3(cos(a) * 0.7, 0.3, sin(a) * 0.7)
		b.rod(col, t * foot, t * Vector3(cos(a) * 0.24, 2.3, sin(a) * 0.24), 0.05 * size, 7)
	for y: float in [1.0, 1.7]:
		var r: float = lerpf(0.7, 0.24, (y - 0.3) / 2.0)
		var ring := PackedVector3Array()
		for k: int in 13:
			ring.append(t * Vector3(cos(TAU * k / 12.0) * r, y, sin(TAU * k / 12.0) * r))
		b.tube(col, ring, 0.03 * size, 6, 0.0)
	# The bell under its yoke.
	b.cyl("paint:#c99a3f" if righted else "paint:#6d6748", 0.3, 0.12, t * KitMesh.xf(Vector3(0, 1.12, 0)), 0.03, 14)
	b.cyl("paint:#c99a3f" if righted else "paint:#6d6748", 0.23, 0.26, t * KitMesh.xf(Vector3(0, 1.22, 0)), 0.1, 14)
	b.rod("dark_steel", t * Vector3(0, 1.48, 0), t * Vector3(0, 1.75, 0), 0.03 * size, 6)
	b.cyl(col, 0.3, 0.08, t * KitMesh.xf(Vector3(0, 2.3, 0)), 0.02, 12)
	b.cyl(YELLOW if righted else "paint:#8a7a4e", 0.22, 0.4, t * KitMesh.xf(Vector3(0, 2.4, 0)), 0.1, 10)
	return _done(root, b)


## A floating landing with a letter box. Its open side looks along +Z, where the boat lies.
static func landing(filled: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5230, {}, "restored")
	for x: float in [-1.7, 0.0, 1.7]:
		b.cyl("paint:#3d6d86", 0.42, 3.4, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.0, -1.7)), 0.08, 14)
	for k: int in 12:
		b.box(TIMBER if k % 3 != 1 else TIMBER_DARK, Vector3(4.6, 0.09, 0.27), KitMesh.xf(Vector3(0, 0.46, -1.6 + k * 0.29)), 0.015)
	for x: float in [-2.1, 2.1]:
		for z: float in [-1.5, 1.5]:
			b.rod(TIMBER_DARK, Vector3(x, -0.6, z), Vector3(x, 1.35, z), 0.1, 8)
			b.cyl(CREAM, 0.13, 0.08, KitMesh.xf(Vector3(x, 1.35, z)), 0.03, 8)
		var rope := PackedVector3Array()
		for k: int in 7:
			rope.append(Vector3(x, 1.15 - 0.25 * sin(PI * k / 6.0), -1.5 + 0.5 * k))
		b.tube(ROPE, rope, 0.03, 6, 0.0)
	# The letter box: a rounded red box on a post.
	b.rod(TIMBER_DARK, Vector3(0, 0.5, -0.6), Vector3(0, 1.4, -0.6), 0.09, 8)
	b.box(RED, Vector3(0.85, 0.62, 0.62), KitMesh.xf(Vector3(0, 1.7, -0.6)), 0.1)
	b.box(CREAM, Vector3(0.56, 0.07, 0.04), KitMesh.xf(Vector3(0, 1.82, -0.28)), 0.01)
	b.box("paint:navy", Vector3(0.44, 0.24, 0.03), KitMesh.xf(Vector3(0, 1.6, -0.285)), 0.01)
	b.box(CREAM, Vector3(0.28, 0.15, 0.03), KitMesh.xf(Vector3(0, 1.6, -0.275)), 0.005)
	# The flag stands up while mail lies in the box.
	b.box(YELLOW, Vector3(0.04, 0.42, 0.14), KitMesh.xf(Vector3(0.46, 1.98 if filled else 1.7, -0.6), Vector3(0 if filled else 90, 0, 0)), 0.01)
	_done(root, b)
	root.add_child(_solid(Vector3(4.8, 1.0, 3.6), Vector3(0, 0.1, 0)))
	return root


static func _solid(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	return body


## The big bell halfway across: a buoy three times the size with a letter box of its own.
static func great_bell(righted: bool, filled: bool) -> Node3D:
	var root: Node3D = buoy(0, righted, 3.0)
	var b := KitMesh.Builder.new(5240, {}, "restored")
	b.box(RED, Vector3(0.85, 0.62, 0.5), KitMesh.xf(Vector3(0, 1.75, 2.2)), 0.1)
	b.box(CREAM, Vector3(0.56, 0.07, 0.04), KitMesh.xf(Vector3(0, 1.87, 2.46)), 0.01)
	b.box(YELLOW, Vector3(0.04, 0.42, 0.14), KitMesh.xf(Vector3(0.46, 2.03 if filled else 1.75, 2.2), Vector3(0 if filled else 90, 0, 0)), 0.01)
	_done(root, b)
	root.add_child(_solid(Vector3(5.2, 3.0, 5.2), Vector3.ZERO))
	return root


## The small cork floats that mark the lane.
static func float_mesh() -> Mesh:
	var b := KitMesh.Builder.new(5250, {}, "restored")
	b.cyl("paint:#e06a2c", 0.26, 0.4, KitMesh.xf(Vector3(0, -0.12, 0)), 0.1, 10)
	b.cyl(CREAM, 0.27, 0.1, KitMesh.xf(Vector3(0, 0.04, 0)), 0.02, 10)
	b.rod(TIMBER_DARK, Vector3(0, 0.2, 0), Vector3(0, 1.1, 0), 0.03, 6)
	b.box(YELLOW, Vector3(0.02, 0.24, 0.34), KitMesh.xf(Vector3(0, 0.98, 0.18)), 0.003)
	var made: MeshInstance3D = KitMesh.instance(b, "restored", true)
	for k: int in made.mesh.get_surface_count():
		made.mesh.surface_set_material(k, made.get_active_material(k))
	var mesh: Mesh = made.mesh
	made.free()
	return mesh
