extends RefCounted
## [late works] The Warm House's three building steps (bath_house.gd). A part gathers what each material needs:
## t timber, s stone, n snow, p paper, w water, k what is solid (drawn by nobody, walked on by Lumi).

const Geo := preload("res://planet/late/rime/bath_house_geo.gd")
const Plan := preload("res://planet/late/rime/bath_house_plan.gd")

const BLOCK := Vector2(0.95, 0.42)
const FLAG := Vector2(1.15, 0.8)

var t: RefCounted = Geo.timber()
var s: RefCounted = Geo.timber()
var n: RefCounted = Geo.new()
var p: RefCounted = Geo.new()
var w: RefCounted = Geo.new()
var k: RefCounted = Geo.new()
var low := false
var stage := 1


static func make(step: int, stage_: int, low_: bool) -> RefCounted:
	var b: RefCounted = load("res://planet/late/rime/bath_house_build.gd").new()
	b.low = low_
	b.stage = stage_
	b.s.paint = Color(0.5, 0, 0, 0)
	match step:
		1: b.hall()
		2: b.terraces()
		3: b.upper()
	return b


static func turned(a: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a), at)


# --- Stone ------------------------------------------------------------------------------------

func stone(warm: float = 0.5, wet: float = 0.0, snow: float = 0.0, glaze: float = 0.0, block: Vector2 = Vector2.ZERO) -> void:
	s.paint = Color(warm, wet, snow, glaze)
	s.block = block
	s.col = Color(0, 1, 0.5)


## A wall that holds a terrace: from a to b (seen from outside a is on the left), foot far in the ground.
func hold(a: Vector2, b: Vector2, top: float, coping: bool = true, foot: float = -2.2) -> void:
	var d: Vector2 = (b - a).normalized()
	var out := Vector3(-d.y, 0, d.x)
	stone(0.35, 0.0, 0.0, 0.0, BLOCK)
	var l: float = a.distance_to(b)
	var lean: float = 0.05 * (top - foot)
	var A := Vector3(a.x, top, a.y)
	var B := Vector3(b.x, top, b.y)
	var o: Vector3 = Vector3.DOWN * (top - foot) + out * lean
	s.quad(A + o, B + o, B, A, (out + Vector3.UP * 0.05).normalized(), Vector2(0, foot), Vector2(l, top))
	k.quad(A + o, B + o, B, A, out, Vector2.ZERO, Vector2.ONE)
	if coping:
		stone(0.5, 0.0, 0.6)
		s.beam(A + Vector3(0, -0.02, 0) - out * 0.14, B + Vector3(0, -0.02, 0) - out * 0.14, 0.62, 0.2, Vector3.UP, true)


func slab(x0: float, z0: float, x1: float, z1: float, y: float, snow: float = 0.75) -> void:
	stone(0.6, 0.0, snow, 0.0, FLAG)
	s.flat(x0, z0, x1, z1, y)
	k.flat(x0, z0, x1, z1, y)


## A low wall with snow along it.
func parapet(a: Vector3, b: Vector3, high: float = 0.5) -> void:
	stone(0.5, 0.0, 0.0, 0.0, Vector2(0.8, 0.3))
	var u := Vector3.UP * high
	s.beam(a + u * 0.5, b + u * 0.5, 0.42, high)
	var d: Vector3 = (b - a).normalized()
	k.box6(Vector3(a.distance_to(b), high, 0.42), Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + b) * 0.5 + u * 0.5))
	drift(a + u, b + u, 0.3, 0.26)


## A rounded roll of snow from a to b.
func drift(a: Vector3, b: Vector3, half: float, high: float) -> void:
	var d: Vector3 = (b - a).normalized()
	var side: Vector3 = d.cross(Vector3.UP)
	var count: int = clampi(int(a.distance_to(b) / (1.4 if low else 0.6)), 3, 40)
	var rows: Array = []
	for j: int in 7:
		var g: float = PI * j / 6.0
		var row := PackedVector3Array()
		for i: int in count + 1:
			var f: float = float(i) / count
			var c: Vector3 = a.lerp(b, f)
			var e: float = sqrt(clampf(minf(f, 1.0 - f) * a.distance_to(b) / 0.35, 0.0, 1.0))
			var r: float = 1.0 + 0.3 * Geo.rough(c.x * 1.7, c.z * 1.7)
			row.append(c + side * cos(g) * half * (0.6 + 0.4 * e) * (0.9 + 0.1 * r) + Vector3.UP * (sin(g) * high * r * e - 0.02))
		rows.append(row)
	n.grid(rows, Vector3.UP, PackedColorArray([Color(0, 1, 0.5)]))


## Snow the wind has laid against a wall's foot: from a to b, the wall on the left hand's side when walking so.
func bank(a: Vector2, b: Vector2, reach: float = 1.5, high: float = 0.9) -> void:
	var d: Vector2 = (b - a).normalized()
	var out := Vector3(-d.y, 0, d.x)
	var count: int = clampi(int(a.distance_to(b) / (1.6 if low else 0.8)), 4, 40)
	var rows: Array = []
	for q: Vector2 in [Vector2(-0.15, 1.0), Vector2(0.12, 0.98), Vector2(0.4, 0.62), Vector2(0.7, 0.3), Vector2(1.0, 0.0), Vector2(1.25, -0.6)]:
		var row := PackedVector3Array()
		for i: int in count + 1:
			var f: float = float(i) / count
			var c: Vector2 = a.lerp(b, f)
			var e: float = smoothstep(0.0, 0.16, minf(f, 1.0 - f))
			var r: float = 1.0 + 0.5 * Geo.rough(c.x * 0.8 + 3.0, c.y * 0.8)
			row.append(Vector3(c.x, -0.95 + (0.25 + high * r * e) * q.y, c.y) + out * q.x * reach * (0.8 + 0.2 * r))
		rows.append(row)
	n.grid(rows, Vector3.UP, PackedColorArray([Color(0, 1, 0.5)]))


func rock(at: Vector3, r: float, turn: float, snow: float = 0.9, wet: float = 0.0) -> void:
	stone(0.5, wet, snow)
	var x := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(r, r * 0.85, r * 0.8)), at)
	var rows: Array = []
	var m: int = 7 if low else 10
	for i: int in 5:
		var g: float = lerpf(-0.35, PI * 0.5, i / 4.0)
		var row := PackedVector3Array()
		for j: int in m + 1:
			var a: float = TAU * (j % m) / m
			var q := Vector3(cos(a) * cos(g), sin(g), sin(a) * cos(g))
			row.append(x * (q * (1.0 + 0.16 * sin(q.x * 4.0 + turn * 3.0) + 0.13 * sin(q.z * 5.0 + q.y * 3.0 + turn))))
		rows.append(row)
	s.grid(rows, Vector3.UP, PackedColorArray([Color(0, 0.6, 0.5), Color(0, 0.9, 0.5), Color(0.3, 1, 0.5)]), true)
	k.box6(Vector3(1.4, 1.3, 1.4), x)


