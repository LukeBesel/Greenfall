extends RefCounted
## [late] The Winter Wheel's stage 1: the stone base in the snow, four legs made from old drilling derricks,
## the bearings and the hub on its spindle.

const Geo := preload("winter_wheel_geo.gd")

const HUB_Y: float = 31.2
const TOP: float = 1.0                       # the base's floor
const HALF := Vector2(18.0, 11.0)
const CUT: float = 3.4                       # its corners are cut
const FOOT := Vector3(12.9, 3.3, 8.2)        # where a leg stands on its pier
const HEAD := Vector3(1.55, 30.6, 4.75)      # and where it ends under the bearing
const FOOT_W: float = 2.7
const HEAD_W: float = 1.5
const BAYS: int = 11
const STAIR_W: float = 6.0

const RIG: String = "paint:#c9581c"
const RIG_DARK: String = "paint:#8a3d1a"
const DARK: String = "paint:#262d36"
const STEEL: String = "paint:#56616d"
const PALE: String = "paint:#c3d0dc"


## How far (x, z) is inside the base's outline; negative outside.
static func inside(x: float, z: float) -> float:
	return minf(minf(HALF.x - absf(x), HALF.y - absf(z)), (HALF.x + HALF.y - CUT - absf(x) - absf(z)) * 0.7071)


static func outline(grow: float = 0.0) -> PackedVector2Array:
	var hx: float = HALF.x + grow
	var hz: float = HALF.y + grow
	var c: float = CUT + grow * 0.586
	return PackedVector2Array([Vector2(-hx + c, hz), Vector2(hx - c, hz), Vector2(hx, hz - c), Vector2(hx, -hz + c),
		Vector2(hx - c, -hz), Vector2(-hx + c, -hz), Vector2(-hx, -hz + c), Vector2(-hx, hz - c)])


