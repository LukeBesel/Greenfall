extends RefCounted
## Models of Anvil's small events (events_*.gd) and of a finished base's plaque (spotless.gd).
## y = 0 is the ground, +Z is the front (or the way it rolls). Moving parts are nodes of their own.

const IRON := "paint:#4a4744"
const DARK := "paint:#2f2d2b"
const RED := "paint:#a63c26"
const BLUE := "paint:#3f6675"
const GREEN := "paint:#47614a"
const YELLOW := "paint:#d9a032"
const BRASS := "paint:#b98a3a"
const CREAM := "paint:#e9dfc6"
const TIMBER := "wood:#7d5b3f"
const SEE_M: float = 150.0
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")

static var _glow: ShaderMaterial


static func at(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


static func builder(seed_v: int, state: String = "repaired") -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_v, {}, state)


static func glow(energy: float = 1.1) -> ShaderMaterial:
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = GLOW
	if is_equal_approx(energy, 1.1):
		return _glow
	var own: ShaderMaterial = _glow.duplicate()
	own.set_shader_parameter("energy", energy)
	return own


## own_glow: its lit parts get a material nobody else shares, so that they can dim on their own.
static func done(b: KitMesh.Builder, nm: String = "Body", own_glow: float = 1.1) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.name = nm
	mesh.visibility_range_end = SEE_M
	for i: int in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
		if m and m.shader == KitMat.TRIM_SHADER:
			mesh.set_surface_override_material(i, glow(own_glow))
	return mesh


## The lit surface's own material, for dimming (null when it has none).
static func lit(mesh: MeshInstance3D) -> ShaderMaterial:
	for i: int in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
		if m and m.shader == GLOW:
			return m
	return null


static func lamp(pos: Vector3, color: Color, energy: float = 1.3, reach: float = 6.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	return light


static func wheel_rim(b: KitMesh.Builder, key: String, c: Vector3, r: float, turn: Basis = Basis(), thick: float = 0.03) -> void:
	var rim := PackedVector3Array()
	for k: int in 19:
		var a: float = TAU * k / 18.0
		rim.append(c + turn * Vector3(cos(a) * r, 0, sin(a) * r))
	b.tube(key, rim, thick, 7)
	for k: int in 2:
		var a: float = PI * k / 2.0
		var arm: Vector3 = turn * Vector3(cos(a) * r, 0, sin(a) * r)
		b.rod(key, c - arm, c + arm, thick * 0.7, 6)


# --- The loose ore cart --------------------------------------------------------------------------

## Tub on a frame, rolling along +Z. "Axle0", "Axle1" turn; "Kettle" is the passenger.
static func cart() -> Node3D:
	var root := Node3D.new()
	var b := builder(8101)
	for x: float in [-0.42, 0.42]:
		b.box(DARK, Vector3(0.12, 0.16, 1.75), at(Vector3(x, 0.42, 0)), 0.02)
	for z: float in [-0.86, 0.86]:
		b.box(DARK, Vector3(1.0, 0.16, 0.1), at(Vector3(0, 0.42, z)), 0.02)
		b.cyl(IRON, 0.09, 0.16, at(Vector3(0, 0.42, z + (0.02 if z > 0 else -0.02)), Vector3(90.0 * signf(z), 0, 0)), 0.02, 12)
	# The tub: a floor and four walls that lean out, a rolled lip and riveted ribs.
	b.box(RED, Vector3(0.78, 0.07, 1.16), at(Vector3(0, 0.56, 0)), 0.015)
	for s: float in [-1.0, 1.0]:
		b.box(RED, Vector3(0.06, 0.66, 1.42), at(Vector3(s * 0.5, 0.86, 0), Vector3(0, 0, -s * 15.0)), 0.015)
		b.box(RED, Vector3(1.02, 0.66, 0.06), at(Vector3(0, 0.86, s * 0.68), Vector3(s * 12.0, 0, 0)), 0.015)
		b.rod(IRON, Vector3(s * 0.59, 1.18, -0.76), Vector3(s * 0.59, 1.18, 0.76), 0.04, 8)
		b.rod(IRON, Vector3(-0.59, 1.18, s * 0.76), Vector3(0.59, 1.18, s * 0.76), 0.04, 8)
		for z: float in [-0.36, 0.36]:
			b.box(IRON, Vector3(0.05, 0.66, 0.09), at(Vector3(s * 0.54, 0.86, z), Vector3(0, 0, -s * 15.0)), 0.01)
	for k: int in 14:
		var spin: float = k * 2.4
		b.add("paint:#5b4a40" if k % 3 else "paint:#7a4a34", KitMesh.pebble(k % 4),
			Transform3D(Basis(Vector3.UP, spin).scaled(Vector3(0.24, 0.17, 0.2)), Vector3(cos(spin) * 0.1 * (k % 4), 1.0 + 0.03 * (k % 3), -0.5 + k * 0.077)))
	root.add_child(done(b))
	for k: int in 2:
		var w := builder(8102)
		w.rod("steel", Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 0.045, 8)
		for x: float in [-0.5, 0.5]:
			w.cyl(IRON, 0.25, 0.09, at(Vector3(x + 0.045, 0, 0), Vector3(0, 0, 90)), 0.02, 20)
			w.cyl("steel", 0.29, 0.03, at(Vector3(x - 0.02 * signf(x) + 0.015, 0, 0), Vector3(0, 0, 90)), 0.008, 20)
			for j: int in 5:
				var a: float = TAU * j / 5.0
				w.cyl(DARK, 0.045, 0.1, at(Vector3(x + 0.05, cos(a) * 0.14, sin(a) * 0.14), Vector3(0, 0, 90)), 0.004, 8)
		var axle: MeshInstance3D = done(w, "Axle%d" % k)
		axle.position = Vector3(0, 0.29, -0.52 + k * 1.04)
		root.add_child(axle)
	var pot: Node3D = kettle()
	pot.name = "Kettle"
	pot.position = Vector3(0.04, 1.12, 0.16)
	pot.rotation.y = 0.6
	root.add_child(pot)
	return root


## An enamel kettle with a dent or two. Its spout points along +X.
static func kettle() -> Node3D:
	var root := Node3D.new()
	var b := builder(8103, "restored")
	var belly := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.21, 0, 1), Vector3(0.26, 0.05, 1), Vector3(0.265, 0.13, 0), Vector3(0.21, 0.27, 0),
		Vector3(0.13, 0.33, 1), Vector3(0.13, 0.35, 1), Vector3(0, 0.37, 0)])
	b.add("paint:#4f7f86", KitMesh.lathe(belly, 22))
	b.cyl(DARK, 0.268, 0.02, at(Vector3(0, 0.05, 0)), 0.005, 22)
	b.cyl("paint:#5c8d94", 0.12, 0.03, at(Vector3(0, 0.355, 0)), 0.01, 18)
	b.cyl(DARK, 0.035, 0.06, at(Vector3(0, 0.38, 0)), 0.015, 10)
	b.tube("paint:#4f7f86", PackedVector3Array([Vector3(0.21, 0.11, 0), Vector3(0.32, 0.17, 0), Vector3(0.37, 0.27, 0), Vector3(0.43, 0.32, 0)]), 0.042, 9)
	b.tube(DARK, PackedVector3Array([Vector3(-0.15, 0.3, 0), Vector3(-0.17, 0.46, 0), Vector3(-0.08, 0.56, 0), Vector3(0.08, 0.56, 0), Vector3(0.17, 0.46, 0), Vector3(0.15, 0.3, 0)]), 0.02, 7)
	root.add_child(done(b))
	return root


