extends RefCounted
## Eight more things people left at Ochre's bases, one to a base (data/planets/ochre/treasures.json "kind"),
## made of the plain shapes and surfaces in story/things/ochre.gd: in decimetres under a node scaled to a
## tenth, the origin on the ground, the front facing +z.
## A model is built once, welded into one mesh to a surface and kept for the next time it is shown.

const O := preload("res://story/things/ochre.gd")
const TP := preload("res://story/treasure_props.gd")
const U: float = 0.1
const DRAWN: StringName = &"drawn"  # a part with a picture on it: it keeps a mesh of its own
const HEIGHTS: Dictionary = {
	"true_weight": 0.245, "seat_cushion": 0.265, "patched_can": 0.25, "bench_shell": 0.265,
	"two_sun_dial": 0.225, "lizard_dish": 0.1, "pour_marbles": 0.14, "glass_boat": 0.34,
}
## Figures and letters that O.GLYPHS does not have, drawn the same way.
const GLYPHS: Dictionary = {
	"0": [[0.3, 0.02, 0.1, 0.16, 0.04, 0.5, 0.1, 0.84, 0.3, 0.98, 0.5, 0.84, 0.56, 0.5, 0.5, 0.16, 0.3, 0.02]],
	"k": [[0.1, 0.02, 0.1, 0.98], [0.5, 0.4, 0.12, 0.7, 0.54, 0.98]],
	"g": [[0.5, 0.42, 0.26, 0.36, 0.08, 0.56, 0.12, 0.8, 0.32, 0.88, 0.5, 0.74], [0.5, 0.38, 0.5, 1.1, 0.32, 1.26, 0.1, 1.16]],
}
const SEAT: float = 1.5  # half the cushion's side

static var _made: Dictionary = {}
static var _gloss_mats: Dictionary = {}


## Builds `kind` into `b`. False if it is not one of these eight.
static func build(kind: String, b: Node3D) -> bool:
	if not HEIGHTS.has(kind):
		return false
	if not _made.has(kind):
		var whole := Node3D.new()
		_shape(kind, whole)
		_made[kind] = _weld(whole)
		whole.free()
	var s := Node3D.new()
	s.name = "Model"
	s.scale = Vector3.ONE * U
	for part: Array in _made[kind]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		mi.transform = part[2]
		s.add_child(mi)
	b.add_child(s)
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float(HEIGHTS.get(kind, 0.0))


static func _shape(kind: String, b: Node3D) -> void:
	match kind:
		"true_weight": _true_weight(b)
		"seat_cushion": _seat_cushion(b)
		"patched_can": _patched_can(b)
		"bench_shell": _bench_shell(b)
		"two_sun_dial": _two_sun_dial(b)
		"lizard_dish": _lizard_dish(b)
		"pour_marbles": _pour_marbles(b)
		"glass_boat": _glass_boat(b)


## One mesh for each surface: [[mesh, material, transform], ..].
static func _weld(n: Node3D) -> Array:
	var out: Array = []
	var by: Dictionary = {}
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = mi.transform
		var p: Node3D = mi.get_parent()
		while p != n:
			t = p.transform * t
			p = p.get_parent()
		if mi.has_meta(DRAWN):  # welding drops where a picture lies on its mesh
			out.append([mi.mesh, mi.material_override, t])
			continue
		if not by.has(mi.material_override):
			by[mi.material_override] = []
		(by[mi.material_override] as Array).append(ProcMesh.part(mi.mesh, t).merged({"keep_colors": true}))
	for m: Material in by:
		out.append([ProcMesh.merge(by[m]), m, Transform3D.IDENTITY])
	return out


# --- Tools -----------------------------------------------------------------------------------

static func _drawn(mi: MeshInstance3D) -> void:
	mi.set_meta(DRAWN, true)


## Enamel, pearl and marbles: the mesh's own colours under a hard shine.
static func _gloss(rough: float) -> StandardMaterial3D:
	if not _gloss_mats.has(rough):
		var m := O._flat(Color.WHITE, rough).duplicate() as StandardMaterial3D
		m.clearcoat_enabled = true
		_gloss_mats[rough] = m
	return _gloss_mats[rough]


static func _write(im: Image, text: String, at: Vector2, h: float, w: float, col: Color) -> void:
	for ch: String in text:
		for s: Array in GLYPHS.get(ch, O.GLYPHS.get(ch, [])):
			O._stroke(im, s, w, col, at, h)
		at.x += h * 0.82


## A label round the front of an upright drum of radius r, `half` radians to each side.
static func _round_label(r: float, half: float, y0: float, y1: float) -> ArrayMesh:
	var rows: Array = []
	for y: float in [y0, y1]:
		var row := PackedVector3Array()
		for j: int in 13:
			var a: float = lerpf(-half, half, j / 12.0)
			row.append(Vector3(sin(a) * r, y, cos(a) * r))
		rows.append(row)
	return O._skin(rows, false)


## A flat piece bent round an upright drum of radius r, its middle at angle `a` and height y.
static func _bent(poly: PackedVector2Array, r: float, a: float, y: float) -> ArrayMesh:
	return O._slab(poly, 0.06, 0.012, 1, Callable(), func(p: Vector3) -> Vector3:
		var t: float = a + p.x / r
		return Vector3(sin(t) * (r + p.z), y + p.y, cos(t) * (r + p.z)))


