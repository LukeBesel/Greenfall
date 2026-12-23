extends RefCounted
## [late] Mesh building for The Ice Run (ice_run.gd): one pile of triangles for one material, laid out as the art kit's
## surface shader wants it (COLOR.r worn edge, .g shade, .b seed; CUSTOM0 paint colour, UV along and across the grain),
## or for the run's own ice (UV = metres along the line, metres across; UV2.x = which face, .y = place across).
## Boxes and beams are stamped from templates: hundreds of timbers in a few milliseconds.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var cust := PackedColorArray()
## The paint colour of what is added next (alpha: KitMat.WOOD_FLAG = timber, 1 = hazard stripes or glow).
var paint := Color(0.9, 0.9, 0.9, 0.0)
var _k: int = 0

static var _box: Array = []
static var _beam: Array = []


## A template: [verts, normals, uv, indices, 8 colour arrays of different seeds, zero uv2].
static func _template(chamfer: float) -> Array:
	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	var tu := PackedVector2Array()
	var ti := PackedInt32Array()
	var te := PackedFloat32Array()
	# The outline across the length (z), corners cut by `chamfer`.
	var h: float = 0.5
	var o := PackedVector2Array()
	if chamfer > 0.0:
		var q: float = h - chamfer
		o = PackedVector2Array([Vector2(q, -h), Vector2(h, -q), Vector2(h, q), Vector2(q, h), Vector2(-q, h), Vector2(-h, q), Vector2(-h, -q), Vector2(-q, -h)])
	else:
		o = PackedVector2Array([Vector2(h, -h), Vector2(h, h), Vector2(-h, h), Vector2(-h, -h)])
	var m: int = o.size()
	for i: int in m:
		var a: Vector2 = o[i]
		var b: Vector2 = o[(i + 1) % m]
		var nn := Vector2(b.y - a.y, a.x - b.x).normalized()
		var cut: bool = absf(nn.x) > 0.1 and absf(nn.y) > 0.1
		var s: int = tv.size()
		for p: Vector3 in [Vector3(a.x, a.y, -h), Vector3(b.x, b.y, -h), Vector3(b.x, b.y, h), Vector3(a.x, a.y, h)]:
			tv.append(p)
			tn.append(Vector3(nn.x, nn.y, 0))
			tu.append(Vector2(p.z, (p.y if absf(nn.x) > 0.5 else p.x) + 0.37 * i))
			te.append(1.0 if cut else 0.12)
		ti.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
	for e: float in [-1.0, 1.0]:
		var s: int = tv.size()
		for p: Vector2 in o:
			tv.append(Vector3(p.x, p.y, e * h))
			tn.append(Vector3(0, 0, e))
			tu.append(Vector2(p.x * 0.2, p.y))
			te.append(0.5)
		for i: int in range(1, m - 1):
			if e < 0.0:
				ti.append_array([s, s + i + 1, s + i])
			else:
				ti.append_array([s, s + i, s + i + 1])
	# Godot's front faces run clockwise: turn those that do not.
	for i: int in range(0, ti.size(), 3):
		if (tv[ti[i + 1]] - tv[ti[i]]).cross(tv[ti[i + 2]] - tv[ti[i]]).dot(tn[ti[i]]) > 0.0:
			var t: int = ti[i + 1]
			ti[i + 1] = ti[i + 2]
			ti[i + 2] = t
	var cs: Array = []
	for j: int in 8:
		var ca := PackedColorArray()
		for e: float in te:
			ca.append(Color(e, 1.0, fposmod(0.13 + j * 0.381, 1.0)))
		cs.append(ca)
	var z := PackedVector2Array()
	z.resize(tv.size())
	return [tv, tn, tu, ti, cs, z]


func _stamp(q: Array, rot: Basis, size: Vector3, at: Vector3) -> void:
	_k += 1
	var base: int = v.size()
	var tv: PackedVector3Array = q[0]
	v.append_array(Transform3D(Basis(rot.x * size.x, rot.y * size.y, rot.z * size.z), at) * tv)
	n.append_array(Transform3D(rot, Vector3.ZERO) * (q[1] as PackedVector3Array))
	uv.append_array(Transform2D(Vector2(size.z, 0), Vector2(0, maxf(size.x, size.y)), Vector2(_k * 3.7, _k * 0.61)) * (q[2] as PackedVector2Array))
	c.append_array(q[4][_k % 8])
	uv2.append_array(q[5])
	var pc := PackedColorArray()
	pc.resize(tv.size())
	pc.fill(paint)
	cust.append_array(pc)
	var ti: PackedInt32Array = q[3]
	var o: int = idx.size()
	idx.resize(o + ti.size())
	for i: int in ti.size():
		idx[o + i] = ti[i] + base


## A box with sharp edges (small or far parts).
func box(size: Vector3, t: Transform3D) -> void:
	if _box.is_empty():
		_box = _template(0.0)
	_stamp(_box, t.basis.orthonormalized(), size, t.origin)


## A box with its long edges (z) cut.
func block(size: Vector3, t: Transform3D) -> void:
	if _beam.is_empty():
		_beam = _template(0.09)
	_stamp(_beam, t.basis.orthonormalized(), size, t.origin)


## A squared timber from a to b, `w` wide and `h` high; `side`: roughly which way its width lies.
func beam(a: Vector3, b: Vector3, w: float, h: float, side: Vector3 = Vector3.RIGHT, plain: bool = false) -> void:
	var z: Vector3 = b - a
	var l: float = z.length()
	if l < 0.01:
		return
	z /= l
	var x: Vector3 = side - z * side.dot(z)
	if x.length_squared() < 0.01:
		x = z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.BACK)
	x = x.normalized()
	var t := Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
	if plain:
		box(Vector3(w, h, l), t)
	else:
		block(Vector3(w, h, l), t)


