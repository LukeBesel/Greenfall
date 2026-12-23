class_name OddProps
extends RefCounted
## The odd things Lumi finds in the trash (data/odd_finds.json, story/odd_finds.gd), the crate they stand in
## and what sticks out of an odd bale (story/odd_bales.gd). Built from plain shapes, front to +Z, standing on
## the ground. A thing is a list of painted parts, so the crate can draw all of them as one mesh; only its
## words, its glass and the part that moves ("Anim") are nodes of their own.

const CREAM := Color(0.87, 0.83, 0.73)
const DARK := Color(0.13, 0.13, 0.14)
const RED := Color(0.62, 0.13, 0.1)
const TEAL := Color(0.13, 0.38, 0.4)
const YELLOW := Color(0.82, 0.58, 0.12)
const ORANGE := Color(0.83, 0.33, 0.08)
const GREEN := Color(0.17, 0.33, 0.16)
const WOOD := Color(0.4, 0.26, 0.15)
const PALE_WOOD := Color(0.6, 0.45, 0.29)
const STEEL := Color(0.62, 0.64, 0.66)
const BRASS := Color(0.7, 0.52, 0.26)

## The crate: four boards of six places.
const ROW: int = 6
const PLACE_W: float = 0.235
const TIER_H: float = 0.405
const BOARD_Y: float = 0.14
const DEEP: float = 0.3


## One thing's parts. paint, metal, glass and anim are ProcMesh.merge lists.
class Kit:
	var paint: Array = []
	var metal: Array = []
	var glass: Array = []
	var anim: Array = []
	var anim_at := Vector3.ZERO     # where the moving part hangs
	var anim_rest := Vector3.ONE    # and its scale while nothing happens
	var words: Array = []           # [msgid, widest m, tallest m, colour, position, turn in degrees]
	var tint := Color(0.75, 0.88, 0.92, 0.28)

	func p(m: Mesh, col: Color, at := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		paint.append(ProcMesh.part(m, Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl), at), col))

	func m(me: Mesh, col: Color, at := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		metal.append(ProcMesh.part(me, Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl), at), col))

	func a(me: Mesh, col: Color, at := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		anim.append(ProcMesh.part(me, Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl), at), col))


static var _kits: Dictionary = {}


# --- Shapes -----------------------------------------------------------------------------------------

## A round-ended or flat body swept along `path`, `radii` (across, deep) at each point.
static func tube(path: Array, radii: Array, segs: int = 12, side: Vector3 = Vector3.RIGHT) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = path.size()
	for i: int in n:
		var t: Vector3 = ((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var u: Vector3 = (side - t * side.dot(t)).normalized()
		var v: Vector3 = t.cross(u)
		var r: Vector2 = radii[i] if radii[i] is Vector2 else Vector2.ONE * float(radii[i])
		for k: int in segs:
			var a: float = TAU * k / segs
			st.add_vertex((path[i] as Vector3) + u * cos(a) * r.x + v * sin(a) * r.y)
	for i: int in n - 1:
		for k: int in segs:
			var q: int = (k + 1) % segs
			for idx: int in [i * segs + k, (i + 1) * segs + k, i * segs + q, (i + 1) * segs + k, (i + 1) * segs + q, i * segs + q]:
				st.add_index(idx)
	st.add_vertex(path[0])
	st.add_vertex(path[n - 1])
	for k: int in segs:
		var q: int = (k + 1) % segs
		for idx: int in [n * segs, k, q, n * segs + 1, (n - 1) * segs + q, (n - 1) * segs + k]:
			st.add_index(idx)
	st.generate_normals()
	return st.commit()


## A turned shape: `profile` is (radius, height) from the bottom up the outside (and down the inside).
## Corners sharper than about 40 degrees stay sharp.
static func lathe(profile: Array, segs: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nrm: Array[Vector2] = []
	for i: int in profile.size() - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		nrm.append(Vector2(d.y, -d.x).normalized())
	for i: int in nrm.size():
		var ends: Array[Vector2] = [nrm[i], nrm[i]]
		if i > 0 and nrm[i].dot(nrm[i - 1]) > 0.76:
			ends[0] = (nrm[i] + nrm[i - 1]).normalized()
		if i < nrm.size() - 1 and nrm[i].dot(nrm[i + 1]) > 0.76:
			ends[1] = (nrm[i] + nrm[i + 1]).normalized()
		for k: int in segs + 1:
			var a: float = TAU * k / segs
			for e: int in 2:
				var at: Vector2 = profile[i + e]
				st.set_normal(Vector3(ends[e].x * cos(a), ends[e].y, -ends[e].x * sin(a)))
				st.add_vertex(Vector3(at.x * cos(a), at.y, -at.x * sin(a)))
		var o: int = i * (segs + 1) * 2
		for k: int in segs:
			var b: int = o + k * 2
			for idx: int in [b, b + 1, b + 2, b + 1, b + 3, b + 2]:
				st.add_index(idx)
	return st.commit()


static func _box(x: float, y: float, z: float, round_m: float = 0.0) -> Mesh:
	return ProcMesh.rounded_box(Vector3(x, y, z), round_m, 2) if round_m > 0.0 else ProcMesh.box(Vector3(x, y, z))


# --- Nodes ------------------------------------------------------------------------------------------

static func kit(id: String) -> Kit:
	if not _kits.has(id):
		var k := Kit.new()
		if id.begins_with("boot"):
			_boot(k, id)
		else:
			match id:
				"trophy": _trophy(k)
				"umbrella": _umbrella(k)
				"clock": _clock(k)
				"key": _key(k)
				"chicken": _chicken(k)
				"card": _card(k)
				"jar": _jar(k)
				"cone": _cone(k)
				"globe": _globe(k)
				"remote": _remote(k)
				"glove": _glove(k)
				"wet_paint": _wet_paint(k)
				"frame": _frame(k)
				"door": _door(k)
				"dice": _dice(k)
				"page": _page(k)
				"toy": _toy(k)
				"bell": _bell(k)
				"bulb": _bulb(k)
				"plant": _plant(k)
				"gnome_hat": _gnome_hat(k)
				"teddy_arm": _teddy_arm(k)
				"mat": _mat(k)
				"crate": _crate(k)
				_: push_warning("no odd thing called %s" % id)
		for list: Array in [k.paint, k.metal, k.anim]:  # EggProps.vc reads vertex colours as linear light
			for part: Dictionary in list:
				var c: Color = part["color"]
				part["color"] = Color(pow(c.r, 1.55), pow(c.g, 1.55), pow(c.b, 1.55))
		_kits[id] = k
	return _kits[id]


## The thing on its own, as Lumi holds it up. Children: Paint, Metal, Glass, Words and Anim.
static func build(id: String) -> Node3D:
	var k := kit(id)
	var n := _assemble(k.paint, k.metal, k.glass, k.words, k.tint)
	n.name = "Odd_" + id
	if not k.anim.is_empty():
		var a := EggProps.mesh(ProcMesh.merge(k.anim), EggProps.vc(), k.anim_at, Vector3.ZERO, k.anim_rest)
		a.name = "Anim"
		n.add_child(a)
	return n


static func _assemble(paint: Array, metal: Array, glass: Array, words: Array, tint: Color) -> Node3D:
	var n := Node3D.new()
	if not paint.is_empty():
		n.add_child(EggProps.mesh(ProcMesh.merge(paint), EggProps.vc()))
	if not metal.is_empty():
		n.add_child(EggProps.mesh(ProcMesh.merge(metal), EggProps.vc(0.35, 0.65)))
	if not glass.is_empty():
		var g := EggProps.mesh(ProcMesh.merge(glass), Mats.glass(tint))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(g)
	for w: Array in words:
		n.add_child(word(w))
	return n


## Words painted on a thing, as large as fits (a translation may be longer).
static func word(w: Array) -> Label3D:
	var text: String = TranslationServer.translate(str(w[0]))
	var l := EggProps.label(text, 64, w[3], w[4], w[5])
	var s: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64)
	l.pixel_size = minf(float(w[1]) / maxf(s.x, 1.0), float(w[2]) / maxf(s.y, 1.0))
	l.visibility_range_end = 16.0
	return l


# --- The crate -------------------------------------------------------------------------------------

## Where place `i` is, on the crate's boards: top board first, left to right.
static func place(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var tier: int = 3 - (i / ROW) % 4
	return Vector3((i % ROW - (ROW - 1) * 0.5) * PLACE_W, BOARD_Y + 0.012 + tier * TIER_H, 0.015)


## Things on the boards: {place: id}, drawn together (at most three meshes and a few words).
static func shelf(things: Dictionary) -> Node3D:
	var paint: Array = []
	var metal: Array = []
	var glass: Array = []
	var words: Array = []
	for i: int in things:
		var k := kit(things[i])
		var s: float = shelf_scale(k)
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float((i * 37) % 17) - 8.0)).scaled(Vector3.ONE * s), place(i))
		for pair: Array in [[k.paint, paint], [k.metal, metal], [k.glass, glass]]:
			for part: Dictionary in pair[0]:
				pair[1].append(ProcMesh.part(part["mesh"], xf * (part["xform"] as Transform3D), part["color"]))
		for part: Dictionary in k.anim:
			paint.append(ProcMesh.part(part["mesh"], xf * Transform3D(Basis.from_scale(k.anim_rest), k.anim_at) * (part["xform"] as Transform3D), part["color"]))
		for w: Array in k.words:
			var at: Vector3 = xf * (w[4] as Vector3)
			words.append([w[0], float(w[1]) * s, float(w[2]) * s, w[3], at, (w[5] as Vector3) + Vector3(0, rad_to_deg(xf.basis.get_euler().y), 0)])
	return _assemble(paint, metal, glass, words, Color(0.75, 0.88, 0.92, 0.28))


