extends RefCounted
## What Lumi's lanes are made of (bowling_lane.gd): the raised lane itself, the rail the ball is let
## go from, the machine that sets the drums up, the board. x is across (+x on the left of who looks
## down the lane), +z runs from the rail (z 0) to the drums, y 0 is the top of the boards.

const IRON := "paint:#4a4744"
const DARK := "paint:#2f2d2b"
const RUST := "paint:#7a4630"
const RED := "paint:#8f3427"
const PANEL := "paint:#6f2f25"
const BLUE := "paint:#33567d"
const YELLOW := "paint:#d29a2c"
const CREAM := "paint:#e6dcc4"
const PLANK: Array[String] = ["wood:#8d6b49", "wood:#7f5f41", "wood:#997652", "wood:#86664a"]
const OLD_PLANK: Array[String] = ["wood:#6b5744", "wood:#74604b", "wood:#64513f"]
const SEE_M: float = 150.0

const BACK_Z: float = -4.6   # where the boards begin, behind Lumi
const LINE_Z: float = 0.35   # the chalk line: the lane proper starts here
const WIDE: float = 2.9      # half the width of the boards he stands on
const EDGE: float = 2.05     # half the width between the lane's side beams
const RAMP_M: float = 2.6
const LAMP_AT := Vector3(-2.25, 2.7, 0.0)
const PLATE_UP: float = 2.86 # the setting plate at rest, up in its housing


static func _node(b: KitMesh.Builder, see: float = SEE_M) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = see
	return mesh


static func _builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, "restored")


## The whole raised lane. kind "drums": oiled boards; "pucks": black glass with painted rings.
## deep: how far its legs reach below the boards.
static func lane(kind: String, cfg: Dictionary, deep: float) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5200)
	var end: float = float(cfg["sim"]["end"])
	var half: float = float(cfg["sim"]["half"])
	_approach(b)
	_frame(b, end, deep)
	# The gutters, a little lower, and the beams outside them.
	for s: float in [-1.0, 1.0]:
		b.box(DARK, Vector3(EDGE - half, 0.05, end - LINE_Z), KitMesh.xf(Vector3(s * (half + EDGE) * 0.5, -0.17, (end + LINE_Z) * 0.5)), 0.01)
		b.box(IRON, Vector3(0.03, 0.2, end - LINE_Z), KitMesh.xf(Vector3(s * (half + 0.015), -0.105, (end + LINE_Z) * 0.5)), 0.005)
		b.box(RUST, Vector3(0.18, 0.4, end - LINE_Z + 0.1), KitMesh.xf(Vector3(s * (EDGE + 0.09), -0.08, (end + LINE_Z) * 0.5)), 0.02)
		for k: int in 7:
			b.add("steel", KitMesh.bolt(0.035, 0.03), KitMesh.xf(Vector3(s * (EDGE + 0.09), 0.12, LINE_Z + 0.6 + k * 1.85)))
	if kind == "drums":
		var boards: int = 8
		var wide: float = half * 2.0 / boards
		for k: int in boards:
			var from: float = LINE_Z
			for part: int in 3:
				var to: float = end if part == 2 else from + 3.2 + 1.3 * ((k * 3 + part * 5) % 4) / 3.0
				b.box(PLANK[(k * 2 + part) % 4], Vector3(wide - 0.012, 0.09, to - from - 0.012), KitMesh.xf(Vector3(-half + (k + 0.5) * wide, -0.045, (from + to) * 0.5)), 0.008)
				from = to
		for k: int in 5:  # the darts to aim by
			var x: float = (k - 2) * 0.6
			b.box(DARK, Vector3(0.13, 0.012, 0.13), Transform3D(Basis.from_scale(Vector3(0.7, 1, 1.7)) * Basis(Vector3.UP, PI * 0.25), Vector3(x, 0.0, 4.4 - absf(k - 2) * 0.55)), 0.002)
		for at: Vector2 in preload("res://planet/planets/anvil/fun/bowling_sim.gd").triangle(float(cfg["first"]), float(cfg["gap"])):
			b.add(DARK, _ring(0.24, 0.285), KitMesh.xf(Vector3(at.x, 0.004, at.y)))
	else:
		root.add_child(_glass(half, end))
		var mid: float = float(cfg["middle"])
		var inner: float = 0.0
		var paints: Array[String] = [RED, CREAM, BLUE]
		for k: int in (cfg["rings"] as Array).size():
			var r: float = float(cfg["rings"][k][0])
			b.add(paints[k % 3], _ring(inner, r - 0.05), KitMesh.xf(Vector3(0, 0.005, mid)))
			inner = r
		b.box(CREAM, Vector3(0.04, 0.008, 3.2), KitMesh.xf(Vector3(0, 0.006, 5.2)), 0.001)
	b.box(CREAM, Vector3(half * 2.0, 0.014, 0.07), KitMesh.xf(Vector3(0, 0.0, LINE_Z)), 0.002)
	root.add_child(_node(b))
	return root


