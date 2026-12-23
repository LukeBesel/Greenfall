extends RefCounted
## [late] What the Rain Tree is built of (rain_tree.gd): the basin with its rim walk, island and causeway, the
## roots, the braided trunk with its water spiral, the branches. Radii and heights in metres.

const Geo := preload("rain_tree_geo.gd")
const Leaf := preload("rain_tree_leaf.gd")

const TOP: float = 1.05        # the rim walk, the island and the causeway
const POOL: float = 0.62       # the water
const BED: float = 0.3
const RIM_IN: float = 12.0
const RIM_OUT: float = 14.95
const ISLE: float = 5.4
const FOOT: float = -2.0
const STONES: int = 27         # of the rim; three of them leave room for the steps
const STAIRS: Array[float] = [0.0, 120.0, 240.0]
const HUB_Y: float = 8.8       # where the roots meet
const KNOT_Y: float = 30.0     # where the crown starts
const SPIRAL := Vector2(9.4, 27.8)   # the water spiral, foot and head
const PITCH: float = 6.4
const SPOUT_DEG: float = 94.0
const LOW_BRANCH: Array[float] = [60.0, 120.0, 180.0, 240.0, 300.0]


## The middle of the braid's pipes; they reach 0.8 m further out.
static func trunk_r(y: float) -> float:
	var t: float = clampf(y / 31.0, 0.0, 1.0)
	return 1.35 + 0.85 * pow(1.0 - t, 2.2) + 0.25 * smoothstep(0.82, 1.0, t)


static func spiral_deg(y: float) -> float:
	return SPOUT_DEG + (y - SPIRAL.x) / PITCH * 360.0


## Where a low branch leaves the trunk: midway between two turns of the spiral.
static func low_branch_y(deg: float) -> float:
	return SPIRAL.x + PITCH * ((deg - SPOUT_DEG) / 360.0 + 1.5)


## All leaves of a tier: {at, deg, s (scale), kind}.
static func leaves(tier: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match tier:
		"low":
			for d: float in LOW_BRANCH:
				out.append({"at": Geo.at(d, 6.8, low_branch_y(d) + 3.4), "deg": d, "s": 0.97, "kind": Leaf.DROOP})
		"bud":
			for i: int in 5:
				out.append({"at": Geo.at(i * 72.0 + 36.0, 1.7, KNOT_Y + 2.7), "deg": i * 72.0 + 36.0, "s": 0.56, "kind": Leaf.RISE})
		"wide":
			for i: int in 6:
				var d: float = 30.0 + i * 60.0
				out.append({"at": Geo.at(d, 11.4, 35.6 + 1.7 * (i % 2)), "deg": d, "s": 1.34 - 0.08 * (i % 2), "kind": Leaf.RISE})
		"mid":
			for i: int in 6:
				var d: float = i * 60.0
				out.append({"at": Geo.at(d, 9.0, 40.0 + 0.8 * ((i * 2) % 3)), "deg": d, "s": 1.1, "kind": Leaf.RISE})
		"high":
			for i: int in 5:
				var d: float = 36.0 + i * 72.0
				out.append({"at": Geo.at(d, 5.7, 43.9 + 0.8 * ((i * 2) % 3)), "deg": d, "s": 1.02, "kind": Leaf.DROOP})
		"top":
			for i: int in 3:
				var d: float = 90.0 + i * 120.0
				out.append({"at": Geo.at(d, 1.75, 47.6), "deg": d, "s": 0.66, "kind": Leaf.RISE})
	return out


static func leaf_xf(l: Dictionary) -> Transform3D:
	var s: float = l["s"]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l["deg"])) * Basis.from_scale(Vector3(s, s, s)), l["at"])


# --- The basin ----------------------------------------------------------------------------------

