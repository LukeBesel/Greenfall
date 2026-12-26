extends RefCounted
## The odd things of finds.gd and the rack they end up on. Each is drawn by a function of its own
## into a Pen, so the rack can take all of them into one mesh. y = 0 is the ground, +Z the front.

const JobProps := preload("res://planet/planets/anvil/foundry_job_props.gd")
const IRON := "paint:#4a4744"
const DARK := "paint:#33312f"
const SOOT := "paint:#1d1b1a"
const STEEL := "paint:#858d91"  # painted: the kit's bare steel goes black on things this small
const TIN := "paint:#aeb9be"
const RED := "paint:#b5382b"
const BLUE := "paint:#33608f"
const YELLOW := "paint:#e0a52e"
const BRASS := "paint:#c7963f"
const CREAM := "paint:#efe6cf"
const CARD := "paint:#e3d3ab"
const BRICK := "paint:#9c4a33"
const OAK := "wood:#8a6240"
const PINE := "wood:#b58d5f"
const GREEN := "paint:#4f7a4a"
const INK := Color(0.13, 0.11, 0.1)
const CHALK := Color(0.93, 0.92, 0.86)
const SEE_M: float = 110.0
const SIGN_SEE_M: float = 26.0
const COLS: int = 8  # of the rack, on each of its two sides, two shelves high
const COL_M: float = 1.05
const SHELF_Y: Array[float] = [1.3, 0.5]
const SHELF_Z: float = 0.42


