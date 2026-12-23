extends RefCounted
## [late works] The Hanging Gardens' solid parts: the hall's riveted frame, terraces, ramps, crane, ladles, the
## old furnace, the pouring channel and the fan. g is iron, m masonry, e earth, w water, l lamp glass.

const Geo := preload("res://planet/late/anvil/hanging_gardens_geo.gd")
const Plan := preload("res://planet/late/anvil/hanging_gardens_plan.gd")

const IRON := Color("#7f7067")      # the frame
const DARK := Color("#4d4543")
const RED := Color("#9c5c44")       # foundry red: edges, ladles
const OXIDE := Color("#7d5243")
const OCHRE := Color("#cf9836")     # the crane
const CAST := Color("#6d6763")      # the ladles: cast steel, only the rim is red
const DECK := Color("#80746a")
const RAIL := Color("#443c39")
const BRICK := Vector2(0.46, 0.155)

var g: RefCounted
var m: RefCounted
var e: RefCounted
var w: RefCounted
var l: RefCounted
var low := false


func _init(low_: bool) -> void:
	low = low_
	for id: String in ["g", "m", "e", "w", "l"]:
		set(id, Geo.new())
	g.painted = true
	g.lean = low
	m.lean = low
	e.lean = true
	m.block = BRICK


# --- What every stage has ---------------------------------------------------------------------

func hall(stage: int) -> void:
	_floor()
	_furnace(stage >= 3)
	for z: float in Plan.COLS:
		for s: float in [-1.0, 1.0]:
			column(s * Plan.X, z, Plan.F0, Plan.COL_TOP)
	# Crane runways on corbels, all the way down the hall.
	for s: float in [-1.0, 1.0]:
		g.dye(IRON)
		g.girder(Vector3(s * 8.55, 11.05, Plan.BACK), Vector3(s * 8.55, 11.05, 15.9), 0.55, 0.95)
		g.dye(DARK, Geo.PLAIN)
		g.beam(Vector3(s * 8.55, 11.58, Plan.BACK), Vector3(s * 8.55, 11.58, 15.9), 0.14, 0.12)
		g.dye(RED)
		for z: float in Plan.COLS:
			g.box(Vector3(1.0, 0.22, 0.7), KitMesh.xf(Vector3(s * 8.75, 10.46, z)))
			g.beam(Vector3(s * 9.1, 9.3, z), Vector3(s * 8.4, 10.4, z), 0.5, 0.2)
	# The gate: a deep lintel and knees.
	g.dye(IRON)
	g.girder(Vector3(-9.1, 12.6, 15.0), Vector3(9.1, 12.6, 15.0), 0.6, 1.3)
	g.dye(RED)
	for i: int in 7:
		g.box(Vector3(0.14, 1.06, 0.5), KitMesh.xf(Vector3(-7.5 + i * 2.5, 12.6, 15.0)))
	for s: float in [-1.0, 1.0]:
		g.beam(Vector3(s * 9.1, 9.6, 15.0), Vector3(s * 6.4, 12.0, 15.0), 0.45, 0.4)
	_crane()
	terrace(1, stage)
	ramp(0)
	for i: int in [0, 1]:
		landing(i)
	for z: float in [4.0]:
		post(1.0, z, Plan.F0, Plan.L1)
		post(-1.0, z, Plan.F0, Plan.L1)
	post(1.0, 9.9, Plan.F0, 2.42)
	for b: Array in Plan.beds():
		bed(b)
	_runners()


func column(x: float, z: float, y0: float, y1: float) -> void:
	var h: float = y1 - y0
	var s: float = signf(x)
	if y0 < 1.0:
		g.dye(OXIDE)
		g.box(Vector3(1.6, 0.3, 1.3), KitMesh.xf(Vector3(x, y0 + 0.15, z)), 0.04)
		g.box(Vector3(1.3, 0.5, 1.1), KitMesh.xf(Vector3(x, y0 + 0.5, z)), 0.05)
	g.dye(DARK, Geo.PLAIN)
	g.box(Vector3(0.62, h, 0.5), KitMesh.xf(Vector3(x, y0 + h * 0.5, z)))
	g.dye(IRON)
	for q: float in [-1.0, 1.0]:
		g.box(Vector3(0.98, h, 0.13), KitMesh.xf(Vector3(x, y0 + h * 0.5, z + q * 0.36)))
	var n: int = maxi(2, roundi(h / 1.9))
	for i: int in n:
		g.box(Vector3(0.86, 0.62, 0.62), KitMesh.xf(Vector3(x, y0 + (i + 0.5) * h / n, z)))
	g.dye(RED)
	g.box(Vector3(1.25, 0.24, 1.1), KitMesh.xf(Vector3(x, y1 - 0.12, z)))
	g.box(Vector3(1.1, 0.5, 0.95), KitMesh.xf(Vector3(x - s * 0.02, y1 - 0.48, z)))


## An outer post of the ramps.
func post(s: float, z: float, y0: float, y1: float, tie: float = -1.0) -> void:
	var x: float = s * 12.45
	g.dye(OXIDE)
	if y0 < 1.0:
		g.box(Vector3(1.15, 0.45, 1.15), KitMesh.xf(Vector3(x, y0 + 0.2, z)), 0.05)
	g.dye(IRON)
	g.box(Vector3(0.62, y1 - y0 - 0.3, 0.62), KitMesh.xf(Vector3(x, (y0 + y1 - 0.3) * 0.5, z)))
	g.dye(RED)
	g.box(Vector3(0.86, 0.3, 0.86), KitMesh.xf(Vector3(x, y1 - 0.62, z)))
	if y1 - y0 > 2.5:
		g.dye(IRON)
		g.girder(Vector3(s * 9.6, y1 - 0.65, z), Vector3(x, y1 - 0.65, z), 0.34, 0.5)
		g.beam(Vector3(s * 9.8, y1 - 2.3, z), Vector3(s * 11.6, y1 - 0.9, z), 0.26, 0.26)


