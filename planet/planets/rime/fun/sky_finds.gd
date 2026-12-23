extends RefCounted
## What sits in the ice that falls from Rime's sky (sky_ice.gd): twelve things the first crew shot into
## orbit. build(kind) gives one, standing on the ground, facing +Z, not over 2.2 m tall, solid.
## Each kind has a line of Juno's.

# l10n:begin
const LINES: Dictionary = {
	"vending": "One item left. It wants exact change.",
	"traffic": "It's red. There's nobody coming. I'm still going to wait.",
	"bath": "Whoever launched the bath also launched the duck. On purpose.",
	"chair": "A lawn chair. The nearest lawn is on another planet.",
	"meter": "Forty-one minutes left on it. We should be back by then.",
	"gnome": "He packed a blanket. He knew where he was going.",
	"door": "It's locked. You can walk around it, though. I checked.",
	"fridge": "They shot a fridge into space. From an ice moon.",
	"sign": "We can do that.",
	"mailbox": "One letter inside. \"Please stop sending things up here.\"",
	"trolley": "All those years in orbit, and it still pulls to the left.",
	"wet_floor": "It'll be right one day. We're working on it.",
}
# l10n:end

const KINDS: Array[String] = ["bath", "vending", "traffic", "gnome", "sign", "fridge", "meter", "door", "trolley", "chair", "wet_floor", "mailbox"]

## How far above its feet each one froze, so it can be seen over the snow round the block.
const LIFT: Dictionary = {"bath": 0.75, "vending": 0.25, "traffic": 0.1, "gnome": 0.75, "sign": 0.65, "fridge": 0.35, "meter": 0.45,
	"door": 0.1, "trolley": 0.7, "chair": 0.75, "wet_floor": 0.7, "mailbox": 0.55}


static func build(kind: String) -> Node3D:
	var n: Node3D
	match kind:
		"vending": n = _vending()
		"mailbox": n = EggPropsLate.mailbox()
		"traffic": n = _traffic()
		"bath": n = _bath()
		"chair": n = _chair()
		"meter": n = _meter()
		"gnome": n = _gnome()
		"door": n = _door()
		"sign": n = _sign()
		"fridge": n = _junk("fridge", 1.75)
		"trolley": n = _junk("cart", 1.05)
		_: n = _wet_floor()
	n.name = "Find_" + kind
	for body: Node in n.find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).collision_layer = PhysLayers.PROP
		(body as StaticBody3D).collision_mask = 0
	return n


static func _kit(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, "restored")


static func _done(b: KitMesh.Builder, size: Vector3) -> Node3D:
	var n := Node3D.new()
	n.add_child(KitMesh.instance(b, "restored", true))
	EggProps.collider(n, size, Vector3(0, size.y * 0.5, 0))
	return n