## Everything fits its place: 0.2 m wide, 0.32 m tall.
static func shelf_scale(k: Kit) -> float:
	var box := bounds(k)
	return minf(1.0, minf(0.205 / maxf(box.size.x, 0.01), 0.325 / maxf(box.end.y, 0.01)))


static func bounds(k: Kit) -> AABB:
	var out := AABB()
	var rest := Transform3D(Basis.from_scale(k.anim_rest), k.anim_at)
	for list: Array in [k.paint, k.metal, k.glass, k.anim]:
		for part: Dictionary in list:
			var b: AABB = (rest if is_same(list, k.anim) else Transform3D.IDENTITY) * (part["xform"] as Transform3D) * (part["mesh"] as Mesh).get_aabb()
			out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


static func _crate(k: Kit) -> void:
	var w: float = PLACE_W * ROW + 0.06
	var tall: float = BOARD_Y + TIER_H * 4.0
	var tone := [Color(0.47, 0.33, 0.2), Color(0.42, 0.29, 0.17), Color(0.51, 0.36, 0.22)]
	for t: int in 4:
		k.p(_box(w, 0.024, DEEP), tone[t % 3], Vector3(0, BOARD_Y + t * TIER_H, 0))
		k.p(_box(w, 0.04, 0.018), tone[(t + 1) % 3], Vector3(0, BOARD_Y + t * TIER_H - 0.003, DEEP * 0.5 + 0.006))
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.5]:
			k.p(_box(0.05, tall, 0.04), tone[1], Vector3(sx * (w * 0.5 + 0.022), tall * 0.5, z * (DEEP - 0.02)))
		for i: int in 4:
			k.p(_box(0.018, 0.14, DEEP), tone[i % 3], Vector3(sx * (w * 0.5 + 0.008), BOARD_Y + 0.09 + i * TIER_H, 0))
	for i: int in 9:
		k.p(_box(w + 0.05, 0.165, 0.016), tone[(i * 2 + 1) % 3].darkened(0.18), Vector3(0, 0.17 + i * 0.187, -DEEP * 0.5 - 0.004))
	k.p(_box(w + 0.1, 0.17, 0.03), CREAM.darkened(0.08), Vector3(0, tall + 0.045, DEEP * 0.5 - 0.02))
	k.p(_box(w + 0.13, 0.02, 0.036), tone[1], Vector3(0, tall + 0.135, DEEP * 0.5 - 0.02))
	k.p(_box(w + 0.13, 0.02, 0.036), tone[1], Vector3(0, tall - 0.045, DEEP * 0.5 - 0.02))
	for sx: float in [-1.0, 1.0]:
		k.m(ProcMesh.cyl(0.012, 0.012, 0.012, 8), STEEL, Vector3(sx * w * 0.5, tall + 0.045, DEEP * 0.5 - 0.002), Vector3(90, 0, 0))
	k.words.append(["LOST AND FOUND", w - 0.12, 0.15, DARK, Vector3(0, tall + 0.045, DEEP * 0.5 - 0.003), Vector3.ZERO])


