extends RefCounted
## The things that lie at Tidewell's later bases (data/planets/tidewell/treasures.json "kind"), one to a base
## (the second one of a base is in tidewell_more.gd), Ruth's three keepsakes (data/treasures.json) and the planet's pearl: small models built from
## plain shapes in the game's palette, like story/treasure_props.gd. The origin is on the ground,
## the front faces +z.

const TP := preload("res://story/treasure_props.gd")

const HEIGHTS: Dictionary = {
	"keeper_log": 0.19, "oil_can": 0.36, "headset": 0.27, "tidewell_pearl": 0.4,
	"borrowed_teapot": 0.26, "diving_mask": 0.42, "bell_cosy": 0.42, "growing_stick": 0.52,
	"half_tuba": 0.47, "kelp_forecast": 0.44, "tern_hat": 0.32, "mouse_bed": 0.11, "bottled_rig": 0.18,
}
const PAPER := Color(0.87, 0.82, 0.7)
const RUST := Color(0.33, 0.18, 0.1)
const STEEL := Color(0.52, 0.53, 0.52)
const RED := Color(0.6, 0.17, 0.11)
const GREEN := Color(0.25, 0.42, 0.25)
const DRIFT := Color(0.5, 0.44, 0.36)  # grey driftwood
const TWINE := Color(0.6, 0.5, 0.34)
const INK := Color(0.17, 0.19, 0.24)
const DIGITS: Dictionary = {7: "111001010010010", 8: "111101111101111", 9: "111101111001111"}  # 3 by 5

static var _mats: Dictionary = {}
static var _pics: Dictionary = {}


## Builds `kind` into `b`. False if it is not one of Tidewell's.
static func build(kind: String, b: Node3D) -> bool:
	match kind:
		"keeper_log": _keeper_log(b)
		"oil_can": _oil_can(b)
		"headset":
			var turned := Node3D.new()  # so that the tape shows from the front
			turned.rotation_degrees.y = -30.0
			b.add_child(turned)
			_headset(turned)
		"tidewell_pearl": _pearl(b)
		"borrowed_teapot": _teapot(b)
		"diving_mask": _diving_mask(b)
		"bell_cosy": _bell_cosy(b)
		"growing_stick": _growing_stick(b)
		"half_tuba": _half_tuba(b)
		"kelp_forecast": _kelp_forecast(b)
		"tern_hat": _tern_hat(b)
		"mouse_bed": _mouse_bed(b)
		"bottled_rig": _bottled_rig(b)
		_: return _more().call("build", kind, b)
	_settle(b)
	return true


## The second thing at bases 4 to 11. (load: it uses this file.)
static func _more() -> GDScript:
	return load("res://story/things/tidewell_more.gd")


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float(HEIGHTS[kind]) if HEIGHTS.has(kind) else float(_more().call("height", kind))


# --- Shapes ------------------------------------------------------------------------------------

## Collects points and faces; a face turns itself to the side its normals point to.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var i := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, uv: Vector2 = Vector2.ZERO, col: Color = Color.WHITE) -> int:
		v.append(p)
		n.append(nn)
		t.append(uv)
		c.append(col)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		if (v[b] - v[a]).cross(v[d] - v[a]).dot(n[a] + n[b] + n[d]) > 0.0:
			i.append_array([a, d, b])
		else:
			i.append_array([a, b, d])

	func quad(a: int, b: int, d: int, e: int) -> void:
		tri(a, b, d)
		tri(a, d, e)

	func done() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = t
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


## A box with narrow rounded edges.
static func _bev(size: Vector3, r: float = 0.004) -> ArrayMesh:
	var g := Geo.new()
	var h: Vector3 = size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.95)
	var at: Dictionary = {}
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var s := Vector3(sx, sy, sz)
				for ax: int in 3:
					var nn := Vector3.ZERO
					nn[ax] = s[ax]
					var p: Vector3 = s * (h - Vector3.ONE * r)
					p[ax] = s[ax] * h[ax]
					at[[sx, sy, sz, ax]] = g.vert(p, nn)
				g.tri(at[[sx, sy, sz, 0]], at[[sx, sy, sz, 1]], at[[sx, sy, sz, 2]])
	for ax: int in 3:
		for s: int in [-1, 1]:
			var q: Array = []
			for k: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var e: Array = [0, 0, 0, ax]
				e[ax] = s
				e[(ax + 1) % 3] = k.x
				e[(ax + 2) % 3] = k.y
				q.append(at[e])
			g.quad(q[0], q[1], q[2], q[3])
			for s2: int in [-1, 1]:  # the edge shared with the next axis
				var ends: Array = []
				for s3: int in [-1, 1]:
					var e2: Array = [0, 0, 0, ax]
					e2[ax] = s
					e2[(ax + 1) % 3] = s2
					e2[(ax + 2) % 3] = s3
					ends.append(at[e2])
					var e3: Array = e2.duplicate()
					e3[3] = (ax + 1) % 3
					ends.append(at[e3])
				g.quad(ends[0], ends[1], ends[3], ends[2])
	return g.done()


## A profile (how far out, how high; going up outside, down inside) carried round an outline. An
## empty outline is a circle, so this is also a lathe. warp bends each point.
static func _turn(profile: PackedVector2Array, seg: int = 24, outline: PackedVector2Array = [], warp: Callable = Callable(), tint: Callable = Callable()) -> ArrayMesh:
	var g := Geo.new()
	var pts := PackedVector2Array()
	var dirs := PackedVector2Array()
	if outline.is_empty():
		for k: int in seg:
			pts.append(Vector2.ZERO)
			dirs.append(Vector2.from_angle(TAU * k / seg))
	else:
		seg = outline.size()
		for k: int in seg:
			var d: Vector2 = (outline[(k + 1) % seg] - outline[k - 1 if k > 0 else seg - 1]).normalized()
			pts.append(outline[k])
			dirs.append(Vector2(d.y, -d.x))
		if dirs[0].dot(outline[0]) < 0.0:
			for k: int in seg:
				dirs[k] = -dirs[k]
	var along: float = 0.0
	for j: int in profile.size() - 1:
		var a: Vector2 = profile[j]
		var e: Vector2 = profile[j + 1]
		var n0: Vector2 = _out(a, e)
		var na: Vector2 = n0
		var ne: Vector2 = n0
		if j > 0 and n0.dot(_out(profile[j - 1], a)) > 0.62:
			na = (n0 + _out(profile[j - 1], a)).normalized()
		if j < profile.size() - 2 and n0.dot(_out(e, profile[j + 2])) > 0.62:
			ne = (n0 + _out(e, profile[j + 2])).normalized()
		var first: int = g.v.size()
		for k: int in seg + 1:
			var o: Vector2 = pts[k % seg]
			var d: Vector2 = dirs[k % seg]
			for q: Array in [[a, na, along], [e, ne, along + a.distance_to(e)]]:
				var p := Vector3(o.x + d.x * q[0].x, q[0].y, o.y + d.y * q[0].x)
				var nn := Vector3(d.x * q[1].x, q[1].y, d.y * q[1].x)
				var col: Color = tint.call(p) if tint.is_valid() else Color.WHITE
				g.vert(warp.call(p) if warp.is_valid() else p, nn, Vector2(float(k) / seg, q[2]), col)
		for k: int in seg:
			var f: int = first + k * 2
			g.quad(f, f + 2, f + 3, f + 1)
		along += a.distance_to(e)
	return g.done()


static func _out(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(b.y - a.y, a.x - b.x).normalized()


## A rope, wire or strap along a path. r is one radius or one for each point; flat squeezes it.
static func _tube(path: PackedVector3Array, r: Variant, seg: int = 8, flat: float = 1.0, side: Vector3 = Vector3.ZERO, tint: Callable = Callable()) -> ArrayMesh:
	var g := Geo.new()
	var count: int = path.size()
	var x := Vector3.ZERO
	var long: float = 0.0
	for j: int in count:
		var dir: Vector3 = (path[mini(j + 1, count - 1)] - path[maxi(j - 1, 0)]).normalized()
		if side != Vector3.ZERO:
			x = side
		elif x == Vector3.ZERO:
			x = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		x = (x - dir * x.dot(dir)).normalized()
		var y: Vector3 = dir.cross(x)
		var rad: float = r if r is float else r[j]
		var slope: float = 0.0
		if not r is float and j > 0:
			slope = (r[j] - r[j - 1]) / maxf(path[j].distance_to(path[j - 1]), 0.0001)
		if j > 0:
			long += path[j].distance_to(path[j - 1])
		for k: int in seg + 1:
			var a: float = TAU * k / seg
			var p: Vector3 = path[j] + (x * cos(a) + y * sin(a) * flat) * rad
			var nn: Vector3 = ((x * cos(a) * flat + y * sin(a)).normalized() - dir * slope).normalized()
			g.vert(p, nn, Vector2(float(k) / seg, long), tint.call(p) if tint.is_valid() else Color.WHITE)
	for j: int in count - 1:
		for k: int in seg:
			var f: int = j * (seg + 1) + k
			g.quad(f, f + 1, f + seg + 2, f + seg + 1)
	for end: int in [0, count - 1]:
		var nn: Vector3 = (path[0] - path[1]).normalized() if end == 0 else (path[end] - path[end - 1]).normalized()
		var mid: int = g.vert(path[end], nn)
		var ring: Array = []
		for k: int in seg:
			ring.append(g.vert(g.v[end * (seg + 1) + k], nn))
		for k: int in seg:
			g.tri(mid, ring[k], ring[(k + 1) % seg])
	return g.done()


## A bent sheet: f(u, v) gives its points, u and v from 0 to 1. thick gives it a back and edges;
## only = 0 or 1 makes just the front or just the back.
static func _sheet(nu: int, nv: int, f: Callable, thick: float = 0.002, tint: Callable = Callable(), only: int = -1) -> ArrayMesh:
	var g := Geo.new()
	var p: Array[PackedVector3Array] = []
	for j: int in nv + 1:
		var row := PackedVector3Array()
		for k: int in nu + 1:
			row.append(f.call(float(k) / nu, float(j) / nv))
		p.append(row)
	for layer: int in 2:
		for j: int in nv + 1:
			for k: int in nu + 1:
				var du: Vector3 = p[j][mini(k + 1, nu)] - p[j][maxi(k - 1, 0)]
				var dv: Vector3 = p[mini(j + 1, nv)][k] - p[maxi(j - 1, 0)][k]
				var nn: Vector3 = dv.cross(du).normalized() * (1.0 if layer == 0 else -1.0)
				if nn == Vector3.ZERO:
					nn = Vector3.UP
				var uv := Vector2(float(k) / nu, float(j) / nv)
				g.vert(p[j][k] + nn * thick * 0.5, nn, uv, tint.call(uv, layer) if tint.is_valid() else Color.WHITE)
	var w: int = nu + 1
	var back: int = w * (nv + 1)
	for j: int in nv:
		for k: int in nu:
			var a: int = j * w + k
			if only != 1:
				g.quad(a, a + 1, a + w + 1, a + w)
			if only != 0:
				g.quad(back + a, back + a + 1, back + a + w + 1, back + a + w)
	if only >= 0:
		return g.done()
	var rim: Array = []
	for k: int in nu: rim.append(k)
	for j: int in nv: rim.append(j * w + nu)
	for k: int in nu: rim.append(nv * w + nu - k)
	for j: int in nv: rim.append((nv - j) * w)
	var mid: Vector3 = p[nv / 2][nu / 2]
	for k: int in rim.size():
		var a: int = rim[k]
		var e: int = rim[(k + 1) % rim.size()]
		var out: Vector3 = (g.v[e] - g.v[a]).cross(g.n[a]).normalized()
		if out.dot(g.v[a] - mid) < 0.0:
			out = -out
		g.quad(g.vert(g.v[a], out, g.t[a], g.c[a]), g.vert(g.v[e], out, g.t[e], g.c[e]), g.vert(g.v[back + e], out, g.t[e], g.c[back + e]), g.vert(g.v[back + a], out, g.t[a], g.c[back + a]))
	return g.done()


## A smooth line through the points, `per` steps between two of them.
static func _curve(pts: Array, per: int = 6) -> PackedVector3Array:
	var out := PackedVector3Array()
	for j: int in pts.size() - 1:
		for k: int in per:
			out.append((pts[j] as Vector3).cubic_interpolate(pts[j + 1], pts[maxi(j - 1, 0)], pts[mini(j + 2, pts.size() - 1)], float(k) / per))
	out.append(pts[-1])
	return out


static func _oval(w: float, h: float, square: float, seg: int = 32) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in seg:
		var a: float = TAU * k / seg
		out.append(Vector2(signf(cos(a)) * pow(absf(cos(a)), square) * w, signf(sin(a)) * pow(absf(sin(a)), square) * h))
	return out


## A sphere pulled into a pebble, pillow or potato.
static func _lump(b: Node3D, size: Vector3, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 14) -> MeshInstance3D:
	var mi := TP._part(b, ProcMesh.sphere(0.5, seg, seg / 2), m, pos, rot)
	mi.scale = size
	return mi


## A small flat picture facing +z.
static func _card(b: Node3D, w: float, h: float, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, curl: float = 0.0) -> MeshInstance3D:
	return TP._part(b, _sheet(6 if curl != 0.0 else 1, 1, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * w, (0.5 - v) * h, curl * pow(u * 2.0 - 1.0, 2.0)), 0.0015), m, pos, rot)


static func _screw(b: Node3D, pos: Vector3, rot: Vector3 = Vector3(90, 0, 0), r: float = 0.005, m: Material = null) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation_degrees = rot
	b.add_child(s)
	TP._part(s, _turn([Vector2(r, -0.001), Vector2(r * 0.9, r * 0.35), Vector2(r * 0.45, r * 0.6), Vector2(0, r * 0.65)], 10), m if m != null else _worn(STEEL, RUST, 1, 0.4, 0.7), Vector3.ZERO)
	TP._part(s, ProcMesh.box(Vector3(r * 1.5, r * 0.3, r * 0.28)), TP.mat(Color(0.08, 0.08, 0.08), 0.9), Vector3(0, r * 0.58, 0), Vector3(0, pos.x * 9000.0, 0))


