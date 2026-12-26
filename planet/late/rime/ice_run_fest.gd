extends RefCounted
## [late] The Ice Run, stage 2 (ice_run.gd): lanterns on the trestles, flags at the bends, long cloths on the tower,
## strings of lamps, and a small grandstand where guests of ice watch the finish.

const Path := preload("ice_run_path.gd")
const Geo := preload("ice_run_mesh.gd")
const Track := preload("ice_run_track.gd")
const House := preload("ice_run_house.gd")
const Root := preload("ice_run_root.gd")
const CLOTH := preload("ice_run_flag.gdshader")

const STAND := Vector3(2.0, 0.0, 25.9)   # the middle of its front bench's row; it looks to the yard over the run-out
const STAND_W: float = 10.4
const ROWS: int = 3
const ROW_D: float = 1.15
const ROW_H: float = 0.75
const FIRST_Y: float = 1.35
const ORANGE_C := Color(0.86, 0.24, 0.04)
const WHITE_C := Color(0.84, 0.88, 0.94)
const NAVY_C := Color(0.05, 0.14, 0.36)
const TEAL_C := Color(0.06, 0.42, 0.46)


static func build(parent: Node3D, root: Root, low: bool) -> void:
	var g := Geo.new()
	var glow := Geo.new()
	var cloth := Geo.new()
	var ice := Geo.new()
	_flags(g, cloth)
	_drapes(g, cloth)
	_stand(g, glow, cloth, low)
	_guests(ice, g, glow, low)
	_strings(g, glow, low)
	for q: int in glow.uv.size():
		glow.uv[q] = Vector2(-1000, 0)
	House.part(parent, g, "FestFrame", KitMat.paint_vc("restored"))
	House.part(parent, glow, "FestLights", root.lights, true)
	House.part(parent, ice, "Guests", KitMat.snow())
	root.cloth = ShaderMaterial.new()
	root.cloth.shader = CLOTH
	var c: MeshInstance3D = House.part(parent, cloth, "Cloth", root.cloth, true)
	c.extra_cull_margin = 1.0
	_lanterns(parent, root)


static func _flag(g: Geo, cloth: Geo, foot: Vector3, high: float, size: Vector2, away: Vector3, dye: Color, i: int) -> void:
	g.paint = House.STEEL
	g.beam(foot, foot + Vector3(0, high, 0), 0.1, 0.1, Vector3.RIGHT, true)
	g.paint = House.ORANGE
	g.box(Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), foot + Vector3(0, high + 0.05, 0)))
	var nx: int = 8
	var side: Vector3 = away.cross(Vector3.UP).normalized()
	var base: int = cloth.v.size()
	for j: int in nx + 1:
		var u: float = float(j) / nx
		for k: int in 3:
			# A swallow's tail, and it hangs a little.
			var y: float = high - 0.1 - size.y * k * 0.5 - 0.16 * size.x * u * u
			var x: float = size.x * u * (1.0 - (0.22 if k == 1 else 0.0) * u)
			cloth.paint = Color(WHITE_C if k == 1 and false else dye, fposmod(i * 0.37, 1.0))
			cloth._vert(foot + Vector3(0, y, 0) + away * x, side, 0.0, Vector2(x, k * size.y * 0.5), Vector2(1, 0))
	cloth.rows(base, 3, nx + 1)


