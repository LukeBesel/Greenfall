extends RefCounted
## The models of the surprises along the lamp roads (ochre_fun_roads.gd), from the art kit in the colours
## of Ochre's bases and camps: +Y up, the foot on the ground, the front on +Z. Each is one mesh a moving
## part, made once and kept, so the second one of a kind costs nothing.

const H := preload("res://planet/planets/ochre/ochre_hinter_props.gd")
const TIMBER: String = "wood:#7a5c3e"
const PLANK: String = "wood:#a98a60"
const FRESH: String = "wood:#c9a673"
const CREAM: String = "paint:#d8d2c4"
const RIG: String = "paint:#d99a1c"
const DOOR: String = "paint:#2f7f7c"
const RED: String = "paint:#a3372a"
const INK := Color(0.13, 0.11, 0.1)
const CHALK := Color(0.93, 0.91, 0.84)
const RUST := Color(0.6, 0.17, 0.1)
const TEAL := Color(0.12, 0.42, 0.42)
const WEAR: float = 0.3

static var _made: Dictionary = {}
static var _water: StandardMaterial3D


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## The mesh of this name, built the first time it is asked for.
static func part(key: String, make: Callable) -> MeshInstance3D:
	if not _made.has(key):
		var b := KitMesh.Builder.new(hash(key) & 0xFFFF, OchreSites.KIT_PALETTE, "repaired")
		make.call(b)
		_less_worn(b)
		_made[key] = H._bake(b, "repaired")
	var mi := MeshInstance3D.new()
	mi.mesh = _made[key]
	# A bottle or a bolt is not to be seen from the lamp before: neither it nor its shadow is drawn there.
	var big: float = (mi.mesh as Mesh).get_aabb().size.length()
	mi.visibility_range_end = clampf(big * 90.0, 45.0, 220.0)
	if big < 0.6:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The same for a small mesh that was not made here.
static func slight(mi: MeshInstance3D) -> void:
	mi.visibility_range_end = 45.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The kit chips paint on every edge, sized for buildings: on a mug or a glove nothing else would be left.
static func _less_worn(b: KitMesh.Builder) -> void:
	for key: String in b.order:
		var cols: PackedColorArray = b.surf[key][2]
		for k: int in cols.size():
			cols[k].r *= WEAR
		b.surf[key][2] = cols


