extends "res://planet/late/ochre/palm_house_geo.gd"
## [late works] The Warm House's mesh maker: the Palm House's (strips, sweeps, blades) and what a timber house
## needs: beams and boards with the grain along them, bays of wall, curved gable and hipped roofs, deep snow, stairs.
## Timber and stone carry CUSTOM0 (`paint`), see bath_house_timber.gdshader and bath_house_stone.gdshader.

const DARK := Color("#5a4636")      ## the frame
const BOARD := Color("#7d644a")     ## walls
const HONEY := Color("#b08c60")     ## what is kept dry inside
const SHINGLE := Color("#3b3c40")
const ORANGE := Color("#d9661c")    ## the rig's paint
const IRON := Color("#3a3432")

const FACES: Array = [[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)]]


var even := false                    ## beams all of one shade (a run made of short lengths)


static func timber() -> RefCounted:
	var g: RefCounted = load("res://planet/late/rime/bath_house_geo.gd").new()
	g.painted = true
	g.paint = Color(DARK, 0.0)
	return g


## A plain box, its faces' UV in metres with x along the box's own X. `skip`: faces left out (FACES' order).
func box6(size: Vector3, t: Transform3D, skip: int = 0) -> void:
	var h: Vector3 = size * 0.5
	for i: int in 6:
		if skip & (1 << i):
			continue
		var f: Array = FACES[i]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var o: Vector3 = t * ((f[0] as Vector3) * h)
		var x: Vector3 = t.basis * (a * h)
		var y: Vector3 = t.basis * (b * h)
		var w: float = absf(a.dot(h))
		var e: float = absf(b.dot(h))
		quad(o - x - y, o + x - y, o + x + y, o - x + y, (t.basis * (f[0] as Vector3)).normalized(), Vector2(-w, -e), Vector2(w, e))


## a, b, c, d anticlockwise seen from outside; UV from `u0` at a to `u1` at c.
func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nn: Vector3, u0: Vector2, u1: Vector2) -> void:
	var at: int = v.size()
	v.append_array([a, b, cc, d])
	n.append_array([nn, nn, nn, nn])
	c.append_array([col, col, col, col])
	uv.append_array([u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)])
	uv2.append_array([block, block, block, block])
	if painted:
		cust.append_array([paint, paint, paint, paint])
	idx.append_array([at, at + 2, at + 1, at, at + 3, at + 2])


## A timber from a to b, `w` wide and `h` high, its top towards `up`. Big ones get cut edges.
func beam(a: Vector3, b: Vector3, w: float, h: float, up: Vector3 = Vector3.UP, cut: bool = false) -> void:
	var x: Vector3 = (b - a).normalized()
	if absf(x.dot(up)) > 0.99:
		up = Vector3.BACK if absf(x.z) < 0.9 else Vector3.RIGHT
	var y: Vector3 = (up - x * up.dot(x)).normalized()
	var t := Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	var s := Vector3(a.distance_to(b), h, w)
	var keep: Color = paint
	var shade: float = 1.0 if even else 0.88 + 0.24 * fposmod(sin(a.x * 12.9 + a.y * 7.3 + a.z * 37.7) * 437.5, 1.0)
	paint = Color(paint.r * shade, paint.g * shade, paint.b * shade, paint.a)
	if cut:
		prim(chamfer(s, minf(w, h) * 0.12), t)
	else:
		box6(s, t)
	paint = keep


## Upright boards between two corners of a wall: `t` the wall (X along it, Y up, Z out).
func boards(t: Transform3D, x0: float, x1: float, y0: float, y1: float, thick: float = 0.12, board: float = 0.21) -> void:
	var keep: Vector2 = block
	block = Vector2(0, board)
	var b := Basis(t.basis.y, -t.basis.x, t.basis.z)
	box6(Vector3(y1 - y0, x1 - x0, thick), Transform3D(b, t * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0)))
	block = keep


