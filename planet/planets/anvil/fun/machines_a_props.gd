extends RefCounted
## The moving pieces machines_a.gd plays with: one rig per landmark, in that base's own metres
## (anvil_hubs.gd), and the small stand with the lever, chain or bell. Built with the art kit.
## Every named piece is a node of its own; its pose here is its rest pose (awake, nothing running).

const IRON := "paint:#4a4744"
const DARK := "paint:#33312f"
const BRASS := "paint:#b58a3c"
const CREAM := "paint:#efe6d2"
const CLAY := "paint:#b9643c"
const RED := "paint:#b02a22"
const RUST := "paint:#6e3f2a"
const STEAM := Color(0.93, 0.9, 0.86, 0.5)
const SMOKE := Color(0.62, 0.55, 0.5, 0.55)
const DUST := Color(0.62, 0.42, 0.3, 0.5)
const WET := Color(0.42, 0.66, 0.7, 0.75)
const SEE_M: float = 170.0
## kind -> what the handle does: property, by how much, seconds, sound, pitch, whether it comes back
const PRESS: Dictionary = {
	"lever": ["rotation:x", -1.15, 0.22, "clunk", 0.9, true],
	"chain": ["position:y", -0.24, 0.2, "clunk", 1.3, true],
	"bell": ["rotation:x", 0.7, 0.16, "ding", 0.8, true],
	"wheel": ["rotation:z", -TAU, 0.9, "servo", 0.6, false],
}
static var _dot: GradientTexture2D


# --- The stand ----------------------------------------------------------------------------------

## About as tall as Lumi; +Z is the side he stands on.
static func stand(kind: String, paint: String) -> Node3D:
	var root := Node3D.new()
	var accent: String = "paint:" + paint
	_piece(root, "Post", Vector3.ZERO, func(b: KitMesh.Builder) -> void:
		b.cyl("concrete", 0.42, 0.16, KitMesh.xf(Vector3.ZERO), 0.04, 12)
		if kind == "lever":
			b.box(IRON, Vector3(0.5, 0.5, 0.34), KitMesh.xf(Vector3(0, 0.4, 0)), 0.04)
			b.box(accent, Vector3(0.54, 0.12, 0.38), KitMesh.xf(Vector3(0, 0.6, 0)), 0.02)
			for sx: float in [-0.13, 0.13]:
				b.add(DARK, KitMesh.bevel_cylinder(0.24, 0.05, 0.01, 18), KitMesh.xf(Vector3(sx + 0.025, 0.66, 0), Vector3(0, 0, 90)))
		elif kind == "wheel":
			b.rod(IRON, Vector3(0, 0.1, -0.12), Vector3(0, 1.0, -0.12), 0.1, 10)
			b.box(accent, Vector3(0.34, 0.3, 0.26), KitMesh.xf(Vector3(0, 0.98, -0.1)), 0.05)
			b.rod("steel", Vector3(0, 0.98, 0), Vector3(0, 0.98, 0.22), 0.045, 8)
		else:  # a crooked post with an arm out over the front
			b.rod(IRON, Vector3(0, 0.1, -0.2), Vector3(0, 1.75, -0.2), 0.065, 10)
			b.rod(IRON, Vector3(0, 1.72, -0.24), Vector3(0, 1.72, 0.22), 0.05, 8)
			b.rod(IRON, Vector3(0, 1.38, -0.2), Vector3(0, 1.7, 0.08), 0.03, 6)
			b.cyl(accent, 0.1, 0.14, KitMesh.xf(Vector3(0, 1.74, -0.2)), 0.03, 10)
			b.cyl(accent, 0.09, 0.1, KitMesh.xf(Vector3(0, 0.5, -0.2)), 0.02, 10))
	match kind:
		"lever":
			var bar: Node3D = _piece(root, "Handle", Vector3(0, 0.66, 0), func(b: KitMesh.Builder) -> void:
				b.rod("steel", Vector3(0, -0.05, 0), Vector3(0, 0.62, 0), 0.034, 8)
				b.rod(accent, Vector3(0, 0.5, 0), Vector3(0, 0.76, 0), 0.055, 10))
			bar.rotation.x = 0.5
		"wheel":
			_piece(root, "Handle", Vector3(0, 0.98, 0.2), func(b: KitMesh.Builder) -> void:
				b.add(accent, AnvilHubs.ring(0.25, 0.32, -0.03, 0.03, 26), KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)))
				for k: int in 5:
					var a: float = TAU * k / 5.0
					b.rod(accent, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.27, 0.025, 6)
				b.add(DARK, KitMesh.bevel_cylinder(0.075, 0.08, 0.02, 12), KitMesh.xf(Vector3(0, 0, -0.03), Vector3(90, 0, 0))))
		"chain":
			_piece(root, "Handle", Vector3(0, 1.7, 0.18), func(b: KitMesh.Builder) -> void:
				for k: int in 9:
					b.box("steel", Vector3(0.05, 0.075, 0.02), KitMesh.xf(Vector3(0, -0.02 - k * 0.062, 0), Vector3(0, 90 * (k % 2), 0)), 0.008)
				b.rod(accent, Vector3(-0.13, -0.6, 0), Vector3(0.13, -0.6, 0), 0.036, 8))
		"bell":
			_piece(root, "Handle", Vector3(0, 1.68, 0.18), func(b: KitMesh.Builder) -> void:
				b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.21, -0.36, 1), Vector3(0.15, -0.22, 0), Vector3(0.12, -0.08, 0), Vector3(0.05, -0.02, 1), Vector3(0, -0.02, 0)]), 20), Transform3D.IDENTITY)
				b.rod(DARK, Vector3(0, -0.1, 0), Vector3(0, -0.4, 0), 0.03, 8)
				b.rod("paint:#c9b48a", Vector3(0, -0.4, 0), Vector3(0, -0.78, 0), 0.02, 6)
				b.cyl(accent, 0.045, 0.1, KitMesh.xf(Vector3(0, -0.86, 0)), 0.015, 8))
	return root


