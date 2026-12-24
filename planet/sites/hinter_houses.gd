class_name HinterHouses
extends RefCounted
## The country houses between Verdance's towns (planet/sites/hinterland.gd): weatherboard, brick and
## rendered cottages of one or two storeys, with a porch, framed windows, a lapped tile roof and a
## chimney, long since left. They used to be a town block's front under a gable, shop shutters and all.
##
## Drawn with the town's wall shader (BuildingDetail.Geo), so a house is one MultiMesh instance and
## one material. fine = false is the version past Hinterland.NEAR_M: the same walls, roof and holes,
## without boards, courses and trim.
## Pieces marked F_GONE are the ruin's (boards, holes), F_NEW ones come when Hinterland mends the house.
## The front looks along +Z. Everything stays within Hinterland.ARCH's footprint (the porch too).

const B := preload("res://planet/building_detail.gd")
const BOARD_M := 0.21
const SILL_Y := 0.38      # ground floor above the plinth's top
const STOREY_M := 2.75
const PORCH_M := 1.35
const PITCH := 0.72       # rise per metre of run

const COTTAGES: Array[Dictionary] = [
	{"wall": "board", "paint": Color(0.6, 0.56, 0.46), "trim": Color(0.66, 0.63, 0.55), "door": Color(0.3, 0.42, 0.42), "roof": Color(0.5, 0.36, 0.3), "wing": -1.0, "hole": 1.0},
	{"wall": "brick", "paint": Color(0.86, 0.72, 0.64), "trim": Color(0.58, 0.54, 0.45), "door": Color(0.42, 0.22, 0.17), "roof": Color(0.36, 0.38, 0.42), "wing": 0.0, "hole": -1.0},
	{"wall": "board", "paint": Color(0.36, 0.44, 0.45), "trim": Color(0.62, 0.6, 0.54), "door": Color(0.55, 0.4, 0.2), "roof": Color(0.4, 0.37, 0.35), "wing": 1.0, "hole": 0.0},
	{"wall": "render", "paint": Color(0.72, 0.6, 0.47), "trim": Color(0.45, 0.33, 0.24), "door": Color(0.26, 0.34, 0.28), "roof": Color(0.55, 0.33, 0.25), "wing": 0.0, "hole": 1.0},
]