## Sets everything down so that the lowest point is on the ground.
static func _settle(b: Node3D) -> void:
	var low: float = INF
	for c: Node in b.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var x: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != b:
			x = (up as Node3D).transform * x
			up = up.get_parent()
		for s: int in mi.mesh.get_surface_count():
			for p: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				low = minf(low, (x * p).y)
	for c: Node in b.get_children():
		(c as Node3D).position.y -= low


# --- Surfaces ----------------------------------------------------------------------------------

static func _noise(freq: float, seed_: int) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = 4
	return n.get_seamless_image(192, 192)


## Paint, enamel or metal with wear: blotches in its own colour and, where it is chipped, `under`.
## wear 0 = no chips, 1 = a few, 2 = many. scale = how often the pattern repeats in a metre.
static func _worn(col: Color, under: Color, wear: int = 1, rough: float = 0.5, metal: float = 0.0, scale: float = 5.0) -> StandardMaterial3D:
	var key: String = "%s%s%d_%.2f_%.2f_%.1f" % [col.to_html(), under.to_html(), wear, rough, metal, scale]
	if _mats.has(key):
		return _mats[key]
	if not _pics.has("blotch"):
		var im: Image = _noise(0.022, 4)
		im.adjust_bcs(1.0, 0.34, 1.0)  # around the middle, then up to near white
		im.adjust_bcs(1.45, 1.0, 1.0)
		im.generate_mipmaps()
		_pics["blotch"] = ImageTexture.create_from_image(im)
		for k: int in [1, 2]:
			var chips: Image = _noise(0.03, 11 + k)
			chips.adjust_bcs([0.0, 0.62, 0.72][k], 11.0, 1.0)
			chips.generate_mipmaps()
			_pics["chips%d" % k] = ImageTexture.create_from_image(chips)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _pics["blotch"]
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if wear > 0:
		var flat := Image.create(4, 4, false, Image.FORMAT_RGB8)
		flat.fill(under)
		m.detail_enabled = true
		m.detail_mask = _pics["chips%d" % wear]
		m.detail_albedo = ImageTexture.create_from_image(flat)
	_mats[key] = m
	return m


static func _cloth(col: Color) -> StandardMaterial3D:
	return _worn(col, col.darkened(0.25), 1, 0.95, 0.0, 7.0)


## Wood; the grain runs along the axis `along` (0 to 2) of the part.
static func _wood(col: Color = DRIFT, along: int = 1) -> StandardMaterial3D:
	var key: String = "wood%s%d" % [col.to_html(), along]
	if not _mats.has(key):
		var m: StandardMaterial3D = _worn(col.lightened(0.08), col.darkened(0.42), 2, 0.85, 0.0, 6.0).duplicate()
		var grain := Vector3.ONE * 17.0
		grain[along] = 1.3
		m.uv1_scale = grain
		_mats[key] = m
	return _mats[key]


## A piece of timber, its grain the long way.
static func _timber(b: Node3D, size: Vector3, r: float, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return TP._part(b, _bev(size, r), _wood(col, size.max_axis_index()), pos, rot)


static func _brass(wear: int = 1) -> StandardMaterial3D:
	return _worn(Color(0.72, 0.56, 0.3), Color(0.33, 0.3, 0.19), wear, 0.36, 0.75)


## A picture painted by f(point from 0 to 1) -> Color. Clear pixels are cut away.
static func _pic(key: String, w: int, h: int, f: Callable, rough: float = 0.9, stretch: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			im.set_pixel(x, y, f.call(Vector2((x + 0.5) / w, (y + 0.5) / h)))
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.albedo_color = Color(0.8, 0.8, 0.8)
	m.roughness = rough
	m.uv1_scale = stretch
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if im.detect_alpha() != Image.ALPHA_NONE:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	_mats[key] = m
	return m


## How far p is from the line a to b.
static func _ln(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _digit(p: Vector2, d: int, at: Vector2, size: float) -> bool:
	var q: Vector2 = (p - at) / size * 5.0
	if q.x < 0.0 or q.y < 0.0 or q.x >= 3.0 or q.y >= 5.0:
		return false
	return (DIGITS[d] as String)[int(q.y) * 3 + int(q.x)] == "1"


static func _knit() -> StandardMaterial3D:
	return _pic("knit", 24, 24, func(p: Vector2) -> Color:
		var x: float = absf(p.x - 0.5) * 2.0
		var lane: float = fposmod(p.y + x * 0.55, 1.0)
		var s: float = sin(lane * PI) * (0.45 + 0.55 * sin(clampf(x, 0.0, 1.0) * PI))
		return Color.WHITE.darkened(0.55 * (1.0 - s)), 0.98)


# --- Ruth's things -------------------------------------------------------------------------------

## Ruth's log lying open on a small sloped rest: one day written out, then ditto marks all the way.
static func _keeper_log(b: Node3D) -> void:
	var wood := Color(0.4, 0.28, 0.18)
	var top := Node3D.new()
	top.position = Vector3(0, 0.075, 0)
	top.rotation_degrees = Vector3(24, 0, 0)
	b.add_child(top)
	_timber(top, Vector3(0.44, 0.014, 0.29), 0.004, wood, Vector3.ZERO)
	_timber(top, Vector3(0.44, 0.03, 0.014), 0.004, wood, Vector3(0, 0.012, 0.146))
	for x: float in [-0.18, 0.18]:
		_timber(b, Vector3(0.022, 0.118, 0.03), 0.004, wood, Vector3(x, 0.059, -0.1))
		_timber(b, Vector3(0.022, 0.02, 0.24), 0.004, wood, Vector3(x, 0.01, 0.0))
		_screw(top, Vector3(x, 0.007, -0.125), Vector3.ZERO)
	var cloth: Material = _cloth(Color(0.17, 0.29, 0.33))
	var leather: Material = _worn(Color(0.36, 0.2, 0.12), Color(0.55, 0.38, 0.25), 1, 0.6)
	TP._part(top, _bev(Vector3(0.026, 0.008, 0.268), 0.003), leather, Vector3(0, 0.012, 0))
	for s: float in [-1.0, 1.0]:
		TP._part(top, _bev(Vector3(0.186, 0.007, 0.268), 0.003), cloth, Vector3(s * 0.103, 0.012, 0))
		for z: float in [-0.119, 0.119]:
			TP._part(top, _bev(Vector3(0.036, 0.0085, 0.032), 0.003), leather, Vector3(s * 0.18, 0.012, z))
		# The block of pages, then the open page on it.
		var swell: Callable = func(u: float) -> float: return 0.016 + 0.017 * sin(PI * pow(u, 0.55)) - 0.004 * u
		for layer: int in 3:
			var lift: float = 0.36 + 0.3 * layer
			TP._part(top, _sheet(10, 3, func(u: float, v: float) -> Vector3:
				return Vector3(s * (0.002 + u * (0.182 - layer * 0.004)), 0.014 + ((swell.call(u) as float) - 0.004) * lift, (v - 0.5) * (0.252 - layer * 0.003)), 0.004), _worn(PAPER.darkened(0.16 - layer * 0.04), PAPER.darkened(0.3), 1, 0.95), Vector3.ZERO)
		TP._part(top, _sheet(12, 4, func(u: float, v: float) -> Vector3:
			return Vector3((u if s > 0.0 else u - 1.0) * 0.17 + s * 0.002, 0.018 + (swell.call(u if s > 0.0 else 1.0 - u) as float), (v - 0.5) * 0.244), 0.001), _log_page(s > 0.0), Vector3.ZERO)
	# A ribbon out of the middle, over the edge of the rest.
	TP._part(top, _tube(_curve([Vector3(0.004, 0.034, -0.1), Vector3(0.003, 0.033, 0.06), Vector3(0.006, 0.036, 0.13), Vector3(0.014, 0.03, 0.156), Vector3(0.02, -0.004, 0.164), Vector3(0.026, -0.034, 0.158)], 4), 0.006, 6, 0.14, Vector3.RIGHT), _cloth(TP.ORANGE), Vector3.ZERO)
	_pencil(top, Vector3(0.1, 0.0415, 0.045), Vector3(90, 58, 0), 0.12)


static func _log_page(right: bool) -> StandardMaterial3D:
	return _pic("log_%s" % right, 112, 156, func(p: Vector2) -> Color:
		var c: Color = PAPER.darkened(0.12)
		c = c.darkened(0.16 * smoothstep(0.32, 0.5, absf(p.x - 0.5)) * absf(sin(p.y * 7.0 + p.x * 3.0)))
		if absf(p.distance_to(Vector2(0.7, 0.8)) - 0.17) < 0.014 and not right and p.x + p.y > 1.25:
			c = c.lerp(Color(0.45, 0.3, 0.16), 0.5)  # where the mug stood
		var row: float = p.y * 12.0
		if fposmod(row, 1.0) < 0.07 and p.y > 0.07:
			c = c.lerp(Color(0.25, 0.42, 0.55), 0.6)
		if absf(p.x - (0.1 if right else 0.9)) < 0.006:
			c = c.lerp(RED, 0.6)
		var r: int = int(row)
		if r < 1 or r > (6 if right else 10):
			return c
		var q := Vector2(p.x, (fposmod(row, 1.0) - 0.5) / 12.0)
		for k: int in 3:  # wind, rain, radio
			var m := Vector2(0.24 + k * 0.26, 0.0)
			var d: float = 1.0
			if r == 1 and not right:
				match k:
					0: d = minf(_ln(q, m + Vector2(-0.07, 0), m + Vector2(0.07, 0)), minf(_ln(q, m + Vector2(-0.07, 0), m + Vector2(-0.03, -0.022)), _ln(q, m + Vector2(-0.07, 0), m + Vector2(-0.03, 0.022))))
					1:
						for x: float in [-0.05, 0.0, 0.05]:
							d = minf(d, _ln(q, m + Vector2(x + 0.012, -0.022), m + Vector2(x - 0.012, 0.022)))
					2: d = minf(q.distance_to(m) - 0.006, minf(absf(q.distance_to(m) - 0.03), absf(q.distance_to(m) - 0.055)) if absf(q.y) < absf(q.x - m.x) * 0.8 else 1.0)
			else:
				var wob: float = 0.008 * sin(r * 5.0 + k * 2.0)
				for x: float in [-0.014, 0.014]:
					d = minf(d, _ln(q, m + Vector2(x + wob, -0.018), m + Vector2(x + wob - 0.004, 0.006)))
			if d < 0.0085:
				return INK
		return c)


static func _pencil(b: Node3D, pos: Vector3, rot: Vector3, length: float) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation_degrees = rot
	b.add_child(p)
	TP._part(p, _turn([Vector2(0, -length * 0.5), Vector2(0.0052, -length * 0.5), Vector2(0.0052, length * 0.32)], 6), _worn(TP.ORANGE.darkened(0.1), TP.WOOD, 1, 0.5), Vector3.ZERO)
	TP._part(p, _turn([Vector2(0.0052, length * 0.32), Vector2(0.0016, length * 0.46)], 6), _wood(Color(0.75, 0.58, 0.38)), Vector3.ZERO)
	TP._part(p, _turn([Vector2(0.0018, length * 0.455), Vector2(0, length * 0.5)], 6), TP.mat(INK, 0.6), Vector3.ZERO)


## The lamp's oil can: red paint worn to tin, a long braced spout, a rag on the handle and two
## tallies scratched on its plate, one for a week and two for a storm.
static func _oil_can(b: Node3D) -> void:
	var paint: Material = _worn(RED, Color(0.45, 0.43, 0.4), 2, 0.45, 0.25)
	var tin: Material = _worn(STEEL, RUST, 1, 0.38, 0.7)
	var dent: Callable = func(p: Vector3) -> Vector3:
		var d: float = p.distance_to(Vector3(0.075, 0.075, 0.075))
		return p * Vector3(1.0 - 0.13 * smoothstep(0.07, 0.0, d), 1.0, 1.0 - 0.13 * smoothstep(0.07, 0.0, d))
	TP._part(b, _turn([Vector2(0, 0.0), Vector2(0.104, 0.0), Vector2(0.108, 0.004), Vector2(0.108, 0.012), Vector2(0.103, 0.016)], 32), tin, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.103, 0.014), Vector2(0.101, 0.05), Vector2(0.097, 0.09), Vector2(0.091, 0.13), Vector2(0.088, 0.142)], 32, [], dent), paint, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.088, 0.141), Vector2(0.092, 0.144), Vector2(0.092, 0.15), Vector2(0.087, 0.153)], 32), tin, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.087, 0.152), Vector2(0.074, 0.182), Vector2(0.05, 0.205), Vector2(0.034, 0.213)], 32), paint, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.034, 0.211), Vector2(0.036, 0.217), Vector2(0.03, 0.222), Vector2(0.03, 0.236), Vector2(0.0, 0.236)], 24), tin, Vector3.ZERO)
	# The screw cap, on a chain so that it does not go over the side.
	var brass: Material = _brass()
	TP._part(b, _turn([Vector2(0.034, 0.232), Vector2(0.034, 0.25), Vector2(0.03, 0.255), Vector2(0.012, 0.257), Vector2(0.011, 0.268), Vector2(0.006, 0.272), Vector2(0, 0.272)], 12), brass, Vector3.ZERO)
	for k: int in 6:
		var t: float = k / 5.0
		var link := TP._part(b, ProcMesh.torus(0.0032, 0.0058, 8, 5), brass, Vector3(-0.034 - 0.034 * t, 0.243 - 0.05 * t - 0.018 * sin(t * PI), 0.022 + 0.018 * t), Vector3(90 * (k % 2), 35, 40))
		link.scale = Vector3(1.5, 1, 1)
	# The spout and its brace.
	var way: PackedVector3Array = _curve([Vector3(0.076, 0.115, 0), Vector3(0.125, 0.165, 0), Vector3(0.158, 0.235, 0), Vector3(0.186, 0.315, 0), Vector3(0.214, 0.338, 0)], 5)
	var radii := PackedFloat32Array()
	for k: int in way.size():
		radii.append(lerpf(0.02, 0.0065, pow(float(k) / (way.size() - 1), 0.7)))
	TP._part(b, _tube(way, radii, 12), tin, Vector3.ZERO)
	TP._part(b, _tube([way[-3], way[-1] + Vector3(0.002, 0.001, 0)], 0.0092, 12), brass, Vector3.ZERO)
	TP._part(b, _tube(_curve([Vector3(0.05, 0.203, 0), Vector3(0.1, 0.224, 0), Vector3(0.152, 0.235, 0)], 3), 0.004, 6), tin, Vector3.ZERO)
	# The handle, and Ruth's rag knotted on it.
	var grip: PackedVector3Array = _curve([Vector3(-0.07, 0.188, 0), Vector3(-0.115, 0.215, 0), Vector3(-0.158, 0.19, 0), Vector3(-0.16, 0.12, 0), Vector3(-0.128, 0.068, 0), Vector3(-0.094, 0.052, 0)], 5)
	TP._part(b, _tube(grip, 0.012, 8, 0.42, Vector3(0, 0, 1)), tin, Vector3.ZERO)
	for at: Vector3 in [Vector3(-0.0, 0.075, 0.1)]:
		var plate := Node3D.new()
		plate.position = at + Vector3(0, 0.005, -0.0005)
		plate.rotation_degrees = Vector3(-6, 0, 0)
		b.add_child(plate)
		TP._part(plate, _sheet(8, 1, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.085, (0.5 - v) * 0.052, -0.0095 * pow((u - 0.5) * 2.0, 2.0)), 0.003), _pic("oil_plate", 128, 80, _oil_plate, 0.45), Vector3(0, 0, 0.002))
		for x: float in [-0.037, 0.037]:
			_screw(plate, Vector3(x, 0, -0.004), Vector3(90, 0, 0), 0.0032, brass)
	var rag: Material = _cloth(Color(0.55, 0.56, 0.5))
	_lump(b, Vector3(0.042, 0.034, 0.042), rag, Vector3(-0.163, 0.158, 0.0), Vector3(0, 0, 14))
	for k: int in 2:
		var sway: float = [-1.0, 1.0][k]
		TP._part(b, _sheet(3, 6, func(u: float, v: float) -> Vector3:
			return Vector3(-0.17 - 0.03 * v + (u - 0.5) * (0.014 + 0.03 * v), 0.152 - (0.075 + 0.02 * k) * v, 0.012 * sway + 0.018 * v * sway + 0.007 * sin(u * 5.0 + v * 4.0)), 0.003), rag, Vector3.ZERO)


