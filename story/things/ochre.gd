extends RefCounted
## The things that lie at Ochre's bases (data/planets/ochre/treasures.json "kind", and Sam's three in
## data/treasures.json), one to a base, and the planet's relic: small models built from plain shapes.
## They are built in decimetres under a node scaled to a tenth, so the worn paint and the textures
## come out fine enough for a thing this small. The origin is on the ground, the front faces +z.

const TP := preload("res://story/treasure_props.gd")
const CLOTH: Shader = preload("res://art/shaders/pod_cloth.gdshader")

const STEEL := Color(0.55, 0.535, 0.5)
const IRON := Color(0.17, 0.16, 0.155)
const BRASS := Color(0.78, 0.6, 0.31)
const CREAM := Color(0.86, 0.8, 0.67)
const SAND := Color(0.66, 0.47, 0.28)
const PENCIL := Color(0.16, 0.15, 0.17, 0.9)

## Hand-drawn figures: strokes in a box 0.6 wide and 1 high, y down.
const GLYPHS: Dictionary = {
	"1": [[0.12, 0.2, 0.32, 0.02, 0.32, 1.0]],
	"2": [[0.05, 0.22, 0.15, 0.04, 0.42, 0.03, 0.54, 0.22, 0.45, 0.48, 0.04, 0.98, 0.58, 0.97]],
	"6": [[0.48, 0.03, 0.18, 0.3, 0.05, 0.68, 0.16, 0.95, 0.42, 0.97, 0.55, 0.74, 0.42, 0.52, 0.12, 0.58]],
	"7": [[0.04, 0.04, 0.56, 0.03, 0.24, 1.0]],
	"8": [[0.3, 0.48, 0.1, 0.3, 0.14, 0.07, 0.42, 0.05, 0.5, 0.28, 0.3, 0.48, 0.06, 0.7, 0.14, 0.95, 0.44, 0.96, 0.55, 0.72, 0.3, 0.48]],
	"9": [[0.5, 0.3, 0.32, 0.5, 0.1, 0.4, 0.08, 0.14, 0.3, 0.02, 0.5, 0.14, 0.5, 0.4, 0.38, 1.0]],
	"B": [[0.08, 0.02, 0.08, 0.98, 0.42, 0.95, 0.55, 0.72, 0.4, 0.5, 0.08, 0.48], [0.08, 0.02, 0.4, 0.05, 0.48, 0.25, 0.36, 0.48]],
	"S": [[0.52, 0.12, 0.3, 0.02, 0.1, 0.14, 0.14, 0.4, 0.46, 0.58, 0.52, 0.84, 0.3, 0.99, 0.05, 0.88]],
	"A": [[0.02, 1.0, 0.3, 0.02, 0.58, 1.0], [0.12, 0.66, 0.49, 0.64]],
	"M": [[0.03, 1.0, 0.1, 0.03, 0.32, 0.62, 0.54, 0.02, 0.62, 1.0]],
}

static var _made: Dictionary = {}
static var _noise: FastNoiseLite


## Builds `kind` into `b`. False if it is not one of Ochre's.
static func build(kind: String, b: Node3D) -> bool:
	var s := Node3D.new()
	s.name = "Model"
	s.scale = Vector3.ONE * 0.1
	match kind:
		"lunch_tin": _lunch_tin(s)
		"shift_tally": _shift_tally(s)
		"dust_goggles": _dust_goggles(s)
		"peach_windmill": _peach_windmill(s)
		"mirror_egg": _mirror_egg(s)
		"order_bell": _order_bell(s)
		"furnace_clogs": _furnace_clogs(s)
		"rain_gauge": _rain_gauge(s)
		"ochre_glass": _ochre_glass(s)
		_:
			s.free()
			return false
	b.add_child(s)
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float({"lunch_tin": 0.21, "shift_tally": 0.21, "dust_goggles": 0.13, "peach_windmill": 0.44,
		"mirror_egg": 0.21, "order_bell": 0.14, "furnace_clogs": 0.15, "rain_gauge": 0.4, "ochre_glass": 0.33}.get(kind, 0.0))


# --- Shapes ----------------------------------------------------------------------------------

static func _n(p: Vector3, f: float = 1.0) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 42
		_noise.frequency = 1.0
		_noise.fractal_octaves = 3
	return _noise.get_noise_3dv(p * f)


## A surface through rows of points (each row runs round, the next lies further along). Edges sharper
## than `crease` degrees stay sharp. `tint` gives the colour at a point.
static func _skin(rows: Array, closed: bool = true, tint: Callable = Callable(), warp: Callable = Callable(), crease: float = 42.0) -> ArrayMesh:
	var rn: int = rows.size() - 1
	var row0: PackedVector3Array = rows[0]
	var m: int = row0.size()
	var cn: int = m if closed else m - 1
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for r: PackedVector3Array in rows:
		for p: Vector3 in r:
			cols.append(tint.call(p) if tint.is_valid() else Color.WHITE)
			pts.append(warp.call(p) if warp.is_valid() else p)
	var fn := PackedVector3Array()
	for i: int in rn:
		for j: int in cn:
			var k: int = (j + 1) % m
			fn.append((pts[(i + 1) * m + k] - pts[i * m + j]).cross(pts[(i + 1) * m + j] - pts[i * m + k]).normalized())
	var lim: float = cos(deg_to_rad(crease))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rn:
		for j: int in cn:
			var own: Vector3 = fn[i * cn + j]
			if own == Vector3.ZERO:
				continue
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var nn := Vector3.ZERO
				for di: int in [i + c.x - 1, i + c.x]:
					for dj: int in [j + c.y - 1, j + c.y]:
						if di < 0 or di >= rn or (not closed and (dj < 0 or dj >= cn)):
							continue
						var o: Vector3 = fn[di * cn + posmod(dj, cn)]
						if o.dot(own) > lim:
							nn += o
				var at: int = (i + c.x) * m + (j + c.y) % m
				st.set_normal(nn.normalized())
				st.set_color(cols[at])
				st.set_uv(Vector2(float(j + c.y) / cn, 1.0 - float(i + c.x) / rn))
				st.add_vertex(pts[at])
	st.index()
	return st.commit()


## Turned on a lathe: `prof` is (radius, height) from the middle of the underside, up the outside.
static func _lathe(prof: Array, segs: int = 28, tint: Callable = Callable(), warp: Callable = Callable()) -> ArrayMesh:
	var rows: Array = []
	for q: Vector2 in prof:
		var r := PackedVector3Array()
		for j: int in segs:
			var a: float = TAU * j / segs
			r.append(Vector3(sin(a) * q.x, q.y, cos(a) * q.x))
		rows.append(r)
	return _skin(rows, true, tint, warp)


## An outline (counter-clockwise in x and y) given a thickness along z, its edges broken by `bev`.
static func _slab(poly: PackedVector2Array, thick: float, bev: float = 0.02, cuts: int = 1, tint: Callable = Callable(), warp: Callable = Callable()) -> ArrayMesh:
	var c := Vector2.ZERO
	for p: Vector2 in poly:
		c += p / poly.size()
	var h: float = thick * 0.5
	var steps: Array = [[-h, -1.0], [-h, bev]]
	for i: int in cuts + 1:
		steps.append([lerpf(-h + bev, h - bev, float(i) / cuts), 0.0])
	steps.append_array([[h, bev], [h, -1.0]])
	var rows: Array = []
	for s: Array in steps:
		var r := PackedVector3Array()
		for p: Vector2 in poly:
			var d: Vector2 = p - c
			var q: Vector2 = c if s[1] < 0.0 else c + d * (1.0 - float(s[1]) / maxf(d.length(), 0.001))
			r.append(Vector3(q.x, q.y, s[0]))
		rows.append(r)
	return _skin(rows, true, tint, warp)


## A bent rod through `path`; `flat` squashes it across, `radii` lets it taper.
static func _tube(path: Array, rad: float, segs: int = 8, flat: float = 1.0, radii: Array = [], tint: Callable = Callable()) -> ArrayMesh:
	var rows: Array = []
	var x := Vector3.ZERO
	for i: int in path.size():
		var p: Vector3 = path[i]
		var t: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		if i == 0:
			x = (Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.BACK)
		x = (x - t * x.dot(t)).normalized()
		var z: Vector3 = x.cross(t)
		var rr: float = float(radii[i]) if not radii.is_empty() else rad
		var r := PackedVector3Array()
		var mid := PackedVector3Array()
		for j: int in segs:
			var a: float = TAU * j / segs
			r.append(p + (x * sin(a) + z * cos(a) * flat) * rr)
			mid.append(p)
		if i == 0:
			rows.append(mid)
		rows.append(r)
		if i == path.size() - 1:
			rows.append(mid)
	return _skin(rows, true, tint)


## A smooth path through a few points.
static func _curve(ks: Array, per: int = 5) -> Array:
	var out: Array = []
	for i: int in ks.size() - 1:
		for k: int in per:
			out.append((ks[i] as Vector3).cubic_interpolate(ks[i + 1], ks[maxi(i - 1, 0)], ks[mini(i + 2, ks.size() - 1)], float(k) / per))
	out.append(ks[-1])
	return out


## A strap: `half` is half its width at every point of the path.
static func _strap(path: Array, half: Vector3, thick: float) -> ArrayMesh:
	var rows: Array = []
	for i: int in path.size():
		var t: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var o: Vector3 = half.cross(t).normalized() * thick * 0.5
		var p: Vector3 = path[i]
		rows.append(PackedVector3Array([p - half - o, p + half - o, p + half + o, p - half + o]))
	return _skin(rows, true)