## A pool: paving round it, a rim of dressed stone, a glazed slope all the way round (walk in anywhere), the water.
func pool(id: String, indoors: bool, stir_at: Vector2 = Vector2(999, 999)) -> void:
	var list: PackedFloat32Array = Plan.angles(id, 28 if low else 48)
	var c: Vector3 = Plan.POOLS[id][0]
	var m: int = list.size()
	var ring := func(out: float, y: float) -> PackedVector3Array:
		var row := PackedVector3Array()
		for a: float in list:
			row.append(Plan.at(id, a, out, y))
		return row
	var far := PackedVector3Array()
	for a: float in list:
		far.append(Plan.edge(id, a))
	var o1: PackedVector3Array = ring.call(0.55, 0.0)
	for i: int in m:  # the rim never leaves the paving
		if o1[i].distance_to(c) > far[i].distance_to(c):
			o1[i] = far[i]
	var up := PackedVector3Array()
	up.resize(m)
	up.fill(Vector3.UP)
	var xz := func(row: PackedVector3Array) -> PackedVector2Array:
		var u := PackedVector2Array()
		for q: Vector3 in row:
			u.append(Vector2(q.x, q.z))
		return u
	var tone := Color(0, 1, 0.5)
	var dark := Color(0, 0.75, 0.5)
	if indoors:
		t.paint = Color(Color("#8d7b62"), 0.0)
		t.block = Vector2(3.4, 0.26)
		t.strip(far, o1, up, up, xz.call(far), xz.call(o1), tone, tone)
		t.block = Vector2.ZERO
	else:
		stone(0.6, 0.0, 0.62, 0.0, FLAG)
		s.strip(far, o1, up, up, xz.call(far), xz.call(o1), tone, tone)
	# The rim, its stones laid along it.
	var along := PackedFloat32Array([0.0])
	for i: int in range(1, m):
		along.append(along[i - 1] + o1[i].distance_to(o1[i - 1]))
	var rows: Array = [o1, ring.call(0.5, 0.06), ring.call(0.03, 0.06), ring.call(-0.02, 0.0)]
	for i: int in m:
		for j: int in [1]:
			if (rows[j] as PackedVector3Array)[i].distance_to(c) > far[i].distance_to(c):
				rows[j][i] = far[i] + Vector3(0, 0.06, 0)
	stone(0.7, 0.55, 0.0, 0.0, Vector2(0.62, 1.2))
	for j: int in 3:
		var ua := PackedVector2Array()
		var ub := PackedVector2Array()
		for i: int in m:
			ua.append(Vector2(along[i], 0.2 + j * 0.2))
			ub.append(Vector2(along[i], 0.4 + j * 0.2))
		s.strip(rows[j], rows[j + 1], up, up, ua, ub, tone, tone)
	var foot: PackedVector3Array = ring.call(-0.95, -Plan.DEEP)
	var mid := PackedVector3Array()
	for a: float in list:
		mid.append(c + Vector3(cos(a) * 0.02, -Plan.DEEP, sin(a) * 0.02))
	stone(0.8, 0.4, 0.0, 1.0, Vector2(0.85, 0.6))
	s.strip(rows[3], foot, up, up, xz.call(rows[3]), xz.call(foot), tone, dark)
	s.strip(foot, mid, up, up, xz.call(foot), xz.call(mid), dark, dark)
	for q: Array in [[far, o1], [o1, rows[2]], [rows[2], foot], [foot, mid]]:
		k.strip(q[0], q[1], up, up, xz.call(q[0]), xz.call(q[1]), tone, tone)
	# Water, from the rim in.
	var last := PackedVector3Array()
	var last_u := PackedVector2Array()
	for j: int in 5:
		var row := PackedVector3Array()
		var u := PackedVector2Array()
		for a: float in list:
			var r: float = Plan.rim(id, a)
			var f: float = [0.0, 0.5, 1.1, 0.0, 0.0][j]
			var q: Vector3 = Plan.at(id, a, -0.04 - f, -0.05)
			if j == 3:
				q = c + Vector3(cos(a) * r * 0.36, -0.05, sin(a) * r * 0.36)
			elif j == 4:
				q = c + Vector3(cos(a) * 0.01, -0.05, sin(a) * 0.01)
			row.append(q)
			u.append(Vector2(q.x, q.z))
		if j > 0:
			var base: int = w.uv2.size()
			w.strip(last, row, up, up, last_u, u, tone, tone)
			for i: int in m * 2:
				var q: Vector3 = w.v[base + i]
				w.uv2[base + i] = Vector2([1.0, 0.6, 0.12, 0.0, 0.0][j - 1 if i < m else j], exp(-Vector2((q.x - stir_at.x) * 0.55, q.z - stir_at.y).length_squared() * 0.55))
		last = row
		last_u = u


func bench(a: Vector3, b: Vector3) -> void:
	t.paint = Color(Geo.HONEY, 0.0)
	t.beam(a + Vector3.UP * 0.44, b + Vector3.UP * 0.44, 0.46, 0.09, Vector3.UP, true)
	t.paint = Color(Geo.DARK, 0.0)
	for f: float in [0.12, 0.88]:
		var q: Vector3 = a.lerp(b, f)
		t.box6(Vector3(0.3, 0.4, 0.3), KitMesh.xf(q + Vector3.UP * 0.2))


## A drill pipe that brings the hot water, with its flanges, and a valve wheel at `valve`.
func hot_pipe(pts: PackedVector3Array, r: float, valve: int = -1) -> void:
	t.paint = Color(Geo.ORANGE, 1.0)
	t.pipe(pts, r, r * 2.6, 7 if low else 10)
	t.paint = Color(Geo.IRON, 1.0)
	for i: int in pts.size() - 1:
		var d: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var l: float = pts[i].distance_to(pts[i + 1])
		if l < 1.6:
			continue
		var count: int = maxi(1, int(l / 3.4))
		for j: int in count:
			var q: Vector3 = pts[i] + d * l * (j + 0.5) / count
			t.prim(KitMesh.bevel_cylinder(r * 1.45, 0.16, 0.02, 10), KitMesh.look_y(q - d * 0.08, d))
	if valve >= 0:
		var q: Vector3 = pts[valve]
		t.prim(KitMesh.bevel_cylinder(r * 1.6, 0.34, 0.03, 10), KitMesh.xf(q - Vector3(0, 0.17, 0)))


# --- 1: the hall ------------------------------------------------------------------------------

