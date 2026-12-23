extends RefCounted
## [late works] What grows in the Palm House. Each plant is one small mesh, drawn many times (MultiMesh), with
## colours in its corners and its sway in UV.x (palm_house_leaf.gdshader).

const Geo := preload("res://planet/late/ochre/palm_house_geo.gd")
const Frame := preload("res://planet/late/ochre/palm_house_frame.gd")

const GOLDEN := 2.399963


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


static func _turn(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## A feather frond lying along +X from the origin, rising at `lift` and drooping; leaflets both sides.
static func frond(length: float, lift: float, droop: float, pairs: int, leaf_len: float, green: Color, tip: Color, rng: RandomNumberGenerator) -> RefCounted:
	var g: RefCounted = Geo.new()
	var p := Vector3.ZERO
	var d := Vector3(cos(lift), sin(lift), 0)
	var spine_a := PackedVector3Array()
	var spine_b := PackedVector3Array()
	var ns := PackedVector3Array()
	var us := PackedVector2Array()
	for i: int in pairs + 1:
		var t: float = float(i) / pairs
		var w: float = lerpf(0.05, 0.012, t)
		spine_a.append(p + Vector3(0, 0.01, -w))
		spine_b.append(p + Vector3(0, 0.01, w))
		ns.append(Vector3.UP)
		us.append(Vector2(t, 0))
		if t > 0.14:
			var u: float = (t - 0.14) / 0.86
			var ln: float = leaf_len * (0.35 + 0.65 * sin(PI * clampf(u * 0.86 + 0.14, 0.0, 1.0)))
			for side: float in [-1.0, 1.0]:
				var sweep: float = lerpf(0.55, 1.15, u) + rng.randf_range(-0.1, 0.1)
				var dir: Vector3 = (d * sweep + Vector3(0, 0, side) * 1.0 + Vector3(0, -0.28 - 0.3 * u + rng.randf_range(-0.12, 0.12), 0)).normalized()
				var sd: Vector3 = d.cross(dir).cross(dir).normalized()
				g.leaf(p, dir, sd, ln, 0.14 * leaf_len / 0.75, green.lerp(tip, u * 0.7 + rng.randf_range(-0.1, 0.1)), Vector3(0, 0.9, side * 0.3), t, 0.15, 0.4)
		p += d * length / pairs
		d = (d + Vector3.DOWN * droop / pairs * (0.4 + 1.2 * t)).normalized()
	g.strip(spine_a, spine_b, ns, ns, us, us, Color(0.52, 0.56, 0.28), Color(0.46, 0.5, 0.24))
	return g


static func _trunk(g: RefCounted, h: float, bend: float, r0: float, r1: float, rings: int, sides: int) -> Vector3:
	var prev := PackedVector3Array()
	var prev_n := PackedVector3Array()
	var uu := PackedVector2Array()
	for s: int in sides + 1:
		uu.append(Vector2(0, 1))
	for i: int in rings * 2 + 1:
		@warning_ignore("integer_division")
		var step: int = (i + 1) / 2
		var t: float = float(step) / rings
		var c := Vector3(bend * t * t, h * t, 0)
		var r: float = lerpf(r0, r1, pow(t, 0.6)) * (1.0 if i % 2 == 0 else 1.13)
		if i == 0:
			r *= 1.5
		var row := PackedVector3Array()
		var nn := PackedVector3Array()
		for s: int in sides + 1:
			var a: float = TAU * s / sides + t * 2.0
			row.append(c + _turn(a) * r)
			nn.append((_turn(a) + Vector3(0, 0.5 if i % 2 == 0 else -0.2, 0)).normalized())
		if i > 0:
			var tone: Color = Color(0.72, 0.67, 0.6) if i % 2 == 1 else Color(0.82, 0.77, 0.7)
			g.strip(prev, row, prev_n, nn, uu, uu, tone.darkened(0.22 if i % 2 == 0 else 0.0), tone)
		prev = row
		prev_n = nn
	return Vector3(bend, h, 0)


## A tall date palm leaning towards +X.
static func palm(seed_v: int, low: bool) -> RefCounted:
	var rng := _rng(seed_v)
	var g: RefCounted = Geo.new()
	var top: Vector3 = _trunk(g, 7.6, 1.25, 0.17, 0.12, 7 if not low else 5, 7 if not low else 5)
	var green := Color(0.35, 0.54, 0.24)
	var tip := Color(0.62, 0.71, 0.36)
	var pairs: int = 7 if low else 9
	var kinds: Array = [frond(2.5, 1.15, 1.5, pairs, 0.62, green.lightened(0.05), tip, rng), frond(2.8, 0.62, 1.8, pairs, 0.7, green, tip, rng), frond(2.6, 0.12, 1.5, pairs, 0.68, green.darkened(0.12), tip.darkened(0.1), rng)]
	var n: int = 10 if low else 15
	for i: int in n:
		var f: float = float(i) / n
		var kind: int = 0 if f < 0.28 else (1 if f < 0.68 else 2)
		var s: float = rng.randf_range(0.86, 1.06)
		g.add(kinds[kind], Transform3D(Basis(Vector3.UP, i * GOLDEN) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(s, s, s)), top + Vector3(0, 0.12 - f * 0.25, 0)))
	# Two dry ones hanging, and the dates.
	var dry: RefCounted = frond(1.8, -0.9, 0.9, 5, 0.4, Color(0.58, 0.46, 0.27), Color(0.7, 0.58, 0.36), rng)
	for i: int in 2:
		g.add(dry, Transform3D(Basis(Vector3.UP, 1.0 + i * 2.2), top + Vector3(0, -0.2, 0)))
	for i: int in 3:
		var a: float = 0.6 + i * 2.1
		var o: Vector3 = top + _turn(a) * 0.34 + Vector3(0, -0.5, 0)
		g.col = Color(0.8, 0.46, 0.16)
		g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.42, 0), Vector3(0.13, -0.2, 0), Vector3(0.12, 0.05, 0), Vector3(0.0, 0.34, 0)]), 5), KitMesh.xf(o))
		_repaint(g, 3 * 12, Color(0.88, 0.66, 0.36), 0.6)
	return g