static func _rect(hx: float, hy: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-hx, -hy), Vector2(0, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(0, hy), Vector2(-hx, hy)])


# --- 0, Old Haul Depot -------------------------------------------------------------------------

## The brass weight the weighbridge was checked against, in its block with the felt ring. The knob is
## bright: one hand lifted it every morning.
static func _true_weight(b: Node3D) -> void:
	TP._part(b, ProcMesh.rounded_box(Vector3(2.3, 0.34, 2.3), 0.06, 3), O._wood(Color(0.42, 0.28, 0.18)), Vector3(0, 0.17, 0))
	TP._part(b, O._lathe([Vector2(0.7, 0.33), Vector2(1.0, 0.33), Vector2(1.03, 0.36), Vector2(1.0, 0.4), Vector2(0.7, 0.4)], 32), O._cloth(Color(0.19, 0.3, 0.22), 0.5), Vector3.ZERO)
	var worn := func(p: Vector3) -> Color:
		var c := Color(0.78, 0.72, 0.62).lerp(Color.WHITE, smoothstep(1.7, 2.15, p.y))
		return c.lerp(Color(0.46, 0.38, 0.27), clampf(O._n(p, 1.7) * 1.3 - 0.08, 0.0, 0.5) * (1.0 - smoothstep(1.7, 2.1, p.y)))
	TP._part(b, O._lathe([Vector2(0, 0.36), Vector2(0.8, 0.36), Vector2(0.84, 0.4), Vector2(0.84, 0.52), Vector2(0.815, 0.54), Vector2(0.815, 0.58),
		Vector2(0.84, 0.6), Vector2(0.84, 1.0), Vector2(0.84, 1.4), Vector2(0.815, 1.42), Vector2(0.815, 1.46), Vector2(0.84, 1.48), Vector2(0.84, 1.56),
		Vector2(0.79, 1.63), Vector2(0.55, 1.68), Vector2(0.28, 1.72), Vector2(0.19, 1.79), Vector2(0.18, 1.93), Vector2(0.27, 2.03), Vector2(0.41, 2.11),
		Vector2(0.45, 2.23), Vector2(0.4, 2.35), Vector2(0.25, 2.43), Vector2(0, 2.45)], 40, worn), O._rubbed(O.BRASS, 0.28, 0.5), Vector3.ZERO)
	# The office's seal: a plug of lead in the shoulder.
	TP._part(b, ProcMesh.cyl(0.1, 0.11, 0.05, 14), O._rubbed(Color(0.42, 0.42, 0.43), 0.55, 0.3), Vector3(0.42, 1.705, 0.36), Vector3(8, 0, -10))
	_drawn(TP._part(b, _round_label(0.846, 0.72, 0.68, 1.3), O._print("true_weight", Vector2i(160, 82), Color(0.24, 0.15, 0.06, 0.0), func(im: Image) -> void:
		var ink := Color(0.22, 0.14, 0.05, 0.95)
		_write(im, "20", Vector2(10, 12), 54, 7.5, ink)
		_write(im, "kg", Vector2(104, 28), 32, 5.0, ink), 0.6), Vector3.ZERO))


# --- 1, The Fallen Wheel -------------------------------------------------------------------------

static func _seat_at(x: float, z: float, up: float, over: float = 0.0) -> Vector3:
	var e: float = maxf(0.0, 1.0 - pow(absf(x) / SEAT, 4.0)) * maxf(0.0, 1.0 - pow(absf(z) / SEAT, 4.0))
	var y: float = 0.36 - 0.34 * pow(e, 0.35)
	if up > 0.0:  # with the hollow nineteen years have left
		y = 0.36 + 0.44 * pow(e, 0.42) - 0.24 * exp(-(x * x + z * z) * 1.3) + O._n(Vector3(x, 0, z), 1.4) * 0.05 * e + over
	var k: float = 1.0 - 0.1 * pow(x / SEAT, 2.0) * pow(z / SEAT, 2.0)
	return Vector3(x * k, y, z * k)


## Points from edge to edge, close together where the cushion turns over.
static func _seat_side(up: float) -> ArrayMesh:
	var rows: Array = []
	for i: int in 17:
		var r := PackedVector3Array()
		for j: int in 17:
			r.append(_seat_at(SEAT * sin(PI * (j / 16.0 - 0.5)), SEAT * sin(PI * (0.5 - i / 16.0)) * up, up))
		rows.append(r)
	return O._skin(rows, false, Callable(), Callable(), 70.0)


