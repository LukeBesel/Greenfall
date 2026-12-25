extends RefCounted
## What belongs to the walking forest (grove_run.gd): the young mangroves, their trays, and the
## things Mr. Haddow left on the islets. y = 0 is the ground, +Z the front.

const Outskirts := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const BARK := "paint:#5c4836"
const LEAF := "paint:#4f8a3c"
const LEAF_LIGHT := "paint:#7db04f"
const FELT := "paint:#4d4a5e"

static var _felt: StandardMaterial3D


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 420.0) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	_soften(mesh)
	root.add_child(mesh)
	return root


## The kit's paints lie on plate metal; the hat is felt, so it gets a plain matt surface.
static func _soften(mesh: MeshInstance3D) -> void:
	for i: int in mesh.mesh.get_surface_count():
		if (mesh.mesh as ArrayMesh).surface_get_name(i) != FELT:
			continue
		if _felt == null:
			_felt = StandardMaterial3D.new()
			_felt.albedo_color = Color(FELT.trim_prefix("paint:"))
			_felt.roughness = 1.0
			_felt.metallic_specular = 0.1
		mesh.set_surface_override_material(i, _felt)


## A leaf: a flat pointed blade from `foot` along `dir`.
static func _leaf(b: KitMesh.Builder, key: String, foot: Vector3, dir: Vector3, size: float) -> void:
	var t := Transform3D(Basis.looking_at(-dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT), foot + dir.normalized() * size * 0.5)
	b.add(key, KitMesh.pebble(0), t * Transform3D(Basis().scaled(Vector3(size * 0.22, size * 0.045, size * 0.55)), Vector3.ZERO))


static func _young(b: KitMesh.Builder, at: Transform3D, index: int, roots: bool) -> void:
	var top: Vector3 = at * Vector3(0.03, 0.62, 0.0)
	b.rod(BARK, at * Vector3(0, 0.16, 0), top, 0.025, 6)
	if roots:
		for k: int in 5:
			var a: float = TAU * k / 5.0 + index
			b.tube(BARK, PackedVector3Array([at * Vector3(cos(a) * 0.27, -0.12, sin(a) * 0.27), at * Vector3(cos(a) * 0.19, 0.16, sin(a) * 0.19), at * Vector3(0, 0.33, 0)]), 0.015, 5, 0.3)
	for k: int in 7:
		var a: float = TAU * k / 3.0 + 0.5 * k + index
		_leaf(b, LEAF if k % 2 == 0 else LEAF_LIGHT, at * Vector3(0.02, 0.36 + 0.045 * k, 0), at.basis * Vector3(cos(a), 0.55, sin(a)), 0.34)


## Where a mangrove goes: a stake with a ribbon, then the young tree on its first roots.
static func spot(index: int, planted: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5300 + index, {}, "restored")
	if planted:
		_young(b, Transform3D(Basis().scaled(Vector3.ONE * 1.5), Vector3.ZERO), index, true)
	else:
		b.rod(TIMBER, Vector3(0, -0.3, 0), Vector3(0, 1.15, 0), 0.035, 7)
		b.box(RED, Vector3(0.02, 0.16, 0.4), KitMesh.xf(Vector3(0, 1.03, 0.21), Vector3(0, 0, 6)), 0.004)
	return _done(root, b)


## The same place once the islet is done: a stand of grown trees.
static func stand(index: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5320 + index, {}, "restored")
	Outskirts._mangrove(b, index % 2, true)
	return _done(root, b, 900.0)


