extends RefCounted
## [late] What stands on the Night Sun's shaft (night_sun.gd): the crane of stage 1, the open crown of stage 2, the gallery,
## its roof, and the great lens with its cradle and petals.

const Geo := preload("night_sun_geo.gd")
const Parts := preload("night_sun_parts.gd")

const FLOOR: float = 58.0
const DECK_R: float = 6.0
const RAIL_R: float = 5.72
const GLASS_R: float = 5.88
const GAP: float = 15.2         # degrees to either side of +Z: 3 m at the rail
const LENS := Vector3(0, 67.9, 0)
const LENS_SIZE := Vector3(5.5, 4.45, 5.5)
const PETALS: int = 12
const HINGE_R: float = 6.75
const HINGE_Y: float = 62.75
const PETAL_L: float = 6.9


# --- Stage 1: the crane ----------------------------------------------------------------------------------

static func crane_base(b: Geo, y: float) -> void:
	# A plank deck over the open shaft and the crane's mast.
	b.ring("wood:#b08a5c", PackedVector3Array([Vector3(0, y + 0.22, 0), Vector3(4.55, y + 0.22, 0), Vector3(4.55, y + 0.32, 0), Vector3(0, y + 0.32, 0)]), 0.0, 360.0, 16)
	for k: int in 5:  # joists under it, and two girders that carry the mast
		var x: float = (k - 2) * 1.6
		b.cube("paint:brace", Vector3(0.12, 0.2, sqrt(4.4 * 4.4 - x * x) * 2.0), KitMesh.xf(Vector3(x, y + 0.12, 0)))
	for z: float in [-0.75, 0.75]:
		b.box("dark_steel", Vector3(8.4, 0.34, 0.24), KitMesh.xf(Vector3(0, y - 0.12, z)))
	lattice(b, KitMesh.xf(Vector3(0, y + 0.3, 0)), 7.4, 0.75, 0.75, 6, "paint:rail", 0.08)
	b.box("dark_steel", Vector3(2.2, 0.3, 2.2), KitMesh.xf(Vector3(0, y + 0.45, 0)), 0.03)
	b.add("dark_steel", KitMesh.bevel_cylinder(1.05, 0.3, 0.04, 18), KitMesh.xf(Vector3(0, y + 7.7, 0)))
	KitProps.crate(b, KitMesh.xf(Vector3(2.9, y + 0.32, -1.2), Vector3(0, 20, 0)), Vector3(1.3, 0.8, 0.9))
	KitProps.crate(b, KitMesh.xf(Vector3(-2.6, y + 0.32, -2.2), Vector3(0, -35, 0)))
	for k: int in 5:  # glass sheets waiting in a rack
		b.box("sunglass", Vector3(1.7, 1.5, 0.03), KitMesh.xf(Vector3(-2.9 + k * 0.1, y + 1.15, 1.5 + k * 0.05), Vector3(0, 60, 0)))
	b.box("wood:#8a6a44", Vector3(1.9, 0.2, 0.7), KitMesh.xf(Vector3(-2.75, y + 0.42, 1.6), Vector3(0, 60, 0)))
	KitProps.barrel(b, KitMesh.xf(Vector3(1.6, y + 0.32, 2.9)))