func hall() -> void:
	var r: Rect2 = Plan.PLINTH
	var x0: float = r.position.x
	var z0: float = r.position.y
	var x1: float = r.end.x
	var z1: float = r.end.y
	# The stone it stands on, open round the walls.
	hold(Vector2(x0, z0), Vector2(x0, z1), 0.0)
	hold(Vector2(x0, z1), Vector2(-8.6, z1), 0.0)
	hold(Vector2(-0.4, z1), Vector2(x1, z1), 0.0)
	hold(Vector2(-8.6, z1), Vector2(-8.6, 15.9), 0.0)
	hold(Vector2(-0.4, 15.9), Vector2(-0.4, z1), 0.0)
	hold(Vector2(x1, z0), Vector2(x0, z0), 0.0)
	if stage == 1:
		hold(Vector2(x1, z1), Vector2(x1, z0), 0.0)
	var h: Rect2 = Plan.HALL
	slab(x0, h.end.y, x1, z1, 0.0)
	slab(-8.6, z1, -0.4, 15.9, 0.0, 0.5)
	slab(x0, z0, x1, h.position.y, 0.0)
	slab(x0, h.position.y, h.position.x, h.end.y, 0.0)
	slab(h.end.x, h.position.y, x1, h.end.y, 0.0, 0.5)
	bank(Vector2(x0, z0), Vector2(x0, z1), 1.4, 0.35)
	bank(Vector2(x0 + 0.3, z1), Vector2(-8.8, z1), 1.1, 0.22)
	bank(Vector2(x1, z0), Vector2(x0, z0), 1.5, 0.4)
	if stage == 1:
		bank(Vector2(x1, z1), Vector2(x1, z0), 1.4, 0.35)
	# The steps at the door, between two low walls.
	stone(0.7, 0.0, 0.35, 0.0, Vector2(1.2, 0.5))
	Geo.stairs(s, k, Vector3(Plan.PORCH_X, -1.68, 19.2), Vector3.FORWARD, 5.4, 1.68, 3.3)
	for side: float in [-1.0, 1.0]:
		var x: float = Plan.PORCH_X + side * 3.0
		stone(0.6, 0.0, 0.7, 0.0, Vector2(0.9, 0.36))
		s.box6(Vector3(0.62, 2.3, 3.5), KitMesh.xf(Vector3(x, -0.95, 17.5)))
		k.box6(Vector3(0.62, 2.3, 3.5), KitMesh.xf(Vector3(x, -0.95, 17.5)))
		drift(Vector3(x, 0.18, 15.9), Vector3(x, 0.18, 19.2), 0.36, 0.24)
	# Walls.
	var top := 4.05
	Geo.wall(t, p, k, turned(0.0, Vector3(h.position.x, 0, h.end.y)), 4.9, "WW", {"top": top})
	Geo.wall(t, p, k, turned(0.0, Vector3(h.position.x + 12.1, 0, h.end.y)), 4.9, "WW", {"top": top})
	Geo.wall(t, p, k, turned(0.0, Vector3(h.position.x + 4.9, 0, h.end.y)), 7.2, "WDW", {"top": top, "cols": 2, "head": 2.85})
	Geo.wall(t, p, k, turned(PI, Vector3(h.end.x, 0, h.position.y)), 17.0, "WWBWWBBW", {"top": top})
	Geo.wall(t, p, k, turned(-PI * 0.5, Vector3(h.position.x, 0, h.position.y)), 16.0, "WWWWWWW", {"top": top})
	Geo.wall(t, p, k, turned(PI * 0.5, Vector3(h.end.x, 0, h.end.y)), 16.0, "DWWBBB", {"top": top, "head": 2.85})
	# The gables: a wide paper window under each.
	var win: Dictionary = {"half": 4.4, "lo": 4.75, "hi": 8.6, "gap": 0.8, "cols": 6 if low else 10}
	Geo.gable_wall(t, p, turned(PI * 0.5, Vector3(h.end.x, 0, Plan.HALL_Z)), 8.0, top - 0.05, Plan.DEPTH, Plan.EAVE, Plan.RIDGE, win)
	Geo.gable_wall(t, p, turned(-PI * 0.5, Vector3(h.position.x, 0, Plan.HALL_Z)), 8.0, top - 0.05, Plan.DEPTH, Plan.EAVE, Plan.RIDGE, win)
	Geo.gable(t, n, KitMesh.xf(Vector3(Plan.HALL_X, 0, Plan.HALL_Z)), Plan.HALF, Plan.DEPTH, Plan.EAVE, Plan.RIDGE, {"low": low, "snow": 0.52, "rafters": 1.05, "horn": 1.2})
	# Brackets under the eaves.
	t.paint = Color(Geo.DARK, 0.0)
	for i: int in 9:
		for side: float in [-1.0, 1.0]:
			var z: float = Plan.HALL_Z + side * 8.0
			var x: float = lerpf(h.position.x, h.end.x, i / 8.0)
			if side > 0.0:  # over the front wall's posts, none in the porch
				if i > 5:
					continue
				x = [-13.0, -10.55, -8.1, -0.9, 1.55, 4.0][i]
			t.beam(Vector3(x, 2.3, z + side * 0.1), Vector3(x, 3.42, z + side * 1.5), 0.2, 0.24, Vector3.UP, true)
	for side: float in [-1.0, 1.0]:  # the ends of the long beams, and a strut under each
		var x: float = Plan.HALL_X + side * 8.5
		for q: Vector2 in [Vector2(-8.0, 4.0), Vector2(-4.7, 6.5), Vector2(4.7, 6.5), Vector2(8.0, 4.0)]:
			t.beam(Vector3(x - side * 0.2, q.y - 0.12, Plan.HALL_Z + q.x), Vector3(x + side * 1.2, q.y - 0.12, Plan.HALL_Z + q.x), 0.3, 0.3, Vector3.UP, true)
			t.beam(Vector3(x + side * 0.1, q.y - 1.3, Plan.HALL_Z + q.x), Vector3(x + side * 0.95, q.y - 0.3, Plan.HALL_Z + q.x), 0.2, 0.2)
	_inside()
	_porch()
	_chimney()
	for x: float in [-11.45, 2.45]:
		_dormer(x)


## The hall inside: the pool, four pairs of great posts, their beams and struts, benches.
func _inside() -> void:
	pool("hall", true)
	for x: float in [-11.0, -6.7, -2.3, 2.0]:
		for z: float in [-1.6, 9.0]:
			var y: float = 6.6
			stone(0.8)
			s.box6(Vector3(0.8, 0.4, 0.8), KitMesh.xf(Vector3(x, 0.18, z)))
			k.box6(Vector3(0.5, 6.0, 0.5), KitMesh.xf(Vector3(x, 3.0, z)))
			t.paint = Color(Color("#75583f"), 0.0)
			t.beam(Vector3(x, 0.3, z), Vector3(x, y, z), 0.42, 0.42, Vector3.BACK, true)
			var to: float = 1.0 if z < 4.0 else -1.0
			t.beam(Vector3(x, 4.0, z), Vector3(x, 5.35, z + to * 1.5), 0.2, 0.24)
			t.beam(Vector3(x, 4.2, z), Vector3(x + 1.3, 5.7, z), 0.18, 0.22)
			t.beam(Vector3(x, 4.2, z), Vector3(x - 1.3, 5.7, z), 0.18, 0.22)
			t.beam(Vector3(x, 3.75, z), Vector3(x, 3.75, z - to * 2.5), 0.24, 0.3)
		t.beam(Vector3(x, 5.5, -1.9), Vector3(x, 5.5, 9.3), 0.34, 0.42, Vector3.UP, true)
		t.beam(Vector3(x, 5.6, Plan.HALL_Z), Vector3(x, 9.5, Plan.HALL_Z), 0.28, 0.28)
		for to: float in [-1.0, 1.0]:
			t.beam(Vector3(x, 5.8, Plan.HALL_Z + to * 0.2), Vector3(x, 7.6, Plan.HALL_Z + to * 2.4), 0.2, 0.22)
	for z: float in [-1.6, 9.0]:
		t.beam(Vector3(-12.9, 5.95, z), Vector3(3.9, 5.95, z), 0.34, 0.4, Vector3.UP, true)
	for q: Array in [[Vector3(-12.3, 0, -0.5), Vector3(-12.3, 0, 3.4)], [Vector3(-12.3, 0, 4.4), Vector3(-12.3, 0, 8.3)], [Vector3(3.3, 0, -0.6), Vector3(3.3, 0, 3.4)], [Vector3(-1.6, 0, -3.3), Vector3(3.0, 0, -3.3)]]:
		bench(q[0], q[1])
	# Buckets and folded towels on a shelf by the door.
	t.paint = Color(Geo.HONEY, 0.0)
	for y: float in [0.5, 1.1]:
		t.beam(Vector3(-12.2, y, 11.45), Vector3(-9.0, y, 11.45), 0.55, 0.07)
	for x: float in [-12.2, -10.6, -9.0]:
		t.beam(Vector3(x, 0, 11.45), Vector3(x, 1.2, 11.45), 0.5, 0.08)
	k.box6(Vector3(3.3, 1.2, 0.6), KitMesh.xf(Vector3(-10.6, 0.6, 11.45)))
	for i: int in 5:
		t.paint = Color(Color("#cfc4b0") if i % 2 == 0 else Geo.ORANGE.darkened(0.1), 0.9)
		t.box6(Vector3(0.46, 0.12 + 0.06 * (i % 3), 0.38), KitMesh.xf(Vector3(-11.9 + i * 0.62, 1.2 + 0.03 * (i % 3), 11.42)))
	for i: int in 4:
		t.paint = Color(Color("#a77a4e"), 0.0)
		t.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.15, 0, 0), Vector3(0.2, 0.3, 0), Vector3(0.17, 0.3, 0), Vector3(0.13, 0.05, 0), Vector3(0, 0.05, 0)]), 9), KitMesh.xf(Vector3(-11.8 + i * 0.75, 0.54, 11.45)))
	# The pipe that fills the pool: out of the hearth, over the rim.
	hot_pipe(PackedVector3Array([Vector3(-6.4, 0.55, -3.0), Vector3(-6.4, 0.95, -1.9), Vector3(-6.4, 0.95, -0.35), Vector3(-6.4, 0.42, -0.1)]), 0.16)


