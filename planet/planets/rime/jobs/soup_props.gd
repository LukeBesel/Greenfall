extends RefCounted
## The Mess Hall's outdoor kitchen (soup.gd), built from the same kit as the hall: timber, copper, dark iron.
## Every piece stands at its own origin, y up, its front toward +z.

const Food := preload("res://planet/planets/rime/jobs/soup_food.gd")
const GLOW := preload("res://planet/planets/rime/jobs/soup_glow.gdshader")
const BROTH := preload("res://planet/planets/rime/jobs/soup_broth.gdshader")
const SLATE := preload("res://planet/planets/rime/jobs/soup_slate.gdshader")

const RIM_Y: float = 1.2  # the cauldron's rim
const BROTH_Y: float = 1.07  # the soup when all is in
const DRY_Y: float = 0.86  # what fries on the bottom
const JAR_GAP: float = 0.56
const CHALK := Color(0.9, 0.91, 0.87, 0.9)

const COPPER := "#9c5c38"
const O := Vector3.ZERO
const B := Basis.IDENTITY


static func M(k: String) -> String:
	return TideProps.m(null, k)


static func kit(seed_: int = 3) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "repaired")


static func up(b: KitMesh.Builder) -> MeshInstance3D:
	return KitMesh.instance(b, "repaired")


static func box(b: KitMesh.Builder, p: Vector3, size: Vector3, key: String, rot: Vector3 = Vector3.ZERO, bev: float = -1.0) -> void:
	TideProps.box(b, O, B, p, size, M(key), rot, bev)


static func bar(b: KitMesh.Builder, a: Vector3, c: Vector3, r: float, key: String, sides: int = 8) -> void:
	TideProps.pipe(b, O, B, a, c, r, M(key), sides)


