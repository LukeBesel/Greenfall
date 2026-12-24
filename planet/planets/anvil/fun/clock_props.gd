extends RefCounted
## What "clocking in" (fun/clock.gd) stands in the yards: the big punch clock at the works gate, the small one
## at every other base, and the old works' own things that wake up in the first ten minutes: tannoy, lockers,
## canteen board, hall lamps. y = 0 is the ground, +Z is the front. Things that move are nodes of their own.

const Emblems := preload("res://planet/planets/anvil/fun/clock_emblems.gd")
const JobProps := preload("res://planet/planets/anvil/foundry_job_props.gd")
const IRON := "paint:#4a4744"
const DARK := "paint:#33312f"
const RED := "paint:#a3391f"
const GREEN := "paint:#3f5a48"
const CREAM := "paint:#efe6cf"
const CARD := "paint:#dcc692"
const BRASS := "paint:#c4923a"
const COPPER := "paint:#8a5236"
const STEEL := "paint:#8d8f8d"
const FACE_OFF := Color(0.5, 0.48, 0.41)
const FACE_ON := Color(1.0, 0.87, 0.6)
const LAMP := Color(1.0, 0.8, 0.5)
const SEE_M: float = 150.0


## fine: small things. The kit's worn edges are centimetres wide and would eat them whole.
static func _builder(seed_: int, fine: bool = false) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, "restored" if fine else "repaired")


static func _node(b: KitMesh.Builder, root: Node3D, nm: String) -> MeshInstance3D:
	var mesh: MeshInstance3D = AnvilHubs.node(b, root, nm, true)
	mesh.visibility_range_end = SEE_M
	for i: int in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
		if m and m.shader == KitMat.TRIM_SHADER:
			mesh.set_surface_override_material(i, JobProps._glow())
	return mesh


static func _words(root: Node3D, text: String, at: Transform3D, px: int, wide_m: float, color: Color = Color(0.95, 0.88, 0.72)) -> Label3D:
	var out := Label3D.new()
	out.text = text
	out.font = UITheme.face("bold", 2)
	out.font_size = px
	out.outline_size = 0
	out.pixel_size = 0.0025
	out.modulate = color
	out.shaded = true
	out.double_sided = false
	out.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	out.transform = at
	out.visibility_range_end = 45.0
	var w: float = out.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * out.pixel_size
	if w > wide_m:  # a longer language still fits its plate
		out.pixel_size *= wide_m / w
	root.add_child(out)
	return out


## A lamp that costs nothing until it is lit.
static func _lamp(root: Node3D, at: Vector3, range_m: float) -> OmniLight3D:
	var light: OmniLight3D = JobProps._light(at, LAMP)
	light.name = "Lamp"
	light.omni_range = range_m
	light.light_energy = 0.0
	light.visible = false
	root.add_child(light)
	return light


## A clock face in its bezel, with its two hands ("Hour", "Minute" under a "Dial" node) and the glass
## behind them ("Glass"), lit by light_face().
static func _dial(root: Node3D, at: Transform3D, r: float) -> Node3D:
	var dial := Node3D.new()
	dial.name = "Dial"
	dial.transform = at
	root.add_child(dial, true)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.02
	disc.radial_segments = 36
	disc.rings = 1
	glass.mesh = disc
	glass.rotation.x = PI * 0.5
	glass.visibility_range_end = SEE_M
	var m := StandardMaterial3D.new()
	m.albedo_color = FACE_OFF
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = Color.BLACK
	glass.material_override = m
	dial.add_child(glass)
	var b: KitMesh.Builder = _builder(41, true)
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var long: float = 0.2 if k % 3 == 0 else 0.11
		b.box(DARK, Vector3(r * (0.09 if k % 3 == 0 else 0.05), r * long, 0.012), Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a), cos(a), 0) * r * (0.92 - long * 0.5) + Vector3(0, 0, 0.014)), 0.002)
	_node(b, dial, "Marks")
	for hand: Array in [["Hour", 0.5, 0.11, 0.022], ["Minute", 0.8, 0.07, 0.032]]:
		var h: KitMesh.Builder = _builder(42, true)
		h.box(DARK, Vector3(r * float(hand[2]), r * float(hand[1]), 0.01), KitMesh.xf(Vector3(0, r * float(hand[1]) * 0.42, 0)), 0.002)
		h.cyl(BRASS if hand[0] == "Minute" else DARK, r * 0.09, 0.014, KitMesh.xf(Vector3(0, 0, -0.005), Vector3(90, 0, 0)), 0.002, 12)
		var node: MeshInstance3D = _node(h, dial, str(hand[0]))
		node.position.z = float(hand[3])
	return dial


