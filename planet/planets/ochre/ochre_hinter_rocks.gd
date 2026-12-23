class_name OchreHinterRocks
extends RefCounted
## [ochre-land] What the desert itself puts between Ochre's bases: spires, a twin fin, a balanced
## rock, a small butte, an arch the road runs under, clusters of fallen stone, dead trees and dry
## scrub. The globe is small and its horizon 70 m away, so only tall things show beyond it: these
## are slim enough to leave every hex open and high enough to be seen from the next bend.
## Rock is bedded: rings of hard and soft layers round a blocky plan (_crag), drawn by
## ochre_land_rock.gdshader. OchreHinterProps asks for each by kind; the same calls make the far
## mesh with fewer sides (OchreHinterProps.far).

const DEEP_M: float = 1.8   # feet go this far down, for uneven ground


static func build(kind: String, b: KitMesh.Builder, ruined: bool) -> bool:
	match kind:
		"spire_a": _spire(b)
		"spire_b": _fins(b)
		"spire_c": _balanced(b)
		"butte": _butte(b)
		"arch": _arch(b)
		"arch_foot": _arch_foot(b)
		"rocks_a": _rocks(b, 11, 6, 1.25, 1.5)
		"rocks_b": _rocks(b, 23, 5, 0.95, 1.7)
		"slabs": _slabs(b)
		"stones": _rocks(b, 37, 9, 0.3, 3.2)
		"dead_tree": _tree(b, 5, 4.6)
		"dead_tree_b": _tree(b, 12, 3.4)
		"scrub_a": _scrub(b, 3, ruined, 0.95, 54)
		"scrub_b": _scrub(b, 8, ruined, 0.55, 36)
		"fossil": _fossil(b, ruined)
		_: return false
	return true


# --- Rock --------------------------------------------------------------------------------------