static func turned(b: KitMesh.Builder, key: String, profile: Array, sides: int = 20, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var pts := PackedVector3Array()
	for q: Array in profile:
		pts.append(Vector3(q[0], q[1], q[2] if q.size() > 2 else 0.0))
	b.add(M(key), KitMesh.lathe(pts, sides), xf)


static func shine(size: Vector2, flame: float, strength: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = KitMesh.cached("soup_glow:%.1f:%.2f" % [flame, strength], func() -> Resource:
		var m := ShaderMaterial.new()
		m.shader = GLOW
		m.set_shader_parameter("flame", flame)
		m.set_shader_parameter("strength", strength)
		return m) as Material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- The stove ------------------------------------------------------------------------------------------

## A round iron stove on a ring of stones, a copper cauldron let into its top, a flue behind.
static func stove() -> MeshInstance3D:
	var b := kit(11)
	for k: int in 14:
		var a: float = TAU * k / 14.0
		var sz := Vector3(0.44, 0.22 + 0.05 * (k % 3), 0.36)
		box(b, Vector3(cos(a), 0.05, sin(a)) * Vector3(1.12, 1, 1.12), sz, ["#7b756c", "#6b665e", "#8a847a"][k % 3], Vector3(0, -rad_to_deg(a) + 90.0 + 7.0 * sin(k * 5.0), 4.0 * sin(k * 3.0)), 0.08)
	turned(b, "#4d463e", [[1.0, 0.0], [1.0, 0.1], [0, 0.11]], 20)
	turned(b, "dark", [[0.8, 0.1], [0.86, 0.16, 1], [0.84, 0.7], [0.9, 0.74, 1], [0.9, 0.8, 1], [0.7, 0.83], [0.6, 0.83]], 26)
	for y: float in [0.26, 0.62]:
		turned(b, "steel", [[0.855, y - 0.025], [0.875, y - 0.015, 1], [0.875, y + 0.015, 1], [0.855, y + 0.025]], 26)
		for k: int in 12:
			var a: float = TAU * k / 12.0 + 0.13
			b.add(M("steel"), KitMesh.bolt(0.022, 0.018), KitMesh.look_y(Vector3(cos(a) * 0.872, y, sin(a) * 0.872), Vector3(cos(a), 0, sin(a))))
	# The fire door stands open to the yard: a frame, a grate, the leaf swung aside.
	box(b, Vector3(0, 0.44, 0.84), Vector3(0.74, 0.46, 0.14), "dark", Vector3.ZERO, 0.03)
	for k: int in 5:
		bar(b, Vector3(-0.24 + k * 0.12, 0.26, 0.945), Vector3(-0.24 + k * 0.12, 0.42, 0.945), 0.014, "steel", 5)
	bar(b, Vector3(-0.3, 0.42, 0.945), Vector3(0.3, 0.42, 0.945), 0.016, "steel", 5)
	box(b, Vector3(0.52, 0.44, 1.09), Vector3(0.05, 0.42, 0.5), "dark", Vector3(0, 28, 0), 0.02)
	bar(b, Vector3(0.61, 0.44, 1.2), Vector3(0.7, 0.44, 1.17), 0.02, "timber", 6)
	# The flue: an elbow out of the back, a tall pipe, a cone hat.
	b.tube(M("dark"), PackedVector3Array([Vector3(0, 0.55, -0.7), Vector3(0, 0.55, -1.06), Vector3(0, 2.95, -1.06)]), 0.11, 10, 0.2)
	for y: float in [1.2, 2.1]:
		turned(b, "steel", [[0.112, -0.03], [0.128, 0, 1], [0.112, 0.03]], 12, Transform3D(B, Vector3(0, y, -1.06)))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(M("steel"), Vector3(cos(a) * 0.1, 2.9, -1.06 + sin(a) * 0.1), Vector3(cos(a) * 0.13, 3.1, -1.06 + sin(a) * 0.13), 0.01, 4)
	turned(b, "dark", [[0.24, 3.08], [0.25, 3.1, 1], [0, 3.24]], 12, Transform3D(B, Vector3(0, 0, -1.06)))
	# The cauldron, outside up and inside down again.
	turned(b, COPPER, [[0.62, 0.8], [0.76, 0.86], [0.86, 0.98], [0.87, 1.06], [0.83, 1.15, 0.4], [0.87, RIM_Y - 0.01, 1], [0.87, RIM_Y + 0.015, 1], [0.82, RIM_Y + 0.02, 1], [0.79, 1.14], [0.81, 1.04], [0.79, 0.96], [0.7, 0.87]], 32)
	turned(b, "#3d2a20", [[0.7, 0.87], [0.5, 0.845], [0, 0.84]], 24)
	for sd: float in [-1.0, 1.0]:
		b.tube(M("steel"), PackedVector3Array([Vector3(sd * 0.84, 1.06, -0.14), Vector3(sd * 1.02, 1.1, -0.12), Vector3(sd * 1.02, 1.1, 0.12), Vector3(sd * 0.84, 1.06, 0.14)]), 0.022, 6, 0.06)
	return up(b)


static func broth() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Broth"
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 0.004
	c.radial_segments = 32
	c.rings = 0
	c.cap_bottom = false
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = BROTH
	mi.material_override = m
	mi.scale = Vector3(0.8, 1, 0.8)
	return mi


## The long ladle, its bowl in the pot and its handle over the rim. It turns round the pot's middle.
static func ladle() -> MeshInstance3D:
	var b := kit(12)
	b.tube(M("timber"), PackedVector3Array([Vector3(0.32, 0.0, 0), Vector3(1.12, 0.62, 0)]), 0.024, 7)
	turned(b, "steel", [[0, -0.05], [0.07, -0.035], [0.1, 0.02, 1], [0.092, 0.022, 1], [0.06, -0.022], [0, -0.034]], 12, Transform3D(Basis(Vector3.FORWARD, 0.25), Vector3(0.3, -0.01, 0)))
	bar(b, Vector3(1.1, 0.605, 0), Vector3(1.17, 0.66, 0), 0.034, "timber2", 8)
	return up(b)


static func steam(amount: int, wide: float, size: float, tint: Color) -> CPUParticles3D:
	var st := CPUParticles3D.new()
	st.amount = amount
	st.lifetime = 3.6
	st.local_coords = true
	st.preprocess = 2.0
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	st.emission_box_extents = Vector3(wide, 0.02, wide)
	st.direction = Vector3.UP
	st.spread = 10.0
	st.gravity = Vector3(0.05, 0.18, 0)
	st.initial_velocity_min = 0.28
	st.initial_velocity_max = 0.55
	st.scale_amount_min = size * 0.6
	st.scale_amount_max = size
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	st.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	st.mesh = KitMesh.cached("soup_steam:" + tint.to_html(), func() -> Resource:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.5))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = gt
		m.albedo_color = tint
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.material = m
		return q) as Mesh
	st.visibility_range_end = 90.0
	return st


# --- The board -------------------------------------------------------------------------------------------

const BOARD_W: float = 1.5
const BOARD_H: float = 1.62
const BOARD_LEAN: float = -0.14
const SLOTS: Array[float] = [1.42, 1.19, 0.96, 0.73, 0.5]  # where each line starts, over the board's foot
const BOARD_FOOT: float = 0.28


