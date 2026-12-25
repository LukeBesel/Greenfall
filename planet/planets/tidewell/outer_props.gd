extends RefCounted
## What belongs to the outer islands' plays (outer_play.gd): the tern chicks, their parents and nest
## boxes, the cannery's board and valves, the little crane and the five pieces of the Far Light.
## y = 0 is the ground, +Z the front.

const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const STRAW := "paint:#c9ad66"
const IRON := "dark_steel"
const CRANE_H: float = 13.0
const BOX_M: float = 1.25  # from nest box to nest box
const BOX_Y: float = 0.95
## The Far Light from the ground up: [height, radius at the foot, radius at the top].
const PIECES: Array = [[1.5, 1.35, 1.2], [1.7, 1.17, 1.03], [1.7, 1.0, 0.87], [1.25, 0.8, 0.8], [0.95, 0.98, 0.1]]
const FOOT_H: float = 0.45
const GIRDER_H: float = 0.55

static var _mats: Dictionary = {}


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 260.0) -> Node3D:
	if b.surface_count() > 0:
		var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
		mesh.visibility_range_end = far_m
		root.add_child(mesh)
	return root


## Plain matt colour: down and feathers. (The kit's paints lie on plate metal.)
static func _soft(color: Color) -> StandardMaterial3D:
	if not _mats.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		m.metallic_specular = 0.15
		_mats[color] = m
	return _mats[color]


static func _ball(to: Node3D, at: Vector3, size: Vector3, color: Color, turn: Vector3 = Vector3.ZERO, far_m: float = 160.0) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	var n := MeshInstance3D.new()
	n.mesh = ball
	n.material_override = _soft(color)
	n.position = at
	n.scale = size
	n.rotation = turn
	n.visibility_range_end = far_m
	to.add_child(n)
	return n


static func _spike(to: Node3D, at: Vector3, r: float, length: float, color: Color, turn: Vector3, far_m: float = 160.0) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = r
	cone.height = length
	cone.radial_segments = 8
	cone.rings = 1
	var n := MeshInstance3D.new()
	n.mesh = cone
	n.material_override = _soft(color)
	n.position = at
	n.rotation = turn
	n.visibility_range_end = far_m
	to.add_child(n)
	return n


# --- Terns ---------------------------------------------------------------------------------------

## A ball of speckled down on two short legs. The first child is what waddles.
static func chick() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var down := Color(0.86, 0.79, 0.64)
	_ball(body, Vector3(0, 0.23, -0.02), Vector3(0.32, 0.3, 0.38), down)
	_ball(body, Vector3(0, 0.42, 0.12), Vector3(0.22, 0.21, 0.22), down)
	for spot: Vector3 in [Vector3(0.07, 0.36, -0.08), Vector3(-0.08, 0.35, -0.03), Vector3(0.01, 0.33, -0.17), Vector3(0.0, 0.52, 0.09)]:
		_ball(body, spot, Vector3(0.09, 0.05, 0.1), Color(0.42, 0.35, 0.27))
	for side: float in [-1.0, 1.0]:
		_ball(body, Vector3(side * 0.085, 0.45, 0.185), Vector3.ONE * 0.045, Color(0.05, 0.05, 0.06))
		_ball(body, Vector3(side * 0.16, 0.24, -0.03), Vector3(0.07, 0.16, 0.24), down.darkened(0.1))
		_spike(body, Vector3(side * 0.07, 0.05, 0.02), 0.02, 0.12, Color(0.9, 0.42, 0.2), Vector3.ZERO)
		_ball(body, Vector3(side * 0.07, 0.01, 0.05), Vector3(0.08, 0.02, 0.12), Color(0.9, 0.42, 0.2))
	_spike(body, Vector3(0, 0.41, 0.27), 0.035, 0.12, Color(0.93, 0.45, 0.2), Vector3(PI * 0.5, 0, 0))
	return root


