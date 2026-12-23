extends RefCounted
## [late] What stands of the Great Orrery: the plinth with its half-sunk gears, the pillar with its housings,
## the claws that hold the sun, the mast. (great_orrery_arms.gd: what turns.)

const Geo := preload("great_orrery_geo.gd")

const DECK: float = 2.9
const DECK_R: float = 8.3
const STEP: float = 0.6
const STEP_R: float = 13.4
const FOOT_TOP: float = 8.4
const SUN := Vector3(0, 35.5, 0)
const SUN_R: float = 4.8
## [angle, radius of the teeth, how many, height of the axle]
const WHEELS: Array = [[300.0, 6.9, 34, 0.9], [60.0, 5.3, 26, 1.1], [180.0, 6.2, 30, 0.8]]
const WHEEL_AT: float = 10.6
const HOUSES: Array = [[9.0, 12.3], [21.4, 24.6]]
const STAIR_W: float = 4.4


static func shaft_r(y: float) -> float:
	return lerpf(2.75, 2.05, clampf((y - 8.4) / 20.0, 0.0, 1.0)) if y < 40.0 else lerpf(1.35, 0.95, clampf((y - 42.0) / 7.0, 0.0, 1.0))


static func _ring_rivets(out: Array[Transform3D], r: float, y: float, n: int, up: bool = false) -> void:
	for i: int in n:
		var p: Vector3 = Geo.at(360.0 * (i + 0.5) / n, r, y)
		out.append(KitMesh.look_y(p, Vector3.UP if up else Vector3(p.x, 0, p.z)))


# --- Stage 1 ----------------------------------------------------------------------------------

static func plinth(b: Geo, riv: Array[Transform3D], low: bool) -> void:
	var sd: int = 32 if low else 64
	b.ring("iron:slag", PackedVector3Array([Vector3(STEP_R + 0.2, -1.6, 0), Vector3(STEP_R, STEP - 0.12, 0), Vector3(STEP_R - 0.12, STEP, 1), Vector3(8.6, STEP, 0)]), 0.0, 360.0, sd)
	b.ring("iron:slag", PackedVector3Array([Vector3(9.05, STEP, 0), Vector3(8.8, 2.05, 0), Vector3(8.0, 2.05, 0)]), 0.0, 360.0, sd)
	b.ring("iron:dark", PackedVector3Array([Vector3(9.3, STEP, 0), Vector3(9.3, STEP + 0.26, 1), Vector3(9.2, STEP + 0.34, 1), Vector3(9.0, STEP + 0.34, 0)]), 0.0, 360.0, sd)
	# The great wheel that lies flat is the deck.
	b.gear("iron:red", 8.95, DECK_R, 56, 0.86, 7.35, 0, 0.0, Geo.flat_at(DECK - 0.44))
	b.ring("iron:plate", PackedVector3Array([Vector3(7.4, DECK - 0.2, 0), Vector3(7.4, DECK + 0.02, 1), Vector3(7.3, DECK + 0.05, 1), Vector3(5.9, DECK + 0.05, 0), Vector3(4.0, DECK + 0.05, 0)]), 0.0, 360.0, sd)
	for i: int in 12:  # the deck's plates: raised joints
		b.box("iron:dark", Vector3(0.2, 0.07, 2.9), Geo.turn(i * 30.0 + 15.0) * KitMesh.xf(Vector3(0, DECK + 0.06, 5.95)), 0.02)
	_ring_rivets(riv, 7.1, DECK + 0.05, 48, true)
	for i: int in 8:  # bollard lamps round the edge
		var a: float = i * 45.0 + 22.5
		var t: Transform3D = Geo.turn(a, Geo.at(a, 7.85, DECK))
		b.drum("iron:dark", 0.2, -0.1, 0.62, 8, t, 0.03)
		b.drum("iron:lamp", 0.15, 0.6, 0.8, 8, t, 0.02)
		b.drum("iron:dark", 0.24, 0.8, 0.9, 8, t, 0.03)
	_stair(b)
	for w: Array in WHEELS:
		_wheel(b, riv, w, low)
	_foot(b, riv, low)