func _floor() -> void:
	m.slab(Vector3(-13.6, -1.5, -21.4), Vector3(13.6, 0.6, 17.9), 0.05)
	const T := 0.7
	for s: float in [-1.0, 1.0]:
		m.slab(Vector3(s * 4.4, 0.58, -21.4), Vector3(s * 13.6, T, 17.9), 0.02)
	m.slab(Vector3(-3.9, 0.58, -21.4), Vector3(3.9, T, 11.9), 0.02)
	m.slab(Vector3(-4.4, 0.58, 12.4), Vector3(4.4, T, 17.9), 0.02)
	for s: float in [-1.0, 1.0]:
		m.slab(Vector3(s * 3.9, 0.58, -21.4), Vector3(s * 4.4, T, -14.5), 0.02)
	# The way in, a ramp of 12 degrees between low kerbs.
	m.beam(Vector3(0, -0.5, 22.0), Vector3(0, 0.55, 17.85), 7.0, 0.3)
	m.slab(Vector3(-3.5, -1.5, 17.8), Vector3(3.5, 0.3, 18.8), 0.02)
	g.dye(OXIDE)
	for s: float in [-1.0, 1.0]:
		g.beam(Vector3(s * 3.6, -0.4, 21.9), Vector3(s * 3.6, 0.72, 17.8), 0.28, 0.6)
		g.dye(IRON)
		g.box(Vector3(0.55, 1.5, 0.55), KitMesh.xf(Vector3(s * 4.0, 0.95, 18.1)))
		g.dye(OXIDE)
	# An iron edge all round the floor.
	for s: float in [-1.0, 1.0]:
		g.beam(Vector3(s * 13.55, 0.5, -21.4), Vector3(s * 13.55, 0.5, 17.9), 0.22, 0.42)
		g.beam(Vector3(s * 13.6, 0.5, 17.85), Vector3(s * 3.5, 0.5, 17.85), 0.22, 0.42)
	g.beam(Vector3(-13.6, 0.5, -21.35), Vector3(13.6, 0.5, -21.35), 0.22, 0.42)


## Water in the floor, where the melt ran to the moulds, and the pool under the channel's mouth.
func _runners() -> void:
	const Y := 0.665
	for s: float in [-1.0, 1.0]:
		_water([Vector3(s * 3.9, Y, -14.5), Vector3(s * 4.4, Y, -14.5)], [Vector3(s * 3.9, Y, 12.4), Vector3(s * 4.4, Y, 12.4)], 0.12, 0.3)
		_water([Vector3(s * 2.0, Y, 11.9), Vector3(s * 2.0, Y, 12.4)], [Vector3(s * 3.9, Y, 11.9), Vector3(s * 3.9, Y, 12.4)], 0.12, 0.3)
		g.dye(DARK, Geo.PLAIN)
		for x: float in [3.86, 4.44]:
			g.beam(Vector3(s * x, 0.66, -14.5), Vector3(s * x, 0.66, 11.88), 0.07, 0.1)
	# The pool: a great ingot mould.
	g.dye(OXIDE)
	const A := Vector3(-2.2, 0.6, 10.7)
	const B := Vector3(2.2, 1.75, 14.3)
	for s: float in [-1.0, 1.0]:
		g.slab(Vector3(s * 1.85, A.y, A.z), Vector3(s * 2.2, B.y, B.z), 0.05)
		g.slab(Vector3(s * 1.78, B.y - 0.14, A.z - 0.08), Vector3(s * 2.3, B.y + 0.06, B.z + 0.08), 0.03)
		for i: int in 4:
			g.slab(Vector3(s * 2.18, A.y, 11.05 + i * 0.9), Vector3(s * 2.36, B.y - 0.1, 11.25 + i * 0.9), 0.03)
	for z: float in [A.z + 0.17, B.z - 0.17]:
		g.slab(Vector3(-1.9, A.y, z - 0.17), Vector3(1.9, B.y, z + 0.17), 0.05)
		g.slab(Vector3(-1.8, B.y - 0.14, z - 0.26), Vector3(1.8, B.y + 0.06, z + 0.26), 0.03)
	for i: int in 4:
		g.slab(Vector3(-1.5 + i * 0.9, A.y, B.z - 0.02), Vector3(-1.3 + i * 0.9, B.y - 0.1, B.z + 0.16), 0.03)
	_water([Vector3(-1.87, Plan.POOL_Y, 11.0), Vector3(1.87, Plan.POOL_Y, 11.0)], [Vector3(-1.87, Plan.POOL_Y, 14.0), Vector3(1.87, Plan.POOL_Y, 14.0)], 0.08, 0.4)


## A strip of water from one line to the next; `fall` whitens it.
func _water(a: Array, b: Array, speed: float, rim: float, fall: float = 0.0, up: Vector3 = Vector3.UP) -> void:
	var wide: float = (a[0] as Vector3).distance_to(a[1])
	var long: float = (a[0] as Vector3).distance_to(b[0])
	var from: int = w.v.size()
	var xs: Array[float] = [0.0, minf(rim / wide, 0.45), 1.0 - minf(rim / wide, 0.45), 1.0]
	var pa := PackedVector3Array()
	var pb := PackedVector3Array()
	var ns := PackedVector3Array()
	var ua := PackedVector2Array()
	var ub := PackedVector2Array()
	for x: float in xs:
		pa.append((a[0] as Vector3).lerp(a[1], x))
		pb.append((b[0] as Vector3).lerp(b[1], x))
		ns.append(up)
		ua.append(Vector2(x * wide, 0))
		ub.append(Vector2(x * wide, long))
	w.strip(pa, pb, ns, ns, ua, ub, Color(fall, 1, 1), Color(fall, 1, 1))
	for i: int in 8:
		w.uv2[from + i] = Vector2(speed, 1.0 if i % 4 in [0, 3] else 0.0)


