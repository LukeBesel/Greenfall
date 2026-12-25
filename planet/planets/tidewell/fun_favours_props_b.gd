extends RefCounted
## Looks of the later four favours (fun_favours.gd): Corran's pipes and the birds' bath, the ferry's
## lantern theatre, the terns' posts, Far Rig's old lockers and its telephone. y = 0 is the ground,
## +Z the front.

const P := preload("res://planet/planets/tidewell/fun_favours_props.gd")
const Outer := preload("res://planet/planets/tidewell/outer_props.gd")
const PIPE_BLUE := "paint:#3d6d86"
const MOSS: Array[String] = ["paint:#5d7a34", "paint:#6f8a3a", "paint:#4c6a30"]


static func board() -> Array:
	var show_: Node3D = theatre()
	for k: int in 3:
		var t: Node3D = tier(k)
		t.position = Vector3(0, TIER_Y[k], 0)
		show_.add_child(t)
		var s: Node3D = shade(t)
		show_.add_child(s)
		set_shade(s, t.transform)
	var open_locker: Node3D = locker(0)
	(open_locker.get_node("Door") as Node3D).rotation = door_open(0)
	var out: Array = [[show_, "theatre"], [crank(0), "crank"], [card(0), "card"], [pipe_piece(true, 0), "wet"], [pipe_piece(false, 1), "dry"], [pipe_joint(true), "joint"],
		[leak(), "leak"], [valve_end("true", 0), "valve"], [valve_end("horn", 1), "horn"], [valve_end("shower", 2), "shower"], [tub(), "tub"], [bird_bath(), "bath"],
		[tern_post(0, true), "post"], [sardines(), "box"], [tin(), "tin"], [open_locker, "locker"], [locker(1), "chest"], [locker(2), "oven"], [phone(), "phone"], [phone_part(0), "bell"], [phone_part(1), "dial"], [phone_part(2), "handset"]]
	return out


# --- Corran Rig: the pipes ---------------------------------------------------------------------------

## A hump of pipe out of the ground, along z. wet: moss on it, drops under it, a dark ring round it.
static func pipe_piece(wet: bool, index: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5800 + index % 7, {}, "repaired" if wet else "broken")
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + index
	var bend: float = rng.randf_range(-0.18, 0.18)
	var high: float = rng.randf_range(0.16, 0.27)
	var line := PackedVector3Array([Vector3(-bend, -0.35, -1.35), Vector3(-bend * 0.6, high * 0.6, -0.85), Vector3(0, high, 0), Vector3(bend * 0.6, high * 0.6, 0.85), Vector3(bend, -0.35, 1.35)])
	b.tube(PIPE_BLUE if wet else "paint:#8a6a50", line, 0.115, 12, 0.3)
	var mid: Transform3D = KitMesh.look_y(Vector3(0, high, -0.05), Vector3(0.0, 0.0, 1.0))
	b.cyl("steel" if wet else "paint:#7a5a44", 0.175, 0.1, mid, 0.02, 14)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.add("dark_steel", KitMesh.bolt(0.02, 0.03), mid * KitMesh.xf(Vector3(cos(a) * 0.145, 0.1, sin(a) * 0.145)))
	if wet:
		b.cyl("paint:#6d6248", 0.75, 0.05, KitMesh.xf(Vector3(0.05, -0.035, 0)), 0.02, 20)
		for k: int in 9:
			var z: float = rng.randf_range(-0.75, 0.75)
			b.add(MOSS[k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.13, 0.05, 0.11)), Vector3(rng.randf_range(-0.07, 0.07), high * (1.0 - absf(z) * 0.5) + 0.095, z)))
		for k: int in 6:  # a skirt of weed at its foot
			var foot := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.6, 0.6))
			for j: int in 3:
				b.rod(MOSS[(k + j) % 3], foot, foot + Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(0.14, 0.26), rng.randf_range(-0.09, 0.09)), 0.012, 5)
	else:
		for k: int in 4:  # blown sand over it
			b.add("paint:#b9a883", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.3, 0.1, 0.24)), Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.9, 0.9))))
	P.done(root, b, 150.0)
	if wet:
		_pond(root, Vector3(0.3, 0.012, 0.1), 0.34)
	return root


static func _pond(root: Node3D, at: Vector3, r: float) -> void:
	var n := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.012
	disc.radial_segments = 20
	disc.rings = 1
	n.mesh = disc
	n.material_override = P.water_mat()
	n.position = at
	n.visibility_range_end = 70.0
	root.add_child(n)


## Where pipes meet: an iron box with a lid and a mark nobody can read.
static func pipe_joint(wet: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5810, {}, "repaired")
	b.box("concrete", Vector3(1.25, 0.24, 1.25), KitMesh.xf(Vector3(0, 0.05, 0), Vector3(0, 8, 0)), 0.04)
	b.cyl("paint:#46606b", 0.42, 0.44, KitMesh.xf(Vector3(0, 0.14, 0)), 0.05, 20)
	b.cyl("dark_steel", 0.47, 0.07, KitMesh.xf(Vector3(0, 0.56, 0)), 0.02, 20)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.add("steel", KitMesh.bolt(0.03, 0.035), KitMesh.xf(Vector3(cos(a) * 0.4, 0.63, sin(a) * 0.4)))
	b.rod("steel", Vector3(-0.13, 0.7, 0), Vector3(0.13, 0.7, 0), 0.022, 6)
	if wet:
		for k: int in 7:
			var a: float = 0.9 * k
			b.add(MOSS[k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.13, 0.06, 0.12)), Vector3(cos(a) * 0.44, 0.2, sin(a) * 0.44)))
	P.done(root, b, 150.0)
	if wet:
		_pond(root, Vector3(0.62, 0.02, 0.5), 0.36)
	return root