func _vert(p: Vector3, nn: Vector3, edge: float = 0.0, u: Vector2 = Vector2.ZERO, u2: Vector2 = Vector2.ZERO) -> void:
	v.append(p)
	n.append(nn)
	c.append(Color(edge, 1.0, fposmod(0.13 + (_k % 8) * 0.381, 1.0)))
	uv.append(u)
	uv2.append(u2)
	cust.append(paint)


## Joins rows of `w` points each, added row by row from `base`. `flip`: seen from the other side.
func rows(base: int, w: int, count: int, flip: bool = false) -> void:
	var o: int = idx.size()
	idx.resize(o + (count - 1) * (w - 1) * 6)
	for i: int in count - 1:
		for k: int in w - 1:
			var a: int = base + i * w + k
			var b: int = a + w
			idx[o] = a
			idx[o + 1] = a + 1 if flip else b
			idx[o + 2] = b if flip else a + 1
			idx[o + 3] = a + 1
			idx[o + 4] = b + 1 if flip else b
			idx[o + 5] = b if flip else b + 1
			o += 6


## Four corners in order round the face, `nn` its outside.
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, ua := Vector2.ZERO, ub := Vector2(1, 0), ud := Vector2(1, 1), ue := Vector2(0, 1)) -> void:
	var s: int = v.size()
	_vert(a, nn, 0.0, ua)
	_vert(b, nn, 0.0, ub)
	_vert(d, nn, 0.0, ud)
	_vert(e, nn, 0.0, ue)
	if (b - a).cross(d - a).dot(nn) > 0.0:
		idx.append_array([s, s + 2, s + 1, s, s + 3, s + 2])
	else:
		idx.append_array([s, s + 1, s + 2, s, s + 2, s + 3])


## A round tube through `p`; `r0`, `r1` the radius at the first and last point.
func tube(p: PackedVector3Array, r0: float, r1: float, sides: int = 6, caps: bool = true) -> void:
	_k += 1
	var m: int = p.size()
	var t: Vector3 = (p[1] - p[0]).normalized()
	var x: Vector3 = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
	var base: int = v.size()
	for i: int in m:
		t = (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
		x = (x - t * x.dot(t)).normalized()
		var y: Vector3 = t.cross(x)
		var r: float = lerpf(r0, r1, float(i) / (m - 1))
		for k: int in sides + 1:
			var a: float = TAU * k / sides
			var d: Vector3 = x * cos(a) + y * sin(a)
			_vert(p[i] + d * r, d, 0.0, Vector2(i, float(k) / sides))
	rows(base, sides + 1, m)
	if caps:
		for e: int in 2:
			var nn: Vector3 = (p[0] - p[1] if e == 0 else p[m - 1] - p[m - 2]).normalized()
			var b2: int = v.size()
			for k: int in sides:
				_vert(v[base + (0 if e == 0 else m - 1) * (sides + 1) + k], nn, 0.6)
			for k: int in range(1, sides - 1):
				idx.append_array([b2, b2 + k, b2 + k + 1] if e == 0 else [b2, b2 + k + 1, b2 + k])


func rod(a: Vector3, b: Vector3, r: float, sides: int = 6) -> void:
	tube(PackedVector3Array([a, b]), r, r, sides, r > 0.05)


## A shape turned round +Y: `prof` is [radius, height, worn edge] from the bottom up the outside and in over the top.
func lathe(prof: PackedVector3Array, sides: int, t: Transform3D) -> void:
	_k += 1
	var p: Array = KitMesh.lathe(prof, sides)
	var base: int = v.size()
	var pv: PackedVector3Array = p[0]
	var m: int = pv.size()
	v.append_array(t * pv)
	var nb := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO)
	var from: int = n.size()
	n.append_array(nb * (p[1] as PackedVector3Array))
	if not t.basis.is_conformal() or absf(t.basis.x.length_squared() - 1.0) > 0.001:
		for i: int in range(from, n.size()):
			n[i] = n[i].normalized()
	for q: Color in p[2] as PackedColorArray:
		c.append(Color(q.r, lerpf(1.0, q.g, 0.5), fposmod(0.13 + (_k % 8) * 0.381, 1.0)))
	uv.append_array(p[3])
	uv2.resize(uv2.size() + m)
	var pc := PackedColorArray()
	pc.resize(m)
	pc.fill(paint)
	cust.append_array(pc)
	for i: int in p[4] as PackedInt32Array:
		idx.append(base + i)


## A ball, or an egg when `t` is stretched.
func ball(t: Transform3D, sides: int = 12, rings: int = 7) -> void:
	var prof := PackedVector3Array()
	for i: int in rings + 1:
		var a: float = PI * i / rings
		prof.append(Vector3(sin(a) if i > 0 and i < rings else 0.0, -cos(a), 0))
	lathe(prof, sides, t)


func empty() -> bool:
	return idx.is_empty()


## own_ice: for the run's shaders (UV2 and, if `glow`, the colour), else for the kit's.
func commit(own_ice: bool = false) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_COLOR] = cust if own_ice else c
	var fl: int = 0
	if own_ice:
		a[Mesh.ARRAY_TEX_UV2] = uv2
	else:
		a[Mesh.ARRAY_CUSTOM0] = cust.to_byte_array().to_float32_array()
		fl = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
	return m
