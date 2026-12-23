extends RefCounted
## [late works] The Reef Hall's mesh maker: smooth grids, chamfered timbers, round tubes and turned shapes, all
## gathered into one surface. Every face's normal follows its winding, so the shaders can draw both sides.
##   COLOR rgb colour (as seen, sRGB), a: occlusion
##   UV    metres (x along the grain), UV2.x what it is made of (reef_hall_solid.gdshader), UV2.y 1 indoors

const PAINT := 0.0
const WOOD := 1.0
const DECK := 2.0
const SHELL := 3.0    ## shell concrete
const STRAKE := 4.0   ## roof planking

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var col := Color(1, 1, 1, 1)
var kind := Vector2.ZERO
var t := Transform3D.IDENTITY     ## where the next parts go


func use(colour: Color, made_of: float, indoors: float = 0.0) -> void:
	col = colour
	kind = Vector2(made_of, indoors)


## Rows of points, all of the same length: a smooth skin. `away`: a point the skin faces away from.
func grid(rows: Array, closed: bool = false, away: Vector3 = Vector3.INF, uvs: Array = [], cols: Array = []) -> void:
	var rn: int = rows.size()
	var m: int = (rows[0] as PackedVector3Array).size()
	var base: int = v.size()
	var wide: int = m + (1 if closed else 0)
	var flip := false
	if away != Vector3.INF:
		var r: int = clampi(rn / 2, 0, rn - 2)
		var k: int = clampi(m / 2, 0, m - 2)
		var p: Vector3 = rows[r][k]
		var x: Vector3 = ((rows[r + 1][k] as Vector3) - p).cross((rows[r][k + 1] as Vector3) - p)
		if x.length_squared() < 1e-9:
			x = ((rows[r + 1][k + 1] as Vector3) - p).cross((rows[r][k + 1] as Vector3) - p)
		flip = x.dot(p - away) < 0.0
	var down: float = 0.0
	var plain := PackedColorArray()
	plain.resize(wide)
	plain.fill(col)
	var made := PackedVector2Array()
	made.resize(wide)
	made.fill(kind)
	for r: int in rn:
		var row: PackedVector3Array = rows[r]
		var up: PackedVector3Array = rows[maxi(r - 1, 0)]
		var dn: PackedVector3Array = rows[mini(r + 1, rn - 1)]
		if r > 0:
			@warning_ignore("integer_division")
			down += row[m / 2].distance_to(up[m / 2])
		var along: float = 0.0
		var nr := PackedVector3Array()
		nr.resize(wide)
		var ur := PackedVector2Array()
		ur.resize(wide)
		for k: int in wide:
			var i: int = k % m
			var a: int = (i - 1 + m) % m if closed else maxi(i - 1, 0)
			var b: int = (i + 1) % m if closed else mini(i + 1, m - 1)
			var x: Vector3 = (dn[i] - up[i]).cross(row[b] - row[a])
			if x.length_squared() < 1e-10:
				x = (dn[b] - up[b] + dn[a] - up[a]).cross(dn[b] - dn[a] + up[b] - up[a])
			nr[k] = -x if flip else x
			if k > 0:
				along += row[i].distance_to(row[k - 1])
			ur[k] = Vector2(along, down)
		v.append_array(t * row)
		if closed:
			v.append(t * row[0])
		for k: int in wide:
			nr[k] = (t.basis * nr[k]).normalized()
		n.append_array(nr)
		uv.append_array(uvs[r] if not uvs.is_empty() else ur)
		c.append_array(cols[r] if not cols.is_empty() else plain)
		uv2.append_array(made)
	var at: int = idx.size()
	idx.resize(at + (rn - 1) * (wide - 1) * 6)
	for r: int in rn - 1:
		var q: int = base + r * wide
		for k: int in wide - 1:
			var p: int = q + k
			idx[at] = p
			idx[at + 3] = p + 1
			if flip:
				idx[at + 1] = p + wide
				idx[at + 2] = p + 1
				idx[at + 4] = p + wide
				idx[at + 5] = p + wide + 1
			else:
				idx[at + 1] = p + 1
				idx[at + 2] = p + wide
				idx[at + 4] = p + wide + 1
				idx[at + 5] = p + wide
			at += 6


## A flat face from its outline (any shape without holes), facing `out`.
func face(ring: PackedVector3Array, out: Vector3) -> void:
	var ax: Vector3 = Vector3.RIGHT if absf(out.x) < 0.8 else Vector3.BACK
	var ay: Vector3 = out.cross(ax).normalized()
	ax = ay.cross(out).normalized()
	var flat := PackedVector2Array()
	for p: Vector3 in ring:
		flat.append(Vector2(p.dot(ax), p.dot(ay)))
	var tr: PackedInt32Array = Geometry2D.triangulate_polygon(flat)
	var base: int = v.size()
	v.append_array(t * ring)
	for i: int in ring.size():
		n.append((t.basis * out).normalized())
		c.append(col)
		uv.append(Vector2(ring[i].x if absf(out.x) < 0.8 else ring[i].z, ring[i].y if absf(out.y) < 0.8 else ring[i].z))
		uv2.append(kind)
	for i: int in range(0, tr.size(), 3):
		var a: Vector3 = ring[tr[i]]
		var ok: bool = (ring[tr[i + 2]] - a).cross(ring[tr[i + 1]] - a).dot(out) > 0.0
		idx.append(base + tr[i])
		idx.append(base + tr[i + (1 if ok else 2)])
		idx.append(base + tr[i + (2 if ok else 1)])


