extends RefCounted
## What "Robot of the shift" (awards.gd) puts into the world: the works' notice board (a big one at
## Cinder Gate, a post with one sheet at the other bases), the winner's paper hat and his tin medal.
## y = 0 is the ground, +Z looks at the pad.

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const ACCENT := "paint:#6f3323"
const TIMBER := "paint:#7d5b3f"
const CORK := "paint:#7f5a39"
const ROOF := "paint:#5f6a66"
const ENAMEL := "paint:#cfc5a8"
const PAPER := "paint:#cdc3a6"
const PAPER_OLD := "paint:#b5a57c"
const CONCRETE := "paint:#8d877c"
const PINS: Array[String] = ["paint:#b3372c", "paint:#2f466b", "paint:#e0a52e"]
const RIBBON := "paint:#b3372c"
const TIN := "paint:#8f9592"
const INK := Color(0.13, 0.11, 0.1)
const INK_FADED := Color(0.3, 0.26, 0.22)
const SEE_M: float = 130.0
const READ_M: float = 40.0  # past this no letter can be read
const HAT_SEE_M: float = 60.0

static var _hat: ArrayMesh
static var _newsprint: StandardMaterial3D


## The board. say: {title, name, line, note, past_title, past}, all translated already.
static func board(big: bool, say: Dictionary) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(8310 if big else 8311, {}, "restored")
	if big:
		_big(b)
		for k: int in 2:  # the next winners' hats wait on the shelf
			var spare: MeshInstance3D = hat(0.36)
			spare.position = Vector3(-0.98 + k * 0.42, 0.78, 0.17)
			spare.rotation_degrees.y = 12 - 31 * k
			root.add_child(spare)
		_text(root, say["title"], Vector3(0, 2.3, 0.1), 2.1, 72, INK)
		_sheet_text(root, say, Vector3(-0.48, 1.53, 0.115), 1.1, 1.0, -1.5)
		_text(root, say["past_title"], Vector3(0.68, 1.93, 0.115), 0.8, 40, INK_FADED, 1.2)
		_text(root, say["past"], Vector3(0.67, 1.5, 0.115), 0.82, 34, INK_FADED, 1.2)
	else:
		_small(b)
		_text(root, say["title"], Vector3(0, 1.93, 0.09), 1.12, 40, INK)
		_sheet_text(root, say, Vector3(0, 1.36, 0.1), 0.98, 0.84, 1.0)
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = SEE_M
	root.add_child(mesh)
	return root