## A bedded rock `h` high standing on y = 0. prof: (share of the height, radius in metres) from the
## foot up; squash: the plan's two axes; lean: metres its head is off to the side. Arrays as KitMesh's.
static func crag(seed_v: int, h: float, prof: PackedVector2Array, squash: Vector2 = Vector2.ONE, lean: float = 0.0) -> Array:
	var far: bool = OchreHinterProps.far
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + 13
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 1.0
	# The plan: broken along a handful of joints, with a crack at some corners.
	var planes: Array[Vector2] = []  # (angle, distance)
	var n_pl: int = 6 + seed_v % 2
	for k: int in n_pl:
		planes.append(Vector2(TAU * (k + rng.randf_range(-0.28, 0.28)) / n_pl, rng.randf_range(0.82, 1.0)))
	var cracks: Array[Vector2] = []  # (angle, depth)
	for k: int in 5:
		cracks.append(Vector2(rng.randf() * TAU, rng.randf_range(0.08, 0.22)))
	var lean_a: float = rng.randf() * TAU
	# The beds: each a wall, set in or out from the next by how hard it is.
	var rings: Array[Vector2] = []  # (y, factor)
	var y: float = -DEEP_M
	var bed: float = clampf(h / 13.0, 0.35, 1.6)
	while y < h - bed * 0.3:
		# Mostly thin beds that hardly step; now and then a cliff in one piece, or a soft bed eaten well back.
		var roll: float = rng.randf()
		var t: float = bed * (rng.randf_range(0.35, 1.0) if roll < 0.62 else rng.randf_range(1.6, 3.0))
		var y1: float = minf(y + t, h)
		if h - y1 < bed * 0.35:
			y1 = h
		var hard: float = rng.randf_range(0.965, 1.03) if roll < 0.44 or roll > 0.62 else rng.randf_range(0.86, 0.93)
		rings.append(Vector2(y, hard * 0.985))
		rings.append(Vector2(lerpf(y, y1, 0.22), hard * 1.01))
		rings.append(Vector2(lerpf(y, y1, 0.82), hard))
		rings.append(Vector2(y1, hard * 0.95))
		y = y1
	if far:
		var few: Array[Vector2] = []
		for k: int in 8:
			few.append(Vector2(lerpf(-DEEP_M * 0.4, h, k / 7.0), 0.98))
		rings = few
	rings.append(Vector2(h + bed * 0.12, 0.62))
	var sides: int = 11 if far else clampi(int(h * 1.1) + 14, 18, 34)
	var pts: Array[PackedVector3Array] = []
	for n_r: int in rings.size():
		var r: Vector2 = rings[n_r]
		@warning_ignore("integer_division")
		var bed_n: float = float(n_r / 4) * 3.7
		var share: float = clampf(r.x / h, 0.0, 1.0)
		var base: float = _along(prof, share)
		var off := Vector3(cos(lean_a), 0, sin(lean_a)) * lean * share * share
		var row := PackedVector3Array()
		for j: int in sides:
			var a: float = TAU * j / sides
			var plan: float = 1.16
			for p: Vector2 in planes:
				var cs: float = cos(a - p.x)
				if cs > 0.2:
					plan = minf(plan, p.y / cs)
			var f: float = plan * r.y * (1.0 + 0.2 * nz.get_noise_3d(cos(a) * 1.4, r.x * 0.16, sin(a) * 1.4))
			if not far:
				f *= 1.0 + 0.07 * nz.get_noise_3d(cos(a) * 5.0 + 9.0, r.x * 0.8, sin(a) * 5.0)
				for c: Vector2 in cracks:
					var da: float = wrapf(a - c.x - 0.12 * sin(r.x * 0.5), -PI, PI)
					f *= 1.0 - c.y * exp(-da * da * 90.0)
				f *= 1.0 + 0.09 * nz.get_noise_3d(cos(a) * 2.6, bed_n, sin(a) * 2.6)  # each bed worn its own way
			var dy: float = 0.0 if far else nz.get_noise_2d(cos(a) * 1.7 + 5.0, sin(a) * 1.7) * bed * 0.55
			row.append(Vector3(cos(a) * base * f * squash.x, r.x + dy, sin(a) * base * f * squash.y) + off)
		pts.append(row)
	# Uneven top.
	var last: PackedVector3Array = pts[pts.size() - 1]
	var mid := Vector3.ZERO
	for j2: int in sides:
		last[j2].y += nz.get_noise_2d(last[j2].x * 0.9, last[j2].z * 0.9) * bed * 0.5
		mid += last[j2] / sides
	pts[pts.size() - 1] = last
	return _skin(pts, mid)


## Rings of points into a surface: soft round the rock where it is round, sharp at joints and ledges.
static func _skin(pts: Array[PackedVector3Array], top: Vector3, sharp: float = 0.8) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var sides: int = pts[0].size()
	var y0: float = pts[0][0].y
	for k: int in pts.size():
		var cap: bool = k == pts.size() - 1
		var qn := PackedVector3Array()
		for j: int in sides:
			var a: Vector3 = pts[k][j]
			var du: Vector3 = pts[k][(j + 1) % sides] - a
			var dv: Vector3 = (top if cap else pts[k + 1][j]) - a
			var q: Vector3 = dv.cross(du)
			qn.append(q.normalized() if q.length_squared() > 1e-10 else Vector3.UP)
		for j: int in sides:
			var j1: int = (j + 1) % sides
			var nl: Vector3 = qn[j]
			var nr: Vector3 = qn[j]
			if qn[(j + sides - 1) % sides].dot(qn[j]) > sharp:
				nl = (qn[(j + sides - 1) % sides] + qn[j]).normalized()
			if qn[j1].dot(qn[j]) > sharp:
				nr = (qn[j1] + qn[j]).normalized()
			var base: int = v.size()
			var under: float = 0.45 if qn[j].y < -0.35 else 1.0  # below an overhang it is dark
			var quad: Array[Vector3] = [pts[k][j], pts[k][j1]]
			quad.append(top if cap else pts[k + 1][j1])
			if not cap:
				quad.append(pts[k + 1][j])
			for m: int in quad.size():
				var p: Vector3 = quad[m]
				v.append(p)
				n.append(nl if m == 0 or m == 3 else nr)
				var low: float = clampf((p.y - maxf(y0, 0.0)) / 1.6, 0.0, 1.0)
				c.append(Color(0.0, under * lerpf(0.62, 1.0, low), 0.5))
				uv.append(Vector2(p.x + p.z, p.y))
			KitMesh._emit_tri(idx, base, base + 1, base + 2, quad[0], quad[1], quad[2], qn[j])
			if not cap:
				KitMesh._emit_tri(idx, base, base + 2, base + 3, quad[0], quad[2], quad[3], qn[j])
	return [v, n, c, uv, idx]


