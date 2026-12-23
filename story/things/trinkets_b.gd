extends RefCounted
## The second half of the trinkets in data/events.json: small models built from plain shapes in the game's palette. The
## origin is on the ground, the front faces +z.

const TP := preload("res://story/treasure_props.gd")
const CREAM := Color(0.76, 0.71, 0.6)
const INK := Color(0.16, 0.17, 0.18)
const PAPER := Color(0.7, 0.655, 0.55)
const TICK := Color(0.24, 0.45, 0.2)

static var _cache: Dictionary = {}  # materials and pictures, by name


## Builds `kind` into `b`. False if it is not made here.
static func build(kind: String, b: Node3D) -> bool:
	match kind:
		"lumi_tread_charm": _bell(b)
		"lumi_star_chart": _star_chart(b)
		"lumi_glow_ribbon": _glow_ribbon(b)
		"contract_pen": _pen(b)
		"contract_clipboard": _clipboard(b)
		"contract_crown": _crown(b)
		"capsule_rubber_frog": _frog(b)
		"capsule_tiny_cactus": _cactus(b)
		"capsule_holo_koi": _koi(b)
		"capsule_moon_rock": _moon_rock(b)
		_: return false
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	match kind:
		"lumi_tread_charm": return 0.34
		"lumi_star_chart": return 0.3
		"lumi_glow_ribbon": return 0.42
		"contract_pen": return 0.22
		"contract_clipboard": return 0.44
		"contract_crown": return 0.16
		"capsule_rubber_frog": return 0.19
		"capsule_tiny_cactus": return 0.28
		"capsule_holo_koi": return 0.33
		"capsule_moon_rock": return 0.22
	return 0.0


# --- Shapes --------------------------------------------------------------------------------

## A sheet of nu x nv cells through f(u, v), both 0..1. It faces the side where u runs right and v
## runs up. Where u closes on itself the seam is smooth. uv and col (u, v, point) are optional.
static func _surf(nu: int, nv: int, f: Callable, col: Callable = Callable(), uv: Callable = Callable()) -> ArrayMesh:
	var w: int = nu + 1
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for j: int in nv + 1:
		for i: int in w:
			var u: float = float(i) / nu
			var v: float = float(j) / nv
			var p: Vector3 = f.call(u, v)
			pts.append(p)
			uvs.append(uv.call(u, v, p) if uv.is_valid() else Vector2(u, 1.0 - v))
			if col.is_valid():
				cols.append(col.call(u, v, p))
	var mid: int = nv / 2 * w
	var wrap_: bool = pts[mid].distance_to(pts[mid + nu]) < 0.00001
	for j: int in nv + 1:
		for i: int in w:
			var jj: int = j
			if pts[j * w].distance_to(pts[j * w + nu / 3]) < 0.00001:  # a pole: borrow from the next ring
				jj = 1 if j == 0 else (nv - 1 if j == nv else j)
			var a: int = i - 1 if i > 0 else (nu - 1 if wrap_ else 0)
			var c: int = i + 1 if i < nu else (1 if wrap_ else nu)
			var du: Vector3 = pts[jj * w + c] - pts[jj * w + a]
			var dv: Vector3 = pts[mini(jj + 1, nv) * w + i] - pts[maxi(jj - 1, 0) * w + i]
			var n: Vector3 = du.cross(dv).normalized()
			nrm.append(n if n != Vector3.ZERO else Vector3.UP)
	for j: int in nv:
		for i: int in nu:
			var k: int = j * w + i
			idx.append_array([k, k + w + 1, k + 1, k, k + w, k + w + 1])
	return _mesh(pts, nrm, uvs, cols, idx)


static func _mesh(pts: PackedVector3Array, nrm: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	if not uvs.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uvs
	if not cols.is_empty():
		arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## A turned shape. The profile is (radius, height), going up on the outside; corners over 38 degrees stay sharp.
static func _lathe(prof: Array[Vector2], segs: int = 28) -> ArrayMesh:
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var dirs: Array[Vector2] = []
	for k: int in prof.size() - 1:
		var d: Vector2 = (prof[k + 1] - prof[k]).normalized()
		dirs.append(Vector2(d.y, -d.x))
	for k: int in dirs.size():
		var ends: Array[Vector2] = [dirs[k], dirs[k]]
		if k > 0 and dirs[k].dot(dirs[k - 1]) > 0.788:
			ends[0] = (dirs[k] + dirs[k - 1]).normalized()
		if k < dirs.size() - 1 and dirs[k].dot(dirs[k + 1]) > 0.788:
			ends[1] = (dirs[k] + dirs[k + 1]).normalized()
		var base: int = pts.size()
		for e: int in 2:
			var q: Vector2 = prof[k + e]
			for i: int in segs + 1:
				var a: float = TAU * i / segs
				pts.append(Vector3(sin(a) * q.x, q.y, cos(a) * q.x))
				nrm.append(Vector3(sin(a) * ends[e].x, ends[e].y, cos(a) * ends[e].x))
				uvs.append(Vector2(float(i) / segs, q.y))
		for i: int in segs:
			var p: int = base + i
			var r: int = p + segs + 1
			if prof[k].x > 0.00001:
				idx.append_array([p, r + 1, p + 1])
			if prof[k + 1].x > 0.00001:
				idx.append_array([p, r, r + 1])
	return _mesh(pts, nrm, uvs, PackedColorArray(), idx)


## A flat shape (anticlockwise, in x and y) with thickness and a bevel, centred on z 0.
static func _plate(poly: PackedVector2Array, depth: float, bevel: float = 0.0015) -> ArrayMesh:
	var n: int = poly.size()
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var en: Array[Vector2] = []
	for i: int in n:
		var d: Vector2 = (poly[(i + 1) % n] - poly[i]).normalized()
		en.append(Vector2(d.y, -d.x))
	var inset := PackedVector2Array()
	for i: int in n:
		var m: Vector2 = (en[i] + en[i - 1]).normalized()
		inset.append(poly[i] - m * bevel / maxf(m.dot(en[i]), 0.4))
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	var h: float = depth * 0.5
	var rows: Array = [[inset, -h], [poly, -h + bevel], [poly, h - bevel], [inset, h]]
	for i: int in n:
		var j: int = (i + 1) % n
		var na: Vector2 = (en[i] + en[i - 1]).normalized() if en[i].dot(en[i - 1]) > 0.75 else en[i]
		var nb: Vector2 = (en[i] + en[j]).normalized() if en[i].dot(en[j]) > 0.75 else en[i]
		for r: int in 3:
			var tilt: float = r - 1.0
			var k: int = pts.size()
			for e: int in 2:
				var row: Array = rows[r + e]
				pts.append(Vector3(row[0][i].x, row[0][i].y, row[1]))
				pts.append(Vector3(row[0][j].x, row[0][j].y, row[1]))
				nrm.append(Vector3(na.x, na.y, tilt).normalized())
				nrm.append(Vector3(nb.x, nb.y, tilt).normalized())
			idx.append_array([k, k + 3, k + 1, k, k + 2, k + 3])
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(inset)
	for s: float in [1.0, -1.0]:
		var k: int = pts.size()
		for p: Vector2 in inset:
			pts.append(Vector3(p.x, p.y, h * s))
			nrm.append(Vector3(0, 0, s))
		for t: int in range(0, tri.size(), 3):
			var cw: bool = (inset[tri[t + 1]] - inset[tri[t]]).cross(inset[tri[t + 2]] - inset[tri[t]]) < 0.0
			if cw == (s > 0.0):
				idx.append_array([k + tri[t], k + tri[t + 1], k + tri[t + 2]])
			else:
				idx.append_array([k + tri[t], k + tri[t + 2], k + tri[t + 1]])
	return _mesh(pts, nrm, PackedVector2Array(), PackedColorArray(), idx)


static func _round_rect(w: float, h: float, r: float, y0: float = 0.0, seg: int = 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: int in 4:
		var mid := Vector2((w * 0.5 - r) * (1.0 if c in [0, 3] else -1.0), y0 + (h - r if c < 2 else r))
		for k: int in seg + 1:
			out.append(mid + Vector2.from_angle(PI * 0.5 * (c + float(k) / seg)) * r)
	return out


## A bent strip's side view: the line through `path`, t thick.
static func _bent(path: Array[Vector2], t: float) -> PackedVector2Array:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i: int in path.size():
		var d: Vector2 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		a.append(path[i] + d.orthogonal() * t * 0.5)
		b.append(path[i] - d.orthogonal() * t * 0.5)
	b.reverse()
	a.append_array(b)
	return a


## A round wire or cord through the points, thinning from r0 to r1, its ends closed.
static func _tube(path: Array[Vector3], r0: float, r1: float = -1.0, segs: int = 6) -> ArrayMesh:
	if r1 < 0.0:
		r1 = r0
	var n: int = path.size()
	var frames: Array[Basis] = []
	var side: Vector3 = Vector3.ZERO
	for i: int in n:
		var d: Vector3 = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		side = (side - d * side.dot(d)).normalized()
		frames.append(Basis(side, d, side.cross(d)))
	return _surf(segs, n + 1, func(u: float, v: float) -> Vector3:
		var j: int = roundi(v * (n + 1))
		var i: int = clampi(j - 1, 0, n - 1)
		var r: float = 0.0 if j == 0 or j == n + 1 else lerpf(r0, r1, float(i) / (n - 1))
		return path[i] + frames[i] * Vector3(sin(TAU * u) * r, 0, cos(TAU * u) * r))


## A smooth line through a few points.
static func _curve(p: Array[Vector3], steps: int = 5) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in p.size() - 1:
		for k: int in steps:
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / steps))
	out.append(p[-1])
	var low: float = 1.0
	for q: Vector3 in p:
		low = minf(low, q.y)
	for i: int in out.size():  # never lower than the lowest point asked for
		out[i].y = maxf(out[i].y, low)
	return out


## A leaf from the origin up +y, facing +z: a folded rib, a curled tip.
static func _leaf(length: float, width: float, curl: float = 0.25) -> ArrayMesh:
	return _surf(4, 6, func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		var w: float = width * 0.5 * pow(sin(PI * pow(v, 0.75)), 0.8)
		return Vector3(s * w, v * length * cos(curl * v), absf(s) * w * 0.4 - sin(curl * v) * v * length))


