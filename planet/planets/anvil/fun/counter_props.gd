extends RefCounted
## What the counting robot leaves behind (counter.gd): the post with his clipboard, his wheel tracks,
## the canteen's broom and swept stones, his numbered pots, the two chairs at Lantern Court and the office
## on the casting hall's roof with its one lit window. y = 0 is the ground, +Z the side Lumi comes
## from. Built with the art kit, one mesh each.

const TIMBER := "wood:#7d5b3f"
const TIMBER_DARK := "wood:#5e4331"
const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const CREAM := "paint:#efe6cf"
const INK := "paint:#4b5563"
const RED := "paint:#a33a28"
const CLAY := "paint:#b9643c"
const SOIL := "paint:#3d2b20"
const BRICK := "paint:#8a4634"
const SLATE := "paint:#4d5257"
const LEAF: Array[String] = ["paint:#5f9a3c", "paint:#77ad45", "paint:#4f8a3f"]
const STRAW := "paint:#c9a45c"
const LAMP := Color(1.0, 0.74, 0.4)
const DARK_PANE := Color(0.1, 0.12, 0.14)
const SEE_M: float = 130.0
const OFFICE_SEE_M: float = 400.0
const GAUGE_M: float = 0.56  # between his two wheels
## The lit window's middle, in the office's own space.
const PANE_AT := Vector3(0.88, 1.62, 1.6)


static func _done(b: KitMesh.Builder, see_m: float = SEE_M) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = see_m
	return mesh


static func _builder(seed_v: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_v, {}, "restored")