static func _along(prof: PackedVector2Array, t: float) -> float:
	for k: int in range(1, prof.size()):
		if t <= prof[k].x:
			return lerpf(prof[k - 1].y, prof[k].y, (t - prof[k - 1].x) / maxf(prof[k].x - prof[k - 1].x, 0.0001))
	return prof[prof.size() - 1].y


static func _rock(b: KitMesh.Builder, prim: Array, at: Transform3D = Transform3D.IDENTITY) -> void:
	b.add("strata", prim, at, 0.5)


## One fallen block: a small crag, tipped.
static func _block(b: KitMesh.Builder, seed_v: int, pos: Vector3, s: float, rot: Vector3, least: float = 0.5) -> void:
	if OchreHinterProps.far and s < least:
		return
	var key: String = "ochre_block:%d:%s" % [seed_v % 5, OchreHinterProps.far]
	if not _blocks.has(key):
		var sd: int = 60 + seed_v % 5
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var sides: int = 6 if OchreHinterProps.far else 12
		var cuts: PackedVector3Array = OchreProps._split_faces(rng, 10)
		var pts: Array[PackedVector3Array] = []
		for k: int in (3 if OchreHinterProps.far else 5):
			var el: float = lerpf(-0.9, 1.1, k / (2.0 if OchreHinterProps.far else 4.0))
			var row := PackedVector3Array()
			for j: int in sides:
				var a: float = TAU * j / sides
				var d := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el)) * rng.randf_range(0.93, 1.05)
				row.append(OchreProps._split(d, cuts) * Vector3(1.1, 0.8, 0.9))
			pts.append(row)
		_blocks[key] = _skin(pts, Vector3(0, 0.62, 0), 0.72)
	b.add("strata", _blocks[key], Transform3D(KitMesh.xf(Vector3.ZERO, rot).basis * Basis.from_scale(Vector3.ONE * s), pos), 0.5)

static var _blocks: Dictionary = {}