func _furnace(open: bool) -> void:
	m.slab(Vector3(-5.5, 0.6, -19.6), Vector3(5.5, 11.7, -15.6), 0.06)
	for x: float in [-5.3, -1.75, 1.75, 5.3]:  # buttresses
		m.slab(Vector3(x - 0.35, 0.6, -19.95), Vector3(x + 0.35, 11.2, -15.25), 0.05)
	g.dye(OXIDE)
	for y: float in [3.75, 7.55, 11.35]:
		g.slab(Vector3(-5.75, y - 0.16, -20.05), Vector3(5.75, y + 0.16, -15.15), 0.03)
	for lv: int in 3:
		for x: float in [-3.5, 0.0, 3.5]:
			door(Transform3D(Basis.IDENTITY, Vector3(x, Plan.LEVELS[lv] + 0.35, -15.58)), 1.9, 2.25, open)
			if lv == 0:
				door(Transform3D(Basis(Vector3.UP, PI), Vector3(x, Plan.F0 + 0.35, -19.62)), 1.9, 2.25, open)
	# The blast main round the back.
	g.dye(DARK, Geo.PLAIN)
	var pipe := PackedVector3Array([Vector3(-8.2, 0.6, -20.9), Vector3(-8.2, 3.6, -20.9), Vector3(8.2, 3.6, -20.9), Vector3(8.2, 0.6, -20.9)])
	g.prim(KitMesh.sweep(pipe, 0.34, 8 if low else 12, 0.7))
	g.dye(RED)
	for x: float in [-6.6, -5.0, -1.75, 1.75, 5.0, 6.6]:
		g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.34, 0, 0), Vector3(0.45, 0, 1), Vector3(0.45, 0.2, 1), Vector3(0.34, 0.2, 0)]), 12), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 3.6, -20.9)))


static func _arch(wide: float, high: float, steps: int = 8) -> PackedVector3Array:
	var r: float = wide * 0.5
	var out := PackedVector3Array([Vector3(r, 0, 0)])
	for i: int in steps + 1:
		var a: float = PI * i / steps
		out.append(Vector3(cos(a) * r, high - r + sin(a) * r, 0))
	out.append(Vector3(-r, 0, 0))
	return out


## An old furnace door facing +Z: shut, or open with a lamp set in it.
func door(t: Transform3D, wide: float, high: float, open: bool) -> void:
	var arch: PackedVector3Array = _arch(wide, high)
	g.dye(IRON, Geo.PLAIN)
	for i: int in arch.size() - 1:
		g.beam(t * (arch[i] * 1.06 + Vector3(0, 0, 0.12)), t * (arch[i + 1] * 1.06 + Vector3(0, 0, 0.12)), 0.4, 0.24)
	g.dye(OXIDE)
	g.box(Vector3(wide + 0.7, 0.24, 0.6), t * Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 0.24)))
	var ring: PackedVector3Array = t * arch
	var flat := PackedVector2Array()
	for p: Vector3 in arch:
		flat.append(Vector2(p.x, p.y))
	var tr: PackedInt32Array = Geometry2D.triangulate_polygon(flat)
	if open:
		var from: int = l.v.size()
		l.fan(t * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.04)) * arch, tr, t.basis.z)
		for i: int in arch.size():
			l.uv[from + i] = Vector2(arch[i].x / (wide * 0.5), arch[i].y / high * 2.0 - 1.0)
			l.uv2[from + i] = Vector2(1, 0)
		g.dye(DARK, Geo.PLAIN)
		for i: int in 5:
			var x: float = (i - 2) * wide / 5.5
			g.rod(t * Vector3(x, 0, 0.16), t * Vector3(x, 0.62, 0.16), 0.035, 5)
		g.beam(t * Vector3(-wide * 0.48, 0.62, 0.16), t * Vector3(wide * 0.48, 0.62, 0.16), 0.07, 0.07)
		for s: float in [-1.0, 1.0]:  # the leaves, swung wide
			var h: Transform3D = t * Transform3D(Basis(Vector3.UP, s * 1.05), Vector3(s * wide * 0.56, 0, 0.3))
			g.dye(RED)
			g.box(Vector3(wide * 0.5, high * 0.8, 0.1), h * Transform3D(Basis.IDENTITY, Vector3(s * wide * 0.25, high * 0.42, 0)))
	else:
		var from2: int = g.v.size()
		g.dye(RED)
		g.fan(t * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.12)) * arch, tr, t.basis.z)
		for i: int in range(from2, g.v.size()):
			g.uv2[i] = Vector2.ZERO
		g.dye(DARK, Geo.PLAIN)
		g.beam(t * Vector3(0, 0.02, 0.15), t * Vector3(0, high - 0.05, 0.15), 0.08, 0.08)
		for y: float in [0.45, 1.3]:
			g.beam(t * Vector3(-wide * 0.48, y, 0.17), t * Vector3(wide * 0.48, y, 0.17), 0.1, 0.16)


## The travelling crane over the gate.
func _crane() -> void:
	const Z := Plan.CRANE_Z
	g.dye(OCHRE)
	for q: float in [-1.0, 1.0]:
		g.girder(Vector3(-8.9, 12.25, Z + q * 0.75), Vector3(8.9, 12.25, Z + q * 0.75), 0.42, 1.0)
	for s: float in [-1.0, 1.0]:
		g.dye(DARK)
		g.box(Vector3(0.62, 0.55, 2.9), KitMesh.xf(Vector3(s * 8.55, 11.92, Z)))
		g.dye(OCHRE, Geo.STRIPES)
		g.box(Vector3(0.5, 0.62, 2.0), KitMesh.xf(Vector3(s * 8.1, 12.25, Z)))
	g.dye(RED)
	g.box(Vector3(1.9, 0.7, 2.2), KitMesh.xf(Vector3(0, 12.95, Z)))
	g.dye(DARK, Geo.PLAIN)
	g.prim(KitMesh.bevel_cylinder(0.42, 1.5, 0.05, 12), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.75, 13.3, Z)))