## How far a face is lit, 0..1.
static func light_face(dial: Node3D, k: float) -> void:
	var m: StandardMaterial3D = (dial.get_node("Glass") as MeshInstance3D).material_override as StandardMaterial3D
	m.albedo_color = FACE_OFF.lerp(Color(0.72, 0.64, 0.46), k)
	m.emission = FACE_ON * (0.4 * k)


static func set_hands(dial: Node3D, hours: float) -> void:
	(dial.get_node("Hour") as Node3D).rotation.z = -TAU * fposmod(hours, 12.0) / 12.0
	(dial.get_node("Minute") as Node3D).rotation.z = -TAU * fposmod(hours, 1.0)


# --- The gate clock -------------------------------------------------------------------------------

const CARD_REST := Vector3(-0.62, 0.86, 0.36)
const CARD_OUT := Vector3(-0.62, 1.0, 0.44)
const CARD_DOWN := Vector3(0.52, 0.752, 0.6)
const HEAD_UP := Vector3(0.52, 1.06, 0.58)
const HEAD_DOWN := Vector3(0.52, 0.8, 0.58)
const TUBE_MOUTH := Vector3(-1.42, 1.2, 0.36)
const WHISTLE := Vector3(0.86, 2.62, 0.0)

## Nodes: Dial (two, front and back), Head (the stamp), Card, Slip, Lever, Lamp.
static func gate(title: String, office: String) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4001)
	b.box("concrete", Vector3(2.7, 0.16, 1.0), KitMesh.xf(Vector3(0, 0.08, 0)), 0.03)
	b.box("brick", Vector3(2.4, 1.2, 0.56), KitMesh.xf(Vector3(0, 0.76, 0)), 0.02)
	for x: float in [-1.12, 1.12]:
		b.box("brick", Vector3(0.34, 1.34, 0.68), KitMesh.xf(Vector3(x, 0.83, 0)), 0.02)
		b.box("concrete", Vector3(0.44, 0.1, 0.78), KitMesh.xf(Vector3(x, 1.55, 0)), 0.03)
		b.cyl(IRON, 0.1, 0.1, KitMesh.xf(Vector3(x, 1.6, 0)), 0.02, 12)
	b.box("concrete", Vector3(1.9, 0.08, 0.66), KitMesh.xf(Vector3(0, 1.4, 0)), 0.02)
	# The name plate, then the drum with its two faces.
	b.box(RED, Vector3(1.86, 0.3, 0.3), KitMesh.xf(Vector3(0, 1.59, 0)), 0.03)
	for z: float in [-0.152, 0.152]:
		b.box(BRASS, Vector3(1.78, 0.02, 0.01), KitMesh.xf(Vector3(0, 1.71, z)), 0.002)
		b.box(BRASS, Vector3(1.78, 0.02, 0.01), KitMesh.xf(Vector3(0, 1.47, z)), 0.002)
	b.box(IRON, Vector3(0.9, 0.22, 0.36), KitMesh.xf(Vector3(0, 1.82, 0)), 0.04)
	b.cyl(GREEN, 0.68, 0.44, KitMesh.xf(Vector3(0, 2.4, -0.22), Vector3(90, 0, 0)), 0.05, 36)
	for z: float in [-0.215, 0.215]:
		var rim := PackedVector3Array()
		for k: int in 37:
			rim.append(Vector3(cos(TAU * k / 36.0) * 0.62, 2.4 + sin(TAU * k / 36.0) * 0.62, z))
		b.tube(BRASS, rim, 0.04, 7)
	for x: float in [-1.0, 1.0]:  # scrolls that hold the drum
		b.tube(IRON, PackedVector3Array([Vector3(x * 0.9, 1.74, 0), Vector3(x * 0.92, 1.95, 0), Vector3(x * 0.76, 2.08, 0), Vector3(x * 0.66, 2.24, 0)]), 0.045, 7, 0.08)
	b.cyl(IRON, 0.12, 0.1, KitMesh.xf(Vector3(0, 3.04, 0)), 0.03, 12)
	b.cyl(BRASS, 0.05, 0.26, KitMesh.xf(Vector3(0, 3.12, 0)), 0.02, 10)
	# The card rack: a sloped tray of slots, most of them still holding somebody's card.
	b.box(IRON, Vector3(1.0, 0.8, 0.07), KitMesh.xf(Vector3(-0.42, 0.86, 0.3)), 0.015)
	for row: int in 3:
		for col: int in 5:
			var at := Vector3(-0.82 + col * 0.2, 0.62 + row * 0.24, 0.35)
			b.box(DARK, Vector3(0.17, 0.11, 0.05), KitMesh.xf(at), 0.006)
			if (row * 5 + col) % 4 != 1 and not (row == 1 and col == 1):
				b.box(CARD if (row + col) % 3 != 0 else CREAM, Vector3(0.13, 0.19, 0.008), KitMesh.xf(at + Vector3(0, 0.05, -0.005), Vector3(-6, 0, (row * 7 + col * 5) % 9 - 4)), 0.001)
	# The punch: a table, two guide rods and the crosshead over them.
	b.box(IRON, Vector3(0.7, 0.62, 0.34), KitMesh.xf(Vector3(0.52, 0.42, 0.42)), 0.03)
	b.box(STEEL, Vector3(0.62, 0.03, 0.42), KitMesh.xf(Vector3(0.52, 0.735, 0.5)), 0.008)
	for x: float in [0.28, 0.76]:
		b.rod(STEEL, Vector3(x, 0.74, 0.44), Vector3(x, 1.36, 0.44), 0.028, 8)
	b.box(RED, Vector3(0.66, 0.16, 0.3), KitMesh.xf(Vector3(0.52, 1.32, 0.44)), 0.03)
	b.box(DARK, Vector3(0.36, 0.05, 0.02), KitMesh.xf(Vector3(0.52, 0.56, 0.6)), 0.004)  # where the slips come out
	# The post tube, its bell mouth to the front.
	b.tube(COPPER, PackedVector3Array([Vector3(-1.42, 0.0, -0.34), Vector3(-1.42, 1.95, -0.34), Vector3(-1.42, 2.1, 0.0), Vector3(-1.42, 1.62, 0.2), TUBE_MOUTH]), 0.105, 12, 0.24)
	for y: float in [0.3, 1.0, 1.7]:
		b.cyl(BRASS, 0.135, 0.06, KitMesh.xf(Vector3(-1.42, y, -0.34)), 0.012, 14)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 1), Vector3(0.12, 0.06, 0), Vector3(0.19, 0.16, 1), Vector3(0.15, 0.16, 1), Vector3(0.09, 0.05, 0)]), 16), KitMesh.look_y(TUBE_MOUTH, TUBE_MOUTH - Vector3(-1.42, 1.62, 0.2)))
	b.rod(IRON, Vector3(-1.2, 1.3, -0.2), Vector3(-1.42, 1.3, -0.34), 0.03, 6)
	# The steam whistle on its own pipe.
	b.rod(COPPER, Vector3(0.98, 1.6, -0.1), Vector3(0.86, 2.3, 0.0), 0.035, 8)
	b.cyl(BRASS, 0.075, 0.1, KitMesh.xf(Vector3(0.86, 2.28, 0)), 0.015, 14)
	b.cyl(BRASS, 0.07, 0.24, KitMesh.xf(Vector3(0.86, 2.42, 0)), 0.03, 14)
	b.cyl(DARK, 0.05, 0.05, KitMesh.xf(Vector3(0.86, 2.375, 0)), 0.005, 10)
	_node(b, root, "Body")
	for face: Array in [[Vector3(0, 2.4, 0.225), 0.0], [Vector3(0, 2.4, -0.225), PI]]:
		_dial(root, Transform3D(Basis(Vector3.UP, float(face[1])), face[0]), 0.58)
		var front: bool = face[1] == 0.0
		_words(root, title, Transform3D(Basis(Vector3.UP, float(face[1])), Vector3(0, 1.59, 0.156 if front else -0.156)), 80, 1.6)
	_words(root, office, KitMesh.xf(Vector3(0.52, 1.32, 0.597)), 36, 0.56)
	var head: KitMesh.Builder = _builder(4002, true)
	head.box(STEEL, Vector3(0.34, 0.1, 0.26), Transform3D.IDENTITY, 0.02)
	head.box(BRASS, Vector3(0.22, 0.035, 0.18), KitMesh.xf(Vector3(0, -0.065, 0)), 0.006)
	head.rod(STEEL, Vector3(0, 0.04, 0), Vector3(0, 0.34, 0), 0.04, 8)
	head.box(STEEL, Vector3(0.6, 0.05, 0.08), KitMesh.xf(Vector3(0, 0.03, -0.14)), 0.01)
	_node(head, root, "Head").position = HEAD_UP
	var lever: KitMesh.Builder = _builder(4003, true)
	lever.cyl(IRON, 0.07, 0.08, KitMesh.xf(Vector3(-0.04, 0, 0), Vector3(0, 0, -90)), 0.015, 12)
	lever.rod(STEEL, Vector3.ZERO, Vector3(0, 0.42, 0.14), 0.025, 8)
	lever.add(RED, KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.07), Vector3(0, 0.45, 0.15)))
	_node(lever, root, "Lever").position = Vector3(0.93, 1.22, 0.42)
	var card: Node3D = works_card()
	card.name = "Card"
	root.add_child(card)
	card.position = CARD_REST
	card.rotation.x = -0.1
	var slip: Node3D = paper(Vector2(0.24, 0.34))
	slip.name = "Slip"
	root.add_child(slip)
	slip.position = Vector3(0.52, 0.44, 0.63)
	slip.rotation.x = -0.22
	slip.visible = false
	_lamp(root, Vector3(0, 2.3, 1.3), 6.5)
	return root