## A flat ring lying on the boards, its paint on the upper side only.
static func _ring(inner: float, outer: float) -> Array:
	var p := PackedVector3Array([Vector3(outer, 0, 1), Vector3(outer, 0.004, 1), Vector3(inner, 0.004, 1)])
	return KitMesh.lathe(p, 40)


static func _glass(half: float, end: float) -> MeshInstance3D:
	var glass := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(half * 2.0, 0.1, end - LINE_Z)
	glass.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.03, 0.05)
	m.roughness = 0.16
	m.metallic = 0.15
	m.metallic_specular = 0.8
	glass.material_override = m
	glass.position = Vector3(0, -0.05, (end + LINE_Z) * 0.5)
	glass.visibility_range_end = SEE_M
	return glass


## The boards Lumi stands on, with a ramp up to them from behind.
static func _approach(b: KitMesh.Builder) -> void:
	var deep: float = 0.36
	var n: int = roundi((LINE_Z - BACK_Z) / deep)
	for k: int in n:
		var cut: float = 0.05 * sin(k * 2.3)
		b.box(OLD_PLANK[k % 3], Vector3(WIDE * 2.0 + cut, 0.09, deep - 0.014), KitMesh.xf(Vector3(cut * 0.4, -0.045, BACK_Z + (k + 0.5) * deep)), 0.01)
	# A work lamp on a post, bent over the rail.
	var foot := Vector3(LAMP_AT.x - 0.5, 0, LAMP_AT.z)
	b.rod(IRON, foot, foot + Vector3(0, 2.5, 0), 0.05, 8)
	b.tube(IRON, PackedVector3Array([foot + Vector3(0, 2.45, 0), foot + Vector3(0.05, 2.75, 0), foot + Vector3(0.22, 2.9, 0), LAMP_AT + Vector3(0, 0.2, 0)]), 0.04, 7)
	b.add(PANEL, KitMesh.lathe(PackedVector3Array([Vector3(0.26, 0, 1), Vector3(0.24, 0.06, 0), Vector3(0.08, 0.2, 0), Vector3(0, 0.22, 0)]), 16), KitMesh.xf(LAMP_AT))
	b.cyl("trim:warm", 0.09, 0.08, KitMesh.xf(LAMP_AT - Vector3(0, 0.03, 0)), 0.02, 10)
	var slope: float = atan2(0.62, RAMP_M)
	var ramp := Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(0, 0, BACK_Z))
	for k: int in 7:
		b.box(OLD_PLANK[(k + 1) % 3], Vector3(3.8, 0.08, 0.37), ramp * KitMesh.xf(Vector3(0, -0.045, -(k + 0.5) * 0.385)), 0.01)
	for x: float in [-1.75, 1.75]:
		b.box(IRON, Vector3(0.1, 0.14, RAMP_M + 0.1), ramp * KitMesh.xf(Vector3(x, -0.15, -RAMP_M * 0.5)), 0.01)