## A grown tern: white, grey on top, black cap, red bill, a forked tail. "WingL" and "WingR" beat.
static func tern() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	const FAR: float = 320.0
	_ball(body, Vector3(0, 0.0, 0), Vector3(0.26, 0.24, 0.78), Color(0.95, 0.95, 0.94), Vector3.ZERO, FAR)
	_ball(body, Vector3(0, 0.09, 0.36), Vector3(0.2, 0.19, 0.24), Color(0.96, 0.96, 0.95), Vector3.ZERO, FAR)
	_ball(body, Vector3(0, 0.135, 0.35), Vector3(0.19, 0.14, 0.25), Color(0.08, 0.08, 0.1), Vector3.ZERO, FAR)
	_spike(body, Vector3(0, 0.08, 0.55), 0.035, 0.22, Color(0.85, 0.2, 0.12), Vector3(PI * 0.5, 0, 0), FAR)
	for side: float in [-1.0, 1.0]:
		_spike(body, Vector3(side * 0.06, 0.02, -0.55), 0.06, 0.5, Color(0.93, 0.93, 0.93), Vector3(-PI * 0.5, side * 0.14, 0), FAR)
		var wing := Node3D.new()
		wing.name = "WingL" if side < 0.0 else "WingR"
		wing.position = Vector3(side * 0.08, 0.06, 0.08)
		body.add_child(wing)
		_ball(wing, Vector3(side * 0.34, 0, 0), Vector3(0.7, 0.035, 0.26), Color(0.78, 0.81, 0.84), Vector3(0, side * -0.15, 0), FAR)
		_ball(wing, Vector3(side * 0.86, 0, -0.12), Vector3(0.64, 0.03, 0.15), Color(0.72, 0.75, 0.79), Vector3(0, side * 0.35, 0), FAR)
	return root


## Where the parent of brood k sits: on the roof of its box.
static func box_top(k: int, boxes: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.3 * sin(k * 2.0)), Vector3((k - (boxes - 1) * 0.5) * BOX_M, BOX_Y + 1.03, 0.0))


## A row of open boxes on posts; the broods that are home sit in theirs.
static func nests(boxes: int, home: Array, chicks: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5410, {}, "restored")
	var half: float = boxes * BOX_M * 0.5
	for x: float in [-half + 0.15, 0.0, half - 0.15]:
		b.rod(TIMBER_DARK, Vector3(x, -0.7, 0), Vector3(x, BOX_Y, 0), 0.09, 8)
	b.box(TIMBER, Vector3(half * 2.0 + 0.2, 0.09, 1.05), KitMesh.xf(Vector3(0, BOX_Y, 0)), 0.02)
	# A ramp for short legs.
	b.box(TIMBER, Vector3(0.9, 0.05, 1.9), KitMesh.xf(Vector3(0, BOX_Y * 0.5, 1.28), Vector3(31, 0, 0)), 0.01)
	for k: int in 5:
		b.box(TIMBER_DARK, Vector3(0.9, 0.04, 0.06), KitMesh.xf(Vector3(0, BOX_Y * (0.9 - 0.19 * k), 0.68 + 0.31 * k), Vector3(31, 0, 0)), 0.005)
	for k: int in boxes:
		var x: float = (k - (boxes - 1) * 0.5) * BOX_M
		var paint: String = [CREAM, "paint:#7fb0b8", "paint:#e0a64f", "paint:#c97b63"][k % 4]
		# Open at both ends: he comes from the pad and stands by the light, and sees the chicks from both.
		b.box(paint, Vector3(1.05, 0.16, 0.06), KitMesh.xf(Vector3(x, BOX_Y + 0.12, -0.44)), 0.01)
		for side: float in [-0.5, 0.5]:
			b.box(paint, Vector3(0.06, 0.7, 0.9), KitMesh.xf(Vector3(x + side, BOX_Y + 0.4, 0)), 0.01)
		b.box(paint, Vector3(1.05, 0.16, 0.06), KitMesh.xf(Vector3(x, BOX_Y + 0.12, 0.44)), 0.01)
		b.box(TIMBER_DARK, Vector3(1.2, 0.07, 1.15), KitMesh.xf(Vector3(x, BOX_Y + 0.86, 0.03), Vector3(9, 0, 0)), 0.01)
		for j: int in 12:
			var a: float = TAU * j / 12.0
			b.rod(STRAW, Vector3(x + cos(a) * 0.36, BOX_Y + 0.08 + 0.03 * (j % 3), sin(a) * 0.32), Vector3(x + cos(a + 1.2) * 0.34, BOX_Y + 0.1 + 0.03 * (j % 2), sin(a + 1.2) * 0.3), 0.018, 4)
		if k < home.size() and bool(home[k]):
			for j: int in chicks:
				var sits: Node3D = chick()
				sits.position = Vector3(x + (j - (chicks - 1) * 0.5) * 0.3, BOX_Y + 0.02, 0.05 + 0.08 * (j % 2))
				sits.rotation.y = (j - 1) * 0.35
				sits.scale = Vector3.ONE * 0.85
				root.add_child(sits)
	# He goes round them, and they don't come between him and the camera.
	var row := Vector3(half * 2.0 + 0.2, BOX_Y + 0.95, 1.1)
	YardArt.solid(root, row, Vector3(0, row.y * 0.5, 0), "NestSolid")
	YardArt.view_wall(root, row + Vector3(0, 0.35, 0), Vector3(0, row.y * 0.5 + 0.17, 0))  # with the birds on top
	return _done(root, b)


