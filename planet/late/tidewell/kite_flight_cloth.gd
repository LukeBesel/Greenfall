extends RefCounted
## [late] Cloth for The Kite Flight (kite_flight.gd): panels, ribbons and flags in one mesh for
## kite_flight_cloth.gdshader (what its channels mean is written there).

const CREAM := Color(0.93, 0.88, 0.76)
const CORAL := Color(0.86, 0.27, 0.16)
const TEAL := Color(0.05, 0.6, 0.6)
const NAVY := Color(0.13, 0.27, 0.46)
const SUN := Color(0.95, 0.66, 0.14)
const FOAM := Color(0.7, 0.89, 0.88)

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()


## A panel between four corners (a to b along u, a to d along v), `nu` by `nv` pieces. belly: metres it fills out
## along `out`; loose: how freely it moves at u = 0 and at u = 1; tied: metres from the mast at u = 0.
func panel(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nu: int, nv: int, col: Color, loose := Vector2.ZERO, belly := Vector3.ZERO, tied: float = 0.0, phase: float = 0.0) -> void:
	var base: int = v.size()
	var lin: Color = col.srgb_to_linear()
	var long: float = a.distance_to(b)
	var flat: Vector3 = (b - a).cross(d - a)
	if flat.length_squared() < 1e-8:
		flat = (cc - a).cross(d - a)
	flat = flat.normalized()
	for i: int in nu + 1:
		var u: float = float(i) / nu
		for k: int in nv + 1:
			var w: float = float(k) / nv
			var p: Vector3 = a.lerp(b, u).lerp(d.lerp(cc, u), w)
			var full: float = 4.0 * u * (1.0 - u) * 0.5 + 4.0 * w * (1.0 - w) * 0.5
			v.append(p + belly * full)
			n.append(flat)
			lin.a = lerpf(loose.x, loose.y, u)
			c.append(lin)
			uv.append(Vector2(u, w))
			uv2.append(Vector2(tied + u * long, phase))
	for i: int in nu:
		for k: int in nv:
			var q: int = base + i * (nv + 1) + k
			idx.append_array([q, q + nv + 1, q + 1, q + 1, q + nv + 1, q + nv + 2])


## Any surface: f(u, w) -> Vector3, one colour.
func sheet(f: Callable, nu: int, nv: int, col: Color, loose: float = 0.0, phase: float = 0.0) -> void:
	var base: int = v.size()
	var lin: Color = col.srgb_to_linear()
	for i: int in nu + 1:
		for k: int in nv + 1:
			var u: float = float(i) / nu
			var w: float = float(k) / nv
			var p: Vector3 = f.call(u, w)
			var du: Vector3 = (f.call(minf(u + 0.05, 1.0), w) as Vector3) - (f.call(maxf(u - 0.05, 0.0), w) as Vector3)
			var dw: Vector3 = (f.call(u, minf(w + 0.05, 1.0)) as Vector3) - (f.call(u, maxf(w - 0.05, 0.0)) as Vector3)
			v.append(p)
			n.append(du.cross(dw).normalized())
			lin.a = loose * w
			c.append(lin)
			uv.append(Vector2(u, w))
			uv2.append(Vector2(w, phase))
	for i: int in nu:
		for k: int in nv:
			var q: int = base + i * (nv + 1) + k
			idx.append_array([q, q + nv + 1, q + 1, q + 1, q + nv + 1, q + nv + 2])


## A long streamer tied at `at`, blowing along `wind`, in bands of two colours, narrowing to its end.
func streamer(at: Vector3, wind: Vector3, wide: float, a: Color, b: Color, phase: float, loose: float = 1.0) -> void:
	var bands: int = 5
	var l: float = wind.length()
	for i: int in bands:
		var u0: float = float(i) / bands
		var u1: float = float(i + 1) / bands
		var h0 := Vector3(0, wide * (1.0 - 0.55 * u0) * 0.5, 0)
		var h1 := Vector3(0, wide * (1.0 - 0.55 * u1) * 0.5, 0)
		var p0: Vector3 = at + wind * u0
		var p1: Vector3 = at + wind * u1
		panel(p0 + h0, p1 + h1, p1 - h1, p0 - h0, 4, 1, a if i % 2 == 0 else b, Vector2(u0, u1) * loose, Vector3.ZERO, u0 * l, phase)


## A row of signal flags on a line from a to b. Each has one of six simple designs, all made up.
func flags(a: Vector3, b: Vector3, count: int, size: Vector2, sag: float, first: int) -> void:
	var along: Vector3 = (b - a).normalized()
	for i: int in count:
		var t0: float = (i + 0.5) / count - size.x * 0.5 / a.distance_to(b)
		var t1: float = t0 + size.x / a.distance_to(b)
		var p0: Vector3 = a.lerp(b, t0) - Vector3(0, sag * 4.0 * t0 * (1.0 - t0), 0)
		var p1: Vector3 = a.lerp(b, t1) - Vector3(0, sag * 4.0 * t1 * (1.0 - t1), 0)
		# On a steep line the flag flies out to the side, on a flat one it hangs.
		var down := Vector3(0, -size.y, 0)
		if absf(along.y) > 0.75:
			down = Vector3(0.94, -0.12, -0.34) * size.y
		_flag(p0, p1, down, first + i)


func _flag(p0: Vector3, p1: Vector3, down: Vector3, kind: int) -> void:
	var two: Array = [[CORAL, CREAM], [TEAL, SUN], [NAVY, CREAM], [SUN, NAVY], [CREAM, CORAL], [CORAL, SUN]][kind % 6]
	var x: Vector3 = p1 - p0
	var parts: Array = []
	match kind % 6:
		0: parts = [[0.0, 0.0, 1.0, 0.34, 0], [0.0, 0.34, 1.0, 0.66, 1], [0.0, 0.66, 1.0, 1.0, 0]]
		1: parts = [[0.0, 0.0, 0.5, 1.0, 0], [0.5, 0.0, 1.0, 1.0, 1]]
		2: parts = [[0.0, 0.0, 1.0, 0.28, 0], [0.0, 0.28, 0.3, 0.72, 0], [0.3, 0.28, 0.7, 0.72, 1], [0.7, 0.28, 1.0, 0.72, 0], [0.0, 0.72, 1.0, 1.0, 0]]
		3: parts = [[0.0, 0.0, 1.0, 0.5, 0], [0.0, 0.5, 1.0, 1.0, 1]]
		4: parts = [[0.0, 0.0, 0.34, 1.0, 0], [0.34, 0.0, 0.66, 1.0, 1], [0.66, 0.0, 1.0, 1.0, 0]]
		5: parts = [[0.0, 0.0, 0.5, 0.5, 0], [0.5, 0.0, 1.0, 0.5, 1], [0.0, 0.5, 0.5, 1.0, 1], [0.5, 0.5, 1.0, 1.0, 0]]
	for q: Array in parts:
		# u runs away from the line, so the far side moves most.
		var at := func(s: float, w: float) -> Vector3: return p0 + x * s + down * w
		panel(at.call(q[0], q[1]), at.call(q[0], q[3]), at.call(q[2], q[3]), at.call(q[2], q[1]), 1, 1, two[q[4]],
			Vector2(float(q[1]) * 0.35, float(q[3]) * 0.35), Vector3.ZERO, float(q[1]), kind * 1.3)


func commit() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
