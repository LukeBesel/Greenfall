extends RefCounted
## What Relay Ridge's memo job puts up (memos.gd): three small dishes with a gauge, the receiver by the
## hut, the lamp lines on their cables, and the relay's own dish behind the hut. Merged kit meshes, one for
## each part that moves.

const DISH_R: float = 1.45
const PIVOT_H: float = 2.55
const GAUGE := Vector3(0, 1.32, 0.62)
const GAUGE_SWING: float = 1.15  # radians either side of upright
const SKY_R: float = 2.9
const SKY_H: float = 6.2
const SCREEN := Vector3(0, 2.06, 0.12)
const SCREEN_LEAN: float = -0.2
const SCALE_W: float = 1.7  # the dial's strip, end to end
const STRIP := Vector3(0, 1.17, 0.5)
const MONO := "res://ui/fonts/AnonymousPro-Bold.ttf"
const LAMP_SHADER := preload("res://planet/planets/rime/jobs/memos_lamps.gdshader")


static func _m(key: String) -> String:
	return TideProps.m(null, key)


static func _kit(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "restored")  # somebody kept these going


static func _done(b: KitMesh.Builder, name_: String, far: float = 170.0) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = name_
	mi.visibility_range_end = far
	return mi


## A bowl whose middle is the origin and whose open side looks along +y.
static func _bowl(b: KitMesh.Builder, radius: float) -> void:
	var back := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-55.0)), Vector3(0, radius * 0.15, 0)).affine_inverse()
	KitProps.dish(b, back, radius, "repaired", false)
	b.cyl(_m("dark"), radius * 0.2, radius * 0.22, Transform3D(Basis(), Vector3(0, -radius * 0.2, 0)), 0.02, 14)


