extends RefCounted
## [late works] What grows in the Hanging Gardens, beside the ferns, bushes and reeds it shares with the Palm
## House: the green that tumbles over the edges, trees for the roof, climbers on the columns. One small mesh each,
## drawn many times, colours in the corners, sway in UV.x (hanging_gardens_leaf.gdshader).

const Geo := preload("res://planet/late/ochre/palm_house_geo.gd")
const GOLDEN := 2.399963


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


static func _turn(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## Marks the last leaf as a head of blossom.
static func _blossom(g: RefCounted, from: int) -> void:
	for i: int in range(from, g.v.size()):
		g.uv[i] = Vector2(g.uv[i].x, 0.5)


## Green tumbling over an edge towards +Z, 1.7 m wide: a cushion on top, strands of leaves down the front.
## `drop` is the longest strand; `bloom` the share of blossom.
static func drape(drop: float, bloom: float, seed_v: int, low: bool) -> RefCounted:
	var rng := _rng(seed_v)
	var g: RefCounted = Geo.new()
	var n: int = 4 if low else 6
	for i: int in n:
		var x: float = lerpf(-0.8, 0.8, (i + rng.randf_range(0.2, 0.8)) / n)
		var long: float = drop * (0.45 + 0.55 * absf(sin(i * 2.4 + seed_v))) * rng.randf_range(0.85, 1.05)
		var step: float = 0.38 if low else 0.29
		var k: int = 0
		var p := Vector3(x, 0.12, -0.25)
		var gone: float = 0.0
		while gone < long + 0.5:
			var t: float = clampf(gone / long, 0.0, 1.0)
			var side: float = 1.0 if k % 2 == 0 else -1.0
			var out := Vector3(rng.randf_range(-0.3, 0.3), 0.35, 1.0).normalized()
			var d := Vector3(side * rng.randf_range(0.35, 0.95), -0.75 if gone > 0.4 else 0.25, rng.randf_range(0.1, 0.6)).normalized()
			var tone: Color = Color(0.24, 0.42, 0.17).lerp(Color(0.5, 0.68, 0.28), clampf(rng.randf() * 0.7 + 0.35 * (1.0 - t), 0.0, 1.0))
			var from: int = g.v.size()
			var size: float = lerpf(0.56, 0.34, t) * rng.randf_range(0.85, 1.2)
			var head: bool = rng.randf() < bloom
			if head:
				tone = Color(0.86, 0.3, 0.05).lerp(Color(0.96, 0.5, 0.08), rng.randf())
			g.leaf(p, d, d.cross(out).normalized(), size, size * 0.7, tone, out, 0.15 + 0.6 * t, 0.2, 0.45)
			if head:
				_blossom(g, from)
			p += (Vector3(0, 0.03, 0.2) if p.z < 0.12 else Vector3(rng.randf_range(-0.05, 0.05), -step, rng.randf_range(-0.015, 0.02)))
			gone += step
			k += 1
	return g


## A tree with an open round crown, about 4.6 m: leaves pale enough to take the tint of each tree.
static func tree(low: bool) -> RefCounted:
	var rng := _rng(8)
	var g: RefCounted = Geo.new()
	var bark := Color(0.56, 0.46, 0.39)
	var limb := func(a: Vector3, b: Vector3, r: float) -> void:
		var from: int = g.v.size()
		g.prim(KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(r * 0.62, a.distance_to(b), 0)]), 6), KitMesh.look_y(a, b - a))
		for i: int in range(from, g.v.size()):
			g.c[i] = bark.darkened(0.2 * float(i % 3))
			g.uv[i] = Vector2(0, 1)
	var fork := Vector3(0.12, 1.5, 0.05)
	limb.call(Vector3.ZERO, fork, 0.17)
	var blobs: Array = []
	for i: int in 5:
		var d: Vector3 = (_turn(i * TAU / 5.0 + 0.4) * rng.randf_range(0.8, 1.15) + Vector3(0, rng.randf_range(0.9, 1.5), 0))
		limb.call(fork, fork + d, 0.095)
		blobs.append([fork + d * 1.12 + Vector3(0, 0.15, 0), rng.randf_range(0.78, 1.0)])
	limb.call(fork, fork + Vector3(-0.1, 1.9, 0.1), 0.1)
	blobs.append([fork + Vector3(-0.1, 2.15, 0.1), 1.05])
	blobs.append([fork + Vector3(0.45, 1.35, 0.55), 0.8])
	var n: int = 34 if low else 66
	for b: Array in blobs:
		for i: int in n:
			var y: float = 1.0 - (i + 0.5) / n * 1.75
			var o: Vector3 = (_turn(i * GOLDEN) * sqrt(maxf(0.0, 1.0 - y * y)) + Vector3(0, y, 0)).normalized()
			var d: Vector3 = (o * 0.5 + _turn(i * GOLDEN + 1.3) * 0.8 + Vector3(0, rng.randf_range(-0.5, 0.2), 0)).normalized()
			var up: float = clampf(((b[0] as Vector3).y + y * float(b[1]) - 2.0) / 2.8, 0.0, 1.0)
			var tone: Color = Color(0.36, 0.37, 0.33).lerp(Color(0.85, 0.86, 0.8), clampf(up * 0.6 + 0.3 * y + rng.randf_range(0.0, 0.3), 0.0, 1.0))
			var size: float = rng.randf_range(0.34, 0.5) * (1.35 if low else 1.0)
			g.leaf((b[0] as Vector3) + o * Vector3(1.0, 0.78, 1.0) * float(b[1]) * rng.randf_range(0.72, 1.02), d, d.cross(o).normalized(), size, size * 0.62, tone, o, 0.45, 0.2, 0.5)
	return g