static func basin(b: Geo, low: bool) -> void:
	var step: float = 360.0 / STONES
	var wall: Array = Geo.stone(13.4, 15.05, FOOT, 0.2, step * 0.5, 0.05, 0.04, 1)
	var upper: Array = Geo.stone(13.4, 14.85, 0.2, TOP - 0.24, step * 0.5, 0.05, 0.02, 1)
	var cope: Array = Geo.stone(13.2, RIM_OUT, TOP - 0.24, TOP, step * 0.5, 0.05, 0.0, 2)
	var gap: Array = Geo.stone(13.2, 14.35, TOP - 0.24, TOP, step * 0.5, 0.04, 0.0, 2)
	var flag: Array = Geo.stone(RIM_IN, 13.2, TOP - 0.24, TOP, step * 0.25, 0.03, 0.0, 1)
	@warning_ignore("integer_division")
	for i: int in STONES:
		var t: Transform3D = Geo.pol(i * step)
		b.add("shell", wall, t)
		if i % (STONES / 3) == 0:
			b.add("shell", gap, t)
		else:
			b.add("shell", upper, t)
			b.add("shell", cope, t)
	for i: int in STONES * 2:
		b.add("shell", flag, Geo.pol((i + 0.5) * step * 0.5))
	b.ring(Geo.BRONZE, PackedVector3Array([Vector3(13.3, TOP - 0.02, 0), Vector3(13.29, TOP + 0.012, 1), Vector3(13.11, TOP + 0.012, 1), Vector3(13.1, TOP - 0.02, 0)]), 0.0, 360.0, 36 if low else 72)
	# The banks run down into the water like a beach.
	var n: int = 36 if low else 60
	b.ring("shell", PackedVector3Array([Vector3(RIM_IN + 0.02, TOP - 0.03, 0), Vector3(10.7, BED, 0)]), 0.0, 360.0, n)
	b.ring("shell", PackedVector3Array([Vector3(6.6, BED, 0), Vector3(ISLE - 0.02, TOP - 0.03, 0)]), 0.0, 360.0, n)
	var isle: Array = Geo.stone(2.0, ISLE, TOP - 0.2, TOP, 10.0, 0.03, 0.0, 2)
	for i: int in 18:
		b.add("shell", isle, Geo.pol(i * 20.0 + 10.0))
	b.ring("shell", PackedVector3Array([Vector3(3.6, TOP, 0), Vector3(3.6, TOP + 0.3, 0.6), Vector3(3.48, TOP + 0.4, 0.6), Vector3(3.3, TOP + 0.5, 0), Vector3(3.12, TOP + 1.0, 0), Vector3(2.7, TOP + 1.45, 0), Vector3(1.8, TOP + 1.7, 0)]), 0.0, 360.0, 24 if low else 36)
	# The causeway: four slabs on piers.
	for k: int in 4:
		var z: float = 5.75 + k * 1.75
		b.box("shell", Vector3(2.6, 0.24, 1.68), KitMesh.xf(Vector3(0, TOP - 0.12, z)), 0.05)
		if k > 0:
			for sx: float in [-0.9, 0.9]:
				b.cube("shell", Vector3(0.42, 1.2, 0.42), KitMesh.xf(Vector3(sx, 0.35, z - 0.87)))
	for d: float in STAIRS:
		_stairs(b, Geo.pol(d))
	# Low lamps along the outer edge.
	for d: float in lamp_degs():
		var t: Transform3D = Geo.pol(d) * KitMesh.xf(Vector3(0, TOP, 14.5))
		b.ring(Geo.TEAL, PackedVector3Array([Vector3(0.2, 0, 0), Vector3(0.2, 0.08, 1), Vector3(0.12, 0.12, 0), Vector3(0.1, 0.62, 0)]), 0.0, 360.0, 10, t)
		b.ring("trim:warm", PackedVector3Array([Vector3(0.105, 0.62, 0), Vector3(0.105, 0.78, 0)]), 0.0, 360.0, 10, t)
		b.ring(Geo.TEAL, PackedVector3Array([Vector3(0.1, 0.78, 0), Vector3(0.24, 0.79, 1), Vector3(0.22, 0.85, 1), Vector3(0.04, 0.94, 0), Vector3(0, 0.94, 0)]), 0.0, 360.0, 10, t)
	# The nozzles of the ring of jets.
	for d: float in jet_degs():
		var p: Vector3 = Geo.at(d, 11.25, 0.35)
		var q: Vector3 = Geo.at(d, 11.02, 0.98)
		b.bar(Geo.BRASS, p, q, 0.1, 8)
		b.bar(Geo.BRONZE, p, p.lerp(q, 0.55), 0.15, 8)


static func lamp_degs() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k: int in 3:
		for a: float in [13.5, 47.0, 73.0, 106.5]:
			out.append(k * 120.0 + a)
	return out


static func jet_degs() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in 12:
		out.append(15.0 + i * 30.0)
	return out