# --- The scrap magnet ----------------------------------------------------------------------------

const JIB_M: float = 3.1
const JIB_Y: float = 3.5

## A yard crane on a foot of cast iron. "Jib" turns about the mast, "Jib/Magnet" hangs on its cable,
## "Lever" is the hand lever at the side.
static func crane() -> Node3D:
	var root := Node3D.new()
	var b := builder(8111)
	b.cyl(DARK, 0.85, 0.22, Transform3D.IDENTITY, 0.05, 24)
	b.cyl(YELLOW, 0.55, 0.32, at(Vector3(0, 0.2, 0)), 0.05, 20)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.cyl("steel", 0.045, 0.06, at(Vector3(cos(a) * 0.7, 0.21, sin(a) * 0.7)), 0.01, 8)
	b.cyl(YELLOW, 0.17, 3.0, at(Vector3(0, 0.5, 0)), 0.02, 14)
	for y: float in [1.15, 2.4]:
		b.cyl(IRON, 0.21, 0.12, at(Vector3(0, y, 0)), 0.02, 14)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + PI * 0.25
		b.rod(YELLOW, Vector3(cos(a) * 0.5, 0.4, sin(a) * 0.5), Vector3(cos(a) * 0.12, 1.1, sin(a) * 0.12), 0.045, 7)
	b.box(IRON, Vector3(0.34, 0.8, 0.3), at(Vector3(1.0, 0.4, 0)), 0.03)
	b.box(DARK, Vector3(0.4, 0.06, 0.36), at(Vector3(1.0, 0.82, 0)), 0.01)
	root.add_child(done(b))
	var j := builder(8112)
	j.cyl(DARK, 0.24, 0.3, at(Vector3(0, -0.1, 0)), 0.03, 16)
	j.box(YELLOW, Vector3(0.2, 0.26, JIB_M + 0.2), at(Vector3(0, 0.12, JIB_M * 0.5)), 0.03)
	j.box(YELLOW, Vector3(0.18, 0.22, 1.1), at(Vector3(0, 0.12, -0.6)), 0.03)
	for k: int in 3:
		j.box(IRON, Vector3(0.6, 0.6, 0.16), at(Vector3(0, 0.06, -0.8 - k * 0.18)), 0.03)
	j.rod(YELLOW, Vector3(0, 0.2, 0), Vector3(0, 0.95, 0), 0.06, 8)
	j.rod("steel", Vector3(0, 0.93, 0), Vector3(0, 0.24, JIB_M - 0.3), 0.022, 6)
	j.rod("steel", Vector3(0, 0.93, 0), Vector3(0, 0.2, -1.05), 0.022, 6)
	j.cyl(IRON, 0.16, 0.08, at(Vector3(-0.04, 0.0, JIB_M), Vector3(0, 0, -90)), 0.015, 14)
	var jib: MeshInstance3D = done(j, "Jib")
	jib.position.y = JIB_Y
	root.add_child(jib)
	var m := builder(8113)
	m.cyl(RED, 0.46, 0.2, at(Vector3(0, 0, 0)), 0.04, 24)
	m.cyl("steel", 0.42, 0.05, at(Vector3(0, -0.04, 0)), 0.01, 24)
	m.cyl(IRON, 0.16, 0.16, at(Vector3(0, 0.2, 0)), 0.03, 14)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		m.rod("steel", Vector3(cos(a) * 0.36, 0.2, sin(a) * 0.36), Vector3(0, 0.62, 0), 0.02, 6)
	m.rod("steel", Vector3(0, 0.62, 0), Vector3(0, 1.0, 0), 0.02, 6)
	var magnet: MeshInstance3D = done(m, "Magnet")
	magnet.position = Vector3(0, -1.0, JIB_M)
	jib.add_child(magnet)
	var l := builder(8114)
	l.rod("steel", Vector3.ZERO, Vector3(0, 0.72, 0), 0.035, 8)
	l.cyl(RED, 0.07, 0.16, at(Vector3(0, 0.68, 0)), 0.03, 12)
	var lever: MeshInstance3D = done(l, "Lever")
	lever.position = Vector3(1.0, 0.84, 0)
	lever.rotation_degrees.x = -28.0
	root.add_child(lever)
	return root


