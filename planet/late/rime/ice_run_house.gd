extends RefCounted
## [late] The Ice Run (ice_run.gd): the derrick tower, the start house on top of it, the lift with its winding wheel,
## the bobsled, and the deck where the run ends.

const Path := preload("ice_run_path.gd")
const Geo := preload("ice_run_mesh.gd")
const Track := preload("ice_run_track.gd")
const Root := preload("ice_run_root.gd")

const TIMBER := Track.TIMBER
const PALE := Track.TIMBER_PALE
const ORANGE := Track.ORANGE
const RUST := Track.RUST
const STONE := Track.STONE
const WHITE := Color(0.8, 0.83, 0.86, 0.0)
const NAVY := Color(0.035, 0.075, 0.17, 0.0)
const STEEL := Color(0.25, 0.28, 0.31, 0.0)
const WARM := Color(1.0, 0.64, 0.28, 0.35)
const COLD := Color(0.35, 0.75, 1.0, 0.3)

const C := Root.TOWER
const Y := Root.DECK_Y
const BASE: float = 4.35         # half the tower's foot
const HEAD: float = 2.95         # half its top
const LEVELS: Array[float] = [0.9, 6.6, 12.0, 17.0, 21.6, 25.6, 29.2]
const HX: float = 3.5            # half the deck, east to west
const Z0: float = 11.9           # the deck's edge over the run, and its back
const Z1: float = 20.9
const EAVE: float = 33.5
const RIDGE: float = 36.6
const END := Vector3(-28.3, 1.0, 30.56)   # the middle of the landing deck
const END_GATE: float = 8.2  # its gate's top: the board hangs over the camera that follows Lumi through, 3.7 m above the deck
const END_SIZE := Vector2(5.4, 6.0)


static func _half(y: float) -> float:
	return lerpf(BASE, HEAD, clampf(y / 29.2, -0.1, 1.0))


static func _leg(i: int, y: float) -> Vector3:
	var h: float = _half(y)
	return Vector3(C.x + (h if i == 1 or i == 2 else -h), y, C.z + (h if i >= 2 else -h))


static func tower(g: Geo, low: bool) -> void:
	for i: int in 4:
		var foot: Vector3 = Track.on_ground(_leg(i, 0.0))
		g.paint = ORANGE
		g.beam(_leg(i, -1.0), _leg(i, 29.4), 0.52, 0.52)
		g.paint = STONE
		g.block(Vector3(1.7, 1.7, 2.6), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), foot + Vector3(0, -0.65, 0)))
		g.paint = STEEL
		g.box(Vector3(0.95, 0.24, 0.95), Transform3D(Basis(), foot + Vector3(0, 0.76, 0)))
	for k: int in LEVELS.size():
		var y: float = LEVELS[k]
		for i: int in 4:
			var j: int = (i + 1) % 4
			var a: Vector3 = _leg(i, y)
			var b: Vector3 = _leg(j, y)
			g.paint = ORANGE
			g.beam(a, b, 0.24, 0.32, Vector3.UP.cross(b - a), low)
			if k == LEVELS.size() - 1:
				continue
			var y1: float = LEVELS[k + 1]
			g.paint = RUST
			g.beam(a, _leg(j, y1), 0.16, 0.22, Vector3.UP, true)
			g.beam(b, _leg(i, y1), 0.16, 0.22, Vector3.UP, true)
			g.paint = STEEL
			var m: Vector3 = (a + _leg(j, y1)) * 0.5
			g.box(Vector3(0.5, 0.5, 0.5) if i % 2 == 0 else Vector3(0.5, 0.5, 0.5), Transform3D(Basis(), m))
	# Raking struts under the wide deck.
	g.paint = TIMBER
	for sx: float in [-1.0, 1.0]:
		for z: float in [Z0 + 0.4, C.z, Z1 - 0.4]:
			g.beam(Vector3(C.x + sx * 2.7, Y - 3.2, clampf(z, C.z - 2.8, C.z + 2.8)), Vector3(C.x + sx * (HX - 0.1), Y - 0.5, z), 0.24, 0.24, Vector3.BACK)
	for x: float in [-2.4, 0.0, 2.4]:
		g.beam(Vector3(C.x + x, Y - 3.0, C.z - 2.95), Vector3(C.x + x, Y - 0.5, Z0 + 0.2), 0.22, 0.22)
		g.beam(Vector3(C.x + x, Y - 3.0, C.z + 2.95), Vector3(C.x + x, Y - 0.5, Z1 - 0.2), 0.22, 0.22)


## Planks side by side from a to b (their ends on that line), each `up` long.
static func _planks(g: Geo, a: Vector3, b: Vector3, up: Vector3, thick: float, wide: float = 0.32, tone: Color = PALE) -> void:
	var l: Vector3 = b - a
	var n: int = maxi(1, roundi(l.length() / wide))
	var x: Vector3 = l / n
	for i: int in n:
		var c: Color = tone.darkened(0.28 * fposmod(i * 0.618, 1.0))
		c.a = tone.a
		g.paint = c
		var o: Vector3 = a + x * (i + 0.5)
		var z: Vector3 = up.normalized()
		var xx: Vector3 = x.normalized()
		g.box(Vector3(x.length() - 0.018, thick, up.length()), Transform3D(Basis(xx, z.cross(xx), z), o + up * 0.5))