## The last kit part's corners, in one colour (kit parts carry wear, not colour).
static func _repaint(g: RefCounted, count: int, tone: Color, sway: float) -> void:
	for i: int in range(maxi(0, g.c.size() - count), g.c.size()):
		g.c[i] = tone.darkened(0.25 * (1.0 - clampf(g.n[i].y * 0.5 + 0.5, 0.0, 1.0)))
		g.uv[i] = Vector2(sway, 0.6)


## A young palm: a fountain of fronds from the earth, about 2 m high.
static func young(seed_v: int, low: bool) -> RefCounted:
	var rng := _rng(seed_v)
	var g: RefCounted = Geo.new()
	var kinds: Array = [frond(1.9, 1.2, 1.1, 5 if low else 8, 0.42, Color(0.38, 0.58, 0.26), Color(0.56, 0.66, 0.3), rng), frond(1.8, 0.75, 1.5, 5 if low else 8, 0.42, Color(0.35, 0.55, 0.25), Color(0.5, 0.6, 0.27), rng)]
	for i: int in 8:
		g.add(kinds[0 if i < 3 else 1], Transform3D(Basis(Vector3.UP, i * GOLDEN) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.05)), Vector3(0, 0.05, 0)))
	return g


## Banana: a soft trunk and broad paddles, about 3.4 m.
static func banana(low: bool) -> RefCounted:
	var rng := _rng(5)
	var g: RefCounted = Geo.new()
	var top: Vector3 = _trunk(g, 1.5, 0.12, 0.13, 0.085, 3, 7)
	for i: int in g.c.size():
		g.c[i] = Color(0.5, 0.52, 0.27) * (0.8 + 0.3 * g.v[i].y / 1.5)
	for i: int in 7:
		var el: float = lerpf(1.35, 0.5, i / 6.0)
		var d: Vector3 = _turn(i * GOLDEN) * cos(el) + Vector3.UP * sin(el)
		var stem: Vector3 = top + d * 0.45
		g.blade(top - Vector3(0, 0.25, 0), d, 0.75, 0.07, 0.0, 1, Color(0.5, 0.58, 0.27), Color(0.5, 0.6, 0.27), 0.3, 0.3)
		g.blade(stem, d, rng.randf_range(1.6, 2.1), rng.randf_range(0.5, 0.62), lerpf(0.8, 1.7, i / 6.0), 3 if low else 5, Color(0.34, 0.55, 0.22), Color(0.56, 0.7, 0.32), 1.0, 0.45, 0.16)
	return g