static func _big(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(CONCRETE, Vector3(0.36, 0.26, 0.36), KitMesh.xf(Vector3(s * 1.36, 0.06, 0)), 0.04)
		b.box(IRON, Vector3(0.12, 2.75, 0.12), KitMesh.xf(Vector3(s * 1.36, 1.4, 0)), 0.015)
		b.rod(IRON_DARK, Vector3(s * 1.36, 0.95, -0.04), Vector3(s * 1.36, 0.1, -0.75), 0.035, 7)
		b.box(CONCRETE, Vector3(0.26, 0.16, 0.26), KitMesh.xf(Vector3(s * 1.36, 0.04, -0.75)), 0.03)
		for y: float in [0.98, 2.38]:
			b.cyl("steel", 0.028, 0.04, KitMesh.xf(Vector3(s * 1.36, y, 0.055), Vector3(90, 0, 0)), 0.008, 6)
	b.box(TIMBER, Vector3(2.62, 1.68, 0.05), KitMesh.xf(Vector3(0, 1.66, -0.01)), 0.01)
	b.box(CORK, Vector3(2.46, 1.22, 0.03), KitMesh.xf(Vector3(0, 1.5, 0.03)), 0.005)
	for y: float in [0.86, 2.13]:
		b.box(ACCENT, Vector3(2.66, 0.08, 0.1), KitMesh.xf(Vector3(0, y, 0.03)), 0.015)
	for s: float in [-1.0, 1.0]:
		b.box(ACCENT, Vector3(0.08, 1.68, 0.1), KitMesh.xf(Vector3(s * 1.27, 1.66, 0.03)), 0.015)
	b.box(ENAMEL, Vector3(2.4, 0.3, 0.035), KitMesh.xf(Vector3(0, 2.31, 0.05)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.cyl("steel", 0.02, 0.02, KitMesh.xf(Vector3(s * 1.13, 2.31, 0.065), Vector3(90, 0, 0)), 0.004, 8)
	# A tin roof, so the rain leaves the ink alone.
	for s: float in [-1.0, 1.0]:
		b.box(ROOF, Vector3(3.1, 0.035, 0.5), KitMesh.xf(Vector3(0, 2.78, s * 0.2), Vector3(s * 24.0, 0, 0)), 0.008)
		for k: int in 7:
			b.rod(ROOF, Vector3(-1.38 + k * 0.46, 2.905, s * 0.02), Vector3(-1.38 + k * 0.46, 2.71, s * 0.42), 0.018, 5)
	b.rod(IRON, Vector3(-1.56, 2.9, 0), Vector3(1.56, 2.9, 0), 0.035, 7)
	_paper(b, PAPER, Vector2(1.18, 1.12), Vector3(-0.48, 1.51, 0.075), -1.5, 0)
	_paper(b, PAPER_OLD, Vector2(0.88, 1.06), Vector3(0.67, 1.53, 0.075), 1.2, 1)
	_paper(b, PAPER_OLD, Vector2(0.2, 0.12), Vector3(0.16, 1.02, 0.06), 9.0, 2)
	_medal(b, KitMesh.xf(Vector3(-0.98, 1.98, 0.13), Vector3(0, 0, 6)), 1.5)
	# The shelf below: hats, and a pencil on a string.
	b.box(TIMBER, Vector3(2.4, 0.04, 0.34), KitMesh.xf(Vector3(0, 0.75, 0.14)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.rod(IRON_DARK, Vector3(s * 1.0, 0.74, 0.28), Vector3(s * 1.0, 0.52, 0.0), 0.018, 6)
	b.rod("paint:#e0a52e", Vector3(0.62, 0.79, 0.2), Vector3(0.86, 0.79, 0.14), 0.014, 6)
	b.tube(PAPER_OLD, PackedVector3Array([Vector3(0.86, 0.79, 0.14), Vector3(1.0, 0.77, 0.12), Vector3(1.12, 0.92, 0.08), Vector3(1.18, 1.1, 0.06)]), 0.005, 4)


static func _small(b: KitMesh.Builder) -> void:
	b.box(CONCRETE, Vector3(0.44, 0.22, 0.44), KitMesh.xf(Vector3(0, 0.05, -0.08)), 0.04)
	b.box(IRON, Vector3(0.12, 2.2, 0.12), KitMesh.xf(Vector3(0, 1.1, -0.08)), 0.015)
	b.box(TIMBER, Vector3(1.24, 1.3, 0.05), KitMesh.xf(Vector3(0, 1.48, 0)), 0.01)
	for y: float in [0.85, 2.1]:
		b.box(ACCENT, Vector3(1.32, 0.07, 0.09), KitMesh.xf(Vector3(0, y, 0.02)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.box(ACCENT, Vector3(0.07, 1.3, 0.09), KitMesh.xf(Vector3(s * 0.63, 1.48, 0.02)), 0.012)
		b.rod(IRON_DARK, Vector3(s * 0.45, 0.95, -0.04), Vector3(0, 0.5, -0.08), 0.022, 6)
	b.box(ENAMEL, Vector3(1.16, 0.22, 0.03), KitMesh.xf(Vector3(0, 1.94, 0.045)), 0.01)
	b.box(ROOF, Vector3(1.56, 0.035, 0.5), KitMesh.xf(Vector3(0, 2.24, 0.06), Vector3(14, 0, 0)), 0.008)
	for k: int in 4:
		b.rod(ROOF, Vector3(-0.66 + k * 0.44, 2.315, -0.16), Vector3(-0.66 + k * 0.44, 2.205, 0.29), 0.016, 5)
	_paper(b, PAPER, Vector2(1.04, 0.88), Vector3(0, 1.37, 0.06), 1.0, 0)
	_medal(b, KitMesh.xf(Vector3(0.42, 1.78, 0.11), Vector3(0, 0, -7)), 1.1)


## A sheet with a pin in each corner that still has one.
static func _paper(b: KitMesh.Builder, key: String, size: Vector2, at: Vector3, turn: float, pin: int) -> void:
	var t: Transform3D = KitMesh.xf(at, Vector3(0, 0, turn))
	b.box(key, Vector3(size.x, size.y, 0.008), t, 0.002)
	for k: int in 4:
		if (k + pin) % 4 == 3 and size.x > 0.3:
			continue  # one is always missing
		var corner := Vector3((-0.5 if k % 2 == 0 else 0.5) * (size.x - 0.07), (-0.5 if k < 2 else 0.5) * (size.y - 0.07), 0.01)
		b.cyl(PINS[(k + pin) % 3], 0.018, 0.018, t * KitMesh.xf(corner, Vector3(90, 0, 0)), 0.005, 8)


## A ribbon and a disc cut from a tin lid. Hangs from its origin, faces +Z.
static func _medal(b: KitMesh.Builder, t: Transform3D, k: float) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(RIBBON, Vector3(0.034, 0.12, 0.008) * k, t * KitMesh.xf(Vector3(s * 0.02, -0.05, 0) * k, Vector3(0, 0, s * 16.0)), 0.002)
	b.cyl(TIN, 0.062 * k, 0.014 * k, t * KitMesh.xf(Vector3(0, -0.15, -0.004) * k, Vector3(90, 0, 0)), 0.004, 18)
	b.cyl("paint:#e0a52e", 0.036 * k, 0.018 * k, t * KitMesh.xf(Vector3(0, -0.15, -0.004) * k, Vector3(90, 0, 0)), 0.004, 5)


static func medal(k: float) -> MeshInstance3D:
	var b := KitMesh.Builder.new(8312, {}, "restored")
	_medal(b, Transform3D.IDENTITY, k)
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = HAT_SEE_M
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


## The medal as it hangs on the front of a hat `wide` metres across (the robots face -Z).
static func worn_medal(wide: float) -> MeshInstance3D:
	var out: MeshInstance3D = medal(0.8)
	out.position = Vector3(wide * 0.1, 0.2, -wide * 0.31)
	out.rotation_degrees = Vector3(0, 180, 0)
	return out


## A hat folded from an old newspaper, `wide` metres from tip to tip; y = 0 is its rim.
static func hat(wide: float) -> MeshInstance3D:
	if _hat == null:
		_hat = _fold()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _hat
	mesh.scale = Vector3.ONE * wide
	mesh.visibility_range_end = HAT_SEE_M
	return mesh


## One metre from tip to tip: two sheets meeting in a ridge, and the rim turned up round them.
static func _fold() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 12
	for s: float in [-1.0, 1.0]:
		for k: int in n:
			var u0: float = -1.0 + 2.0 * k / n
			var u1: float = -1.0 + 2.0 * (k + 1) / n
			_strip(st, _crown(u0, s, false), _crown(u1, s, false), _crown(u0, s, true), _crown(u1, s, true), s)
			_strip(st, _rim(u0, s, false), _rim(u1, s, false), _rim(u0, s, true), _rim(u1, s, true), s)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _print())
	return mesh


static func _crown(u: float, side: float, top: bool) -> Vector3:
	if top:
		return Vector3(u * 0.47, 0.03 + 0.5 * (1.0 - absf(u)), side * 0.004)
	return Vector3(u * 0.47, 0.0, side * 0.27 * (1.0 - u * u))


static func _rim(u: float, side: float, top: bool) -> Vector3:
	if top:
		return Vector3(u * 0.52, 0.17 + 0.05 * absf(u), side * (0.27 * (1.0 - u * u) + 0.012))
	return Vector3(u * 0.49, -0.01, side * (0.285 * (1.0 - u * u) + 0.006))


static func _strip(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: float) -> void:
	var quad := PackedVector3Array([a, c, b, b, c, d])
	if side < 0.0:
		quad.reverse()
	st.set_smooth_group(-1)
	for p: Vector3 in quad:
		st.set_uv(Vector2(p.x * 1.6 + 0.5, 0.9 - p.y * 1.6))
		st.add_vertex(p)


## Grey columns of print on yellowed paper: nothing to read, plainly a newspaper.
static func _print() -> StandardMaterial3D:
	if _newsprint == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		img.fill(Color(0.74, 0.7, 0.58))
		var rng := RandomNumberGenerator.new()
		rng.seed = 215
		for y: int in range(3, 62, 3):
			for col: int in 3:
				var head: bool = y < 9 and col == 0
				for x: int in range(3 + col * 20, 3 + col * 20 + (17 if not head else 40) - rng.randi() % 5):
					if x < 62 and (head or rng.randf() > 0.12):
						img.set_pixel(x, y, Color(0.2, 0.19, 0.17) if head else Color(0.4, 0.38, 0.33))
		img.generate_mipmaps()
		_newsprint = StandardMaterial3D.new()
		_newsprint.albedo_texture = ImageTexture.create_from_image(img)
		_newsprint.roughness = 0.95
		_newsprint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _newsprint


## The winner's sheet: his name large, why, and the number behind it.
static func _sheet_text(root: Node3D, say: Dictionary, at: Vector3, wide: float, high: float, turn: float) -> void:
	_text(root, say["name"], at + Vector3(0.06 if wide > 1.0 else -0.08, high * 0.36, 0), wide * 0.75, 84 if wide > 1.0 else 72, INK, turn)
	var why: String = say["line"]
	if str(say["note"]) != "":
		why += "\n" + str(say["note"])
	# Long reasons (and longer languages) in a smaller hand, so that they stay on the sheet.
	var size: int = 42 if why.length() < 60 else (35 if why.length() < 105 else 30)
	_text(root, why, at - Vector3(0, high * 0.13, 0), wide * 0.9, size if wide > 1.0 else size - 5, INK, turn)


static func _text(root: Node3D, text: String, at: Vector3, wide: float, size: int, ink: Color, turn: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.font()
	l.font_size = size
	l.outline_size = 0
	l.pixel_size = 0.002
	l.width = wide / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.line_spacing = -4.0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.transform = KitMesh.xf(at, Vector3(0, 0, turn))
	l.visibility_range_end = READ_M
	root.add_child(l)
	return l