## A hook block on its falls (stage 1; later it carries the big ladle).
func hook(at: Vector3, y: float) -> void:
	g.dye(DARK, Geo.PLAIN)
	for s: float in [-0.22, 0.22]:
		g.rod(at + Vector3(s, 0.6, 0), Vector3(at.x + s, y + 0.7, at.z), 0.045, 5)
	g.dye(OCHRE, Geo.STRIPES)
	g.box(Vector3(0.85, 0.85, 0.5), KitMesh.xf(Vector3(at.x, y + 0.45, at.z)))
	g.dye(DARK, Geo.PLAIN)
	var c := PackedVector3Array()
	for i: int in 9:
		var a: float = PI * 0.5 - i * PI * 1.35 / 8.0
		c.append(Vector3(at.x + cos(a) * 0.32, y - 0.4 + sin(a) * 0.32, at.z))
	for i: int in 8:
		g.rod(c[i], c[i + 1], 0.09, 6)
	g.rod(c[0], c[0] + Vector3(0, 0.35, 0), 0.09, 6)


# --- Terraces and ramps -----------------------------------------------------------------------

func terrace(lv: int, stage: int, only_new: bool = false) -> void:
	var y: float = Plan.LEVELS[lv]
	var f: float = Plan.FRONT[lv]
	var back: float = Plan.BACK if lv < 4 else -19.5
	var well: Array = Plan.WELL[lv]
	var half: float = well[0]
	g.dye(DECK, Geo.PLATE)
	const TH := 0.3
	if not only_new:
		for s: float in [-1.0, 1.0]:
			g.slab(Vector3(s * half, y - TH, back), Vector3(s * Plan.HALF, y, f), 0.015)
		g.slab(Vector3(-half, y - TH, back), Vector3(half, y, well[1]), 0.015)
	if lv > 1 or stage >= 2:
		g.slab(Vector3(-half, y - TH, well[2]), Vector3(half, y, f), 0.015)
	if not only_new:
		g.dye(IRON)
		var zs: Array = Plan.COLS.duplicate()
		zs.append(f - 0.5)
		for z: float in zs:
			if z > f or z < back:
				continue
			var deep: float = 0.5 if lv < 3 else 0.36
			if z > well[1] and z < well[2]:
				for s: float in [-1.0, 1.0]:
					g.girder(Vector3(s * 9.9, y - TH - deep * 0.5, z), Vector3(s * half, y - TH - deep * 0.5, z), 0.36, deep)
			else:
				g.girder(Vector3(-9.9, y - TH - deep * 0.5, z), Vector3(9.9, y - TH - deep * 0.5, z), 0.36, deep)
		for s: float in [-1.0, 1.0]:  # knees under the front, back to the columns
			var zc: float = 99.0
			for z: float in Plan.COLS:
				if z < f - 0.6:
					zc = z
					break
			g.beam(Vector3(s * 9.5, y - 2.4, zc + 0.3), Vector3(s * 9.5, y - 0.7, minf(f - 0.3, zc + 2.6)), 0.4, 0.3)
	for q: Array in Plan.edges():
		if is_equal_approx(q[0].y, y) and stage >= q[5] and stage <= q[6] and (not only_new or int(q[5]) == stage):
			edge(q)


func edge(q: Array) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var n: Vector3 = q[2]
	var d: Vector3 = (b - a).normalized()
	var len_: float = a.distance_to(b)
	g.dye(RED)
	g.beam(a - n * 0.06 + Vector3(0, -0.36, 0), b - n * 0.06 + Vector3(0, -0.36, 0), 0.2, 0.7)
	if q[3]:
		var c: int = maxi(1, roundi(len_ / 2.4))
		for i: int in c:
			var p: Vector3 = a.lerp(b, float(i) / c) - n * 0.48 + d * 0.03
			var r: Vector3 = a.lerp(b, float(i + 1) / c) - n * 0.48 - d * 0.03
			g.dye(OXIDE if i % 3 else DARK, Geo.PLAIN)
			g.beam(p + Vector3(0, 0.25, 0), r + Vector3(0, 0.25, 0), 0.78, 0.5)
			g.beam(p + Vector3(0, 0.5, 0), r + Vector3(0, 0.5, 0), 0.9, 0.12)
			if not low:
				for k: int in 2:
					g.box(Vector3(0.1, 0.42, 0.88) if absf(d.x) > 0.5 else Vector3(0.88, 0.42, 0.1), KitMesh.xf(p.lerp(r, 0.3 + 0.4 * k) + Vector3(0, 0.23, 0)))
			e.beam(p + Vector3(0, 0.53, 0) + d * 0.05, r + Vector3(0, 0.53, 0) - d * 0.05, 0.72, 0.13)
		rail(a - n * 0.14, b - n * 0.14, [1.2, 0.88], 0.5)
	else:
		rail(a - n * 0.14, b - n * 0.14)


func rail(a: Vector3, b: Vector3, bars: Array = [1.15, 0.78, 0.42], foot: float = 0.0) -> void:
	var len_: float = a.distance_to(b)
	var c: int = maxi(1, roundi(len_ / 2.0))
	g.dye(RAIL, Geo.PLAIN)
	for i: int in c + 1:
		var p: Vector3 = a.lerp(b, float(i) / c)
		g.rod(p + Vector3(0, foot, 0), p + Vector3(0, bars[0], 0), 0.055, 5)
	for y: float in bars:
		g.rod(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.06 if y == bars[0] else 0.035, 6 if y == bars[0] else 4)