## The part that turns: cab, back mast, ballast, and a jib raised steeply so that it stays over the tower.
static func crane_top(b: Geo) -> void:
	b.box("paint:rail", Vector3(1.7, 0.35, 4.6), KitMesh.xf(Vector3(0, 0.2, -1.2)), 0.04)
	b.box("paint:main", Vector3(1.2, 1.7, 1.6), KitMesh.xf(Vector3(-1.35, 1.05, 0.5)), 0.08)
	b.box("windscreen", Vector3(1.0, 0.95, 0.06), KitMesh.xf(Vector3(-1.35, 1.3, 1.31)))
	b.box("windscreen", Vector3(0.06, 0.95, 1.2), KitMesh.xf(Vector3(-1.96, 1.3, 0.5)))
	b.box("paint:main", Vector3(1.4, 1.1, 1.5), KitMesh.xf(Vector3(0, 0.95, -1.9)), 0.06)
	KitProps.vent(b, KitMesh.xf(Vector3(0.72, 0.6, -1.9), Vector3(0, 90, 0)), Vector2(1.0, 0.7), "paint:main")
	for k: int in 3:
		b.box("concrete", Vector3(1.9, 1.15, 0.42), KitMesh.xf(Vector3(0, 0.1, -2.75 - k * 0.45)), 0.04)
	var foot := Vector3(0, 0.4, 0.9)
	var tip: Vector3 = foot + Vector3(0, sin(deg_to_rad(57.0)), cos(deg_to_rad(57.0))) * 14.5
	var j := KitMesh.look_y(foot, tip - foot)
	lattice(b, j, 14.5, 0.45, 0.22, 13, "paint:rail", 0.055)
	var head := Vector3(0, 5.2, -1.6)
	for sx: float in [-0.6, 0.6]:
		b.bar("paint:rail", Vector3(sx, 0.35, 0.5), head + Vector3(sx * 0.3, 0, 0), 0.07)
		b.bar("paint:rail", Vector3(sx, 0.35, -2.8), head + Vector3(sx * 0.3, 0, 0), 0.06)
		b.bar("dark_steel", head + Vector3(sx * 0.3, 0, 0), tip + Vector3(sx * 0.3, 0, 0), 0.02, 4)
	b.box("dark_steel", Vector3(0.6, 0.3, 0.3), KitMesh.xf(head), 0.03)
	b.box("dark_steel", Vector3(0.5, 0.45, 0.45), KitMesh.xf(tip), 0.04)
	b.box("trim:red", Vector3(0.14, 0.2, 0.14), KitMesh.xf(tip + Vector3(0, 0.34, 0)), 0.02)
	# The load: a framed sheet of the shaft's glass on two slings.
	var load_y: float = tip.y - 7.2
	b.bar("dark_steel", tip, Vector3(0, load_y + 1.1, tip.z), 0.022, 4)
	b.box("hazard", Vector3(0.3, 0.42, 0.24), KitMesh.xf(Vector3(0, load_y + 1.0, tip.z)), 0.03)
	for sx: float in [-0.9, 0.9]:
		b.bar("dark_steel", Vector3(0, load_y + 0.85, tip.z), Vector3(sx, load_y, tip.z), 0.015, 4)
		b.box("paint:frame", Vector3(0.1, 2.3, 0.12), KitMesh.xf(Vector3(sx * 1.2, load_y - 1.1, tip.z)))
	for q: float in [0.0, -1.1, -2.2]:
		b.box("paint:frame", Vector3(2.2, 0.1, 0.12), KitMesh.xf(Vector3(0, load_y + q, tip.z)))
	b.cube("sunglass", Vector3(2.1, 2.2, 0.03), KitMesh.xf(Vector3(0, load_y - 1.1, tip.z)))


static func lattice(b: Geo, t: Transform3D, h: float, w0: float, w1: float, bays: int, key: String, r: float) -> void:
	var p := func(i: int, y: float) -> Vector3:
		var w: float = lerpf(w0, w1, y / h)
		return t * Vector3([-w, w, w, -w][i % 4], y, [-w, -w, w, w][i % 4])
	for i: int in 4:
		b.bar(key, p.call(i, 0.0), p.call(i, h), r, 6)
		for k: int in bays:
			var y0: float = h * k / bays
			var y1: float = h * (k + 1) / bays
			b.bar(key, p.call(i, y1), p.call(i + 1, y1), r * 0.5, 4)
			b.bar(key, p.call(i + (k + i) % 2, y0), p.call(i + 1 - (k + i) % 2, y1), r * 0.5, 4)


# --- Stage 2: the open crown -------------------------------------------------------------------------------