static func base(b: Geo, stage: int, low: bool) -> void:
	var pts: PackedVector2Array = outline()
	for i: int in 8:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % 8]
		var d: Vector2 = (q - p).normalized()
		var out := Vector3(d.y, 0, -d.x)
		if out.dot(Vector3(p.x + q.x, 0, p.y + q.y)) < 0.0:
			out = -out
		var ln: float = p.distance_to(q)
		var yaw: float = atan2(out.x, out.z)
		var turn := Basis(Vector3.UP, yaw)
		# The core, then two courses of dressed stone and a coping.
		var mid := Vector3((p.x + q.x) * 0.5, 0, (p.y + q.y) * 0.5)
		b.cube("stone", Vector3(ln, 2.3, 0.6), Transform3D(turn, mid - out * 0.42 + Vector3(0, -0.4, 0)))
		for c: int in 2:
			var n: int = maxi(2, roundi(ln / 1.7))
			for k: int in n:
				var w: float = ln / n
				var s: float = (k + (0.5 if c == 0 else 0.0)) * w + w * 0.5
				if s > ln:
					continue
				var at := Vector3(p.x + d.x * s, -0.25 + c * 0.58, p.y + d.y * s)
				var tb := Transform3D(turn, at - out * (0.2 - b.rng.randf() * 0.04))
				if c == 0:
					b.cube("stone", Vector3(w - 0.03, 0.56, 0.5), tb)
				else:
					b.box("stone", Vector3(w - 0.03, 0.56, 0.5), tb, 0.05)
		var m: int = maxi(2, roundi(ln / 2.4))
		for k: int in m:
			var at2 := Vector3(p.x + d.x * (k + 0.5) * ln / m, 0.86, p.y + d.y * (k + 0.5) * ln / m)
			b.box("stone", Vector3(ln / m - 0.02, 0.32, 0.9), Transform3D(turn, at2 - out * 0.3), 0.05)
	# The floor: big slabs where the snow is swept, a plain bed below.
	var fill := PackedVector3Array()
	for p: Vector2 in outline(-0.5):
		fill.append(Vector3(p.x, TOP - 0.07, p.y))
	for k: int in range(1, 7):
		b.add("stone", _tri(fill[0], fill[k], fill[k + 1]))
	var g: float = 2.0
	for ix: int in range(-9, 9):
		for iz: int in range(-5, 6):
			var x: float = (ix + 0.5) * g
			var z: float = iz * g
			if inside(x, z) < 1.4 or snow_depth(x, z, stage) > 0.2:
				continue
			b.cube("stone", Vector3(g - 0.05, 0.16, g - 0.05), KitMesh.xf(Vector3(x, TOP - 0.08 + b.rng.randf() * 0.015, z)))
	# The steps up from the yard.
	steps(b, "stone", Vector3(0, TOP, HALF.y - 0.1), 1.0, 5, 0.42, STAIR_W, 1.0)
	for sx: float in [-1.0, 1.0]:
		b.box("stone", Vector3(0.7, 2.7, 2.1), KitMesh.xf(Vector3(sx * (STAIR_W * 0.5 + 0.35), 0.0, HALF.y + 0.75)), 0.06)
		b.box("stone", Vector3(0.9, 0.22, 2.3), KitMesh.xf(Vector3(sx * (STAIR_W * 0.5 + 0.35), 1.45, HALF.y + 0.75)), 0.05)
		b.drift(Vector3(0.8, 0.13, 2.1), KitMesh.xf(Vector3(sx * (STAIR_W * 0.5 + 0.35), 1.55, HALF.y + 0.75)))
	# Piers under the legs.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * FOOT.x, 0, sz * FOOT.z)
			b.box("stone", Vector3(4.0, 0.8, 4.0), KitMesh.xf(c + Vector3(0, TOP + 0.3, 0)), 0.08)
			b.box("stone", Vector3(3.6, 0.8, 3.6), KitMesh.xf(c + Vector3(0, TOP + 1.1, 0)), 0.08)
			b.box("stone", Vector3(3.2, 0.7, 3.2), KitMesh.xf(c + Vector3(0, TOP + 1.85, 0)), 0.08)
			b.box(DARK, Vector3(3.0, 0.16, 3.0), KitMesh.xf(c + Vector3(0, FOOT.y - 0.04, 0)), 0.03)
			b.drift(Vector3(4.0, 0.16, 0.5), KitMesh.xf(c + Vector3(0, TOP + 0.68, 1.85)))
			b.drift(Vector3(0.5, 0.18, 4.0), KitMesh.xf(c + Vector3(sx * 1.85, TOP + 0.68, 0)))
			b.drift(Vector3(0.6, 0.26, 3.0), KitMesh.xf(c + Vector3(sx * 1.35, FOOT.y, 0)))
	if low:
		return
	_old_bit(b, KitMesh.xf(Vector3(9.8, TOP, 7.6), Vector3(0, -20, 0)))


static func _tri(a: Vector3, b: Vector3, c: Vector3) -> Array:
	var idx := PackedInt32Array()
	KitMesh._emit_tri(idx, 0, 1, 2, a, b, c, Vector3.UP)
	return [PackedVector3Array([a, b, c]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]), PackedColorArray(), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), idx]


## Steps going down towards `dir` * z from `top`: n treads of depth `run`, all standing on a solid stair body.
static func steps(b: Geo, key: String, top: Vector3, dir: float, n: int, run: float, w: float, rise: float) -> void:
	for k: int in n:
		var y: float = top.y - rise * k / n
		var h: float = rise * (n - k) / n + 1.2
		b.box(key, Vector3(w, h if k > 0 else 0.4, run + 0.04), KitMesh.xf(Vector3(top.x, y - (h if k > 0 else 0.4) * 0.5, top.z + dir * (k + 0.5) * run)), 0.03)