## Stands upright, its middle at the origin.
static func works_card() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4004, true)
	b.box("paint:#ecd9a4", Vector3(0.15, 0.24, 0.01), Transform3D.IDENTITY, 0.002)
	b.box(RED, Vector3(0.13, 0.03, 0.004), KitMesh.xf(Vector3(0, 0.09, 0.006)), 0.001)
	for k: int in 4:
		b.box(DARK, Vector3(0.11, 0.004, 0.003), KitMesh.xf(Vector3(0, 0.045 - k * 0.035, 0.006)), 0.0005)
	_node(b, root, "Mesh")
	return root


static func paper(size: Vector2) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4005, true)
	b.box("paint:#f3eede", Vector3(size.x, size.y, 0.006), Transform3D.IDENTITY, 0.001)
	for k: int in 5:
		b.box(DARK, Vector3(size.x * (0.7 if k % 2 == 0 else 0.5), 0.007, 0.003), KitMesh.xf(Vector3(-size.x * 0.05, size.y * (0.32 - k * 0.15), 0.004)), 0.0005)
	_node(b, root, "Mesh")
	return root


# --- The small clock of every other base ------------------------------------------------------------

const POST_HEAD_UP := Vector3(0, 1.0, 0.3)
const POST_HEAD_DOWN := Vector3(0, 0.84, 0.3)
const POST_CARD := Vector3(0, 0.8, 0.31)