## The ribs end in a ring, and a low glass lantern closes the shaft: the tower is whole without the gallery.
static func crown(b: Geo, low: bool) -> void:
	var r: float = Parts.rad(57.2)
	b.ring("paint:main", PackedVector3Array([Vector3(r - 0.45, 57.05, 1), Vector3(r + 0.42, 57.05, 1), Vector3(r + 0.5, 57.15, 1), Vector3(r + 0.5, 57.6, 1), Vector3(r + 0.42, 57.7, 1), Vector3(r - 0.45, 57.7, 1), Vector3(r - 0.45, 57.05, 1)]), 0.0, 360.0, 24 if low else 48)
	b.ring("dark_steel", PackedVector3Array([Vector3(r, 57.55, 0), Vector3(1.8, 57.55, 0)]), 0.0, 360.0, 24)
	Parts._arc_rail(b, r + 0.3, 57.7, 0.0, 360.0, 16 if low else 28, 1.0)
	var rib := Geo.new(4, b.palette, b.state)
	rib.curve_bar("paint:main", PackedVector4Array([Vector4(3.6, 57.5, 0.12, 0.2), Vector4(3.4, 58.5, 0.12, 0.2), Vector4(2.7, 59.7, 0.1, 0.17), Vector4(1.5, 60.7, 0.09, 0.14), Vector4(0.45, 61.15, 0.08, 0.12)]), 0.0, 0.015)
	for i: int in 16:
		b.stamp(rib, Geo.pol(i * 22.5))
	b.ring("sunglass", PackedVector3Array([Vector3(3.55, 57.6, 0), Vector3(3.36, 58.5, 0), Vector3(2.65, 59.68, 0), Vector3(1.45, 60.65, 0), Vector3(0.3, 61.1, 0)]), 0.0, 360.0, 16)
	for q: Vector2 in [Vector2(3.44, 58.5), Vector2(2.73, 59.75)]:
		b.ring("paint:main", PackedVector3Array([Vector3(q.x, q.y - 0.05, 0), Vector3(q.x + 0.06, q.y, 1), Vector3(q.x, q.y + 0.06, 0)]), 0.0, 360.0, 16)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.6, 0.4, 0.06, 14), KitMesh.xf(Vector3(0, 61.0, 0)))
	b.bar("steel", Vector3(0, 61.3, 0), Vector3(0, 65.2, 0), 0.05)
	b.box("trim:red", Vector3(0.16, 0.24, 0.16), KitMesh.xf(Vector3(0, 65.3, 0)), 0.03)


# --- Stage 3: the gallery ------------------------------------------------------------------------------------