# --- The rigs -----------------------------------------------------------------------------------

static func rig(site: int) -> Node3D:
	var root := Node3D.new()
	match site:
		1: _crane(root)
		2: _sign(root)
		3: _signals(root)
		4: _hoist(root)
		5: _pump(root)
		6: _loader(root)
		10: _ball_run(root)
		11: _rain_cups(root)
		12: _kilns(root)
		13: _bucket_wheel(root)
	return root


## Dev: a rig brought to the middle and down to a size that fits a picture.
static func look(site: int) -> Node3D:
	var frame := Node3D.new()
	var made: Node3D = rig(site)
	var box := AABB()
	for n: Node in made.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var up: Node = n
		while up != made:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var part: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	if box.size != Vector3.ZERO:
		var fit: float = 3.6 / box.size[box.size.max_axis_index()]
		made.scale = Vector3.ONE * fit
		made.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * fit
	frame.add_child(made)
	return frame


## Coilworks: a second trolley on the crane's girders, its grab, and a coil of its own to lift.
static func _crane(root: Node3D) -> void:
	_piece(root, "Trolley", Vector3(30.0, 20.5, 2.0), func(b: KitMesh.Builder) -> void:
		b.box("hazard", Vector3(2.3, 0.7, 3.5), KitMesh.xf(Vector3(0, 0.5, 0)), 0.08)
		b.add(IRON, KitMesh.bevel_cylinder(0.6, 2.0, 0.05, 16), KitMesh.xf(Vector3(1.0, 1.2, 0), Vector3(0, 0, 90)))
		b.box(IRON, Vector3(1.1, 0.8, 1.0), KitMesh.xf(Vector3(0, 1.1, 1.2)), 0.06))
	var hook: Node3D = _piece(root, "Hook", Vector3(30.0, 9.0, 2.0), func(b: KitMesh.Builder) -> void:
		b.box("hazard", Vector3(1.0, 0.8, 0.7), KitMesh.xf(Vector3(0, 0.3, 0)), 0.06)
		b.box(IRON, Vector3(2.5, 0.28, 0.5), KitMesh.xf(Vector3(0, -0.24, 0)), 0.04))
	_rope(root, "Rope", Vector3(30.0, 21.0, 2.0), hook, 0.7, 0.05, 0.6)
	for side: float in [-1.0, 1.0]:
		_piece(hook, "ArmL" if side < 0.0 else "ArmR", Vector3(side * 1.08, -0.3, 0), func(b: KitMesh.Builder) -> void:
			b.box(BRASS, Vector3(0.18, 2.15, 0.4), KitMesh.xf(Vector3(0, -1.0, 0)), 0.03)
			b.box(BRASS, Vector3(0.42, 0.22, 0.4), KitMesh.xf(Vector3(-side * 0.18, -2.0, 0)), 0.03))
	_piece(root, "Cradle", Vector3(30.0, 0, 2.0), func(b: KitMesh.Builder) -> void:
		for sz: float in [-0.62, 0.62]:
			b.box("paint:#7d5b3f", Vector3(1.9, 0.34, 0.3), KitMesh.xf(Vector3(0, 0.17, sz)), 0.03))
	var coil: Node3D = _piece(root, "Coil", Vector3(30.0, 1.12, 2.0), func(b: KitMesh.Builder) -> void:
		var lie: Transform3D = KitMesh.xf(Vector3(0.75, 0, 0), Vector3(0, 0, 90))
		for k: int in 3:
			b.add(IRON, AnvilHubs.ring(0.5 + k * 0.17, 0.53 + k * 0.17, -0.012, 1.512, 28), lie)
		b.add("paint:#2f62a0", KitMesh.bevel_cylinder(1.015, 0.1, 0.01, 28), KitMesh.xf(Vector3(0.05, 0, 0), Vector3(0, 0, 90))))
	_clean(coil, "Copper", Color(0.52, 0.25, 0.12), func(b: KitMesh.Builder) -> void:
		b.add("steel", AnvilHubs.ring(0.42, 1.0, 0.0, 1.5, 28), KitMesh.xf(Vector3(0.75, 0, 0), Vector3(0, 0, 90))))
	_piece(coil, "Nut", Vector3(0, 1.0, 0), func(b: KitMesh.Builder) -> void:
		b.add(BRASS, AnvilHubs.ring(0.13, 0.27, 0.0, 0.22, 6), Transform3D.IDENTITY))
	_puffs(root, "Dust", Vector3(30.0, 0.3, 2.0), DUST, 14, 1.6, 1.5, Vector3(0, 0.6, 0), 1.6)