## Draws into a builder from a place of its own, and notes the words that belong on the thing.
class Pen:
	var b: KitMesh.Builder
	var at: Transform3D
	var signs: Array[Dictionary] = []  # {k, at, h, color, wide}

	func _init(b_: KitMesh.Builder, at_: Transform3D = Transform3D.IDENTITY) -> void:
		b = b_
		at = at_

	func box(key: String, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO, bevel: float = 0.01, seg: int = 1) -> void:
		b.box(key, size, at * KitMesh.xf(pos, rot), bevel, seg)

	func cyl(key: String, r: float, h: float, pos: Vector3, rot: Vector3 = Vector3.ZERO, bevel: float = 0.008, sides: int = 16) -> void:
		b.cyl(key, r, h, at * KitMesh.xf(pos, rot), bevel, sides)

	func rod(key: String, from: Vector3, to: Vector3, r: float, sides: int = 7) -> void:
		b.rod(key, at * from, at * to, r * at.basis.get_scale().x, sides)

	func tube(key: String, pts: Array[Vector3], r: float, sides: int = 7, bend: float = 0.0) -> void:
		var out := PackedVector3Array()
		for p: Vector3 in pts:
			out.append(at * p)
		var s: float = at.basis.get_scale().x
		b.tube(key, out, r * s, sides, bend * s)

	## profile: [radius, y] pairs from the bottom up.
	func lathe(key: String, profile: Array, pos: Vector3, rot: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
		var out := PackedVector3Array()
		for p: Array in profile:
			out.append(Vector3(p[0], p[1], 0.0))
		b.add(key, KitMesh.lathe(out, sides), at * KitMesh.xf(pos, rot))

	func lump(key: String, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO, variant: int = 0) -> void:
		b.add(key, KitMesh.pebble(variant), at * KitMesh.xf(pos, rot) * Transform3D(Basis().scaled(size), Vector3.ZERO))

	## A ring round `axis`.
	func ring(key: String, centre: Vector3, r: float, thick: float, axis: Vector3 = Vector3.BACK, sides: int = 8, steps: int = 20, part: float = 1.0, from: float = 0.0) -> void:
		var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var v: Vector3 = axis.cross(u).normalized()
		var pts: Array[Vector3] = []
		for k: int in steps + 1:
			var a: float = from + TAU * part * k / steps
			pts.append(centre + (u * cos(a) + v * sin(a)) * r)
		tube(key, pts, thick, sides)

	## A flat strip of metal or cloth along the points (in the XY plane), `wide` in Z.
	func band(key: String, pts: Array[Vector3], wide: float, thick: float = 0.012) -> void:
		for k: int in pts.size() - 1:
			var d: Vector3 = pts[k + 1] - pts[k]
			box(key, Vector3(d.length() + thick, thick, wide), (pts[k] + pts[k + 1]) * 0.5, Vector3(0, 0, rad_to_deg(atan2(d.y, d.x))), 0.003)

	## Word k of the find's "signs", h metres high on a face that looks along +Z of rot.
	func word(k: int, pos: Vector3, h: float, color: Color = INK, rot: Vector3 = Vector3.ZERO, wide: float = 0.0) -> void:
		signs.append({"k": k, "at": at * KitMesh.xf(pos, rot), "h": h * at.basis.get_scale().x, "color": color, "wide": wide})

	func tag(from: Vector3, card: Vector3, size: Vector2 = Vector2(0.16, 0.1), rot: Vector3 = Vector3.ZERO) -> void:
		rod(CREAM, from, card + Vector3(0, size.y * 0.42, 0), 0.004, 4)
		box(CARD, Vector3(size.x, size.y, 0.008), card, rot, 0.002)


## One find on its own, with its words. signs: its "signs" of finds.json.
static func make(id: String, signs: Array = []) -> Node3D:
	var root := Node3D.new()
	var pen := Pen.new(KitMesh.Builder.new(hash(id) % 9000, {}, "restored"))
	draw(id, pen)
	finish(root, pen.b)
	letter(root, pen, signs)
	return root


static func draw(id: String, p: Pen) -> void:
	match id:
		"kettle": _kettle(p)
		"lunchbox": _lunchbox(p)
		"boots": _boots(p)
		"shovel": _shovel(p)
		"cake": _cake(p)
		"horn": _horn(p)
		"tally": _tally(p)
		"flask": _flask(p)
		"ribbon": _ribbon(p)
		"gloves": _gloves(p)
		"doorframe": _doorframe(p)
		"cushion": _cushion(p)
		"tincrane": _tincrane(p)
		"hat": _hat(p)
		"board": _board(p)
		"trophy": _trophy(p)
		"spoon": _spoon(p)
		"lamp": _lamp(p)
		"hammer": _hammer(p)
		"jar": _jar(p)
		"ring": _ring(p)
		"umbrella": _umbrella(p)
		"teapot": _teapot(p)
		"cart": _cart(p)
		"pipesax": _pipesax(p)
		"bell": _bell(p)
		"mask": _mask(p)
		"hooks": _hooks(p)
		"poster": _poster(p)
		"globe": _globe(p)
		"sparks": _sparks(p)
		"mirror": _mirror(p)


static func finish(root: Node3D, b: KitMesh.Builder) -> void:
	JobProps._commit(root, b)
	for n: Node in root.get_children():
		if n is MeshInstance3D:
			(n as MeshInstance3D).visibility_range_end = SEE_M


## The words on a thing: they only draw from close by.
static func letter(root: Node3D, pen: Pen, signs: Array) -> void:
	for s: Dictionary in pen.signs:
		var k: int = int(s["k"])
		if k < signs.size():
			root.add_child(label(TranslationServer.translate(str(signs[k]["text"])), s["at"], s["h"], s["color"], s["wide"]))


static func label(text: String, at: Transform3D, h: float, color: Color, wide: float = 0.0, see_m: float = SIGN_SEE_M) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = h / 36.0  # a capital is about three quarters of the font's size
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.line_spacing = -10.0
	if wide > 0.0:
		l.width = wide / l.pixel_size
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.transform = Transform3D(at.basis.orthonormalized(), at.origin)
	l.visibility_range_end = see_m
	return l


# --- The rack -----------------------------------------------------------------------------------

## Where place k of the rack is: column, side and shelf; its own +Z looks away from the rack.
static func place(k: int) -> Transform3D:
	@warning_ignore("integer_division")
	var side: int = k / (COLS * 2)
	@warning_ignore("integer_division")
	var col: int = (k % (COLS * 2)) / 2
	var x: float = (col - (COLS - 1) * 0.5) * COL_M
	return Transform3D(Basis(Vector3.UP, PI * side), Vector3.ZERO) * Transform3D(Basis(), Vector3(x, SHELF_Y[k % 2], SHELF_Z))


## The rack with what has been found on it, in the order of finds. flags: the two shifts' bunting.
## apart: ids that stand there as nodes of their own.
static func rack(finds: Array, got: Array, flags: bool, title: String, apart: Array[String]) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(7301, {}, "restored")
	var p := Pen.new(b)
	var half: float = COLS * COL_M * 0.5
	for k: int in COLS + 1:
		var x: float = -half + k * COL_M
		if k % 2 == 0:
			p.box(IRON, Vector3(0.09, 3.0, 0.09), Vector3(x, 0.85, 0), Vector3.ZERO, 0.012)
			p.box(DARK, Vector3(0.2, 0.9, 1.3), Vector3(x, -0.38, 0), Vector3.ZERO, 0.03)
		for z: float in [-0.78, 0.78]:
			if k % 2 == 0:
				p.rod(IRON, Vector3(x, 0.05, z), Vector3(x, 2.12, z), 0.032, 8)
			for y: float in SHELF_Y:
				p.box(IRON, Vector3(0.035, 0.1, 0.72), Vector3(x, y - 0.075, z * 0.5), Vector3.ZERO, 0.006)
	p.box("paint:#6f7f74", Vector3(half * 2.0, 1.72, 0.035), Vector3(0, 1.24, 0), Vector3.ZERO, 0.008)
	for y: float in SHELF_Y:
		for side: float in [-1.0, 1.0]:
			for row: int in 3:
				p.box(PINE, Vector3(half * 2.0, 0.035, 0.23), Vector3(0, y - 0.018, side * (0.16 + row * 0.245)), Vector3.ZERO, 0.006)
			p.box(IRON, Vector3(half * 2.0 + 0.04, 0.09, 0.03), Vector3(0, y - 0.045, side * 0.8), Vector3.ZERO, 0.006)
	# A tin roof with a ridge, so that nothing here gets wet.
	for side: float in [-1.0, 1.0]:
		p.box("paint:#7a4636", Vector3(half * 2.0 + 0.5, 0.035, 0.96), Vector3(0, 2.35, side * 0.445), Vector3(16.0 * side, 0, 0), 0.008)
		for k: int in COLS * 2 + 1:
			p.box("paint:#693a2c", Vector3(0.05, 0.03, 0.96), Vector3(-half - 0.1 + k * (half * 2.0 + 0.2) / (COLS * 2), 2.375, side * 0.445), Vector3(16.0 * side, 0, 0), 0.006)
	p.rod(DARK, Vector3(-half - 0.27, 2.49, 0), Vector3(half + 0.27, 2.49, 0), 0.05, 8)
	for side: float in [-1.0, 1.0]:
		for k: int in COLS * 2:  # a card holder for every place, filled or not
			var cell: Transform3D = place(k + (0 if side > 0.0 else COLS * 2))
			var at: Vector3 = cell * Vector3(0, -0.045, 0.4)
			p.box(CARD, Vector3(0.82, 0.075, 0.012), at, Vector3.ZERO, 0.003)
	p.box(IRON, Vector3(3.42, 0.52, 0.05), Vector3(0, 2.82, 0), Vector3.ZERO, 0.012)
	p.box(CREAM, Vector3(3.3, 0.4, 0.08), Vector3(0, 2.82, 0), Vector3.ZERO, 0.012)
	for x: float in [-1.4, 1.4]:
		p.rod(IRON, Vector3(x, 2.4, 0), Vector3(x, 2.6, 0), 0.03, 7)
	# The book everything is written down in, on a desk at the end.
	var desk := Vector3(half + 0.75, 0, 0)
	p.box(OAK, Vector3(0.12, 1.4, 0.12), desk + Vector3(0, 0.2, 0), Vector3.ZERO, 0.015)
	p.box(OAK, Vector3(0.62, 0.05, 0.86), desk + Vector3(0, 0.93, 0), Vector3(0, 0, -20), 0.012)
	p.box(OAK, Vector3(0.05, 0.1, 0.86), desk + Vector3(0.29, 0.87, 0), Vector3(0, 0, -20), 0.01)
	for z: float in [-0.17, 0.17]:
		p.box(CREAM, Vector3(0.44, 0.06, 0.32), desk + Vector3(0.02, 0.985, z), Vector3(-5.0 * signf(z), 0, -20), 0.02)
		for k: int in 6:
			p.box("paint:#8f8672", Vector3(0.012, 0.004, 0.24), desk + Vector3(-0.14 + k * 0.06, 1.076 - k * 0.0218, z), Vector3(-5.0 * signf(z), 0, -20), 0.001)
	p.box(BLUE, Vector3(0.48, 0.03, 0.72), desk + Vector3(0.01, 0.955, 0), Vector3(0, 0, -20), 0.008)
	p.rod(BRASS, desk + Vector3(0.16, 0.94, 0.3), desk + Vector3(0.05, 1.12, 0.36), 0.012, 6)
	if flags:
		for side: float in [-1.0, 1.0]:
			for k: int in 18:
				var x: float = -half + 0.28 + k * (half * 2.0 - 0.56) / 17.0
				p.box(RED if k % 2 else BLUE, Vector3(0.24, 0.2, 0.01), Vector3(x, 2.08 - 0.04 * sin(k * PI / 2.9), side * 0.9), Vector3(0, 0, 4.0 * sin(k * 2.1)), 0.002)
	for k: int in finds.size():
		var id: String = str(finds[k]["id"])
		if not id in got or id in apart:
			continue
		var own := Pen.new(b, place(k).scaled_local(Vector3.ONE * float(finds[k]["shelf"])))
		draw(id, own)
		letter(root, own, finds[k].get("signs", []))
	for k: int in finds.size():
		if str(finds[k]["id"]) in got:
			var card: Transform3D = place(k) * Transform3D(Basis(), Vector3(0, -0.045, 0.409))
			root.add_child(label(TranslationServer.translate(str(finds[k]["name"])), card, 0.032, INK, 0.0, 14.0))
	for side: int in 2:
		var board := Transform3D(Basis(Vector3.UP, PI * side), Vector3.ZERO) * KitMesh.xf(Vector3(0, 2.82, 0.045))
		root.add_child(label(TranslationServer.translate(str(title)), board, 0.17, INK, 0.0, 45.0))
	finish(root, b)
	return root


# --- The Red and Blue shifts ---------------------------------------------------------------------

static func _kettle(p: Pen) -> void:
	p.lathe(RED, [[0, 0], [0.24, 0], [0.3, 0.05], [0.31, 0.14], [0.26, 0.28], [0.15, 0.37], [0.14, 0.39], [0, 0.39]], Vector3.ZERO, Vector3.ZERO, 24)
	p.lathe(RED, [[0.15, 0], [0.16, 0.02], [0.1, 0.06], [0.03, 0.08], [0, 0.08]], Vector3(0, 0.385, 0))
	p.lump(DARK, Vector3(0.035, 0.035, 0.035), Vector3(0, 0.49, 0))
	p.tube(RED, [Vector3(0.24, 0.14, 0), Vector3(0.38, 0.2, 0), Vector3(0.43, 0.33, 0), Vector3(0.5, 0.38, 0)], 0.045, 10, 0.05)
	p.tube(BLUE, [Vector3(-0.2, 0.32, 0), Vector3(-0.22, 0.52, 0), Vector3(-0.1, 0.63, 0), Vector3(0.1, 0.63, 0), Vector3(0.2, 0.52, 0), Vector3(0.19, 0.32, 0)], 0.018, 8, 0.05)
	p.rod(OAK, Vector3(-0.1, 0.63, 0), Vector3(0.1, 0.63, 0), 0.032, 9)
	# Where the red did not quite cover it, and the drips.
	p.cyl(BLUE, 0.262, 0.035, Vector3(0, -0.002, 0), Vector3.ZERO, 0.006, 24)
	for k: int in 4:
		p.lump(BLUE, Vector3(0.05, 0.03, 0.012), Vector3(-0.17 + 0.11 * k, 0.07 + 0.015 * (k % 2), 0.285 - 0.03 * absf(k - 1.5)), Vector3(0, 0, 25 * k), k)
	for x: float in [-0.1, 0.02, 0.15]:
		p.lump(RED, Vector3(0.02, 0.05, 0.014), Vector3(x, 0.03, 0.27 - absf(x) * 0.2))
	p.box(CREAM, Vector3(0.36, 0.09, 0.012), Vector3(0, 0.2, 0.3), Vector3(-15, 0, 0), 0.004)
	p.word(0, Vector3(0, 0.2, 0.312), 0.045, Color(0.16, 0.27, 0.42), Vector3(-15, 0, 0))


static func _lunchbox(p: Pen) -> void:
	p.box(RED, Vector3(0.62, 0.26, 0.32), Vector3(0, 0.14, 0), Vector3.ZERO, 0.03, 2)
	p.box(RED, Vector3(0.62, 0.17, 0.32), Vector3(0, 0.355, 0), Vector3.ZERO, 0.07, 3)
	var seam: Array[Vector3] = []
	for k: int in 65:
		var a: float = k / 64.0 * 4.0
		var side: int = int(a) % 4
		var t: float = (a - floorf(a)) * 2.0 - 1.0
		var hx: float = 0.315
		var hz: float = 0.165
		var at: Vector3 = [Vector3(hx * t, 0, hz), Vector3(hx, 0, -hz * t), Vector3(-hx * t, 0, -hz), Vector3(-hx, 0, hz * t)][side]
		seam.append(at + Vector3(0, 0.272 + 0.007 * (k % 2), 0))
	p.tube(STEEL, seam, 0.019, 6)
	for x: float in [-0.17, 0.17]:
		p.box(STEEL, Vector3(0.07, 0.12, 0.02), Vector3(x, 0.28, 0.17), Vector3.ZERO, 0.006)
		p.lump(STEEL, Vector3(0.035, 0.03, 0.02), Vector3(x, 0.28, 0.185))
	p.tube(DARK, [Vector3(-0.13, 0.43, 0), Vector3(-0.12, 0.51, 0), Vector3(0.12, 0.51, 0), Vector3(0.13, 0.43, 0)], 0.018, 8, 0.03)
	p.word(0, Vector3(0, 0.13, 0.163), 0.06, CHALK)


static func _boots(p: Pen) -> void:
	p.box(PINE, Vector3(0.66, 0.05, 0.56), Vector3(0, 0.025, 0), Vector3.ZERO, 0.01)
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.16
		p.box(SOOT, Vector3(0.19, 0.045, 0.46), Vector3(x, 0.072, 0.02), Vector3(0, 5 * s, 0), 0.015)
		p.box(BLUE, Vector3(0.18, 0.13, 0.26), Vector3(x + 0.012 * s, 0.15, 0.12), Vector3(0, 5 * s, 0), 0.06, 3)
		p.box("paint:#28496c", Vector3(0.185, 0.06, 0.1), Vector3(x + 0.016 * s, 0.12, 0.2), Vector3(0, 5 * s, 0), 0.028, 2)
		p.lathe(BLUE, [[0.09, 0], [0.098, 0.1], [0.1, 0.36], [0.115, 0.37], [0.115, 0.4], [0.092, 0.4], [0.09, 0.37]], Vector3(x, 0.1, -0.09), Vector3.ZERO, 16)
		for k: int in 4:
			p.rod(CREAM, Vector3(x - 0.05, 0.24 + k * 0.05, 0.008), Vector3(x + 0.05, 0.255 + k * 0.05, 0.008), 0.008, 5)
		# The iron, set hard, with the runs where it went over the edge.
		p.cyl(STEEL, 0.093, 0.03, Vector3(x, 0.462, -0.09), Vector3.ZERO, 0.012, 16)
		p.lump(STEEL, Vector3(0.07, 0.025, 0.06), Vector3(x, 0.49, -0.09))
		p.rod(STEEL, Vector3(x + 0.05 * s, 0.5, 0.0), Vector3(x + 0.052 * s, 0.33, 0.016), 0.016, 6)
		p.rod(STEEL, Vector3(x - 0.06 * s, 0.5, -0.01), Vector3(x - 0.062 * s, 0.42, 0.0), 0.013, 6)
	p.tag(Vector3(0.24, 0.45, -0.03), Vector3(0.31, 0.3, 0.05), Vector2(0.15, 0.1), Vector3(0, 20, 8))
	p.word(0, Vector3(0, 0.026, 0.283), 0.032)


static func _shovel(p: Pen) -> void:
	# Stood on its blade; the handle has folded at the hinge and hangs down again.
	var knee := Vector3(0.0, 0.78, 0.0)
	p.box(STEEL, Vector3(0.27, 0.32, 0.022), Vector3(-0.02, 0.17, 0.02), Vector3(-8, 0, 0), 0.01)
	p.box(STEEL, Vector3(0.27, 0.03, 0.07), Vector3(-0.02, 0.33, 0.02), Vector3(-8, 0, 0), 0.01)
	p.rod(STEEL, Vector3(-0.02, 0.2, 0.03), Vector3(-0.015, 0.46, 0.0), 0.028, 8)
	p.rod(RED, Vector3(-0.015, 0.42, 0.0), knee, 0.024, 9)
	p.lump("paint:#6b5a48", Vector3(0.24, 0.05, 0.16), Vector3(-0.02, 0.01, 0.03))
	p.box(BLUE, Vector3(0.075, 0.13, 0.02), knee + Vector3(-0.004, -0.02, 0.032), Vector3.ZERO, 0.004)
	p.box(BLUE, Vector3(0.075, 0.13, 0.02), knee + Vector3(-0.004, -0.02, -0.032), Vector3.ZERO, 0.004)
	p.cyl(BRASS, 0.026, 0.1, knee + Vector3(0, 0, -0.05), Vector3(90, 0, 0), 0.006, 10)
	for y: float in [-0.055, 0.01]:
		p.lump(STEEL, Vector3(0.01, 0.01, 0.008), knee + Vector3(0.0, y, 0.045))
	var grip: Vector3 = knee + Vector3(0.36, -0.42, 0.0)
	p.rod(RED, knee, grip, 0.024, 9)
	var along: Vector3 = (grip - knee).normalized()
	var across: Vector3 = along.cross(Vector3.BACK)
	p.tube(DARK, [grip - along * 0.01, grip + across * 0.075 + along * 0.05, grip + across * 0.075 + along * 0.13, grip - across * 0.075 + along * 0.13, grip - across * 0.075 + along * 0.05, grip - along * 0.01], 0.015, 7)
	p.tag(knee + Vector3(-0.02, -0.03, 0.05), knee + Vector3(-0.13, -0.17, 0.06), Vector2(0.14, 0.09), Vector3(0, 0, -8))


static func _cake(p: Pen) -> void:
	p.lathe(STEEL, [[0, 0], [0.24, 0], [0.4, 0.035], [0.41, 0.045], [0.24, 0.02], [0, 0.02]], Vector3.ZERO, Vector3.ZERO, 26)
	# Two courses of brick; the icing stops short at the corner with the bite.
	for layer: int in 2:
		for k: int in 4:
			var turn: float = 90.0 if layer else 0.0
			var at: Vector3 = Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(-0.13 + (k % 2) * 0.26, 0.075 + layer * 0.1, -0.07 + (k / 2) * 0.14)
			p.box(BRICK, Vector3(0.25, 0.095, 0.132), at, Vector3(0, turn, 0), 0.01)
	p.box("paint:#f0d9d2", Vector3(0.56, 0.07, 0.42), Vector3(-0.02, 0.27, -0.045), Vector3.ZERO, 0.03, 2)
	p.box("paint:#f0d9d2", Vector3(0.4, 0.07, 0.2), Vector3(-0.1, 0.27, 0.13), Vector3.ZERO, 0.03, 2)
	for k: int in 9:
		p.lump("paint:#f0d9d2", Vector3(0.035, 0.05 + 0.03 * (k % 3), 0.03), Vector3(-0.27 + k * 0.045, 0.225 - 0.012 * (k % 3), 0.222), Vector3.ZERO, k % 4)
	for k: int in 7:
		p.lump(BLUE, Vector3(0.03, 0.022, 0.03), Vector3(-0.27 + k * 0.085, 0.315, -0.22), Vector3.ZERO, k % 4)
	p.lump("paint:#7d3a28", Vector3(0.09, 0.04, 0.07), Vector3(0.2, 0.225, 0.13), Vector3(0, 30, 0), 1)
	for k: int in 5:
		var at := Vector3(-0.2 + k * 0.09, 0.3, -0.1 + 0.05 * (k % 2))
		p.rod([RED, CREAM][k % 2], at, at + Vector3(0, 0.12 - 0.02 * (k % 3), 0), 0.013, 7)
		p.rod(SOOT, at + Vector3(0, 0.11 - 0.02 * (k % 3), 0), at + Vector3(0.006, 0.145 - 0.02 * (k % 3), 0), 0.004, 4)
	p.word(0, Vector3(-0.1, 0.308, 0.12), 0.028, Color(0.2, 0.33, 0.5), Vector3(-90, 0, 0), 0.36)


static func _horn(p: Pen) -> void:
	p.box(OAK, Vector3(0.5, 0.07, 0.26), Vector3(-0.08, 0.035, 0), Vector3.ZERO, 0.015)
	for x: float in [-0.24, 0.06]:
		p.box(RED, Vector3(0.05, 0.22, 0.1), Vector3(x, 0.17, 0), Vector3.ZERO, 0.01)
		p.ring(RED, Vector3(x, 0.33, 0), 0.055, 0.014, Vector3.RIGHT, 6, 14)
	# The bell of the horn looks along +X and a little to the front.
	p.lathe(BRASS, [[0.03, 0], [0.034, 0.3], [0.045, 0.42], [0.075, 0.52], [0.13, 0.6], [0.2, 0.65], [0.215, 0.655], [0.2, 0.64], [0.12, 0.585], [0.065, 0.5], [0.0, 0.46]], Vector3(-0.32, 0.33, -0.05), Vector3(0, -14, -90), 24)
	p.lathe(DARK, [[0, 0], [0.05, 0.01], [0.085, 0.07], [0.085, 0.13], [0.045, 0.2], [0.03, 0.22], [0, 0.22]], Vector3(-0.53, 0.33, -0.1), Vector3(0, -14, -90), 14)
	# What Blue Shift put in.
	var duck := Vector3(0.3, 0.33, 0.1)
	p.lump("paint:#f2c230", Vector3(0.085, 0.085, 0.085), duck)
	p.lump("paint:#f2c230", Vector3(0.1, 0.07, 0.09), duck + Vector3(-0.05, -0.075, -0.015))
	p.box("paint:#e8762a", Vector3(0.07, 0.024, 0.06), duck + Vector3(0.095, -0.01, 0.024), Vector3(0, -14, 0), 0.01)
	for z: float in [-0.028, 0.062]:
		p.lump(SOOT, Vector3(0.014, 0.018, 0.014), duck + Vector3(0.066 - z * 0.3, 0.035, z))


static func _tally(p: Pen) -> void:
	for x: float in [-0.36, 0.36]:
		p.rod(OAK, Vector3(x, 0, 0.06), Vector3(x * 0.8, 1.05, -0.08), 0.024, 7)
	p.rod(OAK, Vector3(0, 0, -0.34), Vector3(0, 1.0, -0.09), 0.022, 7)
	var tilt := Vector3(-7.5, 0, 0)
	p.box(OAK, Vector3(0.86, 0.68, 0.03), Vector3(0, 0.62, -0.025), tilt, 0.01)
	p.box("paint:#2c3230", Vector3(0.78, 0.6, 0.03), Vector3(0, 0.62, -0.012), tilt, 0.005)
	p.box(OAK, Vector3(0.7, 0.03, 0.08), Vector3(0, 0.27, 0.055), Vector3.ZERO, 0.008)
	p.rod(CREAM, Vector3(0.1, 0.295, 0.06), Vector3(0.18, 0.295, 0.07), 0.01, 6)
	var face: Transform3D = p.at * KitMesh.xf(Vector3(0, 0.62, 0.006), tilt)
	var chalk := Pen.new(p.b, face)
	chalk.box("paint:#d9d7cc", Vector3(0.006, 0.52, 0.004), Vector3(0, 0, 0), Vector3.ZERO, 0.001)
	for side: int in 2:
		var ink: String = ["paint:#e0705f", "paint:#7fb0dc"][side]
		for n: int in 41:
			@warning_ignore("integer_division")
			var five: int = n / 5
			var at := Vector3(-0.34 + side * 0.39 + (five % 3) * 0.105, 0.09 - (five / 3) * 0.12, 0)
			if n % 5 == 4:
				chalk.box(ink, Vector3(0.09, 0.006, 0.004), at + Vector3(0.028, 0, 0.001), Vector3(0, 0, 32), 0.001)
			else:
				chalk.box(ink, Vector3(0.006, 0.07, 0.004), at + Vector3((n % 5) * 0.018, 0, 0), Vector3(0, 0, 4 * sin(n * 2.0)), 0.001)
	for k: int in 2:  # the small lines below
		chalk.box("paint:#b9b8ae", Vector3(0.3 - 0.06 * k, 0.004, 0.003), Vector3(-0.05, -0.24 - 0.025 * k, 0), Vector3(0, 0, 0.6), 0.001)
	p.word(0, Vector3(-0.2, 0.84, -0.019), 0.055, Color(0.93, 0.52, 0.45), tilt)
	p.word(1, Vector3(0.2, 0.84, -0.019), 0.055, Color(0.58, 0.78, 0.95), tilt)


static func _flask(p: Pen) -> void:
	p.lathe(GREEN, [[0, 0], [0.11, 0], [0.125, 0.015], [0.125, 0.4], [0.105, 0.45], [0.08, 0.47], [0, 0.47]], Vector3(-0.1, 0, 0), Vector3.ZERO, 22)
	for y: float in [0.05, 0.36]:
		p.cyl(STEEL, 0.128, 0.022, Vector3(-0.1, y, 0), Vector3.ZERO, 0.004, 22)
	p.lathe(CREAM, [[0.082, 0], [0.09, 0.01], [0.082, 0.13], [0.07, 0.14], [0, 0.14]], Vector3(-0.1, 0.47, 0))
	p.tube(DARK, [Vector3(-0.22, 0.36, 0), Vector3(-0.31, 0.34, 0), Vector3(-0.31, 0.14, 0), Vector3(-0.22, 0.12, 0)], 0.016, 7, 0.04)
	# A mug beside it, washed and put down upside down.
	p.lathe(BLUE, [[0.085, 0], [0.09, 0.005], [0.08, 0.14], [0.07, 0.15], [0, 0.15]], Vector3(0.2, 0, 0.05))
	p.ring(BLUE, Vector3(0.29, 0.075, 0.05), 0.042, 0.011, Vector3.BACK, 6, 14)
	p.rod(CREAM, Vector3(-0.1, 0.49, 0.08), Vector3(-0.03, 0.36, 0.135), 0.005, 4)
	p.box(CARD, Vector3(0.2, 0.13, 0.008), Vector3(-0.02, 0.29, 0.145), Vector3(-3, 6, -7), 0.002)
	p.word(0, Vector3(-0.02, 0.29, 0.153), 0.03, Color(0.65, 0.18, 0.13), Vector3(-3, 6, -7), 0.18)


static func _ribbon(p: Pen) -> void:
	# A present: a plain iron block, and the bow that is the whole point of it.
	p.box(DARK, Vector3(0.44, 0.3, 0.44), Vector3(0, 0.15, 0), Vector3.ZERO, 0.02)
	p.box(TIN, Vector3(0.09, 0.31, 0.45), Vector3(0, 0.153, 0), Vector3.ZERO, 0.004)
	p.box(TIN, Vector3(0.45, 0.31, 0.09), Vector3(0, 0.153, 0), Vector3.ZERO, 0.004)
	for side: float in [-1.0, 1.0]:
		for big: int in 2:
			var loop: Array[Vector3] = []
			for k: int in 15:
				var a: float = PI * k / 14.0
				var r: float = [0.34, 0.24][big]
				var lift: float = [0.42, 0.95][big]
				var out := Vector2(sin(a) * r, sin(a * 2.0) * 0.085)
				loop.append(Vector3(side * (out.x * cos(lift) - out.y * sin(lift)), 0.33 + out.x * sin(lift) + out.y * cos(lift), 0.0))
			p.band(TIN, loop, 0.11, 0.008)
		var tail: Array[Vector3] = [Vector3(0, 0.33, 0), Vector3(side * 0.13, 0.35, 0), Vector3(side * 0.25, 0.31, 0), Vector3(side * 0.33, 0.2, 0), Vector3(side * 0.4, 0.12, 0), Vector3(side * 0.46, 0.13, 0)]
		p.band(TIN, tail, 0.085, 0.008)
	p.box(RED, Vector3(0.09, 0.085, 0.13), Vector3(0, 0.345, 0), Vector3.ZERO, 0.03, 2)
	p.tag(Vector3(0.03, 0.32, 0.07), Vector3(0.13, 0.17, 0.235), Vector2(0.15, 0.1), Vector3(0, 0, 9))


static func _gloves(p: Pen) -> void:
	# A coat peg on a foot, with both gloves hanging from it, hand in hand.
	p.box(OAK, Vector3(0.5, 0.06, 0.32), Vector3(0, 0.03, 0), Vector3.ZERO, 0.015)
	for x: float in [-0.36, 0.36]:
		p.rod(IRON, Vector3(x * 0.55, 0.05, -0.06), Vector3(x, 0.92, -0.06), 0.02, 8)
	p.rod(IRON, Vector3(-0.42, 0.92, -0.06), Vector3(0.42, 0.92, -0.06), 0.022, 8)
	for side: float in [-1.0, 1.0]:
		var key: String = RED if side < 0.0 else BLUE
		var hand := Pen.new(p.b, p.at * KitMesh.xf(Vector3(side * 0.3, 0.9, 0.0), Vector3(0, 0, -36.0 * side)))
		hand.lathe(CREAM, [[0.1, 0], [0.105, 0.03], [0.09, 0.05], [0.0, 0.05]], Vector3(0, -0.05, 0), Vector3.ZERO, 14)
		hand.lathe(key, [[0, 0], [0.075, 0], [0.085, 0.06], [0.105, 0.2], [0.1, 0.22]], Vector3(0, -0.25, 0), Vector3.ZERO, 14)
		hand.box(key, Vector3(0.17, 0.2, 0.1), Vector3(0, -0.33, 0), Vector3.ZERO, 0.045, 3)
		hand.box("paint:#7d6248", Vector3(0.12, 0.13, 0.02), Vector3(0, -0.33, 0.045), Vector3.ZERO, 0.008)
		for k: int in 4:
			var z: float = 0.024 * side + (0.012 if k % 2 else -0.012)
			var root := Vector3(-0.063 + k * 0.042, -0.41, z)
			var knuckle: Vector3 = root + Vector3(-side * 0.012, -0.1 - 0.012 * (k % 3), z * 0.5)
			hand.rod(key, root, knuckle, 0.023, 8)
			hand.lump(key, Vector3(0.024, 0.024, 0.024), knuckle)
			hand.rod(key, knuckle, knuckle + Vector3(-side * 0.045, -0.035, -z * 1.6), 0.021, 8)
		hand.rod(key, Vector3(side * 0.06, -0.29, 0.02), Vector3(side * 0.13, -0.4, 0.05), 0.026, 8)
		hand.lump(key, Vector3(0.027, 0.027, 0.027), Vector3(side * 0.13, -0.4, 0.05))
	for k: int in 3:
		p.ring(BRASS, Vector3(0, 0.485 + k * 0.022, 0.0), 0.062, 0.006, Vector3(0.12 * (k - 1), 1, 0.1).normalized(), 5, 14)


# --- Nella ---------------------------------------------------------------------------------------

static func _doorframe(p: Pen) -> void:
	for k: int in 5:
		p.lump(["paint:#8a4a36", "paint:#6b5a48"][k % 2], Vector3(0.13, 0.07, 0.12), Vector3(cos(k * 1.3) * 0.13, 0.03, sin(k * 1.3) * 0.1), Vector3(0, 40 * k, 0), k % 4)
	p.box("wood:#c9b48c", Vector3(0.2, 1.16, 0.06), Vector3(0, 0.6, 0), Vector3.ZERO, 0.008)
	p.box("wood:#b59c72", Vector3(0.05, 1.18, 0.1), Vector3(-0.115, 0.6, -0.01), Vector3.ZERO, 0.01)
	p.box("wood:#a4835a", Vector3(0.13, 0.05, 0.05), Vector3(0.02, 1.185, 0), Vector3(0, 0, 14), 0.008)  # where it was sawn off
	p.box(BRASS, Vector3(0.05, 0.12, 0.012), Vector3(-0.115, 0.3, 0.043), Vector3.ZERO, 0.004)
	var marks: Array[float] = [0.26, 0.38, 0.5, 1.06]
	for k: int in 4:
		var ink: String = "paint:#4b4a52" if k < 3 else "paint:#a8392b"
		p.box(ink, Vector3(0.13, 0.009, 0.004), Vector3(0.02, marks[k], 0.032), Vector3(0, 0, 1.5 * (k - 1)), 0.001)
		p.word(k, Vector3(0.012, marks[k] + 0.03, 0.034), 0.027, Color(0.24, 0.24, 0.28) if k < 3 else Color(0.62, 0.2, 0.15), Vector3(0, 0, 1.5 * (k - 1)))


static func _cushion(p: Pen) -> void:
	# Still on its sprung seat, leaning back a little.
	p.lathe(DARK, [[0, 0], [0.17, 0], [0.15, 0.03], [0.05, 0.05], [0.045, 0.12], [0, 0.12]], Vector3.ZERO)
	p.ring(STEEL, Vector3(0, 0.13, 0), 0.07, 0.014, Vector3.UP, 6, 16)
	p.ring(STEEL, Vector3(0, 0.165, 0), 0.075, 0.014, Vector3.UP, 6, 16)
	p.box(IRON, Vector3(0.5, 0.03, 0.44), Vector3(0, 0.2, 0), Vector3.ZERO, 0.012)
	p.box("paint:#8f3f4a", Vector3(0.56, 0.13, 0.5), Vector3(0, 0.27, 0), Vector3.ZERO, 0.055, 3)
	p.box("paint:#b86a6a", Vector3(0.3, 0.012, 0.24), Vector3(0, 0.331, -0.03), Vector3.ZERO, 0.005)  # worn flat
	p.box(IRON, Vector3(0.06, 0.4, 0.03), Vector3(0, 0.4, -0.27), Vector3(-10, 0, 0), 0.01)
	var back := Vector3(-10, 0, 0)
	p.box("paint:#8f3f4a", Vector3(0.54, 0.34, 0.1), Vector3(0, 0.58, -0.26), back, 0.045, 3)
	p.box(CREAM, Vector3(0.42, 0.2, 0.012), Vector3(0, 0.585, -0.208), back, 0.004)
	for k: int in 13:
		for y: float in [-0.09, 0.09]:
			p.lump("paint:#3f6f8f", Vector3(0.009, 0.009, 0.004), Vector3(-0.192 + k * 0.032, 0.585 + y, -0.2 - y * 0.176))
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.23, 0.23]:
			p.lump(YELLOW, Vector3(0.028, 0.05, 0.028), Vector3(x * 1.06, 0.25, z * 1.06))
	p.word(0, Vector3(0, 0.587, -0.2), 0.038, Color(0.2, 0.38, 0.52), back, 0.4)