## The place where the water comes out: a burst flange, a puddle and a low fan of water ("Spray").
static func leak() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5812, {}, "broken")
	b.cyl("paint:#6d6248", 1.7, 0.05, KitMesh.xf(Vector3(0, -0.03, 0)), 0.02, 28)
	b.tube(PIPE_BLUE, PackedVector3Array([Vector3(0, -0.3, -1.0), Vector3(0, 0.2, -0.6), Vector3(0, 0.3, 0.0)]), 0.13, 12, 0.25)
	b.cyl("steel", 0.2, 0.08, KitMesh.look_y(Vector3(0, 0.3, -0.02), Vector3(0, 0.2, 1)), 0.02, 14)
	b.box("paint:#8a6a50", Vector3(0.3, 0.05, 0.3), KitMesh.xf(Vector3(0.5, 0.05, 0.45), Vector3(12, 30, 6)), 0.015)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.add(MOSS[k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.22, 0.07, 0.18)), Vector3(cos(a) * 1.5, 0.03, sin(a) * 1.5)))
	P.done(root, b)
	_pond(root, Vector3(0, 0.014, 0.35), 1.25)
	var spray := CPUParticles3D.new()
	spray.name = "Spray"
	spray.amount = 70
	spray.lifetime = 0.85
	spray.preprocess = 1.0
	spray.position = Vector3(0, 0.34, 0.06)
	spray.direction = Vector3(0, 1, 0.45)
	spray.spread = 16.0
	spray.initial_velocity_min = 2.8
	spray.initial_velocity_max = 4.2
	spray.gravity = Vector3(0, -9.0, 0)
	spray.scale_amount_min = 0.5
	spray.scale_amount_max = 1.2
	spray.local_coords = true  # on a globe down is the pipe's own -Y
	var drop := SphereMesh.new()
	drop.radius = 0.026
	drop.height = 0.075
	drop.radial_segments = 6
	drop.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.87, 0.92, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	drop.material = m
	spray.mesh = drop
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.visibility_range_end = 90.0
	root.add_child(spray)
	return root


## The end of a pipe with a wheel to turn ("Wheel"). kind: "true", and where the dry ones end: "horn",
## "shower", "loose" (the wheel sits on nothing).
static func valve_end(kind: String, index: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5820 + index, {}, "repaired")
	b.box("concrete", Vector3(0.95, 0.2, 0.8), KitMesh.xf(Vector3(0, 0.05, 0)), 0.04)
	b.tube(PIPE_BLUE, PackedVector3Array([Vector3(0, -0.3, -0.95), Vector3(0, 0.3, -0.62), Vector3(0, 0.62, -0.25), Vector3(0, 0.66, 0.02)]), 0.11, 12, 0.2)
	b.cyl("steel", 0.17, 0.09, KitMesh.xf(Vector3(0, 0.66, -0.04), Vector3(90, 0, 0)), 0.02, 14)
	b.box("dark_steel", Vector3(0.24, 0.24, 0.2), KitMesh.xf(Vector3(0, 0.66, 0.12)), 0.03)
	b.rod("dark_steel", Vector3(0, 0.15, 0.1), Vector3(0, 0.56, 0.1), 0.05, 8)
	match kind:
		"horn":  # the rig's old fog horn
			b.rod("dark_steel", Vector3(0.0, 0.76, 0.1), Vector3(0.0, 1.35, 0.0), 0.045, 8)
			b.add("paint:#c8402f", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.07, 0.25, 0), Vector3(0.13, 0.5, 0), Vector3(0.27, 0.68, 0.5), Vector3(0.28, 0.7, 0.8), Vector3(0.24, 0.67, 0), Vector3(0.09, 0.45, 0), Vector3(0, 0.4, 0)]), 20), KitMesh.xf(Vector3(0, 1.36, -0.12), Vector3(78, 0, 0)))
		"shower":  # the crew's shower: a tall pipe with a rose
			b.tube("steel", PackedVector3Array([Vector3(0, 0.76, 0.1), Vector3(0, 2.35, 0.05), Vector3(0, 2.45, 0.7)]), 0.035, 8, 0.2)
			b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.17, 0.0, 0.4), Vector3(0.17, 0.03, 0.4), Vector3(0.05, 0.12, 0), Vector3(0, 0.12, 0)]), 16), KitMesh.xf(Vector3(0, 2.32, 0.74)))
			b.box(P.WOOD, Vector3(0.9, 0.05, 0.85), KitMesh.xf(Vector3(0, 0.05, 0.95)), 0.015)
			b.box(P.CREAM, Vector3(0.12, 0.06, 0.08), KitMesh.xf(Vector3(0.22, 0.8, 0.12), Vector3(0, 20, 0)), 0.02)
	P.done(root, b)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 0.66, 0.27)
	root.add_child(wheel)
	var w := KitMesh.Builder.new(5825, {}, "restored")
	var ring := PackedVector3Array()
	for k: int in 17:
		ring.append(Vector3(cos(TAU * k / 16.0) * 0.21, sin(TAU * k / 16.0) * 0.21, 0))
	w.tube("paint:#c8402f" if kind != "true" else P.YELLOW, ring, 0.026, 7, 0.0)
	for k: int in 5:
		w.rod("dark_steel", Vector3.ZERO, ring[k * 3] * 0.98, 0.015, 5)
	w.cyl("steel", 0.05, 0.07, KitMesh.xf(Vector3(0, 0, -0.04), Vector3(90, 0, 0)), 0.015, 10)
	P.done(wheel, w)
	return root


