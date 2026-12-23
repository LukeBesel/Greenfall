extends RefCounted
## [late works] What fills the Reef Hall: the great tank, the tunnel through it, the wall tanks, the round skylight,
## the tall jellyfish cylinder, coral columns before the door, touch pools, benches and lamps.
## Panes of the tanks are drawn by reef_hall_aqua.gdshader: UV2.x 0 clear pane, 1 water's surface, 2 far wall of water,
## 3 the cylinder; COLOR.a how much water one looks through.

const Geo := preload("res://planet/late/tidewell/reef_hall_geo.gd")
const Frame := preload("res://planet/late/tidewell/reef_hall_frame.gd")
const FL := Frame.FL

const PANE := 0.0
const TOP := 1.0
const WALL := 2.0
const TUBE := 3.0

const T1 := -1.5           ## the great tank's front
const T0 := -14.2          ## its back, once the tunnel runs through it
const DEPTH := 5.0         ## its water over the floor
const TUN_W := 3.4         ## the tunnel, inside
const TUN_H := 3.15
const WALL_X := 6.3        ## the wall tanks' fronts
const WALL_Z := Vector2(0.4, 8.1)
const WALL_TOP := 4.1
const SKY := Vector3(0, 0, -7.4)   ## the round skylight
const SKY_R := 3.5
const JEL := Vector3(0, 0, 3.75)    ## the jellyfish cylinder
const JEL_R := 1.95
const JEL_TOP := 17.2
const COLS: Array[Vector3] = [Vector3(-5.6, 0, 14.0), Vector3(5.6, 0, 14.0)]   ## coral columns on the deck
const COL_R := 1.05
const COL_H := 4.3


# --- The great tank ---------------------------------------------------------------------------

static func tank_back(f: Frame) -> float:
	return T0 if f.long else f.q0 + 0.5


static func tank_half(f: Frame, z: float, y: float) -> float:
	return maxf(f.half(z, y) - 0.52, 0.2)


## The outline of a wall of water across the hull, with the tunnel's arch cut from its foot.
static func _sheet(f: Frame, z: float, y0: float, y1: float, tunnel: bool) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i: int in 9:
		var y: float = lerpf(y0, y1, i / 8.0)
		r.append(Vector3(tank_half(f, z, y), FL + y, z))
	for i: int in range(8, -1, -1):
		r.append(Vector3(-r[i].x, r[i].y, z))
	if tunnel:
		var arch: PackedVector2Array = Frame.arch_line(TUN_W + 0.7, TUN_H + 0.35, 2.0, 7)
		arch.reverse()
		for p: Vector2 in arch:
			r.append(Vector3(p.x, FL + maxf(p.y, y0), z))
	return r


static func tank_water(g: Geo, f: Frame, tunnel: bool) -> void:
	var z0: float = tank_back(f)
	g.use(Color(1, 1, 1, 0.5), PANE)
	g.face(_sheet(f, T1, 0.4, DEPTH, tunnel), Vector3.BACK)
	g.use(Color(1, 1, 1, 0.9 if not tunnel else 0.5), WALL if not tunnel else PANE)
	if tunnel:
		g.face(_sheet(f, z0, 0.4, DEPTH, true), Vector3.FORWARD)
	g.use(Color(1, 1, 1, 0.75), WALL)
	for side: float in [-1.0, 1.0]:
		var rows: Array = []
		for k: int in 9:
			var y: float = lerpf(0.1, DEPTH, k / 8.0)
			var r := PackedVector3Array()
			for i: int in 9:
				var z: float = lerpf(T1, z0, i / 8.0)
				r.append(Vector3(tank_half(f, z, y) * side, FL + y, z))
			rows.append(r)
		g.grid(rows, false, Vector3(0, 2, (T1 + z0) * 0.5))
	g.use(Color(1, 1, 1, 0.6), TOP)
	var top: Array = []
	for i: int in 9:
		var z: float = lerpf(T1, z0, i / 8.0)
		var x: float = tank_half(f, z, DEPTH - 0.2)
		top.append(PackedVector3Array([Vector3(-x, FL + DEPTH - 0.2, z), Vector3(0, FL + DEPTH - 0.2, z), Vector3(x, FL + DEPTH - 0.2, z)]))
	g.grid(top, false, Vector3(0, -20, 0))