static func _stair(b: Geo) -> void:
	var n: int = 15
	for i: int in n:
		var y: float = DECK - (i + 1) * 0.2
		b.cube("iron:plate" if i % 2 == 0 else "iron:dark", Vector3(STAIR_W, 1.7, 0.39), KitMesh.xf(Vector3(0, y - 0.85, 8.35 + i * 0.37 + 0.19)))
		b.cube("iron:bare", Vector3(STAIR_W, 0.05, 0.05), KitMesh.xf(Vector3(0, y - 0.01, 8.35 + (i + 1) * 0.37 + 0.02)))
	for sx: float in [-1.0, 1.0]:  # cheeks, stepped once, with a lamp on each
		var x: float = sx * (STAIR_W * 0.5 + 0.35)
		b.box("iron:dark", Vector3(0.7, 3.4, 2.2), KitMesh.xf(Vector3(x, 1.2, 9.6)), 0.07)
		b.box("iron:dark", Vector3(0.7, 3.3, 3.4), KitMesh.xf(Vector3(x, -0.05, 12.4)), 0.07)
		b.box("iron:plate", Vector3(0.9, 0.16, 2.4), KitMesh.xf(Vector3(x, 2.94, 9.6)), 0.04)
		b.box("iron:plate", Vector3(0.9, 0.16, 3.6), KitMesh.xf(Vector3(x, 1.66, 12.4)), 0.04)
		b.box("iron:dark", Vector3(0.5, 0.3, 0.5), KitMesh.xf(Vector3(x, 1.85, 13.7)), 0.04)
		b.box("iron:lamp", Vector3(0.36, 0.42, 0.36), KitMesh.xf(Vector3(x, 2.2, 13.7)), 0.03)
		b.box("iron:dark", Vector3(0.56, 0.12, 0.56), KitMesh.xf(Vector3(x, 2.46, 13.7)), 0.03)


## A great wheel half in the ground, in a slot with firelight in it, its axle in two bearings.
static func _wheel(b: Geo, riv: Array[Transform3D], w: Array, low: bool) -> void:
	var t: Transform3D = Geo.turn(w[0]) * KitMesh.xf(Vector3(0, w[3], WHEEL_AT))
	var ro: float = w[1]
	var rr: float = ro - 0.62
	var ri: float = ro - 1.75
	b.gear("iron:red", ro, rr, w[2], 1.2, ri, 6, 1.25, t * Transform3D(Basis(Vector3.BACK, deg_to_rad(15.0)), Vector3.ZERO))
	if not low:
		for i: int in 24:
			var a: float = deg_to_rad(i * 15.0)
			var p := Vector3(sin(a), cos(a), 0) * (ri + 0.5)
			if p.y > -0.3:
				for sg: float in [-1.0, 1.0]:
					riv.append(KitMesh.look_y(t * (p + Vector3(0, 0, 0.6 * sg)), t.basis * Vector3(0, 0, sg)))
	# The slot: heavy sills either side, light between.
	var half: float = sqrt(ro * ro - pow(w[3] - STEP, 2.0)) + 0.35
	var base: Transform3D = Geo.turn(w[0]) * KitMesh.xf(Vector3(0, STEP, WHEEL_AT))
	b.cube("iron:glow", Vector3(half * 2.0, 0.1, 1.8), base * KitMesh.xf(Vector3(0, 0.03, 0)))
	for sg: float in [-1.0, 1.0]:
		b.box("iron:dark", Vector3(half * 2.0 + 0.7, 0.75, 0.34), base * KitMesh.xf(Vector3(0, 0.12, sg * 0.98)), 0.06)
		b.box("iron:dark", Vector3(0.4, 0.75, 1.9), base * KitMesh.xf(Vector3(sg * (half + 0.15), 0.12, 0)), 0.06)
		# Bearing: a foot, a block, a cap with its bolts.
		b.box("iron:plate", Vector3(2.7, 0.7, 0.75), t * KitMesh.xf(Vector3(0, -0.35, sg * 1.35)), 0.07)
		b.box("iron:plate", Vector3(1.7, 0.75, 0.66), t * KitMesh.xf(Vector3(0, 0.3, sg * 1.33)), 0.1)
		var ax: Transform3D = t * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, sg * 1.35))
		b.drum("iron:dark", 0.78, -0.38, 0.38, 16, ax)
		b.drum("iron:bare", 0.42, -0.62, 0.62, 12, ax)