static func _words(text: String, size_m: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = size_m / 64.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 45.0
	return l


## The post: a rail sleeper offcut in a cast foot, a little roof against the rain, the clipboard
## under it with a pencil on a string. Its red tin flag (child "Flag") stands up while unread.
static func post() -> Node3D:
	var root := Node3D.new()
	var b := _builder(8101)
	b.cyl(IRON_DARK, 0.3, 0.09, KitMesh.xf(Vector3(0, 0, 0)), 0.025, 16)
	b.cyl(IRON, 0.16, 0.2, KitMesh.xf(Vector3(0, 0.08, 0)), 0.04, 12)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		b.cyl("steel", 0.028, 0.03, KitMesh.xf(Vector3(cos(a) * 0.23, 0.09, sin(a) * 0.23)), 0.006, 6)
	for brick: Array in [[Vector3(-0.27, 0.13, 0.08), 12.0], [Vector3(0.24, 0.13, -0.12), 74.0]]:
		b.box(BRICK, Vector3(0.22, 0.09, 0.11), KitMesh.xf(brick[0], Vector3(0, brick[1], 0)), 0.012)
	b.box(TIMBER_DARK, Vector3(0.12, 1.62, 0.1), KitMesh.xf(Vector3(0, 0.85, -0.03), Vector3(0, 0, 1.2)), 0.012)
	# The board leans back a little, so it reads from above.
	var board: Transform3D = KitMesh.xf(Vector3(0, 1.2, 0.075), Vector3(-12, 0, 0))
	b.box(TIMBER, Vector3(0.44, 0.6, 0.022), board, 0.008)
	b.box(CREAM, Vector3(0.37, 0.5, 0.012), board * KitMesh.xf(Vector3(0, -0.025, 0.016), Vector3(0, 0, -1.5)), 0.002)
	b.box("steel", Vector3(0.18, 0.055, 0.035), board * KitMesh.xf(Vector3(0, 0.255, 0.025)), 0.01)
	b.cyl("steel", 0.02, 0.15, board * KitMesh.xf(Vector3(0.075, 0.285, 0.03), Vector3(0, 0, 90)), 0.005, 8)
	b.box(INK, Vector3(0.2, 0.022, 0.004), board * KitMesh.xf(Vector3(-0.05, 0.185, 0.0235)), 0.001)
	for k: int in 7:
		var wide: float = [0.27, 0.22, 0.29, 0.18, 0.26, 0.24, 0.13][k]
		b.box(INK, Vector3(wide, 0.009, 0.004), board * KitMesh.xf(Vector3(-0.15 + wide * 0.5, 0.125 - k * 0.05, 0.0235)), 0.001)
	# The roof: two short boards.
	for side: float in [-1.0, 1.0]:
		b.box(TIMBER_DARK, Vector3(0.36, 0.028, 0.36), KitMesh.xf(Vector3(side * 0.155, 1.68, 0.06), Vector3(0, 0, side * -24.0)), 0.008)
	b.rod(IRON_DARK, Vector3(0, 1.75, -0.12), Vector3(0, 1.75, 0.24), 0.02, 6)
	# The pencil on its string.
	var hook := Vector3(0.2, 1.42, 0.08)
	b.tube(CREAM, PackedVector3Array([hook, hook + Vector3(0.06, -0.16, 0.03), hook + Vector3(0.07, -0.34, 0.03)]), 0.005, 5)
	b.rod("paint:#d9a02e", hook + Vector3(0.07, -0.33, 0.03), hook + Vector3(0.075, -0.49, 0.03), 0.013, 6)
	b.rod(INK, hook + Vector3(0.075, -0.49, 0.03), hook + Vector3(0.076, -0.515, 0.03), 0.006, 5)
	root.add_child(_done(b))
	# The flag swings on a bracket beside the roof, where it shows from the pad.
	var f := _builder(8102)
	f.rod(IRON, Vector3(0.3, 0, 0), Vector3(-0.02, 0, 0), 0.014, 6)
	f.cyl("steel", 0.03, 0.035, KitMesh.xf(Vector3(0.015, 0, 0), Vector3(0, 0, 90)), 0.005, 8)
	f.box(IRON, Vector3(0.028, 0.46, 0.012), KitMesh.xf(Vector3(0, 0.22, 0)), 0.003)
	f.box(RED, Vector3(0.23, 0.15, 0.014), KitMesh.xf(Vector3(-0.115, 0.38, 0)), 0.004)
	var flag: MeshInstance3D = _done(f)
	flag.name = "Flag"
	flag.position = Vector3(-0.38, 1.42, 0.0)
	root.add_child(flag)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var pole := CylinderShape3D.new()
	pole.radius = 0.16
	pole.height = 1.6
	shape.shape = pole
	shape.position.y = 0.8
	body.add_child(shape)
	root.add_child(body)
	return root


static func set_flag(on_post: Node3D, up: bool) -> void:
	(on_post.get_node("Flag") as Node3D).rotation.x = 0.0 if up else PI * 0.93


## Two pressed lines of wheel marks along a path of ground points (world space, in his direction
## of travel), faint where they come from the dust. ends: whether they stop at the last point.
static func tracks(path: PackedVector3Array, ends: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = path.size()
	var origin: Vector3 = path[n - 1]
	for k: int in n - 1:
		var up: Vector3 = path[k].normalized()
		var ahead: Vector3 = (path[k + 1] - path[k]).slide(up)
		if ahead.length() < 0.01:
			continue
		var side: Vector3 = ahead.normalized().cross(up)
		var t: float = float(k) / float(n - 1)
		var strong: float = smoothstep(0.0, 0.35, t)
		if not ends:
			strong *= smoothstep(1.0, 0.65, t)
		st.set_color(Color(0.13, 0.07, 0.045, 0.62 * strong))
		st.set_normal(up)
		for wheel: float in [-0.5, 0.5]:
			for edge: Array in [[0.0, 0.1, 0.62], [-0.065, 0.02, 1.0], [0.065, 0.02, 1.0]]:
				# A block of tread, and the thin rims either side of it.
				var mid: Vector3 = path[k] + side * (wheel * GAUGE_M + float(edge[0])) + up * 0.03 - origin
				var half: Vector3 = side * float(edge[1]) * 0.5
				var step: Vector3 = ahead * float(edge[2])
				for v: Vector3 in [mid - half, mid + half + step, mid + half, mid - half, mid - half + step, mid + half + step]:
					st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	return mi


## What the broom leaves in front of the canteen's own steps (the wall is at z = 0): a fan of clean
## stone down toward +Z, the dust pushed into a low rim.
static func swept() -> Node3D:
	var root := Node3D.new()
	var b := _builder(8110)
	for k: int in 19:
		var a: float = PI * (k + 0.5) / 19.0
		var out: float = 2.75 + 0.22 * sin(k * 2.7)
		b.add("paint:#6b4231", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, -a + PI * 0.5).scaled(Vector3(0.36, 0.05 + 0.025 * (k % 3), 0.12)),
				Vector3(cos(a) * out, 0.0, 1.0 + sin(a) * out * 0.72)))
	root.add_child(_done(b))
	# The broom's strokes: arcs of paler stone.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for ring: int in 5:
		var r0: float = 0.45 + ring * 0.44
		for k: int in 18:
			var a0: float = PI * k / 18.0
			var a1: float = PI * (k + 1) / 18.0
			var ends: float = sin((a0 + a1) * 0.5)
			st.set_color(Color(0.8, 0.7, 0.58, (0.34 + 0.12 * (ring % 2)) * sqrt(ends)))
			var c: Array[Vector3] = []
			for p: Vector2 in [Vector2(r0, a0), Vector2(r0 + 0.38, a0), Vector2(r0 + 0.38, a1), Vector2(r0, a1)]:
				c.append(Vector3(cos(p.y) * p.x * 1.15, 0.02, 1.05 + sin(p.y) * p.x * 0.72))
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(c[v])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	var fan := MeshInstance3D.new()
	fan.mesh = st.commit()
	fan.material_override = m
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.visibility_range_end = SEE_M
	root.add_child(fan)
	return root


