extends RefCounted
## [late works] The Reef Hall's building: an upturned boat of laminated timber and sea-green glass on a foot of
## shell concrete, a plank deck on piles round it, all standing in a shallow basin like Tidewell's salt pans.
## The hull is one rule: at `q` metres along the keel it is W wide, H high and leans L (fore ribs forward, aft ribs back).

const Geo := preload("res://planet/late/tidewell/reef_hall_geo.gd")

const FL := 0.8          ## the floor
const WATER := 0.26      ## the basin's water
const RIM := 0.5
const DEEP := -3.0
const QM := 2.0          ## the widest rib
const QF := 11.8         ## the mouth
const QG := 9.35         ## the glass front, one bay inside the mouth
const ROWS := 12         ## glass and planks from the foot to the keel
const PLANKS := 8        ## from this row up the hull is planked

const CEDAR := Color("bd8a55")
const CEDAR_DARK := Color("86603f")
const DECKING := Color("b39c7e")
const SHELLC := Color("e3d8c6")
const TEAL := Color("2b7d7b")
const PILE := Color("6a5140")

var long: bool           ## stage 2 and on: the hull reaches over the tunnel
var q0: float            ## the stern
var ws: float
var hs: float


func _init(long_: bool) -> void:
	long = long_
	q0 = -18.4 if long else -9.5
	ws = 3.3 if long else 5.4
	hs = 4.9 if long else 5.9


func _t(q: float) -> float:
	return (q - QM) / (QF - QM) if q > QM else (QM - q) / (QM - q0)


func wide(q: float) -> float:
	var k: float = _t(q)
	return 9.6 - 1.3 * k * k if q > QM else ws + (9.6 - ws) * (1.0 - pow(k, 2.4))


func high(q: float) -> float:
	var k: float = _t(q)
	return 7.9 + 1.9 * k * k if q > QM else hs + (7.9 - hs) * (1.0 - pow(k, 2.4))


func lean(q: float) -> float:
	var k: float = _t(q)
	return 0.4 * pow(k, 1.6) if q > QM else -0.2 * k * k


static func belly(s: float) -> float:
	return pow(maxf(1.0 - pow(clampf(s, 0.0, 1.0), 2.6), 0.0), 0.75)


## Half the hull's inner width at height y over the floor.
func half(q: float, y: float) -> float:
	return wide(q) * belly(y / high(q))


## One side of a rib (right for side 1): points from the floor to the keel, `off` metres outside the glass.
func rib(q: float, side: float, off: float = 0.0, a: int = 0, b: int = ROWS, fine: int = 1) -> PackedVector3Array:
	var w: float = wide(q)
	var h: float = high(q)
	var l: float = lean(q)
	var out := PackedVector3Array()
	for i: int in range(a * fine, b * fine + 1):
		var s: float = sin(PI * 0.5 * i / (ROWS * fine))
		var p := Vector2(w * belly(s), h * s)
		if off != 0.0:
			var s0: float = maxf(s - 0.01, 0.0)
			var s1: float = minf(s + 0.01, 1.0)
			var d := Vector2(w * (belly(s1) - belly(s0)), h * (s1 - s0)).normalized()
			p += Vector2(d.y, -d.x) * off
			p.x = maxf(p.x, 0.0)
		out.append(Vector3(p.x * side, FL + p.y, q + l * p.y))
	return out