## Furnace Row: the sign's seven letters on their own, dark ones behind them, and the mug's steam.
static func _sign(root: Node3D) -> void:
	var board := Node3D.new()
	board.name = "Board"
	board.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(26, 0, 2)) * KitMesh.xf(Vector3(0, 10.2, 2.6))
	root.add_child(board)
	var word: String = "CANTEEN"
	board.add_child(_letters("Dark", word, Vector3(0, 0, 0.225), Color(0.3, 0.23, 0.18)))
	var font: Font = ThemeDB.fallback_font
	var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	for k: int in word.length():
		var left: float = font.get_string_size(word.left(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
		var right: float = font.get_string_size(word.left(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
		board.add_child(_letters("L%d" % k, word[k], Vector3(((left + right) * 0.5 - wide * 0.5) * 0.0215, 0, 0.26), Color(1.0, 0.84, 0.52)))
	_puffs(root, "Steam", Vector3(23.4, 15.6, 2.0), STEAM, 12, 2.6, 2.0, Vector3(0, 3.2, 0), 0.8)


static func _letters(called: String, text: String, at: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.name = called
	l.text = text
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = 0.0215
	l.modulate = color
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.visibility_range_end = 220.0
	l.visible = false
	return l


## Tipple Junction: five signals along the near siding, at clear.
static func _signals(root: Node3D) -> void:
	var line: Array[float] = [-19.5, -13.0, -6.6, 15.5, 22.0]
	for k: int in line.size():
		var at := Vector3(line[k], 0, -15.1)
		_piece(root, "Post%d" % k, at, func(b: KitMesh.Builder) -> void:
			b.box("concrete", Vector3(0.7, 0.4, 0.7), KitMesh.xf(Vector3(0, 0.2, 0)), 0.05)
			b.rod(CREAM, Vector3(0, 0.3, 0), Vector3(0, 6.4, 0), 0.11, 8)
			b.rod(DARK, Vector3(0, 0.3, 0), Vector3(0, 1.5, 0), 0.125, 8)
			b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.18, 0, 1), Vector3(0.03, 0.6, 0), Vector3(0, 0.6, 0)]), 6), KitMesh.xf(Vector3(0, 6.4, 0)))
			b.box(DARK, Vector3(0.36, 0.95, 0.26), KitMesh.xf(Vector3(-0.32, 5.35, 0.1)), 0.04)
			b.rod("steel", Vector3(0.16, 0.5, 0), Vector3(0.16, 5.4, 0), 0.02, 5))
		var arm: Node3D = _piece(root, "Arm%d" % k, at + Vector3(0, 5.7, 0.2), func(b: KitMesh.Builder) -> void:
			b.box(RED, Vector3(2.3, 0.44, 0.06), KitMesh.xf(Vector3(1.05, 0, 0)), 0.012)
			b.box(CREAM, Vector3(0.28, 0.45, 0.07), KitMesh.xf(Vector3(1.75, 0, 0)), 0.01)
			b.add(DARK, KitMesh.bevel_cylinder(0.17, 0.12, 0.02, 12), KitMesh.xf(Vector3(0, 0, -0.04), Vector3(90, 0, 0))))
		arm.rotation.z = deg_to_rad(-48.0)
		for lamp: Array in [["Red", 5.6, "trim:red"], ["Green", 5.12, "trim:green"]]:
			var light: Node3D = _piece(root, "%s%d" % [lamp[0], k], at + Vector3(-0.32, lamp[1], 0.24), func(b: KitMesh.Builder) -> void:
				b.add(lamp[2], KitMesh.bevel_cylinder(0.13, 0.05, 0.015, 12), KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0))))
			light.visible = lamp[0] == "Green"