static func gallery(b: Geo, low: bool) -> void:
	var sides: int = 30 if low else 60
	# Under the floor: struts from the shaft to the rim, and a soffit with small lights.
	var fin := Geo.new(6, b.palette, b.state)
	var foot := Vector3(0, 53.78, Parts.rad(53.7) * 0.924 + 0.2)
	var head := Vector3(0, 57.42, 5.6)
	fin.beam("paint:main", foot, head, 0.16, 0.24, Vector3(0, -0.5, 1).normalized())
	fin.cube("paint:frame", Vector3(0.5, 0.42, 0.14), KitMesh.xf(foot + Vector3(0, -0.02, -0.04)))
	fin.cube("paint:frame", Vector3(0.44, 0.1, 0.6), KitMesh.xf(head + Vector3(0, 0.02, -0.12)))
	for i: int in 8:
		b.stamp(fin, Geo.pol(i * 45.0))
	b.ring("paint:main", PackedVector3Array([Vector3(1.7, 57.5, 0), Vector3(5.3, 57.5, 0), Vector3(5.86, 57.62, 1), Vector3(DECK_R - 0.03, 57.7, 1), Vector3(DECK_R, 57.75, 1), Vector3(DECK_R, FLOOR - 0.05, 1), Vector3(DECK_R - 0.05, FLOOR, 1), Vector3(DECK_R - 0.16, FLOOR, 0)]), 0.0, 360.0, sides)
	b.ring("paint:accent", PackedVector3Array([Vector3(DECK_R, 57.8, 0), Vector3(DECK_R + 0.02, 57.81, 1), Vector3(DECK_R + 0.02, 57.89, 1), Vector3(DECK_R, 57.9, 0)]), 0.0, 360.0, sides)
	for k: int in 16:
		b.cube("trim:warm", Vector3(0.7, 0.04, 0.1), Geo.pol(k * 22.5 + 11.25) * KitMesh.xf(Vector3(0, 57.49, 4.75)))
	# The floor: slabs laid round the lift in rings, on a dark bed that shows in the joints.
	b.ring("dark_steel", PackedVector3Array([Vector3(DECK_R - 0.1, FLOOR - 0.02, 0), Vector3(0, FLOOR - 0.02, 0)]), 0.0, 360.0, 30)
	for q: Array in [[1.62, 2.4, 16, "concrete"], [2.42, 4.0, 24, "stone"], [4.02, 5.2, 32, "stone"], [5.22, 5.86, 32, "concrete"]]:
		var n: int = q[2]
		for k: int in n:
			b.add(q[3], Geo.stone(q[0], q[1], FLOOR - 0.04, FLOOR, 180.0 / n - 0.06, 0.006), Geo.pol((k + 0.5) * 360.0 / n))
	# Glass all round from floor to roof, a rail before it, and the way out at +Z.
	var bays: int = 22
	var span: float = (360.0 - GAP * 2.0) / bays
	var bay := Geo.new(8, b.palette, b.state)
	var h2: float = span * 0.5
	bay.add("pane", Geo.sheet(Geo.at(-h2, GLASS_R, FLOOR + 0.12), Geo.at(h2, GLASS_R, FLOOR + 0.12), Geo.at(h2, GLASS_R, 60.95), Geo.at(-h2, GLASS_R, 60.95), Vector3.BACK))
	bay.beam("paint:frame", Geo.at(-h2, GLASS_R, FLOOR + 0.06), Geo.at(h2, GLASS_R, FLOOR + 0.06), 0.12, 0.12, Vector3.BACK)
	bay.beam("paint:frame", Geo.at(-h2, GLASS_R, 60.1), Geo.at(h2, GLASS_R, 60.1), 0.05, 0.08, Vector3.BACK)
	for f: float in [1.02, 0.72, 0.42]:
		bay.bar("steel" if f < 1.0 else "paint:frame", Geo.at(-h2, RAIL_R, FLOOR + f), Geo.at(h2, RAIL_R, FLOOR + f), 0.035 if f > 1.0 else 0.014, 5)
	for k: int in bays:
		b.stamp(bay, Geo.pol(GAP + (k + 0.5) * span))
	for k: int in bays + 1:
		var a: float = GAP + k * span
		var end: bool = k == 0 or k == bays
		b.beam("paint:main", Geo.at(a, GLASS_R, FLOOR), Geo.at(a, GLASS_R, 61.0), 0.2 if end else 0.07, 0.2 if end else 0.16, Geo.at(a, 1, 0))
		b.beam("paint:frame", Geo.at(a, RAIL_R, FLOOR), Geo.at(a, RAIL_R, FLOOR + 1.02), 0.05, 0.05, Geo.at(a, 1, 0))
	for sx: float in [-1.0, 1.0]:  # the gap's posts, each with a lamp, and the edge marked on the floor
		var p: Vector3 = Geo.at(sx * GAP, RAIL_R - 0.12, FLOOR)
		b.box("paint:frame", Vector3(0.16, 1.15, 0.16), KitMesh.xf(p + Vector3(0, 0.57, 0)), 0.02)
		b.box("trim:warm", Vector3(0.12, 0.09, 0.12), KitMesh.xf(p + Vector3(0, 1.19, 0)))
	b.add("hazard", Geo.stone(DECK_R - 0.3, DECK_R - 0.1, FLOOR - 0.02, FLOOR + 0.004, GAP - 1.0, 0.004, 0.0, 4))
	Parts.lift_house(b, FLOOR, 2.75)
	# The ceiling: pale timber rays, a ring of light, and the eaves.
	b.ring("wood:#c69a68", PackedVector3Array([Vector3(1.4, 61.02, 0), Vector3(6.6, 60.98, 0)]), 0.0, 360.0, sides)
	b.ring("paint:frame", PackedVector3Array([Vector3(0, 61.04, 0), Vector3(1.75, 61.0, 0)]), 0.0, 360.0, 20)  # over the lift
	for k: int in 24:
		b.cube("trim:warm", Vector3(0.62, 0.05, 0.12), Geo.pol(k * 15.0) * KitMesh.xf(Vector3(0, 60.99, 3.7)))
		b.cube("paint:frame", Vector3(0.05, 0.09, 4.7), Geo.pol(k * 15.0 + 7.5) * KitMesh.xf(Vector3(0, 60.96, 4.2)))
	b.ring("paint:main", PackedVector3Array([Vector3(6.5, 60.98, 0), Vector3(6.95, 61.0, 1), Vector3(7.05, 61.08, 1), Vector3(7.05, 61.3, 1), Vector3(6.95, 61.4, 1), Vector3(5.2, 61.85, 0), Vector3(3.2, 62.3, 0)]), 0.0, 360.0, sides)
	b.ring("paint:accent", PackedVector3Array([Vector3(7.05, 61.12, 0), Vector3(7.075, 61.13, 1), Vector3(7.075, 61.2, 1), Vector3(7.05, 61.21, 0)]), 0.0, 360.0, sides)
	for k: int in 24:  # standing seams
		b.beam("paint:main", Geo.at(k * 15.0, 6.9, 61.43), Geo.at(k * 15.0, 3.2, 62.31), 0.05, 0.09, Vector3.UP)
	# Things to do up here: benches round the lift, two telescopes, a board.
	for sx: float in [-1.0, 1.0]:
		var seat := Geo.new(9, b.palette, b.state)
		seat.add("wood:#8a5f3c", Geo.stone(2.35, 2.8, FLOOR + 0.38, FLOOR + 0.45, 44.0, 0.015, 0.0, 8))
		for a: float in [-36.0, 0.0, 36.0]:
			seat.cube("dark_steel", Vector3(0.06, 0.38, 0.34), Geo.pol(a) * KitMesh.xf(Vector3(0, FLOOR + 0.19, 2.57)))
		b.stamp(seat, Geo.pol(sx * 105.0))
	for a: float in [48.0, -48.0, 180.0]:
		_telescope(b, Geo.pol(a) * KitMesh.xf(Vector3(0, FLOOR, 5.1)))