static func _foot(b: Geo, riv: Array[Transform3D], low: bool) -> void:
	var sd: int = 24 if low else 48
	b.ring("iron:dark", PackedVector3Array([Vector3(4.7, DECK, 0), Vector3(4.7, DECK + 0.5, 1), Vector3(4.55, DECK + 0.62, 1), Vector3(4.05, DECK + 0.75, 0), Vector3(3.55, 5.0, 0),
		Vector3(3.15, 6.6, 0), Vector3(2.95, 7.9, 0), Vector3(3.35, 8.05, 1), Vector3(3.35, 8.32, 1), Vector3(3.25, FOOT_TOP, 1), Vector3(0, FOOT_TOP, 0)]), 0.0, 360.0, sd)
	_ring_rivets(riv, 4.62, DECK + 0.3, 40)
	_ring_rivets(riv, 3.12, FOOT_TOP, 24, true)
	for i: int in 6:
		var t: Transform3D = Geo.turn(i * 60.0 + 30.0)
		b.curve_bar("iron:plate", PackedVector4Array([Vector4(5.7, DECK - 0.1, 0.7, 1.3), Vector4(5.2, 4.2, 0.66, 1.15), Vector4(4.4, 5.6, 0.62, 1.0), Vector4(3.65, 6.9, 0.56, 0.8), Vector4(3.3, 8.0, 0.5, 0.6)]), 0.0, 0.08, t)
		b.box("iron:dark", Vector3(1.3, 0.35, 1.9), t * KitMesh.xf(Vector3(0, DECK + 0.17, 5.6)), 0.06)
		# A fire door between two fins, barred.
		var u: Transform3D = Geo.turn(i * 60.0) * Transform3D(Basis(Vector3.RIGHT, -0.24), Vector3(0, 4.75, 3.62))
		b.box("iron:dark", Vector3(1.75, 1.75, 0.5), u, 0.08)
		b.cube("iron:glow", Vector3(1.25, 1.25, 0.1), u * KitMesh.xf(Vector3(0, 0, 0.23)))
		for k: int in 3:
			b.box("iron:dark", Vector3(0.12, 1.35, 0.14), u * KitMesh.xf(Vector3((k - 1) * 0.36, 0, 0.3)), 0.02)


## The lid on the foot while there is no pillar.
static func lid(b: Geo, riv: Array[Transform3D]) -> void:
	b.ring("iron:red", PackedVector3Array([Vector3(3.0, FOOT_TOP, 0), Vector3(3.0, 8.85, 1), Vector3(2.85, 9.0, 1), Vector3(2.4, 9.25, 0), Vector3(1.5, 9.65, 0), Vector3(1.1, 9.72, 0)]), 0.0, 360.0, 32)
	b.drum("iron:bare", 1.1, 9.5, 10.15, 16)
	b.drum("iron:dark", 0.62, 10.1, 10.75, 12)
	_ring_rivets(riv, 2.65, 9.12, 18, true)
	for i: int in 6:
		b.box("iron:dark", Vector3(0.24, 0.35, 1.9), Geo.turn(i * 60.0) * Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(0, 9.42, 1.85)), 0.04)


# --- Stage 2 ----------------------------------------------------------------------------------