## Slagback: a cage inside the winding tower, its wheel under the deck, and the weight that balances it.
static func _hoist(root: Node3D) -> void:
	var at := Vector3(-24.0, 0, -5.0)
	_piece(root, "Beam", at + Vector3(0, 17.0, 0), func(b: KitMesh.Builder) -> void:
		b.rod("steel", Vector3(0.72, 0, -2.0), Vector3(0.72, 0, 2.0), 0.09, 8)
		for sz: float in [-1.0, 1.0]:
			b.box(IRON, Vector3(3.8, 0.3, 0.2), KitMesh.xf(Vector3(0, 0, sz * 0.9)), 0.03))
	_piece(root, "Sheave", at + Vector3(0.72, 17.0, 0), func(b: KitMesh.Builder) -> void:
		b.add("hazard", AnvilHubs.ring(0.56, 0.76, -0.12, 0.12, 24), KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)))
		for k: int in 5:
			var a: float = TAU * k / 5.0
			b.rod(CREAM if k == 0 else IRON, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.62, 0.06, 6))
	var cage: Node3D = _piece(root, "Cage", at + Vector3(0, 4.8, 0), func(b: KitMesh.Builder) -> void:
		b.box(IRON, Vector3(1.8, 0.16, 1.8), KitMesh.xf(Vector3(0, 0.08, 0)), 0.03)
		b.box("hazard", Vector3(1.86, 0.2, 1.86), KitMesh.xf(Vector3(0, 2.2, 0)), 0.03)
		for sx: float in [-0.84, 0.84]:
			for sz: float in [-0.84, 0.84]:
				b.rod(CREAM, Vector3(sx, 0.1, sz), Vector3(sx, 2.2, sz), 0.08, 6)
			b.rod(CREAM, Vector3(sx, 0.75, -0.84), Vector3(sx, 0.75, 0.84), 0.05, 5)
			b.rod(CREAM, Vector3(sx, 0.4, -0.84), Vector3(sx, 0.4, 0.84), 0.05, 5)
		b.rod(CREAM, Vector3(-0.84, 0.4, 0.84), Vector3(0.84, 0.4, 0.84), 0.05, 5)
		b.rod("steel", Vector3(0, 2.3, 0), Vector3(0, 2.6, 0), 0.06, 6))
	_rope(root, "Rope", at + Vector3(0, 17.1, 0), cage, 2.6, 0.04)
	var weight: Node3D = _piece(root, "Weight", at + Vector3(1.45, 14.6, 0), func(b: KitMesh.Builder) -> void:
		b.box(RUST, Vector3(0.42, 1.3, 0.8), Transform3D.IDENTITY, 0.05)
		b.box(CREAM, Vector3(0.44, 0.16, 0.82), KitMesh.xf(Vector3(0, 0.3, 0)), 0.02))
	_rope(root, "Rope2", at + Vector3(1.45, 17.1, 0), weight, 0.6, 0.04)
	_piece(cage, "Slag", Vector3(0, 0.16, 0), func(b: KitMesh.Builder) -> void:
		for k: int in 6:
			var a: float = k * 1.9
			b.add([RUST, DARK, IRON][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.6, 0.5, 0.52)), Vector3(cos(a) * 0.36, 0.05 + 0.1 * (k % 2), sin(a) * 0.36)))).visible = false
	var pot := Node3D.new()
	pot.name = "Pot"
	pot.position = Vector3(0, 0.16, 0)
	pot.scale = Vector3.ONE * 1.35
	pot.visible = false
	cage.add_child(pot)
	_clean(pot, "Clay", Color(0.72, 0.33, 0.17), func(b: KitMesh.Builder) -> void:
		b.add(CLAY, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.28, 0, 1), Vector3(0.42, 0.5, 0), Vector3(0.48, 0.5, 1), Vector3(0.5, 0.64, 1), Vector3(0.4, 0.64, 1), Vector3(0, 0.56, 0)]), 18), Transform3D.IDENTITY))
	_clean(pot, "Leaves", Color(0.36, 0.62, 0.22), func(b: KitMesh.Builder) -> void:
		b.rod(CLAY, Vector3(0, 0.55, 0), Vector3(0.03, 1.15, 0), 0.03, 6)
		for side: float in [-1.0, 1.0]:
			b.add(CLAY, KitMesh.pebble(1), Transform3D(Basis(Vector3.BACK, side * 0.5).scaled(Vector3(0.3, 0.08, 0.16)), Vector3(side * 0.17, 0.82, 0))))
	_clean(pot, "Petals", Color(0.98, 0.76, 0.2), func(b: KitMesh.Builder) -> void:
		for k: int in 6:
			var a: float = TAU * k / 6.0
			b.add(CLAY, KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3(0.18, 0.18, 0.09)), Vector3(0.03 + cos(a) * 0.17, 1.2 + sin(a) * 0.17, 0.02))))
	_clean(pot, "Heart", Color(0.4, 0.22, 0.1), func(b: KitMesh.Builder) -> void:
		b.add(CLAY, KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3(0.14, 0.14, 0.22)), Vector3(0.03, 1.2, 0.02))))
	_puffs(root, "Dust", at + Vector3(0, 4.7, 0), DUST, 12, 1.8, 1.3, Vector3(0, -0.4, 0), 1.2)