static func _put(b: Node3D, m: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = TP._part(b, m, mat, pos, rot)
	mi.scale = scl
	return mi


static func _group(b: Node3D, pos: Vector3, rot: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	b.add_child(n)
	return n


## A slotted screw head facing +y.
static func _screw(b: Node3D, pos: Vector3, r: float, mat: Material, rot: Vector3 = Vector3.ZERO, turn: float = 30.0) -> void:
	var g: Node3D = _group(b, pos, rot)
	_put(g, _lathe([Vector2(r, 0), Vector2(r, r * 0.25), Vector2(r * 0.7, r * 0.5), Vector2(0, r * 0.58)], 12), mat)
	_put(g, TP._box(Vector3(r * 1.5, r * 0.12, r * 0.24)), TP.mat(INK, 0.9), Vector3(0, r * 0.56, 0), Vector3(0, turn, 0))


# --- Surfaces ------------------------------------------------------------------------------

## A used surface: colour a, worn towards colour b in blotches and fine scratches. scale = repeats per metre.
static func _used(a: Color, b: Color, rough: float, metal: float = 0.0, scale: float = 5.0, amount: float = 0.5) -> StandardMaterial3D:
	var key: String = "used_%s_%s_%.2f_%.2f_%.1f_%.2f" % [a.to_html(), b.to_html(), rough, metal, scale, amount]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _blotch(a, b, amount)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = rough
		m.metallic = metal
		_cache[key] = m
	return _cache[key]


static func _blotch(a: Color, b: Color, amount: float) -> ImageTexture:
	var big := FastNoiseLite.new()
	big.seed = 7
	big.frequency = 0.022
	big.fractal_octaves = 5
	var fine := FastNoiseLite.new()
	fine.seed = 21
	fine.frequency = 0.16
	fine.fractal_octaves = 3
	var n1: Image = big.get_seamless_image(128, 128)
	var n2: Image = fine.get_seamless_image(128, 128)
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y: int in 128:
		for x: int in 128:
			var f: float = n2.get_pixel(x, y).r
			var t: float = smoothstep(0.72 - amount * 0.5, 0.9 - amount * 0.2, n1.get_pixel(x, y).r * 0.72 + f * 0.28)
			img.set_pixel(x, y, a.lerp(b, t) * (0.88 + f * 0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k: int in 26:
		var p := Vector2(rng.randf_range(16, 112), rng.randf_range(16, 112))
		_line(img, p, p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5, 22), 0.9, Color(b.lightened(0.25) if k % 3 else b.darkened(0.3), 0.35))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A material that shows a drawn picture. The picture is only drawn once.
static func _print(key: String, draw: Callable, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		var img: Image = draw.call()
		img.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.roughness = rough
		m.metallic = metal
		_cache[key] = m
	return _cache[key]


## Colours from the mesh. both = seen from behind too.
static func _dyed(rough: float, metal: float = 0.0, both: bool = false) -> StandardMaterial3D:
	var key: String = "dyed_%.2f_%.2f_%s" % [rough, metal, both]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = rough
		m.metallic = metal
		if both:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache[key] = m
	return _cache[key]


static func _tin() -> StandardMaterial3D:
	return _used(Color(0.64, 0.64, 0.61), Color(0.4, 0.36, 0.31), 0.38, 0.55, 5.0, 0.4)


static func _brass() -> StandardMaterial3D:
	return _used(Color(0.78, 0.6, 0.3), Color(0.42, 0.3, 0.15), 0.32, 0.6, 5.0, 0.45)


static func _wood(col: Color = Color(0.45, 0.31, 0.19)) -> StandardMaterial3D:
	var m: StandardMaterial3D = _used(col, col.darkened(0.45), 0.68, 0.0, 1.0, 0.6)
	m.uv1_scale = Vector3(2.0, 14.0, 14.0)  # the grain runs along x
	return m


# --- Drawing -------------------------------------------------------------------------------

static func _sheet(w: int, h: int, col: Color, stain: Color) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = w + h
	noise.frequency = 0.012
	var n: Image = noise.get_image(w, h)
	var full := Vector2i(w, h)
	w /= 4
	h /= 4
	n.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in h:
		for x: int in w:
			var e: float = minf(minf(x, w - 1 - x), minf(y, h - 1 - y)) / 6.5
			img.set_pixel(x, y, col.lerp(stain, clampf(n.get_pixel(x, y).r * 0.55 - 0.1 + maxf(1.0 - e, 0.0) * 0.4, 0.0, 1.0)))
	img.resize(full.x, full.y, Image.INTERPOLATE_BILINEAR)
	return img


static func _dot(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y: int in range(maxi(int(c.y - r - 1), 0), mini(int(c.y + r + 2), img.get_height())):
		for x: int in range(maxi(int(c.x - r - 1), 0), mini(int(c.x + r + 2), img.get_width())):
			var a: float = clampf(r + 0.5 - c.distance_to(Vector2(x, y)), 0.0, 1.0) * col.a
			if a > 0.0:
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color(col, 1.0), a))


static func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n: int = maxi(ceili(a.distance_to(b) / maxf(w * 0.5, 0.6)), 1)
	for i: int in n + 1:
		_dot(img, a.lerp(b, float(i) / n), w * 0.5, col)


static func _ring(img: Image, c: Vector2, r: float, w: float, col: Color, from: float = 0.0, to: float = TAU, squash: float = 1.0) -> void:
	var n: int = maxi(int(r * absf(to - from) / 5.0), 8)
	for i: int in n:
		var a: float = lerpf(from, to, float(i) / n)
		var d: float = lerpf(from, to, float(i + 1) / n)
		_line(img, c + Vector2(cos(a), sin(a) * squash) * r, c + Vector2(cos(d), sin(d) * squash) * r, w, col)


## Someone's handwriting, too small to read.
static func _scrawl(img: Image, at: Vector2, length: float, h: float, col: Color, seed_: int, w: float = 1.6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x: float = at.x
	var last := Vector2.INF
	var word: int = rng.randi_range(8, 26)
	var tall: float = 1.0
	for k: int in int(length / h * 11.0):
		var a: float = k * 0.85
		if k % 7 == 0:
			tall = rng.randf_range(0.45, 1.15)
		var q := Vector2(x + cos(a) * h * 0.2, at.y - h * 0.32 * tall * (1.0 + sin(a)))
		x += h * 0.09
		word -= 1
		if last != Vector2.INF and word > 0:
			_line(img, last, q, w, col)
		last = q
		if word < -3:
			word = rng.randi_range(10, 34)
		if word < 0:
			x += h * 0.05


# --- Lumi's level gifts --------------------------------------------------------------------

## A brass bell on a bent bracket, still bolted to the track link it rode on.
static func _bell(b: Node3D) -> void:
	var rubber: Material = _used(Color(0.1, 0.1, 0.105), Color(0.27, 0.24, 0.2), 0.9, 0.0, 6.0, 0.55)
	var steel: Material = _used(Color(0.46, 0.46, 0.46), Color(0.32, 0.2, 0.12), 0.45, 0.5, 6.0, 0.5)
	var link: Node3D = _group(b, Vector3.ZERO, Vector3(0, -6, 0))
	_put(link, ProcMesh.rounded_box(Vector3(0.27, 0.03, 0.13), 0.009, 3), rubber, Vector3(0, 0.03, 0))
	for k: int in 4:  # lugs, worn round
		_put(link, ProcMesh.rounded_box(Vector3(0.03, 0.026, 0.148), 0.007, 2), rubber, Vector3(-0.099 + k * 0.066, 0.013, 0), Vector3(0, 12, 0))
	_put(link, _plate(_round_rect(0.22, 0.09, 0.012, -0.045), 0.007), steel, Vector3(0, 0.0475, 0), Vector3(-90, 0, 0))
	for sx: float in [-1.0, 1.0]:  # the knuckles the next links hung on
		for sz: float in [-0.036, 0.036]:
			_put(link, _lathe([Vector2(0.006, -0.017), Vector2(0.013, -0.017), Vector2(0.013, 0.017), Vector2(0.006, 0.017), Vector2(0.006, -0.017)], 14), steel, Vector3(sx * 0.14, 0.036, sz), Vector3(90, 0, 0))
	var path: Array[Vector2] = [Vector2(0.03, 0.054), Vector2(-0.075, 0.054), Vector2(-0.09, 0.058), Vector2(-0.098, 0.07), Vector2(-0.1, 0.16), Vector2(-0.098, 0.27)]
	for k: int in 9:
		var a: float = PI - PI * 0.92 * k / 8.0
		path.append(Vector2(-0.036 + cos(a) * 0.062, 0.275 + sin(a) * 0.058))
	path.append(Vector2(0.027, 0.272))
	_put(link, _plate(_bent(path, 0.0065), 0.03, 0.0015), steel)
	for x: float in [0.008, -0.05]:
		_screw(link, Vector3(x, 0.057, 0), 0.0095, _tin(), Vector3.ZERO, x * 900.0)
	_put(link, _tube(_curve([Vector3(0.0265, 0.268, 0.02), Vector3(0.0265, 0.279, 0), Vector3(0.0265, 0.268, -0.02), Vector3(0.0265, 0.254, -0.012), Vector3(0.0265, 0.249, 0), Vector3(0.0265, 0.254, 0.012), Vector3(0.0265, 0.268, 0.02)], 4), 0.0026), _tin())
	var bell: Node3D = _group(link, Vector3(0.0265, 0.249, 0), Vector3(5, 0, 11))
	var ring: TorusMesh = ProcMesh.torus(0.0085, 0.0155, 16, 8)
	_put(bell, ring, _brass(), Vector3(0, -0.009, 0), Vector3(90, 0, 0))
	var prof: Array[Vector2] = [Vector2(0, -0.03), Vector2(0.026, -0.034), Vector2(0.038, -0.045), Vector2(0.045, -0.065), Vector2(0.051, -0.09), Vector2(0.06, -0.115), Vector2(0.071, -0.13),
		Vector2(0.076, -0.134), Vector2(0.0795, -0.131), Vector2(0.079, -0.126), Vector2(0.07, -0.117), Vector2(0.0675, -0.112), Vector2(0.069, -0.109), Vector2(0.0665, -0.106), Vector2(0.0625, -0.102),
		Vector2(0.056, -0.084), Vector2(0.051, -0.064), Vector2(0.0525, -0.061), Vector2(0.0505, -0.057), Vector2(0.0475, -0.046), Vector2(0.042, -0.035), Vector2(0.032, -0.0265), Vector2(0.018, -0.0225), Vector2(0.0, -0.0215)]
	_put(bell, _lathe(prof, 36), _brass())
	_put(bell, _tube([Vector3(0, -0.03, 0), Vector3(0.004, -0.08, 0.003), Vector3(0.012, -0.132, 0.008)], 0.0028), steel)
	_put(bell, ProcMesh.sphere(0.0165, 16, 9), steel, Vector3(0.013, -0.14, 0.009))
	# A twist of orange cord, so it can not come off again.
	var cord: Material = _used(TP.ORANGE.darkened(0.1), Color(0.4, 0.22, 0.12), 0.95, 0.0, 20.0, 0.5)
	for k: int in 3:
		_put(link, _plate(_round_rect(0.0145, 0.037, 0.005, -0.0185), 0.0055, 0.002), cord, Vector3(-0.1, 0.2 + k * 0.0055, 0), Vector3(90, 0, 4.0 - k * 4.0))
	_put(link, _tube(_curve([Vector3(-0.096, 0.205, 0.018), Vector3(-0.085, 0.195, 0.026), Vector3(-0.088, 0.17, 0.024), Vector3(-0.08, 0.15, 0.028)], 3), 0.0024), cord)
	_put(link, _tube(_curve([Vector3(-0.098, 0.205, 0.018), Vector3(-0.112, 0.192, 0.026), Vector3(-0.115, 0.172, 0.026)], 3), 0.0024), cord)


static func _chart_image() -> Image:
	var img: Image = _sheet(640, 416, Color(0.1, 0.17, 0.26), Color(0.22, 0.29, 0.34))
	var pale := Color(0.8, 0.8, 0.7, 0.35)
	for r: float in [70.0, 140.0, 215.0, 295.0]:
		_ring(img, Vector2(300, 230), r, 1.2, pale)
	for k: int in 12:
		var d := Vector2.from_angle(TAU * k / 12.0 + 0.1)
		_line(img, Vector2(300, 230) + d * 22.0, Vector2(300, 230) + d * 380.0, 1.0, Color(pale, 0.2))
	for side: Array in [[Vector2(12, 12), Vector2(628, 12)], [Vector2(628, 12), Vector2(628, 404)], [Vector2(628, 404), Vector2(12, 404)], [Vector2(12, 404), Vector2(12, 12)]]:
		_line(img, side[0], side[1], 2.0, Color(pale, 0.6))
	for k: int in 40:
		_line(img, Vector2(20 + k * 15.4, 12), Vector2(20 + k * 15.4, 22 if k % 5 == 0 else 17), 1.2, Color(pale, 0.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var white := Color(0.95, 0.92, 0.8)
	for k: int in 230:
		_dot(img, Vector2(rng.randf_range(20, 620), rng.randf_range(24, 396)), rng.randf_range(0.5, 1.7), Color(white, rng.randf_range(0.5, 1.0)))
	for group: Array in [[Vector2(60, 90), Vector2(105, 60), Vector2(140, 105), Vector2(120, 150), Vector2(185, 165)], [Vector2(225, 60), Vector2(275, 85), Vector2(330, 55), Vector2(355, 110)], [Vector2(400, 330), Vector2(450, 300), Vector2(500, 350), Vector2(565, 320), Vector2(590, 365)], [Vector2(205, 350), Vector2(250, 300), Vector2(285, 365)]]:
		for i: int in group.size():
			if i > 0:
				_line(img, group[i - 1], group[i], 1.6, Color(white, 0.55))
			_dot(img, group[i], 4.2, white)
	# The way home, in dashes, and the one star somebody circled twice.
	var home := Vector2(520, 120)
	var from := Vector2(70, 340)
	for k: int in 30:
		var p := func(t: float) -> Vector2: return from.bezier_interpolate(Vector2(200, 180), Vector2(380, 330), home, t)
		if k < 28:
			_line(img, p.call(k / 30.0), p.call((k + 0.55) / 30.0), 4.2, Color(0.93, 0.85, 0.62))
	_dot(img, from, 9, Color(0.93, 0.85, 0.62))
	_dot(img, from, 5, Color(0.1, 0.17, 0.26))
	for k: int in 4:
		var d := Vector2.from_angle(PI * k / 4.0) * (16.0 if k % 2 == 0 else 8.0)
		_line(img, home - d, home + d, 3.0, white)
	_dot(img, home, 7, white)
	_ring(img, home, 34, 6, Color(TP.ORANGE.lightened(0.08), 0.95), 0.3, TAU + 0.6, 0.9)
	_ring(img, home + Vector2(2, -2), 40, 4.5, Color(TP.ORANGE, 0.85), 1.2, TAU + 0.2, 0.86)
	# White, soft creases, and a hole worn where they meet.
	for x: float in [160.0, 320.0, 480.0]:
		_line(img, Vector2(x, 0), Vector2(x, 415), 3.0, Color(0.7, 0.7, 0.64, 0.4))
		_dot(img, Vector2(x, 208), 5.0, Color(0.78, 0.75, 0.66, 0.8))
	_line(img, Vector2(0, 208), Vector2(639, 208), 3.0, Color(0.7, 0.7, 0.64, 0.4))
	return img


## The chart half unfolded, standing on its folds, in its card cover.
static func _star_chart(b: Node3D) -> void:
	var front: Material = _print("chart", _chart_image, 0.85)
	var back: Material = _used(PAPER, Color(0.66, 0.59, 0.46), 0.92, 0.0, 4.0, 0.5)
	var tape: StandardMaterial3D = Mats.glass(Color(0.8, 0.66, 0.38, 0.5), 0.3)
	const W: float = 0.128
	const H: float = 0.29
	var turns: Array[float] = [34.0, -30.0, 33.0, -24.0]
	var at := Vector3(-0.21, 0.002, -0.03)
	for k: int in 4:
		var p: Node3D = _group(b, at, Vector3(0, turns[k], 0))
		var sheet := func(u: float, v: float) -> Vector3:
			var free: float = u if k == 3 else 0.0
			return Vector3(u * W, v * H, 0.005 * sin(PI * u) * (1 if k % 2 == 0 else -1) - 0.007 * absf(1.0 - absf(v * 2.0 - 1.0)) * sin(PI * clampf(u, 0.0, 1.0)) - 0.05 * free * free * v * v)
		_put(p, _surf(10, 12, sheet, Callable(), func(u: float, v: float, _p: Vector3) -> Vector2: return Vector2((k + u) * 0.25, 1.0 - v)), front)
		_put(p, _surf(10, 12, func(u: float, v: float) -> Vector3: return sheet.call(1.0 - u, v) - Vector3(0, 0, 0.0012)), back)
		if k == 0:  # the cover, a little bigger than the paper
			_put(p, _plate(_round_rect(W + 0.008, H + 0.008, 0.006, -0.002), 0.004, 0.001), _used(Color(0.62, 0.3, 0.16), Color(0.75, 0.62, 0.45), 0.8, 0.0, 6.0, 0.45), Vector3(W * 0.5, 0, -0.0105))
		if k == 2:  # mended
			_put(p, _surf(4, 3, func(u: float, v: float) -> Vector3: return sheet.call(u * 0.2, 0.86 + v * 0.055 + u * 0.012) + Vector3(0, 0, 0.0009)), tape)
		if k == 1:
			_put(p, _surf(4, 3, func(u: float, v: float) -> Vector3: return sheet.call(0.8 + u * 0.2, 0.848 + v * 0.055 + u * 0.012) + Vector3(0, 0, 0.0009)), tape)
		at += Vector3(W, 0, 0).rotated(Vector3.UP, deg_to_rad(turns[k]))


static func _ribbon_image() -> Image:
	var img := Image.create(256, 64, false, Image.FORMAT_RGB8)
	for y: int in 64:
		for x: int in 256:
			var e: float = minf(y, 63 - y)
			var c: Color = Color(0.95, 0.6, 0.24).lerp(Color(1.0, 0.83, 0.5), smoothstep(8.0, 30.0, e))
			var weave: float = 0.9 + 0.1 * (1.0 if (x + y) % 4 < 2 else 0.0)
			if e < 6.0:
				c = Color(0.55, 0.27, 0.12)
			elif e < 9.0 and x % 10 < 6:
				c = Color(1.0, 0.95, 0.8)
			img.set_pixel(x, y, c * weave)
	return img


## A bow of glowing ribbon, tied to a spare antenna.
static func _glow_ribbon(b: Node3D) -> void:
	var dark: Material = _used(TP.GRAPHITE, Color(0.45, 0.43, 0.4), 0.45, 0.4, 8.0, 0.35)
	var foot: ShaderMaterial = Mats.worn_paint(Color(0.68, 0.65, 0.58), 0.62, 0.6, 3.0, 0.6)
	# The wear is drawn in metres, so the foot is made ten times as big and shrunk.
	_put(b, _lathe([Vector2(0, 0), Vector2(0.66, 0), Vector2(0.7, 0.04), Vector2(0.7, 0.13), Vector2(0.64, 0.19), Vector2(0.34, 0.24), Vector2(0.3, 0.3), Vector2(0.27, 0.42), Vector2(0, 0.44)], 32), foot, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.1)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		_screw(b, Vector3(sin(a) * 0.05, 0.0205, cos(a) * 0.05), 0.0075, _tin(), Vector3.ZERO, k * 50.0)
	var coil: Array[Vector3] = []
	for k: int in 61:
		var a: float = TAU * k / 10.0
		coil.append(Vector3(sin(a) * 0.0135, 0.043 + k * 0.00075, cos(a) * 0.0135))
	_put(b, _tube(coil, 0.0028, -1.0, 5), _tin())
	_put(b, _tube([Vector3(0, 0.04, 0), Vector3(0, 0.09, 0), Vector3(0.002, 0.24, 0), Vector3(0.008, 0.4, 0)], 0.0065, 0.004, 10), dark)
	_put(b, _lathe([Vector2(0.007, 0), Vector2(0.012, 0.004), Vector2(0.0135, 0.012), Vector2(0.011, 0.021), Vector2(0.005, 0.026), Vector2(0, 0.027)], 16), TP.mat(TP.ORANGE, 0.5), Vector3(0.008, 0.393, 0), Vector3(0, 0, -2))
	var glow: StandardMaterial3D = _print("ribbon", _ribbon_image, 0.55)
	if not glow.emission_enabled:
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		glow.albedo_color = Color(0.5, 0.46, 0.4)
		glow.emission_enabled = true
		glow.emission_texture = glow.albedo_texture
		glow.emission = Color.BLACK
		glow.emission_energy_multiplier = 0.85
	var bow: Node3D = _group(b, Vector3(0.004, 0.292, 0.006), Vector3.ZERO)
	var along := func(u: float, v: float, _p: Vector3) -> Vector2: return Vector2(u, v)
	for s: float in [-1.0, 1.0]:
		var big: float = 1.0 if s < 0.0 else 0.9
		_put(bow, _surf(28, 4, func(u: float, v: float) -> Vector3:
			var open: float = sin(PI * u)
			var x: float = 0.118 * big * pow(open, 0.85)
			var y: float = 0.043 * sin(TAU * u) * (0.55 + 0.45 * open) + 0.2 * x - 2.2 * x * x
			return Vector3(s * x, y, (v - 0.5) * (0.014 + 0.036 * smoothstep(0.0, 0.7, open)) + 0.008 * open * sin(TAU * u)), Callable(), along), glow)
		_put(bow, _surf(18, 6, func(u: float, v: float) -> Vector3:
			var t: float = u * (1.0 - 0.1 * (1.0 - absf(v * 2.0 - 1.0)))  # a notch cut in the end
			var wide: float = (v - 0.5) * lerpf(0.014, 0.044, smoothstep(0.0, 0.35, t))
			var long: float = 0.2 if s < 0.0 else 0.165
			return Vector3(s * (0.085 * sin(t * 1.7) + 0.008 * sin(t * 8.0)) + wide * 0.93, -t * long + s * wide * 0.35, 0.012 + 0.017 * sin(t * 7.5 + s) - 0.012 * t), Callable(), along), glow)
	_put(bow, _surf(16, 6, func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var bulge: float = 1.0 + 0.18 * sin(PI * v)
		return Vector3(sin(a) * 0.0145 * bulge, (v - 0.5) * 0.036, cos(a) * 0.0125 * bulge), Callable(), along), glow, Vector3(0, 0, 0.003), Vector3(0, 0, 6))


# --- Requests ------------------------------------------------------------------------------

static func _slip_image() -> Image:
	var img: Image = _sheet(320, 230, PAPER.lightened(0.08), Color(0.72, 0.64, 0.5))
	for k: int in 3:
		_scrawl(img, Vector2(28, 46 + k * 26), 170 - k * 34, 12, Color(INK, 0.6), 3 + k)
	_ring(img, Vector2(268, 52), 22, 3, Color(TICK, 0.8))
	_line(img, Vector2(258, 52), Vector2(266, 61), 5, TICK)
	_line(img, Vector2(266, 61), Vector2(281, 40), 5, TICK)
	_line(img, Vector2(28, 188), Vector2(290, 188), 1.6, Color(INK, 0.6))
	# The first signature, done with a lot of care.
	var p: Array[Vector3] = [Vector3(52, 150, 0), Vector3(74, 118, 0), Vector3(66, 176, 0), Vector3(44, 170, 0)]
	for k: int in 40:
		var a: float = k * 0.8
		p.append(Vector3(80 + k * 2.6 + cos(a) * 5.5, 166 - (1.0 + sin(a)) * (13.0 if k in range(14, 21) else 6.0), 0))
	p.append_array([Vector3(200, 158, 0), Vector3(150, 184, 0), Vector3(70, 182, 0)] as Array[Vector3])
	p = _curve(p, 4)
	for k: int in p.size() - 1:
		_line(img, Vector2(p[k].x, p[k].y), Vector2(p[k + 1].x, p[k + 1].y), 2.8, Color(0.08, 0.2, 0.13))
	return img


## The pen that signed the first request, resting on its ink bottle. A sprout grows out of the end.
static func _pen(b: Node3D) -> void:
	var pad: Node3D = _group(b, Vector3(-0.035, 0, 0.035), Vector3(0, 9, 0))
	var paper: Material = _used(PAPER, Color(0.7, 0.63, 0.5), 0.92, 0.0, 5.0, 0.4)
	for k: int in 5:  # sheets that never line up
		_put(pad, TP._box(Vector3(0.232, 0.0044, 0.166)), paper, Vector3(0.0012 * sin(k * 5.0), 0.0032 + k * 0.0052, 0.0012 * cos(k * 3.0)), Vector3(0, sin(k * 7.0) * 0.8, 0))
	_put(pad, ProcMesh.rounded_box(Vector3(0.234, 0.027, 0.013), 0.003, 2), _used(TP.ORANGE, Color(0.6, 0.45, 0.3), 0.8), Vector3(0, 0.0138, -0.079))
	_put(pad, _surf(12, 8, func(u: float, v: float) -> Vector3:
		var lift: float = maxf(u - 0.7, 0.0) * maxf(0.35 - v, 0.0)
		return Vector3((u - 0.5) * 0.23, 0.0272 + lift * lift * 1.6, (0.5 - v) * 0.156 + 0.004)), _print("slip", _slip_image))
	# The ink bottle, its cap off.
	var jar: Vector3 = Vector3(0.115, 0, -0.045)
	var glass: StandardMaterial3D = Mats.glass(Color(0.34, 0.45, 0.4, 0.42), 0.08)
	_put(b, _lathe([Vector2(0, 0.004), Vector2(0.041, 0.004), Vector2(0.043, 0.01), Vector2(0.043, 0.046), Vector2(0, 0.046)], 24), TP.mat(Color(0.05, 0.12, 0.08), 0.25), jar)
	_put(b, _lathe([Vector2(0, 0), Vector2(0.044, 0), Vector2(0.048, 0.004), Vector2(0.049, 0.06), Vector2(0.045, 0.071), Vector2(0.026, 0.08), Vector2(0.023, 0.085), Vector2(0.023, 0.093), Vector2(0.0265, 0.095), Vector2(0.0265, 0.101), Vector2(0.024, 0.103), Vector2(0.019, 0.103), Vector2(0.019, 0.085)], 28), glass, jar)
	_put(b, _surf(20, 2, func(u: float, v: float) -> Vector3: return Vector3(sin(u * 2.4 - 1.2) * 0.0495, 0.018 + v * 0.03, cos(u * 2.4 - 1.2) * 0.0495)), _print("ink_label", func() -> Image:
		var img: Image = _sheet(150, 64, CREAM, Color(0.62, 0.52, 0.38))
		_ring(img, Vector2(75, 38), 13, 3, Color(0.12, 0.28, 0.18))
		_line(img, Vector2(63, 32), Vector2(75, 10), 3, Color(0.12, 0.28, 0.18))
		_line(img, Vector2(87, 32), Vector2(75, 10), 3, Color(0.12, 0.28, 0.18))
		return img), jar, Vector3(0, -8, 0))
	_put(b, _surf(40, 4, func(u: float, v: float) -> Vector3:
		var r: float = [0.0265, 0.0275, 0.0275, 0.024, 0.0][roundi(v * 4.0)] + (0.0009 * sin(u * TAU * 20.0) if v < 0.6 else 0.0)
		return Vector3(sin(TAU * u) * r, [0.0, 0.002, 0.016, 0.0195, 0.0195][roundi(v * 4.0)], cos(TAU * u) * r)), _used(Color(0.13, 0.13, 0.14), Color(0.35, 0.33, 0.3), 0.5), Vector3(0.155, 0, 0.055))
	# The pen: its nib stands at the end of the signature, its barrel lies on the bottle's lip.
	var nib := Vector3(-0.012, 0.0285, 0.066)
	var lip := Vector3(0.112, 0.113, -0.045)
	var dir: Vector3 = (lip - nib).normalized()
	var pen := Node3D.new()
	var x: Vector3 = dir.cross(Vector3.BACK).normalized()
	pen.transform = Transform3D(Basis(x, dir, x.cross(dir)), nib)
	b.add_child(pen)
	_put(pen, _lathe([Vector2(0.0004, 0), Vector2(0.0022, 0.008), Vector2(0.0055, 0.026), Vector2(0.0066, 0.03)], 14), _brass())
	_put(pen, _lathe([Vector2(0.0066, 0.029), Vector2(0.0085, 0.031), Vector2(0.0078, 0.045), Vector2(0.0088, 0.075), Vector2(0.0092, 0.077)], 18), TP.mat(INK, 0.45))
	_put(pen, _lathe([Vector2(0.0092, 0.077), Vector2(0.0106, 0.078), Vector2(0.0106, 0.084), Vector2(0.0098, 0.085)], 18), _brass())
	_put(pen, _lathe([Vector2(0.0098, 0.085), Vector2(0.0104, 0.12), Vector2(0.0104, 0.2), Vector2(0.0094, 0.262), Vector2(0.0082, 0.268)], 20), _used(Color(0.16, 0.31, 0.22), Color(0.36, 0.44, 0.34), 0.32, 0.0, 7.0, 0.3))
	_put(pen, _lathe([Vector2(0.0094, 0.262), Vector2(0.0102, 0.264), Vector2(0.0102, 0.276), Vector2(0.0084, 0.28), Vector2(0.0044, 0.28), Vector2(0.004, 0.274)], 18), _brass())
	_put(pen, _lathe([Vector2(0.0108, 0.186), Vector2(0.0111, 0.187), Vector2(0.0109, 0.205), Vector2(0.0102, 0.206)], 16), _used(CREAM, Color(0.6, 0.5, 0.36), 0.7, 0.0, 14.0, 0.5))  # tape on a crack
	var tip: Vector3 = pen.transform * Vector3(0, 0.276, 0)
	var leaf: StandardMaterial3D = _used(Color(0.38, 0.52, 0.22), Color(0.24, 0.37, 0.15), 0.6, 0.0, 14.0, 0.5)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var top: Vector3 = tip + Vector3(0.014, 0.034, -0.002)
	_put(b, _tube(_curve([tip, tip + Vector3(0.01, 0.012, -0.004), top], 4), 0.002, 0.0014), leaf)
	_put(b, _leaf(0.05, 0.03, 0.5), leaf, top, Vector3(-8, 10, -48))
	_put(b, _leaf(0.038, 0.024, 0.45), leaf, top, Vector3(-8, 10, 42))


static func _form_image() -> Image:
	var img: Image = _sheet(330, 440, PAPER.lightened(0.08), Color(0.74, 0.66, 0.52))
	_ring(img, Vector2(258, 356), 38, 5, Color(0.5, 0.34, 0.2, 0.28))
	_ring(img, Vector2(259, 357), 41, 2, Color(0.45, 0.3, 0.18, 0.4), 0.5, 4.6)
	_line(img, Vector2(26, 62), Vector2(304, 62), 2.5, Color(INK, 0.7))
	for k: int in 10:
		var y: float = 88 + k * 34.0
		_line(img, Vector2(26, y + 14), Vector2(304, y + 14), 1.0, Color(INK, 0.25))
		_scrawl(img, Vector2(74, y + 6), 90 + (k * 53) % 125, 12, Color(INK, 0.65), 60 + k)
		_line(img, Vector2(42, y - 3), Vector2(42, y + 3), 22, Color(0.46, 0.66, 0.36, 0.85))  # coloured in, over the edge
		for e: Array in [[-11, -11, 11, -11], [11, -11, 11, 11], [11, 11, -11, 11], [-11, 11, -11, -11]]:
			_line(img, Vector2(42 + e[0], y + e[1]), Vector2(42 + e[2], y + e[3]), 2.2, Color(INK, 0.85))
		var j: float = sin(k * 4.0) * 3.0
		_line(img, Vector2(33, y - 1 + j * 0.4), Vector2(41, y + 9), 4.6, TICK.darkened(0.25))
		_line(img, Vector2(41, y + 9), Vector2(58 + j, y - 15 + j), 4.6, TICK.darkened(0.25))
	return img


## A foreman's clipboard on its wire leg: ten boxes, ten green ticks, and the crayon that did it.
static func _clipboard(b: Node3D) -> void:
	const LEAN: float = -15.0
	var g: Node3D = _group(b, Vector3(0, 0.005, 0.06), Vector3(LEAN, 0, 0))
	_put(g, _plate(_round_rect(0.3, 0.42, 0.018), 0.01, 0.002), _used(Color(0.44, 0.29, 0.17), Color(0.27, 0.17, 0.1), 0.62, 0.0, 5.0, 0.5))
	for sx: float in [-1.0, 1.0]:  # tin corners, one lost long ago
		if sx > 0.0:
			_put(g, _plate(PackedVector2Array([Vector2(0.151, -0.001), Vector2(0.151, 0.042), Vector2(0.108, -0.001)]), 0.0125, 0.001), _tin())
	_put(g, TP._box(Vector3(0.262, 0.35, 0.001)), _used(PAPER, Color(0.68, 0.6, 0.47), 0.92), Vector3(0.003, 0.198, 0.0058), Vector3(0, 0, -1.8))
	_put(g, _surf(12, 14, func(u: float, v: float) -> Vector3:
		var c: float = maxf(u * 0.75 + (1.0 - v) - 1.38, 0.0)
		return Vector3((u - 0.5) * 0.262 - c * 0.02, 0.022 + v * 0.352 + c * 0.03, 0.0075 + c * c * 0.35 + 0.002 * sin(v * 9.0) * (1.0 - v))), _print("form", _form_image), Vector3.ZERO, Vector3(0, 0, 0.7))
	# The clip: a pressed plate, a rolled spring and a lever with a hole to hang it by.
	var jaw := PackedVector2Array([Vector2(-0.07, 0.36), Vector2(0.07, 0.36), Vector2(0.074, 0.364), Vector2(0.074, 0.376), Vector2(0.068, 0.384), Vector2(0.046, 0.39), Vector2(0.04, 0.4), Vector2(-0.04, 0.4), Vector2(-0.046, 0.39), Vector2(-0.068, 0.384), Vector2(-0.074, 0.376), Vector2(-0.074, 0.364)])
	_put(g, _plate(jaw, 0.004, 0.0012), _tin(), Vector3(0, 0, 0.013))
	_put(g, _lathe([Vector2(0, -0.043), Vector2(0.0075, -0.043), Vector2(0.0085, -0.041), Vector2(0.0085, 0.041), Vector2(0.0075, 0.043), Vector2(0, 0.043)], 16), _tin(), Vector3(0, 0.397, 0.0155), Vector3(0, 0, 90))
	_put(g, _plate(_round_rect(0.066, 0.034, 0.014), 0.003, 0.001), _tin(), Vector3(0, 0.398, 0.021), Vector3(16, 0, 0))
	_put(g, _lathe([Vector2(0.006, 0), Vector2(0.0085, 0.0015), Vector2(0.009, 0), Vector2(0.0085, -0.001)], 14), _brass(), Vector3(0, 0.4185, 0.0285), Vector3(106, 0, 0))
	_put(g, ProcMesh.cyl(0.006, 0.006, 0.001, 14), TP.mat(INK, 0.9), Vector3(0, 0.4185, 0.0284), Vector3(106, 0, 0))
	for sx: float in [-0.055, 0.055]:
		_put(g, _lathe([Vector2(0.006, 0), Vector2(0.0055, 0.002), Vector2(0.003, 0.0034), Vector2(0, 0.0036)], 12), _brass(), Vector3(sx, 0.373, 0.015), Vector3(90, 0, 0))
	# The wire leg behind, bent from a coat hanger.
	var hook := func(x: float, y: float) -> Vector3: return g.transform * Vector3(x, y, -0.0075)
	_put(b, _tube(_curve([hook.call(-0.05, 0.31), Vector3(-0.06, 0.15, -0.085), Vector3(-0.066, 0.006, -0.145), Vector3(0, 0.0035, -0.15), Vector3(0.066, 0.006, -0.145), Vector3(0.06, 0.15, -0.085), hook.call(0.05, 0.31)], 5), 0.0032), _tin())
	_put(g, _plate(_round_rect(0.13, 0.02, 0.005), 0.004, 0.001), _tin(), Vector3(0, 0.3, -0.008))
	# The crayon on its string.
	var cr := Vector3(0.12, 0.0105, 0.125)
	var turn := Basis(Vector3.UP, deg_to_rad(24.0)) * Basis(Vector3.BACK, deg_to_rad(90.0))
	var crayon: Node3D = _group(b, cr, Vector3.ZERO)
	crayon.basis = turn
	var wax: Material = _used(Color(0.27, 0.5, 0.22), Color(0.2, 0.36, 0.17), 0.55, 0.0, 10.0, 0.4)
	_put(crayon, _lathe([Vector2(0, -0.05), Vector2(0.0088, -0.05), Vector2(0.0092, -0.048), Vector2(0.0092, 0.043), Vector2(0.0085, 0.045), Vector2(0.004, 0.06), Vector2(0.0024, 0.063), Vector2(0, 0.0635)], 16), wax)
	_put(crayon, _lathe([Vector2(0.0098, -0.041), Vector2(0.0101, -0.04), Vector2(0.0101, 0.022), Vector2(0.0096, 0.024)], 16), _used(Color(0.5, 0.62, 0.4), Color(0.75, 0.72, 0.6), 0.85, 0.0, 14.0, 0.5))
	_put(crayon, ProcMesh.torus(0.0084, 0.0104, 14, 6), TP.mat(Color(0.72, 0.66, 0.52), 0.95), Vector3(0, -0.044, 0))
	var tie: Vector3 = crayon.transform * Vector3(0, -0.044, 0.01)
	_put(b, _tube(_curve([g.transform * Vector3(0.072, 0.37, 0.018), g.transform * Vector3(0.12, 0.29, 0.02), g.transform * Vector3(0.162, 0.16, 0.012), Vector3(0.178, 0.04, 0.066), Vector3(0.2, 0.004, 0.1), Vector3(0.19, 0.0035, 0.125), tie], 5), 0.0019, -1.0, 5), TP.mat(Color(0.72, 0.66, 0.52), 0.95))


static func _can_image() -> Image:
	var img: Image = _sheet(768, 160, Color(0.5, 0.13, 0.09), Color(0.52, 0.31, 0.24))
	for x: int in 768:  # two cream bands
		for y: int in [74, 78, 146]:
			_dot(img, Vector2(x, y), 1.6, CREAM.darkened(0.08))
	for k: int in 7:  # a tomato under each point
		var c := Vector2((k + 0.5) * 768.0 / 7.0, 112)
		_dot(img, c, 21, CREAM)
		_dot(img, c + Vector2(0, 2), 14.5, Color(0.72, 0.25, 0.14))
		_dot(img, c + Vector2(-5, -3), 3.5, Color(0.88, 0.5, 0.36))
		for a: float in [-2.6, -2.0, -1.57, -1.1, -0.5]:
			_line(img, c + Vector2(0, -11), c + Vector2(0, -11) + Vector2.from_angle(a) * 8.0, 3.0, Color(0.3, 0.4, 0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 25
	var bare := Color(0.66, 0.65, 0.61)
	for k: int in 150:  # scraped bare, mostly at the cut edge and the foot
		var top: bool = k % 3 > 0
		var p := Vector2(rng.randf() * 768, rng.randf_range(0, 60) if top else rng.randf_range(60, 158))
		_line(img, p, p + Vector2(rng.randf_range(-9, 9), rng.randf_range(-20, 20)), rng.randf_range(1.0, 5.0 if top else 2.4), Color(bare, 0.8))
	for k: int in 70:
		_dot(img, Vector2(rng.randf() * 768, rng.randf_range(134, 160)), rng.randf_range(1.5, 6), Color(0.36, 0.2, 0.11, 0.75))
	return img


## A soup can cut into a crown: seven points, one folded over, bottle caps for jewels.
static func _crown(b: Node3D) -> void:
	var wall := func(u: float, v: float, thick: float) -> Vector3:
		var a: float = TAU * u
		var k: float = u * 7.0
		var peak: float = absf(fposmod(k, 1.0) - 0.5) * 2.0  # 1 at a point, 0 in a notch
		var h: float = 0.066 + 0.078 * peak
		var y: float = v * h
		var r: float = 0.108 - thick + 0.0016 * sin(y * 420.0) * smoothstep(0.012, 0.02, y) * (1.0 - smoothstep(0.03, 0.036, y))
		var over: float = maxf(y - 0.06, 0.0)
		var id: int = posmod(roundi(k), 7)
		r += over * (0.16 + 0.1 * sin(id * 5.0))
		if id == 6:  # the point that got sat on
			var bend: float = maxf(y - 0.094, 0.0)
			r += 0.013 * (1.0 - exp(-bend / 0.007)) + bend * 0.12 + 2.0 * thick * smoothstep(0.0, 0.006, bend)
			y -= bend * 1.85
		r -= 0.011 * exp(-pow((a - 1.15) / 0.3, 2.0)) * exp(-pow((y - 0.04) / 0.04, 2.0))  # a dent
		return Vector3(sin(a) * r * 1.05, 0.012 + y, cos(a) * r * 0.96)
	var label := func(u: float, _v: float, p: Vector3) -> Vector2: return Vector2(u + 0.5 / 7.0, 1.0 - (p.y - 0.012) / 0.145)
	_put(b, _surf(84, 13, func(u: float, v: float) -> Vector3: return wall.call(u, v, 0.0), Callable(), label), _print("can", _can_image, 0.42, 0.25))
	_put(b, _surf(84, 9, func(u: float, v: float) -> Vector3: return wall.call(1.0 - u, v, 0.0028)), _tin())
	_put(b, _surf(84, 1, func(u: float, v: float) -> Vector3: return wall.call(u, 1.0, v * 0.0028)), TP.mat(Color(0.74, 0.73, 0.69), 0.35, 0.5))
	var cloth: Material = _used(Color(0.36, 0.42, 0.45), Color(0.24, 0.27, 0.3), 0.96, 0.0, 14.0, 0.5)
	_put(b, _surf(48, 7, func(u: float, v: float) -> Vector3:  # a rolled rag, so it does not scratch
		var a: float = TAU * u
		var r: float = 0.0115 + 0.0012 * sin(a * 9.0 + 3.0 * sin(a * 2.0))
		return Vector3(sin(a) * (0.1085 + sin(TAU * v) * r) * 1.05, 0.0128 - cos(TAU * v) * 0.0128, cos(a) * (0.1085 + sin(TAU * v) * r) * 0.96)), cloth)
	var thread: Material = TP.mat(CREAM, 0.9)
	for k: int in 18:
		var a: float = TAU * (k + 0.5) / 18.0
		_put(b, TP._box(Vector3(0.0024, 0.012, 0.0022)), thread, Vector3(sin(a) * 0.1187 * 1.05, 0.0182, cos(a) * 0.1187 * 0.96), Vector3(-27, rad_to_deg(a), 24))
	var cols: Array[Color] = [Color(0.7, 0.65, 0.53), TP.ORANGE.darkened(0.12), Color(0.24, 0.42, 0.4)]
	var at: Array[int] = [0, 1, 2]
	for i: int in 3:
		var u: float = at[i] / 7.0
		var p: Vector3 = wall.call(u, 0.68, 0.0)
		var g: Node3D = _group(b, p, Vector3(0, rad_to_deg(TAU * u), 0))
		var cap: MeshInstance3D = _put(g, _surf(42, 5, func(s: float, v: float) -> Vector3:
			var j: int = roundi(v * 5.0)
			var r: float = [0.0185, 0.0178, 0.0165, 0.0145, 0.008, 0.0][j]
			if j < 2:
				r += 0.0011 * sin(TAU * s * 21.0)
			return Vector3(sin(TAU * s) * r, [0.0, 0.003, 0.006, 0.0075, 0.0078, 0.0076][j], cos(TAU * s) * r)), _used(cols[i], Color(0.5, 0.33, 0.2), 0.38, 0.25, 16.0, 0.45), Vector3.ZERO, Vector3(80, 0, 0))
		_put(cap, _lathe([Vector2(0.0042, 0.007), Vector2(0.0038, 0.0095), Vector2(0.002, 0.0108), Vector2(0, 0.011)], 10), _tin())


# --- From the capsules ---------------------------------------------------------------------

static func _egg(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q: Vector3 = p - c
	var k0: float = (q / r).length()
	return k0 * (k0 - 1.0) / maxf((q / (r * r)).length(), 0.0001)


static func _melt(a: float, b: float, k: float) -> float:
	var h: float = maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


## The frog's skin, looking out from inside him along dir.
static func _frog_skin(dir: Vector3, out: float = 0.0) -> Vector3:
	var from := Vector3(0, 0.095, 0.004)
	var t: float = 0.16
	for k: int in 14:
		var p: Vector3 = from + dir * t
		p.x = absf(p.x)
		var d: float = _melt(_egg(p, Vector3(0, 0.066, -0.018), Vector3(0.08, 0.07, 0.088)), _egg(p, Vector3(0, 0.122, 0.034), Vector3(0.077, 0.043, 0.06)), 0.035)
		d = _melt(d, _egg(p, Vector3(0.043, 0.16, 0.034), Vector3(0.027, 0.028, 0.027)), 0.02)
		t -= d * 0.85
		if absf(d) < 0.0002:
			break
	var p: Vector3 = from + dir * (t + out)
	return Vector3(p.x, maxf(p.y, 0.0), p.z)


## A rubber bath frog with a mended squeak. He looks as if he knows which key it is in.
static func _frog(b: Node3D) -> void:
	var green := Color(0.36, 0.5, 0.2)
	var dark := Color(0.23, 0.36, 0.14)
	var belly := Color(0.8, 0.77, 0.55)
	var skin: StandardMaterial3D = _dyed(0.36)
	var dir := func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var e: float = PI * (v - 0.5)
		return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
	var spots: Array[Vector3] = [Vector3(0.03, 0.13, -0.06), Vector3(-0.045, 0.115, -0.05), Vector3(0.066, 0.1, -0.02), Vector3(-0.07, 0.085, -0.03), Vector3(0.0, 0.165, 0.02), Vector3(0.05, 0.14, -0.01), Vector3(0.06, 0.13, 0.06), Vector3(-0.055, 0.125, 0.065), Vector3(0.022, 0.15, 0.05), Vector3(0.02, 0.09, -0.1), Vector3(-0.02, 0.15, -0.02), Vector3(0.072, 0.115, 0.03), Vector3(-0.066, 0.135, 0.02)]
	for i: int in spots.size():
		spots[i] = _frog_skin((spots[i] - Vector3(0, 0.095, 0.004)).normalized())
	var tint := func(_u: float, _v: float, p: Vector3) -> Color:
		var c: Color = green.lerp(dark, smoothstep(0.1, 0.0, p.y) * 0.35)
		for i: int in spots.size():
			c = c.lerp(dark, 1.0 - smoothstep(0.006, 0.0095, p.distance_to(spots[i]) * (0.8 + 0.1 * (i % 4))))
		var front: float = smoothstep(0.022, 0.036, p.z) * (1.0 - smoothstep(0.104, 0.112, p.y)) * (1.0 - smoothstep(0.052, 0.066, absf(p.x)))
		c = c.lerp(belly, front)
		return c.lerp(Color(0.62, 0.66, 0.42), 0.35 * smoothstep(0.18, 0.189, p.y))  # rubbed pale on top
	if not _cache.has("frog"):
		_cache["frog"] = _surf(40, 26, func(u: float, v: float) -> Vector3: return _frog_skin(dir.call(u, v)), tint)
	_put(b, _cache["frog"], skin)
	var ink: Material = TP.mat(Color(0.07, 0.08, 0.06), 0.3)
	var mouth: Array[Vector3] = []
	for k: int in 25:  # turned down at the ends
		var a: float = lerpf(-1.12, 1.12, k / 24.0)
		mouth.append(_frog_skin(Vector3(sin(a), 0.235 - 0.11 * a * a, cos(a)).normalized(), -0.0006))
	_put(b, _tube(mouth, 0.0021, -1.0, 5), TP.mat(Color(0.14, 0.19, 0.08), 0.5))
	var seam: Array[Vector3] = []
	for k: int in 22:  # the line the mould left
		var a: float = lerpf(0.98, 3.9, k / 21.0)
		seam.append(_frog_skin(Vector3(0, sin(a), cos(a)), -0.0004))
	_put(b, _tube(seam, 0.0009, -1.0, 4), TP.mat(green, 0.4))
	var limb: Material = _used(green, dark, 0.36, 0.0, 9.0, 0.3)
	for s: float in [-1.0, 1.0]:
		_put(b, ProcMesh.sphere(0.0024, 7, 4), ink, _frog_skin(Vector3(s * 0.13, 0.5, 1).normalized()))
		var eye := Vector3(s * 0.05, 0.166, 0.05)
		var turn := Vector3(-8, s * 32.0, 0)
		_put(b, ProcMesh.sphere(0.0165, 14, 8), TP.mat(Color(0.86, 0.72, 0.32), 0.18), eye, turn, Vector3(1, 1, 0.72))
		var look: Vector3 = Basis.from_euler(turn * PI / 180.0) * Vector3(0, -0.001, 0.0092)
		_put(b, ProcMesh.sphere(0.009, 10, 5), ink, eye + look, turn, Vector3(1.15, 0.62, 0.42))
		_put(b, ProcMesh.sphere(0.0019, 6, 3), TP.mat(Color(0.95, 0.95, 0.9), 0.3), eye + look + Basis.from_euler(turn * PI / 180.0) * Vector3(-0.003, 0.0022, 0.0034))
		_put(b, ProcMesh.sphere(0.04, 16, 9), limb, Vector3(s * 0.078, 0.0425, -0.03), Vector3(-24, s * 14.0, s * -10.0), Vector3(0.78, 1.0, 1.35))  # thigh
		_foot(b, limb, Vector3(s * 0.098, 0, 0.012), s * 26.0, 1.0)
		_put(b, _tube(_curve([Vector3(s * 0.052, 0.082, 0.05), Vector3(s * 0.064, 0.05, 0.072), Vector3(s * 0.054, 0.01, 0.082)], 5), 0.0165, 0.0105, 9), limb)
		_foot(b, limb, Vector3(s * 0.054, 0, 0.08), s * 14.0, 0.8)
	# A plaster on his forehead, where the squeak used to leak.
	var plaster := func(half: Vector2, corner: float, out: float) -> Callable:
		return func(u: float, v: float) -> Vector3:
			var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0) * half
			var over: Vector2 = q.abs() - (half - Vector2.ONE * corner)
			if over.x > 0.0 and over.y > 0.0:  # round corners
				var most: float = maxf(over.x, over.y)
				q -= q.sign() * (over - over.normalized() * most)
			var edge: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			q = q.rotated(-0.45)
			return _frog_skin((Vector3(0.04, 0.72, 0.7) + Vector3(1, 0, -0.06) * q.x + Vector3(0, 0.7, -0.72) * q.y).normalized(), out if edge > 0.001 else -0.0005)
	_put(b, _surf(16, 8, plaster.call(Vector2(0.29, 0.1), 0.085, 0.0014)), _used(Color(0.76, 0.56, 0.4), Color(0.6, 0.42, 0.3), 0.85, 0.0, 14.0, 0.5))
	_put(b, _surf(8, 8, plaster.call(Vector2(0.105, 0.082), 0.02, 0.0024)), _used(Color(0.84, 0.68, 0.52), Color(0.68, 0.5, 0.38), 0.9, 0.0, 14.0, 0.4))


## Three round toes and the foot they are on, pointing to +z and turned.
static func _foot(b: Node3D, mat: Material, at: Vector3, yaw: float, size: float) -> void:
	var g: Node3D = _group(b, at, Vector3(0, yaw, 0))
	_put(g, ProcMesh.sphere(0.02 * size, 10, 5), mat, Vector3(0, 0.0095 * size, 0.008), Vector3.ZERO, Vector3(1.0, 0.47, 1.35))
	for k: int in 3:
		var a: float = (k - 1) * 0.5
		_put(g, ProcMesh.sphere(0.0064 * size, 7, 4), mat, Vector3(sin(a) * 0.031, 0.0064, 0.008 + cos(a) * 0.03) * size, Vector3(0, rad_to_deg(a), 0), Vector3(1, 1, 2.9))
		_put(g, ProcMesh.sphere(0.0085 * size, 8, 4), mat, Vector3(sin(a) * 0.047, 0.0068, 0.008 + cos(a) * 0.045) * size, Vector3.ZERO, Vector3(1, 0.78, 1))


## Fluted cactus flesh: h tall, r wide, with pale ribs. Returns the spines' feet and directions in `out`.
static func _flesh(h: float, r: float, ribs: int, out: Array, per_rib: int) -> ArrayMesh:
	var f := func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var e: float = pow(maxf(sin(PI * clampf(0.12 + v * 0.88, 0.0, 1.0)), 0.0), 0.55)
		var flute: float = 1.0 - 0.17 * pow(0.5 - 0.5 * cos(a * ribs), 1.4)
		var q: float = r * e * flute
		return Vector3(sin(a) * q, v * h - 0.012 * e * (1.0 - flute), cos(a) * q)
	for i: int in ribs:
		for k: int in per_rib:
			var v: float = lerpf(0.1, 0.93, (k + 0.5 * (i % 2)) / per_rib)
			var p: Vector3 = f.call(float(i) / ribs, v)
			var up: Vector3 = (f.call(float(i) / ribs, v + 0.02) as Vector3) - (f.call(float(i) / ribs, v - 0.02) as Vector3)
			var side: Vector3 = Vector3(cos(TAU * i / ribs), 0, -sin(TAU * i / ribs))
			out.append([p, side.cross(up).normalized()])
	return _surf(ribs * 6, 11 if ribs > 8 else 7, f, func(u: float, v: float, _p: Vector3) -> Color:
		var rib: float = 0.5 + 0.5 * cos(TAU * u * ribs)
		return Color(0.2, 0.33, 0.2).lerp(Color(0.42, 0.54, 0.33), pow(rib, 1.5) * 0.85).lerp(Color(0.52, 0.5, 0.32), 0.5 * smoothstep(0.25, 0.0, v)))


static func _spines(feet: Array, size: float) -> ArrayMesh:
	var parts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var foot := PackedVector3Array()
	for k: int in 3:
		foot.append(Vector3(sin(TAU * k / 3.0) * 0.0008, -0.0075 * size, cos(TAU * k / 3.0) * 0.0008))
	var tip := Vector3(0, 0.0075 * size, 0)
	var thorn: ArrayMesh = _mesh(PackedVector3Array([foot[0], foot[1], foot[2], tip]), PackedVector3Array([Vector3(foot[0].x, 0, foot[0].z).normalized(), Vector3(foot[1].x, 0, foot[1].z).normalized(), Vector3(foot[2].x, 0, foot[2].z).normalized(), Vector3.UP]), PackedVector2Array(), PackedColorArray(), PackedInt32Array([0, 3, 1, 1, 3, 2, 2, 3, 0]))
	for f: Array in feet:
		var n: Vector3 = f[1]
		parts.append(ProcMesh.part(thorn, Transform3D(Basis(Quaternion(Vector3.UP, n)).scaled_local(Vector3(3.4, 0.3, 3.4)), f[0]), Color(0.8, 0.75, 0.6)))
		for k: int in 4:
			var d: Vector3 = (n + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.9), rng.randf_range(-1, 1)) * 0.75).normalized()
			parts.append(ProcMesh.part(thorn, Transform3D(Basis(Quaternion(Vector3.UP, d)), (f[0] as Vector3) + d * 0.007 * size), Color(0.88, 0.82, 0.64)))
	return ProcMesh.merge(parts)


static func _no_water_image() -> Image:
	var img: Image = _sheet(96, 128, CREAM.lightened(0.05), Color(0.66, 0.58, 0.44))
	var blue := Color(0.24, 0.42, 0.52)
	_dot(img, Vector2(48, 74), 21, blue)
	for k: int in 30:
		_dot(img, Vector2(48, 66 - k * 1.2), 18.0 * (1.0 - k / 30.0), blue)
	_dot(img, Vector2(40, 78), 5, CREAM)
	_line(img, Vector2(17, 104), Vector2(80, 28), 8, Color(0.68, 0.2, 0.12))
	return img


## A small cactus in a cracked pot. The sign says it wants no water. It has flowered on nothing at all.
static func _cactus(b: Node3D) -> void:
	var clay: Material = _used(Color(0.62, 0.33, 0.2), Color(0.74, 0.58, 0.46), 0.88, 0.0, 4.0, 0.45)
	_put(b, _lathe([Vector2(0, 0), Vector2(0.066, 0), Vector2(0.07, 0.003), Vector2(0.08, 0.016), Vector2(0.079, 0.019), Vector2(0.075, 0.018), Vector2(0.066, 0.008), Vector2(0, 0.007)], 26), clay)
	_put(b, _lathe([Vector2(0, 0.008), Vector2(0.05, 0.008), Vector2(0.053, 0.011), Vector2(0.066, 0.078), Vector2(0.072, 0.079), Vector2(0.075, 0.082), Vector2(0.077, 0.102), Vector2(0.075, 0.106), Vector2(0.069, 0.106), Vector2(0.066, 0.102), Vector2(0.065, 0.088)], 28), clay)
	var crack: Array[Vector3] = []
	for k: int in 9:  # cracked, and glued
		var y: float = 0.079 - k * 0.0068
		var a: float = 0.95 + 0.07 * sin(k * 2.4) + k * 0.022
		var r: float = lerpf(0.0533, 0.0662, (y - 0.011) / 0.067)
		crack.append(Vector3(sin(a) * r, y, cos(a) * r))
	_put(b, _tube(crack, 0.0016, 0.0009, 5), TP.mat(Color(0.8, 0.72, 0.52), 0.35))
	_put(b, _surf(16, 4, func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var r: float = 0.066 * (1.0 - v)
		return Vector3(sin(a) * r, 0.093 + 0.006 * v + 0.0015 * sin(a * 5.0 + v * 20.0) * (1.0 - v), cos(a) * r)), _used(Color(0.25, 0.18, 0.12), Color(0.42, 0.34, 0.25), 0.97, 0.0, 16.0, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var grit: Array = []
	for k: int in 20:
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(0.045, 0.061)
		var s: float = rng.randf_range(0.003, 0.0065)
		grit.append(ProcMesh.part(ProcMesh.sphere(s, 5, 2), ProcMesh.xf(Vector3(sin(a) * r, 0.0955, cos(a) * r), Vector3(rng.randf() * 90, rng.randf() * 90, 0), Vector3(1, 0.65, 0.85)), Color(0.62, 0.58, 0.5).darkened(rng.randf() * 0.4)))
	_put(b, ProcMesh.merge(grit), _dyed(0.9))
	var flesh: Material = _dyed(0.62)
	var plant: Node3D = _group(b, Vector3(-0.006, 0.093, 0), Vector3(0, 8, 3))
	var feet: Array = []
	_put(plant, _flesh(0.172, 0.049, 11, feet, 7), flesh)
	_put(plant, _spines(feet, 1.0), _dyed(0.6))
	for pup: Array in [[Vector3(0.043, 0.085, 0.008), Vector3(0, 20, -38), 0.062, 0.022], [Vector3(-0.038, -0.004, 0.03), Vector3(0, 40, 14), 0.046, 0.021]]:
		var g: Node3D = _group(plant, pup[0], pup[1])
		var f2: Array = []
		_put(g, _flesh(pup[2], pup[3], 8, f2, 3), flesh)
		_put(g, _spines(f2, 0.7), _dyed(0.6))
	# One flower, open wide.
	var pink: StandardMaterial3D = _used(Color(0.82, 0.4, 0.42), Color(0.9, 0.66, 0.6), 0.6, 0.0, 20.0, 0.5)
	pink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var top: Node3D = _group(plant, Vector3(0.004, 0.168, 0.004), Vector3(12, 0, -10))
	for k: int in 14:
		var outer: bool = k % 2 == 0
		var g: Node3D = _group(top, Vector3.ZERO, Vector3(0, k * 360.0 / 14.0, 0))
		_put(g, _leaf(0.036 if outer else 0.028, 0.0145, -0.5), pink, Vector3(0, 0, 0.002), Vector3(58 if outer else 32, 0, 0))
	_put(top, ProcMesh.sphere(0.0065, 10, 6), TP.mat(Color(0.88, 0.7, 0.3), 0.8), Vector3(0, 0.008, 0))
	# The sign, on a lolly stick.
	var sign_: Node3D = _group(b, Vector3(0.036, 0.088, 0.048), Vector3(-6, 12, -9))
	_put(sign_, _plate(_round_rect(0.0085, 0.062, 0.004, -0.004), 0.0022, 0.0006), _wood(Color(0.72, 0.56, 0.36)))
	_put(sign_, _plate(_round_rect(0.036, 0.047, 0.004, 0.026), 0.0016, 0.0004), TP.mat(CREAM, 0.9), Vector3(0, 0, 0.0018))
	_put(sign_, _surf(1, 1, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.034, 0.027 + v * 0.045, 0.00275)), _print("no_water", _no_water_image))


static func _light(brightness: float, alpha: float) -> ShaderMaterial:
	var key: String = "light_%.2f_%.2f" % [brightness, alpha]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/hologram.gdshader")
		m.set_shader_parameter("brightness", brightness)
		m.set_shader_parameter("alpha", alpha)
		_cache[key] = m
	return _cache[key]


## Where the koi's back runs: round an arc, as it would round your chest. x = side, y = up, s 0 nose .. 1 tail.
static func _swim(s: float, x: float, y: float) -> Vector3:
	var a: float = lerpf(-1.12, 0.3, s) + 0.1 * sin(s * 5.0) * s
	var r: float = 0.2 - x + 0.012 * sin(s * 6.0 - 0.6)
	return Vector3(sin(a) * r + 0.065, 0.245 + y + 0.035 * (0.5 - s) + 0.012 * sin(s * 4.0), 0.155 - cos(a) * r)


## A clip-on projector with a koi of light swimming over it.
static func _koi(b: Node3D) -> void:
	var case_: Material = _used(TP.GRAPHITE, Color(0.42, 0.41, 0.39), 0.5, 0.25, 6.0, 0.35)
	var strap: Material = _used(Color(0.3, 0.28, 0.22), Color(0.36, 0.33, 0.26), 0.95, 0.0, 14.0, 0.4)
	# The chest strap it clips to.
	_put(b, _surf(40, 2, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * 0.4
		var lie: float = 0.0045 + 0.007 * pow(sin(u * 9.4), 2.0) * smoothstep(0.1, 0.17, absf(x))
		return Vector3(x, lie, (0.5 - v) * 0.05 + 0.012 * sin(u * 5.0) - 0.008)), strap)
	_put(b, _surf(40, 2, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * 0.4
		return Vector3(x, 0.0025 + 0.007 * pow(sin(u * 9.4), 2.0) * smoothstep(0.1, 0.17, absf(x)), (0.5 - v) * 0.052 + 0.012 * sin(u * 5.0) - 0.008)), TP.mat(Color(0.2, 0.19, 0.16), 0.95))
	for x: float in [-0.165, -0.158]:
		_put(b, TP._box(Vector3(0.002, 0.0012, 0.04)), TP.mat(TP.ORANGE, 0.9), Vector3(x, 0.0118, 0.0))
	_put(b, _lathe([Vector2(0, 0.001), Vector2(0.07, 0.001), Vector2(0.076, 0.005), Vector2(0.076, 0.02), Vector2(0.072, 0.025)], 36), case_)
	_put(b, _lathe([Vector2(0.072, 0.024), Vector2(0.0735, 0.025), Vector2(0.0735, 0.031), Vector2(0.071, 0.032)], 36), _used(TP.ORANGE, Color(0.55, 0.42, 0.32), 0.5, 0.1, 9.0, 0.45))
	_put(b, _lathe([Vector2(0.072, 0.031), Vector2(0.0725, 0.038), Vector2(0.066, 0.046), Vector2(0.044, 0.05), Vector2(0.041, 0.049), Vector2(0.037, 0.043), Vector2(0, 0.042)], 36), case_)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		_screw(b, Vector3(sin(a) * 0.057, 0.0472, cos(a) * 0.057), 0.0052, _tin(), Vector3(rad_to_deg(cos(a) * 0.16), 0, rad_to_deg(-sin(a) * 0.16)), k * 40.0)
	_put(b, _lathe([Vector2(0.037, 0.043), Vector2(0.034, 0.0475), Vector2(0.022, 0.0525), Vector2(0, 0.055)], 28), Mats.lamp(Color(0.5, 0.88, 0.82), 0.8))
	_put(b, ProcMesh.rounded_box(Vector3(0.024, 0.011, 0.008), 0.003, 2), _tin(), Vector3(0, 0.014, 0.077))
	# Faint light from the lens up to the fish.
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	beam.vertex_color_use_as_albedo = true
	_put(b, _surf(32, 6, func(u: float, v: float) -> Vector3:
		return Vector3(sin(TAU * u) * lerpf(0.03, 0.125, v), lerpf(0.053, 0.235, v), cos(TAU * u) * lerpf(0.03, 0.085, v) + v * 0.02), func(_u: float, v: float, _p: Vector3) -> Color: return Color(0.4, 0.8, 0.74, 0.16 * pow(1.0 - v, 1.3))), beam).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The koi.
	var orange := Color(0.93, 0.42, 0.14)
	var white := Color(0.88, 0.9, 0.84)
	var girth := Curve.new()
	for p: Vector2 in [Vector2(0, 0.0), Vector2(0.025, 0.36), Vector2(0.07, 0.57), Vector2(0.14, 0.8), Vector2(0.32, 1.0), Vector2(0.55, 0.84), Vector2(0.8, 0.42), Vector2(0.92, 0.27), Vector2(1, 0.22)]:
		girth.add_point(p)
	for i: int in girth.point_count:
		girth.set_point_left_mode(i, Curve.TANGENT_LINEAR)
		girth.set_point_right_mode(i, Curve.TANGENT_LINEAR)
	var patch := FastNoiseLite.new()
	patch.seed = 12
	patch.frequency = 9.0
	var body: Callable = func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var g: float = pow(girth.sample(1.0 - v), 0.9)
		return _swim((1.0 - v) * 0.86, -sin(a) * 0.031 * g, cos(a) * 0.041 * g)
	var koi_col := func(u: float, v: float, p: Vector3) -> Color:
		var s: float = 1.0 - v
		var back: float = cos(TAU * u)
		var saddle: float = maxf(0.075 - absf(s - 0.3), maxf(0.085 - absf(s - 0.55), 0.05 - absf(s - 0.82)))
		var c: Color = white.lerp(orange, smoothstep(-0.01, 0.015, saddle + 0.13 * patch.get_noise_3dv(p) + 0.045 * back))
		if s < 0.13:
			c = white.lerp(orange, smoothstep(0.035, 0.06, s) * smoothstep(0.1, 0.4, back))
		var scale_: int = (roundi(v * 48.0) + roundi(u * 20.0)) % 2
		return c * (0.7 + 0.2 * maxf(back + 0.4, 0.0) + 0.16 * smoothstep(0.06, 0.0, s) - (0.1 * scale_ if s > 0.17 else 0.0))
	var holo: ShaderMaterial = _light(0.95, 0.88)
	_put(b, _surf(20, 48, body, koi_col), holo)
	var fin_mat: ShaderMaterial = _light(0.9, 0.5)
	var fin := func(root: Callable, rays: int) -> void:  # a thin fan, seen from both sides
		var fc := func(u: float, v: float, _p: Vector3) -> Color:
			return white.lerp(orange, 0.75 * (1.0 - v)) * (0.6 + 0.3 * absf(sin(u * PI * rays)))
		_put(b, _surf(rays * 2, 5, root, fc), fin_mat)
		_put(b, _surf(rays * 2, 5, func(u: float, v: float) -> Vector3: return root.call(1.0 - u, v), fc), fin_mat)
	fin.call(func(u: float, v: float) -> Vector3:  # back fin
		var s: float = lerpf(0.26, 0.56, u)
		return _swim(s + v * 0.07, 0.004 * v, 0.04 * pow(girth.sample(s / 0.86), 0.9) - 0.003 + v * 0.034 * sin(PI * pow(u * 0.92 + 0.06, 0.6))), 9)
	fin.call(func(u: float, v: float) -> Vector3:  # tail
		var w: float = u * 2.0 - 1.0
		return _swim(0.84 + v * (0.11 + 0.13 * absf(w)), 0.014 * v * sin(w * 3.0), w * lerpf(0.008, 0.062, v)), 10)
	for side: float in [-1.0, 1.0]:
		fin.call(func(u: float, v: float) -> Vector3:
			return _swim(0.2 + u * 0.05 + v * 0.15, side * (0.024 + v * 0.05), -0.022 - v * (0.012 + 0.03 * u)), 5)
		fin.call(func(u: float, v: float) -> Vector3:
			return _swim(0.47 + u * 0.05 + v * 0.09, side * (0.014 + v * 0.026), -0.03 - v * (0.008 + 0.014 * u)), 4)
		_put(b, _tube([_swim(0.004, side * 0.001, -0.004), _swim(0.03, side * 0.0135, -0.013), _swim(0.05, side * 0.0185, -0.012)], 0.0009, 0.0005, 5), TP.mat(Color(0.35, 0.2, 0.14), 0.6)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_put(b, _tube([_swim(0.012, side * 0.009, -0.01), _swim(-0.005, side * 0.017, -0.022), _swim(0.02, side * 0.024, -0.032)], 0.0014, 0.0006, 5), holo)
		_put(b, ProcMesh.sphere(0.0052, 10, 6), TP.mat(Color(0.03, 0.05, 0.05), 0.2), _swim(0.075, side * 0.0215, 0.004)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _bay_line_image() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 27
	noise.frequency = 0.03
	noise.fractal_octaves = 5
	var img := Image.create(128, 384, false, Image.FORMAT_RGBA8)
	for y: int in 384:
		for x: int in 128:
			var edge: float = minf(minf(x, 127 - x) / 16.0, minf(y, 383 - y) / 70.0)
			var n: float = noise.get_noise_2d(x, y)
			var worn: float = noise.get_noise_2d(x * 0.6 + 300.0, y * 0.6)
			var c: Color = Color(0.6, 0.58, 0.51).lerp(Color(0.38, 0.37, 0.34), clampf(worn * 1.6 + 0.35, 0.0, 1.0))
			img.set_pixel(x, y, Color(c, 1.0 if edge + n * 0.7 > 0.3 and worn + 0.3 * n > -0.4 else 0.0))
	return img


## A lump of an old car park, a bit of its white line still on it, shown off like a museum piece.
static func _moon_rock(b: Node3D) -> void:
	# The stand: a turned block, three pins, a plate with a hopeful moon.
	_put(b, _lathe([Vector2(0, 0), Vector2(0.108, 0), Vector2(0.112, 0.004), Vector2(0.112, 0.016), Vector2(0.108, 0.021), Vector2(0.102, 0.024), Vector2(0.1, 0.03), Vector2(0.093, 0.041), Vector2(0.088, 0.044), Vector2(0, 0.045)], 40), _wood(Color(0.4, 0.25, 0.15)))
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI
		_put(b, _tube(_curve([Vector3(sin(a) * 0.06, 0.042, cos(a) * 0.06), Vector3(sin(a) * 0.066, 0.064, cos(a) * 0.066), Vector3(sin(a) * 0.074, 0.085, cos(a) * 0.074)], 3), 0.0036, 0.0028, 8), _brass())
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 1.0
	var rock := func(d: Vector3) -> Vector3:
		var r: float = 1.0
		for c: Array in [[Vector3(0.1, 1, 0.1), 0.72], [Vector3(1, 0.25, 0.2), 0.86], [Vector3(-0.8, 0.45, 0.5), 0.78], [Vector3(0.3, 0.1, 1), 0.74], [Vector3(-0.3, -0.2, -1), 0.8], [Vector3(-1, -0.4, -0.1), 0.92], [Vector3(0.1, -1, 0), 0.7], [Vector3(0.75, 0.6, 0.7), 0.84], [Vector3(0.7, -0.5, -0.6), 0.84], [Vector3(-0.35, -0.5, 0.8), 0.82]]:
			var n: Vector3 = (c[0] as Vector3).normalized()
			var facing: float = d.dot(n)
			if facing > 0.05:
				r = minf(r, float(c[1]) / facing)  # broken faces
		r += (noise.get_noise_3dv(d * 3.2) * 0.035 + noise.get_noise_3dv(d * 10.0) * 0.04 + noise.get_noise_3dv(d * 26.0) * 0.04) * (0.35 if d.y > 0.62 else 1.0)
		return Vector3(d.x * 0.118, d.y * 0.104, d.z * 0.1) * r + Vector3(0, 0.139, 0)
	var lump: ArrayMesh = _surf(48, 28, func(u: float, v: float) -> Vector3:
		var e: float = PI * (v - 0.5)
		return rock.call(Vector3(sin(TAU * u) * cos(e), sin(e), cos(TAU * u) * cos(e))))
	var stone: StandardMaterial3D = AssetLib.pbr_material("asphalt_02", 6.0, Color(0.92, 0.95, 1.0), true)
	var paint: StandardMaterial3D = _print("bay_line", _bay_line_image, 0.8)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.5
	# The line runs over the top and down the front, as far as it lasted.
	var stripe: ArrayMesh = _surf(10, 36, func(u: float, v: float) -> Vector3:
		var a: float = lerpf(1.45, -1.1, v)
		var d: Vector3 = Vector3((u - 0.5) * 0.62 + 0.08, cos(a), sin(a)).normalized()
		return (rock.call(d) as Vector3) + d * 0.0018)
	var turned: Node3D = _group(b, Vector3.ZERO, Vector3(0, -12, 0))
	_put(turned, lump, stone)
	_put(turned, stripe, paint)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var pebbles: Array = []
	for k: int in 34:  # stones in the tar
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.35), rng.randf_range(-0.4, 1)).normalized()
		var s: float = rng.randf_range(0.003, 0.009)
		pebbles.append(ProcMesh.part(ProcMesh.sphere(s, 6, 3), ProcMesh.xf((rock.call(d) as Vector3) - d * s * 0.55, Vector3(rng.randf() * 180, rng.randf() * 180, 0), Vector3(1, 0.7, 0.85)), Color(0.5, 0.48, 0.45).lerp(Color(0.25, 0.25, 0.26), rng.randf())))
	_put(turned, ProcMesh.merge(pebbles), _dyed(0.75))
	var plate: Node3D = _group(b, Vector3(0, 0.0335, 0.1005), Vector3(-28, 0, 0))
	_put(plate, _plate(_round_rect(0.056, 0.022, 0.003, -0.011), 0.003, 0.0008), _brass())
	var moon := PackedVector2Array()
	for k: int in 13:
		moon.append(Vector2.from_angle(PI * 0.32 + PI * 1.36 * k / 12.0) * 0.0075)
	for k: int in range(9, -1, -1):
		moon.append(Vector2(0.0034, 0) + Vector2.from_angle(PI * 0.5 + PI * k / 9.0) * 0.0062)
	_put(plate, _plate(moon, 0.0008, 0.0001), TP.mat(INK, 0.8), Vector3(0, 0, 0.0017))
	for sx: float in [-0.023, 0.023]:
		_put(plate, ProcMesh.sphere(0.0018, 8, 5), _tin(), Vector3(sx, 0, 0.0017))
