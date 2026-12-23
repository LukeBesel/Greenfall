extends RefCounted
## [late works] The Palm House's fittings: pool, cascade, bridges, benches and lamps (stage 2), the gallery with
## its ramps, the front garden and the hanging lanterns (stage 3). House space as in palm_house_frame.gd.

const Geo := preload("res://planet/late/ochre/palm_house_geo.gd")
const Frame := preload("res://planet/late/ochre/palm_house_frame.gd")

const FOUNTAIN := Vector3(0, 0, 5.3)
const WATER_Y := -0.07
const BRIDGES: PackedFloat32Array = [2.7, -6.5]
const STEP := 1.5
const STEPS := 5
const FRONT_Y := -0.85               ## where the front garden's kerbs stand
const RILL_X := 4.25                 ## the spring's two channels out into the yard, one each side of the ramp
const RILL_Y := -0.16
const BASIN := Vector3(4.35, -0.44, 20.0)


static func step_y(i: int) -> float:
	return 2.15 - 0.44 * i


static func step_z(i: int) -> float:
	return -15.5 + STEP * i


static func step_half(i: int) -> float:
	return 1.05


# --- Stage 2 ----------------------------------------------------------------------------------

static func spring_stone(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	g.col = Color(0, 1, 1, 1)
	var hw: float = Frame.POOL.x
	var z0: float = Frame.POOL.y
	var z1: float = Frame.POOL.z
	# Basin: its floor, its walls and a flat coping.
	g.block = Vector2(0.8, 0.8)
	g.floor_poly(PackedVector3Array([Vector3(-hw, -0.24, z0), Vector3(hw, -0.24, z0), Vector3(hw, -0.24, z1), Vector3(-hw, -0.24, z1)]))
	g.block = Vector2(1.05, 9.0)
	g.col.r = 1.0  # the coping is of paler stone
	for side: float in [-1.0, 1.0]:
		var f: Array[Transform3D] = []
		for z: float in [z1, z0 + 0.42]:
			f.append(Transform3D(Basis.IDENTITY, Vector3(side * (hw + 0.17), 0, z)))
		g.sweep(f, Frame.rect(-0.25, -0.26, 0.25, 0.07), true, PackedFloat32Array(), true)
	var cross: Array[Transform3D] = []
	for x: float in [-hw - 0.42, hw + 0.42]:
		cross.append(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0, z0 + 0.17)))
	g.sweep(cross, Frame.rect(-0.25, -0.26, 0.25, 0.075), true, PackedFloat32Array(), true)
	g.col.r = 0.0
	# Two flat bridges.
	for z: float in BRIDGES:
		var f: Array[Transform3D] = []
		for x: float in [-hw - 0.5, hw + 0.5]:
			f.append(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0, z)))
		g.block = Vector2(0.84, 1.25)
		g.sweep(f, PackedVector2Array([Vector2(-1.2, -0.05), Vector2(1.2, -0.05), Vector2(1.2, 0.08), Vector2(1.16, 0.11), Vector2(-1.16, 0.11), Vector2(-1.2, 0.08)]), true, PackedFloat32Array(), true)
	# The fountain: a foot in the pool, a bowl a robot can look into.
	g.block = Vector2.ZERO
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.62, -0.24, 0), Vector3(0.62, 0.02, 0), Vector3(0.5, 0.07, 0.8), Vector3(0.24, 0.12, 0), Vector3(0.19, 0.3, 0), Vector3(0.26, 0.4, 0), Vector3(0.7, 0.52, 0), Vector3(0.94, 0.68, 0.6), Vector3(0.97, 0.74, 1), Vector3(0.9, 0.76, 1), Vector3(0.84, 0.71, 0), Vector3(0.4, 0.6, 0), Vector3(0.0, 0.58, 0)]), 12 if low else 24), KitMesh.xf(FOUNTAIN))
	# The cascade: five steps, each a trough with a lip, between cheeks of cut stone.
	for i: int in STEPS:
		var h: float = step_half(i)
		var y: float = step_y(i)
		var z: float = step_z(i)
		g.block = Vector2(0.72, 0.36)
		var f: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0, 0, z + STEP)), Transform3D(Basis.IDENTITY, Vector3(0, 0, z - 0.02))]
		g.sweep(f, Frame.rect(-h, -0.02, h, y - 0.1), true, PackedFloat32Array(), true)
		g.block = Vector2.ZERO
		g.box(Vector3(h * 2.0, 0.16, 0.16), KitMesh.xf(Vector3(0, y - 0.05, z + STEP - 0.06)), 0.04)
		for side: float in [-1.0, 1.0]:
			g.box(Vector3(0.4, y + 0.24, STEP - 0.03), KitMesh.xf(Vector3(side * (h + 0.17), (y + 0.24) * 0.5 - 0.02, z + STEP * 0.5)), 0.045)
	_rills(g)
	return g