## The doormat for the pair of boots, with a card.
static func _mat(k: Kit) -> void:
	k.p(_box(0.62, 0.018, 0.4, 0.008), Color(0.34, 0.25, 0.15), Vector3(0, 0.009, 0))
	for sx: float in [-1.0, 1.0]:
		k.p(_box(0.03, 0.004, 0.36), DARK, Vector3(sx * 0.26, 0.019, 0))
	k.p(_box(0.27, 0.13, 0.008), CREAM, Vector3(-0.0, 0.075, 0.215), Vector3(-14, 0, 0))
	k.words.append(["SIZE 42. TAKE THEM.", 0.24, 0.07, DARK, Vector3(0, 0.077, 0.2205), Vector3(-14, 0, 0)])


# --- The things ------------------------------------------------------------------------------------

## A rubber boot. A left one bends to its big toe, on the wearer's right.
static func _boot(k: Kit, id: String) -> void:
	var left: bool = id != "boot_right"
	var col: Color = {"boot_10": Color(0.2, 0.34, 0.2), "boot_11": Color(0.8, 0.57, 0.13)}.get(id, Color(0.6, 0.12, 0.09))
	var s: float = -1.0 if left else 1.0
	var foot: Array = [Vector3(0, 0.05, -0.095), Vector3(0, 0.052, -0.085), Vector3(0, 0.058, -0.055), Vector3(0, 0.062, 0.0), Vector3(s * 0.006, 0.056, 0.06),
		Vector3(s * 0.016, 0.05, 0.11), Vector3(s * 0.024, 0.045, 0.145), Vector3(s * 0.028, 0.04, 0.166), Vector3(s * 0.028, 0.038, 0.174)]
	k.p(tube(foot, [Vector2(0.012, 0.012), Vector2(0.034, 0.03), Vector2(0.05, 0.05), Vector2(0.05, 0.056), Vector2(0.052, 0.046),
		Vector2(0.056, 0.037), Vector2(0.05, 0.031), Vector2(0.032, 0.022), Vector2(0.01, 0.008)], 16), col)
	k.p(tube([Vector3(0, 0.05, -0.03), Vector3(0, 0.1, -0.034), Vector3(0, 0.15, -0.038), Vector3(0, 0.23, -0.036), Vector3(0, 0.315, -0.032)],
		[Vector2(0.05, 0.062), Vector2(0.048, 0.06), Vector2(0.049, 0.056), Vector2(0.056, 0.062), Vector2(0.061, 0.066)], 18), col)
	k.p(tube([Vector3(0, 0.3, -0.032), Vector3(0, 0.302, -0.032), Vector3(0, 0.32, -0.032), Vector3(0, 0.322, -0.032)],
		[Vector2(0.061, 0.066), Vector2(0.067, 0.072), Vector2(0.067, 0.072), Vector2(0.061, 0.066)], 18), col.darkened(0.35))
	k.p(ProcMesh.cyl(0.056, 0.056, 0.003, 18), Color(0.05, 0.045, 0.04), Vector3(0, 0.3225, -0.032), Vector3.ZERO, Vector3(1, 1, 1.08))
	var sole: Array = foot.map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0.014, v.z * 1.04))
	k.p(tube(sole, [Vector2(0.02, 0.01), Vector2(0.042, 0.014), Vector2(0.055, 0.014), Vector2(0.05, 0.014), Vector2(0.057, 0.014),
		Vector2(0.063, 0.014), Vector2(0.056, 0.014), Vector2(0.037, 0.014), Vector2(0.014, 0.01)], 16), Color(0.1, 0.09, 0.08))
	k.p(_box(0.085, 0.03, 0.07, 0.01), Color(0.1, 0.09, 0.08), Vector3(0, 0.015, -0.055))
	k.p(_box(0.07, 0.036, 0.01, 0.003), CREAM, Vector3(0, 0.255, 0.029), Vector3(-3, 0, 0))
	k.words.append(["LEFT" if left else "RIGHT", 0.062, 0.03, DARK, Vector3(0, 0.255, 0.0355), Vector3(-3, 0, 0)])


static func _trophy(k: Kit) -> void:
	k.p(_box(0.19, 0.075, 0.12, 0.006), Color(0.16, 0.1, 0.07), Vector3(0, 0.0375, 0))
	k.p(_box(0.14, 0.03, 0.09, 0.006), Color(0.16, 0.1, 0.07), Vector3(0, 0.09, 0))
	k.m(_box(0.165, 0.046, 0.006), Color(0.8, 0.8, 0.78), Vector3(0, 0.037, 0.0605))
	k.words.append(["2ND PLACE", 0.15, 0.042, DARK, Vector3(0, 0.037, 0.0645), Vector3.ZERO])
	var silver := Color(0.78, 0.79, 0.8)
	k.m(lathe([Vector2(0.0, 0.104), Vector2(0.036, 0.105), Vector2(0.034, 0.112), Vector2(0.013, 0.122), Vector2(0.01, 0.145), Vector2(0.018, 0.153), Vector2(0.012, 0.162),
		Vector2(0.04, 0.18), Vector2(0.062, 0.21), Vector2(0.07, 0.25), Vector2(0.074, 0.3), Vector2(0.08, 0.305), Vector2(0.078, 0.31), Vector2(0.069, 0.304),
		Vector2(0.062, 0.25), Vector2(0.03, 0.2), Vector2(0.0, 0.195)], 24), silver)
	for sx: float in [-1.0, 1.0]:
		k.m(tube([Vector3(sx * 0.07, 0.29, 0), Vector3(sx * 0.1, 0.298, 0), Vector3(sx * 0.118, 0.275, 0), Vector3(sx * 0.108, 0.235, 0), Vector3(sx * 0.058, 0.205, 0)],
			[0.007, 0.007, 0.008, 0.007, 0.006], 8, Vector3.BACK), silver)


static func _umbrella(k: Kit) -> void:
	k.m(ProcMesh.cyl(0.006, 0.006, 0.31, 8), STEEL, Vector3(0, 0.205, 0))
	k.p(tube([Vector3(0, 0.08, 0), Vector3(0, 0.045, 0), Vector3(0.008, 0.022, 0), Vector3(0.03, 0.012, 0), Vector3(0.05, 0.024, 0), Vector3(0.054, 0.046, 0)],
		[0.011, 0.011, 0.011, 0.011, 0.011, 0.009], 10, Vector3.BACK), WOOD)
	k.m(ProcMesh.cyl(0.002, 0.005, 0.03, 8), STEEL, Vector3(0, 0.372, 0))
	k.anim_at = Vector3(0, 0.358, 0)
	k.anim_rest = Vector3(0.15, 2.1, 0.15)
	k.a(canopy(0.24, 0.11), YELLOW)
	for i: int in 8:
		var a: float = TAU * i / 8.0
		k.a(tube([Vector3(0, 0.002, 0), Vector3(cos(a) * 0.14, -0.026, sin(a) * 0.14), Vector3(cos(a) * 0.242, -0.111, sin(a) * 0.242)], [0.003, 0.003, 0.003], 5, Vector3.UP), RED)