func ramp(i: int) -> void:
	var r: Array = Plan.RAMPS[i]
	var s: float = r[0]
	var a := Vector3(0, r[1].y, r[1].x)
	var b := Vector3(0, r[2].y, r[2].x)
	var x: float = s * (Plan.RAMP_IN + Plan.RAMP_OUT) * 0.5
	var t: Transform3D = Geo.along(a, b)
	var up: Vector3 = t.basis.y
	var off := Vector3(x, 0, 0)
	g.dye(DECK, Geo.PLATE)
	g.beam(a + off - up * 0.15, b + off - up * 0.15, 2.8, 0.3)
	g.dye(RED)
	for q: float in [-1.0, 1.0]:
		var o := Vector3(x + q * 1.42, 0, 0)
		g.beam(a + o - up * 0.22, b + o - up * 0.22, 0.2, 0.68)
		rail(a + o, b + o)
	g.dye(DARK, Geo.PLAIN)
	for k: int in 5:  # cross bars under it
		var p: Vector3 = a.lerp(b, (k + 0.5) / 5.0) + off - up * 0.4
		g.box(Vector3(2.7, 0.24, 0.24), Transform3D(t.basis, p))


func landing(i: int) -> void:
	var q: Array = Plan.LANDINGS[i]
	var s: float = q[0]
	var y: float = q[3]
	g.dye(DECK, Geo.PLATE)
	g.slab(Vector3(s * 9.95, y - 0.3, q[1]), Vector3(s * 12.9, y, q[2]), 0.015)
	g.dye(RED)
	g.beam(Vector3(s * 12.84, y - 0.33, q[1]), Vector3(s * 12.84, y - 0.33, q[2]), 0.2, 0.66)
	g.beam(Vector3(s * 10.0, y - 0.33, q[4]), Vector3(s * 12.9, y - 0.33, q[4]), 0.2, 0.66)
	rail(Vector3(s * 12.84, y, q[1]), Vector3(s * 12.84, y, q[2]))
	rail(Vector3(s * 10.1, y, q[4]), Vector3(s * 12.84, y, q[4]))


func bed(b: Array) -> void:
	const H := 0.5
	const Y := Plan.F0
	g.dye(OXIDE)
	for z: float in [b[1] + 0.1, b[3] - 0.1]:
		g.slab(Vector3(b[0], Y - 0.05, z - 0.1), Vector3(b[2], Y + H, z + 0.1), 0.03)
	for x: float in [b[0] + 0.1, b[2] - 0.1]:
		g.slab(Vector3(x - 0.1, Y - 0.05, b[1]), Vector3(x + 0.1, Y + H, b[3]), 0.03)
	e.slab(Vector3(b[0] + 0.15, Y, b[1] + 0.15), Vector3(b[2] - 0.15, Y + H - 0.08, b[3] - 0.15), 0.05)


# --- Ladles -----------------------------------------------------------------------------------

## A casting ladle, its rim at the origin of t: bands, trunnions, a pouring lip.
func ladle(t: Transform3D, r: float, tone: Color, full: bool = true, sides: int = 13) -> void:
	var h: float = r * 1.45
	if low:
		sides = 9
	g.dye(tone, Geo.PLAIN)
	g.turned([Vector2(0, -h), Vector2(r * 0.62, -h), Vector2(r * 0.76, -h * 0.94), Vector2(r * 0.93, -r * 0.12)], sides, t)
	g.dye(RED, Geo.PLAIN)
	g.turned([Vector2(r * 0.9, -r * 0.12), Vector2(r * 1.06, -r * 0.1), Vector2(r * 1.06, 0.02), Vector2(r * 0.86, 0.02), Vector2(r * 0.82, -r * 0.3), Vector2(0, -r * 0.32)], sides, t)
	g.dye(tone.darkened(0.12), Geo.PLAIN)
	for k: float in [0.42, 0.78]:
		var rr: float = lerpf(r * 0.93, r * 0.76, k)
		g.turned([Vector2(rr - 0.03, -h * k - r * 0.09), Vector2(rr + 0.05, -h * k - r * 0.09), Vector2(rr + 0.07, -h * k + r * 0.09), Vector2(rr, -h * k + r * 0.09)], sides, t)
	g.box(Vector3(r * 0.42, r * 0.1, r * 0.3), t * Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, -r * 0.03, r * 1.1)))
	for s: float in [-1.0, 1.0]:
		g.prim(KitMesh.lathe(PackedVector3Array([Vector3(r * 0.17, 0, 0), Vector3(r * 0.17, r * 0.42, 1), Vector3(0, r * 0.42, 1)]), 8), t * Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), Vector3(s * r * 0.82, -r * 0.45, 0)))
	if full:
		e.turned([Vector2(r * 0.86, -r * 0.14), Vector2(r * 0.5, -r * 0.02), Vector2(0, r * 0.03)], 10, t)


## Hanging: chain, yoke and ladle.
func hung(q: Array, i: int) -> void:
	var top: Vector3 = q[0]
	var r: float = q[2]
	var rim := Vector3(top.x, q[1], top.z)
	ladle(Transform3D(Basis(Vector3.UP, i * 1.1 if i else 0.0), rim), r, CAST if i % 2 == 0 else IRON)
	g.dye(DARK, Geo.PLAIN)
	var b := Basis(Vector3.UP, i * 1.1 if i else 0.0)
	var y: float = r * 1.05
	for s: float in [-1.0, 1.0]:
		g.beam(rim + b * Vector3(s * r * 1.16, -r * 0.62, 0), rim + b * Vector3(s * r * 1.16, y, 0), 0.12, 0.2)
	g.beam(rim + b * Vector3(-r * 1.22, y, 0), rim + b * Vector3(r * 1.22, y, 0), 0.2, 0.24)
	var knot: Vector3 = rim + Vector3(0, y + 0.1, 0)
	if i == 0:
		hook(top, y + rim.y + 0.75)
		return
	g.dye(RAIL, Geo.PLAIN)
	g.chain(top, knot, 0.24)