## Painted letters, `high` metres a line, on the plane z = xf's origin; smaller if a line would be more
## than `wide` metres (a translation may be longer than the board).
static func text(parent: Node3D, words: String, xf: Transform3D, high: float, col: Color, face: String = "bold", wide: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.face(face, 1)
	l.font_size = 64
	l.outline_size = 0
	write(l, words, high, wide)
	l.line_spacing = -8.0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.transform = xf
	l.visibility_range_end = 70.0
	parent.add_child(l)
	return l


## One for all of them: nobody changes it.
static func water() -> StandardMaterial3D:
	if _water != null:
		return _water
	var m := StandardMaterial3D.new()
	_water = m
	m.albedo_color = Color(0.36, 0.68, 0.72, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic_specular = 0.7
	return m


## New words on a board that text() made.
static func write(l: Label3D, words: String, high: float, wide: float) -> void:
	if wide > 0.0:
		for line: String in words.split("\n"):
			var w: float = l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * high / 64.0
			high *= minf(1.0, wide / maxf(w, 0.01))
	l.text = words
	l.pixel_size = high / 64.0


static func _posts(b: KitMesh.Builder, half: float, high: float, w: float = 0.1) -> void:
	for sx: float in [-half, half]:
		b.box(TIMBER, Vector3(w, high + 0.4, w), X(Vector3(sx, high * 0.5 - 0.2, 0), Vector3(0, 0, sx * 0.8)), 0.012)


## Stones round a foot, so a post grows out of the ground.
static func _foot(b: KitMesh.Builder, at: Vector3, seed_v: int) -> void:
	for k: int in 4:
		var a: float = TAU * k / 4.0 + seed_v
		H._stone(b, at + Vector3(cos(a) * 0.16, -0.05, sin(a) * 0.16), 0.17 + 0.05 * (k % 2), 70.0 * k, 3 + k)


# --- The rows ------------------------------------------------------------------------------------

## Three planks of Sam's, and the night shift's strip of tin wired on below.
static func sign_board(b: KitMesh.Builder, i: int) -> void:
	_posts(b, 0.86, 2.3)
	for sx: float in [-0.86, 0.86]:
		_foot(b, Vector3(sx, 0, 0), i)
	for k: int in 3:
		b.box(CREAM, Vector3(2.16 - 0.04 * ((k + i) % 2), 0.27, 0.05), X(Vector3(0.01 * k, 1.68 + 0.28 * k, 0.08), Vector3(0, 0, [0.5, -0.4, 0.3][k])), 0.012)
	b.box(RIG, Vector3(2.24, 0.06, 0.07), X(Vector3(0, 2.41, 0.08)), 0.012)
	for sx2: float in [-0.86, 0.86]:
		for k2: int in 3:
			b.add("dark_steel", KitMesh.bolt(0.022, 0.012), X(Vector3(sx2, 1.68 + 0.28 * k2, 0.106), Vector3(90, 0, 0)))
	var tilt: float = [-3.0, 2.2, -1.6, 3.4, 1.4, -2.6, 2.4, -1.2][i % 8]
	b.box("paint:#8fa39c", Vector3(1.86, 0.4 if i == 7 else 0.3, 0.025), X(Vector3(0.05, 1.2, 0.09), Vector3(0, 0, tilt)), 0.006)
	for sx3: float in [-0.84, 0.84]:
		b.rod("dark_steel", Vector3(sx3, 1.2, 0.12), Vector3(sx3, 1.52, 0.12), 0.008, 4)


static func sign_tilt(i: int) -> float:
	return [-3.0, 2.2, -1.6, 3.4, 1.4, -2.6, 2.4, -1.2][i % 8]


static func ladder(b: KitMesh.Builder) -> void:
	for sx: float in [-0.2, 0.2]:
		b.rod(RIG, Vector3(sx, 0, 0), Vector3(sx * 0.86, 2.7, 0), 0.032, 6)
	for k: int in 8:
		b.rod("steel", Vector3(-0.2, 0.28 + 0.31 * k, 0), Vector3(0.2, 0.28 + 0.31 * k, 0), 0.018, 5)


## Two short rows of tread marks: how Lumi signs.
static func tread_print(b: KitMesh.Builder) -> void:
	for sx: float in [-0.13, 0.13]:
		for k: int in 5:
			for s: float in [-1.0, 1.0]:
				b.box(DOOR, Vector3(0.09, 0.024, 0.008), X(Vector3(sx + s * 0.035, 0.05 * k - 0.1, 0), Vector3(0, 0, s * 28.0)), 0.0)


static func paint_pot(b: KitMesh.Builder, col: String) -> void:
	b.cyl("steel", 0.13, 0.24, X(Vector3.ZERO), 0.012, 14)
	b.cyl(col, 0.112, 0.012, X(Vector3(0, 0.236, 0)), 0.0, 14)
	b.box(col, Vector3(0.05, 0.13, 0.012), X(Vector3(0.05, 0.17, 0.128)), 0.004)
	b.rod(TIMBER, Vector3(0.02, 0.12, 0), Vector3(-0.13, 0.46, 0.03), 0.014, 5)


## A standpipe on the old spring line: a concrete foot, a riser with a brass tap, a bucket.
static func tap_stand(b: KitMesh.Builder, i: int) -> void:
	b.box("concrete", Vector3(0.62, 0.22, 0.5), X(Vector3(0, 0.03, -0.12)), 0.03)
	b.rod("paint:#3b6f8a", Vector3(-1.5, 0.1, -0.12), Vector3(1.5, 0.1, -0.12), 0.055, 8)
	for sx: float in [-0.5, 0.5]:
		b.cyl("dark_steel", 0.085, 0.07, X(Vector3(sx, 0.1, -0.12), Vector3(0, 0, 90)), 0.01, 8)
	b.rod("paint:#3b6f8a", Vector3(0, 0.1, -0.12), Vector3(0, 1.24, -0.12), 0.05, 10)
	b.cyl("dark_steel", 0.08, 0.06, X(Vector3(0, 0.98, -0.12)), 0.01, 8)
	b.rod(TIMBER, Vector3(0.0, -0.2, -0.24), Vector3(0, 1.75, -0.24), 0.05, 6)
	b.tube("paint:#c79a3a", PackedVector3Array([Vector3(0, 1.1, -0.12), Vector3(0, 1.1, 0.16), Vector3(0, 0.96, 0.2)]), 0.036, 8, 0.05)
	b.cyl("paint:#c79a3a", 0.05, 0.1, X(Vector3(0, 1.1, 0.04)), 0.01, 8)
	b.box(PLANK, Vector3(0.86, 0.36, 0.03), X(Vector3(0, 1.62, -0.18), Vector3(0, 0, [-3, 2, 4, -2, 1, -4, 0][i % 7])), 0.008)
	bucket(b, Vector3(0, 0.0, 0.24), ["paint:#8a8f90", RED, RIG][i % 3])


static func bucket(b: KitMesh.Builder, at: Vector3, col: String) -> void:
	b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0.13, 0.0, 1), Vector3(0.185, 0.3, 1), Vector3(0.195, 0.31, 1), Vector3(0.17, 0.3, 1), Vector3(0.12, 0.05, 0), Vector3(0, 0.05, 0)]), 14), X(at))
	b.tube("dark_steel", PackedVector3Array([at + Vector3(-0.185, 0.29, 0), at + Vector3(-0.15, 0.2, 0.16), at + Vector3(0, 0.15, 0.215), at + Vector3(0.15, 0.2, 0.16), at + Vector3(0.185, 0.29, 0)]), 0.008, 4, 0.04)