## An A-frame with a slate in it. The writing is put on it by soup.gd (chalk_line).
static func board() -> Node3D:
	var root := Node3D.new()
	var b := kit(13)
	var lean := Basis(Vector3.RIGHT, BOARD_LEAN)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(b, O, lean, Vector3(sd * (BOARD_W * 0.5 + 0.04), 1.02, 0), Vector3(0.09, 2.08, 0.07), M("timber"), Vector3.ZERO, 0.015)
		b.rod(M("timber2"), Vector3(sd * 0.62, 1.85, -0.3), Vector3(sd * 0.72, 0.0, -0.78), 0.035, 6)
	TideProps.box(b, O, lean, Vector3(0, BOARD_FOOT + BOARD_H + 0.05, 0), Vector3(BOARD_W + 0.2, 0.1, 0.08), M("timber"), Vector3.ZERO, 0.015)
	TideProps.box(b, O, lean, Vector3(0, BOARD_FOOT - 0.05, 0.03), Vector3(BOARD_W + 0.16, 0.07, 0.16), M("timber"), Vector3.ZERO, 0.015)
	TideProps.box(b, O, lean, Vector3(0, BOARD_FOOT + BOARD_H * 0.5, -0.015), Vector3(BOARD_W + 0.02, BOARD_H, 0.03), M("dark"), Vector3.ZERO, 0.0)
	for k: int in 3:  # chalk ends and a rag on the ledge
		TideProps.pipe(b, O, lean, Vector3(0.3 + k * 0.1, BOARD_FOOT + 0.0, 0.07), Vector3(0.37 + k * 0.1, BOARD_FOOT + 0.0, 0.08), 0.012, M("cream"), 5)
	TideProps.box(b, O, lean, Vector3(-0.45, BOARD_FOOT + 0.01, 0.07), Vector3(0.2, 0.05, 0.1), M("#8c7f6b"), Vector3(0, 12, 4), 0.02)
	root.add_child(up(b))
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(BOARD_W, BOARD_H)
	face.mesh = q
	var m := ShaderMaterial.new()
	m.shader = SLATE
	face.material_override = m
	face.transform = Transform3D(lean, lean * Vector3(0, BOARD_FOOT + BOARD_H * 0.5, 0.004))
	root.add_child(face)
	return root