static func house(g: Geo, snow: Geo, glow: Geo, low: bool) -> void:
	var xw: float = C.x - HX
	var xe: float = C.x + HX
	# The floor on its joists.
	_planks(g, Vector3(xw, Y - 0.05, Z0), Vector3(xw, Y - 0.05, Z1), Vector3(HX * 2.0, 0, 0), 0.1, 0.36)
	g.paint = TIMBER
	for z: float in [Z0 + 0.15, C.z - 2.4, C.z, C.z + 2.4, Z1 - 0.15]:
		g.beam(Vector3(xw - 0.15, Y - 0.3, z), Vector3(xe + 0.15, Y - 0.3, z), 0.3, 0.4, Vector3.BACK)
	for x: float in [xw + 0.12, xe - 0.12]:
		g.beam(Vector3(x, Y - 0.28, Z0 - 0.1), Vector3(x, Y - 0.28, Z1 + 0.1), 0.28, 0.44)
	# Corner posts, plates and the frame of the open front.
	for x: float in [xw + 0.2, xe - 0.2]:
		for z: float in [Z0 + 0.9, 15.55, 18.45, Z1 - 0.2]:
			g.paint = TIMBER
			g.beam(Vector3(x, Y, z), Vector3(x, EAVE, z), 0.32, 0.32)
		g.beam(Vector3(x, EAVE, Z0 + 0.5), Vector3(x, EAVE, Z1 + 0.2), 0.34, 0.36)
	g.paint = TIMBER
	for z: float in [Z0 + 0.9, C.z + 0.3, Z1 - 0.2]:
		g.beam(Vector3(xw + 0.1, EAVE, z), Vector3(xe - 0.1, EAVE, z), 0.3, 0.36, Vector3.BACK)
		g.beam(Vector3(C.x, EAVE, z), Vector3(C.x, RIDGE - 0.3, z), 0.26, 0.26)
	for sx: float in [-1.0, 1.0]:  # braces in the front gate
		g.beam(Vector3(C.x + sx * (HX - 0.3), Y + 2.2, Z0 + 0.9), Vector3(C.x + sx * (HX - 1.4), EAVE - 0.15, Z0 + 0.9), 0.2, 0.2)
	# The back wall towards the yard: planks, a wide lit window, a round one in the gable. The west wall: two windows.
	_planks(g, Vector3(xw + 0.3, Y, Z1 - 0.2), Vector3(xe - 0.3, Y, Z1 - 0.2), Vector3(0, 1.0, 0), 0.12, 0.34, TIMBER_WALL)
	_planks(g, Vector3(xw + 0.3, Y, Z1 - 0.2), Vector3(C.x - 1.9, Y, Z1 - 0.2), Vector3(0, EAVE - Y, 0), 0.14, 0.34, TIMBER_WALL)
	_planks(g, Vector3(C.x + 1.9, Y, Z1 - 0.2), Vector3(xe - 0.3, Y, Z1 - 0.2), Vector3(0, EAVE - Y, 0), 0.14, 0.34, TIMBER_WALL)
	for i: int in 20:  # the gable, board by board under the slope
		var x: float = lerpf(-HX + 0.2, HX - 0.2, (i + 0.5) / 20.0)
		var top: float = lerpf(RIDGE, EAVE, absf(x) / (HX + 0.0)) - 0.05
		if top - EAVE > 0.2:
			g.paint = Color(TIMBER_WALL.darkened(0.25 * fposmod(i * 0.618, 1.0)), 0.3)
			for z: float in [Z1 - 0.2, Z0 + 0.9]:
				g.box(Vector3(0.34, 0.12, top - EAVE), Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(C.x + x, (top + EAVE) * 0.5, z)))
	_window(g, glow, Transform3D(Basis(), Vector3(C.x, Y + 2.05, Z1 - 0.12)), Vector2(3.6, 1.9), 4, 2)
	_window(g, glow, Transform3D(Basis(), Vector3(C.x, EAVE + 1.15, Z1 - 0.08)), Vector2(1.3, 1.1), 2, 2)
	_planks(g, Vector3(xw + 0.2, Y, 15.7), Vector3(xw + 0.2, Y, 18.3), Vector3(0, EAVE - Y, 0), 0.14, 0.34, TIMBER_WALL)
	for z: float in [14.2, 19.6]:
		var l: float = 2.3 if z > 15.0 else 2.5
		_planks(g, Vector3(xw + 0.2, Y, z - l * 0.5), Vector3(xw + 0.2, Y, z + l * 0.5), Vector3(0, 1.0, 0), 0.14, 0.34, TIMBER_WALL)
		_window(g, glow, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(xw + 0.16, Y + 2.05, z)), Vector2(2.0, 1.9), 2, 2)
	# The east side: open to the lift, with rails; a bench along the west wall, a stove by the back.
	for r: Array in [[Z0 + 1.0, 15.5], [18.5, Z1 - 0.3]]:
		_rail(g, Vector3(xe - 0.2, Y, r[0]), Vector3(xe - 0.2, Y, r[1]))
	_rail(g, Vector3(xw + 0.3, Y, Z0 + 0.35), Vector3(C.x - 1.75, Y, Z0 + 0.35))
	_rail(g, Vector3(C.x + 1.75, Y, Z0 + 0.35), Vector3(xe - 0.3, Y, Z0 + 0.35))
	g.paint = PALE
	g.beam(Vector3(xw + 0.7, Y + 0.5, 13.6), Vector3(xw + 0.7, Y + 0.5, 18.0), 0.55, 0.1)
	for z: float in [14.0, 15.8, 17.6]:
		g.box(Vector3(0.45, 0.46, 0.1), Transform3D(Basis(), Vector3(xw + 0.7, Y + 0.23, z)))
	g.paint = STEEL
	g.lathe(PackedVector3Array([Vector3(0.36, 0, 0), Vector3(0.42, 0.1, 1), Vector3(0.42, 0.95, 1), Vector3(0.3, 1.1, 1), Vector3(0.13, 1.14, 0), Vector3(0.13, 7.2, 0), Vector3(0, 7.2, 0)]), 14, Transform3D(Basis(), Vector3(C.x - 1.9, Y, 19.7)))
	g.lathe(PackedVector3Array([Vector3(0.3, 7.25, 0), Vector3(0.05, 7.55, 0), Vector3(0, 7.55, 0)]), 12, Transform3D(Basis(), Vector3(C.x - 1.9, Y, 19.7)))
	glow.paint = Color(1.0, 0.45, 0.15, 0.6)
	glow.box(Vector3(0.05, 0.3, 0.34), Transform3D(Basis(), Vector3(C.x - 1.49, Y + 0.45, 19.7)))
	# The roof: boards, and a thick quilt of snow that hangs over.
	var run := Vector3(HX + 0.75, 0, 0)
	for sx: float in [-1.0, 1.0]:
		var e := Vector3(C.x + sx * (HX + 0.75), EAVE - (RIDGE - EAVE) * 0.75 / HX + 0.12, 0)
		var r := Vector3(C.x, RIDGE + 0.12, 0)
		var sl: Vector3 = r - e
		_planks(g, e + Vector3(0, 0, Z0 - 0.15), e + Vector3(0, 0, Z1 + 0.75), sl, 0.12, 0.4, TIMBER)
		_quilt(snow, e, r, Z0 - 0.3, Z1 + 0.9, sx, low)
		g.paint = ORANGE  # barge boards in rig orange: the gables read from far off
		for z: float in [Z0 - 0.2, Z1 + 0.8]:
			g.beam(e + Vector3(0, -0.04, z), r + Vector3(0, -0.04, z), 0.1, 0.42, Vector3.BACK)
	# A lamp room on the ridge, and its point.
	var top := Vector3(C.x, RIDGE + 0.1, C.z + 0.2)
	g.paint = TIMBER
	g.box(Vector3(1.5, 0.7, 1.5), Transform3D(Basis(), top))
	g.paint = ORANGE
	g.box(Vector3(1.75, 0.14, 1.75), Transform3D(Basis(), top + Vector3(0, 0.42, 0)))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		g.box(Vector3(0.13, 1.2, 0.13), Transform3D(Basis(), top + Vector3(q.x * 0.6, 1.05, q.y * 0.6)))
	g.lathe(PackedVector3Array([Vector3(1.1, 1.6, 0), Vector3(1.12, 1.72, 1), Vector3(0.14, 2.6, 1), Vector3(0.09, 2.7, 0), Vector3(0.06, 3.9, 0), Vector3(0, 3.92, 0)]), 4, Transform3D(Basis(Vector3.UP, PI * 0.25), top))
	glow.paint = Color(1.0, 0.68, 0.32, 0.5)
	glow.box(Vector3(1.0, 1.1, 1.0), Transform3D(Basis(), top + Vector3(0, 1.05, 0)))
	# Two hanging lamps in the gate, one inside.
	for p: Vector3 in [Vector3(C.x - 2.2, EAVE - 0.75, Z0 + 0.9), Vector3(C.x + 2.2, EAVE - 0.75, Z0 + 0.9), Vector3(C.x, EAVE - 0.75, C.z + 0.3)]:
		lantern(g, glow, p, 0.5)