static func _oil_plate(p: Vector2) -> Color:
	var c := Color(0.68, 0.54, 0.31).darkened(0.12 * absf(sin(p.x * 9.0 + p.y * 4.0)))
	var q := Vector2(p.x * 1.6, p.y)
	if absf(p.x - 0.5) > 0.46 or absf(p.y - 0.5) > 0.42:
		return c.darkened(0.35)
	# A flame, one stroke; a wave, two strokes.
	var f: Vector2 = q - Vector2(0.4, 0.36)
	var drop: float = Vector2(f.x * (1.7 + maxf(-f.y, 0.0) * 9.0), f.y).length()
	var d: float = 1.0
	if drop < 0.15 and drop > 0.08:
		return INK
	for k: int in 3:
		d = minf(d, absf(q.y - 0.25 - k * 0.11 - 0.03 * sin(q.x * 32.0)) if absf(q.x - 1.18) < 0.2 else 1.0)
	d = minf(d, _ln(q, Vector2(0.42, 0.66), Vector2(0.39, 0.82)))
	d = minf(d, minf(_ln(q, Vector2(1.14, 0.66), Vector2(1.11, 0.82)), _ln(q, Vector2(1.26, 0.65), Vector2(1.23, 0.82))))
	return INK if d < 0.024 else c


## Ruth's headset standing on its ear pads: a stitched leather band, a mouthpiece on an arm, a coiled
## cord to a brass plug, and a 9 on a strip of tape.
static func _headset(b: Node3D) -> void:
	var black: Material = _worn(Color(0.13, 0.135, 0.14), Color(0.42, 0.42, 0.4), 1, 0.5, 0.2)
	var leather: Material = _worn(Color(0.38, 0.22, 0.13), Color(0.55, 0.38, 0.25), 1, 0.65)
	var steel: Material = _worn(STEEL, RUST, 1, 0.35, 0.75)
	for s: float in [-1.0, 1.0]:
		var cup := Node3D.new()
		cup.position = Vector3(s * 0.105, 0.062, 0)
		cup.rotation_degrees = Vector3(0, 0, -s * 84)
		b.add_child(cup)
		TP._part(cup, _turn([Vector2(0.054, -0.004), Vector2(0.058, 0.002), Vector2(0.057, 0.014), Vector2(0.047, 0.026), Vector2(0.04, 0.028), Vector2(0.038, 0.032), Vector2(0.02, 0.035), Vector2(0, 0.0355)], 28), black, Vector3.ZERO)
		TP._part(cup, _turn([Vector2(0.03, -0.026), Vector2(0.044, -0.031), Vector2(0.057, -0.026), Vector2(0.061, -0.015), Vector2(0.056, -0.004), Vector2(0.03, -0.003)], 28), leather, Vector3.ZERO)
		TP._part(cup, _turn([Vector2(0.0, -0.014), Vector2(0.034, -0.0135)], 20), TP.mat(Color(0.07, 0.07, 0.07), 0.98), Vector3.ZERO, Vector3(180, 0, 0))
		for k: int in 3:
			var a: float = TAU * k / 3.0 + 0.5
			_screw(cup, Vector3(cos(a) * 0.03, 0.0335, sin(a) * 0.03), Vector3.ZERO, 0.0038)
		# The fork that holds it.
		TP._part(b, _tube(_curve([Vector3(s * 0.112, 0.062, 0.062), Vector3(s * 0.122, 0.115, 0.05), Vector3(s * 0.127, 0.136, 0), Vector3(s * 0.122, 0.115, -0.05), Vector3(s * 0.112, 0.062, -0.062)], 4), 0.0036, 6), steel, Vector3.ZERO)
		TP._part(b, _bev(Vector3(0.014, 0.034, 0.024), 0.003), black, Vector3(s * 0.127, 0.146, 0), Vector3(0, 0, s * 6))
		_screw(b, Vector3(s * 0.1345, 0.148, 0), Vector3(0, 0, -s * 84), 0.0045)
	var band: Callable = func(a: float, r: float) -> Vector3: return Vector3(cos(a) * r * 0.128, 0.142 + sin(a) * r * 0.105, 0)
	for z: float in [-0.011, 0.011]:
		var wire := PackedVector3Array()
		for k: int in 21:
			wire.append((band.call(PI * k / 20.0, 1.0) as Vector3) + Vector3(0, 0, z))
		TP._part(b, _tube(wire, 0.003, 6), steel, Vector3.ZERO)
	TP._part(b, _sheet(16, 4, func(u: float, v: float) -> Vector3:
		var bulge: float = 1.0 + 0.03 * sin(v * PI)
		return (band.call(lerpf(PI * 0.8, PI * 0.2, u), bulge) as Vector3) + Vector3(0, 0, (v - 0.5) * 0.046), 0.013), leather, Vector3.ZERO)
	for z: float in [-0.018, 0.018]:
		for k: int in 12:
			var a: float = lerpf(PI * 0.78, PI * 0.22, k / 11.0)
			TP._part(b, _bev(Vector3(0.007, 0.002, 0.0022), 0.0008), _cloth(TWINE.lightened(0.25)), (band.call(a, 1.072) as Vector3) + Vector3(0, 0, z), Vector3(0, 0, rad_to_deg(a) - 90))
	# The mouthpiece.
	var arm: PackedVector3Array = _curve([Vector3(-0.137, 0.062, 0.01), Vector3(-0.142, 0.05, 0.06), Vector3(-0.118, 0.04, 0.118), Vector3(-0.07, 0.04, 0.148)], 5)
	TP._part(b, _tube(arm, 0.0036, 6), steel, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.0, -0.013), Vector2(0.015, -0.012), Vector2(0.018, -0.004), Vector2(0.018, 0.006), Vector2(0.02, 0.012), Vector2(0.017, 0.014), Vector2(0.0, 0.015)], 16), black, Vector3(-0.055, 0.041, 0.152), Vector3(20, 0, -80))
	# Tape with her channel on it.
	var tape := Node3D.new()
	tape.position = Vector3(0.1425, 0.0655, 0.0)
	tape.rotation_degrees = Vector3(-6, 90, 9)
	b.add_child(tape)
	_card(tape, 0.036, 0.046, _pic_nine(), Vector3.ZERO)
	# The cord: straight, a coil, straight, the plug.
	var cord: Array = [Vector3(0.112, 0.012, 0.02), Vector3(0.12, 0.006, 0.06), Vector3(0.09, 0.012, 0.1)]
	var line: PackedVector3Array = _curve(cord, 4)
	for k: int in 85:
		var t: float = k / 84.0
		var a2: float = t * TAU * 12.0
		var mid := Vector3(lerpf(0.09, -0.03, t), 0.0125, 0.105 + 0.075 * sin(t * PI * 0.75))
		line.append(mid + Vector3(sin(a2) * 0.002, cos(a2) * 0.0098, sin(a2) * 0.0098))
	line.append_array(_curve([Vector3(-0.045, 0.006, 0.17), Vector3(-0.07, 0.005, 0.19), Vector3(-0.105, 0.007, 0.185)], 3))
	TP._part(b, _tube(line, 0.0027, 5), black, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0, 0), Vector2(0.005, 0), Vector2(0.0075, 0.006), Vector2(0.0075, 0.03), Vector2(0.004, 0.032)], 12), black, Vector3(-0.1, 0.0076, 0.186), Vector3(0, 12, 90))
	TP._part(b, _turn([Vector2(0.004, 0), Vector2(0.004, 0.024), Vector2(0.0028, 0.026), Vector2(0.0042, 0.03), Vector2(0.0, 0.036)], 10), _brass(), Vector3(-0.131, 0.0076, 0.1795), Vector3(0, 12, 90))


static func _pic_nine() -> StandardMaterial3D:
	return _pic("nine", 48, 64, func(p: Vector2) -> Color:
		if _digit(p, 9, Vector2(0.26, 0.16), 0.7):
			return INK
		return PAPER.darkened(0.1 + 0.1 * absf(sin(p.y * 20.0 + p.x * 3.0))))


# --- What the others left ----------------------------------------------------------------------------

## The night shift's teapot: chipped blue enamel, a cork for a knob, a wire handle with a wooden grip,
## and a parcel tag with an envelope drawn on it, to say whose it is.
static func _teapot(b: Node3D) -> void:
	var blue: Material = _worn(Color(0.2, 0.36, 0.45), Color(0.09, 0.085, 0.085), 1, 0.22, 0.0, 5.0)
	var rim: Material = _worn(Color(0.8, 0.77, 0.68), Color(0.12, 0.1, 0.09), 1, 0.3)
	var steel: Material = _worn(STEEL, RUST, 1, 0.4, 0.7)
	TP._part(b, _turn([Vector2(0, 0.002), Vector2(0.07, 0.002), Vector2(0.074, 0.0), Vector2(0.077, 0.004), Vector2(0.075, 0.009)], 32), rim, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.074, 0.008), Vector2(0.094, 0.022), Vector2(0.108, 0.044), Vector2(0.112, 0.068), Vector2(0.106, 0.095), Vector2(0.09, 0.119), Vector2(0.068, 0.135), Vector2(0.06, 0.139)], 36), blue, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.06, 0.137), Vector2(0.064, 0.14), Vector2(0.064, 0.145), Vector2(0.058, 0.147)], 32), rim, Vector3.ZERO)
	var lid := Node3D.new()
	lid.position = Vector3(0.002, 0.145, 0)
	lid.rotation_degrees = Vector3(2, 0, -4)
	b.add_child(lid)
	TP._part(lid, _turn([Vector2(0.056, 0), Vector2(0.061, 0.001), Vector2(0.061, 0.005), Vector2(0.05, 0.014), Vector2(0.03, 0.023), Vector2(0.01, 0.027), Vector2(0, 0.027)], 32), blue, Vector3.ZERO)
	TP._part(lid, _turn([Vector2(0.009, 0.025), Vector2(0.0115, 0.028), Vector2(0.0145, 0.048), Vector2(0.013, 0.051), Vector2(0, 0.0515)], 14), _worn(Color(0.66, 0.48, 0.3), Color(0.36, 0.23, 0.14), 2, 0.95, 0.0, 14.0), Vector3.ZERO)
	# The spout.
	var way: PackedVector3Array = _curve([Vector3(0.088, 0.05, 0), Vector3(0.132, 0.062, 0), Vector3(0.152, 0.1, 0), Vector3(0.168, 0.137, 0), Vector3(0.188, 0.15, 0)], 5)
	var radii := PackedFloat32Array()
	for k: int in way.size():
		radii.append(lerpf(0.028, 0.0125, pow(float(k) / (way.size() - 1), 0.6)))
	TP._part(b, _tube(way, radii, 14), blue, Vector3.ZERO)
	var tip: Vector3 = way[-1]
	var aim: Vector3 = (tip - way[-2]).normalized()
	TP._part(b, _tube([tip - aim * 0.003, tip + aim * 0.002], 0.0142, 14), rim, Vector3.ZERO)
	TP._part(b, _tube([tip + aim * 0.0015, tip + aim * 0.0026], 0.0098, 12), TP.mat(Color(0.03, 0.03, 0.03), 0.95), Vector3.ZERO)
	# Handle.
	for s: float in [-1.0, 1.0]:
		TP._part(b, _tube(_curve([Vector3(s * 0.079, 0.121, 0), Vector3(s * 0.1, 0.142, 0), Vector3(s * 0.092, 0.196, 0), Vector3(s * 0.05, 0.232, 0), Vector3(s * 0.03, 0.236, 0)], 5), 0.0036, 7), steel, Vector3.ZERO)
		_lump(b, Vector3(0.024, 0.024, 0.02), steel, Vector3(s * 0.081, 0.123, 0))
	TP._part(b, _turn([Vector2(0, -0.043), Vector2(0.009, -0.043), Vector2(0.0125, -0.03), Vector2(0.0135, 0), Vector2(0.0125, 0.03), Vector2(0.009, 0.043), Vector2(0, 0.043)], 14), _wood(Color(0.45, 0.3, 0.18)), Vector3(0, 0.237, 0), Vector3(0, 0, 90))
	# The tag, hanging down the front from the handle.
	TP._part(b, _tube(_curve([Vector3(-0.086, 0.2, 0.004), Vector3(-0.082, 0.17, 0.05), Vector3(-0.066, 0.126, 0.093), Vector3(-0.058, 0.112, 0.103)], 5), 0.0016, 5), _cloth(TWINE), Vector3.ZERO)
	TP._part(b, _tube(_curve([Vector3(-0.083, 0.207, 0.006), Vector3(-0.094, 0.203, 0.006), Vector3(-0.095, 0.198, -0.005), Vector3(-0.085, 0.202, -0.006), Vector3(-0.083, 0.207, 0.006)], 3), 0.0018, 5), _cloth(TWINE), Vector3.ZERO)
	_card(b, 0.092, 0.06, _pic("post_tag", 128, 84, _post_tag), Vector3(-0.03, 0.082, 0.114), Vector3(-3, -13, -14), -0.004)


