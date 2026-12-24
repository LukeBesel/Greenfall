extends RefCounted
## [late works] What grows in the Warm House's steam (moss, a shrub that flowers in winter), its lanterns and icicles.
## Each is one small mesh drawn many times. Leaves use the Palm House's leaf shader: colours in the corners, sway in UV.x.

const Geo := preload("res://planet/late/rime/bath_house_geo.gd")
const GOLDEN := 2.399963


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


static func _turn(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## A cushion of moss, a metre across.
static func moss(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var rng := _rng(4)
	var rows: Array = []
	var m: int = 9 if low else 14
	for i: int in 5:
		var f: float = PI * 0.5 * i / 4.0
		var row := PackedVector3Array()
		for j: int in m + 1:
			var a: float = TAU * (j % m) / m
			var r: float = 0.5 * cos(f) * (1.0 + 0.16 * sin(a * 3.0 + 1.0) + 0.1 * sin(a * 5.0))
			row.append(Vector3(cos(a) * r, 0.17 * sin(f) * (1.0 + 0.2 * sin(a * 2.0 + f * 3.0)) - 0.02, sin(a) * r))
		rows.append(row)
	g.grid(rows, Vector3.UP, PackedColorArray([Color(0.17, 0.22, 0.1), Color(0.24, 0.31, 0.13), Color(0.31, 0.38, 0.16), Color(0.35, 0.42, 0.18)]), true)
	for i: int in (12 if low else 34):
		var a: float = i * GOLDEN
		var r: float = 0.5 * sqrt((i + 0.5) / 34.0)
		var y: float = 0.17 * sqrt(maxf(0.0, 1.0 - 4.0 * r * r)) - 0.01
		var o: Vector3 = (_turn(a) * r * 1.6 + Vector3(0, 0.8, 0)).normalized()
		g.leaf(_turn(a) * r + Vector3(0, y, 0), o, _turn(a + 1.57), rng.randf_range(0.05, 0.1), 0.035, Color(0.42, 0.49, 0.22).lerp(Color(0.27, 0.35, 0.15), rng.randf()), o, 0.05)
	return g


## A round shrub, about 1.1 m: dark shining leaves, and flowers in the cold. The flowers are white: each plant's own
## colour tints them (and its leaves a little).
static func shrub(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var rng := _rng(8)
	var n: int = 60 if low else 120
	for i: int in n:
		var f: float = (i + 0.5) / n
		var y: float = 1.0 - f * 1.5
		var o: Vector3 = _turn(i * GOLDEN) * sqrt(maxf(0.0, 1.0 - y * y)) + Vector3(0, y, 0)
		var lump: float = 1.0 + 0.16 * sin(o.x * 5.0 + 1.0) + 0.14 * sin(o.z * 6.0 + o.y * 3.0)
		var at: Vector3 = o * Vector3(0.5, 0.46, 0.5) * lump * rng.randf_range(0.8, 1.0) + Vector3(0, 0.6, 0)
		var d: Vector3 = (o + _turn(i * GOLDEN + 1.0) * 0.8 + Vector3(0, 0.15, 0)).normalized()
		g.leaf(at, d, d.cross(o).normalized(), rng.randf_range(0.15, 0.22), 0.1, Color(0.12, 0.25, 0.14).lerp(Color(0.26, 0.42, 0.2), clampf(y * 0.6 + rng.randf_range(0.0, 0.5), 0.0, 1.0)), o, 0.25, 0.2, 0.5)
	for i: int in 4:
		var a: float = i * 1.57 + 0.4
		g.leaf(_turn(a) * 0.05, (_turn(a) * 0.4 + Vector3.UP).normalized(), _turn(a + 1.57), 0.55, 0.05, Color(0.3, 0.22, 0.17), _turn(a), 0.0)
	return g


static func blossom(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var rng := _rng(9)
	for i: int in (14 if low else 30):
		var y: float = 1.0 - (i + 0.5) / 30.0 * 1.25
		var o: Vector3 = _turn(i * GOLDEN * 1.7) * sqrt(maxf(0.0, 1.0 - y * y)) + Vector3(0, y, 0)
		var lump: float = 1.0 + 0.16 * sin(o.x * 5.0 + 1.0) + 0.14 * sin(o.z * 6.0 + o.y * 3.0)
		var at: Vector3 = o * Vector3(0.56, 0.52, 0.56) * lump + Vector3(0, 0.6, 0)
		var x: Vector3 = o.cross(Vector3.UP if absf(o.y) < 0.9 else Vector3.RIGHT).normalized()
		var z: Vector3 = o.cross(x)
		var size: float = rng.randf_range(0.05, 0.078)
		for q: int in 5:
			var d: Vector3 = (x * cos(TAU * q / 5.0 + i) + z * sin(TAU * q / 5.0 + i) + o * 0.45).normalized()
			g.leaf(at, d, d.cross(o).normalized(), size, size * 1.15, Color(0.97, 0.95, 0.95), o, 0.25, 0.1, 0.6)
		g.leaf(at + o * 0.012, o, x, 0.05, 0.05, Color(0.95, 0.75, 0.3), o, 0.25)
	return g


## A miner's lantern, hanging from its ring at y = 0.
static func lantern_iron(low: bool) -> RefCounted:
	var g: RefCounted = Geo.timber()
	var sides: int = 6 if low else 10
	g.paint = Color(Geo.IRON, 1.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.02, -0.1, 0), Vector3(0.09, -0.12, 0), Vector3(0.23, -0.24, 0), Vector3(0.23, -0.29, 0), Vector3(0.0, -0.29, 0)]), sides))
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.66, 0), Vector3(0.2, -0.66, 0), Vector3(0.22, -0.72, 0), Vector3(0.18, -0.8, 0), Vector3(0.0, -0.8, 0)]), sides))
	for i: int in 4:
		var d: Vector3 = _turn(TAU * i / 4.0 + 0.4) * 0.185
		g.beam(d + Vector3(0, -0.28, 0), d + Vector3(0, -0.68, 0), 0.022, 0.022)
	g.beam(Vector3(0, 0.0, 0), Vector3(0, -0.12, 0), 0.03, 0.03)
	return g