static func _scatter(b: KitMesh.Builder, seed_v: int, n: int, r0: float, r1: float, s0: float, s1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for k: int in n:
		var a: float = TAU * (k + rng.randf_range(-0.4, 0.4)) / n
		var s: float = lerpf(s0, s1, rng.randf() * rng.randf())
		var d: float = rng.randf_range(r0, r1)
		_block(b, seed_v + k, Vector3(cos(a) * d, s * 0.28, sin(a) * d), s, Vector3(rng.randf_range(-22, 22), rng.randf() * 360.0, rng.randf_range(-22, 22)))


## A hoodoo: a stout foot, a worn neck and a hard cap that shelters it.
static func _spire(b: KitMesh.Builder) -> void:
	_rock(b, crag(4, 17.5, PackedVector2Array([Vector2(0, 4.1), Vector2(0.1, 3.3), Vector2(0.3, 2.7), Vector2(0.55, 2.15), Vector2(0.76, 1.55), Vector2(0.83, 1.5), Vector2(0.85, 2.5), Vector2(0.95, 2.6), Vector2(1, 2.1)]), Vector2(1.0, 0.9), 0.9))
	_scatter(b, 41, 11, 3.2, 4.4, 0.35, 1.2)


## Two fins of the same wall, the lower one broken off.
static func _fins(b: KitMesh.Builder) -> void:
	_rock(b, crag(9, 23.0, PackedVector2Array([Vector2(0, 3.7), Vector2(0.12, 3.0), Vector2(0.45, 2.5), Vector2(0.8, 1.8), Vector2(0.95, 1.2), Vector2(1, 0.8)]), Vector2(1.12, 0.72), 1.4), KitMesh.xf(Vector3(-1.5, 0, 0)))
	_rock(b, crag(15, 12.5, PackedVector2Array([Vector2(0, 2.6), Vector2(0.15, 2.1), Vector2(0.6, 1.7), Vector2(0.9, 1.3), Vector2(1, 0.9)]), Vector2(0.95, 0.85), 0.7), KitMesh.xf(Vector3(3.0, 0, 0.6), Vector3(0, 40, 0)))
	_scatter(b, 52, 12, 3.0, 4.6, 0.35, 1.3)


## A block as big as a truck, still up on its foot.
static func _balanced(b: KitMesh.Builder) -> void:
	_rock(b, crag(21, 5.4, PackedVector2Array([Vector2(0, 2.9), Vector2(0.25, 2.1), Vector2(0.7, 1.2), Vector2(1, 0.85)]), Vector2.ONE, 0.3))
	_rock(b, crag(27, 5.2, PackedVector2Array([Vector2(0, 1.5), Vector2(0.18, 2.7), Vector2(0.5, 3.2), Vector2(0.8, 2.7), Vector2(1, 1.8)]), Vector2(1.12, 0.92), 0.2), KitMesh.xf(Vector3(0.3, 5.1, 0.1), Vector3(0, 30, 7)))
	_scatter(b, 63, 8, 2.4, 3.3, 0.3, 0.9)


static func _butte(b: KitMesh.Builder) -> void:
	_rock(b, crag(33, 14.0, PackedVector2Array([Vector2(0, 6.6), Vector2(0.12, 5.7), Vector2(0.3, 4.9), Vector2(0.34, 4.3), Vector2(0.72, 4.0), Vector2(0.76, 3.3), Vector2(0.96, 3.1), Vector2(1, 2.6)]), Vector2(1.0, 0.86), 0.5))
	_scatter(b, 74, 16, 5.2, 6.6, 0.4, 1.5)


## A span over the road (+Z is the way the road runs): its feet are "arch_foot" things of their own.
const ARCH_HALF_M: float = 9.4


static func _arch(b: KitMesh.Builder) -> void:
	var far: bool = OchreHinterProps.far
	var nz := FastNoiseLite.new()
	nz.seed = 77
	nz.frequency = 1.0
	var steps: int = 10 if far else 30
	var sides: int = 7 if far else 16
	var pts: Array[PackedVector3Array] = []
	for k: int in steps + 1:
		var t: float = float(k) / steps
		var a: float = PI * t
		# Taller than round, thick at the feet, thinnest a little past the crown.
		var c := Vector3(-cos(a) * ARCH_HALF_M, -DEEP_M + pow(sin(a), 0.72) * (12.6 + DEEP_M), sin(t * 9.0) * 0.5)
		var thick: float = lerpf(1.35, 2.75, pow(absf(t - 0.56) / 0.56, 1.7)) * (1.0 + 0.16 * nz.get_noise_1d(k * 30.0 / steps * 0.8))
		var out := Vector3(-cos(a), sin(a) * 1.1, 0).normalized()
		var row := PackedVector3Array()
		for j: int in sides:
			var g: float = TAU * j / sides
			var blocky: float = minf(1.12, 0.92 / maxf(absf(cos(g)), absf(sin(g))))
			var f: float = thick * blocky * (1.0 + 0.2 * nz.get_noise_3d(cos(g) * 1.5, t * 6.0, sin(g) * 1.5))
			var p: Vector3 = c + out * cos(g) * f * 0.86 + Vector3(0, 0, sin(g) * f * 1.15)
			if not far:  # the beds step in and out here too
				var in_: float = 0.07 * sin(p.y * 2.1) + 0.05 * sin(p.y * 4.7 + p.x * 0.3)
				p += (out * cos(g) + Vector3(0, 0, sin(g))) * in_ * thick
			row.append(p)
		pts.append(row)
	_rock(b, _skin(pts, pts[pts.size() - 1][0], 0.45))


## The heap of blocks an arch's leg stands in.
static func _arch_foot(b: KitMesh.Builder) -> void:
	_rock(b, crag(45, 2.6, PackedVector2Array([Vector2(0, 3.0), Vector2(0.4, 2.6), Vector2(1, 1.7)]), Vector2(0.9, 1.0)))
	_scatter(b, 85, 10, 2.3, 3.1, 0.3, 1.1)


static func _rocks(b: KitMesh.Builder, seed_v: int, n: int, big: float, spread: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for k: int in n:
		var s: float = big * (1.0 if k == 0 else rng.randf_range(0.22, 0.7))
		var a: float = k * 2.4 + rng.randf()
		var d: float = 0.0 if k == 0 else spread * rng.randf_range(0.6, 1.0)
		_block(b, seed_v + k, Vector3(cos(a) * d, s * 0.34, sin(a) * d * 0.8), s, Vector3(rng.randf_range(-14, 14), rng.randf() * 360.0, rng.randf_range(-14, 14)), big * 0.45)


## Ledges of the bedrock coming up through the sand, all tipped the same way.
static func _slabs(b: KitMesh.Builder) -> void:
	for k: int in 4:
		var h: float = [1.1, 1.5, 0.8, 0.6][k]
		_rock(b, crag(90 + k, h, PackedVector2Array([Vector2(0, 1.6 - 0.2 * k), Vector2(0.7, 1.45 - 0.2 * k), Vector2(1, 1.2 - 0.2 * k)]), Vector2(1.5, 0.62)),
			KitMesh.xf(Vector3([-0.5, 0.4, -0.9, 1.6][k], -0.1, [-1.2, 0.1, 1.3, 1.7][k]), Vector3(-13, 8.0 * k - 10.0, 3)))
	_scatter(b, 97, 5, 1.7, 2.3, 0.18, 0.4)


# --- What grew here ----------------------------------------------------------------------------

const WOOD: String = "bone:6f6355"
const WOOD_DARK: String = "bone:584c41"


static func _limb(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, r0: float, r1: float, sides: int = 6) -> void:
	var l: float = a.distance_to(c)
	if l < 0.02:
		return
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r0, 0, 0), Vector3(r1, l, 0)]), 4 if OchreHinterProps.far else sides), KitMesh.look_y(a, c - a), -1.0, 0.0)