# --- The cannery's valves ------------------------------------------------------------------------

static func board() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5430, {}, "restored")
	for x: float in [-0.85, 0.85]:
		b.rod(TIMBER_DARK, Vector3(x, -0.2, 0), Vector3(x, 2.15, 0), 0.07, 8)
	b.box(TIMBER, Vector3(1.9, 1.25, 0.07), KitMesh.xf(Vector3(0, 1.45, 0)), 0.015)
	b.box("paint:#2f3a3a", Vector3(1.7, 1.05, 0.03), KitMesh.xf(Vector3(0, 1.45, 0.05)), 0.005)
	b.box(TIMBER_DARK, Vector3(2.2, 0.08, 0.5), KitMesh.xf(Vector3(0, 2.2, 0.08), Vector3(12, 0, 0)), 0.01)
	for k: int in 6:  # six lines of chalk
		b.box(CREAM, Vector3(1.05 - 0.13 * ((k * 5) % 4), 0.035, 0.01), KitMesh.xf(Vector3(-0.2 - 0.06 * ((k * 5) % 4), 1.83 - 0.15 * k, 0.07)), 0.002)
		b.cyl(CREAM, 0.03, 0.01, KitMesh.xf(Vector3(-0.78, 1.83 - 0.15 * k, 0.065), Vector3(90, 0, 0)), 0.002, 8)
	return _done(root, b)


## A valve on its pipe: a wheel to turn, a plate with its picture. Open, brown water runs out of the
## pipe's end; closed, the wheel is green and nothing runs.
static func valve(picture: String, closed: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5440, {}, "restored" if closed else "repaired")
	b.tube("paint:#6d7f80", PackedVector3Array([Vector3(-1.5, -0.3, 0), Vector3(-1.5, 0.55, 0), Vector3(1.05, 0.55, 0), Vector3(1.35, 0.35, 0)]), 0.2, 12, 0.3)
	for x: float in [-0.95, -0.35, 0.35, 0.85]:
		b.cyl(IRON, 0.27, 0.1, KitMesh.xf(Vector3(x + 0.05, 0.55, 0), Vector3(0, 0, 90)), 0.02, 12)
	b.box("paint:#6d7f80", Vector3(0.52, 0.52, 0.52), KitMesh.xf(Vector3(0, 0.6, 0)), 0.08, 2)
	b.rod("steel", Vector3(0, 0.75, 0.1), Vector3(0, 1.08, 0.42), 0.045, 8)
	# The plate stands behind the wheel, over it.
	b.rod(IRON, Vector3(0, 0.6, -0.25), Vector3(0, 1.65, -0.25), 0.04, 6)
	_done(root, b)
	# The plate is enamel: no rust, the picture must be plain from afar.
	var plate := MeshInstance3D.new()
	var flat := BoxMesh.new()
	flat.size = Vector3(1.05, 0.95, 0.05)
	plate.mesh = flat
	plate.material_override = _soft(Color(0.93, 0.89, 0.78))
	plate.position = Vector3(0, 2.05, -0.22)
	plate.visibility_range_end = 260.0
	root.add_child(plate)
	var ink := KitMesh.Builder.new(5442, {}, "restored")
	_picture(ink, picture, KitMesh.xf(Vector3(0, 2.05, -0.19)))
	_done(root, ink)
	var wheel := Node3D.new()
	var tilt := Node3D.new()
	tilt.transform = KitMesh.xf(Vector3(0, 1.1, 0.44), Vector3(-45, 0, 0))
	root.add_child(tilt)
	wheel.name = "Wheel"
	tilt.add_child(wheel)
	var w := KitMesh.Builder.new(5441, {}, "restored")
	var rim := PackedVector3Array()
	for k: int in 25:
		rim.append(Vector3(cos(TAU * k / 24.0), sin(TAU * k / 24.0), 0) * 0.38)
	var paint: String = "paint:#3f9a63" if closed else RED
	w.tube(paint, rim, 0.04, 8)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		w.rod(paint, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.38, 0.03, 6)
	w.cyl("steel", 0.08, 0.1, KitMesh.xf(Vector3(0, 0, -0.03), Vector3(90, 0, 0)), 0.02, 10)
	_done(wheel, w)
	if not closed:
		var run := _ball(root, Vector3(1.52, 0.1, 0), Vector3(0.24, 0.62, 0.26), Color(0.36, 0.3, 0.2), Vector3(0, 0, 0.35))
		run.name = "Run"
		_ball(root, Vector3(1.75, 0.0, 0), Vector3(1.5, 0.05, 1.15), Color(0.31, 0.27, 0.19))
	return root


