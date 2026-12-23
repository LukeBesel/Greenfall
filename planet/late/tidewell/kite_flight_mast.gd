extends RefCounted
## [late] The solid part of The Kite Flight (kite_flight.gd): the pontoon, the dredger's lattice mast, the launch
## deck with its rail, the shear legs above it, the lift, the landing deck. Everything goes into a kit builder.

const Path := preload("kite_flight_path.gd")
const Glider := preload("kite_flight_glider.gd")

const RIG := "paint:#dc9a22"       # the dredgers' yellow
const WHITE := "paint:#ece6d8"
const CORAL := "paint:#c4452c"
const NAVY := "paint:#1f3a56"
const RED := "paint:#8d3020"
const TEAL := "paint:#0f7f86"
const PLANK := "wood:#a67c50"
const PLANK2 := "wood:#8d6540"
const SAND := "wood:#e6bf78"
const SAND2 := "wood:#d4a85e"
const ROPE := "paint:#d8c79c"

const FLOOR: float = 0.6           # the pontoon's deck
const HALF: float = 6.4
const DECK: float = 32.0
const DECK_X: float = 4.7
const DECK_Z := Vector2(-3.3, 4.5) # from, to
const LEG0: float = 4.5            # the lattice's corner at the pontoon and under the deck
const LEG1: float = 1.75
const LIFT_Z: float = 5.6
const YARD_Y: float = 37.2
const YARD_X: float = 8.2
const TOP: float = 40.4
const LAND := Vector3(16.0, 0.25, 24.0)   # the landing deck's middle, its top
const LAND_SIZE := Vector2(9.8, 9.8)
const RAMP_LAND: float = 2.0


static func leg(sx: float, sz: float, y: float) -> Vector3:
	var r: float = lerpf(LEG0, LEG1, inverse_lerp(FLOOR, DECK, y))
	return Vector3(sx * r, y, sz * r)


static func _line(b: KitMesh.Builder, key: String, p: Vector3, q: Vector3, r: float, sides: int = 6) -> void:
	b.tube(key, PackedVector3Array([p, q]), r, sides)


static func _planks(b: KitMesh.Builder, from: Vector2, to: Vector2, top: float, along_x: bool, a: String, c: String, wide: float = 0.5, t := Transform3D.IDENTITY) -> void:
	var l: float = to.y - from.y if along_x else to.x - from.x
	var n: int = maxi(1, roundi(l / wide))
	for i: int in n:
		var m: float = (i + 0.5) / n * l
		var k: String = a if (i * 7) % 5 < 3 else c
		if along_x:
			b.box(k, Vector3(to.x - from.x, 0.09, l / n - 0.03), t * KitMesh.xf(Vector3((from.x + to.x) * 0.5, top - 0.045, from.y + m)), 0.015)
		else:
			b.box(k, Vector3(l / n - 0.03, 0.09, to.y - from.y), t * KitMesh.xf(Vector3(from.x + m, top - 0.045, (from.y + to.y) * 0.5)), 0.015)


static func rail(b: KitMesh.Builder, p: PackedVector3Array, key: String = WHITE) -> void:
	for i: int in p.size() - 1:
		for h: float in [0.55, 1.05]:
			_line(b, key, p[i] + Vector3(0, h, 0), p[i + 1] + Vector3(0, h, 0), 0.045 if h > 1.0 else 0.03, 6)
		var n: int = maxi(1, roundi(p[i].distance_to(p[i + 1]) / 1.6))
		for k: int in n + (1 if i == p.size() - 2 else 0):
			var q: Vector3 = p[i].lerp(p[i + 1], float(k) / n)
			_line(b, key, q, q + Vector3(0, 1.05, 0), 0.045, 6)


# --- the pontoon ---------------------------------------------------------------------------------------

