extends RefCounted
## What Melt Works' ice line is made of (belts.gd plays it): roller tracks a metre high round a grated deck,
## a feed chute, three points under arrow boards, two gates, three hoppers with their signs, a small melt
## tank. All in the line's own space: x along the line, z toward the rocket pad, y = 0 the ground's top.
## The solid parts are one merged mesh; what moves is made by the functions at the end.

const DECK: float = 0.9  # top of the rollers and of the deck
const LOW: float = 0.2  # top of the return belt under them
const HALF: float = 0.45  # half a track's width

const START := Vector2(-7.2, 0.0)
const J1 := Vector2(-4.7, 0.0)
const J2 := Vector2(2.0, -2.9)
const J3 := Vector2(2.0, 2.9)
const MAIN: Array[Vector2] = [START, J1]
const LINES: Array = [[J1, Vector2(-2.4, -2.9), J2], [J1, Vector2(-2.4, 2.9), J3]]
## LEAVES[line][point]: from the second point to a hopper's lip.
const LEAVES: Array = [
	[[J2, Vector2(3.4, -4.3), Vector2(5.0, -4.3)], [J2, Vector2(4.0, -0.62), Vector2(5.0, -0.62)]],
	[[J3, Vector2(4.0, 0.62), Vector2(5.0, 0.62)], [J3, Vector2(3.4, 4.3), Vector2(5.0, 4.3)]],
]
const HOPPERS: Dictionary = {"clear": Vector2(6.1, -4.3), "blue": Vector2(6.1, 0.0), "grey": Vector2(6.1, 4.3)}
const GATE_X: float = -0.1
const PAINT: Dictionary = {"clear": "#9fc3cf", "blue": "#1d4f93", "grey": "#54524e"}
const MARK: Dictionary = {"clear": "#16324a", "blue": "#ffffff", "grey": "#fbf3dc"}
const FLUID: Dictionary = {"clear": Color(0.55, 0.9, 1.0), "blue": Color(0.12, 0.42, 0.95), "grey": Color(0.42, 0.4, 0.36)}
const TANK := Vector2(9.8, 0.0)
const SLOPE: float = 0.3  # the chute's, in radians
const SLOT: float = 0.86
const HANDLES: Array[Vector2] = [Vector2(-3.45, 0.0), Vector2(2.15, -1.75), Vector2(2.15, 1.75)]  # the points'
const GATE_HANDLES: Array[Vector2] = [Vector2(-0.35, -1.85), Vector2(-0.35, 1.85)]
const FEED_HANDLE := Vector2(-1.25, 0.0)
const FLOOR: Array[Vector2] = [Vector2(-3.8, 0), Vector2(-2.15, -2.35), Vector2(1.95, -2.35), Vector2(3.4, -0.7),
	Vector2(3.4, 0.7), Vector2(1.95, 2.35), Vector2(-2.15, 2.35)]
const ROLLER: String = "paint:#8f9ca3"  # rubbed bright by the ice
const PLATE: String = "paint:#4f5d67"
const STEPS_X: float = 0.95
const STEPS_W: float = 1.25
const RISE: float = 0.2  # Lumi meets two steps at once and gets up 0.45 m: no higher
const RUN: float = 0.4


# --- Shapes --------------------------------------------------------------------------------------------

## A flat-sided slab standing on y = 0: the outline (x, z) pulled up h metres, its top edge cut by `cut`.
static func slab(outline: PackedVector2Array, h: float, cut: float = 0.02) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	var count: int = outline.size()
	var tops := PackedVector2Array()
	for p: Vector2 in outline:
		tops.append(p - (p - mid).normalized() * cut)
	for k: int in count:
		var a: Vector2 = outline[k]
		var b: Vector2 = outline[(k + 1) % count]
		var ta: Vector2 = tops[k]
		var tb: Vector2 = tops[(k + 1) % count]
		var out: Vector2 = (b - a).orthogonal().normalized()
		if out.dot((a + b) * 0.5 - mid) < 0.0:
			out = -out
		var side := Vector3(out.x, 0, out.y)
		_quad(v, n, c, uv, idx, [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, h - cut, b.y), Vector3(a.x, h - cut, a.y)], side, 0.0)
		_quad(v, n, c, uv, idx, [Vector3(a.x, h - cut, a.y), Vector3(b.x, h - cut, b.y), Vector3(tb.x, h, tb.y), Vector3(ta.x, h, ta.y)], (side + Vector3.UP).normalized(), 1.0)
	for y: float in [0.0, h]:
		var ring: PackedVector2Array = tops if y > 0.0 else outline
		var up := Vector3.UP if y > 0.0 else Vector3.DOWN
		var from: int = v.size()
		for p: Vector2 in ring:
			v.append(Vector3(p.x, y, p.y))
			n.append(up)
			c.append(Color(0, 1, 0.5))
			uv.append(p)
		var tri: PackedInt32Array = Geometry2D.triangulate_polygon(ring)
		for t: int in range(0, tri.size(), 3):
			KitMesh._emit_tri(idx, from + tri[t], from + tri[t + 1], from + tri[t + 2], v[from + tri[t]], v[from + tri[t + 1]], v[from + tri[t + 2]], up)
	return [v, n, c, uv, idx]