func _porch() -> void:
	var x: float = Plan.PORCH_X
	var from := func(y: float) -> float: return Plan.hall_front(y - 0.1) - 0.15
	Geo.gable(t, n, turned(-PI * 0.5, Vector3(x, 0, 0)), Plan.PORCH_END, Plan.PORCH_D, Plan.PORCH_EAVE, Plan.PORCH_RIDGE, {"low": low, "snow": 0.42, "from": from, "horn": 1.0})
	# Two pairs of great posts on stone feet, the beam between them, and the lit gable.
	for side: float in [-1.0, 1.0]:
		for z: float in [15.35, 13.9]:
			stone(0.8, 0.0, 0.3)
			s.prim(Geo.chamfer(Vector3(0.95, 0.7, 0.95), 0.08), KitMesh.xf(Vector3(x + side * 3.45, 0.3, z)))
			k.box6(Vector3(0.8, 3.4, 0.8), KitMesh.xf(Vector3(x + side * 3.45, 1.7, z)))
			t.paint = Color(Geo.DARK, 0.0)
			t.beam(Vector3(x + side * 3.45, 0.6, z), Vector3(x + side * 3.45, 3.75, z), 0.5, 0.5, Vector3.BACK, true)
			t.paint = Color(Geo.ORANGE, 1.0)
			t.box6(Vector3(0.56, 0.16, 0.56), KitMesh.xf(Vector3(x + side * 3.45, 0.74, z)))
			t.paint = Color(Geo.DARK, 0.0)
		t.beam(Vector3(x + side * 3.45, 2.5, 15.35), Vector3(x + side * 2.1, 3.55, 15.35), 0.26, 0.28, Vector3.UP, true)
		t.beam(Vector3(x + side * 3.45, 3.72, 11.9), Vector3(x + side * 3.45, 3.72, 16.1), 0.36, 0.36, Vector3.UP, true)
	t.beam(Vector3(x - 4.1, 3.72, 15.35), Vector3(x + 4.1, 3.72, 15.35), 0.44, 0.5, Vector3.UP, true)
	Geo.gable_wall(t, p, turned(0.0, Vector3(x, 0, 15.35)), 3.7, 3.85, Plan.PORCH_D, Plan.PORCH_EAVE, Plan.PORCH_RIDGE, {"half": 2.6, "lo": 4.2, "hi": 6.7, "gap": 0.55, "cols": 8})
	t.paint = Color(Geo.HONEY, 0.0)
	t.block = Vector2(2.6, 0.24)
	t.box6(Vector3(6.9, 0.1, 3.3), KitMesh.xf(Vector3(x, 3.52, 13.7)))
	t.block = Vector2.ZERO
	# A short cloth over the door, in the rig's orange.
	t.paint = Color(Geo.ORANGE.darkened(0.08), 0.9)
	for i: int in 4:
		var cx: float = x - 0.72 + i * 0.48
		t.box6(Vector3(0.45, 0.72, 0.03), Transform3D(Basis(Vector3.RIGHT, 0.06 * (1 if i % 2 == 0 else -1)), Vector3(cx, 2.42, 12.24)))
	t.paint = Color(Geo.DARK, 0.0)
	t.beam(Vector3(x - 1.05, 2.8, 12.24), Vector3(x + 1.05, 2.8, 12.24), 0.07, 0.07)


## A small lit gable in the great roof's front.
func _dormer(x: float) -> void:
	var from := func(y: float) -> float: return Plan.hall_front(y - 0.1) - 0.15
	Geo.gable(t, n, turned(-PI * 0.5, Vector3(x, 0, 0)), 11.6, 1.75, 6.15, 7.9, {"low": low, "snow": 0.32, "from": from, "rafters": 0.0, "horn": 0.45})
	Geo.gable_wall(t, p, turned(0.0, Vector3(x, 0, 11.2)), 1.3, 4.7, 1.75, 6.15, 7.9, {"half": 0.95, "lo": 5.65, "hi": 7.15, "gap": 0.42, "cols": 4})
	t.paint = Color(Geo.BOARD, 0.0)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(x + side * 1.3, 4.6, 11.2)
		var b := Vector3(x + side * 1.3, 6.5, 11.2)
		var c := Vector3(x + side * 1.3, 6.5, 8.4)
		t.fan(PackedVector3Array([a, b, c]), PackedInt32Array([0, 1, 2]), Vector3(side, 0, 0))
		t.paint = Color(Geo.DARK, 0.0)
		t.beam(Vector3(x + side * 1.3, 4.7, 11.2), Vector3(x + side * 1.3, 6.7, 11.2), 0.22, 0.22, Vector3.BACK)
		t.paint = Color(Geo.BOARD, 0.0)


func _chimney() -> void:
	var c := Vector3(-8.6, 0, -3.0)
	stone(0.7, 0.0, 0.0, 0.0, Vector2(0.62, 0.34))
	s.box6(Vector3(3.0, 3.0, 1.8), KitMesh.xf(c + Vector3(0, 1.5, 0)))
	k.box6(Vector3(3.0, 5.0, 1.8), KitMesh.xf(c + Vector3(0, 2.5, 0)))
	# Shoulders, then the stack.
	var rows: Array = [[3.0, 1.8, 3.0], [2.1, 1.5, 4.2]]
	for f: int in 4:
		var a: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][f]
		var b: Vector2 = [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)][f]
		var q := func(e: Vector2, r: Array) -> Vector3: return c + Vector3(e.x * float(r[0]) * 0.5, r[2], e.y * float(r[1]) * 0.5)
		var nn := Vector3((a.x + b.x) * 0.5, 0.35, (a.y + b.y) * 0.5).normalized()
		s.quad(q.call(b, rows[0]), q.call(a, rows[0]), q.call(a, rows[1]), q.call(b, rows[1]), nn, Vector2.ZERO, Vector2(float(rows[0][0 if f % 2 == 0 else 1]), 1.2))
	s.box6(Vector3(2.1, 8.6, 1.5), KitMesh.xf(c + Vector3(0, 8.4, 0)))
	stone(0.4, 0.0, 0.0)
	s.prim(Geo.chamfer(Vector3(2.6, 0.36, 2.0), 0.08), KitMesh.xf(c + Vector3(0, 12.5, 0)))
	s.prim(Geo.chamfer(Vector3(2.35, 0.3, 1.75), 0.06), KitMesh.xf(c + Vector3(0, 12.2, 0)))
	drift(c + Vector3(-1.25, 12.68, 0.72), c + Vector3(1.25, 12.68, 0.72), 0.3, 0.26)
	drift(c + Vector3(-1.25, 12.68, -0.72), c + Vector3(1.25, 12.68, -0.72), 0.3, 0.26)
	# Two lengths of old drill casing for flues.
	for x: float in [-0.5, 0.5]:
		t.paint = Color(Geo.ORANGE, 1.0)
		t.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.36, 0, 0), Vector3(0.36, 1.1, 0), Vector3(0.42, 1.12, 0), Vector3(0.42, 1.28, 0), Vector3(0.3, 1.28, 0), Vector3(0.28, 0.6, 0), Vector3(0, 0.6, 0)]), 8 if low else 14), KitMesh.xf(c + Vector3(x, 12.6, 0)))
	# The hearth's mouth, its lintel, and the fire's glow as a pane.
	stone(1.0)
	s.beam(c + Vector3(-1.2, 1.75, 0.95), c + Vector3(1.2, 1.75, 0.95), 0.3, 0.42, Vector3.UP, true)
	t.paint = Color(Color("#120d0a"), 1.0)
	t.box6(Vector3(1.7, 1.2, 0.06), KitMesh.xf(c + Vector3(0, 0.92, 0.9)))
	Geo.pane(p, turned(0.0, c + Vector3(0, 0, 0.95)), -0.7, 0.7, 0.42, 1.0)
	for i: int in 3:
		t.paint = Color(Color("#2a1a12"), 0.0)
		t.beam(c + Vector3(-0.7, 0.42 + i * 0.13, 1.02 - i * 0.02), c + Vector3(0.7, 0.4 + i * 0.15, 1.05 - i * 0.02), 0.16, 0.14)


