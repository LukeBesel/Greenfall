extends RefCounted
## The storm board at the Pan Light's foot (wind_board.gd): a harbour's old storm-warning board.
## board(): what never moves; flap(), needle(), cone(): what does, placed by the frames below.
## y = 0 is the deck, +Z the front.

const Chart := preload("res://planet/planets/tidewell/wind_chart.gd")
const TIMBER := "paint:#7a624a"
const TIMBER_DARK := "paint:#51402f"
const SHINGLE := "paint:#57564f"
const SHINGLE_DARK := "paint:#454540"
const BRASS := "paint:#b08a45"
const IRON := "dark_steel"
const CREAM := "paint:#d9cba8"
const SEA := "paint:#5b8d94"
const SEA_DEEP := "paint:#4a7780"
const LAND := "paint:#c7b27c"
const RED := "paint:#b23a2c"
const GREEN := "paint:#3f8a55"
const CANVAS := "paint:#25282b"
const ROPE := "paint:#a08a60"
const BLUE := "paint:#2f5f86"

const FAR_M: float = 180.0
const TEXT_FAR_M: float = 26.0
## The painted chart: its middle and half its size.
const CHART_AT := Vector3(-0.3, 1.34, 0.075)
const CHART_HALF := Vector2(0.76, 0.5)
const DIAL_AT := Vector3(0.79, 1.5, 0.1)
const YARD_Y: float = 4.05
const YARD_Z: float = -0.02
const MAST_Z: float = -0.25
const CONES: int = 5
const CONE_LOW: float = 2.98
const CONE_HIGH: float = 3.5
const HOOK := Vector3(1.6, 1.78, 0.06)
const SIGN_AT := Vector3(1.6, 0.98, 0.06)


static var _paint: ShaderMaterial


static func _done(b: KitMesh.Builder) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = FAR_M
	if b.state == "restored":
		_keep_paint(mesh)
	return mesh


## Chart, dial and shutters have to be read: a paint of their own that never chips or rusts.
static func _keep_paint(mesh: MeshInstance3D) -> void:
	for i: int in mesh.mesh.get_surface_count():
		if (mesh.mesh as ArrayMesh).surface_get_name(i) != "paint":
			continue
		if _paint == null:
			_paint = KitMat.paint_vc("restored").duplicate() as ShaderMaterial
			for wear: String in ["edge_wear", "patch_wear", "rust", "streaks", "clearcoat_amt"]:
				_paint.set_shader_parameter(wear, 0.0)
		mesh.set_surface_override_material(i, _paint)


## `at`: where the islands lie on the chart (wind_chart.gd places()), home in the middle.
static func board(at: Array) -> Node3D:
	var root := Node3D.new()
	var old := KitMesh.Builder.new(5401, {}, "repaired")
	_frame(old)
	_roof(old)
	_yard(old)
	root.add_child(_done(old))
	var kept := KitMesh.Builder.new(5405, {}, "restored")  # what somebody has always oiled and wiped
	_chart(kept, at)
	_barometer(kept)
	_radio(kept)
	_hook(kept)
	root.add_child(_done(kept))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.1, 0.75)
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 0.7
	lamp.omni_range = 3.2
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 35.0
	lamp.distance_fade_length = 10.0
	root.add_child(lamp)
	return root


static func _frame(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER_DARK, Vector3(0.15, 2.5, 0.15), KitMesh.xf(Vector3(s * 1.17, 1.25, 0)), 0.02)
		b.box(IRON, Vector3(0.2, 0.16, 0.2), KitMesh.xf(Vector3(s * 1.17, 0.08, 0)), 0.015)
		b.box(TIMBER_DARK, Vector3(0.11, 0.1, 0.95), KitMesh.xf(Vector3(s * 1.17, 0.06, -0.02)), 0.02)
		for z: float in [-1.0, 1.0]:  # braces to the foot
			b.rod(TIMBER, Vector3(s * 1.17, 0.1, z * 0.42), Vector3(s * 1.17, 0.62, z * 0.05), 0.035, 6)
	for k: int in 6:  # planks, no two quite alike
		var y: float = 0.86 + 0.196 * k
		b.box(TIMBER if k % 3 != 1 else "paint:#6d573f", Vector3(2.2, 0.188, 0.05), KitMesh.xf(Vector3(0.006 * (k % 2), y, 0.0), Vector3(0, 0, 0.25 * (k % 3 - 1))), 0.01)
	for y: float in [0.74, 1.96]:
		b.box(TIMBER_DARK, Vector3(2.32, 0.09, 0.13), KitMesh.xf(Vector3(0, y, 0.02)), 0.02)
	b.box(TIMBER_DARK, Vector3(2.2, 0.05, 0.2), KitMesh.xf(Vector3(0, 0.8, 0.12)), 0.012)  # a ledge for chalk and cups
	b.cyl(CREAM, 0.045, 0.09, KitMesh.xf(Vector3(0.72, 0.825, 0.14)), 0.01, 10)
	b.tube(CREAM, PackedVector3Array([Vector3(0.76, 0.9, 0.14), Vector3(0.795, 0.885, 0.14), Vector3(0.795, 0.855, 0.14), Vector3(0.76, 0.84, 0.14)]), 0.008, 5)
	b.box(BLUE, Vector3(1.36, 0.2, 0.05), KitMesh.xf(Vector3(-0.3, 2.13, 0.05)), 0.015)  # the name's plank
	for x: float in [-0.92, 0.32]:
		b.add(IRON, KitMesh.bolt(0.018, 0.015), KitMesh.xf(Vector3(x, 2.13, 0.075), Vector3(90, 0, 0)))