## Flags along the outer walls of the bends and beside the straights, all blowing one way.
static func _flags(g: Geo, cloth: Geo) -> void:
	var wind := Vector3(0.86, 0, 0.5).normalized()
	var dyes: Array[Color] = [ORANGE_C, WHITE_C, NAVY_C]
	var i: int = 0
	for s: float in Track.BENTS:
		var f: Transform3D = Path.frame(s)
		var side: Vector3 = (f.basis.x * Vector3(1, 0, 1)).normalized()
		var r: Vector3 = Track.outer_rim(s)
		var p: Vector3 = f * (r + Vector3(signf(r.x) * 0.2, -0.5, 0)) + side * signf(r.x) * 0.12
		g.paint = House.STEEL
		g.beam(f * (r + Vector3(signf(r.x) * -0.05, -0.7, 0)), p, 0.09, 0.09, Vector3.UP, true)
		_flag(g, cloth, p, 3.4, Vector2(2.1, 1.15), wind, dyes[i % 3], i)
		i += 1
	# A row of tall ones on the yard's side of the run-out.
	for k: int in 7:
		var s2: float = lerpf(424.0, Path.length() - 11.0, k / 6.0)
		var f2: Transform3D = Path.frame(s2)
		var o: Vector3 = (f2.basis.x * Vector3(1, 0, 1)).normalized() * (-3.3 - 0.9 * absf(Path.bank(s2)))
		var p2: Vector3 = Track.on_ground(f2.origin + o)
		p2.z = minf(p2.z, 34.6)
		_flag(g, cloth, p2 + Vector3(0, -1.2, 0), 7.6, Vector2(2.6, 1.5), wind, dyes[k % 3], k + 60)
	var tip := Vector3(Root.TOWER.x, House.RIDGE + 3.6, Root.TOWER.z + 0.2)
	_flag(g, cloth, tip, 2.9, Vector2(3.0, 1.6), wind, ORANGE_C, 90)


## Long cloths down the tower: one on each face the yard and the run can see.
static func _drapes(g: Geo, cloth: Geo) -> void:
	for q: Array in [[Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, -1), Vector3(-1, 0, 0)]]:
		var out: Vector3 = q[0]
		var x: Vector3 = q[1]
		var y0: float = 25.2
		var y1: float = 9.0
		var o: Vector3 = Vector3(Root.TOWER.x, 0, Root.TOWER.z)
		g.paint = House.STEEL
		for y: float in [y0, y1]:
			var c: Vector3 = o + out * (House._half(y) + 0.42) + Vector3(0, y, 0)
			g.beam(c - x * 1.75, c + x * 1.75, 0.14, 0.14, out, true)
			for sx: float in [-1.3, 1.3]:
				g.beam(c + x * sx, c + x * sx - out * 0.5, 0.1, 0.1, Vector3.UP, true)
		var n: int = 14
		var stripes: Array = [[-1.6, -0.98, WHITE_C], [-0.98, 0.98, NAVY_C if out.z < 0.0 else ORANGE_C], [0.98, 1.6, WHITE_C]]
		for st: Array in stripes:
			var base: int = cloth.v.size()
			for j: int in n + 1:
				var t: float = float(j) / n
				var y: float = lerpf(y0, y1, t)
				var bow: float = sin(t * PI)
				for k: int in 3:
					var xx: float = lerpf(st[0], st[1], k * 0.5)
					cloth.paint = Color(st[2], 0.31 * absf(out.x) + 0.1)
					cloth._vert(o + out * (House._half(y) + 0.42 + 0.22 * bow) + x * xx + Vector3(0, y, 0), out, 0.0, Vector2(y * 0.6, xx), Vector2(0.35 * bow, 0))
			cloth.rows(base, 3, n + 1)
		# The sign of the run: three chevrons, downhill.
		for j: int in 3:
			var y: float = 20.5 - j * 2.2
			for sx: float in [-1.0, 1.0]:
				var a: Vector3 = Vector3(0, y - 1.0, 0)
				var b: Vector3 = x * sx * 0.75 + Vector3(0, y, 0)
				var lift := func(p: Vector3) -> Vector3:
					var bow: float = sin(clampf(inverse_lerp(y0, y1, p.y), 0.0, 1.0) * PI)
					return o + out * (House._half(p.y) + 0.47 + 0.22 * bow) + p
				var bw: float = 0.35 * sin(clampf(inverse_lerp(y0, y1, y), 0.0, 1.0) * PI)
				var s: int = cloth.v.size()
				cloth.paint = Color(WHITE_C, 0.31 * absf(out.x) + 0.1)
				for p: Vector3 in [a, b, b + Vector3(0, 0.62, 0), a + Vector3(0, 0.62, 0)]:
					cloth._vert(lift.call(p), out, 0.0, Vector2(p.y * 0.6, 0), Vector2(bw, 0))
				cloth.idx.append_array([s, s + 1, s + 2, s, s + 2, s + 3])


# --- the grandstand -----------------------------------------------------------------------------------------