## The first drill bit the miners wore out, on a plinth.
static func _old_bit(b: Geo, t: Transform3D) -> void:
	b.box("stone", Vector3(1.5, 0.6, 1.5), t * KitMesh.xf(Vector3(0, 0.3, 0)), 0.06)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([Vector3(0.62, 1.05, 1), Vector3(0.66, 1.35, 0), Vector3(0.42, 1.6, 1), Vector3(0.34, 2.3, 0), Vector3(0.4, 2.34, 1), Vector3(0.4, 2.5, 1), Vector3(0, 2.5, 0)]), 14), t)
	for k: int in 3:
		var c: Transform3D = t * Geo.pol(k * 120.0) * KitMesh.xf(Vector3(0, 0.98, 0.3), Vector3(128, 0, 0))
		b.add(RIG_DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.36, 0), Vector3(0.36, -0.3, 1), Vector3(0.4, -0.05, 1), Vector3(0.2, 0.3, 1), Vector3(0, 0.36, 1)]), 10), c)
		for r: int in 2:
			for q: int in 8:
				b.cube(STEEL, Vector3(0.07, 0.1, 0.12), c * Geo.pol(q * 45.0 + r * 22.0) * KitMesh.xf(Vector3(0, -0.12 + r * 0.24, 0.38 - r * 0.12)))
	b.drift(Vector3(0.7, 0.14, 0.7), t * KitMesh.xf(Vector3(0, 2.48, 0)))


## Metres of snow on the base's floor at (x, z). What gets swept grows with the stages.
static func snow_depth(x: float, z: float, stage: int) -> float:
	var n: float = 0.5 + 0.22 * sin(x * 0.55 + z * 0.31 + 1.3) + 0.16 * sin(x * 0.23 - z * 0.71 + 0.4) + 0.12 * sin(x * 1.1 + z * 0.9)
	var d: float = 0.16 + n * 0.42
	# The swept way in, and the working ground under the wheel.
	var way: float = smoothstep(2.9, 4.4, absf(x)) if z > -1.0 else 1.0
	var pit: float = clampf(maxf(absf(x) - 7.5, absf(z) - 2.4), 0.0, 1.5) / 1.5
	d *= minf(way, pit if stage > 1 else 1.0)
	if stage >= 2:
		d *= clampf(maxf(absf(x) - 8.6, absf(z) - 6.6), 0.0, 1.5) / 1.5     # the drives
	if stage >= 4:
		d *= clampf(maxf(absf(x) - 11.0, maxf(3.0 - z, z - 12.0)), 0.0, 1.6) / 1.6  # the plaza
	return d


static func snow_y(x: float, z: float, stage: int) -> float:
	var i: float = inside(x, z)
	if i > 0.0:
		var d: float = snow_depth(x, z, stage) * smoothstep(0.15, 1.3, i)
		return TOP - 0.1 + d * 1.0 if d > 0.02 else TOP - 0.25
	var n: float = 0.5 + 0.3 * sin(x * 0.42 + z * 0.2) + 0.2 * sin(z * 0.63 - x * 0.27 + 2.0)
	if z > 0.0 and absf(x) < STAIR_W * 0.5 + 0.9:
		return -1.2
	var lump: float = maxf(0.0, sin(x * 0.61 + 0.7) * sin(z * 0.53 + x * 0.17 + 1.1))
	return 0.42 + n * 0.4 + lump * 0.4 + i * (0.5 + 0.25 * n)


static func snow_field(stage: int, low: bool) -> Array:
	var step: float = 1.0 if low else 0.625
	var nx: int = int(40.0 / step)
	var nz: int = ceili(26.0 / step)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var hs := PackedFloat32Array()
	for j: int in nz + 1:
		for i: int in nx + 1:
			var x: float = -20.0 + i * step
			var z: float = minf(-13.0 + j * step, 13.0)
			var y: float = snow_y(x, z, stage)
			hs.append(y)
			v.append(Vector3(x, y, z))
			uv.append(Vector2(x, z))
	c.resize(v.size())
	c.fill(Color(0, 1, 0.5))
	var w: int = nx + 1
	for j: int in nz + 1:
		for i: int in w:
			var k: int = j * w + i
			var dx: float = hs[k + (1 if i < nx else 0)] - hs[k - (1 if i > 0 else 0)]
			var dz: float = hs[k + (w if j < nz else 0)] - hs[k - (w if j > 0 else 0)]
			n.append(Vector3(-dx, 2.0 * step, -dz).normalized())
	for j: int in nz:
		for i: int in nx:
			var k: int = j * w + i
			if maxf(maxf(hs[k], hs[k + 1]), maxf(hs[k + w], hs[k + w + 1])) < TOP - 0.2 and inside(v[k].x, v[k].z) > 0.6:
				continue
			idx.append_array([k, k + 1, k + w + 1, k, k + w + 1, k + w])
	return [v, n, c, uv, idx]