static func _roof(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.17, 1.17]:
			b.rod(TIMBER_DARK, Vector3(x, 2.46, s * 0.48), Vector3(x, 2.76, 0), 0.045, 6)
		b.box(TIMBER, Vector3(2.86, 0.035, 0.66), Transform3D(Basis(Vector3.RIGHT, s * 0.53), Vector3(0, 2.62, s * 0.28)), 0.008)
		for row: int in 3:
			for k: int in 11:
				var lift: float = 0.045 + 0.01 * ((k * 7 + row * 3) % 3)
				var t := Transform3D(Basis(Vector3.RIGHT, s * 0.53), Vector3(0, 2.62, s * 0.28))
				t = t * KitMesh.xf(Vector3(-1.32 + 0.264 * k + (0.06 if row % 2 == 1 else 0.0) - 0.03, lift, s * (-0.22 + 0.225 * row)), Vector3(s * 4.0, 0, 0))
				b.box(SHINGLE if (k + row * 2) % 3 != 0 else SHINGLE_DARK, Vector3(0.252, 0.028, 0.27), t, 0.006)
	b.rod(TIMBER_DARK, Vector3(-1.46, 2.84, 0), Vector3(1.46, 2.84, 0), 0.06, 8)
	b.rod(IRON, Vector3(0, 2.36, 0.12), Vector3(0, 2.34, 0.6), 0.016, 6)  # a shaded lamp over the chart
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0.09, 0), Vector3(0.05, 0.07, 0), Vector3(0.16, 0.0, 0), Vector3(0.15, -0.005, 0), Vector3(0.04, 0.055, 0)]), 12), KitMesh.xf(Vector3(0, 2.26, 0.6)))
	b.cyl("trim:warm", 0.035, 0.06, KitMesh.xf(Vector3(0, 2.24, 0.6)), 0.015, 8)


## A point of the chart (-1..1, y up) on the board.
static func on_chart(v: Vector2, out: float = 0.0) -> Vector3:
	return CHART_AT + Vector3(v.x * CHART_HALF.x * 0.78, v.y * CHART_HALF.y * 0.66 - 0.03, out)


static func _chart(b: KitMesh.Builder, at: Array) -> void:
	var w: float = CHART_HALF.x * 2.0
	var h: float = CHART_HALF.y * 2.0
	b.box(TIMBER_DARK, Vector3(w + 0.1, h + 0.1, 0.05), KitMesh.xf(CHART_AT + Vector3(0, 0, -0.03)), 0.015)
	b.box(CREAM, Vector3(w, h, 0.03), KitMesh.xf(CHART_AT + Vector3(0, 0, -0.012)), 0.006)
	b.box(SEA, Vector3(w - 0.07, h - 0.07, 0.02), KitMesh.xf(CHART_AT), 0.004)
	for k: int in 7:  # meridians
		b.box(SEA_DEEP, Vector3(0.005, h - 0.08, 0.004), KitMesh.xf(CHART_AT + Vector3(-w * 0.375 + w * 0.125 * k, 0, 0.011)), 0.001)
	for k: int in 4:
		b.box(SEA_DEEP, Vector3(w - 0.08, 0.005, 0.004), KitMesh.xf(CHART_AT + Vector3(0, -h * 0.3 + h * 0.2 * k, 0.011)), 0.001)
	var home: Vector3 = on_chart(Vector2.ZERO, 0.012)
	_land(b, home, 1.15, 0)
	b.cyl(CREAM, 0.018, 0.075, KitMesh.xf(home + Vector3(0, -0.01, 0.014)), 0.004, 8)  # the light itself, as a peg
	b.cyl(RED, 0.022, 0.022, KitMesh.xf(home + Vector3(0, 0.055, 0.014)), 0.005, 8)
	for i: int in at.size():
		var p: Vector3 = on_chart(at[i], 0.012)
		_land(b, p, 0.9, i + 1)
		b.box(TIMBER_DARK, Vector3(0.022, 0.13, 0.02), KitMesh.xf(p + Vector3(0, 0.075, 0.012)), 0.004)
		b.box(IRON, Vector3(0.13, 0.012, 0.016), KitMesh.xf(p + Vector3(0, 0.142, 0.014)), 0.003)