static func _seat_patch(g: Node3D, at: Vector2, half: Vector2, turn: float, m: Material, sewn: Array) -> void:
	var put := func(u: float, v: float, over: float) -> Vector3:
		var q: Vector2 = at + (Vector2(u, v) * half).rotated(turn)
		return _seat_at(q.x, q.y, 1.0, over)
	var rows: Array = []
	for i: int in 6:
		var r := PackedVector3Array()
		for j: int in 6:
			r.append(put.call(j / 2.5 - 1.0, 1.0 - i / 2.5, 0.024))
		rows.append(r)
	TP._part(g, O._skin(rows, false, Callable(), Callable(), 70.0), m, Vector3.ZERO)
	for side: int in 4:  # long stitches, by somebody who drove a digger for a living
		for k: int in 5:
			var s: float = (k - 2) * 0.4
			var uv: Vector2 = Vector2(s, 0.88).rotated(side * PI * 0.5)
			var on: Vector2 = Vector2(s + 0.05, 0.88).rotated(side * PI * 0.5)
			var p: Vector3 = put.call(uv.x, uv.y, 0.034)
			var d: Vector3 = (put.call(on.x, on.y, 0.034) as Vector3) - p
			sewn.append(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), p))


## The driver's cushion on what is left of the seat, with patches on its patches.
static func _seat_cushion(b: Node3D) -> void:
	var g := O._group(b, Vector3.ZERO, Vector3(62, 0, 0))
	var red := O._cloth(Color(0.5, 0.19, 0.12), 0.45)
	var straw := O._cloth(Color(0.72, 0.6, 0.38), 0.4)
	for up: float in [1.0, -1.0]:
		TP._part(g, _seat_side(up), red, Vector3.ZERO)
	var edge: Array = []
	for k: int in 49:  # the cord round the seam
		var a: float = TAU * k / 48.0
		var c := Vector2(cos(a), sin(a))
		c = c / maxf(absf(c.x), absf(c.y)) * SEAT
		edge.append(_seat_at(c.x, c.y, -1.0))
	TP._part(g, O._tube(edge, 0.05, 6), straw, Vector3.ZERO)
	var sewn: Array = []
	_seat_patch(g, Vector2(-0.52, 0.42), Vector2(0.46, 0.4), 0.16, O._cloth(Color(0.2, 0.29, 0.37), 0.4), sewn)
	_seat_patch(g, Vector2(0.62, -0.5), Vector2(0.36, 0.42), -0.3, straw, sewn)
	_seat_patch(g, Vector2(0.5, 0.62), Vector2(0.27, 0.25), 0.5, O._cloth(Color(0.31, 0.35, 0.2), 0.4), sewn)
	TP._part(g, O._many(ProcMesh.box(Vector3(0.1, 0.02, 0.028)), sewn), O._flat(Color(0.86, 0.8, 0.67), 0.95), Vector3.ZERO)
	var button := TP._part(g, ProcMesh.sphere(0.13, 12, 6), straw, _seat_at(0.0, 0.0, 1.0, 0.0))
	button.scale = Vector3(1, 0.45, 1)
	O._settle(g)
	# The seat's frame: two bent tubes and what holds them apart.
	var iron := O._paint(Color(0.8, 0.44, 0.14), 0.6, 0.5, 3.0)
	for sx: float in [-1.02, 1.02]:
		TP._part(b, O._tube(O._curve([Vector3(sx, 0.07, 0.5), Vector3(sx, 1.2, -0.16), Vector3(sx, 2.2, -0.78), Vector3(sx, 1.3, -1.2), Vector3(sx, 0.07, -1.62)], 4), 0.07, 8), iron, Vector3.ZERO)
	for at: Vector3 in [Vector3(0, 0.07, -1.6), Vector3(0, 1.75, -0.52)]:
		TP._part(b, ProcMesh.cyl(0.055, 0.055, 2.04, 8), iron, at, Vector3(0, 0, 90))


# --- 2, Spring Terraces ----------------------------------------------------------------------------