## Nodes: Dial, Head, Card (hidden), Lamp. The base's stamp picture stands in brass above the face.
static func post(id: String, name_: String) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4100 + hash(id) % 90, true)
	b.cyl("concrete", 0.36, 0.12, Transform3D.IDENTITY, 0.03, 16)
	b.cyl(IRON, 0.16, 0.12, KitMesh.xf(Vector3(0, 0.1, 0)), 0.03, 12)
	b.rod(IRON, Vector3(0, 0.15, 0), Vector3(0, 0.8, 0), 0.085, 12)
	b.box(GREEN, Vector3(0.52, 0.86, 0.3), KitMesh.xf(Vector3(0, 1.16, 0)), 0.05)
	b.box(IRON, Vector3(0.58, 0.06, 0.38), KitMesh.xf(Vector3(0, 0.75, 0.02)), 0.015)
	b.box(STEEL, Vector3(0.34, 0.03, 0.28), KitMesh.xf(Vector3(0, 0.775, 0.28)), 0.006)
	for x: float in [-0.14, 0.14]:
		b.rod(STEEL, Vector3(x, 0.78, 0.22), Vector3(x, 1.12, 0.22), 0.016, 6)
	b.box(RED, Vector3(0.36, 0.08, 0.2), KitMesh.xf(Vector3(0, 1.13, 0.22)), 0.015)
	var rim := PackedVector3Array()
	for k: int in 29:
		rim.append(Vector3(cos(TAU * k / 28.0) * 0.205, 1.38 + sin(TAU * k / 28.0) * 0.205, 0.155))
	b.tube(BRASS, rim, 0.022, 6)
	# The plate over it: a dark disc in a brass ring, the picture standing proud of it.
	b.box(IRON, Vector3(0.14, 0.2, 0.12), KitMesh.xf(Vector3(0, 1.64, 0)), 0.02)
	b.cyl(DARK, 0.33, 0.07, KitMesh.xf(Vector3(0, 1.98, -0.035), Vector3(90, 0, 0)), 0.015, 32)
	var ring := PackedVector3Array()
	for k: int in 33:
		ring.append(Vector3(cos(TAU * k / 32.0) * 0.33, 1.98 + sin(TAU * k / 32.0) * 0.33, 0.0))
	b.tube(BRASS, ring, 0.028, 7)
	Emblems.relief(b, "paint:#e2b862", id, KitMesh.xf(Vector3(0, 1.98, 0.045)), 0.25, 0.024)
	b.box(CREAM, Vector3(0.6, 0.11, 0.02), KitMesh.xf(Vector3(0, 0.5, 0.1)), 0.004)
	_node(b, root, "Body")
	_words(root, name_, KitMesh.xf(Vector3(0, 0.5, 0.113)), 32, 0.54, Color(0.22, 0.16, 0.12))
	_dial(root, KitMesh.xf(Vector3(0, 1.38, 0.155)), 0.19)
	var head: KitMesh.Builder = _builder(4102, true)
	head.box(STEEL, Vector3(0.22, 0.07, 0.16), Transform3D.IDENTITY, 0.012)
	head.box(BRASS, Vector3(0.14, 0.02, 0.11), KitMesh.xf(Vector3(0, -0.044, 0)), 0.004)
	head.rod(STEEL, Vector3(0, 0.02, 0), Vector3(0, 0.2, 0), 0.022, 6)
	_node(head, root, "Head").position = POST_HEAD_UP
	var card: Node3D = works_card()
	card.name = "Card"
	card.visible = false
	root.add_child(card)
	card.position = POST_CARD
	card.rotation.x = -PI * 0.5
	_lamp(root, Vector3(0, 1.5, 0.9), 4.5)
	return root