## House look `vi` (0 to 3) with `floors` storeys, w by d metres, into g.
static func build(g: BuildingDetail.Geo, w: float, d: float, floors: int, vi: int, fine: bool) -> void:
	var look: Dictionary = COTTAGES[(vi + (2 if floors > 1 else 0)) % COTTAGES.size()]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + vi * 31 + floors * 7
	var hx: float = w * 0.5 - 0.42
	var back: float = -d * 0.5 + 0.42
	var front: float = d * 0.5 - 0.3 - PORCH_M
	var eave: float = SILL_Y + STOREY_M * floors + 0.12
	var mid: float = (front + back) * 0.5
	var ridge: float = eave + (front - back) * 0.5 * PITCH
	# The plinth goes on far enough down for the steepest ground a house is put on.
	g.mat(B.K_PLAIN, Color(0.42, 0.4, 0.37), B.T_CONCRETE, B.F_HOUSE)
	g.abox(Vector3(-hx - 0.06, -2.6, back - 0.06), Vector3(hx * 2.0 + 0.12, 2.6 + SILL_Y, front - back + 0.12))
	var wing: float = look["wing"]
	var wx0: float = -hx if wing < 0.0 else hx - 3.3
	var wx1: float = wx0 + 3.3
	var wz: float = front + PORCH_M - 0.12
	# --- Walls
	_wall(g, look, Vector3(-hx, 0, front), Vector3.RIGHT, hx * 2.0, SILL_Y, eave, 0.0, fine)
	_wall(g, look, Vector3(hx, 0, back), Vector3.LEFT, hx * 2.0, SILL_Y, eave, 0.0, fine)
	_wall(g, look, Vector3(hx, 0, front), Vector3.FORWARD, front - back, SILL_Y, eave, ridge - eave, fine)
	_wall(g, look, Vector3(-hx, 0, back), Vector3.BACK, front - back, SILL_Y, eave, ridge - eave, fine)
	if wing != 0.0:
		g.mat(B.K_PLAIN, Color(0.42, 0.4, 0.37), B.T_CONCRETE, B.F_HOUSE)
		g.abox(Vector3(wx0 - 0.05, -2.6, front), Vector3(3.4, 2.6 + SILL_Y, wz - front + 0.05))
		_wall(g, look, Vector3(wx0, 0, wz), Vector3.RIGHT, 3.3, SILL_Y, eave, 1.65 * PITCH * 1.15, fine)
		_wall(g, look, Vector3(wx1, 0, wz), Vector3.FORWARD, wz - front, SILL_Y, eave, 0.0, fine)
		_wall(g, look, Vector3(wx0, 0, front), Vector3.BACK, wz - front, SILL_Y, eave, 0.0, fine)
	# --- Corner boards hide where two boarded walls meet.
	if fine:
		var corners: Array[Vector2] = [Vector2(-hx, back), Vector2(hx, back)]
		corners.append_array([Vector2(hx if wing <= 0.0 else wx0, front), Vector2(-hx if wing >= 0.0 else wx1, front)])
		if wing != 0.0:
			corners.append_array([Vector2(wx0, wz), Vector2(wx1, wz)])
		if look["wall"] == "board":
			g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
			for c: Vector2 in corners:
				g.box(Transform3D(Basis(), Vector3(c.x, (SILL_Y + eave) * 0.5, c.y)), Vector3(0.15, eave - SILL_Y, 0.15))
	# --- Roof
	var hole: float = look["hole"]
	_slope(g, look, -hx - 0.35, hx + 0.35, Vector2(front + 0.4, eave - 0.4 * PITCH), Vector2(mid, ridge), Vector2(hole * hx * 0.4, 0.95) if hole > 0.0 else Vector2.ZERO, fine)
	_slope(g, look, -hx - 0.35, hx + 0.35, Vector2(back - 0.4, eave - 0.4 * PITCH), Vector2(mid, ridge), Vector2(hole * hx * 0.45, 1.2) if hole < 0.0 else Vector2.ZERO, fine)
	_barge(g, look, hx + 0.35, front + 0.4, back - 0.4, mid, eave - 0.4 * PITCH, ridge)
	_barge(g, look, -hx - 0.35, front + 0.4, back - 0.4, mid, eave - 0.4 * PITCH, ridge)
	_ridge(g, look, Vector3(-hx - 0.37, ridge, mid), Vector3(hx + 0.37, ridge, mid), fine)
	if wing != 0.0:
		_wing_roof(g, look, (wx0 + wx1) * 0.5, wz + 0.3, eave, mid, fine)
	# --- Openings
	var door_x: float = 0.45 * -signf(wing) * hx if wing != 0.0 else -0.12 * hx
	_door(g, look, Vector3(door_x, SILL_Y, front), Vector3.RIGHT, fine)
	for fl: int in floors:
		var y: float = SILL_Y + STOREY_M * fl + 1.5
		var spots: Array = []  # [centre, along, width]
		if wing != 0.0:
			spots.append([Vector3((wx0 + wx1) * 0.5, y, wz), Vector3.RIGHT, 1.6])
			if fl == 0:
				spots.append([Vector3(door_x - signf(wing) * 1.75, y, front), Vector3.RIGHT, 1.0])
			else:
				spots.append([Vector3(-signf(wing) * hx * 0.12, y, front), Vector3.RIGHT, 1.0])
				spots.append([Vector3(-signf(wing) * hx * 0.68, y, front), Vector3.RIGHT, 1.0])
		else:
			spots.append([Vector3(-hx * 0.62, y, front), Vector3.RIGHT, 1.15])
			spots.append([Vector3(hx * 0.52, y, front), Vector3.RIGHT, 1.6 if fl == 0 else 1.15])
			if fl > 0:
				spots.append([Vector3(-0.12 * hx, y, front), Vector3.RIGHT, 0.8])
		spots.append([Vector3(hx * 0.5, y, back), Vector3.LEFT, 1.15])
		spots.append([Vector3(-hx * 0.5, y + 0.12, back), Vector3.LEFT, 0.85])
		spots.append([Vector3(hx, y, mid - 0.9), Vector3.FORWARD, 1.05])
		if vi % 2 == 0:
			spots.append([Vector3(hx, y, mid + 1.35), Vector3.FORWARD, 1.05])
		spots.append([Vector3(-hx, y, mid + 0.8), Vector3.BACK, 1.05])
		for s: Array in spots:
			_window(g, look, s[0], s[1], s[2], 1.3, rng, fine)
	for sgn: float in [-1.0, 1.0]:  # the loft
		_window(g, look, Vector3(sgn * hx, eave + (ridge - eave) * 0.38, mid), Vector3.FORWARD * sgn, 0.62, 0.72, rng, fine)
	# --- Porch, chimney, gutters
	var px0: float = -hx if wing >= 0.0 else wx1 + 0.03
	var px1: float = hx if wing <= 0.0 else wx0 - 0.03
	_porch(g, look, px0, px1, front, front + PORCH_M, door_x, fine)
	var cx: float = hx * (-0.55 if hole >= 0.0 else 0.55) * (1.0 if wing <= 0.0 else -0.2)
	var cz: float = mid - 0.55
	g.mat(B.K_PLAIN, Color(0.8, 0.66, 0.58), B.T_RED_BRICK)
	g.abox(Vector3(cx - 0.42, ridge - 1.1, cz - 0.34), Vector3(0.84, 1.95, 0.68))
	g.mat(B.K_COPING, B.COPING.darkened(0.35))
	g.abox(Vector3(cx - 0.5, ridge + 0.85, cz - 0.42), Vector3(1.0, 0.12, 0.84))
	if fine:
		g.mat(B.K_PLAIN, Color(0.8, 0.66, 0.58), B.T_RED_BRICK)
		g.abox(Vector3(cx - 0.47, ridge + 0.58, cz - 0.39), Vector3(0.94, 0.12, 0.78))
		g.mat(B.K_FLAT, Color(0.55, 0.32, 0.22))
		g.cyl(Transform3D(Basis(), Vector3(cx - 0.2, ridge + 1.16, cz)), 0.1, 0.13, 0.4, 8)
		g.cyl(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(cx + 0.21, ridge + 1.1, cz)), 0.1, 0.13, 0.3, 8)
		g.mat(B.K_METAL, Color(0.3, 0.3, 0.29), 0, B.F_RUST)
		var gy: float = eave - 0.4 * PITCH - 0.04
		var gx1: float = hx + 0.3
		g.rod(Vector3(-hx - 0.3, gy, back - 0.46), Vector3(gx1, gy - 0.04, back - 0.46), 0.055)
		g.rod(Vector3(hx - 0.12, gy, back - 0.44), Vector3(hx - 0.12, gy - 0.35, back - 0.1), 0.045)
		g.rod(Vector3(hx - 0.12, gy - 0.35, back - 0.1), Vector3(hx - 0.12, 0.1, back - 0.1), 0.045)