## What sticks to the magnet, hanging from y = 0 down: a bucket, a stove pipe, a shovel, a hub cap.
static func scrap() -> Node3D:
	var root := Node3D.new()
	var b := builder(8115, "repaired")
	var pail := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.13, 0, 1), Vector3(0.18, 0.32, 1), Vector3(0.165, 0.32, 1), Vector3(0.12, 0.02, 1), Vector3(0, 0.02, 0)])
	b.add("steel", KitMesh.lathe(pail, 16), at(Vector3(0.3, -0.33, 0.12), Vector3(8, 0, -14)))
	b.cyl(DARK, 0.085, 0.62, at(Vector3(-0.46, -0.13, 0.1), Vector3(0, 40, -84)), 0.01, 12)
	b.rod(TIMBER, Vector3(-0.1, -0.06, -0.1), Vector3(-0.42, -0.8, -0.34), 0.022, 7)
	b.box("steel", Vector3(0.22, 0.28, 0.03), at(Vector3(-0.08, -0.07, -0.06), Vector3(20, 30, 24)), 0.01)
	b.cyl("steel", 0.2, 0.05, at(Vector3(0.1, -0.06, -0.3), Vector3(12, 0, 6)), 0.02, 18)
	b.box(RED, Vector3(0.12, 0.34, 0.1), at(Vector3(0.02, -0.2, 0.34), Vector3(6, 20, 9)), 0.015)
	root.add_child(done(b))
	return root


# --- The whistling valve -------------------------------------------------------------------------

## A riser out of the ground with a pressure gauge, a handwheel ("Wheel") and a brass whistle.
static func valve() -> Node3D:
	var root := Node3D.new()
	var b := builder(8121)
	b.cyl("concrete", 0.42, 0.14, Transform3D.IDENTITY, 0.03, 18)
	b.cyl(GREEN, 0.13, 1.3, at(Vector3(0, 0.12, 0)), 0.02, 14)
	for y: float in [0.16, 0.92, 1.3]:
		b.cyl(IRON, 0.2, 0.07, at(Vector3(0, y, 0)), 0.015, 16)
		for k: int in 6:
			var a: float = TAU * k / 6.0
			b.cyl("steel", 0.022, 0.1, at(Vector3(cos(a) * 0.165, y - 0.015, sin(a) * 0.165)), 0.004, 6)
	b.cyl(GREEN, 0.17, 0.26, at(Vector3(0, 0.68, 0)), 0.05, 16)
	b.cyl(IRON, 0.075, 0.16, at(Vector3(0, 0.8, 0.12), Vector3(90, 0, 0)), 0.015, 12)
	# The gauge on its elbow.
	b.tube(BRASS, PackedVector3Array([Vector3(0.12, 1.1, 0), Vector3(0.27, 1.1, 0), Vector3(0.3, 1.16, 0), Vector3(0.3, 1.26, 0)]), 0.025, 7)
	b.cyl(BRASS, 0.13, 0.07, at(Vector3(0.3, 1.37, -0.02), Vector3(90, 0, 0)), 0.015, 20)
	b.cyl(CREAM, 0.108, 0.075, at(Vector3(0.3, 1.37, -0.02), Vector3(90, 0, 0)), 0.005, 20)
	b.rod(DARK, Vector3(0.3, 1.37, 0.06), Vector3(0.24, 1.43, 0.06), 0.009, 5)
	# The whistle: a bell over its cup.
	b.cyl(BRASS, 0.045, 0.24, at(Vector3(0, 1.36, 0)), 0.01, 10)
	b.cyl(BRASS, 0.09, 0.05, at(Vector3(0, 1.58, 0)), 0.015, 16)
	b.cyl(BRASS, 0.085, 0.28, at(Vector3(0, 1.67, 0)), 0.02, 16)
	b.cyl(BRASS, 0.03, 0.07, at(Vector3(0, 1.95, 0)), 0.015, 10)
	root.add_child(done(b))
	var w := builder(8122)
	wheel_rim(w, RED, Vector3.ZERO, 0.24, Basis(Vector3.RIGHT, PI * 0.5), 0.026)
	w.cyl(IRON, 0.05, 0.08, at(Vector3(0, 0, -0.03), Vector3(90, 0, 0)), 0.01, 10)
	var wheel: MeshInstance3D = done(w, "Wheel")
	wheel.position = Vector3(0, 0.8, 0.33)
	root.add_child(wheel)
	return root


# --- The flue ------------------------------------------------------------------------------------

const FLUE_Y: float = 3.35

