extends RefCounted
## The notice, pennant and the first four favours. +Z faces the player.
## Only moving pieces and glass leave the kit mesh. The kit supplies wear and AutoLod.

const Egg := preload("res://story/egg_props.gd")
const Chess := preload("res://planet/planets/tidewell/fun_chess_props.gd")
const PINE := "wood:#937052"
const OAK := "wood:#674932"
const CREAM := "paint:#e9d7ab"
const NAVY := "paint:#254358"
const BRASS := "paint:#b79048"
const ROPE := "paint:#ad946f"
const SEA := "paint:#468b95"
const ORANGE := "paint:#db702b"
const PAINTS: Array[String] = ["paint:#b74035", "paint:#3564a2", "paint:#eaba46", "paint:#fcf5df"]
const SHAPES: Array[String] = ["whale", "boat", "tern"]
const BOTTLES: int = 5
const FOOT_H: float = 0.52
## Internal id, height to the next item, pull toward the hanging weight.
const ITEMS: Array = [
	["washer", 1.02, 0.82], ["fridge", 1.48, 0.73], ["drum", 0.92, 0.62],
	["tyre", 0.34, 0.41], ["tv", 0.58, 0.48], ["cone", 0.69, 0.21]
]


static func mesh(b: KitMesh.Builder, far_m: float = 105.0) -> MeshInstance3D:
	var n: MeshInstance3D = KitMesh.instance(b)
	n.visibility_range_end = far_m
	return n


static func attach(root: Node3D, n: Node3D, key: String, at: Vector3) -> void:
	n.name = key
	root.add_child(n)
	n.position = at


static func solid(root: Node3D, size: Vector3, centre: Vector3) -> void:
	Egg.collider(root, size, centre)