static func _at(p: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(p, rot)


## A drinks machine with its light still on and one can left on the middle shelf.
static func _vending() -> Node3D:
	var b := _kit(10)
	const RED := "paint:#b3261f"
	b.box(RED, Vector3(0.96, 1.9, 0.1), _at(Vector3(0, 1.0, -0.34)), 0.02)
	b.box(RED, Vector3(0.09, 1.9, 0.72), _at(Vector3(-0.435, 1.0, 0.0)), 0.02)
	b.box(RED, Vector3(0.27, 1.9, 0.72), _at(Vector3(0.345, 1.0, 0.0)), 0.02)
	b.box(RED, Vector3(0.9, 0.5, 0.71), _at(Vector3(0, 0.3, 0.0)), 0.02)
	b.box(RED, Vector3(0.96, 0.36, 0.74), _at(Vector3(0, 1.8, 0.0)), 0.03, 2)
	b.box("dark_steel", Vector3(0.9, 0.08, 0.64), _at(Vector3(0, 0.04, 0)), 0.01)
	b.box("paint:#dfe6e6", Vector3(0.64, 1.1, 0.02), _at(Vector3(-0.09, 1.09, -0.28)), 0.002)
	for k: int in 4:
		b.box("steel", Vector3(0.61, 0.014, 0.5), _at(Vector3(-0.09, 0.62 + k * 0.255, -0.02)), 0.003)
		b.box("paint:#eef0e6", Vector3(0.61, 0.035, 0.008), _at(Vector3(-0.09, 0.622 + k * 0.255, 0.235)), 0.001)
	b.box("trim:white", Vector3(0.6, 0.02, 0.03), _at(Vector3(-0.09, 1.6, 0.26)), 0.004)
	b.box("dark_steel", Vector3(0.5, 0.17, 0.02), _at(Vector3(-0.09, 0.3, 0.355)), 0.008)
	b.box("dark_steel", Vector3(0.16, 0.42, 0.015), _at(Vector3(0.35, 1.2, 0.36)), 0.006)
	b.box("trim:green", Vector3(0.09, 0.035, 0.01), _at(Vector3(0.35, 1.34, 0.368)), 0.002)
	for k: int in 6:
		b.box("paint:#dfe6e6", Vector3(0.03, 0.026, 0.01), _at(Vector3(0.315 + 0.035 * (k % 3), 1.24 - 0.04 * (k / 3), 0.368)), 0.002)
	b.box("steel", Vector3(0.012, 0.05, 0.012), _at(Vector3(0.35, 1.1, 0.368)), 0.002)
	b.box("trim:white", Vector3(0.8, 0.22, 0.012), _at(Vector3(0, 1.8, 0.37)), 0.005)
	# The last one.
	b.cyl("paint:#f0b018", 0.045, 0.145, _at(Vector3(-0.02, 0.885, 0.14)), 0.01, 18)
	b.cyl("steel", 0.038, 0.012, _at(Vector3(-0.02, 1.027, 0.14)), 0.003, 18)
	var n := _done(b, Vector3(0.96, 1.98, 0.74))
	n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.62, 1.08, 0.008)), Mats.glass(Color(0.6, 0.72, 0.76, 0.14)), Vector3(-0.09, 1.09, 0.31)))
	n.add_child(EggProps.label(TranslationServer.translate("FIZZ"), 46, Color(0.7, 0.1, 0.08), Vector3(0, 1.8, 0.38)))
	return n


## The top of a street light, snapped off its long arm: head, a metre of pole and its foot.
static func _traffic() -> Node3D:
	var b := _kit(11)
	b.box("dark_steel", Vector3(0.5, 0.06, 0.5), _at(Vector3(0, 0.03, 0)), 0.015)
	for k: int in 4:
		b.cyl("steel", 0.025, 0.06, _at(Vector3(0.18 if k % 2 == 0 else -0.18, 0.06, 0.18 if k < 2 else -0.18)), 0.005, 6)
	b.cyl("paint:#5c6a63", 0.065, 1.05, _at(Vector3(0, 0.05, 0)), 0.01, 14)
	b.cyl("paint:#5c6a63", 0.1, 0.14, _at(Vector3(0, 0.05, 0)), 0.02, 14)
	b.box("paint:#20251f", Vector3(0.4, 1.08, 0.24), _at(Vector3(0, 1.62, 0)), 0.045, 2)
	b.box("paint:#d9a21b", Vector3(0.56, 1.24, 0.03), _at(Vector3(0, 1.62, -0.1)), 0.012)
	for k: int in 3:
		var y: float = 1.96 - k * 0.34
		b.add("paint:#20251f", KitMesh.bevel_cylinder(0.145, 0.05, 0.012, 20), _at(Vector3(0, y, 0.11), Vector3(90, 0, 0)))
		# The visor: most of a short tube, open below.
		b.add("paint:#20251f", KitMesh.lathe(PackedVector3Array([Vector3(0.125, 0, 0), Vector3(0.145, 0, 1), Vector3(0.145, 0.17, 1), Vector3(0.125, 0.17, 1), Vector3(0.125, 0, 0)]), 18, 230.0),
			_at(Vector3(0, y, 0.15), Vector3(90, 0, 0)) * Transform3D(Basis(Vector3.UP, deg_to_rad(155.0)), Vector3.ZERO))
	var n := _done(b, Vector3(0.5, 2.2, 0.4))
	var cols: Array[Color] = [Color(1.0, 0.13, 0.08), Color(1.0, 0.62, 0.08), Color(0.15, 1.0, 0.5)]
	for k: int in 3:
		for lit: bool in [false, true]:
			var lens := EggProps.mesh(ProcMesh.sphere(0.12, 18, 9), Mats.lamp(cols[k], 2.4) if lit else Mats.glass(cols[k].darkened(0.72), 0.25), Vector3(0, 1.96 - k * 0.34, 0.15), Vector3(90, 0, 0))
			lens.basis = Basis.from_scale(Vector3(1, 1, 0.35))
			lens.name = ("On%d" if lit else "Off%d") % k
			lens.visible = lit == (k == 0)
			lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(lens)
	return n