## A short iron stove flue on a brick foot, stayed by two rods, with a lid ("Lid") that lifts.
static func flue() -> Node3D:
	var root := Node3D.new()
	var b := builder(8131)
	for k: int in 5:
		for j: int in 4:
			var side: float = TAU * j / 4.0
			b.box("paint:#9a4f38" if (k + j) % 3 else "paint:#7f3f2e", Vector3(0.56, 0.13, 0.2),
				Transform3D(Basis(Vector3.UP, side), Basis(Vector3.UP, side) * Vector3(0.1 * (1 if k % 2 else -1), 0.075 + k * 0.142, 0.29)), 0.012)
	b.box("concrete", Vector3(0.9, 0.08, 0.9), at(Vector3(0, 0.76, 0)), 0.02)
	b.box(IRON, Vector3(0.26, 0.24, 0.05), at(Vector3(0, 0.36, 0.39)), 0.015)
	b.cyl(BRASS, 0.025, 0.05, at(Vector3(0.07, 0.36, 0.41), Vector3(90, 0, 0)), 0.01, 8)
	b.cyl(DARK, 0.21, 2.4, at(Vector3(0, 0.8, 0)), 0.02, 18)
	for y: float in [1.0, 1.8, 2.6]:
		b.cyl(IRON, 0.235, 0.09, at(Vector3(0, y, 0)), 0.02, 18)
	b.cyl(IRON, 0.27, 0.12, at(Vector3(0, FLUE_Y - 0.17, 0)), 0.03, 18)
	for s: float in [-1.0, 1.0]:
		b.rod("steel", Vector3(s * 0.2, 2.62, 0), Vector3(s * 0.95, 0.02, -0.5), 0.02, 6)
	root.add_child(done(b))
	var l := builder(8132)
	var hood := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.32, 0, 1), Vector3(0.31, 0.03, 1), Vector3(0.05, 0.17, 1), Vector3(0, 0.18, 0)])
	l.add(IRON, KitMesh.lathe(hood, 18), at(Vector3(0, 0, 0.27)))
	var lid: MeshInstance3D = done(l, "Lid")
	lid.position = Vector3(0, FLUE_Y - 0.03, -0.27)
	root.add_child(lid)
	return root


# --- The weather balloon -------------------------------------------------------------------------

const BALLOON_Y: float = 3.1

## y = 0 is the foot of its instrument box. "Bag" is the balloon above it.
static func balloon() -> Node3D:
	var root := Node3D.new()
	var b := builder(8141, "repaired")
	b.box(TIMBER, Vector3(0.62, 0.44, 0.44), at(Vector3(0, 0.27, 0)), 0.02)
	b.box(CREAM, Vector3(0.66, 0.05, 0.48), at(Vector3(0, 0.51, 0)), 0.015)
	for x: float in [-0.24, 0.24]:
		b.box(IRON, Vector3(0.05, 0.47, 0.46), at(Vector3(x, 0.27, 0)), 0.008)
		b.box(IRON, Vector3(0.07, 0.05, 0.56), at(Vector3(x, 0.025, 0)), 0.01)
	b.cyl(CREAM, 0.11, 0.02, at(Vector3(0, 0.3, 0.215), Vector3(90, 0, 0)), 0.005, 18)
	b.rod(DARK, Vector3(0, 0.3, 0.24), Vector3(0.05, 0.36, 0.24), 0.008, 5)
	# Three wind cups on a stalk.
	b.rod("steel", Vector3(0.24, 0.52, 0), Vector3(0.24, 0.82, 0), 0.014, 6)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		var tip := Vector3(0.24 + cos(a) * 0.16, 0.82, sin(a) * 0.16)
		b.rod("steel", Vector3(0.24, 0.82, 0), tip, 0.008, 5)
		b.add(RED, KitMesh.pebble(k), Transform3D(Basis().scaled(Vector3.ONE * 0.05), tip))
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.18, 0.18]:
			b.rod(DARK, Vector3(x, 0.52, z), Vector3(0, 1.45, 0), 0.008, 4)
	b.rod(DARK, Vector3(0, 1.45, 0), Vector3(0, BALLOON_Y - 1.05, 0), 0.01, 4)
	root.add_child(done(b))
	var g := builder(8142, "repaired")
	var skin := PackedVector3Array([Vector3(0, -1.06, 0), Vector3(0.09, -1.05, 1), Vector3(0.12, -0.96, 0)])
	for k: int in range(1, 12):
		var a: float = -PI * 0.5 + PI * (k + 0.6) / 12.6
		skin.append(Vector3(cos(a) * 0.95, sin(a) * 0.98, 0))
	skin.append(Vector3(0, 0.98, 0))
	g.add("paint:#d8ceb6", KitMesh.lathe(skin, 28))
	for k: int in 7:
		var gore := PackedVector3Array()
		for j: int in 11:
			var a: float = -PI * 0.44 + PI * 0.88 * j / 10.0
			var turn: float = TAU * k / 7.0
			gore.append(Vector3(cos(a) * 0.957 * cos(turn), sin(a) * 0.987, cos(a) * 0.957 * sin(turn)))
		g.tube("paint:#b3a78c", gore, 0.009, 4)
	g.box(RED, Vector3(0.34, 0.26, 0.012), at(Vector3(0.3, 0.12, 0.905), Vector3(-7, 18, 5)), 0.004)
	var bag: MeshInstance3D = done(g, "Bag")
	bag.position.y = BALLOON_Y
	root.add_child(bag)
	return root


# --- The lunch trolley ---------------------------------------------------------------------------