## Long service: a brass mantel clock with a lamp in it, on a stand of its own.
static func award(plate: String) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4200, true)
	b.box("concrete", Vector3(0.6, 0.1, 0.6), KitMesh.xf(Vector3(0, 0.05, 0)), 0.02)
	b.box("wood:#5a3a24", Vector3(0.42, 0.78, 0.4), KitMesh.xf(Vector3(0, 0.48, 0)), 0.02)
	b.box("wood:#6e4a2e", Vector3(0.54, 0.06, 0.5), KitMesh.xf(Vector3(0, 0.9, 0)), 0.015)
	b.box(BRASS, Vector3(0.34, 0.12, 0.012), KitMesh.xf(Vector3(0, 0.66, 0.206)), 0.003)
	b.box(BRASS, Vector3(0.4, 0.05, 0.28), KitMesh.xf(Vector3(0, 0.955, 0)), 0.012)
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.09, 0.09]:
			b.cyl(BRASS, 0.022, 0.36, KitMesh.xf(Vector3(x, 0.97, z)), 0.006, 8)
	b.box(BRASS, Vector3(0.4, 0.045, 0.28), KitMesh.xf(Vector3(0, 1.35, 0)), 0.012)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.15, 0, 1), Vector3(0.13, 0.08, 0), Vector3(0.07, 0.15, 0), Vector3(0, 0.17, 0)]), 18), KitMesh.xf(Vector3(0, 1.37, 0)))
	b.add("trim:#ffca78", KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3(0.05, 0.07, 0.05)), Vector3(0, 1.58, 0)))
	b.cyl(DARK, 0.135, 0.08, KitMesh.xf(Vector3(0, 1.16, 0.0), Vector3(90, 0, 0)), 0.01, 24)
	_node(b, root, "Body")
	_words(root, plate, KitMesh.xf(Vector3(0, 0.66, 0.216)), 28, 0.3, Color(0.2, 0.13, 0.08))
	light_face(_dial(root, KitMesh.xf(Vector3(0, 1.16, 0.085)), 0.12), 1.0)
	return root