static func pillar(b: Geo, riv: Array[Transform3D], low: bool) -> void:
	var sd: int = 16 if low else 32
	b.ring("iron:dark", PackedVector3Array([Vector3(shaft_r(8.4), 8.4, 0), Vector3(shaft_r(18.0), 18.0, 0), Vector3(shaft_r(28.4), 28.6, 0)]), 0.0, 360.0, sd)
	for y: float in [16.6, 17.1, 17.6]:
		var r: float = shaft_r(y) + (0.42 if y == 17.1 else 0.26)
		b.drum("iron:plate", r, y - 0.2, y + 0.2, sd, Transform3D.IDENTITY, 0.06)
	_ring_rivets(riv, shaft_r(17.1) + 0.42, 17.1, 24)
	for i: int in 8:
		var a: float = i * 45.0 + 22.5
		b.beam("iron:plate", Geo.at(a, shaft_r(8.4) + 0.06, 8.4), Geo.at(a, shaft_r(28.4) + 0.06, 28.4), 0.42, 0.36, Geo.at(a, 1.0, 0.0))
		for y: float in [12.6, 15.6, 18.2, 21.0, 25.0, 28.2]:
			if not low:
				riv.append(KitMesh.look_y(Geo.at(a, shaft_r(y) + 0.23, y), Geo.at(a, 1.0, 0.0)))
	for h: Array in HOUSES:
		_house(b, riv, h[0], h[1], sd)
	_claws(b, riv, low)


## A gear housing: two heavy rims on four piers, firelight behind, a wheel in each opening
## (house_wheels turns those).
static func _house(b: Geo, riv: Array[Transform3D], y0: float, y1: float, sd: int) -> void:
	var r: float = shaft_r(y0) + 1.0
	b.ring("iron:plate", PackedVector3Array([Vector3(r - 0.95, y0 - 0.55, 0), Vector3(r - 0.1, y0 - 0.05, 0), Vector3(r + 0.1, y0, 1), Vector3(r + 0.1, y0 + 0.42, 1), Vector3(r, y0 + 0.5, 1), Vector3(r - 1.2, y0 + 0.5, 0)]), 0.0, 360.0, sd)
	b.ring("iron:plate", PackedVector3Array([Vector3(r - 1.2, y1 - 0.5, 0), Vector3(r, y1 - 0.5, 1), Vector3(r + 0.1, y1 - 0.42, 1), Vector3(r + 0.1, y1, 1), Vector3(r, y1 + 0.08, 1), Vector3(r - 1.2, y1 + 0.3, 0)]), 0.0, 360.0, sd)
	b.ring("iron:glow", PackedVector3Array([Vector3(r - 0.86, y0 + 0.4, 0), Vector3(r - 0.86, y1 - 0.4, 0)]), 0.0, 360.0, sd)
	for i: int in 4:
		var t: Transform3D = Geo.turn(i * 90.0 + 45.0)
		b.ring("iron:dark", PackedVector3Array([Vector3(r - 0.06, y0 + 0.4, 0), Vector3(r - 0.06, y1 - 0.4, 0)]), -21.0, 21.0, 6, t)
		for sg: float in [-1.0, 1.0]:
			var a: float = sg * 21.0
			b.box("iron:plate", Vector3(0.3, y1 - y0 - 0.8, 0.95), t * Geo.turn(a) * KitMesh.xf(Vector3(0, (y0 + y1) * 0.5, r - 0.44)), 0.05)
	_ring_rivets(riv, r + 0.1, y0 + 0.21, 32)
	_ring_rivets(riv, r + 0.1, y1 - 0.21, 32)