static func _quad(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array, q: Array, out: Vector3, edge: float) -> void:
	var from: int = v.size()
	for k: int in 4:
		v.append(q[k])
		n.append(out)
		c.append(Color(edge, 1.0, 0.5))
		uv.append(Vector2(k % 2, int(k / 2.0)))
	KitMesh._emit_tri(idx, from, from + 1, from + 2, q[0], q[1], q[2], out)
	KitMesh._emit_tri(idx, from, from + 2, from + 3, q[0], q[2], q[3], out)


## A block's outline from above, and its hopper's mark: a round core, a square block, a wedge.
static func shape(kind: String, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match kind:
		"clear":
			for k: int in 20:
				out.append(Vector2.from_angle(TAU * k / 20.0) * r)
		"blue":
			for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
				out.append(q * r * 0.9)
		_:
			for k: int in 3:
				out.append(Vector2.from_angle(TAU * k / 3.0) * r * 1.22)
	return out


static func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## A frame at p whose x runs along d.
static func _along(p: Vector3, d: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -d.angle()), p)


# --- The line that stands ---------------------------------------------------------------------------------

## ground: Callable(x, z) -> the ground's height there. Fills b.
static func line(b: KitMesh.Builder, ground: Callable) -> void:
	_track(b, MAIN, ground)
	for side: int in 2:
		_track(b, LINES[side], ground)
		for way: int in 2:
			_track(b, LEAVES[side][way], ground)
	_floor(b, ground)
	_steps(b, ground, 1.0)
	_steps(b, ground, -1.0)
	_chute(b, ground)
	for k: int in 3:
		_arrow_stand(b, [J1, J2, J3][k], ground)
		_quadrant(b, HANDLES[k])
	for side: int in 2:
		_gate_frame(b, Vector2(GATE_X, [-2.9, 2.9][side]), ground)
		_quadrant(b, GATE_HANDLES[side])
	_quadrant(b, FEED_HANDLE)
	for kind: String in HOPPERS:
		_hopper(b, kind, ground)
	_tank(b, ground)


static func _track(b: KitMesh.Builder, pts: Array, ground: Callable) -> void:
	for i: int in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var ln: float = p.distance_to(q)
		var d: Vector2 = (q - p) / ln
		var from: float = 0.0 if p == START else 0.42
		var to: float = ln - (0.42 if i < pts.size() - 2 or q in [J1, J2, J3] else 0.0)
		var mid: Vector2 = p + d * (from + to) * 0.5
		var t: Transform3D = _along(_at(mid, 0.0), d)
		for sd: float in [-1.0, 1.0]:
			# A channel beam each side with a foot rail under it, bolted at the roller ends.
			b.box("paint:#5f6f78", Vector3(to - from, 0.15, 0.05), t * KitMesh.xf(Vector3(0, DECK - 0.09, sd * (HALF + 0.03))), 0.012)
			b.box("paint:#4b5a64", Vector3(to - from, 0.03, 0.1), t * KitMesh.xf(Vector3(0, DECK - 0.005, sd * (HALF + 0.05))), 0.008)
			b.box("dark_steel", Vector3(to - from, 0.1, 0.05), t * KitMesh.xf(Vector3(0, LOW - 0.05, sd * (HALF + 0.03))), 0.01)
		b.box("rubber", Vector3(ln, 0.03, HALF * 1.8), _along(_at(p + d * ln * 0.5, LOW - 0.02), d), 0.0)
		var rollers: int = maxi(1, int((to - from) / 0.2))
		for k: int in rollers:
			var at: Vector2 = p + d * (from + (k + 0.5) * (to - from) / rollers)
			var across: Vector2 = d.orthogonal() * HALF
			_roller(b, _at(at - across, DECK - 0.055), _at(at + across, DECK - 0.055))
			if k % 2 == 0:
				for sd: float in [-1.0, 1.0]:
					b.add("dark_steel", KitMesh.bolt(0.03, 0.025), _along(_at(at + across * sd * 1.13, DECK - 0.07), d) * Transform3D(Basis(Vector3.RIGHT, sd * PI * 0.5), Vector3.ZERO))
		var legs: int = maxi(2, int(ln / 1.6) + 1)
		for k: int in legs:
			var at: Vector2 = p + d * lerpf(from + 0.12, to - 0.12, float(k) / (legs - 1))
			for sd: float in [-1.0, 1.0]:
				var foot: Vector2 = at + d.orthogonal() * sd * (HALF + 0.03)
				var low: float = float(ground.call(foot.x, foot.y))
				b.box("steel", Vector3(0.07, DECK - low, 0.07), _along(_at(foot, (DECK - 0.1 + low - 0.1) * 0.5), d), 0.01)
				b.box("dark_steel", Vector3(0.2, 0.05, 0.2), _along(_at(foot, low + 0.02), d), 0.01)
	# A round plate at each bend, so a block turns on something.
	for i: int in range(1, pts.size() - 1):
		b.add(PLATE, KitMesh.bevel_cylinder(0.5, 0.06, 0.012, 20), KitMesh.xf(_at(pts[i], DECK - 0.065)))
		b.add("rubber", KitMesh.bevel_cylinder(0.5, 0.03, 0.01, 16), KitMesh.xf(_at(pts[i], LOW - 0.035)))
		_post(b, pts[i], DECK - 0.06, ground, 0.07)


