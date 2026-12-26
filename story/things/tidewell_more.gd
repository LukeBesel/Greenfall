extends RefCounted
## The second thing at Tidewell's bases 4 to 11 (data/planets/tidewell/treasures.json "kind"), built with the
## shapes and surfaces of story/things/tidewell.gd, which hands these kinds on to here. The origin is on the
## ground, the front faces +z. All parts of one material become one mesh, made once and kept, so a thing
## costs a handful of draws wherever it is shown.

const TP := preload("res://story/treasure_props.gd")
const T := preload("res://story/things/tidewell.gd")

const HEIGHTS: Dictionary = {
	"reef_slate": 0.28, "knot_board": 0.34, "paper_spyglass": 0.2, "ticket_punch": 0.19,
	"kelp_fiddle": 0.42, "tern_counter": 0.35, "sea_air_can": 0.17, "rail_lantern": 0.45,
}
const ROPE := Color(0.78, 0.69, 0.52)
const CORAL := Color(0.83, 0.38, 0.42)
const KELP := Color(0.32, 0.29, 0.1)
const NOUGHT: String = "111101101101111"  # 3 by 5
const ONE: String = "010110010010111"
# A coral as six lines, two points each.
const ARMS: Array[Vector2] = [Vector2(0, 0.36), Vector2(0, 0.08), Vector2(0, 0.14), Vector2(-0.25, -0.12), Vector2(0, 0.1), Vector2(-0.09, -0.27),
	Vector2(0, 0.12), Vector2(0.12, -0.24), Vector2(0, 0.17), Vector2(0.27, -0.04), Vector2(-0.14, 0.0), Vector2(-0.27, 0.06)]

static var _made: Dictionary = {}  # kind -> [[mesh, material], ...]


## Builds `kind` into `b`. False if it is not one of these.
static func build(kind: String, b: Node3D) -> bool:
	if not HEIGHTS.has(kind):
		return false
	if not _made.has(kind):
		var n := Node3D.new()
		_shape(kind, n)
		_made[kind] = _weld(n)
		n.free()
	for part: Array in _made[kind]:
		TP._part(b, part[0], part[1], Vector3.ZERO)
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float(HEIGHTS.get(kind, 0.0))


static func _shape(kind: String, n: Node3D) -> void:
	match kind:
		"reef_slate": _reef_slate(n)
		"knot_board": _knot_board(n)
		"paper_spyglass": _paper_spyglass(n)
		"ticket_punch": _ticket_punch(n)
		"kelp_fiddle": _kelp_fiddle(n)
		"tern_counter": _tern_counter(n)
		"sea_air_can": _sea_air_can(n)
		"rail_lantern": _rail_lantern(n)


## One mesh for each material, with the lowest point on the ground.
static func _weld(n: Node3D) -> Array:
	var by_mat: Dictionary = {}
	var low: float = INF
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var x: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != n:
			x = (up as Node3D).transform * x
			up = up.get_parent()
		if not by_mat.has(mi.material_override):
			by_mat[mi.material_override] = T.Geo.new()
		var g: T.Geo = by_mat[mi.material_override]
		var arr: Array = MeshData.plain(mi.mesh, 0)
		var at: PackedVector3Array = x * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var first: int = g.v.size()
		g.v.append_array(at)
		for p: Vector3 in at:
			low = minf(low, p.y)
		var turn: Basis = x.basis.inverse().transposed()  # a squeezed part keeps true normals
		for q: Vector3 in (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array):
			g.n.append((turn * q).normalized())
		if arr[Mesh.ARRAY_COLOR] is PackedColorArray and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() == at.size():
			g.c.append_array(arr[Mesh.ARRAY_COLOR])
		else:
			var plain := PackedColorArray()
			plain.resize(at.size())
			plain.fill(Color.WHITE)
			g.c.append_array(plain)
		if arr[Mesh.ARRAY_TEX_UV] is PackedVector2Array and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == at.size():
			g.t.append_array(arr[Mesh.ARRAY_TEX_UV])
		else:
			var none := PackedVector2Array()
			none.resize(at.size())
			g.t.append_array(none)
		for k: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
			g.i.append(first + k)
	var out: Array = []
	for m: Material in by_mat:
		var g: T.Geo = by_mat[m]
		g.v = Transform3D(Basis.IDENTITY, Vector3(0, -low, 0)) * g.v
		out.append([g.done(), m])
	return out


# --- Small helps -----------------------------------------------------------------------------------