## A desert oak that died standing: a twisted trunk, a few limbs, no twigs left.
static func _tree(b: KitMesh.Builder, seed_v: int, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var at := Vector3(0, -0.5, 0)
	var dir := Vector3(rng.randf_range(-0.2, 0.2), 1, rng.randf_range(-0.2, 0.2)).normalized()
	var r: float = h * 0.055
	for k: int in 3:  # roots
		var a: float = TAU * k / 3.0 + 0.5
		_limb(b, WOOD_DARK, Vector3(cos(a) * r * 3.4, -0.12, sin(a) * r * 3.4), Vector3(cos(a) * r * 0.4, h * 0.13, sin(a) * r * 0.4), r * 0.25, r * 0.75, 5)
	for k: int in 5:
		var to: Vector3 = at + dir * h * (0.2 if k > 0 else 0.3)
		_limb(b, WOOD, at, to, r, r * 0.8)
		if k > 0:
			_branch(b, rng, to, (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.5), rng.randf_range(-1, 1))).normalized(), h * rng.randf_range(0.18, 0.3), r * 0.55, 2)
		at = to
		r *= 0.8
		dir = (dir + Vector3(rng.randf_range(-0.42, 0.42), 0.12, rng.randf_range(-0.42, 0.42))).normalized()
	_limb(b, WOOD, at, at + dir * h * 0.12, r, 0.01)