## One roller: no worn edges, or the paint shader rusts it from end to end.
static func _roller(b: KitMesh.Builder, from: Vector3, to: Vector3) -> void:
	var ln: float = from.distance_to(to)
	const R: float = 0.055
	b.add(ROLLER, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(R, 0, 0), Vector3(R, ln, 0), Vector3(0, ln, 0)]), 8), KitMesh.look_y(from, to - from))


static func _post(b: KitMesh.Builder, p: Vector2, top: float, ground: Callable, r: float) -> void:
	var low: float = float(ground.call(p.x, p.y))
	b.rod("steel", _at(p, low - 0.15), _at(p, top), r, 8)


static func _floor(b: KitMesh.Builder, ground: Callable) -> void:
	b.add("dark_steel", slab(PackedVector2Array(FLOOR), 0.1, 0.01), KitMesh.xf(Vector3(0, DECK - 0.15, 0)))
	# Steel planks with a hand's gap between, cut to the deck's shape.
	var z: float = -2.24
	while z < 2.3:
		var reach := Vector2(INF, -INF)
		for k: int in FLOOR.size():
			var p: Vector2 = FLOOR[k]
			var q: Vector2 = FLOOR[(k + 1) % FLOOR.size()]
			if (p.y - z) * (q.y - z) < 0.0:
				var x: float = lerpf(p.x, q.x, (z - p.y) / (q.y - p.y))
				reach = Vector2(minf(reach.x, x), maxf(reach.y, x))
		if reach.y - reach.x > 0.4:
			b.box("wood:#7c766c" if int(z * 100.0) % 3 else "wood:#8d8578", Vector3(reach.y - reach.x - 0.06, 0.05, 0.25), KitMesh.xf(Vector3((reach.x + reach.y) * 0.5, DECK - 0.025, z)), 0.01)
		z += 0.28
	for p: Vector2 in FLOOR:
		_post(b, p * 0.94, DECK - 0.1, ground, 0.06)


## Steps over a line and up to the deck: a plate across the rollers and treads down to the snow.
static func _steps(b: KitMesh.Builder, ground: Callable, side: float) -> void:
	b.box("dark_steel", Vector3(STEPS_W, 0.03, 1.2), KitMesh.xf(Vector3(STEPS_X, DECK + 0.012, side * 2.9)), 0.008)
	for sd: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(0.09, 0.034, 1.2), KitMesh.xf(Vector3(STEPS_X + sd * (STEPS_W * 0.5 - 0.05), DECK + 0.014, side * 2.9)), 0.004)
	var n: int = steps_down(ground, side)
	for k: int in n:
		var y: float = DECK - RISE * (k + 1)
		var z: float = side * (3.72 + RUN * k)
		b.box("wood:#7c766c", Vector3(STEPS_W, 0.05, 0.4), KitMesh.xf(Vector3(STEPS_X, y - 0.025, z)), 0.012)
		b.box("hazard", Vector3(STEPS_W, 0.052, 0.06), KitMesh.xf(Vector3(STEPS_X, y - 0.024, z + side * 0.18)), 0.006)
	for sd: float in [-1.0, 1.0]:
		var x: float = STEPS_X + sd * (STEPS_W * 0.5 + 0.03)
		b.rod("steel", Vector3(x, DECK - 0.1, side * 3.45), Vector3(x, DECK - 0.1 - RISE * n, side * (3.45 + RUN * n + 0.1)), 0.05, 6)


static func steps_down(ground: Callable, side: float) -> int:
	for n: int in range(1, 9):
		if DECK - RISE * n - float(ground.call(STEPS_X, side * (3.72 + RUN * n))) < RISE:
			return n
	return 9


