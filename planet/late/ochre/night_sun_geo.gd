extends KitMesh.Builder
## [late] Geometry for the Night Sun (night_sun.gd): a KitMesh builder that appends whole arrays at once
## (the plain one walks every vertex; this tower has some eighty thousand) and the shapes the kit lacks.
## Angles run from +Z towards +X: `pol(a)` turns a part made in front of the axis to angle a.

const Geo := preload("night_sun_geo.gd")


static func pol(deg: float, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3(0, y, 0))


static func at(deg: float, r: float, y: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(sin(a) * r, y, cos(a) * r)


## The same as KitMesh.Builder.add. A primitive with no colours of its own is flat (no worn edges).
func add(key: String, prim: Array, t: Transform3D = Transform3D.IDENTITY, seed_: float = -1.0, ao_bottom: float = 1.0) -> void:
	var route: Array = _route(key)
	var s: Array = _surf(route[0])
	var pv: PackedVector3Array = prim[0]
	var pc: PackedColorArray = prim[2]
	var n: int = pv.size()
	var sd: float = seed_ if seed_ >= 0.0 else rng.randf()
	var tn: PackedVector3Array = Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (prim[1] as PackedVector3Array)
	if absf(t.basis.x.length_squared() - 1.0) + absf(t.basis.y.length_squared() - 1.0) + absf(t.basis.z.length_squared() - 1.0) > 0.002:
		for i: int in n:
			tn[i] = tn[i].normalized()
	var cols := PackedColorArray()
	cols.resize(n)
	if pc.is_empty():
		cols.fill(Color(0.0, 1.0, sd))
	else:
		for i: int in n:
			var c: Color = pc[i]
			cols[i] = Color(c.r, lerpf(1.0, c.g, ao_bottom), sd)
	var cust := PackedColorArray()
	cust.resize(n)
	cust.fill(route[1])
	_append(s, t * pv, tn, cols, KitMesh.grain_uv(prim) if key.begins_with("wood:") else prim[3], prim[4], cust.to_byte_array().to_float32_array())


static func _append(s: Array, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array, cust: PackedFloat32Array) -> void:
	var sv: PackedVector3Array = s[0]
	var base: int = sv.size()
	sv.append_array(v)
	s[0] = sv
	var sn: PackedVector3Array = s[1]
	sn.append_array(n)
	s[1] = sn
	var sc: PackedColorArray = s[2]
	sc.append_array(c)
	s[2] = sc
	var su: PackedVector2Array = s[3]
	su.append_array(uv)
	s[3] = su
	var out: PackedInt32Array = idx.duplicate()
	for i: int in out.size():
		out[i] += base
	var si: PackedInt32Array = s[4]
	si.append_array(out)
	s[4] = si
	var sx: PackedFloat32Array = s[5]
	sx.append_array(cust)
	s[5] = sx


## Everything in `part` once more at t (a turn or a move, no scaling).
func stamp(part: KitMesh.Builder, t: Transform3D) -> void:
	var turn := Transform3D(t.basis, Vector3.ZERO)
	for key: String in part.order:
		var p: Array = part.surf[key]
		_append(_surf(key), t * (p[0] as PackedVector3Array), turn * (p[1] as PackedVector3Array), p[2], p[3], p[4], p[5])


## Small parts as plain boxes: a bevel under a centimetre is never seen and costs four times as much.
func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, bevel: float = -1.0, _seg: int = 1) -> void:
	if minf(size.x, minf(size.y, size.z)) < 0.12:
		cube(key, size, t)
	else:
		add(key, _block(size, bevel if bevel > 0.0 else KitMesh.auto_bevel(size)), t)


func rod(key: String, a: Vector3, b: Vector3, radius: float, sides: int = 8) -> void:
	bar(key, a, b, radius, mini(sides, 6))


func cube(key: String, size: Vector3, t: Transform3D) -> void:
	add(key, _cube(size), t)