## Out into the yard: from a spout in the front wall a raised channel runs beside the ramp to a square basin.
static func _rills(g: RefCounted) -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = side * RILL_X
		var b := Vector3(side * BASIN.x, 0, BASIN.z)
		g.block = Vector2(0.9, 0.36)
		g.box(Vector3(1.0, 1.9, 4.5), KitMesh.xf(Vector3(x, -1.28, 16.75)), 0.02)        # channel bed
		g.box(Vector3(1.6, 1.6, 2.0), KitMesh.xf(Vector3(b.x, -1.5, b.z)), 0.02)            # basin bed
		for q: float in [-1.0, 1.0]:
			g.box(Vector3(0.24, 2.0, 4.55), KitMesh.xf(Vector3(x + q * 0.55, -1.15, 16.77)), 0.03)
			g.box(Vector3(0.26, 2.0, 2.2), KitMesh.xf(Vector3(b.x + q * 0.84, -1.35, b.z)), 0.03)
		g.box(Vector3(1.7, 2.0, 0.26), KitMesh.xf(Vector3(b.x, -1.35, b.z + 0.98)), 0.03)
		g.block = Vector2.ZERO
		g.col.r = 1.0
		for q: float in [-1.0, 1.0]:
			g.box(Vector3(0.32, 0.1, 4.5), KitMesh.xf(Vector3(x + q * 0.55, -0.1, 16.75)), 0.03)
			g.box(Vector3(0.36, 0.1, 2.3), KitMesh.xf(Vector3(b.x + q * 0.84, -0.32, b.z)), 0.03)
		g.box(Vector3(2.04, 0.1, 0.36), KitMesh.xf(Vector3(b.x, -0.32, b.z + 0.98)), 0.03)
		g.box(Vector3(0.9, 0.14, 0.16), KitMesh.xf(Vector3(x, -0.22, 19.0)), 0.03)          # lip into the basin
		# The spout: a stone block on the wall with a trough of its own.
		g.box(Vector3(1.0, 0.5, 0.3), KitMesh.xf(Vector3(x, 0.62, 14.6)), 0.04)
		g.box(Vector3(0.56, 0.16, 0.6), KitMesh.xf(Vector3(x, 0.6, 14.85)), 0.03)
		g.col.r = 0.0


static func water_quad(g: RefCounted, a: Vector3, b: Vector3, c: Vector3, d: Vector3, y0: float, y1: float, fall0: float, fall1: float, up: Vector3) -> void:
	g.strip(PackedVector3Array([a, b]), PackedVector3Array([c, d]), PackedVector3Array([up, up]), PackedVector3Array([up, up]),
		PackedVector2Array([Vector2(0, y0), Vector2(1, y0)]), PackedVector2Array([Vector2(0, y1), Vector2(1, y1)]), Color(fall0, 0, 0), Color(fall1, 0, 0))