static func _telescope(b: Geo, t: Transform3D) -> void:
	b.add("dark_steel", KitMesh.bevel_cylinder(0.2, 0.06, 0.015, 12), t)
	b.bar("paint:frame", t * Vector3.ZERO, t * Vector3(0, 0.92, 0), 0.05)
	b.box("paint:frame", Vector3(0.12, 0.16, 0.12), t * KitMesh.xf(Vector3(0, 0.95, 0)), 0.02)
	b.add("paint:main", KitMesh.bevel_cylinder(0.11, 0.62, 0.03, 12), t * KitMesh.xf(Vector3(0, 1.12, -0.28), Vector3(84, 0, 0)))
	b.add("dark_steel", KitMesh.bevel_cylinder(0.125, 0.08, 0.02, 12), t * KitMesh.xf(Vector3(0, 1.07, 0.3), Vector3(84, 0, 0)))


## Stage 3's own top: a small glass lantern and a mast on the roof.
static func lantern(b: Geo) -> void:
	b.ring("paint:main", PackedVector3Array([Vector3(3.25, 62.2, 0), Vector3(3.25, 62.55, 1), Vector3(3.1, 62.6, 1), Vector3(2.4, 62.62, 0)]), 0.0, 360.0, 32)
	b.ring("sunglass", PackedVector3Array([Vector3(2.4, 62.6, 0), Vector3(2.25, 63.7, 0), Vector3(1.5, 64.5, 0), Vector3(0.3, 64.95, 0)]), 0.0, 360.0, 16)
	var rib := Geo.new(4, b.palette, b.state)
	rib.curve_bar("paint:main", PackedVector4Array([Vector4(2.46, 62.6, 0.09, 0.14), Vector4(2.31, 63.72, 0.09, 0.14), Vector4(1.54, 64.56, 0.08, 0.12), Vector4(0.3, 65.02, 0.07, 0.1)]), 0.0, 0.012)
	for i: int in 16:
		b.stamp(rib, Geo.pol(i * 22.5))
	b.add("dark_steel", KitMesh.bevel_cylinder(0.42, 0.35, 0.05, 14), KitMesh.xf(Vector3(0, 64.9, 0)))
	b.bar("steel", Vector3(0, 65.2, 0), Vector3(0, 68.6, 0), 0.05)
	b.box("trim:red", Vector3(0.16, 0.24, 0.16), KitMesh.xf(Vector3(0, 68.7, 0)), 0.03)


## The lift's guide frame inside the shaft, and its cables.
static func lift_frame(b: Geo, y0: float, y1: float, low: bool) -> void:
	for k: int in 4:
		var a: float = 45.0 + 90.0 * k
		b.beam("paint:brace", Geo.at(a, Parts.LIFT_R, y0), Geo.at(a, Parts.LIFT_R, y1), 0.1, 0.1, Geo.at(a, 1, 0))
	var ring := Geo.new(2, b.palette, b.state)
	for k: int in 4:
		ring.beam("paint:brace", Geo.at(45.0 + 90.0 * k, Parts.LIFT_R, 0), Geo.at(135.0 + 90.0 * k, Parts.LIFT_R, 0), 0.07, 0.07, Vector3.UP)
	var n: int = int((y1 - y0) / (4.4 if low else 2.2))
	for k: int in n:
		b.stamp(ring, KitMesh.xf(Vector3(0, lerpf(y0, y1, (k + 0.5) / n), 0)))
	for q: Vector2 in [Vector2(-0.12, -0.9), Vector2(0.12, -0.9)]:
		b.bar("dark_steel", Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), 0.014, 4)