static func _post_tag(p: Vector2) -> Color:
	var q := Vector2(p.x * 1.53, p.y)
	if q.x + p.y < 0.2 or q.x + (1.0 - p.y) < 0.2:
		return Color(0, 0, 0, 0)
	var c: Color = Color(0.8, 0.68, 0.47).darkened(0.1 * absf(sin(q.x * 6.0 + q.y * 5.0)))
	var hole: float = q.distance_to(Vector2(0.16, 0.5))
	if hole < 0.035:
		return Color(0, 0, 0, 0)
	if hole < 0.085:
		return RED.lightened(0.1)
	var d: float = 1.0
	var a := Vector2(0.36, 0.22)
	var z := Vector2(1.1, 0.78)
	for l: Array in [[a, Vector2(z.x, a.y)], [Vector2(z.x, a.y), z], [z, Vector2(a.x, z.y)], [Vector2(a.x, z.y), a], [a, Vector2(0.73, 0.55)], [Vector2(z.x, a.y), Vector2(0.73, 0.55)]]:
		d = minf(d, _ln(q, l[0], l[1]))
	if d < 0.022:
		return INK
	if absf(q.x - 1.3) < 0.1 and absf(q.y - 0.27) < 0.13:
		return RED if absf(q.x - 1.3) < 0.07 and absf(q.y - 0.27) < 0.1 else PAPER
	return c


## Ines's mask on its hook: an oval glass in a brass rim, a rubber skirt with a nose, a mended strap.
## The half potato sits at the foot of the stand.
static func _diving_mask(b: Node3D) -> void:
	var iron: Material = _worn(Color(0.13, 0.15, 0.16), RUST, 1, 0.55, 0.4)
	var rubber: Material = _worn(Color(0.1, 0.115, 0.12), Color(0.24, 0.25, 0.25), 1, 0.72)
	var brass: Material = _brass()
	# A beach stone with an iron hook let into it.
	var stone: Material = _worn(Color(0.47, 0.47, 0.44), Color(0.62, 0.61, 0.56), 1, 0.95, 0.0, 7.0)
	TP._part(b, _turn([Vector2(0, 0), Vector2(0.105, 0.0), Vector2(0.128, 0.014), Vector2(0.126, 0.032), Vector2(0.1, 0.046), Vector2(0.04, 0.052), Vector2(0, 0.053)], 24, [], func(p: Vector3) -> Vector3:
		var a: float = atan2(p.z, p.x)
		return Vector3(p.x * (1.12 + 0.05 * sin(a * 2.0 + 1.0)), p.y * (1.0 + 0.08 * sin(a * 3.0)), p.z * (0.92 + 0.05 * sin(a * 3.0 + 0.6)))), stone, Vector3.ZERO)
	TP._part(b, _tube(_curve([Vector3(0, 0.04, -0.06), Vector3(0, 0.2, -0.062), Vector3(0, 0.34, -0.06), Vector3(0, 0.396, -0.045), Vector3(0, 0.41, -0.015), Vector3(0, 0.392, 0.012), Vector3(0, 0.366, 0.012), Vector3(0, 0.352, 0.028), Vector3(0, 0.362, 0.044)], 5), 0.0075, 8), iron, Vector3.ZERO)
	_lump(b, Vector3(0.022, 0.022, 0.022), iron, Vector3(0, 0.366, 0.046))
	TP._part(b, _turn([Vector2(0.026, 0.05), Vector2(0.026, 0.056), Vector2(0.012, 0.06), Vector2(0.008, 0.066)], 14), iron, Vector3(0, 0, -0.06))
	# The mask, its glass to the front.
	var mask := Node3D.new()
	mask.position = Vector3(0, 0.196, 0.036)
	mask.rotation_degrees = Vector3(82, 0, 0)  # built lying on its back: y is the way it looks
	b.add_child(mask)
	var face := PackedVector2Array()
	for p: Vector2 in _oval(0.112, 0.07, 0.72, 40):  # +y of the outline hangs down
		var nose: float = smoothstep(0.034, 0.0, absf(p.x))
		face.append(Vector2(p.x, p.y - (0.024 * nose if p.y > 0.0 else 0.0)))
	TP._part(mask, _turn([Vector2(-0.012, -0.004), Vector2(-0.004, -0.008), Vector2(0.001, -0.004), Vector2(0.003, 0.004), Vector2(0.001, 0.011), Vector2(-0.006, 0.014), Vector2(-0.011, 0.011), Vector2(-0.012, 0.004)], 0, face), brass, Vector3.ZERO)
	TP._part(mask, _turn([Vector2(0.006, -0.05), Vector2(0.0, -0.046), Vector2(-0.008, -0.03), Vector2(-0.006, -0.012), Vector2(0.0, -0.004)], 0, face), rubber, Vector3.ZERO)
	TP._part(mask, _turn([Vector2(-0.01, -0.004), Vector2(-0.016, -0.028), Vector2(-0.006, -0.047), Vector2(0.006, -0.05)], 0, face, Callable()), rubber, Vector3.ZERO)
	_lump(mask, Vector3(0.05, 0.062, 0.078), rubber, Vector3(0, -0.012, 0.043), Vector3(-14, 0, 0))
	var glass := Geo.new()
	var mid: int = glass.vert(Vector3(0, 0.0065, 0), Vector3.UP)
	for p: Vector2 in face:
		glass.vert(Vector3(p.x * 0.93, 0.006, p.y * 0.91), Vector3(p.x * 2.0, 1, p.y * 2.0).normalized())
	for k: int in face.size():
		glass.tri(mid, 1 + k, 1 + (k + 1) % face.size())
	TP._part(mask, glass.done(), Mats.glass(Color(0.42, 0.62, 0.62, 0.42), 0.06), Vector3.ZERO)
	for k: int in 6:
		var at: Vector2 = face[[3, 8, 17, 23, 28, 37][k]]
		_screw(mask, Vector3(at.x * 0.96, 0.0125, at.y * 0.94), Vector3.ZERO, 0.0036, brass)
	# The strap: from one buckle up over the hook and down to the other.
	for s: float in [-1.0, 1.0]:
		TP._part(b, _bev(Vector3(0.012, 0.03, 0.022), 0.003), brass, Vector3(s * 0.118, 0.202, 0.02), Vector3(0, s * 14, s * 6))
	TP._part(b, _tube(_curve([Vector3(-0.119, 0.205, 0.008), Vector3(-0.112, 0.262, -0.002), Vector3(-0.07, 0.34, 0.004), Vector3(-0.022, 0.379, 0.01), Vector3(0, 0.386, 0.011), Vector3(0.022, 0.379, 0.01), Vector3(0.07, 0.34, 0.004), Vector3(0.112, 0.262, -0.002), Vector3(0.119, 0.205, 0.008)], 5), 0.0115, 8, 0.24, Vector3(0, 0, 1)), rubber, Vector3.ZERO)
	# Where it broke once: a wrap of red twine.
	for k: int in 6:
		var up: float = k * 0.0052
		TP._part(b, _tube([Vector3(-0.0015, -0.0022, 0), Vector3(0.0015, 0.0022, 0)], 0.0132, 8, 0.42, Vector3(0, 0, 1)), _cloth(RED.lightened(0.08)), Vector3(0.079 + up * 0.76, 0.325 - up, 0.002), Vector3(0, 0, 40))
	# Half a potato, cut side up.
	var spud := Node3D.new()
	spud.position = Vector3(0.066, 0.074, 0.056)
	spud.rotation_degrees = Vector3(72, -28, 0)
	b.add_child(spud)
	var knobbly: Callable = func(p: Vector3) -> Vector3: return Vector3(p.x * 1.32, p.y, p.z) * (1.0 + 0.06 * sin(p.x * 90.0) * cos(p.z * 80.0))
	TP._part(spud, _turn([Vector2(0, -0.05), Vector2(0.013, -0.047), Vector2(0.024, -0.036), Vector2(0.031, -0.018), Vector2(0.0325, 0.001), Vector2(0.031, 0.003)], 18, [], knobbly), _worn(Color(0.55, 0.39, 0.22), Color(0.3, 0.2, 0.11), 1, 0.95, 0.0, 16.0), Vector3.ZERO)
	TP._part(spud, _turn([Vector2(0.031, 0.003), Vector2(0.029, 0.0036), Vector2(0, 0.0042)], 18, [], knobbly), _worn(Color(0.88, 0.8, 0.55), Color(0.78, 0.66, 0.4), 1, 0.6, 0.0, 12.0), Vector3.ZERO)


## The bell in its knitted jumper: stripes, odd buttons, a bobble, and a sock on the clapper.
static func _bell_cosy(b: Node3D) -> void:
	var wood: Color = DRIFT.darkened(0.12)
	for s: float in [-1.0, 1.0]:
		_timber(b, Vector3(0.032, 0.4, 0.034), 0.005, wood, Vector3(s * 0.178, 0.212, 0), Vector3(0, 0, s * 2.0))
		_timber(b, Vector3(0.046, 0.032, 0.2), 0.006, wood, Vector3(s * 0.184, 0.016, 0))
		_timber(b, Vector3(0.018, 0.12, 0.02), 0.004, wood, Vector3(s * 0.183, 0.07, 0.048), Vector3(-38, 0, 0))
		_screw(b, Vector3(s * 0.176, 0.39, 0.0185), Vector3(90, 0, 0), 0.006)
	_timber(b, Vector3(0.43, 0.034, 0.04), 0.006, wood, Vector3(0, 0.412, 0), Vector3(0, 0, -0.8))
	var bell := Node3D.new()
	bell.position = Vector3(0, 0.088, 0)
	bell.rotation_degrees = Vector3(0, 0, 3)
	b.add_child(bell)
	var shape: Array[Vector2] = [Vector2(0.112, 0.012), Vector2(0.103, 0.03), Vector2(0.09, 0.056), Vector2(0.079, 0.095), Vector2(0.073, 0.14), Vector2(0.066, 0.176), Vector2(0.048, 0.2), Vector2(0.02, 0.211), Vector2(0, 0.212)]
	TP._part(bell, _turn(PackedVector2Array([Vector2(0.06, 0.12), Vector2(0.084, 0.05), Vector2(0.104, 0.002), Vector2(0.11, 0.0), Vector2(0.116, 0.004)] + shape), 36), _brass(2), Vector3.ZERO)
	TP._part(b, _tube(_curve([Vector3(-0.012, 0.29, 0), Vector3(-0.022, 0.325, 0), Vector3(-0.024, 0.4, 0.027), Vector3(-0.02, 0.436, 0.02), Vector3(-0.016, 0.436, -0.02), Vector3(-0.014, 0.4, -0.027), Vector3(-0.012, 0.325, 0), Vector3(-0.012, 0.29, 0)], 4), 0.0062, 7), _cloth(TWINE), Vector3.ZERO)
	# The jumper, one row of stitches to a step; it hangs a little lower at the back.
	var yarn: Array[Color] = [Color(0.7, 0.24, 0.16), Color(0.86, 0.79, 0.64), Color(0.2, 0.36, 0.42)]
	var wool: StandardMaterial3D = _knit().duplicate()
	wool.uv1_scale = Vector3(40, 82, 1)
	var rows := PackedVector2Array()
	for k: int in 13:
		var y: float = lerpf(0.046, 0.176, k / 12.0)
		rows.append(Vector2(lerpf(0.104, 0.077, pow(k / 12.0, 0.6)) + (0.004 if k < 2 else 0.0) + 0.0015 * sin(k * 2.4), y))
	rows.append_array([Vector2(0.069, 0.193), Vector2(0.05, 0.21), Vector2(0.026, 0.221), Vector2(0.018, 0.232), Vector2(0.021, 0.24), Vector2(0.015, 0.243)])
	TP._part(bell, _turn(PackedVector2Array([Vector2(0.092, 0.05), Vector2(0.1, 0.043)]) + rows, 40, [], func(p: Vector3) -> Vector3:
		var low: float = smoothstep(0.12, 0.04, p.y)
		return p + Vector3(0, low * 0.006 * sin(atan2(p.z, p.x) * 5.0), 0) + Vector3(p.x, 0, p.z) * low * 0.03 * sin(atan2(p.z, p.x) * 7.0), func(p: Vector3) -> Color:
		if p.y < 0.062 or p.y > 0.226:
			return yarn[2]
		return yarn[[0, 0, 1, 0, 0, 2, 0, 0, 1][int((p.y - 0.062) / 0.0195) % 9]]), wool, Vector3.ZERO)
	# A button band down the front.
	var band: Callable = func(y: float, x: float) -> Vector3:
		var r: float = 0.081 + 0.026 * pow(clampf((0.178 - y) / 0.13, 0.0, 1.0), 1.6) + 0.0025
		return Vector3(x, y, sqrt(r * r - x * x))
	var placket: StandardMaterial3D = _knit().duplicate()
	placket.uv1_scale = Vector3(4, 22, 1)
	TP._part(bell, _sheet(4, 10, func(u: float, v: float) -> Vector3: return band.call(lerpf(0.182, 0.05, v), (u - 0.5) * 0.03) as Vector3, 0.004, func(_uv: Vector2, _l: int) -> Color: return yarn[2]), placket, Vector3.ZERO)
	var tones: Array[Material] = [_worn(Color(0.85, 0.8, 0.68), PAPER.darkened(0.3), 1, 0.3), _brass(), _worn(Color(0.42, 0.28, 0.17), TP.WOOD, 1, 0.5)]
	for k: int in 3:
		var y: float = [0.158, 0.113, 0.07][k]
		var r: float = [0.0105, 0.012, 0.0098][k]
		var button := Node3D.new()
		button.position = (band.call(y, 0.0) as Vector3) + Vector3(0, 0, 0.002)
		button.rotation_degrees = Vector3(83 - k * 6, 0, [0.0, 0.0, 9.0][k])
		bell.add_child(button)
		TP._part(button, _turn([Vector2(r, 0), Vector2(r, 0.0035), Vector2(r * 0.8, 0.005), Vector2(r * 0.7, 0.0032), Vector2(0, 0.0032)], 16), tones[k], Vector3.ZERO)
		for h: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			TP._part(button, ProcMesh.cyl(r * 0.13, r * 0.13, 0.001, 6), TP.mat(Color(0.08, 0.07, 0.06), 0.9), Vector3(h.x * r * 0.26, 0.0036, h.y * r * 0.26))
	# The clapper in its sock.
	TP._part(bell, _tube([Vector3(0, 0.1, 0), Vector3(0.0135, -0.026, 0.0135)], 0.0045, 6), _brass(), Vector3.ZERO)
	var sock: StandardMaterial3D = _knit().duplicate()
	sock.uv1_scale = Vector3(14, 80, 1)
	TP._part(bell, _turn([Vector2(0, -0.05), Vector2(0.013, -0.047), Vector2(0.022, -0.036), Vector2(0.024, -0.024), Vector2(0.018, -0.01), Vector2(0.01, -0.002), Vector2(0.013, 0.006), Vector2(0.008, 0.008)], 18, [], Callable(), func(p: Vector3) -> Color: return yarn[1] if p.y < -0.034 or p.y > -0.004 else yarn[0]), sock, Vector3(0.0135, -0.021, 0.0135))