# --- 2: the terraces --------------------------------------------------------------------------

func terraces() -> void:
	var e: float = Plan.EAST
	# The lower terrace: level with the hall.
	hold(Vector2(5.2, 14.0), Vector2(6.6, 14.0), 0.0)
	hold(Vector2(11.4, 14.0), Vector2(e, 14.0), 0.0)
	hold(Vector2(e, 14.0), Vector2(e, 3.5), 0.0)
	stone(0.7, 0.0, 0.35, 0.0, Vector2(1.2, 0.5))
	Geo.stairs(s, k, Vector3(9.0, -1.68, 17.3), Vector3.FORWARD, 4.8, 1.68, 3.3)
	for side: float in [-1.0, 1.0]:
		stone(0.6, 0.0, 0.7, 0.0, Vector2(0.9, 0.36))
		s.box6(Vector3(0.6, 2.2, 3.4), KitMesh.xf(Vector3(9.0 + side * 2.7, -0.9, 15.6)))
		k.box6(Vector3(0.6, 2.2, 3.4), KitMesh.xf(Vector3(9.0 + side * 2.7, -0.9, 15.6)))
		drift(Vector3(9.0 + side * 2.7, 0.18, 14.0), Vector3(9.0 + side * 2.7, 0.18, 17.3), 0.35, 0.24)
	pool("t1", false)
	slab(12.4, 3.5, e, 14.0, 0.0, 0.62)
	parapet(Vector3(11.8, 0, 13.75), Vector3(e - 0.3, 0, 13.75))
	parapet(Vector3(e - 0.28, 0, 13.9), Vector3(e - 0.28, 0, 9.2))
	bank(Vector2(11.9, 14.0), Vector2(e, 14.0), 1.1, 0.22)
	# The second terrace: its front wall, the ground beside it, the back.
	hold(Vector2(5.2, 3.5), Vector2(12.4, 3.5), Plan.Y2, true, -0.1)
	hold(Vector2(e, 3.5), Vector2(e, -7.0), Plan.Y2)
	hold(Vector2(5.2, -7.0), Vector2(5.2, 3.5), Plan.Y2, false)
	if stage == 2:
		hold(Vector2(e, -7.0), Vector2(5.2, -7.0), Plan.Y2)
		bank(Vector2(e, -7.0), Vector2(5.2, -7.0), 1.6, 1.2)
	bank(Vector2(e, 13.8), Vector2(e, -6.8), 1.3, 0.4)
	pool("t2", false, Vector2(8.8, -6.5) if stage >= 3 else Vector2(999, 999))
	slab(12.4, -7.0, e, 3.5, Plan.Y2, 0.45)
	parapet(Vector3(5.6, Plan.Y2, 3.28), Vector3(12.0, Plan.Y2, 3.28), 0.42)
	if stage == 2:
		parapet(Vector3(5.5, Plan.Y2, -6.78), Vector3(e - 0.4, Plan.Y2, -6.78), 0.5)
	# Stairs up under the walk's roof.
	stone(0.75, 0.0, 0.1, 0.0, Vector2(1.2, 0.5))
	Geo.stairs(s, k, Vector3(Plan.WALK_X, 0, Plan.STAIR1), Vector3.FORWARD, 2.5, Plan.Y2, Plan.STAIR1 - 3.5)
	for x: float in [Plan.WALK_X - 1.33, Plan.WALK_X + 1.33]:
		_cheek(x, Plan.STAIR1, 3.5, 0.0, Plan.Y2)
	_walk_roof(8.9, 3.3, 0.0, 4.15, 5.55, [8.4, 4.15], [0.0, 1.5])
	_walk_roof(3.9, -2.6, Plan.Y2, 4.75, 6.15, [3.3, -2.2], [1.8, 1.8])
	t.paint = Color(Geo.BOARD, 0.0)
	t.boards(turned(PI * 0.5, Vector3(Plan.WALK_X + 1.52, 1.4, 4.2)), 0.0, 0.95, 0.0, 2.95)
	k.box6(Vector3(0.2, 3.0, 0.95), KitMesh.xf(Vector3(Plan.WALK_X + 1.52, 2.9, 3.7)))
	_shelter()
	# The rocks at the pools.
	for q: Array in [[Vector3(6.1, 0.05, 6.1), 0.85, 0.4], [Vector3(6.9, 0.0, 4.9), 0.6, 1.9], [Vector3(11.7, 0.0, 5.2), 0.75, 3.0], [Vector3(12.2, 0.0, 12.4), 0.6, 4.0], [Vector3(6.0, 0.0, 12.6), 0.5, 5.2],
		[Vector3(5.9, 1.8, -0.2), 0.6, 0.9], [Vector3(11.5, 1.85, 0.6), 0.7, 2.6], [Vector3(6.1, 1.85, -5.9), 0.95, 1.4], [Vector3(11.7, 1.85, -6.1), 0.85, 5.0]]:
		rock(q[0], q[1], q[2], 0.95)
	hot_pipe(PackedVector3Array([Vector3(5.75, -0.2, 3.95), Vector3(5.75, 0.95, 3.95), Vector3(7.6, 0.95, 3.95), Vector3(8.9, 0.95, 4.3), Vector3(8.9, 0.95, 5.35), Vector3(8.9, 0.5, 5.6)]), 0.17)
	hot_pipe(PackedVector3Array([Vector3(16.0, -1.4, -5.5), Vector3(16.0, 0.9, -5.5), Vector3(16.0, 0.9, 3.0), Vector3(16.0, -1.4, 3.0)]), 0.16)