static func _tincrane(p: Pen) -> void:
	p.box(YELLOW, Vector3(0.36, 0.1, 0.3), Vector3(0, 0.09, 0), Vector3.ZERO, 0.015)
	for x: float in [-0.13, 0.13]:
		p.cyl(BRASS, 0.05, 0.34, Vector3(x, 0.05, -0.17), Vector3(90, 0, 0), 0.01, 14)
	p.box(RED, Vector3(0.17, 0.19, 0.17), Vector3(-0.02, 0.23, 0), Vector3.ZERO, 0.012)
	p.box("paint:#bcd3dc", Vector3(0.1, 0.08, 0.175), Vector3(0.0, 0.26, 0.001), Vector3.ZERO, 0.004)
	p.box("paint:#7a8f9a", Vector3(0.2, 0.02, 0.2), Vector3(-0.02, 0.335, 0), Vector3.ZERO, 0.006)
	var foot := Vector3(0.06, 0.18, 0)
	var tip := Vector3(0.44, 0.86, 0)
	for z: float in [-0.05, 0.05]:
		for off: float in [0.0, 0.09]:
			p.rod(YELLOW, foot + Vector3(-off, 0, z), tip + Vector3(-off * 0.3, 0, z * 0.4), 0.009, 5)
		for k: int in 6:
			var a: Vector3 = (foot + Vector3(0, 0, z)).lerp(tip + Vector3(0, 0, z * 0.4), k / 6.0)
			var c: Vector3 = (foot + Vector3(-0.09, 0, z)).lerp(tip + Vector3(-0.027, 0, z * 0.4), (k + 1) / 6.0)
			p.rod(YELLOW, a, c, 0.006, 4)
	p.cyl(BRASS, 0.035, 0.03, tip + Vector3(0, 0, 0.015), Vector3(-90, 0, 0), 0.005, 14)
	p.rod(CREAM, Vector3(-0.09, 0.33, 0), tip + Vector3(-0.01, 0.03, 0), 0.005, 4)
	p.rod(CREAM, tip + Vector3(0.034, 0, 0), Vector3(0.474, 0.42, 0), 0.005, 4)
	p.ring(STEEL, Vector3(0.474, 0.385, 0), 0.03, 0.007, Vector3.BACK, 5, 12, 0.75, 0.9)
	# One biscuit, in a sling of thread.
	p.rod(CREAM, Vector3(0.474, 0.36, 0), Vector3(0.41, 0.28, 0), 0.004, 4)
	p.rod(CREAM, Vector3(0.474, 0.36, 0), Vector3(0.54, 0.28, 0), 0.004, 4)
	p.cyl("paint:#c48a4c", 0.095, 0.03, Vector3(0.474, 0.25, 0), Vector3.ZERO, 0.01, 18)
	for k: int in 5:
		p.lump("paint:#7a4a24", Vector3(0.011, 0.007, 0.011), Vector3(0.474 + cos(k * 1.26) * 0.05, 0.281, sin(k * 1.26) * 0.05))