static func _group(b: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	b.add_child(n)
	return n


## A beach stone that lies on the ground.
static func _stone(b: Node3D, size: Vector3, x: float, z: float, yaw: float = 0.0) -> void:
	T._lump(b, size, T._worn(Color(0.47, 0.47, 0.44), Color(0.62, 0.61, 0.56), 1, 0.95, 0.0, 7.0), Vector3(x, size.y * 0.5, z), Vector3(0, yaw, 0), 16)


## Laid rope: three strands painted round a plain tube.
static func _rope(col: Color) -> StandardMaterial3D:
	return T._pic("rope%s" % col.to_html(), 24, 24, func(p: Vector2) -> Color:
		return col.darkened(0.5 * (1.0 - sin(fposmod(p.x * 3.0 + p.y, 1.0) * PI))), 0.95, Vector3(1, 55, 1))


static func _chrome() -> StandardMaterial3D:
	return T._worn(Color(0.66, 0.67, 0.66), T.RUST, 1, 0.3, 0.75)


static func _steel() -> StandardMaterial3D:
	return T._worn(T.STEEL, T.RUST, 1, 0.4, 0.7)


# --- The things ------------------------------------------------------------------------------------

## Ines's slate from the spring count, leaning on a stone: three corals in pencil and one in pink, with two
## rings round it, because she went down twice. Its pencil hangs on an orange line.
static func _reef_slate(b: Node3D) -> void:
	_stone(b, Vector3(0.2, 0.15, 0.14), 0.012, -0.085, 12)
	_stone(b, Vector3(0.11, 0.06, 0.09), -0.1, -0.05, -30)
	var slate := _group(b, Vector3(0, 0, 0.034), Vector3(-20, 5, 0))
	TP._part(slate, T._slab(T._oval(0.11, 0.14, 0.22, 36), 0.009), T._worn(Color(0.84, 0.84, 0.8), Color(0.62, 0.64, 0.6), 1, 0.5), Vector3(0, 0.14, 0))
	T._card(slate, 0.196, 0.25, T._pic("reef_page", 104, 132, _reef_page), Vector3(0, 0.14, 0.0056))
	var line: Material = T._cloth(TP.ORANGE)
	TP._part(slate, T._tube(T._curve([Vector3(0.09, 0.255, -0.008), Vector3(0.092, 0.262, 0.008), Vector3(0.112, 0.25, 0.014), Vector3(0.124, 0.18, 0.012), Vector3(0.121, 0.1, 0.011)], 5), 0.0022, 6), line, Vector3.ZERO)
	T._pencil(slate, Vector3(0.121, 0.056, 0.011), Vector3(0, 0, 180), 0.1)
	T._lump(slate, Vector3(0.014, 0.012, 0.014), line, Vector3(0.121, 0.103, 0.011), Vector3.ZERO, 8)
	# Bits of old white coral in front, as they lie on every beach here.
	var old: Material = T._worn(Color(0.8, 0.78, 0.71), Color(0.6, 0.57, 0.5), 1, 0.95, 0.0, 12.0)
	for at: Array in [[Vector3(-0.1, 0.0085, 0.095), 20.0, 1.0], [Vector3(-0.045, 0.0062, 0.13), 130.0, 0.72]]:
		var bit := _group(b, at[0], Vector3(0, at[1], 0))
		bit.scale = Vector3.ONE * float(at[2])
		TP._part(bit, T._tube(T._curve([Vector3(-0.035, 0, 0), Vector3(-0.005, 0.002, 0.004), Vector3(0.036, 0.004, 0.0)], 3), 0.0085, 7), old, Vector3.ZERO)
		TP._part(bit, T._tube(T._curve([Vector3(-0.008, 0.002, 0.003), Vector3(0.008, 0.008, 0.02), Vector3(0.014, 0.016, 0.036)], 3), 0.0065, 7), old, Vector3.ZERO)
		TP._part(bit, T._tube(T._curve([Vector3(0.01, 0.003, 0.002), Vector3(0.022, 0.014, -0.01), Vector3(0.026, 0.024, -0.022)], 3), 0.0055, 7), old, Vector3.ZERO)


static func _reef_page(p: Vector2) -> Color:
	var c: Color = Color(0.9, 0.9, 0.86).darkened(0.06 * absf(sin(p.x * 7.0 + p.y * 5.0)))
	var i := Vector2i(p * 2.0)
	var q := Vector2(fposmod(p.x * 2.0, 1.0) - 0.5, (fposmod(p.y * 2.0, 1.0) - 0.5) * 1.27)
	var pink: bool = i.x == 1 and i.y == 1
	var d: float = 1.0
	var bent := Vector2(q.x + 0.08 * sin(i.x * 2.0 + i.y * 3.0) * (0.36 - q.y), q.y)  # no two are quite alike
	if absf(bent.x) < 0.34 and absf(bent.y - 0.05) < 0.39:
		for k: int in range(0, ARMS.size(), 2):
			d = minf(d, T._ln(bent, ARMS[k], ARMS[k + 1]))
	if pink:
		if d < 0.045:
			return CORAL.darkened(0.12 * absf(sin(q.x * 40.0 + q.y * 31.0)))
		for k: int in 2:
			var r: Vector2 = (q - Vector2(0.012 * k, -0.01 * k)) * Vector2(1.05, 0.9)
			if absf(r.length() - 0.41 - 0.035 * k - 0.014 * sin(r.angle() * 2.0 + k * 2.0)) < 0.011:
				return T.INK
	elif absf(d - 0.04) < 0.013:
		return T.INK.lightened(0.15)
	return c


## Four ropes on a board, each with its knot: a bowline, a reef knot, a cleat hitch and, in red, one that is
## in no book.
static func _knot_board(b: Node3D) -> void:
	var board := _group(b, Vector3(0, 0, 0.03), Vector3(-12, 0, 0))
	for k: int in 3:
		T._timber(board, Vector3(0.38, 0.098, 0.016), 0.004, [T.DRIFT.darkened(0.24), T.DRIFT.darkened(0.16), T.DRIFT.darkened(0.3)][k], Vector3([0.0, 0.004, -0.003][k], 0.05 + k * 0.1, 0))
	for s: float in [-1.0, 1.0]:
		T._timber(board, Vector3(0.026, 0.27, 0.014), 0.004, T.DRIFT.darkened(0.3), Vector3(s * 0.14, 0.15, -0.015))
		TP._part(b, T._tube([Vector3(s * 0.14, 0.23, -0.043), Vector3(s * 0.14, 0.008, -0.128)], 0.009, 6), T._wood(T.DRIFT.darkened(0.3)), Vector3.ZERO)
		for y: float in [0.05, 0.25]:
			T._screw(board, Vector3(s * 0.175, y, 0.0075), Vector3(90, 0, 0), 0.0045)
	var pale: Material = _rope(ROPE)
	var bowline := _group(board, Vector3(-0.1, 0.215, 0.008))
	TP._part(bowline, T._tube(T._curve([Vector3(0, 0.07, 0.009), Vector3(0.001, 0.045, 0.015), Vector3(0.005, 0.024, 0.018), Vector3(0.015, 0.004, 0.017),
		Vector3(0.004, -0.012, 0.019), Vector3(-0.013, -0.002, 0.017), Vector3(-0.007, 0.012, 0.012), Vector3(0.011, 0.005, 0.007), Vector3(0.026, -0.014, 0.0065),
		Vector3(0.036, -0.038, 0.0065), Vector3(0.019, -0.063, 0.0065), Vector3(-0.019, -0.063, 0.0065), Vector3(-0.035, -0.036, 0.0065), Vector3(-0.016, -0.012, 0.0068),
		Vector3(-0.003, 0.004, 0.011), Vector3(-0.011, 0.024, 0.011), Vector3(-0.007, 0.036, 0.0065), Vector3(0.006, 0.039, 0.006), Vector3(0.016, 0.03, 0.009),
		Vector3(0.009, 0.013, 0.013), Vector3(0.002, -0.005, 0.01), Vector3(0.001, -0.032, 0.0075)], 4), 0.0058, 7), pale, Vector3.ZERO)
	var reef := _group(board, Vector3(0.095, 0.215, 0.008))
	for s: float in [-1.0, 1.0]:  # two loops, each lying in the other
		var up: float = 0.017 if s > 0.0 else 0.0062  # over there where the other one is under
		var mid: float = 0.0062 if s > 0.0 else 0.017
		var half: Array = [Vector3(s * 0.08, 0.013, 0.0065), Vector3(s * 0.045, 0.0085, up * 0.8), Vector3(s * 0.022, 0.0072, up), Vector3(0, 0.0115, mid), Vector3(s * -0.018, 0.0142, up)]
		var way: Array = half.duplicate()
		way.append(Vector3(s * -0.0285, 0, up))
		for k: int in half.size():
			var q: Vector3 = half[half.size() - 1 - k]
			way.append(Vector3(q.x, -q.y, q.z))
		TP._part(reef, T._tube(T._curve(way, 4), 0.0058, 7), pale if s < 0.0 else _rope(Color(0.36, 0.5, 0.55)), Vector3.ZERO)
	var cleat := _group(board, Vector3(-0.095, 0.08, 0.008))
	var iron: Material = T._worn(Color(0.16, 0.17, 0.175), T.RUST, 2, 0.55, 0.5)
	TP._part(cleat, T._bev(Vector3(0.048, 0.022, 0.006), 0.002), iron, Vector3(0, 0, 0.002))
	for x: float in [-0.012, 0.012]:
		TP._part(cleat, T._tube([Vector3(x, 0, 0), Vector3(x, 0, 0.024)], 0.0052, 8), iron, Vector3.ZERO)
	TP._part(cleat, T._tube(T._curve([Vector3(-0.053, 0, 0.0285), Vector3(-0.02, 0, 0.0235), Vector3(0.02, 0, 0.0235), Vector3(0.053, 0, 0.0285)], 4), 0.0062, 8), iron, Vector3.ZERO)
	var hitch: Array = [Vector3(-0.08, 0.045, 0.0062), Vector3(-0.03, 0.038, 0.0062), Vector3(0.015, 0.028, 0.0064)]
	for k: int in 16:  # one figure of eight, under the horns and over the middle
		var t: float = lerpf(PI * 0.5, TAU, k / 15.0)
		hitch.append(Vector3(0.036 * sin(t), 0.021 * sin(t * 2.0), 0.0085 + 0.031 * pow(cos(t), 2.0) + 0.005 * cos(t)))
	hitch.append_array([Vector3(0.024, 0.026, 0.032), Vector3(0.05, 0.04, 0.01), Vector3(0.08, 0.043, 0.0062)])
	TP._part(cleat, T._tube(T._curve(hitch, 3), 0.0058, 7), pale, Vector3.ZERO)
	var own := _group(board, Vector3(0.095, 0.08, 0.008))
	var red: Material = _rope(Color(0.68, 0.23, 0.15))
	var ball := PackedVector3Array()
	for k: int in 85:
		var t: float = TAU * k / 84.0
		var r: float = 0.021 + 0.0115 * cos(t * 5.0)
		ball.append(Vector3(r * cos(t * 3.0), r * sin(t * 3.0), 0.019 + 0.0115 * sin(t * 5.0)))
	TP._part(own, T._tube(ball, 0.0058, 7), red, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		TP._part(own, T._tube(T._curve([Vector3(s * 0.08, s * 0.012, 0.0062), Vector3(s * 0.05, s * 0.01, 0.007), Vector3(s * 0.024, 0, 0.014)], 4), 0.0058, 7), red, Vector3.ZERO)
	# What it hung by.
	TP._part(board, T._tube(T._curve([Vector3(-0.12, 0.282, 0.011), Vector3(-0.112, 0.306, 0.006), Vector3(-0.05, 0.328, -0.002), Vector3(0.02, 0.331, -0.004), Vector3(0.08, 0.32, 0.0), Vector3(0.116, 0.304, 0.006), Vector3(0.12, 0.282, 0.011)], 4), 0.0032, 6), T._cloth(T.TWINE), Vector3.ZERO)
	for x: float in [-0.12, 0.12]:
		T._lump(board, Vector3(0.014, 0.012, 0.012), T._cloth(T.TWINE), Vector3(x, 0.281, 0.012), Vector3.ZERO, 8)


## Pim's spyglass: three cardboard tubes, tape in every colour there was, waves and stars in crayon, a
## bottle's bottom for a glass, and a string to wear it round the neck.
static func _paper_spyglass(b: Node3D) -> void:
	var turned := _group(b, Vector3.ZERO, Vector3(0, -28, 0))
	_stone(turned, Vector3(0.14, 0.08, 0.1), 0.06, 0.0, 15)
	_stone(turned, Vector3(0.05, 0.028, 0.04), 0.135, 0.045, 40)
	var g := _group(turned, Vector3(-0.17, 0.0242, 0), Vector3(0, 0, -68))  # its length is +y
	var tube: Material = T._pic("spy_tube", 32, 32, func(p: Vector2) -> Color:
		var seam: float = fposmod(p.x + p.y, 1.0)
		return Color(0.66, 0.5, 0.33).darkened(0.3 if seam < 0.05 else 0.05 * sin(p.y * TAU * 3.0) + 0.05), 0.95, Vector3(1, 13, 1))
	TP._part(g, T._turn([Vector2(0.036, 0.215), Vector2(0.036, 0.36)], 28), T._pic("spy_big", 176, 112, _crayon, 0.9, Vector3(1, 1.0 / 0.145, 1)), Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0.0245, 0.215), Vector2(0.036, 0.215)], 28), tube, Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0.036, 0.36), Vector2(0.0335, 0.361), Vector2(0.0335, 0.33)], 28), tube, Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0.018, 0.105), Vector2(0.03, 0.105), Vector2(0.03, 0.225)], 26), tube, Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0.012, 0.0), Vector2(0.0245, 0.0), Vector2(0.0245, 0.115)], 24), tube, Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0, 0.002), Vector2(0.0125, 0.002)], 18), TP.mat(Color(0.05, 0.05, 0.05), 0.95), Vector3.ZERO)
	for tape: Array in [[0.0245, 0.0, 0.018, T.GREEN.lightened(0.1)], [0.03, 0.104, 0.02, TP.ORANGE], [0.036, 0.212, 0.022, Color(0.24, 0.42, 0.52)], [0.036, 0.338, 0.0215, T.RED.lightened(0.06)]]:
		var r: float = tape[0]
		var y: float = tape[1]
		var w: float = tape[2]
		TP._part(g, T._turn([Vector2(r, y), Vector2(r + 0.0013, y + 0.001), Vector2(r + 0.0013, y + w - 0.001), Vector2(r, y + w)], 28), T._worn(tape[3], (tape[3] as Color).lightened(0.2), 1, 0.45), Vector3.ZERO)
	TP._part(g, T._turn([Vector2(0.0338, 0.346), Vector2(0.022, 0.3515), Vector2(0.009, 0.3535), Vector2(0, 0.354)], 24), Mats.glass(Color(0.45, 0.66, 0.6, 0.62), 0.06), Vector3.ZERO)
	TP._part(turned, T._tube(T._curve([Vector3(0.037, 0.107, 0.038), Vector3(0.034, 0.06, 0.066), Vector3(0.0, 0.006, 0.096), Vector3(-0.07, 0.0036, 0.112), Vector3(-0.142, 0.0036, 0.082), Vector3(-0.168, 0.01, 0.042), Vector3(-0.161, 0.027, 0.027)], 5), 0.0032, 6), T._cloth(T.TWINE), Vector3.ZERO)