## A climber round a column 0.98 by 0.85 m, 7 m up, thinning out.
static func climber(low: bool) -> RefCounted:
	var rng := _rng(66)
	var g: RefCounted = Geo.new()
	var n: int = 60 if low else 120
	for i: int in n:
		var f: float = float(i) / n
		var y: float = 0.5 + 6.8 * pow(f, 1.25)
		var a: float = y * 0.9 + rng.randf_range(-1.7, 1.7) * (1.0 - 0.55 * f)
		var o: Vector3 = _turn(a)
		var k: float = 1.0 / maxf(absf(o.x) / 0.53, absf(o.z) / 0.47)
		var d: Vector3 = (o * 0.4 + Vector3(0, rng.randf_range(-1.0, 0.1), 0) + _turn(a + PI * 0.5) * rng.randf_range(-0.8, 0.8)).normalized()
		var tone: Color = Color(0.24, 0.42, 0.17).lerp(Color(0.48, 0.64, 0.27), rng.randf())
		var head: bool = rng.randf() < 0.14
		var from: int = g.v.size()
		if head:
			tone = Color(0.92, 0.38, 0.07)
		elif rng.randf() < 0.2:
			tone = Color(0.55, 0.17, 0.1)
		g.leaf(o * k * rng.randf_range(1.0, 1.12) + Vector3(0, y, 0), d, d.cross(o).normalized(), rng.randf_range(0.36, 0.54), 0.34, tone, o, 0.25, 0.2, 0.5)
		if head:
			_blossom(g, from)
	return g


## A tall ember-coloured spire: leaves at the foot, blossom up the stem.
static func spire(low: bool) -> RefCounted:
	var rng := _rng(77)
	var g: RefCounted = Geo.new()
	for i: int in 7:
		var d: Vector3 = (_turn(i * GOLDEN) + Vector3(0, rng.randf_range(0.5, 1.5), 0)).normalized()
		g.leaf(Vector3.ZERO, d, _turn(i * GOLDEN + PI * 0.5), rng.randf_range(0.4, 0.62), 0.1, Color(0.24, 0.4, 0.18), d, 0.3)
	for s: int in 3:
		var foot: Vector3 = _turn(s * GOLDEN) * 0.16 * minf(s, 1.0)
		var top: Vector3 = foot * 1.8 + Vector3(0, [1.15, 0.9, 0.98, 0.76][s], 0)
		g.leaf(foot, (top - foot).normalized(), Vector3.RIGHT, foot.distance_to(top), 0.022, Color(0.3, 0.42, 0.2), Vector3.UP, 0.5)
		for i: int in (6 if low else 9):
			var f: float = i / 9.0 if not low else i / 6.0
			var o: Vector3 = _turn(i * GOLDEN)
			var d: Vector3 = (o + Vector3(0, 0.5, 0)).normalized()
			g.leaf(foot.lerp(top, lerpf(0.42, 1.0, f)), d, _turn(i * GOLDEN + PI * 0.5), lerpf(0.2, 0.09, f), 0.12, Color(0.9, 0.3, 0.06).lerp(Color(1.0, 0.66, 0.2), f), o, 0.5, 0.2, 0.6)
	return g


## A round leafy shrub with big leaves, half a metre across.
static func shrub(low: bool) -> RefCounted:
	var rng := _rng(12)
	var g: RefCounted = Geo.new()
	var n: int = 14 if low else 20
	for i: int in n:
		var f: float = (i + 0.5) / n
		var y: float = 1.0 - f * 0.95
		var o: Vector3 = (_turn(i * GOLDEN) * sqrt(1.0 - y * y) + Vector3(0, y, 0)).normalized()
		var d: Vector3 = (o + _turn(i * GOLDEN + 0.8) * 0.6 + Vector3(0, 0.1, 0)).normalized()
		var tone: Color = Color(0.36, 0.56, 0.25).lerp(Color(0.66, 0.84, 0.42), clampf(y * 0.7 + rng.randf_range(-0.1, 0.35), 0.0, 1.0))
		g.leaf(o * Vector3(0.17, 0.2, 0.17) * rng.randf_range(0.7, 1.1) + Vector3(0, 0.1, 0), d, d.cross(o).normalized(), rng.randf_range(0.34, 0.46), 0.27, tone, o, 0.4, 0.2, 0.5)
	return g