## Stillwater: a spout off the outflow pipe, a round trough under it, a tall glass gauge on the tower.
static func _pump(root: Node3D) -> void:
	var at := Vector3(12.6, 0, -14.5)
	_piece(root, "Trough", at, func(b: KitMesh.Builder) -> void:
		b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(1.1, 0, 1), Vector3(1.4, 0.15, 1), Vector3(1.4, 0.85, 1), Vector3(1.55, 0.88, 1), Vector3(1.55, 1.02, 1), Vector3(1.2, 1.02, 1), Vector3(1.15, 0.2, 0), Vector3(0, 0.2, 0)]), 28), Transform3D.IDENTITY)
		b.add(IRON, KitMesh.bevel_cylinder(1.43, 0.08, 0.01, 28), KitMesh.xf(Vector3(0, 0.5, 0)))
		var pipe := PackedVector3Array([Vector3(0, 3.0, -2.7), Vector3(0, 3.35, -2.1), Vector3(0, 3.4, -1.3), Vector3(0, 3.1, -0.65), Vector3(0, 2.75, -0.5)])
		b.tube("paint:#2f8f86", pipe, 0.2, 12)
		b.cyl(BRASS, 0.27, 0.16, KitMesh.xf(Vector3(0, 2.68, -0.49)), 0.03, 14)
		b.cyl(BRASS, 0.12, 0.3, KitMesh.xf(Vector3(0, 3.5, -1.7)), 0.02, 8)
		b.add(RED, AnvilHubs.ring(0.16, 0.24, 0.0, 0.05, 16), KitMesh.xf(Vector3(0, 3.8, -1.7))))
	_water(root, "Water", at + Vector3(0, 0.86, 0), 1.17)
	_water(root, "Jet", at + Vector3(0, 2.72, -0.48), 0.13, 1.9).visible = false
	_puffs(root, "Cough", at + Vector3(0, 2.6, -0.45), STEAM, 10, 1.3, 0.9, Vector3(0, 0.3, 1.0), 0.5)
	_puffs(root, "Splash", at + Vector3(0, 0.9, -0.4), WET, 12, 0.7, 0.28, Vector3(0, 1.6, 0), 0.8, 6.0)
	var duck := MeshInstance3D.new()
	duck.name = "Duck"
	duck.mesh = AssetLib.model_mesh_lite("rubber_duck_toy", 4000)
	duck.position = at + Vector3(0, 0.84, 0.35)
	duck.scale = Vector3.ONE * (0.55 / maxf(duck.mesh.get_aabb().size.y, 0.01))
	duck.visible = false
	root.add_child(duck)
	var gauge := Node3D.new()
	gauge.name = "Gauge"
	gauge.transform = Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(6.4, 7.4, -16.9)) * KitMesh.xf(Vector3(0, 0, 2.55), Vector3(-1.5, 0, 0))
	root.add_child(gauge)
	_piece(gauge, "Case", Vector3.ZERO, func(b: KitMesh.Builder) -> void:
		b.box(DARK, Vector3(0.95, 5.0, 0.12), KitMesh.xf(Vector3(0, 2.4, -0.2)), 0.03)
		for y: float in [-0.12, 4.86]:
			b.cyl(BRASS, 0.34, 0.26, KitMesh.xf(Vector3(0, y - 0.08, 0)), 0.04, 14)
		for k: int in 9:
			b.box(CREAM, Vector3(0.2 if k % 4 else 0.32, 0.06, 0.03), KitMesh.xf(Vector3(0.34, 0.4 + k * 0.5, -0.12)), 0.005))
	_piece(gauge, "Level", Vector3(0, 0.12, 0), func(b: KitMesh.Builder) -> void:
		b.cyl("paint:#2f9fc0", 0.2, 4.4, Transform3D.IDENTITY, 0.02, 14)).scale.y = 0.8
	_piece(gauge, "Float", Vector3(0, 3.7, 0), func(b: KitMesh.Builder) -> void:
		b.add(RED, KitMesh.bevel_cylinder(0.27, 0.22, 0.08, 14), KitMesh.xf(Vector3(0, -0.06, 0))))


## Barge Cut: the last length of the chute, and an iron tub hung under it on chains.
static func _loader(root: Node3D) -> void:
	var at := Vector3(-6.0, 7.7, -31.65)
	_piece(root, "Collar", at, func(b: KitMesh.Builder) -> void:
		b.add("hazard", AnvilHubs.ring(0.56, 0.8, 0.0, 0.36, 18), Transform3D.IDENTITY)
		b.rod(IRON, Vector3(-1.35, 0.18, 0), Vector3(1.35, 0.18, 0), 0.1, 8))
	var chute: Node3D = _piece(root, "Chute", at, func(b: KitMesh.Builder) -> void:
		b.add("paint:#c96a3a", AnvilHubs.ring(0.4, 0.5, -0.3, 2.4, 16), Transform3D.IDENTITY)
		b.add(RED, AnvilHubs.ring(0.42, 0.56, -0.42, -0.12, 16), Transform3D.IDENTITY))
	var tub: Node3D = _piece(root, "Tub", at + Vector3(0, 0.18, 0), func(b: KitMesh.Builder) -> void:
		for sx: float in [-1.0, 1.0]:
			b.rod("steel", Vector3(sx * 1.25, 0, 0), Vector3(sx * 1.3, -2.5, 0), 0.05, 6)
			b.box(IRON, Vector3(0.2, 0.5, 0.5), KitMesh.xf(Vector3(sx * 1.3, -2.6, 0)), 0.03)
		b.add("paint:#a8452a", KitMesh.lathe(PackedVector3Array([Vector3(0, -4.0, 0), Vector3(0.85, -4.0, 1), Vector3(1.22, -2.5, 0), Vector3(1.32, -2.5, 1), Vector3(1.32, -2.3, 1), Vector3(1.14, -2.3, 1), Vector3(0.8, -3.7, 0), Vector3(0, -3.7, 0)]), 22), Transform3D.IDENTITY)
		b.add(IRON, KitMesh.bevel_cylinder(1.12, 0.14, 0.02, 22), KitMesh.xf(Vector3(0, -3.2, 0))))
	_piece(tub, "Heap", Vector3(0, -3.6, 0), func(b: KitMesh.Builder) -> void:
		b.add(RUST, KitMesh.lathe(PackedVector3Array([Vector3(0.8, 0, 0), Vector3(1.05, 1.1, 1), Vector3(0.5, 1.55, 0), Vector3(0, 1.75, 0)]), 14), Transform3D.IDENTITY)
		for k: int in 9:
			var a: float = k * 2.4
			var r: float = 0.25 + 0.08 * k
			b.add([RUST, DARK, "paint:#8a5236"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 0.24), Vector3(cos(a) * r, 1.62 - r * 0.5, sin(a) * r)))).scale.y = 0.45
	var ore: CPUParticles3D = _puffs(chute, "Ore", Vector3(0, -0.4, 0), Color.WHITE, 26, 0.55, 0.0, Vector3(0, -3.0, 0), 0.25, 6.0)
	var lump := KitMesh.Builder.new(5, {}, "repaired")
	lump.add(RUST, KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.22), Vector3.ZERO))
	ore.mesh = KitMesh.instance(lump, "repaired", false).mesh
	ore.material_override = _plain(Color(0.36, 0.2, 0.13))
	ore.one_shot = false
	ore.explosiveness = 0.0
	ore.emission_sphere_radius = 0.25
	_puffs(root, "Dust", at + Vector3(0, -1.9, 0), DUST, 14, 2.2, 1.5, Vector3(0, 0.9, 0), 1.2)
	_piece(root, "Pebble", at + Vector3(0, -1.9, 0), func(b: KitMesh.Builder) -> void:
		b.add("paint:#c98a4a", KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3.ONE * 0.34), Vector3.ZERO))).visible = false