static func _row(i: int) -> Vector3:
	return STAND + Vector3(0, FIRST_Y + ROW_H * i, 0.55 - ROW_D * i)


static func _stand(g: Geo, glow: Geo, cloth: Geo, low: bool) -> void:
	var w: float = STAND_W
	var a0: Vector3 = STAND + Vector3(-w * 0.5, 0, 0)
	for i: int in ROWS:
		var r: Vector3 = _row(i)
		House._planks(g, r + Vector3(-w * 0.5, -0.05, -ROW_D * 0.5), r + Vector3(-w * 0.5, -0.05, ROW_D * 0.5), Vector3(w, 0, 0), 0.1, 0.3)
		var h: float = r.y + 1.6 if i == 0 else ROW_H
		House._planks(g, r + Vector3(-w * 0.5, -h, ROW_D * 0.5 - 0.02), r + Vector3(w * 0.5, -h, ROW_D * 0.5 - 0.02), Vector3(0, h - 0.06, 0), 0.08, 0.36, House.TIMBER_WALL)
		g.paint = House.ORANGE
		g.beam(r + Vector3(-w * 0.5, 0.0, ROW_D * 0.5 - 0.02), r + Vector3(w * 0.5, 0.0, ROW_D * 0.5 - 0.02), 0.14, 0.14)
	# Closed sides, stepped like the rows, and a back to the roof.
	for sx: float in [-1.0, 1.0]:
		for i: int in ROWS:
			var r: Vector3 = _row(i)
			House._planks(g, Vector3(STAND.x + sx * w * 0.5, -1.7, r.z - ROW_D * 0.5), Vector3(STAND.x + sx * w * 0.5, -1.7, r.z + ROW_D * 0.5), Vector3(0, r.y + 1.7, 0), 0.1, 0.38, House.TIMBER_WALL)
			_side_rail(g, r + Vector3(sx * w * 0.5, 0, 0))
	var bz: float = _row(ROWS - 1).z - ROW_D * 0.5 - 0.05
	House._planks(g, Vector3(a0.x, -1.7, bz), Vector3(a0.x + w, -1.7, bz), Vector3(0, 6.1, 0), 0.1, 0.4, House.TIMBER_WALL)
	g.paint = House.TIMBER
	for x: float in [-w * 0.5, -w * 0.17, w * 0.17, w * 0.5]:
		g.beam(Vector3(STAND.x + x, -1.8, bz - 0.16), Vector3(STAND.x + x, 5.9, bz - 0.16), 0.26, 0.26)
		g.beam(Vector3(STAND.x + x, 5.75, bz - 0.2), Vector3(STAND.x + x, 5.15, bz + 3.7), 0.18, 0.24)
		g.beam(Vector3(STAND.x + x, 4.2, bz - 0.1), Vector3(STAND.x + x, 5.4, bz + 1.6), 0.15, 0.15, Vector3.RIGHT, true)
	g.beam(Vector3(a0.x - 0.3, 5.2, bz + 3.6), Vector3(a0.x + w + 0.3, 5.2, bz + 3.6), 0.16, 0.24)
	# The awning: broad stripes, a scalloped edge.
	var n: int = 12
	var ww: float = w + 1.0
	for i: int in n:
		cloth.paint = Color(ORANGE_C if i % 2 == 0 else WHITE_C, 0.6)
		var x0: float = STAND.x - ww * 0.5 + ww * i / n
		var x1: float = x0 + ww / n
		var base: int = cloth.v.size()
		for q: Vector3 in [Vector3(0, 5.98, bz - 0.35), Vector3(0, 5.72, bz + 1.3), Vector3(0, 5.36, bz + 3.95)]:
			for x: float in [x0, x1]:
				cloth._vert(Vector3(x, q.y, q.z), Vector3(0, 0.98, 0.15), 0.0, Vector2(0, x), Vector2.ZERO)
		cloth.rows(base, 2, 3)
		var s: int = cloth.v.size()
		cloth._vert(Vector3(x0, 5.36, bz + 3.95), Vector3(0, 0, 1))
		cloth._vert(Vector3(x1, 5.36, bz + 3.95), Vector3(0, 0, 1))
		for k: int in 5:
			var t: float = k / 4.0
			cloth._vert(Vector3(lerpf(x1, x0, t), 5.02 - 0.18 * sin(t * PI), bz + 3.97), Vector3(0, 0, 1))
		for k: int in range(1, 6):
			cloth.idx.append_array([s, s + k, s + k + 1])
	# Lamps under it, and a warm line along each step.
	for x: float in [-3.5, 0.0, 3.5]:
		House.lantern(g, glow, Vector3(STAND.x + x, 4.35, bz + 2.6), 0.55)
	glow.paint = Color(1.0, 0.62, 0.28, 0.15)
	for i: int in ROWS:
		var r: Vector3 = _row(i)
		glow.box(Vector3(w - 0.3, 0.05, 0.05), Transform3D(Basis(), r + Vector3(0, -0.13, ROW_D * 0.5 + 0.03)))