## A tray of young mangroves. `taken`: the empty tray.
static func _tray(b: KitMesh.Builder, at: Transform3D, taken: bool, index: int) -> void:
	b.box(TIMBER, Vector3(1.05, 0.05, 0.7), at * KitMesh.xf(Vector3(0, 0.03, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER_DARK, Vector3(1.1, 0.2, 0.05), at * KitMesh.xf(Vector3(0, 0.1, s * 0.35)), 0.01)
		b.box(TIMBER_DARK, Vector3(0.05, 0.2, 0.7), at * KitMesh.xf(Vector3(s * 0.52, 0.1, 0)), 0.01)
	if taken:
		return
	b.box("paint:#4a3a2c", Vector3(0.98, 0.1, 0.62), at * KitMesh.xf(Vector3(0, 0.1, 0)), 0.01)
	for k: int in 3:
		_young(b, at * KitMesh.xf(Vector3(-0.32 + 0.32 * k, 0.04, 0.06 * (k % 2) - 0.03), Vector3(0, 50 * k, 0)), index * 3 + k, false)


## On the quay's landing, its deck at 0.5 m.
static func trays(taken: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5340, {}, "restored")
	for k: int in 3:
		_tray(b, KitMesh.xf(Vector3(-1.35, 0.5, -0.95 + 0.85 * k), Vector3(0, 90.0 + (k - 1) * 4.0, 0)), taken, k)
	return _done(root, b)


## On the mail boat's deck, in place of the sacks.
static func cargo(b: KitMesh.Builder, deck: float) -> void:
	for k: int in 4:
		_tray(b, KitMesh.xf(Vector3(-0.62 if k % 2 == 0 else 0.62, deck + 0.03, -1.9 - 0.8 * floorf(k / 2.0)), Vector3(0, 0, 0)), false, k)


## What Mr. Haddow left, as it lies there and as Lumi leaves it.
static func find(kind: String, righted: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5350, {}, "restored" if righted else "broken")
	match kind:
		"chair": _chair(b, righted)
		"sign": _sign(b, righted)
		"kettle": _stove(b, root, righted)
		"turtle": _turtle(b, root, righted)
		"hat":
			b.cyl(TIMBER_DARK, 0.34, 0.42, KitMesh.xf(Vector3.ZERO), 0.05, 10)
			if not righted:
				_hat(b, KitMesh.xf(Vector3(0, 0.44, 0), Vector3(180, 20, 0)) * KitMesh.xf(Vector3(0, -0.24, 0)), true)
	return _done(root, b)


static func _chair(b: KitMesh.Builder, up: bool) -> void:
	var t: Transform3D = Transform3D.IDENTITY if up else KitMesh.xf(Vector3(0, 0.16, 0), Vector3(84, 25, 0)) * KitMesh.xf(Vector3(0, -0.4, 0))
	for x: float in [-0.36, 0.36]:
		b.rod(TIMBER, t * Vector3(x, 0.0, 0.55), t * Vector3(x, 1.15, -0.55), 0.03, 7)
		b.rod(TIMBER, t * Vector3(x * 0.88, 0.0, -0.45), t * Vector3(x * 0.88, 0.62, 0.5), 0.03, 7)
	for e: Array in [[1.13, -0.53], [0.6, 0.48]]:
		b.rod(TIMBER_DARK, t * Vector3(-0.4, e[0], e[1]), t * Vector3(0.4, e[0], e[1]), 0.026, 7)
	# The cloth hangs between the two bars, in stripes.
	var steps: int = 7
	for k: int in steps:
		var p: Array[Vector3] = []
		for q: int in 2:
			var f: float = float(k + q) / steps
			p.append(Vector3(0, lerpf(1.13, 0.6, f) - 0.34 * sin(PI * f), lerpf(-0.53, 0.48, f)))
		var mid: Vector3 = (p[0] + p[1]) * 0.5
		var tilt: float = -rad_to_deg(atan2(p[1].y - p[0].y, p[1].z - p[0].z))
		for s: int in 5:
			b.box(CREAM if s % 2 == 0 else "paint:#3f86a8", Vector3(0.135, 0.014, p[0].distance_to(p[1]) + 0.01), t * KitMesh.xf(mid + Vector3(-0.27 + 0.135 * s, 0, 0), Vector3(tilt, 0, 0)), 0.002)


static func _sign(b: KitMesh.Builder, up: bool) -> void:
	var t: Transform3D = Transform3D.IDENTITY if up else KitMesh.xf(Vector3(0, 0.1, -0.6), Vector3(82, 12, 0))
	b.rod(TIMBER_DARK, t * Vector3(0, -0.3, 0), t * Vector3(0, 1.75, 0), 0.055, 8)
	b.box(CREAM, Vector3(1.25, 0.72, 0.06), t * KitMesh.xf(Vector3(0, 1.4, 0.07)), 0.02)
	# A gull in a red ring, crossed out.
	var ring := PackedVector3Array()
	for k: int in 17:
		ring.append(t * Vector3(cos(TAU * k / 16.0) * 0.27, 1.4 + sin(TAU * k / 16.0) * 0.27, 0.115))
	for s: float in [-1.0, 1.0]:
		b.tube("paint:#2c3a44", PackedVector3Array([t * Vector3(0, 1.36, 0.11), t * Vector3(s * 0.09, 1.45, 0.11), t * Vector3(s * 0.19, 1.39, 0.11)]), 0.018, 5, 0.3)
	b.tube(RED, ring, 0.026, 6, 0.0)
	b.rod(RED, t * Vector3(-0.19, 1.59, 0.12), t * Vector3(0.19, 1.21, 0.12), 0.024, 6)


static func _stove(b: KitMesh.Builder, root: Node3D, lit: bool) -> void:
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.18, 0.18]:
			b.rod("dark_steel", Vector3(x, 0, z), Vector3(x, 0.24, z), 0.03, 6)
	b.box("dark_steel", Vector3(0.66, 0.5, 0.54), KitMesh.xf(Vector3(0, 0.48, 0)), 0.05)
	b.box("trim:warm" if lit else "paint:#1d1f22", Vector3(0.3, 0.2, 0.03), KitMesh.xf(Vector3(-0.08, 0.46, 0.275)), 0.02)
	b.rod("dark_steel", Vector3(0.2, 0.7, -0.14), Vector3(0.2, 1.75, -0.14), 0.065, 9)
	b.cyl("dark_steel", 0.13, 0.05, KitMesh.xf(Vector3(0.2, 1.78, -0.14)), 0.015, 10)
	# The kettle, with its spout and handle.
	var k: Transform3D = KitMesh.xf(Vector3(-0.12, 0.73, 0.04), Vector3(0, 25, 0)) if lit else KitMesh.xf(Vector3(-0.62, 0.13, 0.3), Vector3(0, 60, 80))
	b.cyl("paint:#2f6f8f", 0.16, 0.2, k, 0.06, 14)
	b.cyl("paint:#24576f", 0.09, 0.05, k * KitMesh.xf(Vector3(0, 0.2, 0)), 0.02, 12)
	b.rod("paint:#2f6f8f", k * Vector3(0.13, 0.08, 0), k * Vector3(0.28, 0.2, 0), 0.025, 7)
	b.tube("dark_steel", PackedVector3Array([k * Vector3(-0.13, 0.17, 0), k * Vector3(-0.08, 0.36, 0), k * Vector3(0.08, 0.36, 0), k * Vector3(0.13, 0.17, 0)]), 0.014, 6, 0.3)
	if lit:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.62, 0.3)
		glow.light_energy = 1.2
		glow.omni_range = 4.0
		glow.position = Vector3(-0.08, 0.5, 0.6)
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 50.0
		root.add_child(glow)