static func tunnel_glass(g: Geo) -> void:
	var line: PackedVector2Array = Frame.arch_line(TUN_W, TUN_H, 1.7, 8)
	var rows: Array = []
	for i: int in 7:
		var r := PackedVector3Array()
		for p: Vector2 in line:
			r.append(Vector3(p.x, FL + p.y, lerpf(T1 - 0.38, T0 + 0.38, i / 6.0)))
		rows.append(r)
	g.use(Color(1, 1, 1, 0.42), PANE)
	g.grid(rows, false, Vector3(0, 40, T0 * 0.5))


## Kerbs, cappings, posts and arches of the tank: shell concrete below, timber above.
static func tank_frame(g: Geo, f: Frame, tunnel: bool) -> void:
	var ends: Array = [T1, T0] if tunnel else [T1]
	for z: float in ends:
		var out: float = 1.0 if z == T1 else -1.0
		var x: float = f.half(z, 0.3) - 0.3
		g.use(Frame.SHELLC, Geo.SHELL, 1.0)
		if tunnel:
			for side: float in [-1.0, 1.0]:
				g.box(Vector3(side * (x + 2.0) * 0.5, FL + 0.25, z), Vector3(x - 2.0, 0.55, 0.5), 0.0, 0.07)
		else:
			g.box(Vector3(0, FL + 0.25, z), Vector3(x * 2.0, 0.55, 0.6), 0.0, 0.07)
		if tunnel:
			f.arch(g, TUN_W, TUN_H, 0.42, z - 0.4, z + 0.4, 1.7)
		g.use(Frame.CEDAR, Geo.WOOD, 1.0)
		var xt: float = f.half(z, DEPTH) - 0.15
		g.box(Vector3(0, FL + DEPTH + 0.05, z), Vector3(xt * 2.0, 0.42, 0.46), 0.0, 0.05)
		for px: float in ([3.6, 6.2] if z == T1 else [3.0]):
			var top: float = minf(DEPTH, f._top_at(z, px) - 0.3)
			for side: float in [-1.0, 1.0]:
				g.box(Vector3(side * px, FL + top * 0.5, z + out * 0.06), Vector3(0.16, top, 0.34), 0.0, 0.03)
		if not tunnel:
			g.box(Vector3(0, FL + DEPTH * 0.5, z + 0.06), Vector3(0.16, DEPTH, 0.34), 0.0, 0.03)
	if tunnel:  # hoops that carry the tunnel, and its kerbs
		for i: int in range(1, 5):
			var z: float = lerpf(T1, T0, i / 5.0)
			var path := PackedVector3Array()
			for p: Vector2 in Frame.arch_line(TUN_W + 0.02, TUN_H + 0.01, 1.7, 7):
				path.append(Vector3(p.x, FL + p.y, z))
			g.use(Frame.CEDAR, Geo.WOOD, 1.0)
			g.beam(path, Vector3.BACK, 0.22, 0.16, 0.03, false)
		g.use(Frame.SHELLC, Geo.SHELL, 1.0)
		for side: float in [-1.0, 1.0]:
			g.beam(PackedVector3Array([Vector3(side * 1.74, FL + 0.14, T1 - 0.36), Vector3(side * 1.74, FL + 0.14, T0 + 0.36)]), Vector3.UP, 0.32, 0.34, 0.06)


# --- The wall tanks (stage 3) -------------------------------------------------------------------