## Rolls along +Z. "Key" turns at its side, "Cover" lifts off the plate, "Sandwich" lies under it.
static func trolley() -> Node3D:
	var root := Node3D.new()
	var b := builder(8151, "repaired")
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.5, 0.5]:
			b.rod("steel", Vector3(x, 0.14, z), Vector3(x, 0.98, z), 0.024, 8)
			b.cyl(DARK, 0.085, 0.05, at(Vector3(x + 0.025, 0.085, z), Vector3(0, 0, 90)), 0.015, 14)
	for y: float in [0.3, 0.84]:
		b.box(CREAM, Vector3(0.74, 0.035, 1.1), at(Vector3(0, y, 0)), 0.012)
		for x: float in [-0.37, 0.37]:
			b.box(CREAM, Vector3(0.02, 0.09, 1.1), at(Vector3(x, y + 0.04, 0)), 0.006)
	b.tube("steel", PackedVector3Array([Vector3(-0.34, 0.98, -0.5), Vector3(-0.34, 1.05, -0.66), Vector3(0.34, 1.05, -0.66), Vector3(0.34, 0.98, -0.5)]), 0.022, 7)
	# The spring box and its key hole; below it cups and a tea urn.
	b.box(BLUE, Vector3(0.5, 0.3, 0.42), at(Vector3(0, 0.48, -0.22)), 0.03)
	b.cyl(BRASS, 0.06, 0.03, at(Vector3(0.25, 0.48, -0.22), Vector3(0, 0, -90)), 0.008, 14)
	for k: int in 6:
		var cup := PackedVector3Array([Vector3(0.028, 0, 1), Vector3(0.045, 0.07, 1), Vector3(0.038, 0.07, 1), Vector3(0, 0.02, 0)])
		b.add("paint:#dfe3dc" if k % 2 else BLUE, KitMesh.lathe(cup, 12), at(Vector3(-0.2 + (k % 3) * 0.17, 0.32, 0.16 + (k / 3) * 0.17)))
	b.cyl(BRASS, 0.1, 0.2, at(Vector3(-0.2, 0.86, -0.32)), 0.03, 16)
	b.cyl(BRASS, 0.05, 0.05, at(Vector3(-0.2, 1.06, -0.32)), 0.02, 12)
	b.box(CREAM, Vector3(0.2, 0.012, 0.15), at(Vector3(0.2, 0.866, -0.34), Vector3(0, 14, 0)), 0.002)
	var plate := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.14, 0, 1), Vector3(0.24, 0.025, 1), Vector3(0.23, 0.035, 1), Vector3(0.14, 0.012, 1), Vector3(0, 0.012, 0)])
	b.add("paint:#dfe3dc", KitMesh.lathe(plate, 22), at(Vector3(0, 0.86, 0.18)))
	root.add_child(done(b))
	var s := builder(8152, "restored")
	var half := PackedVector2Array([Vector2(-0.13, 0), Vector2(0.13, 0), Vector2(-0.13, 0.17)])
	for k: int in 2:
		var bread: Transform3D = at(Vector3(0.0, 0.0, -0.045 + k * 0.085))
		s.add("paint:#c99a5b", AnvilHubs.prism(half, 0.03), bread * at(Vector3(0, 0, -0.026)))
		s.add("paint:#c99a5b", AnvilHubs.prism(half, 0.03), bread * at(Vector3(0, 0, 0.026)))
		s.add("paint:#e7c14c", AnvilHubs.prism(half, 0.022), bread * at(Vector3(-0.006, 0.004, 0)))
	var bite: MeshInstance3D = done(s, "Sandwich")
	bite.position = Vector3(0, 0.878, 0.18)
	bite.rotation.y = 0.5
	root.add_child(bite)
	var c := builder(8153, "restored")
	var dome := PackedVector3Array([Vector3(0.225, 0, 1), Vector3(0.23, 0.02, 1), Vector3(0.21, 0.13, 0), Vector3(0.13, 0.22, 0), Vector3(0, 0.25, 0)])
	c.add("paint:#b4b8b3", KitMesh.lathe(dome, 24))
	c.cyl(BRASS, 0.028, 0.06, at(Vector3(0, 0.245, 0)), 0.012, 10)
	var cover: MeshInstance3D = done(c, "Cover")
	cover.position = Vector3(0, 0.885, 0.18)
	root.add_child(cover)
	var t := builder(8154, "restored")
	t.rod(BRASS, Vector3.ZERO, Vector3(0.12, 0, 0), 0.018, 7)
	for y: float in [-0.075, 0.075]:
		var loop := PackedVector3Array()
		for k: int in 13:
			var a: float = TAU * k / 12.0
			loop.append(Vector3(0.14, y + cos(a) * 0.055, sin(a) * 0.055))
		t.tube(BRASS, loop, 0.014, 6)
	var key: MeshInstance3D = done(t, "Key")
	key.position = Vector3(0.27, 0.48, -0.22)
	root.add_child(key)
	return root


# --- The drums -----------------------------------------------------------------------------------

const DRUM_R: float = 0.29
const DRUM_H: float = 0.92

## One steel drum's mesh, for a MultiMesh.
static func drum() -> MeshInstance3D:
	var b := builder(8161)
	var side := PackedVector3Array([Vector3(0, 0.02, 0), Vector3(DRUM_R - 0.02, 0.02, 1), Vector3(DRUM_R, 0, 1), Vector3(DRUM_R, 0.03, 1)])
	for y: float in [0.31, 0.61]:
		side.append_array([Vector3(DRUM_R - 0.012, y - 0.035, 0), Vector3(DRUM_R + 0.012, y, 0), Vector3(DRUM_R - 0.012, y + 0.035, 0)])
	side.append_array([Vector3(DRUM_R, DRUM_H - 0.03, 1), Vector3(DRUM_R, DRUM_H, 1), Vector3(DRUM_R - 0.02, DRUM_H - 0.02, 1), Vector3(0, DRUM_H - 0.02, 0)])
	b.add("paint:#8c3a26", KitMesh.lathe(side, 20))
	b.cyl(CREAM, DRUM_R + 0.004, 0.13, at(Vector3(0, 0.395, 0)), 0.004, 20)
	b.cyl(IRON, 0.04, 0.03, at(Vector3(0.15, DRUM_H - 0.03, 0)), 0.006, 10)
	b.cyl(IRON, 0.022, 0.025, at(Vector3(-0.17, DRUM_H - 0.03, 0.05)), 0.005, 8)
	return done(b, "Drum")