## An old wash tub, upside down. What it hides is as high as a valve.
static func tub() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5830, {}, "broken")
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.79, 0.0, 0.6), Vector3(0.83, 0.02, 0.8), Vector3(0.82, 0.06, 0.5), Vector3(0.76, 0.1, 0), Vector3(0.74, 0.5, 0), Vector3(0.755, 0.52, 0.6), Vector3(0.735, 0.54, 0), Vector3(0.68, 1.0, 0), Vector3(0.62, 1.06, 0.6), Vector3(0, 1.08, 0)]), 26))
	for s: float in [-1.0, 1.0]:
		b.tube("dark_steel", PackedVector3Array([Vector3(s * 0.76, 0.2, -0.13), Vector3(s * 0.88, 0.17, -0.11), Vector3(s * 0.88, 0.17, 0.11), Vector3(s * 0.76, 0.2, 0.13)]), 0.018, 6, 0.03)
	b.add("paint:#8f8a7e", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3(0.24, 0.17, 0.2)), Vector3(0.1, 1.16, -0.05)))
	return P.done(root, b)


## What the leak became: a stone bowl with clean water and a bird on its rim.
static func bird_bath() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5835, {}, "restored")
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.add(["paint:#8f8a7e", "paint:#a39c8c"][k % 2], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3(0.23, 0.15, 0.19)), Vector3(cos(a) * 0.72, 0.04, sin(a) * 0.72)))
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.36, 0, 0), Vector3(0.38, 0.06, 0.5), Vector3(0.22, 0.14, 0), Vector3(0.16, 0.5, 0), Vector3(0.2, 0.66, 0), Vector3(0.5, 0.76, 0), Vector3(0.72, 0.9, 0.3), Vector3(0.74, 0.97, 0.6), Vector3(0.68, 0.98, 0.4), Vector3(0.6, 0.88, 0), Vector3(0, 0.82, 0)]), 28))
	b.tube(PIPE_BLUE, PackedVector3Array([Vector3(-0.55, -0.2, -0.45), Vector3(-0.75, 0.6, -0.5), Vector3(-0.72, 1.24, -0.4), Vector3(-0.36, 1.2, -0.16)]), 0.035, 8, 0.12)
	b.cyl("steel", 0.045, 0.05, KitMesh.look_y(Vector3(-0.38, 1.205, -0.17), Vector3(0.36, -0.12, 0.24)), 0.01, 10)
	P.done(root, b, 220.0)
	_pond(root, Vector3(0, 0.915, 0), 0.63)
	var bird: Node3D = sitting_tern()
	bird.position = Vector3(0.6, 1.08, 0.36)
	bird.rotation.y = -2.2
	root.add_child(bird)
	return root


static func sitting_tern() -> Node3D:
	var bird: Node3D = Outer.tern()
	for w: Node in bird.get_child(0).find_children("Wing*", "", true, false):
		(w as Node3D).visible = false
	var b := KitMesh.Builder.new(5838, {}, "restored")
	for s: float in [-1.0, 1.0]:
		b.rod("paint:#c8402f", Vector3(s * 0.05, -0.02, 0.05), Vector3(s * 0.055, -0.14, 0.06), 0.011, 5)
		# folded wings along the back
		b.add("paint:#c3cad0", KitMesh.pebble(1), Transform3D(Basis(Vector3.RIGHT, 0.12).scaled(Vector3(0.045, 0.075, 0.33)), Vector3(s * 0.115, 0.035, -0.12)))
	P.done(bird, b, 160.0)
	return bird


# --- The ferry dock: the lantern theatre ----------------------------------------------------------------

const SAIL_Z: float = -1.7
const SHADE_SIZE: float = 1.62
const TIER_Y: Array = [0.95, 0.95, 0.95]
const SHADE_UP: float = 0.62      # the lamp stands low: shadows fall higher than the things are
const TIER_BAND: Array[String] = ["paint:#c8402f", "paint:#f2b233", "paint:#2f5f86"]