# --- The old works answers -----------------------------------------------------------------------

## A lamp under a tin shade, for the front of the casting hall; "Bulb" is shown when it is lit.
static func hall_lamp() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4300)
	b.box(IRON, Vector3(0.3, 0.5, 0.08), KitMesh.xf(Vector3(0, 0.1, 0.04)), 0.02)
	b.tube(IRON, PackedVector3Array([Vector3(0, 0.2, 0.05), Vector3(0, 0.5, 0.4), Vector3(0, 0.42, 0.9), Vector3(0, 0.2, 0.95)]), 0.045, 7, 0.15)
	b.add(GREEN, KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0.2, 1), Vector3(0.16, 0.1, 0), Vector3(0.6, -0.14, 1), Vector3(0.56, -0.15, 1), Vector3(0.1, 0.08, 0)]), 20), KitMesh.xf(Vector3(0, 0.06, 0.95)))
	_node(b, root, "Body")
	var glow: KitMesh.Builder = _builder(4301, true)
	glow.add("trim:#ffd58a", KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3(0.24, 0.2, 0.24)), Vector3(0, -0.08, 0.95)))
	glow.cyl("trim:#ffbe62", 0.5, 0.02, KitMesh.xf(Vector3(0, -0.07, 0.95)), 0.004, 20)
	_node(glow, root, "Bulb").visible = false
	return root


## Lies on its side along X.
static func canister(open: bool) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4310, true)
	var lie := KitMesh.xf(Vector3(-0.19, 0, 0), Vector3(0, 0, -90))
	b.cyl(COPPER, 0.085, 0.3, lie * KitMesh.xf(Vector3(0, 0.04, 0)), 0.01, 16)
	b.cyl("paint:#5b2d24", 0.1, 0.06, lie, 0.02, 16)
	var lid: Transform3D = lie * KitMesh.xf(Vector3(0, 0.32, 0))
	if open:
		lid = KitMesh.xf(Vector3(0.28, -0.05, 0.22), Vector3(0, 30, 0))
		b.add("paint:#f3eede", KitMesh.bevel_cylinder(0.05, 0.22, 0.004, 12), lie * KitMesh.xf(Vector3(0, 0.22, 0)))
	b.cyl("paint:#5b2d24", 0.1, 0.06, lid, 0.02, 16)
	_node(b, root, "Mesh")
	return root