## Low steel trestles, and boards down the sides so that nobody looks through underneath.
static func _frame(b: KitMesh.Builder, end: float, deep: float) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.12, 0.2, LINE_Z - BACK_Z), KitMesh.xf(Vector3(s * (WIDE - 0.06), -0.19, (LINE_Z + BACK_Z) * 0.5)), 0.015)
		b.box("wood:#54463a", Vector3(0.05, 0.42, LINE_Z - BACK_Z - 0.1), KitMesh.xf(Vector3(s * (WIDE - 0.1), -0.48, (LINE_Z + BACK_Z) * 0.5)), 0.008)
		b.box("wood:#54463a", Vector3(0.05, 0.42, end - LINE_Z), KitMesh.xf(Vector3(s * (EDGE + 0.06), -0.46, (LINE_Z + end) * 0.5)), 0.008)
		b.box("wood:#5d4e40", Vector3(WIDE - EDGE, 0.42, 0.05), KitMesh.xf(Vector3(s * (WIDE + EDGE) * 0.5, -0.3, LINE_Z - 0.03)), 0.008)
		var z: float = BACK_Z + 0.2
		while z < end:
			var x: float = s * ((WIDE if z < LINE_Z else EDGE + 0.12) - 0.12)
			b.rod(IRON, Vector3(x, -0.1, z), Vector3(x + s * 0.12, -deep, z), 0.055, 7)
			b.box(DARK, Vector3(0.3, 0.06, 0.3), KitMesh.xf(Vector3(x + s * 0.12, -deep + 0.03, z)), 0.01)
			z += 2.45


## The turning rail with its spring; what moves on it is `carriage`.
static func rail() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5210)
	b.cyl(IRON, 0.5, 0.07, Transform3D.IDENTITY, 0.02, 28)
	b.cyl("steel", 0.13, 0.12, Transform3D.IDENTITY, 0.02, 14)
	for x: float in [-0.19, 0.19]:
		b.rod("steel", Vector3(x, 0.14, -1.0), Vector3(x, 0.1, 0.62), 0.035, 8)
		for z: float in [-0.9, -0.1, 0.5]:
			b.rod(IRON, Vector3(x, 0.03, z), Vector3(x, 0.13, z), 0.03, 6)
	b.box(IRON, Vector3(0.56, 0.3, 0.08), KitMesh.xf(Vector3(0, 0.2, 0.05 - 1.08)), 0.015)
	b.rod(YELLOW, Vector3(-0.19, 0.12, 0.62), Vector3(0.19, 0.12, 0.62), 0.022, 6)
	root.add_child(_node(b, 90.0))
	return root


static func carriage() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5211)
	b.box(RED, Vector3(0.5, 0.26, 0.09), KitMesh.xf(Vector3(0, 0.3, -0.42)), 0.02)
	b.box("rubber", Vector3(0.36, 0.16, 0.06), KitMesh.xf(Vector3(0, 0.33, -0.36)), 0.02)
	for x: float in [-0.19, 0.19]:
		b.box(IRON, Vector3(0.1, 0.1, 0.34), KitMesh.xf(Vector3(x, 0.17, -0.36)), 0.015)
	root.add_child(_node(b, 90.0))
	return root


## A coil spring one metre long along +z, to be squeezed by its scale.
static func spring() -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(5212)
	var pts := PackedVector3Array()
	for k: int in 85:
		var a: float = TAU * k / 12.0
		pts.append(Vector3(cos(a) * 0.1, 0.3 + sin(a) * 0.1, k / 84.0))
	b.tube("steel", pts, 0.022, 5)
	return _node(b, 60.0)