static func tap_wheel(b: KitMesh.Builder) -> void:
	var ring := PackedVector3Array()
	for k: int in 13:
		ring.append(Vector3(cos(TAU * k / 12.0) * 0.095, 0.0, sin(TAU * k / 12.0) * 0.095))
	b.tube(RED, ring, 0.014, 6)
	for k2: int in 2:
		b.box(RED, Vector3(0.18, 0.014, 0.018), X(Vector3.ZERO, Vector3(0, 90.0 * k2, 0)), 0.0)
	b.rod("dark_steel", Vector3(0, -0.07, 0), Vector3(0, 0.02, 0), 0.014, 5)


## Sam's shelf at the end of the spring road: twelve bottles in two rows.
static func shelf(b: KitMesh.Builder) -> void:
	_posts(b, 0.95, 1.15, 0.08)
	for y: float in [0.45, 0.95]:
		b.box(PLANK, Vector3(2.1, 0.045, 0.26), X(Vector3(0, y, 0.04)), 0.01)
	b.box(TIMBER, Vector3(2.0, 0.05, 0.03), X(Vector3(0, 1.12, 0.17)), 0.008)


static func bottle(b: KitMesh.Builder) -> void:
	b.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0, 1), Vector3(0.056, 0.02, 0), Vector3(0.056, 0.19, 0), Vector3(0.022, 0.26, 0), Vector3(0.022, 0.31, 1), Vector3(0, 0.31, 0)]), 10), X(Vector3.ZERO))
	b.cyl("paint:#8a6a44", 0.018, 0.03, X(Vector3(0, 0.305, 0)), 0.004, 6)