## A turned profile, radius and height in pairs, from the bottom up.
static func turned(b: KitMesh.Builder, key: String, shape: Array, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var pts := PackedVector3Array()
	for i: int in range(0, shape.size(), 2):
		pts.append(Vector3(shape[i], shape[i + 1], 1.0))
	b.add(key, KitMesh.lathe(pts, 20), xf)


static func disc(b: KitMesh.Builder, key: String, centre: Vector3, r: float, depth: float = 0.025) -> void:
	b.cyl(key, r, depth, KitMesh.xf(centre, Vector3(90, 0, 0)), 0.004, 16)


static func note_board(kind: String) -> Node3D:
	var b := KitMesh.Builder.new(7411)
	for side: float in [-1.0, 1.0]:
		b.box_on(OAK, Vector3(0.105, 2.05, 0.12), Vector3(side * 0.5, -0.24, 0))
		b.box_on("steel", Vector3(0.12, 0.17, 0.13), Vector3(side * 0.5, 0.12, 0))
	for j: int in 5:
		b.box_on(PINE if j % 2 else OAK, Vector3(1.36, 0.192, 0.06), Vector3(0, 0.69 + j * 0.2, 0.08))
	b.box_on(NAVY, Vector3(1.54, 0.08, 0.42), Vector3(0, 1.71, 0.04), Vector3(9, 0, 0))
	b.box_on(CREAM, Vector3(0.59, 0.76, 0.018), Vector3(0, 0.71, 0.124), Vector3(0, 0, -2))
	disc(b, ORANGE, Vector3(0, 1.42, 0.14), 0.038)
	if kind == "thanks":
		b.box_on(NAVY, Vector3(0.24, 0.21, 0.01), Vector3(0, 1.13, 0.14))
		b.box_on(NAVY, Vector3(0.17, 0.17, 0.01), Vector3(0, 0.93, 0.14))
		for s: float in [-1.0, 1.0]:
			disc(b, CREAM, Vector3(s * 0.05, 1.23, 0.15), 0.026, 0.01)
			b.rod(NAVY, Vector3(s * 0.1, 1.08, 0.14), Vector3(s * 0.24, 0.85, 0.14), 0.013)
			disc(b, NAVY, Vector3(s * 0.06, 0.89, 0.14), 0.036)
	else:
		for k: int in 5:
			b.box_on(NAVY, Vector3(0.42 if k < 4 else 0.24, 0.018, 0.008), Vector3(-0.035, 1.28 - k * 0.09, 0.14))
	var n: Node3D = mesh(b)
	solid(n, Vector3(1.3, 1.66, 0.19), Vector3(0, 0.83, 0))
	return n


static func pennant() -> Node3D:
	var b := KitMesh.Builder.new(7412)
	b.cyl(OAK, 0.062, 4.95, KitMesh.xf(Vector3(0, -0.28, 0)))
	b.cyl(BRASS, 0.085, 0.12, KitMesh.xf(Vector3(0, 4.62, 0)))
	for k: int in 12:
		var h: float = 0.76 - k * 0.054
		b.box(ORANGE if k != 2 else CREAM, Vector3(0.13, h, 0.025),
			KitMesh.xf(Vector3(0.105 + k * 0.12, 4.2 - k * 0.012, sin(k * 0.58) * 0.08), Vector3(0, -21 * cos(k * 0.58), 0)), 0.005)
	for y: float in [3.8, 4.55]:
		b.cyl(ROPE, 0.08, 0.065, KitMesh.xf(Vector3(0, y, 0)))
	return mesh(b, 210.0)


static func bottle_rail() -> Node3D:
	var b := KitMesh.Builder.new(7413)
	for s: float in [-1.0, 1.0]:
		b.box_on(OAK, Vector3(0.18, 2.13, 0.18), Vector3(s * 1.68, -0.26, 0))
		b.box_on(PINE, Vector3(0.22, 0.15, 0.91), Vector3(s * 1.68, 0.04, 0))
		b.rod("steel", Vector3(s * 1.68, 1.32, 0), Vector3(s * 1.24, 1.8, 0), 0.045)
	b.box_on(PINE, Vector3(3.8, 0.15, 0.2), Vector3(0, 1.78, 0))
	b.box_on(OAK, Vector3(0.09, 0.76, 0.1), Vector3(0, 1.9, -0.09))
	b.rod("steel", Vector3(-0.41, 2.59, 0), Vector3(0.41, 2.59, 0), 0.038)
	var paddle := KitMesh.Builder.new(7414)
	for j: int in 5:
		var xf := Transform3D(Basis(Vector3.RIGHT, j * TAU / 5.0), Vector3.ZERO)
		paddle.box(SEA if j else CREAM, Vector3(0.6, 0.38, 0.052), xf * KitMesh.xf(Vector3(0, 0.32, 0)))
		paddle.rod(BRASS, Vector3.ZERO, xf * Vector3(0, 0.26, 0), 0.048)
	var root: Node3D = mesh(b)
	attach(root, mesh(paddle), "Paddle", Vector3(0, 2.59, 0))
	return root


static func bottle_at(k: int) -> Vector3:
	return Vector3((k - 2) * 0.58, 1.8, 0)


static func bottle(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7415 + k)
	b.rod(ROPE, Vector3.ZERO, Vector3(0, -0.35, 0), 0.022)
	b.cyl(BRASS, 0.094, 0.065, KitMesh.xf(Vector3(0, -0.35, 0)))
	for j: int in 5:
		b.box(CREAM, Vector3(0.085, 0.016, 0.018), KitMesh.xf(Vector3(0.065, -1.03 + j * 0.11, 0.183)))
	var root: Node3D = mesh(b)
	var glass := KitMesh.Builder.new(7421)
	turned(glass, "glass", [0, -1.18, 0.17, -1.18, 0.2, -1.12, 0.2, -0.58, 0.18, -0.5, 0.08, -0.41, 0.076, -0.28, 0.09, -0.27, 0.09, -0.23, 0.06, -0.23])
	var shell: MeshInstance3D = mesh(glass)
	shell.material_override = Chess._bottle_glass()
	root.add_child(shell)
	var water := KitMesh.Builder.new(7422)
	water.cyl("paint:#8ddada", 0.18, 1.0)
	attach(root, mesh(water), "Water", Vector3(0, -1.14, 0))
	return root


static func set_water(b: Node3D, amount: float) -> void:
	var water: Node3D = b.get_node("Water") as Node3D
	water.visible = amount > 0.001
	water.scale.y = maxf(0.001, 0.55 * amount)


static func horn() -> Node3D:
	var b := KitMesh.Builder.new(7423)
	b.box_on(OAK, Vector3(0.24, 1.62, 0.24), Vector3(0, -0.27, 0))
	b.box_on(NAVY, Vector3(0.46, 0.39, 0.43), Vector3(0, 0.88, 0))
	var xf := KitMesh.xf(Vector3(0, 1.32, -0.17), Vector3(67, 0, 0))
	turned(b, BRASS, [0.086, 0, 0.119, 0.31, 0.23, 0.49, 0.42, 0.57, 0.43, 0.62, 0.38, 0.62, 0.18, 0.51, 0.076, 0.3], xf)
	b.cyl("dark_steel", 0.092, 0.025, xf * KitMesh.xf(Vector3(0, 0.31, 0)))
	b.rod("steel", Vector3(0.16, 1.04, 0), Vector3(0.38, 1.04, 0), 0.055)
	b.rod(BRASS, Vector3(0.38, 1.04, 0), Vector3(0.38, 0.87, 0.15), 0.036)
	b.rod(OAK, Vector3(0.38, 0.87, 0.15), Vector3(0.55, 0.87, 0.15), 0.055)
	return mesh(b)


## A discarded round tank with a rolled lip. Its floor stays inside the metal.
static func crab_pool(filled: bool) -> Node3D:
	var b := KitMesh.Builder.new(7424)
	turned(b, NAVY, [1.52, -0.26, 1.61, 0.13, 1.65, 0.18, 1.65, 0.23, 1.58, 0.23, 1.54, 0.13, 1.47, -0.05])
	if filled:
		b.cyl(SEA, 1.55, 0.06, KitMesh.xf(Vector3(0, 0.07, 0)), 0.01, 24)
	for j: int in 8:
		var xf := Transform3D(Basis(Vector3.UP, j * TAU / 8.0), Vector3.ZERO)
		b.box(CREAM, Vector3(0.16, 0.06, 0.15), xf * KitMesh.xf(Vector3(0, 0.21, 1.61)))
		b.cyl("steel", 0.028, 0.04, xf * KitMesh.xf(Vector3(0, 0.23, 1.61)))
	return mesh(b)


static func crab_dress() -> Node3D:
	var b := KitMesh.Builder.new(7425)
	for s: float in [-1.0, 1.0]:
		var claw := Vector3(s * 0.42, 0.17, -0.1)
		b.rod(ORANGE, Vector3.ZERO, Vector3(s * 0.32, -0.02, 0.04), 0.05)
		b.rod(PAINTS[0], Vector3(s * 0.32, -0.02, 0.04), claw, 0.071)
		b.rod(PAINTS[0], claw, claw + Vector3(s * 0.065, 0.17, -0.04), 0.054)
		b.rod(PAINTS[0], claw, claw + Vector3(-s * 0.09, 0.12, -0.04), 0.047)
		for j: int in 3:
			b.rod(ORANGE, Vector3(0, 0, 0.06), Vector3(s * 0.36, -0.12, 0.026 + j * 0.092), 0.027)
	return mesh(b)


static func cairn_foot() -> Node3D:
	var b := KitMesh.Builder.new(7426)
	b.cyl(OAK, 0.76, 0.8, KitMesh.xf(Vector3(0, -0.36, 0)), 0.03, 12)
	b.cyl("steel", 0.92, 0.075, KitMesh.xf(Vector3(0, FOOT_H - 0.075, 0)))
	b.cyl(CREAM, 0.79, 0.06, KitMesh.xf(Vector3(0, 0.18, 0)))
	for k: int in 8:
		var a: float = k * TAU / 8
		b.cyl(BRASS, 0.045, 0.028, KitMesh.xf(Vector3(cos(a) * 0.8, FOOT_H, sin(a) * 0.8)))
	return mesh(b)


static func item(k: int) -> Node3D:
	var b := KitMesh.Builder.new(7430 + k)
	var h: float = ITEMS[k][1]
	var front: float = 0.4
	match ITEMS[k][0]:
		"washer":
			b.box_on(CREAM, Vector3(0.95, h, 0.8), Vector3.ZERO, Vector3.ZERO, 0.055)
			disc(b, NAVY, Vector3(0, 0.45, 0.395), 0.338, 0.05)
			disc(b, SEA, Vector3(0, 0.45, 0.448), 0.266)
			disc(b, "steel", Vector3(0.27, 0.89, 0.4), 0.065)
			b.box_on("dark_steel", Vector3(0.32, 0.081, 0.034), Vector3(-0.23, 0.85, 0.409))
		"fridge":
			b.box_on(SEA, Vector3(0.84, h, 0.72), Vector3.ZERO, Vector3.ZERO, 0.055)
			for y: float in [0.04, 1.05]:
				b.box_on(CREAM, Vector3(0.81, 0.99 if y < 1.0 else 0.4, 0.08), Vector3(0, y, 0.37))
				b.box_on("steel", Vector3(0.05, 0.26, 0.06), Vector3(-0.29, y + 0.09, 0.44))
			b.box_on(PAINTS[0], Vector3(0.13, 0.1, 0.02), Vector3(0.18, 1.26, 0.42), Vector3(0, 0, -14))
		"drum":
			b.cyl(PAINTS[0], 0.4, h)
			for y: float in [0.02, 0.29, 0.6, 0.84]:
				b.cyl("steel", 0.422, 0.048, KitMesh.xf(Vector3(0, y, 0)))
			b.cyl(CREAM, 0.41, 0.1, KitMesh.xf(Vector3(0, 0.39, 0)))
		"tyre":
			front = 0.54
			turned(b, "rubber", [0.25, 0.04, 0.42, 0, 0.52, 0.05, 0.54, 0.1, 0.54, 0.24, 0.51, 0.3, 0.41, h, 0.25, 0.31, 0.25, 0.04])
			b.cyl("steel", 0.28, 0.22, KitMesh.xf(Vector3(0, 0.06, 0)))
			for j: int in 18:
				var xf := Transform3D(Basis(Vector3.UP, TAU * j / 18), Vector3.ZERO)
				b.box("rubber", Vector3(0.096, 0.17, 0.055), xf * KitMesh.xf(Vector3(0, 0.17, 0.542), Vector3(0, 0, 19)))
		"tv":
			front = 0.27
			b.box_on(PINE, Vector3(0.76, h, 0.53), Vector3.ZERO, Vector3.ZERO, 0.045)
			b.box_on(NAVY, Vector3(0.53, 0.43, 0.07), Vector3(-0.063, 0.07, 0.26), Vector3.ZERO, 0.033)
			for y: float in [0.28, 0.41]:
				disc(b, "steel", Vector3(0.283, y, 0.27), 0.052)
		"cone":
			front = 0.22
			b.box_on("rubber", Vector3(0.56, 0.065, 0.56), Vector3.ZERO)
			turned(b, ORANGE, [0.23, 0.06, 0.065, h, 0.035, h, 0.05, 0.56])
			turned(b, CREAM, [0.163, 0.337, 0.139, 0.427])
	# A little sinker on the heavy side shows which way it pulls.
	var top := Vector3(0, h * 0.73, front + 0.02)
	b.rod(ROPE, top, top + Vector3(0, -0.12, 0.13), 0.021)
	b.cyl(BRASS, 0.092, 0.13, KitMesh.xf(top + Vector3(0, -0.23, 0.13)))
	return mesh(b, 170.0)


static func sign_xf(up: bool) -> Transform3D:
	if up:
		return KitMesh.xf(Vector3(0, 2.18, 0.19))
	return KitMesh.xf(Vector3(0, 0.79, 0.82), Vector3(-47, 0, 0))


static func field_xf(k: int, up: bool) -> Transform3D:
	return sign_xf(up) * KitMesh.xf(Vector3((k - 1) * 1.12, -0.13, 0.067))


static func sign_board(up: bool, title: String) -> Node3D:
	var b := KitMesh.Builder.new(7440)
	for s: float in [-1.0, 1.0]:
		b.box_on(OAK, Vector3(0.2, 3.13, 0.22), Vector3(s * 1.5, -0.25, 0))
		b.box_on("steel", Vector3(0.23, 0.1, 0.25), Vector3(s * 1.5, 2.84, 0))
		if not up:
			b.rod(PINE, Vector3(s * 1.5, 0.03, 0.82), Vector3(s * 1.5, 0.72, 0.82), 0.07)
	var root: Node3D = mesh(b, 175.0)
	var face := KitMesh.Builder.new(7441)
	face.box(PINE, Vector3(3.54, 1.18, 0.09))
	face.box(NAVY, Vector3(3.42, 0.325, 0.018), KitMesh.xf(Vector3(0, 0.36, 0.05)))
	for j: int in 3:
		face.box(NAVY, Vector3(1.05, 0.67, 0.018), KitMesh.xf(Vector3((j - 1) * 1.12, -0.13, 0.05)))
	var plank: Node3D = mesh(face, 175.0)
	attach(root, plank, "Plank", Vector3.ZERO)
	plank.transform = sign_xf(up)
	plank.add_child(Egg.label(title, mini(55, int(740.0 / maxi(1, title.length()))), Color("#e9d7ab"), Vector3(0, 0.36, 0.068)))
	return root


## The same cuts in the tin, the fresh stamp and the finished sign.
static func print_of(k: int, colour: int) -> Node3D:
	var b := KitMesh.Builder.new(7442 + k)
	var ink: String = PAINTS[colour] if colour >= 0 else CREAM
	match SHAPES[k]:
		"whale":
			b.box(ink, Vector3(0.55, 0.26, 0.062), KitMesh.xf(Vector3(-0.08, -0.05, 0.025)), 0.03, 2)
			disc(b, ink, Vector3(-0.29, -0.05, 0.002), 0.13, 0.052)
			disc(b, NAVY, Vector3(-0.275, -0.04, 0.061), 0.025, 0.01)
			b.rod(ink, Vector3(0.11, -0.094, 0.03), Vector3(0.32, 0.058, 0.03), 0.07)
			for s: float in [-1.0, 1.0]:
				b.rod(ink, Vector3(0.32, 0.05, 0.03), Vector3(0.32 + s * 0.1, 0.15, 0.03), 0.043)
				b.rod(ink, Vector3(-0.19, 0.08, 0.03), Vector3(-0.19 + s * 0.07, 0.22, 0.03), 0.021)
		"boat":
			b.box(ink, Vector3(0.7, 0.105, 0.048), KitMesh.xf(Vector3(0, -0.17, 0.02)))
			b.box(ink, Vector3(0.81, 0.055, 0.048), KitMesh.xf(Vector3(0, -0.107, 0.02)))
			b.rod(ink, Vector3(-0.03, -0.1, 0.02), Vector3(-0.03, 0.253, 0.02), 0.018)
			for j: int in 7:
				var h: float = 0.279 - j * 0.038
				b.box(ink, Vector3(0.041, h, 0.03), KitMesh.xf(Vector3(0.042 + j * 0.039, -0.053 + h / 2, 0.02)))
		"tern":
			disc(b, ink, Vector3(0, -0.044, 0.01), 0.081)
			for s: float in [-1.0, 1.0]:
				b.rod(ink, Vector3(0, -0.04, 0.02), Vector3(s * 0.2, 0.14, 0.02), 0.057)
				b.rod(ink, Vector3(s * 0.2, 0.14, 0.02), Vector3(s * 0.439, 0.02, 0.02), 0.032)
				b.rod(ink, Vector3(0, -0.04, 0.02), Vector3(s * 0.103, -0.18, 0.02), 0.028)
	return mesh(b)


static func stencil(k: int, paint: int) -> Node3D:
	var b := KitMesh.Builder.new(7446)
	b.box("dark_steel", Vector3(1.02, 0.63, 0.04))
	b.box(OAK, Vector3(0.16, 0.2, 0.07), KitMesh.xf(Vector3(0, -0.38, 0)))
	var root: Node3D = mesh(b)
	attach(root, print_of(k, paint), "Stamp", Vector3(0, 0, 0.03))
	return root


static func stencil_rack(present: Array) -> Node3D:
	var b := KitMesh.Builder.new(7447)
	for s: float in [-1.0, 1.0]:
		b.box_on(OAK, Vector3(0.11, 1.7, 0.12), Vector3(s * 1.44, -0.25, 0))
	b.box_on(PINE, Vector3(3.63, 0.19, 0.1), Vector3(0, 1.23, 0))
	var root: Node3D = mesh(b)
	for k: int in present.size():
		if present[k]:
			attach(root, stencil(k, -1), "Stencil%d" % k, Vector3((k - 1) * 1.2, 1.17, 0.09))
	return root


static func pot_at(k: int) -> Vector3:
	return Vector3((k - 1.5) * 0.79, 0.67, 0)


static func pots() -> Node3D:
	var b := KitMesh.Builder.new(7448)
	for s: float in [-1.0, 1.0]:
		b.box_on(OAK, Vector3(0.2, 0.87, 0.6), Vector3(s * 1.31, -0.25, 0))
	b.box_on(PINE, Vector3(3.16, 0.09, 0.66), Vector3(0, 0.58, 0))
	for k: int in PAINTS.size():
		var p: Vector3 = pot_at(k)
		b.cyl("steel", 0.238, 0.43, KitMesh.xf(p))
		b.cyl(PAINTS[k], 0.243, 0.23, KitMesh.xf(p + Vector3(0, 0.11, 0)))
		b.cyl(PAINTS[k], 0.216, 0.02, KitMesh.xf(p + Vector3(0, 0.42, 0)))
		for mark: int in k + 1:
			disc(b, NAVY if k > 1 else CREAM, p + Vector3((mark - k * 0.5) * 0.061, 0.22, 0.238), 0.018)
	return mesh(b)