static func _stairs(b: Geo, t: Transform3D) -> void:
	var n: int = 9
	for i: int in n:
		var y: float = TOP - 0.162 * (i + 1)
		var z: float = 14.33 + 0.3 * i
		var low_y: float = FOOT if i % 3 == 2 or i == n - 1 else y - 0.6
		b.box("shell", Vector3(3.36, y - low_y, 0.34), t * KitMesh.xf(Vector3(0, (y + low_y) * 0.5, z + 0.15)), 0.03)
	for sx: float in [-1.0, 1.0]:
		b.box("shell", Vector3(0.5, TOP + 2.25, 1.3), t * KitMesh.xf(Vector3(sx * 1.92, (TOP + 0.25 - 2.0) * 0.5, 14.95)), 0.06)
		b.box("shell", Vector3(0.5, 2.6, 1.36), t * KitMesh.xf(Vector3(sx * 1.92, 0.6 - 1.3, 16.24)), 0.06)
		b.box("trim:warm", Vector3(0.03, 0.07, 0.8), t * KitMesh.xf(Vector3(sx * 1.66, 0.3, 16.24)))


# --- The roots ------------------------------------------------------------------------------------

const OUTER: Array[float] = [30.0, 90.0, 150.0, 210.0, 270.0, 330.0]
const INNER: Array[float] = [60.0, 120.0, 180.0, 240.0, 300.0]


static func outer_root(d: float) -> PackedVector2Array:
	var up: float = 0.45 * sin(d * 2.1)
	return PackedVector2Array([Vector2(1.7, HUB_Y + 0.6), Vector2(3.3, 7.0 + up), Vector2(6.4, 5.5 + up), Vector2(10.0, 5.2 + up), Vector2(13.2, 4.7 + up * 0.6), Vector2(15.3, 2.7), Vector2(15.85, 0.3), Vector2(15.9, -1.9)])


static func inner_root(d: float) -> PackedVector2Array:
	var up: float = 0.4 * sin(d * 1.3)
	return PackedVector2Array([Vector2(1.7, 7.4), Vector2(3.4, 5.9 + up), Vector2(5.3, 4.5 + up), Vector2(6.5, 2.6), Vector2(6.85, 0.7), Vector2(6.9, 0.0)])


static func roots(b: Geo, low: bool) -> void:
	var per: int = 2 if low else 4
	var sides: int = 6 if low else 9
	for i: int in OUTER.size():
		var p: PackedVector3Array = Geo.radial(OUTER[i], outer_root(OUTER[i]), per)
		b.bundle([Geo.TEAL, Geo.STEEL, Geo.TEAL], p, 0.5, 0.34, 0.42, 0.33, 0.9, sides)
		b.band(Geo.BRONZE, p, per * 2 + 1, 0.94, 0.3, 16)
		b.band(Geo.BRONZE, p, per * 4, 0.88, 0.3, 16)
		# The shoe that takes it into the ground, on sand or in the shallows.
		b.ring("shell", PackedVector3Array([Vector3(1.05, FOOT, 0), Vector3(1.0, 0.3, 0), Vector3(0.9, 0.5, 1), Vector3(0.55, 0.62, 0)]), 0.0, 360.0, 14, KitMesh.xf(Geo.at(OUTER[i], 15.86, 0)))
		_wheel(b, Geo.pol(OUTER[i]) * KitMesh.xf(Vector3(0, 1.75, 14.86), Vector3(-6, 0, 0)))
	for d: float in INNER:
		var p: PackedVector3Array = Geo.radial(d, inner_root(d), per)
		b.bundle([Geo.STEEL, Geo.TEAL, Geo.STEEL], p, 0.36, 0.28, 0.32, 0.26, 0.7, sides)
		b.band(Geo.BRONZE, p, per * 3, 0.68, 0.24)
		b.ring("shell", PackedVector3Array([Vector3(1.0, 0.2, 0), Vector3(0.9, 0.72, 1), Vector3(0.5, 0.86, 0)]), 0.0, 360.0, 14, KitMesh.xf(Geo.at(d, 6.87, 0)))


## An old valve wheel, off the dredging rigs.
static func _wheel(b: Geo, t: Transform3D) -> void:
	var p := PackedVector3Array()
	for k: int in 15:
		var a: float = TAU * k / 14.0
		p.append(t * Vector3(cos(a) * 0.36, sin(a) * 0.36, -0.1))
	b.pipe(Geo.BRASS, p, 0.04, 0.04, 6)
	for k: int in 3:
		var o := Vector3(cos(k * PI / 3.0), sin(k * PI / 3.0), 0) * 0.36
		b.bar(Geo.BRASS, t * (o + Vector3(0, 0, -0.1)), t * (-o + Vector3(0, 0, -0.1)), 0.026, 5)
	b.bar(Geo.BRONZE, t * Vector3(0, 0, -0.15), t * Vector3(0, 0, 0.7), 0.07, 8)