## The rack beside the rail: two bars, sloping toward who takes the next one. Balls lie at rest_at().
static func rack(kind: String) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5220)
	for z: float in [-1.1, 1.1]:
		for x: float in [-0.24, 0.24]:
			b.rod(IRON, Vector3(x * 1.35, 0, z), Vector3(x, 0.52, z), 0.04, 7)
		b.box(IRON, Vector3(0.62, 0.07, 0.07), KitMesh.xf(Vector3(0, 0.5, z)), 0.01)
	for x: float in [-0.2, 0.2]:
		b.rod("steel", Vector3(x, 0.55, -1.2), Vector3(x, 0.55, 1.2), 0.035, 8)
	if kind == "pucks":
		b.box(PLANK[1], Vector3(0.72, 0.05, 2.35), KitMesh.xf(Vector3(0, 0.6, 0)), 0.01)
	b.box(YELLOW, Vector3(0.5, 0.16, 0.05), KitMesh.xf(Vector3(0, 0.62, 1.24)), 0.01)
	b.box(YELLOW, Vector3(0.5, 0.16, 0.05), KitMesh.xf(Vector3(0, 0.62, -1.24)), 0.01)
	root.add_child(_node(b, 110.0))
	return root


static func rest_at(kind: String, k: int) -> Vector3:
	return Vector3(0, 0.83 if kind == "drums" else 0.63, (k - 1) * 0.74)


## The bench the shifts sat on: two hard hats are still there, a red one and a blue one.
static func bench() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5230)
	for z: float in [-0.95, 0.95]:
		b.box(IRON, Vector3(0.36, 0.42, 0.08), KitMesh.xf(Vector3(0, 0.21, z)), 0.015)
	for x: float in [-0.13, 0.13]:
		b.box(OLD_PLANK[1], Vector3(0.23, 0.05, 2.3), KitMesh.xf(Vector3(x, 0.445, 0)), 0.01)
	var shell := PackedVector3Array([Vector3(0.23, 0, 1), Vector3(0.23, 0.02, 1), Vector3(0.168, 0.03, 0), Vector3(0.162, 0.085, 0), Vector3(0.135, 0.135, 0), Vector3(0.08, 0.17, 0), Vector3(0, 0.182, 0)])
	b.add(RED, KitMesh.lathe(shell, 18), KitMesh.xf(Vector3(0.02, 0.47, -0.5), Vector3(0, 20, 0)))
	b.add(BLUE, KitMesh.lathe(shell, 18), KitMesh.xf(Vector3(-0.03, 0.47, 0.05), Vector3(0, -30, 0)))
	b.box(RED, Vector3(0.03, 0.04, 0.17), KitMesh.xf(Vector3(0.02, 0.643, -0.5)), 0.01)
	b.box(BLUE, Vector3(0.03, 0.04, 0.17), KitMesh.xf(Vector3(-0.03, 0.643, 0.05)), 0.01)
	b.cyl(CREAM, 0.055, 0.12, KitMesh.xf(Vector3(0, 0.47, 0.62)), 0.01, 12)
	root.add_child(_node(b, 80.0))
	return root