## A slot of the chute (0 stands level at the start of the rollers): its frame on the rollers.
static func slot(k: int) -> Transform3D:
	if k == 0:
		return Transform3D(Basis(), _at(START, DECK))
	var d: float = 0.42 + (k - 0.5) * SLOT
	return Transform3D(Basis(Vector3.BACK, -SLOPE), Vector3(START.x - 0.42 - (d - 0.42) * cos(SLOPE), DECK + (d - 0.42) * sin(SLOPE), 0))


static func _chute(b: KitMesh.Builder, ground: Callable) -> void:
	const LONG: float = 3.5
	var t := Transform3D(Basis(Vector3.BACK, -SLOPE), Vector3(START.x - 0.42, DECK, 0)) * KitMesh.xf(Vector3(-LONG * 0.5, 0, 0))
	for sd: float in [-1.0, 1.0]:
		b.box("paint:#a5692f", Vector3(LONG, 0.3, 0.05), t * KitMesh.xf(Vector3(0, 0.03, sd * (HALF + 0.05))), 0.012)
		for k: int in 6:
			b.add("steel", KitMesh.bolt(0.032, 0.03), t * Transform3D(Basis(Vector3.RIGHT, sd * PI * 0.5), Vector3(-LONG * 0.45 + k * LONG * 0.18, 0.03, sd * (HALF + 0.075))))
	for k: int in 17:
		var c: Vector3 = t * Vector3(-LONG * 0.5 + (k + 0.5) * LONG / 17.0, -0.055, 0)
		_roller(b, c - Vector3(0, 0, HALF), c + Vector3(0, 0, HALF))
	for x: float in [-8.6, -10.0, -11.6]:
		for sd: float in [-1.0, 1.0]:
			var low: float = float(ground.call(x, sd * 0.6))
			b.rod("steel", Vector3(x, low - 0.15, sd * 0.6), Vector3(x, DECK + (START.x - 0.42 - x) * tan(SLOPE) - 0.08, sd * 0.55), 0.06, 8)
		b.rod("steel", Vector3(x, float(ground.call(x, 0.0)) + 0.35, -0.58), Vector3(x, DECK + (START.x - 0.42 - x) * tan(SLOPE) - 0.15, 0.56), 0.03, 6)
	# The bin at the top: riveted sides, a dark mouth with rubber flaps, snow on the lid.
	var o := Vector3(-11.15, 2.55, 0)
	b.box("paint:#5f6f78", Vector3(1.5, 1.35, 1.5), KitMesh.xf(o), 0.05)
	b.box("dark_steel", Vector3(0.05, 0.85, 1.0), KitMesh.xf(o + Vector3(0.74, -0.16, 0)), 0.01)
	for k: int in 5:
		b.box("rubber", Vector3(0.03, 0.42, 0.17), KitMesh.xf(o + Vector3(0.79, 0.07, -0.38 + k * 0.19), Vector3(0, 0, 6)), 0.005)
	b.box("steel", Vector3(1.6, 0.08, 1.6), KitMesh.xf(o + Vector3(0, 0.7, 0)), 0.02)
	for sd: float in [-1.0, 1.0]:
		for x: float in [-0.55, 0.0, 0.55]:
			b.box("steel", Vector3(0.09, 1.3, 0.06), KitMesh.xf(o + Vector3(x, 0, sd * 0.76)), 0.01)
			for y: int in 4:
				b.add("dark_steel", KitMesh.bolt(0.03, 0.025), Transform3D(Basis(Vector3.RIGHT, sd * PI * 0.5), o + Vector3(x, -0.48 + y * 0.32, sd * 0.79)))
	# Its motor, with a guard over the drive belt.
	var m := Vector3(-8.35, float(ground.call(-8.35, 1.15)), 1.15)
	b.box("concrete", Vector3(1.0, 0.3, 0.7), KitMesh.xf(m + Vector3(0, 0.05, 0)), 0.03)
	b.rod("paint:#a5692f", m + Vector3(-0.4, 0.45, 0), m + Vector3(0.25, 0.45, 0), 0.23, 14)
	for k: int in 5:
		b.box("steel", Vector3(0.03, 0.5, 0.5), KitMesh.xf(m + Vector3(-0.32 + k * 0.11, 0.45, 0)), 0.01)
	b.box("paint:yellow", Vector3(0.34, 0.85, 0.16), KitMesh.xf(m + Vector3(0.34, 0.62, -0.42)), 0.05)