## A line in chalk on the slate, its top left at x, y (over the board's foot).
static func chalk_line(text: String, x: float, y: float, size: float, wide: float, tilt: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = size / 48.0
	l.outline_size = 0
	l.modulate = CHALK
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.width = wide / l.pixel_size
	l.line_spacing = -8.0
	l.visibility_range_end = 40.0
	var lean := Basis(Vector3.RIGHT, BOARD_LEAN)
	l.transform = Transform3D(lean * Basis(Vector3.BACK, tilt), lean * Vector3(x, BOARD_FOOT + y, 0.012))
	return l


## A tick in chalk before line `slot`.
static func tick(slot: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("soup:tick", func() -> Resource:
		var d := Food.Dish.new(3)
		d.add(KitMesh.sweep(PackedVector3Array([Vector3(-0.035, 0.005, 0), Vector3(-0.01, -0.03, 0), Vector3(0.05, 0.05, 0)]), 0.0075, 4), Transform3D.IDENTITY, Color("#e6e8dd"), Color("#f2f3ea"))
		return d.mesh()) as Mesh
	var lean := Basis(Vector3.RIGHT, BOARD_LEAN)
	mi.transform = Transform3D(lean, lean * Vector3(-BOARD_W * 0.5 + 0.075, BOARD_FOOT + SLOTS[slot] - 0.045, 0.01))
	return mi


# --- Bench, shelf, rack --------------------------------------------------------------------------------------

static func _legs(b: KitMesh.Builder, w: float, d: float, h: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			box(b, Vector3(sx * (w * 0.5 - 0.1), h * 0.5, sz * (d * 0.5 - 0.09)), Vector3(0.09, h, 0.09), "timber2", Vector3.ZERO, 0.012)
		box(b, Vector3(sx * (w * 0.5 - 0.1), h * 0.3, 0), Vector3(0.05, 0.08, d - 0.2), "timber2", Vector3.ZERO, 0.01)
	box(b, Vector3(0, h * 0.28, 0), Vector3(w - 0.14, 0.04, d - 0.1), "timber2", Vector3.ZERO, 0.01)


## The kitchen bench: three boards, a chopping block, a knife, tins and an old pot underneath.
static func bench() -> MeshInstance3D:
	var b := kit(14)
	_legs(b, 2.7, 0.75, 0.74)
	for k: int in 3:
		box(b, Vector3(0.01 * k, 0.76, (k - 1) * 0.25), Vector3(2.72 - 0.03 * k, 0.06, 0.235), "timber", Vector3.ZERO, 0.014)
	turned(b, COPPER, [[0.16, 0.24], [0.2, 0.27], [0.2, 0.44, 1], [0.185, 0.44, 1], [0.17, 0.28], [0, 0.27]], 16, Transform3D(B, Vector3(-0.7, 0, 0.02)))
	for k: int in 3:
		turned(b, ["#5a6b4c", "#c9b88f", "#8a3a2c"][k], [[0.1, 0.23], [0.1, 0.46, 1], [0.08, 0.48, 1], [0, 0.48]], 12, Transform3D(B, Vector3(0.35 + k * 0.27, 0, 0.05 * (k % 2))))
	return up(b)


static func bench_slot(id: String) -> Vector3:
	return Vector3(-1.12 + ["carrots", "onions", "water", "potatoes", "herring", "jar"].find(id) * 0.45, 0.79, 0.02)


## A long low sideboard for the spice jars, with a rail behind them.
static func shelf(jars: int) -> MeshInstance3D:
	var b := kit(15)
	var w: float = jars * JAR_GAP + 0.3
	_legs(b, w, 0.5, 0.84)
	box(b, Vector3(0, 0.87, 0), Vector3(w + 0.06, 0.055, 0.54), "timber", Vector3.ZERO, 0.014)
	box(b, Vector3(0, 1.0, -0.23), Vector3(w + 0.02, 0.2, 0.035), "timber", Vector3.ZERO, 0.01)
	box(b, Vector3(0, 0.98, 0), Vector3(0.05, 0.22, 0.44), "timber2", Vector3.ZERO, 0.01)  # baking left, soup right
	for sd: float in [-1.0, 1.0]:
		TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis.from_scale(Vector3(0.12, 0.05, 0.2)), Vector3(sd * (w * 0.5 - 0.02), 0.9, 0.0)))
	return up(b)


static func jar_at(k: int, of_n: int) -> Vector3:
	return Vector3((k - (of_n - 1) * 0.5) * JAR_GAP, 0.9, 0.03)


## A stone jar with its colour showing through a band of glass, a cork, a paper label.
static func jar(tint: Color) -> Node3D:
	var root := Node3D.new()
	var b := kit(16)
	turned(b, "#cdbfa4", [[0, 0], [0.11, 0], [0.12, 0.015, 1], [0.12, 0.05]], 14)
	turned(b, "#cdbfa4", [[0.12, 0.25], [0.12, 0.28], [0.085, 0.315], [0.085, 0.34, 1], [0.07, 0.342]], 14)
	turned(b, "#a57f4e", [[0.074, 0.33], [0.078, 0.385, 1], [0, 0.39]], 10)
	box(b, Vector3(0, 0.15, 0.118), Vector3(0.1, 0.075, 0.006), "#e9dfc4", Vector3.ZERO, 0.002)
	root.add_child(up(b))
	var d := Food.Dish.new(int(tint.h * 90.0) + 3)
	d.add(KitMesh.lathe(PackedVector3Array([Vector3(0.117, 0.05, 0), Vector3(0.117, 0.25, 0)]), 14), Transform3D.IDENTITY, tint.darkened(0.12), tint, 0.22)
	var fill := MeshInstance3D.new()
	fill.mesh = d.mesh()
	root.add_child(fill)
	return root


static func note() -> MeshInstance3D:
	var b := kit(17)
	bar(b, Vector3(0, -0.1, 0), Vector3(0, 1.3, 0), 0.04, "timber2", 6)
	box(b, Vector3(0, 1.12, 0.05), Vector3(0.36, 0.42, 0.02), "timber", Vector3.ZERO, 0.006)
	box(b, Vector3(0.005, 1.12, 0.065), Vector3(0.28, 0.33, 0.006), "#efe6cd", Vector3(-3, 0, 2.5), 0.002)
	for k: int in 5:
		box(b, Vector3(-0.01 + (0.02 if k == 4 else 0.0) * -1.5, 1.22 - k * 0.05, 0.072), Vector3(0.2 if k < 4 else 0.12, 0.008, 0.002), "#5b5348", Vector3(-3, 0, 2.5), 0.0)
	b.add(M("red"), KitMesh.bolt(0.016, 0.014), KitMesh.look_y(Vector3(0, 1.265, 0.07), Vector3.BACK))
	return up(b)


## The rack for the firewood: two ends, a slatted floor, a little roof with snow on it.
static func log_rack() -> Node3D:
	var root := Node3D.new()
	var b := kit(18)
	for sd: float in [-1.0, 1.0]:
		for z: float in [-0.4, 0.4]:
			box(b, Vector3(sd * 0.98, 0.75, z), Vector3(0.09, 1.55, 0.09), "timber2", Vector3.ZERO, 0.012)
		for y: float in [0.45, 0.95]:
			box(b, Vector3(sd * 0.98, y, 0), Vector3(0.05, 0.1, 0.8), "timber", Vector3.ZERO, 0.01)
	for z: float in [-0.3, 0.3]:
		box(b, Vector3(0, 0.07, z), Vector3(2.0, 0.09, 0.12), "timber2", Vector3.ZERO, 0.012)
	box(b, Vector3(0, 1.58, 0), Vector3(2.3, 0.05, 1.2), "#4c4039", Vector3(9, 0, 0), 0.015)
	TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis(Vector3.RIGHT, 0.157) * Basis.from_scale(Vector3(1.12, 0.12, 0.56)), Vector3(0, 1.64, 0)))
	# The chopping block beside it with the axe left in.
	turned(b, "timber2", [[0.27, 0], [0.25, 0.06], [0.24, 0.42, 1], [0.22, 0.44, 1], [0, 0.44]], 14, Transform3D(B, Vector3(1.55, 0, 0.35)))
	b.tube(M("timber"), PackedVector3Array([Vector3(1.52, 0.6, 0.38), Vector3(1.3, 0.86, 0.62), Vector3(1.18, 0.96, 0.74)]), 0.022, 6, 0.1)
	box(b, Vector3(1.56, 0.52, 0.34), Vector3(0.05, 0.2, 0.15), "steel", Vector3(35, 40, 0), 0.012)
	root.add_child(up(b))
	root.add_child(Food.node("logs"))
	return root