# --- The rest ------------------------------------------------------------------------------------

static func _hat(p: Pen) -> void:
	p.lathe(YELLOW, [[0, 0], [0.15, 0.015], [0.26, 0.09], [0.31, 0.2], [0.32, 0.27], [0.43, 0.285], [0.435, 0.3], [0.31, 0.3], [0.295, 0.2], [0.24, 0.12], [0, 0.1]], Vector3(0, 0.02, 0), Vector3(5, 0, 4), 26)
	for x: float in [-0.09, 0.0, 0.09]:
		p.tube("paint:#c98f22", [Vector3(x, 0.24, 0.305), Vector3(x, 0.12, 0.262), Vector3(x, 0.035, 0.16), Vector3(x, 0.018, 0.0)], 0.016, 6, 0.04)
	p.box("paint:#dfe4e4", Vector3(0.42, 0.012, 0.38), Vector3(0, 0.235, 0), Vector3(3, 38, 3), 0.003)
	for k: int in 2:  # the sandwich, cut in two
		var s := Pen.new(p.b, p.at * KitMesh.xf(Vector3(-0.09 + k * 0.05, 0.25 + k * 0.012, -0.06 + k * 0.14), Vector3(4, 24 + k * 34, 0)))
		s.box("paint:#d8b071", Vector3(0.24, 0.035, 0.12), Vector3(0, 0.02, 0), Vector3.ZERO, 0.014, 2)
		s.box("paint:#6f9a45", Vector3(0.26, 0.012, 0.135), Vector3(0, 0.043, 0), Vector3(0, 0, 2), 0.004)
		s.box("paint:#e4bf45", Vector3(0.235, 0.016, 0.125), Vector3(0, 0.056, 0), Vector3.ZERO, 0.004)
		s.box("paint:#d8b071", Vector3(0.24, 0.035, 0.12), Vector3(0, 0.08, 0), Vector3.ZERO, 0.014, 2)
	p.lump("paint:#b03b2c", Vector3(0.075, 0.07, 0.075), Vector3(0.17, 0.3, 0.01))
	p.rod("paint:#5b4027", Vector3(0.17, 0.36, 0.01), Vector3(0.18, 0.4, 0.015), 0.006, 5)