## An open umbrella's cloth, both sides, its edge drawn in between the ribs.
static func canopy(r: float, drop: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 32
	const R := 6
	for face: int in 2:
		for i: int in R + 1:
			var t: float = float(i) / R
			for j: int in N:
				var dip: float = absf(sin(TAU * j / N * 4.0))
				var rr: float = r * t * (1.0 - 0.09 * dip * t)
				var a: float = TAU * j / N
				st.add_vertex(Vector3(cos(a) * rr, -drop * t * t + 0.012 * dip * t * t - 0.003 * face, -sin(a) * rr))
		var o: int = face * (R + 1) * N
		for i: int in R:
			for j: int in N:
				var q: int = (j + 1) % N
				var a: int = o + (i + 1) * N + j
				var b: int = o + i * N + j
				var c: int = o + (i + 1) * N + q
				var d: int = o + i * N + q
				for idx: int in ([a, b, c, b, d, c] if face == 0 else [a, c, b, b, c, d]):
					st.add_index(idx)
	st.generate_normals()
	return st.commit()


static func _clock(k: Kit) -> void:
	k.p(lathe([Vector2(0.0, -0.045), Vector2(0.095, -0.045), Vector2(0.108, -0.036), Vector2(0.112, 0.0), Vector2(0.108, 0.036), Vector2(0.096, 0.046), Vector2(0.092, 0.036), Vector2(0.0, 0.036)], 28),
		TEAL, Vector3(0, 0.145, 0), Vector3(90, 0, 0))
	k.p(ProcMesh.cyl(0.09, 0.09, 0.004, 28), CREAM, Vector3(0, 0.145, 0.037), Vector3(90, 0, 0))
	for i: int in 12:
		var a: float = TAU * i / 12.0
		k.p(_box(0.005, 0.018 if i % 3 == 0 else 0.009, 0.003), DARK, Vector3(sin(a) * 0.078, 0.145 + cos(a) * 0.078, 0.04), Vector3(0, 0, -rad_to_deg(a)))
	k.p(_box(0.009, 0.05, 0.003), DARK, Vector3(-0.014, 0.164, 0.042), Vector3(0, 0, 36))
	k.p(_box(0.006, 0.07, 0.003), DARK, Vector3(0.03, 0.158, 0.043), Vector3(0, 0, -66))
	k.p(_box(0.003, 0.06, 0.003), RED, Vector3(0.006, 0.12, 0.044), Vector3(0, 0, 14))
	k.p(ProcMesh.cyl(0.007, 0.007, 0.006, 10), RED, Vector3(0, 0.145, 0.044), Vector3(90, 0, 0))
	for sx: float in [-1.0, 1.0]:
		k.m(ProcMesh.hemisphere(0.045, 18, 6), BRASS, Vector3(sx * 0.06, 0.25, 0), Vector3(0, 0, -sx * 28))
		k.m(ProcMesh.cyl(0.005, 0.005, 0.03, 6), STEEL, Vector3(sx * 0.053, 0.24, 0), Vector3(0, 0, -sx * 28))
		k.p(tube([Vector3(sx * 0.055, 0.06, 0.0), Vector3(sx * 0.08, 0.012, 0.0), Vector3(sx * 0.082, 0.004, 0)], [0.009, 0.01, 0.012], 8, Vector3.BACK), DARK)
	k.m(ProcMesh.cyl(0.003, 0.003, 0.045, 6), STEEL, Vector3(0, 0.275, 0))
	k.m(ProcMesh.sphere(0.011, 10, 6), STEEL, Vector3(0, 0.297, 0))


static func _key(k: Kit) -> void:
	k.m(ProcMesh.torus(0.03, 0.05, 24, 10), BRASS, Vector3(0, 0.285, 0), Vector3(90, 0, 0))
	k.m(ProcMesh.cyl(0.011, 0.011, 0.23, 12), BRASS, Vector3(0, 0.125, 0))
	for e: Array in [[0.225, 0.017], [0.205, 0.015], [0.006, 0.014]]:
		k.m(ProcMesh.cyl(e[1], e[1], 0.012, 12), BRASS, Vector3(0, e[0], 0))
	for e: Array in [[0.03, 0.046], [0.052, 0.034], [0.078, 0.046]]:
		k.m(_box(e[1], 0.016, 0.011), BRASS, Vector3(float(e[1]) * 0.5 + 0.004, e[0], 0))
	k.p(tube([Vector3(-0.03, 0.262, 0.012), Vector3(-0.012, 0.23, 0.022), Vector3(0, 0.205, 0.026)], [0.0025, 0.0025, 0.0025], 6), RED)
	k.p(_box(0.19, 0.085, 0.006, 0.0025), CREAM, Vector3(0.0, 0.158, 0.026), Vector3(0, 0, -5))
	k.words.append(["NOT THIS ONE", 0.17, 0.05, RED, Vector3(0.0, 0.156, 0.031), Vector3(0, 0, -5)])


static func _chicken(k: Kit) -> void:
	var skin := Color(0.85, 0.62, 0.16)
	k.anim_at = Vector3(0, 0.06, 0)
	# Long body, longer neck, a small surprised head.
	k.a(tube([Vector3(0, 0.0, 0), Vector3(0, 0.006, 0), Vector3(0, 0.035, 0), Vector3(0, 0.075, 0.003), Vector3(0, 0.12, 0), Vector3(0, 0.155, -0.006), Vector3(0.004, 0.2, -0.004), Vector3(0.004, 0.225, 0.002),
		Vector3(0.004, 0.245, 0.004), Vector3(0.004, 0.268, 0.002), Vector3(0.004, 0.278, 0.0)],
		[0.008, 0.024, Vector2(0.045, 0.042), Vector2(0.05, 0.046), Vector2(0.038, 0.035), 0.021, 0.018, 0.026, 0.031, 0.02, 0.006], 16), skin)
	for i: int in 3:
		k.a(ProcMesh.sphere(0.014 - absf(i - 1) * 0.002, 10, 6), RED, Vector3(0.004, 0.281 + (1 - absi(i - 1)) * 0.007, 0.016 - i * 0.015))
	k.a(ProcMesh.cyl(0.001, 0.014, 0.036, 10), ORANGE, Vector3(0.004, 0.243, 0.047), Vector3(82, 0, 0), Vector3(1, 1, 0.7))
	k.a(ProcMesh.cyl(0.001, 0.011, 0.026, 10), ORANGE, Vector3(0.004, 0.229, 0.04), Vector3(112, 0, 0), Vector3(1, 1, 0.6))
	for sx: float in [-1.0, 1.0]:
		k.a(ProcMesh.sphere(0.0095, 10, 6), CREAM, Vector3(0.004 + sx * 0.018, 0.253, 0.026))
		k.a(ProcMesh.sphere(0.0045, 8, 5), DARK, Vector3(0.004 + sx * 0.0195, 0.254, 0.0345))
		k.a(ProcMesh.sphere(0.011, 8, 5), RED, Vector3(0.004 + sx * 0.007, 0.207, 0.027), Vector3.ZERO, Vector3(0.7, 1.4, 0.6))
		k.a(tube([Vector3(sx * 0.034, 0.12, 0), Vector3(sx * 0.055, 0.1, 0.006), Vector3(sx * 0.064, 0.065, 0.01), Vector3(sx * 0.06, 0.042, 0.01)],
			[Vector2(0.008, 0.012), Vector2(0.01, 0.022), Vector2(0.008, 0.02), Vector2(0.004, 0.007)], 10, Vector3.RIGHT), skin.darkened(0.12))
		k.a(tube([Vector3(sx * 0.022, 0.012, 0), Vector3(sx * 0.026, -0.03, 0), Vector3(sx * 0.028, -0.048, 0.004), Vector3(sx * 0.03, -0.054, 0.032)],
			[0.009, 0.007, 0.007, Vector2(0.018, 0.004)], 8), ORANGE)


static func _card(k: Kit) -> void:
	k.p(_box(0.17, 0.23, 0.005), Color(0.24, 0.46, 0.5), Vector3(0, 0.115, -0.012), Vector3(-6, 0, 0))
	k.p(_box(0.158, 0.218, 0.002), CREAM, Vector3(0, 0.115, -0.0085), Vector3(-6, 0, 0))
	# The cover, folded half open, with a cake on it.
	var hinge := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-6), deg_to_rad(-38), 0)), Vector3(-0.085, 0, -0.008))
	for e: Array in [[_box(0.17, 0.23, 0.005), Color(0.24, 0.46, 0.5), Vector3(0.085, 0.115, 0)], [_box(0.09, 0.05, 0.003), CREAM, Vector3(0.085, 0.09, 0.004)],
			[_box(0.09, 0.012, 0.004), RED, Vector3(0.085, 0.104, 0.0045)], [_box(0.11, 0.008, 0.004), YELLOW, Vector3(0.085, 0.062, 0.0045)],
			[_box(0.007, 0.04, 0.003), Color(0.85, 0.7, 0.7), Vector3(0.085, 0.134, 0.004)], [ProcMesh.sphere(0.008, 8, 6), ORANGE, Vector3(0.085, 0.162, 0.004)],
			[_box(0.007, 0.032, 0.003), Color(0.85, 0.7, 0.7), Vector3(0.06, 0.13, 0.004)], [ProcMesh.sphere(0.007, 8, 6), ORANGE, Vector3(0.06, 0.153, 0.004)],
			[_box(0.007, 0.032, 0.003), Color(0.85, 0.7, 0.7), Vector3(0.11, 0.13, 0.004)], [ProcMesh.sphere(0.007, 8, 6), ORANGE, Vector3(0.11, 0.153, 0.004)]]:
		k.paint.append(ProcMesh.part(e[0], hinge * Transform3D(Basis(), e[2]), e[1]))
	k.p(ProcMesh.cyl(0.022, 0.022, 0.006, 14), DARK, Vector3(0.05, 0.05, -0.004), Vector3(84, 0, 0))