## The light still does its rounds: long red, short green, a moment of amber.
static func tick_traffic(n: Node3D, seconds: float) -> void:
	var t: float = fmod(seconds, 40.0)
	var on: int = 0 if t < 27.0 else (2 if t < 37.0 else 1)
	for k: int in 3:
		(n.get_node("On%d" % k) as Node3D).visible = k == on
		(n.get_node("Off%d" % k) as Node3D).visible = k != on


## A tub on four brass feet, its water frozen, the duck on it.
static func _bath() -> Node3D:
	var b := _kit(12)
	var long := Transform3D(Basis.from_scale(Vector3(1.62, 1.0, 0.78)), Vector3(0, 0.12, 0))
	b.add("paint:#e9ece9", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.26, 0.0, 0), Vector3(0.38, 0.06, 0), Vector3(0.46, 0.22, 0),
		Vector3(0.5, 0.48, 0), Vector3(0.55, 0.5, 1), Vector3(0.565, 0.53, 1), Vector3(0.55, 0.555, 1), Vector3(0.51, 0.55, 1), Vector3(0.47, 0.5, 0), Vector3(0.43, 0.26, 0), Vector3(0.34, 0.1, 0), Vector3(0, 0.07, 0)]), 36), long)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.tube("paint:#a9823f", PackedVector3Array([Vector3(sx * 0.48, 0.2, sz * 0.2), Vector3(sx * 0.6, 0.13, sz * 0.26), Vector3(sx * 0.58, 0.04, sz * 0.27), Vector3(sx * 0.63, 0.025, sz * 0.3)]), 0.032, 8, 0.05)
	b.tube("steel", PackedVector3Array([Vector3(0.93, 0.02, 0), Vector3(0.93, 0.92, 0), Vector3(0.7, 0.92, 0), Vector3(0.7, 0.82, 0)]), 0.024, 10, 0.08)
	for sz: float in [-1.0, 1.0]:
		b.rod("steel", Vector3(0.93, 0.76, 0), Vector3(0.93, 0.76, sz * 0.14), 0.016)
		b.cyl("paint:#e9ece9", 0.035, 0.03, _at(Vector3(0.93, 0.745, sz * 0.15)), 0.006, 10)
	var n := _done(b, Vector3(1.8, 0.68, 0.88))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.6, 0.79, 0.87)
	water.roughness = 0.16
	n.add_child(EggProps.mesh(ProcMesh.cyl(0.475, 0.475, 0.01, 36), water, Vector3(0, 0.59, 0), Vector3.ZERO, Vector3(1.62, 1.0, 0.78)))
	n.add_child(EggProps.model("rubber_duck_toy", Vector3(-0.28, 0.585, 0.05), 35.0, 1.6))
	return n


## A folding chair: bent aluminium tube and woven bands.
static func _chair() -> Node3D:
	var b := _kit(13)
	var back := Vector3(0, 0.98, -0.5)
	for sx: float in [-0.29, 0.29]:
		var x := Vector3(sx, 0, 0)
		b.tube("steel", PackedVector3Array([x + Vector3(0, 0.0, 0.34), x + Vector3(0, 0.42, 0.24), x + Vector3(0, 0.4, -0.2), x + back]), 0.014, 8, 0.06)
		b.tube("steel", PackedVector3Array([x + Vector3(0, 0.0, -0.36), x + Vector3(0, 0.62, -0.02), x + Vector3(0, 0.63, 0.24)]), 0.014, 8, 0.06)
		b.box("wood:#b98a55", Vector3(0.055, 0.02, 0.36), _at(x + Vector3(0, 0.645, 0.1)), 0.006)
	for p: Vector3 in [Vector3(0, 0.0, 0.34), Vector3(0, 0.0, -0.36), Vector3(0, 0.42, 0.24), Vector3(0, 0.4, -0.2), back]:
		b.rod("steel", p + Vector3(-0.29, 0.012, 0), p + Vector3(0.29, 0.012, 0), 0.013)
	for k: int in 5:  # along the seat and up the back
		var bx: float = -0.21 + k * 0.105
		var key: String = "paint:#2f8a5b" if k % 2 == 0 else "paint:#ece7d6"
		b.box(key, Vector3(0.075, 0.006, 0.44), _at(Vector3(bx, 0.42, 0.02), Vector3(-2.6, 0, 0)), 0.001)
		b.box(key, Vector3(0.075, 0.65, 0.006), _at(Vector3(bx, 0.7, -0.355), Vector3(-27.5, 0, 0)), 0.001)
	for k: int in 4:  # across
		b.box("paint:#2f8a5b" if k % 2 == 1 else "paint:#ece7d6", Vector3(0.58, 0.006, 0.07), _at(Vector3(0, 0.427, -0.14 + k * 0.11), Vector3(-2.6, 0, 0)), 0.001)
	for k: int in 6:
		var v: float = (k + 0.5) / 6.0
		b.box("paint:#2f8a5b" if k % 2 == 0 else "paint:#ece7d6", Vector3(0.58, 0.07, 0.006), _at(Vector3(0, lerpf(0.41, 0.98, v), lerpf(-0.2, -0.5, v) + 0.007), Vector3(-27.5, 0, 0)), 0.001)
	return _done(b, Vector3(0.62, 0.9, 0.75))