static func _board(p: Pen) -> void:
	for x: float in [-0.42, 0.42]:
		p.box(IRON, Vector3(0.05, 1.12, 0.05), Vector3(x, 0.56, -0.03), Vector3.ZERO, 0.008)
		p.box(IRON, Vector3(0.07, 0.04, 0.42), Vector3(x, 0.02, 0), Vector3.ZERO, 0.008)
	p.box(CREAM, Vector3(0.98, 0.78, 0.035), Vector3(0, 0.72, 0.01), Vector3.ZERO, 0.012)
	p.box(GREEN, Vector3(0.9, 0.25, 0.012), Vector3(0, 0.94, 0.03), Vector3.ZERO, 0.004)
	p.box("hazard", Vector3(0.98, 0.07, 0.045), Vector3(0, 0.355, 0.01), Vector3.ZERO, 0.006)
	p.box("paint:#26282a", Vector3(0.3, 0.36, 0.02), Vector3(0, 0.6, 0.035), Vector3.ZERO, 0.008)
	for x: float in [-0.125, 0.125]:
		for y: float in [0.45, 0.75]:
			p.lump(STEEL, Vector3(0.016, 0.016, 0.012), Vector3(x, y, 0.047))
	p.lump("paint:#8f8772", Vector3(0.09, 0.07, 0.016), Vector3(0.34, 0.5, 0.026), Vector3(0, 0, 30), 2)
	p.box(CREAM, Vector3(0.16, 0.13, 0.03), Vector3(0.455, 1.07, 0.04), Vector3(28, 0, -35), 0.01)
	p.word(0, Vector3(0, 0.94, 0.039), 0.06, CHALK, Vector3.ZERO, 0.86)
	p.word(1, Vector3(0, 0.6, 0.048), 0.24, CHALK)


static func _trophy(p: Pen) -> void:
	p.box(OAK, Vector3(0.34, 0.15, 0.34), Vector3(0, 0.075, 0), Vector3.ZERO, 0.02)
	p.box(BRASS, Vector3(0.29, 0.08, 0.012), Vector3(0, 0.078, 0.171), Vector3.ZERO, 0.003)
	p.lathe(BRASS, [[0, 0], [0.11, 0], [0.1, 0.03], [0.035, 0.06], [0.03, 0.12], [0.06, 0.15], [0.16, 0.24], [0.19, 0.38], [0.2, 0.4], [0.185, 0.4], [0.14, 0.27], [0, 0.22]], Vector3(0, 0.15, 0), Vector3.ZERO, 26)
	for s: float in [-1.0, 1.0]:
		p.tube(BRASS, [Vector3(s * 0.18, 0.51, 0), Vector3(s * 0.29, 0.52, 0), Vector3(s * 0.29, 0.4, 0), Vector3(s * 0.15, 0.36, 0)], 0.016, 7, 0.05)
	# The winner, its head wrapped in a towel.
	p.rod(OAK, Vector3(0.05, 0.42, 0), Vector3(-0.04, 0.8, 0), 0.022, 8)
	p.box("paint:#dfe3e6", Vector3(0.27, 0.13, 0.14), Vector3(-0.045, 0.82, 0), Vector3(0, 0, 13), 0.05, 3)
	for x: float in [-0.06, 0.05]:
		p.ring("paint:#5f86a8", Vector3(-0.045 + x, 0.82 + x * 0.23, 0), 0.076, 0.012, Vector3(1, 0.23, 0).normalized(), 5, 14)
	p.box("paint:#dfe3e6", Vector3(0.09, 0.12, 0.02), Vector3(-0.1, 0.74, 0.07), Vector3(8, 0, 10), 0.008)
	p.word(0, Vector3(0, 0.079, 0.179), 0.026, INK, Vector3.ZERO, 0.28)


static func _spoon(p: Pen) -> void:
	p.box(BRICK, Vector3(0.3, 0.13, 0.15), Vector3(0.3, 0.065, 0.1), Vector3(0, 24, 0), 0.012)
	p.ring(STEEL, Vector3(0.3, 0.14, 0.1), 0.035, 0.009, Vector3(0.4, 0, 1).normalized(), 5, 12)
	# The spoon leans on the brick: bowl on the ground, handle over it.
	var a := Vector3(-0.42, 0.07, 0.02)
	var c := Vector3(0.4, 0.52, -0.04)
	p.b.add(STEEL, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.08, 0.012, 0), Vector3(0.14, 0.05, 0), Vector3(0.155, 0.09, 1), Vector3(0.14, 0.09, 1), Vector3(0.07, 0.035, 0), Vector3(0, 0.025, 0)]), 20), p.at * Transform3D(Basis(Vector3.BACK, 0.3).scaled_local(Vector3(1.25, 1, 0.9)), a + Vector3(-0.02, -0.055, 0)))
	p.rod(STEEL, a + Vector3(0.14, 0.05, 0), c, 0.02, 8)
	p.ring(STEEL, c + Vector3(0.03, 0.018, 0), 0.036, 0.011, Vector3.BACK, 6, 14)
	for k: int in 9:
		var t: float = k / 8.0
		var at: Vector3 = (c + Vector3(0.05, -0.02, 0)).lerp(Vector3(0.31, 0.18, 0.1), t) + Vector3(sin(t * PI) * 0.1, -sin(t * PI) * 0.03, 0)
		p.ring(DARK, at, 0.027, 0.008, Vector3.BACK if k % 2 else Vector3(1, 0.2, 0).normalized(), 5, 10)
	p.box("paint:#6b8f86", Vector3(0.2, 0.028, 0.05), Vector3(0.12, 0.372, 0.0), Vector3(0, 0, 28.5), 0.012)