## The net post stays; the turtle is a node of her own, so that she can walk to the sea.
static func _turtle(b: KitMesh.Builder, root: Node3D, freed: bool) -> void:
	b.rod(TIMBER_DARK, Vector3(1.1, -0.3, -0.4), Vector3(1.1, 1.3, -0.4), 0.06, 8)
	if freed:
		return
	var turtle := MeshInstance3D.new()
	turtle.name = "Turtle"
	turtle.mesh = FaunaModels.mesh("turtle")
	turtle.material_override = FaunaModels.still(turtle.mesh)
	turtle.scale = Vector3.ONE * 3.4
	root.add_child(turtle)
	# Loops of rope over her shell, tied to the post.
	for k: int in 5:
		var z: float = -0.5 + 0.25 * k
		var arch := PackedVector3Array()
		for q: int in 9:
			var a: float = PI * q / 8.0
			arch.append(Vector3(cos(a) * 0.72, sin(a) * 0.5 * (1.0 - 0.35 * absf(z)), z + 0.12 * sin(q * 1.7)))
		b.tube(ROPE, arch, 0.016, 5, 0.0)
	for k: int in 5:
		var side: float = -0.5 + 0.25 * k
		b.tube(ROPE, PackedVector3Array([Vector3(side, 0.05, -0.62), Vector3(side * 0.8, 0.48 - 0.4 * absf(side), -0.2), Vector3(side * 0.8, 0.48 - 0.4 * absf(side), 0.25), Vector3(side, 0.05, 0.62)]), 0.016, 5, 0.3)
	b.tube(ROPE, PackedVector3Array([Vector3(0.4, 0.3, -0.3), Vector3(0.8, 0.2, -0.4), Vector3(1.1, 0.8, -0.4)]), 0.02, 5, 0.3)


static func _hat(b: KitMesh.Builder, t: Transform3D, nest: bool) -> void:
	var felt := PackedVector3Array([Vector3(0.0, 0, 0), Vector3(0.38, 0, 0), Vector3(0.4, 0.02, 0), Vector3(0.38, 0.035, 0), Vector3(0.22, 0.045, 0), Vector3(0.21, 0.2, 0), Vector3(0.17, 0.25, 0), Vector3(0, 0.24, 0)])
	b.add(FELT, KitMesh.lathe(felt, 18), t)
	b.cyl("paint:#b98a3a", 0.216, 0.05, t * KitMesh.xf(Vector3(0, 0.055, 0)), 0.01, 18)
	if not nest:
		return
	# Upside down it is a nest: straw over the brim, three eggs.
	var up: Transform3D = t * KitMesh.xf(Vector3(0, -0.02, 0), Vector3(180, 0, 0))
	for k: int in 14:
		var a: float = TAU * k / 14.0
		b.rod("paint:#c9ad66", up * Vector3(cos(a) * 0.27, 0.03 + 0.02 * (k % 3), sin(a) * 0.27), up * Vector3(cos(a + 1.1) * 0.25, 0.05 + 0.02 * (k % 2), sin(a + 1.1) * 0.25), 0.014, 4)
	for k: int in 3:
		b.add("paint:#cfd8c4", KitMesh.pebble(2), up * Transform3D(Basis().scaled(Vector3(0.065, 0.08, 0.065)), Vector3(cos(TAU * k / 3.0) * 0.08, 0.07, sin(TAU * k / 3.0) * 0.08)))


## The hook on the quay's letter box post, and the hat on it at the end.
static func hook(hung: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5360, {}, "restored")
	b.rod(TIMBER_DARK, Vector3(1.45, 0.4, -0.9), Vector3(1.45, 2.25, -0.9), 0.06, 8)
	b.rod("dark_steel", Vector3(1.45, 2.1, -0.9), Vector3(1.45, 2.16, -0.6), 0.025, 6)
	if hung:
		_hat(b, KitMesh.xf(Vector3(1.45, 2.08, -0.62), Vector3(62, 0, 0)), false)
	return _done(root, b)