const TIMBER_WALL := Color(0.36, 0.2, 0.11, 0.3)


static func lantern(g: Geo, glow: Geo, p: Vector3, hang: float) -> void:
	g.paint = NAVY
	g.lathe(PackedVector3Array([Vector3(0.21, 0.2, 0), Vector3(0.05, 0.38, 1), Vector3(0.018, 0.4 + hang, 0)]), 6, Transform3D(Basis(), p))
	g.lathe(PackedVector3Array([Vector3(0, -0.24, 0), Vector3(0.17, -0.22, 1), Vector3(0.17, -0.17, 0)]), 6, Transform3D(Basis(), p))
	glow.paint = Color(1.0, 0.66, 0.3, 0.45)
	glow.lathe(PackedVector3Array([Vector3(0.13, -0.18, 0), Vector3(0.165, 0.02, 0), Vector3(0.13, 0.21, 0)]), 6, Transform3D(Basis(), p))


## A window that looks along +z of `t`: warm panes in a timber frame.
static func _window(g: Geo, glow: Geo, t: Transform3D, size: Vector2, nx: int, ny: int) -> void:
	glow.paint = WARM
	glow.box(Vector3(size.x, size.y, 0.05), t)
	g.paint = ORANGE
	for sx: float in [-1.0, 1.0]:
		g.box(Vector3(0.14, size.y + 0.28, 0.2), t * Transform3D(Basis(), Vector3(sx * (size.x * 0.5 + 0.05), 0, 0)))
		g.box(Vector3(size.x + 0.1, 0.14, 0.2), t * Transform3D(Basis(), Vector3(0, sx * (size.y * 0.5 + 0.05), 0)))
	g.paint = TIMBER
	for i: int in range(1, nx):
		g.box(Vector3(0.07, size.y, 0.12), t * Transform3D(Basis(), Vector3((float(i) / nx - 0.5) * size.x, 0, 0)))
	for i: int in range(1, ny):
		g.box(Vector3(size.x, 0.07, 0.12), t * Transform3D(Basis(), Vector3(0, (float(i) / ny - 0.5) * size.y, 0)))


static func _rail(g: Geo, a: Vector3, b: Vector3) -> void:
	g.paint = ORANGE
	g.beam(a + Vector3(0, 1.05, 0), b + Vector3(0, 1.05, 0), 0.12, 0.09, Vector3.UP.cross(b - a), true)
	g.beam(a + Vector3(0, 0.55, 0), b + Vector3(0, 0.55, 0), 0.06, 0.07, Vector3.UP.cross(b - a), true)
	var n: int = maxi(1, roundi(a.distance_to(b) / 1.3))
	for i: int in n + 1:
		var p: Vector3 = a.lerp(b, float(i) / n)
		g.box(Vector3(0.1, 1.05, 0.1), Transform3D(Basis(), p + Vector3(0, 0.52, 0)))