## The sail on its mast frame, the pole with three turntables, the lamp in front.
static func theatre() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5840, {}, "restored")
	for s: float in [-1.0, 1.0]:
		b.rod(P.WOOD_DARK, Vector3(s * 1.95, -0.3, SAIL_Z - 0.06), Vector3(s * 1.95, 3.5, SAIL_Z - 0.06), 0.075, 9)
		b.rod(P.WOOD, Vector3(s * 1.95, 1.5, SAIL_Z - 0.06), Vector3(s * 2.1, 0, SAIL_Z - 1.05), 0.05, 8)
		b.cyl(P.CREAM, 0.09, 0.07, KitMesh.xf(Vector3(s * 1.95, 3.49, SAIL_Z - 0.06)), 0.025, 10)
	b.rod(P.WOOD, Vector3(-2.15, 3.32, SAIL_Z - 0.06), Vector3(2.15, 3.32, SAIL_Z - 0.06), 0.06, 9)
	b.rod(P.WOOD, Vector3(-2.0, 0.5, SAIL_Z - 0.06), Vector3(2.0, 0.5, SAIL_Z - 0.06), 0.045, 8)
	# The sail in five cloths, laced to the frame.
	for k: int in 5:
		b.box("paint:#eadfc4" if k % 2 == 0 else "paint:#e4d8bb", Vector3(0.72, 2.62, 0.02), KitMesh.xf(Vector3(-1.4 + k * 0.7, 1.91, SAIL_Z - 0.012 * (k % 2))), 0.006)
	for k: int in 13:
		var x: float = -1.68 + k * 0.28
		b.rod(P.ROPE, Vector3(x, 3.19, SAIL_Z), Vector3(x + 0.07, 3.36, SAIL_Z - 0.02), 0.012, 5)
		b.rod(P.ROPE, Vector3(x, 0.63, SAIL_Z), Vector3(x + 0.07, 0.48, SAIL_Z - 0.02), 0.012, 5)
	b.box(P.BLUE, Vector3(0.42, 0.36, 0.012), KitMesh.xf(Vector3(1.32, 0.9, SAIL_Z + 0.012), Vector3(0, 0, 5)), 0.004)  # a patch
	# The pole and the three tables on one foot.
	b.cyl(P.WOOD_DARK, 0.62, 0.12, KitMesh.xf(Vector3(0, 0, 0)), 0.03, 20)
	b.cyl("dark_steel", 0.4, 0.05, KitMesh.xf(Vector3(0, 0.12, 0)), 0.012, 20)
	for k: int in 3:
		b.cyl(TIER_BAND[2 - k], 0.36 - 0.05 * k, 0.05, KitMesh.xf(Vector3(0, 0.17 + 0.055 * k, 0)), 0.012, 20)
	b.rod("dark_steel", Vector3(0, 0.1, 0), Vector3(0, 1.72, 0), 0.02, 7)
	# The lamp: a tin box with a lens and a chimney, on a crate.
	b.box(P.WOOD, Vector3(0.6, 0.34, 0.5), KitMesh.xf(Vector3(0, 0.17, 3.1)), 0.03)
	b.box("paint:#46606b", Vector3(0.42, 0.38, 0.46), KitMesh.xf(Vector3(0, 0.54, 3.1)), 0.03)
	b.cyl("dark_steel", 0.09, 0.22, KitMesh.xf(Vector3(0, 0.72, 3.18)), 0.015, 12)
	b.cyl("dark_steel", 0.13, 0.035, KitMesh.xf(Vector3(0, 0.96, 3.18)), 0.01, 12)
	b.cyl(P.BRASS, 0.13, 0.12, KitMesh.xf(Vector3(0, 0.56, 2.88), Vector3(-90, 0, 0)), 0.02, 18)
	b.cyl("trim:warm", 0.105, 0.02, KitMesh.xf(Vector3(0, 0.56, 2.77), Vector3(-90, 0, 0)), 0.005, 18)
	P.done(root, b, 260.0)
	# Its light on the cloth: a soft warm round, and a small lamp for the night.
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.3, 2.5)
	glow.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.93, 0.74, 0.8), Color(1.0, 0.9, 0.68, 0.55), Color(1.0, 0.86, 0.6, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	glow.material_override = m
	glow.position = Vector3(0, 1.92, SAIL_Z + 0.022)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 160.0
	root.add_child(glow)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.6, 0.6)
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 50.0
	lamp.distance_fade_length = 15.0
	root.add_child(lamp)
	return root


## The scrap on table k: 0 what stands highest (forks and spoons), 1 the pots in the middle, 2 the
## bowls below. Seen along z at no turn the three make a whale that blows; the things lie at
## different depths, so from any other side they are a heap.
static func tier(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5850 + k, {}, "repaired")
	var ball := func(key: String, at: Vector3, size: Vector3) -> void:
		b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(0, -1, 0), Vector3(0.5, -0.866, 0), Vector3(0.866, -0.5, 0), Vector3(1, 0, 0), Vector3(0.866, 0.5, 0), Vector3(0.5, 0.866, 0), Vector3(0, 1, 0)]), 18), Transform3D(Basis.from_scale(size), at))
		b.rod("dark_steel", Vector3(0, at.y - 0.05, 0), at, 0.012, 5)
	match k:
		0:
			# Two garden forks bent apart: the spout.
			for s: float in [-1.0, 1.0]:
				var z: float = 0.34 * s
				var line := PackedVector3Array([Vector3(-0.42, 0.27, z), Vector3(-0.42 + s * 0.03, 0.44, z), Vector3(-0.42 + s * 0.12, 0.53, z), Vector3(-0.42 + s * 0.22, 0.5, z), Vector3(-0.42 + s * 0.26, 0.41, z)])
				b.tube("steel", line, 0.026, 7, 0.06)
				b.rod("dark_steel", Vector3(0, 0.3, 0), line[0], 0.012, 5)
			# Two shovels: the flukes of the tail, high behind.
			for s: float in [-1.0, 1.0]:
				var at := Vector3(0.79 + s * 0.12, 0.37, -0.3 * s)
				b.add(P.ORANGE if s > 0.0 else P.BRASS, KitMesh.bevel_cylinder(1.0, 0.03, 0.008, 16), Transform3D(Basis(Vector3.BACK, -s * 0.62) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.085, 1.0, 0.19)), at))
				b.rod(P.WOOD, at - Vector3(s * 0.08, 0.14, 0), Vector3(0.1, 0.12, 0), 0.016, 6)
		1:
			# A dented boiler, a kettle, two cans: head, body and the thin end.
			ball.call("paint:#7f8f96", Vector3(-0.1, 0.0, 0.12), Vector3(0.47, 0.25, 0.27))
			ball.call(P.BLUE, Vector3(-0.42, 0.0, -0.32), Vector3(0.26, 0.23, 0.24))
			ball.call(P.RED, Vector3(0.36, 0.03, -0.36), Vector3(0.22, 0.145, 0.15))
			ball.call(P.YELLOW, Vector3(0.6, 0.12, 0.34), Vector3(0.17, 0.085, 0.09))
			b.rod("dark_steel", Vector3(0.6, 0.14, 0.34), Vector3(0.79, 0.27, 0.3), 0.045, 8)
			b.tube(P.BLUE, PackedVector3Array([Vector3(-0.42, 0.12, -0.52), Vector3(-0.42, 0.18, -0.66), Vector3(-0.42, 0.0, -0.7)]), 0.03, 7, 0.04)
		_:
			# Bowls upside down in a crooked row: the sea. A ladle: the fin.
			for j: int in 6:
				var x: float = -0.88 + j * 0.35
				var z: float = [0.3, -0.4, 0.15, 0.42, -0.2, -0.42][j]
				b.add([P.CREAM, P.RED, "steel", P.BLUE, P.CREAM, P.ORANGE][j], KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 0.5), Vector3(0.19, 0.05, 0), Vector3(0.13, 0.115, 0), Vector3(0.0, 0.145, 0)]), 16), KitMesh.xf(Vector3(x, -0.46, z)))
				b.rod("dark_steel", Vector3(0, -0.55, 0), Vector3(x, -0.45, z), 0.012, 5)
			b.add("steel", KitMesh.bevel_cylinder(1.0, 0.03, 0.008, 14), Transform3D(Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.06, 1.0, 0.13)), Vector3(-0.2, -0.27, 0.38)))
			b.rod("dark_steel", Vector3(-0.2, -0.3, 0.38), Vector3(0, -0.5, 0), 0.011, 5)
	return P.done(root, b, 120.0)