static func pontoon(b: KitMesh.Builder, low: bool) -> void:
	b.box(RED, Vector3(HALF * 2 - 0.5, 1.8, HALF * 2 - 0.5), KitMesh.xf(Vector3(0, -0.95, 0)), 0.3)
	b.box(NAVY, Vector3(HALF * 2, 0.62, HALF * 2), KitMesh.xf(Vector3(0, 0.12, 0)), 0.12)
	b.box(WHITE, Vector3(HALF * 2 + 0.12, 0.14, HALF * 2 + 0.12), KitMesh.xf(Vector3(0, 0.46, 0)), 0.04)
	_planks(b, Vector2(-HALF + 0.2, -HALF + 0.2), Vector2(HALF - 0.2, HALF - 0.2), FLOOR, true, PLANK, PLANK2, 0.6)
	# Old tyres along the sides, and bollards at the corners.
	var tyre: Array = KitMesh.lathe(PackedVector3Array([Vector3(0.2, -0.13, 0), Vector3(0.42, -0.15, 0), Vector3(0.5, -0.07, 0), Vector3(0.5, 0.07, 0), Vector3(0.42, 0.15, 0), Vector3(0.2, 0.13, 0), Vector3(0.2, -0.13, 0)]), 10 if low else 14)
	for i: int in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		for x: float in [-4.6, -2.3, 2.3, 4.6]:
			b.add("rubber", tyre, turn * KitMesh.xf(Vector3(x, 0.0, HALF + 0.12), Vector3(90, 0, 0)))
		b.cyl(CORAL, 0.2, 0.62, turn * KitMesh.xf(Vector3(HALF - 0.55, FLOOR, HALF - 1.7)), -1, 10)
		b.cyl(CORAL, 0.28, 0.12, turn * KitMesh.xf(Vector3(HALF - 0.55, FLOOR + 0.55, HALF - 1.7)), -1, 10)
	# The way up from the yard.
	var ramp: Transform3D = ramp_xf()
	b.box(NAVY, Vector3(3.5, 0.5, 2.9), ramp * KitMesh.xf(Vector3(0, -0.36, 1.4)), 0.05)
	_planks(b, Vector2(-1.7, 0.0), Vector2(1.7, 2.8), 0.0, true, PLANK, PLANK2, 0.4, ramp)
	for sx: float in [-1.0, 1.0]:
		b.box(WHITE, Vector3(0.14, 0.24, 2.85), ramp * KitMesh.xf(Vector3(sx * 1.76, 0.0, 1.4)), 0.03)
	rail(b, PackedVector3Array([Vector3(1.9, FLOOR, HALF - 0.2), Vector3(HALF - 0.25, FLOOR, HALF - 0.2), Vector3(HALF - 0.25, FLOOR, -HALF + 0.25), Vector3(-HALF + 0.25, FLOOR, -HALF + 0.25), Vector3(-HALF + 0.25, FLOOR, HALF - 0.2), Vector3(-1.9, FLOOR, HALF - 0.2)]))
	_winch_house(b)
	# Two old dredge buckets, now planters.
	var bucket: Array = KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.38, 0, 1), Vector3(0.5, 0.12, 1), Vector3(0.66, 0.75, 1), Vector3(0.7, 0.8, 1), Vector3(0.6, 0.8, 1), Vector3(0.56, 0.66, 0), Vector3(0, 0.66, 0)]), 12)
	for p: Vector3 in [Vector3(-5.0, FLOOR, 5.0), Vector3(5.0, FLOOR, 5.0), Vector3(-5.2, FLOOR, -5.1), Vector3(5.2, FLOOR, -5.1)]:
		b.add(RIG, bucket, KitMesh.xf(p))
		KitProps.bush(b, KitMesh.xf(p + Vector3(0, 0.82, 0)), 0.55)


static func ramp_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(22.0)), Vector3(0, FLOOR, HALF - 0.05))