## Pim's growing stick: a plank in a tin of earth, red marks for Pim's birthdays, green ones for the
## tree down by the bottom, the pencil still on its string.
static func _growing_stick(b: Node3D) -> void:
	var tin: Material = _worn(Color(0.58, 0.59, 0.57), RUST, 2, 0.4, 0.55)
	var shell: Array[Vector2] = [Vector2(0, 0.001), Vector2(0.076, 0.001), Vector2(0.08, 0.0), Vector2(0.083, 0.004), Vector2(0.08, 0.009)]
	for k: int in 11:
		shell.append(Vector2(0.078 + (0.0022 if k % 2 == 1 and k > 1 and k < 9 else 0.0), 0.014 + k * 0.0105))
	shell.append_array([Vector2(0.08, 0.126), Vector2(0.083, 0.13), Vector2(0.081, 0.134), Vector2(0.076, 0.132), Vector2(0.075, 0.1)])
	TP._part(b, _turn(PackedVector2Array(shell), 32, [], func(p: Vector3) -> Vector3:
		return p - Vector3(0.6, 0, 0.8) * 0.01 * smoothstep(0.05, 0.0, p.distance_to(Vector3(0.048, 0.06, 0.064)))), tin, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.0765, 0.113), Vector2(0.05, 0.121), Vector2(0.02, 0.127), Vector2(0, 0.128)], 20, [], func(p: Vector3) -> Vector3:
		return p + Vector3(0, 0.004 * sin(p.x * 130.0) * cos(p.z * 110.0), 0)), _worn(Color(0.2, 0.14, 0.1), Color(0.33, 0.25, 0.18), 2, 1.0, 0.0, 14.0), Vector3.ZERO)
	for k: int in 7:
		var a: float = k * 2.1
		_lump(b, Vector3(0.018, 0.012, 0.015) * (1.0 + 0.4 * sin(k * 3.0)), _worn(Color(0.5, 0.48, 0.44), Color(0.36, 0.34, 0.3), 1, 0.95), Vector3(cos(a) * 0.053, 0.121, sin(a) * 0.053), Vector3(k * 20, k * 50, 0), 8)
	var stick := Node3D.new()
	stick.position = Vector3(0, 0.11, -0.006)
	stick.rotation_degrees = Vector3(-3, 0, -3.5)
	b.add_child(stick)
	TP._part(stick, _bev(Vector3(0.09, 0.4, 0.014), 0.004), _wood(Color(0.62, 0.5, 0.36)), Vector3(0, 0.2, 0))
	_card(stick, 0.08, 0.392, _pic("growing", 56, 290, _growing), Vector3(0, 0.2, 0.0071))
	_screw(stick, Vector3(0.026, 0.383, 0.0075), Vector3(90, 0, 0), 0.0045)
	# A bit of green wool tied where the tree is now, and the pencil.
	for k: int in 3:
		TP._part(stick, _bev(Vector3(0.095, 0.0034, 0.0195), 0.0016), _cloth(GREEN.lightened(0.1)), Vector3(0, 0.074 + k * 0.0032, 0), Vector3(0, 0, k * 2 - 2))
	for s: float in [-1.0, 1.0]:
		TP._part(stick, _tube(_curve([Vector3(0.026, 0.078, 0.01), Vector3(0.026 + s * 0.012, 0.09, 0.016), Vector3(0.026 + s * 0.022, 0.082, 0.016), Vector3(0.026 + s * 0.01, 0.076, 0.013), Vector3(0.026, 0.078, 0.01), Vector3(0.026 + s * 0.008, 0.06, 0.016), Vector3(0.026 + s * 0.012, 0.046, 0.017)], 3), 0.002, 5), _cloth(GREEN.lightened(0.1)), Vector3.ZERO)
	TP._part(stick, _tube(_curve([Vector3(0.026, 0.383, 0.012), Vector3(0.056, 0.372, 0.014), Vector3(0.064, 0.31, 0.012), Vector3(0.062, 0.262, 0.013)], 5), 0.0015, 5), _cloth(TWINE), Vector3.ZERO)
	_pencil(stick, Vector3(0.0625, 0.208, 0.014), Vector3(0, 0, 183), 0.12)


static func _growing(p: Vector2) -> Color:
	var clear := Color(0, 0, 0, 0)
	var q := Vector2(p.x, p.y * 5.2)  # square again: 1 wide, 5.2 tall
	var h: float = 5.2 - q.y
	for k: int in 3:  # Pim at seven, eight and nine
		var at: float = [2.75, 3.52, 4.28][k]
		if absf(h - at - 0.03 * sin(q.x * 9.0 + k)) < 0.045 and q.x < 0.5:
			return RED
		if _digit(q, 7 + k, Vector2(0.6, 5.2 - at - 0.24), 0.48):
			return RED
	for k: int in 3:  # the tree in the same years
		var at: float = [0.62, 0.72, 0.86][k]
		if absf(h - at) < 0.026 and q.x > 0.5 and q.x < 0.94:
			return GREEN
	var t: Vector2 = Vector2(q.x - 0.32, h - 1.25) * 0.72  # a tree and Pim's idea of its leaves
	if absf(t.x) < 0.03 and t.y > -0.12 and t.y < 0.26:
		return Color(0.35, 0.22, 0.12)
	for l: Vector2 in [Vector2(-0.1, 0.24), Vector2(0.1, 0.24), Vector2(0, 0.38)]:
		if t.distance_to(l) < 0.1:
			return GREEN
	# The sea at the top, green.
	for k: int in 2:
		if absf(h - 4.98 + k * 0.1 - 0.03 * sin(q.x * 22.0)) < 0.022 and q.x < 0.7:
			return GREEN.lightened(0.05)
	return clear


## The bell half of a tuba on a freight chock: dented brass, one valve set, a sawn end wrapped in sacking
## and a freight tag with a picture of the whole thing, crossed through the middle.
static func _half_tuba(b: Node3D) -> void:
	var brass: StandardMaterial3D = _worn(Color(0.76, 0.58, 0.29), Color(0.3, 0.29, 0.17), 1, 0.32, 0.72, 4.0)
	var wood: Color = DRIFT
	_timber(b, Vector3(0.3, 0.022, 0.15), 0.005, wood, Vector3(-0.005, 0.011, 0))
	for s: float in [-1.0, 1.0]:
		_timber(b, Vector3(0.26, 0.06, 0.02), 0.005, wood, Vector3(-0.005, 0.05, s * 0.05))
		_timber(b, Vector3(0.03, 0.07, 0.082), 0.005, wood, Vector3(-0.005 + s * 0.115, 0.055, 0), Vector3(0, 0, s * 18))
		for x: float in [-0.11, 0.1]:
			_screw(b, Vector3(x, 0.05, 0.0605))
	var horn := Node3D.new()
	horn.position = Vector3(0, 0.036, 0)
	horn.rotation_degrees = Vector3(6, 0, -7)
	b.add_child(horn)
	var way: PackedVector3Array = _curve([Vector3(-0.078, 0.272, 0), Vector3(-0.078, 0.2, 0), Vector3(-0.078, 0.115, 0), Vector3(-0.06, 0.055, 0), Vector3(-0.008, 0.032, 0), Vector3(0.046, 0.056, 0), Vector3(0.064, 0.115, 0), Vector3(0.064, 0.2, 0), Vector3(0.064, 0.255, 0)], 5)
	var radii := PackedFloat32Array()
	for k: int in way.size():
		radii.append(lerpf(0.022, 0.044, pow(float(k) / (way.size() - 1), 1.3)))
	TP._part(horn, _tube(way, radii, 18), brass, Vector3.ZERO)
	var flare: PackedVector2Array = [Vector2(0.044, 0.25), Vector2(0.048, 0.29), Vector2(0.056, 0.325), Vector2(0.071, 0.357), Vector2(0.095, 0.383), Vector2(0.124, 0.4), Vector2(0.142, 0.407), Vector2(0.146, 0.411), Vector2(0.142, 0.415), Vector2(0.122, 0.407), Vector2(0.092, 0.389), Vector2(0.067, 0.361), Vector2(0.052, 0.326), Vector2(0.044, 0.29), Vector2(0.038, 0.2), Vector2(0, 0.19)]
	TP._part(horn, _turn(flare, 40, [], func(p: Vector3) -> Vector3:
		return p + Vector3(-0.3, -0.75, -0.5) * 0.022 * smoothstep(0.06, 0.0, p.distance_to(Vector3(0.09, 0.41, 0.11)))), brass, Vector3(0.064, 0, 0))
	for y: float in [0.13, 0.225]:  # stays between the two pipes
		TP._part(horn, _tube([Vector3(-0.07, y, 0.0), Vector3(0.05, y, 0.0)], 0.0055, 8), brass, Vector3.ZERO)
	for at: Array in [[Vector3(0.064, 0.225, 0), 0.0445], [Vector3(-0.078, 0.13, 0), 0.028], [Vector3(-0.078, 0.225, 0), 0.0255]]:
		TP._part(horn, _turn([Vector2(at[1] - 0.004, -0.006), Vector2(at[1], -0.005), Vector2(at[1], 0.005), Vector2(at[1] - 0.004, 0.006)], 20), _brass(), at[0])
	# Three valves in front, one without its button.
	var bright: Material = _worn(Color(0.68, 0.66, 0.6), Color(0.4, 0.37, 0.28), 1, 0.3, 0.75)
	for k: int in 3:
		var x: float = -0.044 + k * 0.034
		TP._part(horn, _turn([Vector2(0, 0.098), Vector2(0.013, 0.098), Vector2(0.0158, 0.102), Vector2(0.0158, 0.108), Vector2(0.0138, 0.11), Vector2(0.0138, 0.186), Vector2(0.0158, 0.188), Vector2(0.0158, 0.196), Vector2(0.012, 0.2), Vector2(0, 0.201)], 16), bright, Vector3(x, 0, 0.036))
		TP._part(horn, ProcMesh.cyl(0.0028, 0.0028, 0.03, 6), bright, Vector3(x, 0.212, 0.036))
		if k != 1:
			TP._part(horn, _turn([Vector2(0, 0.224), Vector2(0.0095, 0.225), Vector2(0.0105, 0.229), Vector2(0.008, 0.232), Vector2(0, 0.231)], 14), _worn(Color(0.86, 0.84, 0.78), PAPER, 0, 0.2), Vector3(x, 0, 0.036))
	TP._part(horn, _tube(_curve([Vector3(-0.044, 0.125, 0.048), Vector3(-0.046, 0.125, 0.072), Vector3(-0.02, 0.125, 0.082), Vector3(0.022, 0.125, 0.072), Vector3(0.024, 0.125, 0.048)], 4), 0.0066, 8), brass, Vector3.ZERO)
	# The sawn end in its sacking.
	var sack: Material = _cloth(Color(0.62, 0.52, 0.37))
	TP._part(horn, _turn([Vector2(0.025, -0.05), Vector2(0.03, -0.046), Vector2(0.029, -0.026), Vector2(0.032, -0.006), Vector2(0.03, 0.01), Vector2(0.02, 0.018), Vector2(0, 0.02)], 16, [], func(p: Vector3) -> Vector3: return p * (1.0 + 0.05 * sin(atan2(p.z, p.x) * 5.0 + p.y * 90.0))), sack, Vector3(-0.078, 0.274, 0))
	for y: float in [0.24, 0.246, 0.252]:
		TP._part(horn, ProcMesh.torus(0.0275, 0.0325, 18, 5), _cloth(RED), Vector3(-0.078, y, 0), Vector3(4, 0, 5))
	TP._part(horn, _tube(_curve([Vector3(-0.08, 0.246, 0.032), Vector3(-0.09, 0.225, 0.044), Vector3(-0.1, 0.196, 0.046)], 4), 0.0016, 5), _cloth(RED), Vector3.ZERO)
	_card(horn, 0.062, 0.094, _pic("tuba_tag", 84, 128, _tuba_tag), Vector3(-0.106, 0.153, 0.048), Vector3(-4, -8, 11), -0.003)