static func _branch(b: KitMesh.Builder, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, l: float, r: float, deep: int) -> void:
	var mid: Vector3 = from + dir * l
	_limb(b, WOOD, from, mid, r, r * 0.6, 5)
	for k: int in 2:
		var d: Vector3 = (dir + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.1, 0.7), rng.randf_range(-0.8, 0.8))).normalized()
		if deep > 1:
			_branch(b, rng, mid, d, l * 0.62, r * 0.6, deep - 1)
		elif not OchreHinterProps.far:
			_limb(b, WOOD, mid, mid + d * l * 0.6, r * 0.55, 0.006, 4)


## A clump of dry grass and saltbush: blades fanned from the foot, a few seed heads. Straw and dust
## in the ruin, grey-green with a few yellow heads once the ground is clean.
static func _scrub(b: KitMesh.Builder, seed_v: int, ruined: bool, h: float, blades: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var cols: PackedStringArray = "scrub:7f6b47 scrub:665538 scrub:8e7850".split(" ") if ruined else "scrub:5f6d3c scrub:4c5a34 scrub:757a46".split(" ")
	var n: int = 7 if OchreHinterProps.far else blades
	for k: int in n:
		var a: float = k * 2.4 + rng.randf() * 0.5
		var lean: float = rng.randf_range(0.15, 0.95)
		var l: float = h * rng.randf_range(0.65, 1.1)
		var foot := Vector3(cos(a), 0, sin(a)) * h * 0.28 * rng.randf()
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * l * (0.11 if OchreHinterProps.far else 0.022)
		var p1: Vector3 = foot + out * l * lean * 0.38 + Vector3(0, l * 0.62, 0)
		var p2: Vector3 = foot + out * l * lean * 0.95 + Vector3(0, l * lerpf(1.0, 0.62, lean), 0)
		var nn: Vector3 = (Vector3.UP * 0.8 + out * 0.5).normalized()
		b.add(cols[k % 3], [PackedVector3Array([foot - side + Vector3(0, -0.05, 0), foot + side + Vector3(0, -0.05, 0), p1 - side * 0.8, p1 + side * 0.8, p2]),
			PackedVector3Array([nn, nn, nn, nn, nn]), PackedColorArray([Color(0, 1, 0.5), Color(0, 1, 0.5), Color(0.6, 1, 0.5), Color(0.6, 1, 0.5), Color(1, 1, 0.5)]),
			PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4])], Transform3D.IDENTITY, -1.0, 0.0)
		if not ruined and k % 6 == 0 and not OchreHinterProps.far:
			b.add("scrub:b8903a", KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.02, 1), Vector3(0.02, 0, 1), Vector3(0, 0.014, 1)]), 6), KitMesh.xf(p2), -1.0, 0.0)