## A closed mesh over rows of points (rows[i][j]); normals follow the form. `out`: the way the first face looks.
func grid(rows: Array, out: Vector3, tones: PackedColorArray, wrap: bool = false) -> void:
	var m: int = rows.size()
	var k: int = (rows[0] as PackedVector3Array).size()
	var base: int = v.size()
	var sum := Vector3.ZERO
	var nn := PackedVector3Array()
	nn.resize(m * k)
	for i: int in m:
		var up: PackedVector3Array = rows[maxi(i - 1, 0)]
		var dn: PackedVector3Array = rows[mini(i + 1, m - 1)]
		var me: PackedVector3Array = rows[i]
		for j: int in k:
			var l: int = j - 1 if j > 0 else (k - 2 if wrap else 0)
			var r: int = j + 1 if j < k - 1 else (1 if wrap else k - 1)
			var q: Vector3 = (me[r] - me[l]).cross(dn[j] - up[j]).normalized()
			if q == Vector3.ZERO:  # a pole
				q = out * (1.0 if sum.dot(out) >= 0.0 else -1.0)
			nn[i * k + j] = q
			sum += q
		v.append_array(me)
		var cc := PackedColorArray()
		cc.resize(k)
		cc.fill(tones[mini(i, tones.size() - 1)])
		c.append_array(cc)
	var way: float = 1.0 if sum.dot(out) >= 0.0 else -1.0
	for i: int in m * k:
		n.append(nn[i] * way)
		uv.append(Vector2.ZERO)
		uv2.append(Vector2.ZERO)
		if painted:
			cust.append(paint)
	for i: int in m - 1:
		for j: int in k - 1:
			var a: int = base + i * k + j
			if way > 0.0:
				idx.append_array([a, a + k, a + 1, a + 1, a + k, a + k + 1])
			else:
				idx.append_array([a, a + 1, a + k, a + 1, a + k + 1, a + k])


## A band between two rows, one way up: planks of a roof's lining, shingles.
func band(a: PackedVector3Array, b: PackedVector3Array, nn: Vector3, u0: float, u1: float, across: bool = false) -> void:
	var na := PackedVector3Array()
	na.resize(a.size())
	na.fill(nn)
	var ua := PackedVector2Array()
	var ub := PackedVector2Array()
	for i: int in a.size():
		var s: float = a[0].distance_to(a[i])
		ua.append(Vector2(u0, s) if across else Vector2(s, u0))
		ub.append(Vector2(u1, s) if across else Vector2(s, u1))
	strip(a, b, na, na, ua, ub, col, col)


# --- Walls ------------------------------------------------------------------------------------

## A row of bays. `kinds`: W window, B boards, D doorway, O open. `o`: sill, head (the window's), top (the wall's),
## post (its width), rows and cols (of the lattice), board (their colour), solid (the collider's maker).
static func wall(g: RefCounted, paper: RefCounted, solid: RefCounted, t: Transform3D, length: float, kinds: String, o: Dictionary = {}) -> void:
	var w: float = length / kinds.length()
	var top: float = o.get("top", 3.9)
	var sill: float = o.get("sill", 0.95)
	var head: float = o.get("head", 2.75)
	var post: float = o.get("post", 0.3)
	var board: Color = o.get("board", BOARD)
	var cols: int = o.get("cols", 3)
	var lat: int = o.get("rows", 4)
	var hp: float = post * 0.5
	for i: int in kinds.length() + 1:
		g.paint = Color(DARK, 0.0)
		g.beam(t * Vector3(i * w, -0.05, 0), t * Vector3(i * w, top, 0), post, post, t.basis.z, true)
	g.beam(t * Vector3(-hp, top - 0.16, 0), t * Vector3(length + hp, top - 0.16, 0), 0.34, 0.32, Vector3.UP, true)
	for i: int in kinds.length():
		var x0: float = i * w + hp
		var x1: float = (i + 1) * w - hp
		var kind: String = kinds[i]
		g.paint = Color(board, 0.0)
		match kind:
			"B":
				g.boards(t, x0, x1, 0.0, top - 0.3)
				g.paint = Color(DARK, 0.0)
				g.beam(t * Vector3(x0, sill, 0), t * Vector3(x1, sill, 0), 0.2, 0.16)
			"W":
				if sill > 0.3:
					g.boards(t, x0, x1, 0.0, sill)
				g.boards(t, x0, x1, head + 0.06, top - 0.3)
				g.paint = Color(DARK, 0.0)
				g.beam(t * Vector3(x0, sill, 0), t * Vector3(x1, sill, 0), 0.26, 0.13)
				g.beam(t * Vector3(x0, head, 0), t * Vector3(x1, head, 0), 0.22, 0.14)
				pane(paper, t, x0, x1, sill + 0.05, head - 0.05)
				for q: int in range(1, cols):
					var x: float = lerpf(x0, x1, float(q) / cols)
					g.beam(t * Vector3(x, sill, 0), t * Vector3(x, head, 0), 0.05, 0.1, t.basis.z)
				for q: int in range(1, lat):
					var y: float = lerpf(sill, head, float(q) / lat)
					g.beam(t * Vector3(x0, y, 0), t * Vector3(x1, y, 0), 0.075, 0.04)
			"D":
				g.boards(t, x0, x1, head + 0.2, top - 0.3)
				g.paint = Color(DARK, 0.0)
				g.beam(t * Vector3(x0, head + 0.1, 0), t * Vector3(x1, head + 0.1, 0), 0.3, 0.24)
		if solid and (kind == "W" or kind == "B"):
			solid.box6(Vector3(w, top, 0.24), t * KitMesh.xf(Vector3((x0 + x1) * 0.5, top * 0.5, 0)))
	if solid:
		for i: int in kinds.length() + 1:
			solid.box6(Vector3(post, top, post), t * KitMesh.xf(Vector3(i * w, top * 0.5, 0)))