static func wall_water(g: Geo, f: Frame) -> void:
	for side: float in [-1.0, 1.0]:
		g.use(Color(1, 1, 1, 0.45), PANE)
		g.face(PackedVector3Array([Vector3(side * WALL_X, FL + 0.4, WALL_Z.x), Vector3(side * WALL_X, FL + 0.4, WALL_Z.y), Vector3(side * WALL_X, FL + WALL_TOP, WALL_Z.y), Vector3(side * WALL_X, FL + WALL_TOP, WALL_Z.x)]), Vector3(-side, 0, 0))
		for z: float in [WALL_Z.x, WALL_Z.y]:
			var ring := PackedVector3Array([Vector3(side * WALL_X, FL + WALL_TOP, z), Vector3(side * WALL_X, FL + 0.4, z)])
			for i: int in 6:
				var y: float = lerpf(0.4, WALL_TOP, i / 5.0)
				ring.append(Vector3(side * tank_half(f, z, y), FL + y, z))
			g.face(ring, Vector3(0, 0, signf(z - 2.0)))
		g.use(Color(1, 1, 1, 0.75), WALL)
		var rows: Array = []
		for k: int in 7:
			var y: float = lerpf(0.1, WALL_TOP, k / 6.0)
			var r := PackedVector3Array()
			for i: int in 6:
				var z: float = lerpf(WALL_Z.x, WALL_Z.y, i / 5.0)
				r.append(Vector3(side * tank_half(f, z, y), FL + y, z))
			rows.append(r)
		g.grid(rows, false, Vector3(0, 2, 4))
		g.use(Color(1, 1, 1, 0.6), TOP)
		var y1: float = WALL_TOP - 0.2
		g.grid([PackedVector3Array([Vector3(side * WALL_X, FL + y1, WALL_Z.x), Vector3(side * WALL_X, FL + y1, WALL_Z.y)]),
			PackedVector3Array([Vector3(side * tank_half(f, WALL_Z.x, y1), FL + y1, WALL_Z.x), Vector3(side * tank_half(f, WALL_Z.y, y1), FL + y1, WALL_Z.y)])], false, Vector3(0, -40, 0))


static func wall_frame(g: Geo, f: Frame) -> void:
	for side: float in [-1.0, 1.0]:
		var zm: float = (WALL_Z.x + WALL_Z.y) * 0.5
		var l: float = WALL_Z.y - WALL_Z.x
		g.use(Frame.SHELLC, Geo.SHELL, 1.0)
		g.box(Vector3(side * WALL_X, FL + 0.25, zm), Vector3(0.5, 0.55, l + 0.5), 0.0, 0.07)
		g.use(Frame.CEDAR, Geo.WOOD, 1.0)
		g.box(Vector3(side * WALL_X, FL + WALL_TOP + 0.05, zm), Vector3(0.4, 0.36, l + 0.5), 0.0, 0.05)
		for i: int in 4:
			g.box(Vector3(side * (WALL_X - 0.04), FL + WALL_TOP * 0.5, lerpf(WALL_Z.x, WALL_Z.y, i / 3.0)), Vector3(0.32, WALL_TOP, 0.16), 0.0, 0.03)
		for z: float in [WALL_Z.x, WALL_Z.y]:
			var x1: float = f.half(z, 0.3) - 0.3
			g.use(Frame.SHELLC, Geo.SHELL, 1.0)
			g.box(Vector3(side * (WALL_X + x1) * 0.5, FL + 0.25, z), Vector3(x1 - WALL_X, 0.55, 0.4), 0.0, 0.07)
			g.use(Frame.CEDAR, Geo.WOOD, 1.0)
			var x2: float = f.half(z, WALL_TOP) - 0.2
			g.box(Vector3(side * (WALL_X + x2) * 0.5, FL + WALL_TOP + 0.05, z), Vector3(x2 - WALL_X, 0.36, 0.36), 0.0, 0.05)


# --- The round skylight (stage 2) ----------------------------------------------------------------

static func skylight(g: Geo) -> void:
	g.use(Frame.SHELLC, Geo.SHELL)
	var r: float = SKY_R
	g.turned(PackedVector2Array([Vector2(r + 0.1, 6.4), Vector2(r + 1.55, 6.5), Vector2(r + 1.25, 7.3), Vector2(r + 0.8, 8.1), Vector2(r + 0.5, 9.1), Vector2(r + 0.42, 9.6), Vector2(r + 0.3, 9.7), Vector2(r - 0.05, 9.7), Vector2(r - 0.12, 9.55), Vector2(r + 0.1, 6.4)]), 36, SKY)
	g.use(Frame.CEDAR, Geo.WOOD)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var path := PackedVector3Array()
		for i: int in 8:
			var e: float = PI * 0.5 * i / 7.0
			path.append(SKY + Vector3(cos(a) * maxf(cos(e), 0.03) * (r + 0.05), 9.6 + sin(e) * 2.4, sin(a) * maxf(cos(e), 0.03) * (r + 0.05)))
		g.beam(path, Vector3(-sin(a), 0, cos(a)), 0.18, 0.26, 0.03, false)
	g.use(Frame.TEAL, Geo.PAINT)
	g.turned(PackedVector2Array([Vector2(0.62, 11.88), Vector2(0.62, 12.08), Vector2(0.4, 12.3), Vector2(0.0, 12.38)]), 14, SKY)