## Two rings of waves with stars between them (x goes round the tube, y along it).
static func _crayon(p: Vector2) -> Color:
	var c := Color(0.68, 0.53, 0.36).darkened(0.05 + 0.05 * sin(p.y * 40.0))
	for y: float in [0.24, 0.31, 0.77]:
		if absf(p.y - y) < 0.044 and absf(p.y - y - 0.025 * sin(p.x * TAU * 8.0 + y * 9.0)) < 0.018:
			return Color(0.2, 0.4, 0.55)
	for k: int in 5:
		var q := Vector2((fposmod(p.x - (k + 0.3) / 5.0 + 0.5, 1.0) - 0.5) * 0.226, (p.y - 0.53 - 0.05 * sin(k * 2.6)) * 0.145)  # in metres
		if q.length_squared() > 0.00016:
			continue
		var a: float = q.angle() + k
		if q.length() < 0.0085 * (1.0 + 0.45 * cos(a * 5.0)):
			return [T.RED, Color(0.86, 0.66, 0.2)][k % 2]
	return c


## The ticket puncher's board: a strip with a fish in every ticket, the last day's strip with hearts, and one
## ticket at its end that nobody came for. The punch lies in front.
static func _ticket_punch(b: Node3D) -> void:
	var dark := Color(0.29, 0.2, 0.13)
	var top := _group(b, Vector3(0, 0, -0.02), Vector3(-28, 0, 0))
	T._timber(top, Vector3(0.32, 0.2, 0.014), 0.004, dark, Vector3(0, 0.105, 0))
	T._timber(top, Vector3(0.32, 0.016, 0.036), 0.004, dark.lightened(0.08), Vector3(0, 0.0125, 0.02))
	for s: float in [-1.0, 1.0]:
		TP._part(b, T._tube([Vector3(s * 0.12, 0.158, -0.11), Vector3(s * 0.12, 0.0055, -0.16)], 0.0085, 6), T._wood(dark), Vector3.ZERO)
	for k: int in 2:
		var y: float = [0.154, 0.076][k]
		var roll: float = [1.6, -1.2][k]
		T._card(top, 0.272, 0.063, _strip(k), Vector3(0, y, 0.0084), Vector3(0, 0, roll), 0.004)
		for x: float in [-0.127, 0.127]:
			T._screw(top, Vector3(x, y + x * roll * 0.0175 + 0.023, 0.0125), Vector3(90, 0, 0), 0.0042, T._brass())
	var punch := _group(b, Vector3(-0.005, 0.0088, 0.098), Vector3(-90, 0, 9))  # flat on the ground
	var chrome: Material = _chrome()
	TP._part(punch, T._slab([Vector2(-0.078, 0.005), Vector2(-0.024, 0.005), Vector2(-0.012, -0.004), Vector2(0.004, 0.006), Vector2(-0.004, 0.02), Vector2(-0.022, 0.023), Vector2(-0.066, 0.017), Vector2(-0.078, 0.012)], 0.014), chrome, Vector3.ZERO)
	TP._part(punch, T._slab([Vector2(-0.08, -0.012), Vector2(-0.026, -0.021), Vector2(-0.006, -0.018), Vector2(0.003, -0.006), Vector2(-0.01, 0.003), Vector2(-0.024, -0.003), Vector2(-0.08, -0.003)], 0.0125), chrome, Vector3.ZERO)
	TP._part(punch, ProcMesh.cyl(0.0052, 0.0052, 0.014, 10), T._brass(), Vector3(-0.067, 0.0, 0))
	for s: float in [-1.0, 1.0]:
		var grip: PackedVector3Array = T._curve([Vector3(-0.012, s * 0.012, 0), Vector3(0.024, s * 0.026, 0), Vector3(0.062, s * 0.034, 0), Vector3(0.104, s * 0.028, 0)], 5)
		TP._part(punch, T._tube(grip, 0.0062, 8), chrome, Vector3.ZERO)
		TP._part(punch, T._tube(grip.slice(6), 0.0084, 9), T._worn(T.RED, Color(0.3, 0.1, 0.08), 1, 0.6), Vector3.ZERO)
	TP._part(punch, T._tube(T._curve([Vector3(0.026, 0.024, 0), Vector3(0.05, 0.012, 0), Vector3(0.05, -0.012, 0), Vector3(0.026, -0.024, 0)], 4), 0.002, 6), _steel(), Vector3.ZERO)
	T._screw(punch, Vector3(-0.008, 0.0, 0.0068), Vector3(90, 0, 0), 0.0075)
	for k: int in 6:  # what fell out of the tickets
		TP._part(b, T._bev(Vector3(0.011, 0.0016, 0.009), 0.0006), T._worn(T.PAPER.lightened(0.1), T.PAPER.darkened(0.2), 1, 0.95), Vector3(-0.115 + 0.012 * sin(k * 2.2), 0.001, 0.07 + k * 0.013), Vector3(0, k * 67, 0))