static func _meter() -> Node3D:
	var b := _kit(14)
	b.cyl("concrete", 0.2, 0.16, _at(Vector3(0, 0, 0)), 0.03, 14)
	b.cyl("steel", 0.04, 1.1, _at(Vector3(0, 0.1, 0)), 0.006, 12)
	b.cyl("paint:#4a5560", 0.07, 0.1, _at(Vector3(0, 1.14, 0)), 0.02, 14)
	b.box("paint:#4a5560", Vector3(0.27, 0.3, 0.18), _at(Vector3(0, 1.38, 0)), 0.05, 3)
	b.add("paint:#4a5560", KitMesh.bevel_cylinder(0.135, 0.17, 0.03, 26), _at(Vector3(0, 1.54, -0.085), Vector3(90, 0, 0)))
	b.box("steel", Vector3(0.15, 0.15, 0.01), _at(Vector3(0, 1.31, 0.09)), 0.004)
	b.box("dark_steel", Vector3(0.012, 0.045, 0.012), _at(Vector3(-0.03, 1.325, 0.094)), 0.001)
	b.cyl("steel", 0.026, 0.03, _at(Vector3(0.04, 1.32, 0.09), Vector3(90, 0, 0)), 0.006, 14)
	b.box("paint:#eef0e6", Vector3(0.17, 0.09, 0.01), _at(Vector3(0, 1.55, 0.085)), 0.003)
	b.box("paint:#c8402f", Vector3(0.17, 0.018, 0.012), _at(Vector3(0, 1.512, 0.086)), 0.002)
	var n := _done(b, Vector3(0.32, 1.65, 0.32))
	var left := EggProps.label("0:41", 26, Color(0.1, 0.12, 0.13), Vector3(0, 1.56, 0.093))
	left.pixel_size = 0.0028
	n.add_child(left)
	return n


## The garden gnome, wrapped against the cold in a sheet of foil, tied with red string.
static func _gnome() -> Node3D:
	var n := Node3D.new()
	var g: Node3D = EggProps.gnome(0)
	g.scale = Vector3.ONE * 2.1
	n.add_child(g)
	var foil := StandardMaterial3D.new()
	foil.albedo_color = Color(0.93, 0.88, 0.74)
	foil.metallic = 0.55
	foil.roughness = 0.3
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.add_child(EggProps.mesh(_foil(), foil))
	n.add_child(EggProps.mesh(ProcMesh.torus(0.2, 0.225, 24, 6), DecorProps.paint(Color(0.72, 0.14, 0.11), 0.8), Vector3(0, 0.54, 0)))
	EggProps.collider(n, Vector3(0.62, 1.15, 0.62), Vector3(0, 0.57, 0))
	return n


## A crumpled cape, open a hand's width in front (+Z), flat facets that catch the light.
static func _foil() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	const AROUND := 26
	const ROWS := 7
	var pts: Array[PackedVector3Array] = []
	for j: int in ROWS + 1:
		var v: float = float(j) / ROWS
		var row := PackedVector3Array()
		for i: int in AROUND + 1:
			var a: float = deg_to_rad(lerpf(24.0, 336.0, float(i) / AROUND))
			var r: float = lerpf(0.37, 0.2, pow(v, 0.8)) if v < 0.86 else lerpf(0.21, 0.27, (v - 0.86) / 0.14)
			r += 0.022 * sin(i * 2.4) * (1.0 - v) + rng.randf_range(-0.014, 0.014)
			row.append(Vector3(sin(a) * r, 0.02 + v * 0.62 + rng.randf_range(-0.012, 0.012) * float(j > 0), cos(a) * r))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j: int in ROWS:
		for i: int in AROUND:
			for p: Vector3 in [pts[j][i], pts[j + 1][i + 1], pts[j][i + 1], pts[j][i], pts[j + 1][i], pts[j + 1][i + 1]]:
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()