func ribs_at(fore: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if fore:
		for i: int in 5:
			out.append(lerpf(QM, QF, i / 4.0))
	else:
		var bays: int = 8 if long else 4
		for i: int in range(1, bays + 1):
			out.append(lerpf(QM, q0, float(i) / bays))
	return out


func _stations(fore: bool, per_bay: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var bays: int = 4 if fore else (8 if long else 4)
	for i: int in bays * per_bay + 1:
		out.append(lerpf(QM, QF if fore else q0, float(i) / (bays * per_bay)))
	return out


# --- The hull: timbers, planks, glass ----------------------------------------------------------

func timbers(g: Geo, fore: bool, low: bool) -> void:
	var fine: int = 2 if fore and not low else 1
	g.use(CEDAR, Geo.WOOD, 1.0)
	for q: float in ribs_at(fore):
		var end: bool = q == QF or q == q0
		for side: float in [-1.0, 1.0]:
			var across := Vector3(0, -lean(q), 1).normalized()
			g.beam(rib(q, side, -0.12 if not end else 0.0, 0, ROWS, fine), across, 0.42 if end else 0.26, 0.72 if end else 0.56, 0.04, false)
	# Stringers: long timbers from rib to rib, as in a boat.
	var st: PackedFloat32Array = _stations(fore, 2)
	for side: float in [-1.0, 1.0]:
		for row: int in [3, 5, 7]:
			var path := PackedVector3Array()
			for q: float in st:
				path.append(rib(q, side, -0.1, row, row)[0])
			g.beam(path, Vector3.UP, 0.13, 0.22, 0.025, false)
		var cap := PackedVector3Array()   # the wale: a strong timber where glass meets planks
		var up := PackedVector3Array()
		for q: float in st:
			cap.append(rib(q, side, 0.12, PLANKS, PLANKS)[0])
			up.append(Vector3(-side * 0.6, 1, 0).normalized())
		g.use(CEDAR_DARK, Geo.WOOD)
		g.beam(cap, up, 0.34, 0.24, 0.05, true)
		g.use(CEDAR, Geo.WOOD, 1.0)


## The planked back of the boat and its keel. Four strakes a side, each lying over the next.
func planks(g: Geo, fore: bool) -> void:
	var st: PackedFloat32Array = _stations(fore, 2)
	for side: float in [-1.0, 1.0]:
		for k: int in ROWS - PLANKS:
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			var lip := PackedVector3Array()
			for q: float in st:
				a.append(rib(q, side, 0.2, PLANKS + k, PLANKS + k)[0])
				b.append(rib(q, side, 0.1, PLANKS + k + 1, PLANKS + k + 1)[0])
				lip.append(rib(q, side, 0.05, PLANKS + k, PLANKS + k)[0])
			g.use(Color("a07a55").lerp(Color("bb9468"), fmod(k * 0.62 + (0.3 if side > 0.0 else 0.0), 1.0)), Geo.STRAKE, 0.0)
			g.grid([a, b], false, Vector3(0, 0, a[a.size() / 2].z))
			g.grid([lip, a], false, Vector3(0, 20, a[a.size() / 2].z))
	# The keel, sweeping up into the stem over the door.
	var path := PackedVector3Array()
	for q: float in st:
		path.append(Vector3(0, FL + high(q) + 0.16, q + lean(q) * high(q)))
	if fore:
		var tip: Vector3 = path[path.size() - 1]
		path.append(tip + Vector3(0, 0.36, 0.75))
		path.append(tip + Vector3(0, 0.92, 1.35))
	else:
		var tip: Vector3 = path[path.size() - 1]
		path.append(tip + Vector3(0, -0.1, -0.35))
	g.use(SHELLC, Geo.PAINT)
	g.beam(path, Vector3.RIGHT, 0.62, 0.5, 0.1, true, 0.8 if fore else 1.0)


func glass(g: Geo, fore: bool) -> void:
	var st: PackedFloat32Array = _stations(fore, 2)
	for side: float in [-1.0, 1.0]:
		var rows: Array = []
		var uvs: Array = []
		for i: int in st.size():
			rows.append(rib(st[i], side, 0.06, 1, PLANKS))
			var u := PackedVector2Array()
			for k: int in PLANKS:
				u.append(Vector2(i, k + 1))
			uvs.append(u)
		g.use(Color.WHITE, 1.35, 1.0)
		g.grid(rows, false, Vector3(0, 2, st[st.size() / 2]), uvs)


## The hull's outline in the leaning plane of a rib, from the right foot over the keel to the left foot.
func outline(q: float, off: float = 0.0, foot: float = 0.0) -> PackedVector3Array:
	var r: PackedVector3Array = rib(q, 1.0, off)
	var l: PackedVector3Array = rib(q, -1.0, off)
	if foot > 0.0:
		var a := Vector3(half(q, foot) + off, FL + foot, q + lean(q) * foot)
		while r.size() > 0 and r[0].y < a.y + 0.05:
			r.remove_at(0)
			l.remove_at(0)
		r.insert(0, a)
		l.insert(0, Vector3(-a.x, a.y, a.z))
	l.reverse()
	l.remove_at(0)
	r.append_array(l)
	return r


func _on_plane(q: float, x: float, y: float) -> Vector3:
	return Vector3(x, FL + y, q + lean(q) * y)


## The glass front with the hole for the porch.
func front_glass(g: Geo, hole_w: float, hole_h: float) -> void:
	var ring: PackedVector3Array = outline(QG, -0.05, 0.02)
	for p: Vector2 in [Vector2(-hole_w, 0.02), Vector2(-hole_w, hole_h), Vector2(hole_w, hole_h), Vector2(hole_w, 0.02)]:
		ring.append(_on_plane(QG, p.x, p.y))
	g.use(Color.WHITE, 1.0, 0.0)
	g.face(ring, Vector3(0, -lean(QG), 1).normalized())


## Upright timbers and two rails in the glass front.
func front_timbers(g: Geo, hole_w: float, hole_h: float) -> void:
	g.use(CEDAR, Geo.WOOD, 1.0)
	for x: float in [2.35, 4.4, 6.4]:
		for side: float in [-1.0, 1.0]:
			g.beam(PackedVector3Array([_on_plane(QG, x * side, 0), _on_plane(QG, x * side, _top_at(QG, x) - 0.1)]), Vector3.RIGHT, 0.2, 0.46, 0.03, false)
	g.beam(PackedVector3Array([_on_plane(QG, 0, hole_h - 0.1), _on_plane(QG, 0, high(QG) - 0.2)]), Vector3.RIGHT, 0.2, 0.46, 0.03, false)
	for y: float in [hole_h + 0.12, 6.0]:
		var x: float = half(QG, y) - 0.1
		g.beam(PackedVector3Array([_on_plane(QG, -x, y), _on_plane(QG, x, y)]), Vector3.UP, 0.22, 0.4, 0.03, false)


func _top_at(q: float, x: float) -> float:
	var lo: float = 0.0
	var hi: float = high(q)
	for i: int in 14:
		var m: float = (lo + hi) * 0.5
		if half(q, m) > x:
			lo = m
		else:
			hi = m
	return lo


# --- Shell concrete: the foot, the floor, the stern, the porches --------------------------------

func foot(g: Geo, fore: bool) -> void:
	var st: PackedFloat32Array = _stations(fore, 2)
	for side: float in [-1.0, 1.0]:
		var prof: Array[Vector2] = [Vector2(0.55, -0.75), Vector2(0.46, 0.62), Vector2(0.36, 0.86), Vector2(0.18, 0.95), Vector2(-0.3, 0.95), Vector2(-0.36, 0.88), Vector2(-0.36, -0.1)]
		var lines: Array = []
		for p: Vector2 in prof:
			var r := PackedVector3Array()
			for q: float in st:
				r.append(Vector3((half(q, maxf(p.y, 0.0)) + p.x) * side, FL + p.y, q + lean(q) * p.y))
			lines.append(r)
		g.use(SHELLC, Geo.SHELL)
		g.grid(lines.slice(0, 4), false, Vector3(0, 0.5, st[st.size() / 2]))
		g.grid(lines.slice(3, 5), false, Vector3(side * wide(st[st.size() / 2]), -5, st[st.size() / 2]))
		g.use(SHELLC, Geo.SHELL, 1.0)
		g.grid(lines.slice(4, 7), false, Vector3(side * 30.0, 0.5, st[st.size() / 2]))
		for q: float in ([QF] if fore else [q0]):
			var ring := PackedVector3Array()
			for p: Vector2 in prof:
				ring.append(Vector3((half(q, maxf(p.y, 0.0)) + p.x) * side, FL + p.y, q + lean(q) * p.y))
			g.face(ring, Vector3(0, 0, 1 if fore else -1))


func floor_slab(g: Geo, fore: bool) -> void:
	var st: PackedFloat32Array = _stations(fore, 2)
	var rows: Array = []
	for q: float in st:
		if q > QG + 0.1:
			continue
		var r := PackedVector3Array()
		for k: int in 5:
			r.append(Vector3(lerpf(-1, 1, k / 4.0) * (wide(q) - 0.2), FL, q))
		rows.append(r)
	var uvs: Array = []
	for r: PackedVector3Array in rows:
		var u := PackedVector2Array()
		for p: Vector3 in r:
			u.append(Vector2(p.x, p.z))
		uvs.append(u)
	g.use(Color("d9cfbd"), Geo.SHELL, 1.0)
	g.grid(rows, false, Vector3(0, -50, 0), uvs)


## A thick arch of shell concrete with an opening `w` wide and `h` high, from z0 to z1.
func arch(g: Geo, w: float, h: float, thick: float, z0: float, z1: float, r: float = 1.0, foot_y: float = 0.0) -> void:
	var inner: PackedVector2Array = arch_line(w, h, r, 5)
	var outer: PackedVector2Array = arch_line(w + thick * 2.0, h + thick, r + thick, 5)
	var mid := Vector3(0, FL + 1.0, (z0 + z1) * 0.5)
	var rows := func(line: PackedVector2Array, z: float) -> PackedVector3Array:
		var o := PackedVector3Array()
		for p: Vector2 in line:
			o.append(Vector3(p.x, FL + p.y + (foot_y if p.y == 0.0 else 0.0), z))
		return o
	const CUT := 0.07
	var big: PackedVector2Array = arch_line(w + thick * 2.0 - CUT * 2.0, h + thick - CUT, r + thick - CUT, 5)
	var small: PackedVector2Array = arch_line(w + CUT * 2.0, h + CUT, r + CUT, 5)
	var a: Array = [rows.call(outer, z0 + CUT), rows.call(outer, z1 - CUT)]
	g.grid(a, false, mid)
	g.grid([rows.call(outer, z1 - CUT), rows.call(big, z1)], false, mid)
	g.grid([rows.call(big, z1), rows.call(small, z1)], false, Vector3(0, 2, z0 - 9))
	g.grid([rows.call(small, z1), rows.call(inner, z1 - CUT)], false, Vector3(0, 9, z0 - 9))
	g.grid([rows.call(inner, z1 - CUT), rows.call(inner, z0 + CUT)], false, Vector3(0, 60, mid.z))
	g.grid([rows.call(inner, z0 + CUT), rows.call(small, z0)], false, Vector3(0, 9, z1 + 9))
	g.grid([rows.call(small, z0), rows.call(big, z0)], false, Vector3(0, 2, z1 + 9))
	g.grid([rows.call(big, z0), rows.call(outer, z0 + CUT)], false, mid)


## Up the right side, over and down the left, with round shoulders.
static func arch_line(w: float, h: float, r: float, steps: int) -> PackedVector2Array:
	var x: float = w * 0.5
	r = minf(r, minf(x, h))
	var out := PackedVector2Array([Vector2(x, 0)])
	for i: int in steps + 1:
		var a: float = PI * 0.5 * i / steps
		out.append(Vector2(x - r + cos(a) * r, h - r + sin(a) * r))
	for i: int in steps + 1:
		var a: float = PI * 0.5 + PI * 0.5 * i / steps
		out.append(Vector2(r - x + cos(a) * r, h - r + sin(a) * r))
	out.append(Vector2(-x, 0))
	return out


## The planked stern. Short hull: a round window into the great tank. Long hull: the back door.
func stern(g: Geo) -> void:
	var out := Vector3(0, lean(q0), -1).normalized()
	g.use(Color("ab8259"), Geo.STRAKE, 0.0)
	if long:
		var ring: PackedVector3Array = outline(q0, 0.0)
		for p: Vector2 in [Vector2(-1.4, 0.0), Vector2(-1.4, 2.8), Vector2(1.4, 2.8), Vector2(1.4, 0.0)]:
			ring.append(_on_plane(q0, p.x, p.y))
		g.face(ring, out)
		g.use(SHELLC, Geo.SHELL)
		arch(g, 2.3, 2.5, 0.42, q0 - 0.85, q0 + 0.35, 1.0)
		return
	const R := 1.5
	var c := Vector2(0, 2.55)
	var edge: PackedVector3Array = outline(q0, 0.0)
	edge.append(_on_plane(q0, 0, 0))
	var flat := PackedVector2Array()
	for p: Vector3 in edge:
		flat.append(Vector2(p.x, p.y - FL))
	var hole := PackedVector3Array()
	var rim := PackedVector3Array()
	for i: int in 41:
		var d := Vector2(sin(TAU * i / 40.0), cos(TAU * i / 40.0))
		var hit := c + d * 9.0
		for k: int in flat.size():
			var x: Variant = Geometry2D.segment_intersects_segment(c, c + d * 20.0, flat[k], flat[(k + 1) % flat.size()])
			if x != null:
				hit = x
		var h: Vector2 = c + d * R
		hole.append(_on_plane(q0, h.x, h.y))
		rim.append(_on_plane(q0, hit.x, hit.y))
	g.grid([hole, rim], false, Vector3(0, 3, 0))
	g.use(SHELLC, Geo.SHELL)
	var ringv := PackedVector3Array()
	for p: Vector3 in hole:
		ringv.append(p)
	var keep: Transform3D = g.t
	g.t = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 - atan(lean(q0))), _on_plane(q0, c.x, c.y))
	g.turned(PackedVector2Array([Vector2(R, -0.3), Vector2(R + 0.35, -0.3), Vector2(R + 0.42, 0.2), Vector2(R + 0.28, 0.32), Vector2(R, 0.26), Vector2(R, -0.3)]), 32)
	g.t = keep