static func pane(paper: RefCounted, t: Transform3D, x0: float, x1: float, y0: float, y1: float) -> void:
	var size := Vector2(x1 - x0, y1 - y0)
	var o: Vector3 = t * Vector3(x0, y0, 0)
	paper.block = size
	paper.col = Color(0, 1, fposmod(sin(o.x * 3.1 + o.y * 5.7 + o.z * 9.2) * 91.7, 1.0), 1)
	paper.quad(o, t * Vector3(x1, y0, 0), t * Vector3(x1, y1, 0), t * Vector3(x0, y1, 0), t.basis.z, Vector2.ZERO, size)


# --- Roofs ------------------------------------------------------------------------------------

static func rough(x: float, z: float) -> float:
	return (sin(x * 0.83 + z * 0.41) + sin(x * 1.9 - z * 1.3 + 2.0) * 0.55 + sin(x * 0.37 + z * 2.3 + 4.0) * 0.45) * 0.5


## Height over a gable roof's eaves at `t` from the eaves (0) to the ridge (1): a little flatter at the foot.
static func rise(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), 1.17)


## A gable roof. `t`: X along the ridge, Y up. Half its length, half its depth, the eaves' height and the ridge's.
## `o`: snow (its depth), lining (colour), from (Callable height -> x where the roof starts: a roof running into
## another), rafters (their distance apart), horn (the ridge's ends), ends (which get boards and horns), low.
static func gable(g: RefCounted, snow: RefCounted, t: Transform3D, hl: float, d: float, y0: float, y1: float, o: Dictionary = {}) -> void:
	var low: bool = o.get("low", false)
	var steps: int = 5 if low else 8
	var from: Callable = o.get("from", Callable())
	var x_at := func(y: float) -> float: return maxf(-hl, float(from.call(y))) if from.is_valid() else -hl
	var prof: Array[Vector2] = []  # distance from the ridge, height
	for i: int in steps + 1:
		var u: float = float(i) / steps
		prof.append(Vector2(d * (1.0 - u), lerpf(y0, y1, rise(u))))
	const THICK := 0.2
	for side: float in [-1.0, 1.0]:
		for i: int in steps:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			var a := PackedVector3Array([t * Vector3(x_at.call(p.y), p.y, side * p.x), t * Vector3(hl, p.y, side * p.x)])
			var b := PackedVector3Array([t * Vector3(x_at.call(q.y), q.y, side * q.x), t * Vector3(hl, q.y, side * q.x)])
			var nn: Vector3 = (t.basis * Vector3(0, p.x - q.x, side * (q.y - p.y))).normalized()
			g.paint = Color(o.get("lining", HONEY), 0.0)
			g.block = Vector2(2.6, 0.24)
			g.col = Color(0, 0.8, 0.5)
			g.band(a, b, -nn, i * 1.0, i * 1.0 + p.distance_to(q))
			g.paint = Color(SHINGLE, 0.0)
			g.block = Vector2(0.3, 0.26)
			g.col = Color(0, 1, 0.5)
			var up := Transform3D(Basis.IDENTITY, t.basis.y * THICK)
			g.band(up * a, up * b, nn, i * 1.0, i * 1.0 + p.distance_to(q))
		g.block = Vector2.ZERO
		# The eaves' board, and the ends of the rafters under it.
		g.paint = Color(DARK, 0.0)
		var xa: float = x_at.call(y0)
		g.beam(t * Vector3(xa, y0 + 0.06, side * d), t * Vector3(hl, y0 + 0.06, side * d), 0.09, 0.34, t.basis.y, true)
		var gap: float = o.get("rafters", 0.9)
		if not low and gap > 0.0:
			var count: int = int((hl - xa - 0.5) / gap)
			for i: int in count + 1:
				var x: float = lerpf(xa + 0.3, hl - 0.3, float(i) / maxi(count, 1))
				for j: int in ([0, 1] if from.is_valid() else [0, 1, 2]):
					var p: Vector2 = prof[[0, 1, 3][j]]
					var q: Vector2 = prof[[1, 3, 8][j]]
					if from.is_valid() and x < float(x_at.call(q.y)):
						continue
					g.beam(t * Vector3(x, p.y - 0.09, side * p.x), t * Vector3(x, q.y - 0.09, side * q.x), 0.12, 0.18, t.basis.y)
		# Broad boards along the gables' edges.
		for e: float in o.get("ends", [1.0] if from.is_valid() else [-1.0, 1.0]):
			g.even = true
			for i: int in steps:
				var p: Vector2 = prof[i]
				var q: Vector2 = prof[i + 1]
				var on: Vector2 = (q - p).normalized() * 0.05
				p -= on
				q += on
				g.beam(t * Vector3(e * hl, p.y + 0.12, side * p.x), t * Vector3(e * hl, q.y + 0.12, side * q.x), 0.13, 0.52, t.basis.y)
			g.even = false
	# The ridge, and its ends: two short timbers crossed over it.
	g.paint = Color(DARK, 0.0)
	var horn: float = o.get("horn", 0.9)
	for e: float in o.get("ends", [1.0] if from.is_valid() else [-1.0, 1.0]):
		for side: float in [-1.0, 1.0]:
			var dir := Vector3(0, y1 - prof[steps - 2].y, side * -prof[steps - 2].x).normalized()
			g.beam(t * (Vector3(e * hl, y1 + 0.1, 0) - dir * 0.7), t * (Vector3(e * hl, y1 + 0.1, 0) + dir * horn), 0.16, 0.3, t.basis.x, true)
		g.beam(t * Vector3(e * (hl - 0.8), y1 + 0.02, 0), t * Vector3(e * (hl + 0.3), y1 + 0.02, 0), 0.3, 0.42, t.basis.y, true)
	_gable_snow(snow, t, hl, d, prof, x_at, o)


