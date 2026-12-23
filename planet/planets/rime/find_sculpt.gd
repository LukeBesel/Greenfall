extends RefCounted
## The shapes Rime's finds are made of (find_props.gd): turned, bent, cut and swept forms with their
## colours painted on, gathered into one mesh with one surface per kind of stuff (STUFF). So a whole
## model is one node and two to four draw calls, and every model shares the same few materials.
## Colour: a Color, or a Callable (centre of the face, in the shape's own space) -> Color.

enum { WOOL, PAINT, METAL, ICE, GLOW }

const CREASE: float = 0.72  # faces that turn less than about 44 degrees share a soft edge

static var _mats: Dictionary = {}

var base := Transform3D.IDENTITY  # turns the whole model

var _v: Dictionary = {}  # stuff -> its corners, normals and colours
var _n: Dictionary = {}
var _c: Dictionary = {}


## WOOL dull cloth, paper, wood; PAINT enamel, rubber, glaze; METAL; ICE see-through; GLOW gives light of its own.
static func stuff(kind: int) -> StandardMaterial3D:
	if not _mats.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		match kind:
			WOOL:
				m.roughness = 0.94
			PAINT:
				m.roughness = 0.38
			METAL:
				m.roughness = 0.36
				m.metallic = 0.45
			ICE:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.06
				m.metallic_specular = 0.7
			GLOW:
				m.roughness = 0.5
				m.emission_enabled = true
				m.emission = Color(1.0, 0.62, 0.22)
				m.emission_energy_multiplier = 0.55
		_mats[kind] = m
	return _mats[kind]


func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var kinds: Array = _v.keys()
	kinds.sort()
	for kind: int in kinds:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array(_v[kind])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array(_n[kind])
		a[Mesh.ARRAY_COLOR] = PackedColorArray(_c[kind])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, stuff(kind))
	return out


# --- Faces -------------------------------------------------------------------------------------

func _tri(kind: int, col: Variant, xf: Transform3D, p: Array[Vector3], n: Array[Vector3]) -> void:
	var cross: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if cross.length_squared() < 1.0e-16:
		return
	if not _v.has(kind):
		_v[kind] = []
		_n[kind] = []
		_c[kind] = []
	var c: Color = (col as Callable).call((p[0] + p[1] + p[2]) / 3.0) if col is Callable else col
	xf = base * xf
	var nb: Basis = xf.basis.inverse().transposed()
	# Godot's front is clockwise; a mirrored xf turns that round.
	var back: bool = cross.dot(n[0] + n[1] + n[2]) > 0.0
	if xf.basis.determinant() < 0.0:
		back = not back
	for k: int in ([0, 2, 1] if back else [0, 1, 2]):
		(_v[kind] as Array).append(xf * p[k])
		(_n[kind] as Array).append((nb * n[k]).normalized())
		(_c[kind] as Array).append(c)