func front_porch(g: Geo) -> void:
	g.use(SHELLC, Geo.SHELL)
	arch(g, 3.3, 3.1, 0.5, QG - 0.75, QG + 1.9, 1.25)
	# Two boat doors stand open against the porch.
	for side: float in [-1.0, 1.0]:
		var keep: Transform3D = g.t
		g.t = Transform3D(Basis(Vector3.UP, side * 0.32), Vector3(side * 2.98, FL, QG + 1.95))
		g.use(TEAL, Geo.PAINT)
		g.box(Vector3(0, 1.45, 0), Vector3(1.5, 2.8, 0.12), 0.0, 0.04)
		g.use(CEDAR, Geo.WOOD)
		for y: float in [0.35, 1.05, 2.6]:
			g.box(Vector3(0, y, 0), Vector3(1.52, 0.18, 0.2), 0.0, 0.03)
		g.use(SHELLC, Geo.PAINT)
		var at: Transform3D = g.t
		g.t = at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.85, 0.0))
		g.turned(PackedVector2Array([Vector2(0.27, -0.13), Vector2(0.4, -0.13), Vector2(0.4, 0.13), Vector2(0.27, 0.13), Vector2(0.27, -0.13)]), 16)
		g.t = keep


# --- Deck, rail, ramp, basin --------------------------------------------------------------------