static func leg_xf(sx: float, sz: float) -> Array:
	var f := Vector3(FOOT.x * sx, FOOT.y, FOOT.z * sz)
	var h := Vector3(HEAD.x * sx, HEAD.y, HEAD.z * sz)
	var y: Vector3 = (h - f).normalized()
	var x: Vector3 = (Vector3.RIGHT * sx - y * y.dot(Vector3.RIGHT * sx)).normalized()
	return [f, h, x, x.cross(y) * signf((x.cross(y)).z * sz)]


static func leg_point(l: Array, k: float) -> Vector3:
	return (l[0] as Vector3).lerp(l[1], k)


static func legs(b: Geo, low: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_leg(b, leg_xf(sx, sz), low)
	# The bars of the A, front and back: a deep one low down, a light one above.
	for sz: float in [-1.0, 1.0]:
		_bar(b, 0.345, sz, 1.5, low)
		_bar(b, 0.70, sz, 0.95, low)
	_way_up(b, low)


static func _leg(b: Geo, l: Array, low: bool) -> void:
	var u: Vector3 = l[2]
	var w: Vector3 = l[3]
	var rings: Array = []
	for i: int in BAYS + 1:
		var k: float = 1.0 - pow(1.0 - float(i) / BAYS, 1.18)
		var h: float = lerpf(FOOT_W, HEAD_W, k) * 0.5
		var c: Vector3 = leg_point(l, k)
		rings.append([c + u * h + w * h, c - u * h + w * h, c - u * h - w * h, c + u * h - w * h])
	for q: int in 4:
		var out: Vector3 = [u + w, w - u, -u - w, u - w][q]
		b.girder(RIG, rings[0][q], rings[BAYS][q], 0.36, 0.36, (u if q % 2 == 0 else w), 0.05)
		b.box(DARK, Vector3(0.8, 0.22, 0.8), Transform3D(Basis.IDENTITY, (rings[0][q] as Vector3) + Vector3(0, 0.06, 0)), 0.04)
		if low:
			continue
		for i: int in range(1, BAYS):   # the plates where the bars meet
			b.cube(STEEL, Vector3(0.42, 0.5, 0.42), Transform3D(Basis(u, (l[1] - l[0]).normalized(), u.cross((l[1] - l[0]).normalized())), (rings[i][q] as Vector3) + out * 0.004))
	for i: int in BAYS + 1:
		for q: int in 4:
			var a: Vector3 = rings[i][q]
			var c: Vector3 = rings[i][(q + 1) % 4]
			var side: Vector3 = [w, -u, -w, u][q]
			b.beam(RIG, a, c, 0.2, 0.2, side)
			if i < BAYS:
				var a2: Vector3 = rings[i + 1][q]
				var c2: Vector3 = rings[i + 1][(q + 1) % 4]
				b.beam(RIG_DARK if q % 2 == 0 else STEEL, a, c2, 0.14, 0.12, side)
				b.beam(RIG_DARK if q % 2 == 0 else STEEL, c, a2, 0.14, 0.12, side)


## A lattice bar between the left and the right leg at k (0 foot, 1 head).
static func _bar(b: Geo, k: float, sz: float, deep: float, low: bool) -> void:
	var a: Vector3 = leg_point(leg_xf(-1.0, sz), k)
	var c: Vector3 = leg_point(leg_xf(1.0, sz), k)
	var half: float = lerpf(FOOT_W, HEAD_W, k) * 0.42
	var x0: float = a.x + half
	var x1: float = c.x - half
	var n: int = maxi(3, roundi((x1 - x0) / (deep * 1.25)))
	for dz: float in [-0.5, 0.5]:
		var z: float = a.z + dz * deep * 0.75
		b.girder(RIG, Vector3(x0, a.y + deep * 0.5, z), Vector3(x1, a.y + deep * 0.5, z), 0.26, 0.26, Vector3.BACK)
		b.girder(RIG, Vector3(x0, a.y - deep * 0.5, z), Vector3(x1, a.y - deep * 0.5, z), 0.26, 0.26, Vector3.BACK)
		for i: int in n:
			var xa: float = lerpf(x0, x1, float(i) / n)
			var xb: float = lerpf(x0, x1, float(i + 1) / n)
			var s: float = 1.0 if i % 2 == 0 else -1.0
			b.beam(STEEL, Vector3(xa, a.y - s * deep * 0.5, z), Vector3(xb, a.y + s * deep * 0.5, z), 0.13, 0.12, Vector3.BACK)
			b.beam(RIG, Vector3(xb, a.y - deep * 0.5, z), Vector3(xb, a.y + deep * 0.5, z), 0.13, 0.12, Vector3.BACK)
	for i: int in n + 1:
		var x: float = lerpf(x0, x1, float(i) / n)
		for y: float in [-0.5, 0.5]:
			b.beam(STEEL, Vector3(x, a.y + y * deep, a.z - deep * 0.38), Vector3(x, a.y + y * deep, a.z + deep * 0.38), 0.13, 0.12, Vector3.UP)
	var m: int = 3 if low else 6
	for i: int in m:   # snow on the walk along its top
		var w: float = (x1 - x0) / m
		b.drift(Vector3(w * (0.86 + 0.2 * b.rng.randf()), 0.12 + 0.12 * b.rng.randf(), deep * 0.75 + 0.3), KitMesh.xf(Vector3(x0 + (i + 0.5) * w, a.y + deep * 0.5 + 0.12, a.z)))


## The ladder up the front right leg, and the derrick man's board near its top.
static func _way_up(b: Geo, low: bool) -> void:
	var l: Array = leg_xf(1.0, 1.0)
	var y: Vector3 = (l[1] - l[0]).normalized()
	var u: Vector3 = l[2]
	var w: Vector3 = l[3]
	var ln: float = (l[0] as Vector3).distance_to(l[1])
	for s: float in [-0.26, 0.26]:
		b.beam(PALE, l[0] + w * (FOOT_W * 0.5 + 0.32) + u * s, l[1] + w * (HEAD_W * 0.5 + 0.32) + u * s, 0.07, 0.09, w)
	if not low:
		for i: int in int(ln / 0.45):
			var k: float = (i + 0.5) * 0.45 / ln
			var c: Vector3 = leg_point(l, k) + w * (lerpf(FOOT_W, HEAD_W, k) * 0.5 + 0.32)
			b.cube(PALE, Vector3(0.5, 0.05, 0.05), Transform3D(Basis(u, y, u.cross(y)), c))
	for sx: float in [-1.0, 1.0]:
		var m: Array = leg_xf(sx, 1.0)
		var c: Vector3 = leg_point(m, 0.7) + Vector3(sx * 1.35, 0, 0.1)
		b.box(DARK, Vector3(2.0, 0.14, 2.6), KitMesh.xf(c), 0.03)
		b.drift(Vector3(1.9, 0.16, 2.4), KitMesh.xf(c + Vector3(0, 0.06, 0)))
		for q: Array in [[Vector3(-0.9, 0, 1.25), Vector3(0.95, 0, 1.25)], [Vector3(0.95, 0, 1.25), Vector3(0.95, 0, -1.25)], [Vector3(0.95, 0, -1.25), Vector3(-0.9, 0, -1.25)]]:
			var a: Vector3 = c + (q[0] as Vector3) * Vector3(sx, 1, 1)
			var e: Vector3 = c + (q[1] as Vector3) * Vector3(sx, 1, 1)
			for h: float in [0.55, 1.05]:
				b.beam(PALE, a + Vector3(0, h, 0), e + Vector3(0, h, 0), 0.07, 0.07, Vector3.UP)
			for k: int in 3:
				var p: Vector3 = a.lerp(e, k * 0.5)
				b.beam(PALE, p, p + Vector3(0, 1.08, 0), 0.07, 0.07, Vector3.BACK)


## The bearings on the legs' heads, the spindle, and the hub (hub: around the origin, it turns).
static func bearings(b: Geo, low: bool) -> void:
	var c := Vector3(0, HUB_Y, 0)
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * HEAD.z
		b.box(RIG, Vector3(5.0, 1.0, 2.1), KitMesh.xf(Vector3(0, HUB_Y - 1.5, z)), 0.12)      # the head beam
		b.box(DARK, Vector3(3.6, 0.9, 1.9), KitMesh.xf(Vector3(0, HUB_Y - 0.6, z)), 0.1)
		b.drum(DARK, 1.75, z - 0.95, z + 0.95, 18 if low else 24, c, 0.12)
		for x: float in [-1.95, 1.95]:
			b.box(STEEL, Vector3(0.7, 0.5, 1.5), KitMesh.xf(Vector3(x, HUB_Y, z)), 0.06)
			for dz: float in [-0.5, 0.0, 0.5]:
				b.cyl(PALE, 0.11, 0.34, KitMesh.xf(Vector3(x, HUB_Y + 0.2, z + dz)), 0.02, 6)
		b.drift(Vector3(2.0, 0.3, 1.9), KitMesh.xf(Vector3(0, HUB_Y + 1.62, z)))
		for x: float in [-2.15, 2.15]:
			b.drift(Vector3(0.8, 0.22, 1.9), KitMesh.xf(Vector3(x, HUB_Y - 0.98, z)))
		# The cover plate with six ribs: the maker's mark, a snow star.
		var f: float = z + sz * 0.95
		b.drum(RIG, 1.45, minf(f, f + sz * 0.2), maxf(f, f + sz * 0.2), 24, c, 0.05)
		b.drum(PALE, 0.42, minf(f + sz * 0.2, f + sz * 0.5), maxf(f + sz * 0.2, f + sz * 0.5), 12, c, 0.06)
		for k: int in 6:
			var t: Transform3D = Transform3D(Basis.IDENTITY, c + Vector3(0, 0, f + sz * 0.26)) * Geo.turn(k * 60.0)
			b.cube(PALE, Vector3(0.14, 0.95, 0.14), t * KitMesh.xf(Vector3(0, 0.75, 0)))
			for s: float in [-1.0, 1.0]:
				b.cube(PALE, Vector3(0.1, 0.42, 0.12), t * KitMesh.xf(Vector3(s * 0.17, 0.98, 0), Vector3(0, 0, -s * 50.0)))


static func hub(b: Geo, low: bool) -> void:
	var n: int = 18 if low else 24
	b.drum(STEEL, 0.95, -4.0, 4.0, n)
	b.drum(DARK, 1.6, -3.0, 3.0, n)
	b.drum(PALE, 1.72, -0.5, 0.5, n)
	for sz: float in [-1.0, 1.0]:
		b.drum(PALE, 2.75, sz * 2.75 - 0.16, sz * 2.75 + 0.16, n + 4)
		b.drum(DARK, 2.35, sz * 2.75 - 0.24, sz * 2.75 + 0.24, n)
		for k: int in 18:
			var t: Transform3D = Geo.turn(k * 20.0)
			b.cube(DARK, Vector3(0.3, 0.42, 0.62), t * KitMesh.xf(Vector3(0, 2.72, sz * 2.75)))
			if k % 3 == 0:
				b.cube(STEEL, Vector3(0.14, 1.3, 1.1), t * KitMesh.xf(Vector3(0, 2.0, sz * 2.05)))