## Water that runs: the cascade's sheets and the fountain's bell (ochre_flow.gdshader).
static func running(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var s: float = 0.0
	for i: int in STEPS:
		var h: float = step_half(i) - 0.02
		var y: float = step_y(i) + 0.045
		var z: float = step_z(i)
		var foot: float = step_y(i + 1) + 0.045 if i < STEPS - 1 else WATER_Y
		var zl: float = z + STEP
		water_quad(g, Vector3(-h, y, z + (0.14 if i > 0 else 0.0)), Vector3(h, y, z + (0.14 if i > 0 else 0.0)), Vector3(-h, y, zl - 0.02), Vector3(h, y, zl - 0.02), s, s + STEP, 0.12 if i > 0 else 0.0, 0.0, Vector3.UP)
		s += STEP
		var out := Vector3(0, 0.3, 1).normalized()
		water_quad(g, Vector3(-h, y, zl - 0.02), Vector3(h, y, zl - 0.02), Vector3(-h, y - 0.06, zl + 0.07), Vector3(h, y - 0.06, zl + 0.07), s, s + 0.12, 0.0, 0.5, out)
		water_quad(g, Vector3(-h, y - 0.06, zl + 0.07), Vector3(h, y - 0.06, zl + 0.07), Vector3(-h, foot, zl + 0.13), Vector3(h, foot, zl + 0.13), s + 0.12, s + 0.5, 0.5, 0.95, Vector3.BACK)
		s += 0.5
	# The rills: out of the spout, along the channel, over the lip into the basin, and a low jet there.
	for side: float in [-1.0, 1.0]:
		var x: float = side * RILL_X
		water_quad(g, Vector3(x - 0.2, 0.7, 14.75), Vector3(x + 0.2, 0.7, 14.75), Vector3(x - 0.2, 0.69, 15.14), Vector3(x + 0.2, 0.69, 15.14), 0.0, 0.4, 0.2, 0.5, Vector3.UP)
		water_quad(g, Vector3(x - 0.2, 0.69, 15.14), Vector3(x + 0.2, 0.69, 15.14), Vector3(x - 0.22, RILL_Y, 15.34), Vector3(x + 0.22, RILL_Y, 15.34), 0.4, 1.2, 0.5, 1.0, Vector3.BACK)
		water_quad(g, Vector3(x - 0.44, RILL_Y, 14.6), Vector3(x + 0.44, RILL_Y, 14.6), Vector3(x - 0.44, RILL_Y, 19.08), Vector3(x + 0.44, RILL_Y, 19.08), 0.0, 4.4, 0.25, 0.1, Vector3.UP)
		water_quad(g, Vector3(x - 0.42, RILL_Y, 19.08), Vector3(x + 0.42, RILL_Y, 19.08), Vector3(x - 0.42, BASIN.y, 19.22), Vector3(x + 0.42, BASIN.y, 19.22), 4.4, 4.8, 0.5, 1.0, Vector3.BACK)
	# The bell: up through the middle, over, down into the bowl; and what runs over the rim.
	var sides: int = 12 if low else 20
	var prof: Array[Vector3] = [Vector3(0.05, 0.6, 0.9), Vector3(0.04, 1.2, 1.0), Vector3(0.1, 1.3, 1.0), Vector3(0.24, 1.27, 0.95), Vector3(0.38, 1.1, 0.95), Vector3(0.47, 0.88, 1.0), Vector3(0.52, 0.7, 1.0)]
	var spill: Array[Vector3] = [Vector3(0.02, 0.7, 0.05), Vector3(0.87, 0.715, 0.0)]
	for part: Array in [[prof, FOUNTAIN], [spill, FOUNTAIN], [prof, Vector3(BASIN.x, -1.04, BASIN.z)], [prof, Vector3(-BASIN.x, -1.04, BASIN.z)]]:
		var line: Array[Vector3] = part[0]
		var foot_at: Vector3 = part[1]
		for i: int in line.size() - 1:
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			var nn := PackedVector3Array()
			var ua := PackedVector2Array()
			var ub := PackedVector2Array()
			var d := Vector2(line[i + 1].x - line[i].x, line[i + 1].y - line[i].y).normalized()
			for k: int in sides + 1:
				var t: float = TAU * k / sides
				var o := Vector3(cos(t), 0, sin(t))
				a.append(foot_at + o * line[i].x + Vector3(0, line[i].y, 0))
				b.append(foot_at + o * line[i + 1].x + Vector3(0, line[i + 1].y, 0))
				nn.append((o * absf(d.y) + Vector3.UP * absf(d.x)).normalized())
				var u: float = 0.25 + 0.5 * absf(fposmod(k / float(sides) * 3.0, 1.0) * 2.0 - 1.0)
				ua.append(Vector2(u, i * 0.2))
				ub.append(Vector2(u, i * 0.2 + 0.2))
			g.strip(a, b, nn, nn, ua, ub, Color(line[i].z, 0, 0), Color(line[i + 1].z, 0, 0))
	return g


## The still pool. UV: metres from the fountain; UV2.x: 1 at the rim.
static func pool() -> RefCounted:
	var g: RefCounted = Geo.new()
	var hw: float = Frame.POOL.x
	var xs: PackedFloat32Array = [-hw, -hw * 0.6, 0.0, hw * 0.6, hw]
	for i: int in 4:
		var rows: Array = [PackedVector3Array(), PackedVector3Array()]
		var us: Array = [PackedVector2Array(), PackedVector2Array()]
		var up := PackedVector3Array()
		for j: int in 13:
			var z: float = lerpf(Frame.POOL.y, Frame.POOL.z, j / 12.0)
			for q: int in 2:
				rows[q].append(Vector3(xs[i + q], WATER_Y, z))
				us[q].append(Vector2(xs[i + q], z - FOUNTAIN.z))
			up.append(Vector3.UP)
		var at: int = g.uv2.size()
		g.strip(rows[0], rows[1], up, up, us[0], us[1], Color.WHITE, Color.WHITE)
		for q: int in 2:
			for j: int in 13:
				g.uv2[at + q * 13 + j] = Vector2(1.0 if absf(xs[i + q]) > hw - 0.01 else 0.35 if xs[i + q] != 0.0 else 0.0, 0)
	for side: float in [-1.0, 1.0]:  # the two basins in the yard
		var c := Vector3(side * BASIN.x, BASIN.y, BASIN.z)
		var at: int = g.uv2.size()
		g.strip(PackedVector3Array([c + Vector3(-0.72, 0, -0.98), c + Vector3(0.72, 0, -0.98)]), PackedVector3Array([c + Vector3(-0.72, 0, 0.9), c + Vector3(0.72, 0, 0.9)]), PackedVector3Array([Vector3.UP, Vector3.UP]), PackedVector3Array([Vector3.UP, Vector3.UP]),
			PackedVector2Array([Vector2(-0.72, -0.98), Vector2(0.72, -0.98)]), PackedVector2Array([Vector2(-0.72, 0.9), Vector2(0.72, 0.9)]), Color.WHITE, Color.WHITE)
		for j: int in 4:
			g.uv2[at + j] = Vector2(0.6, 0)
	return g


## A bench 1.9 m long, facing +Z.
static func bench() -> RefCounted:
	var g: RefCounted = Frame.iron()
	g.paint = Color(Frame.VERD, 0.0)
	for x: float in [-0.78, 0.78]:
		var leg: Array[Transform3D] = []
		for p: Vector2 in [Vector2(0.26, 0.0), Vector2(0.2, 0.22), Vector2(0.24, 0.42), Vector2(-0.16, 0.4), Vector2(-0.24, 0.62), Vector2(-0.33, 0.9)]:
			leg.append(Transform3D(Basis.IDENTITY, Vector3(x, p.y, p.x)))
		for i: int in leg.size() - 1:
			Frame.bar(g, leg[i].origin, leg[i + 1].origin, Vector3.RIGHT, 0.05, 0.05)
		Frame.bar(g, Vector3(x, 0.4, -0.14), Vector3(x, 0.0, -0.24), Vector3.RIGHT, 0.05, 0.05)
		Frame.bar(g, Vector3(x, 0.64, 0.24), Vector3(x, 0.66, -0.26), Vector3.RIGHT, 0.045, 0.05)
		Frame.bar(g, Vector3(x, 0.42, 0.22), Vector3(x, 0.64, 0.24), Vector3.RIGHT, 0.045, 0.045)
	g.paint = Color(Frame.WOOD, KitMat.WOOD_FLAG)
	for i: int in 3:
		g.box(Vector3(1.9, 0.035, 0.125), KitMesh.xf(Vector3(0, 0.445, 0.195 - i * 0.145)), 0.01)
	for i: int in 2:
		g.box(Vector3(1.9, 0.13, 0.03), KitMesh.xf(Vector3(0, 0.62 + i * 0.17, -0.22 - i * 0.06), Vector3(-18, 0, 0)), 0.01)
	return g


static func benches() -> RefCounted:
	var g: RefCounted = Frame.iron()
	var one: RefCounted = bench()
	for t: Transform3D in bench_places():
		g.add(one, t)
	return g


static func bench_places() -> Array[Transform3D]:
	return [KitMesh.xf(Vector3(5.8, 0, 9.0)), KitMesh.xf(Vector3(-5.8, 0, 9.0)), KitMesh.xf(Vector3(6.6, 0, 13.35), Vector3(0, 180, 0)), KitMesh.xf(Vector3(-6.6, 0, 13.35), Vector3(0, 180, 0)),
		KitMesh.xf(Vector3(3.55, 0, -14.2), Vector3(0, -52, 0)), KitMesh.xf(Vector3(-3.55, 0, -14.2), Vector3(0, 52, 0))]


## A lamp on a post, 2.7 m: its iron and its glass.
static func lamp_iron() -> RefCounted:
	var g: RefCounted = Frame.iron()
	g.paint = Color(Frame.VERD.darkened(0.25), 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.15, -0.5, 0), Vector3(0.15, 0.1, 0), Vector3(0.075, 0.2, 0), Vector3(0.09, 0.46, 0), Vector3(0.045, 0.54, 0), Vector3(0.035, 1.98, 0), Vector3(0.075, 2.04, 0), Vector3(0.04, 2.1, 0), Vector3(0.15, 2.22, 0), Vector3(0, 2.24, 0)]), 7), Transform3D.IDENTITY)
	for i: int in 4:
		var d := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
		Frame.bar(g, d * 0.13 + Vector3(0, 2.22, 0), d * 0.19 + Vector3(0, 2.62, 0), d, 0.018, 0.018)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, 2.6, 0), Vector3(0.24, 2.6, 0), Vector3(0.23, 2.65, 0), Vector3(0.06, 2.8, 0), Vector3(0.0, 2.96, 0)]), 8), Transform3D.IDENTITY)
	return g