## A flat picture in the plate's own plane, about 0.8 wide.
static func _picture(b: KitMesh.Builder, what: String, t: Transform3D) -> void:
	const INK := "paint:#23404a"
	const FLAT := 0.02
	var disc := func(key: String, x: float, y: float, rx: float, ry: float, turn: float = 0.0) -> void:
		b.add(key, KitMesh.bevel_cylinder(1.0, FLAT, 0.004, 18), t * Transform3D(Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(rx, 1.0, ry)), Vector3(x, y, 0)))
	var line := func(key: String, pts: Array, r: float) -> void:
		var out := PackedVector3Array()
		for p: Vector2 in pts:
			out.append(t * Vector3(p.x, p.y, 0.015))
		b.tube(key, out, r, 6)
	match what:
		"crab":
			disc.call("paint:#c8502f", 0.0, -0.06, 0.22, 0.14)
			for s: float in [-1.0, 1.0]:
				for k: int in 3:
					line.call("paint:#c8502f", [Vector2(s * 0.17, -0.08 - 0.03 * k), Vector2(s * (0.33 - 0.03 * k), -0.1 - 0.06 * k), Vector2(s * (0.38 - 0.05 * k), -0.2 - 0.06 * k)], 0.018)
				line.call("paint:#c8502f", [Vector2(s * 0.17, 0.0), Vector2(s * 0.32, 0.1), Vector2(s * 0.27, 0.22)], 0.025)
				disc.call("paint:#c8502f", s * 0.25, 0.26, 0.085, 0.065, s * 0.6)
				line.call(INK, [Vector2(s * 0.06, 0.05), Vector2(s * 0.07, 0.15)], 0.012)
				disc.call(INK, s * 0.07, 0.17, 0.03, 0.03)
		"anchor":
			line.call(INK, [Vector2(0, 0.24), Vector2(0, -0.32)], 0.032)
			line.call(INK, [Vector2(-0.17, 0.13), Vector2(0.17, 0.13)], 0.026)
			var arc: Array = []
			for k: int in 11:
				arc.append(Vector2(sin(lerpf(-1.25, 1.25, k / 10.0)) * 0.3, -0.02 - cos(lerpf(-1.25, 1.25, k / 10.0)) * 0.3))
			line.call(INK, arc, 0.032)
			var ring: Array = []
			for k: int in 13:
				ring.append(Vector2(cos(TAU * k / 12.0) * 0.065, 0.3 + sin(TAU * k / 12.0) * 0.065))
			line.call(INK, ring, 0.02)
			for s: float in [-1.0, 1.0]:
				line.call(INK, [Vector2(s * 0.36, -0.13), Vector2(s * 0.285, -0.1), Vector2(s * 0.22, -0.02)], 0.026)
		"star":
			for k: int in 5:
				var a: float = TAU * k / 5.0 + PI * 0.5
				disc.call("paint:#e08a3c", cos(a) * 0.17, sin(a) * 0.17 - 0.02, 0.19, 0.075, a)
				for m: int in 3:
					disc.call("paint:#f6d9a8", cos(a) * (0.08 + 0.09 * m), sin(a) * (0.08 + 0.09 * m) - 0.02, 0.018, 0.018)
			disc.call("paint:#e08a3c", 0.0, -0.02, 0.11, 0.11)
		"octopus":
			disc.call("paint:#8a4f8f", 0.0, 0.17, 0.17, 0.19)
			for k: int in 8:
				var s: float = -1.0 if k < 4 else 1.0
				var m: float = float(k % 4)
				line.call("paint:#8a4f8f", [Vector2(s * (0.02 + 0.03 * m), 0.04), Vector2(s * (0.05 + 0.085 * m), -0.12 + 0.03 * m), Vector2(s * (0.03 + 0.1 * m), -0.28 + 0.06 * m), Vector2(s * (0.09 + 0.1 * m), -0.33 + 0.07 * m)], 0.02)
			for s: float in [-1.0, 1.0]:
				disc.call(CREAM, s * 0.065, 0.14, 0.04, 0.045)
				disc.call(INK, s * 0.065, 0.135, 0.022, 0.028)
		"fish":
			disc.call("paint:#3f7fa8", -0.05, 0.0, 0.28, 0.14)
			line.call("paint:#3f7fa8", [Vector2(0.2, 0.0), Vector2(0.38, 0.15), Vector2(0.34, 0.0), Vector2(0.38, -0.15), Vector2(0.2, 0.0)], 0.035)
			line.call(CREAM, [Vector2(-0.14, 0.1), Vector2(-0.1, 0.0), Vector2(-0.14, -0.1)], 0.012)
			disc.call(CREAM, -0.22, 0.035, 0.032, 0.032)
			disc.call(INK, -0.22, 0.035, 0.017, 0.017)
			disc.call("paint:#3f7fa8", -0.02, 0.14, 0.1, 0.05, 0.3)
		"bell":
			var gold := "paint:#c4933a"
			disc.call(gold, 0.0, 0.1, 0.14, 0.17)
			for k: int in 6:
				line.call(gold, [Vector2(-0.14 - 0.018 * k, 0.09 - 0.05 * k), Vector2(0.14 + 0.018 * k, 0.09 - 0.05 * k)], 0.032)
			line.call(gold, [Vector2(-0.29, -0.2), Vector2(0.29, -0.2)], 0.03)
			disc.call(INK, 0.0, -0.27, 0.05, 0.05)
			line.call(INK, [Vector2(-0.05, 0.27), Vector2(0.0, 0.34), Vector2(0.05, 0.27)], 0.02)


