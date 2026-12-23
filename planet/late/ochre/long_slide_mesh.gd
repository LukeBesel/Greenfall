extends RefCounted
## [late] Mesh building for The Long Slide (long_slide.gd): one pile of triangles for one material, laid out as the
## art kit's surface shader wants it (COLOR.r worn edge, .g shade, .b seed; CUSTOM0 paint colour), or for the glass
## (UV = metres along the line, place across; UV2 = what kind of glass).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var cust := PackedColorArray()
## The paint colour of what is added next.
var paint := Color(0.9, 0.88, 0.83, 0.0)
var _seed: float = 0.13


func _vert(p: Vector3, nn: Vector3, edge: float = 0.0, u: Vector2 = Vector2.ZERO, u2: Vector2 = Vector2.ZERO) -> void:
	v.append(p)
	n.append(nn)
	c.append(Color(edge, 1.0, _seed))
	uv.append(u)
	uv2.append(u2)
	cust.append(paint)


## Joins rows of `w` points each (they must have been added row by row from `base`). `flip`: seen from the other side.
func _rows(base: int, w: int, rows: int, flip: bool = false) -> void:
	for i: int in rows - 1:
		for k: int in w - 1:
			var a: int = base + i * w + k
			var b: int = a + w
			if flip:
				idx.append_array([a, a + 1, b, a + 1, b + 1, b])
			else:
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])


## A round tube through `p`; `r` the radius at the first and last point.
func tube(p: PackedVector3Array, r0: float, r1: float, sides: int = 6, caps: bool = true) -> void:
	_seed = fposmod(_seed + 0.381, 1.0)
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
	_rows(base, sides + 1, m)
	if caps:
		for e: int in 2:
			var q: int = 0 if e == 0 else m - 1
			var nn: Vector3 = (p[0] - p[1] if e == 0 else p[m - 1] - p[m - 2]).normalized()
			var b2: int = v.size()
			for k: int in sides:
				_vert(v[base + q * (sides + 1) + k], nn, 0.6)
			for k: int in range(1, sides - 1):
				idx.append_array([b2, b2 + k, b2 + k + 1] if e == 0 else [b2, b2 + k + 1, b2 + k])


func rod(a: Vector3, b: Vector3, r: float, sides: int = 5) -> void:
	tube(PackedVector3Array([a, b]), r, r, sides, r > 0.05)


## A tube that follows the frames `f`, off their origin by `off` (x right, y up).
func along(f: Array[Transform3D], off: Vector2, r: float, sides: int = 6) -> void:
	var p := PackedVector3Array()
	for t: Transform3D in f:
		p.append(t * Vector3(off.x, off.y, 0.0))
	tube(p, r, r, sides)


## A box with hard edges (small parts) or a chamfer along its upright and top edges.
func box(size: Vector3, t: Transform3D, chamfer: float = 0.0) -> void:
	_seed = fposmod(_seed + 0.381, 1.0)
	if chamfer > 0.0:
		_prim(KitMesh.bevel_box(size, chamfer, 1), t)
		return
	var h: Vector3 = size * 0.5
	for ax: int in 3:
		for sg: float in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(ax + 1) % 3] = h[(ax + 1) % 3]
			b[(ax + 2) % 3] = h[(ax + 2) % 3] * sg
			var o: Vector3 = nn * h[ax]
			var q: int = v.size()
			var wn: Vector3 = (t.basis * nn).normalized()
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at: Vector3 = o + a * s.x + b * s.y
				_vert(t * at, wn, 0.25, Vector2(at.x, at.z + at.y) if size.x > size.z else Vector2(at.z, at.x + at.y))
			idx.append_array([q, q + 2, q + 1, q, q + 3, q + 2])


## A shape turned round +Y: `prof` is [radius, height] from the bottom up the outside and in over the top.
func lathe(prof: PackedVector3Array, sides: int, t: Transform3D) -> void:
	_prim(KitMesh.lathe(prof, sides), t)


func _prim(p: Array, t: Transform3D) -> void:
	var base: int = v.size()
	var pv: PackedVector3Array = p[0]
	v.append_array(t * pv)
	n.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (p[1] as PackedVector3Array))
	for q: Color in p[2] as PackedColorArray:
		c.append(Color(q.r, lerpf(1.0, q.g, 0.5), _seed))
	uv.append_array(p[3])
	for i: int in pv.size():
		uv2.append(Vector2.ZERO)
		cust.append(paint)
	for i: int in p[4] as PackedInt32Array:
		idx.append(base + i)


func empty() -> bool:
	return idx.is_empty()


func commit(with_uv2: bool = false) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var fl: int = 0
	if with_uv2:
		a[Mesh.ARRAY_TEX_UV2] = uv2
	else:
		a[Mesh.ARRAY_CUSTOM0] = cust.to_byte_array().to_float32_array()
		fl = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
	return m