## Inside the mast's feet: the winch of the lift, in a small deckhouse with real windows.
static func _winch_house(b: KitMesh.Builder) -> void:
	var o := Vector3(0, FLOOR, -0.4)
	b.box(NAVY, Vector3(5.0, 0.5, 5.0), KitMesh.xf(o + Vector3(0, 0.25, 0)), 0.05)
	b.box(WHITE, Vector3(4.8, 2.5, 4.8), KitMesh.xf(o + Vector3(0, 1.6, 0)), 0.12)
	b.box(CORAL, Vector3(4.86, 0.22, 4.86), KitMesh.xf(o + Vector3(0, 2.45, 0)), 0.04)
	b.box(TEAL, Vector3(5.5, 0.22, 5.5), KitMesh.xf(o + Vector3(0, 2.95, 0)), 0.08)
	b.box(TEAL, Vector3(3.6, 0.3, 3.6), KitMesh.xf(o + Vector3(0, 3.15, 0)), 0.1)
	for i: int in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI * 0.5), o)
		for x: float in ([-1.5, 1.5] if i == 0 else [-1.45, 0.0, 1.45]):
			var r: Array = KitMesh.lathe(PackedVector3Array([Vector3(0.34, 0, 0), Vector3(0.46, 0, 1), Vector3(0.46, 0.09, 1), Vector3(0.34, 0.09, 1), Vector3(0.34, 0, 0)]), 16)
			b.add("steel", r, turn * KitMesh.xf(Vector3(x, 1.62, 2.38), Vector3(90, 0, 0)))
			b.cyl("trim:#ffc98a", 0.35, 0.05, turn * KitMesh.xf(Vector3(x, 1.62, 2.385), Vector3(90, 0, 0)), 0.01, 16)
	b.box(TEAL, Vector3(1.15, 2.05, 0.1), KitMesh.xf(o + Vector3(0, 1.55, 2.42)), 0.03)
	b.box("steel", Vector3(0.08, 0.3, 0.08), KitMesh.xf(o + Vector3(0.4, 1.5, 2.5)), 0.02)


# --- the mast ------------------------------------------------------------------------------------------

static func lattice(b: KitMesh.Builder, low: bool) -> void:
	var sides: int = 6 if low else 10
	var c: Array[Vector2] = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for q: Vector2 in c:
		_line(b, RIG, leg(q.x, q.y, FLOOR - 0.2), leg(q.x, q.y, 17.0), 0.34, sides)
		_line(b, RIG, leg(q.x, q.y, 16.9), leg(q.x, q.y, DECK - 0.4), 0.27, sides)
		b.box(NAVY, Vector3(1.1, 0.5, 1.1), KitMesh.xf(leg(q.x, q.y, FLOOR + 0.2)), 0.08)
		for y: float in [5.6, 17.0]:  # collars where the pieces meet
			_line(b, CORAL, leg(q.x, q.y, y - 0.35), leg(q.x, q.y, y + 0.35), 0.44, sides)
	var levels: Array[float] = [5.6, 11.6, 17.0, 22.0, 26.8]
	for k: int in levels.size():
		var y0: float = levels[k]
		var y1: float = levels[k + 1] if k + 1 < levels.size() else DECK - 0.5
		for i: int in 4:
			var p: Vector2 = c[i]
			var q: Vector2 = c[(i + 1) % 4]
			_line(b, RIG, leg(p.x, p.y, y0), leg(q.x, q.y, y0), 0.19, sides)
			_line(b, RIG, leg(p.x, p.y, y0), leg(q.x, q.y, y1), 0.12, 6)
			_line(b, RIG, leg(q.x, q.y, y0), leg(p.x, p.y, y1), 0.12, 6)
	# The mast itself, as on a boat: one tall spar inside the dredger's frame, from the winch to the deck.
	b.add(WHITE, KitMesh.lathe(PackedVector3Array([Vector3(1.0, 3.7, 0), Vector3(0.98, 4.3, 0), Vector3(0.86, 4.5, 0), Vector3(0.6, DECK - 0.4, 0)]), 12 if low else 20))
	for y: float in [6.0, 11.6, 17.4, 22.0, 26.8]:
		var r: float = lerpf(0.88, 0.62, inverse_lerp(4.5, DECK, y))
		b.cyl(CORAL if y != 17.4 else TEAL, r + 0.06, 1.0, KitMesh.xf(Vector3(0, y - 0.5, 0)), 0.05, 12 if low else 20)
		for i: int in 4:  # iron partners hold it to the frame
			var d: Vector3 = leg(c[i].x, c[i].y, y)
			_line(b, RIG, Vector3(0, y, 0), d, 0.09, 6)
	# Half way up: a walk round the mast for whoever oils the sheaves.
	var w: float = 3.95
	for i: int in 4:
		var t := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3(0, 17.25, 0))
		b.box(PLANK, Vector3(w * 2.0, 0.12, 1.0), t * KitMesh.xf(Vector3(0, 0, w - 0.5)), 0.02)
		b.box(WHITE, Vector3(w * 2.0 + 0.06, 0.2, 0.08), t * KitMesh.xf(Vector3(0, 0, w)), 0.02)
		if i > 0:
			rail(b, PackedVector3Array([t * Vector3(-w + 0.05, 0.05, w - 0.05), t * Vector3(w - 0.05, 0.05, w - 0.05)]))
		_line(b, RIG, t * Vector3(0, -5.6, leg(1, 1, 11.65).x), t * Vector3(0, -0.1, w - 0.15), 0.09, 6)
	# Shrouds with ratlines, as on a boat: from the pontoon's sides up to the mast.
	for sx: float in [-1.0, 1.0]:
		var top := Vector3(leg(1, 1, 26.8).x * sx, 26.8, 0.0)
		var foot: Array[Vector3] = []
		for k: int in 4:
			foot.append(Vector3(sx * (HALF - 0.12), FLOOR + 0.1, lerpf(-4.6, 4.6, k / 3.0)))
			_line(b, ROPE, foot[k], top + Vector3(0, 0, (k - 1.5) * 0.25), 0.05, 5)
			b.box("steel", Vector3(0.12, 0.5, 0.16), KitMesh.xf(foot[k] + Vector3(0, 0.1, 0)), 0.02)
		var n: int = 11 if low else 22
		for k: int in n:
			var f: float = 0.06 + 0.8 * k / n
			_line(b, ROPE, foot[0].lerp(top + Vector3(0, 0, -0.375), f), foot[3].lerp(top + Vector3(0, 0, 0.375), f), 0.025, 4)