const BASIN_X := 14.25
const BASIN_Z := 19.35
const BASIN_AT := -1.95
const DECK_FRONT := 16.5
const DECK_BACK := -20.7


static func basin_half(z: float) -> float:
	return BASIN_X * pow(maxf(1.0 - pow(absf((z - BASIN_AT) / BASIN_Z), 3.2), 0.0), 1.0 / 3.2)


## The deck's outer line. It is the same at every stage: the long hull grows over the open pier.
static func deck_half(z: float) -> float:
	var f: RefCounted = _plan()
	return minf(f.wide(clampf(z, -18.4, QF)) + 3.1, basin_half(z) - 0.95)


static var _long_plan: RefCounted

static func _plan() -> RefCounted:
	if _long_plan == null:
		_long_plan = new(true)
	return _long_plan


func deck(g: Geo) -> void:
	g.use(DECKING, Geo.DECK)
	var spans: Array = [[DECK_BACK, q0, false], [q0, QG, true], [QG, DECK_FRONT, false]]
	for s: Array in spans:
		var steps: int = maxi(2, int((s[1] - s[0]) / 1.1))
		for side: float in [-1.0, 1.0]:
			var rows: Array = []
			var uvs: Array = []
			for i: int in steps + 1:
				var z: float = lerpf(s[0], s[1], float(i) / steps)
				var a: float = wide(z) + 0.1 if s[2] else 0.0
				rows.append(PackedVector3Array([Vector3(a * side, FL, z), Vector3(deck_half(z) * side, FL, z)]))
				uvs.append(PackedVector2Array([Vector2(a * side, z), Vector2(deck_half(z) * side, z)]))
			g.grid(rows, false, Vector3(0, -80, 0), uvs)
	# The edge beam, all round.
	var ring := PackedVector3Array()
	for i: int in 47:
		var z: float = lerpf(DECK_FRONT, DECK_BACK, i / 46.0)
		ring.append(Vector3(deck_half(z) + 0.02, FL - 0.13, z))
	var back: PackedVector3Array = ring.duplicate()
	back.reverse()
	for p: Vector3 in back:
		ring.append(Vector3(-p.x, p.y, p.z))
	ring.append(ring[0])
	g.use(CEDAR_DARK, Geo.WOOD)
	g.beam(ring, Vector3.UP, 0.32, 0.2, 0.03, false)