static func _jar(k: Kit) -> void:
	k.tint = Color(0.72, 0.88, 0.9, 0.3)
	k.glass.append(ProcMesh.part(lathe([Vector2(0.0, 0.004), Vector2(0.07, 0.004), Vector2(0.08, 0.014), Vector2(0.082, 0.05), Vector2(0.082, 0.16), Vector2(0.076, 0.18), Vector2(0.06, 0.192), Vector2(0.06, 0.2)], 24)))
	k.m(lathe([Vector2(0.0, 0.196), Vector2(0.066, 0.196), Vector2(0.067, 0.224), Vector2(0.063, 0.23), Vector2(0.0, 0.231)], 24), Color(0.72, 0.6, 0.36))
	k.p(ProcMesh.cyl(0.07, 0.07, 0.006, 24), CREAM.darkened(0.3), Vector3(0, 0.005, 0))
	k.p(_box(0.128, 0.078, 0.004), CREAM, Vector3(0, 0.1, 0.083))
	k.p(_box(0.128, 0.005, 0.005), TEAL, Vector3(0, 0.132, 0.083))
	k.p(_box(0.128, 0.005, 0.005), TEAL, Vector3(0, 0.068, 0.083))
	k.words.append(["SPARE AIR", 0.112, 0.05, DARK, Vector3(0, 0.1, 0.0865), Vector3.ZERO])


static func _cone(k: Kit) -> void:
	k.p(_box(0.12, 0.012, 0.12, 0.004), Color(0.75, 0.27, 0.06), Vector3(0, 0.006, 0))
	k.p(lathe([Vector2(0.045, 0.012), Vector2(0.034, 0.05)], 20), ORANGE)
	k.p(lathe([Vector2(0.0345, 0.05), Vector2(0.024, 0.085)], 20), CREAM)
	k.p(lathe([Vector2(0.0235, 0.085), Vector2(0.012, 0.128), Vector2(0.009, 0.131), Vector2(0.0, 0.131)], 20), ORANGE)


static func _globe(k: Kit) -> void:
	k.tint = Color(0.78, 0.9, 0.98, 0.2)
	k.p(lathe([Vector2(0.0, 0.0), Vector2(0.095, 0.0), Vector2(0.098, 0.016), Vector2(0.086, 0.03), Vector2(0.082, 0.05), Vector2(0.074, 0.056), Vector2(0.0, 0.056)], 28), WOOD)
	k.glass.append(ProcMesh.part(ProcMesh.sphere(0.096, 26, 14), Transform3D(Basis(), Vector3(0, 0.135, 0))))
	k.p(ProcMesh.sphere(0.08, 20, 8), Color(0.88, 0.91, 0.93), Vector3(0, 0.076, 0), Vector3.ZERO, Vector3(1, 0.2, 1))
	for e: Array in [[-0.034, 0.05, 0.0, CREAM], [-0.008, 0.092, -0.012, Color(0.7, 0.42, 0.3)], [0.02, 0.066, 0.004, Color(0.76, 0.7, 0.56)], [0.042, 0.044, -0.008, Color(0.42, 0.58, 0.62)]]:
		var h: float = e[1]
		k.p(_box(0.023, h, 0.023), e[3], Vector3(e[0], 0.086 + h * 0.5, e[2]))
		k.p(_box(0.026, 0.005, 0.026), Color(0.95, 0.96, 0.97), Vector3(e[0], 0.088 + h, e[2]))
		for y: int in int(h / 0.018):
			k.p(_box(0.014, 0.006, 0.002), Color(0.25, 0.3, 0.33), Vector3(e[0], 0.098 + y * 0.017, float(e[2]) + 0.0125))
	for e: Array in [[-0.05, 0.022], [0.004, 0.03], [0.034, 0.028]]:
		k.p(ProcMesh.cyl(0.001, 0.012, 0.034, 8), GREEN, Vector3(e[0], 0.106, e[1]))