## {"root", "head" (turns), "bowl" (tilts), "needle", "plate" (its figures)}. Lumi stands at +z.
static func dish(k: int) -> Dictionary:
	var o := Vector3.ZERO
	var bs := Basis()
	var b := _kit(40 + k)
	TideProps.box(b, o, bs, Vector3(0, 0.03, 0), Vector3(1.9, 0.6, 1.9), _m("concrete"), Vector3.ZERO, 0.07)
	TideProps.pipe(b, o, bs, Vector3(0, 0.3, 0), Vector3(0, 0.39, 0), 0.52, _m("steel"), 18)
	TideProps.pipe(b, o, bs, Vector3(0, 0.3, 0), Vector3(0, 1.72, 0), 0.27, _m("accent"), 16)
	TideProps.pipe(b, o, bs, Vector3(0, 1.66, 0), Vector3(0, 1.78, 0), 0.4, _m("dark"), 18)
	for i: int in 6:
		var a: float = TAU * i / 6.0
		TideProps.pipe(b, o, bs, Vector3(cos(a) * 0.42, 0.37, sin(a) * 0.42), Vector3(cos(a) * 0.42, 0.44, sin(a) * 0.42), 0.045, _m("dark"), 6)
	# The gauge box, its white face with a green end to the scale, and the figures' plate under it.
	TideProps.box(b, o, bs, Vector3(0, 1.2, 0.42), Vector3(0.86, 0.96, 0.3), _m("orange"), Vector3.ZERO, 0.06)
	TideProps.box(b, o, bs, Vector3(0, 1.38, 0.575), Vector3(0.74, 0.5, 0.03), _m("#eef1ec"), Vector3.ZERO, 0.015)
	for i: int in 11:
		var a: float = lerpf(GAUGE_SWING, -GAUGE_SWING, i / 10.0) + PI * 0.5
		var dir := Vector3(cos(a), sin(a), 0)
		var hub := GAUGE + Vector3(0, -0.12, -0.02)
		b.rod("trim:green" if i >= 9 else _m("dark"), hub + dir * 0.23, hub + dir * (0.31 if i >= 9 or i % 5 == 0 else 0.28), 0.018 if i >= 9 else 0.009, 5)
	TideProps.box(b, o, bs, Vector3(0, 0.92, 0.58), Vector3(0.74, 0.24, 0.03), _m("dark"), Vector3.ZERO, 0.015)
	for sd: float in [-1.0, 1.0]:  # the two grips Lumi takes hold of
		b.rod(_m("steel"), Vector3(sd * 0.43, 1.3, 0.42), Vector3(sd * 0.62, 1.3, 0.42), 0.035, 6)
		b.rod(_m("dark_rubber"), Vector3(sd * 0.62, 1.3, 0.38), Vector3(sd * 0.62, 1.3, 0.78), 0.05, 8)
	TideProps.decal(b, o, bs, Vector3(0, 0.18, 0.96), Vector3.BACK, 0.27, 0.27, "num_0%d" % (k + 1))
	b.add(_m("snow"), KitMesh.bevel_box(Vector3(0.8, 0.09, 0.3), 0.04, 2), Transform3D(Basis(), Vector3(0, 1.71, 0.4)))
	var root := Node3D.new()
	root.name = "Dish%d" % k
	root.add_child(_done(b, "Foot"))
	TideProps.solid_cyl(root, o, bs, Vector3.ZERO, Vector3(0, 3.0, 0), 0.72)

	var h := _kit(50)
	TideProps.pipe(h, o, bs, Vector3(0, 1.78, 0), Vector3(0, 1.96, 0), 0.33, _m("steel"), 16)
	TideProps.box(h, o, bs, Vector3(0, 2.02, -0.02), Vector3(0.96, 0.14, 0.3), _m("accent"), Vector3.ZERO, 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(h, o, bs, Vector3(sd * 0.42, 2.3, 0), Vector3(0.1, 0.66, 0.26), _m("accent"), Vector3.ZERO, 0.03)
	h.rod(_m("dark"), Vector3(-0.52, PIVOT_H, 0), Vector3(0.52, PIVOT_H, 0), 0.07, 10)
	var head := Node3D.new()
	head.name = "Head"
	root.add_child(head)
	head.add_child(_done(h, "Yoke"))
	var w := _kit(51)
	_bowl(w, DISH_R)
	var bowl := Node3D.new()
	bowl.name = "Bowl"
	head.add_child(bowl)
	bowl.position.y = PIVOT_H
	var shell := _done(w, "Shell")
	shell.position.y = 0.36  # the pin goes through behind the bowl
	bowl.add_child(shell)

	var n := _kit(52)
	n.rod(_m("red"), Vector3(0, -0.03, 0), Vector3(0, 0.27, 0), 0.016, 6)
	n.cyl(_m("dark"), 0.04, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.006, 12)
	var needle := _done(n, "Needle", 40.0)
	root.add_child(needle)
	needle.position = GAUGE + Vector3(0, -0.12, 0.0)
	var plate := words(0.00096, Color(0.96, 0.86, 0.62))
	root.add_child(plate)
	plate.position = Vector3(0, 0.92, 0.602)
	return {"root": root, "head": head, "bowl": bowl, "needle": needle, "plate": plate}


## Lettering of the machines: plain type, lit from inside.
static func words(pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	var type := FontVariation.new()
	type.base_font = load(MONO)
	type.fallbacks = [ThemeDB.fallback_font]
	l.font = type
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.visibility_range_end = 45.0
	return l


## The receiver: a steel desk with a sloped front, the channel strip and its knob, the screen under a
## hood, four lamps for the memos. {"root", "screen" (Label3D), "top" (Label3D), "hand" (on the strip),
## "knob", "lamps" (ShaderMaterial)}.
static func receiver() -> Dictionary:
	var o := Vector3.ZERO
	var bs := Basis()
	var b := _kit(61)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.3, 0.3]:
			b.rod(_m("steel"), Vector3(x, -0.5, z), Vector3(x, 0.5, z), 0.05, 6)
	TideProps.box(b, o, bs, Vector3(0, 0.68, 0), Vector3(2.3, 0.62, 0.84), _m("accent"), Vector3.ZERO, 0.06)
	TideProps.box(b, o, bs, Vector3(0, 0.68, 0.43), Vector3(1.9, 0.36, 0.03), _m("dark"), Vector3.ZERO, 0.01)
	for i: int in 9:
		TideProps.box(b, o, bs, Vector3(-0.8 + i * 0.2, 0.68, 0.45), Vector3(0.05, 0.28, 0.02), _m("steel"), Vector3.ZERO, 0.005)
	# The strip with its marks, a sloped panel; the screen's case behind it.
	var slope := Basis(Vector3.RIGHT, -0.75)
	b.box(_m("main"), Vector3(2.2, 0.56, 0.1), Transform3D(slope, STRIP + Vector3(0, -0.06, -0.06)), 0.03)
	for i: int in 21:
		var at := STRIP + slope * Vector3((i / 20.0 - 0.5) * SCALE_W, 0.045 if i % 5 else 0.03, 0.018)
		b.box(_m("cream"), Vector3(0.012, 0.05 if i % 5 else 0.09, 0.008), Transform3D(slope, at), 0.002)
	TideProps.box(b, o, bs, Vector3(0, 1.32, -0.12), Vector3(2.0, 0.7, 0.5), _m("accent"), Vector3.ZERO, 0.05)
	var lean := Basis(Vector3.RIGHT, SCREEN_LEAN)
	b.box(_m("orange"), Vector3(2.3, 1.32, 0.34), Transform3D(lean, SCREEN + lean * Vector3(0, 0, -0.2)), 0.07)
	b.box(_m("dark"), Vector3(2.12, 1.14, 0.04), Transform3D(lean, SCREEN + lean * Vector3(0, 0, -0.03)), 0.02)
	b.box(_m("steel"), Vector3(2.44, 0.07, 0.74), Transform3D(lean, SCREEN + lean * Vector3(0, 0.71, 0.0)), 0.02)
	b.add(_m("snow"), KitMesh.bevel_box(Vector3(2.36, 0.16, 0.66), 0.075, 2), Transform3D(lean, SCREEN + lean * Vector3(0, 0.81, -0.02)))
	for x: float in [-0.75, 0.75]:
		b.rod(_m("steel"), Vector3(x, 1.0, -0.34), Vector3(x, 2.3, -0.42), 0.05, 6)
	b.rod(_m("dark"), Vector3(1.05, 0.7, -0.35), Vector3(1.25, -0.2, -0.35), 0.05, 6)
	var root := Node3D.new()
	root.name = "Receiver"
	root.add_child(_done(b, "Desk", 120.0))
	TideProps.solid_box(root, o, bs, Vector3(0, 1.3, 0), Vector3(2.3, 2.8, 0.9))

	# Dark glass over the screen and the strip: the kit's paints wear and rust, and words need calm behind.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.015, 0.035, 0.04)
	glass.roughness = 0.35
	glass.metallic_specular = 0.25
	for part: Array in [[Vector2(1.98, 1.0), Transform3D(lean, SCREEN + lean * Vector3(0, 0, 0.008))], [Vector2(SCALE_W + 0.2, 0.2), Transform3D(slope, STRIP + slope * Vector3(0, 0, 0.01))]]:
		var quad := QuadMesh.new()
		quad.size = part[0]
		var pane := MeshInstance3D.new()
		pane.mesh = quad
		pane.material_override = glass
		pane.transform = part[1]
		pane.visibility_range_end = 120.0
		root.add_child(pane)
	var n := _kit(62)
	n.box("trim:#ffb25a", Vector3(0.022, 0.17, 0.02), Transform3D(slope, Vector3.ZERO), 0.004)
	var hand := _done(n, "Hand", 45.0)
	root.add_child(hand)
	var d := _kit(63)
	d.cyl(_m("dark"), 0.12, 0.08, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.02, 18)
	d.box(_m("cream"), Vector3(0.02, 0.1, 0.02), Transform3D(Basis(), Vector3(0, 0.055, 0.045)), 0.004)
	var knob_at := Node3D.new()
	root.add_child(knob_at)
	knob_at.transform = Transform3D(slope, STRIP + slope * Vector3(0, -0.21, 0.02))
	var knob := _done(d, "Knob", 45.0)
	knob_at.add_child(knob)
	var face := Node3D.new()
	face.transform = Transform3D(lean, SCREEN + lean * Vector3(0, 0, 0.016))
	root.add_child(face)
	var top := words(0.0014, Color(0.95, 0.75, 0.45))
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.position = Vector3(-0.92, 0.41, 0)
	face.add_child(top)
	var screen := words(0.00192, Color(0.72, 0.93, 0.86))
	screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	screen.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	screen.line_spacing = 6.0
	screen.position = Vector3(-0.92, 0.32, 0)
	face.add_child(screen)
	var at: Array[Transform3D] = []
	for i: int in 4:
		at.append(Transform3D(slope, STRIP + slope * Vector3(-0.86 + i * 0.12, -0.22, 0.02)).scaled_local(Vector3.ONE * 0.6))
	var lamps := lamp_row(at)
	root.add_child(lamps)
	return {"root": root, "screen": screen, "top": top, "hand": hand, "knob": knob, "lamps": lamps.material_override}


static func strip_at(channel: float) -> Vector3:
	return STRIP + Basis(Vector3.RIGHT, -0.75) * Vector3((channel / 100.0 - 0.5) * SCALE_W, 0, 0.03)


## Small round lamps in one draw; the material's "lit" (0 to 1) says how many of them burn, from the first.
static func lamp_row(at: Array[Transform3D]) -> MultiMeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.15
	ball.radial_segments = 10
	ball.rings = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = ball
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, Color((i + 0.5) / at.size(), 0, 0))
	var out := MultiMeshInstance3D.new()
	out.name = "Lamps"
	out.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = LAMP_SHADER
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = 200.0
	return out


