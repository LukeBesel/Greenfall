extends RefCounted
## [tw-finish] The living things of Tidewell's finish set (finish_set.gd), built in code: corals, sponges,
## grass, kelp, the mangroves, a fish and a sea turtle, and the ground they stand on. Every builder here
## returns plain surface arrays, so finish_film.gd can build them on a worker while the game plays on;
## to_mesh() makes the mesh of them afterwards.
## Plants (finish_life.gdshader): COLOR = tip, shade, pattern (0 plain, 0.5 polyps, 1 folds), sway;
## CUSTOM0 = a leaf's stalk end, 1 for a leaf. Animals (finish_beast.gdshader): COLOR = colour (sRGB),
## UV = coat share, gloss; CUSTOM0 = pivot, part (the fauna's rig, fauna/fauna_mesh.gd).


## A growing surface. Normals are worked out at the end from the triangles, smooth over shared points.
class Shape:
	extends RefCounted
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var cu := PackedFloat32Array()
	var idx := PackedInt32Array()
	var cust := Color(0, 0, 0, 0)
	var coat := Vector2.ZERO

	func put(p: Vector3, col: Color) -> int:
		v.append(p)
		c.append(col)
		uv.append(coat)
		cu.append(cust.r)
		cu.append(cust.g)
		cu.append(cust.b)
		cu.append(cust.a)
		return v.size() - 1

	## A sheet of nu x nv points: at(u, v) -> [position, colour], u and v 0..1. ring: u closes on itself.
	func sheet(nu: int, nv: int, at: Callable, ring: bool = false) -> void:
		var base: int = v.size()
		for j: int in nv:
			for i: int in nu:
				var got: Array = at.call(float(i) / (nu if ring else nu - 1), float(j) / (nv - 1))
				put(got[0], got[1])
		for j: int in nv - 1:
			for i: int in (nu if ring else nu - 1):
				var a: int = base + j * nu + i
				var b: int = base + j * nu + (i + 1) % nu
				quad(a, b, b + nu, a + nu)

	func quad(a: int, b: int, d: int, e: int) -> void:
		for k: int in [a, b, d, a, d, e]:
			idx.append(k)

	## A round limb along points, a radius and a colour at each; its end is closed with a rounded cap.
	func limb(pts: PackedVector3Array, radii: PackedFloat32Array, cols: PackedColorArray, sides: int) -> void:
		var n: int = pts.size()
		var side := Vector3.ZERO
		var base: int = v.size()
		for i: int in n:
			var dir: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.FORWARD).normalized()
			side = side.slide(dir).normalized()
			var up: Vector3 = side.cross(dir)
			for s: int in sides:
				var a: float = TAU * s / sides
				put(pts[i] + (side * cos(a) + up * sin(a)) * radii[i], cols[i])
			if i > 0:
				for s: int in sides:
					var p: int = base + (i - 1) * sides
					quad(p + s, p + sides + s, p + sides + (s + 1) % sides, p + (s + 1) % sides)
		var tip: int = put(pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * radii[n - 1] * 0.7, cols[n - 1])
		var last: int = base + (n - 1) * sides
		for s: int in sides:
			for k: int in [last + s, tip, last + (s + 1) % sides]:
				idx.append(k)

	## A strip (a blade, a frond) along points: half its width at each, laid across `across`.
	func strip(pts: PackedVector3Array, half: PackedFloat32Array, cols: PackedColorArray, across: Vector3, fold: float = 0.0) -> void:
		var base: int = v.size()
		for i: int in pts.size():
			var dir: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side: Vector3 = across.slide(dir).normalized()
			var lift: Vector3 = side.cross(dir) * half[i] * fold
			put(pts[i] - side * half[i] + lift, cols[i])
			put(pts[i], cols[i])
			put(pts[i] + side * half[i] + lift, cols[i])
			if i > 0:
				var q: int = base + (i - 1) * 3
				quad(q, q + 1, q + 4, q + 3)
				quad(q + 1, q + 2, q + 5, q + 4)

	func done() -> Array:
		var n := PackedVector3Array()
		n.resize(v.size())
		for t: int in range(0, idx.size(), 3):
			var a: Vector3 = v[idx[t]]
			var f: Vector3 = (v[idx[t + 2]] - a).cross(v[idx[t + 1]] - a)
			for k: int in 3:
				n[idx[t + k]] += f
		for i: int in n.size():
			n[i] = n[i].normalized() if n[i].length_squared() > 1e-16 else Vector3.UP
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_COLOR] = c
		out[Mesh.ARRAY_TEX_UV] = uv
		out[Mesh.ARRAY_CUSTOM0] = cu
		out[Mesh.ARRAY_INDEX] = idx
		return out