static func lantern_glass(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.13, -0.29, 0), Vector3(0.165, -0.36, 0), Vector3(0.165, -0.6, 0), Vector3(0.13, -0.66, 0)]), 6 if low else 10))
	return g


## A post with an arm along +X; its lantern hangs at (0.55, 2.3).
static func post() -> RefCounted:
	var g: RefCounted = Geo.timber()
	g.beam(Vector3(0, -0.1, 0), Vector3(0, 2.75, 0), 0.2, 0.2, Vector3.BACK, true)
	g.beam(Vector3(-0.2, 2.5, 0), Vector3(0.75, 2.5, 0), 0.14, 0.16, Vector3.UP, true)
	g.beam(Vector3(0.05, 2.0, 0), Vector3(0.5, 2.45, 0), 0.1, 0.12)
	g.beam(Vector3(0.55, 2.45, 0), Vector3(0.55, 2.28, 0), 0.03, 0.03)
	g.box6(Vector3(0.36, 0.26, 0.36), KitMesh.xf(Vector3(0, 0.1, 0)))
	return g


static func icicle() -> RefCounted:
	var g: RefCounted = Geo.new()
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0.05, 0), Vector3(0.034, -0.3, 0), Vector3(0.0, -1.0, 0)]), 5))
	return g


static func steam() -> ArrayMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	return m


## The sheet of water from the high terrace's lip to the pool under it.
static func fall(x: float, half: float, z: float, top: float, foot: float, low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var line: Array[Vector3] = [Vector3(0, top, z - 0.6), Vector3(0, top + 0.02, z - 0.25), Vector3(0, top - 0.01, z + 0.05)]
	var n: int = 5 if low else 9
	for i: int in range(1, n + 1):
		var f: float = float(i) / n
		line.append(Vector3(0, lerpf(top, foot, f * f * 0.85 + f * 0.15), z + 0.05 + 0.55 * sqrt(f) * 0.9))
	var down: float = 0.0
	for layer: int in (1 if low else 2):
		down = layer * 7.0
		for i: int in line.size() - 1:
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			var ua := PackedVector2Array()
			var ub := PackedVector2Array()
			var nn := PackedVector3Array()
			var l: float = line[i].distance_to(line[i + 1])
			for j: int in 9:
				var u: float = j / 8.0
				var bow: float = 0.1 * sin(u * 7.0 + layer * 2.0) + layer * 0.12
				var w0: float = half * (1.0 - 0.1 * float(i) / line.size()) * (1.0 - layer * 0.25)
				a.append(line[i] + Vector3(x + lerpf(-w0, w0, u), 0, bow * clampf((i - 1) / 3.0, 0.0, 1.0)))
				b.append(line[i + 1] + Vector3(x + lerpf(-w0, w0, u), 0, bow * clampf(i / 3.0, 0.0, 1.0)))
				ua.append(Vector2(u, down))
				ub.append(Vector2(u, down + l))
				nn.append(Vector3(0, 0.3, 1).normalized())
			g.strip(a, b, nn, nn, ua, ub, Color.WHITE, Color.WHITE)
			down += l
	return g