## The stone at a stair's side.
func _cheek(x: float, z0: float, z1: float, y0: float, y1: float) -> void:
	stone(0.6, 0.0, 0.0, 0.0, Vector2(0.7, 0.3))
	var up := Vector3.UP * 0.22
	for sd: float in [-0.08, 0.08]:
		var a := Vector3(x + sd, y0 - 0.1, z0 + 0.1)
		var b := Vector3(x + sd, y0 - 0.1, z1)
		var cc := Vector3(x + sd, y1, z1) + up
		var d := Vector3(x + sd, y0, z0 + 0.1) + up
		if sd > 0.0:
			s.quad(a, b, cc, d, Vector3.RIGHT, Vector2.ZERO, Vector2(z0 - z1, y1 - y0))
		else:
			s.quad(b, a, d, cc, Vector3.LEFT, Vector2.ZERO, Vector2(z0 - z1, y1 - y0))
	stone(0.6)
	s.beam(Vector3(x, y0 + 0.2, z0 + 0.1), Vector3(x, y1 + 0.2, z1), 0.26, 0.12)
	k.box6(Vector3(0.16, 0.5, 0.2), KitMesh.xf(Vector3(x, y0 + 0.2, z0)))


## One length of the covered walk: its roof, posts at `zs` standing on `ys`, a paper screen on the outer side.
func _walk_roof(z0: float, z1: float, floor_y: float, eave: float, ridge: float, zs: Array, ys: Array) -> void:
	var x: float = Plan.WALK_X
	Geo.gable(t, n, turned(PI * 0.5, Vector3(x, 0, (z0 + z1) * 0.5)), (z0 - z1) * 0.5, 1.95, eave, ridge, {"low": low, "snow": 0.36, "rafters": 0.8, "horn": 0.5, "ends": [-1.0, 1.0] if floor_y > 4.0 else [-1.0]})
	for i: int in zs.size():
		for sd: float in [-1.0, 1.0]:
			var q := Vector3(x + sd * 1.52, ys[i], zs[i])
			stone(0.7, 0.0, 0.3)
			s.box6(Vector3(0.52, 0.36, 0.52), KitMesh.xf(q + Vector3(0, 0.14, 0)))
			t.paint = Color(Geo.DARK, 0.0)
			t.beam(q + Vector3(0, 0.3, 0), Vector3(q.x, eave + 0.2, q.z), 0.3, 0.3, Vector3.BACK, true)
			k.box6(Vector3(0.36, eave - float(ys[i]), 0.36), KitMesh.xf(Vector3(q.x, (eave + float(ys[i])) * 0.5, q.z)))
			t.beam(Vector3(q.x, eave - 0.75, q.z), Vector3(q.x, eave + 0.1, q.z + (0.75 if i == 1 else -0.75)), 0.16, 0.2)
		t.beam(Vector3(x - 1.8, eave + 0.12, zs[i]), Vector3(x + 1.8, eave + 0.12, zs[i]), 0.24, 0.26, Vector3.UP, true)
	for sd: float in [-1.0, 1.0]:
		t.beam(Vector3(x + sd * 1.52, eave + 0.12, z0 - 0.15), Vector3(x + sd * 1.52, eave + 0.12, z1 + 0.15), 0.26, 0.28, Vector3.UP, true)
	# The screen.
	var a: float = zs[0]
	var b: float = zs[1]
	var base: float = floor_y
	var high: float = eave - base
	var kinds: String = "WWWW".left(clampi(roundi(absf(a - b) / 1.75), 1, 4))
	if ys[0] == ys[1]:
		Geo.wall(t, p, k, turned(PI * 0.5, Vector3(x + 1.52, base, a)), a - b, kinds, {"top": high, "sill": 0.7, "head": 2.3, "post": 0.2, "rows": 3})
	else:
		Geo.wall(t, p, k, turned(PI * 0.5, Vector3(x + 1.52, maxf(ys[0], ys[1]), a)), a - b, kinds, {"top": eave - maxf(ys[0], ys[1]), "sill": 0.35, "head": minf(1.95, eave - maxf(ys[0], ys[1]) - 0.35), "post": 0.2, "rows": 3})
		t.paint = Color(Geo.BOARD, 0.0)
		t.boards(turned(PI * 0.5, Vector3(x + 1.52, minf(ys[0], ys[1]), a)), 0.0, a - b, 0.1, absf(float(ys[0]) - float(ys[1])))
		k.box6(Vector3(0.2, 2.0, a - b), KitMesh.xf(Vector3(x + 1.52, minf(ys[0], ys[1]) + 0.9, (a + b) * 0.5)))


## Where the walk ends: a small house with a tall snow roof, open to the pool.
func _shelter() -> void:
	var y: float = Plan.Y2
	var x: float = Plan.WALK_X
	var z0 := -2.75
	var z1 := -6.6
	var hx := 1.62
	var top := 4.9
	for q: Vector2 in [Vector2(x - hx, z0), Vector2(x - hx, z1)]:
		stone(0.7, 0.0, 0.3)
		s.box6(Vector3(0.6, 0.4, 0.6), KitMesh.xf(Vector3(q.x, y + 0.16, q.y)))
		t.paint = Color(Geo.DARK, 0.0)
		t.beam(Vector3(q.x, y + 0.3, q.y), Vector3(q.x, y + top, q.y), 0.36, 0.36, Vector3.BACK, true)
		k.box6(Vector3(0.4, top, 0.4), KitMesh.xf(Vector3(q.x, y + top * 0.5, q.y)))
		t.beam(Vector3(q.x, y + top - 1.0, q.y), Vector3(q.x, y + top - 0.1, q.y + (-0.9 if q.y > -4.0 else 0.9)), 0.18, 0.2)
	Geo.wall(t, p, k, turned(PI * 0.5, Vector3(x + hx, y, z0)), z0 - z1, "WW", {"top": top, "sill": 0.7, "head": 3.9, "rows": 6})
	if stage == 2:
		Geo.wall(t, p, k, turned(PI, Vector3(x + hx, y, z1)), hx * 2.0, "WW", {"top": top, "sill": 0.7, "head": 3.9, "rows": 6, "cols": 2})
	t.paint = Color(Geo.DARK, 0.0)
	for zz: float in [z0, z1]:
		t.beam(Vector3(x - hx, y + top - 0.12, zz), Vector3(x + hx, y + top - 0.12, zz), 0.3, 0.3, Vector3.UP, true)
	t.beam(Vector3(x - hx, y + top - 0.12, z0), Vector3(x - hx, y + top - 0.12, z1), 0.3, 0.3, Vector3.UP, true)
	Geo.hip(t, n, KitMesh.xf(Vector3(x, 0, (z0 + z1) * 0.5)), Vector2(2.25, 2.65), Vector2(0.16, 0.3), y + top - 0.12, y + top + 4.2, {"low": low, "snow": 0.4, "top_snow": 0.5})
	t.paint = Color(Geo.ORANGE, 1.0)
	t.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 0), Vector3(0.2, 0.3, 0), Vector3(0.09, 0.42, 0), Vector3(0.09, 0.8, 0), Vector3(0.18, 0.9, 0), Vector3(0.0, 1.2, 0)]), 10), KitMesh.xf(Vector3(x, y + top + 4.2, (z0 + z1) * 0.5)))
	if stage == 2:
		bench(Vector3(x - 1.2, y, z1 + 0.45), Vector3(x + 1.3, y, z1 + 0.45))


# --- 3: the upper house -----------------------------------------------------------------------

