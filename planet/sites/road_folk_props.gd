extends RefCounted
## Who stands by the road to Garden Row (road_folk.gd). Every builder returns a Node3D with its
## origin on the ground and its face toward +Z. Parts that move are named children.

const TIN := Color(0.30, 0.52, 0.56)
const TIN_LIGHT := Color(0.86, 0.80, 0.66)
const RED := Color(0.72, 0.21, 0.15)
const DARK := Color(0.13, 0.13, 0.15)
const BRASS := Color(0.80, 0.62, 0.28)
const CRATE_M: float = 0.34  # the gnome's crate, so he is seen over the trash
## They stand among trash of every size: a little larger than life, so they are seen from the road.
const BIG: float = 1.3
const CROW := Color(0.055, 0.06, 0.08)


static func _p(m: Mesh, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Dictionary:
	return ProcMesh.part(m, ProcMesh.xf(pos, rot, scl), col)


static func _node(parent: Node3D, nm: String, parts: Array, at: Vector3 = Vector3.ZERO, rough: float = 0.45, metal: float = 0.0) -> MeshInstance3D:
	var mi := EggProps.mesh(ProcMesh.merge(parts), EggProps.paint(rough, metal), at)
	mi.name = nm
	parent.add_child(mi)
	return mi


## A round bar from a to b, for _node().
static func rod(a: Vector3, b: Vector3, r: float, col: Color) -> Dictionary:
	var way := b - a
	var turn := Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().y > -0.999 else Basis(Vector3.RIGHT, PI)
	return ProcMesh.part(ProcMesh.capsule(r, way.length() + r * 2.0), Transform3D(turn, (a + b) * 0.5), col)


## A hitch-hiking gnome with a cardboard sign and his thumb out.
static func gnome(with_sign: bool) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * BIG
	var body := EggProps.gnome(0)
	body.name = "Gnome"
	body.scale = Vector3.ONE * 1.75
	n.add_child(body)
	var eyes: Array = []
	for s: float in [-1.0, 1.0]:
		eyes.append(_p(ProcMesh.sphere(0.018, 8, 6), Vector3(s * 0.05, 0.565, 0.122), DARK))
	var face := _node(body, "Eyes", eyes, Vector3.ZERO, 0.25)
	face.scale = Vector3.ONE / 1.75
	if not with_sign:
		return n
	var box := crate()
	box.name = "Crate"
	n.add_child(box)
	body.position.y = CRATE_M
	n.add_child(card(HubPlan.hub_name("verdance", site_id())))
	return n


## The cardboard sign beside someone who wants a lift: where to.
static func card(to: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Card"
	n.position = Vector3(0.40, 0, 0.10)
	n.rotation_degrees = Vector3(-4, -8, -4)
	_node(n, "Board", [
		_p(ProcMesh.cyl(0.016, 0.018, 0.86, 8), Vector3(0, 0.43, -0.02), Color(0.46, 0.33, 0.2)),
		_p(ProcMesh.box(Vector3(0.74, 0.36, 0.018)), Vector3(0, 0.88, 0), Color(0.72, 0.55, 0.36)),
		_p(ProcMesh.box(Vector3(0.74, 0.012, 0.022)), Vector3(0, 0.80, 0), Color(0.62, 0.46, 0.29))], Vector3.ZERO, 0.95)
	letters(n, to.to_upper(), Vector3(0, 0.885, 0.013), Vector2(0.66, 0.2), Color(0.14, 0.1, 0.08))
	return n


## An upturned fruit crate.
static func crate() -> Node3D:
	var n := Node3D.new()
	var wood := Color(0.66, 0.47, 0.28)
	var parts: Array = []
	for i: int in 4:
		parts.append(_p(ProcMesh.box(Vector3(0.62, 0.02, 0.115)), Vector3(0, CRATE_M - 0.01, -0.189 + 0.126 * i), wood.lightened(0.06 * (i % 2))))
	for y: int in 3:
		for s: float in [-1.0, 1.0]:
			parts.append(_p(ProcMesh.box(Vector3(0.62, 0.082, 0.018)), Vector3(0, 0.05 + 0.108 * y, s * 0.24), wood.darkened(0.05 * y)))
			parts.append(_p(ProcMesh.box(Vector3(0.018, 0.082, 0.46)), Vector3(s * 0.30, 0.05 + 0.108 * y, 0), wood.darkened(0.12)))
	parts.append(_p(ProcMesh.box(Vector3(0.54, CRATE_M - 0.03, 0.42)), Vector3(0, (CRATE_M - 0.03) * 0.5, 0), Color(0.10, 0.07, 0.05)))
	_node(n, "Wood", parts, Vector3.ZERO, 0.9)
	return n


## The hub Garden Row stands on.
static func site_id() -> int:
	var order: int = int((JourneyGround.cfg().get("second", {}) as Dictionary).get("order", 2))
	for e: Dictionary in HubPlan.entries("verdance"):
		if int(e.get("order", 0)) == order:
			return int(e.get("site", -1))
	return -1


## Painted letters as large as fit into `room` (metres), whatever the language.
static func letters(parent: Node3D, text: String, at: Vector3, room: Vector2, ink: Color, yaw_deg: float = 0.0) -> Label3D:
	var l := EggProps.label(text, 72, ink, at, Vector3(0, yaw_deg, 0))
	l.font = UITheme.face("bold", 1)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var ink_size: Vector2 = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
	l.pixel_size = minf(room.x / maxf(ink_size.x, 1.0), room.y / maxf(ink_size.y, 1.0))
	l.visibility_range_end = 60.0
	parent.add_child(l)
	return l


## The scarecrow of the other curiosities with a head that turns, and a crow on each arm.
static func scarecrow() -> Node3D:
	var n := EggProps.scarecrow()
	n.scale = Vector3.ONE * BIG
	for c: Node in n.get_children():
		if c is StaticBody3D:  # RoadFolk makes the solids, once Lumi stands clear
			n.remove_child(c)
			c.free()
	var up: Node3D = n.get_node("Anim")
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.6, 0)
	for c: Node in up.get_children():
		var part := c as Node3D
		if part.position.y > 0.6:
			up.remove_child(part)
			part.position -= head.position
			head.add_child(part)
	up.add_child(head)
	for i: int in 2:
		var crow_ := crow()
		crow_.name = "Crow%d" % i
		crow_.position = Vector3(-0.56 if i == 0 else 0.60, 0.51, 0)
		up.add_child(crow_)
	return n


static func crow() -> Node3D:
	var n := Node3D.new()
	var eye := Color(0.85, 0.8, 0.62)
	_node(n, "Body", [
		_p(ProcMesh.sphere(0.085, 14, 8), Vector3(0, 0.145, -0.01), CROW, Vector3(28, 0, 0), Vector3(0.86, 0.9, 1.45)),
		_p(ProcMesh.box(Vector3(0.075, 0.016, 0.19)), Vector3(0, 0.085, -0.19), CROW.darkened(0.2), Vector3(-24, 0, 0)),
		_p(ProcMesh.sphere(0.07, 10, 6), Vector3(0.055, 0.145, -0.04), CROW.lightened(0.05), Vector3(24, 6, 0), Vector3(0.45, 0.85, 1.75)),
		_p(ProcMesh.sphere(0.07, 10, 6), Vector3(-0.055, 0.145, -0.04), CROW.lightened(0.05), Vector3(24, -6, 0), Vector3(0.45, 0.85, 1.75)),
		_p(ProcMesh.cyl(0.006, 0.006, 0.08, 5), Vector3(0.03, 0.04, 0.0), DARK),
		_p(ProcMesh.cyl(0.006, 0.006, 0.08, 5), Vector3(-0.03, 0.04, 0.0), DARK)], Vector3.ZERO, 0.32)
	_node(n, "Head", [
		_p(ProcMesh.sphere(0.058, 12, 8), Vector3(0, 0.03, 0.015), CROW, Vector3.ZERO, Vector3(0.92, 0.95, 1.1)),
		_p(ProcMesh.cyl(0.0, 0.021, 0.10, 8), Vector3(0, 0.02, 0.115), Color(0.16, 0.16, 0.17), Vector3(94, 0, 0)),
		_p(ProcMesh.sphere(0.011, 8, 4), Vector3(0.043, 0.045, 0.045), eye),
		_p(ProcMesh.sphere(0.011, 8, 4), Vector3(-0.043, 0.045, 0.045), eye)], Vector3(0, 0.215, 0.07), 0.32)
	return n


## A roadside telephone with a call lamp on top.
static func phone() -> Node3D:
	var n := EggProps.payphone()
	for c: Node in n.get_children():
		if c is StaticBody3D or c is Light3D:
			n.remove_child(c)
			c.free()
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.20, 0.24, 0.06, 14), Mats.metal("dark_steel"), Vector3(0, 0.03, -0.08)))
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.055, 0.065, 0.05, 12), Mats.metal("dark_steel"), Vector3(0, 2.0, 0)))
	var off := EggProps.mesh(ProcMesh.sphere(0.05, 12, 6), TreasureProps.mat(Color(0.35, 0.2, 0.08), 0.3), Vector3(0, 2.05, 0))
	off.name = "LampOff"
	n.add_child(off)
	var on := EggProps.mesh(ProcMesh.sphere(0.052, 12, 6), Mats.lamp(Color(1.0, 0.62, 0.2), 2.2), Vector3(0, 2.05, 0))
	on.name = "LampOn"
	on.visible = false
	n.add_child(on)
	return n


