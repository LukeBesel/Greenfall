extends RefCounted
## [late] The Rain Tree's moving water (rain_tree.gd) as one mesh for rain_tree_fall.gdshader. UV2.x says what a
## piece is: 0 a falling curtain (UV: metres across, metres fallen; UV2.y: metres left to fall), 1 a jet (the
## vertex is on its line, NORMAL along it, UV.x the side, UV2.y half its width), 2 foam lying on the water,
## 3 the spray at a curtain's foot. COLOR: r how much water, g a number of its own, b how far along (jets).

const Geo := preload("rain_tree_geo.gd")
const Works := preload("rain_tree_works.gd")
const Leaf := preload("rain_tree_leaf.gd")
const G: float = 9.8

var low: bool = false
var rng := RandomNumberGenerator.new()
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()


func _init(seed_: int, low_: bool) -> void:
	rng.seed = seed_
	low = low_


func _grid(base: int, cols: int, rows: int) -> void:
	for i: int in cols:
		for j: int in rows:
			var a: int = base + i * (rows + 1) + j
			idx.append_array([a, a + 1, a + rows + 2, a, a + rows + 2, a + rows + 1])


func _put(p: Vector3, nn: Vector3, col: Color, a: Vector2, b: Vector2) -> void:
	v.append(p)
	n.append(nn)
	c.append(col)
	uv.append(a)
	uv2.append(b)


## Water leaving a lip (points in order) with speed `out` along each point's direction; `floor_at` gives the
## height it lands on for a place on the plan. `full`: how much water, one number a point.
func curtain(lip: PackedVector3Array, dirs: PackedVector3Array, out: float, floor_at: Callable, full: PackedFloat32Array, draw_in: float = 0.16, soon: float = 0.0) -> void:
	var rows: int = 7 if low else 10
	var cols: int = lip.size() - 1
	var own: float = rng.randf()
	var mid := Vector3.ZERO
	for p: Vector3 in lip:
		mid += p / lip.size()
	var base: int = v.size()
	var feet: Array[Vector3] = []
	var wet: Array[bool] = []
	var x: float = 0.0
	for i: int in cols + 1:
		if i > 0:
			x += lip[i].distance_to(lip[i - 1])
		var p: Vector3 = lip[i]
		var land: float = floor_at.call(p + dirs[i] * out * 1.2, p.y - 0.8)
		var d_all: float = p.y - land
		wet.append(land < Works.POOL + 0.05)
		for j: int in rows + 1:
			var d: float = d_all * pow(float(j) / rows, 1.5)
			var q: Vector3 = p + dirs[i] * (out * sqrt(2.0 * d / G)) + Vector3(mid.x - p.x, 0, mid.z - p.z) * draw_in * (1.0 - exp(-d * 0.16))
			q.y = p.y - d
			_put(q, dirs[i], Color(full[i], own, soon), Vector2(x, d), Vector2(0, d_all - d))
			if j == rows:
				feet.append(q)
	_grid(base, cols, rows)
	# Foam where it meets the pool, and spray over it.
	base = v.size()
	x = 0.0
	for i: int in cols + 1:
		if i > 0:
			x += minf(feet[i].distance_to(feet[i - 1]), 1.0)
		var f: float = full[i] if wet[i] else 0.0
		for k: int in 3:
			var q: Vector3 = feet[i] + dirs[i] * (k - 1) * 1.15
			_put(Vector3(q.x, Works.POOL + 0.025, q.z), Vector3.UP, Color(f, own, 0), Vector2(k - 1, x), Vector2(2, 0))
	_grid(base, cols, 2)
	base = v.size()
	x = 0.0
	for i: int in cols + 1:
		if i > 0:
			x += minf(feet[i].distance_to(feet[i - 1]), 1.0)
		for k: int in 2:
			_put(feet[i] + dirs[i] * 0.3 * k + Vector3(0, (1.5 if wet[i] else 0.6) * k - 0.03, 0), dirs[i], Color(full[i], own, 0), Vector2(x, k), Vector2(3, 0))
	_grid(base, cols, 1)


## An arc of water from a to b that rises `up` over a.
func jet(a: Vector3, b: Vector3, up: float, width: float, full: float = 1.0) -> void:
	var m: int = 8 if low else 16
	var t1: float = sqrt(2.0 * up / G)
	var t2: float = sqrt(2.0 * maxf(a.y + up - b.y, 0.01) / G)
	var own: float = rng.randf()
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	for layer: int in 2:
		var base: int = v.size()
		for i: int in m + 1:
			var t: float = (t1 + t2) * i / m
			var p: Vector3 = a + flat * (t / (t1 + t2)) + Vector3(0, G * t1 * t - 0.5 * G * t * t, 0)
			var d: Vector3 = flat / (t1 + t2) + Vector3(0, G * t1 - G * t, 0)
			var w: float = width * (1.0 + (0.9 if layer == 0 else 3.4) * i / m)
			for s: float in [-1.0, 1.0]:
				_put(p, d.normalized(), Color(full * (1.0 if layer == 0 else 0.4), fposmod(own + layer * 0.37, 1.0), float(i) / m), Vector2(s, t), Vector2(1, w))
		_grid(base, m, 1)
	_ring_foam(b, 0.75, full)