static func to_mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


static func _any(r: RandomNumberGenerator) -> Vector3:
	return Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))


## Everything the reef and the quay are planted with, by name (one call, for the worker).
static func all(low: bool) -> Dictionary:
	return {
		"staghorn": staghorn(11, 4), "staghorn2": staghorn(29, 4), "table": table(5), "brain": brain(7),
		"fan": fan(3), "sponge": sponge(9), "fingers": fingers(4, 26 if low else 44), "grass": grass(8), "kelp": kelp(6),
		"rock": rock(2, 0.5), "rock2": rock(17, 0.35), "mangrove": mangrove(21, 1000 if low else 2300), "mangrove2": mangrove(58, 1000 if low else 2300), "wood": mangrove(58, 260, 2.6),
		"sapling": sapling(5), "fish": fish(), "turtle": turtle(),
	}


# --- Under the water --------------------------------------------------------------------------

## Branching coral, about 1 m across.
static func staghorn(seed_: int, levels: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	var stack: Array = []
	for k: int in 6:
		var a: float = TAU * k / 6.0 + r.randf() * 0.5
		stack.append([Vector3(cos(a), 0, sin(a)) * 0.05, (Vector3(cos(a), r.randf_range(0.9, 1.9), sin(a))).normalized(), 0.30, 0.058, levels])
	while not stack.is_empty():
		var b: Array = stack.pop_back()
		var at: Vector3 = b[0]
		var dir: Vector3 = b[1]
		var len_m: float = b[2]
		var rad: float = b[3]
		var left: int = b[4]
		var pts := PackedVector3Array([at])
		var radii := PackedFloat32Array([rad])
		var t0: float = 1.0 - float(left) / levels
		var cols := PackedColorArray([Color(t0 * 0.55, 0.45 + 0.55 * t0, 0.5, 0.0)])
		for i: int in 3:
			dir = (dir + _any(r) * 0.22 + Vector3.UP * 0.16).normalized()
			at += dir * len_m / 3.0
			pts.append(at)
			radii.append(rad * lerpf(1.0, 0.66, (i + 1) / 3.0) * r.randf_range(0.93, 1.1))
			var t: float = t0 + (i + 1) / 3.0 / levels
			cols.append(Color((t * 0.55 if left > 1 else lerpf(0.4, 1.0, (i + 1) / 3.0)), 0.45 + 0.55 * t, 0.5, 0.0))
		s.limb(pts, radii, cols, 6)
		if left > 1:
			for k: int in (3 if r.randf() < 0.42 else 2):
				var d2: Vector3 = (dir + _any(r) * 0.85 + Vector3.UP * 0.12).normalized()
				stack.append([at, d2, len_m * r.randf_range(0.62, 0.86), rad * 0.68, left - 1])
	return s.done()


## A table coral: a plate with a lobed rim on a foot, about 2 m across.
static func table(seed_: int) -> Array:
	var s := Shape.new()
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 1.3
	var rim := func(a: float) -> float: return 1.0 + 0.16 * sin(a * 3.0 + 1.0) + 0.09 * sin(a * 7.0) + 0.05 * sin(a * 13.0 + 2.0)
	# Over the top, round the rim and back under to the foot.
	s.sheet(40, 15, func(u: float, w: float) -> Array:
		var a: float = u * TAU
		var top: bool = w < 0.55
		var q: float = w / 0.55 if top else 1.0 - (w - 0.55) / 0.45
		var rr: float = maxf(q, 0.02 if top else 0.13) * (rim.call(a) as float if q > 0.3 else 1.0)
		var y: float = 0.62 + 0.10 * q * q + 0.035 * nz.get_noise_2d(cos(a) * rr * 3.0, sin(a) * rr * 3.0) * (1.0 if top else 0.0)
		if not top:
			y -= 0.045 + 0.60 * pow(1.0 - q, 2.6)
		return [Vector3(cos(a) * rr, y, sin(a) * rr), Color(smoothstep(0.86, 1.0, q) * 0.9, (0.75 + 0.25 * q) if top else 0.32, 0.5, 0.0)], true)
	return s.done()


## A brain coral: a low round head, folded by its material.
static func brain(seed_: int) -> Array:
	var s := Shape.new()
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.9
	s.sheet(30, 15, func(u: float, w: float) -> Array:
		var a: float = u * TAU
		var e: float = lerpf(-0.35, PI * 0.5, w)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var p: Vector3 = d * (0.5 + 0.07 * nz.get_noise_3dv(d * 1.6)) * Vector3(1.0, 0.78, 1.0)
		return [p + Vector3(0, 0.1, 0), Color(0.10 * w, 0.35 + 0.65 * w, 1.0, 0.0)], true)
	return s.done()


## A sea fan: one flat, fine lattice, about 1.3 m high, rocking a little in the swell.
static func fan(seed_: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	var stack: Array = [[Vector3.ZERO, PI * 0.5, 0.26, 0.034, 7]]
	while not stack.is_empty():
		var b: Array = stack.pop_back()
		var at: Vector3 = b[0]
		var a: float = b[1]
		var pts := PackedVector3Array([at])
		var radii := PackedFloat32Array([b[3]])
		var cols := PackedColorArray([Color(0.0, 0.7, 0.0, at.y * 0.10)])
		for i: int in 2:
			a += r.randf_range(-0.12, 0.12)
			at += Vector3(cos(a), sin(a), r.randf_range(-0.05, 0.05)) * float(b[2]) * 0.5
			pts.append(at)
			radii.append(float(b[3]) * (0.9 if i == 0 else 0.76))
			cols.append(Color(clampf(1.0 - int(b[4]) / 4.0, 0.0, 0.6), 0.8 + 0.2 * r.randf(), 0.0, at.y * 0.10))
		s.limb(pts, radii, cols, 4)
		if int(b[4]) > 1:
			for side: float in ([-1.0, 1.0] if int(b[4]) < 7 else [-1.0, 0.1, 1.1]):
				stack.append([at, clampf(a + side * r.randf_range(0.22, 0.46), 0.05, PI - 0.05), float(b[2]) * r.randf_range(0.78, 0.94), maxf(float(b[3]) * 0.74, 0.0065), int(b[4]) - 1])
	return s.done()


## A cluster of tube sponges, open at the top.
static func sponge(seed_: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	for k: int in 7:
		var a: float = TAU * k / 7.0 + r.randf()
		var foot := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else r.randf_range(0.14, 0.24))
		var lean := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.06, 0.26)
		var h: float = r.randf_range(0.42, 1.0) * (1.15 if k == 0 else 0.9)
		var rad: float = r.randf_range(0.07, 0.105)
		s.sheet(12, 12, func(u: float, w: float) -> Array:
			var b: float = u * TAU
			var outside: bool = w < 0.7
			var y: float = w / 0.7 if outside else 1.0 - (w - 0.7) / 0.3 * 0.45
			var q: float = rad * (0.75 + 0.45 * y + 0.06 * sin(y * 17.0)) * (1.0 if outside else 0.66)
			return [foot + lean * y * y + Vector3(cos(b) * q, y * h, sin(b) * q), Color(smoothstep(0.85, 1.0, y) * 0.75 if outside else 0.0, (0.4 + 0.6 * y) if outside else 0.16, 0.5, 0.0)], true)
	return s.done()


## An anemone: a crown of soft fingers with pale ends.
static func fingers(seed_: int, n: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	for k: int in n:
		var a: float = k * 2.39996
		var q: float = sqrt((k + 0.5) / n)
		var out := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var cols := PackedColorArray()
		var h: float = r.randf_range(0.26, 0.40)
		for i: int in 5:
			var t: float = i / 4.0
			pts.append(out * (0.22 * q + 0.24 * q * t * t) + Vector3.UP * (0.06 + h * (t - 0.28 * q * t * t)))
			radii.append([0.020, 0.018, 0.016, 0.017, 0.024][i])
			cols.append(Color([0.0, 0.0, 0.1, 0.5, 1.0][i], 0.3 + 0.7 * t, 0.0, 0.32 * t * t))
		s.limb(pts, radii, cols, 5)
	return s.done()


## Sea grass: a tuft of long blades.
static func grass(seed_: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	for k: int in 16:
		var a: float = r.randf() * TAU
		var foot := Vector3(cos(a), 0, sin(a)) * r.randf() * 0.26
		var lean := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.05, 0.34)
		var h: float = r.randf_range(0.5, 1.05)
		var pts := PackedVector3Array()
		var half := PackedFloat32Array()
		var cols := PackedColorArray()
		for i: int in 6:
			var t: float = i / 5.0
			pts.append(foot + lean * t * t + Vector3.UP * h * t)
			half.append(0.019 * (1.0 - t * t * 0.9))
			cols.append(Color(t * 0.34, 0.25 + 0.75 * t, 0.0, t * t * h))
		s.strip(pts, half, cols, Vector3(-sin(a + 1.0), 0, cos(a + 1.0)), 0.3)
	return s.done()


## Kelp: a stalk 6 m tall with a long frond every hand's breadth, each on its own float.
static func kelp(seed_: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	for stem: int in 3:
		var foot := Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4))
		var h: float = [6.0, 4.9, 5.4][stem]
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var cols := PackedColorArray()
		for i: int in 13:
			var t: float = i / 12.0
			pts.append(foot + Vector3(sin(t * 5.0 + stem) * 0.16, h * t, cos(t * 4.0 + stem * 2.0) * 0.16))
			radii.append(0.028 * (1.0 - 0.6 * t))
			cols.append(Color(0.1 * t, 0.4 + 0.6 * t, 0.0, 1.7 * t * t))
		s.limb(pts, radii, cols, 5)
		var n: int = 22
		for k: int in n:
			var t: float = 0.10 + 0.88 * k / (n - 1.0)
			var at: Vector3 = pts[int(t * 12.0)].lerp(pts[mini(int(t * 12.0) + 1, 12)], fposmod(t * 12.0, 1.0))
			var a: float = k * 2.39996 + r.randf() * 0.5
			var out := Vector3(cos(a), 0, sin(a))
			var len_m: float = r.randf_range(0.75, 1.15) * (1.0 - 0.35 * absf(t - 0.6))
			var bp := PackedVector3Array()
			var half := PackedFloat32Array()
			var bc := PackedColorArray()
			for i: int in 6:
				var q: float = i / 5.0
				bp.append(at + out * len_m * q * (1.0 - 0.22 * q) + Vector3.UP * (0.18 * q + 0.30 * q * q + 0.02 * sin(q * 14.0)))
				half.append(0.075 * sin(PI * clampf(q * 0.9 + 0.08, 0.0, 1.0)) + 0.004)
				bc.append(Color(0.14 + 0.45 * q * q, 0.45 + 0.4 * t, 0.0, 1.7 * t * t + 0.5 * q))
			s.strip(bp, half, bc, Vector3.UP.cross(out), 0.35)
	return s.done()


## A reef rock, a metre across at scale 1.
static func rock(seed_: int, flat: float) -> Array:
	var s := Shape.new()
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.8
	nz.fractal_octaves = 4
	s.sheet(28, 16, func(u: float, w: float) -> Array:
		var a: float = u * TAU
		var e: float = lerpf(-0.7, PI * 0.5, w)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var k: float = 0.5 + 0.30 * nz.get_noise_3dv(d * 1.1) + 0.10 * nz.get_noise_3dv(d * 3.4)
		return [d * k * Vector3(1.0, flat * 1.6, 0.85), Color(0.0, 0.30 + 0.6 * w, 0.5, 0.0)], true)
	return s.done()


# --- The north quay's mangroves ----------------------------------------------------------------

## A grown mangrove, about 4.5 m: arched stilt roots, a leaning trunk, a wide crown of single leaves.
static func mangrove(seed_: int, leaves: int, leaf: float = 1.0) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	var bark := func(t: float, sway: float) -> Color: return Color(0.0, 0.45 + 0.5 * t, 0.0, sway)
	var knot := Vector3(0, 1.35, 0)
	for k: int in 9:
		var a: float = TAU * k / 9.0 + r.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var from: Vector3 = knot + Vector3.UP * r.randf_range(-0.55, 0.45)
		var reach: float = r.randf_range(0.5, 1.2)
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var cols := PackedColorArray()
		for i: int in 8:
			var t: float = i / 7.0
			var y: float = from.y * (1.0 - t * t) - 1.0 * t * t + 0.42 * sin(PI * t) * (1.0 - t)
			pts.append(Vector3(out.x * reach * (1.0 - (1.0 - t) * (1.0 - t)), y, out.z * reach * (1.0 - (1.0 - t) * (1.0 - t))))
			radii.append(lerpf(0.058, 0.032, t) * (1.0 + 0.12 * sin(t * 9.0 + k)))
			cols.append(bark.call(1.0 - t, 0.0))
		s.limb(pts, radii, cols, 7)
	# The trunk forks and forks again; every end carries a cloud of leaves.
	var ends: Array[Vector3] = []
	var stack: Array = [[Vector3(0, 0.75, 0), Vector3(r.randf_range(-0.22, 0.22), 1, r.randf_range(-0.22, 0.22)).normalized(), 1.35, 0.115, 4]]
	while not stack.is_empty():
		var b: Array = stack.pop_back()
		var at: Vector3 = b[0]
		var dir: Vector3 = b[1]
		var pts := PackedVector3Array([at])
		var radii := PackedFloat32Array([b[3]])
		var cols := PackedColorArray([bark.call(clampf(at.y / 3.5, 0, 1), 0.02 * at.y)])
		for i: int in 4:
			dir = (dir + _any(r) * 0.16 + Vector3.UP * 0.05).normalized()
			at += dir * float(b[2]) / 4.0
			pts.append(at)
			radii.append(float(b[3]) * lerpf(1.0, 0.64, (i + 1) / 4.0))
			cols.append(bark.call(clampf(at.y / 3.5, 0, 1), 0.02 * at.y))
		s.limb(pts, radii, cols, 7 if int(b[4]) > 2 else 5)
		if int(b[4]) == 1:
			ends.append(at)
		else:
			if int(b[4]) == 2:
				ends.append(at)
			var turn: float = r.randf() * TAU
			for k: int in 3:
				var a: float = turn + TAU * k / 3.0
				var flat: float = [0.0, 0.34, 0.55, 0.80, 0.85][int(b[4])]
				var d2: Vector3 = (dir * 0.55 + Vector3(cos(a), flat * 0.75, sin(a)) * 0.9).normalized()
				stack.append([at, d2, float(b[2]) * r.randf_range(0.52, 0.72), float(b[3]) * 0.6, int(b[4]) - 1])
	var mid := Vector3.ZERO
	for e: Vector3 in ends:
		mid += e / ends.size()
	for k: int in leaves:
		var e: Vector3 = ends[r.randi() % ends.size()]
		var d: Vector3 = _any(r).normalized()
		d.y = d.y * 0.62 + 0.14
		var at: Vector3 = e + d * r.randf_range(0.14, 0.66)
		_leaf(s, r, e, at, (d + (at - mid).normalized() * 0.6 + Vector3.UP * 0.35).normalized(), r.randf_range(0.15, 0.25) * leaf, clampf((at.y - mid.y) * 0.55 + 0.62 + 0.25 * d.y, 0.25, 1.0))
	return s.done()


## One leaf: a pointed oval folded along its rib, on its stalk end `stem`.
static func _leaf(s: Shape, r: RandomNumberGenerator, stem: Vector3, at: Vector3, face: Vector3, len_m: float, shade: float) -> void:
	var along: Vector3 = (_any(r) + (at - stem).normalized() * 1.2).slide(face).normalized()
	var side: Vector3 = face.cross(along)
	s.cust = Color(stem.x, stem.y, stem.z, 1.0)
	var c := Color(r.randf() * 0.42 * shade, shade, 0.0, 0.05 * at.y + 0.02)
	var root: int = s.put(at - along * len_m * 0.5, c)
	var tip: int = s.put(at + along * len_m * 0.5 - face * len_m * 0.10, c)
	var rib: int = s.put(at, c)
	var a: int = s.put(at + side * len_m * 0.25 + face * len_m * 0.07, c)
	var b: int = s.put(at - side * len_m * 0.25 + face * len_m * 0.07, c)
	for t: Array in [[root, rib, a], [a, rib, tip], [root, b, rib], [rib, b, tip]]:
		for k: int in t:
			s.idx.append(k)
	s.cust = Color(0, 0, 0, 0)


## The same tree as it was left: a bare stick with two or three twigs and one leaf hanging on, 0.6 m.
static func sapling(seed_: int) -> Array:
	var s := Shape.new()
	var r := _rng(seed_)
	var col := Color(0, 0.8, 0, 0)
	s.limb(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.02, 0.1, 0), Vector3(-0.02, 0.38, 0.02), Vector3(0.04, 0.72, 0.0)]), PackedFloat32Array([0.020, 0.018, 0.014, 0.006]), PackedColorArray([col, col, col, col]), 5)
	for k: int in 4:
		var a: float = k * 2.1
		var y: float = 0.26 + 0.11 * k
		var d := Vector3(cos(a), 0.7, sin(a)) * 0.17
		s.limb(PackedVector3Array([Vector3(0, y, 0), Vector3(0, y, 0) + d * 0.6, Vector3(0, y, 0) + d]), PackedFloat32Array([0.009, 0.007, 0.003]), PackedColorArray([col, col, col]), 4)
		if k > 1:
			_leaf(s, r, Vector3(0, y, 0) + d, Vector3(0, y - 0.05, 0) + d * 1.25, Vector3(0.3, 0.6, 0.4).normalized(), 0.13, 0.8)
	return s.done()