static func fern(low: bool) -> RefCounted:
	var rng := _rng(9)
	var g: RefCounted = Geo.new()
	var f: RefCounted = frond(0.95, 0.85, 1.6, 3 if low else 5, 0.27, Color(0.31, 0.51, 0.21), Color(0.55, 0.69, 0.32), rng)
	for i: int in 7:
		g.add(f, Transform3D(Basis(Vector3.UP, i * GOLDEN) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.25)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.75, 1.1)), Vector3(0, 0.02, 0)))
	return g


static func agave(low: bool) -> RefCounted:
	var rng := _rng(3)
	var g: RefCounted = Geo.new()
	for i: int in (12 if low else 17):
		var el: float = lerpf(1.35, 0.22, float(i) / 17.0)
		var d: Vector3 = _turn(i * GOLDEN) * cos(el) + Vector3.UP * sin(el)
		g.blade(_turn(i * GOLDEN) * 0.04, d, rng.randf_range(0.62, 0.78), 0.17, -0.12, 2, Color(0.47, 0.62, 0.53), Color(0.69, 0.79, 0.65), 0.05, 0.7, 0.45)
	return g


## A round leafy plant, half a metre across.
static func bush(low: bool) -> RefCounted:
	var rng := _rng(12)
	var g: RefCounted = Geo.new()
	var n: int = 22 if low else 34
	for i: int in n:
		var f: float = (i + 0.5) / n
		var y: float = 1.0 - f * 0.95
		var o: Vector3 = (_turn(i * GOLDEN) * sqrt(1.0 - y * y) + Vector3(0, y, 0)).normalized()
		var d: Vector3 = (o + _turn(i * GOLDEN + 0.8) * 0.55 + Vector3(0, 0.1, 0)).normalized()
		var side: Vector3 = d.cross(o).normalized()
		var tone: Color = Color(0.28, 0.46, 0.19).lerp(Color(0.52, 0.69, 0.31), clampf(y * 0.7 + rng.randf_range(-0.1, 0.35), 0.0, 1.0))
		g.leaf(o * Vector3(0.17, 0.2, 0.17) * rng.randf_range(0.7, 1.1) + Vector3(0, 0.1, 0), d, side, rng.randf_range(0.22, 0.32), 0.15, tone, o, 0.4, 0.2, 0.5)
	return g


## A clump of flowers. White heads take the plant's own tint; the leaves are green whatever it is.
static func flowers(low: bool) -> RefCounted:
	var rng := _rng(21)
	var g: RefCounted = Geo.new()
	for i: int in 9:
		var d: Vector3 = (_turn(i * GOLDEN) + Vector3(0, rng.randf_range(0.5, 1.6), 0)).normalized()
		g.leaf(Vector3.ZERO, d, _turn(i * GOLDEN + PI * 0.5), rng.randf_range(0.24, 0.38), 0.09, Color(0.36, 0.55, 0.25), d, 0.3)
	for i: int in (6 if low else 8):
		var top: Vector3 = _turn(i * GOLDEN) * 0.25 * sqrt(i / 8.0) + Vector3(0, rng.randf_range(0.34, 0.56), 0)
		g.leaf(top * Vector3(0.4, 0, 0.4), (top * Vector3(0.6, 1, 0.6)).normalized(), Vector3.RIGHT, top.y * 1.02, 0.016, Color(0.4, 0.55, 0.25), Vector3.UP, 0.5)
		var petals: int = 4
		for q: int in petals:
			var a: float = TAU * q / petals + i
			var pd: Vector3 = (_turn(a) + Vector3(0, 0.42, 0)).normalized()
			g.leaf(top, pd, _turn(a + PI * 0.5), 0.1, 0.11, Color(0.98, 0.98, 0.98), Vector3.UP, 0.6, 0.15, 0.6)
	return g