static func _tuba_tag(p: Vector2) -> Color:
	var q := Vector2(p.x, p.y * 1.5)
	if q.x + q.y < 0.22 or (1.0 - q.x) + q.y < 0.22:
		return Color(0, 0, 0, 0)
	var hole: float = q.distance_to(Vector2(0.5, 0.16))
	if hole < 0.04:
		return Color(0, 0, 0, 0)
	if hole < 0.1:
		return RED.lightened(0.1)
	var c: Color = Color(0.84, 0.77, 0.6).darkened(0.1 * absf(sin(q.x * 5.0 + q.y * 7.0)))
	# A tuba in a few lines: a cup, a bend and a pipe; the pipe is only dots.
	var d: float = 1.0
	for l: Array in [[Vector2(0.52, 0.42), Vector2(0.92, 0.42)], [Vector2(0.52, 0.42), Vector2(0.66, 0.66)], [Vector2(0.92, 0.42), Vector2(0.78, 0.66)], [Vector2(0.72, 0.64), Vector2(0.72, 1.05)]]:
		d = minf(d, _ln(q, l[0], l[1]))
	if q.y > 1.05:
		d = minf(d, absf(q.distance_to(Vector2(0.5, 1.05)) - 0.22))
	if absf(q.x - 0.28) < 0.05 and q.y > 0.5 and q.y < 1.05 and fposmod(q.y, 0.14) < 0.07:
		d = 0.0
	return INK if d < 0.03 else c


## The kelp cutters' forecast: a strand of kelp on a nail, and beside it what each kind of kelp means.
static func _kelp_forecast(b: Node3D) -> void:
	var dark: Color = DRIFT.darkened(0.3)
	_timber(b, Vector3(0.3, 0.026, 0.13), 0.006, dark, Vector3(0, 0.013, 0))
	for k: int in 3:
		_timber(b, Vector3(0.0865, 0.33 - absf(k - 0.8) * 0.006, 0.016), 0.004, [DRIFT, DRIFT.lightened(0.07), DRIFT.darkened(0.07)][k], Vector3(-0.088 + k * 0.088, 0.19, -0.012), Vector3(0, 0, [0.4, -0.3, 0.2][k]))
	for y: float in [0.07, 0.3]:
		_timber(b, Vector3(0.262, 0.026, 0.014), 0.004, dark, Vector3(0, y, -0.026))
	# A little roof, so that only honest weather gets at it.
	for s: float in [-1.0, 1.0]:
		TP._part(b, _bev(Vector3(0.185, 0.013, 0.105), 0.004), _worn(Color(0.24, 0.4, 0.42), DRIFT, 2, 0.75), Vector3(s * 0.078, 0.387, 0.008), Vector3(0, 0, -s * 24))
		_timber(b, Vector3(0.018, 0.1, 0.018), 0.004, dark, Vector3(s * 0.11, 0.06, -0.045), Vector3(24, 0, 0))
	TP._part(b, _tube([Vector3(0, 0.427, -0.047), Vector3(0, 0.427, 0.063)], 0.008, 8), _wood(dark, 2), Vector3.ZERO)
	TP._part(b, _slab([Vector2(-0.128, 0.345), Vector2(0.128, 0.345), Vector2(0.128, 0.36), Vector2(0, 0.415), Vector2(-0.128, 0.36)], 0.013), _wood(DRIFT.darkened(0.1), 0), Vector3(0, 0, -0.012))
	# Three signs, painted by hand. The last peg has no kelp, and that is a forecast too.
	for k: int in 3:
		var y: float = 0.293 - k * 0.088
		TP._part(b, _bev(Vector3(0.082, 0.076, 0.009), 0.003), _worn(Color(0.8, 0.76, 0.65), DRIFT, 1, 0.8), Vector3(-0.078, y, 0.0), Vector3(0, 0, [1.5, -2.0, 1.0][k]))
		_card(b, 0.074, 0.07, _pic("weather%d" % k, 72, 68, _weather.bind(k)), Vector3(-0.078, y, 0.0052), Vector3(0, 0, [1.5, -2.0, 1.0][k]))
		for x: float in [-0.034, 0.034]:
			_screw(b, Vector3(-0.078 + x, y + 0.031, 0.0045), Vector3(90, 0, 0), 0.0026)
	# The kelp: a ruffled blade with its float, and a shorter one.
	_screw(b, Vector3(0.052, 0.325, 0.0), Vector3(90, 0, 0), 0.007)
	TP._part(b, _tube([Vector3(0.052, 0.325, -0.004), Vector3(0.052, 0.329, 0.026)], 0.003, 6), _worn(STEEL, RUST, 2, 0.6, 0.5), Vector3.ZERO)
	var olive := Color(0.33, 0.33, 0.12)
	var weed: StandardMaterial3D = _worn(Color(0.34, 0.3, 0.1), Color(0.2, 0.14, 0.05), 2, 0.38, 0.0, 9.0)
	for k: int in 3:
		var long: float = [0.24, 0.255, 0.18][k]
		var x0: float = [0.026, 0.06, 0.092][k]
		var lean: float = [-0.006, 0.004, 0.012][k]
		TP._part(b, _tube(_curve([Vector3(0.052, 0.331, 0.016), Vector3(lerpf(0.052, x0, 0.6), 0.326, 0.026), Vector3(x0, 0.308, 0.023)], 3), 0.003, 6), TP.mat(olive, 0.5), Vector3.ZERO)
		_lump(b, Vector3(0.017, 0.026, 0.017), TP.mat(olive.lightened(0.1), 0.35), Vector3(x0, 0.303, 0.023), Vector3(0, 0, lean * 200))
		TP._part(b, _sheet(6, 18, func(u: float, v: float) -> Vector3:
			var w: float = (0.012 + 0.036 * sin(PI * pow(v, 0.6))) * (1.0 - 0.75 * pow(v, 7.0))
			var side: float = u * 2.0 - 1.0
			return Vector3(x0 + lean * v + 0.008 * sin(v * 5.0 + k * 2.0) + side * w * 0.36, 0.297 - long * v, 0.021 + k * 0.004 + 0.006 * sin(v * 34.0 + k * 2.0 + side) * absf(side) + 0.006 * sin(v * 4.0)), 0.0022, func(uv: Vector2, _l: int) -> Color:
			return Color.WHITE.darkened(0.3 * smoothstep(0.16, 0.0, absf(uv.x - 0.5)) + 0.2 * uv.y)), weed, Vector3.ZERO)
	for k: int in 3:  # what dripped or fell off
		_lump(b, Vector3(0.02 - k * 0.004, 0.004, 0.012), weed, Vector3(0.03 + k * 0.026, 0.028, 0.036 + 0.012 * sin(k * 2.0)), Vector3(0, k * 50, 0), 8)


static func _weather(p: Vector2, k: int) -> Color:
	var clear := Color(0, 0, 0, 0)
	var q: Vector2 = p - Vector2(0.5, 0.5)
	match k:
		0:  # drops
			for at: Vector2 in [Vector2(-0.24, -0.05), Vector2(0.02, 0.16), Vector2(0.25, -0.08)]:
				var d: Vector2 = q - at
				if Vector2(d.x * (1.0 + maxf(-d.y, 0.0) * 9.0), d.y * (0.62 if d.y < 0.0 else 1.0)).length() < 0.115:
					return Color(0.18, 0.36, 0.5)
		1:  # the sun
			if q.length() < 0.17:
				return TP.ORANGE
			var a: float = fposmod(q.angle(), TAU / 9.0) - TAU / 18.0
			if q.length() > 0.23 and q.length() < 0.38 and absf(a) * q.length() < 0.034:
				return TP.ORANGE
		2:  # wind, and the bare nail
			for l: int in 3:
				var y: float = -0.18 + l * 0.17
				var end: float = [0.14, 0.26, 0.06][l]
				if absf(q.y - y) < 0.028 and q.x > -0.36 and q.x < end:
					return INK
				var c := Vector2(end, y - 0.075)
				if absf(q.distance_to(c) - 0.075) < 0.028 and (q.x > end or q.y < c.y):
					return INK
	return clear


## The tern counter's oilskin hat: a cork on a wire well above it, pecked to bits, and the hat itself
## not entirely clean.
static func _tern_hat(b: Node3D) -> void:
	var skin: Material = _worn(Color(0.76, 0.56, 0.17), Color(0.5, 0.36, 0.12), 1, 0.42, 0.0, 4.0)
	var hat := Node3D.new()
	b.add_child(hat)
	var bend: Callable = func(p: Vector3) -> Vector3:
		var out: float = smoothstep(0.1, 0.2, Vector2(p.x, p.z).length())
		var a: float = atan2(p.z, p.x)
		var back: float = maxf(-sin(a), 0.0)
		# Long and low behind, turned up in front.
		return Vector3(p.x, p.y + out * (0.02 * maxf(sin(a), 0.0) - 0.006 * back + 0.007 * sin(a * 4.0 + 0.6)), p.z * (1.12 + out * back * 0.42))
	TP._part(hat, _turn([Vector2(0.094, 0.034), Vector2(0.13, 0.02), Vector2(0.17, 0.006), Vector2(0.176, 0.005), Vector2(0.178, 0.009), Vector2(0.172, 0.012), Vector2(0.15, 0.019), Vector2(0.125, 0.029), Vector2(0.107, 0.042), Vector2(0.1, 0.06), Vector2(0.094, 0.095), Vector2(0.083, 0.125), Vector2(0.062, 0.146), Vector2(0.032, 0.157), Vector2(0, 0.159)], 40, [], bend), skin, Vector3.ZERO)
	# Seams: a band, the rows on the brim and the four panels of the crown.
	var seam: Material = _worn(Color(0.6, 0.43, 0.12), Color(0.4, 0.29, 0.1), 1, 0.55)
	TP._part(hat, _turn([Vector2(0.1, 0.044), Vector2(0.109, 0.043), Vector2(0.1055, 0.062), Vector2(0.099, 0.063)], 40, [], bend), _cloth(Color(0.24, 0.27, 0.27)), Vector3.ZERO)
	for r: float in [0.137, 0.155]:
		var line := PackedVector3Array()
		for k: int in 41:
			var a: float = TAU * k / 40.0
			line.append((bend.call(Vector3(cos(a) * r, lerpf(0.0252, 0.0182, (r - 0.137) / 0.018), sin(a) * r)) as Vector3))
		TP._part(hat, _tube(line, 0.0016, 5), seam, Vector3.ZERO)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var rib := PackedVector3Array()
		for q: Vector2 in [Vector2(0.1, 0.06), Vector2(0.0945, 0.095), Vector2(0.0835, 0.1255), Vector2(0.0625, 0.1465), Vector2(0.032, 0.1575), Vector2(0.004, 0.16)]:
			rib.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x * 1.12))
		TP._part(hat, _tube(_curve(Array(rib), 3), 0.0024, 5), seam, Vector3.ZERO)
	# The wire, sewn to a leather patch, and the cork.
	TP._part(hat, _turn([Vector2(0.022, 0.156), Vector2(0.021, 0.161), Vector2(0.008, 0.164), Vector2(0, 0.164)], 14), _worn(Color(0.36, 0.2, 0.12), Color(0.55, 0.38, 0.25), 1, 0.6), Vector3.ZERO)
	var wire := PackedVector3Array()
	for k: int in 33:
		var t: float = k / 32.0
		var a: float = t * TAU * 4.0
		wire.append(Vector3(cos(a) * 0.0085, 0.162 + t * 0.045, sin(a) * 0.0085))
	wire.append_array(_curve([Vector3(0.003, 0.214, 0), Vector3(0.003, 0.235, 0), Vector3(0.012, 0.268, 0)], 4))
	TP._part(hat, _tube(wire, 0.0019, 5), _worn(STEEL, RUST, 2, 0.45, 0.6), Vector3.ZERO)
	var cork := Node3D.new()
	cork.position = Vector3(0.0165, 0.284, 0)
	cork.rotation_degrees = Vector3(0, 0, -14)
	hat.add_child(cork)
	TP._part(cork, _turn([Vector2(0, -0.027), Vector2(0.018, -0.027), Vector2(0.0205, -0.024), Vector2(0.0255, 0.024), Vector2(0.023, 0.028), Vector2(0, 0.029)], 20, [], func(p: Vector3) -> Vector3:
		return p * Vector3(1, 1, 1) * (1.0 - 0.16 * smoothstep(0.35, 0.8, sin(p.x * 260.0 + 1.0) * cos(p.y * 210.0) * sin(p.z * 240.0 + 2.0)))), _worn(Color(0.68, 0.49, 0.31), Color(0.36, 0.23, 0.14), 2, 0.97, 0.0, 12.0), Vector3.ZERO)
	for k: int in 13:  # beak holes
		var a: float = k * 2.4
		var y: float = -0.018 + fposmod(k * 0.0137, 0.04)
		_lump(cork, Vector3(0.0085, 0.0055, 0.005), TP.mat(Color(0.16, 0.09, 0.05), 1.0), Vector3(cos(a) * (0.0228 + y * 0.09), y, sin(a) * (0.0228 + y * 0.09)), Vector3(0, 90 - rad_to_deg(a), k * 31), 6)
	# What terns think of it.
	var white: Material = TP.mat(Color(0.86, 0.86, 0.8), 0.6)
	for d: Array in [[1.2, 0.9, 0.026, 6], [2.05, 0.42, 0.017, 2], [0.5, 0.55, 0.02, 4]]:
		for k: int in int(d[3]) + 2:  # a splash, what ran down from it, and a few drops beside it
			var a: float = d[0] + (0.0 if k == 0 else 0.07) + (0.32 if k == 1 else (-0.24 if k == 2 else 0.0))
			var up: float = d[1] - (k - 2) * 0.05 if k > 2 else d[1] - k * 0.07
			var q := Vector2(lerpf(0.1025, 0.064, pow(up, 2.6)), lerpf(0.068, 0.1465, up))
			var wide: float = d[2] * (1.0 if k == 0 else 0.24 + 0.05 * sin(k * 2.0))
			var spot := Node3D.new()
			spot.position = Vector3(cos(a) * q.x, q.y, sin(a) * q.x * 1.12)
			spot.basis = Basis(Quaternion(Vector3.UP, Vector3(cos(a), 0.15 + up * up * 1.1, sin(a)).normalized()))
			hat.add_child(spot)
			_lump(spot, Vector3(wide, 0.004, wide * 1.25), white, Vector3.ZERO, Vector3(0, 40 * k + 90 * a, 0), 10 if k == 0 else 6)
	# Chin tapes, one with a knot.
	for s: float in [-1.0, 1.0]:
		TP._part(hat, _tube(_curve([Vector3(s * 0.098, 0.028, 0.03), Vector3(s * 0.15, 0.012, 0.115), Vector3(s * 0.11, 0.0045, 0.21), Vector3(s * 0.05, 0.0045, 0.235 + s * 0.01), Vector3(s * 0.03, 0.0045, 0.275)], 5), 0.0055, 6, 0.3), _cloth(Color(0.24, 0.27, 0.27)), Vector3.ZERO)
	_lump(hat, Vector3(0.018, 0.011, 0.016), _cloth(Color(0.24, 0.27, 0.27)), Vector3(0.036, 0.0055, 0.262))