## Two horns on a pole over a call box. "Horns" shakes while it speaks; "Bulb" is lit while it waits.
static func tannoy() -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4320)
	b.box("concrete", Vector3(0.7, 0.2, 0.7), KitMesh.xf(Vector3(0, 0.1, 0)), 0.04)
	b.rod(IRON, Vector3(0, 0.2, 0), Vector3(0, 3.9, 0), 0.075, 10)
	for k: int in 4:
		b.box(IRON, Vector3(0.26, 0.05, 0.05), KitMesh.xf(Vector3(0, 1.9 + k * 0.4, 0)), 0.01)
	b.box(RED, Vector3(0.36, 0.5, 0.22), KitMesh.xf(Vector3(0, 1.05, 0.14)), 0.035)
	b.box("roofing", Vector3(0.48, 0.03, 0.36), KitMesh.xf(Vector3(0, 1.35, 0.16), Vector3(12, 0, 0)), 0.005)
	for k: int in 4:
		b.box(DARK, Vector3(0.2, 0.014, 0.01), KitMesh.xf(Vector3(0, 1.2 - k * 0.035, 0.252)), 0.002)
	b.cyl(CREAM, 0.055, 0.03, KitMesh.xf(Vector3(0, 0.94, 0.245), Vector3(90, 0, 0)), 0.008, 14)
	b.tube(DARK, PackedVector3Array([Vector3(0.1, 1.3, 0.05), Vector3(0.12, 2.0, 0.03), Vector3(0.09, 2.8, 0.06), Vector3(0.06, 3.5, 0.02)]), 0.018, 5, 0.2)
	_node(b, root, "Body")
	var h: KitMesh.Builder = _builder(4321)
	var horn := PackedVector3Array([Vector3(0.09, -0.16, 1), Vector3(0.1, 0, 1), Vector3(0.08, 0.1, 0), Vector3(0.12, 0.34, 0), Vector3(0.36, 0.7, 1), Vector3(0.33, 0.7, 1), Vector3(0.09, 0.34, 0), Vector3(0, 0.3, 0)])
	for turn: float in [-38.0, 38.0]:
		var way: Transform3D = KitMesh.xf(Vector3(sin(deg_to_rad(turn)) * 0.12, 0, 0.08), Vector3(0, turn, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(82, 0, 0))
		h.add("paint:#9aa096", KitMesh.lathe(horn, 20), way)
		h.cyl(DARK, 0.1, 0.12, way * KitMesh.xf(Vector3(0, -0.2, 0)), 0.02, 14)
	h.cyl(IRON, 0.11, 0.24, KitMesh.xf(Vector3(0, -0.12, 0)), 0.02, 12)
	_node(h, root, "Horns").position = Vector3(0, 3.7, 0)
	var glow: KitMesh.Builder = _builder(4322, true)
	glow.cyl("trim:#ff9a3c", 0.045, 0.05, KitMesh.xf(Vector3(0.11, 0.94, 0.24), Vector3(90, 0, 0)), 0.015, 12)
	_node(glow, root, "Bulb").visible = false
	return root


const DOOR_X: float = 0.02

## Four steel lockers. The third one's door is "Door" (its hinge on the left), his things are inside it.
static func lockers(names: Array) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4330)
	var w: float = 0.52
	b.box("concrete", Vector3(w * 4 + 0.3, 0.1, 0.8), KitMesh.xf(Vector3(0, 0.05, 0)), 0.02)
	b.box(GREEN, Vector3(w * 4 + 0.06, 1.72, 0.05), KitMesh.xf(Vector3(0, 0.98, -0.24)), 0.01)
	for y: float in [0.13, 1.84]:
		b.box(GREEN, Vector3(w * 4 + 0.06, 0.06, 0.52), KitMesh.xf(Vector3(0, y, 0)), 0.012)
	for k: int in 5:
		b.box(GREEN, Vector3(0.04, 1.7, 0.5), KitMesh.xf(Vector3((k - 2) * w, 0.98, 0)), 0.008)
	b.box(GREEN, Vector3(w * 4 + 0.04, 0.17, 0.04), KitMesh.xf(Vector3(0, 1.75, 0.25)), 0.008)
	for k: int in 4:
		b.box(CREAM, Vector3(w * 0.84, 0.12, 0.012), KitMesh.xf(Vector3((k - 1.5) * w, 1.75, 0.272)), 0.003)
	b.box("roofing", Vector3(w * 4 + 0.36, 0.04, 0.78), KitMesh.xf(Vector3(0, 1.97, 0.03), Vector3(9, 0, 0)), 0.006)
	for k: int in 4:
		if k != 2:
			_door(b, Vector3((k - 2) * w + 0.03, 0.9, 0.25), w - 0.05, k)
	# In the third: a shelf, a cap on its hook that would fit a boiler, and a tin.
	var x: float = 0.5 * w
	b.box(STEEL, Vector3(w - 0.06, 0.025, 0.42), KitMesh.xf(Vector3(x, 1.3, 0)), 0.004)
	b.cyl("paint:#39435a", 0.17, 0.11, KitMesh.xf(Vector3(x, 1.32, 0.0)), 0.04, 18)
	b.cyl("paint:#2a3144", 0.19, 0.02, KitMesh.xf(Vector3(x, 1.315, 0.05)), 0.006, 18)
	b.rod(STEEL, Vector3(x, 1.14, -0.2), Vector3(x, 1.14, -0.1), 0.014, 5)
	b.box("paint:#39435a", Vector3(0.34, 0.72, 0.08), KitMesh.xf(Vector3(x, 0.76, -0.13), Vector3(3, 0, 2)), 0.035)
	b.box("paint:#c4461c", Vector3(0.12, 0.05, 0.01), KitMesh.xf(Vector3(x - 0.05, 0.98, -0.085)), 0.003)
	_node(b, root, "Body")
	for k: int in mini(names.size(), 4):
		_words(root, str(names[k]), KitMesh.xf(Vector3((k - 1.5) * w, 1.75, 0.281)), 34, w * 0.76, Color(0.16, 0.11, 0.08))
	var tin: KitMesh.Builder = _builder(4332, true)
	tin.cyl("paint:#b8862f", 0.1, 0.16, KitMesh.xf(Vector3(x, 0.17, 0.05)), 0.012, 16)
	tin.cyl(CREAM, 0.103, 0.07, KitMesh.xf(Vector3(x, 0.21, 0.05)), 0.004, 16)
	_node(tin, root, "Tin")
	var hinge := Node3D.new()
	hinge.name = "Door"
	hinge.position = Vector3(DOOR_X, 0.9, 0.25)
	root.add_child(hinge)
	var d: KitMesh.Builder = _builder(4331)
	_door(d, Vector3.ZERO, w - 0.05, 2)
	_node(d, hinge, "Leaf")
	return root