## A watering can that was mended three times: a square of tin, a round one, and a bottle cap.
static func _patched_can(b: Node3D) -> void:
	var g := O._group(b, Vector3(-0.3, 0, 0), Vector3(0, -24, 0))
	var green := O._paint(Color(0.24, 0.42, 0.34), 0.7, 0.35, 8.0)
	var tin := O._rubbed(Color(0.68, 0.66, 0.61), 0.34, 0.5)
	TP._part(g, O._lathe([Vector2(0, 0.04), Vector2(0.86, 0.04), Vector2(0.9, 0.0), Vector2(0.96, 0.03), Vector2(0.96, 0.1), Vector2(0.93, 0.14), Vector2(0.93, 0.98),
		Vector2(0.96, 1.02), Vector2(0.96, 1.06), Vector2(0.93, 1.1), Vector2(0.93, 1.5), Vector2(0.97, 1.54), Vector2(0.97, 1.6), Vector2(0.92, 1.62), Vector2(0.88, 1.58), Vector2(0.88, 0.2), Vector2(0, 0.2)], 36), green, Vector3.ZERO)
	var cover := PackedVector2Array()
	for k: int in 15:
		var a: float = PI * (k / 14.0 - 0.5)
		cover.append(Vector2(cos(a), sin(a)) * 0.92)
	TP._part(g, O._slab(cover, 0.05, 0.01), green, Vector3(0, 1.57, 0), Vector3(-90, 0, 0))
	# The spout and its brass rose.
	TP._part(g, O._tube(O._curve([Vector3(0.78, 0.4, 0), Vector3(1.25, 0.7, 0), Vector3(1.7, 1.25, 0), Vector3(2.14, 1.84, 0)], 5), 0.2, 14, 1.0, range(16).map(func(i: int) -> float: return lerpf(0.25, 0.12, i / 15.0))), green, Vector3.ZERO)
	TP._part(g, O._tube([Vector3(0.9, 1.42, 0), Vector3(1.66, 1.16, 0)], 0.045, 6), green, Vector3.ZERO)
	var rose := O._group(g, Vector3(2.08, 1.76, 0), Vector3(0, 0, -38))
	TP._part(rose, O._lathe([Vector2(0.12, 0.0), Vector2(0.16, 0.02), Vector2(0.16, 0.1), Vector2(0.36, 0.34), Vector2(0.38, 0.38), Vector2(0.35, 0.41), Vector2(0.18, 0.45), Vector2(0, 0.46)], 24), O._rubbed(O.BRASS, 0.32, 0.45), Vector3.ZERO)
	TP._part(rose, O._many(ProcMesh.cyl(0.02, 0.02, 0.02, 6), range(10).map(func(k: int) -> Transform3D:
		var r: float = 0.0 if k == 0 else (0.11 if k < 4 else 0.22)
		return ProcMesh.xf(Vector3(sin(k * 2.1) * r, 0.46 - r * 0.12, cos(k * 2.1) * r)))), O._flat(Color(0.08, 0.07, 0.06), 1.0), Vector3.ZERO)
	# The handle, from the rim over the top and down the back, with cord wound round it.
	TP._part(g, O._tube(O._curve([Vector3(0.3, 1.58, 0), Vector3(0.16, 2.22, 0), Vector3(-0.45, 2.42, 0), Vector3(-1.08, 2.0, 0), Vector3(-1.28, 1.2, 0), Vector3(-0.9, 0.62, 0)], 5), 0.075, 8), green, Vector3.ZERO)
	TP._part(g, O._tube(O._curve([Vector3(-0.12, 2.36, 0), Vector3(-0.45, 2.42, 0), Vector3(-0.82, 2.24, 0)], 5), 0.105, 10), O._cloth(Color(0.7, 0.58, 0.38), 0.5), Vector3.ZERO)
	# The three mendings, each with its rivets.
	TP._part(g, _bent(_rect(0.34, 0.27), 0.95, 0.52, 0.58), tin, Vector3.ZERO)
	TP._part(g, _bent(O._oval(0.25, 0.25, 18), 0.95, -0.36, 0.42), tin, Vector3.ZERO)
	var rivets: Array = []
	for r: Vector2 in [Vector2(0.23, 0.36), Vector2(0.81, 0.36), Vector2(0.23, 0.8), Vector2(0.81, 0.8), Vector2(0.52, 0.36), Vector2(0.52, 0.8), Vector2(-0.55, 0.42), Vector2(-0.17, 0.42), Vector2(-0.36, 0.24), Vector2(-0.36, 0.6)]:
		rivets.append(ProcMesh.xf(Vector3(sin(r.x) * 0.985, r.y, cos(r.x) * 0.985)))
	TP._part(g, O._many(ProcMesh.sphere(0.034, 7, 4), rivets), O._rubbed(O.STEEL), Vector3.ZERO)
	var crimp := func(p: Vector3) -> Vector3:
		return p if p.y > 0.05 else Vector3(p.x, p.y, p.z) * (Vector3.ONE + Vector3(0.05, 0, 0.05) * sin(atan2(p.x, p.z) * 16.0))
	TP._part(g, O._lathe([Vector2(0.2, 0.0), Vector2(0.19, 0.03), Vector2(0.16, 0.08), Vector2(0.12, 0.1), Vector2(0, 0.1)], 48, Callable(), crimp), O._paint(Color(0.72, 0.16, 0.1), 0.72, 0.3, 2.0), Vector3(sin(-0.1) * 0.93, 1.29, cos(-0.1) * 0.93), Vector3(90, rad_to_deg(-0.1), 0))


# --- 3, Bench Cut ------------------------------------------------------------------------------------

