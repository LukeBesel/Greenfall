extends RefCounted
## [late] Mesh building for The Long Wire (long_wire.gd): one pile of triangles for one material, laid out as the art
## kit's surface shader wants it (COLOR.r worn edge, .g shade, .b seed; CUSTOM0 paint colour, a > 0.5 hazard stripes,
## 0.3 timber). Beams are copies of one box, so that a tower of a thousand of them builds in a few milliseconds.

static var _bv := PackedVector3Array()
static var _bn := PackedVector3Array()
static var _buv := PackedVector2Array()
static var _bidx := PackedInt32Array()

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var idx := PackedInt32Array()
var cust := PackedColorArray()
## The paint colour of what is added next.
var paint := Color(0.6, 0.5, 0.4, 0.0)
var _seed: float = 0.13


func _init() -> void:
	if _bv.is_empty():
		for ax: int in 3:
			for sg: float in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var q: int = _bv.size()
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p: Vector3 = nn * 0.5
					p[(ax + 1) % 3] = s.x * 0.5
					p[(ax + 2) % 3] = s.y * 0.5 * sg
					_bv.append(p)
					_bn.append(nn)
					_buv.append(Vector2(p.y, p.x + p.z))
				_bidx.append_array([q, q + 2, q + 1, q, q + 3, q + 2])


## A box with hard edges: `t` puts a cube of 1 m (centred) where it belongs, scale and all.
func _cube(t: Transform3D, size: Vector3) -> void:
	_seed = fposmod(_seed + 0.381, 1.0)
	var base: int = v.size()
	v.append_array(t.scaled_local(size) * _bv)
	n.append_array(Transform3D(t.basis, Vector3.ZERO) * _bn)
	var col := Color(0.25, 1.0, _seed)
	for i: int in 24:
		c.append(col)
		cust.append(paint)
		uv.append(_buv[i] * Vector2(size.y, size.x + size.z))
	for i: int in _bidx:
		idx.append(base + i)


## A square beam from a to b, `w` wide (level) and `h` high.
func beam(a: Vector3, b: Vector3, w: float, h: float = -1.0) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.001:
		return
	d /= l
	var side: Vector3 = (d.cross(Vector3.UP) if absf(d.y) < 0.985 else Vector3.RIGHT).normalized()
	side = (side - d * side.dot(d)).normalized()
	_cube(Transform3D(Basis(side, d, side.cross(d)), (a + b) * 0.5), Vector3(w, l, w if h < 0.0 else h))


## A box; with a chamfer for what is seen from near.
func box(size: Vector3, t: Transform3D, chamfer: float = 0.0) -> void:
	if chamfer <= 0.0:
		_cube(t, size)
		return
	_seed = fposmod(_seed + 0.381, 1.0)
	_prim(KitMesh.bevel_box(size, chamfer, 1), t)


func at(size: Vector3, p: Vector3, chamfer: float = 0.0, yaw: float = 0.0) -> void:
	box(size, Transform3D(Basis(Vector3.UP, yaw), p), chamfer)


## A shape turned round +Y: `prof` is [radius, height, worn edge] from the bottom up the outside and in over the top.
func lathe(prof: PackedVector3Array, sides: int, t: Transform3D) -> void:
	_seed = fposmod(_seed + 0.381, 1.0)
	_prim(KitMesh.lathe(prof, sides), t)


## A drum from a to b.
func drum(a: Vector3, b: Vector3, r: float, sides: int = 12) -> void:
	tube(PackedVector3Array([a, b]), r, r, sides)


func _prim(p: Array, t: Transform3D) -> void:
	var base: int = v.size()
	var pv: PackedVector3Array = p[0]
	v.append_array(t * pv)
	n.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (p[1] as PackedVector3Array))
	for q: Color in p[2] as PackedColorArray:
		c.append(Color(q.r, lerpf(1.0, q.g, 0.5), _seed))
	uv.append_array(p[3])
	for i: int in pv.size():
		cust.append(paint)
	for i: int in p[4] as PackedInt32Array:
		idx.append(base + i)


## A round tube through `p`; r0, r1: the radius at the first and last point.
func tube(p: PackedVector3Array, r0: float, r1: float, sides: int = 6, caps: bool = true) -> void:
	_seed = fposmod(_seed + 0.381, 1.0)
	var m: int = p.size()
	var t: Vector3 = (p[1] - p[0]).normalized()
	var x: Vector3 = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
	var base: int = v.size()
	var col := Color(0.0, 1.0, _seed)
	for i: int in m:
		t = (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
		x = (x - t * x.dot(t)).normalized()
		var y: Vector3 = t.cross(x)
		var r: float = lerpf(r0, r1, float(i) / (m - 1))
		for k: int in sides + 1:
			var a: float = TAU * k / sides
			var d: Vector3 = x * cos(a) + y * sin(a)
			v.append(p[i] + d * r)
			n.append(d)
			c.append(col)
			uv.append(Vector2(i, float(k) / sides))
			cust.append(paint)
	for i: int in m - 1:
		for k: int in sides:
			var a: int = base + i * (sides + 1) + k
			var b: int = a + sides + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	if caps:
		for e: int in 2:
			var q: int = 0 if e == 0 else m - 1
			var nn: Vector3 = (p[0] - p[1] if e == 0 else p[m - 1] - p[m - 2]).normalized()
			var b2: int = v.size()
			for k: int in sides:
				v.append(v[base + q * (sides + 1) + k])
				n.append(nn)
				c.append(Color(0.6, 1.0, _seed))
				uv.append(Vector2.ZERO)
				cust.append(paint)
			for k: int in range(1, sides - 1):
				idx.append_array([b2, b2 + k, b2 + k + 1] if e == 0 else [b2, b2 + k + 1, b2 + k])


## A flat piece with four corners, seen from the side the normal `nn` points to; `u`: its corners in the shader.
func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nn: Vector3, u: PackedVector2Array = []) -> void:
	var q: int = v.size()
	var i: int = 0
	for p: Vector3 in [a, b, cc, d]:
		v.append(p)
		n.append(nn)
		c.append(Color(0.0, 1.0, _seed))
		uv.append(u[i] if u.size() == 4 else Vector2.ZERO)
		cust.append(paint)
		i += 1
	if (b - a).cross(cc - a).dot(nn) > 0.0:
		idx.append_array([q, q + 2, q + 1, q, q + 3, q + 2])
	else:
		idx.append_array([q, q + 1, q + 2, q, q + 2, q + 3])


func commit() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_CUSTOM0] = cust.to_byte_array().to_float32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