## Snow on one slope of a roof from the eave `e` to the ridge `r`: soft lumps, a round heavy edge.
static func _quilt(g: Geo, e: Vector3, r: Vector3, z0: float, z1: float, sx: float, low: bool) -> void:
	var nn: Vector3 = Vector3(r.y - e.y, absf(r.x - e.x), 0).normalized() * Vector3(sx, 1, 1)
	var m: int = 10 if low else 16
	var k: int = 8
	var base: int = g.v.size()
	var w: int = k + 1
	for i: int in m + 1:
		var t: float = float(i) / m
		var z: float = lerpf(z0, z1, t)
		var ez: float = sin(clampf(minf(t, 1.0 - t) * m * 0.5, 0.0, 1.0) * PI * 0.5)
		for j: int in k + 1:
			var u: float = maxf(0.0, (j - 1.0) / (k - 1.0))
			var th: float = (0.34 + 0.09 * sin(z * 1.7 + sx) + 0.06 * sin(u * 7.0 + z)) * (0.35 + 0.65 * ez) * (0.55 + 0.45 * sin(clampf(u * 5.0, 0.0, 1.0) * PI * 0.5))
			var p: Vector3 = e.lerp(r, u) + Vector3(0, 0, z) + nn * th
			if j == 0:
				p = e + Vector3(sx * -0.05, -0.1 - 0.05 * sin(z * 2.3), z)
			elif j == 1:
				p += Vector3(sx * 0.16, -0.12, 0)
			if i == 0 or i == m:
				p -= nn * th * 0.9
			g._vert(p, nn if j > 1 else (nn + Vector3(sx, -0.2, 0)).normalized())
	g.rows(base, w, m + 1, sx < 0.0)


# --- the lift -----------------------------------------------------------------------------------------------