func ladles(stage: int) -> void:
	var i: int = 0
	for q: Array in Plan.hanging():
		if int(q[3]) == stage:
			hung(q, i)
			var at: Vector3 = q[0]
			if absf(at.x) > 10.0:  # an arm from the runway to the outside
				g.dye(IRON)
				g.girder(Vector3(signf(at.x) * 8.3, at.y + 0.2, at.z), at + Vector3(signf(at.x) * 0.4, 0.2, 0), 0.3, 0.42)
			elif absf(at.x) > 0.1 and at.z < 14.0:
				g.dye(IRON)
				g.girder(Vector3(signf(at.x) * 8.4, at.y + 0.2, at.z), at + Vector3(-signf(at.x) * 0.4, 0.2, 0), 0.3, 0.42)
		i += 1


# --- Stage 1: the roof's bones ----------------------------------------------------------------

func roof_bones() -> void:
	const EAVE := 13.55
	const APEX := 17.3
	for z: float in Plan.COLS:
		g.dye(IRON)
		g.beam(Vector3(-9.9, EAVE, z), Vector3(9.9, EAVE, z), 0.34, 0.36)
		for s: float in [-1.0, 1.0]:
			g.beam(Vector3(s * 10.6, EAVE - 0.05, z), Vector3(0, APEX, z), 0.4, 0.42)
			g.dye(OXIDE)
			g.beam(Vector3(s * 3.3, EAVE, z), Vector3(s * 3.3, lerpf(APEX, EAVE, 3.3 / 10.6), z), 0.24, 0.24)
			g.beam(Vector3(s * 6.6, EAVE, z), Vector3(s * 3.3, lerpf(APEX, EAVE, 3.3 / 10.6), z), 0.22, 0.22)
			g.beam(Vector3(s * 6.6, EAVE, z), Vector3(s * 6.6, lerpf(APEX, EAVE, 6.6 / 10.6), z), 0.24, 0.24)
			g.beam(Vector3(s * 3.3, EAVE, z), Vector3(0, APEX - 0.1, z), 0.22, 0.22)
			g.dye(IRON)
		g.dye(RED)
		g.box(Vector3(1.3, 0.9, 0.5), KitMesh.xf(Vector3(0, APEX - 0.25, z)))
	g.dye(OXIDE)
	for s: float in [-1.0, 1.0]:
		for k: float in [0.06, 0.36, 0.66, 0.97]:
			var x: float = s * 10.6 * k
			g.beam(Vector3(x, lerpf(APEX, EAVE, k) + 0.3, -20.8), Vector3(x, lerpf(APEX, EAVE, k) + 0.3, 15.8), 0.24, 0.3)
	hook(Vector3(0, 11.8, Plan.CRANE_Z), 8.2)


# --- Stage 2 ----------------------------------------------------------------------------------

func upper(stage: int) -> void:
	terrace(1, 2, true)
	terrace(2, stage)
	terrace(3, stage)
	for i: int in [1, 2]:
		ramp(i)
	for i: int in [2, 3, 4]:
		landing(i)
	post(-1.0, -1.8, Plan.F0, 6.35)
	post(-1.0, -7.4, Plan.F0, Plan.L2)
	post(1.0, -7.4, Plan.F0, Plan.L2)
	post(1.0, -13.1, Plan.F0, 10.15)
	post(1.0, -18.9, Plan.F0, Plan.L3)
	_channel()
	ladles(2)
	# Standing ladles on the terraces.
	for q: Array in standing(2):
		ladle(Transform3D(Basis(Vector3.UP, q[2]), q[0] + Vector3(0, float(q[1]) * 1.45, 0)), q[1], CAST if q[2] > 1.0 else IRON)


static func standing(stage: int) -> Array:
	if stage == 2:
		return [[Vector3(-7.2, Plan.L1, 9.2), 0.8, 0.4], [Vector3(7.2, Plan.L1, 9.2), 0.8, 2.0], [Vector3(-7.0, Plan.L2, 5.0), 0.75, 1.4], [Vector3(7.0, Plan.L2, 5.0), 0.75, 0.2],
			[Vector3(-6.6, Plan.L3, -1.0), 0.8, 0.9], [Vector3(6.6, Plan.L3, -1.0), 0.8, 2.6], [Vector3(-6.6, Plan.L3, -9.0), 0.8, 2.6], [Vector3(6.6, Plan.L3, -9.0), 0.8, 0.9]]
	return []