# --- The trunk ------------------------------------------------------------------------------------

## The braid from y0 to y1: five pipes wind each way, over and under each other in turn.
static func braid(b: Geo, y0: float, y1: float, low: bool, curl: bool) -> void:
	var w: float = 0.38
	var dy: float = 0.62 if low else 0.54
	var n: int = maxi(int(ceil((y1 - y0) / dy)), 2)
	for dir: float in [1.0, -1.0]:
		for k: int in 5:
			var p := PackedVector3Array()
			for i: int in n + 1:
				var y: float = lerpf(y0, y1, float(i) / n)
				var a: float = dir * w * y + TAU * k / 5.0
				var r: float = trunk_r(y) + dir * 0.4 * cos(5.0 * w * y)
				p.append(Vector3(sin(a) * r, y, cos(a) * r))
			if curl:  # each pipe leans out and ends in an open mouth
				var a: float = dir * w * y1 + TAU * k / 5.0
				for q: Vector2 in [Vector2(2.15, 0.6), Vector2(2.6, 1.15), Vector2(3.15, 1.5), Vector2(3.7, 1.55)]:
					p.append(Vector3(sin(a) * q.x, y1 + q.y, cos(a) * q.x))
			b.pipe(Geo.TEAL if dir > 0.0 else Geo.STEEL, p, 0.4, 0.4 if not curl else 0.33, 6 if low else 8)
			if curl:
				var m: int = p.size() - 1
				b.band(Geo.BRASS, p, m, 0.42, 0.24)
	# The pale core, wet all the way down and lit from inside by night.
	var core := PackedVector3Array()
	for i: int in 9:
		var y: float = lerpf(y0 - 0.2, y1 + 0.2, i / 8.0)
		core.append(Vector3(trunk_r(y) - 0.62, y, 0))
	b.ring("core", core, 0.0, 360.0, 14 if low else 22)


static func mouths() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for dir: float in [1.0, -1.0]:
		for k: int in 5:
			var a: float = dir * 0.38 * HUB_Y + TAU * k / 5.0
			out.append(Vector3(sin(a) * 3.8, HUB_Y + 1.55, cos(a) * 3.8))
	return out


static func hub(b: Geo, low: bool) -> void:
	b.ring("shell", PackedVector3Array([Vector3(1.3, HUB_Y - 2.4, 0), Vector3(2.3, HUB_Y - 1.7, 0), Vector3(2.62, HUB_Y - 1.0, 1), Vector3(2.62, HUB_Y - 0.5, 1), Vector3(2.3, HUB_Y - 0.1, 0), Vector3(1.2, HUB_Y + 0.1, 0)]), 0.0, 360.0, 20 if low else 32)


## The bowl of the first stage's crown fountain.
static func bowl(b: Geo, low: bool) -> void:
	b.ring("shell", PackedVector3Array([Vector3(0.7, HUB_Y - 0.2, 0), Vector3(1.0, HUB_Y + 0.5, 0), Vector3(1.75, HUB_Y + 1.1, 0), Vector3(1.85, HUB_Y + 1.25, 1), Vector3(1.6, HUB_Y + 1.28, 1), Vector3(1.0, HUB_Y + 0.95, 0), Vector3(0, HUB_Y + 0.8, 0)]), 0.0, 360.0, 20 if low else 32)


## The knot of pale concrete at the head of the trunk that the crown grows from.
static func knot(b: Geo, low: bool) -> void:
	b.ring("shell", PackedVector3Array([Vector3(1.2, KNOT_Y - 1.7, 0), Vector3(2.2, KNOT_Y - 0.7, 0), Vector3(2.75, KNOT_Y + 0.4, 0), Vector3(2.85, KNOT_Y + 0.8, 1), Vector3(2.7, KNOT_Y + 1.1, 1), Vector3(1.9, KNOT_Y + 1.5, 0), Vector3(0.9, KNOT_Y + 2.4, 0), Vector3(0, KNOT_Y + 2.6, 0)]), 0.0, 360.0, 20 if low else 32)
	b.ring(Geo.BRONZE, PackedVector3Array([Vector3(2.2, KNOT_Y - 0.95, 0), Vector3(2.4, KNOT_Y - 0.9, 1), Vector3(2.5, KNOT_Y - 0.55, 1), Vector3(2.3, KNOT_Y - 0.45, 0)]), 0.0, 360.0, 20 if low else 32)