## A bed for a mouse in a fish tin: the lid rolled back on its key, a pillow, a patched quilt turned down,
## a thimble of water and a crumb.
static func _mouse_bed(b: Node3D) -> void:
	var tin: Material = _worn(Color(0.66, 0.64, 0.57), Color(0.42, 0.33, 0.2), 1, 0.33, 0.7, 6.0)
	var line: PackedVector2Array = _oval(0.15, 0.1, 0.42, 44)
	TP._part(b, _turn([Vector2(-0.02, 0.002), Vector2(-0.004, 0.0), Vector2(0.001, 0.004), Vector2(0.0, 0.01), Vector2(0.0, 0.05), Vector2(0.003, 0.053), Vector2(0.003, 0.058), Vector2(-0.001, 0.06), Vector2(-0.004, 0.057), Vector2(-0.004, 0.012), Vector2(-0.02, 0.008)], 0, line), tin, Vector3.ZERO)
	TP._part(b, _bev(Vector3(0.256, 0.006, 0.16), 0.002), tin, Vector3(0, 0.005, 0))
	# The painted band outside: waves and a fish on the front.
	TP._part(b, _turn([Vector2(0.0008, 0.013), Vector2(0.0008, 0.047)], 0, line), _worn(Color(0.2, 0.38, 0.42), Color(0.6, 0.58, 0.5), 2, 0.4, 0.2, 7.0), Vector3.ZERO)
	_card(b, 0.15, 0.032, _pic("fish_tin", 192, 42, _fish_band), Vector3(0, 0.03, 0.1022))
	# The lid, rolled up behind the pillow, and its key.
	var roll := PackedVector2Array()
	for k: int in 34:
		var a: float = -PI * 0.5 - k * 0.5
		roll.append(Vector2(cos(a), sin(a)) * lerpf(0.0275, 0.009, k / 33.0))
	TP._part(b, _sheet(33, 1, func(u: float, v: float) -> Vector3:
		var q: Vector2 = roll[roundi(u * 33.0)]
		return Vector3(-0.139 + q.x, 0.087 + q.y, (v - 0.5) * 0.176), 0.0016), tin, Vector3.ZERO)
	var steel: Material = _worn(STEEL, RUST, 1, 0.4, 0.7)
	TP._part(b, _tube([Vector3(-0.139, 0.087, -0.095), Vector3(-0.139, 0.087, 0.125)], 0.0042, 8), steel, Vector3.ZERO)
	var bow := PackedVector3Array()
	for k: int in 21:
		var a: float = TAU * k / 20.0
		bow.append(Vector3(-0.139 + 0.017 * sin(a), 0.087 + 0.027 * sin(a * 0.5) * cos(a * 0.5) * 2.0 * 0.6, 0.147 - 0.021 * cos(a)))
	TP._part(b, _tube(bow, 0.0036, 7), steel, Vector3.ZERO)
	# The bed.
	var linen: Material = _cloth(Color(0.82, 0.78, 0.68))
	TP._part(b, ProcMesh.rounded_box(Vector3(0.252, 0.034, 0.166), 0.014, 3), linen, Vector3(0.0, 0.028, 0))
	var pillow := TP._part(b, _sheet(12, 12, func(u: float, v: float) -> Vector3:
		var x: float = u * 2.0 - 1.0
		var z: float = v * 2.0 - 1.0
		var pinch: float = 1.0 - 0.13 * (1.0 - x * x) - 0.05 * (1.0 - z * z)
		var h: float = pow((1.0 - pow(x, 4.0)) * (1.0 - pow(z, 4.0)), 0.6) * 0.02
		return Vector3(x * 0.036 * pinch, h - 0.007 * exp(-(x * x + z * z) * 3.0), z * 0.066 * pinch), 0.012), _worn(Color(0.78, 0.7, 0.62), Color(0.66, 0.36, 0.3), 0, 0.95), Vector3(-0.088, 0.053, 0.0), Vector3(0, 4, 10))
	pillow.name = "Pillow"
	var quilt: Callable = func(u: float, v: float) -> Vector3:
		var x: float = lerpf(-0.045, 0.137, u)
		var z: float = (v * 2.0 - 1.0)
		var tuck: float = pow(absf(z), 6.0) * 0.012 + smoothstep(0.93, 1.0, u) * 0.012
		var puff: float = 0.0045 * absf(sin(u * PI * 6.0)) * absf(sin(v * PI * 5.0))
		return Vector3(x, 0.052 + puff + 0.006 * exp(-pow((u - 0.45) * 3.0, 2.0) - z * z * 3.0) - tuck, z * (0.1 * pow(1.0 - pow(absf(x) / 0.15, 4.76), 0.21) - 0.0065))
	TP._part(b, _sheet(24, 20, quilt, 0.006), _pic("quilt", 144, 120, _quilt), Vector3.ZERO)
	# The corner turned down.
	TP._part(b, _sheet(6, 12, func(u: float, v: float) -> Vector3:
		return Vector3(-0.047 + u * 0.034, 0.0585 + 0.0055 * sin(u * PI) + 0.003 * sin(v * 9.0), (v * 2.0 - 1.0) * 0.088 - 0.004 * u), 0.005), linen, Vector3.ZERO)
	# A thimble and a crumb, on the floor by the bed.
	TP._part(b, _turn([Vector2(0, 0.0), Vector2(0.008, 0.0), Vector2(0.0105, 0.003), Vector2(0.0128, 0.022), Vector2(0.0135, 0.026), Vector2(0.0152, 0.027), Vector2(0.0152, 0.031), Vector2(0.0135, 0.032), Vector2(0.0128, 0.026), Vector2(0, 0.025)], 18), _brass(), Vector3(0.105, 0, 0.138))
	TP._part(b, _turn([Vector2(0.0132, 0.0292), Vector2(0, 0.0295)], 16), Mats.glass(Color(0.4, 0.58, 0.62, 0.9), 0.05), Vector3(0.105, 0, 0.138))
	TP._part(b, _bev(Vector3(0.03, 0.017, 0.022), 0.003), _worn(Color(0.83, 0.64, 0.25), Color(0.66, 0.46, 0.14), 1, 0.6, 0.0, 14.0), Vector3(0.06, 0.0085, 0.143), Vector3(0, 24, 0))
	_lump(b, Vector3(0.006, 0.005, 0.006), _worn(Color(0.83, 0.64, 0.25), Color(0.66, 0.46, 0.14), 1, 0.6, 0.0, 14.0), Vector3(0.033, 0.0025, 0.147), Vector3.ZERO, 6)


static func _fish_band(p: Vector2) -> Color:
	var q := Vector2((p.x - 0.5) * 4.6, p.y - 0.5)
	for s: float in [-1.35, 0.0, 1.35]:
		var f: Vector2 = q - Vector2(s, 0.0)
		if Vector2((f.x - 0.02) * 0.52, f.y).length() < 0.21 or (f.x < -0.3 and f.x > -0.58 and absf(f.y) < (-f.x - 0.3) * 0.95 + 0.03):
			if f.distance_to(Vector2(0.24, -0.05)) < 0.045 or absf(f.distance_to(Vector2(0.42, 0.0)) - 0.32) < 0.02:
				return Color(0.2, 0.38, 0.42)
			return Color(0.86, 0.8, 0.64)
	return Color(0, 0, 0, 0)


static func _quilt(p: Vector2) -> Color:
	var g := Vector2(p.x * 6.0, p.y * 5.0)
	var i := Vector2i(g)
	var f := Vector2(fposmod(g.x, 1.0), fposmod(g.y, 1.0))
	var tones: Array[Color] = [Color(0.55, 0.2, 0.15), Color(0.7, 0.62, 0.48), Color(0.2, 0.35, 0.4), Color(0.66, 0.47, 0.2), Color(0.36, 0.42, 0.31), Color(0.64, 0.44, 0.37)]
	var c: Color = tones[(i.x * 5 + i.y * 7 + (i.x * i.y) % 3) % 6]
	match (i.x * 3 + i.y * 5) % 4:
		0: c = c.lightened(0.25) if fposmod(f.x * 4.0, 1.0) < 0.4 else c
		1: c = c.lightened(0.35) if Vector2(fposmod(f.x * 3.0, 1.0) - 0.5, fposmod(f.y * 3.0, 1.0) - 0.5).length() < 0.24 else c
		2: c = c.darkened(0.22) if (fposmod(f.x * 3.0, 1.0) < 0.35) != (fposmod(f.y * 3.0, 1.0) < 0.35) else c
	var edge: float = minf(minf(f.x, 1.0 - f.x), minf(f.y, 1.0 - f.y))
	if edge < 0.05:
		return c.darkened(0.35)
	if edge < 0.14 and edge > 0.08 and fposmod((f.x + f.y) * 6.0, 1.0) < 0.55:
		return PAPER.lightened(0.2)
	return c