static func _remote(k: Kit) -> void:
	k.p(_box(0.088, 0.23, 0.032, 0.01), Color(0.17, 0.18, 0.2), Vector3(0, 0.115, 0))
	k.p(_box(0.068, 0.2, 0.004), Color(0.28, 0.3, 0.32), Vector3(0, 0.112, 0.0155))
	k.p(ProcMesh.cyl(0.017, 0.017, 0.01, 16), RED, Vector3(0, 0.175, 0.019), Vector3(90, 0, 0))
	for y: int in 4:
		for x: int in 3:
			k.p(_box(0.014, 0.013, 0.008, 0.003), CREAM if y < 3 else TEAL, Vector3((x - 1) * 0.02, 0.135 - y * 0.026, 0.019))
	k.m(ProcMesh.cyl(0.003, 0.004, 0.09, 8), STEEL, Vector3(0.03, 0.272, -0.004), Vector3(0, 0, -8))
	k.m(ProcMesh.sphere(0.007, 8, 6), STEEL, Vector3(0.0365, 0.318, -0.004))


static func _glove(k: Kit) -> void:
	var wool := Color(0.56, 0.2, 0.18)
	k.p(tube([Vector3(0, 0.0, 0), Vector3(0, 0.012, 0), Vector3(0, 0.055, 0)], [Vector2(0.044, 0.024), Vector2(0.05, 0.028), Vector2(0.045, 0.024)], 16), CREAM)
	for y: float in [0.018, 0.04]:
		k.p(tube([Vector3(0, y - 0.005, 0), Vector3(0, y + 0.005, 0)], [Vector2(0.0505, 0.0285), Vector2(0.05, 0.028)], 16), TEAL)
	k.p(tube([Vector3(0, 0.05, 0), Vector3(0, 0.08, 0), Vector3(0, 0.125, 0), Vector3(0, 0.155, 0), Vector3(0, 0.168, 0)],
		[Vector2(0.043, 0.024), Vector2(0.052, 0.028), Vector2(0.057, 0.027), Vector2(0.052, 0.022), Vector2(0.034, 0.012)], 18), wool)
	for e: Array in [[-0.043, 0.055, -0.2], [-0.015, 0.075, -0.05], [0.015, 0.078, 0.06], [0.043, 0.066, 0.2]]:
		var d := Vector3(sin(float(e[2])), cos(float(e[2])), 0)
		var o := Vector3(e[0], 0.142, 0)
		var l: float = e[1]
		k.p(tube([o, o + d * l * 0.5, o + d * (l - 0.01), o + d * (l - 0.002), o + d * l], [0.0155, 0.0155, 0.0145, 0.009, 0.002], 12), wool)
	k.p(tube([Vector3(0.036, 0.078, 0), Vector3(0.068, 0.108, 0.002), Vector3(0.084, 0.142, 0.002), Vector3(0.087, 0.153, 0.002), Vector3(0.0875, 0.156, 0.002)], [0.019, 0.018, 0.016, 0.009, 0.002], 12), wool)


static func _wet_paint(k: Kit) -> void:
	for sz: float in [-1.0, 1.0]:
		k.p(_box(0.23, 0.27, 0.01, 0.004), YELLOW, Vector3(0, 0.14, sz * 0.04), Vector3(-sz * 13, 0, 0))
	k.p(_box(0.195, 0.115, 0.003), CREAM, Vector3(0, 0.16, 0.0425), Vector3(-13, 0, 0))
	k.words.append(["WET PAINT", 0.175, 0.09, DARK, Vector3(0, 0.16, 0.0455), Vector3(-13, 0, 0)])
	# Still wet.
	for e: Array in [[-0.08, 0.05], [-0.055, 0.03], [0.02, 0.022], [0.07, 0.045]]:
		var y0: float = 0.105
		var y1: float = y0 - float(e[1])
		var on := func(y: float) -> Vector3: return Vector3(e[0], y, 0.0475 + (0.14 - y) * 0.231)
		k.p(tube([on.call(y0), on.call(y1 + 0.008), on.call(y1), on.call(y1 - 0.004)], [0.004, 0.0045, 0.0065, 0.002], 8), Color(0.12, 0.35, 0.42))


static func _frame(k: Kit) -> void:
	k.p(_box(0.21, 0.27, 0.012), DARK, Vector3(0, 0.138, -0.004))
	for sx: float in [-1.0, 1.0]:
		k.p(_box(0.022, 0.28, 0.024, 0.006), BRASS.darkened(0.25), Vector3(sx * 0.104, 0.14, 0))
	for y: float in [0.011, 0.269]:
		k.p(_box(0.226, 0.022, 0.024, 0.006), BRASS.darkened(0.25), Vector3(0, y, 0))
	k.p(_box(0.186, 0.17, 0.003), Color(0.62, 0.72, 0.72), Vector3(0, 0.17, 0.0035))
	k.p(_box(0.186, 0.05, 0.0035), Color(0.5, 0.42, 0.32), Vector3(0, 0.11, 0.0037))
	k.p(_box(0.186, 0.058, 0.004), CREAM, Vector3(0, 0.052, 0.0035))
	# Its portrait: a chair.
	k.p(_box(0.056, 0.008, 0.012), WOOD, Vector3(0, 0.15, 0.01))
	k.p(_box(0.05, 0.034, 0.006), WOOD, Vector3(0, 0.198, 0.008))
	for sx: float in [-1.0, 1.0]:
		k.p(_box(0.006, 0.07, 0.006), WOOD.darkened(0.2), Vector3(sx * 0.024, 0.18, 0.008))
		k.p(_box(0.006, 0.05, 0.007), WOOD.darkened(0.2), Vector3(sx * 0.025, 0.124, 0.011))
	k.words.append(["OUR FOUNDER", 0.165, 0.045, DARK, Vector3(0, 0.052, 0.0065), Vector3.ZERO])