static func duck(b: KitMesh.Builder) -> void:
	b.add("paint:#f0b81e", KitMesh.lathe(H._egg(0.06, 0.07), 10), X(Vector3(0, 0.06, 0), Vector3(0, 0, 90)))
	b.add("paint:#f0b81e", KitMesh.lathe(H._egg(0.03, 0.045), 10), X(Vector3(0.06, 0.15, 0)))
	b.box("paint:#d9541e", Vector3(0.045, 0.014, 0.036), X(Vector3(0.112, 0.145, 0)), 0.004)
	for s: float in [-1.0, 1.0]:
		b.cyl("paint:#1c1814", 0.008, 0.006, X(Vector3(0.09, 0.165, s * 0.026), Vector3(s * 70.0, 0, -30)), 0.0, 6)


## The posts of one row of hats; hat k sits at hat_at(n, k).
static func hat_posts(b: KitMesh.Builder, n: int) -> void:
	for k: int in n:
		var p: Vector3 = hat_at(n, k)
		b.box(TIMBER, Vector3(0.09, p.y + 0.3, 0.09), X(Vector3(p.x, p.y * 0.5 - 0.15, p.z), Vector3(0, 13.0 * k, 0)), 0.012)
		b.cyl("dark_steel", 0.06, 0.05, X(p + Vector3(0, -0.04, 0)), 0.008, 8)
		_foot(b, Vector3(p.x, 0, p.z), k)


## Nine places are two rows for a group picture, fewer stand about.
static func hat_at(n: int, k: int) -> Vector3:
	if n >= 9:
		return Vector3(-1.5 + 0.75 * k, 1.05, 0.45) if k < 5 else Vector3(-1.125 + 0.75 * (k - 5), 1.55, -0.35)
	var x: float = (k - (n - 1) * 0.5) * 0.85
	return Vector3(x, 1.25 + 0.22 * ((k * 2 + n) % 3), 0.18 * (k % 2))


## B shift's hats, front on +Z. The last two came from the kitchen.
static func hat(b: KitMesh.Builder, kind: int) -> void:
	var col: String = ["paint:#e9b21a", CREAM, "paint:#e8641c", "paint:#2f7f7c", "paint:#a3372a", "paint:#6b7a3a", "", ""][kind]
	if kind == 6:  # a saucepan
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.21, 0, 1), Vector3(0.215, 0.02, 1), Vector3(0.2, 0.04, 1), Vector3(0.19, 0.22, 1), Vector3(0.16, 0.25, 1), Vector3(0, 0.25, 0)]), 16), X(Vector3.ZERO))
		b.rod("paint:#1c1814", Vector3(0, 0.05, 0.2), Vector3(0, 0.12, 0.56), 0.022, 6)
		return
	if kind == 7:  # a colander
		b.add("paint:#e6dfd0", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.24, 0.025, 1), Vector3(0.21, 0.04, 1), Vector3(0.17, 0.15, 0), Vector3(0.08, 0.22, 0), Vector3(0, 0.23, 0)]), 16), X(Vector3.ZERO))
		for k: int in 14:
			var a: float = TAU * k / 14.0
			b.cyl("paint:#1c1814", 0.012, 0.012, X(Vector3(cos(a) * 0.186, 0.1, sin(a) * 0.186), Vector3(90, 90.0 - rad_to_deg(a), 0)), 0.0, 5)
		b.rod(RED, Vector3(-0.09, 0.03, 0.25), Vector3(0.09, 0.03, 0.25), 0.02, 6)
		return
	b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(0.225, 0, 1), Vector3(0.235, 0.012, 1), Vector3(0.2, 0.03, 1), Vector3(0.195, 0.1, 0), Vector3(0.16, 0.18, 0), Vector3(0.09, 0.225, 0), Vector3(0, 0.235, 0)]), 18), X(Vector3.ZERO))
	b.box(col, Vector3(0.3, 0.022, 0.16), X(Vector3(0, 0.014, 0.24), Vector3(10, 0, 0)), 0.01)  # the peak
	b.box(col, Vector3(0.045, 0.05, 0.36), X(Vector3(0, 0.215, -0.01)), 0.02)                      # the ridge
	if kind % 2 == 0:
		b.cyl("dark_steel", 0.052, 0.05, X(Vector3(0, 0.12, 0.185), Vector3(80, 0, 0)), 0.01, 10)  # a cap lamp
		b.cyl("paint:#f2e6c0", 0.04, 0.012, X(Vector3(0, 0.127, 0.232), Vector3(80, 0, 0)), 0.002, 10)
	else:
		for s: float in [-1.0, 1.0]:  # goggles pushed up
			b.cyl("dark_steel", 0.055, 0.04, X(Vector3(s * 0.062, 0.1, 0.175), Vector3(82, 0, 0)), 0.01, 10)
			b.cyl("paint:#7fb0a8", 0.042, 0.008, X(Vector3(s * 0.062, 0.105, 0.214), Vector3(82, 0, 0)), 0.0, 10)