## The shadow of a table's scrap: the same mesh, pressed flat on the sail in one dark colour.
static func shade(of: Node3D) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = "Shade"
	n.mesh = (of.get_child(0) as MeshInstance3D).mesh
	if not P._mats.has("shade"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#4d4338")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		P._mats["shade"] = m
	n.material_override = P._mats["shade"]
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 160.0
	return n


static func set_shade(n: Node3D, of: Transform3D) -> void:
	var flat := Basis.from_scale(Vector3(SHADE_SIZE, SHADE_SIZE, 0.004))
	n.transform = Transform3D(flat * of.basis, Vector3(0, of.origin.y * 1.0 + SHADE_UP + 0.28, SAIL_Z + 0.04))


## A post with a crank for one table; its band has the table's colour.
static func crank(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5860 + k, {}, "restored")
	b.rod(P.WOOD_DARK, Vector3(0, -0.2, 0), Vector3(0, 0.82, 0), 0.07, 9)
	b.cyl(TIER_BAND[k], 0.1, 0.16, KitMesh.xf(Vector3(0, 0.58, 0)), 0.02, 14)
	b.cyl("dark_steel", 0.12, 0.06, KitMesh.xf(Vector3(0, 0.82, 0)), 0.015, 14)
	P.done(root, b)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0, 0.9, 0)
	root.add_child(arm)
	var a := KitMesh.Builder.new(5864, {}, "restored")
	a.rod("steel", Vector3(0, -0.04, 0), Vector3(0, 0.03, 0), 0.03, 8)
	a.rod("steel", Vector3(0, 0.02, 0), Vector3(0.27, 0.02, 0), 0.02, 6)
	a.rod(TIER_BAND[k], Vector3(0.27, 0.0, 0), Vector3(0.27, 0.17, 0), 0.03, 8)
	P.done(arm, a)
	return root


## A card on a stick for the guess: 0 a whale, 1 a teapot, 2 a boot.
static func card(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5866 + k, {}, "restored")
	b.rod(P.WOOD, Vector3(0, -0.15, 0), Vector3(0, 0.85, 0), 0.025, 6)
	b.box(P.WOOD_DARK, Vector3(0.74, 0.62, 0.03), KitMesh.xf(Vector3(0, 1.05, 0.03), Vector3(0, 0, [2, -3, 1][k])), 0.01)
	b.box(P.CREAM, Vector3(0.68, 0.56, 0.02), KitMesh.xf(Vector3(0, 1.05, 0.05), Vector3(0, 0, [2, -3, 1][k])), 0.006)
	var t: Transform3D = KitMesh.xf(Vector3(0, 1.05, 0.06), Vector3(0, 0, [2, -3, 1][k]))
	match k:
		0:
			b.add(P.INK, P._flat(P.shape(0), 0.006), t * Transform3D(Basis.from_scale(Vector3(0.6, 0.6, 1)), Vector3(-0.02, -0.02, 0)))
		1:
			var pot := PackedVector2Array()
			for j: int in 18:
				pot.append(Vector2(cos(TAU * j / 18.0) * 0.15, sin(TAU * j / 18.0) * 0.12 - 0.02))
			b.add(P.INK, P._flat([pot, PackedVector2Array([Vector2(-0.13, -0.05), Vector2(-0.26, 0.09), Vector2(-0.22, 0.1), Vector2(-0.11, 0.03)]), PackedVector2Array([Vector2(-0.03, 0.1), Vector2(0.03, 0.1), Vector2(0.02, 0.15), Vector2(-0.02, 0.15)])], 0.006), t)
			b.tube(P.INK, PackedVector3Array([t * Vector3(0.12, 0.05, 0.004), t * Vector3(0.22, 0.06, 0.004), t * Vector3(0.23, -0.05, 0.004), t * Vector3(0.12, -0.08, 0.004)]), 0.013, 6, 0.04)
		_:
			b.add(P.INK, P._flat([PackedVector2Array([Vector2(-0.12, 0.19), Vector2(0.03, 0.19), Vector2(0.03, -0.03), Vector2(0.16, -0.07), Vector2(0.2, -0.13), Vector2(0.2, -0.19), Vector2(-0.12, -0.19)])], 0.006), t)
	return P.done(root, b, 90.0)


# --- Tern Rocks: posts, sardines ----------------------------------------------------------------------------

const POST_H: float = 1.5
const RING_M: float = 3.0