# --- The crane and the Far Light -----------------------------------------------------------------

static func crane_post() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5460, {}, "repaired")
	b.cyl("paint:#8c8478", 1.7, 0.35, KitMesh.xf(Vector3(0, -0.1, 0)), 0.08, 20)
	var legs: Array[Vector3] = [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1), Vector3(-1, 0, 1)]
	for k: int in 4:
		var a: Vector3 = legs[k]
		var c: Vector3 = legs[(k + 1) % 4]
		b.rod("paint:yellow", a * 0.62 + Vector3.UP * 0.2, a * 0.42 + Vector3.UP * (CRANE_H - 0.4), 0.09, 8)
		for m: int in 7:
			var y0: float = 0.4 + m * 1.7
			var y1: float = y0 + 1.7
			var r0: float = lerpf(0.62, 0.42, y0 / CRANE_H)
			var r1: float = lerpf(0.62, 0.42, y1 / CRANE_H)
			b.rod("paint:yellow", a * r0 + Vector3.UP * y0, c * r1 + Vector3.UP * y1, 0.04, 6)
			b.rod("paint:yellow", a * r1 + Vector3.UP * y1, c * r1 + Vector3.UP * y1, 0.04, 6)
	b.cyl(IRON, 0.75, 0.3, KitMesh.xf(Vector3(0, CRANE_H - 0.45, 0)), 0.05, 18)
	# The lever's stand, where Lumi works it.
	b.box("paint:navy", Vector3(0.8, 0.85, 0.45), KitMesh.xf(Vector3(0, 0.55, -1.55)), 0.05)
	b.box(IRON, Vector3(0.7, 0.05, 0.4), KitMesh.xf(Vector3(0, 1.0, -1.58), Vector3(-14, 0, 0)), 0.01)
	for x: float in [-0.2, 0.2]:
		b.rod("steel", Vector3(x, 1.0, -1.6), Vector3(x * 1.2, 1.42, -1.72), 0.025, 6)
		b.cyl(RED, 0.06, 0.1, KitMesh.xf(Vector3(x * 1.2, 1.4, -1.72)), 0.03, 10)
	_done(root, b, 500.0)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 1.25
	tube.height = 6.0
	shape.shape = tube
	shape.position.y = 3.0
	body.add_child(shape)
	root.add_child(body)
	return root