## A box with plain chamfers: 44 triangles where the kit's rounded one has 300.
static func _block(size: Vector3, ch: float) -> Array:
	return KitMesh._prim("ns_block:%.3f,%.3f,%.3f:%.3f" % [size.x, size.y, size.z, ch], func() -> Array:
		var g := Grid.new()
		var h: Vector3 = size * 0.5
		var c: float = minf(ch, minf(h.x, minf(h.y, h.z)) * 0.9)
		var q: Vector3 = h - Vector3.ONE * c
		for ax: int in 3:
			var iu: int = (ax + 1) % 3
			var iw: int = (ax + 2) % 3
			var u := Vector3.ZERO
			u[iu] = 1.0
			var w := Vector3.ZERO
			w[iw] = 1.0
			var n := Vector3.ZERO
			n[ax] = 1.0
			for sg: float in [-1.0, 1.0]:
				var m: Vector3 = n * sg * h[ax]
				g.quad(m - u * q[iu] - w * q[iw], m + u * q[iu] - w * q[iw], m + u * q[iu] + w * q[iw], m - u * q[iu] + w * q[iw], n * sg)
			for su: float in [-1.0, 1.0]:  # the four edges that run along this axis
				for sw: float in [-1.0, 1.0]:
					var e: Vector3 = u * su * h[iu] + w * sw * q[iw]
					var f: Vector3 = u * su * q[iu] + w * sw * h[iw]
					g.quad(e - n * q[ax], f - n * q[ax], f + n * q[ax], e + n * q[ax], (u * su + w * sw) * sqrt(0.5))
		for k: int in 8:
			var sg := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
			var base: int = g.v.size()
			for ax: int in 3:
				var p: Vector3 = q * sg
				p[ax] = h[ax] * sg[ax]
				g.v.append(p)
				g.n.append(sg.normalized())
				g.uv.append(Vector2.ZERO)
			KitMesh._emit_tri(g.i, base, base + 1, base + 2, g.v[base], g.v[base + 1], g.v[base + 2], sg)
		for nn: Vector3 in g.n:
			g.c.append(Color(0.0 if maxf(absf(nn.x), maxf(absf(nn.y), absf(nn.z))) > 0.99 else 1.0, 1, 0.5))
		return g.arrays())


static func _cube(size: Vector3) -> Array:
	return KitMesh._prim("ns_cube:%.3f,%.3f,%.3f" % [size.x, size.y, size.z], func() -> Array:
		var g := Grid.new()
		var h: Vector3 = size * 0.5
		for ax: int in 3:
			for sg: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = h[(ax + 1) % 3]
				var w := Vector3.ZERO
				w[(ax + 2) % 3] = h[(ax + 2) % 3]
				var c: Vector3 = n * h[ax]
				g.quad(c - u - w, c + u - w, c + u + w, c - u + w, n)
		return g.flat())


## An open tube between two points.
func bar(key: String, a: Vector3, b: Vector3, r: float, sides: int = 6) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.001:
		return
	var prim: Array = KitMesh._prim("ns_bar:%.3f,%.3f,%d" % [r, l, sides], func() -> Array:
		var g := Grid.new()
		for k: int in sides + 1:
			var n := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
			for e: int in 2:
				g.v.append(n * r + Vector3(0, l * e, 0))
				g.n.append(n)
				g.uv.append(Vector2(k * 0.1, l * e))
			if k > 0:
				g.face(k * 2 - 2, k * 2 - 1, k * 2 + 1, k * 2)
		return g.flat())
	add(key, prim, KitMesh.look_y(a, d))