## A round patch of foam where something lands.
func _ring_foam(at: Vector3, r: float, full: float) -> void:
	if at.y > Works.POOL + 0.3:
		return
	var own: float = rng.randf()
	var base: int = v.size()
	for i: int in 9:
		var o: Vector3 = Geo.at(i * 45.0, r, 0)
		_put(Vector3(at.x, Works.POOL + 0.03, at.z), Vector3.UP, Color(full, own, 0), Vector2(0, i * 0.6), Vector2(2, 0))
		_put(Vector3(at.x, Works.POOL + 0.03, at.z) + o, Vector3.UP, Color(full, own, 0), Vector2(1, i * 0.6), Vector2(2, 0))
	_grid(base, 8, 1)


## The water that leaves a leaf. `below`: leaves under it that may catch it.
func leaf(l: Dictionary, below: Array[Dictionary]) -> void:
	var kind: int = l["kind"]
	var t: Transform3D = Works.leaf_xf(l)
	var inv: Array[Transform3D] = []
	for b: Dictionary in below:
		inv.append(Works.leaf_xf(b).affine_inverse())
	var land: Callable = func(p: Vector3, top: float) -> float:
		var y: float = Works.POOL
		var r: float = Vector2(p.x, p.z).length()
		if r < Works.ISLE + 0.5 or absf(p.x) < 1.35 and p.z > 0.0 and p.z < 12.2:  # the island, the causeway
			y = Works.TOP
		elif r > 11.2:  # up the bank
			y = lerpf(Works.POOL, Works.TOP, clampf((r - 11.2) / 0.8, 0.0, 1.0))
		for i: int in below.size():
			var h: float = Leaf.over(below[i]["kind"], inv[i] * p)
			if h > -100.0:
				var w: float = (below[i]["at"] as Vector3).y + h * float(below[i]["s"])
				if w < top - 0.5:
					y = maxf(y, w)
		return y
	var arcs: Array = [[-66.0, 66.0]] if kind == Leaf.DROOP else [[194.0, 262.0], [98.0, 166.0]]
	for arc: Array in arcs:
		var m: int = (12 if low else 22) if kind == Leaf.DROOP else (7 if low else 12)
		var lip := PackedVector3Array()
		var dirs := PackedVector3Array()
		var full := PackedFloat32Array()
		var strong: float = rng.randf_range(0.85, 1.0)
		for i: int in m + 1:
			var f: float = float(i) / m
			var a: float = deg_to_rad(lerpf(arc[0], arc[1], f))
			var p: Vector3 = Leaf.pt(kind, a, 1.0)
			var q: Vector3 = Leaf.pt(kind, a, 0.9)
			var o: Vector3 = t.basis * Vector3(p.x - q.x, 0, p.z - q.z).normalized()
			o = o.normalized()
			lip.append(t * p + o * 0.12)
			dirs.append(o)
			full.append(strong * smoothstep(0.0, 0.3, minf(f, 1.0 - f)))
		curtain(lip, dirs, 0.12 if kind == Leaf.DROOP else 0.3, land, full)


## Thin veils from the spiral's outer edge down to the turn below, parted where the low branches come through.
func veils() -> void:
	var lip := PackedVector3Array()
	var dirs := PackedVector3Array()
	var full := PackedFloat32Array()
	var steps: int = 70 if low else 120
	for i: int in steps + 1:
		var y: float = lerpf(Works.SPIRAL.y, Works.SPIRAL.x + Works.PITCH * 0.98, float(i) / steps)
		var a: float = Works.spiral_deg(y)
		lip.append(Geo.at(a, Works.spiral_in(y) + Works.TROUGH + 0.03, y + 0.08))
		dirs.append(Geo.at(a, 1.0, 0.0))
		full.append(0.88 * smoothstep(0.35, 0.95, absf(sin(deg_to_rad(a) * 3.0))))
	var land: Callable = func(p: Vector3, top: float) -> float:
		var y: float = top + 0.8 - Works.PITCH - 0.1
		return maxf(y, Works.SPIRAL.x)
	curtain(lip, dirs, 0.12, land, full, 0.0, 1.0)


func spout() -> void:
	var e: Array[Vector3] = Works.spout()
	var lip := PackedVector3Array()
	var dirs := PackedVector3Array()
	var full := PackedFloat32Array()
	for i: int in 7:
		lip.append(e[0].lerp(e[1], i / 6.0))
		dirs.append(e[2])
		full.append([0.1, 0.8, 1.0, 1.0, 1.0, 0.8, 0.1][i])
	curtain(lip, dirs, 1.0, func(_p: Vector3, _t: float) -> float: return Works.POOL, full, 0.3, 0.8)


func rim_jets() -> void:
	for d: float in Works.jet_degs():
		jet(Geo.at(d, 11.0, 1.0), Geo.at(d, 7.9, Works.POOL), 2.3, 0.1)


## A stand of upright jets.
func plume(at: Vector3, high: float) -> void:
	for i: int in (3 if low else 6):
		var o: Vector3 = Geo.at(i * 67.0, 0.12 + 0.1 * (i % 3), 0.0)
		jet(at + o * 0.5, at + o * 4.0, high * (1.0 - 0.13 * (i % 4)), 0.11, 0.9)


func instance(name_: String, mat: Material) -> MeshInstance3D:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = am
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	return mi