static func _skin(g: BuildingDetail.Geo, look: Dictionary) -> void:
	match str(look["wall"]):
		"board":
			g.mat(B.K_FLAT, look["paint"], 0, B.F_PAINT)
		"brick":
			g.mat(B.K_PLAIN, look["paint"], B.T_RED_BRICK)
		_:
			g.mat(B.K_PLAIN, look["paint"], B.T_CONCRETE)


## A wall `len_m` long from `foot` along `along` (its outside on the left of that way, looking down),
## with a gable `peak` metres high over it.
static func _wall(g: BuildingDetail.Geo, look: Dictionary, foot: Vector3, along: Vector3, len_m: float, y0: float, y1: float, peak: float, fine: bool) -> void:
	var out: Vector3 = along.cross(Vector3.UP)
	_skin(g, look)
	if look["wall"] == "board" and fine:
		var y: float = y0
		var k: int = 0
		while y < y1 + peak - 0.02:
			var ye: float = minf(y + BOARD_M, y1 + peak)
			if y < y1 and ye > y1 and peak > 0.0:
				ye = y1
			var a: float = _inset(y, y1, peak, len_m)
			var b: float = _inset(ye, y1, peak, len_m)
			var lip: Vector3 = out * 0.034
			var tone: float = float((k * 7919 + int(foot.x * 10.0) + int(len_m * 10.0)) % 11) / 11.0
			g.mat(B.K_FLAT, (look["paint"] as Color).darkened(0.09 * tone), 0, B.F_PAINT)
			var p0: Vector3 = foot + along * a + Vector3.UP * y
			var p1: Vector3 = foot + along * (len_m - a) + Vector3.UP * y
			g.quad(p0 + lip, p1 + lip, foot + along * (len_m - b) + Vector3.UP * ye, foot + along * b + Vector3.UP * ye, (out + Vector3.UP * 0.16).normalized())
			g.quad(p0, p1, p1 + lip, p0 + lip, Vector3.DOWN)
			y = ye
			k += 1
		return
	var c0: Vector3 = foot + Vector3.UP * y0
	var c1: Vector3 = foot + along * len_m + Vector3.UP * y0
	var up: Vector3 = Vector3.UP * (y1 - y0)
	g.quad(c0, c1, c1 + up, c0 + up, out)
	if peak > 0.0:
		g.tri(c0 + up, c1 + up, foot + along * len_m * 0.5 + Vector3.UP * (y1 + peak), out)