## Four tickets in a row. Those with the fish are all alike: one is painted, and comes four times.
static func _strip(row: int) -> StandardMaterial3D:
	if row == 0:
		return T._pic("tickets0", 64, 60, func(p: Vector2) -> Color: return _tickets(Vector2(p.x * 0.25, p.y), 0), 0.9, Vector3(4, 1, 1))
	return T._pic("tickets1", 256, 60, _tickets.bind(1))


static func _tickets(p: Vector2, row: int) -> Color:
	var clear := Color(0, 0, 0, 0)
	var k: int = int(p.x * 4.0)
	var q := Vector2(fposmod(p.x * 4.0, 1.0) - 0.5, (p.y - 0.5) * 0.93)
	var side: float = 0.5 - absf(q.x)
	if side < 0.018 and fposmod(p.y * 9.0, 1.0) < 0.5:
		return clear  # where they tear
	if Vector2(side, q.y).length() < 0.075:
		return clear
	if row == 0:
		if Vector2((q.x + 0.04) * 0.6, q.y).length() < 0.085 or (q.x > 0.07 and q.x < 0.2 and absf(q.y) < (q.x - 0.07) * 0.85 + 0.012):
			return clear
	elif k < 3:
		var h := Vector2(q.x / 0.125, 0.2 - q.y / 0.125)
		if pow(h.length_squared() - 1.0, 3.0) - h.x * h.x * h.y * h.y * h.y < 0.0:
			return clear
	var c: Color = [Color(0.8, 0.56, 0.44), Color(0.87, 0.81, 0.66)][row]
	c = c.darkened(0.08 * absf(sin(p.x * 21.0 + p.y * 6.0)))
	var rim: float = maxf(absf(q.x) - 0.41, absf(q.y) - 0.38)
	if absf(rim) < 0.012 or (absf(q.y - 0.29 - 0.018 * sin(q.x * 42.0)) < 0.013 and rim < 0.0):
		return Color(0.2, 0.34, 0.42)
	return c