## Bucket Bend: the wheel and its arm are the landmark's own; here are the arm's stays, which have to
## follow it (the base's are fixed), and the water it digs in. All in the machine's metres.
static func _bucket_wheel(root: Node3D) -> void:
	var frame := Node3D.new()
	frame.name = "Frame"
	frame.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(159.8)).scaled(Vector3.ONE * 1.5), Vector3(-4.6, 0, 18.5))
	root.add_child(frame)
	root.set_meta("boom", true)
	for k: int in 4:
		var stay: Node3D = _piece(frame, "Stay%d" % k, _stay_top(k), func(b: KitMesh.Builder) -> void:
			b.rod("steel", Vector3.ZERO, Vector3(1, 0, _stay_end(k, 0.0).z - _stay_top(k).z), 0.045, 5))
		var now: Vector2 = _stay_pose(k, 0.0)
		stay.rotation.z = now.x
		stay.scale.x = now.y
		stay.visible = false
	var low := Vector3(17.6, 0.75, -1.3)
	_puffs(frame, "Splash", low, WET, 16, 1.0, 0.4, Vector3(0, 2.6, 0), 1.6, 6.0)
	_puffs(frame, "Drip", low + Vector3(0, 1.6, 0), WET, 14, 1.2, 0.16, Vector3(0, -0.4, 0), 1.2, 4.0)
	_puffs(frame, "Breath", Vector3(-5.0, 7.4, 0), STEAM, 10, 2.4, 1.3, Vector3(0, 1.6, 0), 0.7)


static func _stay_top(k: int) -> Vector3:
	return Vector3(-1.5, 12.9, -0.25 if k < 2 else 0.25)


static func _stay_end(k: int, turn: float) -> Vector3:
	var out := Vector3(15.0, 0.75, 0) if k % 2 == 0 else Vector3(8.8, 0.9, 0)
	return AnvilReclaimer.HINGE + Basis(Vector3.BACK, deg_to_rad(3.0) + turn) * (out + Vector3(0, 0, -0.5 if k < 2 else 0.5))


## Its angle and its length when the arm has turned by `turn`.
static func _stay_pose(k: int, turn: float) -> Vector2:
	var way: Vector3 = _stay_end(k, turn) - _stay_top(k)
	return Vector2(atan2(way.y, way.x), Vector2(way.x, way.y).length())


## [[stay, angle, length]] for the arm turned by `turn` from rest.
static func stays_at(rig_: Node3D, turn: float) -> Array:
	var out: Array = []
	for k: int in 4:
		var pose: Vector2 = _stay_pose(k, turn)
		out.append([rig_.find_child("Stay%d" % k, true, false), pose.x, pose.y])
	return out


## Raincatch: five cups on a post under the Great Funnel. Each fills, tips into the next, comes back.
static func _rain_cups(root: Node3D) -> void:
	var at := Vector3(4.0, 0, -25.2)
	_piece(root, "Frame", at, func(b: KitMesh.Builder) -> void:
		b.box("concrete", Vector3(1.5, 0.4, 1.0), KitMesh.xf(Vector3(0, 0.2, -0.5)), 0.06)
		b.rod(IRON, Vector3(0, 0.3, -0.55), Vector3(0, 8.2, -0.55), 0.13, 10)
		b.tube("paint:#4a7f93", PackedVector3Array([Vector3(0, 8.3, -2.6), Vector3(0, 8.5, -1.6), Vector3(0, 8.4, -0.5), Vector3(-0.3, 8.15, 0), Vector3(-0.42, 7.85, 0.05)]), 0.17, 10)
		for k: int in 5:
			var p: Vector3 = _cup_at(k)
			b.rod(IRON, Vector3(0, p.y, -0.55), Vector3(p.x, p.y, -0.55), 0.06, 6)
			b.rod("steel", Vector3(p.x, p.y, -0.6), Vector3(p.x, p.y, 0.05), 0.05, 6)
		b.add("paint:#7d5b3f", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.7, 0, 1), Vector3(0.82, 0.5, 0), Vector3(0.76, 1.0, 1), Vector3(0.66, 1.0, 1), Vector3(0.66, 0.2, 0), Vector3(0, 0.2, 0)]), 18), KitMesh.xf(Vector3(0, 0, 0.35)))
		for y: float in [0.22, 0.72]:
			b.add(IRON, KitMesh.bevel_cylinder(0.83, 0.08, 0.01, 18), KitMesh.xf(Vector3(0, y, 0.35))))
	for k: int in 5:
		var cup: Node3D = _piece(root, "Cup%d" % k, at + _cup_at(k), func(b: KitMesh.Builder) -> void:
			b.add([BRASS, "paint:#4a7f93", CREAM][k % 3], KitMesh.lathe(PackedVector3Array([Vector3(0, -0.42, 0), Vector3(0.3, -0.42, 1), Vector3(0.56, 0.05, 0), Vector3(0.6, 0.2, 1), Vector3(0.52, 0.2, 1), Vector3(0.26, -0.34, 0), Vector3(0, -0.34, 0)]), 20), KitMesh.xf(Vector3(0, 0, 0.3))))
		_water(cup, "In%d" % k, Vector3(0, 0.02, 0.3), 0.5).visible = false
	for k: int in 6:
		var top: Vector3 = Vector3(-0.42, 7.75, 0.15) if k == 0 else _cup_at(k - 1) * Vector3(0, 1, 1) + Vector3(_cup_at(k).x * 0.3 if k < 5 else 0.0, 0.0, 0.3)
		_water(root, "Fall%d" % k, at + top, 0.08, 1.05).visible = false
	_water(root, "Barrel", at + Vector3(0, 0.85, 0.35), 0.67)
	_puffs(root, "Splash", at + Vector3(0, 0.95, 0.35), WET, 12, 0.8, 0.3, Vector3(0, 2.0, 0), 0.8, 6.0)