## A driftwood post with a plate and a ring of white stones. named: the tern's line is in the book.
static func tern_post(k: int, named: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5870 + k, {}, "restored")
	b.rod("wood:#a39480", Vector3(0, -0.3, 0), Vector3(0.05, POST_H - 0.05, 0.02), 0.1, 9)
	b.cyl("wood:#8f7f68", 0.13, 0.06, KitMesh.xf(Vector3(0.05, POST_H - 0.07, 0.02)), 0.02, 10)
	b.rod("wood:#a39480", Vector3(0.03, 1.0, 0), Vector3(-0.32, 1.24, 0.08), 0.035, 7)
	for j: int in 3:
		b.cyl(P.ROPE, 0.115, 0.045, KitMesh.xf(Vector3(0.022, 0.55 + j * 0.05, 0.01)), 0.015, 10)
	b.box(P.WOOD, Vector3(0.44, 0.2, 0.025), KitMesh.xf(Vector3(0.03, 0.86, 0.12), Vector3(-6, 0, [3, -4, 2][k])), 0.008)
	if named:
		b.box(P.CREAM, Vector3(0.38, 0.14, 0.01), KitMesh.xf(Vector3(0.03, 0.86, 0.14), Vector3(-6, 0, [3, -4, 2][k])), 0.003)
		for j: int in 2:
			b.box(P.INK, Vector3(0.26 - 0.08 * ((j + k) % 2), 0.016, 0.004), KitMesh.xf(Vector3(0.02, 0.885 - 0.045 * j, 0.148), Vector3(-6, 0, [3, -4, 2][k])), 0.001)
	else:
		for j: int in 18:
			var a: float = TAU * j / 18.0
			b.add(P.CREAM if j % 4 else "paint:#ddd4c0", KitMesh.pebble(j % 4), Transform3D(Basis(Vector3.UP, a * 5.0).scaled(Vector3(0.15, 0.1, 0.12) * (0.85 + 0.3 * sin(j * 2.1))), Vector3(cos(a) * RING_M, 0.03, sin(a) * RING_M)))
	return P.done(root, b, 200.0)


