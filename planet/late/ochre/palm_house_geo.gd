extends RefCounted
## [late works] The Palm House's mesh maker: sweeps, blades and kit parts gathered into one surface.
## Faster than KitMesh.Builder for long runs, and it carries UV2 for the glass and stone shaders.
## Colours follow the kit: r edge, g occlusion, b seed; CUSTOM0 is the kit paint's colour.

const SELF := "res://planet/late/ochre/palm_house_geo.gd"

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var cust := PackedColorArray()
var idx := PackedInt32Array()
var painted := false              ## carries CUSTOM0 for KitMat.paint_vc
var paint := Color(1, 1, 1, 0)
var col := Color(0, 1, 0.5, 1)
var block := Vector2.ZERO         ## stone: length and height of a block, 0 for a plain face


func tris() -> int:
	@warning_ignore("integer_division")
	return idx.size() / 3


func empty() -> bool:
	return idx.is_empty()


func _fill(count: int, tone: Color) -> void:
	var cc := PackedColorArray()
	cc.resize(count)
	cc.fill(tone)
	c.append_array(cc)
	if painted:
		cc.fill(paint)
		cust.append_array(cc)


## A kit primitive ([verts, normals, colours, uvs, indices]).
func prim(p: Array, t: Transform3D = Transform3D.IDENTITY) -> void:
	var base: int = v.size()
	var pv: PackedVector3Array = p[0]
	v.append_array(t * pv)
	var b: Basis = t.basis
	var nb := Transform3D(b.inverse().transposed().orthonormalized(), Vector3.ZERO)
	n.append_array(nb * (p[1] as PackedVector3Array))
	c.append_array(p[2])
	uv.append_array(p[3])
	var u2 := PackedVector2Array()
	u2.resize(pv.size())
	u2.fill(block)
	uv2.append_array(u2)
	if painted:
		var cc := PackedColorArray()
		cc.resize(pv.size())
		cc.fill(paint)
		cust.append_array(cc)
	var pi: PackedInt32Array = p[4]
	var at: int = idx.size()
	idx.resize(at + pi.size())
	for i: int in pi.size():
		idx[at + i] = pi[i] + base


func box(size: Vector3, t: Transform3D, bevel: float = -1.0) -> void:
	prim(chamfer(size, bevel if bevel >= 0.0 else KitMesh.auto_bevel(size)), t)


static var _boxes: Dictionary = {}