# --- the launch deck ------------------------------------------------------------------------------------

static func launch(b: KitMesh.Builder, low: bool) -> void:
	var mid: float = (DECK_Z.x + DECK_Z.y) * 0.5
	var deep: float = DECK_Z.y - DECK_Z.x
	b.box(NAVY, Vector3(DECK_X * 2 - 0.5, 0.36, deep - 0.4), KitMesh.xf(Vector3(0, DECK - 0.34, mid)), 0.06)
	b.box(WHITE, Vector3(DECK_X * 2 + 0.06, 0.3, deep + 0.06), KitMesh.xf(Vector3(0, DECK - 0.2, mid)), 0.05)
	_planks(b, Vector2(-DECK_X + 0.08, DECK_Z.x + 0.06), Vector2(DECK_X - 0.08, DECK_Z.y - 0.06), DECK, false, PLANK, PLANK2, 0.42)
	# Knees that carry it, from the mast outwards.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var from: Vector3 = leg(sx, sz, 26.8)
			_line(b, RIG, from, Vector3(sx * (DECK_X - 0.45), DECK - 0.5, sz * 2.4), 0.2, 8)
		_line(b, RIG, leg(sx, 1, 26.8), Vector3(sx * 2.3, DECK - 0.5, DECK_Z.y - 0.35), 0.16, 8)
		# Its sides: a rail with a strip of cloth-white board, so that it reads as one thing from below.
		b.box(CORAL, Vector3(0.08, 0.5, deep - 0.3), KitMesh.xf(Vector3(sx * (DECK_X - 0.06), DECK + 0.3, mid)), 0.02)
		rail(b, PackedVector3Array([Vector3(sx * 1.15, DECK, DECK_Z.y - 0.1), Vector3(sx * (DECK_X - 0.1), DECK, DECK_Z.y - 0.1), Vector3(sx * (DECK_X - 0.1), DECK, DECK_Z.x + 0.1), Vector3(sx * 1.6, DECK, DECK_Z.x + 0.1)]))
	# The gangway to the lift.
	b.box(PLANK, Vector3(1.9, 0.14, LIFT_Z - 0.88 - DECK_Z.y + 0.2), KitMesh.xf(Vector3(0, DECK - 0.07, (LIFT_Z - 0.88 + DECK_Z.y) * 0.5)), 0.02)
	# The step up into the glider.
	b.box(PLANK2, Vector3(0.84, 0.3, 0.5), KitMesh.xf(Vector3(0, DECK + 0.15, 1.35)), 0.03)
	_slip(b)
	_shears(b, low)