func _quad(kind: int, col: Variant, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	if col is Callable:  # both halves alike
		col = (col as Callable).call((a + b + c + d) * 0.25)
	_tri(kind, col, xf, [a, b, c], [na, nb, nc])
	_tri(kind, col, xf, [a, c, d], [na, nc, nd])


## A form turned round the y axis. line: (radius, height) from the bottom middle, up the outside.
## rib/ribs: how deep and how many upright folds (knitting, a cactus).
func turned(kind: int, col: Variant, line: Array[Vector2], xf := Transform3D.IDENTITY, seg: int = 28, rib: float = 0.0, ribs: int = 0) -> void:
	var dirs: Array[Vector2] = []
	for i: int in line.size() - 1:
		var d: Vector2 = (line[i + 1] - line[i]).normalized()
		dirs.append(Vector2(d.y, -d.x))
	for i: int in dirs.size():
		var lo: Vector2 = dirs[i]
		var hi: Vector2 = dirs[i]
		if i > 0 and dirs[i - 1].dot(dirs[i]) > CREASE:
			lo = (dirs[i - 1] + dirs[i]).normalized()
		if i < dirs.size() - 1 and dirs[i + 1].dot(dirs[i]) > CREASE:
			hi = (dirs[i + 1] + dirs[i]).normalized()
		for j: int in seg:
			var a0: float = TAU * j / seg
			var a1: float = TAU * (j + 1) / seg
			_quad(kind, col, xf,
				_turn(line[i], a0, rib, ribs), _turn(line[i], a1, rib, ribs), _turn(line[i + 1], a1, rib, ribs), _turn(line[i + 1], a0, rib, ribs),
				_turn_n(lo, a0, rib, ribs), _turn_n(lo, a1, rib, ribs), _turn_n(hi, a1, rib, ribs), _turn_n(hi, a0, rib, ribs))


func _turn(p: Vector2, a: float, rib: float, ribs: int) -> Vector3:
	var r: float = p.x * (1.0 + rib * cos(a * ribs))
	return Vector3(sin(a) * r, p.y, cos(a) * r)


func _turn_n(n: Vector2, a: float, rib: float, ribs: int) -> Vector3:
	var lean: float = atan(rib * ribs * sin(a * ribs)) * absf(n.x)
	return Vector3(sin(a + lean) * n.x, n.y, cos(a + lean) * n.x)


func rod(kind: int, col: Variant, r: float, h: float, xf := Transform3D.IDENTITY, seg: int = 16, r_top: float = -1.0) -> void:
	var t: float = r if r_top < 0.0 else r_top
	var b: float = minf(minf(r, h * 0.5) * 0.2, 0.006)
	turned(kind, col, [Vector2(0, 0), Vector2(maxf(r - b, 0.0), 0), Vector2(r, b), Vector2(t, h - b), Vector2(maxf(t - b, 0.0), h), Vector2(0, h)], xf, seg)


func ball(kind: int, col: Variant, r: float, xf := Transform3D.IDENTITY, seg: int = 20) -> void:
	var line: Array[Vector2] = []
	var rows: int = maxi(seg / 2, 4)
	for i: int in rows + 1:
		var a: float = PI * i / rows
		line.append(Vector2(sin(a) * r, -cos(a) * r))
	turned(kind, col, line, xf, seg)


## A box with its edges taken off; its middle is the origin.
func box(kind: int, col: Variant, size: Vector3, xf := Transform3D.IDENTITY, cut: float = 0.005) -> void:
	var h: Vector3 = size * 0.5
	var b: float = minf(cut, minf(h.x, minf(h.y, h.z)) * 0.45)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for k: int in 3:
		var u: int = (k + 1) % 3
		var w: int = (k + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = axes[k] * s
			var c: Array[Vector3] = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				c.append(n * h[k] + axes[u] * q.x * (h[u] - b) + axes[w] * q.y * (h[w] - b))
			_quad(kind, col, xf, c[0], c[1], c[2], c[3], n, n, n, n)
			for t: float in [-1.0, 1.0]:  # the edge between this face and the next axis' face
				var m: Vector3 = axes[u] * t
				var e0: Vector3 = n * h[k] + m * (h[u] - b)
				var e1: Vector3 = n * (h[k] - b) + m * h[u]
				var along: Vector3 = axes[w] * (h[w] - b)
				_quad(kind, col, xf, e0 - along, e0 + along, e1 + along, e1 - along, n, n, m, m)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var i := Vector3(sx * (h.x - b), sy * (h.y - b), sz * (h.z - b))
				_tri(kind, col, xf, [i + Vector3(sx * b, 0, 0), i + Vector3(0, sy * b, 0), i + Vector3(0, 0, sz * b)], [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)])


## A bent rod along these points; closed joins its ends. r_end: it narrows to this.
func bent(kind: int, col: Variant, pts: Array[Vector3], r: float, xf := Transform3D.IDENTITY, seg: int = 10, closed: bool = false, r_end: float = -1.0) -> void:
	var n: int = pts.size()
	var rows: Array = []
	var norms: Array = []
	var side := Vector3.ZERO
	for i: int in n:
		var before: Vector3 = pts[(i - 1 + n) % n] if closed or i > 0 else pts[0]
		var after: Vector3 = pts[(i + 1) % n] if closed or i < n - 1 else pts[n - 1]
		var t: Vector3 = (after - before).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - t * side.dot(t)).normalized()
		var up: Vector3 = t.cross(side)
		var rr: float = r if r_end < 0.0 else lerpf(r, r_end, float(i) / (n - 1))
		var row: Array[Vector3] = []
		var nrow: Array[Vector3] = []
		for j: int in seg:
			var d: Vector3 = side * cos(TAU * j / seg) + up * sin(TAU * j / seg)
			row.append(pts[i] + d * rr)
			nrow.append(d)
		rows.append(row)
		norms.append(nrow)
	for i: int in (n if closed else n - 1):
		var i1: int = (i + 1) % n
		for j: int in seg:
			var j1: int = (j + 1) % seg
			_quad(kind, col, xf, rows[i][j], rows[i][j1], rows[i1][j1], rows[i1][j], norms[i][j], norms[i][j1], norms[i1][j1], norms[i1][j])
	if not closed:
		for e: int in [0, n - 1]:
			var out: Vector3 = (pts[0] - pts[1] if e == 0 else pts[n - 1] - pts[n - 2]).normalized()
			for j: int in seg:
				_tri(kind, col, xf, [pts[e], rows[e][j], rows[e][(j + 1) % seg]], [out, out, out])