static func _side_rail(g: Geo, p: Vector3) -> void:
	g.paint = House.ORANGE
	g.box(Vector3(0.09, 1.0, 0.09), Transform3D(Basis(), p + Vector3(0, 0.5, ROW_D * 0.4)))
	g.beam(p + Vector3(0, 1.0, ROW_D * 0.55), p + Vector3(0, 1.0 + ROW_H * 0.0, -ROW_D * 0.5), 0.09, 0.09, Vector3.RIGHT, true)


# --- the guests ----------------------------------------------------------------------------------------------

## Friendly figures cut from snow and ice, in miners' helmets and scarves: some wave, some sit close together.
static func _guests(ice: Geo, g: Geo, glow: Geo, low: bool) -> void:
	var dyes: Array[Color] = [House.ORANGE, Color(0.06, 0.32, 0.36, 0), Color(0.5, 0.36, 0.08, 0), Color(0.36, 0.05, 0.05, 0), House.NAVY]
	var n: int = 0
	for i: int in ROWS:
		var m: int = [6, 5, 6][i]
		for j: int in m:
			var x: float = ((j + 0.5) / m - 0.5) * (STAND_W - 0.8) + 0.24 * (Track._h(n, 1.0) - 0.5)
			var p: Vector3 = _row(i) + Vector3(x, 0, 0.02)
			_guest(ice, g, glow, p, 0.24 * (Track._h(n, 2.0) - 0.5) - x * 0.02, 0.8 + 0.24 * Track._h(n, 3.0), dyes[n % 5], dyes[(n * 2 + 1) % 5], n, low)
			n += 1
	# One keeps the finish, one the lift.
	_guest(ice, g, glow, Vector3(-29.9, House.END.y, 32.9), PI * 0.62, 1.05, dyes[0], dyes[1], 2, low)
	_guest(ice, g, glow, Vector3(-32.95, 0.18, 15.75), 0.5, 1.0, dyes[4], dyes[0], 5, low)