static func lift(parent: Node3D, g: Geo, glow: Geo, mat_light: Material, root: Root) -> void:
	var l: Vector3 = Root.LIFT
	var x: float = l.x - 1.05
	var top: float = Y + 5.2
	g.paint = ORANGE
	for sz: float in [-1.2, 1.2]:
		g.beam(Vector3(x, -1.8, l.z + sz), Vector3(x, top, l.z + sz), 0.26, 0.26)
		for y: float in LEVELS:  # tied to the tower at every level
			if y > 1.0:
				g.beam(Vector3(x, y, l.z + sz), Vector3(C.x + _half(y), y, l.z + sz), 0.14, 0.18, Vector3.BACK, true)
	g.paint = RUST
	var y0: float = 3.1
	while y0 < Y - 2.0:
		g.beam(Vector3(x - 0.05, y0, l.z - 1.2), Vector3(x - 0.05, y0 + 2.6, l.z + 1.2), 0.1, 0.12, Vector3.RIGHT, true)
		g.beam(Vector3(x - 0.05, y0, l.z + 1.2), Vector3(x - 0.05, y0 + 2.6, l.z - 1.2), 0.1, 0.12, Vector3.RIGHT, true)
		y0 += 2.6
	# The head: a winding wheel as over every shaft on Rime.
	g.paint = TIMBER
	for sz: float in [-1.2, 1.2]:
		g.beam(Vector3(x - 0.2, top, l.z + sz), Vector3(l.x + 1.1, top, l.z + sz), 0.26, 0.34, Vector3.BACK)
		g.beam(Vector3(x, top - 1.5, l.z + sz), Vector3(l.x + 0.4, top - 0.1, l.z + sz), 0.18, 0.18, Vector3.BACK)
	g.beam(Vector3(l.x + 0.9, top, l.z - 1.35), Vector3(l.x + 0.9, top, l.z + 1.35), 0.24, 0.3)
	var hub := Vector3(l.x - 0.55, top + 0.75, l.z)
	g.paint = STEEL
	for sz: float in [-0.45, 0.45]:
		g.beam(hub + Vector3(-0.75, -0.75, sz), hub + Vector3(0, 0.05, sz), 0.12, 0.14, Vector3.BACK, true)
		g.beam(hub + Vector3(0.75, -0.75, sz), hub + Vector3(0, 0.05, sz), 0.12, 0.14, Vector3.BACK, true)
		g.beam(Vector3(hub.x, top + 0.05, hub.z + sz * 2.6), Vector3(hub.x, top + 0.05, hub.z), 0.2, 0.2, Vector3.RIGHT, true)
	g.rod(hub + Vector3(0, 0, -0.55), hub + Vector3(0, 0, 0.55), 0.07, 8)
	g.paint = ORANGE
	var rim := PackedVector3Array()
	for i: int in 25:
		rim.append(hub + Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0) * 1.05)
	g.tube(rim, 0.09, 0.09, 6, false)
	for i: int in 6:
		g.rod(hub, hub + Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0) * 1.0, 0.045, 5)
	g.paint = STEEL
	for sz: float in [-0.12, 0.12]:
		g.rod(Vector3(hub.x - 1.05, 0.3, hub.z + sz), Vector3(hub.x - 1.05, hub.y, hub.z + sz), 0.022, 4)
	# The gangway into the start house.
	_planks(g, Vector3(x + 0.05, Y - 0.04, l.z - 1.05), Vector3(x + 0.05, Y - 0.04, l.z + 1.05), Vector3(C.x + HX - x - 0.05, 0, 0), 0.1, 0.35)
	for sz: float in [-1.12, 1.12]:
		_rail(g, Vector3(x - 0.2, Y, l.z + sz), Vector3(C.x + HX, Y, l.z + sz))
		g.paint = TIMBER
		g.beam(Vector3(x, Y - 0.2, l.z + sz), Vector3(C.x + HX - 0.3, Y - 0.2, l.z + sz), 0.18, 0.22, Vector3.BACK, true)
	# The stand at the foot: a timber platform with a ramp towards the yard and one to the run-out.
	var gy: float = l.y - 0.02
	_planks(g, Vector3(l.x - 1.3, gy - 0.05, l.z - 1.7), Vector3(l.x + 1.7, gy - 0.05, l.z - 1.7), Vector3(0, 0, 3.4), 0.1, 0.33)
	g.paint = TIMBER
	g.box(Vector3(2.9, 1.6, 3.3), Transform3D(Basis(), Vector3(l.x + 0.2, gy - 0.9, l.z)))
	_ramp(g, Vector3(l.x + 0.2, gy, l.z + 1.7), Vector3(0, 0, 1), 2.8, 4.2)
	_ramp(g, Vector3(l.x + 1.7, gy, l.z), Vector3(1, 0, 0), 2.8, 4.2)
	# Lamps at the foot, and a light line up both guides: the tower never stands in the dark.
	for sz: float in [-1.0, 1.0]:
		var p := Vector3(l.x + 1.55, gy, l.z + sz * 1.55)
		g.paint = ORANGE
		g.box(Vector3(0.16, 2.6, 0.16), Transform3D(Basis(), p + Vector3(0, 1.0, 0)))
		g.beam(p + Vector3(0.05, 2.25, 0), p + Vector3(-0.5, 2.25, 0), 0.09, 0.1, Vector3.UP, true)
		lantern(g, glow, p + Vector3(-0.42, 1.75, 0), 0.1)
		glow.paint = Color(1.0, 0.66, 0.32, 0.12)
		glow.box(Vector3(0.05, Y - 3.4, 0.07), Transform3D(Basis(), Vector3(x + 0.15, Y * 0.5 + 1.2, l.z + sz * 1.2)))
	for i: int in 4:  # and a lamp at each foot of the tower, turned up its legs
		var f: Vector3 = Track.on_ground(_leg(i, 0.0)) + Vector3(0, 1.05, 0)
		var o: Vector3 = (Vector3(C.x, f.y, C.z) - f).normalized() * 0.75
		g.paint = STEEL
		g.box(Vector3(0.36, 0.3, 0.36), Transform3D(Basis(), f + o * 0.6 + Vector3(0, -0.12, 0)))
		glow.paint = Color(1.0, 0.7, 0.38, 0.1)
		glow.box(Vector3(0.26, 0.05, 0.26), Transform3D(Basis(), f + o * 0.6 + Vector3(0, 0.06, 0)))
		glow.box(Vector3(0.07, 26.0, 0.07), Transform3D(_lean(i), (_leg(i, 1.6) + _leg(i, 27.6)) * 0.5 + o * 0.42))
	# The cage.
	var car := Node3D.new()
	car.name = "LiftCar"
	car.position = l
	parent.add_child(car)
	root.lift_car = car
	var k := Geo.new()
	var kg := Geo.new()
	_planks(k, Vector3(-0.88, -0.05, -0.88), Vector3(0.88, -0.05, -0.88), Vector3(0, 0, 1.76), 0.1, 0.3)
	k.paint = ORANGE
	for sx: float in [-0.88, 0.88]:
		for sz: float in [-0.88, 0.88]:
			k.box(Vector3(0.1, 2.75, 0.1), Transform3D(Basis(), Vector3(sx, 1.3, sz)))
		k.box(Vector3(0.12, 0.14, 1.86), Transform3D(Basis(), Vector3(sx, -0.12, 0)))
		k.box(Vector3(1.86, 0.14, 0.12), Transform3D(Basis(), Vector3(0, -0.12, sx)))
	for sz: float in [-0.88, 0.88]:
		for h: float in [0.55, 1.02]:
			k.box(Vector3(1.7, 0.08, 0.06), Transform3D(Basis(), Vector3(0, h, sz)))
	for h: float in [0.55, 1.02]:
		k.box(Vector3(0.06, 0.08, 1.7), Transform3D(Basis(), Vector3(0.88, h, 0)))
	k.lathe(PackedVector3Array([Vector3(1.4, 2.62, 0), Vector3(1.42, 2.74, 1), Vector3(0.2, 3.1, 1), Vector3(0, 3.12, 0)]), 4, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
	k.paint = STEEL
	for sz: float in [-1.0, 1.0]:  # shoes on the guides
		k.box(Vector3(0.36, 0.5, 0.1), Transform3D(Basis(), Vector3(-0.95, 0.1, sz)))
		k.box(Vector3(0.36, 0.5, 0.1), Transform3D(Basis(), Vector3(-0.95, 2.3, sz)))
	kg.paint = Color(1.0, 0.66, 0.3, 0.45)
	kg.box(Vector3(0.7, 0.05, 0.7), Transform3D(Basis(), Vector3(0, 2.6, 0)))
	part(car, k, "Cage", KitMat.paint_vc("restored"))
	part(car, kg, "CageLight", mat_light, true)


static func _lean(i: int) -> Basis:
	var y: Vector3 = (_leg(i, 28.0) - _leg(i, 0.0)).normalized()
	var x: Vector3 = Vector3.RIGHT - y * y.x
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## A plank ramp from the edge at `p` outwards and down into the ground.
static func _ramp(g: Geo, p: Vector3, out: Vector3, wide: float, long: float, deg: float = 20.0) -> void:
	var side: Vector3 = Vector3.UP.cross(out)
	var d: Vector3 = (out * cos(deg_to_rad(deg)) + Vector3.DOWN * sin(deg_to_rad(deg))) * long
	var n: Vector3 = d.cross(side).normalized()
	if n.y < 0.0:
		n = -n
	var c: int = roundi(long / 0.34)
	for i: int in c:
		g.paint = Color(PALE.darkened(0.28 * fposmod(i * 0.618, 1.0)), 0.3)
		g.beam(p + d * ((i + 0.5) / c) - n * 0.05 - side * wide * 0.5, p + d * ((i + 0.5) / c) - n * 0.05 + side * wide * 0.5, long / c - 0.02, 0.1, out, true)
	g.paint = TIMBER
	for sx: float in [-1.0, 1.0]:
		g.beam(p + side * sx * (wide * 0.5 - 0.1) - n * 0.24, p + d + side * sx * (wide * 0.5 - 0.1) - n * 0.24, 0.2, 0.3, side, true)
	g.paint = ORANGE
	for sx: float in [-1.0, 1.0]:
		g.beam(p + side * sx * (wide * 0.5) + n * 0.05, p + d + side * sx * (wide * 0.5) + n * 0.05, 0.12, 0.14, side, true)


static func part(parent: Node3D, g: Geo, name_: String, mat: Material, own: bool = false, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = g.commit(own)
	mi.material_override = mat
	if own:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mi.set_meta("no_collide", true)
	parent.add_child(mi)
	return mi


# --- the sled -------------------------------------------------------------------------------------------------

## A small two-seat bob: a painted shell with a round nose, two padded seats, steel runners. -z is ahead.
static func sled(parent: Node3D, root: Root) -> void:
	var g := Geo.new()
	# The shell: cuts from the nose to the tail, [z, half width, bottom, side height].
	var cuts: Array = [[-1.62, 0.1, 0.34, 0.44], [-1.52, 0.3, 0.24, 0.6], [-1.3, 0.45, 0.17, 0.74], [-1.0, 0.54, 0.14, 0.84], [-0.72, 0.58, 0.13, 0.86],
		[-0.3, 0.6, 0.13, 0.72], [0.3, 0.6, 0.13, 0.64], [0.9, 0.58, 0.14, 0.62], [1.22, 0.55, 0.16, 0.7]]
	var w: int = 13
	for pass_: int in 2:  # outside, inside
		var base: int = g.v.size()
		for q: Array in cuts:
			for j: int in w:
				var a: float = lerpf(-PI * 0.5, PI * 0.5, float(j) / (w - 1))
				var e: float = 0.55
				var sx: float = signf(sin(a)) * pow(absf(sin(a)), e)
				var cy: float = 1.0 - pow(absf(cos(a)), e)
				var in_: float = 0.05 * pass_
				var p := Vector3(sx * (q[1] - in_), lerpf(q[2] + in_, q[3], cy), q[0])
				g.paint = ORANGE if pass_ == 0 else NAVY
				if pass_ == 0 and absf(cy - 0.62) < 0.26 and absf(sin(a)) > 0.5:
					g.paint = WHITE
				g._vert(p, (Vector3(sin(a), -cos(a) * 0.9, -0.5 if q[0] < -1.2 else 0.0)).normalized() * (1.0 if pass_ == 0 else -1.0))
		g.rows(base, w, cuts.size(), pass_ == 0)
	# The nose's deck and the tail.
	g.paint = ORANGE
	var deck: int = g.v.size()
	for i: int in 5:
		var q: Array = cuts[i]
		for j: int in 5:
			var x: float = lerpf(-1.0, 1.0, j / 4.0)
			g._vert(Vector3(x * q[1], q[3] + 0.1 * (1.0 - x * x) * minf(q[1] * 2.0, 1.0), q[0]), Vector3(x * 0.3, 1, -0.25).normalized())
	g.rows(deck, 5, 5, false)
	g.rows(deck, 5, 5, true)
	# The tail is what the rider's camera sees: a round painted board with a white band, a number plate and lamps.
	var tail := PackedVector2Array()
	for j: int in w:
		var a: float = lerpf(-PI * 0.5, PI * 0.5, float(j) / (w - 1))
		tail.append(Vector2(signf(sin(a)) * pow(absf(sin(a)), 0.55) * 0.56, lerpf(0.15, 0.7, 1.0 - pow(absf(cos(a)), 0.55))))
	for band: Array in [[0.0, 0.34, ORANGE], [0.34, 0.5, WHITE], [0.5, 1.0, ORANGE]]:
		g.paint = band[2]
		var tb: int = g.v.size()
		for j: int in w:
			for y: float in [band[0], band[1]]:
				g._vert(Vector3(tail[j].x, lerpf(tail[j].y, 0.7, y), 1.23), Vector3(tail[j].x * 0.5, 0.1, 1).normalized())
		g.rows(tb, 2, w, false)
		g.rows(tb, 2, w, true)
	g.paint = NAVY
	g.lathe(PackedVector3Array([Vector3(0.17, 0.0, 0), Vector3(0.17, 0.025, 1), Vector3(0, 0.03, 0)]), 18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.47, 1.23)))
	g.paint = WHITE
	g.lathe(PackedVector3Array([Vector3(0.13, 0.0, 0), Vector3(0.13, 0.034, 1), Vector3(0, 0.038, 0)]), 18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.47, 1.23)))
	var rim := PackedVector3Array()
	for sx: float in [1.0, -1.0]:
		for i: int in range(4, cuts.size()):
			var q: Array = cuts[i if sx > 0.0 else cuts.size() + 3 - i]
			rim.append(Vector3(sx * (q[1] - 0.02), q[3] + 0.01, q[0]))
	g.paint = NAVY
	g.tube(rim, 0.045, 0.045, 6)
	g.box(Vector3(1.1, 0.06, 1.95), Transform3D(Basis(), Vector3(0, 0.17, 0.25)))
	# Seats: the second is free.
	for z: float in [0.32, 1.02]:
		g.box(Vector3(0.78, 0.4, 0.1), Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.48, z + 0.08)))
	g.paint = STEEL
	for sx: float in [-0.42, 0.42]:
		g.tube(PackedVector3Array([Vector3(sx, 0.3, -1.55), Vector3(sx, 0.1, -1.4), Vector3(sx, 0.03, -1.15), Vector3(sx, 0.03, 1.2), Vector3(sx, 0.1, 1.36)]), 0.035, 0.035, 6)
		for z: float in [-0.95, 0.0, 0.95]:
			g.box(Vector3(0.05, 0.16, 0.12), Transform3D(Basis(), Vector3(sx, 0.1, z)))
	g.paint = NAVY
	g.tube(PackedVector3Array([Vector3(-0.52, 0.7, 1.24), Vector3(-0.5, 0.92, 1.42), Vector3(0.5, 0.92, 1.42), Vector3(0.52, 0.7, 1.24)]), 0.035, 0.035, 6)
	g.paint = Color(0.8, 0.83, 0.86, 0.0)
	g.lathe(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0.17, 0.0, 0), Vector3(0.17, 0.02, 1), Vector3(0, 0.025, 0)]), 16, Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, 0.88, -1.12)))
	var gl := Geo.new()
	for sx: float in [-0.38, 0.38]:
		gl.paint = Color(1.0, 0.3, 0.12, 0.3)
		gl.lathe(PackedVector3Array([Vector3(0.065, 0.0, 0), Vector3(0.05, 0.03, 0), Vector3(0, 0.04, 0)]), 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx, 0.55, 1.235)))
		gl.paint = Color(1.0, 0.8, 0.5, 0.3)
		gl.ball(Transform3D(Basis().scaled(Vector3(0.07, 0.07, 0.05)), Vector3(sx * 0.62, 0.66, -1.5)), 9, 5)
	for q: int in gl.uv.size():
		gl.uv[q] = Vector2(-1000, 0)
	var s := Node3D.new()
	s.name = "Bobsled"
	s.set_meta("seat", Vector3(0, 0.2, -0.12))
	s.transform = Path.frame(0.0)
	parent.add_child(s)
	part(s, g, "Shell", KitMat.paint_vc("restored"))
	part(s, gl, "SledLamps", root.lights, true)
	root.sled = s