## The machine over the drums: four posts, a housing the setting plate hides in, and behind it the
## pit with its rubber curtain. from: where the machine's front posts stand.
static func machine(from: float, end: float) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5240)
	var x_out: float = EDGE + 0.32
	var back: float = end - 0.1
	for s: float in [-1.0, 1.0]:
		for z: float in [from, back]:
			b.box(IRON, Vector3(0.16, 3.7, 0.16), KitMesh.xf(Vector3(s * x_out, 1.25, z)), 0.02)
			b.box(DARK, Vector3(0.34, 0.06, 0.34), KitMesh.xf(Vector3(s * x_out, -0.02, z)), 0.01)
		b.box(IRON, Vector3(0.12, 0.16, back - from), KitMesh.xf(Vector3(s * x_out, 2.0, (from + back) * 0.5)), 0.02)
		b.box(RUST, Vector3(0.05, 1.08, back - from + 0.1), KitMesh.xf(Vector3(s * (x_out - 0.05), 2.55, (from + back) * 0.5)), 0.01)
		for k: int in 5:
			b.box(IRON, Vector3(0.04, 0.96, 0.09), KitMesh.xf(Vector3(s * x_out, 2.56, from + 0.45 + k * (back - from - 0.9) / 4.0)), 0.01)
		b.rod("steel", Vector3(s * (EDGE + 0.09), 0.18, 1.0), Vector3(s * (EDGE + 0.09), 0.18, end), 0.03, 6)
	b.box(PANEL, Vector3(x_out * 2.0 + 0.1, 1.08, 0.07), KitMesh.xf(Vector3(0, 2.55, from)), 0.02)
	b.box(CREAM, Vector3(x_out * 2.0 - 0.3, 0.07, 0.03), KitMesh.xf(Vector3(0, 2.18, from - 0.045)), 0.005)
	b.box(CREAM, Vector3(x_out * 2.0 - 0.3, 0.07, 0.03), KitMesh.xf(Vector3(0, 2.92, from - 0.045)), 0.005)
	b.box(DARK, Vector3(x_out * 2.0 + 0.16, 0.07, back - from + 0.25), KitMesh.xf(Vector3(0, 3.1, (from + back) * 0.5)), 0.02)
	b.box(IRON, Vector3(0.7, 0.18, 0.5), KitMesh.xf(Vector3(0.1, 3.22, back - 0.8)), 0.03)  # low: the board is read over it
	# The pit: a box with strips of old belt before it.
	for s: float in [-1.0, 1.0]:
		b.box(RUST, Vector3(0.1, 1.5, 1.1), KitMesh.xf(Vector3(s * (EDGE + 0.1), 0.35, end + 0.65)), 0.02)
	b.box(RUST, Vector3(EDGE * 2.0 + 0.3, 1.5, 0.1), KitMesh.xf(Vector3(0, 0.35, end + 1.2)), 0.02)
	b.box(DARK, Vector3(EDGE * 2.0 + 0.3, 0.08, 1.25), KitMesh.xf(Vector3(0, 1.14, end + 0.62)), 0.02)
	b.box(DARK, Vector3(EDGE * 2.0, 0.05, 1.2), KitMesh.xf(Vector3(0, -0.05, end + 0.6)), 0.01)
	for k: int in 14:
		b.box("rubber", Vector3(0.285, 1.1, 0.025), KitMesh.xf(Vector3(-EDGE + 0.15 + k * 0.29, 0.57, end + 0.05 + 0.02 * (k % 2)), Vector3(0, 0, sin(k * 1.7) * 1.2)), 0.004)
	root.add_child(_node(b))
	return root


## The plate that lifts what stands and sets the next ones down, and the bar that sweeps.
static func plate(from: float, end: float) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5241)
	var long: float = end - from - 0.5
	b.box(IRON, Vector3(EDGE * 2.0 - 0.1, 0.07, long), KitMesh.xf(Vector3(0, 0.05, from + 0.2 + long * 0.5)), 0.015)
	b.box("hazard", Vector3(EDGE * 2.0 - 0.06, 0.1, 0.05), KitMesh.xf(Vector3(0, 0.05, from + 0.2)), 0.01)
	for x: float in [-1.2, 1.2]:
		b.rod("steel", Vector3(x, 0.08, from + long * 0.5), Vector3(x, 0.75, from + long * 0.5), 0.05, 8)
	root.add_child(_node(b, 90.0))
	return root


static func bar() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5242)
	b.box("hazard", Vector3(EDGE * 2.0 - 0.06, 0.2, 0.07), KitMesh.xf(Vector3(0, 0.14, 0)), 0.015)
	b.box("rubber", Vector3(EDGE * 2.0 - 0.1, 0.12, 0.03), KitMesh.xf(Vector3(0, 0.05, 0.03)), 0.005)
	for s: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(0.12, 0.34, 0.2), KitMesh.xf(Vector3(s * (EDGE + 0.03), 0.2, 0)), 0.02)
	root.add_child(_node(b, 90.0))
	return root


