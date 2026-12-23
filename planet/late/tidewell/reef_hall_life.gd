extends RefCounted
## [late works] What lives in the Reef Hall: reef rock, corals, sea plants, fish and jellyfish. Each kind is one small
## mesh, repeated with a MultiMesh and tinted per instance. COLOR.a 1; UV.x sway, UV.y what it is
## (reef_hall_reef.gdshader: 0 rock, 1 stony coral, 2 sea fan with holes, 3 soft plant).

const Geo := preload("res://planet/late/tidewell/reef_hall_geo.gd")
const Works := preload("res://planet/late/tidewell/reef_hall_works.gd")
const Frame := preload("res://planet/late/tidewell/reef_hall_frame.gd")

const FL := Frame.FL


static func _noise() -> FastNoiseLite:
	var f := FastNoiseLite.new()
	f.seed = 12
	f.frequency = 0.32
	f.fractal_octaves = 3
	return f


## Set sway and kind for all points added since `from`.
static func _mark(g: Geo, from: int, made_of: float, sway: Callable = Callable()) -> void:
	for i: int in range(from, g.v.size()):
		g.uv[i] = Vector2(sway.call(g.v[i]) if sway.is_valid() else 0.0, made_of)


# --- Rock -------------------------------------------------------------------------------------

## The reef bed as a height over the floor. kind 0 the short great tank, 1 beside the tunnel, 2 a wall tank.
static func bed(f: Frame, kind: int, side: float, u: float, w: float, nz: FastNoiseLite) -> Vector3:
	var x: float
	var z: float
	var h: float
	match kind:
		0:
			z = lerpf(Works.T1 - 0.35, Works.tank_back(f) + 0.05, w)
			x = lerpf(-1.0, 1.0, u) * (Works.tank_half(f, z, 0.6) - 0.1)
			h = 0.45 + 2.3 * pow(w, 1.4) * (0.6 + 0.5 * absf(u - 0.5) * 2.0)
		1:
			z = lerpf(Works.T1 - 0.35, Works.T0 + 0.35, u)
			x = lerpf(2.05, Works.tank_half(f, z, 0.8) - 0.1, w)
			h = 0.3 + 2.0 * pow(w, 1.2) * (0.7 + 0.3 * sin(u * 9.0 + side))
			x *= side
		_:
			z = lerpf(Works.WALL_Z.x + 0.15, Works.WALL_Z.y - 0.15, u)
			x = lerpf(Works.WALL_X + 0.12, Works.tank_half(f, z, 0.8) - 0.1, w) * side
			h = 0.4 + 1.7 * pow(w, 0.9) * (0.75 + 0.35 * sin(u * 8.0 + side * 2.0))
	h += nz.get_noise_2d(x * 2.3 + 40.0, z * 2.3) * (0.5 + 1.5 * w)
	h = maxf(h, 0.25)
	h = lerpf(h, roundf(h / 0.6) * 0.6, 0.55)   # ledges
	var lim: float = Works.tank_half(f, z, h) - 0.12
	return Vector3(clampf(x, -lim, lim), FL + h, z)


static func rock(g: Geo, f: Frame, stage: int, low: bool) -> void:
	var nz: FastNoiseLite = _noise()
	var beds: Array = [[0, 1.0]] if stage == 1 else [[1, 1.0], [1, -1.0]]
	if stage >= 3:
		beds.append_array([[2, 1.0], [2, -1.0]])
	for b: Array in beds:
		var nu: int = [34, 30, 18][b[0]]
		var nw: int = [20, 12, 9][b[0]]
		if low:
			nu = nu * 2 / 3
			nw = nw * 2 / 3
		var rows: Array = []
		var cols: Array = []
		for j: int in nw + 1:
			var r := PackedVector3Array()
			var cc := PackedColorArray()
			for i: int in nu + 1:
				var p: Vector3 = bed(f, b[0], b[1], float(i) / nu, float(j) / nw, nz)
				r.append(p)
				var k: float = nz.get_noise_2d(p.x * 5.0, p.z * 5.0 + p.y * 3.0) * 0.5 + 0.5
				cc.append(Color("7c7577").lerp(Color("b5949a"), k).lerp(Color("cbb894"), clampf(1.2 - (p.y - FL) * 1.4, 0.0, 0.8)))
			rows.append(r)
			cols.append(cc)
		g.use(Color.WHITE, 0.0)
		g.grid(rows, false, Vector3(0, -60, rows[0][0].z), [], cols)
	for p: Array in pillars(stage):
		_pillar(g, p[0], p[1], p[2], nz, low)
	_mark(g, 0, 0.0)