## An island in paint: a few flat blots, without the kit's worn edges.
static func _land(b: KitMesh.Builder, p: Vector3, size: float, seed_: int) -> void:
	var blot: Array = KitMesh.lathe(PackedVector3Array([Vector3(1, 0, 0), Vector3(0.97, 1, 0), Vector3(0, 1, 0)]), 14)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + seed_ * 1.3
		var r: float = (0.042 + 0.012 * ((seed_ + k) % 3)) * size
		b.add(LAND, blot, Transform3D(Basis(Vector3(r * 1.25, 0, 0), Vector3(0, 0, 0.003 + 0.001 * k), Vector3(0, -r * 0.8, 0)), p + Vector3(cos(a) * 0.04 * size, sin(a) * 0.02 * size, -0.002)), 0.5, 0.0)


static func flap_at(v: Vector2) -> Vector3:
	return on_chart(v, 0.03) + Vector3(0, 0.082, 0)


## An island's little shutter on its pin: red before, green behind.
static func flap() -> Node3D:
	var b := KitMesh.Builder.new(5402, {}, "restored")
	b.box(TIMBER_DARK, Vector3(0.126, 0.106, 0.012), Transform3D.IDENTITY, 0.004)
	b.box(RED, Vector3(0.108, 0.088, 0.012), KitMesh.xf(Vector3(0, 0, 0.004)), 0.004)
	b.box(GREEN, Vector3(0.108, 0.088, 0.012), KitMesh.xf(Vector3(0, 0, -0.004)), 0.004)
	b.rod(CREAM, Vector3(-0.026, 0.002, -0.011), Vector3(-0.006, -0.02, -0.011), 0.006, 5)  # a painted tick
	b.rod(CREAM, Vector3(-0.006, -0.02, -0.011), Vector3(0.03, 0.026, -0.011), 0.006, 5)
	return _done(b)


static func _barometer(b: KitMesh.Builder) -> void:
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), DIAL_AT)
	b.box(TIMBER_DARK, Vector3(0.44, 0.86, 0.05), KitMesh.xf(Vector3(DIAL_AT.x, 1.36, 0.045)), 0.03)
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.03, 0), Vector3(0.19, -0.03, 0), Vector3(0.2, 0.0, 1), Vector3(0.19, 0.03, 1), Vector3(0.165, 0.035, 0), Vector3(0.158, 0.012, 0)]), 28), face)
	b.cyl(CREAM, 0.162, 0.012, face, 0.001, 28)
	for k: int in 11:
		var a: float = lerpf(NEEDLE_LOW, NEEDLE_FAIR, k / 10.0)
		var d := Vector3(-sin(a), cos(a), 0)
		var long: bool = k % 5 == 0
		b.rod(IRON, DIAL_AT + d * (0.115 if long else 0.13) + Vector3(0, 0, 0.013), DIAL_AT + d * 0.15 + Vector3(0, 0, 0.013), 0.0045 if long else 0.003, 4)
	# The tube below, with its own small scale.
	b.box(CREAM, Vector3(0.1, 0.27, 0.012), KitMesh.xf(Vector3(DIAL_AT.x, 1.12, 0.073)), 0.003)
	b.rod(BRASS, Vector3(DIAL_AT.x, 1.0, 0.085), Vector3(DIAL_AT.x, 1.24, 0.085), 0.012, 6)
	b.rod(RED, Vector3(DIAL_AT.x, 1.02, 0.094), Vector3(DIAL_AT.x, 1.15, 0.094), 0.005, 5)


## The needle's turn round +Z: fair weather to the right, a storm to the left.
const NEEDLE_FAIR: float = -1.9
const NEEDLE_LOW: float = 1.9


static func needle() -> Node3D:
	var b := KitMesh.Builder.new(5403, {}, "restored")
	b.box(CANVAS, Vector3(0.01, 0.125, 0.004), KitMesh.xf(Vector3(0, 0.055, 0)), 0.001)
	b.box(CANVAS, Vector3(0.018, 0.045, 0.004), KitMesh.xf(Vector3(0, -0.035, 0)), 0.001)
	b.cyl(BRASS, 0.014, 0.012, KitMesh.xf(Vector3(0, 0, -0.004), Vector3(90, 0, 0)), 0.003, 10)
	return _done(b)