static func _lump() -> Mesh:
	return KitMesh.cached("soup:lump", func() -> Resource:
		var sp := SphereMesh.new()
		sp.radius = 1.0
		sp.height = 2.0
		sp.radial_segments = 16
		sp.rings = 8
		return sp) as Mesh


# --- The sources ------------------------------------------------------------------------------------------

const BED_W: float = 3.0


## The cook's cold frame: a timber box of black earth, the glass lid apart (bed_lid).
static func bed() -> MeshInstance3D:
	var b := kit(19)
	for q: Array in [[0.0, 0.62, 0.5, BED_W], [0.0, -0.62, 0.72, BED_W]]:
		box(b, Vector3(q[0], float(q[2]) * 0.5, q[1]), Vector3(q[3], q[2], 0.09), "timber2", Vector3.ZERO, 0.015)
	for sd: float in [-1.0, 1.0]:
		box(b, Vector3(sd * (BED_W * 0.5 - 0.045), 0.25, 0), Vector3(0.09, 0.5, 1.16), "timber2", Vector3.ZERO, 0.015)
		box(b, Vector3(sd * (BED_W * 0.5 - 0.045), 0.52, -0.08), Vector3(0.09, 0.2, 1.16), "timber2", Vector3(10.0, 0, 0), 0.015)
	box(b, Vector3(0, 0.3, 0), Vector3(BED_W - 0.14, 0.12, 1.14), "soil", Vector3.ZERO, 0.0)
	for k: int in 9:  # hilled earth
		TideProps.add_mesh(b, M("soil"), _lump(), Transform3D(Basis.from_scale(Vector3(0.21, 0.07, 0.4)), Vector3(-1.2 + k * 0.3, 0.35, 0.02 * (k % 2))))
	bar(b, Vector3(1.36, 0.1, -0.75), Vector3(1.36, 0.95, -0.75), 0.05, COPPER, 8)  # the warm pipe from the hall's stove
	bar(b, Vector3(-1.36, 0.12, -0.75), Vector3(1.36, 0.12, -0.75), 0.05, COPPER, 8)
	return up(b)


## Hinged along its back edge, which is its origin: rotation.x opens it.
static func bed_lid() -> Node3D:
	var root := Node3D.new()
	var b := kit(20)
	for x: float in [-BED_W * 0.5 + 0.04, -0.5, 0.5, BED_W * 0.5 - 0.04]:
		box(b, Vector3(x, 0.03, 0.65), Vector3(0.07, 0.05, 1.32), "cream", Vector3.ZERO, 0.01)
	for z: float in [0.03, 1.28]:
		box(b, Vector3(0, 0.03, z), Vector3(BED_W, 0.05, 0.08), "cream", Vector3.ZERO, 0.01)
	bar(b, Vector3(-0.12, 0.08, 1.3), Vector3(0.12, 0.08, 1.3), 0.02, "steel", 6)
	root.add_child(up(b))
	var pane := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(BED_W - 0.1, 0.015, 1.24)
	pane.mesh = q
	pane.position = Vector3(0, 0.03, 0.65)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.9, 0.94, 0.34)
	m.roughness = 0.12
	m.metallic_specular = 0.6
	pane.material_override = m
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)
	return root


static func carrot_at(k: int) -> Vector3:
	return Vector3(-1.0 + k * 1.0, 0.42, 0.08)


## The gallows post the onions hang from; its arm ends at x = 0.75, y = 2.12.
static func onion_post() -> MeshInstance3D:
	var b := kit(21)
	bar(b, Vector3(0, -0.2, 0), Vector3(0, 2.35, 0), 0.075, "timber2", 8)
	bar(b, Vector3(-0.15, 2.18, 0), Vector3(0.86, 2.18, 0), 0.05, "timber2", 7)
	bar(b, Vector3(0, 1.72, 0), Vector3(0.42, 2.16, 0), 0.035, "timber2", 6)
	bar(b, Vector3(0.75, 2.05, 0), Vector3(0.75, 2.16, 0), 0.018, "steel", 6)
	TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis.from_scale(Vector3(0.13, 0.08, 0.13)), Vector3(0, 2.38, 0)))
	TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis.from_scale(Vector3(0.36, 0.05, 0.06)), Vector3(0.45, 2.24, 0)))
	for k: int in 6:
		var a: float = TAU * k / 6.0
		box(b, Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), Vector3(0.2, 0.18, 0.16), "#7b756c", Vector3(0, -rad_to_deg(a), 0), 0.05)
	return up(b)