## Papyrus: stems with a mop of threads, for the water's edge.
static func reeds(low: bool) -> RefCounted:
	var rng := _rng(31)
	var g: RefCounted = Geo.new()
	for i: int in (6 if low else 9):
		var o: Vector3 = _turn(i * GOLDEN) * 0.2 * sqrt(i / 9.0)
		var top: Vector3 = o * 2.4 + Vector3(0, rng.randf_range(0.9, 1.65), 0)
		g.leaf(o, (top - o).normalized(), Vector3.RIGHT, o.distance_to(top), 0.025, Color(0.36, 0.5, 0.2), Vector3.UP, 0.7, 0.4)
		for q: int in (6 if low else 8):
			var a: float = q * GOLDEN
			var d: Vector3 = (_turn(a) + Vector3(0, rng.randf_range(-0.25, 0.9), 0)).normalized()
			g.leaf(top, d, _turn(a + PI * 0.5), rng.randf_range(0.2, 0.3), 0.036, Color(0.5, 0.67, 0.3), Vector3.UP, 1.0, 0.1, 0.4)
	return g


## Water lilies: pads on the pool, a flower among them.
static func lilies() -> RefCounted:
	var g: RefCounted = Geo.new()
	var rng := _rng(41)
	for i: int in 7:
		var o: Vector3 = _turn(i * GOLDEN) * 0.32 * sqrt(float(i))
		var r: float = rng.randf_range(0.14, 0.22)
		var base: int = g.v.size()
		var a0: float = rng.randf() * TAU
		g.v.append(o)
		g.n.append(Vector3.UP)
		g.c.append(Color(0.45, 0.6, 0.27))
		g.uv.append(Vector2.ZERO)
		g.uv2.append(Vector2.ZERO)
		for s: int in 11:
			var a: float = a0 + 5.7 * s / 10.0
			g.v.append(o + _turn(a) * r + Vector3(0, 0.012, 0))
			g.n.append((Vector3.UP + _turn(a) * 0.15).normalized())
			g.c.append(Color(0.24, 0.42, 0.17).lerp(Color(0.5, 0.4, 0.22), 0.25 if s % 3 == 0 else 0.0))
			g.uv.append(Vector2.ZERO)
			g.uv2.append(Vector2.ZERO)
			if s > 0:
				g.idx.append_array([base, base + s, base + s + 1])
	for i: int in 14:
		var el: float = 0.5 if i < 8 else 1.05
		var d: Vector3 = _turn(i * GOLDEN) * cos(el) + Vector3.UP * sin(el)
		g.leaf(Vector3(0.12, 0.02, 0.16), d, _turn(i * GOLDEN + PI * 0.5), 0.13, 0.055, Color(0.97, 0.9, 0.88), Vector3.UP, 0.0, 0.3)
	return g


## Low grassy tuft and seedling.
static func tuft(low: bool) -> RefCounted:
	var rng := _rng(51)
	var g: RefCounted = Geo.new()
	for i: int in (9 if low else 15):
		var el: float = rng.randf_range(0.6, 1.4)
		var d: Vector3 = _turn(i * GOLDEN) * cos(el) + Vector3.UP * sin(el)
		g.leaf(_turn(i * GOLDEN) * 0.03, d, _turn(i * GOLDEN + PI * 0.5), rng.randf_range(0.2, 0.42), 0.05, Color(0.42, 0.6, 0.27), d, 0.5)
	return g


static func _vine_tone(rng: RandomNumberGenerator, bloom: bool) -> Color:
	return Color(0.93, 0.5, 0.62).lerp(Color(0.99, 0.76, 0.74), rng.randf()) if bloom else Color(0.28, 0.47, 0.2).lerp(Color(0.5, 0.67, 0.3), rng.randf())