static func _lamp(p: Pen) -> void:
	p.box(DARK, Vector3(0.42, 0.06, 0.34), Vector3(0, 0.03, 0), Vector3.ZERO, 0.015)
	p.box(IRON, Vector3(0.32, 0.9, 0.22), Vector3(0, 0.51, 0), Vector3.ZERO, 0.03)
	p.tube(STEEL, [Vector3(-0.12, 0.95, 0), Vector3(-0.12, 1.06, 0), Vector3(0.12, 1.06, 0), Vector3(0.12, 0.95, 0)], 0.016, 7, 0.04)
	var glow: Array[String] = ["trim:#d8321f", "trim:#e8a83a", "trim:#3aa84c"]
	for k: int in 3:
		var y: float = 0.82 - k * 0.27
		p.cyl(STEEL, 0.098, 0.03, Vector3(0, y, 0.105), Vector3(90, 0, 0), 0.006, 20)
		p.lathe(glow[k], [[0.08, 0], [0.065, 0.025], [0.035, 0.04], [0, 0.045]], Vector3(0, y, 0.132), Vector3(90, 0, 0), 18)
		p.b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 1), Vector3(0.108, 0.11, 1), Vector3(0.1, 0.112, 1), Vector3(0.092, 0, 1)]), 14, 180.0), p.at * KitMesh.xf(Vector3(0, y, 0.11), Vector3(90, 0, 0)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		p.box(CREAM, Vector3(0.27, 0.05, 0.01), Vector3(0, y - 0.13, 0.113), Vector3.ZERO, 0.003)
		p.word(k, Vector3(0, y - 0.13, 0.121), 0.029)
	for k: int in 5:  # finger marks round the middle one
		p.lump("paint:#7d776c", Vector3(0.022, 0.028, 0.004), Vector3(0.115 + 0.012 * (k % 2), 0.47 + k * 0.035, 0.112), Vector3(0, 0, 40 * k), k % 4)


static func _hammer(p: Pen) -> void:
	p.box(STEEL, Vector3(0.36, 0.17, 0.17), Vector3(0, 0.085, 0), Vector3.ZERO, 0.025)
	for x: float in [-0.17, 0.17]:
		p.box(STEEL, Vector3(0.05, 0.19, 0.19), Vector3(x, 0.095, 0), Vector3.ZERO, 0.02)
	p.rod(OAK, Vector3(0, 0.1, 0), Vector3(0.05, 0.94, 0), 0.03, 10)
	p.rod(RED, Vector3(0.036, 0.68, 0), Vector3(0.05, 0.945, 0), 0.034, 10)
	p.rod(CREAM, Vector3(0.03, 0.62, 0.02), Vector3(-0.09, 0.53, 0.05), 0.006, 4)
	p.rod(CREAM, Vector3(0.03, 0.62, 0.02), Vector3(0.12, 0.53, 0.05), 0.006, 4)
	# A tin label, bent in three places.
	p.box("paint:#dccb9d", Vector3(0.2, 0.2, 0.01), Vector3(-0.045, 0.43, 0.06), Vector3(-6, -9, 0), 0.003)
	p.box("paint:#dccb9d", Vector3(0.17, 0.2, 0.01), Vector3(0.115, 0.43, 0.06), Vector3(4, 11, 0), 0.003)
	for k: int in 4:
		p.lump("paint:#b7a377", Vector3(0.03, 0.026, 0.006), Vector3([-0.11, 0.17, 0.0, 0.14][k], [0.36, 0.5, 0.35, 0.36][k], 0.066), Vector3(0, 0, 30 * k), k)
	p.word(0, Vector3(0.03, 0.44, 0.084), 0.056, Color(0.6, 0.15, 0.1), Vector3.ZERO, 0.32)


static func _jar(p: Pen) -> void:
	p.cyl("paint:#9fc4c4", 0.2, 0.025, Vector3.ZERO, Vector3.ZERO, 0.01, 24)
	p.lathe("paint:#2f7f93", [[0, 0], [0.18, 0], [0.183, 0.1], [0.183, 0.235], [0, 0.235]], Vector3(0, 0.025, 0), Vector3.ZERO, 24)
	p.cyl("paint:#7fc3c6", 0.181, 0.012, Vector3(0, 0.252, 0), Vector3.ZERO, 0.004, 24)
	for k: int in 5:
		p.lump("paint:#d9efec", Vector3(0.05, 0.008, 0.014), Vector3(cos(k * 1.3) * 0.13, 0.265, sin(k * 1.3) * 0.13), Vector3(0, 70 * k, 0), k % 4)
	p.lathe("glasshouse", [[0.196, 0.02], [0.196, 0.4], [0.18, 0.45], [0.18, 0.49]], Vector3.ZERO, Vector3.ZERO, 26)
	p.ring("paint:#d3e9e6", Vector3(0, 0.49, 0), 0.18, 0.01, Vector3.UP, 6, 26)
	# The boat: a folded sheet with writing on it.
	var boat := Vector3(0.0, 0.265, 0.0)
	for s: float in [-1.0, 1.0]:
		p.box(CREAM, Vector3(0.2, 0.06, 0.006), boat + Vector3(0, 0.03, 0.028 * s), Vector3(24 * s, 0, 0), 0.002)
		p.box(CREAM, Vector3(0.07, 0.07, 0.006), boat + Vector3(0.0, 0.085, 0.004 * s), Vector3(6 * s, 0, 45), 0.002)
	for s: float in [-1.0, 1.0]:
		p.box(CREAM, Vector3(0.06, 0.05, 0.03), boat + Vector3(0.1 * s, 0.045, 0), Vector3(0, 0, 38 * s), 0.004)
	p.lump("paint:#d6c08c", Vector3(0.17, 0.02, 0.16), Vector3(0, 0.03, 0))
	p.box(CARD, Vector3(0.22, 0.09, 0.012), Vector3(0, 0.14, 0.197), Vector3.ZERO, 0.004)
	p.word(0, Vector3(0, 0.14, 0.206), 0.042, Color(0.15, 0.32, 0.42))
	p.lathe("paint:#8f9a94", [[0, 0], [0.2, 0], [0.205, 0.02], [0.2, 0.045], [0, 0.045]], Vector3(0.32, 0.0, 0.08), Vector3(0, 0, 0), 22)


static func _ring(p: Pen) -> void:
	p.box("concrete", Vector3(0.62, 0.1, 0.34), Vector3(0, 0.05, 0), Vector3.ZERO, 0.02)
	for x: float in [-0.27, 0.27]:
		p.box(IRON, Vector3(0.05, 0.2, 0.2), Vector3(x, 0.17, -0.01), Vector3(0, 0, -30 * signf(x)), 0.01)
	var c := Vector3(0, 0.55, 0)
	p.ring("paint:#565350", c, 0.33, 0.095, Vector3.BACK, 14, 36)
	for k: int in 4:
		p.ring(CREAM, c, 0.33, 0.099, Vector3.BACK, 14, 6, 0.09, TAU * (k / 4.0 + 0.125) - 0.28)
		var a: float = TAU * (k + 0.5) / 4.0
		var from: Vector3 = c + Vector3(cos(a), sin(a), 0) * 0.43
		var to: Vector3 = c + Vector3(cos(a + TAU / 4.0), sin(a + TAU / 4.0), 0) * 0.43
		var mid: Vector3 = c + ((from + to) * 0.5 - c).normalized() * 0.47
		p.tube(STEEL, [from, mid, to], 0.012, 6, 0.1)
		p.lump(STEEL, Vector3(0.022, 0.022, 0.022), from)
	for k: int in 8:
		var a: float = TAU * k / 8.0 + 0.2
		p.lump("paint:#8d8983", Vector3(0.016, 0.016, 0.01), c + Vector3(cos(a) * 0.33, sin(a) * 0.33, 0.096))
	p.box(CREAM, Vector3(0.34, 0.07, 0.012), c + Vector3(0, -0.33, 0.1), Vector3.ZERO, 0.004)
	p.word(0, c + Vector3(0, -0.33, 0.109), 0.042, Color(0.6, 0.15, 0.1))


static func _umbrella(p: Pen) -> void:
	# Open, lying on its rim and its crook as an umbrella does.
	var u := Pen.new(p.b, p.at * KitMesh.xf(Vector3(-0.12, 0.42, 0), Vector3(-14, 0, 62)))
	u.b.add("paint:#6a7076", KitMesh.lathe(PackedVector3Array([Vector3(0.52, -0.02, 1), Vector3(0.53, 0, 1), Vector3(0.42, 0.13, 0), Vector3(0.24, 0.22, 0), Vector3(0.02, 0.26, 1), Vector3(0, 0.26, 0)]), 8), u.at)
	u.b.add("paint:#4b4f54", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.235, 0), Vector3(0.22, 0.2, 0), Vector3(0.4, 0.11, 0), Vector3(0.51, -0.02, 1)]), 8), u.at)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		u.tube("paint:#7d848a", [d * 0.53 + Vector3(0, 0.0, 0), d * 0.42 + Vector3(0, 0.137, 0), d * 0.24 + Vector3(0, 0.227, 0), Vector3(0, 0.267, 0)], 0.012, 5)
		for r: Vector2 in [Vector2(0.48, 0.065), Vector2(0.33, 0.185), Vector2(0.14, 0.25)]:
			for side: float in [-0.14, 0.14]:
				u.lump(STEEL, Vector3(0.014, 0.012, 0.014), Vector3(cos(a + side) * r.x, r.y, sin(a + side) * r.x))
		u.rod(IRON, d * 0.3 + Vector3(0, 0.16, 0), Vector3(0, 0.02, 0), 0.008, 4)
	u.rod(STEEL, Vector3(0, 0.34, 0), Vector3(0, -0.5, 0), 0.02, 8)
	u.cyl(STEEL, 0.04, 0.05, Vector3(0, 0.0, 0), Vector3.ZERO, 0.008, 10)
	u.tube(RED, [Vector3(0, -0.46, 0), Vector3(0, -0.62, 0), Vector3(-0.05, -0.68, 0), Vector3(-0.12, -0.67, 0), Vector3(-0.14, -0.58, 0)], 0.03, 8, 0.03)


static func _teapot(p: Pen) -> void:
	# A small cannon on its carriage: a handle where the gunner would stand, and a lid on top.
	for z: float in [-0.17, 0.17]:
		p.box(OAK, Vector3(0.56, 0.12, 0.05), Vector3(-0.08, 0.17, z), Vector3(0, 0, 6), 0.012)
		for x: float in [-0.24, 0.12]:
			p.cyl(DARK, 0.095, 0.05, Vector3(x, 0.095, z + 0.05 * signf(z) - 0.025), Vector3(90, 0, 0), 0.012, 16)
			p.cyl(BRASS, 0.03, 0.066, Vector3(x, 0.095, z + 0.05 * signf(z) - 0.033), Vector3(90, 0, 0), 0.006, 10)
	for x: float in [-0.24, 0.12]:
		p.rod(IRON, Vector3(x, 0.095, -0.2), Vector3(x, 0.095, 0.2), 0.02, 7)
	var glaze := "paint:#cfd8d2"
	p.lathe(glaze, [[0, 0], [0.12, 0.01], [0.175, 0.07], [0.18, 0.12], [0.19, 0.13], [0.19, 0.16], [0.17, 0.17], [0.15, 0.38], [0.16, 0.39], [0.16, 0.42], [0.14, 0.43], [0.115, 0.66], [0.13, 0.7], [0.13, 0.74], [0.09, 0.755], [0.065, 0.74], [0.06, 0.6], [0, 0.6]], Vector3(-0.36, 0.33, 0), Vector3(0, 0, -78), 24)
	for y: float in [0.145, 0.405]:
		var c: Vector3 = Vector3(-0.36, 0.33, 0) + Vector3(sin(deg_to_rad(78)), cos(deg_to_rad(78)), 0) * y
		p.ring("paint:#3f6f8f", c, [0.193, 0.163][0 if y < 0.3 else 1], 0.007, Vector3(sin(deg_to_rad(78)), cos(deg_to_rad(78)), 0), 5, 24)
	p.tube(glaze, [Vector3(-0.34, 0.47, 0), Vector3(-0.52, 0.52, 0), Vector3(-0.58, 0.38, 0), Vector3(-0.5, 0.24, 0), Vector3(-0.37, 0.24, 0)], 0.026, 9, 0.06)
	p.lathe(glaze, [[0.1, 0], [0.105, 0.015], [0.07, 0.05], [0.02, 0.065], [0, 0.065]], Vector3(-0.2, 0.52, 0), Vector3(0, 0, 9))
	p.lump("paint:#3f6f8f", Vector3(0.03, 0.03, 0.03), Vector3(-0.21, 0.605, 0))
	p.rod("paint:#8a5a34", Vector3(0.37, 0.4, 0.0), Vector3(0.375, 0.34, 0.0), 0.012, 6)  # it drips


## On the rack the cart runs up and down its rails: a node with a "Body" that moves.
static func cart_on_rails(size: float) -> Node3D:
	var root := Node3D.new()
	var rails := Pen.new(KitMesh.Builder.new(7302, {}, "restored"), Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO))
	_rails(rails)
	finish(root, rails.b)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var cart := Pen.new(KitMesh.Builder.new(7303, {}, "restored"), rails.at)
	cart_body(cart)
	finish(body, cart.b)
	return root


static func _cart(p: Pen) -> void:
	_rails(p)
	cart_body(p)


static func _rails(p: Pen) -> void:
	for z: float in [-0.15, 0.15]:
		p.box(STEEL, Vector3(0.96, 0.03, 0.03), Vector3(0, 0.055, z), Vector3.ZERO, 0.005)
	for k: int in 5:
		p.box(OAK, Vector3(0.09, 0.04, 0.46), Vector3(-0.4 + k * 0.2, 0.02, 0), Vector3.ZERO, 0.006)