static func trolley() -> Node3D:
	var n := Node3D.new()
	var cart := MeshInstance3D.new()
	cart.name = "Cart"
	cart.rotation.y = -PI * 0.5  # its nose points along +X in the file
	cart.mesh = JunkLooks._litter_full("cart")
	cart.material_override = load("res://assets/junk/cart/cart.tres")
	n.add_child(cart)
	# A child's bicycle pennant: from far off it is this trolley and no other, and it wags.
	var flag := _node(n, "Flag", [
		_p(ProcMesh.cyl(0.009, 0.011, 0.95, 6), Vector3(0, 0.475, 0), Color(0.9, 0.9, 0.86)),
		_p(ProcMesh.box(Vector3(0.012, 0.20, 0.30)), Vector3(0, 0.83, -0.16), Color(0.93, 0.42, 0.10)),
		_p(ProcMesh.box(Vector3(0.014, 0.05, 0.30)), Vector3(0, 0.83, -0.16), Color(0.96, 0.92, 0.80))], Vector3(0.24, 0.92, -0.44), 0.6)
	flag.rotation_degrees.x = -7.0
	return n


## One road sign: a post and a board with one or two lines on each face. style: which of the three.
static func road_sign(front: String, back: String, style: int) -> Node3D:
	var n := Node3D.new()
	var tall: float = [1.75, 1.95, 1.5][style]
	var board: Vector2 = [Vector2(1.7, 0.78), Vector2(1.45, 0.72), Vector2(1.45, 0.72)][style]
	var face: Color = [Color(0.10, 0.36, 0.30), Color(0.84, 0.66, 0.24), Color(0.90, 0.89, 0.84)][style]
	var ink: Color = [Color(0.95, 0.93, 0.84), Color(0.12, 0.10, 0.08), Color(0.12, 0.22, 0.34)][style]
	var post := EggProps.mesh(ProcMesh.cyl(0.035, 0.04, tall + 0.3, 10), Mats.metal("steel" if style == 2 else "dark_steel"), Vector3(0, (tall + 0.3) * 0.5, -0.045))
	n.add_child(post)
	var plate := EggProps.mesh(ProcMesh.rounded_box(Vector3(board.x, board.y, 0.04), 0.018, 2),
		TreasureProps.mat(face, 0.35) if style == 2 else Mats.worn_paint(face, 0.86, 0.6, 41.0 + style, 0.45), Vector3(0, tall, 0.0))
	n.add_child(plate)
	for y: float in [-1.0, 1.0]:  # a painted rim
		n.add_child(EggProps.mesh(ProcMesh.box(Vector3(board.x - 0.12, 0.022, 0.046)), TreasureProps.mat(ink, 0.5), Vector3(0, tall + y * (board.y * 0.5 - 0.07), 0)))
	for k: int in 2:
		var lines := (front if k == 0 else back).split("\n")
		var two: bool = lines.size() > 1
		for i: int in mini(lines.size(), 2):
			letters(n, lines[i], Vector3(0, tall + (0.13 - 0.27 * i if two else -0.01), 0.026 if k == 0 else -0.026),
				Vector2(board.x - 0.26, 0.26), ink, 0.0 if k == 0 else 180.0)
	if style == 2:  # new: the wrapping is still round the post
		n.add_child(EggProps.mesh(ProcMesh.cyl(0.075, 0.085, 0.28, 10), TreasureProps.mat(Color(0.80, 0.70, 0.52), 0.95), Vector3(0, 0.62, -0.045)))
		n.add_child(EggProps.mesh(ProcMesh.cyl(0.088, 0.088, 0.03, 10), TreasureProps.mat(RED, 0.6), Vector3(0, 0.62, -0.045)))
	return n