## Two legs and a beam over a point, for its arrow board.
static func _arrow_stand(b: KitMesh.Builder, p: Vector2, ground: Callable) -> void:
	var x: float = p.x - 0.42
	for sd: float in [-1.0, 1.0]:
		var foot := Vector2(x, p.y + sd * 0.68)
		_post(b, foot, 1.6, ground, 0.05)
		b.rod("steel", _at(foot, 1.3), Vector3(x, 1.6, p.y + sd * 0.3), 0.03, 6)
	b.box("steel", Vector3(0.1, 0.1, 1.5), KitMesh.xf(Vector3(x, 1.6, p.y)), 0.015)
	b.add(PLATE, KitMesh.bevel_cylinder(0.62, 0.06, 0.012, 24), KitMesh.xf(_at(p, DECK - 0.065)))
	b.add("rubber", KitMesh.bevel_cylinder(0.55, 0.03, 0.01, 16), KitMesh.xf(_at(p, LOW - 0.035)))
	for k: int in 10:
		b.add("dark_steel", KitMesh.bolt(0.025, 0.012), KitMesh.xf(_at(p + Vector2.from_angle(TAU * k / 10.0) * 0.55, DECK - 0.006)))
	_post(b, p, DECK - 0.06, ground, 0.09)
	var t: Transform3D = board_xf(p)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.6, 0.05, 0.012, 24), t)
	b.add("steel", KitMesh.bevel_cylinder(0.54, 0.06, 0.012, 24), t)
	b.add("paint:#24313c", KitMesh.bevel_cylinder(0.52, 0.066, 0.006, 24), t)


## The arrow boards lean back toward the feed: y out of the board, x along the line.
static func board_xf(p: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, 0.75).scaled(Vector3.ONE * 0.84), Vector3(p.x - 0.42, 1.95, p.y))


static func _quadrant(b: KitMesh.Builder, p: Vector2) -> void:
	b.box("dark_steel", Vector3(0.5, 0.05, 0.34), KitMesh.xf(_at(p, DECK + 0.025)), 0.012)
	for sd: float in [-1.0, 1.0]:
		b.add("paint:#5f6f78", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.24, 0, 1), Vector3(0.24, 0.03, 1), Vector3(0, 0.03, 0)]), 12, 180.0), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), _at(p, DECK + 0.05) + Vector3(0, 0, sd * 0.09 + 0.015)))


static func _gate_frame(b: KitMesh.Builder, p: Vector2, ground: Callable) -> void:
	for sd: float in [-1.0, 1.0]:
		var foot := Vector2(p.x, p.y + sd * 0.6)
		var low: float = float(ground.call(foot.x, foot.y))
		b.box("paint:#a5692f", Vector3(0.12, 2.0 - low, 0.09), KitMesh.xf(_at(foot, (2.0 + low) * 0.5 - 0.05)), 0.015)
	b.box("paint:#a5692f", Vector3(0.14, 0.14, 1.34), KitMesh.xf(_at(p, 2.0)), 0.02)
	b.rod("steel", _at(p, 2.02) + Vector3(0, 0.12, -0.2), _at(p, 2.02) + Vector3(0, 0.12, 0.2), 0.09, 10)