## What the diggers found: the ribs of something big, half out of the bedrock, pegged and roped off.
static func _fossil(b: KitMesh.Builder, ruined: bool) -> void:
	var bone: String = "bone:b0a07f"
	var n: int = 8
	var spine := PackedVector3Array()
	for k: int in 19:
		var t: float = k / 18.0
		spine.append(Vector3(sin(t * 2.6) * 0.5, 0.34 + 0.5 * sin(t * PI), lerpf(-4.6, 4.0, t)))
	for k: int in spine.size() - 1:
		var r: float = lerpf(0.09, 0.19, sin(PI * k / 18.0))
		var mid: Vector3 = (spine[k] + spine[k + 1]) * 0.5
		b.add(bone, KitMesh.lathe(PackedVector3Array([Vector3(r * 0.7, -0.17, 0), Vector3(r, -0.1, 0), Vector3(r * 0.72, 0, 0), Vector3(r, 0.1, 0), Vector3(r * 0.7, 0.17, 0)]), 7), KitMesh.look_y(mid, spine[k + 1] - spine[k]), -1.0, 0.0)
		_limb(b, bone, mid, mid + Vector3(0, r * 2.2, -0.08), r * 0.4, 0.02, 4)
	for k: int in n:
		var t: float = 0.2 + 0.5 * k / (n - 1.0)
		var o: Vector3 = spine[int(t * 18.0)]
		var big: float = sin(PI * (k + 1.4) / (n + 1.8))
		for side: float in [-1.0, 1.0]:
			if ruined and ((side > 0.0 and k == 2) or (side < 0.0 and k == 5)):
				_limb(b, bone, Vector3(side * (1.9 + 0.1 * k), 0.08, o.z), Vector3(side * 1.3, 0.1, o.z + 1.5), 0.07, 0.03)  # a rib lying in the sand
				continue
			var prev: Vector3 = o
			for s: int in 7:
				var a: float = (s + 1) / 7.0 * 2.5
				var p: Vector3 = o + Vector3(side * sin(a) * 1.55 * big, (sin(a * 0.85 + 0.2) - 0.2) * 1.55 * big - 0.05 * s, 0.12 * s)
				_limb(b, bone, prev, p, lerpf(0.085, 0.04, s / 7.0), lerpf(0.078, 0.032, s / 7.0), 6)
				prev = p
	# The skull: a long jaw, a domed back, two sockets.
	var sk: Transform3D = KitMesh.xf(Vector3(0.75, 0.42, 5.0), Vector3(8, 14, 0))
	b.add(bone, KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.75, 0), Vector3(0.36, -0.62, 0), Vector3(0.5, -0.3, 0), Vector3(0.42, 0.1, 0), Vector3(0.27, 0.6, 0), Vector3(0.2, 1.15, 0), Vector3(0.0, 1.32, 0)]), 6 if OchreHinterProps.far else 14), sk * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1, 1, 0.8)), Vector3.ZERO), -1.0, 0.0)
	b.add(bone, KitMesh.lathe(PackedVector3Array([Vector3(0.26, -0.3, 0), Vector3(0.24, 0.4, 0), Vector3(0.12, 1.2, 0), Vector3(0, 1.25, 0)]), 6 if OchreHinterProps.far else 10), sk * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.2) * Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0, -0.34, 0.05)), -1.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		b.add("bone:2b221b", KitMesh.lathe(PackedVector3Array([Vector3(0.13, 0, 0), Vector3(0, 0.03, 0)]), 9), sk * KitMesh.xf(Vector3(sx * 0.35, 0.17, 0.02), Vector3(0, 0, -sx * 58.0)), -1.0, 0.0)
	# The dig: turned stones, pegs and a rope.
	_scatter(b, 141, 9, 1.9, 2.5, 0.12, 0.4)
	var pegs: Array[Vector3] = []
	for k: int in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		pegs.append(Vector3(clampf(cos(a) * 3.4, -2.5, 2.5), 0, clampf(sin(a) * 8.0, -5.9, 6.4)))
	for k: int in 8:
		var gone: bool = ruined and k in [2, 6]
		var p: Vector3 = pegs[k]
		b.box("wood:#8a6b48", Vector3(0.07, 1.1, 0.07), KitMesh.xf(p + Vector3(0, 0.3, 0), Vector3(0, 0, 24.0 if gone else 0.0)), 0.01)
		if not gone and not (ruined and (k + 1) % 8 in [2, 6]):
			var q: Vector3 = pegs[(k + 1) % 8]
			var m: Vector3 = (p + q) * 0.5
			b.tube("bone:b5562a", PackedVector3Array([p + Vector3(0, 0.76, 0), m + Vector3(0, 0.6, 0), q + Vector3(0, 0.76, 0)]), 0.014, 4)