static func _gable_snow(snow: RefCounted, t: Transform3D, hl: float, d: float, prof: Array[Vector2], x_at: Callable, o: Dictionary) -> void:
	var deep: float = o.get("snow", 0.42)
	if deep <= 0.0:
		return
	var low: bool = o.get("low", false)
	var cut: bool = o.has("from")
	var line: Array[Vector3] = []  # out from the ridge, height over the shingles, height of the shingles; both sides in one
	for side: float in [-1.0, 1.0]:
		var one: Array[Vector3] = []
		for q: Vector2 in [Vector2(0.02, 0.0), Vector2(0.17, 0.16), Vector2(0.2, 0.42), Vector2(0.09, 0.74), Vector2(-0.12, 0.94)]:
			one.append(Vector3(side * (d + q.x * deep / 0.42), q.y * deep, prof[0].y + 0.2 - (0.12 if q.y < 0.05 else 0.0)))
		for i: int in range(1, prof.size() - 1):
			one.append(Vector3(side * prof[i].x, deep, prof[i].y + 0.2))
		if side < 0.0:
			line.append_array(one)
			line.append(Vector3(0, deep * 0.86, prof[prof.size() - 1].y + 0.2))
		else:
			one.reverse()
			line.append_array(one)
	var len_x: float = hl * 2.0
	var nx: int = clampi(int(len_x / (1.1 if low else 0.55)), 6, 40)
	var rows: Array = []
	var tones := PackedColorArray()
	for q: Vector3 in line:
		var x0: float = float(x_at.call(q.z - 0.2)) + (0.0 if cut else 0.1)
		var x1: float = hl - 0.1
		var row := PackedVector3Array()
		for j: int in nx + 5:
			var x: float
			var thin: float = 1.0
			if j < 3:
				x = x0 + [0.0, 0.05, 0.2][j]
				thin = [0.0, 0.6, 0.92][j] if not cut else 1.0
			elif j >= nx + 2:
				x = x1 - [0.2, 0.05, 0.0][j - nx - 2]
				thin = [0.92, 0.6, 0.0][j - nx - 2]
			else:
				x = lerpf(x0 + 0.2, x1 - 0.2, float(j - 2) / nx)
			var r: float = rough(x + t.origin.x, q.x + t.origin.z)
			var lip: float = clampf((absf(q.x) - d + 0.4) / 0.4, 0.0, 1.0)
			row.append(t * Vector3(x, q.z + q.y * thin * (1.0 + 0.36 * r) - lip * 0.05 * r * thin, q.x + signf(q.x) * lip * 0.09 * r * thin))
		rows.append(row)
		tones.append(Color(1.0 if absf(q.x) > d - 0.01 and q.y < deep * 0.8 else 0.0, 1, 0.5))
	snow.grid(rows, t.basis.y, tones)


