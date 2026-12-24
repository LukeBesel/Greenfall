extends "res://planet/late/ochre/night_sun_geo.gd"
## [late] Geometry for the Rain Tree (rain_tree.gd): the merging builder of the Night Sun plus pipes that change
## their width along a path, and bundles of pipes twisted round one. Angles run from +Z towards +X.

const TEAL := "paint:#1d3f42"
const STEEL := "paint:#6a6459"
const BRONZE := "paint:#7d4a26"
const BRASS := "paint:#c98f33"


## A smooth line through the points, `per` pieces between each two.
static func spline(p: PackedVector3Array, per: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = p.size()
	for i: int in n - 1:
		var a: Vector3 = p[i - 1] if i > 0 else p[0] * 2.0 - p[1]
		var d: Vector3 = p[i + 2] if i + 2 < n else p[n - 1] * 2.0 - p[n - 2]
		for k: int in per:
			out.append(p[i].cubic_interpolate(p[i + 1], a, d, float(k) / per))
	out.append(p[n - 1])
	return out


## The same line drawn in the plane (out from the axis, up), turned to an angle.
static func radial(deg: float, p: PackedVector2Array, per: int) -> PackedVector3Array:
	var q := PackedVector3Array()
	for v: Vector2 in p:
		q.append(at(deg, v.x, v.y))
	return spline(q, per)


## A pipe along the points, r0 wide at its start and r1 at its end, closed at the end when `cap`.
func pipe(key: String, p: PackedVector3Array, r0: float, r1: float, sides: int = 8, cap: bool = false) -> void:
	var n: int = p.size()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var w: int = sides + 1
	var cs := PackedVector2Array()
	for k: int in w:
		cs.append(Vector2.from_angle(TAU * k / sides))
	var t: Vector3 = (p[1] - p[0]).normalized()
	var nx: Vector3 = (Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).cross(t).normalized()
	for i: int in n:
		t = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized()
		nx = (nx - t * nx.dot(t)).normalized()
		var ny: Vector3 = t.cross(nx)
		var r: float = lerpf(r0, r1, float(i) / (n - 1))
		for k: int in w:
			var o: Vector3 = nx * cs[k].x + ny * cs[k].y
			v.append(p[i] + o * r)
			nn.append(o)
			cc.append(Color(0.0, 1.0, 0.5))
			uv.append(Vector2(k, i))
		if i > 0:
			var b: int = i * w
			for k: int in sides:
				idx.append_array([b + k - w, b + k, b + k + 1, b + k - w, b + k + 1, b + k + 1 - w])
	if cap:
		var c: int = v.size()
		for k: int in sides:
			v.append(v[(n - 1) * w + k])
			nn.append(t)
			cc.append(Color(0.6, 0.9, 0.5))
			uv.append(Vector2.ZERO)
		for k: int in range(1, sides - 1):
			idx.append_array([c, c + k + 1, c + k])
	add(key, [v, nn, cc, uv, idx])


## Pipes twisted round a path: `keys` gives one each. Bundle radius b0 to b1, pipe radius r0 to r1, `twist` turns.
func bundle(keys: Array, p: PackedVector3Array, b0: float, b1: float, r0: float, r1: float, twist: float, sides: int = 7, cap: bool = false) -> void:
	var n: int = p.size()
	var m: int = keys.size()
	var lines: Array[PackedVector3Array] = []
	for k: int in m:
		lines.append(PackedVector3Array())
	var t: Vector3 = (p[1] - p[0]).normalized()
	var nx: Vector3 = (Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).cross(t).normalized()
	for i: int in n:
		t = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized()
		nx = (nx - t * nx.dot(t)).normalized()
		var ny: Vector3 = t.cross(nx)
		var f: float = float(i) / (n - 1)
		var b: float = lerpf(b0, b1, f)
		for k: int in m:
			var a: float = TAU * (float(k) / m + twist * f)
			lines[k].append(p[i] + (nx * cos(a) + ny * sin(a)) * b)
	for k: int in m:
		pipe(keys[k], lines[k], r0, r1, sides, cap)


## A band round a path at point i.
func band(key: String, p: PackedVector3Array, i: int, r: float, h: float, sides: int = 10) -> void:
	var d: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
	var c: float = minf(0.05, h * 0.25)
	ring(key, PackedVector3Array([Vector3(r * 0.6, -h * 0.5, 0), Vector3(r - c, -h * 0.5, 0), Vector3(r, -h * 0.5 + c, 1), Vector3(r, h * 0.5 - c, 1), Vector3(r - c, h * 0.5, 0), Vector3(r * 0.6, h * 0.5, 0)]),
		0.0, 360.0, sides, KitMesh.look_y(p[i], d))