## The arm, along +Z; its "Trolley" runs on it over the hook.
static func crane_arm(reach: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Arm"
	root.position.y = CRANE_H
	var b := KitMesh.Builder.new(5461, {}, "repaired")
	var last: float = reach + 0.8
	for x: float in [-0.38, 0.38]:
		b.rod("paint:yellow", Vector3(x, 0, -3.6), Vector3(x, 0, last), 0.07, 8)
	b.rod("paint:yellow", Vector3(0, 0.75, -2.6), Vector3(0, 0.6, last - 0.6), 0.06, 8)
	var m: float = -2.4
	while m < last - 1.0:
		for x: float in [-0.38, 0.38]:
			b.rod("paint:yellow", Vector3(x, 0, m), Vector3(0, 0.7, m + 0.75), 0.03, 6)
			b.rod("paint:yellow", Vector3(0, 0.7, m + 0.75), Vector3(x, 0, m + 1.5), 0.03, 6)
		b.rod("paint:yellow", Vector3(-0.38, 0, m), Vector3(0.38, 0, m), 0.03, 6)
		m += 1.5
	b.rod(IRON, Vector3(0, 0, 0), Vector3(0, 2.2, 0), 0.09, 8)
	b.rod(IRON, Vector3(0, 2.2, 0), Vector3(0, 0.62, last * 0.72), 0.025, 6)
	b.rod(IRON, Vector3(0, 2.2, 0), Vector3(0, 0.3, -3.3), 0.025, 6)
	b.box("paint:#8c8478", Vector3(1.2, 1.1, 1.3), KitMesh.xf(Vector3(0, -0.35, -3.1)), 0.06)
	_done(root, b, 500.0)
	var trolley := Node3D.new()
	trolley.name = "Trolley"
	root.add_child(trolley)
	var t := KitMesh.Builder.new(5462, {}, "repaired")
	t.box(RED, Vector3(1.0, 0.24, 0.8), KitMesh.xf(Vector3(0, -0.16, 0)), 0.04)
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.25, 0.25]:
			t.cyl(IRON, 0.12, 0.08, KitMesh.xf(Vector3(x, 0.1, z), Vector3(0, 0, 90)), 0.02, 10)
	_done(trolley, t, 500.0)
	return root


## A metre of rope, from the hook up; scaled to the trolley.
static func rope() -> MeshInstance3D:
	var line := CylinderMesh.new()
	line.top_radius = 0.03
	line.bottom_radius = 0.03
	line.height = 1.0
	line.radial_segments = 6
	line.rings = 1
	line.material = _soft(Color(0.12, 0.13, 0.14))
	var st := SurfaceTool.new()
	st.append_from(line, 0, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = line.material
	n.visibility_range_end = 400.0
	return n


## y = 0 is the hook's own mouth.
static func hook() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5463, {}, "repaired")
	b.box("paint:yellow", Vector3(0.42, 0.5, 0.26), KitMesh.xf(Vector3(0, 0.75, 0)), 0.05)
	b.rod("steel", Vector3(0, 0.55, 0), Vector3(0, 0.3, 0), 0.045, 8)
	var bow := PackedVector3Array()
	for k: int in 9:
		var a: float = lerpf(PI * 0.5, -PI * 0.75, k / 8.0)
		bow.append(Vector3(cos(a) * 0.17, 0.15 + sin(a) * 0.17, 0))
	b.tube("steel", bow, 0.045, 8)
	return _done(root, b, 400.0)