## A yard broom standing on its bristles, leaning back (-Z) against whatever is behind it.
static func broom() -> Node3D:
	var root := Node3D.new()
	var b := _builder(8120)
	var t: Transform3D = KitMesh.xf(Vector3.ZERO, Vector3(-13, 0, 0)) * Transform3D(Basis().scaled(Vector3.ONE * 1.15), Vector3.ZERO)
	for k: int in 11:
		var px: float = (k - 5) * 0.044
		b.box(STRAW, Vector3(0.036, 0.15, 0.075), t * KitMesh.xf(Vector3(px, 0.075, 0.0), Vector3(3.0 * sin(k * 1.9), 0, (k - 5) * 1.6)), 0.008)
	b.box(TIMBER_DARK, Vector3(0.52, 0.065, 0.1), t * KitMesh.xf(Vector3(0, 0.17, 0)), 0.02)
	b.cyl(IRON, 0.03, 0.08, t * KitMesh.xf(Vector3(0, 0.19, 0)), 0.006, 8)
	b.rod(TIMBER, t * Vector3(0, 0.2, 0), t * Vector3(0, 1.5, 0), 0.03, 8)
	b.rod(RED, t * Vector3(0, 1.2, 0), t * Vector3(0, 1.5, 0), 0.034, 8)
	root.add_child(_done(b))
	return root


## A clay pot with a number painted on its card. grown 0: a shoot; 1: leaves; 2: in flower.
static func pot(number: int, grown: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(8130 + number)
	_pot(b, Transform3D.IDENTITY, number, grown)
	b.box(CREAM, Vector3(0.27, 0.17, 0.02), KitMesh.xf(Vector3(0, 0.3, 0.345), Vector3(-14, 0, 0)), 0.006)
	root.add_child(_done(b))
	var l: Label3D = _words(str(number), 0.17, Color(0.2, 0.21, 0.23))
	l.transform = KitMesh.xf(Vector3(0, 0.3, 0.358), Vector3(-14, 0, 0))
	root.add_child(l)
	return root


static func _pot(b: KitMesh.Builder, at: Transform3D, index: int, grown: int) -> void:
	var profile := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.23, 0, 1), Vector3(0.34, 0.44, 0), Vector3(0.39, 0.44, 1),
		Vector3(0.405, 0.56, 1), Vector3(0.34, 0.56, 1), Vector3(0.31, 0.49, 1), Vector3(0, 0.49, 0)])
	b.add(CLAY, KitMesh.lathe(profile, 18), at)
	b.cyl(SOIL, 0.32, 0.03, at * KitMesh.xf(Vector3(0, 0.48, 0)), 0.005, 14)
	var top := Vector3(0, 0.5, 0)
	var stems: int = [2, 5, 7][grown]
	var tall: float = [0.13, 0.26, 0.4][grown]
	for k: int in stems:
		var a: float = TAU * k / stems + index
		var out: float = tall * (0.35 + 0.25 * (k % 2))
		var head: Vector3 = top + Vector3(cos(a) * out, tall * (0.8 + 0.2 * (k % 3)), sin(a) * out)
		b.rod(LEAF[k % 3], at * top, at * head, 0.013, 5)
		for leaf: float in [0.45, 0.85]:
			b.add(LEAF[(k + index) % 3], KitMesh.pebble(k % 4), at * Transform3D(Basis(Vector3.UP, -a + leaf * 2.0).scaled(Vector3(0.13, 0.035,
					0.065) * (0.6 + 0.3 * grown)), top.lerp(head, leaf) + Vector3(cos(a + leaf), 0, sin(a + leaf)) * 0.06))
		if grown == 2 and k % 2 == 0:
			b.add(["paint:#f2c14e", "paint:#ef7f5a", "paint:#e9e3f5"][index % 3], KitMesh.pebble((k + 1) % 4),
					at * Transform3D(Basis().scaled(Vector3(0.085, 0.06, 0.085)), head))