static func skylight_glass(g: Geo) -> void:
	var rows: Array = []
	var uvs: Array = []
	for i: int in 7:
		var e: float = PI * 0.5 * i / 6.0
		var row := PackedVector3Array()
		var u := PackedVector2Array()
		for k: int in 33:
			var a: float = TAU * k / 32.0
			row.append(SKY + Vector3(cos(a) * maxf(cos(e), 0.02) * SKY_R, 9.6 + sin(e) * 2.35, sin(a) * maxf(cos(e), 0.02) * SKY_R))
			u.append(Vector2(k * 0.5, i * 0.5))
		rows.append(row)
		uvs.append(u)
	g.use(Color.WHITE, 1.2, 1.2)
	g.grid(rows, false, SKY + Vector3(0, 8, 0), uvs)


# --- The jellyfish cylinder (stage 3) --------------------------------------------------------------

static func cylinder(g: Geo) -> void:
	var r: float = JEL_R
	g.use(Frame.SHELLC, Geo.SHELL, 1.0)
	g.turned(PackedVector2Array([Vector2(r + 0.62, FL - 0.1), Vector2(r + 0.6, FL + 0.4), Vector2(r + 0.45, FL + 0.55), Vector2(r + 0.12, FL + 0.62), Vector2(r - 0.05, FL + 0.62)]), 32, JEL)
	g.use(Frame.SHELLC, Geo.SHELL)   # where it goes through the roof: a collar that flares into the planks
	g.turned(PackedVector2Array([Vector2(r + 0.06, 6.9), Vector2(r + 1.75, 7.2), Vector2(r + 1.5, 8.0), Vector2(r + 0.95, 8.7), Vector2(r + 0.55, 9.25), Vector2(r + 0.4, 9.7), Vector2(r + 0.3, 9.8), Vector2(r + 0.05, 9.8), Vector2(r + 0.06, 6.9)]), 32, JEL)
	# Six laminated ribs, bent like the hull's, close over it as a bud.
	g.use(Frame.CEDAR, Geo.WOOD)
	for k: int in 6:
		var a: float = TAU * (k + 0.5) / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		var path := PackedVector3Array()
		for i: int in 15:
			var u: float = i / 14.0
			var y: float = lerpf(9.0, JEL_TOP + 0.12, 1.0 - pow(1.0 - u, 1.35))
			path.append(JEL + d * (bud(y) + 0.2 + 0.5 * pow(1.0 - u, 4.0)) + Vector3(0, y, 0))
		g.beam(path, Vector3(-d.z, 0, d.x), 0.3, 0.42, 0.05, false, 0.7)
	g.use(Frame.TEAL, Geo.PAINT)
	for y: float in [11.8, 14.1]:
		g.turned(PackedVector2Array([Vector2(r + 0.03, y - 0.09), Vector2(r + 0.14, y - 0.09), Vector2(r + 0.14, y + 0.09), Vector2(r + 0.03, y + 0.09)]), 32, JEL)
	g.turned(PackedVector2Array([Vector2(0.5, JEL_TOP - 0.1), Vector2(0.52, JEL_TOP + 0.16), Vector2(0.36, JEL_TOP + 0.32), Vector2(0.0, JEL_TOP + 0.42)]), 12, JEL)


## The cylinder's radius at a height: straight, then closing to a point.
static func bud(y: float) -> float:
	var u: float = clampf((y - 14.2) / (JEL_TOP - 14.2), 0.0, 1.0)
	return JEL_R * pow(maxf(1.0 - pow(u, 2.3), 0.0), 0.8)