static func _oval(rx: float, ry: float, segs: int = 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for j: int in segs:
		out.append(Vector2(cos(TAU * j / segs) * rx, sin(TAU * j / segs) * ry))
	return out


## The same small mesh at many places, as one.
static func _many(m: Mesh, at: Array) -> ArrayMesh:
	return ProcMesh.merge(at.map(func(t: Transform3D) -> Dictionary: return ProcMesh.part(m, t)))


static func _group(parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = rot
	parent.add_child(g)
	return g


## Lets a tipped thing down until its lowest point touches the ground.
static func _settle(g: Node3D) -> void:
	var low: float = INF
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = mi.transform
		var p: Node3D = mi.get_parent()
		while p != g:
			t = p.transform * t
			p = p.get_parent()
		t = g.transform * t
		for v: Vector3 in mi.mesh.get_faces():
			low = minf(low, (t * v).y)
	g.position.y -= low


# --- Surfaces --------------------------------------------------------------------------------

## A plain surface with a scanned texture over it; colours of the mesh multiply in.
static func _tex(id: String, col: Color, rough: float, metal: float = 0.0, scale: float = 0.6, bump: float = 0.6) -> StandardMaterial3D:
	var key: String = "%s_%s_%.2f_%.2f_%.2f_%.2f" % [id, col.to_html(), rough, metal, scale, bump]
	if not _made.has(key):
		var m := _flat(col, rough, metal).duplicate() as StandardMaterial3D
		m.albedo_texture = AssetLib.tex(id, "diff")
		m.normal_enabled = true
		m.normal_texture = AssetLib.tex(id, "nor_gl")
		m.normal_scale = bump
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		_made[key] = m
	return _made[key]


static func _flat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var key: String = "flat_%s_%.2f_%.2f" % [col.to_html(), rough, metal]
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		_made[key] = m
	return _made[key]


## Metal that has been handled: bright where it is rubbed, dull and dark in patches.
static func _rubbed(col: Color, rough: float = 0.36, metal: float = 0.45) -> StandardMaterial3D:
	var key: String = "rub_%s_%.2f_%.2f" % [col.to_html(), rough, metal]
	if not _made.has(key):
		var m := _flat(col, rough, metal).duplicate() as StandardMaterial3D
		m.albedo_texture = _speckle("rubbed", Vector2i(128, 128), 0.06, 0.64, 0.42)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.7
		_made[key] = m
	return _made[key]


## Old wood, its grain along x (or along y).
static func _wood(col: Color, upright: bool = false) -> StandardMaterial3D:
	var key: String = "wood_%s_%s" % [col.to_html(), upright]
	if not _made.has(key):
		var m := _flat(col, 0.82).duplicate() as StandardMaterial3D
		m.albedo_texture = _speckle("grain_%s" % upright, Vector2i(256, 14) if upright else Vector2i(14, 256), 0.09, 0.5, 0.75)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.55
		_made[key] = m
	return _made[key]


## A grey texture that repeats: noise of the given grain, from `low` up by `span`, drawn square.
static func _speckle(key: String, size: Vector2i, freq: float, low: float, span: float) -> ImageTexture:
	if not _made.has("img_" + key):
		var n := FastNoiseLite.new()
		n.seed = 7
		n.frequency = freq
		n.fractal_octaves = 5
		n.fractal_gain = 0.62
		var im: Image = n.get_seamless_image(size.x, size.y)
		im.resize(maxi(size.x, size.y), maxi(size.x, size.y), Image.INTERPOLATE_CUBIC)
		im.convert(Image.FORMAT_L8)
		var px: PackedByteArray = im.get_data()
		for i: int in px.size():
			px[i] = mini(255, int(low * 255.0 + px[i] * span))
		im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_L8, px)
		im.generate_mipmaps()
		_made["img_" + key] = ImageTexture.create_from_image(im)
	return _made["img_" + key]


static func _cloth(col: Color, soil: float = 0.5) -> ShaderMaterial:
	var key: String = "cloth_%s_%.2f" % [col.to_html(), soil]
	if not _made.has(key):
		var m := ShaderMaterial.new()
		m.shader = CLOTH
		m.set_shader_parameter("cloth_color", col)
		m.set_shader_parameter("soil", soil)
		_made[key] = m
	return _made[key]


static func _paint(col: Color, coverage: float = 0.72, rust: float = 0.35, seed_: float = 0.0, grime: float = 0.35) -> ShaderMaterial:
	var key: String = "paint_%s_%.2f_%.2f_%.1f_%.2f" % [col.to_html(), coverage, rust, seed_, grime]
	if not _made.has(key):
		var m := Mats.worn_paint(col, coverage, rust, seed_, grime)
		m.set_shader_parameter("dust", 0.3)
		_made[key] = m
	return _made[key]


## See-through glass, drawn after what is behind it.
static func _glass(col: Color, rough: float = 0.06, order: int = 1) -> StandardMaterial3D:
	var key: String = "glass_%s_%.2f_%d" % [col.to_html(), rough, order]
	if not _made.has(key):
		var m := Mats.glass(col, rough)
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.render_priority = order
		_made[key] = m
	return _made[key]


# --- Drawn things: labels, figures, pencil ---------------------------------------------------

static func _image(key: String, size: Vector2i, ground: Color, draw: Callable) -> ImageTexture:
	if not _made.has("img_" + key):
		var im := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		im.fill(ground)
		draw.call(im)
		im.generate_mipmaps()
		_made["img_" + key] = ImageTexture.create_from_image(im)
	return _made["img_" + key]


static func _print(key: String, size: Vector2i, ground: Color, draw: Callable, rough: float = 0.85) -> StandardMaterial3D:
	if not _made.has("print_" + key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _image(key, size, ground, draw)
		m.albedo_color = Color(0.8, 0.79, 0.77)
		m.roughness = rough
		if ground.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_made["print_" + key] = m
	return _made["print_" + key]


## A line through pts (x, y, x, y ... in pixels after `at` and `by`), its edge a little uneven.
static func _stroke(im: Image, pts: Array, w: float, col: Color, at: Vector2 = Vector2.ZERO, by: float = 1.0) -> void:
	for i: int in range(0, pts.size() - 2, 2):
		var a: Vector2 = at + Vector2(pts[i], pts[i + 1]) * by
		var b: Vector2 = at + Vector2(pts[i + 2], pts[i + 3]) * by
		var box: Rect2i = Rect2i(Rect2(a, Vector2.ZERO).expand(b).grow(w + 1.0)).intersection(Rect2i(Vector2i.ZERO, im.get_size()))
		for y: int in range(box.position.y, box.end.y):
			for x: int in range(box.position.x, box.end.x):
				var p := Vector2(x + 0.5, y + 0.5)
				var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				var k: float = clampf(w * 0.5 - d + 0.5 + _n(Vector3(x, y, 1.0), 0.4) * 0.8, 0.0, 1.0) * col.a
				if k > 0.0:
					var was: Color = im.get_pixel(x, y)
					var now: Color = was.lerp(Color(col, 1.0), k)
					if was.a < 0.02:
						now = Color(col, k)
					now.a = maxf(was.a, k)
					im.set_pixel(x, y, now)


static func _write(im: Image, text: String, at: Vector2, h: float, w: float, col: Color) -> void:
	for ch: String in text:
		for s: Array in GLYPHS.get(ch, []):
			_stroke(im, s, w, col, at, h)
		at.x += h * 0.82


static func _blot(im: Image, c: Vector2, r: Vector2, col: Color) -> void:
	for y: int in range(maxi(0, int(c.y - r.y - 1)), mini(im.get_height(), int(c.y + r.y + 2))):
		for x: int in range(maxi(0, int(c.x - r.x - 1)), mini(im.get_width(), int(c.x + r.x + 2))):
			var d: float = Vector2((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y).length()
			var k: float = clampf((1.0 - d) * minf(r.x, r.y), 0.0, 1.0) * col.a
			if k > 0.0:
				var was: Color = im.get_pixel(x, y)
				im.set_pixel(x, y, Color(was.lerp(Color(col, 1.0), k), maxf(was.a, k)))


static func _sheet(parent: Node3D, size: Vector2, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return TP._part(parent, q, m, pos, rot)


# --- Sam Okafor, B shift ---------------------------------------------------------------------

## A miner's domed lunch tin with a dent in the lid, his name on a strip of tape, and a padlock.
static func _lunch_tin(b: Node3D) -> void:
	var grey := _paint(Color(0.27, 0.3, 0.31), 0.66, 0.4, 2.0)
	var orange := _paint(Color(0.86, 0.4, 0.13), 0.66, 0.4, 4.0)
	var steel := _rubbed(STEEL)
	var lid := PackedVector2Array([Vector2(-0.76, 0.0), Vector2(0.76, 0.0)])
	for k: int in 24:
		var a: float = PI * (k + 0.5) / 24.0
		lid.append(Vector2(cos(a) * 0.76, 0.1 + sin(a) * 0.62))
	var dent := func(p: Vector3) -> Vector3:  # in the lid's own space, z runs along the tin
		var d: float = p.distance_to(Vector3(-0.5, 0.56, 0.82))
		return p - Vector3(-0.7, 0.75, 0.1) * 0.24 * exp(-d * d * 24.0)
	TP._part(b, ProcMesh.rounded_box(Vector3(2.6, 1.0, 1.5), 0.09, 3), grey, Vector3(0, 0.52, 0))
	TP._part(b, _slab(lid, 2.62, 0.06, 26, Callable(), dent), grey, Vector3(0, 1.0, 0), Vector3(0, 90, 0))
	# The orange band, up the front, over the lid and down the back.
	TP._part(b, ProcMesh.rounded_box(Vector3(0.3, 0.96, 1.524), 0.05, 2), orange, Vector3(-0.92, 0.51, 0))
	var over := PackedVector2Array()
	for p: Vector2 in lid:
		over.append(Vector2(p.x * 1.012, p.y * 1.014))
	TP._part(b, _slab(over, 0.3, 0.008), orange, Vector3(-0.92, 1.0, 0), Vector3(0, 90, 0))
	# Rolled rims where lid and tin meet, and the foot.
	TP._part(b, ProcMesh.rounded_box(Vector3(2.7, 0.075, 1.6), 0.036, 2), steel, Vector3(0, 0.985, 0))
	TP._part(b, ProcMesh.rounded_box(Vector3(2.64, 0.06, 1.55), 0.028, 2), _rubbed(IRON.lightened(0.15)), Vector3(0, 0.03, 0))
	# The handle: a wire bail with a worn wooden grip, folded a little to the back.
	var top := _group(b, Vector3(0, 1.7, 0), Vector3(-14, 0, 0))
	TP._part(top, _tube(_curve([Vector3(-0.56, 0, 0), Vector3(-0.58, 0.22, 0), Vector3(-0.44, 0.4, 0), Vector3(0, 0.42, 0), Vector3(0.44, 0.4, 0), Vector3(0.58, 0.22, 0), Vector3(0.56, 0, 0)], 4), 0.035, 7), steel, Vector3.ZERO)
	TP._part(top, _tube([Vector3(-0.36, 0.415, 0), Vector3(-0.3, 0.42, 0), Vector3(0, 0.425, 0), Vector3(0.3, 0.42, 0), Vector3(0.36, 0.415, 0)], 0.09, 12, 1.0, [0.07, 0.09, 0.1, 0.09, 0.07]), _wood(Color(0.5, 0.33, 0.2)), Vector3.ZERO)
	for sx: float in [-0.56, 0.56]:
		TP._part(b, ProcMesh.rounded_box(Vector3(0.24, 0.07, 0.2), 0.03, 2), steel, Vector3(sx, 1.715, 0))
	# Two catches; one of them has a padlock.
	for sx: float in [-0.42, 0.72]:
		TP._part(b, ProcMesh.rounded_box(Vector3(0.22, 0.2, 0.05), 0.02, 2), steel, Vector3(sx, 1.15, 0.775))
		TP._part(b, ProcMesh.rounded_box(Vector3(0.2, 0.3, 0.05), 0.02, 2), steel, Vector3(sx, 0.78, 0.775))
		TP._part(b, _tube(_curve([Vector3(-0.07, 0.2, 0), Vector3(-0.07, -0.1, 0.04), Vector3(0.07, -0.1, 0.04), Vector3(0.07, 0.2, 0)], 3), 0.018, 6), steel, Vector3(sx, 0.96, 0.81))
	var lock := _group(b, Vector3(0.72, 0.6, 0.88), Vector3(-4, 0, 7))
	TP._part(lock, ProcMesh.rounded_box(Vector3(0.36, 0.3, 0.14), 0.05, 3), _rubbed(BRASS), Vector3(0, -0.08, 0))
	TP._part(lock, _tube(_curve([Vector3(-0.1, 0.05, 0), Vector3(-0.1, 0.18, 0), Vector3(0, 0.27, 0), Vector3(0.1, 0.18, 0), Vector3(0.1, 0.05, 0)], 3), 0.028, 7), steel, Vector3.ZERO)
	TP._part(lock, _slab(PackedVector2Array([Vector2(-0.016, -0.06), Vector2(0.016, -0.06), Vector2(0.03, 0.03), Vector2(0, 0.06), Vector2(-0.03, 0.03)]), 0.01, 0.002), _flat(Color(0.08, 0.07, 0.06), 0.9), Vector3(0, -0.09, 0.072))
	# His name on a strip of cloth tape that follows the lid.
	var rows: Array = []
	for i: int in 6:
		var a: float = deg_to_rad(22.0 + i * 6.5)
		var r := PackedVector3Array()
		for x: float in [-0.44, 0.0, 0.5]:
			r.append(Vector3(x, 1.1 + sin(a) * 0.628 + x * 0.03, cos(a) * 0.772))
		rows.append(r)
	TP._part(b, _skin(rows, false), _print("sam_tape", Vector2i(128, 56), Color(0.72, 0.63, 0.47), func(im: Image) -> void:
		for k: int in 60:
			_blot(im, Vector2((k * 37) % 128, (k * 23) % 56), Vector2(9, 5), Color(0.5, 0.4, 0.27, 0.12))
		_write(im, "SAM", Vector2(20, 11), 33, 4.4, Color(0.12, 0.11, 0.13, 0.95))), Vector3.ZERO)


## One end of the shift board: a brass tag on its hook, and an empty hook that has lost its tag to
## somebody who went home.
static func _shift_tally(b: Node3D) -> void:
	var g := _group(b, Vector3.ZERO, Vector3(-9, 0, 0))
	var board := _wood(Color(0.5, 0.44, 0.36))
	for k: int in 2:
		var poly := PackedVector2Array([Vector2(-1.2, 0.01), Vector2(1.2, 0.01)])
		for i: int in 9:  # the end that broke when it came off the wall
			poly.append(Vector2(1.2 - 0.16 * absf(_n(Vector3(i * 0.9, k * 5.0, 2.0))) * 2.0 - (0.09 if i in [2, 3, 7] else 0.0), 0.05 + i * 0.105 + 0.03 * (i % 2)))
		poly.append_array([Vector2(1.2, 0.98), Vector2(-1.2, 0.98), Vector2(-1.2, 0.5)])
		TP._part(g, _slab(poly, 0.16, 0.025), board, Vector3(0, k * 1.0, 0))
	for sx: float in [-0.95, 0.7]:
		TP._part(g, ProcMesh.rounded_box(Vector3(0.2, 1.75, 0.12), 0.03, 2), _wood(Color(0.42, 0.33, 0.25), true), Vector3(sx, 1.0, -0.14))
	TP._part(g, ProcMesh.rounded_box(Vector3(2.35, 0.13, 0.3), 0.04, 2), _paint(Color(0.86, 0.42, 0.14), 0.62, 0.4, 3.0), Vector3(-0.04, 2.0, 0.02))
	# Painted figures over each hook, and the clean ring where a tag used to rub.
	TP._part(g, _slab(PackedVector2Array([Vector2(-1.1, 0), Vector2(1.02, 0), Vector2(1.02, 0.4), Vector2(-1.1, 0.4)]), 0.02, 0.006), _paint(Color(0.74, 0.69, 0.57), 0.66, 0.5, 6.0, 0.2), Vector3(0, 1.48, 0.085))
	var figs := _print("shift_figs", Vector2i(200, 44), Color(0.2, 0.2, 0.2, 0.0), func(im: Image) -> void:
		_write(im, "17", Vector2(34, 7), 29, 5.0, Color(0.13, 0.14, 0.15, 0.95))
		_write(im, "18", Vector2(136, 7), 29, 5.0, Color(0.13, 0.14, 0.15, 0.95)))
	_sheet(g, Vector2(2.1, 0.46), figs, Vector3(-0.04, 1.675, 0.101))
	_sheet(g, Vector2(0.96, 0.96), _print("shift_ghost", Vector2i(64, 64), Color(0.7, 0.6, 0.45, 0.0), func(im: Image) -> void:
		_blot(im, Vector2(32, 32), Vector2(30, 30), Color(0.66, 0.53, 0.38, 0.55))
		_stroke(im, range(0, 58).map(func(i: int) -> float: return 32.0 + 27.0 * (cos(i / 2 * TAU / 28.0) if i % 2 == 0 else sin(i / 2 * TAU / 28.0))), 3.0, Color(0.2, 0.14, 0.09, 0.75))), Vector3(0.52, 0.72, 0.083))
	var steel := _rubbed(STEEL.darkened(0.15))
	var hook: Array = _curve([Vector3(0, 0.05, 0), Vector3(0, 0.04, 0.16), Vector3(0, -0.05, 0.25), Vector3(0, 0.0, 0.34), Vector3(0, 0.1, 0.35)], 4)
	for sx: float in [-0.52, 0.52]:
		TP._part(g, ProcMesh.cyl(0.1, 0.11, 0.03, 14), steel, Vector3(sx, 1.36, 0.095), Vector3(90, 0, 0))
		TP._part(g, _tube(hook, 0.034, 7), steel, Vector3(sx, 1.34, 0.08))
	# The tag: rim raised, figures stamped, one edge bent.
	var bend := func(p: Vector3) -> Vector3: return p + Vector3(0, 0.1 * pow(maxf(0.0, (p.x - 0.18) * 2.0), 2.0), 0)
	var tag := _group(g, Vector3(-0.52, 1.3, 0.32), Vector3(5, 0, -5))
	TP._part(tag, _tube(_curve([Vector3(0, 0.02, 0.02), Vector3(-0.1, -0.08, 0.01), Vector3(-0.06, -0.2, 0.01), Vector3(0, -0.23, -0.05), Vector3(0.06, -0.2, 0.01), Vector3(0.1, -0.08, 0.01), Vector3(0, 0.02, 0.02)], 3), 0.017, 6), steel, Vector3.ZERO)
	TP._part(tag, _lathe([Vector2(0, -0.035), Vector2(0.5, -0.035), Vector2(0.535, -0.015), Vector2(0.535, 0.03), Vector2(0.51, 0.045), Vector2(0.475, 0.045), Vector2(0.45, 0.02), Vector2(0.2, 0.02), Vector2(0, 0.02)], 36, func(p: Vector3) -> Color:
		return Color(0.72, 0.68, 0.6) if absf(Vector2(p.x, p.z).length() - 0.45) < 0.02 else Color.WHITE, bend), _rubbed(BRASS, 0.3, 0.5), Vector3(0, -0.69, 0), Vector3(90, 0, 0))
	TP._part(tag, ProcMesh.torus(0.045, 0.085, 14, 6), _rubbed(BRASS, 0.3, 0.5), Vector3(0, -0.29, 0.02), Vector3(90, 0, 0))
	TP._part(tag, ProcMesh.cyl(0.05, 0.05, 0.01, 12), _flat(Color(0.07, 0.05, 0.04), 1.0), Vector3(0, -0.29, 0.018), Vector3(90, 0, 0))
	_sheet(tag, Vector2(0.8, 0.8), _print("tag_figs", Vector2i(96, 96), Color(0.2, 0.13, 0.06, 0.0), func(im: Image) -> void:
		_write(im, "B", Vector2(39, 24), 20, 3.4, Color(0.2, 0.12, 0.05, 0.95))
		_write(im, "17", Vector2(24, 50), 30, 5.0, Color(0.2, 0.12, 0.05, 0.95))
		_stroke(im, [14, 36, 26, 30], 1.0, Color(1.0, 0.9, 0.65, 0.8))
		_stroke(im, [66, 82, 80, 66], 1.0, Color(1.0, 0.9, 0.65, 0.8)), 0.5), Vector3(0, -0.69, 0.026))
	# What keeps it standing: a bent bracket behind.
	TP._part(b, _tube([Vector3(-0.1, 1.5, -0.42), Vector3(-0.1, 0.8, -0.72), Vector3(-0.1, 0.05, -1.0), Vector3(-0.1, 0.04, -0.6)], 0.06, 6, 0.5), _paint(IRON, 0.4, 0.6, 1.0), Vector3.ZERO)
	_settle(g)


## Dust goggles with one dark lens for each sun, sand still in the bottom of them.
static func _dust_goggles(b: Node3D) -> void:
	var rubber := _tex("asphalt_02", Color(0.2, 0.17, 0.15), 0.9, 0.0, 0.5, 0.3)
	var steel := _rubbed(STEEL)
	var rim := func(p: Vector3) -> Vector3:  # the milled edge you turn to change a lens
		return p if Vector2(p.x, p.z).length() < 0.6 else p * (Vector3.ONE + Vector3(0.011, 0, 0.011) * sin(atan2(p.x, p.z) * 20.0))
	for i: int in 2:
		var sx: float = -0.68 if i == 0 else 0.68
		var cup := _group(b, Vector3(sx, 0.68, 0.0), Vector3(76, signf(sx) * 9.0, 0))
		TP._part(cup, _lathe([Vector2(0.5, -0.52), Vector2(0.6, -0.56), Vector2(0.68, -0.5), Vector2(0.66, -0.4), Vector2(0.55, -0.24), Vector2(0.56, 0.02), Vector2(0.5, 0.04)], 26), rubber, Vector3.ZERO).scale = Vector3(1, 1, 0.94)
		TP._part(cup, _lathe([Vector2(0.52, -0.08), Vector2(0.61, -0.07), Vector2(0.635, -0.04), Vector2(0.635, 0.1), Vector2(0.6, 0.14), Vector2(0.53, 0.14), Vector2(0.5, 0.1), Vector2(0.49, 0.03)], 80, Callable(), rim), steel, Vector3.ZERO)
		var lens: Color = Color(0.4, 0.17, 0.04) if i == 0 else Color(0.09, 0.19, 0.15)
		var lm := _flat(lens, 0.07, 0.15)
		lm.clearcoat_enabled = true
		TP._part(cup, _lathe([Vector2(0.51, 0.04), Vector2(0.42, 0.075), Vector2(0.28, 0.105), Vector2(0.14, 0.12), Vector2(0, 0.125)], 26, func(p: Vector3) -> Color:
			return Color(0.35, 0.33, 0.33).lerp(Color(1.15, 1.1, 1.0), smoothstep(-0.3, 0.5, p.z + p.x * 0.4))), lm, Vector3.ZERO)
		# Both suns, caught in the glass, and a scratch.
		_sheet(cup, Vector2(0.6, 0.6), _print("two_suns", Vector2i(96, 96), Color(1.0, 0.93, 0.8, 0.0), func(im: Image) -> void:
			for r: float in [9.5, 8.5, 7.5, 6.0]:
				_blot(im, Vector2(34, 28), Vector2(r, r * 0.86), Color(1.0, 0.95, 0.84, 0.25 if r > 7.0 else 0.95))
			for r: float in [5.2, 4.4, 3.4]:
				_blot(im, Vector2(58, 20), Vector2(r, r * 0.86), Color(1.0, 0.84, 0.62, 0.3 if r > 4.0 else 0.95))
			_stroke(im, [52, 60, 78, 44], 1.2, Color(1.0, 0.95, 0.85, 0.4))
			_stroke(im, [60, 61, 74, 53], 1.0, Color(1.0, 0.95, 0.85, 0.3))), Vector3(0, 0.13, -0.02), Vector3(-90, 0, 0))
		# Sand, up against the glass.
		var pile := PackedVector2Array()
		for k: int in 11:
			var a: float = deg_to_rad(214.0 + k * 10.8)
			pile.append(Vector2(cos(a), sin(a)) * 0.488)
		for k: int in 6:
			var u: float = (k + 0.5) / 6.0
			pile.append(Vector2(lerpf(0.36, -0.36, u), -0.27 - 0.05 * sin(u * PI) + 0.03 * sin(u * 9.0 + i * 2.0)))
		TP._part(cup, _slab(pile, 0.05, 0.012), _tex("sand_01", Color(1.0, 0.86, 0.68), 1.0, 0.0, 1.2, 0.8), Vector3(0, 0.082, 0), Vector3(-90, 0, 0))
		# Air holes with little hoods, and the lug the strap goes through.
		TP._part(cup, _many(ProcMesh.cyl(0.035, 0.035, 0.05, 8), [0.0, 1.0, 2.0, 3.0].map(func(k: float) -> Transform3D:
			var a: float = signf(sx) * deg_to_rad(38.0 + k * 21.0)
			return Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(sin(a) * 0.56, -0.14, cos(a) * -0.0 - 0.0 + cos(a) * 0.56)))), steel, Vector3.ZERO)
		TP._part(b, _tube(_curve([Vector3(0, 0.22, 0.12), Vector3(0.12 * signf(sx), 0.22, 0), Vector3(0.12 * signf(sx), -0.22, 0), Vector3(0, -0.22, 0.12)], 3), 0.032, 6), steel, Vector3(sx + signf(sx) * 0.6, 0.62, -0.26))
	# The nose bridge: a leather tab laced between the cups.
	TP._part(b, _strap(_curve([Vector3(-0.2, 0.74, -0.02), Vector3(0, 0.8, 0.1), Vector3(0.2, 0.74, -0.02)], 4), Vector3(0, 0.12, 0.02), 0.05), _tex("dirt", Color(0.62, 0.42, 0.28), 0.8, 0.0, 0.7, 0.5), Vector3.ZERO)
	# The strap, slack behind them, with its buckle.
	var way: Array = _curve([Vector3(1.38, 0.62, -0.24), Vector3(1.52, 0.5, -0.75), Vector3(1.1, 0.32, -1.5), Vector3(0.1, 0.24, -1.72), Vector3(-1.0, 0.27, -1.45), Vector3(-1.5, 0.48, -0.8), Vector3(-1.38, 0.62, -0.24)], 6)
	TP._part(b, _strap(way, Vector3(0, 0.19, 0), 0.05), _cloth(Color(0.72, 0.33, 0.12), 0.35), Vector3.ZERO)
	TP._part(b, _strap(way, Vector3(0, 0.045, 0), 0.062), _cloth(Color(0.8, 0.72, 0.56), 0.4), Vector3.ZERO)
	var bk := _group(b, Vector3(1.5, 0.49, -0.86), Vector3(0, 104, 0))
	TP._part(bk, _tube([Vector3(-0.15, -0.25, 0.03), Vector3(-0.15, 0.25, 0.03), Vector3(0.15, 0.25, 0.03), Vector3(0.15, -0.25, 0.03), Vector3(-0.15, -0.25, 0.03)], 0.032, 6), steel, Vector3.ZERO)
	TP._part(bk, _tube([Vector3(0, -0.24, 0.05), Vector3(0, 0.24, 0.05)], 0.025, 6), steel, Vector3.ZERO)
	_settle(b)


# --- The later bases -------------------------------------------------------------------------

static func _peach(im: Image, c: Vector2, r: float) -> void:
	_blot(im, c, Vector2(r, r * 0.95), Color(0.89, 0.5, 0.2))
	_blot(im, c + Vector2(-r * 0.3, r * 0.1), Vector2(r * 0.6, r * 0.75), Color(0.8, 0.27, 0.15, 0.6))
	_blot(im, c + Vector2(r * 0.35, -r * 0.3), Vector2(r * 0.4, r * 0.35), Color(0.97, 0.76, 0.4, 0.8))
	_stroke(im, [0.05, -0.9, -0.12, -0.3, 0.02, 0.5], r * 0.1, Color(0.55, 0.2, 0.1, 0.8), c, r)
	_blot(im, c + Vector2(r * 0.55, -r * 1.02), Vector2(r * 0.6, r * 0.24), Color(0.3, 0.4, 0.2))


## A windmill cut out of one peach tin and stood in another. The pump minder slept by it.
static func _peach_windmill(b: Node3D) -> void:
	var tin := _rubbed(Color(0.68, 0.66, 0.61), 0.32, 0.5)
	var stain := func(p: Vector3) -> Color:
		var k: float = clampf(_n(p, 1.6) * 2.2 - 0.25, 0.0, 1.0)
		return Color.WHITE.lerp(Color(0.6, 0.33, 0.17), k)
	# The tin it stands in: ribs, label, lid cut off, filled with gravel.
	TP._part(b, _lathe([Vector2(0, 0.03), Vector2(0.62, 0.03), Vector2(0.66, 0.0), Vector2(0.7, 0.03), Vector2(0.7, 0.07), Vector2(0.665, 0.1), Vector2(0.665, 0.2), Vector2(0.65, 0.24), Vector2(0.665, 0.28), Vector2(0.665, 1.12), Vector2(0.65, 1.16), Vector2(0.665, 1.2), Vector2(0.665, 1.3), Vector2(0.7, 1.33), Vector2(0.7, 1.37), Vector2(0.66, 1.39), Vector2(0.63, 1.36), Vector2(0.63, 1.2)], 32, stain), tin, Vector3.ZERO)
	var rows: Array = []
	for y: float in [0.27, 0.7, 1.13]:
		var r := PackedVector3Array()
		for j: int in 33:
			var a: float = TAU * (j / 32.0) * 0.93 - 2.6
			var torn: float = (_n(Vector3(j * 0.9, 0, 0)) * 0.2 if y > 1.0 else 0.0) + (-0.32 * exp(-pow(j - 25.0, 2.0) * 0.5) if y > 1.0 else 0.0)
			r.append(Vector3(sin(a) * 0.674, y + minf(torn, 0.0), cos(a) * 0.674))
		rows.append(r)
	var label := _print("peach_label", Vector2i(384, 88), Color(0.87, 0.79, 0.6), func(im: Image) -> void:
		for x: int in 384:  # faded unevenly, dirty at the bottom
			for y: int in 88:
				var c: Color = im.get_pixel(x, y)
				if y < 12 or y > 75:
					c = Color(0.36, 0.46, 0.36)
				if y == 14 or y == 73:
					c = Color(0.75, 0.36, 0.18)
				im.set_pixel(x, y, c.darkened(clampf(_n(Vector3(x, y, 0), 0.05) * 0.5 + 0.06, 0.0, 0.4)))
		for k: int in 4:
			_peach(im, Vector2(48 + k * 96, 48), 21)
			_peach(im, Vector2(82 + k * 96, 53), 13))
	label.cull_mode = BaseMaterial3D.CULL_DISABLED
	TP._part(b, _skin(rows, false), label, Vector3.ZERO)
	TP._part(b, _lathe([Vector2(0.64, 1.18), Vector2(0.45, 1.27), Vector2(0.2, 1.3), Vector2(0, 1.3)], 18, Callable(), func(p: Vector3) -> Vector3: return p + Vector3(0, _n(p, 5.0) * 0.08, 0)), _tex("dry_ground_rocks", Color(1.0, 0.8, 0.6), 1.0, 0.0, 0.9, 1.0), Vector3.ZERO)
	TP._part(b, _many(ProcMesh.sphere(0.1, 7, 4), range(7).map(func(k: int) -> Transform3D:
		return Transform3D(Basis(Vector3(1, 2, 0.5).normalized(), k * 1.3).scaled(Vector3(1.0 + (k % 3) * 0.25, 0.75, 0.9)), Vector3(sin(k * 2.4) * (0.22 + 0.04 * k), 1.32, cos(k * 2.4) * (0.22 + 0.04 * k))))), _tex("red_laterite_soil_stones", Color(1.0, 0.85, 0.7), 1.0, 0.0, 0.5), Vector3.ZERO)
	# The stick, wrapped with wire where the axle goes through.
	TP._part(b, _tube([Vector3(0.02, 0.6, 0), Vector3(0.0, 1.8, 0.0), Vector3(-0.02, 2.6, 0), Vector3(0, 3.16, 0)], 0.09, 9, 1.0, [0.1, 0.095, 0.085, 0.08]), _wood(Color(0.62, 0.46, 0.31), true), Vector3.ZERO)
	var wire := _rubbed(Color(0.42, 0.36, 0.31), 0.5, 0.4)
	TP._part(b, _many(ProcMesh.torus(0.078, 0.112, 14, 5), range(5).map(func(k: int) -> Transform3D: return ProcMesh.xf(Vector3(0, 2.74 + k * 0.04, 0), Vector3(3.0 * (k % 2), 0, 4)))), wire, Vector3.ZERO)
	TP._part(b, _tube([Vector3(0, 3.0, 0.42), Vector3(0, 3.0, 0), Vector3(0, 3.0, -0.6), Vector3(0, 3.02, -1.2)], 0.03, 6), wire, Vector3.ZERO)
	# Eight blades cut from the tin's side, half of them still wearing the label.
	var wheel := _group(b, Vector3(0, 3.0, 0.3), Vector3(0, 0, 9))
	var blade := PackedVector2Array([Vector2(-0.11, 0.24), Vector2(0.11, 0.24), Vector2(0.31, 0.72), Vector2(0.45, 1.12), Vector2(0.43, 1.26), Vector2(0.28, 1.35), Vector2(-0.28, 1.35), Vector2(-0.43, 1.26), Vector2(-0.45, 1.12), Vector2(-0.31, 0.72)])
	var painted := _paint(Color(0.8, 0.4, 0.15), 0.64, 0.5, 5.0, 0.15)
	for k: int in 8:
		var own: float = _n(Vector3(k * 3.7, 0, 0)) * 0.3
		var twist := func(p: Vector3) -> Vector3:
			var a: float = lerpf(0.15, 0.62 + own, clampf((p.y - 0.2) / 0.5, 0.0, 1.0))
			var q := Vector3(p.x * cos(a) - p.z * sin(a), p.y, p.x * sin(a) + p.z * cos(a))
			q.z += 0.1 * p.y * p.y * (0.6 + own) + p.x * p.x * 0.5
			return q
		TP._part(wheel, _slab(blade, 0.022, 0.006, 1, stain, twist), painted if k % 2 == 0 else tin, Vector3.ZERO, Vector3(0, 0, k * 45.0))
	TP._part(wheel, _lathe([Vector2(0, -0.03), Vector2(0.36, -0.03), Vector2(0.4, 0.0), Vector2(0.4, 0.05), Vector2(0.37, 0.07), Vector2(0.33, 0.03), Vector2(0.24, 0.03), Vector2(0.22, 0.055), Vector2(0.2, 0.03), Vector2(0.12, 0.03), Vector2(0.1, 0.055), Vector2(0.0, 0.055)], 28, stain), tin, Vector3(0, 0, 0.03), Vector3(90, 0, 0))
	TP._part(wheel, _lathe([Vector2(0.05, 0), Vector2(0.1, 0.02), Vector2(0.12, 0.08), Vector2(0.1, 0.14), Vector2(0.0, 0.16)], 14), _tex("sand_01", Color(0.85, 0.6, 0.38), 0.95, 0.0, 1.5), Vector3(0, 0, 0.09), Vector3(90, 0, 0))  # a bit of cork
	# The tail is the tin's lid, its edge still ragged from the opener.
	var lid := PackedVector2Array()
	for k: int in 40:
		lid.append(Vector2(cos(TAU * k / 40.0), sin(TAU * k / 40.0)) * (0.56 + (0.018 if k % 2 == 0 else 0.0)))
	TP._part(b, _slab(lid, 0.025, 0.006, 1, stain), tin, Vector3(0, 3.06, -1.5), Vector3(0, 90, 0))
	TP._part(b, ProcMesh.torus(0.38, 0.42, 26, 5), tin, Vector3(0.012, 3.06, -1.5), Vector3(0, 0, 90))
	for sx: float in [-0.022, 0.022]:
		_sheet(b, Vector2(0.72, 0.72), _print("lid_peach", Vector2i(64, 64), Color(0.8, 0.5, 0.2, 0.0), func(im: Image) -> void: _peach(im, Vector2(30, 36), 20)), Vector3(sx, 3.06, -1.5), Vector3(0, 90.0 * signf(sx), 0))


## An egg fried on a sun mirror, one second too long. The fork is staying.
static func _mirror_egg(b: Node3D) -> void:
	# The corner of mirror nineteen it was cooked on.
	var shard := PackedVector2Array([Vector2(-1.55, -1.3), Vector2(-0.3, -1.42), Vector2(0.55, -1.2), Vector2(1.5, -1.3), Vector2(1.62, -0.2), Vector2(1.38, 0.5), Vector2(1.5, 1.2), Vector2(0.2, 1.05), Vector2(-0.8, 1.32), Vector2(-1.6, 0.9), Vector2(-1.42, 0.0)])
	TP._part(b, _slab(shard, 0.09, 0.02), _flat(Color(0.2, 0.27, 0.25), 0.25, 0.2), Vector3(0, 0.045, 0), Vector3(-90, 0, 0))
	var face: Array = []
	for z: float in [1.6, 0.0, -1.6]:
		face.append(PackedVector3Array([Vector3(-1.7, 0, z), Vector3(0, 0, z), Vector3(1.7, 0, z)]))
	var silver := _print("mirror_sky", Vector2i(224, 210), Color(0, 0, 0, 0), func(im: Image) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in shard:
			out.append(Vector2((p.x * 0.965 + 1.7) / 3.4 * 224.0, (1.6 - p.y * 0.965) / 3.2 * 210.0))
		for y: int in 210:
			for x: int in 224:
				if not Geometry2D.is_point_in_polygon(Vector2(x, y), out):
					continue
				var c := Color(0.13, 0.25, 0.35).lerp(Color(0.6, 0.62, 0.57), clampf((x * 0.35 + y) / 270.0, 0.0, 1.0))  # the sky over the pit
				c = c.lerp(Color(0.95, 0.92, 0.84), 0.5 * smoothstep(0.9, 0.95, sin((x + y * 0.7) * 0.028 + 0.6)))
				im.set_pixel(x, y, c.lerp(Color(0.6, 0.45, 0.29), clampf(_n(Vector3(x, y, 4.0), 0.03) * 1.5 - 0.2, 0.0, 0.45)))  # dust
		for l: Array in [[224, 150, 168, 138, 120, 170, 60, 210], [168, 138, 150, 60, 170, 0], [168, 138, 196, 196], [120, 170, 128, 210]]:
			_stroke(im, l, 1.6, Color(0.13, 0.16, 0.16, 0.9))
			_stroke(im, l, 1.0, Color(1.0, 0.98, 0.9, 0.8), Vector2(1.6, 1.4))
		_write(im, "19", Vector2(166, 150), 34, 5.5, Color(0.8, 0.3, 0.08, 0.95)), 0.12)
	silver.metallic = 0.25
	TP._part(b, _skin(face, false), silver, Vector3(0, 0.094, 0))
	# The pan.
	var iron := _tex("asphalt_02", Color(0.3, 0.29, 0.29), 0.5, 0.25, 0.35, 0.35)
	var pan := _group(b, Vector3(-0.1, 0.115, -0.05), Vector3(0, 0, 0))
	TP._part(pan, _lathe([Vector2(0, 0.0), Vector2(0.92, 0.0), Vector2(1.0, 0.03), Vector2(1.2, 0.33), Vector2(1.24, 0.36), Vector2(1.22, 0.39), Vector2(1.16, 0.38), Vector2(0.97, 0.1), Vector2(0.9, 0.07), Vector2(0, 0.07)], 40, func(p: Vector3) -> Color: return Color(1.5, 1.45, 1.4) if p.y > 0.35 else Color.WHITE), iron, Vector3.ZERO)
	var arm := _group(pan, Vector3.ZERO, Vector3(0, -24, 0))
	TP._part(arm, _tube(_curve([Vector3(1.12, 0.26, 0), Vector3(1.4, 0.38, 0), Vector3(1.9, 0.52, 0), Vector3(2.45, 0.58, 0), Vector3(2.62, 0.57, 0)], 4), 0.13, 10, 0.55, [], Callable()), iron, Vector3.ZERO)
	TP._part(arm, _tube(_curve([Vector3(1.75, 0.485, 0), Vector3(2.1, 0.55, 0), Vector3(2.5, 0.585, 0), Vector3(2.7, 0.57, 0)], 4), 0.165, 10, 0.62), _wood(Color(0.44, 0.27, 0.16)), Vector3.ZERO)
	TP._part(arm, _many(ProcMesh.sphere(0.045, 8, 4), [ProcMesh.xf(Vector3(1.95, 0.63, 0)), ProcMesh.xf(Vector3(2.42, 0.69, 0))]), _rubbed(BRASS), Vector3.ZERO)
	# The egg: white, gone brown and then black at its lacy edge.
	var rows: Array = []
	var edge := func(a: float) -> float: return 0.76 + 0.09 * sin(a * 2.0 + 0.6) + 0.06 * sin(a * 5.0 + 1.0) + 0.035 * sin(a * 11.0)
	for i: int in 8:
		var u: float = [1.0, 1.02, 0.95, 0.85, 0.7, 0.5, 0.25, 0.0][i]
		var y: float = [0.07, 0.1, 0.135, 0.12, 0.14, 0.17, 0.18, 0.18][i]
		var r := PackedVector3Array()
		for j: int in 48:
			var a: float = TAU * j / 48.0
			var e: float = float(edge.call(a)) * u
			r.append(Vector3(sin(a) * e, y + (0.022 * sin(a * 9.0 + i) + 0.03 * sin(a * 4.0) if i > 0 and i < 5 else 0.0), cos(a) * e))
		rows.append(r)
	TP._part(pan, _skin(rows, true, func(p: Vector3) -> Color:
		var k: float = Vector2(p.x, p.z).length() / float(edge.call(atan2(p.x, p.z)))
		var c := Color(0.8, 0.75, 0.65)
		c = c.lerp(Color(0.74, 0.47, 0.2), smoothstep(0.55, 0.76, k + _n(p, 3.0) * 0.2))
		return c.lerp(Color(0.13, 0.08, 0.05), smoothstep(0.76, 0.9, k + _n(p, 2.0) * 0.25))), _flat(Color.WHITE, 0.42), Vector3(-0.05, 0, 0.05))
	TP._part(pan, _lathe([Vector2(0.4, 0.14), Vector2(0.385, 0.24), Vector2(0.33, 0.33), Vector2(0.22, 0.395), Vector2(0.1, 0.415), Vector2(0, 0.42)], 24, func(p: Vector3) -> Color: return Color(0.93, 0.55, 0.12).lerp(Color(0.62, 0.27, 0.06), clampf(_n(p, 3.0) * 1.4 + 0.35 - p.y, 0.0, 1.0))), _flat(Color.WHITE, 0.22), Vector3(-0.12, 0, 0.0))
	# Salt and pepper, and the fork.
	TP._part(pan, _many(ProcMesh.box(Vector3(0.022, 0.012, 0.018)), range(26).map(func(k: int) -> Transform3D:
		var a: float = k * 2.4
		return ProcMesh.xf(Vector3(sin(a) * (0.42 + 0.008 * k) - 0.08, 0.18, cos(a) * (0.42 + 0.008 * k)), Vector3(0, k * 50.0, 0)))), _flat(Color(0.12, 0.1, 0.09), 1.0), Vector3.ZERO)
	var steel := _rubbed(Color(0.66, 0.65, 0.61), 0.28, 0.5)
	var fork := _group(pan, Vector3(-0.12, 0.3, 0.02), Vector3(9, 28, 13))
	TP._part(fork, _many(_tube([Vector3(0, 0, 0), Vector3(0, 0.2, 0.0), Vector3(0, 0.42, 0.02)], 0.022, 6, 0.8), [-0.105, -0.035, 0.035, 0.105].map(func(x: float) -> Transform3D: return ProcMesh.xf(Vector3(x, 0, 0)))), steel, Vector3.ZERO)
	var grip := [Vector2(-0.12, 0.4), Vector2(0.12, 0.4), Vector2(0.13, 0.55), Vector2(0.05, 0.7), Vector2(-0.05, 0.7), Vector2(-0.13, 0.55)]
	TP._part(fork, _slab(PackedVector2Array(grip), 0.035, 0.01, 1, Callable(), func(p: Vector3) -> Vector3: return p + Vector3(0, 0, 0.02 + 0.04 * sin((p.y - 0.4) * 5.0))), steel, Vector3.ZERO)
	TP._part(fork, _tube([Vector3(0, 0.66, 0.06), Vector3(0, 0.95, 0.04), Vector3(0, 1.3, 0.02), Vector3(0, 1.62, 0.04), Vector3(0, 1.76, 0.07)], 0.05, 10, 0.4, [0.055, 0.045, 0.065, 0.1, 0.07]), steel, Vector3.ZERO)


## The bell off the diner's counter, the nickel rubbed through where a thumb went, and an order slip
## for the one guest who never ordered.
static func _order_bell(b: Node3D) -> void:
	# The end of the counter it is screwed to.
	TP._part(b, ProcMesh.rounded_box(Vector3(2.9, 0.3, 1.9), 0.05, 3), _flat(Color(0.13, 0.12, 0.12), 0.7), Vector3(0, 0.15, 0))
	TP._part(b, ProcMesh.rounded_box(Vector3(2.92, 0.05, 1.92), 0.024, 2), _paint(Color(0.6, 0.13, 0.09), 0.78, 0.1, 7.0, 0.15), Vector3(0, 0.305, 0))
	var trim := _rubbed(Color(0.66, 0.65, 0.62), 0.3, 0.5)
	TP._part(b, ProcMesh.rounded_box(Vector3(2.98, 0.25, 1.98), 0.05, 3), trim, Vector3(0, 0.165, 0))
	for y: float in [0.13, 0.2]:  # the grooves in the steel edge
		TP._part(b, ProcMesh.rounded_box(Vector3(2.986, 0.016, 1.986), 0.006, 2), _flat(Color(0.1, 0.09, 0.085), 0.9), Vector3(0, y, 0))
	# The slip: a truck in pencil, and a line for the order with nothing on it.
	var slip := _print("truck_slip", Vector2i(128, 168), Color(0.76, 0.7, 0.56), func(im: Image) -> void:
		for k: int in 5:
			_stroke(im, [10, 92 + k * 15, 118, 92 + k * 15], 1.4, Color(0.25, 0.36, 0.45, 0.75))
		_blot(im, Vector2(104, 146), Vector2(22, 20), Color(0.42, 0.25, 0.1, 0.55))
		_blot(im, Vector2(104, 146), Vector2(17, 15), Color(0.76, 0.7, 0.56, 0.85))
		var c := PENCIL
		_stroke(im, [18, 24, 78, 18, 86, 42, 82, 56, 26, 58, 18, 24], 3.4, c)  # the bed, full of nothing
		_stroke(im, [84, 34, 84, 22, 104, 22, 108, 42, 114, 44, 115, 60, 14, 62], 3.4, c)
		_stroke(im, [89, 27, 100, 27, 102, 38, 89, 38, 89, 27], 2.4, c)
		for x: float in [36.0, 94.0]:
			for r: float in [11.0, 4.0]:
				_stroke(im, range(0, 30).map(func(i: int) -> float: return (x if i % 2 == 0 else 66.0) + r * (cos(i / 2 * TAU / 14.0) if i % 2 == 0 else sin(i / 2 * TAU / 14.0))), 2.8, c)
		for l: Array in [[118, 46, 126, 42], [118, 51, 127, 51], [118, 56, 126, 60]]:  # his lights
			_stroke(im, l, 2.0, Color(0.85, 0.5, 0.12, 0.95)))
	slip.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rows: Array = []
	for i: int in 7:
		var r := PackedVector3Array()
		var v: float = i / 6.0
		for x: float in [-0.46, -0.16, 0.16, 0.46]:
			r.append(Vector3(x, 0.012 + 0.12 * pow(maxf(0.0, 0.35 - v), 2.0) * 6.0 * (0.6 + x), 0.6 - v * 1.2))
		rows.append(r)
	TP._part(b, _skin(rows, false), slip, Vector3(0.9, 0.332, 0.18), Vector3(0, 10, 0))
	# The bell.
	var bell := _group(b, Vector3(-0.52, 0.33, -0.05))
	TP._part(bell, _lathe([Vector2(0, 0), Vector2(0.8, 0.0), Vector2(0.86, 0.04), Vector2(0.84, 0.1), Vector2(0.7, 0.16), Vector2(0.5, 0.2), Vector2(0, 0.2)], 36), _paint(Color(0.13, 0.13, 0.135), 0.72, 0.3, 1.0, 0.2), Vector3.ZERO)
	var dome: Array = [Vector2(0.7, 0.24), Vector2(0.765, 0.22), Vector2(0.785, 0.25), Vector2(0.76, 0.3)]
	for k: int in 11:
		var a: float = deg_to_rad(8.0 + k * 8.0)
		dome.append(Vector2(cos(a) * 0.745, 0.27 + sin(a) * 0.62))
	dome.append(Vector2(0, 0.892))
	var nickel := _rubbed(Color(0.76, 0.735, 0.68), 0.22, 0.55)
	nickel.clearcoat_enabled = true
	TP._part(bell, _lathe(dome, 44, func(p: Vector3) -> Color:
		var worn: float = smoothstep(0.62, 0.86, p.y + _n(p, 3.0) * 0.16)
		return Color(1, 1, 1).lerp(Color(0.93, 0.7, 0.36), worn).darkened(0.3 if absf(p.y - 0.3) < 0.02 else 0.0), func(p: Vector3) -> Vector3:
		var d: float = p.distance_to(Vector3(0.5, 0.52, 0.42))  # where a ladle met it
		return p - Vector3(0.5, 0.35, 0.42) * 0.17 * exp(-d * d * 22.0)), nickel, Vector3.ZERO)
	TP._part(bell, _lathe([Vector2(0.15, 0.87), Vector2(0.16, 0.9), Vector2(0.12, 0.935), Vector2(0.05, 0.94), Vector2(0.05, 1.04), Vector2(0.12, 1.05), Vector2(0.145, 1.075), Vector2(0.13, 1.11), Vector2(0.07, 1.135), Vector2(0, 1.14)], 20), _rubbed(BRASS, 0.26, 0.5), Vector3.ZERO)
	# The screws that held the counter down.
	TP._part(b, _many(ProcMesh.cyl(0.05, 0.06, 0.025, 10), [ProcMesh.xf(Vector3(-1.3, 0.335, 0.8)), ProcMesh.xf(Vector3(-1.3, 0.335, -0.8)), ProcMesh.xf(Vector3(1.32, 0.335, -0.8))]), trim, Vector3.ZERO)


static func _foot(a: float, side: float) -> Vector2:
	# The outline of a sole: round heel at the back (-y), broad toe at the front.
	var y: float = sin(a)
	var w: float = 0.41 + 0.09 * smoothstep(-0.2, 0.55, y) - 0.05 * exp(-pow((y + 0.12) * 3.2, 2.0))
	return Vector2(cos(a) * w * (1.0 - 0.1 * smoothstep(0.3, 1.0, y)) + side * 0.1 * smoothstep(-0.1, 1.0, y), y * 1.3)


static func _clog(b: Node3D, side: float, seed_: float) -> Node3D:
	var g := _group(b, Vector3.ZERO)
	var poly := PackedVector2Array()
	var ring: Array = []
	var segs: int = 32
	for j: int in segs:
		var p: Vector2 = _foot(TAU * j / segs, side)
		poly.append(p)
	# Laid flat: outline y runs to +z. The toe lifts and there is a step in front of the heel.
	var lay := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var spring := func(z: float) -> float: return 0.2 * pow(maxf(0.0, (z - 0.35) / 0.95), 2.0)
	var sole := func(p: Vector3) -> Vector3:  # p.z is up to down here
		var up: float = -p.z + 0.21
		if up < 0.1:
			up += 0.13 * smoothstep(-0.42, -0.36, p.y) * (1.0 - smoothstep(0.0, 0.5, p.y))
		return Vector3(p.x, p.y, -(up + float(spring.call(p.y))))
	var burn := func(p: Vector3) -> Color:  # charred from below
		return Color(0.24, 0.17, 0.13).lerp(Color.WHITE, smoothstep(-0.16, 0.12, -p.z + _n(p + Vector3.ONE * seed_, 2.2) * 0.3))
	var wood := _wood(Color(0.74, 0.55, 0.36))
	TP._part(g, _slab(poly, 0.34, 0.035, 3, burn, sole), wood, Vector3.ZERO).basis = lay.basis
	# Irons nailed under heel and toe, like a small horse's.
	var irons: Array = []
	for part_: Vector2 in [Vector2(200, 340), Vector2(25, 155)]:
		var path: Array = []
		for k: int in 11:
			var q: Vector2 = _foot(deg_to_rad(lerpf(part_.x, part_.y, k / 10.0)), side) * 0.88
			path.append(Vector3(q.x, 0.03 + float(spring.call(q.y)), q.y))
		irons.append(path)
	for path: Array in irons:
		TP._part(g, _tube(path, 0.055, 6, 0.8), _rubbed(Color(0.45, 0.4, 0.36), 0.45, 0.4), Vector3.ZERO)
	# The leather: from the edge of the sole up over the toes to a stiff collar, then down inside.
	var hole := func(a: float) -> Vector2: return Vector2(cos(a) * 0.29 + side * 0.03, -0.56 + sin(a) * 0.52)
	var rows: Array = []
	for i: int in 13:
		var r := PackedVector3Array()
		for j: int in segs:
			var a: float = PI * 0.5 - TAU * j / segs
			var o: Vector2 = _foot(a, side) * 0.965
			var h: Vector2 = hole.call(a)
			var lip: float = 1.02 + 0.13 * maxf(0.0, -sin(a)) + 0.14 * pow(maxf(0.0, sin(a)), 3.0)
			var y0: float = 0.36 + float(spring.call(o.y))
			if i <= 8:
				var t: float = i / 8.0 * PI * 0.5
				var q: Vector2 = o.lerp(h, 1.0 - cos(t))
				r.append(Vector3(q.x, lerpf(y0, lip, sin(t)), q.y))
			elif i == 9:
				r.append(Vector3(h.x * 0.95, lip + 0.02, lerpf(h.y, -0.56, 0.05)))
			elif i == 10:
				r.append(Vector3(lerpf(h.x, side * 0.03, 0.1), lip - 0.03, lerpf(h.y, -0.56, 0.1)))
			elif i == 11:
				r.append(Vector3(h.x, 0.42, h.y))
			else:
				r.append(Vector3(side * 0.03, 0.4, -0.5))
		rows.append(r)
	var creased := func(p: Vector3) -> Vector3:
		var on: float = smoothstep(0.42, 0.62, p.y) * exp(-pow((p.z - 0.2) * 3.4, 2.0))
		return p + Vector3(0, -0.035 * on * sin(p.z * 26.0 + p.x * 3.0), 0)
	TP._part(g, _skin(rows, true, func(p: Vector3) -> Color:
		var c := Color(0.8, 0.76, 0.72)
		c = c.lerp(Color(1.7, 1.42, 1.15), smoothstep(0.16, 0.42, _n(p + Vector3.ONE * seed_, 1.3)) * 0.7)  # rubbed bare
		c = c.lerp(Color(1.55, 1.25, 0.95), 0.6 * (1.0 - smoothstep(0.38, 0.56, p.y)))  # dust along the sole
		return c.lerp(Color(0.3, 0.26, 0.25), smoothstep(0.75, 1.2, p.z + _n(p, 2.0) * 0.4)), creased, 60.0), _tex("dirt", Color(0.52, 0.34, 0.24), 0.62, 0.0, 0.45, 0.55), Vector3.ZERO)
	# The welt and its brass nails.
	var welt: Array = []
	var nails: Array = []
	for j: int in 33:
		var a: float = TAU * j / 32.0
		var q: Vector2 = _foot(a, side) * 0.985
		var at := Vector3(q.x, 0.41 + float(spring.call(q.y)), q.y)
		welt.append(at)
		if j < 32:
			nails.append(Transform3D(Basis.IDENTITY, at + Vector3(q.x, 0, q.y).normalized() * 0.035))
	TP._part(g, _tube(welt, 0.04, 5), _tex("dirt", Color(0.36, 0.24, 0.17), 0.8, 0.0, 0.45), Vector3.ZERO)
	TP._part(g, _many(ProcMesh.sphere(0.032, 6, 2), nails), _rubbed(BRASS, 0.3, 0.45), Vector3.ZERO)
	# The clasp over the instep.
	var clasp := _group(g, Vector3(side * 0.05, 1.15, 0.13), Vector3(24, 0, 0))
	TP._part(clasp, ProcMesh.rounded_box(Vector3(0.24, 0.04, 0.17), 0.018, 2), _rubbed(BRASS, 0.3, 0.45), Vector3.ZERO)
	TP._part(clasp, _tube([Vector3(-0.07, 0.03, 0), Vector3(-0.05, 0.05, 0), Vector3(0.05, 0.05, 0), Vector3(0.07, 0.03, 0)], 0.018, 6), _rubbed(STEEL), Vector3.ZERO)
	return g


## A furnace hand's wooden-soled clogs, charred underneath. One stands, one has fallen against it.
static func _furnace_clogs(b: Node3D) -> void:
	var l := _clog(b, 1.0, 0.0)
	l.position = Vector3(-0.42, 0, 0.0)
	l.rotation_degrees = Vector3(0, -8, 0)
	_settle(l)
	var r := _clog(b, -1.0, 5.0)
	r.rotation_degrees = Vector3(0, 14, -68)
	r.position = Vector3(0.62, 0, 0.12)
	_settle(r)


## The surveyor's rain gauge: glass tube, brass funnel, and a pencil line just above the bottom.
static func _rain_gauge(b: Node3D) -> void:
	var post := _wood(Color(0.7, 0.62, 0.5), true)
	var brass := _rubbed(BRASS, 0.32, 0.45)
	TP._part(b, ProcMesh.rounded_box(Vector3(1.7, 0.2, 0.36), 0.04, 2), _wood(Color(0.6, 0.5, 0.38)), Vector3(0, 0.1, -0.06))
	TP._part(b, ProcMesh.rounded_box(Vector3(0.36, 0.2, 1.5), 0.04, 2), _wood(Color(0.6, 0.5, 0.38)), Vector3(0, 0.102, 0.1))
	TP._part(b, ProcMesh.rounded_box(Vector3(0.62, 3.35, 0.2), 0.035, 2), post, Vector3(0, 1.85, -0.22))
	TP._part(b, _many(ProcMesh.cyl(0.045, 0.05, 0.03, 8), [ProcMesh.xf(Vector3(-0.6, 0.21, -0.06)), ProcMesh.xf(Vector3(0.6, 0.21, -0.06)), ProcMesh.xf(Vector3(0, 0.21, 0.66))]), _rubbed(STEEL), Vector3.ZERO)
	# The enamel scale. Every figure on it was hopeful.
	var plate := PackedVector2Array([Vector2(-0.27, 0), Vector2(0.27, 0), Vector2(0.27, 2.55), Vector2(-0.27, 2.55)])
	TP._part(b, _slab(plate, 0.03, 0.01), _flat(Color(0.88, 0.85, 0.77), 0.3), Vector3(0, 0.55, -0.105))
	var scale_ := _print("rain_scale", Vector2i(64, 302), Color(0.9, 0.87, 0.79), func(im: Image) -> void:
		for y: int in 302:
			for x: int in 64:
				if _n(Vector3(x, y, 9.0), 0.06) > 0.4:
					im.set_pixel(x, y, Color(0.42, 0.26, 0.17))  # chipped
		for k: int in 26:
			var y: float = 290.0 - k * 10.8
			_stroke(im, [1, y, 17 if k % 5 == 0 else 10, y], 2.0, Color(0.14, 0.16, 0.18, 0.95))
			_stroke(im, [63, y, 48 if k % 5 == 0 else 54, y], 2.0, Color(0.14, 0.16, 0.18, 0.95)), 0.35)
	_sheet(b, Vector2(0.52, 2.5), scale_, Vector3(0, 1.825, -0.088))
	# The tube, a pinch of dust in it and nothing else.
	TP._part(b, _lathe([Vector2(0, 0.0), Vector2(0.17, 0.0), Vector2(0.2, 0.04), Vector2(0.2, 2.62), Vector2(0.22, 2.66), Vector2(0.2, 2.68)], 24), _glass(Color(0.74, 0.86, 0.86, 0.26), 0.05), Vector3(0, 0.42, 0.16))
	TP._part(b, _lathe([Vector2(0, 0.0), Vector2(0.16, 0.0), Vector2(0.18, 0.04), Vector2(0.18, 0.09), Vector2(0.08, 0.13), Vector2(0, 0.12)], 16), _tex("sand_01", Color(1.0, 0.82, 0.62), 1.0, 0.0, 1.0), Vector3(0, 0.44, 0.16))
	for y: float in [0.5, 2.75]:
		TP._part(b, _tube(range(17).map(func(k: int) -> Vector3: return Vector3(sin(TAU * k / 16.0) * 0.225, 0, cos(TAU * k / 16.0) * 0.225)), 0.045, 6), brass, Vector3(0, y, 0.16))
		TP._part(b, ProcMesh.rounded_box(Vector3(0.5, 0.12, 0.05), 0.02, 2), brass, Vector3(0, y, -0.09))
	# The line, all the way round, and what he drew beside it so nobody could argue.
	TP._part(b, _tube(range(17).map(func(k: int) -> Vector3: return Vector3(sin(TAU * k / 16.0) * 0.204, 0, cos(TAU * k / 16.0) * 0.204)), 0.014, 4), _flat(Color(0.78, 0.13, 0.08), 0.7), Vector3(0, 0.78, 0.16))
	var card := _group(b, Vector3(0.5, 0.92, 0.0), Vector3(-6, 6, -5))
	TP._part(card, _slab(PackedVector2Array([Vector2(-0.4, -0.3), Vector2(0.4, -0.3), Vector2(0.4, 0.3), Vector2(-0.4, 0.3)]), 0.02, 0.006), _flat(Color(0.86, 0.8, 0.66), 0.9), Vector3.ZERO)
	_sheet(card, Vector2(0.78, 0.58), _print("four_drops", Vector2i(112, 84), Color(0.89, 0.84, 0.7), func(im: Image) -> void:
		var red := Color(0.76, 0.14, 0.09, 0.95)
		_stroke(im, [100, 62, 12, 62], 2.6, red)
		_stroke(im, [25, 52, 11, 62, 25, 72], 2.6, red)
		for k: int in 4:
			var c := Vector2(26 + k * 20, 34 + (k % 2) * 3)
			_blot(im, c, Vector2(6.5, 7), Color(0.2, 0.42, 0.55, 0.9))
			_stroke(im, [0, -17, -4, -4, 4, -4, 0, -17], 2.4, Color(0.2, 0.42, 0.55, 0.9), c)), Vector3(0, 0, 0.012))
	TP._part(card, ProcMesh.sphere(0.04, 10, 5), brass, Vector3(-0.27, 0.22, 0.015))
	# The funnel.
	TP._part(b, _lathe([Vector2(0.1, 2.95), Vector2(0.16, 2.97), Vector2(0.17, 3.12), Vector2(0.22, 3.2), Vector2(0.52, 3.52), Vector2(0.54, 3.56), Vector2(0.54, 3.86), Vector2(0.57, 3.88), Vector2(0.57, 3.92), Vector2(0.53, 3.93), Vector2(0.5, 3.9), Vector2(0.5, 3.56), Vector2(0.18, 3.22), Vector2(0.05, 3.16), Vector2(0, 3.15)], 36, func(p: Vector3) -> Color:
		return Color.WHITE.lerp(Color(0.5, 0.66, 0.55), clampf(_n(p, 1.8) * 2.4 - 0.35, 0.0, 0.8)), func(p: Vector3) -> Vector3:
		return p - Vector3(0.12, 0, 0.12) * exp(-p.distance_squared_to(Vector3(0.36, 3.8, 0.4)) * 16.0)), brass, Vector3(0, 0, 0.16))
	# His pencil, still on its string.
	TP._part(b, _tube(_curve([Vector3(-0.3, 3.2, -0.08), Vector3(-0.42, 2.9, 0.02), Vector3(-0.44, 2.3, 0.04), Vector3(-0.44, 1.9, 0.04)], 4), 0.014, 5), _flat(Color(0.7, 0.62, 0.48), 1.0), Vector3.ZERO)
	var pen := _group(b, Vector3(-0.44, 1.92, 0.04), Vector3(0, 0, 3))
	TP._part(pen, ProcMesh.cyl(0.05, 0.05, 0.62, 6), _paint(Color(0.75, 0.16, 0.1), 0.75, 0.0, 2.0, 0.0), Vector3(0, -0.33, 0))
	TP._part(pen, ProcMesh.cyl(0.05, 0.014, 0.14, 8), _flat(Color(0.82, 0.64, 0.42), 0.8), Vector3(0, -0.71, 0))
	TP._part(pen, ProcMesh.cyl(0.055, 0.055, 0.07, 10), _rubbed(STEEL), Vector3(0, -0.02, 0))


# --- The relic -------------------------------------------------------------------------------

## A lick of slag the wind has fused clear, crust still on its underside, held up in three claws.
static func _ochre_glass(b: Node3D) -> void:
	var brass := _rubbed(BRASS, 0.3, 0.5)
	var dull := func(p: Vector3) -> Color: return Color.WHITE.lerp(Color(0.55, 0.42, 0.3), clampf(_n(p, 2.0) * 1.8 + 0.1, 0.0, 0.8))
	TP._part(b, _lathe([Vector2(0, 0), Vector2(0.74, 0.0), Vector2(0.8, 0.04), Vector2(0.8, 0.1), Vector2(0.75, 0.14), Vector2(0.68, 0.15), Vector2(0.64, 0.19), Vector2(0.4, 0.25), Vector2(0.2, 0.33), Vector2(0.13, 0.42), Vector2(0.17, 0.48), Vector2(0.17, 0.53), Vector2(0.11, 0.58), Vector2(0.12, 0.68), Vector2(0.2, 0.74), Vector2(0, 0.78)], 36, dull), brass, Vector3.ZERO)
	for k: int in 3:
		var arm := _group(b, Vector3.ZERO, Vector3(0, 28.0 + k * 120.0, 0))
		TP._part(arm, _tube(_curve([Vector3(0, 0.68, 0.06), Vector3(0, 0.68, 0.36), Vector3(0, 0.82, 0.66), Vector3(0, 1.1, 0.84), Vector3(0, 1.34, 0.84), Vector3(0, 1.42, 0.76)], 4), 0.06, 7, 1.0, range(21).map(func(i: int) -> float: return lerpf(0.075, 0.042, i / 20.0)), dull), brass, Vector3.ZERO)
		TP._part(arm, ProcMesh.sphere(0.065, 10, 6), brass, Vector3(0, 1.42, 0.75))
	# The glass: broad below, drawn out to a curl on top, with flutes where the wind ran round it.
	var shape := func(u: float, a: float, k: float) -> Vector3:
		var r: float = pow(maxf(0.0, sin(PI * pow(u, 0.78))), 0.72) * lerpf(1.02, 0.66, u) * 0.86 * k
		r *= 1.0 + 0.07 * sin(a * 5.0 + u * 7.5) * smoothstep(0.12, 0.45, u) + 0.05 * sin(a * 2.0 + 1.0)
		var lean: float = 0.62 * pow(u, 2.4)
		return Vector3(sin(a) * r + lean * k, 0.0 + (u - 0.4) * 2.4 * k, cos(a) * r * 0.86 - 0.18 * sin(u * 3.4) * k)
	var body := func(k: float, n: int, m: int) -> Array:
		var rows: Array = []
		for i: int in n + 1:
			var r := PackedVector3Array()
			for j: int in m:
				r.append(shape.call(float(i) / n, TAU * j / m, k))
			rows.append(r)
		return rows
	var at := Vector3(-0.08, 1.72, 0.08)
	var core := StandardMaterial3D.new()
	core.albedo_color = Color(0.8, 0.3, 0.05)
	core.emission_enabled = true
	core.emission = Color(1.0, 0.42, 0.07)
	core.emission_energy_multiplier = 0.8
	core.rim_enabled = true
	TP._part(b, _skin(body.call(0.4, 12, 14), true), core, at + Vector3(0, -0.1, 0), Vector3(0, 40, 0))
	var mid := _glass(Color(0.85, 0.38, 0.08, 0.4), 0.2, 1).duplicate() as StandardMaterial3D
	mid.emission_enabled = true
	mid.emission = Color(0.9, 0.4, 0.08)
	mid.emission_energy_multiplier = 0.15
	TP._part(b, _skin(body.call(0.72, 14, 18), true), mid, at + Vector3(0, -0.04, 0), Vector3(0, 20, 0))
	TP._part(b, _skin(body.call(0.55, 12, 16), true), mid, at + Vector3(0, -0.07, 0), Vector3(0, 60, 0))
	TP._part(b, _many(ProcMesh.sphere(0.035, 7, 3), range(11).map(func(k: int) -> Transform3D:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.5 + (k % 4) * 0.35)), Vector3(sin(k * 2.4) * (0.5 - 0.02 * k) + 0.018 * k, -0.35 + k * 0.095, cos(k * 2.4) * 0.4)))), _flat(Color(1.0, 0.72, 0.4), 0.2), at)
	var clear := _glass(Color(1.0, 1.0, 1.0, 1.0), 0.04, 2).duplicate() as StandardMaterial3D
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.metallic = 0.0
	clear.clearcoat_enabled = true
	clear.rim_enabled = true
	clear.rim = 0.5
	clear.render_priority = 2
	TP._part(b, _skin(body.call(1.0, 24, 32), true, func(p: Vector3) -> Color:
		var c := Color(0.72, 0.33, 0.08, 0.5).lerp(Color(0.86, 0.6, 0.3, 0.36), smoothstep(0.2, 1.3, p.y))
		return c.lerp(Color(0.13, 0.1, 0.085, 1.0), smoothstep(0.12, 0.34, -p.y - 0.42 + _n(p, 1.9) * 0.75))), clear, at)
	# Lumps of plain slag that never cleared.
	TP._part(b, _many(_lathe([Vector2(0, -0.1), Vector2(0.1, -0.07), Vector2(0.13, 0.0), Vector2(0.09, 0.08), Vector2(0, 0.1)], 7), range(6).map(func(k: int) -> Transform3D:
		var p: Vector3 = shape.call(0.1 + 0.035 * (k % 3), k * 1.15 + 0.4, 0.97)
		return Transform3D(Basis(Vector3(1, k, 2).normalized(), k * 1.7).scaled(Vector3.ONE * (0.7 + 0.25 * (k % 3))), p))), _tex("dry_ground_rocks", Color(0.36, 0.31, 0.29), 0.7, 0.0, 0.8, 1.0), at)