## Places along the deck's edge, about `gap` metres apart, from the ramp round to the ramp: [place, outward angle].
static func edge_places(gap: float, inset: float) -> Array[Transform3D]:
	var line := PackedVector3Array()
	for x: float in [2.5, 4.0]:
		line.append(Vector3(x, FL, DECK_FRONT - inset))
	for i: int in 75:
		var z: float = lerpf(DECK_FRONT - inset, DECK_BACK + inset, i / 74.0)
		line.append(Vector3(deck_half(z) - inset, FL, z))
	var other: PackedVector3Array = line.duplicate()
	other.reverse()
	for p: Vector3 in other:
		line.append(Vector3(-p.x, p.y, p.z))
	var total: float = 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var count: int = roundi(total / gap)
	var out: Array[Transform3D] = []
	var at: float = 0.0
	var want: float = 0.0
	var made: int = 0
	for i: int in line.size() - 1:
		var l: float = line[i].distance_to(line[i + 1])
		while made <= count and want <= at + l + 0.001:
			var p: Vector3 = line[i].lerp(line[i + 1], clampf((want - at) / maxf(l, 0.001), 0.0, 1.0))
			var d: Vector3 = (line[i + 1] - line[i]).normalized()
			out.append(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p))
			made += 1
			want = total * made / count
		at += l
	return out