## A coiled shell in a split block from the deepest bench, the wall's layers above and below it.
static func _bench_shell(b: Node3D) -> void:
	var g := O._group(b, Vector3.ZERO, Vector3(-14, 9, 0))
	var rock := O._tex("dry_ground_rocks", Color(0.95, 0.9, 0.86), 0.95, 0.0, 0.55, 0.9)
	var y: float = 0.0
	var bands: Array = [[0.5, 1.42, Color(0.6, 0.33, 0.22)], [0.3, 1.5, Color(0.82, 0.6, 0.42)], [0.62, 1.4, Color(0.72, 0.42, 0.28)],
		[0.36, 1.36, Color(0.86, 0.68, 0.5)], [0.52, 1.14, Color(0.66, 0.37, 0.25)], [0.3, 0.78, Color(0.8, 0.52, 0.35)]]
	for k: int in bands.size():
		var h: float = bands[k][0]
		var poly := PackedVector2Array()
		for j: int in 20:
			var a: float = TAU * j / 20.0
			var rough: float = 1.0 + 0.22 * O._n(Vector3(cos(a) * 1.7, k * 3.1, sin(a) * 1.7))
			poly.append(Vector2(cos(a) * float(bands[k][1]) * rough, maxf(sin(a) * 0.8 * rough, -0.4 + 0.03 * O._n(Vector3(j, k, 0)))))
		var col: Color = bands[k][2]
		TP._part(g, O._slab(poly, h + 0.02, 0.05, 1, func(p: Vector3) -> Color: return col.lerp(Color(0.92, 0.78, 0.6), clampf(O._n(p, 1.6) * 0.9, 0.0, 0.4))), rock, Vector3(0, y + h * 0.5, 0), Vector3(-90, 0, 0))
		y += h
	# The shell: each turn half as wide as the one outside it, ribbed, still with some of its pearl.
	var path: Array = []
	var radii: Array = []
	var n: int = 160
	for i: int in n:
		var th: float = TAU * 3.5 * i / (n - 1)
		var r: float = 0.76 * exp(-0.11 * th)
		path.append(Vector3(cos(th) * r, sin(th) * r, 0))
		radii.append(r * 0.34 * (1.0 + 0.07 * sin(th * 12.0)))
	TP._part(g, O._tube(path, 0.2, 10, 0.62, radii, func(p: Vector3) -> Color:
		var c := Color(0.88, 0.79, 0.64).lerp(Color(0.62, 0.42, 0.28), clampf(O._n(p, 2.2) * 1.5, 0.0, 0.8))
		return c.lerp(Color(0.72, 0.84, 0.78), clampf(O._n(p + Vector3.ONE * 7.0, 1.6) * 1.8 - 0.1, 0.0, 0.6))), _gloss(0.3), Vector3(0.05, 1.32, 0.41), Vector3(0, 0, 24))
	O._settle(g)
	# Chips from the hammer.
	TP._part(b, O._many(ProcMesh.sphere(0.13, 6, 3), range(7).map(func(k: int) -> Transform3D:
		return Transform3D(Basis(Vector3(1, k, 2).normalized(), k * 1.3).scaled(Vector3(1.0 + 0.3 * (k % 3), 0.6, 0.8)), Vector3(-1.2 + k * 0.42, 0.06, 0.95 + 0.22 * sin(k * 2.0))))), O._tex("dry_ground_rocks", Color(0.72, 0.45, 0.31), 0.95, 0.0, 0.55, 0.9), Vector3.ZERO)


# --- 4, Mirror Field -----------------------------------------------------------------------------------

## A sundial with a ring of hours for each sun, and a bowl where the two agree.
static func _two_sun_dial(b: Node3D) -> void:
	var steel := O._rubbed(O.STEEL, 0.38, 0.45)
	TP._part(b, O._lathe([Vector2(0, 0), Vector2(0.95, 0.0), Vector2(1.0, 0.05), Vector2(0.94, 0.3), Vector2(0.86, 0.36), Vector2(0, 0.36)], 24), O._tex("dry_ground_rocks", Color(0.78, 0.72, 0.66), 0.95, 0.0, 0.8, 0.6), Vector3.ZERO)
	TP._part(b, O._lathe([Vector2(0.42, 0.34), Vector2(0.42, 0.4), Vector2(0.38, 0.43), Vector2(0.2, 0.45), Vector2(0.18, 0.6), Vector2(0.18, 1.1), Vector2(0, 1.1)], 18), O._paint(Color(0.82, 0.78, 0.68), 0.7, 0.4, 5.0), Vector3.ZERO)
	var g := O._group(b, Vector3(0, 1.14, 0.06), Vector3(34, 0, 0))
	TP._part(g, O._lathe([Vector2(0, -0.06), Vector2(1.34, -0.06), Vector2(1.42, -0.02), Vector2(1.42, 0.05), Vector2(1.37, 0.085), Vector2(1.31, 0.05), Vector2(0, 0.05)], 48), steel, Vector3.ZERO)
	var face := O._print("two_sun_dial", Vector2i(192, 192), Color(0.85, 0.81, 0.71, 0.0), func(im: Image) -> void:
		var mid := Vector2(96, 96)
		var gold := Color(0.82, 0.42, 0.08, 0.95)
		var blue := Color(0.17, 0.27, 0.36, 0.95)
		O._blot(im, mid, Vector2(94, 94), Color(0.85, 0.81, 0.71))
		for k: int in 9:  # where the enamel has gone
			O._blot(im, mid + Vector2(sin(k * 2.4), cos(k * 2.4)) * (50.0 + k * 5.0), Vector2(3.0 + k % 3, 2.5 + k % 2), Color(0.42, 0.27, 0.17, 0.8))
		for k: int in 24:
			var a: float = TAU * k / 24.0
			var long: float = 5.0 if k % 2 == 0 else 0.0
			var d := Vector2(sin(a), -cos(a))
			var e: Vector2 = d.rotated(0.7)  # the small sun runs behind the big one
			O._stroke(im, [d.x * 89.0, d.y * 89.0, d.x * (82.0 - long), d.y * (82.0 - long)], 2.6, gold, mid)
			O._stroke(im, [e.x * 57.0, e.y * 57.0, e.x * (51.0 - long), e.y * (51.0 - long)], 2.2, blue, mid)
		for r: Array in [[72.0, gold], [60.0, blue]]:
			O._stroke(im, range(0, 98).map(func(i: int) -> float: return float(r[0]) * (cos(int(i / 2.0) * TAU / 48.0) if i % 2 == 0 else sin(int(i / 2.0) * TAU / 48.0))), 1.4, r[1], mid)
		_write(im, "12", Vector2(86, 28), 15, 2.6, gold)
		_write(im, "12", Vector2(118, 54), 12, 2.2, blue)
		# Lunch.
		O._stroke(im, [-13, 0, -10, 9, -4, 13, 4, 13, 10, 9, 13, 0, -13, 0], 2.4, blue, Vector2(96, 134))
		for x: float in [-5.0, 4.0]:
			O._stroke(im, [x, -4, x + 2.5, -8, x - 1.0, -12, x + 1.5, -16], 1.8, gold, Vector2(96, 134)), 0.4)
	_drawn(O._sheet(g, Vector2(2.62, 2.62), face, Vector3(0, 0.056, 0), Vector3(-90, 0, 0)))
	TP._part(g, O._slab(PackedVector2Array([Vector2(-0.25, 0), Vector2(0.72, 0), Vector2(0.72, 0.7), Vector2(0.62, 0.72)]), 0.08, 0.015), O._rubbed(O.BRASS, 0.3, 0.5), Vector3(0, 0.05, 0), Vector3(0, 90, 0))
	TP._part(g, O._many(ProcMesh.cyl(0.045, 0.055, 0.05, 6), range(6).map(func(k: int) -> Transform3D:
		var a: float = TAU * (k + 0.5) / 6.0
		return ProcMesh.xf(Vector3(sin(a) * 1.365, 0.1, cos(a) * 1.365)))), steel, Vector3.ZERO)