static func _hopper(b: KitMesh.Builder, kind: String, ground: Callable) -> void:
	var p: Vector2 = HOPPERS[kind]
	var paint: String = "paint:" + str(PAINT[kind])
	var o: Vector3 = _at(p, 0)
	# A steel vat: straight sides over a taper, ribs, rivets, a rim, four legs.
	b.box(paint, Vector3(2.0, 0.55, 2.0), KitMesh.xf(o + Vector3(0, 0.57, 0)), 0.03)
	b.add("steel", slab(PackedVector2Array([Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)]), 0.3, 0.0), KitMesh.xf(o + Vector3(0, 0.02, 0)))
	for sd: float in [-1.0, 1.0]:
		b.box("steel", Vector3(2.12, 0.08, 0.1), KitMesh.xf(o + Vector3(0, DECK - 0.03, sd * 1.01)), 0.015)
		b.box("steel", Vector3(0.1, 0.08, 2.12), KitMesh.xf(o + Vector3(sd * 1.01, DECK - 0.03, 0)), 0.015)
		for k: int in 4:
			b.box("steel", Vector3(0.08, 0.5, 0.05), KitMesh.xf(o + Vector3(-0.75 + k * 0.5, 0.57, sd * 1.01)), 0.01)
			b.box("steel", Vector3(0.05, 0.5, 0.08), KitMesh.xf(o + Vector3(sd * 1.01, 0.57, -0.75 + k * 0.5)), 0.01)
			for y: float in [0.4, 0.74]:
				b.add("dark_steel", KitMesh.bolt(0.03, 0.025), Transform3D(Basis(Vector3.RIGHT, sd * PI * 0.5), o + Vector3(-0.75 + k * 0.5, y, sd * 1.035)))
		for q: float in [-1.0, 1.0]:
			var foot: Vector2 = p + Vector2(sd, q) * 0.92
			_post(b, foot, 0.4, ground, 0.08)
	for sd: float in [-1.0, 1.0]:
		b.box(paint, Vector3(0.62, 0.5, 0.06), KitMesh.xf(o + Vector3(0, 0.57, sd * 1.02)), 0.01)
		b.add("paint:" + str(MARK[kind]), slab(shape(kind, 0.19), 0.02, 0.004), Transform3D(Basis(Vector3.UP, 0.0 if sd > 0.0 else PI) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.0 if kind != "grey" else PI * 0.5), o + Vector3(0, 0.57 - (0.03 if kind == "grey" else 0.0), sd * 1.05)))
	# The lid with the hole its ice fits through: a pale rim round a dark opening.
	b.box(PLATE, Vector3(1.95, 0.04, 1.95), KitMesh.xf(o + Vector3(0, DECK - 0.045, 0)), 0.01)
	b.add("paint:" + ("#e8eef2" if kind != "clear" else "#16324a"), slab(shape(kind, 0.62), 0.03, 0.01), KitMesh.xf(o + Vector3(0, DECK - 0.035, 0), Vector3(0, 180, 0)))
	b.add("rubber", slab(shape(kind, 0.5), 0.034, 0.002), KitMesh.xf(o + Vector3(0, DECK - 0.035, 0), Vector3(0, 180, 0)))
	# Its sign: the same shape, big, over the vat's far side.
	var t: Transform3D = sign_xf(kind)
	b.box("dark_steel", Vector3(1.62, 1.62, 0.06), t, 0.02)
	b.box(paint, Vector3(1.5, 1.5, 0.09), t, 0.02)
	b.add("paint:" + str(MARK[kind]), slab(shape(kind, 0.52), 0.05, 0.012), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.0 if kind != "grey" else PI * 0.5), Vector3(0, -0.08 if kind == "grey" else 0.0, 0.03)))
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		b.add("steel", KitMesh.bolt(0.04, 0.03), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(q.x * 0.66, q.y * 0.66, 0.045)))
	for sd: float in [-1.0, 1.0]:
		var foot: Vector3 = t * Vector3(sd * 0.55, 0, -0.08)
		_post(b, Vector2(foot.x, foot.z), 3.25, ground, 0.055)
	# A shaded lamp over it, and the frame of its sight glass.
	b.rod("steel", t * Vector3(0, 0.8, -0.03), t * Vector3(0, 0.98, 0.32), 0.03, 6)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.1, 0), Vector3(0.17, 0, 1), Vector3(0.15, 0, 0), Vector3(0.0, 0.03, 0)]), 12), t * KitMesh.xf(Vector3(0, 0.93, 0.34)))
	b.add("trim:warm", KitMesh.bevel_cylinder(0.09, 0.03, 0.008, 10), t * KitMesh.xf(Vector3(0, 0.91, 0.34)))
	for y: float in [-0.76, 0.76]:
		b.add("steel", KitMesh.bevel_cylinder(0.12, 0.09, 0.015, 12), t * KitMesh.xf(Vector3(0.98, y - 0.045, 0.02)))
	b.box("steel", Vector3(0.06, 1.55, 0.05), t * KitMesh.xf(Vector3(0.98, 0, -0.09)), 0.01)
	b.box("steel", Vector3(0.3, 0.05, 0.05), t * KitMesh.xf(Vector3(0.88, 0.0, -0.09)), 0.01)


static func sign_xf(kind: String) -> Transform3D:
	var p: Vector2 = HOPPERS[kind]
	var o := Vector3(p.x + 1.12, 2.5, p.y)
	var face: Vector3 = (Vector3(-3.0, 2.5, 0) - o).normalized()
	return Transform3D(Basis(Vector3.UP.cross(face).normalized(), Vector3.UP, face), o)