func rail(g: Geo, posts: Array[Transform3D]) -> void:
	var path := PackedVector3Array()
	for p: Transform3D in posts:
		path.append(p.origin + Vector3(0, 1.02, 0))
	g.use(CEDAR, Geo.WOOD)
	g.beam(path, Vector3.UP, 0.1, 0.2, 0.025)
	g.use(SHELLC, Geo.PAINT)
	for y: float in [0.38, 0.7]:
		var rope := PackedVector3Array()
		for i: int in path.size():
			rope.append(path[i] + Vector3(0, y - 1.02, 0))
			if i < path.size() - 1:
				rope.append((path[i] + path[i + 1]) * 0.5 + Vector3(0, y - 1.1, 0))
		g.tube(rope, PackedFloat32Array([0.035]), 4)


func ramp(g: Geo) -> void:
	const Z1 := 21.6
	const Y1 := -0.62
	g.use(DECKING, Geo.DECK)
	var a: float = DECK_FRONT - 0.05
	const FLAT := 17.35   # level over the basin's rim, then down
	g.grid([PackedVector3Array([Vector3(-2.1, FL, a), Vector3(2.1, FL, a)]), PackedVector3Array([Vector3(-2.1, FL, FLAT), Vector3(2.1, FL, FLAT)]), PackedVector3Array([Vector3(-2.1, Y1, Z1), Vector3(2.1, Y1, Z1)])], false, Vector3(0, -50, 19),
		[PackedVector2Array([Vector2(-2.1, 0), Vector2(2.1, 0)]), PackedVector2Array([Vector2(-2.1, 0.9), Vector2(2.1, 0.9)]), PackedVector2Array([Vector2(-2.1, 5.3), Vector2(2.1, 5.3)])])
	g.use(SHELLC, Geo.SHELL)
	for side: float in [-1.0, 1.0]:
		var ring: Array = []
		for x: float in [2.02, 2.4]:
			ring.append(PackedVector3Array([Vector3(x * side, FL + 0.2, a - 0.1), Vector3(x * side, FL + 0.2, FLAT), Vector3(x * side, Y1 + 0.35, Z1), Vector3(x * side, DEEP, Z1), Vector3(x * side, DEEP, a - 0.1)]))
		g.face(ring[1], Vector3(side, 0, 0))
		g.face(ring[0], Vector3(-side, 0, 0))
		g.grid([(ring[0] as PackedVector3Array).slice(0, 4), (ring[1] as PackedVector3Array).slice(0, 4)], false, Vector3(2.2 * side, -40, 10))
	g.face(PackedVector3Array([Vector3(-2.1, Y1, Z1), Vector3(2.1, Y1, Z1), Vector3(2.1, DEEP, Z1), Vector3(-2.1, DEEP, Z1)]), Vector3.BACK)