static func lamp_glass() -> RefCounted:
	var g: RefCounted = Geo.new()
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.09, 2.24, 0), Vector3(0.15, 2.42, 0), Vector3(0.11, 2.6, 0)]), 8), Transform3D.IDENTITY)
	return g


static func lamp_places(stage: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for z: float in [8.0, 4.4, 1.0, -3.6]:
			out.append(KitMesh.xf(Vector3(side * 4.5, 0.42, z)))
		out.append(KitMesh.xf(Vector3(side * 3.3, -0.62, 17.6)))
		if stage >= 3:
			out.append(KitMesh.xf(Vector3(side * 3.3, -1.02, 20.6)))
	return out


## A hanging lantern: origin at its hook, `drop` of rod, a many-sided glass under a small copper roof.
static func pendant_iron(drop: float) -> RefCounted:
	var g: RefCounted = Frame.iron()
	g.paint = Color(Frame.BRONZE, 0.0)
	g.rod(Vector3.ZERO, Vector3(0, -drop, 0), 0.014, 5)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.0, 0), Vector3(0.06, 0.02, 0), Vector3(0.0, 0.08, 0)]), 6), Transform3D.IDENTITY)
	var t := KitMesh.xf(Vector3(0, -drop, 0))
	g.paint = Color(Frame.VERD, 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.33, -0.23, 0), Vector3(0.31, -0.18, 0), Vector3(0.07, 0.03, 0), Vector3(0.0, 0.14, 0)]), 8), t)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.95, 0), Vector3(0.19, -0.76, 0)]), 8), t)
	for i: int in 4:
		var d := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
		Frame.bar(g, t * (d * 0.175 + Vector3(0, -0.76, 0)), t * (d * 0.285 + Vector3(0, -0.22, 0)), d, 0.018, 0.018)
	return g