static func spiral_in(y: float) -> float:
	return trunk_r(y) + 0.72


const TROUGH: float = 1.25     # its width, lip to lip


## The channel's middle: f 0 to 1 down the spiral, 1 to 2 the run-out, which swings away from the trunk and throws
## the water clear of the island.
static func channel(f: float) -> Vector3:
	var y: float = lerpf(SPIRAL.y, SPIRAL.x, minf(f, 1.0))
	var e: float = maxf(f - 1.0, 0.0)
	return Geo.at(spiral_deg(y) - 46.0 * e, spiral_in(y) + 0.62 + 2.5 * pow(e, 1.7), y - 0.5 * e)


## The open channel round the trunk, from the knot down to its mouth, and the water in it.
static func spiral(b: Geo, low: bool) -> void:
	var sec: PackedVector2Array = [Vector2(0.0, 0.1), Vector2(0.12, -0.32), Vector2(0.45, -0.5), Vector2(0.95, -0.42), Vector2(TROUGH, 0.0), Vector2(TROUGH, 0.1), Vector2(TROUGH - 0.12, 0.1), Vector2(0.9, -0.24), Vector2(0.45, -0.3), Vector2(0.14, 0.1)]
	var n: int = 48 if low else 84
	var more: int = 6 if low else 12
	var g := Geo.Grid.new()
	var wg := Geo.Grid.new()
	var m: int = sec.size()
	var along: float = 0.0
	var was: Vector3 = channel(0.0)
	for i: int in n + more + 1:
		var f: float = float(i) / n if i <= n else 1.0 + float(i - n) / more
		var p: Vector3 = channel(f)
		var o: Vector3 = _channel_side(f)
		along += p.distance_to(was)
		was = p
		for k: int in m:
			var e: Vector2 = sec[(k + 1) % m] - sec[k]
			for q: int in 2:
				var s: Vector2 = sec[(k + q) % m]
				g.v.append(p + o * (s.x - 0.62) + Vector3(0, s.y, 0))
				g.n.append((o * e.y + Vector3(0, -e.x, 0)).normalized())
				g.c.append(Color(1.0 if s.y > 0.05 else 0.0, 1, 0.5))
				g.uv.append(Vector2(along, s.x))
		for q: int in 2:
			wg.v.append(p + o * (-0.52 if q == 0 else 0.52) + Vector3(0, -0.03, 0))
			wg.n.append(Vector3.UP)
			wg.c.append(Color(1, 0, 0))
			wg.uv.append(Vector2(q, along))
		if i > 0:
			var c: int = i * m * 2
			for k: int in m:
				g.face(c + k * 2 - m * 2, c + k * 2, c + k * 2 + 1, c + k * 2 + 1 - m * 2)
			wg.face(i * 2 - 2, i * 2, i * 2 + 1, i * 2 - 1)
		if i % 5 == 0 and i < n:
			b.bar(Geo.BRONZE, p - o * 1.2 + Vector3(0, -1.25, 0), p + o * 0.2 + Vector3(0, -0.44, 0), 0.1, 6)
	b.add("shell", g.arrays())
	b.add("pool", wg.arrays())
	var tip: Vector3 = channel(1.8)
	b.bar(Geo.BRONZE, tip * Vector3(0.36, 1, 0.36) + Vector3(0, -2.3, 0), tip + Vector3(0, -0.44, 0), 0.16, 8)


static func _channel_side(f: float) -> Vector3:
	var d: Vector3 = channel(minf(f + 0.004, 2.0)) - channel(maxf(f - 0.004, 0.0))
	return Vector3(d.z, 0, -d.x).normalized()


## The mouth's lip, end to end, and the way the water leaves it.
static func spout() -> Array[Vector3]:
	var p: Vector3 = channel(2.0) + Vector3(0, -0.05, 0)
	var o: Vector3 = _channel_side(2.0)
	return [p - o * 0.5, p + o * 0.5, Vector3(-o.z, 0, o.x)]


# --- The branches -----------------------------------------------------------------------------------