## What the last drum falls on: a works bell on a post, struck by its arm, and a tin box beside it
## ("Tin/Lid" opens).
static func bell_post() -> Node3D:
	var root := Node3D.new()
	var b := builder(8162)
	b.box("concrete", Vector3(0.5, 0.14, 0.5), at(Vector3(0, 0.07, 0)), 0.03)
	b.box(TIMBER, Vector3(0.14, 1.5, 0.14), at(Vector3(0, 0.85, 0)), 0.02)
	b.box(IRON, Vector3(0.05, 0.06, 0.5), at(Vector3(0, 1.52, -0.2)), 0.01)
	b.rod(IRON, Vector3(0, 1.2, -0.05), Vector3(0, 1.5, -0.36), 0.016, 6)
	root.add_child(done(b))
	var g := builder(8163, "restored")
	var bell := PackedVector3Array([Vector3(0.02, 0, 0), Vector3(0.09, -0.03, 0), Vector3(0.115, -0.14, 0), Vector3(0.17, -0.25, 1), Vector3(0.165, -0.265, 1), Vector3(0.1, -0.2, 0), Vector3(0, -0.06, 0)])
	g.add(BRASS, KitMesh.lathe(bell, 22))
	g.rod(IRON, Vector3(0, -0.06, 0), Vector3(0, -0.24, 0), 0.012, 6)
	g.add(IRON, KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.035), Vector3(0, -0.25, 0)))
	var hung: MeshInstance3D = done(g, "Bell")
	hung.position = Vector3(0, 1.49, -0.38)
	root.add_child(hung)
	var t := builder(8164)
	t.box(GREEN, Vector3(0.42, 0.24, 0.3), at(Vector3(0, 0.12, 0)), 0.02)
	t.box(BRASS, Vector3(0.06, 0.08, 0.02), at(Vector3(0, 0.2, 0.155)), 0.004)
	var tin: MeshInstance3D = done(t, "Tin")
	tin.position = Vector3(0.62, 0, 0.1)
	root.add_child(tin)
	var l := builder(8165)
	l.box(GREEN, Vector3(0.44, 0.06, 0.32), at(Vector3(0, 0.03, 0.16)), 0.015)
	var lid: MeshInstance3D = done(l, "Lid")
	lid.position = Vector3(0, 0.24, -0.16)
	tin.add_child(lid)
	return root


# --- The vending machine -------------------------------------------------------------------------

## Dark until it wakes: "Panel" holds everything lit, "Gift" lies in the tray.
static func vending() -> Node3D:
	var root := Node3D.new()
	var b := builder(8171)
	b.box(RED, Vector3(1.02, 1.86, 0.1), at(Vector3(0, 0.99, -0.34)), 0.03)
	for x: float in [-0.47, 0.47]:
		b.box(RED, Vector3(0.1, 1.86, 0.76), at(Vector3(x, 0.99, 0)), 0.03)
	b.box(RED, Vector3(1.04, 0.12, 0.78), at(Vector3(0, 1.88, 0)), 0.04)
	b.box(RED, Vector3(1.0, 0.56, 0.7), at(Vector3(0, 0.36, 0)), 0.03)
	b.box(DARK, Vector3(0.96, 0.1, 0.68), at(Vector3(0, 0.05, 0)), 0.01)
	b.box(RED, Vector3(0.3, 1.2, 0.66), at(Vector3(0.32, 1.23, 0.02)), 0.02)
	for y: float in [0.68, 1.02, 1.36]:
		b.box("steel", Vector3(0.62, 0.025, 0.5), at(Vector3(-0.13, y, -0.02)), 0.004)
	var tins: Array[String] = ["paint:#b9c2bd", YELLOW, BLUE, "paint:#7d8f5a", CREAM]
	for row: int in 3:
		for k: int in 5:
			if (row * 5 + k) % 7 == 3:
				continue  # sold, forty years ago
			b.cyl(tins[(row * 2 + k) % 5], 0.048, 0.17, at(Vector3(-0.37 + k * 0.12, 0.695 + row * 0.34, 0.08)), 0.01, 12)
	b.box(DARK, Vector3(0.56, 0.2, 0.05), at(Vector3(-0.13, 0.36, 0.345)), 0.01)
	b.box("steel", Vector3(0.6, 0.03, 0.12), at(Vector3(-0.13, 0.25, 0.38)), 0.008)
	b.box(DARK, Vector3(0.13, 0.022, 0.02), at(Vector3(0.32, 1.12, 0.36)), 0.003)
	b.cyl("steel", 0.035, 0.03, at(Vector3(0.32, 0.94, 0.345), Vector3(90, 0, 0)), 0.01, 12)
	for y: float in [1.3, 1.4, 1.5]:
		b.box(CREAM, Vector3(0.16, 0.05, 0.03), at(Vector3(0.32, y, 0.355)), 0.008)
	root.add_child(done(b))
	var p := builder(8172, "restored")
	p.box("trim:#ffc46a", Vector3(0.9, 0.13, 0.02), at(Vector3(0, 1.88, 0.395)), 0.006)
	p.box("trim:#ffd9a0", Vector3(0.6, 0.03, 0.03), at(Vector3(-0.13, 1.79, 0.22)), 0.006)
	p.cyl("trim:#6fd06a", 0.022, 0.02, at(Vector3(0.32, 1.2, 0.35), Vector3(90, 0, 0)), 0.004, 10)
	root.add_child(done(p, "Panel", 0.0))
	var g := builder(8173, "restored")
	g.box("wood:#b08a5a", Vector3(0.24, 0.11, 0.12), Transform3D.IDENTITY, 0.01)
	g.box(RED, Vector3(0.03, 0.115, 0.125), Transform3D.IDENTITY, 0.003)
	g.box(RED, Vector3(0.245, 0.115, 0.03), Transform3D.IDENTITY, 0.003)
	var gift: MeshInstance3D = done(g, "Gift")
	gift.position = Vector3(-0.13, 0.32, 0.41)
	gift.visible = false
	root.add_child(gift)
	return root