## A climber on a half arch: leaves up the column and along the beam, blossom at the top.
static func climber(low: bool) -> RefCounted:
	var rng := _rng(61)
	var g: RefCounted = Geo.new()
	var n: int = 80 if low else 124
	for i: int in n:
		var f: float = float(i) / n
		var y: float = 0.4 + 6.9 * pow(f, 0.95)
		var a: float = i * GOLDEN + rng.randf_range(-0.9, 0.9)
		var o: Vector3 = _turn(a)
		var spread: float = 0.12 + 0.2 * smoothstep(0.55, 1.0, f) + 0.07 * sin(y * 2.6) + rng.randf_range(0.0, 0.06)
		var at := Vector3(Frame.R_NAVE - 0.1, y, 0) + o * spread
		if f > 0.7:  # over the bracket and out along the beam
			at += Vector3(0, 0, rng.randf_range(-1.1, 1.1)) * smoothstep(0.7, 0.92, f)
		var d: Vector3 = (o * 0.6 + Vector3(0, rng.randf_range(-0.8, 0.15), 0) + _turn(a + rng.randf_range(-1.8, 1.8)) * 0.7).normalized()
		var bloom: bool = f > 0.62 and rng.randf() < 0.4
		g.leaf(at, d, d.cross(o).normalized(), rng.randf_range(0.22, 0.32), 0.21, _vine_tone(rng, bloom), o, 0.35, 0.2, 0.5)
	return g


## Green up the outside of the house: from the ground over the wall and a rib of the aisle's roof, thick below,
## fraying out above. Stands at uf(k).
static func ivy(low: bool) -> RefCounted:
	var rng := _rng(67)
	var g: RefCounted = Geo.new()
	var line := PackedVector2Array([Vector2(13.0, -1.0), Vector2(13.0, 1.15), Vector2(Frame.R_OUT + 0.1, 1.3), Vector2(Frame.R_OUT + 0.1, 2.4)])
	line.append_array(Frame.aisle(9).slice(2))
	var total: float = 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var n: int = 100 if low else 210
	for i: int in n:
		var f: float = pow((i + rng.randf()) / n, 1.15)
		var want: float = f * total * 0.86
		var j: int = 0
		while j < line.size() - 2 and want > line[j].distance_to(line[j + 1]):
			want -= line[j].distance_to(line[j + 1])
			j += 1
		var dir: Vector2 = (line[j + 1] - line[j]).normalized()
		var p: Vector2 = line[j] + dir * want
		var o := Vector3(dir.y, -dir.x, 0)
		var wide: float = lerpf(1.05, 0.22, pow(f, 0.7)) * (0.75 + 0.25 * sin(f * 21.0))
		var z: float = rng.randf_range(-1.0, 1.0) * wide + 0.25 * sin(f * 9.0)
		var at := Vector3(p.x, p.y, z) + o * rng.randf_range(0.06, 0.2)
		var d: Vector3 = (o * 0.4 + Vector3(0, -0.6, 0) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.9, 0.9))).normalized()
		g.leaf(at, d, d.cross(o).normalized(), rng.randf_range(0.3, 0.46), 0.32, _vine_tone(rng, f > 0.3 and rng.randf() < 0.22), o, 0.25, 0.2, 0.5)
	return g


## Blossom over the arch of the door: thick on one side, thinning out down the other.
static func door_vine(low: bool) -> RefCounted:
	var rng := _rng(63)
	var g: RefCounted = Geo.new()
	var n: int = 260 if low else 480
	for i: int in n:
		var f: float = pow(rng.randf(), 1.35)      # 0 the foot on the right, 1 half way down the left
		var s: float = lerpf(-4.2, 11.6, f)        # metres along the arch from its spring
		var wide: float = lerpf(0.42, 0.14, smoothstep(0.35, 1.0, f)) * (0.75 + 0.25 * sin(s * 2.3))
		var across: float = rng.randf_range(-1.0, 1.0) * wide
		var p: Vector3
		var o: Vector3
		if s < 0.0:
			o = Vector3.RIGHT
			p = Vector3(2.92 + across, Frame.SPRING + s, 0)
		else:
			var a: float = s / 2.95
			o = Vector3(cos(a), sin(a), 0) if a < PI else Vector3.LEFT
			p = (Vector3(0, Frame.SPRING, 0) if a < PI else Vector3(0, Frame.SPRING - (a - PI) * 2.95, 0)) + o * (2.98 + across)
		var bulge: float = sqrt(maxf(0.0, 1.0 - pow(across / maxf(wide, 0.01), 2.0))) * wide * 0.8
		p.z = 15.4 + bulge * rng.randf_range(0.5, 1.0) - maxf(across, 0.0) * 0.5
		var out: Vector3 = (Vector3(0, 0, 1) + o * across * 2.2).normalized()
		var d: Vector3 = (out * 0.45 + Vector3(rng.randf_range(-0.8, 0.8), -0.7, 0)).normalized()
		var bloom: bool = rng.randf() < 0.5 * smoothstep(-2.0, 1.5, s) and sin(s * 3.1 + across * 6.0) > -0.35
		g.leaf(p, d, d.cross(out).normalized(), rng.randf_range(0.2, 0.33), 0.23, _vine_tone(rng, bloom), out, 0.3, 0.2, 0.5)
	return g