## The part of the ore cart that rolls.
static func cart_body(p: Pen) -> void:
	for x: float in [-0.17, 0.17]:
		p.rod(IRON, Vector3(x, 0.145, -0.17), Vector3(x, 0.145, 0.17), 0.014, 7)
		for z: float in [-0.15, 0.15]:
			p.cyl(STEEL, 0.075, 0.03, Vector3(x, 0.145, z - 0.015), Vector3(90, 0, 0), 0.006, 18)
			p.cyl(RED, 0.05, 0.04, Vector3(x, 0.145, z - 0.02), Vector3(90, 0, 0), 0.006, 12)
	p.box(DARK, Vector3(0.52, 0.05, 0.24), Vector3(0, 0.2, 0), Vector3.ZERO, 0.01)
	for s: float in [-1.0, 1.0]:
		p.box("paint:#d4622f", Vector3(0.54, 0.24, 0.02), Vector3(0, 0.34, 0.165 * s), Vector3(14 * s, 0, 0), 0.006)
		p.box("paint:#d4622f", Vector3(0.02, 0.24, 0.33), Vector3(0.245 * s, 0.34, 0), Vector3(0, 0, -12 * s), 0.006)
		p.rod("paint:#8f3f1e", Vector3(-0.29, 0.46, 0.195 * s), Vector3(0.29, 0.46, 0.195 * s), 0.013, 6)
		p.rod("paint:#8f3f1e", Vector3(0.275 * s, 0.46, -0.2), Vector3(0.275 * s, 0.46, 0.2), 0.013, 6)
	for k: int in 11:
		p.lump(["paint:#5a4038", "paint:#7a4a34", "paint:#4a4744"][k % 3], Vector3(0.075, 0.06, 0.065), Vector3(-0.2 + (k % 5) * 0.1, 0.44 + 0.03 * (k % 3), -0.09 + 0.09 * (k % 3)), Vector3(20 * k, 50 * k, 0), k % 4)
	# The key.
	p.rod(BRASS, Vector3(-0.26, 0.3, 0), Vector3(-0.4, 0.3, 0), 0.015, 7)
	for s: float in [-1.0, 1.0]:
		p.ring(BRASS, Vector3(-0.41, 0.3 + 0.055 * s, 0), 0.045, 0.014, Vector3.BACK, 6, 16)
	p.rod(IRON, Vector3(0.1, 0.2, 0.2), Vector3(0.16, 0.38, 0.23), 0.01, 5)  # and the brake
	p.lump(RED, Vector3(0.02, 0.02, 0.02), Vector3(0.162, 0.39, 0.232))


static func _pipesax(p: Pen) -> void:
	p.box(OAK, Vector3(0.4, 0.05, 0.3), Vector3(0.02, 0.025, 0), Vector3.ZERO, 0.012)
	p.rod(IRON, Vector3(-0.07, 0.04, -0.05), Vector3(-0.07, 0.6, -0.05), 0.014, 6)
	var pipe := "paint:#b9773f"  # copper
	p.tube(pipe, [Vector3(-0.3, 0.86, 0), Vector3(-0.2, 0.96, 0), Vector3(-0.07, 0.94, 0), Vector3(-0.05, 0.5, 0), Vector3(-0.03, 0.16, 0), Vector3(0.1, 0.1, 0), Vector3(0.22, 0.17, 0), Vector3(0.235, 0.36, 0)], 0.045, 12, 0.07)
	p.rod(DARK, Vector3(-0.38, 0.8, 0), Vector3(-0.3, 0.86, 0), 0.028, 8)
	p.lathe(BRASS, [[0.05, 0], [0.06, 0.06], [0.1, 0.16], [0.17, 0.24], [0.18, 0.245], [0.165, 0.235], [0.085, 0.14], [0, 0.1]], Vector3(0.235, 0.34, 0), Vector3(-6, 0, -7), 22)
	for at: Array in [[Vector3(-0.055, 0.74, 0), 0.0], [Vector3(-0.045, 0.3, 0), 0.0], [Vector3(0.232, 0.31, 0), 0.0]]:
		p.cyl(STEEL, 0.06, 0.06, at[0] - Vector3(0, 0.03, 0), Vector3.ZERO, 0.01, 6)
	for k: int in 3:  # three valves, and the tap
		var y: float = 0.62 - k * 0.11
		p.rod(STEEL, Vector3(-0.05, y, 0.03), Vector3(-0.05, y, 0.1), 0.012, 6)
		p.ring([RED, YELLOW, BLUE][k], Vector3(-0.05, y, 0.105), 0.038, 0.009, Vector3.BACK, 6, 16)
		p.rod([RED, YELLOW, BLUE][k], Vector3(-0.085, y, 0.105), Vector3(-0.015, y, 0.105), 0.006, 5)
	p.rod(BRASS, Vector3(0.1, 0.09, 0.03), Vector3(0.1, 0.09, 0.13), 0.02, 8)
	p.rod(BRASS, Vector3(0.1, 0.095, 0.12), Vector3(0.1, 0.055, 0.135), 0.017, 8)
	p.box(BRASS, Vector3(0.09, 0.015, 0.018), Vector3(0.1, 0.135, 0.09), Vector3.ZERO, 0.005)


static func _bell(p: Pen) -> void:
	p.box(OAK, Vector3(0.66, 0.06, 0.36), Vector3(0, 0.03, 0), Vector3.ZERO, 0.015)
	for x: float in [-0.28, 0.28]:
		p.box(OAK, Vector3(0.07, 0.72, 0.09), Vector3(x, 0.41, 0), Vector3.ZERO, 0.012)
	p.box(OAK, Vector3(0.7, 0.08, 0.11), Vector3(0, 0.78, 0), Vector3.ZERO, 0.015)
	p.ring(IRON, Vector3(0, 0.72, 0), 0.04, 0.012, Vector3.BACK, 6, 14)
	p.lathe(BRASS, [[0.215, 0], [0.225, 0.01], [0.215, 0.04], [0.165, 0.13], [0.14, 0.26], [0.115, 0.32], [0.05, 0.35], [0, 0.355]], Vector3(0, 0.33, 0), Vector3.ZERO, 28)
	for y: float in [0.385, 0.565]:
		p.ring("paint:#a87a2e", Vector3(0, y, 0), 0.201 if y < 0.5 else 0.151, 0.006, Vector3.UP, 5, 28)
	p.rod(CREAM, Vector3(0.24, 0.74, 0.05), Vector3(0.24, 0.46, 0.07), 0.01, 5)  # the rope, tied back
	p.ring(CREAM, Vector3(0.28, 0.5, 0.0), 0.062, 0.01, Vector3.UP, 5, 14)
	p.lump(CREAM, Vector3(0.02, 0.05, 0.02), Vector3(0.24, 0.43, 0.075))


static func _mask(p: Pen) -> void:
	p.box(BRICK, Vector3(0.28, 0.12, 0.14), Vector3(0, 0.06, -0.09), Vector3(0, 10, 0), 0.01)
	var m := Pen.new(p.b, p.at * KitMesh.xf(Vector3(0, 0.02, 0.03), Vector3(-12, 0, 0)))
	var shell := PackedVector3Array([Vector3(0.12, 0.0, 1), Vector3(0.2, 0.09, 0), Vector3(0.235, 0.26, 0), Vector3(0.235, 0.44, 0), Vector3(0.2, 0.54, 0), Vector3(0.1, 0.6, 0), Vector3(0, 0.61, 0)])
	m.b.add("paint:#3a4046", KitMesh.lathe(shell, 18, 200.0), m.at * Transform3D(Basis(Vector3.UP, deg_to_rad(10)), Vector3.ZERO))
	m.box(STEEL, Vector3(0.3, 0.15, 0.03), Vector3(0, 0.39, 0.222), Vector3.ZERO, 0.012)
	m.box("paint:#16241f", Vector3(0.25, 0.1, 0.03), Vector3(0, 0.39, 0.23), Vector3.ZERO, 0.006)
	m.box("paint:#4d7a68", Vector3(0.09, 0.012, 0.004), Vector3(-0.06, 0.415, 0.247), Vector3(0, 0, 24), 0.001)
	var smile: Array[Vector3] = []
	for k: int in 11:
		var a: float = lerpf(-1.05, 1.05, k / 10.0)
		smile.append(Vector3(sin(a) * 0.12, 0.275 - cos(a) * 0.1, 0.236 - absf(sin(a)) * 0.045 - (0.02 if k in [4, 5, 6] else 0.012)))
	m.tube(CREAM, smile, 0.013, 6)
	for x: float in [-0.13, 0.13]:
		m.lump(CREAM, Vector3(0.022, 0.014, 0.01), Vector3(x * 0.92, 0.232, 0.2), Vector3(0, 0, 30 * signf(x)))
	for s: float in [-1.0, 1.0]:
		m.cyl(BRASS, 0.034, 0.03, Vector3(0.225 * s, 0.4, 0.03), Vector3(0, 0, -90 * s), 0.006, 12)
	m.tube("paint:#8a5a34", [Vector3(-0.23, 0.4, 0.02), Vector3(-0.2, 0.46, -0.16), Vector3(0, 0.48, -0.23), Vector3(0.2, 0.46, -0.16), Vector3(0.23, 0.4, 0.02)], 0.016, 6, 0.08)


static func _hooks(p: Pen) -> void:
	for x: float in [-0.5, 0.5]:
		p.box(IRON, Vector3(0.05, 0.74, 0.05), Vector3(x, 0.37, -0.05), Vector3.ZERO, 0.008)
		p.box(IRON, Vector3(0.06, 0.04, 0.34), Vector3(x, 0.02, 0), Vector3.ZERO, 0.008)
	p.box(OAK, Vector3(1.18, 0.24, 0.045), Vector3(0, 0.68, 0), Vector3.ZERO, 0.014)
	for k: int in 5:
		var x: float = -0.46 + k * 0.23
		var last: bool = k == 4
		p.box(CREAM if not last else BRASS, Vector3(0.18, 0.055, 0.01), Vector3(x, 0.745, 0.026), Vector3.ZERO, 0.003)
		p.word(k, Vector3(x, 0.745, 0.033), 0.032)
		var key: String = BRASS if last else DARK
		p.lump(key, Vector3(0.028, 0.036, 0.014), Vector3(x, 0.655, 0.026))
		p.tube(key, [Vector3(x, 0.66, 0.03), Vector3(x, 0.65, 0.09), Vector3(x, 0.585, 0.1), Vector3(x, 0.575, 0.14), Vector3(x, 0.615, 0.16)], 0.012, 7, 0.02)
		p.lump(key, Vector3(0.018, 0.018, 0.018), Vector3(x, 0.62, 0.162))
	# A scarf that was left behind, on Finch's.
	p.band("paint:#7f8f4a", [Vector3(-0.27, 0.33, 0.12), Vector3(-0.262, 0.5, 0.12), Vector3(-0.23, 0.62, 0.12), Vector3(-0.2, 0.5, 0.12), Vector3(-0.185, 0.2, 0.12)], 0.05, 0.02)
	for x: float in [-0.29, -0.27, -0.25, -0.205, -0.185, -0.165]:
		var y: float = 0.31 if x < -0.23 else 0.18
		p.rod("paint:#a3b266", Vector3(x, y + 0.02, 0.12), Vector3(x, y - 0.03, 0.12), 0.006, 4)