## Where the wheels in the housings stand; turn: how far they have gone.
static func house_wheels(turned: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for h: int in HOUSES.size():
		var y: float = (float(HOUSES[h][0]) + float(HOUSES[h][1])) * 0.5
		for i: int in 4:
			var a: float = turned * (1.0 if (i + h) % 2 == 0 else -1.0) + i * 0.2
			out.append(Geo.turn(i * 90.0) * Transform3D(Basis(Vector3.BACK, a), Vector3(0, y, shaft_r(HOUSES[h][0]) + 0.5)))
	return out


static func house_wheel_mesh() -> ArrayMesh:
	var b := Geo.new(5, {})
	b.gear("iron:dark", 1.2, 0.96, 14, 0.34, 0.68, 5, 0.3)
	return b.commit()


static func _lamp(b: Geo, deg: float, r: float, y: float) -> void:
	var t: Transform3D = Geo.turn(deg) * KitMesh.xf(Vector3(0, y, r))
	b.cube("iron:dark", Vector3(0.42, 0.42, 0.3), t)
	b.cube("iron:lamp", Vector3(0.28, 0.28, 0.2), t * KitMesh.xf(Vector3(0, 0, 0.12)))


static func _claws(b: Geo, riv: Array[Transform3D], low: bool) -> void:
	b.ring("iron:dark", PackedVector3Array([Vector3(2.0, 28.3, 0), Vector3(2.6, 28.5, 1), Vector3(3.1, 29.2, 0), Vector3(3.3, 29.9, 1), Vector3(3.2, 30.05, 1), Vector3(2.7, 30.1, 0), Vector3(1.2, 30.7, 0)]), 0.0, 360.0, 32)
	_ring_rivets(riv, 3.18, 29.5, 24)
	for i: int in 6:  # lamps between the claws, and round the pillar's waist and the cap
		_lamp(b, i * 60.0 + 30.0, 3.3, 29.45)
		_lamp(b, i * 60.0 + 30.0, shaft_r(17.1) + 0.5, 17.1)
		_lamp(b, i * 60.0, 2.1, 40.9)
	var steps: int = 6 if low else 11
	for i: int in 6:
		var pts := PackedVector4Array()
		pts.append(Vector4(2.5, 28.7, 1.1, 0.8))
		for k: int in steps:
			var u: float = float(k) / (steps - 1)
			var a: float = deg_to_rad(lerpf(-58.0, 16.0, u))
			var d: float = lerpf(1.25, 0.34, pow(u, 1.3))
			var r: float = SUN_R + 0.12 + d * 0.5
			pts.append(Vector4(cos(a) * r, SUN.y + sin(a) * r, lerpf(1.15, 0.42, u), d))
		var t: Transform3D = Geo.turn(i * 60.0)
		b.curve_bar("iron:plate", pts, 0.0, 0.1, t)
		if not low:
			for k: int in range(2, pts.size() - 2):
				var p: Vector4 = pts[k]
				var o := Vector3(0, p.y - SUN.y, p.x).normalized()
				for sg: float in [-1.0, 1.0]:
					riv.append(KitMesh.look_y(t * (Vector3(sg * p.z * 0.3, p.y, p.x) + o * p.w * 0.5), t.basis * o))
	# The upper hand comes down between the fingers of the lower.
	for i: int in 6:
		var pts := PackedVector4Array()
		for k: int in 6:
			var u: float = float(k) / 5.0
			var a: float = deg_to_rad(lerpf(40.0, 78.0, u))
			var d: float = lerpf(0.3, 0.85, u)
			var r: float = SUN_R + 0.12 + d * 0.5
			pts.append(Vector4(cos(a) * r, SUN.y + sin(a) * r, lerpf(0.4, 0.75, u), d))
		b.curve_bar("iron:plate", pts, 0.0, 0.08, Geo.turn(i * 60.0 + 30.0))
	b.ring("iron:dark", PackedVector3Array([Vector3(1.2, 40.2, 0), Vector3(1.95, 40.4, 1), Vector3(2.05, 40.9, 1), Vector3(1.95, 41.3, 1), Vector3(1.4, 41.6, 0), Vector3(1.3, 42.3, 0), Vector3(1.6, 42.4, 1), Vector3(1.6, 42.65, 1), Vector3(0, 42.7, 0)]), 0.0, 360.0, 24)


## The end piece over the sun until the mast comes.
static func cap(b: Geo) -> void:
	b.ring("iron:red", PackedVector3Array([Vector3(1.35, 42.6, 0), Vector3(1.35, 43.1, 1), Vector3(0.9, 43.6, 0), Vector3(0.35, 44.4, 0), Vector3(0.22, 46.2, 0), Vector3(0, 46.4, 0)]), 0.0, 360.0, 16)
	b.drum("iron:bare", 0.5, 44.3, 44.6, 12)


static func mast(b: Geo) -> void:
	b.ring("iron:dark", PackedVector3Array([Vector3(shaft_r(42.0), 42.5, 0), Vector3(shaft_r(49.0), 49.2, 0), Vector3(1.25, 49.3, 1), Vector3(1.25, 49.6, 1), Vector3(0.8, 49.8, 0), Vector3(0.42, 50.6, 0), Vector3(0.24, 53.0, 0), Vector3(0, 53.3, 0)]), 0.0, 360.0, 20)
	b.drum("iron:bare", 0.55, 50.5, 50.8, 12)


# --- What is solid ------------------------------------------------------------------------------

## Plain shapes to stand on and bump into; in no render layer, so never drawn.
static func solid(stage: int) -> ArrayMesh:
	var b := Geo.new(1, {})
	b.ring("iron:dark", PackedVector3Array([Vector3(STEP_R + 0.2, -1.6, 0), Vector3(STEP_R, STEP, 0), Vector3(8.6, STEP, 0)]), 0.0, 360.0, 40)
	b.ring("iron:dark", PackedVector3Array([Vector3(8.95, STEP, 0), Vector3(8.95, DECK + 0.05, 0), Vector3(0, DECK + 0.05, 0)]), 0.0, 360.0, 40)
	var hi: float = 10.7 if stage == 1 else 29.0
	b.ring("iron:dark", PackedVector3Array([Vector3(4.7, DECK, 0), Vector3(4.7, DECK + 0.62, 0), Vector3(4.05, DECK + 0.75, 0), Vector3(3.15, 6.6, 0), Vector3(3.3, 8.4, 0), Vector3(2.8 if stage > 1 else 3.0, 9.0, 0), Vector3(2.4 if stage > 1 else 1.0, hi, 0), Vector3(0, hi, 0)]), 0.0, 360.0, 24)
	for i: int in 6:
		b.cube("iron:dark", Vector3(0.8, 3.4, 2.4), Geo.turn(i * 60.0 + 30.0) * Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 4.3, 5.0)))
	var a := Vector3(0, DECK + 0.05, 8.5)
	var c := Vector3(0, -0.9, 8.5 + 3.95 * 1.85)
	var n := Vector3(0, c.z - a.z, a.y - c.y).normalized()
	var hw := Vector3(STAIR_W * 0.5, 0, 0)
	b.add("iron:dark", Geo.sheet(a - hw, a + hw, c + hw, c - hw, n))
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (STAIR_W * 0.5 + 0.35)
		b.cube("iron:dark", Vector3(0.8, 3.5, 2.4), KitMesh.xf(Vector3(x, 1.27, 9.6)))
		b.cube("iron:dark", Vector3(0.8, 3.5, 3.6), KitMesh.xf(Vector3(x, 0.0, 12.4)))
	for w: Array in WHEELS:  # each wheel as a half disc, its bearings as blocks
		var t: Transform3D = Geo.turn(w[0]) * KitMesh.xf(Vector3(0, w[3], WHEEL_AT))
		b.ring("iron:dark", PackedVector3Array([Vector3(0, -0.6, 0), Vector3(float(w[1]) - 0.1, -0.6, 0), Vector3(float(w[1]) - 0.1, 0.6, 0), Vector3(0, 0.6, 0)]), 0.0, 360.0, 24, t * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
		b.cube("iron:dark", Vector3(float(w[1]) * 2.0 + 1.0, 0.75, 2.3), Geo.turn(w[0]) * KitMesh.xf(Vector3(0, STEP + 0.12, WHEEL_AT)))
		for sg: float in [-1.0, 1.0]:
			b.cube("iron:dark", Vector3(2.0, 1.8, 0.8), t * KitMesh.xf(Vector3(0, -0.1, sg * 1.35)))
	var am := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.surf["iron"][0]
	arr[Mesh.ARRAY_INDEX] = b.surf["iron"][4]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am