## The cable on the snow through `path` (in the space of the node it goes under) with a short stake for
## each lamp in `at`.
static func cable(path: PackedVector3Array, at: Array[Transform3D]) -> MeshInstance3D:
	var b := _kit(70)
	for i: int in path.size() - 1:
		b.rod(_m("dark_rubber"), path[i], path[i + 1], 0.045, 5)
	for t: Transform3D in at:
		b.rod(_m("timber2"), t * Vector3(0, -0.75, 0), t * Vector3(0, -0.05, 0), 0.03, 5)
	return _done(b, "Cable", 140.0)


## The relay's own dish on its frame. {"root", "head", "bowl", "lamp" (StandardMaterial3D)}; `down`: how far
## the legs go on under its foot.
static func sky_dish(down: float) -> Dictionary:
	var o := Vector3.ZERO
	var bs := Basis()
	var b := _kit(81)
	TideProps.tower(b, o, bs, Vector3.ZERO, -down, SKY_H - 1.7, 1.75, 0.95, 4, _m("accent"), 0.1, 1.7, PI * 0.25)
	for i: int in 4:
		var a: float = TAU * i / 4.0 + PI * 0.25
		TideProps.box(b, o, bs, Vector3(cos(a) * 1.75, 0.1, sin(a) * 1.75), Vector3(0.7, 0.7, 0.7), _m("concrete"), Vector3.ZERO, 0.05)
	TideProps.box(b, o, bs, Vector3(0, SKY_H - 1.65, 0), Vector3(2.0, 0.16, 2.0), _m("steel"), Vector3.ZERO, 0.03)
	TideProps.ladder(b, o, bs, Vector3(-1.25, 0.0, 0), Vector3(-0.85, SKY_H - 1.65, 0), 0.5, Vector3(-1, 0, 0), _m("steel"))
	var root := Node3D.new()
	root.name = "SkyDish"
	root.add_child(_done(b, "Frame", 320.0))
	TideProps.solid_cyl(root, o, bs, Vector3(0, -1.0, 0), Vector3(0, SKY_H, 0), 1.6)
	var h := _kit(82)
	TideProps.pipe(h, o, bs, Vector3(0, SKY_H - 1.57, 0), Vector3(0, SKY_H - 1.2, 0), 0.62, _m("dark"), 18)
	TideProps.box(h, o, bs, Vector3(0, SKY_H - 1.1, 0), Vector3(1.9, 0.24, 0.6), _m("orange"), Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(h, o, bs, Vector3(sd * 0.85, SKY_H - 0.5, 0), Vector3(0.18, 1.2, 0.5), _m("orange"), Vector3.ZERO, 0.05)
	h.rod(_m("dark"), Vector3(-1.05, SKY_H, 0), Vector3(1.05, SKY_H, 0), 0.13, 12)
	var head := Node3D.new()
	head.name = "Head"
	root.add_child(head)
	head.add_child(_done(h, "Yoke", 320.0))
	var w := _kit(83)
	_bowl(w, SKY_R)
	var bowl := Node3D.new()
	bowl.name = "Bowl"
	head.add_child(bowl)
	bowl.position.y = SKY_H
	var shell := _done(w, "Shell", 420.0)
	shell.position.y = 0.72
	bowl.add_child(shell)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission_energy_multiplier = 1.6
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	ball.radial_segments = 12
	ball.rings = 6
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	lamp.mesh = ball
	lamp.material_override = glow
	lamp.position = Vector3(0, SKY_R * 0.74, 0)
	shell.add_child(lamp)
	return {"root": root, "head": head, "bowl": bowl, "lamp": glow}