## A work glove stuffed with straw, wrist down, palm to +Z. curl: thumb and four fingers, 0 straight, 1 shut.
static func glove(b: KitMesh.Builder, curl: Array, col: String = "paint:#c8a05a", mirror: float = 1.0) -> void:
	b.box(RED, Vector3(0.26, 0.1, 0.17), X(Vector3(0, 0.05, 0)), 0.03, 2)
	b.box(col, Vector3(0.22, 0.12, 0.13), X(Vector3(0, 0.14, 0)), 0.03, 2)
	b.box(col, Vector3(0.29, 0.27, 0.14), X(Vector3(0, 0.3, 0)), 0.05, 2)
	b.box("paint:#8f6b36", Vector3(0.21, 0.19, 0.02), X(Vector3(0, 0.3, 0.068)), 0.008)  # the palm patch
	for f: int in 4:
		var c: float = float(curl[f + 1])
		var at := Vector3(mirror * (0.106 - 0.071 * f), 0.42, 0.0)
		var ang: float = 0.0
		var spread: float = mirror * (-5.0 + 3.4 * f) * (1.0 - c)
		for j: int in 3:
			ang += c * (74.0 if j > 0 else 62.0)
			var l: float = [0.085, 0.07, 0.06][j] * (0.86 if f == 3 else 1.0)
			var t: Transform3D = X(at, Vector3(ang, 0, spread))
			b.box(col, Vector3(0.076, l + 0.05, 0.084), t * X(Vector3(0, l * 0.5, 0)), 0.026, 2)
			at = t * Vector3(0, l, 0)
	var tc: float = float(curl[0])
	var tt: Transform3D = X(Vector3(mirror * 0.13, 0.25, 0.02), Vector3(tc * 40.0, 0, mirror * lerpf(-48.0, 30.0, tc)))
	b.box(col, Vector3(0.078, 0.13, 0.08), tt * X(Vector3(0, 0.05, 0)), 0.03, 2)
	b.box(col, Vector3(0.07, 0.1, 0.074), tt * X(Vector3(0, 0.13, 0.01), Vector3(tc * 30.0, 0, mirror * 14.0)), 0.03, 2)


static func stake(b: KitMesh.Builder, high: float) -> void:
	b.box(TIMBER, Vector3(0.08, high + 0.3, 0.08), X(Vector3(0, high * 0.5 - 0.15, 0)), 0.012)
	_foot(b, Vector3.ZERO, 1)


## Sam's head counter: a tin box with three number wheels, a feeler on a spring, a slate under it.
static func counter(b: KitMesh.Builder, i: int) -> void:
	b.box(TIMBER, Vector3(0.11, 2.1, 0.11), X(Vector3(0, 0.8, -0.1)), 0.012)
	_foot(b, Vector3(0, 0, -0.1), i)
	b.box(DOOR, Vector3(0.84, 0.46, 0.2), X(Vector3(0, 1.62, 0.02)), 0.035)
	b.box("dark_steel", Vector3(0.72, 0.31, 0.03), X(Vector3(0, 1.61, 0.12)), 0.01)
	for y: float in [1.735, 1.485]:  # one figure of each wheel shows between these
		b.box(DOOR, Vector3(0.74, 0.14, 0.03), X(Vector3(0, y, 0.18)), 0.008)
	b.box(DOOR, Vector3(0.94, 0.04, 0.36), X(Vector3(0, 1.87, 0.04), Vector3(7, 0, 0)), 0.012)
	for sx: float in [-0.38, 0.38]:
		b.add("steel", KitMesh.bolt(0.018, 0.012), X(Vector3(sx, 1.8, 0.122), Vector3(90, 0, 0)))
	b.box(TIMBER, Vector3(0.86, 0.56, 0.04), X(Vector3(0, 1.05, 0.0)), 0.01)
	b.box("paint:#2b302e", Vector3(0.78, 0.48, 0.02), X(Vector3(0, 1.05, 0.02)), 0.004)