## A fiddle out of driftwood with strings of dried kelp: one is still in tune, two have gone soft. The bow
## leans on its neck.
static func _kelp_fiddle(b: Node3D) -> void:
	_stone(b, Vector3(0.17, 0.1, 0.12), 0.0, -0.045, 8)
	_stone(b, Vector3(0.06, 0.036, 0.05), -0.105, -0.02, 50)
	var f := _group(b, Vector3(0, 0.0064, 0.05), Vector3(-17, 0, 0))
	var right: Array = []
	for q: Vector2 in [Vector2(0.012, 0.0), Vector2(0.038, 0.005), Vector2(0.062, 0.021), Vector2(0.071, 0.046), Vector2(0.062, 0.074), Vector2(0.044, 0.098), Vector2(0.046, 0.122), Vector2(0.056, 0.148), Vector2(0.053, 0.172), Vector2(0.036, 0.191), Vector2(0.014, 0.199)]:
		right.append(Vector3(q.x, q.y, 0))
	var plate := PackedVector2Array()
	var ribs := PackedVector2Array()
	var side: PackedVector3Array = T._curve(right, 3)
	for k: int in side.size() * 2:
		var q: Vector3 = side[k] if k < side.size() else side[side.size() * 2 - 1 - k]
		var x: float = q.x if k < side.size() else -q.x
		plate.append(Vector2(x, q.y))
		ribs.append(Vector2(x * 0.94, 0.1 + (q.y - 0.1) * 0.965))
	var face := Color(0.64, 0.5, 0.34)
	TP._part(f, T._slab(plate, 0.005), T._wood(face), Vector3(0, 0, 0.019))
	TP._part(f, T._slab(plate, 0.005), T._wood(face.darkened(0.2)), Vector3(0, 0, -0.019))
	TP._part(f, T._slab(ribs, 0.034), T._wood(T.DRIFT.darkened(0.25)), Vector3.ZERO)
	var dark: Material = TP.mat(Color(0.07, 0.055, 0.045), 0.9)
	for s: float in [-1.0, 1.0]:
		TP._part(f, T._tube(T._curve([Vector3(s * 0.027, 0.121, 0.0205), Vector3(s * 0.0225, 0.114, 0.0205), Vector3(s * 0.0285, 0.093, 0.0205), Vector3(s * 0.033, 0.078, 0.0205), Vector3(s * 0.0285, 0.072, 0.0205)], 3), 0.0026, 6), dark, Vector3.ZERO)
	T._timber(f, Vector3(0.024, 0.2, 0.018), 0.006, T.DRIFT.darkened(0.15), Vector3(0, 0.285, 0.014))
	T._timber(f, Vector3(0.026, 0.205, 0.007), 0.003, Color(0.22, 0.17, 0.13), Vector3(0, 0.247, 0.0265))
	# The scroll, bent from one root.
	var curl := PackedVector3Array([Vector3(0, 0.372, 0.013)])
	var thick := PackedFloat32Array([0.0115])
	for k: int in 19:
		var a: float = lerpf(PI * 1.06, PI * 1.06 - TAU * 1.35, k / 18.0)
		var r: float = lerpf(0.0215, 0.005, k / 18.0)
		curl.append(Vector3(0, 0.403 + r * sin(a), 0.019 + r * cos(a)))
		thick.append(lerpf(0.011, 0.006, k / 18.0))
	TP._part(f, T._tube(curl, thick, 9), T._wood(T.DRIFT.darkened(0.15)), Vector3.ZERO)
	var weed: Material = T._worn(KELP, Color(0.2, 0.14, 0.05), 1, 0.4, 0.0, 9.0)
	for k: int in 3:
		var y: float = 0.348 + k * 0.012
		var s: float = [1.0, -1.0, 1.0][k]
		TP._part(f, T._tube([Vector3(-s * 0.016, y, 0.015), Vector3(s * 0.034, y, 0.015)], 0.0032, 7), dark, Vector3.ZERO)
		T._lump(f, Vector3(0.007, 0.014, 0.014), dark, Vector3(s * 0.037, y, 0.015), Vector3.ZERO, 8)
	var cork: Material = T._worn(Color(0.68, 0.49, 0.31), Color(0.36, 0.23, 0.14), 2, 0.97, 0.0, 12.0)
	TP._part(f, T._bev(Vector3(0.042, 0.007, 0.02), 0.002), cork, Vector3(0, 0.082, 0.031))
	TP._part(f, T._bev(Vector3(0.024, 0.042, 0.005), 0.002), T._worn(Color(0.36, 0.2, 0.12), Color(0.55, 0.38, 0.25), 1, 0.6), Vector3(0, 0.03, 0.0235))
	for k: int in 3:
		var x: float = (k - 1) * 0.008
		var soft: float = [1.0, 0.0, 0.7][k]
		var way: PackedVector3Array = T._curve([Vector3(x * 0.7, 0.05, 0.027), Vector3(x * 1.3, 0.082, 0.0425), Vector3(x * 1.2 - soft * 0.009, 0.16, 0.04 + soft * 0.004), Vector3(x + soft * 0.006, 0.26, 0.0365 + soft * 0.003), Vector3(x * 0.8, 0.35, 0.0315), Vector3(x * 0.8, 0.35 + k * 0.012, 0.02)], 4)
		TP._part(f, T._tube(way, 0.0024, 6, 0.5, Vector3.RIGHT), weed, Vector3.ZERO)
	TP._part(f, T._tube(T._curve([Vector3(0.007, 0.372, 0.022), Vector3(0.024, 0.384, 0.036), Vector3(0.044, 0.37, 0.042), Vector3(0.046, 0.346, 0.04), Vector3(0.036, 0.332, 0.04)], 4), 0.0022, 6, 0.5, Vector3.RIGHT), weed, Vector3.ZERO)
	var bow := _group(b, Vector3(0.142, 0.0046, 0.09), Vector3(-17, 0, 22))
	TP._part(bow, T._tube(T._curve([Vector3(0, 0, 0), Vector3(0.005, 0.12, 0), Vector3(0.005, 0.24, 0), Vector3(-0.003, 0.35, 0), Vector3(-0.012, 0.362, 0)], 4), 0.0044, 8), T._wood(Color(0.44, 0.3, 0.18)), Vector3.ZERO)
	TP._part(bow, T._bev(Vector3(0.016, 0.03, 0.01), 0.003), dark, Vector3(-0.007, 0.03, 0))
	TP._part(bow, T._tube([Vector3(-0.0135, 0.022, 0), Vector3(-0.011, 0.36, 0)], 0.0045, 6, 0.28, Vector3(0, 0, 1)), weed, Vector3.ZERO)