## A wind-up tin robot, knee high to a person, off somewhere with its suitcase.
static func robot() -> Node3D:
	var n := Node3D.new()
	var body := _node(n, "Body", [
		_p(ProcMesh.rounded_box(Vector3(0.40, 0.42, 0.28), 0.05, 3), Vector3(0, 0.44, 0), TIN),
		_p(ProcMesh.rounded_box(Vector3(0.28, 0.20, 0.03), 0.012, 2), Vector3(0, 0.46, 0.14), TIN_LIGHT),
		_p(ProcMesh.cyl(0.032, 0.032, 0.02, 12), Vector3(-0.07, 0.48, 0.16), RED, Vector3(90, 0, 0)),
		_p(ProcMesh.cyl(0.032, 0.032, 0.02, 12), Vector3(0.03, 0.48, 0.16), BRASS, Vector3(90, 0, 0)),
		_p(ProcMesh.box(Vector3(0.18, 0.014, 0.012)), Vector3(-0.02, 0.41, 0.158), DARK),
		_p(ProcMesh.box(Vector3(0.41, 0.035, 0.29)), Vector3(0, 0.27, 0), RED),
		_p(ProcMesh.cyl(0.06, 0.075, 0.05, 12), Vector3(0, 0.675, 0), DARK),
		_p(ProcMesh.capsule(0.042, 0.27), Vector3(0.245, 0.45, 0.0), TIN.darkened(0.1), Vector3(0, 0, 9)),
		_p(ProcMesh.sphere(0.052, 10, 6), Vector3(0.265, 0.31, 0.0), BRASS)], Vector3.ZERO, 0.32, 0.35)
	_node(body, "Head", [
		_p(ProcMesh.rounded_box(Vector3(0.31, 0.25, 0.25), 0.055, 3), Vector3(0, 0.13, 0), TIN_LIGHT),
		_p(ProcMesh.cyl(0.055, 0.055, 0.03, 14), Vector3(-0.075, 0.15, 0.13), DARK, Vector3(90, 0, 0)),
		_p(ProcMesh.cyl(0.055, 0.055, 0.03, 14), Vector3(0.075, 0.15, 0.13), DARK, Vector3(90, 0, 0)),
		_p(ProcMesh.sphere(0.03, 10, 6), Vector3(-0.075, 0.15, 0.142), Color(1.0, 0.86, 0.5)),
		_p(ProcMesh.sphere(0.03, 10, 6), Vector3(0.075, 0.15, 0.142), Color(1.0, 0.86, 0.5)),
		_p(ProcMesh.box(Vector3(0.12, 0.016, 0.012)), Vector3(0, 0.055, 0.128), DARK),
		_p(ProcMesh.cyl(0.16, 0.16, 0.018, 18), Vector3(0, 0.262, 0), Color(0.26, 0.17, 0.12)),
		_p(ProcMesh.cyl(0.098, 0.105, 0.11, 16), Vector3(0, 0.32, 0), Color(0.30, 0.20, 0.14)),
		_p(ProcMesh.cyl(0.108, 0.109, 0.028, 16), Vector3(0, 0.285, 0), RED)], Vector3(0, 0.69, 0), 0.4, 0.15)
	# The key in its back turns while it walks.
	_node(body, "Key", [
		_p(ProcMesh.cyl(0.016, 0.016, 0.12, 8), Vector3(0, 0, -0.05), BRASS, Vector3(90, 0, 0)),
		_p(ProcMesh.torus(0.034, 0.062, 14, 6), Vector3(0.062, 0, -0.12), BRASS, Vector3(90, 0, 0)),
		_p(ProcMesh.torus(0.034, 0.062, 14, 6), Vector3(-0.062, 0, -0.12), BRASS, Vector3(90, 0, 0))], Vector3(0, 0.48, -0.14), 0.3, 0.6)
	var arm := _node(body, "Case", [
		_p(ProcMesh.capsule(0.042, 0.27), Vector3(0, -0.12, 0), TIN.darkened(0.1), Vector3(0, 0, -6)),
		_p(ProcMesh.sphere(0.052, 10, 6), Vector3(-0.014, -0.26, 0), BRASS),
		_p(ProcMesh.torus(0.032, 0.048, 12, 5), Vector3(-0.014, -0.295, 0), DARK, Vector3(90, 0, 90)),
		_p(ProcMesh.rounded_box(Vector3(0.10, 0.20, 0.31), 0.02, 2), Vector3(-0.014, -0.42, 0), Color(0.52, 0.30, 0.16)),
		_p(ProcMesh.box(Vector3(0.108, 0.206, 0.022)), Vector3(-0.014, -0.42, 0.085), Color(0.30, 0.17, 0.09)),
		_p(ProcMesh.box(Vector3(0.108, 0.206, 0.022)), Vector3(-0.014, -0.42, -0.085), Color(0.30, 0.17, 0.09)),
		_p(ProcMesh.box(Vector3(0.004, 0.06, 0.08)), Vector3(-0.066, -0.41, 0.0), Color(0.9, 0.82, 0.55))], Vector3(-0.25, 0.58, 0), 0.5)
	arm.scale = Vector3.ONE * 0.92
	for s: float in [-1.0, 1.0]:
		_node(n, "Leg%d" % (0 if s < 0.0 else 1), [
			_p(ProcMesh.cyl(0.045, 0.05, 0.18, 10), Vector3(0, -0.09, 0), DARK),
			_p(ProcMesh.rounded_box(Vector3(0.13, 0.075, 0.21), 0.025, 2), Vector3(0, -0.20, 0.035), RED)], Vector3(s * 0.10, 0.24, 0), 0.4, 0.2)
	n.scale = Vector3.ONE * 1.2
	return n