func _channel() -> void:
	var t: Transform3D = Geo.along(Plan.HEAD, Plan.TAIL)
	var up: Vector3 = t.basis.y
	var a: Vector3 = Plan.HEAD
	var b: Vector3 = Plan.TAIL
	g.dye(OXIDE)
	g.beam(a - up * 0.12, b - up * 0.12, 1.7, 0.24)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * 0.76, 0, 0)
		g.dye(OXIDE)
		g.beam(a + o + up * 0.3, b + o + up * 0.3, 0.18, 0.75)
		g.dye(DARK, Geo.PLAIN)
		g.beam(a + o + up * 0.7, b + o + up * 0.7, 0.34, 0.1)
	g.beam(a + Vector3(-0.8, 0, 0) + up * 0.3, a + Vector3(0.8, 0, 0) + up * 0.3, 0.2, 0.8)
	g.dye(RED)
	for i: int in 9:
		var p: Vector3 = a.lerp(b, (i + 0.5) / 9.0)
		for s: float in [-1.0, 1.0]:
			g.box(Vector3(0.14, 0.95, 0.22), Transform3D(t.basis, p + Vector3(s * 0.9, 0, 0) + up * 0.24))
		g.box(Vector3(1.95, 0.16, 0.3), Transform3D(t.basis, p - up * 0.3))
	# Water down it in long reaches, whiter at each weir.
	const N := 7
	for i: int in N:
		var p: Vector3 = a.lerp(b, float(i) / N) + up * 0.2
		var q: Vector3 = a.lerp(b, (i + 1.0) / N) + up * 0.2
		var k: Vector3 = p.lerp(q, 0.14)
		_water([p + Vector3(-0.68, 0.08, 0), p + Vector3(0.68, 0.08, 0)], [k + Vector3(-0.68, 0, 0), k + Vector3(0.68, 0, 0)], 1.0, 0.2, 0.75, up)
		_water([k + Vector3(-0.68, 0, 0), k + Vector3(0.68, 0, 0)], [q + Vector3(-0.68, 0.08, 0), q + Vector3(0.68, 0.08, 0)], 0.85, 0.2, 0.0, up)
	# Over the lip into the mould, and out of the great ladle at the top.
	_fall(b + up * 0.24, 0.66, Vector3(0, Plan.POOL_Y, 11.4), 0.6)
	_fall(Vector3(0, 14.62, -13.35), 0.34, Vector3(0, 13.3, -12.35), 0.5)
	# Trestles.
	for q: Vector2 in [Vector2(7.0, Plan.F0), Vector2(0.6, Plan.F0), Vector2(-5.2, Plan.L1)]:
		var y: float = Plan.channel_y(q.x) - 0.5
		g.dye(IRON)
		for s: float in [-1.0, 1.0]:
			g.beam(Vector3(s * 1.35, q.y, q.x), Vector3(s * 0.95, y, q.x), 0.38, 0.38)
		g.beam(Vector3(-1.2, y, q.x), Vector3(1.2, y, q.x), 0.36, 0.4)
		if y - q.y > 3.0:
			g.beam(Vector3(-1.2, lerpf(q.y, y, 0.45), q.x), Vector3(1.2, lerpf(q.y, y, 0.45), q.x), 0.24, 0.3)
	# The head: a block under it, and the great ladle tipped in its stand.
	g.dye(IRON)
	g.slab(Vector3(-0.8, Plan.L3, -13.5), Vector3(0.8, 12.85, -12.35), 0.04)
	for s: float in [-1.0, 1.0]:
		g.dye(IRON)
		g.beam(Vector3(s * 2.0, Plan.L3, -15.6), Vector3(s * 2.0, 16.3, -14.75), 0.42, 0.42)
		g.beam(Vector3(s * 2.0, Plan.L3, -13.7), Vector3(s * 2.0, 16.3, -14.55), 0.42, 0.42)
		g.dye(OCHRE)
		g.box(Vector3(0.5, 0.75, 0.95), KitMesh.xf(Vector3(s * 2.0, 15.0, -14.65)))
	g.dye(OCHRE)
	g.girder(Vector3(-2.5, 16.55, -14.65), Vector3(2.5, 16.55, -14.65), 0.5, 0.6)
	ladle(Transform3D(Basis(Vector3.RIGHT, 1.12), Vector3(0, 15.05, -13.85)), 1.45, CAST, false, 20)
	var lt := Transform3D(Basis(Vector3.RIGHT, 1.12), Vector3(0, 15.05, -13.85))
	g.dye(DARK, Geo.PLAIN)
	for s: float in [-1.0, 1.0]:
		g.rod(lt * Vector3(s * 1.2, -0.65, 0), Vector3(s * 2.0, 15.0, -14.65), 0.2, 8)


## A sheet of falling water, from the lip to the pool in a curve.
func _fall(a: Vector3, half: float, b: Vector3, half_b: float) -> void:
	const N := 5
	for i: int in N:
		var pts: Array = []
		for k: int in 2:
			var f: float = float(i + k) / N
			var h: float = lerpf(half, half_b, f)
			var p := Vector3(0, lerpf(a.y, b.y, f * f * 0.7 + f * 0.3), lerpf(a.z, b.z, f))
			pts.append([p + Vector3(-h, 0, 0), p + Vector3(h, 0, 0)])
		_water(pts[0], pts[1], 1.0, 0.12, 0.85, Vector3(0, 0.5, 0.86))


# --- Stage 3 ----------------------------------------------------------------------------------

func crown() -> void:
	for z: float in [-6.0, -13.0, -20.0]:
		for s: float in [-1.0, 1.0]:
			column(s * Plan.X, z if z > -19.0 else -19.9, Plan.COL_TOP, Plan.L4 - 0.3)
	terrace(4, 3)
	ramp(3)
	landing(5)
	landing(6)
	g.dye(IRON)
	for s: float in [-1.0, 1.0]:
		g.girder(Vector3(s * 9.5, 15.05, -20.3), Vector3(s * 9.5, 15.05, -5.5), 0.5, 0.7)
	post(-1.0, -7.4, Plan.L2, Plan.L4)
	post(-1.0, -13.1, Plan.F0, 13.95)
	post(-1.0, -18.9, Plan.F0, Plan.L3)
	for q: Array in Plan.trees():
		var r: float = 1.25 * lerpf(0.75, 1.05, q[1])
		ladle(Transform3D(Basis(Vector3.UP, q[1] * 9.0), q[0] + Vector3(0, r * 1.0, 0)), r, CAST)
	_fan_house()
	# Benches at the lookout.
	for s: float in [-1.0, 1.0]:
		g.dye(DARK, Geo.PLAIN)
		for q: float in [-0.7, 0.7]:
			g.box(Vector3(0.14, 0.42, 0.5), KitMesh.xf(Vector3(s * 2.0 + q, Plan.L4 + 0.21, -7.1)))
		g.dye(RED, Geo.PLAIN)
		g.box(Vector3(1.9, 0.1, 0.62), KitMesh.xf(Vector3(s * 2.0, Plan.L4 + 0.47, -7.1)))