## Coral towers: [foot, height, radius].
static func pillars(stage: int) -> Array:
	var out: Array = []
	if stage == 1:
		out = [[Vector3(-4.4, FL, -4.3), 3.4, 0.8], [Vector3(3.3, FL, -5.0), 3.9, 0.9]]
	elif stage == 2:
		out = [[Vector3(-4.6, FL, -5.4), 3.2, 0.8], [Vector3(4.5, FL, -7.6), 3.4, 0.8]]
	else:
		out = [[Vector3(-4.9, FL, -4.6), 4.1, 0.95], [Vector3(4.9, FL, -4.4), 4.3, 0.95], [Vector3(-4.1, FL, -9.4), 3.7, 0.8], [Vector3(4.2, FL, -9.0), 3.8, 0.8],
			[Vector3(-7.6, FL, 2.4), 3.0, 0.6], [Vector3(7.6, FL, 5.6), 3.1, 0.6]]
		for c: Vector3 in Works.COLS:
			out.append([c + Vector3(0, FL + 0.3, 0), 3.3, 0.72])
		out.append([Works.JEL + Vector3(0, FL + 0.2, 0), 1.3, 1.25])
	return out


static func _pillar_r(r: float, y: float, h: float, a: float, at: Vector3, nz: FastNoiseLite) -> float:
	var k: float = y / h
	var ledge: float = 0.5 + 0.5 * sin(y * 5.2 + at.x)
	return r * (0.62 + 0.38 * ledge) * (1.0 - 0.45 * k * k) * (1.0 + 0.55 * nz.get_noise_3d(cos(a) * 2.2 + at.x, y * 1.6, sin(a) * 2.2 + at.z))


static func _pillar(g: Geo, at: Vector3, h: float, r: float, nz: FastNoiseLite, low: bool) -> void:
	var rn: int = 9 if low else 15
	var sides: int = 9 if low else 14
	var rows: Array = []
	var cols: Array = []
	for j: int in rn + 1:
		var y: float = h * j / rn
		var row := PackedVector3Array()
		var cc := PackedColorArray()
		for k: int in sides + 1:
			var a: float = TAU * (k % sides) / sides
			var rr: float = _pillar_r(r, y, h, a, at, nz) if j < rn else 0.02
			row.append(at + Vector3(cos(a) * rr, y, sin(a) * rr))
			cc.append(Color("857a80").lerp(Color("c0a0a4"), 0.5 + 0.5 * nz.get_noise_3d(a * 3.0, y * 4.0, at.x)))
		row.remove_at(sides)
		rows.append(row)
		cols.append(cc)
	g.use(Color.WHITE, 0.0)
	g.grid(rows, true, Vector3.INF, [], cols)


# --- Corals and plants, each about a metre ---------------------------------------------------------

static func brain(g: Geo, low: bool) -> void:
	var n: int = 8 if low else 11
	var rows: Array = []
	for i: int in 5:
		var e: float = PI * 0.5 * i / 4.0
		var row := PackedVector3Array()
		for k: int in n:
			var a: float = TAU * k / n
			var r: float = 0.5 * cos(e - 0.12) * (1.0 + 0.1 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0))
			row.append(Vector3(cos(a) * maxf(r, 0.01), sin(e) * 0.42 - 0.06, sin(a) * maxf(r, 0.01)))
		rows.append(row)
	g.use(Color(1, 1, 1), 0.0)
	g.grid(rows, true)
	_mark(g, 0, 1.0)