## A flat-sided member between two points, w wide and d deep; `out` is the way its depth looks.
func beam(key: String, a: Vector3, b: Vector3, w: float, d: float, out: Vector3) -> void:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = y.cross(out).normalized()
	cube(key, Vector3(w, a.distance_to(b), d), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


## A bevelled bar of changing size along a curve in the plane x = 0 (z out, y up). Each point is
## Vector4(z, y, width, depth); `off` shifts it along its own outward side.
func curve_bar(key: String, pts: PackedVector4Array, off: float, ch: float, t: Transform3D = Transform3D.IDENTITY) -> void:
	var g := Grid.new()
	var np: int = pts.size()
	var ring: Array[PackedVector3Array] = []
	var outs := PackedVector3Array()
	for i: int in np:
		var p: Vector4 = pts[i]
		var q0: Vector4 = pts[maxi(i - 1, 0)]
		var q1: Vector4 = pts[mini(i + 1, np - 1)]
		var d := Vector3(0, q1.y - q0.y, q1.x - q0.x).normalized()
		var o := Vector3(0, -d.z, d.y)
		var c := Vector3(0, p.y, p.x) + o * off
		var w: float = p.z * 0.5
		var h: float = p.w * 0.5
		var e: float = minf(ch, minf(w, h) * 0.6)
		var r := PackedVector3Array()
		for q: Vector2 in [Vector2(-w + e, h), Vector2(w - e, h), Vector2(w, h - e), Vector2(w, -h + e), Vector2(w - e, -h), Vector2(-w + e, -h), Vector2(-w, -h + e), Vector2(-w, h - e)]:
			r.append(c + Vector3(q.x, 0, 0) + o * q.y)
		ring.append(r)
		outs.append(o)
	for f: int in 8:
		var base: int = g.v.size()
		for i: int in np:
			var side := Vector2([0, 1, 1, 1, 0, -1, -1, -1][f], [1, 1, 0, -1, -1, -1, 0, 1][f]).normalized()
			var nn: Vector3 = Vector3(side.x, 0, 0) + outs[i] * side.y
			for e: int in 2:
				g.v.append(ring[i][(f + e) % 8])
				g.n.append(nn)
				g.c.append(Color(float(f % 2), 1, 0.5))
				g.uv.append(Vector2(e, pts[i].y))
			if i > 0:
				g.face(base + i * 2 - 2, base + i * 2 - 1, base + i * 2 + 1, base + i * 2)
	for e: int in 2:  # ends
		var r: PackedVector3Array = ring[0] if e == 0 else ring[np - 1]
		var d: Vector3 = (Vector3(0, pts[0].y - pts[1].y, pts[0].x - pts[1].x) if e == 0 else Vector3(0, pts[np - 1].y - pts[np - 2].y, pts[np - 1].x - pts[np - 2].x)).normalized()
		var base: int = g.v.size()
		for p: Vector3 in r:
			g.v.append(p)
			g.n.append(d)
			g.c.append(Color(0, 1, 0.5))
			g.uv.append(Vector2.ZERO)
		for k: int in range(1, 7):
			KitMesh._emit_tri(g.i, base, base + k, base + k + 1, g.v[base], g.v[base + k], g.v[base + k + 1], d)
	add(key, g.arrays(), t)


## A piece of a ring: the profile (radius, height, edge) swept from angle a0 to a1 (degrees), with
## hard corners where the profile turns. `inward` flips it (a hall's wall).
func ring(key: String, profile: PackedVector3Array, a0: float, a1: float, sides: int, t: Transform3D = Transform3D.IDENTITY, inward: bool = false) -> void:
	add(key, _ring(profile, a0, a1, sides, inward), t)


static func _ring(profile: PackedVector3Array, a0: float, a1: float, sides: int, inward: bool) -> Array:
	return KitMesh._prim("ns_ring:%.2f,%.2f,%d,%s:%d" % [a0, a1, sides, inward, str(profile).hash()], func() -> Array:
		var g := Grid.new()
		for s: int in profile.size() - 1:
			var p: Vector3 = profile[s]
			var q: Vector3 = profile[s + 1]
			var n2 := Vector2(q.y - p.y, p.x - q.x).normalized() * (-1.0 if inward else 1.0)
			var base: int = g.v.size()
			for k: int in sides + 1:
				var a: float = deg_to_rad(lerpf(a0, a1, float(k) / sides))
				var o := Vector3(sin(a), 0, cos(a))
				for e: int in 2:
					var r: Vector3 = q if e == 1 else p
					g.v.append(o * r.x + Vector3(0, r.y, 0))
					g.n.append(o * n2.x + Vector3(0, n2.y, 0))
					g.c.append(Color(r.z, 1, 0.5))
					g.uv.append(Vector2(a * maxf(r.x, 0.1), r.y))
				if k > 0:
					g.face(base + k * 2 - 2, base + k * 2 - 1, base + k * 2 + 1, base + k * 2)
		return g.arrays())


## One dressed stone of a ring course: r0 to r1 out from the axis, y0 to y1, `half` degrees to either
## side of +Z, its edges chamfered by ch so that the joints show; the face leans in by `lean`.
static func stone(r0: float, r1: float, y0: float, y1: float, half: float, ch: float, lean: float = 0.0, steps: int = 1) -> Array:
	return KitMesh._prim("ns_stone:%.2f,%.2f,%.2f,%.2f,%.3f,%.3f,%.2f,%d" % [r0, r1, y0, y1, half, ch, lean, steps], func() -> Array:
		var g := Grid.new()
		var e: float = rad_to_deg(ch / r1)
		var prof: Array[Vector2] = [Vector2(r1 - ch, y0), Vector2(r1, y0 + ch), Vector2(r1 - lean, y1 - ch), Vector2(r1 - lean - ch, y1), Vector2(r0, y1)]
		var spans: Array = [[-half, -half + e, 1, 1], [-half + e, half - e, steps, 0], [half - e, half, 1, 2]]
		for s: int in 4:
			var p: Vector2 = prof[s]
			var q: Vector2 = prof[s + 1]
			var n2 := Vector2(q.y - p.y, p.x - q.x).normalized()
			for sp: Array in spans:
				var base: int = g.v.size()
				var m: int = sp[2]
				for k: int in m + 1:
					var a: float = deg_to_rad(lerpf(sp[0], sp[1], float(k) / m))
					var o := Vector3(sin(a), 0, cos(a))
					var sink: float = ch if (int(sp[3]) == 1 and k == 0) or (int(sp[3]) == 2 and k == m) else 0.0
					var nn: Vector3 = o * n2.x + Vector3(0, n2.y, 0)
					if int(sp[3]) > 0:
						nn = (nn + Vector3(o.z, 0, -o.x) * (-1.0 if int(sp[3]) == 1 else 1.0)).normalized()
					for r: Vector2 in [p, q]:
						g.v.append(o * (r.x - sink * n2.x) + Vector3(0, r.y - sink * n2.y, 0))
						g.n.append(nn)
						g.c.append(Color(1.0 if int(sp[3]) > 0 or s % 2 == 0 else 0.0, 0.72 if sink > 0.0 else 1.0, 0.5))
						g.uv.append(Vector2(a * r1, r.y))
					if k > 0:
						g.face(base + k * 2 - 2, base + k * 2 - 1, base + k * 2 + 1, base + k * 2)
		return g.arrays())


## Four corners counted round the face, uv in metres.
static func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> Array:
	var g := Grid.new()
	g.quad(a, b, c, d, n)
	return g.flat()


class Grid:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

	func face(p: int, q: int, r: int, s: int) -> void:
		var nn: Vector3 = n[p] + n[r]
		KitMesh._emit_tri(i, p, q, r, v[p], v[q], v[r], nn)
		KitMesh._emit_tri(i, p, r, s, v[p], v[r], v[s], nn)

	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nn: Vector3) -> void:
		var base: int = v.size()
		v.append_array([a, b, cc, d])
		n.append_array([nn, nn, nn, nn])
		var w: float = a.distance_to(b)
		var h: float = a.distance_to(d)
		uv.append_array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
		face(base, base + 1, base + 2, base + 3)

	func flat() -> Array:
		return [v, n, PackedColorArray(), uv, i]

	func arrays() -> Array:
		return [v, n, c, uv, i]