## A box with cut edges, 44 triangles (the kit's has rings for its paint wear, seven times as many).
static func chamfer(size: Vector3, b: float) -> Array:
	var key: String = "%.3f,%.3f,%.3f,%.3f" % [size.x, size.y, size.z, b]
	if _boxes.has(key):
		return _boxes[key]
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var pu := PackedVector2Array()
	var pi := PackedInt32Array()
	var h: Vector3 = size * 0.5
	var face := func(ps: Array, nn: Array, edge: float) -> void:
		var base: int = pv.size()
		var mid := Vector3.ZERO
		for i: int in ps.size():
			var p: Vector3 = ps[i]
			mid += nn[i]
			pv.append(p)
			pn.append(nn[i])
			pc.append(Color(edge, lerpf(0.7, 1.0, clampf((p.y + h.y) / minf(size.y, 1.0), 0.0, 1.0)), 0.5, 1.0))
			var a: Vector3 = (nn[i] as Vector3).abs()
			pu.append(Vector2(p.x, p.z) if a.y > maxf(a.x, a.z) else (Vector2(p.z, p.y) if a.x > a.z else Vector2(p.x, p.y)))
		for i: int in range(1, ps.size() - 1):
			KitMesh._emit_tri(pi, base, base + i, base + i + 1, ps[0], ps[i], ps[i + 1], mid)
	# The point of corner s on the face of an axis.
	var pt := func(s: Vector3, axis: int) -> Vector3:
		var p: Vector3 = s * (h - Vector3(b, b, b))
		p[axis] = s[axis] * h[axis]
		return p
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var w: int = (axis + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[axis] = sg
			var ps: Array = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := Vector3.ZERO
				s[axis] = sg
				s[u] = q.x
				s[w] = q.y
				ps.append(pt.call(s, axis))
			face.call(ps, [nn, nn, nn, nn], 0.0)
			for sw: float in [-1.0, 1.0]:  # the edge between this face (axis) and the next (u), along w
				var a := Vector3.ZERO
				a[axis] = sg
				a[u] = sw
				var lo: Vector3 = a
				lo[w] = -1.0
				var hi: Vector3 = a
				hi[w] = 1.0
				var na := Vector3.ZERO
				na[axis] = sg
				var nu := Vector3.ZERO
				nu[u] = sw
				face.call([pt.call(lo, axis), pt.call(hi, axis), pt.call(hi, u), pt.call(lo, u)], [na.lerp(nu, 0.3).normalized(), na.lerp(nu, 0.3).normalized(), na.lerp(nu, 0.7).normalized(), na.lerp(nu, 0.7).normalized()], 1.0)
	for i: int in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var nn: Vector3 = s.normalized()
		face.call([pt.call(s, 0), pt.call(s, 1), pt.call(s, 2)], [nn, nn, nn], 1.0)
	_boxes[key] = [pv, pn, pc, pu, pi]
	return _boxes[key]


## A plain round bar between two points.
func rod(a: Vector3, b: Vector3, r: float, sides: int = 6) -> void:
	var l: float = a.distance_to(b)
	var p := PackedVector3Array([Vector3(r, 0, 0), Vector3(r, l, 0)])
	prim(KitMesh.lathe(p, sides), KitMesh.look_y(a, b - a))


## Two rows of points sharing normals: a strip of quads.
func strip(a: PackedVector3Array, b: PackedVector3Array, na: PackedVector3Array, nb: PackedVector3Array, ua: PackedVector2Array, ub: PackedVector2Array, tone_a: Color, tone_b: Color) -> void:
	var m: int = a.size()
	var base: int = v.size()
	v.append_array(a)
	v.append_array(b)
	n.append_array(na)
	n.append_array(nb)
	uv.append_array(ua)
	uv.append_array(ub)
	_fill(m, tone_a)
	_fill(m, tone_b)
	var u2 := PackedVector2Array()
	u2.resize(m * 2)
	u2.fill(block)
	uv2.append_array(u2)
	var flip := false
	for i: int in m - 1:
		var x: Vector3 = (a[i + 1] - a[i]).cross(b[i] - a[i])
		if x.length_squared() < 1e-9:
			x = (b[i + 1] - b[i]).cross(b[i] - a[i])
		if x.length_squared() > 1e-9:
			flip = x.dot(na[i] + nb[i]) > 0.0
			break
	var at: int = idx.size()
	idx.resize(at + (m - 1) * 6)
	for i: int in m - 1:
		var p: int = base + i
		var q: int = base + m + i
		idx[at] = p
		idx[at + 1] = q if flip else p + 1
		idx[at + 2] = p + 1 if flip else q
		idx[at + 3] = p + 1
		idx[at + 4] = q if flip else q + 1
		idx[at + 5] = q + 1 if flip else q
		at += 6


## A section (x, y of each frame, outline running anticlockwise) carried along frames. High: how far each
## frame's section is stretched upwards (ramps). Closed sections join their last point to the first.
func sweep(frames: Array[Transform3D], section: PackedVector2Array, closed: bool = true, high: PackedFloat32Array = PackedFloat32Array(), ends: bool = false, skip: PackedInt32Array = PackedInt32Array()) -> void:
	var m: int = frames.size()
	var k: int = section.size()
	var along_v: float = 0.0
	for e: int in (k if closed else k - 1):
		var p: Vector2 = section[e]
		var q: Vector2 = section[(e + 1) % k]
		var d: Vector2 = q - p
		if d.length_squared() < 1e-8 or e in skip:
			continue
		var n2 := Vector2(d.y, -d.x).normalized()
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var nn := PackedVector3Array()
		var ua := PackedVector2Array()
		var ub := PackedVector2Array()
		a.resize(m)
		b.resize(m)
		nn.resize(m)
		ua.resize(m)
		ub.resize(m)
		var s: float = 0.0
		var wall: bool = absf(n2.x) > 0.7
		for i: int in m:
			var f: Transform3D = frames[i]
			var h: float = high[i] if not high.is_empty() else 1.0
			a[i] = f * Vector3(p.x, p.y * h, 0)
			b[i] = f * Vector3(q.x, q.y * h, 0)
			nn[i] = f.basis * Vector3(n2.x, n2.y, 0)
			if i > 0:
				s += (a[i] + b[i]).distance_to(a[i - 1] + b[i - 1]) * 0.5
			ua[i] = Vector2(s, p.y * h if wall else along_v)
			ub[i] = Vector2(s, q.y * h if wall else along_v + d.length())
		if not high.is_empty():  # a ramp's top leans with it
			for i: int in m:
				var t: Vector3 = a[mini(i + 1, m - 1)] - a[maxi(i - 1, 0)]
				var x: Vector3 = t.cross(b[i] - a[i])
				if x.length_squared() > 1e-8:
					nn[i] = x.normalized() * signf(x.dot(nn[i]))
		strip(a, b, nn, nn, ua, ub, col, col)
		along_v += d.length()
	if ends:
		var tr: PackedInt32Array = Geometry2D.triangulate_polygon(section)
		for side: int in 2:
			var f: Transform3D = frames[0 if side == 0 else m - 1]
			var h: float = high[0 if side == 0 else m - 1] if not high.is_empty() else 1.0
			if h < 0.02:
				continue
			var away: Vector3 = (frames[0].origin - frames[1].origin if side == 0 else frames[m - 1].origin - frames[m - 2].origin).normalized()
			var ring := PackedVector3Array()
			for q: Vector2 in section:
				ring.append(f * Vector3(q.x, q.y * h, 0))
			fan(ring, tr, away)


## A flat face from its outline and triangles.
func fan(ring: PackedVector3Array, tr: PackedInt32Array, normal: Vector3) -> void:
	var base: int = v.size()
	v.append_array(ring)
	var flat: bool = absf(normal.y) > 0.7
	for p: Vector3 in ring:
		n.append(normal)
		uv.append(Vector2(p.x, p.z) if flat else Vector2(p.x + p.z, p.y))
		uv2.append(block)
	_fill(ring.size(), col)
	for i: int in range(0, tr.size(), 3):
		KitMesh._emit_tri(idx, base + tr[i], base + tr[i + 1], base + tr[i + 2], ring[tr[i]], ring[tr[i + 1]], ring[tr[i + 2]], normal)


## A level polygon, facing up.
func floor_poly(ring: PackedVector3Array) -> void:
	var flat := PackedVector2Array()
	for p: Vector3 in ring:
		flat.append(Vector2(p.x, p.z))
	fan(ring, Geometry2D.triangulate_polygon(flat), Vector3.UP)


## One narrow leaf: two faces folded along the middle. UV.x is how far it sways.
func leaf(at: Vector3, dir: Vector3, side: Vector3, length: float, width: float, tone: Color, out: Vector3, sway: float = 0.5, fold: float = 0.25, belly: float = 0.45) -> void:
	var base: int = v.size()
	var up: Vector3 = side.cross(dir).normalized()
	var mid: Vector3 = at + dir * length * belly
	v.append(at)
	v.append(mid + side * width * 0.5 + up * width * fold)
	v.append(at + dir * length)
	v.append(mid - side * width * 0.5 + up * width * fold)
	var nn: Vector3 = (up * signf(up.dot(out) + 0.0001) * 0.55 + out * 0.6).normalized()
	n.append(nn)
	n.append((nn - side * 0.35).normalized())
	n.append(nn)
	n.append((nn + side * 0.35).normalized())
	var dark: Color = tone.darkened(0.2)
	c.append(dark)
	c.append(tone)
	c.append(tone.lightened(0.12))
	c.append(tone.darkened(0.1))
	for i: int in 4:
		uv.append(Vector2(sway * [0.7, 0.9, 1.0, 0.9][i], 0))
	uv2.append(Vector2(0, 0.001))
	uv2.append(Vector2(1, belly))
	uv2.append(Vector2(0, 1))
	uv2.append(Vector2(-1, belly))
	idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## A long blade that bends down along its length (agaves, bananas, reeds): `rows` steps, folded.
func blade(at: Vector3, dir: Vector3, length: float, width: float, droop: float, rows: int, root: Color, tip: Color, sway: float = 0.5, shape: float = 1.0, fold: float = 0.3) -> void:
	var side: Vector3 = dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var out := Vector3(dir.x, 0, dir.z).normalized()
	var base: int = v.size()
	var p: Vector3 = at
	var d: Vector3 = dir.normalized()
	for i: int in rows + 1:
		var t: float = float(i) / rows
		var w: float = width * 0.5 * pow(sin(PI * clampf(t * 0.88 + 0.12, 0.0, 1.0)), shape)
		var up: Vector3 = side.cross(d).normalized()
		if i == rows:
			w = 0.0
		v.append(p + side * w + up * w * fold * 2.0)
		v.append(p)
		v.append(p - side * w + up * w * fold * 2.0)
		var nn: Vector3 = (up * 0.8 + out * 0.3 + Vector3.UP * 0.2).normalized()
		n.append((nn - side * 0.4).normalized())
		n.append(nn)
		n.append((nn + side * 0.4).normalized())
		var tone: Color = root.lerp(tip, t)
		c.append(tone)
		c.append(tone.lightened(0.14))
		c.append(tone.darkened(0.1))
		for k: int in 3:
			uv.append(Vector2(sway * t, 0))
			uv2.append(Vector2(1 - k, t + 0.001))
		if i > 0:
			var a: int = base + i * 3
			idx.append_array([a - 3, a, a - 2, a - 2, a, a + 1, a - 2, a + 1, a - 1, a - 1, a + 1, a + 2])
		d = (d + Vector3.DOWN * droop / rows).normalized()
		p += d * length / rows


## All of another gathering, moved and turned (fronds of a palm).
func add(o: RefCounted, t: Transform3D, sway: float = -1.0) -> void:
	var base: int = v.size()
	v.append_array(t * (o.v as PackedVector3Array))
	n.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (o.n as PackedVector3Array))
	c.append_array(o.c)
	if sway < 0.0:
		uv.append_array(o.uv)
	else:
		for u: Vector2 in (o.uv as PackedVector2Array):
			uv.append(Vector2(u.x * sway, u.y))
	uv2.append_array(o.uv2)
	if painted:
		cust.append_array(o.cust)
	var pi: PackedInt32Array = o.idx
	var at: int = idx.size()
	idx.resize(at + pi.size())
	for i: int in pi.size():
		idx[at + i] = pi[i] + base


func arrays() -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	if painted:
		a[Mesh.ARRAY_CUSTOM0] = cust.to_byte_array().to_float32_array()
	return a


func mesh(mat: Material, lods: bool = false) -> ArrayMesh:
	var m := ArrayMesh.new()
	var a: Array = arrays()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if painted else 0)
	m.surface_set_material(0, mat)
	if lods:
		AutoLod.later(m, [a])
	return m