static func sardines() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5875, {}, "restored")
	b.box(P.WOOD, Vector3(0.7, 0.06, 0.48), KitMesh.xf(Vector3(0, 0.05, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.box(P.WOOD, Vector3(0.72, 0.3, 0.035), KitMesh.xf(Vector3(0, 0.19, s * 0.23)), 0.01)
		b.box(P.WOOD, Vector3(0.035, 0.3, 0.46), KitMesh.xf(Vector3(s * 0.345, 0.19, 0)), 0.01)
	for k: int in 6:
		_tin(b, KitMesh.xf(Vector3(-0.2 + (k % 3) * 0.2, 0.12 + (k / 3) * 0.09, -0.06 + 0.1 * ((k + k / 3) % 2)), Vector3(0, k * 14.0 - 30.0, 4.0 * ((k % 3) - 1))))
	return P.done(root, b, 90.0)


static func _tin(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box("steel", Vector3(0.18, 0.05, 0.12), t, 0.02)
	b.box(P.BLUE, Vector3(0.182, 0.026, 0.122), t, 0.018)
	b.box(P.YELLOW, Vector3(0.1, 0.004, 0.06), t * KitMesh.xf(Vector3(0, 0.026, 0)), 0.001)


## An open tin with three tails sticking out: for his head.
static func tin() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5876, {}, "restored")
	b.box("steel", Vector3(0.36, 0.09, 0.25), KitMesh.xf(Vector3(0, 0.05, 0)), 0.03)
	b.box(P.BLUE, Vector3(0.365, 0.05, 0.255), KitMesh.xf(Vector3(0, 0.045, 0)), 0.025)
	b.box("steel", Vector3(0.34, 0.01, 0.2), KitMesh.xf(Vector3(0, 0.16, -0.17), Vector3(62, 0, 0)), 0.004)
	for k: int in 3:
		var x: float = -0.1 + k * 0.1
		b.add("paint:#9fb2bb", KitMesh.pebble(1), Transform3D(Basis(Vector3.RIGHT, -0.5).scaled(Vector3(0.036, 0.03, 0.12)), Vector3(x, 0.12, 0.05)))
		for s: float in [-1.0, 1.0]:
			b.box("paint:#8299a4", Vector3(0.012, 0.07, 0.03), KitMesh.xf(Vector3(x + s * 0.016, 0.2, 0.15), Vector3(-30, 0, s * -28.0)), 0.003)
	return P.done(root, b, 60.0)


# --- Far Rig: lockers and the telephone -----------------------------------------------------------------------

const LOCKER_COLORS: Array[String] = ["paint:#5d7f8c", "paint:#a65a3a", "paint:#6f7a52", "paint:#8c6f92", "paint:#b08d3e", "paint:#4f6d7a", "paint:#9a4f45"]


static func locker_kind(k: int) -> int:
	return k % 3


## How the door or lid stands when it is open.
static func door_open(k: int) -> Vector3:
	return [Vector3(0, -1.9, 0), Vector3(-1.85, 0, 0), Vector3(1.45, 0, 0)][locker_kind(k)]


static func locker_size(k: int) -> Vector3:
	return [Vector3(0.72, 1.75, 0.6), Vector3(1.15, 0.66, 0.68), Vector3(0.8, 0.95, 0.68)][locker_kind(k)]


## 0 a steel locker, 1 a sea chest, 2 a ship's oven. Its door is the node "Door", hinged.
static func locker(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5880 + k, {}, "repaired")
	var d := KitMesh.Builder.new(5890 + k, {}, "repaired")
	var col: String = LOCKER_COLORS[k % LOCKER_COLORS.size()]
	var door := Node3D.new()
	door.name = "Door"
	var s: Vector3 = locker_size(k)
	match locker_kind(k):
		0:
			for x: float in [-1.0, 1.0]:
				b.box(col, Vector3(0.04, s.y, s.z), KitMesh.xf(Vector3(x * (s.x * 0.5 - 0.02), s.y * 0.5 + 0.06, 0)), 0.01)
				b.box("dark_steel", Vector3(0.09, 0.08, s.z), KitMesh.xf(Vector3(x * 0.28, 0.03, 0)), 0.01)
			b.box(col, Vector3(s.x, 0.04, s.z), KitMesh.xf(Vector3(0, s.y + 0.05, 0)), 0.01)
			b.box(col, Vector3(s.x, 0.05, s.z), KitMesh.xf(Vector3(0, 0.09, 0)), 0.01)
			b.box("dark_steel", Vector3(s.x - 0.05, s.y - 0.05, 0.03), KitMesh.xf(Vector3(0, s.y * 0.5 + 0.06, -s.z * 0.5 + 0.02)), 0.005)
			b.box("steel", Vector3(s.x - 0.08, 0.03, s.z - 0.1), KitMesh.xf(Vector3(0, 1.32, 0)), 0.006)
			door.position = Vector3(-s.x * 0.5 + 0.03, 0.06, s.z * 0.5)
			d.box(col, Vector3(s.x - 0.05, s.y - 0.06, 0.04), KitMesh.xf(Vector3(s.x * 0.5 - 0.03, s.y * 0.5, 0)), 0.012)
			for j: int in 4:
				d.box("dark_steel", Vector3(0.36, 0.022, 0.012), KitMesh.xf(Vector3(s.x * 0.5 - 0.03, s.y - 0.24 - j * 0.06, 0.022), Vector3(24, 0, 0)), 0.003)
			d.box("steel", Vector3(0.035, 0.18, 0.05), KitMesh.xf(Vector3(s.x - 0.14, s.y * 0.5, 0.035)), 0.01)
			d.box(P.CREAM, Vector3(0.2, 0.1, 0.008), KitMesh.xf(Vector3(s.x * 0.5 - 0.03, s.y - 0.56, 0.024)), 0.002)
		1:
			b.box(P.WOOD, Vector3(s.x, 0.05, s.z), KitMesh.xf(Vector3(0, 0.06, 0)), 0.012)
			for z: float in [-1.0, 1.0]:
				for j: int in 2:
					b.box(P.WOOD if j == 0 else "wood:#9c7850", Vector3(s.x, 0.22, 0.045), KitMesh.xf(Vector3(0, 0.17 + j * 0.225, z * (s.z * 0.5 - 0.02))), 0.012)
			for x: float in [-1.0, 1.0]:
				b.box(P.WOOD_DARK, Vector3(0.045, 0.45, s.z - 0.05), KitMesh.xf(Vector3(x * (s.x * 0.5 - 0.02), 0.29, 0)), 0.012)
				b.box("dark_steel", Vector3(0.07, 0.47, s.z + 0.03), KitMesh.xf(Vector3(x * 0.36, 0.28, 0)), 0.01)
				b.tube(P.ROPE, PackedVector3Array([Vector3(x * s.x * 0.5, 0.38, -0.12), Vector3(x * (s.x * 0.5 + 0.09), 0.3, -0.08), Vector3(x * (s.x * 0.5 + 0.09), 0.3, 0.08), Vector3(x * s.x * 0.5, 0.38, 0.12)]), 0.018, 6, 0.04)
			b.box("dark_steel", Vector3(s.x - 0.1, 0.012, s.z - 0.1), KitMesh.xf(Vector3(0, 0.09, 0)), 0.002)
			door.position = Vector3(0, 0.51, -s.z * 0.5)
			var lid := KitMesh.lathe(PackedVector3Array([Vector3(0, -s.x * 0.5, 0), Vector3(s.z * 0.5, -s.x * 0.5, 0.6), Vector3(s.z * 0.5, s.x * 0.5, 0.6), Vector3(0, s.x * 0.5, 0)]), 14, 180.0)
			d.add("wood:#7d5c3e", lid, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, -PI * 0.5) * Basis.from_scale(Vector3(1, 1, 0.55)), Vector3(0, 0.01, s.z * 0.5)))
			d.box(P.WOOD, Vector3(s.x + 0.02, 0.05, s.z + 0.02), KitMesh.xf(Vector3(0, 0.01, s.z * 0.5)), 0.012)
			d.box(P.BRASS, Vector3(0.13, 0.13, 0.03), KitMesh.xf(Vector3(0, -0.02, s.z + 0.015)), 0.01)
		_:
			for x: float in [-1.0, 1.0]:
				b.box(col, Vector3(0.05, s.y, s.z), KitMesh.xf(Vector3(x * (s.x * 0.5 - 0.025), s.y * 0.5 + 0.05, 0)), 0.015)
			b.box("dark_steel", Vector3(s.x + 0.04, 0.05, s.z + 0.04), KitMesh.xf(Vector3(0, s.y + 0.05, 0)), 0.015)
			b.box(col, Vector3(s.x, 0.22, s.z), KitMesh.xf(Vector3(0, 0.16, 0)), 0.015)
			b.box(col, Vector3(s.x, 0.16, 0.05), KitMesh.xf(Vector3(0, s.y - 0.05, s.z * 0.5 - 0.02)), 0.012)
			b.box("dark_steel", Vector3(s.x - 0.05, s.y - 0.05, 0.03), KitMesh.xf(Vector3(0, s.y * 0.5 + 0.05, -s.z * 0.5 + 0.02)), 0.005)
			for j: int in 3:
				b.cyl(P.CREAM, 0.035, 0.035, KitMesh.xf(Vector3(-0.22 + j * 0.22, s.y - 0.05, s.z * 0.5), Vector3(90, 0, 0)), 0.008, 10)
			for j: int in 2:
				b.cyl("steel", 0.15, 0.02, KitMesh.xf(Vector3(-0.19 + j * 0.38, s.y + 0.075, 0.0)), 0.006, 16)
			b.cyl("dark_steel", 0.07, 0.5, KitMesh.xf(Vector3(0.26, s.y + 0.07, -0.24)), 0.012, 12)
			door.position = Vector3(0, 0.27, s.z * 0.5)
			d.box(col, Vector3(s.x - 0.08, 0.52, 0.045), KitMesh.xf(Vector3(0, 0.27, 0.01)), 0.015)
			d.box("glass", Vector3(0.42, 0.22, 0.012), KitMesh.xf(Vector3(0, 0.27, 0.034)), 0.004)
			d.rod("steel", Vector3(-0.28, 0.47, 0.07), Vector3(0.28, 0.47, 0.07), 0.016, 6)
	P.done(root, b, 170.0)
	root.add_child(door)
	P.done(door, d, 170.0)
	return root


## Where a find lies in an open locker.
static func locker_inside(k: int) -> Vector3:
	return [Vector3(0, 1.36, 0.05), Vector3(0, 0.12, 0.05), Vector3(0, 0.3, 0.1)][locker_kind(k)]


## The pieces of the telephone: 0 its bells, 1 its body with the dial, 2 the receiver. y = 0 is its foot.
static func phone_part(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5900 + k, {}, "restored")
	_phone_part(b, k, Transform3D.IDENTITY)
	return P.done(root, b, 90.0)


static func _phone_part(b: KitMesh.Builder, k: int, t: Transform3D) -> void:
	match k:
		0:
			for s: float in [-1.0, 1.0]:
				b.add(P.BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.085, 0.02, 0.6), Vector3(0.082, 0.045, 0), Vector3(0.05, 0.085, 0), Vector3(0, 0.1, 0)]), 16), t * KitMesh.xf(Vector3(s * 0.1, 0, 0)))
			b.box("dark_steel", Vector3(0.3, 0.02, 0.08), t * KitMesh.xf(Vector3(0, 0.01, 0)), 0.005)
			b.rod("steel", t * Vector3(0, 0.02, 0.02), t * Vector3(0, 0.1, 0.03), 0.008, 5)
			b.cyl("steel", 0.018, 0.03, t * KitMesh.xf(Vector3(0, 0.09, 0.03)), 0.006, 8)
		1:
			b.box("paint:#2f3a3a", Vector3(0.34, 0.42, 0.16), t * KitMesh.xf(Vector3(0, 0.21, 0)), 0.04)
			b.cyl(P.CREAM, 0.115, 0.02, t * KitMesh.xf(Vector3(0, 0.2, 0.08), Vector3(90, 0, 0)), 0.005, 20)
			b.cyl("steel", 0.1, 0.012, t * KitMesh.xf(Vector3(0, 0.2, 0.1), Vector3(90, 0, 0)), 0.003, 20)
			for j: int in 9:
				var a: float = 0.6 + j * 0.56
				b.cyl("paint:#2f3a3a", 0.015, 0.006, t * KitMesh.xf(Vector3(cos(a) * 0.072, 0.2 + sin(a) * 0.072, 0.11), Vector3(90, 0, 0)), 0.001, 8)
			b.cyl(P.RED, 0.03, 0.01, t * KitMesh.xf(Vector3(0, 0.2, 0.108), Vector3(90, 0, 0)), 0.002, 12)
		_:
			b.tube("paint:#2f3a3a", PackedVector3Array([t * Vector3(-0.15, 0.03, 0), t * Vector3(-0.09, 0.085, 0), t * Vector3(0.09, 0.085, 0), t * Vector3(0.15, 0.03, 0)]), 0.026, 8, 0.04)
			for s: float in [-1.0, 1.0]:
				b.add("paint:#2f3a3a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0.0, 0.5), Vector3(0.052, 0.02, 0.5), Vector3(0.03, 0.05, 0), Vector3(0, 0.055, 0)]), 14), t * KitMesh.xf(Vector3(s * 0.155, 0, 0), Vector3(0, 0, s * -14.0)))


## The telephone, whole again, on a post under a small roof.
static func phone() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5905, {}, "restored")
	b.rod(P.WOOD_DARK, Vector3(0, -0.3, -0.06), Vector3(0, 2.0, -0.06), 0.085, 9)
	b.box(P.WOOD, Vector3(0.66, 0.96, 0.05), KitMesh.xf(Vector3(0, 1.42, 0.03)), 0.015)
	b.box(P.WOOD, Vector3(0.56, 0.035, 0.26), KitMesh.xf(Vector3(0, 0.98, 0.16)), 0.01)
	b.box(P.CREAM, Vector3(0.15, 0.012, 0.2), KitMesh.xf(Vector3(0.17, 1.005, 0.16), Vector3(0, 12, 0)), 0.003)
	for s: float in [-1.0, 1.0]:
		b.box(P.YELLOW if s < 0.0 else "paint:#e3a52c", Vector3(0.5, 0.035, 0.5), KitMesh.xf(Vector3(s * 0.21, 2.02, 0.1), Vector3(0, 0, s * -26.0)), 0.01)
	_phone_part(b, 1, KitMesh.xf(Vector3(0, 1.14, 0.14)))
	_phone_part(b, 0, KitMesh.xf(Vector3(0, 1.62, 0.11)))
	for s: float in [-1.0, 1.0]:
		b.rod("steel", Vector3(s * 0.07, 1.55, 0.15), Vector3(s * 0.07, 1.58, 0.26), 0.012, 5)
	_phone_part(b, 2, KitMesh.xf(Vector3(0, 1.535, 0.25)))
	var cord := PackedVector3Array()
	for k: int in 40:  # the curly cord
		var v: float = k / 39.0
		cord.append(Vector3(-0.15 - 0.09 * sin(v * PI) + cos(v * 70.0) * 0.016, lerpf(1.53, 1.2, v) - 0.13 * sin(v * PI), 0.23 + sin(v * 70.0) * 0.016))
	b.tube("paint:#2f3a3a", cord, 0.007, 5, 0.0)
	return P.done(root, b, 220.0)