## The board on its two posts. It faces whoever stands at the rail: +x of this node is their right.
static func board() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(5250)
	for x: float in [-2.1, 2.1]:
		b.box(IRON, Vector3(0.14, 5.9, 0.14), KitMesh.xf(Vector3(x, 1.75, -0.14)), 0.02)
	b.box("paint:#23302b", Vector3(5.0, 2.0, 0.1), KitMesh.xf(Vector3(0, 3.85, 0)), 0.02)
	for y: float in [2.82, 4.88]:
		b.box(OLD_PLANK[0], Vector3(5.2, 0.12, 0.18), KitMesh.xf(Vector3(0, y, 0.02)), 0.015)
	for x: float in [-2.55, 2.55]:
		b.box(OLD_PLANK[1], Vector3(0.12, 2.1, 0.18), KitMesh.xf(Vector3(x, 3.85, 0.02)), 0.015)
	b.box(OLD_PLANK[2], Vector3(1.1, 0.05, 0.16), KitMesh.xf(Vector3(1.5, 2.9, 0.14)), 0.01)
	for k: int in 3:
		b.cyl(CREAM, 0.02, 0.14, KitMesh.xf(Vector3(1.2 + k * 0.21, 2.94, 0.14), Vector3(0, k * 40.0, 90)), 0.004, 6)
	b.box(DARK, Vector3(2.1, 1.72, 0.06), KitMesh.xf(Vector3(-1.35, 3.85, 0.06)), 0.02)
	b.box(PANEL, Vector3(3.6, 0.42, 0.08), KitMesh.xf(Vector3(0, 5.2, 0)), 0.02)
	for x: float in [-1.5, 1.5]:
		b.rod(IRON, Vector3(x, 4.9, -0.05), Vector3(x, 5.05, -0.05), 0.03, 6)
	root.add_child(_node(b))
	return root


## One flap of the board, turning about its upper edge.
static func flap(size: Vector2) -> MeshInstance3D:
	var b: KitMesh.Builder = _builder(5251)
	b.box("paint:#151413", Vector3(size.x, size.y, 0.03), KitMesh.xf(Vector3(0, -size.y * 0.5, 0)), 0.012)
	return _node(b, 90.0)


static func drum() -> Mesh:
	var b: KitMesh.Builder = _builder(5260)
	var r: float = 0.262
	var p := PackedVector3Array([Vector3(0, 0.02, 0), Vector3(r - 0.02, 0.02, 1), Vector3(r - 0.015, 0, 1), Vector3(r + 0.008, 0, 1), Vector3(r + 0.008, 0.025, 1), Vector3(r - 0.008, 0.035, 1)])
	for y: float in [0.28, 0.54]:
		p.append_array(PackedVector3Array([Vector3(r - 0.008, y - 0.03, 1), Vector3(r + 0.012, y - 0.012, 0), Vector3(r + 0.012, y + 0.012, 0), Vector3(r - 0.008, y + 0.03, 1)]))
	p.append_array(PackedVector3Array([Vector3(r - 0.008, 0.785, 1), Vector3(r + 0.008, 0.795, 1), Vector3(r + 0.008, 0.82, 1), Vector3(r - 0.015, 0.82, 1), Vector3(r - 0.02, 0.8, 1), Vector3(0, 0.8, 0)]))
	b.add("paint:#8c3a2a", KitMesh.lathe(p, 22))
	var band := PackedVector3Array([Vector3(r - 0.004, 0.33, 1), Vector3(r - 0.003, 0.335, 0), Vector3(r - 0.003, 0.485, 0), Vector3(r - 0.004, 0.49, 1)])
	b.add(CREAM, KitMesh.lathe(band, 22))
	b.cyl(DARK, 0.045, 0.02, KitMesh.xf(Vector3(0.14, 0.8, 0.06)), 0.004, 10)
	b.cyl(DARK, 0.025, 0.02, KitMesh.xf(Vector3(-0.15, 0.8, -0.05)), 0.004, 8)
	return _baked(b)