## The tern counter's hand counter on its old post, still at one, and the feather that was left with it.
static func _tern_counter(b: Node3D) -> void:
	T._timber(b, Vector3(0.1, 0.19, 0.1), 0.008, T.DRIFT.darkened(0.1), Vector3(0, 0.095, 0))
	T._timber(b, Vector3(0.14, 0.016, 0.13), 0.005, T.DRIFT.lightened(0.06), Vector3(0, 0.198, 0))
	_stone(b, Vector3(0.07, 0.05, 0.06), -0.066, 0.045, 20)
	_stone(b, Vector3(0.05, 0.034, 0.05), 0.07, 0.036, 70)
	_stone(b, Vector3(0.036, 0.022, 0.03), -0.018, 0.075, 0)
	for y: float in [0.05, 0.08, 0.11]:  # a mark for each spring they came
		TP._part(b, T._bev(Vector3(0.034, 0.0045, 0.002), 0.0008), TP.mat(Color(0.86, 0.86, 0.8), 0.7), Vector3(0.012, y, 0.0502), Vector3(0, 0, sin(y * 90.0) * 5.0))
	for at: Array in [[-0.045, 0.03, 0.028], [-0.052, -0.02, 0.018], [0.048, 0.046, 0.014]]:  # terns
		T._lump(b, Vector3(at[2], 0.0035, float(at[2]) * 1.25), TP.mat(Color(0.86, 0.86, 0.8), 0.7), Vector3(at[0], 0.2062, at[1]), Vector3(0, at[1] * 900.0, 0), 9)
	var chrome: Material = _chrome()
	var c := _group(b, Vector3(0, 0.2688, 0.008), Vector3(0, -10, 0))
	var case := _group(c, Vector3.ZERO, Vector3(90, 0, 0))  # its face, +y, looks to the front
	TP._part(case, T._turn([Vector2(0, -0.02), Vector2(0.05, -0.02), Vector2(0.056, -0.014), Vector2(0.056, 0.012), Vector2(0.051, 0.02), Vector2(0.046, 0.022), Vector2(0.042, 0.0185), Vector2(0, 0.0185)], 36), chrome, Vector3.ZERO)
	TP._part(c, T._bev(Vector3(0.05, 0.014, 0.03), 0.003), chrome, Vector3(0, -0.0555, 0))
	TP._part(c, T._bev(Vector3(0.076, 0.034, 0.006), 0.002), TP.mat(Color(0.05, 0.05, 0.055), 0.4), Vector3(0, 0.004, 0.019))
	T._card(c, 0.068, 0.026, T._pic("tally_one", 144, 55, _tally, 0.5), Vector3(0, 0.004, 0.0229))
	for y: float in [-0.027, 0.034]:
		T._screw(c, Vector3(0, y, 0.0182), Vector3(90, 0, 0), 0.0042)
	var steel: Material = _steel()
	TP._part(c, T._tube(T._curve([Vector3(-0.034, 0.046, 0), Vector3(-0.014, 0.066, 0), Vector3(0.014, 0.0715, 0), Vector3(0.04, 0.066, 0)], 4), 0.0058, 8), steel, Vector3.ZERO)
	TP._part(c, T._bev(Vector3(0.034, 0.007, 0.026), 0.003), steel, Vector3(0.036, 0.0725, 0), Vector3(0, 0, -13))
	TP._part(c, T._turn([Vector2(0, 0), Vector2(0.008, 0), Vector2(0.008, 0.007), Vector2(0.0135, 0.008), Vector2(0.0145, 0.011), Vector2(0.0145, 0.019), Vector2(0.012, 0.022), Vector2(0, 0.022)], 12), T._brass(), Vector3(0.054, -0.002, 0), Vector3(0, 0, -90))
	TP._part(c, ProcMesh.torus(0.0155, 0.0205, 20, 8), steel, Vector3(-0.0725, -0.008, 0), Vector3(90, 0, 0))
	# A tern's feather in a crack of the post, grey with a dark tip.
	var feather := _group(b, Vector3(0.052, 0.2, -0.035), Vector3(-9, 14, -15))
	TP._part(feather, T._sheet(4, 12, func(u: float, v: float) -> Vector3:
		var x: float = u * 2.0 - 1.0
		return Vector3(x * 0.0135 * pow(sin(PI * clampf(0.04 + v * 0.93, 0.0, 1.0)), 0.55) + 0.022 * v * v, 0.018 + v * 0.125, 0.004 * absf(x) + 0.008 * v * v), 0.0012, func(uv: Vector2, _l: int) -> Color:
		return Color(0.83, 0.84, 0.85).lerp(Color(0.2, 0.21, 0.23), smoothstep(0.6, 0.92, uv.y) if uv.x > 0.45 else smoothstep(0.82, 0.98, uv.y)).darkened(0.06 * absf(sin(uv.y * 60.0)))), T._worn(Color(0.95, 0.95, 0.95), Color.WHITE, 0, 0.9), Vector3.ZERO)
	TP._part(feather, T._tube(T._curve([Vector3(0, -0.008, 0), Vector3(0.0005, 0.03, 0.001), Vector3(0.006, 0.085, 0.003), Vector3(0.019, 0.135, 0.0075)], 4), 0.0014, 5), T._worn(T.PAPER, T.PAPER.darkened(0.2), 0, 0.6), Vector3.ZERO)


## Four number wheels: 0 0 0 1.
static func _tally(p: Vector2) -> Color:
	var q := Vector2(fposmod(p.x * 4.0, 1.0), p.y * 1.53)
	var roll: float = 1.0 - pow(absf(p.y - 0.5) * 2.0, 3.0) * 0.7
	var i := Vector2((q - Vector2(0.22, 0.29)) / 0.95 * 5.0)
	if i.x >= 0.0 and i.y >= 0.0 and i.x < 3.0 and i.y < 5.0 and (ONE if int(p.x * 4.0) == 3 else NOUGHT)[int(i.y) * 3 + int(i.x)] == "1":
		return Color(0.88, 0.85, 0.76) * roll + Color(0, 0, 0, 1)
	return Color(0.1, 0.1, 0.11) * (roll if q.x > 0.05 and q.x < 0.95 else 0.3) + Color(0, 0, 0, 1)