## The rail: two ways with worn brass on top, out over the bow and down, like a boat's slip.
static func _slip(b: KitMesh.Builder) -> void:
	var l: PackedVector3Array = PackedVector3Array()
	var s: float = 0.0
	while l.size() < 40:
		var f: Transform3D = Path.frame(s)
		if f.origin.z < -8.65:
			break
		l.append(f * Vector3(0, -Glider.SKID, 0))
		s += 0.8
	l.insert(0, l[0] + Vector3(0, 0, 1.9))
	for i: int in l.size() - 1:
		var a: Vector3 = l[i]
		var d: Vector3 = l[i + 1] - a
		var t := Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), a + d * 0.5)
		for sx: float in [-1.0, 1.0]:
			b.box(PLANK, Vector3(0.2, 0.3, d.length() + 0.05), t * KitMesh.xf(Vector3(sx * Glider.GAUGE, -0.2, 0)), 0.02)
			b.box("paint:#c9973a", Vector3(0.13, 0.05, d.length() + 0.03), t * KitMesh.xf(Vector3(sx * Glider.GAUGE, -0.03, 0)), 0.012)
			b.box(CORAL if i >= l.size() - 3 else WHITE, Vector3(0.08, 0.34, d.length() + 0.04), t * KitMesh.xf(Vector3(sx * (Glider.GAUGE + 0.2), -0.2, 0)), 0.015)
		if a.z < DECK_Z.x + 0.2:
			b.box(PLANK2, Vector3(1.3, 0.1, 0.22), t * KitMesh.xf(Vector3(0, -0.36, 0)), 0.02)
	# Held from below like a bowsprit: a keel spar and two struts, and the bobstay.
	var tip: Vector3 = l[l.size() - 1]
	var root := Vector3(0, 26.8, -leg(1, 1, 26.8).x)
	_line(b, WHITE, root, l[l.size() - 5] + Vector3(0, -0.45, 0), 0.2, 8)
	for sx: float in [-1.0, 1.0]:
		_line(b, RIG, leg(sx, -1, 26.8), l[l.size() - 3] + Vector3(sx * 0.5, -0.4, 0), 0.14, 8)
	_line(b, "steel", Vector3(0, 22.0, -leg(1, 1, 22.0).x), tip + Vector3(0, -0.3, 0.2), 0.05, 6)
	b.box(CORAL, Vector3(1.6, 0.26, 0.2), KitMesh.xf(tip + Vector3(0, -0.2, 0)), 0.05)