## A roof that falls to four sides: from half sizes `a` at y0 up to `b` at y1.
static func hip(g: RefCounted, snow: RefCounted, t: Transform3D, a: Vector2, b: Vector2, y0: float, y1: float, o: Dictionary = {}) -> void:
	var low: bool = o.get("low", false)
	var steps: int = 3 if low else 5
	var deep: float = o.get("snow", 0.4)
	var at := func(u: float) -> Vector3:  # half sizes and height
		return Vector3(lerpf(a.x, b.x, u), lerpf(y0, y1, rise(u)), lerpf(a.y, b.y, u))
	var turn := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i: int in steps:
		var p: Vector3 = at.call(float(i) / steps)
		var q: Vector3 = at.call(float(i + 1) / steps)
		for s: int in 4:
			var c0: Vector2 = turn[s]
			var c1: Vector2 = turn[(s + 1) % 4]
			var lo := PackedVector3Array([t * Vector3(p.x * c0.x, p.y, p.z * c0.y), t * Vector3(p.x * c1.x, p.y, p.z * c1.y)])
			var hi := PackedVector3Array([t * Vector3(q.x * c0.x, q.y, q.z * c0.y), t * Vector3(q.x * c1.x, q.y, q.z * c1.y)])
			var nn: Vector3 = (lo[1] - lo[0]).cross(hi[0] - lo[0]).normalized()
			nn *= signf(nn.dot(t.basis.y))
			g.paint = Color(o.get("lining", HONEY), 0.0)
			g.block = Vector2(2.6, 0.24)
			g.col = Color(0, 0.8, 0.5)
			g.band(lo, hi, -nn, i * 1.0, i * 1.0 + 1.0)
			g.col = Color(0, 1, 0.5)
			g.paint = Color(SHINGLE, 0.0)
			g.block = Vector2(0.3, 0.26)
			var up := Transform3D(Basis.IDENTITY, t.basis.y * 0.18)
			g.band(up * lo, up * hi, nn, i * 1.0, i * 1.0 + 1.0)
			g.block = Vector2.ZERO
			g.paint = Color(DARK, 0.0)
			g.beam(t * Vector3(p.x * c0.x, p.y + 0.06, p.z * c0.y), t * Vector3(q.x * c0.x, q.y + 0.06, q.z * c0.y), 0.2, 0.3, t.basis.y)
			if i == 0:
				g.beam(lo[0] + t.basis.y * 0.06, lo[1] + t.basis.y * 0.06, 0.1, 0.34, t.basis.y, true)
				if not low:
					var count: int = int(lo[0].distance_to(lo[1]) / 0.8)
					for k: int in range(1, count):
						var f: float = float(k) / count
						var e: Vector3 = lo[0].lerp(lo[1], f)
						var x: Vector3 = t.affine_inverse() * e
						var back: Vector3 = Vector3(0, 0, -signf(x.z)) if c0.y == c1.y else Vector3(-signf(x.x), 0, 0)
						g.beam(e - t.basis.y * 0.08, e + t.basis * (back * 1.3 + Vector3(0, 0.36, 0)) - t.basis.y * 0.08, 0.12, 0.17, t.basis.y)
	if deep <= 0.0:
		return
	# Snow: rings from the lip up.
	var rows: Array = []
	var tones := PackedColorArray()
	var list: Array[Vector3] = []  # u, out, height
	for q: Vector2 in [Vector2(0.0, 0.0), Vector2(0.16, 0.18), Vector2(0.18, 0.46), Vector2(0.07, 0.78), Vector2(-0.12, 0.96)]:
		list.append(Vector3(0, q.x, q.y * deep - (0.12 if q.y < 0.05 else 0.0)))
	for i: int in range(1, steps + 1):
		list.append(Vector3(float(i) / steps, 0, deep * (1.0 if i < steps else float(o.get("top_snow", 1.0)))))
	var per: int = 4 if low else 9
	for q: Vector3 in list:
		var p: Vector3 = at.call(q.x)
		var row := PackedVector3Array()
		for s: int in 4:
			for j: int in per:
				var f: float = float(j) / per
				var c0: Vector2 = (turn[s] as Vector2).lerp(turn[(s + 1) % 4], f)
				# Soft corners.
				var soft: float = 1.0 - 0.06 * pow(absf(f - 0.5) * 2.0, 6.0) * minf(1.0, 1.2 / maxf(0.4, minf(p.x, p.z)))
				var w := Vector3(c0.x * (p.x * soft + q.y), 0, c0.y * (p.z * soft + q.y))
				var r: float = rough(w.x + t.origin.x, w.z + t.origin.z)
				w.y = p.y + 0.18 + q.z * (1.0 + 0.24 * r)
				row.append(t * w)
		row.append(row[0])
		rows.append(row)
		tones.append(Color(1.0 if q.x == 0.0 and q.z < deep * 0.8 else 0.0, 1, 0.5))
	snow.grid(rows, t.basis.y, tones, true)