static func _inset(y: float, y1: float, peak: float, len_m: float) -> float:
	return 0.0 if y <= y1 or peak <= 0.0 else (y - y1) / peak * len_m * 0.5


## One side of the main roof, eave and ridge given as (z, y). Lapped courses over dark felt; hole =
## (x, half its width): there the tiles have slid off and the battens show.
static func _slope(g: BuildingDetail.Geo, look: Dictionary, x0: float, x1: float, low: Vector2, high: Vector2, hole: Vector2, fine: bool) -> void:
	var run: Vector2 = high - low
	var nrm := Vector3(0, absf(run.x), -signf(run.x) * run.y).normalized()
	var a := Vector3(x0, low.y, low.x)
	var b := Vector3(x1, low.y, low.x)
	var rise := Vector3(0, run.y, run.x)
	g.mat(B.K_FLAT, Color(0.3, 0.24, 0.19))  # the boards under the eaves, seen from Lumi's height
	g.quad(a - nrm * 0.05, b - nrm * 0.05, b + rise - nrm * 0.05, a + rise - nrm * 0.05, -nrm)
	if hole.y > 0.0:
		g.mat(B.K_DARK, Color(0.035, 0.032, 0.03))
		g.quad(a, b, b + rise, a + rise, nrm)
	var rows: int = 13 if fine else (7 if hole.y > 0.0 else 1)
	for k: int in rows:
		var t0: float = float(k) / rows
		var t1: float = float(k + 1) / rows
		var gaps: Array[Vector2] = [Vector2(x0, x1)]
		var old: int = 1  # the spans that have been there all along; the one after them is laid when the house is mended
		if hole.y > 0.0 and t0 > 0.28 and t1 < 0.87:
			var ragged: float = hole.y * (0.62 + 0.38 * absf(sin(float(k) * 2.3 + x1)))
			gaps = [Vector2(x0, hole.x - ragged), Vector2(hole.x + ragged * 0.85, x1), Vector2(hole.x - ragged, hole.x + ragged * 0.85)]
			old = 2
		for i: int in gaps.size():
			var s: Vector2 = gaps[i]
			g.mat(B.K_ROOF, (look["roof"] as Color).darkened(0.1 * absf(sin(float(k) * 5.1))), 0, B.F_ROOF_SEAMS_X | (0 if i < old else B.F_NEW))
			var p0 := Vector3(s.x, a.y, a.z) + rise * t0 + nrm * 0.065
			var p1 := Vector3(s.y, a.y, a.z) + rise * t0 + nrm * 0.065
			var q0 := Vector3(s.x, a.y, a.z) + rise * t1 + nrm * 0.02
			var q1 := Vector3(s.y, a.y, a.z) + rise * t1 + nrm * 0.02
			g.quad(p0, p1, q1, q0, nrm)
			if fine or k == 0:
				g.quad(p0 - nrm * 0.06, p1 - nrm * 0.06, p1, p0, Vector3(0, -nrm.z * signf(nrm.z), nrm.y * signf(nrm.z)).normalized())
	if hole.y > 0.0 and fine:
		g.mat(B.K_TIMBER, Color(0.46, 0.35, 0.25), 0, B.F_GONE)
		for k: int in range(4, 11):
			var at: Vector3 = Vector3(hole.x, a.y, a.z) + rise * (float(k) + 0.5) / 13.0 + nrm * 0.012
			var broken: float = 0.45 if k == 7 else 1.0
			g.rod(at - Vector3(hole.y, 0, 0), at + Vector3(hole.y * broken - hole.y * 0.05, 0, 0), 0.02)