## The cabin: origin on its floor. Glass all round so that it shows as a moving light.
static func lift_car(b: Geo) -> void:
	var r: float = 1.12
	for q: Vector2 in [Vector2(-0.12, 0.0), Vector2(2.35, 2.5)]:
		b.ring("paint:main", PackedVector3Array([Vector3(0, q.x, 0), Vector3(r, q.x, 1), Vector3(r + 0.05, q.x + 0.06, 1), Vector3(r, q.y, 1), Vector3(0, q.y, 0)]), 0.0, 360.0, 16)
	b.ring("pane", PackedVector3Array([Vector3(r - 0.03, 0.0, 0), Vector3(r - 0.03, 2.35, 0)]), 0.0, 360.0, 16)
	for k: int in 8:
		b.beam("paint:accent", Geo.at(k * 45.0 + 22.5, r - 0.02, 0), Geo.at(k * 45.0 + 22.5, r - 0.02, 2.35), 0.07, 0.07, Geo.at(k * 45.0 + 22.5, 1, 0))
	b.add("trim:warm", KitMesh.bevel_cylinder(0.75, 0.05, 0.01, 16), KitMesh.xf(Vector3(0, 2.29, 0)))
	b.box("dark_steel", Vector3(1.0, 0.25, 0.3), KitMesh.xf(Vector3(0, 2.65, 0)), 0.03)


# --- Stage 4: the lens ----------------------------------------------------------------------------------------

## The lens: rings of prisms on an egg of glass, each ring a flat face and a short step.
static func lens_mesh(low: bool) -> ArrayMesh:
	return KitMesh.cached("night_sun:lens:%s" % low, func() -> Resource:
		var b := Geo.new(1, {})
		var prof := PackedVector3Array()
		var n: int = 13 if low else 23
		for k: int in n:
			var f0: float = lerpf(-84.0, 84.0, float(k) / n)
			var f1: float = lerpf(-84.0, 84.0, float(k + 1) / n)
			var p0 := Vector2(cos(deg_to_rad(f0)) * LENS_SIZE.x, sin(deg_to_rad(f0)) * LENS_SIZE.y)
			var p1 := Vector2(cos(deg_to_rad(f1)) * LENS_SIZE.x, sin(deg_to_rad(f1)) * LENS_SIZE.y)
			var o: Vector2 = ((p0 + p1) * Vector2(1.0 / LENS_SIZE.x, 1.0 / LENS_SIZE.y)).normalized()
			# The face leans towards the equator, the step goes back in.
			var lip: float = 0.17
			if f0 + f1 < 0.0:
				prof.append_array([Vector3(p0.x, p0.y, 0), Vector3(p1.x + o.x * lip, p1.y + o.y * lip, 1)])
			else:
				prof.append_array([Vector3(p0.x + o.x * lip, p0.y + o.y * lip, 1), Vector3(p1.x, p1.y, 0)])
		b.ring("lens", prof, 0.0, 360.0, 32 if low else 64)
		return b.commit()) as ArrayMesh