static func _guest(ice: Geo, g: Geo, glow: Geo, at: Vector3, yaw: float, k: float, hat: Color, scarf: Color, i: int, low: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.07 * sin(i * 2.4)) * k, at)
	var sides: int = 9 if low else 13
	# One soft bell for the body, a round head sunk into it.
	ice.lathe(PackedVector3Array([Vector3(0.3, 0.0, 0), Vector3(0.4, 0.06, 0), Vector3(0.44, 0.22, 0), Vector3(0.4, 0.46, 0), Vector3(0.3, 0.68, 0), Vector3(0.17, 0.8, 0), Vector3(0, 0.82, 0)]), sides, t)
	ice.ball(t * Transform3D(Basis().scaled(Vector3(0.29, 0.27, 0.28)), Vector3(0, 1.0, 0)), sides, 7)
	var up: float = [0.9, -0.5, 0.35, 1.15, -0.6, 0.7, -0.4][i % 7]
	var up2: float = [-0.5, -0.45, 0.8, 1.05, 0.3, -0.6, 0.9][i % 7]
	for q: Array in [[-1.0, up], [1.0, up2]]:
		var a := Vector3(q[0] * 0.33, 0.55, 0.05)
		var b: Vector3 = a + Vector3(q[0] * 0.36 * cos(q[1]), 0.36 * sin(q[1]), 0.12)
		ice.tube(PackedVector3Array([t * a, t * b]), 0.085 * k, 0.07 * k, 6)
		g.paint = scarf
		g.ball(t * Transform3D(Basis().scaled(Vector3.ONE * 0.105), b), 8, 5)
	# A scarf with one end over the shoulder.
	g.paint = scarf
	var ring := PackedVector3Array()
	for j: int in 11:
		var a: float = TAU * j / 10.0
		ring.append(t * Vector3(cos(a) * 0.225, 0.785 + 0.02 * sin(a * 2.0), sin(a) * 0.225))
	g.tube(ring, 0.075 * k, 0.075 * k, 6, false)
	g.box(Vector3(0.13, 0.36, 0.05) * k, t * Transform3D(Basis(Vector3.RIGHT, 0.2) * Basis(Vector3.BACK, 0.12), Vector3(0.13, 0.6, 0.35)))
	# A miner's helmet with its lamp.
	g.paint = hat
	g.lathe(PackedVector3Array([Vector3(0.35, 0.0, 0), Vector3(0.36, 0.025, 1), Vector3(0.3, 0.05, 0), Vector3(0.28, 0.14, 0), Vector3(0.19, 0.235, 0), Vector3(0, 0.27, 0)]), sides, t * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 1.1, -0.01)))
	g.paint = House.STEEL
	g.box(Vector3(0.13, 0.12, 0.08) * k, t * Transform3D(Basis(), Vector3(0, 1.225, 0.28)))
	glow.paint = Color(1.0, 0.8, 0.5, 0.35)
	glow.ball(t * Transform3D(Basis().scaled(Vector3(0.05, 0.05, 0.03)), Vector3(0, 1.225, 0.325)), 7, 4)
	# Two dark pebbles, and a thin smile.
	g.paint = Color(0.02, 0.025, 0.035, 0.0)
	for sx: float in [-1.0, 1.0]:
		g.ball(t * Transform3D(Basis().scaled(Vector3(0.036, 0.046, 0.025)), Vector3(sx * 0.105, 1.035, 0.252)), 7, 4)
	var smile := PackedVector3Array()
	for j: int in 6:
		var a: float = lerpf(-1.0, 1.0, j / 5.0)
		smile.append(t * Vector3(sin(a) * 0.1, 1.0 - cos(a) * 0.09, 0.272 - 0.018 * a * a))
	g.tube(smile, 0.012 * k, 0.012 * k, 4, false)


# --- the lights -------------------------------------------------------------------------------------------------

static func _string(g: Geo, glow: Geo, a: Vector3, b: Vector3, sag: float, gap: float) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(3, roundi(l / gap))
	g.paint = House.STEEL
	var p := PackedVector3Array()
	for i: int in n + 1:
		var t: float = float(i) / n
		p.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	g.tube(p, 0.018, 0.018, 4, false)
	glow.paint = Color(1.0, 0.7, 0.36, 0.25)
	for i: int in range(1, n):
		glow.lathe(PackedVector3Array([Vector3(0, -0.24, 0), Vector3(0.08, -0.18, 0), Vector3(0.085, -0.09, 0), Vector3(0.03, 0.0, 0), Vector3(0, 0.0, 0)]), 6, Transform3D(Basis(), p[i]))


static func _strings(g: Geo, glow: Geo, low: bool) -> void:
	var gap: float = 1.7 if low else 1.0
	# From flagpole to flagpole along the run-out, and from the start house down to the landing's gate.
	var poles: Array[Vector3] = []
	for k: int in 7:
		var s2: float = lerpf(424.0, Path.length() - 11.0, k / 6.0)
		var f2: Transform3D = Path.frame(s2)
		var p: Vector3 = f2.origin + (f2.basis.x * Vector3(1, 0, 1)).normalized() * (-3.3 - 0.9 * absf(Path.bank(s2)))
		p.z = minf(p.z, 34.6)
		poles.append(Vector3(p.x, Track.ground(p.x, p.z) + 4.7, p.z))
	for i: int in poles.size() - 1:
		_string(g, glow, poles[i], poles[i + 1], 0.8, gap)
	var gate := Vector3(House.END.x + House.END_SIZE.x * 0.5 + 0.35, House.END_GATE, House.END.z)
	_string(g, glow, poles[6], gate + Vector3(0, 0, 2.8), 0.6, gap)
	for sx: float in [-1.0, 1.0]:
		_string(g, glow, Vector3(Root.TOWER.x + sx * 4.1, House.EAVE - 0.7, House.Z0 - 0.2), Vector3(Root.TOWER.x + sx * 4.1, House.EAVE - 0.7, House.Z1 + 0.8), 0.25, gap * 0.8)
	_string(g, glow, Vector3(Root.TOWER.x + 3.9, House.EAVE - 0.7, House.Z1 + 0.8), gate + Vector3(-0.2, 0, -2.8), 3.2, gap * 1.3)