func _fan_house() -> void:
	const C := Plan.FAN
	const R := Plan.FAN_R
	var t := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), C + Vector3(0, 0, -0.75))
	var n: int = 24 if low else 40
	g.dye(IRON, Geo.PLAIN)
	g.turned([Vector2(R + 0.42, 0.0), Vector2(R + 0.42, 1.5), Vector2(R + 0.02, 1.62), Vector2(R + 0.02, -0.12), Vector2(R + 0.42, 0.0)], n, t)
	g.dye(RED, Geo.PLAIN)
	for y: float in [0.0, 1.3]:
		g.turned([Vector2(R + 0.4, y), Vector2(R + 0.66, y), Vector2(R + 0.66, y + 0.2), Vector2(R + 0.4, y + 0.2)], n, t)
	g.dye(DARK, Geo.PLAIN)
	for i: int in 16:
		var a: float = TAU * i / 16.0
		g.box(Vector3(0.16, 0.24, 1.2), Transform3D(Basis(Vector3.BACK, a), C + Vector3(-sin(a), cos(a), 0) * (R + 0.52)))
	# The spider that holds the hub, behind the blades.
	for i: int in 3:
		var a: float = PI * i / 3.0 + PI / 6.0
		var d := Vector3(cos(a), sin(a), 0) * (R + 0.1)
		g.beam(C + d + Vector3(0, 0, -0.55), C - d + Vector3(0, 0, -0.55), 0.24, 0.3)
	g.prim(KitMesh.bevel_cylinder(0.72, 0.5, 0.08, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), C + Vector3(0, 0, -0.8)))
	# Two great legs from the floor, tied to every terrace.
	for s: float in [-1.0, 1.0]:
		g.dye(OXIDE)
		g.box(Vector3(1.1, 0.5, 0.9), KitMesh.xf(Vector3(s * 3.3, 0.9, -20.9)))
		g.dye(IRON)
		g.box(Vector3(0.7, 15.6, 0.7), KitMesh.xf(Vector3(s * 3.3, 8.3, -20.85)))
		g.beam(Vector3(s * 3.3, 15.4, -20.85), Vector3(s * 2.7, 16.4, -20.85), 0.7, 0.7)
		g.beam(Vector3(s * 9.5, 15.3, -20.4), Vector3(s * 3.9, 17.6, -20.7), 0.4, 0.4)
		g.dye(RED)
		for y: float in [Plan.L1, Plan.L2, Plan.L3]:
			g.box(Vector3(0.95, 0.34, 0.95), KitMesh.xf(Vector3(s * 3.3, y - 0.4, -20.75)))
	g.dye(IRON)
	g.girder(Vector3(-3.6, 14.35, -20.85), Vector3(3.6, 14.35, -20.85), 0.6, 0.6)


## The turning part: broad blades on a hub, round +Z.
func rotor() -> void:
	g.dye(DARK, Geo.PLAIN)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.8, -0.3, 1), Vector3(0.8, 0.15, 1), Vector3(0.55, 0.45, 0), Vector3(0, 0.58, 0)]), 16), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	for i: int in 7:
		var b := Basis(Vector3.BACK, TAU * i / 7.0)
		g.dye(OCHRE if i == 0 else Color("#7d6f66"), Geo.PLAIN)
		const N := 4
		for k: int in N:
			var r0: float = lerpf(0.75, Plan.FAN_R - 0.12, float(k) / N)
			var r1: float = lerpf(0.75, Plan.FAN_R - 0.12, (k + 1.0) / N)
			var f: float = (k + 0.5) / N
			g.box(Vector3(lerpf(0.85, 1.75, sqrt(f)), r1 - r0 + 0.03, 0.07), Transform3D(b * Basis(Vector3.UP, lerpf(0.85, 0.42, f)), b * Vector3(0, (r0 + r1) * 0.5, 0)), 0.015)


# --- Lamps ------------------------------------------------------------------------------------

func lamp(q: Array) -> void:
	var p: Vector3 = q[0]
	var kind: int = q[2]
	if kind == 3:
		return
	l.turned([Vector2(0.0, -0.24), Vector2(0.13, -0.2), Vector2(0.17, 0.02), Vector2(0.13, 0.17)], 8, KitMesh.xf(p))
	g.dye(DARK, Geo.PLAIN)
	g.turned([Vector2(0.15, 0.13), Vector2(0.3, 0.1), Vector2(0.27, 0.17), Vector2(0.09, 0.32), Vector2(0.0, 0.33)], 8, KitMesh.xf(p))
	for i: int in 4:
		var a: float = TAU * (i + 0.5) / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		g.rod(p + o * 0.2 + Vector3(0, 0.14, 0), p + o * 0.12 + Vector3(0, -0.27, 0), 0.016, 3)
	match kind:
		0:
			g.rod(p + Vector3(0, 0.3, 0), p + Vector3(0, 0.92, 0), 0.025, 5)
		1:
			g.box(Vector3(0.26, 0.08, 0.26), KitMesh.xf(p + Vector3(0, -0.29, 0)))
			if p.y > 16.0:
				g.rod(Vector3(p.x, Plan.L4, p.z), p + Vector3(0, -0.28, 0), 0.075, 6)
			elif p.y > 5.0:
				g.box(Vector3(0.3, 0.3, 0.3), KitMesh.xf(p + Vector3(0, -0.45, 0)))
		4:
			g.rod(Vector3(p.x, Plan.F0, p.z), p + Vector3(0, -0.24, 0), 0.075, 6)
			g.box(Vector3(0.34, 0.5, 0.34), KitMesh.xf(Vector3(p.x, Plan.F0 + 0.4, p.z)))
		2:
			var back := Vector3(0, 0, 0.5 if p.z < -20.0 else -0.4)
			g.rod(p + Vector3(0, 0.3, 0), p + Vector3(0, 0.42, 0), 0.03, 5)
			g.beam(p + Vector3(0, 0.42, 0) - back * 0.1, p + Vector3(0, 0.42, 0) + back, 0.06, 0.06)