func upper() -> void:
	var e: float = Plan.EAST
	var y: float = Plan.Y3
	var x0: float = Plan.T3.position.x
	var z0: float = Plan.T3.position.y
	var stair: float = -7.0 - Plan.RUN2
	# The high terrace's walls.
	hold(Vector2(x0, -7.0), Vector2(5.2, -7.0), y)
	hold(Vector2(5.2, -7.0), Vector2(7.5, -7.0), y, true, 1.5)
	hold(Vector2(7.5, -7.0), Vector2(10.1, -7.0), y, false, 1.5)
	hold(Vector2(10.1, -7.0), Vector2(12.4, -7.0), y, true, 1.5)
	hold(Vector2(e, -7.0), Vector2(e, z0), y)
	hold(Vector2(e, z0), Vector2(x0, z0), y)
	hold(Vector2(x0, z0), Vector2(x0, -7.0), y)
	bank(Vector2(e, -6.6), Vector2(e, z0), 1.3, 1.1)
	bank(Vector2(e, z0), Vector2(x0, z0), 1.5, 1.5)
	bank(Vector2(x0, z0), Vector2(x0, -7.0), 1.4, 1.2)
	bank(Vector2(x0, -7.0), Vector2(-9.0, -7.0), 1.0, 0.6)
	# Buttresses, so the backs are not one flat wall.
	for q: Array in [[Vector2(-10.0, z0), 0], [Vector2(-3.0, z0), 0], [Vector2(4.0, z0), 0], [Vector2(11.0, z0), 0], [Vector2(x0, -10.4), 1], [Vector2(x0, -17.2), 1]]:
		var tt: Transform3D = turned([PI, -PI * 0.5, PI * 0.5][q[1]], Vector3((q[0] as Vector2).x, 0, (q[0] as Vector2).y))
		stone(0.35, 0.0, 0.8, 0.0, BLOCK)
		var rows: Array = [[-2.2, 1.5 if q[1] == 0 else 1.15], [1.6, 0.75], [3.5, 0.0]]
		for i: int in 2:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			s.quad(tt * Vector3(-0.6, a[0], a[1]), tt * Vector3(0.6, a[0], a[1]), tt * Vector3(0.6, b[0], b[1]), tt * Vector3(-0.6, b[0], b[1]), (tt.basis * Vector3(0, float(a[1]) - float(b[1]), float(b[0]) - float(a[0]))).normalized(), Vector2(0, a[0]), Vector2(1.2, b[0]))
			for sd: float in [-0.6, 0.6]:
				var p0: Vector3 = tt * Vector3(sd, a[0], 0)
				var p1: Vector3 = tt * Vector3(sd, a[0], a[1])
				var p2: Vector3 = tt * Vector3(sd, b[0], b[1])
				var p3: Vector3 = tt * Vector3(sd, b[0], 0)
				if sd > 0.0:
					s.quad(p1, p0, p3, p2, tt.basis.x, Vector2(0, a[0]), Vector2(a[1], b[0]))
				else:
					s.quad(p0, p1, p2, p3, -tt.basis.x, Vector2(0, a[0]), Vector2(a[1], b[0]))
		k.box6(Vector3(1.2, 4.0, 0.9), tt * KitMesh.xf(Vector3(0, 0, 0.45)))
	# Small lit windows deep in the stone, where the warm rooms under the terrace are.
	for q: Array in [[Vector3(-6.5, 0, z0), PI], [Vector3(0.5, 0, z0), PI], [Vector3(7.5, 0, z0), PI], [Vector3(x0, 0, -13.8), -PI * 0.5], [Vector3(e, 0, -11.8), PI * 0.5], [Vector3(e, 0, -18.4), PI * 0.5]]:
		var tt: Transform3D = turned(q[1], q[0]) * KitMesh.xf(Vector3(0, 0, 0.22))
		stone(0.9, 0.0, 0.7)
		s.beam(tt * Vector3(-1.05, 1.95, 0), tt * Vector3(1.05, 1.95, 0), 0.5, 0.34, Vector3.UP, true)
		s.beam(tt * Vector3(-1.05, 0.42, 0), tt * Vector3(1.05, 0.42, 0), 0.56, 0.24, Vector3.UP, true)
		for sd: float in [-0.9, 0.9]:
			s.beam(tt * Vector3(sd, 0.5, 0), tt * Vector3(sd, 1.8, 0), 0.3, 0.46, tt.basis.z, true)
		Geo.pane(p, tt, -0.75, 0.75, 0.54, 1.8)
		t.paint = Color(Geo.DARK, 0.0)
		for x: float in [-0.375, 0.0, 0.375]:
			t.beam(tt * Vector3(x, 0.5, 0.03), tt * Vector3(x, 1.8, 0.03), 0.06, 0.08, tt.basis.z)
		t.beam(tt * Vector3(-0.75, 1.2, 0.03), tt * Vector3(0.75, 1.2, 0.03), 0.09, 0.06)
	# The pipe along the back, where the heat comes in.
	hot_pipe(PackedVector3Array([Vector3(-13.0, -1.6, z0 - 0.75), Vector3(-13.0, 2.7, z0 - 0.75), Vector3(9.2, 2.7, z0 - 0.75), Vector3(9.2, 5.9, z0 - 0.75), Vector3(9.2, 5.9, -18.2), Vector3(9.2, 5.2, -17.75)]), 0.22)
	# Floors.
	pool("t3", false)
	slab(x0, z0, 4.4, -7.0, y, 0.68)
	slab(12.4, z0, e, stair, y, 0.68)
	# The stairs up from the walk.
	stone(0.75, 0.0, 0.1, 0.0, Vector2(1.2, 0.5))
	Geo.stairs(s, k, Vector3(Plan.WALK_X, Plan.Y2, -7.0), Vector3.FORWARD, 2.7, y - Plan.Y2, Plan.RUN2)
	stone(0.6, 0.0, 0.0, 0.0, BLOCK)
	s.quad(Vector3(12.4, 1.6, -7.0), Vector3(12.4, 1.6, stair), Vector3(12.4, y, stair), Vector3(12.4, y, -7.0), Vector3.RIGHT, Vector2.ZERO, Vector2(Plan.RUN2, 3.0))
	k.quad(Vector3(12.4, 1.6, -7.0), Vector3(12.4, 1.6, stair), Vector3(12.4, y, stair), Vector3(12.4, y, -7.0), Vector3.RIGHT, Vector2.ZERO, Vector2.ONE)
	s.quad(Vector3(15.1, 1.6, stair), Vector3(15.1, 1.6, -7.0), Vector3(15.1, y, -7.0), Vector3(15.1, y, stair), Vector3.LEFT, Vector2.ZERO, Vector2(Plan.RUN2, 3.0))
	k.quad(Vector3(15.1, 1.6, stair), Vector3(15.1, 1.6, -7.0), Vector3(15.1, y, -7.0), Vector3(15.1, y, stair), Vector3.LEFT, Vector2.ZERO, Vector2.ONE)
	stone(0.6, 0.0, 0.6)
	s.box6(Vector3(0.6, 3.0, 5.5), KitMesh.xf(Vector3(15.4, y - 1.5, -9.75)))
	k.box6(Vector3(0.6, 3.0, 5.5), KitMesh.xf(Vector3(15.4, y - 1.5, -9.75)))
	s.box6(Vector3(0.5, 3.4, 0.12), KitMesh.xf(Vector3(15.4, y - 1.7, -7.0)))
	_walk_roof(-7.35, -11.6, y, 7.15, 8.5, [-8.0, -11.1], [y, y])
	# Low walls round the edge, and one along the drop to the stairs.
	parapet(Vector3(12.15, y, -7.6), Vector3(12.15, y, stair + 0.5), 0.5)
	parapet(Vector3(e - 0.3, y, stair - 0.3), Vector3(e - 0.3, y, z0 + 0.3))
	parapet(Vector3(e - 0.2, y, z0 + 0.28), Vector3(x0 + 0.2, y, z0 + 0.28))
	parapet(Vector3(x0 + 0.28, y, z0 + 0.4), Vector3(x0 + 0.28, y, -7.3))
	parapet(Vector3(x0 + 0.4, y, -7.25), Vector3(7.2, y, -7.25))
	parapet(Vector3(10.4, y, -7.25), Vector3(12.2, y, -7.25))
	for q: Array in [[Vector3(5.9, y, -8.3), 0.7, 0.4], [Vector3(11.4, y + 0.05, -8.4), 0.7, 2.2], [Vector3(5.6, y + 0.05, -17.0), 0.95, 1.1], [Vector3(6.7, y, -18.4), 0.7, 3.3], [Vector3(11.4, y + 0.05, -17.5), 1.1, 5.0], [Vector3(11.9, y, -15.4), 0.55, 0.2]]:
		rock(q[0], q[1], q[2], 0.95)
	_upper_house()