## The wall under a gable: upright boards from `base` up to the roof, with a paper window in it. `t` stands in the
## wall (X across the house, Y up, Z out); half the wall's width; d, y0, y1 as the roof's.
static func gable_wall(g: RefCounted, paper: RefCounted, t: Transform3D, hw: float, base: float, d: float, y0: float, y1: float, win: Dictionary = {}) -> void:
	var under := func(x: float) -> float: return lerpf(y0, y1, rise(1.0 - absf(x) / d)) - 0.02
	var xs := PackedFloat32Array()
	for i: int in 17:
		xs.append(lerpf(-hw, hw, i / 16.0))
	for z: float in [0.06, -0.06]:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var nn := PackedVector3Array()
		var ua := PackedVector2Array()
		var ub := PackedVector2Array()
		for x: float in xs:
			var y: float = maxf(under.call(x), base)
			a.append(t * Vector3(x, base, z))
			b.append(t * Vector3(x, y, z))
			nn.append(t.basis.z * signf(z))
			ua.append(Vector2(base, x))
			ub.append(Vector2(y, x))
		g.paint = Color(win.get("board", BOARD), 0.0)
		g.block = Vector2(0, 0.21)
		g.strip(a, b, nn, nn, ua, ub, Color(0, 0.9, 0.5), Color(0, 0.75, 0.5))
	g.block = Vector2.ZERO
	g.paint = Color(DARK, 0.0)
	if win.is_empty():
		return
	var w: float = win["half"]
	var lo: float = win["lo"]
	var cap: float = win["hi"]
	var gap: float = win.get("gap", 0.75)
	var top := func(x: float) -> float: return minf(cap, float(under.call(x)) - gap)
	var n_: int = win.get("cols", 8)
	for z: float in [0.1, -0.1]:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var nn := PackedVector3Array()
		var ua := PackedVector2Array()
		var ub := PackedVector2Array()
		for i: int in n_ + 1:
			var x: float = lerpf(-w, w, float(i) / n_)
			a.append(t * Vector3(x, lo, z))
			b.append(t * Vector3(x, top.call(x), z))
			nn.append(t.basis.z * signf(z))
			ua.append(Vector2(x + w, 0))
			ub.append(Vector2(x + w, float(top.call(x)) - lo))
		paper.block = Vector2(w * 2.0, cap - lo)
		paper.strip(a, b, nn, nn, ua, ub, Color(0, 1, 0.5), Color(0, 1, 0.5))
	for i: int in n_ + 1:
		var x: float = lerpf(-w, w, float(i) / n_)
		var y: float = top.call(x)
		var big: bool = i == 0 or i == n_ or i * 2 == n_
		g.beam(t * Vector3(x, lo - 0.05, 0), t * Vector3(x, y + 0.05, 0), 0.16 if big else 0.07, 0.34 if big else 0.27, t.basis.z)
		if i < n_:
			var x2: float = lerpf(-w, w, float(i + 1) / n_)
			g.beam(t * Vector3(x, y, 0), t * Vector3(x2, top.call(x2), 0), 0.34, 0.16)
	g.beam(t * Vector3(-w - 0.1, lo, 0), t * Vector3(w + 0.1, lo, 0), 0.36, 0.18)
	var y: float = lo + 0.62
	while y < cap - 0.2:
		var reach: float = w
		while reach > 0.3 and float(top.call(reach)) < y:
			reach -= 0.1
		g.beam(t * Vector3(-reach, y, 0), t * Vector3(reach, y, 0), 0.25, 0.05)
		y += 0.62