static func _barge(g: BuildingDetail.Geo, look: Dictionary, x: float, z0: float, z1: float, mid: float, y0: float, y1: float) -> void:
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
	for z: float in [z0, z1]:
		var a := Vector3(x, y0 - 0.06, z)
		var b := Vector3(x, y1 - 0.06, mid)
		var dir: Vector3 = (b - a).normalized()
		var side := Vector3.RIGHT
		var up: Vector3 = side.cross(dir).normalized() * (1.0 if side.cross(dir).y > 0.0 else -1.0)
		g.box(Transform3D(Basis(dir, up, dir.cross(up)), (a + b) * 0.5), Vector3(a.distance_to(b), 0.2, 0.06), -1, true)


static func _ridge(g: BuildingDetail.Geo, look: Dictionary, a: Vector3, b: Vector3, fine: bool) -> void:
	var n: int = 14 if fine else 1
	for k: int in n:
		var p: Vector3 = a.lerp(b, (k + 0.5) / n)
		g.mat(B.K_ROOF, (look["roof"] as Color).darkened(0.12), 0, B.F_NEW if fine and k == 9 else 0)  # one has come down
		g.box(Transform3D(Basis(Vector3.UP, 0.0 if absf(a.x - b.x) > 0.1 else PI * 0.5), p + Vector3(0, 0.01 + 0.012 * (k % 2), 0)), Vector3(a.distance_to(b) / n + 0.03, 0.12, 0.26))


## The gabled bay's roof runs back into the main one.
static func _wing_roof(g: BuildingDetail.Geo, look: Dictionary, cx: float, z1: float, eave: float, mid: float, fine: bool) -> void:
	var half: float = 1.65 + 0.3
	var pitch: float = PITCH * 1.15
	var top: float = eave + 1.65 * pitch
	var low: float = eave - 0.3 * pitch
	var z0: float = mid + 0.3
	for sgn: float in [-1.0, 1.0]:
		var nrm := Vector3(sgn * pitch, 1.0, 0.0).normalized()
		var e := Vector3(cx + sgn * half, low, 0)
		var r := Vector3(cx, top, 0)
		g.mat(B.K_FLAT, Color(0.3, 0.24, 0.19))
		var hid: Vector3 = -nrm * 0.05
		g.quad(e + Vector3(0, 0, z1) + hid, e + Vector3(0, 0, z0 + 1.4) + hid, r + Vector3(0, 0, z0) + hid, r + Vector3(0, 0, z1) + hid, -nrm)
		var rows: int = 9 if fine else 1
		for k: int in rows:
			var lo: Vector3 = e.lerp(r, float(k) / rows) + nrm * 0.065
			var hi: Vector3 = e.lerp(r, float(k + 1) / rows) + nrm * 0.02
			g.mat(B.K_ROOF, (look["roof"] as Color).darkened(0.1 * absf(sin(float(k) * 4.3 + sgn))), 0, 0)
			g.quad(lo + Vector3(0, 0, z1), lo + Vector3(0, 0, z0), hi + Vector3(0, 0, z0), hi + Vector3(0, 0, z1), nrm)
			g.quad(lo + Vector3(0, 0, z1), lo + Vector3(0, 0, z0), lo + Vector3(0, 0, z0) - nrm * 0.06, lo + Vector3(0, 0, z1) - nrm * 0.06, Vector3(sgn, -pitch, 0).normalized())
		g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
		var a: Vector3 = e + Vector3(0, -0.05, z1)
		var b: Vector3 = r + Vector3(0, -0.05, z1)
		var dir: Vector3 = (b - a).normalized()
		g.box(Transform3D(Basis(dir, Vector3.BACK.cross(dir), Vector3.BACK), (a + b) * 0.5), Vector3(a.distance_to(b), 0.2, 0.06), -1, true)
	_ridge(g, look, Vector3(cx, top, z1), Vector3(cx, top, z0), fine)