static func _cup_at(k: int) -> Vector3:
	return Vector3(-0.42 if k % 2 == 0 else 0.42, 6.7 - k * 1.12, 0)


## Kiln Street: a lid over each of the three kilns, its smoke, the glow of its door, and one ring.
static func _kilns(root: Node3D) -> void:
	var kilns: Array = [[Vector3(-24.5, 19.0, -28.5), 5.6, 0.0], [Vector3(-7.0, 24.0, -29.5), 6.6, 0.0], [Vector3(10.5, 17.0, -28.0), 5.2, 0.3]]
	for k: int in kilns.size():
		var top: Vector3 = kilns[k][0]
		var r: float = float(kilns[k][1]) * 0.34
		_piece(root, "Lid%d" % k, top + Vector3(0, 0.12, 0), func(b: KitMesh.Builder) -> void:
			b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(r + 0.1, 0, 1), Vector3(r + 0.14, 0.18, 1), Vector3(0.4, 0.75, 0), Vector3(0.2, 0.8, 1), Vector3(0, 0.8, 0)]), 20), Transform3D.IDENTITY)
			b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.8, 0), Vector3(0.16, 0.8, 1), Vector3(0.3, 1.1, 1), Vector3(0, 1.3, 0)]), 10), Transform3D.IDENTITY))
		_puffs(root, "Puff%d" % k, top + Vector3(0, 0.6, 0), SMOKE, 12, 3.2, 3.2, Vector3(0, 4.2, 0), r * 0.7)
		_puffs(root, "Wisp%d" % k, top + Vector3(0, 0.6, 0), STEAM, 5, 1.6, 1.4, Vector3(0, 2.6, 0), 0.6)
		var door: Transform3D = Transform3D(Basis(Vector3.UP, kilns[k][2]), top * Vector3(1, 0, 1)) * KitMesh.xf(Vector3(0, 0, float(kilns[k][1]) + 0.14))
		var glow: Node3D = _piece(root, "Door%d" % k, door.origin, func(b: KitMesh.Builder) -> void:
			for q: int in 4:
				b.add("trim:#ff8a3a", KitMesh.bevel_box(Vector3(1.1, 0.12, 0.05), 0.01), KitMesh.xf(Vector3(0, 0.5 + q * 0.5, 0))))
		glow.rotation.y = kilns[k][2]
	var light := OmniLight3D.new()
	light.name = "Fire"
	light.position = Vector3(-7.0, 1.8, -21.4)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 0.8
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	root.add_child(light)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.5
	torus.outer_radius = 2.3
	torus.rings = 28
	torus.ring_segments = 8
	ring.mesh = torus
	ring.position = Vector3(-7.0, 25.0, -29.5)
	ring.material_override = _plain(Color(0.78, 0.71, 0.66, 0.75))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	root.add_child(ring)