static func _poster(p: Pen) -> void:
	for x: float in [-0.36, 0.36]:
		p.box(OAK, Vector3(0.05, 1.14, 0.05), Vector3(x, 0.57, -0.03), Vector3.ZERO, 0.008)
	for y: float in [0.12, 1.08]:
		p.box(OAK, Vector3(0.8, 0.07, 0.04), Vector3(0, y, -0.02), Vector3.ZERO, 0.008)
	p.box(OAK, Vector3(0.74, 0.92, 0.02), Vector3(0, 0.6, -0.01), Vector3.ZERO, 0.005)
	p.box(CREAM, Vector3(0.66, 0.86, 0.008), Vector3(0, 0.6, 0.006), Vector3(0, 0, -1.2), 0.002)
	p.box(YELLOW, Vector3(0.58, 0.4, 0.006), Vector3(0, 0.72, 0.01), Vector3(0, 0, -1.2), 0.001)
	# The picture: somebody looking up, too late, and an anvil on its way.
	p.cyl(SOOT, 0.04, 0.008, Vector3(-0.1, 0.72, 0.012), Vector3(90, 0, 0), 0.002, 14)
	p.box(SOOT, Vector3(0.05, 0.13, 0.006), Vector3(-0.1, 0.63, 0.014), Vector3.ZERO, 0.002)
	for s: float in [-1.0, 1.0]:
		p.rod(SOOT, Vector3(-0.1, 0.67, 0.015), Vector3(-0.1 + 0.085 * s, 0.73, 0.015), 0.011, 5)
		p.rod(SOOT, Vector3(-0.1, 0.57, 0.015), Vector3(-0.1 + 0.045 * s, 0.535, 0.015), 0.012, 5)
	p.box(SOOT, Vector3(0.2, 0.035, 0.006), Vector3(-0.07, 0.88, 0.014), Vector3(0, 0, 8), 0.002)
	p.box(SOOT, Vector3(0.07, 0.05, 0.006), Vector3(-0.065, 0.845, 0.014), Vector3(0, 0, 8), 0.002)
	p.box(SOOT, Vector3(0.12, 0.022, 0.006), Vector3(-0.06, 0.815, 0.014), Vector3(0, 0, 8), 0.002)
	for k: int in 3:
		p.rod("paint:#a8392b", Vector3(0.09 + 0.035 * k, 0.9 - 0.03 * k, 0.015), Vector3(0.09 + 0.035 * k, 0.79 - 0.03 * k, 0.015), 0.005, 4)
	p.word(0, Vector3(0, 0.955, 0.016), 0.052, INK, Vector3(0, 0, -1.2))
	p.word(1, Vector3(-0.2, 0.46, 0.016), 0.032, INK, Vector3(0, 0, -1.2))
	for k: int in 4:
		p.box("paint:#8f8672", Vector3(0.56, 0.004, 0.003), Vector3(0, 0.4 - k * 0.062, 0.012), Vector3(0, 0, -1.2), 0.001)
	p.rod("paint:#a8392b", Vector3(-0.17, 0.985, 0.017), Vector3(-0.15, 1.01, 0.017), 0.005, 4)  # the missing A
	p.rod("paint:#a8392b", Vector3(-0.15, 1.01, 0.017), Vector3(-0.13, 0.985, 0.017), 0.005, 4)
	for at: Vector3 in [Vector3(-0.3, 1.0, 0.014), Vector3(0.3, 0.99, 0.014), Vector3(0.31, 0.2, 0.014)]:
		p.lump(RED, Vector3(0.014, 0.014, 0.01), at)
	p.rod(CREAM, Vector3(0.36, 0.7, 0.0), Vector3(0.39, 0.45, 0.03), 0.004, 4)  # a pencil, never used
	p.rod(YELLOW, Vector3(0.39, 0.46, 0.03), Vector3(0.4, 0.32, 0.03), 0.011, 6)


static func _globe(p: Pen) -> void:
	p.lathe(OAK, [[0, 0], [0.24, 0], [0.24, 0.04], [0.2, 0.08], [0.19, 0.12], [0, 0.12]], Vector3.ZERO, Vector3.ZERO, 24)
	p.box(BRASS, Vector3(0.17, 0.05, 0.02), Vector3(0, 0.055, 0.228), Vector3.ZERO, 0.004)
	p.word(0, Vector3(0, 0.055, 0.24), 0.03)
	# The puddle, the house and one small bald hill.
	p.cyl("paint:#6fb0c8", 0.18, 0.02, Vector3(0, 0.12, 0), Vector3.ZERO, 0.004, 24)
	p.lump("paint:#7d8a86", Vector3(0.09, 0.05, 0.07), Vector3(-0.07, 0.14, -0.05), Vector3.ZERO, 2)
	p.box(CREAM, Vector3(0.1, 0.08, 0.08), Vector3(0.05, 0.17, 0.01), Vector3(0, -14, 0), 0.004)
	for s: float in [-1.0, 1.0]:
		p.box(RED, Vector3(0.075, 0.012, 0.1), Vector3(0.05 + 0.028 * s, 0.232, 0.01 - 0.007 * s), Vector3(0, -14, -40 * s), 0.003)
	p.box(DARK, Vector3(0.022, 0.045, 0.006), Vector3(0.06, 0.153, 0.053), Vector3(0, -14, 0), 0.001)
	p.rod(BRICK, Vector3(0.075, 0.23, -0.01), Vector3(0.075, 0.28, -0.01), 0.01, 5)
	for k: int in 3:
		p.ring("paint:#a9d3de", Vector3(-0.05 + 0.05 * k, 0.142, 0.1 - 0.02 * k), 0.025 + 0.008 * k, 0.003, Vector3.UP, 4, 14)
	var ball: Array = []
	for k: int in 13:
		var a: float = lerpf(-0.86, PI * 0.5, k / 12.0)
		ball.append([cos(a) * 0.215, sin(a) * 0.215])
	p.lathe("glasshouse", ball, Vector3(0, 0.285, 0), Vector3.ZERO, 26)
	for k: int in 3:
		p.lump("paint:#ffffff", Vector3(0.01, 0.045 - 0.01 * k, 0.01), Vector3(-0.115 - 0.024 * k, 0.43 - 0.04 * k, 0.105), Vector3(0, 0, -48), k)


static func _sparks(p: Pen) -> void:
	p.lathe(YELLOW, [[0, 0], [0.2, 0], [0.205, 0.01], [0.205, 0.4], [0.195, 0.41], [0.18, 0.4], [0.17, 0.08], [0, 0.07]], Vector3.ZERO, Vector3.ZERO, 24)
	p.cyl(SOOT, 0.172, 0.01, Vector3(0, 0.3, 0), Vector3.ZERO, 0.002, 22)
	for y: float in [0.05, 0.33]:
		p.ring("paint:#b9861f", Vector3(0, y, 0), 0.206, 0.008, Vector3.UP, 5, 24)
	p.b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0.21, 0, 1), Vector3(0.21, 0.17, 1)]), 12, 110.0), p.at * Transform3D(Basis(Vector3.UP, deg_to_rad(-35)), Vector3(0, 0.1, 0)))
	p.word(0, Vector3(0, 0.187, 0.216), 0.045, Color(0.6, 0.15, 0.1), Vector3.ZERO, 0.26)
	for k: int in 9:  # scorched where they went
		var a: float = TAU * k / 9.0 + 0.2
		p.lump(SOOT, Vector3(0.022, 0.05 + 0.03 * (k % 3), 0.006), Vector3(cos(a) * 0.205, 0.38 - 0.012 * (k % 3), sin(a) * 0.205), Vector3(0, 90 - rad_to_deg(a), 0), k % 4)
	# The lid, blown into a hat.
	p.lathe(STEEL, [[0.19, 0], [0.215, 0.0], [0.215, 0.03], [0.17, 0.04], [0.1, 0.1], [0.04, 0.15], [0, 0.16]], Vector3(0.12, 0.42, -0.1), Vector3(-34, 0, -52), 18)
	for k: int in 6:
		var a: float = k * 1.05
		p.rod(SOOT, Vector3(cos(a) * 0.24, 0.004, sin(a) * 0.24), Vector3(cos(a) * (0.36 + 0.05 * (k % 2)), 0.004, sin(a) * (0.36 + 0.05 * (k % 2))), 0.012, 4)


static func _mirror(p: Pen) -> void:
	var tilt := Vector3(-9, 0, 0)
	p.rod(OAK, Vector3(0, 0.0, -0.36), Vector3(0, 0.9, -0.1), 0.02, 7)
	p.box(BRASS, Vector3(0.74, 0.98, 0.045), Vector3(0, 0.5, 0), tilt, 0.02)
	p.box("paint:#8f6a2c", Vector3(0.62, 0.7, 0.05), Vector3(0, 0.57, -0.008), tilt, 0.01)
	var f := Pen.new(p.b, p.at * KitMesh.xf(Vector3(0, 0.57, 0.02), tilt))
	f.box("paint:#a9c0c9", Vector3(0.56, 0.64, 0.01), Vector3.ZERO, Vector3.ZERO, 0.003)
	# What a mirror shows from here: sky above, red ground below, and the light across it.
	f.box("paint:#c9dade", Vector3(0.56, 0.2, 0.003), Vector3(0, 0.215, 0.005), Vector3.ZERO, 0.001)
	f.box("paint:#a9735a", Vector3(0.56, 0.13, 0.003), Vector3(0, -0.25, 0.005), Vector3.ZERO, 0.001)
	for k: int in 2:
		f.box("paint:#eef5f5", Vector3(0.03 + 0.03 * k, 0.5, 0.002), Vector3(-0.08 + k * 0.1, 0.02, 0.0075), Vector3(0, 0, -32), 0.001)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			f.lump(BRASS, Vector3(0.05, 0.05, 0.025), Vector3(0.325 * x, 0.36 * y, 0.01))
	p.box("paint:#6d2f28", Vector3(0.6, 0.11, 0.015), Vector3(0, 0.115, 0.085), tilt, 0.004)
	p.word(0, Vector3(0, 0.116, 0.096), 0.04, Color(0.93, 0.8, 0.5), tilt, 0.58)