## The dark round patch right under the hook: where a load comes down.
static func hook_shade() -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.75
	disc.height = 0.02
	disc.radial_segments = 24
	disc.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.02, 0.04, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var n := MeshInstance3D.new()
	n.mesh = disc
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func piece_h(k: int) -> float:
	return float(PIECES[k][0])


static func piece_y(k: int) -> float:
	var y: float = FOOT_H
	for j: int in k:
		y += piece_h(j)
	return y


static func lamp_y() -> float:
	return piece_y(3) + piece_h(3) * 0.5


static func light_foot() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5470, {}, "repaired")
	b.cyl("paint:#8c8478", 2.0, FOOT_H + 0.4, KitMesh.xf(Vector3(0, -0.4, 0)), 0.08, 22)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		b.cyl(IRON, 0.05, 0.14, KitMesh.xf(Vector3(cos(a) * 1.55, FOOT_H, sin(a) * 1.55)), 0.01, 6)
	_done(root, b, 500.0)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 1.9
	tube.height = 3.0
	shape.shape = tube
	shape.position.y = 1.5 - 0.4
	body.add_child(shape)
	root.add_child(body)
	return root


## Piece k from its own foot up: three drums, the lamp room, the roof. Fresh once it stands.
static func light_piece(k: int, stands: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5471 + k, {}, "restored" if stands else "repaired")
	var h: float = PIECES[k][0]
	var r0: float = PIECES[k][1]
	var r1: float = PIECES[k][2]
	if k < 3:
		b.add([RED, CREAM, RED][k], KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(r0 - 0.03, 0, 0), Vector3(r0, 0.03, 0), Vector3(r1, h - 0.03, 0), Vector3(r1 - 0.03, h, 0), Vector3(0, h, 0)]), 26))
		b.cyl(IRON, r0 + 0.04, 0.09, Transform3D.IDENTITY, 0.02, 26)
		if k == 0:
			b.box(TIMBER_DARK, Vector3(0.62, 1.1, 0.12), KitMesh.xf(Vector3(0, 0.62, r0 - 0.07), Vector3(-6, 0, 0)), 0.03)
			b.cyl("steel", 0.035, 0.05, KitMesh.xf(Vector3(0.2, 0.62, r0 - 0.02), Vector3(90, 0, 0)), 0.01, 8)
		else:
			b.box("paint:#2f4650", Vector3(0.34, 0.5, 0.1), KitMesh.xf(Vector3(0, h * 0.5, (r0 + r1) * 0.5 - 0.03), Vector3(-5, 0, 0)), 0.03)
	elif k == 3:
		b.cyl(IRON, 1.2, 0.1, Transform3D.IDENTITY, 0.02, 24)
		for j: int in 12:
			var a: float = TAU * j / 12.0
			b.rod(IRON, Vector3(cos(a) * 1.13, 0.1, sin(a) * 1.13), Vector3(cos(a) * 1.13, 0.55, sin(a) * 1.13), 0.02, 5)
		var rail := PackedVector3Array()
		for j: int in 25:
			rail.append(Vector3(cos(TAU * j / 24.0) * 1.13, 0.55, sin(TAU * j / 24.0) * 1.13))
		b.tube(IRON, rail, 0.025, 6)
		b.cyl("trim:warm" if stands else "paint:#5d6466", 0.3, 0.7, KitMesh.xf(Vector3(0, 0.3, 0)), 0.1, 14)
		for j: int in 8:
			var a: float = TAU * j / 8.0
			b.rod(CREAM, Vector3(cos(a) * r0, 0.1, sin(a) * r0), Vector3(cos(a) * r0, h, sin(a) * r0), 0.045, 6)
		b.cyl(CREAM, r0 + 0.05, 0.1, KitMesh.xf(Vector3(0, h - 0.1, 0)), 0.02, 22)
	else:
		b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(r0, 0, 0), Vector3(r0, 0.06, 0), Vector3(r0 * 0.62, h * 0.5, 0), Vector3(r1, h * 0.86, 0), Vector3(0, h * 0.9, 0)]), 24))
		b.add(IRON, KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3.ONE * 0.13), Vector3(0, h * 0.95, 0)))
	return _done(root, b, 500.0)