## The cannery's last can: sealed, tied with twine, a tag with a heart on it, and only sea and sky on the
## label. The empty one beside it had a fish.
static func _sea_air_can(b: Node3D) -> void:
	var root := _group(b, Vector3(-0.04, 0, 0))
	for k: int in 3:
		T._timber(root, Vector3(0.26, 0.014, 0.05), 0.003, [T.DRIFT, T.DRIFT.lightened(0.07), T.DRIFT.darkened(0.08)][k], Vector3(0, 0.021, (k - 1) * 0.056), Vector3(0, [0.6, -0.5, 0.3][k], 0))
	for s: float in [-1.0, 1.0]:
		T._timber(root, Vector3(0.022, 0.014, 0.17), 0.003, T.DRIFT.darkened(0.2), Vector3(s * 0.1, 0.007, 0))
	var tin: Material = T._worn(Color(0.68, 0.67, 0.62), Color(0.42, 0.33, 0.2), 1, 0.32, 0.72, 6.0)
	var can := _group(root, Vector3(-0.02, 0.028, -0.006), Vector3(0, 0, 0))
	TP._part(can, T._turn([Vector2(0, 0.003), Vector2(0.056, 0.003), Vector2(0.0575, 0.0), Vector2(0.0605, 0.0), Vector2(0.0617, 0.003), Vector2(0.0605, 0.007), Vector2(0.0585, 0.009), Vector2(0.0585, 0.014)], 36), tin, Vector3.ZERO)
	TP._part(can, T._turn([Vector2(0.0585, 0.126), Vector2(0.0585, 0.131), Vector2(0.0605, 0.133), Vector2(0.0617, 0.137), Vector2(0.0605, 0.14), Vector2(0.0575, 0.14), Vector2(0.056, 0.1365), Vector2(0.046, 0.136), Vector2(0.044, 0.137), Vector2(0, 0.137)], 36), tin, Vector3.ZERO)
	TP._part(can, T._turn([Vector2(0.0589, 0.012), Vector2(0.0589, 0.128)], 36), T._pic("sea_air", 176, 110, _sea_label, 0.7, Vector3(2, 1.0 / 0.116, 1)), Vector3.ZERO)
	var steel: Material = _steel()  # the key to open it is on the lid, still there
	TP._part(can, T._tube([Vector3(0.012, 0.1395, -0.03), Vector3(-0.004, 0.1395, 0.012)], 0.0026, 7), steel, Vector3.ZERO)
	TP._part(can, ProcMesh.torus(0.0075, 0.0122, 18, 7), steel, Vector3(-0.0085, 0.1395, 0.0235))
	var twine: Material = T._cloth(T.TWINE)
	TP._part(can, ProcMesh.torus(0.0582, 0.0618, 36, 6), twine, Vector3(0, 0.112, 0))
	T._lump(can, Vector3(0.011, 0.01, 0.009), twine, Vector3(0.034, 0.112, 0.05), Vector3.ZERO, 8)
	TP._part(can, T._tube(T._curve([Vector3(0.034, 0.112, 0.051), Vector3(0.038, 0.096, 0.052), Vector3(0.037, 0.079, 0.0512)], 4), 0.0016, 5), twine, Vector3.ZERO)
	T._card(can, 0.036, 0.05, T._pic("heart_tag", 60, 84, _heart_tag), Vector3(0.0365, 0.056, 0.0508), Vector3(-2, 36, 4))
	var empty := _group(root, Vector3(0.214, 0.0347, -0.012), Vector3(0, 50, 90))  # on its side, open to the front
	TP._part(empty, T._turn([Vector2(0, 0.002), Vector2(0.032, 0.002), Vector2(0.034, 0.0), Vector2(0.0347, 0.003), Vector2(0.0337, 0.006), Vector2(0.0337, 0.066), Vector2(0.0347, 0.068), Vector2(0.0335, 0.07), Vector2(0.032, 0.066), Vector2(0.032, 0.006), Vector2(0, 0.005)], 28), tin, Vector3.ZERO)
	TP._part(empty, T._turn([Vector2(0.0342, 0.011), Vector2(0.0342, 0.06)], 28), T._pic("old_fish", 56, 40, _old_fish, 0.8, Vector3(3, 1.0 / 0.049, 1)), Vector3.ZERO)
	TP._part(root, T._turn([Vector2(0, 0), Vector2(0.03, 0), Vector2(0.031, 0.0012), Vector2(0.03, 0.002), Vector2(0, 0.002)], 24), tin, Vector3(0.122, 0.0002, 0.1), Vector3(0, 0, 0))


## The label goes twice round the can: x runs from right to left in front, y upwards.
static func _sea_label(p: Vector2) -> Color:
	var q := Vector2((0.5 - p.x) * 0.185, p.y * 0.116)  # metres
	if q.y < 0.006 or q.y > 0.11:
		return T.RED.lightened(0.05)
	if q.y < 0.0085 or q.y > 0.1075:
		return T.PAPER
	var c: Color = Color(0.83, 0.86, 0.8).lerp(Color(0.5, 0.68, 0.72), smoothstep(0.03, 0.11, q.y))
	for k: int in 3:  # three rows of waves
		var top: float = 0.047 - k * 0.0125 + 0.0028 * sin(p.x * TAU * (5.0 + k) + k * 1.7)
		if q.y < top:
			c = [Color(0.36, 0.58, 0.58), Color(0.23, 0.46, 0.5), Color(0.14, 0.33, 0.4)][k]
			if q.y > top - 0.0018:
				c = Color(0.87, 0.89, 0.83)
	if q.y > 0.0495:
		if q.distance_to(Vector2(-0.026, 0.074)) < 0.013:
			return Color(0.87, 0.52, 0.2)
		for gull: Vector2 in [Vector2(0.006, 0.088), Vector2(-0.004, 0.096), Vector2(-0.05, 0.092)]:
			var g: Vector2 = q - gull
			if absf(g.x) < 0.0062 and absf(g.y - 0.0022 * sin(absf(g.x) / 0.0062 * PI) - 0.001) < 0.0008:
				return T.INK
	return c


static func _heart_tag(p: Vector2) -> Color:
	var q := Vector2(p.x - 0.5, (p.y - 0.5) * 1.4)
	if absf(q.x) + maxf(-q.y - 0.4, 0.0) * 1.3 > 0.5 or q.distance_to(Vector2(0, -0.56)) < 0.05:
		return Color(0, 0, 0, 0)
	var h := Vector2(q.x / 0.24, 0.3 - q.y / 0.24)
	if pow(h.length_squared() - 1.0, 3.0) - h.x * h.x * h.y * h.y * h.y < 0.0:
		return T.RED
	return Color(0.84, 0.77, 0.6).darkened(0.08 * absf(sin(q.x * 9.0 + q.y * 7.0)))


static func _old_fish(p: Vector2) -> Color:
	var q := Vector2((p.x - 0.5) * 0.0717, (p.y - 0.5) * 0.049)
	if Vector2(q.x * 0.5, q.y).length() < 0.0085 or (q.x > 0.012 and q.x < 0.026 and absf(q.y) < (q.x - 0.012) * 0.8 + 0.001):
		return Color(0.84, 0.78, 0.62)
	return Color(0.2, 0.38, 0.42).darkened(0.12 * absf(sin(p.x * TAU + p.y * 4.0)))