static func cylinder_glass(g: Geo) -> void:
	g.use(Color(1, 1, 1, 0.5), TUBE)
	var prof := PackedVector2Array([Vector2(JEL_R, FL + 0.5), Vector2(JEL_R, 7.0), Vector2(JEL_R, 14.2)])
	for i: int in range(1, 9):
		var y: float = lerpf(14.2, JEL_TOP, sin(PI * 0.5 * i / 8.0))
		prof.append(Vector2(bud(y), y))
	g.turned(prof, 32, JEL)


# --- Coral columns before the door (stage 3) --------------------------------------------------------

static func columns(g: Geo) -> void:
	for at: Vector3 in COLS:
		g.use(Frame.SHELLC, Geo.SHELL)
		g.turned(PackedVector2Array([Vector2(COL_R + 0.45, FL - 0.1), Vector2(COL_R + 0.42, FL + 0.35), Vector2(COL_R + 0.1, FL + 0.6), Vector2(COL_R - 0.05, FL + 0.6)]), 24, at)
		g.turned(PackedVector2Array([Vector2(COL_R - 0.05, FL + COL_H - 0.12), Vector2(COL_R + 0.24, FL + COL_H - 0.1), Vector2(COL_R + 0.3, FL + COL_H + 0.12), Vector2(COL_R + 0.02, FL + COL_H + 0.5), Vector2(COL_R - 0.5, FL + COL_H + 0.78), Vector2(0, FL + COL_H + 0.88)]), 24, at)
		g.use(Frame.CEDAR, Geo.WOOD)
		for k: int in 4:
			var a: float = TAU * (k + 0.5) / 4.0
			var d := Vector3(cos(a), 0, sin(a)) * (COL_R + 0.12)
			g.beam(PackedVector3Array([at + d + Vector3(0, FL + 0.4, 0), at + d + Vector3(0, FL + COL_H, 0)]), Vector3(-d.z, 0, d.x).normalized(), 0.14, 0.2, 0.03, false)


static func columns_glass(g: Geo) -> void:
	g.use(Color(1, 1, 1, 0.8), TUBE)
	for at: Vector3 in COLS:
		g.turned(PackedVector2Array([Vector2(COL_R, FL + 0.5), Vector2(COL_R, FL + COL_H * 0.5), Vector2(COL_R, FL + COL_H)]), 24, at)


# --- Touch pools, benches, the pier behind (stage 1 and 2) --------------------------------------------

const POOLS: Array[Vector3] = [Vector3(-7.1, 0, 5.6), Vector3(7.1, 0, 5.6), Vector3(-7.3, 0, 1.4), Vector3(7.3, 0, 1.4)]