## A timber or kerb with cut edges along a path. `side`: the direction of its width (one, or one per point).
func beam(path: PackedVector3Array, side: Variant, w: float, h: float, cut: float = 0.03, caps: bool = true, thin_end: float = 1.0) -> void:
	var m: int = path.size()
	var rings: Array = []
	for e: int in 8:
		var r := PackedVector3Array()
		r.resize(m)
		rings.append(r)
	var x: float = w * 0.5
	var y: float = h * 0.5
	var sec: Array[Vector2] = [Vector2(x - cut, -y), Vector2(x, cut - y), Vector2(x, y - cut), Vector2(x - cut, y), Vector2(cut - x, y), Vector2(-x, y - cut), Vector2(-x, cut - y), Vector2(cut - x, -y)]
	for i: int in m:
		var along: Vector3 = (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
		var s: Vector3 = side if side is Vector3 else (side as PackedVector3Array)[i]
		var up: Vector3 = along.cross(s).normalized()
		s = up.cross(along).normalized()
		var f: float = lerpf(1.0, thin_end, float(i) / (m - 1))
		for e: int in 8:
			rings[e][i] = path[i] + (s * sec[e].x + up * sec[e].y) * f
	@warning_ignore("integer_division")
	var mid: Vector3 = (path[m / 2] + path[maxi(m / 2 - 1, 0)]) * 0.5 if m > 2 else path[0]
	for e: int in 8:
		grid([rings[e], rings[(e + 1) % 8]], false, mid)
	if caps:
		for q: int in [0, m - 1]:
			var ring := PackedVector3Array()
			for e: int in 8:
				ring.append(rings[e][q])
			face(ring, (path[0] - path[1]).normalized() if q == 0 else (path[m - 1] - path[m - 2]).normalized())


func box(at: Vector3, size: Vector3, turn: float = 0.0, cut: float = 0.03) -> void:
	var keep: Transform3D = t
	t = t * Transform3D(Basis(Vector3.UP, turn), at)
	if size.y > maxf(size.x, size.z) * 1.5:
		beam(PackedVector3Array([Vector3(0, -size.y * 0.5, 0), Vector3(0, size.y * 0.5, 0)]), Vector3.RIGHT, size.x, size.z, cut)
	elif size.x >= size.z:
		beam(PackedVector3Array([Vector3(-size.x * 0.5, 0, 0), Vector3(size.x * 0.5, 0, 0)]), Vector3.BACK, size.z, size.y, cut)
	else:
		beam(PackedVector3Array([Vector3(0, 0, -size.z * 0.5), Vector3(0, 0, size.z * 0.5)]), Vector3.RIGHT, size.x, size.y, cut)
	t = keep


## A round bar, pipe or branch with a radius for each point.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int = 6, cols: Array = []) -> void:
	var m: int = path.size()
	var rows: Array = []
	var last := Vector3.RIGHT
	for i: int in m:
		var d: Vector3 = (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
		var s: Vector3 = last - d * last.dot(d)
		if s.length_squared() < 0.01:
			s = d.cross(Vector3.FORWARD if absf(d.z) < 0.8 else Vector3.UP)
		s = s.normalized()
		last = s
		var u: Vector3 = d.cross(s)
		var row := PackedVector3Array()
		row.resize(sides)
		for k: int in sides:
			var a: float = TAU * k / sides
			row[k] = path[i] + (s * cos(a) + u * sin(a)) * radii[mini(i, radii.size() - 1)]
		rows.append(row)
	grid(rows, true, path[0].lerp(path[m - 1], 0.5) if m == 2 else path[m / 2], [], cols)


## A shape turned round the upright: profile of (radius, y) from the bottom up; sharp bends stay sharp.
func turned(profile: PackedVector2Array, sides: int, at: Vector3 = Vector3.ZERO) -> void:
	var run: Array[Vector2] = [profile[0]]
	for i: int in range(1, profile.size()):
		run.append(profile[i])
		var sharp: bool = i == profile.size() - 1
		if not sharp:
			sharp = (profile[i] - profile[i - 1]).normalized().dot((profile[i + 1] - profile[i]).normalized()) < 0.6
		if sharp:
			var rows: Array = []
			for q: Vector2 in run:
				var row := PackedVector3Array()
				row.resize(sides)
				for k: int in sides:
					var a: float = TAU * k / sides
					row[k] = at + Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
				rows.append(row)
			_turned_grid(rows)
			run = [profile[i]]


func _turned_grid(rows: Array) -> void:
	# Bottom up with the ring running this way round, the outside is always the same side.
	grid(rows, true)


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if idx.is_empty():
		return m
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