## A front door in its frame, with step, number and mat.
static func _door() -> Node3D:
	var b := _kit(15)
	b.box("concrete", Vector3(1.24, 0.12, 0.62), _at(Vector3(0, 0.06, 0.08)), 0.02)
	for sx: float in [-1.0, 1.0]:
		b.box("paint:#e6e2d6", Vector3(0.11, 1.98, 0.16), _at(Vector3(sx * 0.5, 1.1, 0)), 0.012)
	b.box("paint:#e6e2d6", Vector3(1.17, 0.13, 0.18), _at(Vector3(0, 2.12, 0)), 0.014)
	b.box("paint:#a3271f", Vector3(0.88, 1.93, 0.055), _at(Vector3(0, 1.09, 0)), 0.006)
	for face: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			b.box("paint:#8f2019", Vector3(0.3, 0.66, 0.02), _at(Vector3(sx * 0.2, 0.62, face * 0.028)), 0.012)
			b.box("paint:#8f2019", Vector3(0.3, 0.52, 0.02), _at(Vector3(sx * 0.2, 1.36, face * 0.028)), 0.012)
		b.box("glass", Vector3(0.62, 0.16, 0.02), _at(Vector3(0, 1.84, face * 0.026)), 0.004)
		b.cyl("paint:#b08d45", 0.012, 0.05, _at(Vector3(0.36, 1.06, face * 0.03), Vector3(90 * face, 0, 0)), 0.002, 8)
	b.box("paint:#b08d45", Vector3(0.24, 0.05, 0.012), _at(Vector3(0, 1.0, 0.034)), 0.004)
	b.box("paint:#6b5a3e", Vector3(0.74, 0.02, 0.36), _at(Vector3(0, 0.128, 0.2)), 0.006)
	var n := _done(b, Vector3(1.12, 2.18, 0.2))
	EggProps.collider(n, Vector3(1.24, 0.12, 0.62), Vector3(0, 0.06, 0.08))
	for face: float in [-1.0, 1.0]:
		n.add_child(EggProps.mesh(ProcMesh.sphere(0.034, 14, 8), Mats.metal("brass"), Vector3(0.36, 1.06, face * 0.085)))
	var seven := EggProps.label("7", 40, Color(0.9, 0.78, 0.46), Vector3(0, 1.655, 0.031))
	n.add_child(seven)
	return n


static func _sign() -> Node3D:
	var b := _kit(16)
	for sx: float in [-1.0, 1.0]:
		b.box("wood:#8a6a45", Vector3(0.07, 1.0, 0.05), _at(Vector3(sx * 0.42, 0.5, -0.03)), 0.008)
	b.box("paint:#ece8da", Vector3(1.16, 0.56, 0.03), _at(Vector3(0, 0.92, 0.012)), 0.012)
	b.box("paint:#23613d", Vector3(1.09, 0.49, 0.03), _at(Vector3(0, 0.92, 0.016)), 0.01)
	var n := _done(b, Vector3(1.16, 1.2, 0.14))
	var says := EggProps.label(TranslationServer.translate("Keep off the grass"), 40, Color(0.95, 0.94, 0.88), Vector3(0, 0.92, 0.034))
	says.width = 260.0
	says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_child(says)
	return n


## A scanned piece of junk, fitted to a height and stood on the ground.
static func _junk(id: String, height: float) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://assets/junk/%s/%s.res" % [id, id])
	var box: AABB = mi.mesh.get_aabb()
	var k: float = height / box.size.y
	mi.scale = Vector3.ONE * k
	mi.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * k
	n.add_child(mi)
	EggProps.collider(n, box.size * k, Vector3(0, height * 0.5, 0))
	return n


static func _wet_floor() -> Node3D:
	var n := Node3D.new()
	n.add_child(EggProps.model("WetFloorSign_01", Vector3.ZERO, 0.0, 1.8))
	EggProps.collider(n, Vector3(0.55, 1.1, 0.5), Vector3(0, 0.55, 0))
	return n