# --- 5, Truck Stop OH-7 --------------------------------------------------------------------------------

## An enamel dish with a lizard painted in the bottom, on a flat stone, with stones to climb up by.
static func _lizard_dish(b: Node3D) -> void:
	var rock := O._tex("dry_ground_rocks", Color(0.86, 0.72, 0.58), 0.95, 0.0, 0.6, 0.8)
	var rough := func(p: Vector3) -> Vector3: return p * (Vector3.ONE + Vector3(0.24, 0.0, 0.24) * O._n(Vector3(p.x, 0, p.z), 0.9)) + Vector3(0, 0.05 * O._n(p, 1.3) * smoothstep(0.1, 0.3, p.y), 0)
	TP._part(b, O._lathe([Vector2(0, 0), Vector2(1.5, 0.0), Vector2(1.6, 0.1), Vector2(1.52, 0.26), Vector2(1.3, 0.34), Vector2(0.7, 0.35), Vector2(0, 0.35)], 22, Callable(), rough), rock, Vector3.ZERO)
	for s: Vector3 in [Vector3(-2.0, 0.0, 0.42), Vector3(-1.38, 0.3, 0.3)]:  # the way up
		var step := TP._part(b, O._lathe([Vector2(0, 0), Vector2(0.4, 0.0), Vector2(0.44, 0.08), Vector2(0.38, 0.2), Vector2(0, 0.22)], 12, Callable(), rough), rock, s)
		step.rotation.y = s.x * 2.0
	var enamel := func(p: Vector3) -> Color:
		var c := Color(0.9, 0.87, 0.78).lerp(Color(0.16, 0.3, 0.44), smoothstep(0.47, 0.51, p.y))
		c = c.lerp(Color(0.74, 0.55, 0.36), 0.6 * (1.0 - smoothstep(0.06, 0.2, p.y + 0.1 * O._n(p, 2.0))))  # dust, and the ring the last water left
		return c.lerp(Color(0.16, 0.11, 0.09), smoothstep(0.3, 0.36, O._n(p, 2.6) * smoothstep(0.3, 0.5, p.y)))  # chipped to the iron
	var dish := O._group(b, Vector3(0.12, 0.34, 0))
	TP._part(dish, O._lathe([Vector2(0, 0.0), Vector2(0.62, 0.0), Vector2(0.66, 0.04), Vector2(0.8, 0.2), Vector2(0.95, 0.38), Vector2(1.06, 0.49), Vector2(1.12, 0.53), Vector2(1.1, 0.57), Vector2(1.03, 0.55),
		Vector2(0.9, 0.4), Vector2(0.74, 0.2), Vector2(0.6, 0.1), Vector2(0, 0.08)], 44, enamel), _gloss(0.24), Vector3.ZERO)
	_drawn(O._sheet(dish, Vector2(1.12, 1.12), O._print("dish_lizard", Vector2i(112, 112), Color(0.2, 0.38, 0.3, 0.0), func(im: Image) -> void:
		var c := Color(0.2, 0.4, 0.3, 0.95)
		var way := [78, 22, 66, 32, 56, 44, 53, 58, 60, 70, 60, 82, 48, 92, 32, 92, 24, 84]
		for i: int in range(0, way.size() - 2, 2):  # from the head to the tip of the tail
			O._stroke(im, way.slice(i, i + 4), [8.0, 9.0, 10.0, 10.0, 8.0, 6.0, 4.5, 3.0][int(i / 2.0)], c)
		O._blot(im, Vector2(81, 19), Vector2(8, 6.5), c)
		for leg: Array in [[62, 36, 74, 46, 82, 44], [60, 38, 46, 32, 42, 24], [58, 66, 72, 66, 78, 74], [56, 62, 42, 66, 36, 60]]:
			O._stroke(im, leg, 3.2, c)
		O._blot(im, Vector2(83, 17), Vector2(1.8, 1.8), Color(0.95, 0.8, 0.4))
		for spot: Vector2 in [Vector2(68, 31), Vector2(58, 42), Vector2(54, 53), Vector2(57, 65), Vector2(60, 77)]:
			O._blot(im, spot, Vector2(1.7, 1.7), Color(0.9, 0.74, 0.36, 0.9)), 0.35), Vector3(0, 0.105, 0), Vector3(-90, 0, 0)))
	# Small claws, always in a hurry.
	TP._part(dish, O._many(ProcMesh.box(Vector3(0.1, 0.012, 0.014)), range(9).map(func(k: int) -> Transform3D:
		var a: float = -PI * 0.5 + (k - 4) * 0.045 + (0.12 if k > 5 else 0.0)
		return Transform3D(Basis(Vector3.UP, a + PI * 0.5 + 0.3 * sin(k * 2.0)), Vector3(sin(a) * 1.08, 0.569, cos(a) * 1.08)))), O._flat(Color(0.14, 0.12, 0.12), 0.8), Vector3.ZERO)
	var sand := TP._part(dish, ProcMesh.sphere(0.4, 14, 7), O._tex("sand_01", Color(1.0, 0.84, 0.64), 1.0, 0.0, 1.2), Vector3(0.42, 0.13, -0.3))
	sand.scale = Vector3(1.0, 0.28, 0.75)