## Shear legs over the deck, as on a dredger, with a boat's yard and topmast.
static func _shears(b: KitMesh.Builder, low: bool) -> void:
	var sides: int = 8 if low else 12
	var peak := Vector3(0, 38.2, 2.2)
	for sx: float in [-1.0, 1.0]:
		var foot := Vector3(sx * 3.7, DECK, 2.8)
		b.box(NAVY, Vector3(0.8, 0.36, 0.8), KitMesh.xf(foot + Vector3(0, 0.18, 0)), 0.05)
		_line(b, WHITE, foot, peak, 0.29, sides)
		_line(b, CORAL, foot.lerp(peak, 0.36), foot.lerp(peak, 0.5), 0.31, sides)
		# Backstay to the after corner.
		_line(b, ROPE, peak, Vector3(sx * (DECK_X - 0.2), DECK + 0.1, DECK_Z.y - 0.3), 0.045, 5)
		_line(b, ROPE, Vector3(0, TOP - 0.9, 2.2), Vector3(sx * (YARD_X - 0.2), YARD_Y, 2.2), 0.04, 5)
	b.box(NAVY, Vector3(0.8, 0.8, 0.7), KitMesh.xf(peak), 0.1)
	_line(b, WHITE, peak, Vector3(0, TOP, 2.2), 0.2, sides)
	b.cyl(CORAL, 0.26, 0.16, KitMesh.xf(Vector3(0, TOP, 2.2)), -1, 12)
	b.cyl("trim:red", 0.15, 0.24, KitMesh.xf(Vector3(0, TOP + 0.15, 2.2)), 0.05, 10)
	b.cyl(CORAL, 0.2, 0.06, KitMesh.xf(Vector3(0, TOP + 0.39, 2.2)), -1, 12)
	# The yard, thicker in the middle.
	_line(b, PLANK, Vector3(-YARD_X, YARD_Y, 2.2), Vector3(YARD_X, YARD_Y, 2.2), 0.17, sides)
	_line(b, PLANK2, Vector3(-4.6, YARD_Y, 2.2), Vector3(4.6, YARD_Y, 2.2), 0.24, sides)
	for sx: float in [-1.0, 1.0]:
		_line(b, CORAL, Vector3(sx * (YARD_X - 0.5), YARD_Y, 2.2), Vector3(sx * (YARD_X + 0.08), YARD_Y, 2.2), 0.23, sides)
		# Lamps under the yard for the deck.
		_line(b, "steel", Vector3(sx * 2.9, YARD_Y, 2.2), Vector3(sx * 2.9, YARD_Y - 0.6, 2.2), 0.025, 5)
		b.cyl(TEAL, 0.27, 0.16, KitMesh.xf(Vector3(sx * 2.9, YARD_Y - 0.74, 2.2)), -1, 12)
		b.cyl("trim:warm", 0.19, 0.12, KitMesh.xf(Vector3(sx * 2.9, YARD_Y - 0.85, 2.2)), 0.03, 12)


# --- the lift --------------------------------------------------------------------------------------------