## Far Rig in a bottle on a wooden cradle: legs, deck, hut and crane, and beside it the boat with its lamp
## lit, coming.
static func _bottled_rig(b: Node3D) -> void:
	var wood: Material = _wood(Color(0.42, 0.29, 0.18), 0)
	for x: float in [-0.095, 0.075]:
		var saddle := PackedVector2Array([Vector2(-0.075, 0), Vector2(0.075, 0), Vector2(0.075, 0.03), Vector2(0.066, 0.05)])
		for k: int in 9:
			var a: float = lerpf(-0.62, -PI + 0.62, k / 8.0)
			saddle.append(Vector2(cos(a) * 0.0795, 0.1 + sin(a) * 0.0795))
		saddle.append_array([Vector2(-0.066, 0.05), Vector2(-0.075, 0.03)])
		TP._part(b, _slab(saddle, 0.02), wood, Vector3(x, 0, 0), Vector3(0, 90, 0))
	for z: float in [-0.052, 0.052]:
		TP._part(b, _tube([Vector3(-0.12, 0.018, z), Vector3(0.1, 0.018, z)], 0.0075, 8), wood, Vector3.ZERO)
	var y0: float = 0.1
	# The sea, a lumpy bed of putty that fills the bottom of the bottle.
	var ends: Callable = func(u: float) -> float: return pow(maxf(1.0 - pow(absf(u * 2.0 - 1.0), 7.0), 0.0), 0.5)
	TP._part(b, _sheet(30, 14, func(u: float, v: float) -> Vector3:
		var x: float = lerpf(-0.15, 0.106, u)
		var z: float = (v * 2.0 - 1.0) * 0.0685 * (ends.call(u) as float)
		return Vector3(x, y0 - 0.027 + 0.0036 * sin(x * 130.0 + z * 40.0) * cos(z * 85.0) + 0.0015 * sin(x * 330.0), z), 0.0, Callable(), 0), _worn(Color(0.1, 0.32, 0.34), Color(0.42, 0.6, 0.56), 1, 0.25, 0.0, 16.0), Vector3.ZERO)
	TP._part(b, _sheet(20, 9, func(u: float, v: float) -> Vector3:
		var a: float = lerpf(-0.37, -PI + 0.37, v)
		return Vector3(lerpf(-0.15, 0.106, u), y0 - 0.027 + (sin(a) * 0.0735 + 0.027) * (ends.call(u) as float), cos(a) * 0.0735 * (ends.call(u) as float)), 0.0, Callable(), 0), TP.mat(Color(0.07, 0.22, 0.25), 0.5), Vector3.ZERO)
	# The rig, matchsticks and thread.
	var red: Material = _worn(Color(0.68, 0.25, 0.14), Color(0.42, 0.3, 0.2), 1, 0.55, 0.0, 14.0)
	var match_: Material = _wood(Color(0.74, 0.6, 0.42))
	var rig := Node3D.new()
	rig.position = Vector3(-0.078, y0 - 0.029, -0.006)
	rig.scale = Vector3.ONE * 1.12
	b.add_child(rig)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			TP._part(rig, _tube([Vector3(sx * 0.03, -0.004, sz * 0.024), Vector3(sx * 0.024, 0.036, sz * 0.02)], 0.0031, 6), red, Vector3.ZERO)
		TP._part(rig, _tube([Vector3(sx * 0.029, 0.004, -0.023), Vector3(sx * 0.0245, 0.032, 0.02)], 0.0014, 5), match_, Vector3.ZERO)
	for sz: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			TP._part(rig, _tube([Vector3(s * 0.029, 0.004, sz * 0.0235), Vector3(-s * 0.0245, 0.032, sz * 0.0205)], 0.0014, 5), match_, Vector3.ZERO)
	TP._part(rig, _bev(Vector3(0.07, 0.006, 0.056), 0.0015), match_, Vector3(0, 0.038, 0))
	TP._part(rig, _bev(Vector3(0.024, 0.019, 0.026), 0.0015), _worn(TP.WHITE, DRIFT, 1, 0.7), Vector3(-0.018, 0.05, -0.006))
	TP._part(rig, _bev(Vector3(0.029, 0.0035, 0.031), 0.0012), red, Vector3(-0.018, 0.061, -0.006), Vector3(0, 0, 5))
	TP._part(rig, _bev(Vector3(0.007, 0.007, 0.001), 0.0004), Mats.lamp(Color(1.0, 0.75, 0.4), 1.2), Vector3(-0.018, 0.051, 0.0075))
	# Crane: a mast, a jib to the right, its thread and hook.
	var root := Vector3(0.017, 0.041, 0.004)
	TP._part(rig, _tube([root, root + Vector3(0, 0.036, 0)], 0.0034, 6), red, Vector3.ZERO)
	for z: float in [-0.0035, 0.0035]:
		TP._part(rig, _tube([root + Vector3(-0.012, 0.028, z), root + Vector3(0.05, 0.043, z * 0.3)], 0.0016, 5), red, Vector3.ZERO)
	TP._part(rig, _bev(Vector3(0.01, 0.009, 0.012), 0.0015), TP.mat(TP.GRAPHITE, 0.6), root + Vector3(-0.012, 0.026, 0))
	TP._part(rig, _tube([root + Vector3(0.049, 0.043, 0), root + Vector3(0.049, 0.012, 0)], 0.0007, 4), TP.mat(INK, 0.8), Vector3.ZERO)
	TP._part(rig, _bev(Vector3(0.008, 0.007, 0.007), 0.0015), match_, root + Vector3(0.049, 0.009, 0))
	# The boat.
	var boat := Node3D.new()
	boat.position = Vector3(0.046, y0 - 0.0155, 0.02)
	boat.rotation_degrees = Vector3(3, 205, -5)
	boat.scale = Vector3.ONE * 1.4
	b.add_child(boat)
	TP._part(boat, _sheet(10, 8, func(u: float, v: float) -> Vector3:
		var x: float = u * 2.0 - 1.0
		var w: float = 0.0125 * (1.0 - pow(maxf(x, 0.0), 2.4)) * (0.85 + 0.15 * minf(1.0, x + 1.0))
		var a: float = PI * v
		return Vector3(x * 0.032, -0.011 * pow(sin(a), 0.7) * (1.0 - 0.3 * maxf(x, 0.0)) + 0.005 * x * x + 0.004, -cos(a) * w), 0.0016), _worn(Color(0.82, 0.78, 0.68), Color(0.55, 0.45, 0.33), 1, 0.5, 0.0, 14.0), Vector3.ZERO)
	TP._part(boat, _bev(Vector3(0.046, 0.002, 0.018), 0.0008), match_, Vector3(-0.006, 0.0035, 0))
	TP._part(boat, _bev(Vector3(0.017, 0.013, 0.013), 0.0015), red, Vector3(-0.01, 0.01, 0))
	TP._part(boat, _bev(Vector3(0.021, 0.0025, 0.016), 0.001), _worn(TP.WHITE, DRIFT, 0, 0.7), Vector3(-0.01, 0.0175, 0))
	TP._part(boat, _tube([Vector3(0.004, 0.003, 0), Vector3(0.004, 0.034, 0)], 0.0011, 5), match_, Vector3.ZERO)
	_lump(boat, Vector3(0.0065, 0.0065, 0.0065), Mats.lamp(Color(1.0, 0.72, 0.35), 2.2), Vector3(0.004, 0.035, 0), Vector3.ZERO, 8)
	# The bottle, the cork with sealing wax, a turn of twine.
	var glass := Mats.glass(Color(0.55, 0.78, 0.7, 0.1), 0.04)
	glass.rim_enabled = true
	glass.rim = 1.0
	glass.rim_tint = 0.2
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	var body: PackedVector2Array = [Vector2(0, -0.158), Vector2(0.03, -0.16), Vector2(0.06, -0.166), Vector2(0.071, -0.163), Vector2(0.0775, -0.153), Vector2(0.079, -0.14), Vector2(0.079, 0.075), Vector2(0.076, 0.095), Vector2(0.066, 0.115), Vector2(0.046, 0.133), Vector2(0.031, 0.146), Vector2(0.025, 0.162), Vector2(0.0235, 0.212)]
	TP._part(b, _turn(body, 32), glass, Vector3(0, y0, 0), Vector3(0, 0, -90))
	# Light along the glass.
	var shine := StandardMaterial3D.new()
	shine.vertex_color_use_as_albedo = true
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.roughness = 0.3
	for l: Array in [[1.12, 0.1, -0.14, 0.07, 0.4], [2.5, 0.09, -0.13, 0.06, 0.3]]:
		TP._part(b, _sheet(12, 4, func(u: float, v: float) -> Vector3:
			var a: float = l[0] + (v - 0.5) * l[1] * (0.6 + 0.4 * sin(u * PI))
			return Vector3(lerpf(l[2], l[3], u), y0 + sin(a) * 0.0798, cos(a) * 0.0798), 0.0, func(uv: Vector2, _l: int) -> Color:
			return Color(0.9, 1.0, 0.97, l[4] * pow(sin(uv.x * PI) * sin(uv.y * PI), 0.6)), 1), shine, Vector3.ZERO)
	TP._part(b, _turn([Vector2(0.0235, 0.208), Vector2(0.0285, 0.21), Vector2(0.03, 0.216), Vector2(0.0285, 0.222), Vector2(0.024, 0.224), Vector2(0.02, 0.223)], 28), Mats.glass(Color(0.3, 0.48, 0.42, 0.6), 0.05), Vector3(0, y0, 0), Vector3(0, 0, -90))
	TP._part(b, _turn([Vector2(0, 0.19), Vector2(0.0195, 0.19), Vector2(0.0215, 0.224), Vector2(0.0225, 0.238), Vector2(0.02, 0.241), Vector2(0, 0.241)], 16), _worn(Color(0.68, 0.49, 0.31), Color(0.36, 0.23, 0.14), 2, 0.97, 0.0, 12.0), Vector3(0, y0, 0), Vector3(0, 0, -90))
	for k: int in 4:
		TP._part(b, ProcMesh.torus(0.0232, 0.0282, 20, 5), _cloth(TWINE), Vector3(0.166 + k * 0.0046, y0, 0), Vector3(0, 0, 90 + (k - 1) * 2))
	TP._part(b, _tube(_curve([Vector3(0.172, y0 - 0.026, 0.008), Vector3(0.174, y0 - 0.05, 0.02), Vector3(0.166, y0 - 0.074, 0.022)], 4), 0.0018, 5), _cloth(TWINE), Vector3.ZERO)
	_lump(b, Vector3(0.008, 0.01, 0.008), _cloth(TWINE), Vector3(0.166, y0 - 0.077, 0.022), Vector3.ZERO, 8)


## A flat piece cut to an outline, standing up (the outline is seen from the front).
static func _slab(outline: PackedVector2Array, thick: float) -> ArrayMesh:
	var g := Geo.new()
	var cx := Vector2.ZERO
	for p: Vector2 in outline:
		cx += p / outline.size()
	var faces: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for s: float in [-1.0, 1.0]:
		var first: int = g.v.size()
		for p: Vector2 in outline:
			g.vert(Vector3(p.x, p.y, s * thick * 0.5), Vector3(0, 0, s))
		for k: int in range(0, faces.size(), 3):
			g.tri(first + faces[k], first + faces[k + 1], first + faces[k + 2])
	var turn: float = -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for k: int in outline.size():
		var a: Vector2 = outline[k]
		var e: Vector2 = outline[(k + 1) % outline.size()]
		var out: Vector2 = Vector2(e.y - a.y, a.x - e.x).normalized() * turn
		var nn := Vector3(out.x, out.y, 0)
		var q := Vector3(0, 0, thick * 0.5)
		var pa := Vector3(a.x, a.y, 0)
		var pe := Vector3(e.x, e.y, 0)
		g.quad(g.vert(pa - q, nn), g.vert(pe - q, nn), g.vert(pe + q, nn), g.vert(pa + q, nn))
	return g.done()


# --- The planet's pearl ---------------------------------------------------------------------------

## The first pearl: in its open shell, on a small brass stand worn by handling.
static func _pearl(b: Node3D) -> void:
	var brass: Material = _worn(Color(0.68, 0.52, 0.28), Color(0.3, 0.27, 0.17), 2, 0.38, 0.75, 6.0)
	TP._part(b, _turn([Vector2(0, 0), Vector2(0.092, 0.0), Vector2(0.096, 0.004), Vector2(0.094, 0.012), Vector2(0.084, 0.016), Vector2(0.078, 0.022), Vector2(0.056, 0.028), Vector2(0.03, 0.036), Vector2(0.017, 0.048), Vector2(0.014, 0.058), Vector2(0.021, 0.064), Vector2(0.021, 0.07), Vector2(0.013, 0.075), Vector2(0.018, 0.084), Vector2(0.034, 0.09), Vector2(0, 0.091)], 36), brass, Vector3.ZERO)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		TP._part(b, _tube(_curve([Vector3(0, 0.083, 0) + d * 0.015, Vector3(0, 0.084, 0) + d * 0.045, Vector3(0, 0.096, 0) + d * 0.076], 4), 0.0055, 7), brass, Vector3.ZERO)
		_lump(b, Vector3(0.016, 0.016, 0.016), brass, Vector3(0, 0.099, 0) + d * 0.079, Vector3.ZERO, 8)
	var low := Node3D.new()
	low.position = Vector3(0, 0.158, -0.128)
	low.rotation_degrees = Vector3(4, 0, 0)
	b.add_child(low)
	_valve(low, 0)
	var top := Node3D.new()
	top.position = Vector3(0, 0.163, -0.131)
	top.rotation_degrees = Vector3(-68, 0, 0)
	top.scale = Vector3(0.97, -0.9, 0.97)
	b.add_child(top)
	_valve(top, 1)
	TP._part(b, _tube([Vector3(-0.034, 0.161, -0.132), Vector3(0.034, 0.161, -0.132)], 0.0085, 8), TP.mat(Color(0.16, 0.12, 0.09), 0.7), Vector3.ZERO)  # the hinge
	# The pearl.
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.2
	skin.metallic = 0.25
	skin.rim_enabled = true
	skin.rim = 0.25
	skin.rim_tint = 0.3
	var ball := PackedVector2Array()
	for k: int in 15:
		var a: float = lerpf(-PI * 0.5, PI * 0.5, k / 14.0)
		ball.append(Vector2(cos(a), sin(a)) * 0.05)
	TP._part(b, _turn(ball, 28, [], func(p: Vector3) -> Vector3: return p * (1.0 + 0.012 * sin(p.x * 60.0 + p.y * 40.0)), func(p: Vector3) -> Color:
		var t: float = p.y / 0.1 + 0.5
		return Color(0.58, 0.43, 0.43).lerp(Color(0.52, 0.57, 0.55), smoothstep(0.1, 0.5, t)).lerp(Color(0.68, 0.6, 0.5), smoothstep(0.5, 1.0, t))), skin, Vector3(0.004, 0.159, 0.008))


## One half of the shell, its hinge at the origin and its cup down, opening to +z.
static func _valve(b: Node3D, which: int) -> void:
	var nacre := StandardMaterial3D.new()
	nacre.vertex_color_use_as_albedo = true
	nacre.vertex_color_is_srgb = true
	nacre.roughness = 0.24
	nacre.metallic = 0.3
	var bark: Material = _worn(Color(0.46, 0.4, 0.34), Color(0.3, 0.27, 0.25), 1, 0.85, 0.0, 9.0)
	var shape: Callable = func(u: float, v: float, drop: float) -> Vector3:
		var a: float = lerpf(-1.72, 1.72, u)
		var edge: float = 0.268 * (0.42 + 0.58 * pow(maxf(cos(a * 0.56), 0.0), 0.8)) + 0.0055 * sin(a * 17.0 + which)
		var r: float = v * edge
		var cup: float = -0.047 * pow(maxf(sin(PI * pow(v, 0.92)), 0.0), 0.8) * (0.55 + 0.45 * cos(a * 0.8))
		var rib: float = 0.0032 * v * cos(a * 17.0) + 0.0016 * sin(v * 46.0) * v
		return Vector3(sin(a) * r, cup + rib + drop * (1.0 - pow(v, 5.0)), cos(a) * r)
	TP._part(b, _sheet(40, 10, func(u: float, v: float) -> Vector3: return shape.call(u, v, 0.0) as Vector3, 0.0, func(uv: Vector2, _l: int) -> Color:
		var t: float = uv.y + 0.12 * sin(uv.x * 11.0)
		var c: Color = Color(0.6, 0.58, 0.54).lerp(Color(0.45, 0.55, 0.55), 0.5 + 0.5 * sin(t * 9.0))
		c = c.lerp(Color(0.62, 0.48, 0.52), 0.6 * (0.5 + 0.5 * sin(t * 13.0 + 2.0)))
		return c.lerp(Color(0.3, 0.29, 0.27), smoothstep(0.9, 1.0, uv.y)), 0), nacre, Vector3.ZERO)
	TP._part(b, _sheet(40, 10, func(u: float, v: float) -> Vector3: return shape.call(u, v, -0.012) as Vector3, 0.0, func(uv: Vector2, _l: int) -> Color:
		return Color.WHITE.darkened(0.3 * (0.5 + 0.5 * sin(uv.y * 60.0)) * uv.y), 1), bark, Vector3.ZERO)