## A window: whole, broken or boarded up. `at` is its middle on the wall.
static func _window(g: BuildingDetail.Geo, look: Dictionary, at: Vector3, along: Vector3, w: float, h: float, rng: RandomNumberGenerator, fine: bool) -> void:
	var out: Vector3 = along.cross(Vector3.UP)
	var b := Basis(along, Vector3.UP, out)
	var roll: float = rng.randf()
	var ax: Vector3 = along * w * 0.5
	var ay: Vector3 = Vector3.UP * h * 0.5
	var c: Vector3 = at + out * 0.05
	var broken: bool = roll > 0.45
	g.mat(B.K_GLASS, Color(0.3, 0.34, 0.36), 0, B.F_NEW if broken else 0)
	g.quad(c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay, out)
	if broken:
		g.mat(B.K_DARK, Color(0.03, 0.032, 0.034), 0, B.F_GONE)
		g.quad(c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay, out)
	if not fine:
		return
	if broken and roll < 0.8:  # what is left of the panes in their putty
		g.mat(B.K_GLASS, Color(0.3, 0.34, 0.36), 0, B.F_GONE)
		var cc: Vector3 = c + out * 0.012
		g.tri(cc - ax - ay, cc - ax * 0.15 - ay, cc - ax + ay * 0.1, out)
		g.tri(cc + ax + ay, cc + ax * 0.1 + ay, cc + ax - ay * 0.35, out)
		g.tri(cc + ax - ay, cc + ax * 0.35 - ay, cc + ax - ay * 0.45, out)
	var t: float = 0.11
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
	g.box(Transform3D(b, c + ay + Vector3.UP * t * 0.5 + out * 0.01), Vector3(w + t * 2.0 + 0.08, t + 0.03, 0.12), -1, true)
	for sgn: float in [-1.0, 1.0]:
		g.box(Transform3D(b, c + ax * sgn + along * sgn * t * 0.5), Vector3(t, h, 0.1))
	g.box(Transform3D(b, c - ay - Vector3.UP * 0.04 + out * 0.05), Vector3(w + 0.34, 0.08, 0.2), -1, true)
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT | (B.F_NEW if roll >= 0.8 else 0))
	g.box(Transform3D(b, c + out * 0.012), Vector3(w, 0.05, 0.05), -1, true)
	for k: int in (2 if w > 1.4 else 1):
		g.box(Transform3D(b, c + out * 0.01 + along * (0.0 if w <= 1.4 else (k - 0.5) * w * 0.36)), Vector3(0.045, h, 0.045))
	if roll >= 0.8:
		g.mat(B.K_TIMBER, Color(0.52, 0.42, 0.31), 0, B.F_GONE)
		for k: int in 4:
			var tilt: float = [0.05, -0.09, 0.02, 0.16][k]
			g.box(Transform3D(b * Basis(Vector3.BACK, tilt), c + out * (0.055 + 0.006 * k) + Vector3.UP * h * (-0.36 + 0.25 * k)), Vector3(w + 0.16, 0.19, 0.03), -1, true)


static func _door(g: BuildingDetail.Geo, look: Dictionary, foot: Vector3, along: Vector3, fine: bool) -> void:
	var out: Vector3 = along.cross(Vector3.UP)
	var b := Basis(along, Vector3.UP, out)
	g.mat(B.K_FLAT, look["door"], 0, B.F_PAINT)
	g.box(Transform3D(b, foot + Vector3(0, 1.03, 0) + out * 0.03), Vector3(0.92, 2.06, 0.07))
	if not fine:
		return
	g.mat(B.K_FLAT, (look["door"] as Color).darkened(0.3))
	for y: float in [0.42, 0.98]:
		for x: float in [-0.21, 0.21]:
			g.box(Transform3D(b, foot + along * x + Vector3(0, y, 0) + out * 0.068), Vector3(0.29, 0.4, 0.012))
	g.mat(B.K_GLASS, Color(0.3, 0.34, 0.36))
	g.box(Transform3D(b, foot + Vector3(0, 1.62, 0) + out * 0.068), Vector3(0.62, 0.5, 0.012))
	g.mat(B.K_METAL, Color(0.5, 0.42, 0.26), 0, B.F_RUST)
	g.box(Transform3D(b, foot + along * 0.37 + Vector3(0, 1.05, 0) + out * 0.09), Vector3(0.05, 0.14, 0.05), -1, true)
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
	for sgn: float in [-1.0, 1.0]:
		g.box(Transform3D(b, foot + along * sgn * 0.53 + Vector3(0, 1.08, 0) + out * 0.05), Vector3(0.13, 2.16, 0.1))
	g.box(Transform3D(b, foot + Vector3(0, 2.2, 0) + out * 0.06), Vector3(1.3, 0.15, 0.13), -1, true)