## The little melt tank all the clear ice is for.
static func _tank(b: KitMesh.Builder, ground: Callable) -> void:
	var low: float = float(ground.call(TANK.x, TANK.y))
	var t := KitMesh.xf(_at(TANK, low))
	KitProps.tank(b, t, 1.05, 3.1, "paint:#71838b", "repaired")
	var g: Transform3D = glass_xf(low)
	for y: float in [-0.06, 1.75]:
		b.add("steel", KitMesh.bevel_cylinder(0.17, 0.1, 0.02, 12), g * KitMesh.xf(Vector3(0, y - 0.02, 0)))
	for sd: float in [-1.0, 1.0]:
		b.box("steel", Vector3(0.05, 1.8, 0.05), g * KitMesh.xf(Vector3(sd * 0.17, 0.87, -0.06)), 0.01)
	b.rod("dark_steel", _at(TANK + Vector2(0.35, -0.3), low + 3.3), _at(TANK + Vector2(0.35, -0.3), low + 5.1), 0.15, 12)
	b.rod("paint:#a5692f", _at(TANK + Vector2(0.35, -0.3), low + 4.6), _at(TANK + Vector2(0.35, -0.3), low + 4.8), 0.17, 12)
	b.rod("dark_steel", _at(TANK + Vector2(0.35, -0.3), low + 5.1), _at(TANK + Vector2(0.35, -0.3), low + 5.16), 0.2, 12)
	# The clear ice's pipe, low enough to step over, and two short outlets for the other hoppers.
	var c: Vector2 = HOPPERS["clear"]
	b.tube("paint:#a5692f", PackedVector3Array([_at(c + Vector2(0.6, 0.3), 0.14), Vector3(7.9, 0.14, c.y + 0.3), Vector3(8.6, 0.14, -0.9), Vector3(9.2, 0.34, -0.4)]), 0.11, 10, 0.3)
	for kind: String in ["blue", "grey"]:
		var p: Vector2 = HOPPERS[kind] + Vector2(-0.35 if kind == "blue" else 0.2, 0.0)
		if kind == "grey":
			b.rod("steel", _at(p + Vector2(0, 0.9), 0.32), _at(p + Vector2(0, 1.35), 0.32), 0.09, 10)
			KitProps.barrel(b, KitMesh.xf(_at(p + Vector2(0, 1.75), float(ground.call(p.x, p.y + 1.75)))), "paint:#54524e")


static func glass_xf(low: float) -> Transform3D:
	var face := Vector3(-0.8, 0, 0.6)
	return Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face), _at(TANK, low + 1.05) + face * 1.2)


# --- What moves ---------------------------------------------------------------------------------------------

static func _built(fill: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(5, {"main": "#e8eef2", "accent": "navy"}, "repaired")
	fill.call(b)
	return KitMesh.instance(b)


## The arrow on a board: points along x.
static func arrow() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.add("paint:#f0d9a0", slab(PackedVector2Array([Vector2(-0.4, -0.1), Vector2(0.06, -0.1), Vector2(0.06, -0.27), Vector2(0.46, 0.0), Vector2(0.06, 0.27), Vector2(0.06, 0.1), Vector2(-0.4, 0.1)]), 0.05, 0.004), KitMesh.xf(Vector3(0, 0.066, 0)))
		b.cyl("dark_steel", 0.06, 0.06, KitMesh.xf(Vector3(-0.08, 0.1, 0)), 0.01, 10))


## The bar that shuts one way of a point: out along x.
static func blade() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.box("paint:orange", Vector3(0.07, 0.12, 0.9), KitMesh.xf(Vector3(0.6, 0.065, 0)), 0.015)
		b.box("dark_steel", Vector3(0.6, 0.035, 0.1), KitMesh.xf(Vector3(0.3, 0.02, 0)), 0.01))


static func handle() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.rod("steel", Vector3.ZERO, Vector3(0, 0.78, 0), 0.032, 6)
		b.rod("paint:red", Vector3(0, 0.72, 0), Vector3(0, 0.98, 0), 0.06, 8))


static func gate_plate() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.box("hazard", Vector3(0.06, 0.36, 1.0), KitMesh.xf(Vector3(0, 0.24, 0)), 0.015)
		b.rod("steel", Vector3(0, 0.4, 0), Vector3(0, 1.12, 0), 0.03, 6))


## The square of rollers that goes down to the return belt and up again.
static func lift_plate() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.box("paint:#c9a227", Vector3(0.78, 0.035, 0.84), KitMesh.xf(Vector3(0, 0.0, 0)), 0.008)
		b.box("dark_steel", Vector3(0.6, 0.012, 0.66), KitMesh.xf(Vector3(0, 0.018, 0)), 0.002))


## The rod between the first and the front point, from the origin along x.
static func rod(ln: float) -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.rod("paint:orange", Vector3(0.1, 0.11, 0), Vector3(ln - 0.1, 0.11, 0), 0.07, 8)
		for x: float in [0.0, ln]:
			b.cyl("steel", 0.15, 0.1, KitMesh.xf(Vector3(x, 0.04, 0)), 0.02, 12)
			b.cyl("dark_steel", 0.06, 0.17, KitMesh.xf(Vector3(x, 0.04, 0)), 0.01, 8))


## The chain between two blocks that come together.
static func yoke() -> MeshInstance3D:
	return _built(func(b: KitMesh.Builder) -> void:
		b.box("paint:orange", Vector3(SLOT + 0.16, 0.05, 0.1), KitMesh.xf(Vector3(-SLOT * 0.5, 0.52, 0)), 0.012)
		for x: float in [0.0, -SLOT]:
			b.box("paint:orange", Vector3(0.08, 0.14, 0.2), KitMesh.xf(Vector3(x, 0.47, 0)), 0.015))