## An old girder, rust and all, 4 m long.
static func girder(index: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5480 + index, {}, "broken")
	var paint: String = ["paint:#8a5236", "paint:#6f6a55"][index % 2]
	for y: float in [0.05, GIRDER_H - 0.05]:
		b.box(paint, Vector3(0.5, 0.08, 4.2), KitMesh.xf(Vector3(0, y, 0)), 0.01)
	b.box(paint, Vector3(0.1, GIRDER_H - 0.1, 4.2), KitMesh.xf(Vector3(0, GIRDER_H * 0.5, 0)), 0.01)
	for z: float in [-1.6, -0.55, 0.55, 1.6]:
		b.box(paint, Vector3(0.46, GIRDER_H - 0.12, 0.06), KitMesh.xf(Vector3(0, GIRDER_H * 0.5, z)), 0.005)
	return _done(root, b, 400.0)


## The lamp's lens: rings of glass in a brass frame. In the sand it leans on a stone.
static func lens(in_sand: bool) -> Node3D:
	var root := Node3D.new()
	var look := Node3D.new()
	root.add_child(look)
	look.transform = KitMesh.xf(Vector3(0, 0.5 if in_sand else 0.45, 0), Vector3(-28 if in_sand else 0, 0, 0))
	var b := KitMesh.Builder.new(5490, {}, "restored")
	for ring: Array in [[0.55, 0.05, "paint:#b98a3a"], [0.42, 0.035, "paint:#9fd4cf"], [0.3, 0.035, "paint:#bfe6df"], [0.18, 0.035, "paint:#9fd4cf"]]:
		var pts := PackedVector3Array()
		for k: int in 29:
			pts.append(Vector3(cos(TAU * k / 28.0), sin(TAU * k / 28.0), 0) * float(ring[0]))
		b.tube(str(ring[2]), pts, float(ring[1]), 8)
	b.cyl("paint:#d8f2ea", 0.12, 0.1, KitMesh.xf(Vector3(0, 0, -0.05), Vector3(90, 0, 0)), 0.04, 16)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + PI * 0.25
		b.rod("paint:#b98a3a", Vector3(cos(a), sin(a), 0) * 0.12, Vector3(cos(a), sin(a), 0) * 0.55, 0.018, 6)
	_done(look, b)
	var glass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.52
	disc.bottom_radius = 0.52
	disc.height = 0.03
	disc.radial_segments = 28
	glass.mesh = disc
	glass.rotation.x = PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.93, 0.9, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.metallic_specular = 0.8
	glass.material_override = mat
	look.add_child(glass)
	if in_sand:
		_ball(root, Vector3(0.1, 0.12, -0.42), Vector3(0.7, 0.55, 0.5), Color(0.5, 0.48, 0.43))
	return root


static func light_beam() -> Node3D:
	var root := Node3D.new()
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 3.0
	light.omni_range = 16.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 120.0
	light.distance_fade_length = 40.0
	root.add_child(light)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://planet/planets/tidewell/beam.gdshader")
	mat.set_shader_parameter("energy", 0.5)
	for side: float in [-1.0, 1.0]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.25
		cone.bottom_radius = 2.6
		cone.height = 34.0
		cone.radial_segments = 20
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		var ray := MeshInstance3D.new()
		ray.mesh = cone
		ray.material_override = mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.transform = Transform3D(Basis(Vector3.BACK, side * PI * 0.5), Vector3(side * 17.6, 0, 0))
		ray.visibility_range_end = 700.0
		root.add_child(ray)
	return root