## The cook's lantern on a piece of Far Rig's rail, and the soup spoon beside it. It has been out for a while.
static func _rail_lantern(b: Node3D) -> void:
	var paint: Material = T._worn(Color(0.74, 0.34, 0.14), T.RUST, 2, 0.5, 0.2)
	var iron: Material = T._worn(TP.GRAPHITE, T.RUST, 2, 0.6, 0.4)
	for s: float in [-1.0, 1.0]:
		TP._part(b, T._tube([Vector3(s * 0.165, 0.008, 0), Vector3(s * 0.165, 0.43, 0)], 0.0115, 12), paint, Vector3.ZERO)
		TP._part(b, T._bev(Vector3(0.072, 0.012, 0.072), 0.003), iron, Vector3(s * 0.165, 0.006, 0))
		TP._part(b, T._turn([Vector2(0.018, 0.012), Vector2(0.018, 0.018), Vector2(0.0115, 0.026)], 14), iron, Vector3(s * 0.165, 0, 0))
		T._lump(b, Vector3(0.036, 0.034, 0.034), paint, Vector3(s * 0.165, 0.43, 0), Vector3.ZERO, 12)
		T._lump(b, Vector3(0.02, 0.028, 0.028), paint, Vector3(s * 0.205, 0.43, 0), Vector3.ZERO, 12)
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			T._screw(b, Vector3(s * 0.165 + k.x * 0.027, 0.0118, k.y * 0.027), Vector3.ZERO, 0.0052)
	TP._part(b, T._tube([Vector3(-0.205, 0.43, 0), Vector3(0.205, 0.43, 0)], 0.0125, 12), paint, Vector3.ZERO)
	var l := _group(b, Vector3(-0.035, 0.074, 0), Vector3(0, 24, 0))
	var enamel: Material = T._worn(Color(0.18, 0.37, 0.38), Color(0.09, 0.085, 0.085), 1, 0.28)
	var steel: Material = _steel()
	TP._part(l, T._turn([Vector2(0, 0.002), Vector2(0.058, 0.002), Vector2(0.061, 0.0), Vector2(0.066, 0.004), Vector2(0.068, 0.02), Vector2(0.066, 0.034), Vector2(0.052, 0.045), Vector2(0.031, 0.05), Vector2(0.03, 0.057)], 32), enamel, Vector3.ZERO)
	TP._part(l, T._turn([Vector2(0.011, 0.0), Vector2(0.011, 0.007), Vector2(0.008, 0.01), Vector2(0, 0.01)], 12), T._brass(), Vector3(0.026, 0.044, 0.038), Vector3(32, 0, -20))
	TP._part(l, T._turn([Vector2(0.03, 0.055), Vector2(0.035, 0.058), Vector2(0.035, 0.069), Vector2(0.027, 0.075), Vector2(0.013, 0.082), Vector2(0, 0.082)], 24), T._brass(2), Vector3.ZERO)
	TP._part(l, T._bev(Vector3(0.014, 0.012, 0.0032), 0.001), TP.mat(Color(0.09, 0.08, 0.07), 0.95), Vector3(0, 0.086, 0))
	TP._part(l, T._turn([Vector2(0.029, 0.07), Vector2(0.037, 0.086), Vector2(0.0435, 0.11), Vector2(0.0425, 0.135), Vector2(0.034, 0.16), Vector2(0.028, 0.173)], 28), Mats.glass(Color(0.74, 0.84, 0.8, 0.26), 0.05), Vector3.ZERO)
	TP._part(l, T._turn([Vector2(0.027, 0.17), Vector2(0.036, 0.171), Vector2(0.037, 0.179), Vector2(0.03, 0.183), Vector2(0.03, 0.199), Vector2(0.043, 0.203), Vector2(0.0445, 0.208), Vector2(0.031, 0.221), Vector2(0.014, 0.228), Vector2(0, 0.229)], 28), enamel, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		TP._part(l, T._tube(T._curve([Vector3(s * 0.054, 0.038, 0), Vector3(s * 0.069, 0.058, 0), Vector3(s * 0.074, 0.12, 0), Vector3(s * 0.066, 0.178, 0), Vector3(s * 0.034, 0.206, 0)], 5), 0.0056, 8), enamel, Vector3.ZERO)
		T._lump(l, Vector3(0.012, 0.012, 0.012), steel, Vector3(s * 0.0735, 0.168, 0), Vector3.ZERO, 8)
	for ring: Vector2 in [Vector2(0.1, 0.0475), Vector2(0.142, 0.0455)]:
		TP._part(l, ProcMesh.torus(ring.y - 0.0014, ring.y + 0.0014, 30, 6), steel, Vector3(0, ring.x, 0))
	TP._part(l, T._tube(T._curve([Vector3(-0.0745, 0.168, 0), Vector3(-0.068, 0.23, 0), Vector3(-0.038, 0.287, 0), Vector3(0, 0.304, 0), Vector3(0.038, 0.287, 0), Vector3(0.068, 0.23, 0), Vector3(0.0745, 0.168, 0)], 5), 0.0027, 7), steel, Vector3.ZERO)
	TP._part(b, T._tube(T._curve([Vector3(-0.035, 0.388, 0.009), Vector3(-0.035, 0.375, 0.006), Vector3(-0.035, 0.3715, -0.005), Vector3(-0.035, 0.382, -0.014), Vector3(-0.035, 0.42, -0.0175), Vector3(-0.035, 0.441, -0.0115), Vector3(-0.035, 0.446, 0), Vector3(-0.035, 0.441, 0.0115), Vector3(-0.035, 0.426, 0.0175)], 4), 0.003, 7), steel, Vector3.ZERO)
	# The spoon the soup was stirred with.
	var twine: Material = T._cloth(T.TWINE)
	TP._part(b, ProcMesh.torus(0.0122, 0.0158, 18, 6), twine, Vector3(0.092, 0.43, 0), Vector3(0, 0, 90))
	TP._part(b, T._tube([Vector3(0.092, 0.417, 0.004), Vector3(0.092, 0.384, 0.002)], 0.0017, 5), twine, Vector3.ZERO)
	TP._part(b, T._tube(T._curve([Vector3(0.092, 0.39, 0.002), Vector3(0.092, 0.32, 0.0), Vector3(0.093, 0.262, 0.002)], 4), 0.0042, 8, 0.55, Vector3.RIGHT), steel, Vector3.ZERO)
	TP._part(b, T._sheet(8, 8, func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		q = Vector2(q.x * sqrt(1.0 - q.y * q.y * 0.5), q.y * sqrt(1.0 - q.x * q.x * 0.5))  # a square pulled into a disc
		return Vector3(0.093 + q.x * 0.0185, 0.24 - q.y * 0.026, 0.004 - 0.01 * (1.0 - q.length_squared())), 0.002), steel, Vector3.ZERO)