static func stag(g: Geo, low: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pale := Color(1.0, 0.97, 0.92)
	var arms: int = 5 if low else 6
	for i: int in arms:
		var a: float = TAU * i / arms + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a) * 0.55, 1.0, sin(a) * 0.55).normalized() if i > 0 else Vector3.UP
		var l: float = rng.randf_range(0.6, 0.95)
		var mid: Vector3 = d * l * 0.5 + Vector3(0, 0.04, 0)
		var tip: Vector3 = d * l + Vector3(0, 0.12, 0)
		_twig(g, PackedVector3Array([Vector3.ZERO, mid, tip]), PackedFloat32Array([0.09, 0.07, 0.03]), 4, [Color(0.6, 0.6, 0.62), Color(0.9, 0.9, 0.9), pale])
		for k: int in (1 if low else 2):
			var from: Vector3 = mid.lerp(tip, k * 0.42)
			var dd: Vector3 = (d + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.6), rng.randf_range(-1, 1))).normalized()
			_twig(g, PackedVector3Array([from, from + dd * rng.randf_range(0.2, 0.34)]), PackedFloat32Array([0.055, 0.024]), 3, [Color(0.88, 0.88, 0.88), pale])
	_mark(g, 0, 1.0)


static func _twig(g: Geo, path: PackedVector3Array, radii: PackedFloat32Array, sides: int, tones: Array) -> void:
	var cols: Array = []
	for t: Color in tones:
		var r := PackedColorArray()
		r.resize(sides + 1)
		r.fill(t)
		cols.append(r)
	g.tube(path, radii, sides, cols)


static func table(g: Geo, low: bool) -> void:
	var n: int = 10 if low else 12
	var rows: Array = []
	var cols: Array = []
	for p: Array in [[0.1, 0.0, 0.5], [0.09, 0.22, 0.6], [0.42, 0.36, 0.7], [0.62, 0.46, 1.0], [0.3, 0.45, 0.95], [0.02, 0.42, 0.85]]:
		var row := PackedVector3Array()
		var cc := PackedColorArray()
		for k: int in n:
			var a: float = TAU * k / n
			var r: float = p[0] * (1.0 + (0.14 * sin(a * 3.0) + 0.1 * sin(a * 7.0 + 2.0)) * clampf(p[0] * 2.0, 0.0, 1.0))
			row.append(Vector3(cos(a) * r, p[1] + 0.03 * sin(a * 4.0) * p[0], sin(a) * r))
		for k: int in n + 1:
			cc.append(Color(p[2], p[2], p[2]))
		rows.append(row)
		cols.append(cc)
	g.use(Color.WHITE, 0.0)
	g.grid(rows, true, Vector3.INF, [], cols)
	_mark(g, 0, 1.0)


## A sea fan: one gently cupped sheet; the shader cuts its net and its round edge.
static func fan(g: Geo, _low: bool) -> void:
	var rows: Array = []
	for j: int in 6:
		var y: float = j / 5.0
		var row := PackedVector3Array()
		for i: int in 7:
			var x: float = i / 3.0 - 1.0
			row.append(Vector3(x * 0.62, y * 1.05, 0.16 * x * x - 0.1 * y * y + 0.05 * sin(x * 5.0)))
		rows.append(row)
	g.use(Color.WHITE, 0.0)
	g.grid(rows)
	for i: int in g.v.size():
		g.uv[i] = Vector2(g.v[i].y * 0.5, 2.0)
		g.uv2[i] = Vector2(g.v[i].x / 0.62, g.v[i].y / 1.05)