static func digit_wheel(b: KitMesh.Builder) -> void:
	b.add("paint:#e6dfd0", KitMesh.bevel_cylinder(0.13, 0.19, 0.01, 16), X(Vector3(0.095, 0, 0), Vector3(0, 0, 90)))


static func feeler(b: KitMesh.Builder) -> void:
	b.cyl("dark_steel", 0.05, 0.12, X(Vector3(0, -0.06, 0)), 0.01, 8)
	b.rod("steel", Vector3.ZERO, Vector3(0.95, 0.16, 0), 0.014, 5)
	b.box(RED, Vector3(0.22, 0.13, 0.012), X(Vector3(0.88, 0.22, 0)), 0.004)


static func late_flag(b: KitMesh.Builder) -> void:
	b.box("steel", Vector3(0.03, 0.4, 0.02), X(Vector3(0, 0.2, 0)), 0.004)
	b.box(RED, Vector3(0.62, 0.26, 0.03), X(Vector3(0, 0.46, 0)), 0.01)


## A small plate on a stake at the start of a line of the song.
static func plate(b: KitMesh.Builder, w: float) -> void:
	b.box(TIMBER, Vector3(0.08, 1.5, 0.08), X(Vector3(0, 0.55, -0.04)), 0.012)
	_foot(b, Vector3(0, 0, -0.04), 2)
	b.box(DOOR, Vector3(w, 0.46, 0.035), X(Vector3(0, 1.22, 0.02)), 0.012)
	b.box(CREAM, Vector3(w - 0.08, 0.38, 0.012), X(Vector3(0, 1.22, 0.04)), 0.004)


## One bar of the song: a pipe half in the road between two iron shoes. The lower the longer.
static func bar(b: KitMesh.Builder, half: float, col: String, bent: bool) -> void:
	if bent:
		b.tube(col, PackedVector3Array([Vector3(-half, 0.05, 0), Vector3(-0.5, 0.05, 0), Vector3(0.1, 0.1, 0.22), Vector3(0.7, 0.05, 0.05), Vector3(half, 0.05, 0.1)]), 0.06, 8, 0.12)
	else:
		b.rod(col, Vector3(-half, 0.05, 0), Vector3(half, 0.05, 0), 0.065, 10)
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.12, 0.13, 0.22), X(Vector3(sx * half * 0.78, 0.045, 0.02)), 0.02)


## A rain gauge: a post, a glass tube with a brass funnel, a slate for the days.
static func gauge(b: KitMesh.Builder, i: int) -> void:
	b.box(TIMBER, Vector3(0.1, 2.0, 0.1), X(Vector3(-0.45, 0.75, 0)), 0.012)
	_foot(b, Vector3(-0.45, 0, 0), i)
	b.box(TIMBER, Vector3(0.86, 0.66, 0.035), X(Vector3(-0.45, 1.0, 0.07)), 0.01)
	b.box("paint:#2b302e", Vector3(0.78, 0.58, 0.02), X(Vector3(-0.45, 1.0, 0.09)), 0.004)
	b.add("glass", KitMesh.bevel_cylinder(0.055, 0.44, 0.006, 12), X(Vector3(-0.45, 1.42, 0.11)))
	for y: float in [1.46, 1.8]:
		b.box("paint:#c79a3a", Vector3(0.15, 0.03, 0.12), X(Vector3(-0.45, y, 0.09)), 0.006)
	b.add("paint:#c79a3a", KitMesh.lathe(PackedVector3Array([Vector3(0.04, 0, 1), Vector3(0.05, 0.02, 0), Vector3(0.13, 0.12, 1), Vector3(0.12, 0.12, 1), Vector3(0.03, 0.01, 0)]), 12), X(Vector3(-0.45, 1.85, 0.11)))
	b.box(TIMBER, Vector3(0.07, 0.85, 0.07), X(Vector3(0.55, 0.25, -0.1)), 0.01)
	_foot(b, Vector3(0.55, 0, -0.1), i + 2)