static func cone_x(k: int) -> float:
	return (k - (CONES - 1) * 0.5) * 0.46


static func _yard(b: KitMesh.Builder) -> void:
	b.rod(TIMBER, Vector3(0, 0, MAST_Z), Vector3(0, 4.5, MAST_Z), 0.062, 10)
	b.cyl(IRON, 0.075, 0.07, KitMesh.xf(Vector3(0, 4.5, MAST_Z)), 0.03, 10)
	b.rod(TIMBER, Vector3(-1.24, YARD_Y, YARD_Z), Vector3(1.24, YARD_Y, YARD_Z), 0.045, 8)
	b.box(IRON, Vector3(0.15, 0.12, 0.38), KitMesh.xf(Vector3(0, YARD_Y, (YARD_Z + MAST_Z) * 0.5)), 0.015)
	for s: float in [-1.0, 1.0]:
		b.rod(ROPE, Vector3(s * 1.2, YARD_Y, YARD_Z), Vector3(0, 4.42, MAST_Z), 0.009, 5)
	for k: int in CONES:  # each cone rides on its own halyard
		b.rod(ROPE, Vector3(cone_x(k), YARD_Y, YARD_Z), Vector3(cone_x(k), 2.88, YARD_Z), 0.007, 5)
		b.cyl(IRON, 0.028, 0.03, KitMesh.xf(Vector3(cone_x(k), YARD_Y - 0.07, YARD_Z)), 0.006, 8)


## A storm-signal cone of black canvas over two hoops, point up. Its foot is y = 0.
static func cone() -> Node3D:
	var b := KitMesh.Builder.new(5404, {}, "repaired")
	b.add(CANVAS, KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.03, 0), Vector3(0.14, 0.02, 0), Vector3(0.15, 0.0, 1), Vector3(0.155, 0.02, 1), Vector3(0.09, 0.19, 0), Vector3(0.02, 0.37, 0), Vector3(0.0, 0.38, 0)]), 16))
	b.cyl(ROPE, 0.158, 0.014, KitMesh.xf(Vector3(0, 0.012, 0)), 0.004, 16)
	b.cyl(IRON, 0.02, 0.035, KitMesh.xf(Vector3(0, 0.37, 0)), 0.006, 8)
	return _done(b)


## The harbour radio's box and its speaker horn, on the left post.
static func _radio(b: KitMesh.Builder) -> void:
	var at := Vector3(-1.44, 1.62, 0.02)
	b.box(IRON, Vector3(0.2, 0.05, 0.1), KitMesh.xf(at + Vector3(0.15, 0, 0)), 0.01)
	b.box(BLUE, Vector3(0.3, 0.38, 0.22), KitMesh.xf(at), 0.03)
	b.box(CREAM, Vector3(0.2, 0.09, 0.012), KitMesh.xf(at + Vector3(0, 0.09, 0.112)), 0.004)
	for x: float in [-0.06, 0.06]:
		b.cyl(BRASS, 0.026, 0.025, KitMesh.xf(at + Vector3(x, -0.02, 0.108), Vector3(90, 0, 0)), 0.006, 10)
	for k: int in 3:
		b.box(CANVAS, Vector3(0.18, 0.012, 0.01), KitMesh.xf(at + Vector3(0, -0.09 - 0.028 * k, 0.11)), 0.002)
	b.tube(BRASS, PackedVector3Array([at + Vector3(0, 0.18, 0), at + Vector3(0, 0.36, 0), at + Vector3(0, 0.4, 0.06)]), 0.024, 8, 0.05)
	var bell := PackedVector3Array([Vector3(0.022, 0.0, 0), Vector3(0.035, 0.07, 0), Vector3(0.06, 0.16, 0), Vector3(0.11, 0.25, 0), Vector3(0.19, 0.31, 0), Vector3(0.2, 0.318, 1), Vector3(0.185, 0.316, 0), Vector3(0.1, 0.245, 0), Vector3(0.05, 0.16, 0), Vector3(0.0, 0.1, 0)])
	b.add(BRASS, KitMesh.lathe(bell, 20), KitMesh.xf(at + Vector3(0, 0.4, 0.04), Vector3(82, 0, 0)))