# --- The singing slag ----------------------------------------------------------------------------

## One slag stone: a dark crust and the heat in its cracks. size about 0.3 to 0.6 m.
static func slag(index: int, size: float) -> MeshInstance3D:
	var b := builder(8181 + index)
	var turn := Basis(Vector3.UP, index * 1.9)
	b.add("trim:#ff5a18", KitMesh.pebble(index % 4), Transform3D(turn.scaled(Vector3(size, size * 0.72, size * 0.86)), Vector3(0, size * 0.5, 0)))
	for k: int in 15:
		var a: float = k * 2.4 + index
		var y: float = -0.25 + 0.085 * k
		var out: float = sqrt(maxf(0.05, 1.0 - y * y))
		var n := Vector3(cos(a) * out, y, sin(a) * out)
		b.add("paint:#2b2725" if k % 2 else "paint:#38312d", KitMesh.pebble((k + index) % 4),
			Transform3D(Basis(Quaternion(Vector3.UP, n.normalized())).scaled(Vector3(size * 0.44, size * 0.2, size * 0.4)),
				Vector3(0, size * 0.5, 0) + n * Vector3(size * 0.86, size * 0.62, size * 0.76)))
	return done(b, "Stone%d" % index, 1.0)


# --- The lost crates -----------------------------------------------------------------------------

const CRATE_PAINT: Array[String] = ["paint:#c9862e", "paint:#4c7482", "paint:#8b9a63"]

## A conveyor crate on four castors, rolling along +Z. "Flap" is its lid, hinged at the back.
static func crate(index: int) -> Node3D:
	var root := Node3D.new()
	var s: float = [1.0, 0.86, 0.72][index]
	var b := builder(8191 + index)
	var t := Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO)
	b.box(CRATE_PAINT[index], Vector3(0.6, 0.44, 0.68), t * at(Vector3(0, 0.4, 0)), 0.03)
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.34, 0.34]:
			b.box(IRON, Vector3(0.07, 0.48, 0.07), t * at(Vector3(x, 0.4, z)), 0.015)
	for z: float in [-0.22, 0.22]:
		for x: float in [-0.2, 0.2]:
			b.cyl(DARK, 0.085, 0.05, t * at(Vector3(x + 0.025, 0.085, z), Vector3(0, 0, 90)), 0.015, 12)
			b.box(IRON, Vector3(0.09, 0.1, 0.06), t * at(Vector3(x, 0.14, z)), 0.01)
	b.box(CREAM, Vector3(0.3, 0.17, 0.012), t * at(Vector3(0, 0.44, 0.343)), 0.003)
	for k: int in index + 1:
		b.box(DARK, Vector3(0.035, 0.11, 0.016), t * at(Vector3((k - index * 0.5) * 0.07, 0.44, 0.345)), 0.002)
	root.add_child(done(b))
	var l := builder(8195 + index)
	l.box(CRATE_PAINT[index], Vector3(0.64, 0.05, 0.72) * s, at(Vector3(0, 0.025, 0.36) * s), 0.015)
	l.box(IRON, Vector3(0.2, 0.05, 0.05) * s, at(Vector3(0, 0.06, 0.62) * s), 0.01)
	var flap: MeshInstance3D = done(l, "Flap")
	flap.position = Vector3(0, 0.63, -0.36) * s
	root.add_child(flap)
	return root


# --- A finished base's plaque --------------------------------------------------------------------

const PLAQUE_Y: float = 1.12