# --- Stone and ground -------------------------------------------------------------------------

## A level floor's rectangle.
func flat(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Vector3.UP, Vector2(x0, z1), Vector2(x1, z0))


## Stairs going up from `foot` (the middle of the lowest edge) along `dir`: treads in `g`, a smooth ramp in `solid`.
static func stairs(g: RefCounted, solid: RefCounted, foot: Vector3, dir: Vector3, wide: float, high: float, run: float) -> void:
	var count: int = maxi(1, roundi(high / 0.14))
	var side: Vector3 = dir.cross(Vector3.UP) * wide * 0.5
	var r: float = high / count
	var tr: float = run / count
	for i: int in count:
		var p: Vector3 = foot + dir * tr * i + Vector3.UP * r * i
		var up := Vector3.UP * r
		g.quad(p - side, p + side, p + side + up, p - side + up, -dir, Vector2(0, 0), Vector2(wide, r))
		g.quad(p - side + up, p + side + up, p + side + up + dir * tr, p - side + up + dir * tr, Vector3.UP, Vector2(0, i * tr), Vector2(wide, i * tr + tr))
	if solid:
		var e: Vector3 = foot + dir * run + Vector3.UP * high
		var nn: Vector3 = (Vector3.UP * run - dir * high).normalized()
		solid.quad(foot - side, foot + side, e + side, e - side, nn, Vector2.ZERO, Vector2.ONE)


## A round trunk or pipe.
func pipe(pts: PackedVector3Array, r: float, bend: float = 0.4, sides: int = 9) -> void:
	prim(KitMesh.sweep(pts, r, sides, bend))