## An iron arm with an empty hook, and the plate under it.
static func _hook(b: KitMesh.Builder) -> void:
	var post := Vector3(1.245, 2.0, HOOK.z)
	b.box(IRON, Vector3(0.025, 0.42, 0.07), KitMesh.xf(Vector3(post.x, 1.88, post.z)), 0.006)
	b.rod(IRON, post, Vector3(HOOK.x + 0.03, 2.0, HOOK.z), 0.018, 6)
	b.tube(IRON, PackedVector3Array([Vector3(post.x, 1.72, post.z), Vector3(post.x + 0.1, 1.76, post.z), Vector3(post.x + 0.2, 1.88, post.z), Vector3(post.x + 0.23, 2.0, post.z)]), 0.012, 6, 0.06)
	var hook := PackedVector3Array([Vector3(HOOK.x, 2.0, HOOK.z), Vector3(HOOK.x, 1.87, HOOK.z)])
	for k: int in 8:
		var a: float = lerpf(PI * 0.5, PI * 1.95, k / 7.0)
		hook.append(Vector3(HOOK.x + cos(a) * 0.045, HOOK.y + 0.045 + sin(a) * 0.045, HOOK.z))
	b.tube(IRON, hook, 0.012, 7)
	b.box(IRON, Vector3(0.16, 0.035, 0.03), KitMesh.xf(Vector3(1.32, SIGN_AT.y, SIGN_AT.z - 0.03)), 0.006)
	b.box(TIMBER_DARK, Vector3(0.46, 0.19, 0.035), KitMesh.xf(SIGN_AT), 0.012)
	b.box(CREAM, Vector3(0.41, 0.145, 0.02), KitMesh.xf(SIGN_AT + Vector3(0, 0, 0.012)), 0.006)


## Painted lettering, no wider than `wide` metres.
static func lettering(text: String, at: Vector3, high: float, wide: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 2)
	l.font_size = 64
	var w: float = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	l.pixel_size = minf(high / 46.0, wide / maxf(w, 1.0))  # 46 px: the height of its capitals
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.visibility_range_end = TEXT_FAR_M
	return l


## The whole board as it stands with `ready` islands done and the needle at `low` (0..1).
## `names`: the islands' names, `at`: their places on the chart.
static func assembled(names: Array, at: Array, ready: Array, low: float) -> Node3D:
	var root: Node3D = board(at)
	var ink := Color(0.16, 0.2, 0.24)
	root.add_child(lettering(TranslationServer.translate("STORM BOARD"), Vector3(-0.3, 2.13, 0.078), 0.095, 1.1, Color(0.95, 0.91, 0.8)))
	root.add_child(lettering("RUTH", SIGN_AT + Vector3(0, 0, 0.0235), 0.08, 0.34, ink))
	root.add_child(lettering(TranslationServer.translate("Storm"), DIAL_AT + Vector3(-0.065, -0.095, 0.0135), 0.022, 0.09, ink))
	root.add_child(lettering(TranslationServer.translate("Fair"), DIAL_AT + Vector3(0.07, -0.095, 0.0135), 0.022, 0.09, ink))
	for i: int in at.size():
		root.add_child(lettering(str(names[i]), on_chart(at[i], 0.014) + Vector3(0, -0.078, 0), 0.034, 0.36, Color(0.97, 0.94, 0.84)))
		var f: Node3D = flap()
		f.name = "Flap%d" % i
		f.position = flap_at(at[i])
		f.rotation.y = PI if ready[i] else 0.0
		root.add_child(f)
	var n: Node3D = needle()
	n.name = "Needle"
	n.position = DIAL_AT + Vector3(0, 0, 0.02)
	n.rotation.z = lerpf(NEEDLE_FAIR, NEEDLE_LOW, low)
	root.add_child(n)
	for k: int in CONES:
		var c: Node3D = cone()
		c.name = "Cone%d" % k
		c.position = Vector3(cone_x(k), CONE_HIGH if k < ready.count(true) else CONE_LOW, YARD_Z)
		root.add_child(c)
	return root


## For the prop bench (tools/tw_wind_bench.gd), which can only pass plain numbers: Tidewell's own
## bases, home first.
static func shown(ready: int) -> Node3D:
	var hubs: Array[Vector3] = [Vector3(-0.521, -0.75, 0.408), Vector3(0.837, 0.542, 0.072), Vector3(0.574, -0.624, -0.529),
		Vector3(-0.194, 0.97, 0.147), Vector3(-0.375, -0.784, -0.496), Vector3(0.61, 0.221, -0.761)]
	return assembled(["North Quay", "The Ore Barge", "Bell Moorings", "Pim's Hill", "Old Ferry Dock"], Chart.places(hubs, [1, 2, 3, 4, 5] as Array[int]),
		range(5).map(func(i: int) -> bool: return i < ready), 0.2 + 0.15 * ready)