# --- What swims ---------------------------------------------------------------------------------

const FLEX: float = 9.0

## A reef fish, 1 long at scale 1, nose at -Z: a deep, flat body, a dark eye, sail fins and a forked tail.
static func fish() -> Array:
	var s := Shape.new()
	s.cust = Color(0, 0, 0, FLEX)
	var tall := func(z: float) -> float: return 0.19 * pow(sin(PI * clampf(pow(z, 0.72) * 0.94 + 0.03, 0.0, 1.0)), 0.75) + 0.018
	s.coat = Vector2(1.0, 1.0)
	s.sheet(14, 17, func(u: float, w: float) -> Array:
		var a: float = u * TAU
		var z: float = w * 0.80
		var h: float = tall.call(w)
		var y: float = sin(a) * h
		var x: float = cos(a) * h * 0.40
		var belly: float = smoothstep(0.35, -0.75, sin(a))
		var col := Color(1, 1, 1).lerp(Color(1.7, 1.7, 1.7), belly * 0.7).darkened(0.35 * smoothstep(0.4, 1.0, sin(a)))
		if w > 0.10 and w < 0.17:
			col = col.darkened(0.30)  # the gill's edge
		return [Vector3(x, y - 0.012, z - 0.5), col], true)
	for sgn: float in [1.0, -1.0]:  # back and belly fins
		s.sheet(8, 3, func(u: float, w: float) -> Array:
			var z: float = lerpf(0.20, 0.74, u) if sgn > 0.0 else lerpf(0.46, 0.74, u)
			var h: float = tall.call(z / 0.80)
			return [Vector3(0.0, sgn * (h * 0.92 + w * 0.085 * sin(PI * clampf(u * 0.85 + 0.12, 0.0, 1.0))) - 0.012, z - 0.5 + w * 0.06), Color(0.82, 0.82, 0.82)])
	s.sheet(5, 7, func(u: float, w: float) -> Array:  # the tail
		var k: float = w * 2.0 - 1.0
		return [Vector3(0.0, k * lerpf(0.02, 0.19, u) - 0.012, 0.275 + u * (0.14 + 0.11 * absf(k))), Color(0.92, 0.92, 0.92).darkened(0.3 * u)])
	s.coat = Vector2(0.0, 1.0)
	for x: float in [-1.0, 1.0]:
		s.sheet(8, 5, func(u: float, w: float) -> Array:  # the eyes
			var a: float = u * TAU
			var q: float = w * 0.021
			return [Vector3(x * (0.030 + 0.008 * cos(w * PI * 0.5)), 0.016 + sin(a) * q, -0.415 + cos(a) * q), Color(0.03, 0.03, 0.04) if w < 0.7 else Color(0.85, 0.82, 0.6)], true)
	return s.done()