func _upper_house() -> void:
	var c: Vector3 = Plan.UPPER
	var h: Vector2 = Plan.UPPER_HALF
	var y: float = c.y
	var o: Dictionary = {"top": 3.5, "sill": 0.5, "head": 2.7}
	t.paint = Color(Color("#8d7b62"), 0.0)
	t.block = Vector2(3.4, 0.26)
	t.flat(c.x - h.x, c.z - h.y, c.x + h.x, c.z + h.y, y + 0.012)
	t.block = Vector2.ZERO
	Geo.wall(t, p, k, turned(0.0, Vector3(c.x - h.x, y, c.z + h.y)), 15.0, "WWDWWW", o)
	Geo.wall(t, p, k, turned(PI, Vector3(c.x + h.x, y, c.z - h.y)), 15.0, "WBWWWBW", o)
	Geo.wall(t, p, k, turned(-PI * 0.5, Vector3(c.x - h.x, y, c.z - h.y)), 9.6, "WWWW", o)
	Geo.wall(t, p, k, turned(PI * 0.5, Vector3(c.x + h.x, y, c.z + h.y)), 9.6, "WDWW", o)
	# The wide lower roof, the band of windows over it, the high roof, the lantern.
	var mid := KitMesh.xf(Vector3(c.x, 0, c.z))
	Geo.hip(t, n, mid, Vector2(9.1, 6.35), Vector2(6.0, 3.3), y + 3.15, y + 5.2, {"low": low, "snow": 0.5, "top_snow": 0.8})
	t.paint = Color(Geo.DARK, 0.0)
	for i: int in 8:
		for sd: float in [-1.0, 1.0]:
			var x: float = c.x - h.x + (i * 15.0 / 7.0 if sd < 0.0 else minf(i, 6) * 2.5)
			if sd > 0.0 and i == 7:
				continue
			t.beam(Vector3(x, y + 2.1, c.z + sd * (h.y + 0.1)), Vector3(x, y + 3.1, c.z + sd * (h.y + 1.25)), 0.18, 0.22)
	var y2: float = y + 5.0
	var o2: Dictionary = {"top": 2.5, "sill": 0.45, "head": 2.05, "rows": 3}
	Geo.wall(t, p, null, turned(0.0, Vector3(c.x - 5.8, y2, c.z + 3.1)), 11.6, "WWWWWW", o2)
	Geo.wall(t, p, null, turned(PI, Vector3(c.x + 5.8, y2, c.z - 3.1)), 11.6, "WWWWWW", o2)
	Geo.wall(t, p, null, turned(-PI * 0.5, Vector3(c.x - 5.8, y2, c.z - 3.1)), 6.2, "WWW", o2)
	Geo.wall(t, p, null, turned(PI * 0.5, Vector3(c.x + 5.8, y2, c.z + 3.1)), 6.2, "WWW", o2)
	var e0: float = y2 + 2.1
	var r0: float = y2 + 5.7
	Geo.gable(t, n, mid, 7.1, 4.7, e0, r0, {"low": low, "snow": 0.5, "rafters": 0.95, "horn": 1.1})
	for sd: float in [-1.0, 1.0]:
		Geo.gable_wall(t, p, turned(sd * PI * 0.5, Vector3(c.x + sd * 5.8, 0, c.z)), 3.1, y2 + 2.4, 4.7, e0, r0, {"half": 1.6, "lo": y2 + 2.85, "hi": y2 + 4.7, "gap": 0.6, "cols": 6})
	# The roof lantern, astride the ridge.
	var ly: float = r0 - 1.5
	var lt := 3.7
	var o3: Dictionary = {"top": lt, "sill": 1.75, "head": 3.3, "rows": 3, "cols": 3, "post": 0.26}
	for i: int in 4:
		var a: float = PI * 0.5 * i
		var b := Basis(Vector3.UP, a)
		Geo.wall(t, p, null, Transform3D(b, Vector3(c.x, ly, c.z) + b * Vector3(-1.5, 0, 1.5)), 3.0, "WW", o3)
	Geo.hip(t, n, mid, Vector2(2.5, 2.5), Vector2(0.18, 0.18), ly + lt - 0.1, ly + lt + 2.1, {"low": low, "snow": 0.38, "top_snow": 0.5})
	t.paint = Color(Geo.ORANGE, 1.0)
	t.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 0), Vector3(0.24, 0.34, 0), Vector3(0.1, 0.5, 0), Vector3(0.08, 1.2, 0), Vector3(0.24, 1.34, 0), Vector3(0.24, 1.5, 0), Vector3(0.0, 1.95, 0)]), 12), KitMesh.xf(Vector3(c.x, ly + lt + 2.1, c.z)))
	# Inside: four posts, a long low table, cushions, a hearth-coloured rug.
	for x: float in [-5.6, 5.6]:
		for z: float in [-3.0, 3.0]:
			t.paint = Color(Color("#75583f"), 0.0)
			t.beam(c + Vector3(x, 0, z), c + Vector3(x, 5.0, z), 0.36, 0.36, Vector3.BACK, true)
			k.box6(Vector3(0.4, 4.0, 0.4), KitMesh.xf(c + Vector3(x, 2.0, z)))
	for z: float in [-3.0, 3.0]:
		t.beam(c + Vector3(-7.4, 4.0, z), c + Vector3(7.4, 4.0, z), 0.3, 0.36, Vector3.UP, true)
	t.paint = Color(Color("#8e3f22"), 0.0)
	t.box6(Vector3(6.4, 0.03, 3.4), KitMesh.xf(c + Vector3(-1.6, 0.03, 0)))
	t.paint = Color(Geo.HONEY, 0.0)
	t.beam(c + Vector3(-4.0, 0.42, 0), c + Vector3(0.8, 0.42, 0), 1.1, 0.1, Vector3.UP, true)
	k.box6(Vector3(4.8, 0.46, 1.1), KitMesh.xf(c + Vector3(-1.6, 0.23, 0)))
	for x: float in [-3.6, 0.4]:
		t.box6(Vector3(0.14, 0.38, 0.9), KitMesh.xf(c + Vector3(x, 0.19, 0)))
	for i: int in 6:
		t.paint = Color([Geo.ORANGE.darkened(0.15), Color("#c9bda6"), Color("#3f6f70")][i % 3], 0.9)
		t.prim(Geo.chamfer(Vector3(0.62, 0.16, 0.62), 0.06), KitMesh.xf(c + Vector3(-3.3 + (i % 3) * 1.7, 0.12, 1.1 if i < 3 else -1.1)))
	bench(c + Vector3(-6.8, 0, -3.6), c + Vector3(-6.8, 0, 3.6))