static func pendant_glass(drop: float) -> RefCounted:
	var g: RefCounted = Geo.new()
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.165, -0.75, 0), Vector3(0.27, -0.23, 0)]), 8), KitMesh.xf(Vector3(0, -drop, 0)))
	return g


static func pendant_places(stage: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for z: float in [11.25, 5.75, 0.25, -5.25]:
		out.append(KitMesh.xf(Vector3(0, 11.2, z)))
	if stage >= 2:
		out.append(KitMesh.xf(Vector3(0, 19.0, Frame.Z_ROUND)))  # the lantern dome's own
	if stage >= 3:
		for i: int in 8:  # one over each aisle walk and along the gallery
			var k: float = [2.0, 6.0, 9.5, 13.0, 17.0, 20.5, 24.0, 28.0][i]
			out.append(Frame.uf(k) * KitMesh.xf(Vector3(8.95, 8.0, 0)))
	return out


# --- Stage 3 ----------------------------------------------------------------------------------

static func deck_y(k: float) -> float:
	var kk: float = minf(k, Frame.K_END - k)
	return Frame.DECK * clampf((kk - Frame.RAMP_K) / (8.0 - Frame.RAMP_K), 0.0, 1.0)


static func gallery_ks() -> PackedFloat32Array:
	return Frame.ks(Frame.RAMP_K, Frame.K_END - Frame.RAMP_K, 2)


static func gallery_stone(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	g.col = Color(0, 1, 1, 1)
	var f: Array[Transform3D] = []
	var high := PackedFloat32Array()
	for k: float in gallery_ks():
		f.append(Frame.uf(k))
		high.append(maxf(deck_y(k), 0.012))
	g.block = Vector2(0.84, 0.36)
	g.sweep(f, Frame.rect(Frame.GALLERY.x, 0.0, Frame.GALLERY.y, 1.0), true, high)
	# A string course under the walk's edge.
	g.block = Vector2.ZERO
	for r: float in [Frame.GALLERY.x - 0.03, Frame.GALLERY.y + 0.03]:
		var e: Array[Transform3D] = []
		for k: float in gallery_ks():
			e.append(Frame.uf(k, deck_y(k)))
		g.sweep(e, Frame.rect(r - 0.1, -0.13, r + 0.1, 0.05))
	# Blind arches in the wall behind the cascade, seen from the floor.
	if not low:
		for i: int in 5:
			for side: float in [-1.0, 1.0]:
				var a: float = PI * 0.5 + side * (0.36 + i * 0.27)
				var t := Transform3D(Basis(Vector3.UP, a), Vector3(0, 0, Frame.Z_ROUND))
				g.box(Vector3(0.24, 2.4, 0.3), t * KitMesh.xf(Vector3(Frame.GALLERY.x - 0.06, 1.2, 0)), 0.03)
				g.box(Vector3(0.3, 0.12, 0.4), t * KitMesh.xf(Vector3(Frame.GALLERY.x - 0.08, 2.36, 0)), 0.03)
	# The beds before the door.
	for b: Array in front_beds():
		Frame.bed_kerbs(g, b, 0.6, 1.2)
	return g


static func gallery_iron(low: bool) -> RefCounted:
	var g: RefCounted = Frame.iron()
	for r: float in [Frame.GALLERY.x + 0.06, Frame.GALLERY.y - 0.06]:
		var e: Array[Transform3D] = []
		for k: float in gallery_ks():
			e.append(Frame.uf(k, deck_y(k)))
		g.paint = Color(Frame.WOOD, KitMat.WOOD_FLAG)
		g.sweep(e, PackedVector2Array([Vector2(r - 0.045, 0.98), Vector2(r + 0.045, 0.98), Vector2(r + 0.045, 1.03), Vector2(r + 0.025, 1.055), Vector2(r - 0.025, 1.055), Vector2(r - 0.045, 1.03)]))
		g.paint = Color(Frame.CREAM, 0.0)
		g.sweep(e, Frame.rect(r - 0.018, 0.86, r + 0.018, 0.89), true, PackedFloat32Array(), false, PackedInt32Array([0, 2]))
		g.sweep(e, Frame.rect(r - 0.018, 0.12, r + 0.018, 0.15), true, PackedFloat32Array(), false, PackedInt32Array([0]))
		# Uprights: thin ones, and a stout post every ninth.
		var k: float = Frame.RAMP_K
		var n: int = 0
		while k <= Frame.K_END - Frame.RAMP_K + 0.001:
			var f: Transform3D = Frame.uf(k, deck_y(k))
			var post: bool = n % 7 == 0
			if post:
				g.paint = Color(Frame.VERD, 0.0)
				Frame.bar(g, f * Vector3(r, 0, 0), f * Vector3(r, 1.12, 0), f.basis.x, 0.07, 0.07)
				if not low:
					g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.05, 1.1, 0), Vector3(0.065, 1.15, 0), Vector3(0.0, 1.24, 0)]), 6), f * KitMesh.xf(Vector3(r, 0, 0)))
				g.paint = Color(Frame.CREAM, 0.0)
			elif not low or n % 3 == 0:
				var a: Vector3 = f * Vector3(r, 0.14, 0)
				var b: Vector3 = f * Vector3(r, 0.87, 0)
				var x: Vector3 = f.basis.x * 0.011
				var z: Vector3 = f.basis.z * 0.011
				for d: Array in [[x, z], [-x, z], [z, x], [-z, x]]:
					var o: Vector3 = d[0].normalized()
					g.strip(PackedVector3Array([a + d[0] - d[1], a + d[0] + d[1]]), PackedVector3Array([b + d[0] - d[1], b + d[0] + d[1]]), PackedVector3Array([o, o]), PackedVector3Array([o, o]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO]), g.col, g.col)
			n += 1
			var step: float = 0.33 / (Frame.BAY if k < 8.0 or k >= 22.0 else PI * r / 14.0)
			k += step
	return g


static func front_beds() -> Array:
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		# Away from the ramp and the open door leaf, along the wall and then forward.
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for i: int in 9:
			var t: float = i / 8.0
			a.append(Vector3(side * lerpf(5.55, 12.5, t), FRONT_Y, 15.0))
			b.append(Vector3(side * lerpf(5.65, 12.9, t), FRONT_Y, 15.75 + 4.4 * pow(cos(PI * 0.5 * t), 0.6) * (0.86 + 0.14 * sin(PI * t))))
		out.append([a, b])
	return out