## A ball of slag as big as Lumi's chest: round enough, with lighter lumps that show it rolling.
static func ball() -> Mesh:
	var b: KitMesh.Builder = _builder(5261)
	var r: float = 0.33
	var p := PackedVector3Array()
	for k: int in 13:
		var a: float = -PI * 0.5 + PI * k / 12.0
		p.append(Vector3(maxf(cos(a) * r, 0.0), sin(a) * r, 0))
	var skin: Array = KitMesh.lathe(p, 22).duplicate()
	var v: PackedVector3Array = (skin[0] as PackedVector3Array).duplicate()
	for i: int in v.size():
		var q: Vector3 = v[i] / r
		v[i] *= 1.0 + 0.022 * sin(q.x * 6.0 + q.y * 4.0) + 0.02 * cos(q.z * 7.0 - q.y * 5.0)
	skin[0] = v
	b.add("paint:#413b39", skin)
	for k: int in 16:
		var y: float = 1.0 - 2.0 * (k + 0.5) / 16.0
		var a: float = k * 2.39996
		var n := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var s: float = 0.05 + 0.035 * ((k * 7) % 5) / 4.0
		b.add(["paint:#6d5c50", "paint:#2a2628", "paint:#7d4a33", "paint:#59626b"][k % 4], KitMesh.pebble(k % 4), KitMesh.look_y(n * (r - s * 0.22), n) * Transform3D(Basis.from_scale(Vector3(s, s * 0.5, s))))
	return _baked(b)


## A puck of black slag glass in a steel tyre, with a handle.
static func puck() -> Mesh:
	var b: KitMesh.Builder = _builder(5262)
	b.cyl("paint:#8b8f94", 0.3, 0.13, KitMesh.xf(Vector3(0, 0.01, 0)), 0.03, 26)
	b.cyl("paint:#191922", 0.265, 0.17, KitMesh.xf(Vector3(0, 0.0, 0)), 0.03, 26)
	for x: float in [-0.13, 0.13]:
		b.rod(YELLOW, Vector3(x, 0.15, 0), Vector3(x, 0.27, 0), 0.025, 7)
	b.rod(YELLOW, Vector3(-0.15, 0.275, 0), Vector3(0.15, 0.275, 0), 0.032, 8)
	return _baked(b)


## A mesh with its kit materials on itself, for a MultiMesh or several nodes.
static func _baked(b: KitMesh.Builder) -> Mesh:
	var made: MeshInstance3D = KitMesh.instance(b, b.state, true)
	var mesh: Mesh = made.mesh
	for i: int in mesh.get_surface_count():
		mesh.surface_set_material(i, made.get_active_material(i))
	made.free()
	return mesh


## The chalk arrow, one metre long along +z: dashes and a head, thin on the boards.
static func arrow() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(x0: float, z0: float, x1: float, z1: float, w: float) -> void:
		var along := Vector3(x1 - x0, 0, z1 - z0).normalized()
		var side: Vector3 = Vector3.UP.cross(along) * w * 0.5
		var a := Vector3(x0, 0, z0)
		var c := Vector3(x1, 0, z1)
		for p: Vector3 in [a - side, a + side, c + side, a - side, c + side, c - side]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	for k: int in 9:
		quad.call(0.012 * sin(k * 2.0), k * 0.105, 0.012 * sin(k * 2.0 + 1.0), k * 0.105 + 0.066, 0.085)
	quad.call(0.0, 1.0, 0.19, 0.92, 0.085)
	quad.call(0.0, 1.0, -0.19, 0.92, 0.085)
	var arrow_ := MeshInstance3D.new()
	arrow_.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.97, 0.95, 0.88, 0.92)
	arrow_.material_override = m
	arrow_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return arrow_