## A sea turtle, 1.1 m from nose to tail, facing -Z: a keeled shell with its plates, long front flippers.
static func turtle() -> Array:
	var s := Shape.new()
	var plates: Array[Vector2] = []
	for k: int in 5:
		plates.append(Vector2(0.0, -0.36 + 0.18 * k))
	for x: float in [-1.0, 1.0]:
		for k: int in 4:
			plates.append(Vector2(x * 0.23, -0.27 + 0.18 * k))
	var dark := Color(0.24, 0.20, 0.13)
	var pale := Color(0.86, 0.80, 0.60)
	s.coat = Vector2(0.0, 0.8)
	var half := func(z: float) -> float: return 0.36 * pow(maxf(1.0 - pow(absf(z + 0.04) / 0.48, 2.3), 0.0), 0.5) * (1.0 - 0.25 * clampf(z, 0.0, 1.0))
	s.sheet(41, 45, func(u: float, w: float) -> Array:
		var z: float = lerpf(-0.515, 0.435, w)
		var hw: float = half.call(z)
		var k: float = u * 2.0 - 1.0
		var x: float = hw * sin(k * PI * 0.5)
		var y: float = 0.175 * pow(maxf(1.0 - k * k, 0.0), 0.62) * pow(maxf(1.0 - pow(absf(z + 0.04) / 0.49, 2.6), 0.0), 0.5) + 0.014 * exp(-pow(x / 0.03, 2.0))
		# The plates: each point belongs to its nearest one; where two are near alike runs a pale seam.
		var a: float = 9.0
		var b: float = 9.0
		var which: int = 0
		for i: int in plates.size():
			var d: float = Vector2(x, z).distance_to(plates[i])
			if d < a:
				b = a
				a = d
				which = i
			elif d < b:
				b = d
		var seam: float = 1.0 - smoothstep(0.004, 0.030, b - a)
		var edge: float = smoothstep(0.80, 0.90, absf(k))
		if edge > 0.5:
			seam = 1.0 - smoothstep(0.0, 0.16, absf(fposmod(z * 11.0, 1.0) - 0.5))
		var ray: float = 0.5 + 0.5 * sin(Vector2(x, z).angle_to_point(plates[which]) * 9.0 + which * 2.0)
		var col: Color = Color(0.40, 0.27, 0.12).lerp(Color(0.64, 0.44, 0.19), ray * smoothstep(0.01, 0.10, a)).lerp(dark, 0.35 * smoothstep(0.05, 0.0, a))
		y += 0.010 * (1.0 - seam) * (1.0 - edge)
		return [Vector3(x, y + 0.01, z), col.lerp(pale, seam * 0.72)])
	s.coat = Vector2(0.0, 0.3)
	s.sheet(13, 17, func(u: float, w: float) -> Array:  # the belly
		var z: float = lerpf(0.435, -0.515, w)
		var k: float = u * 2.0 - 1.0
		return [Vector3(half.call(z) * sin(k * PI * 0.5), 0.01 - 0.075 * (1.0 - k * k) * sin(PI * w), z), Color(0.93, 0.87, 0.68)])
	var skin := func(p: Vector2) -> Color:
		var c: Vector2 = (p * 26.0 + Vector2(sin(p.y * 40.0), cos(p.x * 40.0)) * 0.5)
		var d: float = maxf(absf(fposmod(c.x, 1.0) - 0.5), absf(fposmod(c.y, 1.0) - 0.5))
		return Color(0.21, 0.23, 0.16).lerp(Color(0.80, 0.77, 0.56), smoothstep(0.34, 0.48, d) * 0.85)
	s.sheet(16, 18, func(u: float, w: float) -> Array:  # neck and head
		var a: float = u * TAU
		var z: float = lerpf(-0.40, -0.735, w)
		var q: float = [0.10, 0.085, 0.078, 0.086, 0.098, 0.098, 0.084, 0.050, 0.004][mini(int(w * 8.0), 8)]
		q = lerpf(q, [0.10, 0.085, 0.078, 0.086, 0.098, 0.098, 0.084, 0.050, 0.004][mini(int(w * 8.0) + 1, 8)], fposmod(w * 8.0, 1.0))
		var under: float = smoothstep(-0.1, -0.7, sin(a))
		return [Vector3(cos(a) * q * 0.86, 0.045 + sin(a) * q * 0.84 + 0.02 * w, z), (skin.call(Vector2(a * 0.06, z)) as Color).lerp(Color(0.90, 0.85, 0.66), under)], true)
	for x: float in [-1.0, 1.0]:
		s.coat = Vector2(0.0, 1.0)
		s.cust = Color(0, 0, 0, 0)
		s.sheet(10, 6, func(u: float, w: float) -> Array:
			var a: float = u * TAU
			var e: float = w * PI * 0.5
			return [Vector3(x * (0.066 + 0.016 * cos(e)), 0.082 + sin(a) * sin(e) * 0.021, -0.640 + cos(a) * sin(e) * 0.023), Color(0.015, 0.015, 0.02) if w < 0.75 else Color(0.34, 0.33, 0.22)], true)
		s.coat = Vector2(0.0, 0.35)
		# Front flipper: a long swept wing. Turned about the shoulder (parts 7 / 8).
		s.cust = Color(x * 0.23, 0.015, -0.30, 7.0 if x < 0.0 else 8.0)
		s.sheet(12, 14, func(u: float, w: float) -> Array:
			var reach: float = 0.70 * w
			var wide: float = lerpf(0.17, 0.028, pow(w, 1.35)) * (1.0 + 0.22 * sin(PI * w))
			var sweep: float = -0.10 * sin(PI * minf(w * 1.5, 1.0)) + 0.34 * w * w
			var a: float = u * TAU
			var th: float = 0.022 * (1.0 - 0.85 * w)
			return [Vector3(x * (0.22 + reach * (1.0 - 0.12 * w)), 0.015 + sin(a) * th, -0.30 + sweep + cos(a) * wide * 0.5), (skin.call(Vector2(reach, sweep + cos(a) * wide * 0.5)) as Color).lerp(Color(0.88, 0.84, 0.66), smoothstep(-0.2, -0.8, sin(a)) * 0.8 + 0.4 * smoothstep(0.75, 1.0, absf(cos(a))))], true)
		s.cust = Color(x * 0.17, 0.01, 0.31, 3.0 if x < 0.0 else 4.0)
		s.sheet(10, 7, func(u: float, w: float) -> Array:  # the rear one, a rudder
			var a: float = u * TAU
			var wide: float = 0.055 + 0.055 * sin(PI * minf(w * 0.75 + 0.1, 1.0)) if w < 0.98 else 0.01
			return [Vector3(x * (0.15 + 0.15 * w + cos(a) * wide * 0.55), 0.005 + sin(a) * 0.014 * (1.0 - 0.6 * w), 0.30 + 0.25 * w - cos(a) * wide * 0.4 * x * 0.2), skin.call(Vector2(w * 0.25, cos(a) * wide))], true)
	return s.done()


# --- The ground ---------------------------------------------------------------------------------

## A height field as surface arrays: `cells` along each side of `rect` (x, z, metres), heights from
## at(x, z) -> [height, rock 0..1, green 0..1]. near: packs the points toward the middle by that much.
static func ground(rect: Rect2, nx: int, nz: int, at: Callable) -> Array:
	var s := Shape.new()
	s.sheet(nx + 1, nz + 1, func(u: float, w: float) -> Array:
		var x: float = rect.position.x + rect.size.x * u
		var z: float = rect.position.y + rect.size.y * w
		var h: Array = at.call(x, z)
		return [Vector3(x, h[0], z), Color(h[1], h[2], 0, 1)])
	return s.done()
