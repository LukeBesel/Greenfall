class_name TownEveningProps
extends RefCounted
## The models of the town evenings (story/town_evenings.gd, data/town_evenings.json): the bunting with
## its paper lanterns and the framed group photo that stay, the crate table with its party food, each
## town's own prop, what the robots wear, and the washing line. Small parts of one set are merged into
## one vertex-coloured mesh, so a whole party is a handful of draws beside its robots.

const HALF_W: float = 3.3   # the bunting's posts stand this far to each side
const POST_H: float = 2.7
const BACK_Z: float = -1.7
const TABLE_Z: float = 1.0
const TABLE_H: float = 0.62
const LINE_W: float = 1.5
const WOOD := Color(0.55, 0.43, 0.31)
const DARK := Color(0.2, 0.17, 0.15)
const CREAM := Color(0.93, 0.87, 0.74)
const RED := Color(0.72, 0.24, 0.18)
const STEEL := Color(0.52, 0.54, 0.55)


static func _p(out: Array, m: Mesh, at: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	out.append(ProcMesh.part(m, ProcMesh.xf(at, rot, scl), c.srgb_to_linear()))  # vertex colours are linear


static func _rod(out: Array, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var up: Vector3 = (b - a).normalized()
	var x: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	out.append(ProcMesh.part(ProcMesh.cyl(r, r, a.distance_to(b), 6), Transform3D(Basis(x, up, x.cross(up)), (a + b) * 0.5), c.srgb_to_linear()))


static func _merged(parts: Array, rough: float = 0.8) -> MeshInstance3D:
	return EggProps.mesh(ProcMesh.merge(parts), EggProps.vc(rough))


## A flat piece of cloth from its outline (x, y), seen from both sides.
static func cloth(outline: PackedVector2Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for side: float in [1.0, -1.0]:
		for t: int in range(0, tri.size() - 2, 3):
			var a: Vector2 = outline[tri[t]]
			var b: Vector2 = outline[tri[t + 1]]
			var c: Vector2 = outline[tri[t + 2]]
			if ((b - a).cross(c - a) > 0.0) == (side > 0.0):  # Godot's front faces wind clockwise
				var s: Vector2 = b
				b = c
				c = s
			for q: Vector2 in [a, b, c]:
				v.append(Vector3(q.x, q.y, 0.006 * side))
				n.append(Vector3(0, 0, side))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _sag(a: Vector3, b: Vector3, k: float, drop: float) -> Vector3:
	return a.lerp(b, k) - Vector3(0, drop * 4.0 * k * (1.0 - k), 0)


static func _cord(out: Array, a: Vector3, b: Vector3, drop: float) -> void:
	for s: int in 10:
		_rod(out, _sag(a, b, s / 10.0, drop), _sag(a, b, (s + 1) / 10.0, drop), 0.009, DARK)


# --- What stays --------------------------------------------------------------------------------

## The bunting on its two posts, the paper lanterns, and the photo frame with its caption. The
## picture itself is a child named "Photo": hidden until it has been taken.
static func trace(caption: String, colors: Array, robots: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace"
	var parts: Array = []
	var a := Vector3(-HALF_W, POST_H, BACK_Z)
	var b := Vector3(HALF_W, POST_H, BACK_Z)
	for q: Vector3 in [a, b]:
		_p(parts, ProcMesh.cyl(0.045, 0.06, POST_H + 0.1, 8), Vector3(q.x, POST_H * 0.5, q.z), WOOD)
		_p(parts, ProcMesh.cyl(0.2, 0.26, 0.16, 10), Vector3(q.x, 0.07, q.z), STEEL.darkened(0.25))
		_p(parts, ProcMesh.sphere(0.075, 8, 5), Vector3(q.x, POST_H + 0.07, q.z), RED)
	_cord(parts, a, b, 0.42)
	var flag := cloth(PackedVector2Array([Vector2(-0.15, 0), Vector2(0.15, 0), Vector2(0, -0.32)]))
	var lamps: Array = []
	for k: int in 17:
		var at: Vector3 = _sag(a, b, (k + 0.75) / 17.5, 0.42)
		if k % 4 == 2:  # a paper lantern in place of a flag
			_p(lamps, ProcMesh.sphere(0.15, 12, 8), at - Vector3(0, 0.24, 0), Color.WHITE, Vector3.ZERO, Vector3(1, 1.1, 1))
			for y: float in [-0.08, -0.4]:
				_p(parts, ProcMesh.cyl(0.055, 0.055, 0.025, 8), at + Vector3(0, y, 0), DARK)
		else:
			_p(parts, flag, at, Color(str(colors[k % colors.size()])), Vector3(0, 12.0 * sin(k * 2.1), 7.0 * sin(k * 1.7)))
	var pic := frame(parts, Vector3(HALF_W + 0.05, 1.3, BACK_Z + 0.35), caption, colors, robots)  # at the right end
	var solid := _merged(parts)
	solid.name = "Bunting"
	n.add_child(solid)
	var lit := EggProps.mesh(ProcMesh.merge(lamps), Mats.lamp(Color(1.0, 0.72, 0.38), 1.1))
	lit.name = "Lanterns"
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(lit)
	n.add_child(pic)
	EggProps.collider(n, Vector3(0.2, 2.6, 0.2), Vector3(-HALF_W, 1.3, BACK_Z))
	EggProps.collider(n, Vector3(1.1, 2.6, 0.5), Vector3(HALF_W, 1.3, BACK_Z + 0.2))
	return n


## The photo's frame on a post of its own, its middle at `f`: the wood goes into `parts`, the picture with its
## caption comes back, for the trace to hold as its child "Photo".
static func frame(parts: Array, f: Vector3, caption: String, colors: Array, robots: int) -> Node3D:
	_p(parts, ProcMesh.box(Vector3(0.07, 1.0, 0.07)), Vector3(f.x, 0.5, f.z - 0.04), WOOD.darkened(0.15))
	_p(parts, ProcMesh.box(Vector3(1.06, 0.78, 0.05)), f, WOOD)
	_p(parts, ProcMesh.box(Vector3(0.94, 0.66, 0.02)), f + Vector3(0, 0, 0.025), CREAM)
	var pic := _photo(robots, colors)
	pic.name = "Photo"
	pic.position = f + Vector3(0, 0.05, 0.04)
	var l := EggProps.label(caption, 30, Color(0.22, 0.17, 0.12), Vector3(0, -0.3, 0.012))
	l.pixel_size = 0.0019
	l.width = 480
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.line_spacing = -6.0
	l.visibility_range_end = 14.0
	pic.add_child(l)
	return pic


## The group photo, in relief: dusk behind, a line of little robots, and Lumi in front of them.
static func _photo(robots: int, colors: Array) -> Node3D:
	var n := Node3D.new()
	var p: Array = []
	_p(p, ProcMesh.box(Vector3(0.84, 0.44, 0.006)), Vector3(0, 0.03, 0), Color(0.92, 0.66, 0.42))
	_p(p, ProcMesh.box(Vector3(0.84, 0.15, 0.008)), Vector3(0, -0.115, 0), Color(0.36, 0.47, 0.27))
	for k: int in 9:
		_p(p, cloth(PackedVector2Array([Vector2(-0.03, 0), Vector2(0.03, 0), Vector2(0, -0.05)])),
			Vector3(-0.36 + k * 0.09, 0.225 - 0.03 * sin(PI * k / 8.0), 0.008), Color(str(colors[k % colors.size()])))
	for k: int in robots:
		var x: float = (k - (robots - 1) * 0.5) * 0.76 / robots
		var h: float = 0.1 + 0.025 * float((k * 7) % 3)
		_p(p, ProcMesh.box(Vector3(0.085, h, 0.012)), Vector3(x, -0.08 + h * 0.5, 0.008), Color(str(colors[(k * 2) % colors.size()])).darkened(0.1))
		_p(p, ProcMesh.box(Vector3(0.062, 0.05, 0.014)), Vector3(x, -0.052 + h, 0.008), DARK)
		for s: float in [-0.015, 0.015]:
			_p(p, ProcMesh.box(Vector3(0.012, 0.012, 0.004)), Vector3(x + s, -0.05 + h, 0.017), Color(1.0, 0.8, 0.4))
	# Lumi, blurred: he moved.
	_p(p, ProcMesh.box(Vector3(0.1, 0.09, 0.012)), Vector3(0.05, -0.115, 0.02), Color(0.86, 0.88, 0.86))
	_p(p, ProcMesh.box(Vector3(0.07, 0.04, 0.014)), Vector3(0.05, -0.105, 0.021), Color(0.12, 0.16, 0.18))
	for s: float in [-0.017, 0.017]:
		_p(p, ProcMesh.box(Vector3(0.013, 0.018, 0.004)), Vector3(0.05 + s, -0.105, 0.03), Color(0.5, 0.95, 0.9))
	n.add_child(_merged(p, 0.6))
	return n


# --- The party ---------------------------------------------------------------------------------

## The table, the food, the gnome, the town's own prop and the camera on its stand. Only up while the
## party waits. "Flash" is where the camera flashes from.
static func party(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Party"
	var p: Array = []
	var lit: Array = []
	var side: bool = str(d.get("layout", "arc")) != "arc"
	var t := Vector3(-2.3, 0, TABLE_Z + 0.55) if side else Vector3(0, 0, TABLE_Z)
	var top: Vector3 = table(p, t)
	_food(str(d.get("table", "")), top, p, lit)
	if str(d.get("table", "")) not in ["bolts", "glasses"]:
		_bolts(top + Vector3(0.52, 0, 0.12), 0.8, p)
	_extra(str(d.get("extra", "")), t, n, p, lit)
	camera(n, p, Vector3(2.35, 1.0, 2.5))
	_p(p, ProcMesh.box(Vector3(0.42, 0.3, 0.42)), t + Vector3(1.12, 0.15, 0.1), WOOD)  # the gnome's crate
	n.add_child(_merged(p, 0.7))
	if not lit.is_empty():
		n.add_child(EggProps.mesh(ProcMesh.merge(lit), Mats.lamp(Color(1.0, 0.76, 0.4), 1.6)))
	var g := EggProps.gnome(int(d.get("gnome", 0)))
	g.name = "Gnome"
	g.position = t + Vector3(1.12, 0.3, 0.1)
	g.rotation.y = -0.25
	n.add_child(g)
	EggProps.collider(n, Vector3(2.0, 0.9, 0.8), t + Vector3(0.2, 0.45, 0.03))
	return n


## The party table at `t`, two crates and a board with a cloth on it. Gives the middle of its top.
static func table(p: Array, t: Vector3) -> Vector3:
	for x: float in [-0.48, 0.48]:
		_p(p, ProcMesh.box(Vector3(0.5, TABLE_H - 0.06, 0.5)), t + Vector3(x, (TABLE_H - 0.06) * 0.5, 0), WOOD.darkened(0.1))
		for y: float in [0.1, 0.28, 0.46]:
			_p(p, ProcMesh.box(Vector3(0.53, 0.12, 0.53)), t + Vector3(x, y, 0), WOOD.lightened(0.05 * y))
	_p(p, ProcMesh.box(Vector3(1.6, 0.05, 0.72)), t + Vector3(0, TABLE_H - 0.03, 0), WOOD)
	_p(p, ProcMesh.box(Vector3(1.1, 0.012, 0.75)), t + Vector3(0, TABLE_H, 0), CREAM)
	for z: float in [-0.376, 0.376]:
		_p(p, ProcMesh.box(Vector3(1.1, 0.17, 0.012)), t + Vector3(0, TABLE_H - 0.08, z), CREAM)
		_p(p, ProcMesh.box(Vector3(1.1, 0.03, 0.014)), t + Vector3(0, TABLE_H - 0.15, z), RED)
	return t + Vector3(0, TABLE_H + 0.006, 0)


## The camera on its three legs, looking at the middle; it stands in `p`, and "Flash" goes under `n`.
static func camera(n: Node3D, p: Array, c: Vector3) -> void:
	for k: int in 3:
		_rod(p, c, Vector3(c.x + 0.34 * cos(TAU * k / 3.0 + 0.5), 0, c.z + 0.34 * sin(TAU * k / 3.0 + 0.5)), 0.018, DARK)
	var turn := Vector3(0, rad_to_deg(atan2(-c.x, -c.z - 0.3)), 0)
	var cam := Basis.from_euler(turn * PI / 180.0)
	_p(p, ProcMesh.box(Vector3(0.26, 0.19, 0.15)), c + Vector3(0, 0.1, 0), Color(0.34, 0.24, 0.17), turn)
	_p(p, ProcMesh.cyl(0.06, 0.07, 0.12, 12), c + Vector3(0, 0.1, 0) + cam * Vector3(0, 0, 0.11), STEEL, turn + Vector3(90, 0, 0))
	_p(p, ProcMesh.cyl(0.085, 0.03, 0.05, 12), c + cam * Vector3(0.1, 0.27, 0.03), STEEL.lightened(0.3), turn + Vector3(90, 0, 0))
	var flash := Node3D.new()
	flash.name = "Flash"
	flash.position = c + cam * Vector3(0.1, 0.3, 0.2)
	n.add_child(flash)


static func _candle(at: Vector3, h: float, p: Array, lit: Array) -> void:
	_p(p, ProcMesh.cyl(0.014, 0.014, h, 6), at + Vector3(0, h * 0.5, 0), RED)
	_p(lit, ProcMesh.sphere(0.022, 8, 5), at + Vector3(0, h + 0.025, 0), Color.WHITE, Vector3.ZERO, Vector3(0.8, 1.6, 0.8))


static func _bolts(at: Vector3, s: float, p: Array) -> void:
	_p(p, ProcMesh.cyl(0.17 * s, 0.1 * s, 0.09 * s, 14), at + Vector3(0, 0.045 * s, 0), Color(0.29, 0.47, 0.56))
	for k: int in 9:
		var q := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.035 * s * sqrt(float(k))
		_p(p, ProcMesh.cyl(0.032 * s, 0.032 * s, 0.026 * s, 6), at + q + Vector3(0, (0.115 - 0.004 * k) * s, 0), STEEL.lightened(0.15 * (k % 3)), Vector3(k * 37, 0, k * 53))
		_p(p, ProcMesh.cyl(0.013 * s, 0.013 * s, 0.08 * s, 6), at + q + Vector3(0, (0.12 - 0.004 * k) * s, 0), STEEL, Vector3(k * 37, 0, k * 53))


static func _food(kind: String, at: Vector3, p: Array, lit: Array) -> void:
	match kind:
		"battery_cake":  # two tiers, and batteries for candles
			_p(p, ProcMesh.cyl(0.27, 0.27, 0.16, 20), at + Vector3(0, 0.08, 0), Color(0.47, 0.29, 0.18))
			_p(p, ProcMesh.cyl(0.28, 0.28, 0.05, 20), at + Vector3(0, 0.17, 0), CREAM)
			_p(p, ProcMesh.cyl(0.17, 0.17, 0.12, 18), at + Vector3(0, 0.25, 0), Color(0.47, 0.29, 0.18))
			_p(p, ProcMesh.cyl(0.18, 0.18, 0.04, 18), at + Vector3(0, 0.32, 0), CREAM)
			for k: int in 5:
				var q := at + Vector3(cos(TAU * k / 5.0) * 0.1, 0.34, sin(TAU * k / 5.0) * 0.1)
				_p(p, ProcMesh.cyl(0.026, 0.026, 0.08, 8), q + Vector3(0, 0.04, 0), Color(0.16, 0.16, 0.17))
				_p(p, ProcMesh.cyl(0.027, 0.027, 0.04, 8), q + Vector3(0, 0.1, 0), Color(0.78, 0.5, 0.24))
				_p(p, ProcMesh.cyl(0.01, 0.01, 0.018, 6), q + Vector3(0, 0.128, 0), STEEL.lightened(0.3))
		"turnip":  # on a cushion, with its rosette
			_p(p, ProcMesh.rounded_box(Vector3(0.5, 0.1, 0.42), 0.045, 3), at + Vector3(0, 0.05, 0), RED)
			_p(p, ProcMesh.sphere(0.2, 18, 12), at + Vector3(0, 0.27, 0), Color(0.93, 0.89, 0.82), Vector3.ZERO, Vector3(1, 0.9, 1))
			_p(p, ProcMesh.sphere(0.192, 18, 12), at + Vector3(0, 0.305, 0), Color(0.6, 0.29, 0.48), Vector3.ZERO, Vector3(1, 0.8, 1))
			for k: int in 5:
				var a: float = TAU * k / 5.0
				_p(p, ProcMesh.sphere(0.05, 8, 6), at + Vector3(cos(a) * 0.06, 0.58, sin(a) * 0.06), Color(0.36, 0.55, 0.25), Vector3(-sin(a) * -22, 0, -cos(a) * 22), Vector3(0.8, 3.0, 0.35))
			_p(p, ProcMesh.cyl(0.075, 0.075, 0.015, 14), at + Vector3(0.09, 0.2, 0.2), Color(0.85, 0.66, 0.26), Vector3(80, 18, 0))
			_p(p, ProcMesh.cyl(0.045, 0.045, 0.02, 12), at + Vector3(0.092, 0.2, 0.207), CREAM, Vector3(80, 18, 0))
			for x: float in [0.06, 0.12]:
				_p(p, ProcMesh.box(Vector3(0.035, 0.12, 0.008)), at + Vector3(x, 0.11, 0.225), Color(0.85, 0.66, 0.26))
		"cupcake":
			_p(p, ProcMesh.cyl(0.24, 0.2, 0.02, 18), at + Vector3(0, 0.012, 0), STEEL.lightened(0.25))
		"bale_cake":  # a pressed bale, straps and all, one candle
			_p(p, ProcMesh.rounded_box(Vector3(0.46, 0.36, 0.42), 0.03, 2), at + Vector3(0, 0.18, 0), Color(0.5, 0.48, 0.44))
			for k: int in 26:
				var c: Color = [Color(0.6, 0.34, 0.24), Color(0.4, 0.52, 0.56), Color(0.72, 0.66, 0.5), Color(0.44, 0.44, 0.45)][k % 4]
				var h: float = fmod(k * 0.618, 1.0)
				var u: float = fmod(k * 0.377, 1.0)
				_p(p, ProcMesh.box(Vector3(0.13, 0.05, 0.02)), at + Vector3(lerpf(-0.16, 0.16, u), lerpf(0.05, 0.32, h), 0.21 if k % 2 == 0 else -0.21), c, Vector3(0, 0, k * 31))
			for x: float in [-0.12, 0.12]:
				_p(p, ProcMesh.box(Vector3(0.03, 0.375, 0.45)), at + Vector3(x, 0.182, 0), DARK)
			_candle(at + Vector3(0, 0.365, 0), 0.16, p, lit)
		"tower_cake":  # nine floors, no permit
			var o := Vector3.ZERO
			for k: int in 9:
				o += Vector3(0.012 * sin(k * 1.3) + 0.005 * k, 0, 0.006 * cos(k * 2.0))
				var w: float = 0.36 - 0.024 * k
				_p(p, ProcMesh.box(Vector3(w, 0.09, w)), at + o + Vector3(0, 0.05 + 0.115 * k, 0), Color(0.75, 0.55, 0.36) if k % 2 == 0 else Color(0.83, 0.65, 0.47), Vector3(0, k * 5.0, 0))
				_p(p, ProcMesh.box(Vector3(w + 0.03, 0.028, w + 0.03)), at + o + Vector3(0, 0.107 + 0.115 * k, 0), CREAM, Vector3(0, k * 5.0, 0))
			_candle(at + o + Vector3(0, 1.04, 0), 0.1, p, lit)
		"glasses":  # five glasses of the same water, numbered with straws
			for k: int in 5:
				var q := at + Vector3(-0.44 + 0.22 * k, 0, 0.05)
				_p(p, ProcMesh.cyl(0.062, 0.046, 0.15, 12), q + Vector3(0, 0.08, 0), Color(0.5, 0.74, 0.82))
				_p(p, ProcMesh.cyl(0.066, 0.064, 0.05, 12), q + Vector3(0, 0.175, 0), Color(0.86, 0.93, 0.94))
				_rod(p, q + Vector3(0, 0.1, 0), q + Vector3(0.05, 0.3, 0.0), 0.007, [RED, CREAM, Color(0.89, 0.69, 0.29), CREAM, RED][k])
			_p(p, ProcMesh.cyl(0.05, 0.05, 0.014, 14), at + Vector3(0, 0.07, 0.17), Color(0.85, 0.66, 0.26), Vector3(75, 0, 0))
		"buoy_cake":  # a ring cake iced as a lifebuoy
			_ring(p, at + Vector3(0, 0.1, 0), 0.24, 0.1, Basis.IDENTITY)
		_:
			_bolts(at, 1.7, p)


## A lifebuoy: white with four red bands. r: the middle of the ring, w: its thickness' half.
static func _ring(p: Array, at: Vector3, r: float, w: float, b: Basis) -> void:
	for k: int in 16:
		var a: float = TAU * (k + 0.5) / 16.0
		var seg := Transform3D(b * Basis(Vector3.UP, -a), at + b * (Vector3(cos(a), 0, sin(a)) * r))
		p.append(ProcMesh.part(ProcMesh.cyl(w, w, TAU * (r + w * 0.6) / 16.0, 10), seg * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), (RED if k % 4 == 0 else CREAM.lightened(0.3)).srgb_to_linear()))


static func _extra(kind: String, t: Vector3, n: Node3D, p: Array, _lit: Array) -> void:
	match kind:
		"banner":  # the welcome sign, hung by somebody who could not see it: upside down
			var y: float = 1.68
			_p(p, ProcMesh.box(Vector3(2.5, 0.36, 0.02)), Vector3(0, y, BACK_Z + 0.02), CREAM)
			for x: float in [-1.2, 1.2]:
				_rod(p, Vector3(x, y + 0.2, BACK_Z + 0.02), Vector3(x, POST_H - 0.37, BACK_Z), 0.008, DARK)
			# TRANSLATORS: a hand-painted banner, hung upside down by robots. Short.
			var l := EggProps.label(TranslationServer.translate("WELCOME HOME"), 72, RED, Vector3(0, y, BACK_Z + 0.034), Vector3(0, 0, 180))
			l.name = "Banner"
			n.add_child(l)
		"hoist":  # a little crane for one cupcake
			var a := Vector3(-0.62, 0, t.z - 0.1)
			var tip := Vector3(0.0, 1.55, t.z)
			_p(p, ProcMesh.box(Vector3(0.3, 0.1, 0.3)), a + Vector3(-0.35, 0.05, 0), STEEL.darkened(0.3))
			_rod(p, a + Vector3(-0.35, 0, 0), a + Vector3(-0.35, 1.5, 0), 0.04, Color(0.85, 0.62, 0.2))
			_rod(p, a + Vector3(-0.35, 1.45, 0), tip, 0.03, Color(0.85, 0.62, 0.2))
			_rod(p, a + Vector3(-0.35, 0.9, 0), a + Vector3(0.1, 1.48, 0.03), 0.02, Color(0.85, 0.62, 0.2))
			_rod(p, tip, tip - Vector3(0, 0.42, 0), 0.007, DARK)
			var c := tip - Vector3(0, 0.62, 0)
			for s: float in [-1.0, 1.0]:
				_rod(p, tip - Vector3(0, 0.42, 0), c + Vector3(0.07 * s, 0.05, 0), 0.005, DARK)
			_p(p, ProcMesh.cyl(0.08, 0.055, 0.09, 12), c, Color(0.75, 0.42, 0.3))
			_p(p, ProcMesh.sphere(0.085, 12, 8), c + Vector3(0, 0.065, 0), CREAM, Vector3.ZERO, Vector3(1, 0.8, 1))
			_p(p, ProcMesh.sphere(0.025, 8, 6), c + Vector3(0, 0.145, 0), RED)
		"radio":
			var r := EggProps.radio()
			r.name = "Radio"
			r.position = Vector3(0, 0, 0.25)
			n.add_child(r)
		"ducks":  # hook a duck: a tub, and nobody minding it
			var q := Vector3(-1.75, 0, t.z + 0.35)
			_p(p, ProcMesh.cyl(0.5, 0.44, 0.34, 20), q + Vector3(0, 0.17, 0), Color(0.33, 0.52, 0.6))
			_p(p, ProcMesh.cyl(0.52, 0.52, 0.05, 20), q + Vector3(0, 0.33, 0), CREAM)
			_p(p, ProcMesh.cyl(0.46, 0.46, 0.012, 20), q + Vector3(0, 0.352, 0), Color(0.5, 0.74, 0.8))
			for k: int in 4:
				var duck := EggProps.duck()
				duck.name = "Duck%d" % k
				for b: Node in duck.find_children("*", "StaticBody3D", true, false):
					b.free()
				n.add_child(duck)
				var h: float = maxf(0.2, BotBadge.top_of(duck))
				duck.scale *= 0.32 / h
				duck.position = q + (Vector3(cos(k * 2.2) * 0.24, 0.34, sin(k * 2.2) * 0.24) if k < 3 else Vector3(1.32, TABLE_H, -0.45))
				duck.rotation.y = k * 1.7
		"bus_stop":
			var s := Vector3(2.8, 0, -1.0)
			_p(p, ProcMesh.cyl(0.18, 0.22, 0.08, 12), s + Vector3(0, 0.04, 0), STEEL.darkened(0.3))
			_rod(p, s, s + Vector3(0, 2.1, 0), 0.032, STEEL)
			_p(p, ProcMesh.cyl(0.27, 0.27, 0.03, 20), s + Vector3(0, 2.05, 0.03), Color(0.29, 0.47, 0.56), Vector3(90, 0, 0))
			_p(p, ProcMesh.cyl(0.22, 0.22, 0.035, 20), s + Vector3(0, 2.05, 0.032), CREAM, Vector3(90, 0, 0))
			_p(p, ProcMesh.rounded_box(Vector3(0.24, 0.15, 0.03), 0.02, 2), s + Vector3(0, 2.07, 0.045), Color(0.29, 0.47, 0.56))
			_p(p, ProcMesh.box(Vector3(0.19, 0.055, 0.034)), s + Vector3(0, 2.09, 0.047), CREAM)
			for x: float in [-0.06, 0.06]:
				_p(p, ProcMesh.cyl(0.024, 0.024, 0.04, 8), s + Vector3(x, 1.99, 0.045), DARK, Vector3(90, 0, 0))
			_p(p, ProcMesh.box(Vector3(0.3, 0.42, 0.03)), s + Vector3(0, 1.35, 0.04), CREAM)
			for k: int in 6:
				_p(p, ProcMesh.box(Vector3(0.22, 0.012, 0.008)), s + Vector3(0, 1.5 - k * 0.055, 0.058), DARK)


## The middle of a robot's helmet top, in its own frame (its antennas stand higher).
static func crown(rv: RobotVisual) -> Vector3:
	var best := Vector3(0, BotBadge.top_of(rv), 0)
	var wide: float = 0.0
	for mi: MeshInstance3D in rv._head.find_children("*", "MeshInstance3D", true, false) if rv._head else []:
		var xf: Transform3D = mi.transform
		var up: Node3D = mi.get_parent() as Node3D
		while up != null and up != rv:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		var box: AABB = xf * mi.get_aabb()
		if mi.mesh and minf(box.size.x, box.size.z) > wide:
			wide = minf(box.size.x, box.size.z)
			best = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	return best


## What a robot wears, standing on its top (y = 0 there). null: nothing.
static func hat(kind: String, k: int, colors: Array, width: float) -> MeshInstance3D:
	var p: Array = []
	var c := Color(str(colors[k % colors.size()]))
	match kind:
		"cone":
			_p(p, ProcMesh.cyl(0.0, 0.1, 0.25, 12), Vector3(0, 0.115, 0), c)
			_p(p, ProcMesh.cyl(0.062, 0.079, 0.04, 12), Vector3(0, 0.075, 0), CREAM)
			_p(p, ProcMesh.sphere(0.035, 8, 5), Vector3(0, 0.245, 0), CREAM)
		"flower":
			_rod(p, Vector3(0, -0.02, 0), Vector3(0.02, 0.13, 0), 0.01, Color(0.36, 0.55, 0.25))
			for i: int in 6:
				var a: float = TAU * i / 6.0
				_p(p, ProcMesh.sphere(0.045, 8, 5), Vector3(0.02 + cos(a) * 0.065, 0.14, sin(a) * 0.065), c.lightened(0.1), Vector3(0, -rad_to_deg(a), 14), Vector3(1.1, 0.35, 0.75))
			_p(p, ProcMesh.sphere(0.035, 8, 5), Vector3(0.02, 0.15, 0), Color(0.87, 0.66, 0.22))
		"helmet":
			_p(p, ProcMesh.sphere(0.15, 14, 8), Vector3(0, 0.0, 0), Color(0.87, 0.66, 0.2), Vector3.ZERO, Vector3(1, 0.85, 1.1))
			_p(p, ProcMesh.cyl(0.18, 0.18, 0.02, 16), Vector3(0, 0.01, 0), Color(0.87, 0.66, 0.2), Vector3.ZERO, Vector3(1, 1, 1.15))
			_p(p, ProcMesh.box(Vector3(0.035, 0.03, 0.3)), Vector3(0, 0.12, 0), Color(0.93, 0.76, 0.35))
		"lifebuoy":  # over the head and down to the shoulders
			_ring(p, Vector3.ZERO, width, 0.075, Basis(Vector3.RIGHT, 0.12))
		_:
			return null
	var m := _merged(p, 0.7)
	m.name = "Hat"
	return m


# --- Half clean --------------------------------------------------------------------------------

## A washing line by the pad: a few small flags and one thing somebody owns. The cloths hang in
## "Wash", which grows down from the line as it goes up.
static func washing_line(kind: String, colors: Array) -> Node3D:
	var n := Node3D.new()
	n.name = "WashingLine"
	var p: Array = []
	var a := Vector3(-LINE_W, 1.62, 0)
	var b := Vector3(LINE_W, 1.62, 0)
	for q: Vector3 in [a, b]:
		_p(p, ProcMesh.cyl(0.035, 0.045, 1.7, 8), Vector3(q.x, 0.85, 0), WOOD)
		_p(p, ProcMesh.box(Vector3(0.05, 0.05, 0.4)), Vector3(q.x, 1.62, 0), WOOD)
	_cord(p, a, b, 0.12)
	n.add_child(_merged(p))
	var w: Array = []
	var flag := cloth(PackedVector2Array([Vector2(-0.13, 0), Vector2(0.13, 0), Vector2(0.13, -0.28), Vector2(0, -0.2), Vector2(-0.13, -0.28)]))
	for k: int in 7:
		if k == 3:
			continue
		_p(w, flag, _sag(a, b, (k + 0.6) / 7.2, 0.12) - Vector3(0, 1.5, 0), Color(str(colors[k % colors.size()])), Vector3(4.0 * sin(k * 2.0), 8.0 * sin(k * 1.3), 0))
	_wash(kind, _sag(a, b, 0.5, 0.12) - Vector3(0, 1.5, 0), w, colors)
	var wash := _merged(w, 0.95)
	wash.name = "Wash"
	wash.position = Vector3(0, 1.5, 0)
	n.add_child(wash)
	EggProps.collider(n, Vector3(LINE_W * 2.0 + 0.2, 1.7, 0.2), Vector3(0, 0.85, 0))
	return n


static func _shape(w: Array, at: Vector3, pts: Array, c: Color, z: float = 0.0) -> void:
	_p(w, cloth(PackedVector2Array(pts)), at + Vector3(0, 0, z), c)


static func _wash(kind: String, at: Vector3, w: Array, colors: Array) -> void:
	var c := Color(str(colors[0]))
	match kind:
		"glove":
			for s: float in [-0.14, 0.14]:
				var o := at + Vector3(s, 0, 0)
				_shape(w, o, [Vector2(-0.06, 0), Vector2(0.06, 0), Vector2(0.075, -0.2), Vector2(-0.075, -0.2)], Color(0.4, 0.55, 0.33))
				for f: int in 4:
					_p(w, ProcMesh.capsule(0.019, 0.13), o + Vector3(-0.055 + f * 0.037, -0.25 - 0.012 * sin(PI * f / 3.0), 0), Color(0.4, 0.55, 0.33))
				_p(w, ProcMesh.capsule(0.021, 0.11), o + Vector3(signf(s) * -0.095, -0.17, 0), Color(0.4, 0.55, 0.33), Vector3(0, 0, signf(s) * -30))
				_p(w, ProcMesh.box(Vector3(0.13, 0.04, 0.02)), o + Vector3(0, -0.02, 0), CREAM)
		"overalls", "trunks":
			var legs: float = -0.62 if kind == "overalls" else -0.34
			var blue: Color = Color(0.27, 0.38, 0.5) if kind == "overalls" else c
			_shape(w, at, [Vector2(-0.17, 0), Vector2(0.17, 0), Vector2(0.21, legs), Vector2(0.035, legs), Vector2(0, -0.2), Vector2(-0.035, legs), Vector2(-0.21, legs)], blue)
			if kind == "overalls":
				_shape(w, at, [Vector2(-0.07, -0.05), Vector2(0.07, -0.05), Vector2(0.07, -0.15), Vector2(-0.07, -0.15)], blue.lightened(0.15), 0.01)
			else:
				for s: float in [-1.0, 1.0]:
					_shape(w, at, [Vector2(0.15 * s, 0), Vector2(0.17 * s, 0), Vector2(0.21 * s, legs), Vector2(0.17 * s, legs)], CREAM, 0.01)
		"scarf":
			for k: int in 8:
				_shape(w, at + Vector3(0.02 * sin(k * 0.9), -0.12 * k, 0), [Vector2(-0.08, 0), Vector2(0.08, 0), Vector2(0.08, -0.125), Vector2(-0.08, -0.125)], c if k % 2 == 0 else CREAM)
		"towel":
			for k: int in 6:
				var x: float = -0.24 + 0.08 * k
				_shape(w, at, [Vector2(x, 0), Vector2(x + 0.081, 0), Vector2(x + 0.081, -0.58), Vector2(x, -0.58)], c if k % 2 == 0 else CREAM)
		"vest":
			_shape(w, at, [Vector2(-0.14, 0), Vector2(-0.08, 0), Vector2(0, -0.12), Vector2(0.08, 0), Vector2(0.14, 0), Vector2(0.18, -0.16), Vector2(0.18, -0.52), Vector2(-0.18, -0.52), Vector2(-0.18, -0.16)], Color(0.95, 0.94, 0.9))
		"timetable":
			_shape(w, at, [Vector2(-0.18, 0), Vector2(0.18, 0), Vector2(0.18, -0.5), Vector2(-0.18, -0.5)], CREAM.lightened(0.2))
			for k: int in 7:
				var y: float = -0.1 - 0.05 * k
				_shape(w, at, [Vector2(-0.14, y), Vector2(0.14 - 0.03 * (k % 3), y), Vector2(0.14 - 0.03 * (k % 3), y - 0.014), Vector2(-0.14, y - 0.014)], DARK, 0.004)
		_:  # one sock
			_shape(w, at, [Vector2(-0.06, 0), Vector2(0.06, 0), Vector2(0.06, -0.24), Vector2(0.17, -0.27), Vector2(0.19, -0.33), Vector2(0.16, -0.36), Vector2(-0.04, -0.36), Vector2(-0.06, -0.3)], c)
			_shape(w, at, [Vector2(-0.062, 0), Vector2(0.062, 0), Vector2(0.062, -0.05), Vector2(-0.062, -0.05)], CREAM, 0.004)
			_shape(w, at, [Vector2(-0.061, -0.12), Vector2(0.061, -0.12), Vector2(0.061, -0.17), Vector2(-0.061, -0.17)], CREAM, 0.004)