## A locker door from its hinge at `at` toward +X.
static func _door(b: KitMesh.Builder, at: Vector3, w: float, k: int) -> void:
	var mid: Vector3 = at + Vector3(w * 0.5, 0, 0)
	b.box("paint:#54705c" if k != 1 else "paint:#5d6a5a", Vector3(w, 1.5, 0.05), KitMesh.xf(mid), 0.006)
	for y: int in 4:
		b.box(DARK, Vector3(w * 0.5, 0.018, 0.012), KitMesh.xf(mid + Vector3(0, 0.64 - y * 0.045, 0.022)), 0.002)
	b.box(STEEL, Vector3(0.03, 0.14, 0.04), KitMesh.xf(mid + Vector3(w * 0.38, 0.05, 0.035)), 0.008)


## The canteen's board on two legs, a dish cover for a crest. "Lit" is the lamp strip over it, "Today" the
## words chalked on it.
static func menu(title: String, today: String) -> Node3D:
	var root := Node3D.new()
	var b: KitMesh.Builder = _builder(4340)
	for x: float in [-0.72, 0.72]:
		b.box("wood:#5a3a24", Vector3(0.11, 2.1, 0.11), KitMesh.xf(Vector3(x, 1.05, 0)), 0.015)
		b.box("concrete", Vector3(0.34, 0.12, 0.5), KitMesh.xf(Vector3(x, 0.06, 0)), 0.03)
	b.box("paint:#26302b", Vector3(1.36, 1.0, 0.05), KitMesh.xf(Vector3(0, 1.32, 0)), 0.008)
	for y: float in [0.8, 1.84]:
		b.box("wood:#6e4a2e", Vector3(1.5, 0.08, 0.09), KitMesh.xf(Vector3(0, y, 0.01)), 0.012)
	b.box("wood:#6e4a2e", Vector3(1.3, 0.03, 0.14), KitMesh.xf(Vector3(0, 0.84, 0.08)), 0.006)
	b.box(CREAM, Vector3(0.1, 0.025, 0.025), KitMesh.xf(Vector3(0.3, 0.868, 0.1), Vector3(0, 20, 0)), 0.006)
	b.box("roofing", Vector3(1.8, 0.035, 0.6), KitMesh.xf(Vector3(0, 2.14, 0.08), Vector3(14, 0, 0)), 0.005)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.23, 0.05, 0), Vector3(0.17, 0.15, 0), Vector3(0.07, 0.21, 0), Vector3(0, 0.22, 0)]), 22), KitMesh.xf(Vector3(0, 2.2, 0.0)))
	b.cyl(BRASS, 0.03, 0.06, KitMesh.xf(Vector3(0, 2.41, 0)), 0.01, 10)
	b.box(IRON, Vector3(1.1, 0.05, 0.07), KitMesh.xf(Vector3(0, 1.95, 0.16)), 0.01)
	_node(b, root, "Body")
	var glow: KitMesh.Builder = _builder(4341, true)
	glow.box("trim:#ffd58a", Vector3(1.04, 0.035, 0.045), KitMesh.xf(Vector3(0, 1.915, 0.17)), 0.01)
	_node(glow, root, "Lit").visible = false
	_words(root, title, KitMesh.xf(Vector3(0, 1.68, 0.03)), 54, 1.2, Color(0.96, 0.9, 0.7))
	var chalk: Label3D = _words(root, today, KitMesh.xf(Vector3(0, 1.26, 0.03)), 38, 1.2, Color(0.93, 0.93, 0.88))
	chalk.name = "Today"
	chalk.visible = false
	return root