static func lift_guides(b: KitMesh.Builder, low: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 1.16
		b.box(TEAL, Vector3(0.24, DECK + 1.2 - FLOOR, 0.34), KitMesh.xf(Vector3(x, (DECK + 1.2 + FLOOR) * 0.5, LIFT_Z)), 0.03)
		b.box("steel", Vector3(0.08, DECK + 1.0 - FLOOR, 0.14), KitMesh.xf(Vector3(x - sx * 0.14, (DECK + 1.0 + FLOOR) * 0.5, LIFT_Z)), 0.01)
		b.box(NAVY, Vector3(0.5, 0.5, 0.7), KitMesh.xf(Vector3(x, FLOOR + 0.25, LIFT_Z)), 0.05)
		b.box(CORAL, Vector3(0.36, 0.4, 0.6), KitMesh.xf(Vector3(x, DECK + 1.3, LIFT_Z)), 0.06)
		for y: float in [5.6, 11.6, 17.0, 22.0, 26.8]:
			_line(b, RIG, Vector3(x, y, LIFT_Z - 0.1), leg(sx, 1, y), 0.1, 6)
			_line(b, RIG, Vector3(x, y, LIFT_Z - 0.1), leg(sx, 1, y - 2.0), 0.07, 6)
		_line(b, "rubber", Vector3(x + sx * 0.05, FLOOR + 0.4, LIFT_Z - 0.26), Vector3(x + sx * 0.05, DECK + 1.2, LIFT_Z - 0.26), 0.025, 4)


## The car: its floor's top at the origin, open to the yard and to the deck.
static func lift_car(b: KitMesh.Builder) -> void:
	b.box(NAVY, Vector3(1.9, 0.12, 1.66), KitMesh.xf(Vector3(0, -0.1, 0)), 0.03)
	_planks(b, Vector2(-0.9, -0.8), Vector2(0.9, 0.8), 0.0, true, PLANK, PLANK2, 0.27)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 0.9
		for z: float in [-0.76, 0.76]:
			_line(b, RIG, Vector3(x, -0.05, z), Vector3(x, 1.1, z), 0.05, 6)
		for h: float in [0.4, 0.75, 1.1]:
			_line(b, RIG, Vector3(x, h, -0.76), Vector3(x, h, 0.76), 0.045 if h > 1.0 else 0.03, 6)
		b.box(CORAL, Vector3(0.05, 0.34, 1.4), KitMesh.xf(Vector3(x, 0.2, 0)), 0.015)
		b.box("steel", Vector3(0.14, 0.5, 0.36), KitMesh.xf(Vector3(sx * 0.96, 0.55, 0)), 0.03)
		b.box("trim:warm", Vector3(0.04, 0.06, 1.2), KitMesh.xf(Vector3(sx * 0.92, -0.1, 0)), 0.01)
		b.box("trim:warm", Vector3(1.4, 0.05, 0.03), KitMesh.xf(Vector3(0, -0.1, sx * 0.84)), 0.01)


# --- the landing deck ------------------------------------------------------------------------------------

static func landing(b: KitMesh.Builder) -> void:
	var hx: float = LAND_SIZE.x * 0.5
	var z0: float = LAND.z - LAND_SIZE.y * 0.5
	var z1: float = LAND.z + LAND_SIZE.y * 0.5
	var x: float = LAND.x
	b.box(NAVY, Vector3(LAND_SIZE.x - 0.3, 2.2, LAND_SIZE.y - 0.3), KitMesh.xf(Vector3(x, LAND.y - 1.3, LAND.z)), 0.1)
	b.box(WHITE, Vector3(LAND_SIZE.x, 0.24, LAND_SIZE.y), KitMesh.xf(Vector3(x, LAND.y - 0.2, LAND.z)), 0.04)
	_planks(b, Vector2(x - hx + 0.12, z0 + 0.12), Vector2(x + hx - 0.12, z1 - 0.12), LAND.y, true, SAND, SAND2, 0.55)
	# Arrows of coral board let into the planks, pointing the way in.
	for k: int in 3:
		for sx: float in [-1.0, 1.0]:
			b.box(CORAL, Vector3(1.9, 0.05, 0.34), KitMesh.xf(Vector3(x + sx * 0.72, LAND.y + 0.004, z0 + 1.5 + k * 1.7), Vector3(0, sx * 35.0, 0)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.box(CORAL, Vector3(0.26, 0.2, LAND_SIZE.y - 0.2), KitMesh.xf(Vector3(x + sx * (hx - 0.14), LAND.y + 0.05, LAND.z)), 0.04)
	var ramp: Transform3D = land_ramp()
	b.box(NAVY, Vector3(4.4, 0.7, RAMP_LAND + 0.2), ramp * KitMesh.xf(Vector3(0, -0.46, RAMP_LAND * 0.5)), 0.05)
	_planks(b, Vector2(-2.1, 0.0), Vector2(2.1, RAMP_LAND + 0.1), 0.0, true, SAND, SAND2, 0.5, ramp)
	for sx: float in [-1.0, 1.0]:
		b.box(CORAL, Vector3(0.18, 0.26, RAMP_LAND + 0.1), ramp * KitMesh.xf(Vector3(sx * 2.2, -0.02, RAMP_LAND * 0.5)), 0.03)
	# The wind-sock's post at the yard end, and a post at each other corner.
	var at: Vector3 = sock_at()
	_line(b, WHITE, Vector3(at.x, LAND.y, at.z), at + Vector3(0, 0.3, 0), 0.09, 8)
	_line(b, CORAL, at - Vector3(0, 1.1, 0), at - Vector3(0, 0.5, 0), 0.11, 8)
	for p: Vector2 in [Vector2(-hx + 0.3, z1 - 0.3), Vector2(-hx + 0.3, z0 + 0.3), Vector2(hx - 0.3, z0 + 0.3)]:
		b.cyl(WHITE, 0.17, 0.7, KitMesh.xf(Vector3(x + p.x, LAND.y, p.y)), -1, 10)
		b.cyl("trim:warm", 0.13, 0.12, KitMesh.xf(Vector3(x + p.x, LAND.y + 0.7, p.y)), 0.03, 10)
		b.cyl(CORAL, 0.2, 0.08, KitMesh.xf(Vector3(x + p.x, LAND.y + 0.82, p.y)), -1, 10)


static func sock_at() -> Vector3:
	return LAND + Vector3(LAND_SIZE.x * 0.5 - 0.3, 4.2, LAND_SIZE.y * 0.5 - 0.3)


static func land_ramp() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0)), Vector3(LAND.x, LAND.y, LAND.z + LAND_SIZE.y * 0.5 - 0.02))