## A cast-iron plate leaning on a brick pier, facing +Z. The words are Label3Ds on "Plate".
static func plaque(title: String, line: String) -> Node3D:
	var root := Node3D.new()
	var b := builder(8201, "repaired")
	b.box("concrete", Vector3(1.5, 0.12, 0.74), at(Vector3(0, 0.06, 0)), 0.03)
	for row: int in 5:
		for k: int in 5:
			for z: float in [-0.13, 0.13]:
				var x: float = -0.5 + k * 0.25 + (0.0 if row % 2 else 0.06)
				b.box(["paint:#8f4a35", "paint:#7c3d2c", "paint:#a05a40"][(row * 2 + k) % 3], Vector3(0.24, 0.115, 0.25),
					at(Vector3(clampf(x, -0.48, 0.5), 0.18 + row * 0.125, z)), 0.01)
	b.box("concrete", Vector3(1.32, 0.09, 0.62), at(Vector3(0, 0.79, 0)), 0.025)
	root.add_child(done(b))
	var p := builder(8202, "restored")
	p.box(DARK, Vector3(1.24, 0.8, 0.06), Transform3D.IDENTITY, 0.02)
	for y: float in [-0.375, 0.375]:
		p.box(IRON, Vector3(1.24, 0.045, 0.085), at(Vector3(0, y, 0.005)), 0.012)
	for x: float in [-0.597, 0.597]:
		p.box(IRON, Vector3(0.045, 0.79, 0.085), at(Vector3(x, 0, 0.005)), 0.012)
		for y: float in [-0.31, 0.31]:
			p.cyl(BRASS, 0.026, 0.03, at(Vector3(x * 0.89, y, 0.028), Vector3(90, 0, 0)), 0.01, 10)
	p.box(BRASS, Vector3(0.7, 0.012, 0.012), at(Vector3(0, 0.13, 0.034)), 0.003)
	var plate: MeshInstance3D = done(p, "Plate")
	plate.position = Vector3(0, PLAQUE_Y + 0.08, 0.02)
	plate.rotation_degrees.x = -16.0
	root.add_child(plate)
	plate.add_child(words(title, 58, Vector3(0, 0.235, 0.036), 1.06))
	plate.add_child(words(line, 42, Vector3(0, -0.12, 0.036), 1.06))
	return root


static func words(text: String, px: int, pos: Vector3, wide_m: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.pixel_size = 0.0019
	l.width = wide_m / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(0.86, 0.72, 0.46)
	l.outline_size = 0
	l.shaded = true
	l.position = pos
	l.visibility_range_end = 28.0
	return l


## The dust sheet over the plaque, before it slides off: a flat top, then folds that open to the hem.
static func sheet() -> MeshInstance3D:
	const SIDES: int = 64
	const ROWS: int = 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for row: int in ROWS + 1:
		var down: float = maxf(0.0, (row - 2) / float(ROWS - 2))  # 0 on top, 1 at the hem
		var wide: float = [0.0, 0.8, 1.0][mini(row, 2)]
		for k: int in SIDES + 1:
			var a: float = TAU * k / SIDES
			var fold: float = down * (0.028 * sin(a * 13.0) + 0.02 * sin(a * 7.0 + 1.0))
			var c := Vector2(cos(a), sin(a))
			var square: float = pow(pow(absf(c.x), 5.0) + pow(absf(c.y), 5.0), -0.2)
			st.add_vertex(Vector3(c.x * square * wide * (0.65 + 0.05 * down + fold), 0.9 - 0.9 * down - 0.05 * down * sin(a * 5.0) * 0.5 - 0.015 * wide,
				c.y * square * wide * (0.17 + 0.17 * down + fold)))
	for row: int in ROWS:
		for k: int in SIDES:
			var i: int = row * (SIDES + 1) + k
			for j: int in [i, i + 1, i + SIDES + 1, i + 1, i + SIDES + 2, i + SIDES + 1]:
				st.add_index(j)
	st.generate_normals()
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color(0.5, 0.44, 0.34)
	linen.roughness = 1.0
	linen.metallic_specular = 0.1
	linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.name = "Sheet"
	mesh.mesh = st.commit()
	mesh.material_override = linen
	return mesh


## A low yard lamp on an iron foot; its glass is lit by its own material.
static func bollard(index: int) -> Node3D:
	var root := Node3D.new()
	var b := builder(8210 + index)
	b.cyl(IRON, 0.13, 0.08, Transform3D.IDENTITY, 0.02, 14)
	b.cyl(DARK, 0.055, 0.62, at(Vector3(0, 0.06, 0)), 0.01, 10)
	b.cyl(IRON, 0.1, 0.05, at(Vector3(0, 0.66, 0)), 0.015, 12)
	b.cyl("trim:#ffb45c", 0.07, 0.16, at(Vector3(0, 0.71, 0)), 0.02, 12)
	for k: int in 4:
		var a: float = TAU * k / 4.0
		b.rod(IRON, Vector3(cos(a) * 0.085, 0.7, sin(a) * 0.085), Vector3(cos(a) * 0.085, 0.89, sin(a) * 0.085), 0.01, 5)
	var hood := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.14, 0, 1), Vector3(0.12, 0.035, 1), Vector3(0.03, 0.1, 1), Vector3(0, 0.11, 0)])
	b.add(IRON, KitMesh.lathe(hood, 14), at(Vector3(0, 0.88, 0)))
	root.add_child(done(b, "Body", 0.0))
	return root


## The works' whistle on its stand pipe.
static func whistle_post() -> Node3D:
	var root := Node3D.new()
	var b := builder(8220)
	b.cyl("concrete", 0.3, 0.1, Transform3D.IDENTITY, 0.03, 16)
	b.cyl(IRON, 0.07, 1.7, at(Vector3(0, 0.08, 0)), 0.01, 12)
	b.cyl(IRON, 0.12, 0.06, at(Vector3(0, 1.74, 0)), 0.015, 14)
	for x: float in [-0.13, 0.13]:
		b.tube(BRASS, PackedVector3Array([Vector3(0, 1.8, 0), Vector3(x * 0.9, 1.84, 0), Vector3(x, 1.94, 0)]), 0.026, 7)
		b.cyl(BRASS, 0.075, 0.04, at(Vector3(x, 1.93, 0)), 0.012, 14)
		b.cyl(BRASS, 0.07, 0.34 if x < 0 else 0.24, at(Vector3(x, 2.0, 0)), 0.02, 14)
	root.add_child(done(b))
	return root