# --- 6, Slag Dunes ---------------------------------------------------------------------------------------

static func _marble(r: float, a: Color, c: Color, seed_: float) -> ArrayMesh:
	var prof: Array = []
	for k: int in 11:
		var t: float = PI * (k / 10.0 - 0.5)
		prof.append(Vector2(cos(t), sin(t)) * r)
	return O._lathe(prof, 18, func(p: Vector3) -> Color:
		var turn: float = sin(atan2(p.x, p.z) * 2.0 + p.y / r * 2.6 + seed_ + O._n(p, 3.0) * 1.5)
		return a.lerp(c, smoothstep(0.25, 0.85, turn)))


## Eleven drops of slag glass that came out round, in a tray with room for twelve.
static func _pour_marbles(b: Node3D) -> void:
	var wood := O._wood(Color(0.55, 0.38, 0.24))
	var g := O._group(b, Vector3.ZERO, Vector3(22, 0, 0))
	TP._part(g, ProcMesh.rounded_box(Vector3(3.1, 0.4, 2.4), 0.05, 2), wood, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		TP._part(g, ProcMesh.rounded_box(Vector3(3.1, 0.22, 0.13), 0.04, 2), wood, Vector3(0, 0.26, s * 1.135))
		TP._part(g, ProcMesh.rounded_box(Vector3(0.13, 0.22, 2.4), 0.04, 2), wood, Vector3(s * 1.485, 0.26, 0))
	var glass: Array = [[Color(0.78, 0.36, 0.06), Color(0.98, 0.72, 0.3)], [Color(0.1, 0.28, 0.2), Color(0.42, 0.66, 0.46)], [Color(0.12, 0.13, 0.17), Color(0.5, 0.56, 0.62)], [Color(0.1, 0.32, 0.38), Color(0.6, 0.82, 0.8)],
		[Color(0.42, 0.1, 0.07), Color(0.9, 0.46, 0.22)], [Color(0.32, 0.2, 0.36), Color(0.76, 0.6, 0.74)]]
	var cups: Array = []
	for k: int in 12:
		var at := Vector3((k % 4 - 1.5) * 0.71, 0.2, (int(k / 4.0) - 1) * 0.7)
		cups.append(ProcMesh.xf(at + Vector3(0, 0.004, 0)))
		if k == 11:
			continue  # still waiting for a good one
		var r: float = 0.27 + 0.045 * sin(k * 2.7)
		var pair: Array = glass[(k * 5 + int(k / 4.0)) % glass.size()]
		TP._part(g, _marble(r, pair[0], pair[1], k * 1.9), _gloss(0.06), at + Vector3(0, r * 0.7, 0), Vector3(k * 37.0, k * 61.0, 0))
	TP._part(g, O._many(ProcMesh.cyl(0.27, 0.27, 0.012, 18), cups), O._flat(Color(0.2, 0.13, 0.09), 0.95), Vector3.ZERO)
	O._settle(g)
	TP._part(b, ProcMesh.rounded_box(Vector3(2.5, 0.8, 0.14), 0.04, 2), wood, Vector3(0, 0.4, -1.0))


# --- 7, Sun-Glass Flats --------------------------------------------------------------------------------------

## A small boat with sails cut from the flats' own glass, on a piece of the sea it was built for.
static func _glass_boat(b: Node3D) -> void:
	var g := O._group(b, Vector3.ZERO, Vector3(0, -20, 0))
	var glass := O._glass(Color(1.0, 1.0, 1.0, 0.99), 0.05)
	var sea := PackedVector2Array([Vector2(-1.75, -0.7), Vector2(-0.9, -1.0), Vector2(0.4, -0.92), Vector2(1.5, -0.75), Vector2(1.9, 0.0), Vector2(1.55, 0.8), Vector2(0.6, 0.95), Vector2(-0.8, 0.85), Vector2(-1.8, 0.45)])
	TP._part(g, O._slab(sea, 0.17, 0.03, 1, func(p: Vector3) -> Color: return Color(0.36, 0.56, 0.52, 0.72).lerp(Color(0.74, 0.62, 0.4, 0.62), clampf(absf(p.x) * 0.5, 0.0, 1.0))), glass, Vector3(0, 0.085, 0), Vector3(-90, 0, 0))
	# The hull, from the stern to the bow.
	var rows: Array = []
	for i: int in 13:
		var u: float = clampf((i - 1) / 10.0, 0.0, 1.0)
		var x: float = lerpf(-1.15, 1.3, u)
		var wide: float = 0.43 * pow(maxf(0.0, sin(PI * lerpf(0.27, 0.985, u))), 0.8)
		var deep: float = 0.36 * (1.0 - 0.75 * pow(u, 5.0))
		var top: float = 0.5 + 0.13 * pow(absf(u - 0.4) * 1.6, 2.0)
		var r := PackedVector3Array()
		for q: Vector2 in [Vector2(1.0, 0.0), Vector2(0.96, 0.45), Vector2(0.7, 0.82), Vector2(0.0, 1.0), Vector2(-0.7, 0.82), Vector2(-0.96, 0.45), Vector2(-1.0, 0.0)]:
			r.append(Vector3(x, top - deep * 0.5, 0) if i == 0 or i == 12 else Vector3(x, top - deep * q.y, wide * q.x))
		rows.append(r)
	TP._part(g, O._skin(rows, true, Callable(), Callable(), 40.0), O._paint(Color(0.82, 0.76, 0.62), 0.8, 0.15, 4.0, 0.2), Vector3.ZERO)
	var wood := O._wood(Color(0.56, 0.36, 0.22))
	for s: int in [0, 6]:  # the rail along each side
		TP._part(g, O._tube(rows.slice(1, 12).map(func(r: PackedVector3Array) -> Vector3: return r[s] + Vector3(0, 0.02, 0)), 0.035, 6), wood, Vector3.ZERO)
	TP._part(g, O._tube([Vector3(0, 0.45, 0), Vector3(0, 2.0, 0), Vector3(0, 3.3, 0)], 0.05, 8, 1.0, [0.055, 0.045, 0.03]), wood, Vector3.ZERO)
	TP._part(g, O._tube([Vector3(0.05, 0.78, 0), Vector3(-1.15, 0.84, 0)], 0.032, 6), wood, Vector3.ZERO)
	# The sails, in lead as a window is.
	var main: Array = [Vector3(-1.08, 0.9, 0), Vector3(-0.07, 0.85, 0), Vector3(-0.07, 3.05, 0)]
	var jib: Array = [Vector3(0.07, 0.86, 0), Vector3(1.1, 0.78, 0), Vector3(0.07, 2.55, 0)]
	var flat := func(tri: Array) -> PackedVector2Array: return PackedVector2Array(tri.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.y)))
	TP._part(g, O._slab(flat.call(main), 0.045, 0.008, 1, func(p: Vector3) -> Color: return Color(0.92, 0.5, 0.12, 0.72).lerp(Color(0.98, 0.76, 0.36, 0.6), clampf((p.y - 0.8) * 0.45, 0.0, 1.0))), glass, Vector3.ZERO)
	TP._part(g, O._slab(flat.call(jib), 0.045, 0.008, 1, func(_p: Vector3) -> Color: return Color(0.42, 0.68, 0.6, 0.66)), glass, Vector3.ZERO)
	var lead := O._rubbed(Color(0.33, 0.33, 0.35), 0.5, 0.35)
	for tri: Array in [main, jib]:
		for k: int in 3:
			TP._part(g, O._tube([tri[k], tri[(k + 1) % 3]], 0.03, 6), lead, Vector3.ZERO)
	TP._part(g, O._tube([Vector3(-0.56, 1.98, 0), Vector3(-0.07, 1.55, 0)], 0.026, 6), lead, Vector3.ZERO)
	TP._part(g, O._slab(PackedVector2Array([Vector2(-0.42, 0.1), Vector2(0, 0), Vector2(0, 0.2)]), 0.025, 0.004), O._cloth(Color(0.7, 0.2, 0.12), 0.3), Vector3(-0.03, 3.08, 0))
	# Two thin lines behind her: she is moving.
	for s: float in [-1.0, 1.0]:
		TP._part(g, O._tube(O._curve([Vector3(1.2, 0.175, 0.06 * s), Vector3(0.3, 0.175, 0.52 * s), Vector3(-1.4, 0.175, 0.62 * s)], 5), 0.018, 5), O._flat(Color(0.88, 0.9, 0.85), 0.4), Vector3.ZERO)
