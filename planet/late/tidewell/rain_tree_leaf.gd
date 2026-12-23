extends RefCounted
## [late] The Rain Tree's leaves (rain_tree.gd): broad dishes of thick sea glass in a bronze rim, 8.2 m long, on a
## boss under their middle. +Z is the way out from the trunk. Two kinds: DROOP pours over its tip, RISE stands up
## and out and pours back over its heel, to both sides of the branch that carries it.

const Geo := preload("rain_tree_geo.gd")
const DROOP: int = 0
const RISE: int = 1
const HALF_L: float = 4.1
const HALF_W: float = 3.5


## A point of the dish: a round it (0 the tip), rho 0 the middle to 1 the rim.
static func pt(kind: int, a: float, rho: float) -> Vector3:
	var ca: float = cos(a)
	var sa: float = sin(a)
	var tip: float = maxf(ca, 0.0)
	var heel: float = maxf(-ca, 0.0)
	var x: float = HALF_W * sa * (1.0 - 0.14 * ca) * rho
	var z: float = (HALF_L * ca + 0.5 * pow(tip, 9.0) + 0.5 * pow(heel, 14.0)) * rho
	var y: float = 0.3 + 0.95 * pow(rho, 2.3) + 0.09 * cos(a * 10.0) * pow(rho, 4.0)
	if kind == DROOP:
		y -= 0.05 * z * z * (1.0 if z > 0.0 else 0.15)
		return Vector3(x, y * 0.98 - z * 0.17, z * 0.98 + y * 0.17)
	y += 0.03 * z * z * (1.0 if z > 0.0 else 0.2)
	return Vector3(x, y * 0.93 + z * 0.36, z * 0.93 - y * 0.36)


## Is a point (in the leaf's own space, on the plan) over the dish? The height of the glass there, or -INF.
static func over(kind: int, p: Vector3) -> float:
	if absf(p.x) > HALF_W * 1.1 or absf(p.z) > HALF_L * 1.15:
		return -INF
	var a: float = atan2(p.x / HALF_W, p.z / HALF_L)
	var edge: Vector3 = pt(kind, a, 1.0)
	var rho: float = Vector2(p.x, p.z).length() / maxf(Vector2(edge.x, edge.z).length(), 0.1)
	return pt(kind, a, rho).y if rho < 0.97 else -INF


static func mesh(kind: int, low: bool, glass: Material) -> ArrayMesh:
	var na: int = 18 if low else 32
	var nr: int = 4 if low else 6
	var g := Geo.Grid.new()
	var uv2 := PackedVector2Array()
	for side: int in 2:
		var base: int = g.v.size()
		for i: int in na + 1:
			var a: float = TAU * i / na
			for j: int in nr + 1:
				var rho: float = maxf(pow(float(j) / nr, 0.8), 0.01)
				var p: Vector3 = pt(kind, a, rho)
				var du: Vector3 = pt(kind, a + 0.03, rho) - p
				var dr: Vector3 = p - pt(kind, a, rho - 0.008)
				var n: Vector3 = dr.cross(du).normalized()
				if n.y < 0.0:
					n = -n
				g.v.append(p if side == 0 else p - n * 0.14)
				g.n.append(n if side == 0 else -n)
				g.uv.append(Vector2(sin(a) * rho, cos(a) * rho))
				uv2.append(Vector2(rho, 1.0 - side))
				if i > 0 and j > 0:
					var q: int = base + i * (nr + 1) + j
					g.face(q - nr - 2, q - nr - 1, q, q - 1)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.v
	arr[Mesh.ARRAY_NORMAL] = g.n
	arr[Mesh.ARRAY_TEX_UV] = g.uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = g.i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, glass)

	var b := Geo.new(5, {}, "repaired")
	var rim := PackedVector3Array()
	for i: int in na + 1:
		rim.append(pt(kind, TAU * i / na, 1.0) + Vector3(0, -0.07, 0))
	b.pipe(Geo.BRONZE, rim, 0.13, 0.13, 4)
	for d: float in [0.0, 34.0, -34.0, 72.0, -72.0, 112.0, -112.0, 152.0, -152.0]:
		var line := PackedVector3Array()
		for j: int in 5:
			line.append(pt(kind, deg_to_rad(d), 0.06 + 0.94 * j / 4.0) + Vector3(0, -0.2, 0))
		b.pipe(Geo.BRONZE, line, 0.24 if d == 0.0 else 0.17, 0.07, 4)
	b.ring(Geo.BRONZE, PackedVector3Array([Vector3(0.36, -0.5, 0), Vector3(0.46, -0.4, 1), Vector3(0.5, -0.1, 0), Vector3(0.85, 0.12, 1), Vector3(0.7, 0.3, 0)]), 0.0, 360.0, 8 if low else 12)
	b.commit(am)
	am.surface_set_material(1, KitMat.paint_vc("repaired"))
	return am