static func cradle(b: Geo, low: bool) -> void:
	# The seat on the roof: a drum with a flange, bolted down.
	b.ring("paint:main", PackedVector3Array([Vector3(3.55, 62.1, 0), Vector3(3.55, 62.4, 1), Vector3(3.45, 62.5, 1), Vector3(2.95, 62.55, 0), Vector3(2.8, 63.2, 1), Vector3(2.95, 63.35, 1), Vector3(2.95, 63.55, 1), Vector3(0, 63.6, 0)]), 0.0, 360.0, 24 if low else 40)
	for k: int in 12:
		b.box("trim:warm", Vector3(0.7, 0.12, 0.05), Geo.pol(k * 30.0) * KitMesh.xf(Vector3(0, 62.85, 2.92), Vector3(-13, 0, 0)))
	# Eight slim arms round the glass, thin towards the top, tied by two light hoops.
	var pts := PackedVector4Array()
	var steps: int = 9 if low else 16
	for k: int in steps + 1:
		var f: float = lerpf(-66.0, 81.0, float(k) / steps)
		var w: float = lerpf(1.0, 0.42, smoothstep(-40.0, 60.0, f))
		pts.append(Vector4(cos(deg_to_rad(f)) * (LENS_SIZE.x + 0.4), LENS.y + sin(deg_to_rad(f)) * (LENS_SIZE.y + 0.4), 0.2 * w + 0.03, 0.42 * w))
	var arm := Geo.new(4, b.palette, b.state)
	arm.curve_bar("paint:main", pts, 0.0, 0.02)
	for f: float in [-34.0, 0.0, 34.0]:
		var p := Vector3(0, LENS.y + sin(deg_to_rad(f)) * (LENS_SIZE.y + 0.24), cos(deg_to_rad(f)) * (LENS_SIZE.x + 0.24))
		arm.box("dark_steel", Vector3(0.34, 0.3, 0.22), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-f)), p), 0.03)
	for i: int in 8:
		b.stamp(arm, Geo.pol(i * 45.0 + 22.5))
	for f: float in [-34.0, 34.0]:
		var r: float = cos(deg_to_rad(f)) * (LENS_SIZE.x + 0.3)
		var y: float = LENS.y + sin(deg_to_rad(f)) * (LENS_SIZE.y + 0.3)
		b.ring("dark_steel", PackedVector3Array([Vector3(r - 0.05, y - 0.07, 0), Vector3(r + 0.05, y - 0.07, 1), Vector3(r + 0.05, y + 0.07, 1), Vector3(r - 0.05, y + 0.07, 0), Vector3(r - 0.05, y - 0.07, 0)]), 0.0, 360.0, 32 if low else 64)
	# The cap and its spire.
	var top: float = LENS.y + LENS_SIZE.y
	b.ring("paint:main", PackedVector3Array([Vector3(1.05, top + 0.05, 1), Vector3(1.05, top + 0.25, 1), Vector3(0.6, top + 0.5, 1), Vector3(0.22, top + 0.62, 0), Vector3(0.12, top + 1.0, 0), Vector3(0.05, 74.0, 0)]), 0.0, 360.0, 16)
	b.box("trim:red", Vector3(0.12, 0.2, 0.12), KitMesh.xf(Vector3(0, 74.1, 0)), 0.02)
	# The hinge ring that carries the petals, on struts from the roof.
	for k: int in PETALS:
		var a: float = k * 360.0 / PETALS + 180.0 / PETALS
		var a2: float = a + 360.0 / PETALS
		b.beam("dark_steel", Geo.at(a, HINGE_R - 0.12, HINGE_Y - 0.25), Geo.at(a2, HINGE_R - 0.12, HINGE_Y - 0.25), 0.14, 0.18, Vector3.UP)
		var strut := Geo.new(3, b.palette, b.state)
		strut.beam("paint:main", Vector3(0, 61.5, HINGE_R - 0.3), Vector3(0, HINGE_Y - 0.2, HINGE_R - 0.12), 0.14, 0.2, Vector3.BACK)
		strut.beam("paint:main", Vector3(0, 63.1, 3.1), Vector3(0, HINGE_Y - 0.25, HINGE_R - 0.15), 0.1, 0.16, Vector3.UP)
		b.stamp(strut, Geo.pol(a))
		for sx: float in [-1.0, 1.0]:  # the hinge's cheeks
			b.cube("dark_steel", Vector3(0.07, 0.5, 0.34), Geo.pol(k * 360.0 / PETALS) * KitMesh.xf(Vector3(sx * 0.5, HINGE_Y - 0.08, HINGE_R - 0.02)))
		b.box("paint:frame", Vector3(0.5, 0.34, 0.5), Geo.pol(k * 360.0 / PETALS) * KitMesh.xf(Vector3(0, HINGE_Y - 0.42, HINGE_R + 0.02)), 0.04)


static func _half(t: float) -> float:
	const T: Array[float] = [0.0, 0.18, 0.42, 0.68, 0.86, 1.0]
	const W: Array[float] = [0.62, 1.2, 1.74, 1.9, 1.55, 0.7]
	for k: int in 5:
		if t <= T[k + 1]:
			return lerpf(W[k], W[k + 1], (t - T[k]) / (T[k + 1] - T[k]))
	return W[5]


static func _bow(t: float) -> float:
	return 0.55 * t * t