static func _porch(g: BuildingDetail.Geo, look: Dictionary, x0: float, x1: float, z0: float, z1: float, door_x: float, fine: bool) -> void:
	var w: float = x1 - x0
	var cx: float = (x0 + x1) * 0.5
	var deck: float = SILL_Y - 0.06
	g.mat(B.K_TIMBER, Color(0.5, 0.42, 0.33))
	g.uv = Vector2(1, 0)
	g.abox(Vector3(x0, deck - 0.14, z0), Vector3(w, 0.14, z1 - z0 - 0.05))
	g.uv = Vector2.ZERO
	g.mat(B.K_PLAIN, Color(0.42, 0.4, 0.37), B.T_CONCRETE, B.F_HOUSE)
	g.abox(Vector3(x0 + 0.1, -2.6, z0), Vector3(w - 0.2, 2.46 + deck, z1 - z0 - 0.2))
	var beam: float = SILL_Y + 2.2
	var top: float = beam + 0.55
	# The lean-to roof of rusting sheet.
	var a := Vector3(x0 - 0.12, beam + 0.06, z1 + 0.12)
	var c := Vector3(x1 + 0.12, beam + 0.06, z1 + 0.12)
	var back := Vector3(0, top - beam, z0 - z1 - 0.1)
	var nrm := Vector3(0, z1 - z0 + 0.1, top - beam).normalized()
	g.mat(B.K_METAL, Color(0.44, 0.42, 0.39), 0, B.F_RUST)
	g.quad(a, c, c + back, a + back, nrm)
	g.mat(B.K_FLAT, Color(0.3, 0.24, 0.19))
	g.quad(a - nrm * 0.04, c - nrm * 0.04, c + back - nrm * 0.04, a + back - nrm * 0.04, -nrm)
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
	g.box(Transform3D(Basis(), Vector3(cx, beam - 0.02, z1 - 0.13)), Vector3(w, 0.17, 0.12), -1, true)
	var posts: int = 3 if w < 5.0 else 4
	for k: int in posts:
		var x: float = lerpf(x0 + 0.1, x1 - 0.1, float(k) / (posts - 1))
		g.box(Transform3D(Basis(), Vector3(x, (deck + beam) * 0.5, z1 - 0.13)), Vector3(0.12, beam - deck, 0.12))
	if not fine:
		return
	g.mat(B.K_METAL, Color(0.38, 0.35, 0.32), 0, B.F_RUST)
	var ribs: int = int(w / 0.42)
	for k: int in ribs + 1:
		var x: float = lerpf(a.x + 0.03, c.x - 0.03, float(k) / ribs)
		g.rod(Vector3(x, a.y, a.z) + nrm * 0.015, Vector3(x, a.y, a.z) + back + nrm * 0.015, 0.018)
	# The rail stops at the steps, and a few of its bars are gone.
	g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT)
	for seg: Vector2 in [Vector2(x0 + 0.1, door_x - 0.62), Vector2(door_x + 0.62, x1 - 0.1)]:
		if seg.y - seg.x < 0.4:
			continue
		var m: float = (seg.x + seg.y) * 0.5
		g.box(Transform3D(Basis(), Vector3(m, deck + 0.86, z1 - 0.13)), Vector3(seg.y - seg.x, 0.07, 0.08), -1, true)
		g.box(Transform3D(Basis(), Vector3(m, deck + 0.14, z1 - 0.13)), Vector3(seg.y - seg.x, 0.05, 0.05), -1, true)
		var n: int = int((seg.y - seg.x) / 0.19)
		for k: int in range(1, n):
			g.mat(B.K_FLAT, look["trim"], 0, B.F_PAINT | (B.F_NEW if (k * 7 + int(x0 * 3.0)) % 9 == 0 else 0))
			g.box(Transform3D(Basis(), Vector3(lerpf(seg.x, seg.y, float(k) / n), deck + 0.5, z1 - 0.13)), Vector3(0.04, 0.7, 0.04))
	g.mat(B.K_PLAIN, Color(0.5, 0.48, 0.44), B.T_CONCRETE)
	g.abox(Vector3(door_x - 0.6, -0.6, z1 - 0.1), Vector3(1.2, 0.6 + deck - 0.17, 0.34))
	# A lamp by the door, back once somebody could live here again.
	var lamp := Vector3(door_x + 0.82, SILL_Y + 1.85, z0 + 0.1)
	g.mat(B.K_METAL, Color(0.12, 0.12, 0.12), 0, B.F_NEW)
	g.box(Transform3D(Basis(), lamp + Vector3(0, 0.14, 0)), Vector3(0.18, 0.05, 0.2), -1, true)
	g.mat(B.K_LAMP, Color(1.0, 0.74, 0.42), 0, B.F_NEW)
	g.box(Transform3D(Basis(), lamp), Vector3(0.13, 0.22, 0.14), -1, true)