static func _door(k: Kit) -> void:
	for sx: float in [-1.0, 1.0]:
		k.p(_box(0.018, 0.25, 0.028), CREAM, Vector3(sx * 0.074, 0.125, 0))
	k.p(_box(0.186, 0.02, 0.034), CREAM, Vector3(0, 0.258, 0))
	k.p(_box(0.166, 0.012, 0.05), Color(0.5, 0.48, 0.45), Vector3(0, 0.006, 0.008))
	k.p(_box(0.128, 0.236, 0.014), Color(0.12, 0.3, 0.26), Vector3(0, 0.13, 0))
	for sx: float in [-1.0, 1.0]:
		for e: Array in [[0.075, 0.075], [0.195, 0.07]]:
			k.p(_box(0.043, e[1], 0.008, 0.003), Color(0.15, 0.36, 0.31), Vector3(sx * 0.03, e[0], 0.0065))
	k.m(_box(0.044, 0.012, 0.005), BRASS, Vector3(0, 0.137, 0.0085))
	k.m(ProcMesh.sphere(0.0085, 10, 6), BRASS, Vector3(0.05, 0.128, 0.013))
	k.p(_box(0.12, 0.004, 0.05), Color(0.36, 0.27, 0.16), Vector3(0, 0.002, 0.055))


static func _dice(k: Kit) -> void:
	for e: Array in [[Vector3(-0.055, 0.05, 0.0), 14.0, RED], [Vector3(0.058, 0.05, 0.022), -22.0, CREAM]]:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(e[1])), e[0])
		k.paint.append(ProcMesh.part(ProcMesh.rounded_box(Vector3.ONE * 0.098, 0.014, 3), xf, e[2]))
		for turn: Basis in [Basis(), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5), Basis(Vector3.UP, PI), Basis(Vector3.RIGHT, -PI * 0.5)]:
			for i: int in 6:
				var at := Vector3((i % 2 - 0.5) * 0.046, (int(i * 0.5) - 1) * 0.028, 0.0488)
				k.paint.append(ProcMesh.part(ProcMesh.sphere(0.0088, 10, 6), xf * Transform3D(turn * Basis.from_scale(Vector3(1, 1, 0.16)), turn * at), DARK if e[2] == CREAM else CREAM))


static func _page(k: Kit) -> void:
	k.p(_box(0.2, 0.28, 0.01, 0.004), WOOD, Vector3(0, 0.14, -0.008), Vector3(-8, 0, 0))
	k.p(_box(0.176, 0.24, 0.003), Color(0.9, 0.88, 0.82), Vector3(0, 0.128, 0.0), Vector3(-8, 0, 0))
	k.m(_box(0.07, 0.026, 0.012), STEEL, Vector3(0, 0.262, -0.018), Vector3(-8, 0, 0))
	var on := func(x: float, y: float) -> Vector3: return Vector3(x, y, 0.002 + (0.128 - y) * 0.1405)
	# A machine in pieces, arrows, and one screw left over.
	for e: Array in [[-0.045, 0.2, 0.05, 0.03], [0.04, 0.206, 0.03, 0.04], [-0.05, 0.145, 0.03, 0.034], [0.02, 0.14, 0.07, 0.022]]:
		k.p(_box(e[2], e[3], 0.003), Color(0.42, 0.5, 0.55), on.call(e[0], e[1]), Vector3(-8, 0, 0))
	for e: Array in [[-0.005, 0.203], [-0.02, 0.143]]:
		k.p(_box(0.024, 0.004, 0.003), RED, on.call(e[0], e[1]), Vector3(-8, 0, 0))
	for y: float in [0.105, 0.092, 0.079]:
		k.p(_box(0.14, 0.004, 0.003), Color(0.4, 0.4, 0.4), on.call(0.0, y), Vector3(-8, 0, 0))
	k.words.append(["PAGE 9 OF 9", 0.15, 0.042, DARK, (on.call(0.0, 0.043) as Vector3) + Vector3(0, 0, 0.003), Vector3(-8, 0, 0)])


static func _toy(k: Kit) -> void:
	k.anim_at = Vector3.ZERO
	var tin := Color(0.2, 0.43, 0.48)
	k.a(_box(0.12, 0.11, 0.08, 0.012), tin, Vector3(0, 0.125, 0))
	k.a(_box(0.085, 0.07, 0.07, 0.012), CREAM, Vector3(0, 0.225, 0))
	k.a(_box(0.078, 0.05, 0.004), CREAM, Vector3(0, 0.128, 0.041))
	for i: int in 3:
		k.a(ProcMesh.cyl(0.007, 0.007, 0.006, 10), [RED, YELLOW, GREEN][i], Vector3((i - 1) * 0.022, 0.134, 0.044), Vector3(90, 0, 0))
	for sx: float in [-1.0, 1.0]:
		k.a(_box(0.04, 0.06, 0.05, 0.008), DARK, Vector3(sx * 0.032, 0.045, 0))
		k.a(_box(0.048, 0.022, 0.075, 0.008), RED, Vector3(sx * 0.032, 0.012, 0.01))
		k.a(_box(0.024, 0.085, 0.032, 0.01), tin.darkened(0.2), Vector3(sx * 0.077, 0.125, 0.008), Vector3(-14, 0, 0))
		k.a(ProcMesh.cyl(0.013, 0.013, 0.008, 14), DARK, Vector3(sx * 0.02, 0.234, 0.036), Vector3(90, 0, 0))
		k.a(ProcMesh.cyl(0.006, 0.006, 0.01, 10), YELLOW, Vector3(sx * 0.02, 0.234, 0.037), Vector3(90, 0, 0))
	k.a(_box(0.036, 0.007, 0.004), DARK, Vector3(0, 0.207, 0.036))
	k.a(ProcMesh.cyl(0.003, 0.004, 0.03, 8), DARK, Vector3(0, 0.274, 0))
	k.a(ProcMesh.sphere(0.009, 10, 6), RED, Vector3(0, 0.293, 0))
	# The key in its side.
	k.a(ProcMesh.cyl(0.005, 0.005, 0.03, 8), BRASS, Vector3(0.1, 0.15, -0.012), Vector3(0, 0, 90))
	for sy: float in [-1.0, 1.0]:
		k.a(ProcMesh.torus(0.008, 0.017, 14, 6), BRASS, Vector3(0.118, 0.15 + sy * 0.016, -0.012), Vector3(90, 0, 0))