const CLOTHS: Array[Array] = [["#a3372a", "#e6dfd0"], ["#2f7f7c", "#2f7f7c"], ["#d99a1c", "#e6dfd0"], ["#3b6f8a", "#a9c3c8"],
	["#8f4a5e", "#c98a92"], ["#e8641c", "#f0c87a"], ["#6b7a3a", "#c7c08a"], ["#5c5650", "#8a8378"]]


## An open umbrella, its handle's foot at the origin; the canopy is apart (umbrella_cloth) so it can open.
static func umbrella_stick(b: KitMesh.Builder) -> void:
	b.rod("dark_steel", Vector3(0, 0.0, 0), Vector3(0, 1.62, 0), 0.016, 6)
	b.cyl(TIMBER, 0.026, 0.26, X(Vector3(0, 0.12, 0)), 0.006, 8)
	b.rod("steel", Vector3(0, 1.6, 0), Vector3(0, 1.74, 0), 0.01, 5)


## Eight panels in two colours, sagging a little between the ribs. Its top is the origin.
static func umbrella_cloth(b: KitMesh.Builder, i: int) -> void:
	var pair: Array = CLOTHS[i % CLOTHS.size()]
	var tip := Vector3(0, 0.0, 0)
	for k: int in 8:
		var a0: float = TAU * k / 8.0
		var a1: float = TAU * (k + 1) / 8.0
		var am: float = (a0 + a1) * 0.5
		var p := PackedVector3Array([tip])
		for r: Array in [[0.42, -0.1, 0.4], [0.72, -0.27, 0.66], [0.84, -0.42, 0.75]]:
			p.append(Vector3(cos(a0) * float(r[0]), float(r[1]), sin(a0) * float(r[0])))
			p.append(Vector3(cos(am) * float(r[2]), float(r[1]) + 0.01, sin(am) * float(r[2])))
			p.append(Vector3(cos(a1) * float(r[0]), float(r[1]), sin(a1) * float(r[0])))
		_cloth(b, "paint:" + str(pair[k % 2]), p)
		b.rod("steel", p[7] + Vector3(0, -0.012, 0), Vector3(0, -0.02, 0), 0.007, 4)


## One panel, both sides: p = the tip, then three rows of three points.
static func _cloth(b: KitMesh.Builder, key: String, p: PackedVector3Array) -> void:
	var tris: Array = [[0, 1, 2], [0, 2, 3]]
	for r: int in 2:
		var o: int = 1 + r * 3
		for c: int in 2:
			tris.append([o + c, o + 3 + c, o + 4 + c])
			tris.append([o + c, o + 4 + c, o + 1 + c])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for q: Vector3 in p:
			v.append(q + Vector3(0, 0.004 * side, 0))
			n.append((Vector3(q.x, 0.9, q.z).normalized()) * side)
		for t: Array in tris:
			for j: int in 3:
				idx.append(base + int(t[j] if side < 0.0 else t[[0, 2, 1][j]]))
	var col := PackedColorArray()
	col.resize(v.size())
	col.fill(Color(0, 1, 0.5, 1))
	var uv := PackedVector2Array()
	uv.resize(v.size())
	b.add(key, [v, n, col, uv, idx], Transform3D.IDENTITY, 0.5, 0.0)