## A lantern on both ends of every trestle's head and one lower down on each leg.
static func _lanterns(parent: Node3D, root: Root) -> void:
	var at: Array[Transform3D] = []
	for s: float in Track.BENTS:
		var f: Transform3D = Path.frame(s)
		var q: Array[Vector3] = Track.bent(s)
		for i: int in 2:
			var out: Vector3 = ((q[i] - q[1 - i]) * Vector3(1, 0, 1)).normalized()
			var sx: float = -1.0 if i == 0 else 1.0
			at.append(Transform3D(Basis().scaled(Vector3.ONE * 1.5), f * Vector3(sx * (Track.CAP_X + 0.36), Track.CAP_Y - 0.1, 0) - Vector3(0, 0.95, 0) + out * 0.12))
			if q[i].y > 7.0:
				var y: float = 3.6
				var p: Vector3 = q[i].lerp(q[i + 2], (q[i].y - y) / (q[i].y - q[i + 2].y))
				at.append(Transform3D(Basis().scaled(Vector3.ONE * 1.5), p + out * 0.6))
				if q[i].y > 14.0:
					var p2: Vector3 = q[i].lerp(q[i + 2], 0.45)
					at.append(Transform3D(Basis().scaled(Vector3.ONE * 1.5), p2 + out * 0.6))
	var g := Geo.new()
	var glow := Geo.new()
	House.lantern(g, glow, Vector3.ZERO, 0.12)
	g.paint = House.STEEL
	g.box(Vector3(0.05, 0.05, 0.05), Transform3D(Basis(), Vector3(0, 0.52, 0)))
	for q: int in glow.uv.size():
		glow.uv[q] = Vector2(-1000, 0)
	for k: int in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g.commit() if k == 0 else glow.commit(true)
		mm.instance_count = at.size()
		for i: int in at.size():
			mm.set_instance_transform(i, at[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Lanterns%d" % k
		mi.multimesh = mm
		mi.material_override = KitMat.paint_vc("restored") if k == 0 else root.lights
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


static func solid(k: Geo) -> void:
	for i: int in ROWS:
		var r: Vector3 = _row(i)
		k.box(Vector3(STAND_W, r.y + 1.7, ROW_D), Transform3D(Basis(), Vector3(r.x, (r.y - 1.7) * 0.5, r.z)))
	var bz: float = _row(ROWS - 1).z - ROW_D * 0.5
	k.box(Vector3(STAND_W, 6.4, 0.3), Transform3D(Basis(), Vector3(STAND.x, 1.6, bz)))
	k.box(Vector3(0.7, 2.2, 0.7), Transform3D(Basis(), Vector3(-29.9, House.END.y + 0.6, 32.9)))
	k.box(Vector3(0.7, 2.2, 0.7), Transform3D(Basis(), Vector3(-32.9, 0.5, 15.75)))
	for s: int in 7:
		var f2: Transform3D = Path.frame(lerpf(424.0, Path.length() - 11.0, s / 6.0))
		var p: Vector3 = Track.on_ground(f2.origin + (f2.basis.x * Vector3(1, 0, 1)).normalized() * (-3.3 - 0.9 * absf(Path.bank(lerpf(424.0, Path.length() - 11.0, s / 6.0)))))
		k.box(Vector3(0.2, 4.0, 0.2), Transform3D(Basis(), Vector3(p.x, p.y + 1.0, minf(p.z, 34.6))))