static func sponge(g: Geo, low: bool) -> void:
	var n: int = 5 if low else 7
	for p: Array in [[Vector3(0, 0, 0), 0.95, 0.13], [Vector3(0.2, 0, 0.08), 0.7, 0.11], [Vector3(-0.17, 0, 0.12), 0.6, 0.12], [Vector3(0.03, 0, -0.2), 0.78, 0.1]]:
		var o: Vector3 = p[0]
		var r: float = p[2]
		var h: float = p[1]
		var rows: Array = []
		var cols: Array = []
		for q: Array in [[r * 0.7, 0.0, 0.5], [r * 1.12, h, 1.0], [r * 0.72, h - 0.01, 0.9], [r * 0.6, h - 0.2, 0.15]]:
			var row := PackedVector3Array()
			var cc := PackedColorArray()
			for k: int in n:
				var a: float = TAU * k / n
				row.append(o + Vector3(o.x, 0, o.z) * q[1] * 0.9 + Vector3(cos(a) * q[0], q[1], sin(a) * q[0]))
			for k: int in n + 1:
				cc.append(Color(q[2], q[2], q[2]))
			rows.append(row)
			cols.append(cc)
		g.use(Color.WHITE, 0.0)
		g.grid(rows, true, Vector3.INF, [], cols)
	_mark(g, 0, 1.0)


## Ribbons: an anemone's arms, sea grass, kelp leaves.
static func _ribbon(g: Geo, at: Vector3, d: Vector3, l: float, w: float, bend: Vector3, steps: int, dark: Color, tip: Color) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var ca := PackedColorArray()
	var p: Vector3 = at
	var side: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3(0.6, 0, 0.8)).normalized()
	for i: int in steps + 1:
		var u: float = float(i) / steps
		var hw: float = w * 0.5 * (0.45 + 0.9 * u * (1.0 - u) * 2.2) * (1.0 if i < steps else 0.12)
		a.append(p - side * hw)
		b.append(p + side * hw)
		ca.append(dark.lerp(tip, u))
		p += (d + bend * u).normalized() * l / steps
	g.use(Color.WHITE, 0.0)
	g.grid([a, b], false, Vector3.INF, [], [ca, ca])


static func anemone(g: Geo, low: bool) -> void:
	var n: int = 12 if low else 18
	for i: int in n:
		var a: float = i * 2.4
		var r: float = 0.24 * sqrt(float(i) / n)
		var d := Vector3(cos(a) * (0.25 + r * 3.0), 1.0, sin(a) * (0.25 + r * 3.0)).normalized()
		_ribbon(g, Vector3(cos(a) * r, 0, sin(a) * r), d, 0.42, 0.09, Vector3(cos(a), -0.3, sin(a)) * 0.7, 3, Color(0.6, 0.55, 0.6), Color(1.25, 1.2, 1.2))
	_mark(g, 0, 3.0, func(p: Vector3) -> float: return p.y * 1.3)


static func grass(g: Geo, low: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in (7 if low else 10):
		var a: float = rng.randf() * TAU
		var r: float = rng.randf() * 0.26
		_ribbon(g, Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a) * 0.22, 1, sin(a) * 0.22).normalized(), rng.randf_range(0.55, 1.0), 0.07, Vector3(cos(a), 0, sin(a)) * 0.6, 3, Color(0.5, 0.6, 0.55), Color(1.15, 1.15, 0.9))
	_mark(g, 0, 3.0, func(p: Vector3) -> float: return p.y * 0.9)


static func kelp(g: Geo, low: bool) -> void:   # 3 m
	_ribbon(g, Vector3.ZERO, Vector3.UP, 2.9, 0.07, Vector3(0.1, 0, 0), 6, Color(0.5, 0.45, 0.3), Color(1, 0.95, 0.6))
	var n: int = 9 if low else 16
	for i: int in n:
		var a: float = i * 2.4
		var y: float = 0.25 + 2.5 * i / n
		_ribbon(g, Vector3(0.02 * y, y, 0), Vector3(cos(a), 0.75, sin(a)).normalized(), 0.62 - 0.012 * i, 0.19, Vector3(0, -0.5, 0), 3, Color(0.62, 0.6, 0.45), Color(1.2, 1.1, 0.7))
	_mark(g, 0, 3.0, func(p: Vector3) -> float: return p.y * 0.42)


# --- Fish and jellyfish --------------------------------------------------------------------------------