## A hand pump on a stone, its spout toward +z; the handle is apart (pump_handle).
static func pump() -> MeshInstance3D:
	var b := kit(22)
	box(b, Vector3(0, 0.08, 0.1), Vector3(1.0, 0.24, 1.3), "#7b756c", Vector3.ZERO, 0.06)
	turned(b, "#3f5f58", [[0.2, 0.2], [0.2, 0.25, 1], [0.12, 0.29], [0.115, 1.0], [0.15, 1.04, 1], [0.15, 1.1, 1], [0.12, 1.16], [0.05, 1.24], [0, 1.25]], 16)
	b.tube(M("#3f5f58"), PackedVector3Array([Vector3(0, 0.92, 0.05), Vector3(0, 0.95, 0.42), Vector3(0, 0.8, 0.46)]), 0.05, 9, 0.1)
	turned(b, "steel", [[0.055, -0.02], [0.068, 0, 1], [0.055, 0.02]], 10, Transform3D(B, Vector3(0, 0.8, 0.46)))
	for sd: float in [-1.0, 1.0]:
		box(b, Vector3(sd * 0.05, 1.28, -0.1), Vector3(0.025, 0.22, 0.1), "steel", Vector3.ZERO, 0.008)
	bar(b, Vector3(-0.09, 1.34, -0.1), Vector3(0.09, 1.34, -0.1), 0.018, "steel", 6)
	return up(b)


## Turns about its pin, its long end toward -z and down.
static func pump_handle() -> MeshInstance3D:
	var b := kit(23)
	b.tube(M("steel"), PackedVector3Array([Vector3(0, -0.02, 0.14), Vector3(0, 0, 0), Vector3(0, -0.12, -0.45), Vector3(0, -0.42, -0.72)]), 0.022, 6, 0.12)
	bar(b, Vector3(0, -0.4, -0.7), Vector3(0, -0.55, -0.81), 0.034, "timber", 8)
	return up(b)


static func bucket() -> Node3D:
	var root := Node3D.new()
	var b := kit(24)
	turned(b, "timber", [[0.17, 0], [0.18, 0.02], [0.23, 0.34, 1], [0.205, 0.342, 1], [0.165, 0.05], [0, 0.05]], 16)
	for y: float in [0.08, 0.26]:
		turned(b, "steel", [[0.182 + y * 0.147, y - 0.02], [0.192 + y * 0.147, y, 1], [0.184 + y * 0.147, y + 0.02]], 16)
	b.tube(M("steel"), PackedVector3Array([Vector3(-0.225, 0.31, 0), Vector3(-0.2, 0.46, 0), Vector3(0, 0.57, 0), Vector3(0.2, 0.46, 0), Vector3(0.225, 0.31, 0)]), 0.01, 5, 0.1)
	root.add_child(up(b))
	var w := MeshInstance3D.new()
	w.name = "Water"
	var c := CylinderMesh.new()
	c.top_radius = 0.2
	c.bottom_radius = 0.19
	c.height = 0.01
	c.radial_segments = 16
	c.rings = 0
	w.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.33, 0.4)
	m.roughness = 0.08
	m.metallic_specular = 0.7
	w.material_override = m
	root.add_child(w)
	fill(root, 0.0)
	return root


static func fill(pail: Node3D, k: float) -> void:
	var w := pail.get_node("Water") as Node3D
	w.visible = k > 0.01
	w.position.y = lerpf(0.06, 0.29, k)
	w.scale = Vector3.ONE * lerpf(0.86, 1.05, k) * Vector3(1, 0, 1) + Vector3(0, 1, 0)