## A petal: hinge at the origin, +Y out along it, mirrors facing +Z (up and in, towards the lens).
static func petal_mesh(mats: Dictionary, palette: Dictionary, low: bool) -> ArrayMesh:
	var b := Geo.new(5, palette, "restored")
	var rows: Array[float] = [0.0, 0.18, 0.42, 0.68, 0.86, 1.0]
	var g := Geo.Grid.new()   # the shell: front, back and edge
	for k: int in 5:
		var y0: float = rows[k] * PETAL_L
		var y1: float = rows[k + 1] * PETAL_L
		var z0: float = _bow(rows[k])
		var z1: float = _bow(rows[k + 1])
		var w0: float = _half(rows[k])
		var w1: float = _half(rows[k + 1])
		var n := Vector3(0, z0 - z1, y1 - y0).normalized()
		var back := n * -0.09
		g.quad(Vector3(-w0, y0, z0), Vector3(w0, y0, z0), Vector3(w1, y1, z1), Vector3(-w1, y1, z1), n)
		g.quad(Vector3(-w0, y0, z0) + back, Vector3(w0, y0, z0) + back, Vector3(w1, y1, z1) + back, Vector3(-w1, y1, z1) + back, -n)
		for sx: float in [-1.0, 1.0]:
			g.quad(Vector3(sx * w0, y0, z0), Vector3(sx * w1, y1, z1), Vector3(sx * w1, y1, z1) + back, Vector3(sx * w0, y0, z0) + back, Vector3(sx * (y1 - y0), w0 - w1, 0).normalized())
		for sx: float in [-1.0, 1.0]:  # two mirrors to a row
			var o := n * 0.035
			var e: float = 0.05
			var a := Vector3(sx * 0.03, y0 + e, z0) + o
			var d := Vector3(sx * 0.03, y1 - e, z1) + o
			b.add("mirror", Geo.sheet(a, Vector3(sx * (w0 - e), y0 + e, z0) + o, Vector3(sx * (w1 - e), y1 - e, z1) + o, d, (n + Vector3(-sx * 0.05, 0, 0)).normalized()))
			var m: Array = b.surf["mirror"]
			var uv: PackedVector2Array = m[3]
			for q: int in 4:  # how far out along the petal
				uv[uv.size() - 4 + q] = Vector2(0, y0 if q < 2 else y1)
			m[3] = uv
	var tip_n := Vector3(0, 1, 0.2).normalized()
	g.quad(Vector3(-0.7, PETAL_L, 0.55), Vector3(0.7, PETAL_L, 0.55), Vector3(0.7, PETAL_L, 0.46), Vector3(-0.7, PETAL_L, 0.46), tip_n)
	b.add("paint:main", g.flat())
	# The back: a deep spine and cross ribs, the drive that tips it.
	var spine := PackedVector4Array()
	for k: int in 7:
		var t: float = k / 6.0
		spine.append(Vector4(_bow(t) - 0.2 + 0.1 * t, t * PETAL_L * 0.97, 0.15, 0.34 - 0.22 * t))
	b.curve_bar("paint:main", spine, 0.0, 0.015)
	for k: int in range(1, 5):  # a thread of light down the spine, so that the flower shows at night
		var p0 := Vector3(0, (rows[k] + 0.02) * PETAL_L, _bow(rows[k]) - 0.36 + 0.21 * rows[k])
		var p1 := Vector3(0, (rows[k + 1] - 0.03) * PETAL_L, _bow(rows[k + 1]) - 0.36 + 0.21 * rows[k + 1])
		b.beam("trim:warm", p0, p1, 0.05, 0.04, Vector3.BACK)
	for k: int in range(1, 5):
		b.cube("paint:frame", Vector3(_half(rows[k]) * 1.92, 0.08, 0.13), KitMesh.xf(Vector3(0, rows[k] * PETAL_L, _bow(rows[k]) - 0.13)))
	if not low:
		for sx: float in [-1.0, 1.0]:
			b.beam("paint:frame", Vector3(sx * 0.2, 0.3, -0.12), Vector3(sx * 1.35, rows[2] * PETAL_L, _bow(rows[2]) - 0.12), 0.07, 0.07, Vector3.BACK)
	b.bar("dark_steel", Vector3(-0.56, 0, -0.05), Vector3(0.56, 0, -0.05), 0.11, 8)
	b.bar("steel", Vector3(0, -0.3, -0.45), Vector3(0, 1.3, -0.24), 0.05)
	b.bar("dark_steel", Vector3(0, -0.3, -0.45), Vector3(0, 0.55, -0.34), 0.085)
	var am: ArrayMesh = b.commit()
	for s: int in am.get_surface_count():
		var nm: String = am.surface_get_name(s)
		am.surface_set_material(s, mats[nm] if mats.has(nm) else KitMat.for_key(nm, "restored"))
	return am