## A hanging bowl of trailing green; origin at its hook.
static func basket(low: bool) -> RefCounted:
	var rng := _rng(71)
	var g: RefCounted = Geo.new()
	for i: int in 3:
		var d: Vector3 = _turn(TAU * i / 3.0)
		g.leaf(Vector3.ZERO, (d * 0.24 + Vector3(0, -0.9, 0)).normalized(), _turn(TAU * i / 3.0 + 1.57), 0.93, 0.014, Color(0.3, 0.27, 0.23), d, 0.0, 0.0)
	var from: int = g.c.size()
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, -1.16, 0), Vector3(0.24, -1.0, 0), Vector3(0.27, -0.88, 0)]), 7), Transform3D.IDENTITY)
	_repaint(g, g.c.size() - from, Color(0.62, 0.42, 0.28), 0.0)
	for i: int in (9 if low else 12):  # trailing strands, leaf over leaf
		var o: Vector3 = _turn(i * GOLDEN)
		var ln: int = rng.randi_range(3, 8)
		var p: Vector3 = o * 0.24 + Vector3(0, -0.8, 0)
		for j: int in ln:
			var d: Vector3 = (o * 0.45 + _turn(i * GOLDEN + (1.4 if j % 2 == 0 else -1.4)) * 0.45 + Vector3(0, -0.85, 0)).normalized()
			g.leaf(p, d, d.cross(o).normalized(), 0.22, 0.14, Color(0.33, 0.52, 0.23).lerp(Color(0.58, 0.73, 0.36), rng.randf()), o, 0.2 + 0.1 * j, 0.2, 0.45)
			p += Vector3(o.x * 0.05 / (1 + j), -0.125, o.z * 0.05 / (1 + j))
	for i: int in 16:
		var o: Vector3 = _turn(i * GOLDEN)
		var d: Vector3 = (o * 0.7 + Vector3(0, rng.randf_range(0.3, 1.2), 0)).normalized()
		g.leaf(o * 0.08 + Vector3(0, -0.88, 0), d, _turn(i * GOLDEN + 1.57), rng.randf_range(0.24, 0.38), 0.13, Color(0.38, 0.58, 0.26).lerp(Color(0.58, 0.73, 0.36), rng.randf()), d, 0.3, 0.2)
	return g


static func butterfly() -> RefCounted:
	var g: RefCounted = Geo.new()
	for s: float in [-1.0, 1.0]:
		var base: int = g.v.size()
		for p: Vector3 in [Vector3(0.0, 0, 0.05), Vector3(s * 0.13, 0, 0.11), Vector3(s * 0.12, 0, 0.0), Vector3(s * 0.08, 0, -0.09), Vector3(0.0, 0, -0.05)]:
			g.v.append(p + Vector3(s * 0.002, 0, 0))
			g.n.append(Vector3.UP)
			g.c.append(Color.WHITE)
			g.uv.append(Vector2(clampf(absf(p.x) / 0.13, 0.0, 1.0), 0))
			g.uv2.append(Vector2.ZERO)
		g.idx.append_array([base, base + 1, base + 2, base, base + 2, base + 4, base + 4, base + 2, base + 3])
	return g