## A fish one metre long, nose to +X, pale below and darker on the back.
static func fish(g: Geo, tall: float, low: bool) -> void:
	var n: int = 5 if low else 6
	var rows: Array = []
	for q: Array in [[0.5, 0.02, 0.02], [0.4, 0.12, 0.075], [0.2, 0.2, 0.11], [-0.05, 0.19, 0.095], [-0.25, 0.1, 0.05], [-0.36, 0.045, 0.02]]:
		var row := PackedVector3Array()
		for k: int in n:
			var a: float = TAU * k / n
			row.append(Vector3(q[0], sin(a) * q[1] * tall, cos(a) * q[2]))
		rows.append(row)
	g.use(Color.WHITE, 0.0)
	g.grid(rows, true)
	if g.n[g.idx.size() % 7 + n * 2].dot(g.v[g.idx.size() % 7 + n * 2] - Vector3(0.1, 0, 0)) < 0.0:
		for i: int in g.n.size():
			g.n[i] = -g.n[i]
		for i: int in range(0, g.idx.size(), 3):
			var k: int = g.idx[i + 1]
			g.idx[i + 1] = g.idx[i + 2]
			g.idx[i + 2] = k
	for i: int in g.v.size():
		var k: float = lerpf(1.0, 0.6, clampf(0.5 + g.v[i].y / (0.36 * tall), 0.0, 1.0))
		g.c[i] = Color(k, k, k)
	var body: int = g.v.size()
	for fin: Array in [[Vector3(-0.33, 0.0, 0), Vector3(-0.56, 0.17 * tall, 0), Vector3(-0.47, 0.0, 0)], [Vector3(-0.33, 0.0, 0), Vector3(-0.56, -0.17 * tall, 0), Vector3(-0.47, 0.0, 0)],
			[Vector3(0.18, 0.17 * tall, 0), Vector3(-0.16, 0.33 * tall, 0), Vector3(-0.2, 0.12 * tall, 0)], [Vector3(0.0, -0.17 * tall, 0), Vector3(-0.2, -0.28 * tall, 0), Vector3(-0.2, -0.1 * tall, 0)]]:
		g.face(PackedVector3Array(fin), Vector3.BACK)
	for i: int in range(body, g.v.size()):
		g.c[i] = Color(0.85, 0.85, 0.85)


## A jellyfish one metre wide. UV.x 0 bell to 1 the tips of its arms.
static func jelly(g: Geo, low: bool) -> void:
	var n: int = 10 if low else 12
	var rows: Array = []
	for i: int in 7:
		var e: float = PI * 0.5 * (1.0 - i / 6.0)
		var row := PackedVector3Array()
		for k: int in n:
			var a: float = TAU * k / n
			var r: float = maxf(cos(e), 0.02) * 0.5 * (1.0 + (0.05 * cos(a * 8.0) if i == 6 else 0.0))
			row.append(Vector3(cos(a) * r, sin(e) * 0.42 + (0.03 * cos(a * 8.0) if i == 6 else 0.0), sin(a) * r))
		rows.append(row)
	rows.reverse()
	g.use(Color.WHITE, 0.0)
	g.grid(rows, true)
	_mark(g, 0, 0.0)
	var from: int = g.v.size()
	for i: int in (6 if low else 10):
		var a: float = TAU * i / (6 if low else 10)
		_ribbon(g, Vector3(cos(a) * 0.42, 0.04, sin(a) * 0.42), Vector3(cos(a) * 0.12, -1, sin(a) * 0.12).normalized(), 1.3, 0.035, Vector3(-cos(a), 0, -sin(a)) * 0.25, 6, Color(1, 1, 1), Color(1, 1, 1))
	for i: int in 4:
		var a: float = TAU * (i + 0.5) / 4.0
		_ribbon(g, Vector3(cos(a) * 0.09, 0.2, sin(a) * 0.09), Vector3(cos(a) * 0.1, -1, sin(a) * 0.1).normalized(), 1.0, 0.17, Vector3(cos(a), 0, sin(a)) * 0.15, 6, Color(1, 1, 1), Color(1, 1, 1))
	for i: int in range(from, g.v.size()):
		g.uv[i] = Vector2(clampf(0.15 - g.v[i].y * 0.75, 0.1, 1.0), 0.0)