# --- the end ---------------------------------------------------------------------------------------------------

static func landing(g: Geo, glow: Geo) -> void:
	var a := Vector3(END.x - END_SIZE.x * 0.5, END.y - 0.05, END.z - END_SIZE.y * 0.5)
	var b: Vector3 = a + Vector3(END_SIZE.x, 0, 0)
	_planks(g, a, b, Vector3(0, 0, END_SIZE.y), 0.1, 0.36)
	g.paint = TIMBER
	g.box(Vector3(END_SIZE.x - 0.1, 3.0, END_SIZE.y - 0.1), Transform3D(Basis(), END + Vector3(0, -1.61, 0)))
	for x: float in [a.x + 0.05, b.x - 0.05]:
		g.beam(Vector3(x, END.y - 0.28, a.z - 0.05), Vector3(x, END.y - 0.28, a.z + END_SIZE.y + 0.05), 0.2, 0.4)
	_ramp(g, Vector3(a.x, END.y, END.z), Vector3(-1, 0, 0), 3.2, 7.0, 19.0)
	_ramp(g, Vector3(END.x, END.y, a.z), Vector3(0, 0, -1), 3.2, 7.0, 19.0)
	_rail(g, Vector3(a.x, END.y, a.z + END_SIZE.y - 0.1), Vector3(b.x, END.y, a.z + END_SIZE.y - 0.1))
	for r: Array in [[Vector3(a.x + 0.05, END.y, END.z + 1.75), Vector3(a.x + 0.05, END.y, a.z + END_SIZE.y - 0.1)], [Vector3(a.x + 0.05, END.y, a.z + 0.1), Vector3(a.x + 0.05, END.y, END.z - 1.75)],
			[Vector3(a.x + 0.1, END.y, a.z + 0.05), Vector3(END.x - 1.75, END.y, a.z + 0.05)], [Vector3(END.x + 1.75, END.y, a.z + 0.05), Vector3(b.x, END.y, a.z + 0.05)]]:
		_rail(g, r[0], r[1])
	# A gate over the last metres: here it ends.
	var gx: float = b.x + 0.35
	for sz: float in [-2.55, 2.55]:
		g.paint = ORANGE
		g.beam(Vector3(gx, -2.0, END.z + sz), Vector3(gx, END_GATE, END.z + sz), 0.34, 0.34)
		g.beam(Vector3(gx, END_GATE - 1.6, END.z + sz), Vector3(gx, END_GATE - 0.4, END.z + sz * 0.55), 0.2, 0.2)
		lantern(g, glow, Vector3(gx - 0.42, 4.3, END.z + sz), 0.3)
		g.paint = ORANGE
		g.beam(Vector3(gx, 5.0, END.z + sz), Vector3(gx - 0.55, 5.0, END.z + sz), 0.1, 0.12, Vector3.UP, true)
	g.paint = ORANGE
	g.beam(Vector3(gx, END_GATE - 0.25, END.z - 3.0), Vector3(gx, END_GATE - 0.25, END.z + 3.0), 0.36, 0.42)
	g.paint = Color(0.8, 0.83, 0.86, 1.0)  # a chequered board, black and yellow as on the rigs
	g.box(Vector3(0.14, 0.7, 4.2), Transform3D(Basis(), Vector3(gx, END_GATE - 0.88, END.z)))