## A flat outline (x, y) cut from a sheet `thick` deep, its middle at z = 0.
func cut(kind: int, col: Variant, outline: PackedVector2Array, thick: float, xf := Transform3D.IDENTITY) -> void:
	var h := Vector3(0, 0, thick * 0.5)
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for i: int in range(0, idx.size(), 3):
		var a: Vector3 = _v3(outline[idx[i]])
		var b: Vector3 = _v3(outline[idx[i + 1]])
		var c: Vector3 = _v3(outline[idx[i + 2]])
		_tri(kind, col, xf, [a + h, b + h, c + h], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		_tri(kind, col, xf, [a - h, b - h, c - h], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	var turn: float = -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	var m: int = outline.size()
	var sides: Array[Vector3] = []
	for i: int in m:
		var d: Vector2 = (outline[(i + 1) % m] - outline[i]).normalized() * turn
		sides.append(Vector3(d.y, -d.x, 0))
	for i: int in m:
		var n: Vector3 = sides[i]
		var n0: Vector3 = (n + sides[(i - 1 + m) % m]).normalized() if n.dot(sides[(i - 1 + m) % m]) > CREASE else n
		var n1: Vector3 = (n + sides[(i + 1) % m]).normalized() if n.dot(sides[(i + 1) % m]) > CREASE else n
		var a: Vector3 = _v3(outline[i])
		var b: Vector3 = _v3(outline[(i + 1) % m])
		_quad(kind, col, xf, a - h, b - h, b + h, a + h, n0, n1, n1, n0)


static func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, 0)


## A picture (x = along the round, y = up) laid on an upright round wall of radius r, facing +z.
func wrap(kind: int, col: Variant, outline: PackedVector2Array, r: float, xf := Transform3D.IDENTITY) -> void:
	var lo: float = INF
	var hi: float = -INF
	for p: Vector2 in outline:
		lo = minf(lo, p.x)
		hi = maxf(hi, p.x)
	var strips: int = maxi(ceili((hi - lo) / (r * 0.16)), 1)
	var w: float = (hi - lo) / strips
	for s: int in strips:
		var x: float = lo + s * w
		var strip := PackedVector2Array([Vector2(x, -9), Vector2(x + w, -9), Vector2(x + w, 9), Vector2(x, 9)])
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(outline, strip):
			var idx: PackedInt32Array = Geometry2D.triangulate_polygon(piece)
			for i: int in range(0, idx.size(), 3):
				var p: Array[Vector3] = []
				var n: Array[Vector3] = []
				for k: int in 3:
					var q: Vector2 = piece[idx[i + k]]
					var d := Vector3(sin(q.x / r), 0, cos(q.x / r))
					p.append(d * r + Vector3(0, q.y, 0))
					n.append(d)
				_tri(kind, col, xf, p, n)


## A soft skin over rings of points (each ring goes round, all with the same count); its ends close.
func skin(kind: int, col: Variant, rings: Array, xf := Transform3D.IDENTITY) -> void:
	var m: int = (rings[0] as Array).size()
	var norms: Array = []
	for i: int in rings.size():
		var mid := Vector3.ZERO
		for p: Vector3 in rings[i]:
			mid += p / m
		var row: Array[Vector3] = []
		for j: int in m:
			var along: Vector3 = rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
			var round_: Vector3 = rings[i][(j + 1) % m] - rings[i][(j - 1 + m) % m]
			var n: Vector3 = along.cross(round_).normalized()
			if n.dot(rings[i][j] - mid) < 0.0:
				n = -n
			row.append(n)
		norms.append(row)
	for i: int in rings.size() - 1:
		for j: int in m:
			var j1: int = (j + 1) % m
			_quad(kind, col, xf, rings[i][j], rings[i][j1], rings[i + 1][j1], rings[i + 1][j], norms[i][j], norms[i][j1], norms[i + 1][j1], norms[i + 1][j])
	for e: int in [0, rings.size() - 1]:
		var mid2 := Vector3.ZERO
		for p: Vector3 in rings[e]:
			mid2 += p / m
		var inner := Vector3.ZERO
		for p: Vector3 in rings[1 if e == 0 else e - 1]:
			inner += p / m
		var out: Vector3 = (mid2 - inner).normalized()
		for j: int in m:
			_tri(kind, col, xf, [mid2, rings[e][j], rings[e][(j + 1) % m]], [out, out, out])


# --- Outlines and paths -----------------------------------------------------------------------------

## A rounded box as an outline; squared: 2 = an oval, higher = squarer.
static func oval(w: float, h: float, squared: float = 2.0, n: int = 24, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in n:
		var a: float = TAU * i / n
		out.append(at + Vector2(signf(cos(a)) * pow(absf(cos(a)), 2.0 / squared) * w * 0.5, signf(sin(a)) * pow(absf(sin(a)), 2.0 / squared) * h * 0.5))
	return out


static func star(r_out: float, r_in: float, points: int, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points * 2:
		out.append(at + Vector2.from_angle(PI * 0.5 + PI * i / points) * (r_out if i % 2 == 0 else r_in))
	return out


## A pen line as an outline.
static func line(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var s: Vector2 = (b - a).normalized().orthogonal() * w * 0.5
	return PackedVector2Array([a - s, b - s, b + s, a + s])


## A sickle moon, open to the right.
static func moon(r: float, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 17:
		out.append(at + Vector2.from_angle(lerpf(PI * 0.3, PI * 1.7, i / 16.0)) * r)
	var tip: Vector2 = Vector2.from_angle(PI * 1.7) * r
	var c := Vector2(r * 0.42, 0)
	var a1: float = (tip - c).angle()
	var r2: float = (tip - c).length()
	for i: int in range(1, 12):
		out.append(at + c + Vector2.from_angle(lerpf(a1, -a1 - TAU, i / 12.0)) * r2)
	return out


## A soft path through these points.
static func path(pts: Array[Vector3], steps: int = 5) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in pts.size() - 1:
		for s: int in steps:
			out.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], float(s) / steps))
	out.append(pts[pts.size() - 1])
	return out


static func ring(r: float, n: int = 28) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in n:
		out.append(Vector3(sin(TAU * i / n) * r, 0, cos(TAU * i / n) * r))
	return out


static func put(p: Vector3, deg := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(deg * (PI / 180.0)) * Basis.from_scale(size), p)