static func pool_ring(at: Vector3, r: Vector2, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in 22:
		var a: float = TAU * i / 22.0
		out.append(at + Vector3(cos(a) * r.x, y, sin(a) * r.y))
	return out


static func pool(g: Geo, at: Vector3, r: Vector2, indoors: float) -> void:
	g.use(Frame.SHELLC, Geo.SHELL, indoors)
	var rows: Array = []
	for p: Vector2 in [Vector2(-0.12, -0.05), Vector2(0.06, 0.5), Vector2(0.06, 0.62), Vector2(-0.02, 0.68), Vector2(-0.2, 0.68), Vector2(-0.28, 0.6), Vector2(-0.32, 0.2)]:
		rows.append(pool_ring(at, r + Vector2(p.x, p.x), FL + p.y))
	g.grid(rows.slice(0, 4), true, at)
	g.grid(rows.slice(3, 5), true, at + Vector3(r.x, -9, 0))
	g.grid(rows.slice(4, 7), true, at + Vector3(40, 0, 0))


static func pool_water(g: Geo, at: Vector3, r: Vector2) -> void:
	var from: int = g.v.size()
	g.use(Color.WHITE, 0.0)
	g.face(pool_ring(at, r - Vector2(0.27, 0.27), FL + 0.55), Vector3.UP)
	for i: int in range(from, g.v.size()):
		g.uv[i] = Vector2(0.6, 0)


## A bench like a small boat: a curved seat on two shell feet.
static func bench(g: Geo, at: Vector3, turn: float, l: float = 2.4) -> void:
	var keep: Transform3D = g.t
	g.t = Transform3D(Basis(Vector3.UP, turn), at)
	g.use(Frame.CEDAR, Geo.WOOD)
	for k: int in 3:
		var path := PackedVector3Array()
		for i: int in 7:
			var u: float = i / 3.0 - 1.0
			path.append(Vector3(u * l * 0.5, 0.46 + 0.1 * u * u * u * u, (k - 1) * 0.17 * (1.0 - 0.35 * u * u)))
		g.beam(path, Vector3.BACK, 0.15, 0.09, 0.02)
	g.use(Frame.SHELLC, Geo.SHELL)
	for x: float in [-0.6, 0.6]:
		g.box(Vector3(x, 0.2, 0), Vector3(0.2, 0.44, 0.44), 0.0, 0.05)
	g.t = keep


# --- Lamps ------------------------------------------------------------------------------------------

static func pile(g: Geo) -> void:
	g.use(Frame.PILE, Geo.WOOD)
	g.turned(PackedVector2Array([Vector2(0.24, Frame.DEEP), Vector2(0.2, 1.95)]), 8)
	g.use(Frame.SHELLC, Geo.PAINT)
	g.turned(PackedVector2Array([Vector2(0.215, 1.62), Vector2(0.235, 1.64), Vector2(0.235, 1.86), Vector2(0.215, 1.88)]), 8)
	g.turned(PackedVector2Array([Vector2(0.23, 1.93), Vector2(0.27, 1.95), Vector2(0.25, 2.05), Vector2(0.0, 2.12)]), 8)


static func stilt(g: Geo) -> void:   # shell concrete, spreading under the deck like a mushroom
	g.use(Frame.SHELLC, Geo.SHELL)
	g.turned(PackedVector2Array([Vector2(0.34, Frame.DEEP), Vector2(0.3, 0.1), Vector2(0.36, 0.36), Vector2(0.62, 0.62)]), 8)


static func post(g: Geo) -> void:
	g.use(Frame.CEDAR_DARK, Geo.WOOD)
	g.beam(PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0, 1.0, 0)]), Vector3.RIGHT, 0.13, 0.13, 0.025)


## The pier's lamps: a glass float in a timber crook.
static func pier_lamp(g: Geo) -> void:
	g.use(Frame.CEDAR_DARK, Geo.WOOD)
	var path := PackedVector3Array()
	for i: int in 9:
		var u: float = i / 8.0
		path.append(Vector3(-0.75 * pow(maxf(u - 0.35, 0.0) / 0.65, 1.8), 2.0 + 1.5 * sin(u * PI * 0.5), 0))
	g.beam(path, Vector3.BACK, 0.13, 0.15, 0.03)
	g.use(Frame.TEAL, Geo.PAINT)
	g.turned(PackedVector2Array([Vector2(0.15, 3.28), Vector2(0.17, 3.38), Vector2(0.05, 3.46)]), 8, Vector3(-0.72, 0, 0))


static func pier_lamp_glass(g: Geo) -> void:
	g.use(Color.WHITE, 0.0)
	g.turned(PackedVector2Array([Vector2(0.0, 2.86), Vector2(0.14, 2.9), Vector2(0.23, 3.03), Vector2(0.23, 3.15), Vector2(0.15, 3.28)]), 10, Vector3(-0.72, 0, 0))


## Glass floats hung from the keel, in threes.
static func pendant(g: Geo) -> void:
	g.use(Frame.TEAL, Geo.PAINT)
	for p: Vector3 in [Vector3(0, -1.5, 0), Vector3(0.42, -2.1, 0.1), Vector3(-0.3, -2.6, -0.2)]:
		g.tube(PackedVector3Array([Vector3(p.x * 0.3, 0, p.z * 0.3), p + Vector3(0, 0.2, 0)]), PackedFloat32Array([0.018]), 3)


static func pendant_glass(g: Geo) -> void:
	g.use(Color.WHITE, 0.0)
	for p: Vector3 in [Vector3(0, -1.5, 0), Vector3(0.42, -2.1, 0.1), Vector3(-0.3, -2.6, -0.2)]:
		g.turned(PackedVector2Array([Vector2(0.0, -0.24), Vector2(0.15, -0.19), Vector2(0.24, -0.03), Vector2(0.21, 0.12), Vector2(0.1, 0.21), Vector2(0.0, 0.23)]), 10, p)