## A small smokehouse: boards gone brown, a shingle roof, a dark inside. The door is apart.
static func smokehouse() -> MeshInstance3D:
	var b := kit(25)
	box(b, Vector3(0, 0.1, 0), Vector3(1.5, 0.3, 1.2), "#7b756c", Vector3.ZERO, 0.06)
	for sd: float in [-1.0, 1.0]:
		for k: int in 4:
			box(b, Vector3(sd * 0.62, 1.16, -0.36 + k * 0.24), Vector3(0.06, 1.84 + 0.03 * (k % 2), 0.225), "timber2" if k % 2 else "#5b4430", Vector3.ZERO, 0.012)
		box(b, Vector3(sd * 0.6, 1.16, 0.47), Vector3(0.1, 1.86, 0.08), "timber", Vector3.ZERO, 0.012)
	for k: int in 5:
		box(b, Vector3(-0.5 + k * 0.25, 1.16, -0.46), Vector3(0.24, 1.84, 0.05), "timber2" if k % 2 else "#5b4430", Vector3.ZERO, 0.01)
	box(b, Vector3(0, 1.16, -0.42), Vector3(1.16, 1.78, 0.03), "#1d1714", Vector3.ZERO, 0.0)
	box(b, Vector3(0, 2.05, 0.47), Vector3(1.3, 0.12, 0.08), "timber", Vector3.ZERO, 0.012)
	for sd: float in [-1.0, 1.0]:
		box(b, Vector3(sd * 0.43, 2.3, 0), Vector3(1.02, 0.06, 1.36), "#4c4039", Vector3(0, 0, sd * -33.0), 0.015)
		TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis(Vector3.BACK, sd * -0.576) * Basis.from_scale(Vector3(0.44, 0.09, 0.6)), Vector3(sd * 0.4, 2.36, 0)))
	TideProps.add_mesh(b, M("#5b4430"), _prism(), Transform3D(Basis.from_scale(Vector3(1.24, 0.42, 0.06)), Vector3(0, 2.3, 0.44)))
	TideProps.add_mesh(b, M("#5b4430"), _prism(), Transform3D(Basis.from_scale(Vector3(1.24, 0.42, 0.06)), Vector3(0, 2.3, -0.46)))
	bar(b, Vector3(0.2, 2.35, -0.1), Vector3(0.2, 2.95, -0.1), 0.08, "dark", 10)
	for z: float in [-0.1, 0.2]:
		bar(b, Vector3(-0.6, 1.86, z), Vector3(0.6, 1.86, z), 0.016, "timber", 5)
	turned(b, "dark", [[0.2, 0.25], [0.26, 0.42, 1], [0.24, 0.42, 1], [0.18, 0.3], [0, 0.3]], 12)
	return up(b)


static func _prism() -> Mesh:
	return KitMesh.cached("soup:prism", func() -> Resource:
		var p := PrismMesh.new()
		p.size = Vector3.ONE
		return p) as Mesh


## Hinged at its left edge (the origin), closed along +x.
static func smoke_door() -> MeshInstance3D:
	var b := kit(26)
	for k: int in 4:
		box(b, Vector3(0.14 + k * 0.275, 0.86, 0), Vector3(0.265, 1.7, 0.045), "timber" if k % 2 else "#7a5a3c", Vector3.ZERO, 0.012)
	for y: float in [0.3, 1.42]:
		box(b, Vector3(0.55, y, 0.035), Vector3(1.02, 0.11, 0.03), "timber2", Vector3.ZERO, 0.01)
		bar(b, Vector3(0.0, y - 0.05, 0.03), Vector3(0.0, y + 0.05, 0.03), 0.022, "steel", 6)
	bar(b, Vector3(0.98, 0.8, 0.07), Vector3(0.98, 1.0, 0.07), 0.018, "steel", 6)
	return up(b)


# --- The table ----------------------------------------------------------------------------------------------

const TABLE_L: float = 5.0


static func table() -> MeshInstance3D:
	var b := kit(27)
	for k: int in 3:
		box(b, Vector3(0.03 * (k % 2), 0.76, (k - 1) * 0.29), Vector3(TABLE_L - 0.04 * k, 0.065, 0.28), "timber", Vector3.ZERO, 0.015)
	for x: float in [-1.9, 0.0, 1.9]:
		for sd: float in [-1.0, 1.0]:
			box(b, Vector3(x, 0.37, sd * 0.26), Vector3(0.09, 0.82, 0.09), "timber2", Vector3(sd * -14.0, 0, 0), 0.012)
		box(b, Vector3(x, 0.68, 0), Vector3(0.08, 0.09, 0.74), "timber2", Vector3.ZERO, 0.01)
	for sd: float in [-1.0, 1.0]:
		box(b, Vector3(0, 0.45, sd * 0.85), Vector3(TABLE_L - 0.1, 0.06, 0.32), "timber", Vector3.ZERO, 0.015)
		for x: float in [-2.0, 0.0, 2.0]:
			box(b, Vector3(x, 0.21, sd * 0.85), Vector3(0.09, 0.44, 0.26), "timber2", Vector3.ZERO, 0.012)
		TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis.from_scale(Vector3(0.7, 0.05, 0.15)), Vector3(sd * 1.4, 0.48, sd * -0.85)))
	return up(b)


## What was scratched into the table top: pale strokes, a fish, a sprig, a row of tally marks.
static func scratches() -> MeshInstance3D:
	var d := Food.Dish.new(9)
	var pale := Color("#d9bd8c")
	var strokes: Array = []
	for row: int in 3:
		var x: float = -0.62
		while x < (0.5 if row < 2 else 0.1):
			var w: float = d.rng.randf_range(0.05, 0.16)
			var pts: Array = []
			for j: int in int(w / 0.02):
				pts.append(Vector2(x + j * 0.02, -0.14 + row * 0.1 + (0.018 if j % 2 else -0.018) * d.rng.randf_range(0.5, 1.2)))
			if pts.size() > 1:
				strokes.append(pts)
			x += w + 0.045
	strokes.append([Vector2(0.7, 0.1), Vector2(0.72, -0.02), Vector2(0.76, -0.14)])  # a sprig
	for k: int in 4:
		for sd: float in [-1.0, 1.0]:
			strokes.append([Vector2(0.705 + k * 0.014, 0.05 - k * 0.05), Vector2(0.705 + k * 0.014 + sd * 0.06, 0.01 - k * 0.055)])
	for s: Array in strokes:
		var line := PackedVector3Array()
		for p: Vector2 in s:
			line.append(Vector3(p.x, 0.7935, p.y))
		d.add(KitMesh.sweep(line, 0.0045, 3), Transform3D.IDENTITY, pale, pale)
	var mi := MeshInstance3D.new()
	mi.mesh = d.mesh()
	return mi