## Switchback Yard: an iron ball on two rails down the bank: along the second leg, over the first, back.
static func _ball_run(root: Node3D) -> void:
	_piece(root, "Rails", Vector3.ZERO, func(b: KitMesh.Builder) -> void:
		var way: Array[Vector3] = [Vector3(-24.8, 10.6, -21.7), Vector3(1.5, 8.22, -21.7), Vector3(1.5, 3.5, -16.4), Vector3(-14.0, 2.11, -16.4)]
		for k: int in 3:
			var a: Vector3 = way[k]
			var c: Vector3 = way[k + 1]
			var side: Vector3 = (c - a).cross(Vector3.UP).normalized() * 0.2
			for s: float in [-1.0, 1.0]:
				b.rod("steel", a + side * s, c + side * s, 0.05, 6)
			var n: int = int(a.distance_to(c) / 2.6)
			for q: int in n + 1:
				var p: Vector3 = a.lerp(c, float(q) / n) - Vector3(0, 0.09, 0)
				b.rod(IRON, p - side * 1.3, p + side * 1.3, 0.045, 5)
				if k != 1:
					b.rod(IRON, p, p + Vector3(0, -0.5, -0.5), 0.05, 5)
		b.box("paint:#d0661e", Vector3(0.2, 1.3, 1.3), KitMesh.xf(Vector3(-25.0, 10.9, -21.7)), 0.03)
		# The cup it ends in, on a post, under a bell.
		b.rod(IRON, Vector3(-14.8, 0, -16.0), Vector3(-14.8, 5.0, -16.0), 0.1, 8)
		b.rod(IRON, Vector3(-14.8, 4.9, -16.0), Vector3(-14.8, 4.9, -15.1), 0.06, 6)
		b.add("paint:#d0661e", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.4, 0, 1), Vector3(0.75, 0.6, 1), Vector3(0.66, 0.6, 1), Vector3(0.36, 0.1, 0), Vector3(0, 0.1, 0)]), 18), KitMesh.xf(Vector3(-14.8, 1.4, -16.4))))
	_piece(root, "Bell", Vector3(-14.8, 4.85, -15.2), func(b: KitMesh.Builder) -> void:
		b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.62, -1.05, 1), Vector3(0.44, -0.6, 0), Vector3(0.36, -0.2, 0), Vector3(0.12, -0.04, 1), Vector3(0, -0.04, 0)]), 22), Transform3D.IDENTITY)
		b.add(DARK, KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3.ONE * 0.24), Vector3(0, -1.08, 0))))
	for k: int in 2:
		var ball: Node3D = _piece(root, "Ball%d" % k, Vector3(-24.0, 10.98, -21.7), func(b: KitMesh.Builder) -> void:
			b.add([IRON, "paint:#d0661e"][k], _globe(0.46), Transform3D.IDENTITY)
			b.add(CREAM, AnvilHubs.ring(0.44, 0.475, -0.07, 0.07, 22), KitMesh.xf(Vector3.ZERO, Vector3(0, 0, 90))))
		ball.visible = k == 0


# --- Making pieces ------------------------------------------------------------------------------

static func _piece(parent: Node3D, called: String, at: Vector3, fill: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(hash(called), {}, "repaired")
	fill.call(b)
	var piece: MeshInstance3D = KitMesh.instance(b, "repaired", true)
	piece.name = called
	piece.position = at
	piece.visibility_range_end = SEE_M
	parent.add_child(piece)
	return piece


## A small piece in one clean colour: the kit's wear would eat most of it.
static func _clean(parent: Node3D, called: String, color: Color, fill: Callable) -> void:
	_piece(parent, called, Vector3.ZERO, fill).material_override = _plain(color)


## A rope from `top` down to `on`, whose end is `up_m` over that node; it grows as the node goes down.
static func _rope(root: Node3D, called: String, top: Vector3, on: Node3D, up_m: float, r: float, twin: float = 0.0) -> void:
	var rope: Node3D = _piece(root, called, top, func(b: KitMesh.Builder) -> void:
		for sx: float in ([-0.5, 0.5] if twin > 0.0 else [0.0]):
			b.rod(DARK, Vector3(sx * twin, 0, 0), Vector3(sx * twin, -1, 0), r, 5))
	rope.scale.y = top.y - (on.position.y + up_m)
	on.set_meta("rope", [rope, top.y, up_m])


static func _globe(r: float) -> Array:
	var line := PackedVector3Array()
	for k: int in 11:
		var a: float = -PI * 0.5 + PI * k / 10.0
		line.append(Vector3(maxf(cos(a) * r, 0.0), sin(a) * r, 0))
	return KitMesh.lathe(line, 20)


## A disc of water, or a falling string of it `down` metres long.
static func _water(parent: Node3D, called: String, at: Vector3, r: float, down: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = called
	var drum := CylinderMesh.new()
	drum.top_radius = r
	drum.bottom_radius = r if down <= 0.0 else r * 0.7
	drum.height = maxf(down, 0.03)
	drum.radial_segments = 20 if down <= 0.0 else 8
	drum.rings = 0
	mi.mesh = drum
	mi.material_override = _plain(Color(0.2, 0.42, 0.46, 0.92) if down <= 0.0 else Color(0.55, 0.78, 0.82, 0.8))
	(mi.material_override as StandardMaterial3D).roughness = 0.08
	mi.position = at - Vector3(0, down * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	parent.add_child(mi)
	return mi


static func _plain(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## One breath of steam, smoke, dust or drops each time it is restarted. fall: how hard it drops back.
static func _puffs(parent: Node3D, called: String, at: Vector3, color: Color, count: int, secs: float, size: float, way: Vector3, wide: float, fall: float = 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = called
	p.position = at
	p.emitting = false
	p.one_shot = true
	p.local_coords = false
	p.amount = count
	p.lifetime = secs
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide * 0.5
	p.direction = way.normalized()
	p.spread = 28.0
	p.initial_velocity_min = way.length() * 0.6
	p.initial_velocity_max = way.length()
	p.damping_min = 0.0 if fall > 0.0 else way.length() * 0.25
	p.damping_max = p.damping_min
	p.gravity = Vector3.ZERO
	if fall > 0.0:
		p.set_meta("fall", fall)
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.0 if fall > 0.0 else 1.9))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.12, Color.WHITE)
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	if size > 0.0:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_color = color
		m.albedo_texture = _soft_dot()
		m.disable_receive_shadows = true
		quad.material = m
		p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = SEE_M
	parent.add_child(p)
	return p


static func _soft_dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.55))
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 64
		_dot.height = 64
	return _dot