## The basin's rim: a beach inside, so nobody who falls in is stuck, a straight wall outside, 3 m deep.
func basin(g: Geo) -> void:
	var prof: Array[Vector2] = [Vector2(-1.7, -0.12), Vector2(-0.5, 0.38), Vector2(-0.36, RIM - 0.02), Vector2(-0.2, RIM), Vector2(0.25, RIM), Vector2(0.38, RIM - 0.1), Vector2(0.5, -0.8), Vector2(0.5, DEEP)]
	var rows: Array = []
	for p: Vector2 in prof:
		rows.append(basin_line(p.x, p.y))
	g.use(SHELLC, Geo.SHELL)
	g.grid(rows.slice(0, 5), true, Vector3(BASIN_X, -30, BASIN_AT))
	g.grid(rows.slice(4, 8), true, Vector3(0, 0, BASIN_AT))
	g.use(Color("8fa39a"), Geo.SHELL)
	g.face(basin_line(-1.6, -0.12), Vector3.UP)


static func basin_line(off: float, y: float, count: int = 72) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in count:
		var a: float = TAU * i / count
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(BASIN_X * signf(d.x) * pow(absf(d.x), 2.0 / 3.2), BASIN_Z * signf(d.y) * pow(absf(d.y), 2.0 / 3.2))
		var nn := Vector2(signf(p.x) * pow(absf(p.x) / BASIN_X, 2.2) / BASIN_X, signf(p.y) * pow(absf(p.y) / BASIN_Z, 2.2) / BASIN_Z).normalized()
		p += nn * off
		out.append(Vector3(p.x, y, BASIN_AT + p.y))
	return out


func basin_water(g: Geo) -> void:
	var a: PackedVector3Array = basin_line(-0.72, WATER)
	var b: PackedVector3Array = basin_line(-3.4, WATER)
	var ua := PackedVector2Array()
	var ub := PackedVector2Array()
	for i: int in a.size() + 1:
		ua.append(Vector2(1, 0))
		ub.append(Vector2(0, 0))
	g.use(Color.WHITE, 0.0)
	g.grid([a, b], true, Vector3(BASIN_X, -40, 0), [ua, ub])
	var from: int = g.v.size()
	g.face(b, Vector3.UP)
	for i: int in range(from, g.v.size()):
		g.uv[i] = Vector2.ZERO