## A third of the snow on the table.
static func table_snow(k: int) -> MeshInstance3D:
	var b := kit(28 + k)
	for j: int in 4:
		TideProps.add_mesh(b, M("snow"), _lump(), Transform3D(Basis(Vector3.UP, j * 1.3) * Basis.from_scale(Vector3(0.5 + 0.06 * (j % 2), 0.15 + 0.03 * ((j + k) % 3), 0.42)), Vector3(-0.55 + j * 0.37, 0.79, 0.05 * sin(j * 4.0 + k))))
	return up(b)


## Spoons, cups, a jug: what stands between the bowls.
static func laid() -> Node3D:
	var root := Node3D.new()
	var b := kit(31)
	for k: int in 10:
		var p: Vector3 = seat(k)
		var sd: float = signf(p.z)
		b.rod(M("steel"), p + Vector3(0.23, 0.012, sd * 0.07), p + Vector3(0.23, 0.012, sd * -0.08), 0.007, 4)
		turned(b, "steel", [[0, 0.004], [0.022, 0.008, 1], [0, 0.012]], 8, Transform3D(Basis.from_scale(Vector3(1, 1, 1.4)), p + Vector3(0.23, 0.004, sd * -0.1)))
		turned(b, ["#5d7d86", "#b06a3e", "cream"][k % 3], [[0.04, 0], [0.048, 0.01], [0.046, 0.1, 1], [0.038, 0.1, 1], [0.036, 0.03], [0, 0.03]], 12, Transform3D(B, p + Vector3(-0.24, 0, sd * -0.12)))
	turned(b, "#5d7d86", [[0.08, 0], [0.12, 0.08], [0.11, 0.17], [0.065, 0.25], [0.08, 0.31, 1], [0.068, 0.31, 1], [0.05, 0.24], [0, 0.2]], 16, Transform3D(B, Vector3(1.0, 0.793, 0)))
	b.tube(M("#5d7d86"), PackedVector3Array([Vector3(1.075, 1.06, 0), Vector3(1.17, 1.02, 0), Vector3(1.11, 0.88, 0)]), 0.014, 6, 0.06)
	for x: float in [-1.45, 1.75]:  # two storm lanterns
		var f := Transform3D(B, Vector3(x, 0.793, 0))
		turned(b, "dark", [[0.09, 0], [0.09, 0.03, 1], [0.06, 0.045], [0, 0.045]], 12, f)
		turned(b, "dark", [[0.065, 0.24], [0.08, 0.26, 1], [0.03, 0.32], [0, 0.325]], 12, f)
		turned(b, "lamp_warm", [[0.05, 0.05], [0.068, 0.12], [0.055, 0.24]], 12, f)
		for j: int in 3:
			var a: float = TAU * j / 3.0
			b.rod(M("dark"), f * Vector3(cos(a) * 0.075, 0.03, sin(a) * 0.075), f * Vector3(cos(a) * 0.072, 0.26, sin(a) * 0.072), 0.006, 4)
	root.add_child(up(b))
	for x: float in [-0.35, 2.15]:
		var bread := Food.node("loaf")
		bread.position = Vector3(x, 0.793, 0)
		bread.rotation.y = 0.3 if x > 0.0 else -0.2
		root.add_child(bread)
	return root


static func seat(k: int) -> Vector3:
	return Vector3(-2.0 + (k / 2) * 1.0, 0.793, 0.27 if k % 2 == 0 else -0.27)


## The rope on the hall's dinner bell, from its clapper down.
static func bell_rope() -> MeshInstance3D:
	var d := Food.Dish.new(12)
	d.add(KitMesh.sweep(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.015, -0.5, 0.01), Vector3(-0.01, -1.05, 0)]), 0.014, 6), Transform3D.IDENTITY, Color("#a08555"), Color("#c0a570"), 0.2)
	d.add(KitMesh.lathe(PackedVector3Array([Vector3(0, -1.16, 0), Vector3(0.03, -1.13, 0), Vector3(0.036, -1.08, 0), Vector3(0.018, -1.02, 0)]), 8), Transform3D.IDENTITY, Color("#8c3b2c"), Color("#b04a35"), 0.1)
	var mi := MeshInstance3D.new()
	mi.mesh = d.mesh()
	return mi