## Sam's own rain: a watering can on a beam, a chain to pull it by.
static func rain_beam(b: KitMesh.Builder) -> void:
	b.box(TIMBER, Vector3(0.12, 3.3, 0.12), X(Vector3(2.0, 1.35, -0.5)), 0.014)
	b.box(TIMBER, Vector3(1.7, 0.1, 0.1), X(Vector3(1.35, 2.95, -0.5)), 0.012)
	b.rod(TIMBER, Vector3(2.0, 2.3, -0.5), Vector3(1.4, 2.92, -0.5), 0.04, 6)
	_foot(b, Vector3(2.0, 0, -0.5), 1)
	b.rod("steel", Vector3(1.8, 2.9, -0.44), Vector3(1.8, 1.15, -0.44), 0.01, 4)
	b.cyl(RED, 0.035, 0.1, X(Vector3(1.8, 1.05, -0.44)), 0.01, 8)


static func watering_can(b: KitMesh.Builder) -> void:
	b.cyl("paint:#5f8a80", 0.2, 0.32, X(Vector3(0, -0.36, 0)), 0.02, 14)
	b.tube("paint:#5f8a80", PackedVector3Array([Vector3(-0.17, -0.3, 0), Vector3(-0.38, -0.12, 0), Vector3(-0.5, -0.02, 0)]), 0.032, 6, 0.05)
	b.add("paint:#c79a3a", KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0, 1), Vector3(0.1, 0.09, 1), Vector3(0, 0.1, 0)]), 12), X(Vector3(-0.49, -0.03, 0), Vector3(0, 0, 52)))
	b.tube("dark_steel", PackedVector3Array([Vector3(-0.16, -0.06, 0), Vector3(-0.08, 0.06, 0), Vector3(0.1, 0.04, 0), Vector3(0.24, -0.12, 0), Vector3(0.19, -0.28, 0)]), 0.018, 6, 0.05)


## A sign nobody has written on yet, its pencil lines still there.
static func blank_board(b: KitMesh.Builder, i: int) -> void:
	_posts(b, 0.72, 2.2)
	for sx: float in [-0.72, 0.72]:
		_foot(b, Vector3(sx, 0, 0), i + 1)
	for k: int in 4:
		b.box(FRESH, Vector3(1.74 + 0.03 * ((k + i) % 2), 0.27, 0.045), X(Vector3(0, 1.22 + 0.28 * k, 0.08), Vector3(0, 0, 0.4 * ((k % 2) * 2 - 1))), 0.01)
	b.box(RIG, Vector3(1.86, 0.06, 0.07), X(Vector3(0, 2.24, 0.08)), 0.012)
	b.box(RIG, Vector3(1.86, 0.05, 0.07), X(Vector3(0, 1.05, 0.08)), 0.012)
	b.box(PLANK, Vector3(0.5, 0.32, 0.4), X(Vector3(1.05, 0.16, 0.35), Vector3(0, 24, 0)), 0.015)


## A flat splash of colour for a painted picture.
static func dab(b: KitMesh.Builder, col: String, size: Vector2, round_: bool) -> void:
	if round_:
		b.cyl("paint:" + col, 0.5, 0.01, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(size.x, 1, size.y)), Vector3.ZERO), 0.0, 20)
	else:
		b.box("paint:" + col, Vector3(size.x, size.y, 0.012), X(Vector3.ZERO), 0.0)


static func dust_sheet(b: KitMesh.Builder) -> void:
	for k: int in 7:
		b.box("paint:#b7a98c", Vector3(0.3, 1.36 - 0.05 * (k % 3), 0.035), X(Vector3(-0.81 + 0.27 * k, -0.62, 0.02 * (k % 2)), Vector3(0, [12, -14, 9, -10, 14, -9, 12][k], 0)), 0.016)
	b.rod("paint:#8a7a5c", Vector3(-0.95, 0.04, 0.0), Vector3(0.95, 0.04, 0.0), 0.022, 6)