static func low_branches(b: Geo, low: bool) -> void:
	for d: float in LOW_BRANCH:
		var y: float = low_branch_y(d)
		var p: PackedVector3Array = Geo.radial(d, PackedVector2Array([Vector2(0.9, y - 0.9), Vector2(2.4, y - 0.1), Vector2(4.4, y + 0.55), Vector2(6.1, y + 1.5), Vector2(6.8, y + 3.05)]), 2 if low else 4)
		b.bundle([Geo.TEAL, Geo.STEEL, Geo.TEAL], p, 0.4, 0.2, 0.34, 0.2, 0.8, 6 if low else 8)
		b.band(Geo.BRONZE, p, 3 if low else 6, 0.76, 0.3)
		b.band(Geo.BRONZE, p, 7 if low else 14, 0.46, 0.2)


static func crown(b: Geo, low: bool) -> void:
	var per: int = 2 if low else 4
	var sides: int = 6 if low else 7
	# The leader goes on up, a slimmer braid.
	var up := PackedVector3Array()
	for i: int in (12 if low else 26):
		var f: float = i / (11.0 if low else 25.0)
		up.append(Vector3(0.35 * sin(f * 4.0), lerpf(KNOT_Y, 46.6, f), 0.35 * sin(f * 3.0 + 1.0)))
	b.bundle([Geo.TEAL, Geo.STEEL, Geo.TEAL, Geo.STEEL, Geo.TEAL], up, 1.05, 0.5, 0.46, 0.28, 1.7, sides)
	b.band(Geo.BRONZE, up, up.size() - 2, 0.86, 0.4)
	for l: Dictionary in leaves("wide"):
		var e: Vector3 = l["at"]
		var y: float = e.y - 0.55
		var p: PackedVector3Array = Geo.radial(l["deg"], PackedVector2Array([Vector2(1.2, KNOT_Y - 0.4), Vector2(3.4, KNOT_Y + 1.5), Vector2(6.6, KNOT_Y + 2.5 + 0.4 * (y - 35.0)), Vector2(9.7, y - 1.9), Vector2(11.4, y)]), per)
		b.bundle([Geo.TEAL, Geo.STEEL, Geo.TEAL], p, 0.52, 0.26, 0.44, 0.25, 1.0, sides)
		b.band(Geo.BRONZE, p, per + 1, 0.96, 0.34)
		b.band(Geo.BRONZE, p, per * 3, 0.74, 0.28)
	for l: Dictionary in leaves("mid"):
		var y: float = (l["at"] as Vector3).y - 0.5
		var p: PackedVector3Array = Geo.radial(l["deg"], PackedVector2Array([Vector2(0.4, y - 7.0), Vector2(2.4, y - 5.0), Vector2(5.4, y - 3.4), Vector2(8.3, y - 1.7), Vector2(9.0, y)]), per)
		b.bundle([Geo.STEEL, Geo.TEAL, Geo.TEAL], p, 0.42, 0.22, 0.36, 0.22, 0.9, 6)
		b.band(Geo.BRONZE, p, per * 2, 0.74, 0.26)
	for l: Dictionary in leaves("high"):
		var y: float = (l["at"] as Vector3).y - 0.45
		var p: PackedVector3Array = Geo.radial(l["deg"], PackedVector2Array([Vector2(0.3, y - 6.0), Vector2(1.9, y - 4.0), Vector2(4.0, y - 2.4), Vector2(5.4, y - 1.2), Vector2(5.7, y)]), per)
		b.bundle([Geo.STEEL, Geo.TEAL, Geo.STEEL], p, 0.36, 0.18, 0.3, 0.18, 0.8, 6)
		b.band(Geo.BRONZE, p, per * 2, 0.6, 0.24)
	for l: Dictionary in leaves("top"):
		var p: PackedVector3Array = Geo.radial(l["deg"], PackedVector2Array([Vector2(0.2, 45.4), Vector2(0.9, 46.4), Vector2(1.6, 46.9), Vector2(1.75, 47.4)]), per)
		b.pipe(Geo.TEAL, p, 0.34, 0.24, sides)


static func bud(b: Geo, low: bool) -> void:
	for l: Dictionary in leaves("bud"):
		var p: PackedVector3Array = Geo.radial(l["deg"], PackedVector2Array([Vector2(0.7, KNOT_Y + 1.0), Vector2(1.3, KNOT_Y + 1.7), Vector2(1.7, KNOT_Y + 2.5)]), 3)
		b.pipe(Geo.TEAL, p, 0.36, 0.26, 6 if low else 8)