## A canteen chair, its seat 0.44 m up, facing +Z.
static func chair(index: int) -> Node3D:
	var root := Node3D.new()
	var b := _builder(8140 + index)
	var wood: String = TIMBER if index == 0 else "wood:#94704b"
	for x: float in [-0.2, 0.2]:
		b.rod(wood, Vector3(x * 1.08, 0, 0.21), Vector3(x, 0.44, 0.18), 0.021, 7)
		b.tube(wood, PackedVector3Array([Vector3(x * 1.05, 0, -0.24), Vector3(x, 0.44, -0.18), Vector3(x * 0.97, 0.7, -0.2), Vector3(x * 0.94, 0.94,
				-0.27)]), 0.021, 7)
		b.rod(wood, Vector3(x * 1.05, 0.2, 0.19), Vector3(x * 1.03, 0.2, -0.21), 0.012, 6)
	b.rod(wood, Vector3(-0.21, 0.26, 0.2), Vector3(0.21, 0.26, 0.2), 0.012, 6)
	b.box(wood, Vector3(0.47, 0.035, 0.44), KitMesh.xf(Vector3(0, 0.455, 0)), 0.016)
	b.box(wood, Vector3(0.42, 0.15, 0.022), KitMesh.xf(Vector3(0, 0.86, -0.25), Vector3(-14, 0, 0)), 0.008)
	b.box(wood, Vector3(0.4, 0.05, 0.018), KitMesh.xf(Vector3(0, 0.66, -0.2), Vector3(-6, 0, 0)), 0.006)
	root.add_child(_done(b))
	return root