# --- what stands solid ------------------------------------------------------------------------------------------

static func _solid_ramp(k: Geo, p: Vector3, out: Vector3, wide: float, long: float, deg: float) -> void:
	var d: Vector3 = (out * cos(deg_to_rad(deg)) + Vector3.DOWN * sin(deg_to_rad(deg))) * long
	var n: Vector3 = Vector3.UP.cross(out).cross(d).normalized()
	n = n if n.y > 0.0 else -n
	k.beam(p - n * 0.5 - out * 0.02, p + d - n * 0.5, wide, 1.0, Vector3.UP.cross(out), true)


static func _wall_box(k: Geo, a: Vector3, b: Vector3, h: float, t: float = 0.12) -> void:
	k.beam(a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), t, h, Vector3.UP.cross(b - a), true)


static func solid(k: Geo) -> void:
	for i: int in 4:
		k.beam(_leg(i, -1.5), _leg(i, 6.0), 0.8, 0.8)
		k.box(Vector3(1.7, 2.6, 1.7), Transform3D(Basis(), Track.on_ground(_leg(i, 0.0)) + Vector3(0, -0.65, 0)))
	# The lift: mast, stand, ramps.
	var l: Vector3 = Root.LIFT
	for sz: float in [-1.2, 1.2]:
		k.box(Vector3(0.3, 6.0, 0.3), Transform3D(Basis(), Vector3(l.x - 1.05, 1.5, l.z + sz)))
	k.box(Vector3(0.14, 3.0, 2.4), Transform3D(Basis(), Vector3(l.x - 1.1, 1.3, l.z)))
	k.box(Vector3(3.0, 1.8, 3.4), Transform3D(Basis(), Vector3(l.x + 0.2, l.y - 0.92, l.z)))
	_solid_ramp(k, Vector3(l.x + 0.2, l.y - 0.02, l.z + 1.7), Vector3(0, 0, 1), 2.8, 4.2, 20.0)
	_solid_ramp(k, Vector3(l.x + 1.7, l.y - 0.02, l.z), Vector3(1, 0, 0), 2.8, 4.2, 20.0)
	# The start house: floor, gangway, walls and rails; its open front and the lift's shaft are closed to walkers.
	var xw: float = C.x - HX
	var xe: float = C.x + HX
	k.box(Vector3(HX * 2.0, 0.3, Z1 - Z0), Transform3D(Basis(), Vector3(C.x, Y - 0.15, (Z0 + Z1) * 0.5)))
	k.box(Vector3(l.x - 0.95 - xe + 0.1, 0.3, 2.3), Transform3D(Basis(), Vector3((l.x - 0.95 + xe) * 0.5, Y - 0.15, l.z)))
	_wall_box(k, Vector3(xw + 0.2, Y, Z0), Vector3(xw + 0.2, Y, Z1), EAVE - Y)
	_wall_box(k, Vector3(xw, Y, Z1 - 0.2), Vector3(xe, Y, Z1 - 0.2), EAVE - Y)
	_wall_box(k, Vector3(xw, Y, Z0 + 0.35), Vector3(xe, Y, Z0 + 0.35), 1.15)
	_wall_box(k, Vector3(xe - 0.2, Y, Z0), Vector3(xe - 0.2, Y, 15.7), 1.15)
	_wall_box(k, Vector3(xe - 0.2, Y, 18.3), Vector3(xe - 0.2, Y, Z1), 1.15)
	for sz: float in [-1.12, 1.12]:
		_wall_box(k, Vector3(xe - 0.2, Y, l.z + sz), Vector3(l.x - 0.95, Y, l.z + sz), 1.15)
	_wall_box(k, Vector3(l.x - 0.98, Y, l.z - 1.12), Vector3(l.x - 0.98, Y, l.z + 1.12), 1.15)
	# The landing.
	k.box(Vector3(END_SIZE.x, 3.2, END_SIZE.y), Transform3D(Basis(), END + Vector3(0, -1.6, 0)))
	var a := Vector3(END.x - END_SIZE.x * 0.5, END.y, END.z - END_SIZE.y * 0.5)
	_solid_ramp(k, Vector3(a.x, END.y, END.z), Vector3(-1, 0, 0), 3.2, 7.0, 19.0)
	_solid_ramp(k, Vector3(END.x, END.y, a.z), Vector3(0, 0, -1), 3.2, 7.0, 19.0)
	_wall_box(k, Vector3(a.x, END.y, a.z + END_SIZE.y - 0.1), Vector3(a.x + END_SIZE.x, END.y, a.z + END_SIZE.y - 0.1), 1.1)
	_wall_box(k, Vector3(a.x + 0.05, END.y, END.z + 1.75), Vector3(a.x + 0.05, END.y, a.z + END_SIZE.y), 1.1)
	_wall_box(k, Vector3(a.x + 0.05, END.y, a.z), Vector3(a.x + 0.05, END.y, END.z - 1.75), 1.1)
	_wall_box(k, Vector3(a.x, END.y, a.z + 0.05), Vector3(END.x - 1.75, END.y, a.z + 0.05), 1.1)
	_wall_box(k, Vector3(END.x + 1.75, END.y, a.z + 0.05), Vector3(a.x + END_SIZE.x, END.y, a.z + 0.05), 1.1)
	for sz: float in [-2.55, 2.55]:
		k.box(Vector3(0.4, END_GATE + 2.0, 0.4), Transform3D(Basis(), Vector3(a.x + END_SIZE.x + 0.35, END_GATE * 0.5 - 1.0, END.z + sz)))