static func _bell(k: Kit) -> void:
	k.p(lathe([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 0.016), Vector2(0.092, 0.024), Vector2(0.0, 0.024)], 28), DARK)
	k.m(lathe([Vector2(0.088, 0.03), Vector2(0.09, 0.036), Vector2(0.085, 0.06), Vector2(0.068, 0.085), Vector2(0.04, 0.101), Vector2(0.012, 0.106), Vector2(0.0, 0.106)], 28), Color(0.78, 0.6, 0.3))
	k.anim_at = Vector3(0, 0.1, 0)
	k.a(ProcMesh.cyl(0.006, 0.006, 0.03, 10), STEEL, Vector3(0, 0.014, 0))
	k.a(ProcMesh.sphere(0.015, 12, 6), STEEL, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	k.p(_box(0.2, 0.075, 0.006, 0.002), CREAM, Vector3(0, 0.036, 0.112), Vector3(-16, 0, 0))
	k.words.append(["RING FOR SERVICE", 0.18, 0.05, RED, Vector3(0, 0.037, 0.1165), Vector3(-16, 0, 0)])


static func _bulb(k: Kit) -> void:
	k.m(lathe([Vector2(0.0, 0.0), Vector2(0.012, 0.0), Vector2(0.018, 0.012), Vector2(0.03, 0.016), Vector2(0.033, 0.023), Vector2(0.03, 0.03), Vector2(0.033, 0.037), Vector2(0.03, 0.044), Vector2(0.033, 0.051),
		Vector2(0.03, 0.058), Vector2(0.033, 0.066), Vector2(0.03, 0.074)], 20), BRASS)
	k.anim_at = Vector3(0, 0.07, 0)
	k.a(lathe([Vector2(0.029, 0.0), Vector2(0.036, 0.03), Vector2(0.056, 0.065), Vector2(0.073, 0.1), Vector2(0.076, 0.125), Vector2(0.068, 0.155), Vector2(0.046, 0.18), Vector2(0.02, 0.19), Vector2(0.0, 0.192)], 24), Color(0.9, 0.88, 0.8))


static func _plant(k: Kit) -> void:
	k.p(lathe([Vector2(0.0, 0.0), Vector2(0.052, 0.0), Vector2(0.068, 0.085), Vector2(0.078, 0.087), Vector2(0.079, 0.11), Vector2(0.07, 0.111), Vector2(0.066, 0.1), Vector2(0.0, 0.1)], 24), Color(0.6, 0.3, 0.19))
	for i: int in 9:
		var a: float = TAU * i / 9.0 + (0.3 if i % 2 == 0 else 0.0)
		var d := Vector3(cos(a), 0, sin(a))
		var tall: float = 0.17 if i % 2 == 0 else 0.13
		var r: float = 0.055 if i % 2 == 0 else 0.1
		var b := Vector3(0, 0.1, 0)
		var side: Vector3 = d.cross(Vector3.UP)
		k.p(tube([b + d * 0.01, b + d * r * 0.3 + Vector3.UP * tall * 0.5, b + d * r * 0.7 + Vector3.UP * tall * 0.9, b + d * r * 1.05 + Vector3.UP * tall * 0.95, b + d * r * 1.25 + Vector3.UP * tall * 0.85],
			[Vector2(0.006, 0.004), Vector2(0.02, 0.004), Vector2(0.024, 0.004), Vector2(0.015, 0.003), Vector2(0.002, 0.001)], 8, side), Color(0.12, 0.45, 0.2) if i % 2 == 0 else Color(0.16, 0.52, 0.24))
	k.p(tube([Vector3(0.05, 0.106, 0.05), Vector3(0.056, 0.1, 0.066), Vector3(0.056, 0.085, 0.07)], [0.0018, 0.0018, 0.0018], 6), CREAM)
	k.p(_box(0.042, 0.03, 0.003), CREAM, Vector3(0.056, 0.07, 0.074), Vector3(0, 30, 8))


static func _gnome_hat(k: Kit) -> void:
	k.p(tube([Vector3(0, -0.03, 0), Vector3(0, 0.03, 0), Vector3(0.0, 0.1, 0), Vector3(0.01, 0.18, 0), Vector3(0.035, 0.245, 0), Vector3(0.062, 0.275, 0), Vector3(0.07, 0.28, 0)],
		[0.115, 0.108, 0.08, 0.048, 0.024, 0.01, 0.003], 20), Color(0.6, 0.12, 0.09))
	k.p(ProcMesh.torus(0.098, 0.128, 24, 8), Color(0.5, 0.09, 0.07), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1, 1.3, 1))


static func _teddy_arm(k: Kit) -> void:
	var fur := Color(0.5, 0.32, 0.17)
	k.anim_at = Vector3(0, -0.02, 0)
	k.a(tube([Vector3(0, 0, 0), Vector3(0.0, 0.07, 0), Vector3(0.018, 0.15, 0), Vector3(0.045, 0.215, 0), Vector3(0.062, 0.25, 0), Vector3(0.072, 0.272, 0), Vector3(0.075, 0.278, 0)],
		[0.045, 0.05, 0.052, 0.058, 0.052, 0.028, 0.006], 16, Vector3.BACK), fur)
	k.a(ProcMesh.sphere(0.034, 14, 7), Color(0.75, 0.58, 0.38), Vector3(0.052, 0.225, 0.043), Vector3(0, 0, -25), Vector3(0.85, 1.1, 0.5))
	k.a(_box(0.006, 0.06, 0.006), fur.darkened(0.5), Vector3(-0.045, 0.1, 0.02), Vector3(0, 0, -8))


## An odd bale's straps for its big round corners.
static func round_straps(corner: float) -> ArrayMesh:
	var parts: Array = []
	for band: int in 3:
		var axis := Basis(Vector3.UP, PI * 0.5) if band == 2 else Basis.IDENTITY
		var out: float = 0.521 if band == 2 else 0.511
		var path: Array = []
		for i: int in 29:  # one more than a lap, for a smooth join
			@warning_ignore("integer_division")
			var q: int = (i / 7) % 4
			var a: float = PI * 0.5 * (q + (i % 7) / 6.0)
			var c := Vector2([1, -1, -1, 1][q], [1, 1, -1, -1][q]) * (0.5 - corner)
			var at: Vector2 = c + Vector2(cos(a), sin(a)) * (corner + out - 0.5)
			path.append(Vector3([-0.25, 0.25, 0.0][band], at.x, at.y))
		parts.append(ProcMesh.part(tube(path, path.map(func(_v: Vector3) -> Vector2: return Vector2(0.024, 0.008)), 6), Transform3D(axis, Vector3.ZERO), Color("919282")))
	return ProcMesh.merge(parts)