## The head office: a long timber and iron cabin that stands on the casting hall's roof. Its floor
## is y = 0, its four windows look along +Z. Three are dark for good; the pane of the third (child
## "Pane") and its lamp ("Lamp") are the counting robot's. plant: his pot stands on the sill.
static func office(plant: bool) -> Node3D:
	var root := Node3D.new()
	var b := _builder(8150)
	var wide: float = 7.4
	var deep: float = 3.2
	var tall: float = 2.7
	# Legs down through the curved roof, and the frame they carry.
	for x: float in [-3.3, -1.1, 1.1, 3.3]:
		for z: float in [-1.4, 1.4]:
			b.box("dark_steel", Vector3(0.18, 1.9, 0.18), KitMesh.xf(Vector3(x, -0.95, z)), 0.02)
	for z: float in [-1.4, 1.4]:
		b.box("dark_steel", Vector3(wide + 0.2, 0.22, 0.2), KitMesh.xf(Vector3(0, -0.12, z)), 0.02)
	b.box(TIMBER_DARK, Vector3(wide + 0.3, 0.1, deep + 1.5), KitMesh.xf(Vector3(0, 0.02, 0.6)), 0.015)
	# Walls: boards on a red iron frame.
	var n: int = 21
	for k: int in n:
		var x: float = (k - (n - 1) * 0.5) * wide / n
		var shade: String = ["wood:#8d7355", "wood:#80674b", "wood:#97805f"][(k * 7) % 3]
		b.box(shade, Vector3(wide / n - 0.015, tall, 0.1), KitMesh.xf(Vector3(x, tall * 0.5 + 0.07, -deep * 0.5)), 0.012)
		b.box(shade, Vector3(wide / n - 0.015, 0.95, 0.1), KitMesh.xf(Vector3(x, 0.54, deep * 0.5)), 0.012)
		b.box(shade, Vector3(wide / n - 0.015, 0.55, 0.1), KitMesh.xf(Vector3(x, tall - 0.2, deep * 0.5)), 0.012)
	for side: float in [-1.0, 1.0]:
		for k: int in 9:
			b.box(["wood:#80674b", "wood:#8d7355"][k % 2], Vector3(0.1, tall, deep / 9.0 - 0.015), KitMesh.xf(Vector3(side * wide * 0.5,
					tall * 0.5 + 0.07, (k - 4) * deep / 9.0)), 0.012)
		b.box(RED, Vector3(0.18, tall + 0.1, 0.18), KitMesh.xf(Vector3(side * wide * 0.5, tall * 0.5 + 0.05, deep * 0.5)), 0.02)
	# Four windows in one band, piers between them.
	for k: int in 5:
		b.box(RED, Vector3(0.26, 1.24, 0.16), KitMesh.xf(Vector3((k - 2) * 2.1 * 0.84, PANE_AT.y - 0.02, deep * 0.5)), 0.02)
	for k: int in 4:
		var at := Vector3(_pane_x(k), PANE_AT.y, deep * 0.5)
		if k != 2:
			b.box("paint:#20262a", Vector3(1.5, 1.14, 0.04), KitMesh.xf(at + Vector3(0, 0, -0.02)), 0.004)
		b.box(CREAM, Vector3(0.05, 1.14, 0.07), KitMesh.xf(at + Vector3(0, 0, 0.04)), 0.008)
		b.box(CREAM, Vector3(1.5, 0.05, 0.07), KitMesh.xf(at + Vector3(0, 0.16, 0.04)), 0.008)
		b.box("concrete", Vector3(1.66, 0.08, 0.3), KitMesh.xf(at + Vector3(0, -0.6, 0.12)), 0.015)
	if plant:
		_pot(b, Transform3D(Basis().scaled(Vector3.ONE * 0.62), Vector3(_pane_x(2) + 0.42, PANE_AT.y - 0.56, deep * 0.5 + 0.17)), 1, 2)
	# A shallow slate roof, a stove pipe, a catwalk with its rail, and the stair that nobody uses.
	for side: float in [-1.0, 1.0]:
		b.box(SLATE, Vector3(wide + 0.7, 0.1, 2.05), KitMesh.xf(Vector3(0, tall + 0.36, side * 0.95), Vector3(side * 17.0, 0, 0)), 0.02)
	b.rod(IRON_DARK, Vector3(-wide * 0.5 - 0.35, tall + 0.66, 0), Vector3(wide * 0.5 + 0.35, tall + 0.66, 0), 0.06, 8)
	for side: float in [-1.0, 1.0]:
		b.add("wood:#80674b", _gable(deep, 0.5), KitMesh.xf(Vector3(side * wide * 0.5, tall + 0.06, 0), Vector3(0, 90, 0)))
	b.cyl(IRON_DARK, 0.14, 1.5, KitMesh.xf(Vector3(-2.6, tall + 0.2, -0.5)), 0.02, 12)
	b.cyl(IRON_DARK, 0.24, 0.1, KitMesh.xf(Vector3(-2.6, tall + 1.8, -0.5)), 0.03, 12)
	for x: float in [-3.7, -1.85, 0.0, 1.85, 3.7]:
		b.rod(IRON, Vector3(x, 0.05, 2.55), Vector3(x, 1.0, 2.55), 0.03, 6)
	for y: float in [0.55, 1.0]:
		b.rod(IRON, Vector3(-3.7, y, 2.55), Vector3(3.7, y, 2.55), 0.026, 6)
	for x: float in [-3.95, -3.5]:
		b.rod(IRON, Vector3(x, -3.6, 2.75), Vector3(x, 1.0, 2.6), 0.03, 6)
	for k: int in 11:
		b.rod(IRON, Vector3(-3.95, -3.4 + k * 0.33, 2.74), Vector3(-3.5, -3.4 + k * 0.33, 2.74), 0.02, 5)
	root.add_child(_done(b, OFFICE_SEE_M))
	var pane := MeshInstance3D.new()
	pane.name = "Pane"
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 1.14, 0.04)
	pane.mesh = box
	pane.position = Vector3(_pane_x(2), PANE_AT.y, deep * 0.5 - 0.02)
	pane.visibility_range_end = OFFICE_SEE_M
	var m := StandardMaterial3D.new()
	m.albedo_color = DARK_PANE
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.13)
	pane.material_override = m
	root.add_child(pane)
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = pane.position + Vector3(0, 0, 0.9)
	lamp.light_color = LAMP
	lamp.omni_range = 5.0
	lamp.light_specular = 0.0
	lamp.shadow_enabled = false
	root.add_child(lamp)
	set_light(root, 1.0)
	return root


static func _pane_x(k: int) -> float:
	return (k - 1.5) * 2.1 * 0.84


## The low triangle under the roof, thick enough to show from both sides.
static func _gable(deep: float, high: float) -> Array:
	var h: float = deep * 0.5
	return AnvilHubs.prism(PackedVector2Array([Vector2(-h, 0), Vector2(h, 0), Vector2(0, high)]), 0.1)


## 0: the window is dark, 1: his lamp is on.
static func set_light(on_office: Node3D, k: float) -> void:
	var m: StandardMaterial3D = (on_office.get_node("Pane") as MeshInstance3D).material_override as StandardMaterial3D
	m.emission_energy_multiplier = 1.15 * k
	m.albedo_color = DARK_PANE
	var lamp: OmniLight3D = on_office.get_node("Lamp") as OmniLight3D
	lamp.light_energy = 1.4 * k
	lamp.visible = k > 0.01