static func ice(kind: String) -> MeshInstance3D:
	var out: PackedVector2Array = shape(kind, 0.36)
	if kind == "grey":  # broken, not sawn
		out = PackedVector2Array([Vector2(0.45, 0.05), Vector2(0.3, 0.16), Vector2(-0.08, 0.34), Vector2(-0.24, 0.4), Vector2(-0.27, 0.1), Vector2(-0.22, -0.16), Vector2(-0.25, -0.38), Vector2(-0.02, -0.3), Vector2(0.22, -0.13)])
	var mi := MeshInstance3D.new()
	mi.mesh = TideProps.kit_mesh(slab(out, 0.46 if kind != "grey" else 0.42, 0.045))
	mi.material_override = ice_mat(kind)
	if kind == "grey":
		var grit: MeshInstance3D = _built(func(b: KitMesh.Builder) -> void:
			var rng := RandomNumberGenerator.new()
			rng.seed = 12
			var size: float = TideProps.kit_mesh(KitMesh.pebble(0)).get_aabb().size.length() * 0.5
			for k: int in 14:
				var q: Vector2 = out[rng.randi() % out.size()].lerp(Vector2.ZERO, rng.randf_range(0.12, 0.8))
				b.add("paint:#2b2825", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.025, 0.06) / size), Vector3(q.x, 0.4 if k < 7 else rng.randf_range(0.1, 0.35), q.y))))
		mi.add_child(grit)
	return mi


static func ice_mat(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/rime/rime_prop_ice.gdshader")
	var cols: Dictionary = {
		"clear": [Color(0.8, 0.93, 0.97), Color(0.5, 0.74, 0.84), 0.25],
		"blue": [Color(0.12, 0.4, 0.85), Color(0.03, 0.14, 0.5), 0.1],
		"grey": [Color(0.36, 0.35, 0.33), Color(0.2, 0.19, 0.18), 0.2],
	}
	m.set_shader_parameter("ice_col", cols[kind][0])
	m.set_shader_parameter("ice_deep", cols[kind][1])
	m.set_shader_parameter("snow_top", cols[kind][2])
	return m


## What stands in a sight glass: a rod of light one metre high, scaled to its level.
static func fluid(col: Color, r: float, shine: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TideProps.kit_mesh(KitMesh.bevel_cylinder(r, 1.0, 0.01, 12))
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = shine
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func glass(r: float, h: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TideProps.kit_mesh(KitMesh.bevel_cylinder(r, h, 0.01, 12))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 0.95, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Solid ---------------------------------------------------------------------------------------------------

static func solids(root: Node3D, ground: Callable) -> void:
	var runs: Array = [MAIN] + LINES + LEAVES[0] + LEAVES[1]
	for pts: Array in runs:
		for i: int in pts.size() - 1:
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[i + 1]
			var t: Transform3D = _along(_at((p + q) * 0.5, (DECK - 0.8) * 0.5), q - p)
			TideProps.solid_box(root, t.origin, t.basis, Vector3.ZERO, Vector3(p.distance_to(q) + 0.35, DECK + 0.8, HALF * 2.0 + 0.1))
	# The deck, one piece over its whole shape.
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var pts3 := PackedVector3Array()
	for p: Vector2 in FLOOR:
		pts3.append(_at(p * 1.04, DECK))
		pts3.append(_at(p * 1.04, -0.8))
	hull.points = pts3
	cs.shape = hull
	body.add_child(cs)
	root.add_child(body)
	for side: float in [-1.0, 1.0]:
		for k: int in steps_down(ground, side):
			var y: float = DECK - RISE * (k + 1)
			# The top one reaches in under the rollers: he fell into the gap between them.
			var inward: float = 0.3 if k == 0 else 0.0
			TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(STEPS_X, y - 0.5, side * (3.72 + RUN * k - inward * 0.5)), Vector3(STEPS_W, 1.0, RUN + 0.02 + inward))
	for kind: String in HOPPERS:
		TideProps.solid_box(root, Vector3.ZERO, Basis(), _at(HOPPERS[kind], 0.05), Vector3(2.1, 1.7, 2.1))
		var t: Transform3D = sign_xf(kind)
		TideProps.solid_box(root, t.origin, t.basis, Vector3(0, -0.9, 0), Vector3(1.7, 3.6, 0.2))
	TideProps.solid_cyl(root, Vector3.ZERO, Basis(), _at(TANK, -0.8), _at(TANK, 3.8), 1.15)
	TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(-9.8, 1.0, 0), Vector3(4.4, 3.8, 1.3))
	TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(-8.35, 0.2, 1.05), Vector3(1.1, 1.8, 0.9))
	for p: Vector2 in HANDLES + GATE_HANDLES + ([FEED_HANDLE] as Array[Vector2]):
		TideProps.solid_cyl(root, Vector3.ZERO, Basis(), _at(p, DECK), _at(p, DECK + 1.0), 0.14)
