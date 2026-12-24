extends RefCounted
## [late] The Night Sun's stone footing and its shaft (night_sun.gd). Everything goes into a builder; the
## parts that repeat round the tower are made once and stamped eight times.

const Geo := preload("night_sun_geo.gd")

const SILL: float = 1.2       # the hall's floor and the forecourt
const ROOF: float = 6.6       # top of the drum: the shaft's feet
const LEVELS: Array[float] = [6.6, 10.6, 14.4, 18.0, 21.5, 24.9, 28.2, 31.4, 34.5, 37.5, 40.4, 43.2, 45.9, 48.5, 51.0, 53.7, 57.2]
const DECKS: Array[int] = [2, 6, 11]   # levels with a walkway round the shaft
const CUT: int = 2            # stage 1 stops here
const FACE: float = 45.0
const LIFT_R: float = 1.5     # the lift's guide frame; nothing else stands inside it

const _RY: Array[float] = [0.0, 6.6, 14.4, 24.0, 34.0, 43.0, 49.0, 53.7, 57.2, 60.0]
const _RR: Array[float] = [7.2, 5.75, 4.72, 3.8, 3.12, 2.84, 3.02, 3.85, 5.35, 6.7]


## How far the shaft's ribs stand from the axis at height y: in to a waist at 43 m, out again under the gallery.
static func rad(y: float) -> float:
	var k: int = 1
	while k < _RY.size() - 3 and y > _RY[k + 1]:
		k += 1
	var h: float = _RY[k + 1] - _RY[k]
	var t: float = clampf((y - _RY[k]) / h, 0.0, 1.0)
	var m0: float = (_RR[k + 1] - _RR[k - 1]) / (_RY[k + 1] - _RY[k - 1]) * h
	var m1: float = (_RR[k + 2] - _RR[k]) / (_RY[k + 2] - _RY[k]) * h
	var t2: float = t * t
	var t3: float = t2 * t
	return (2 * t3 - 3 * t2 + 1) * _RR[k] + (t3 - 2 * t2 + t) * m0 + (3 * t2 - 2 * t3) * _RR[k + 1] + (t3 - t2) * m1


# --- The footing -----------------------------------------------------------------------------------------

static func footing(b: Geo, low: bool) -> void:
	# Two broad terraces of dressed stone, and a third that leaves the forecourt open.
	_course(b, 9.6, 13.0, -1.5, 0.12, 36, 0.05, 0.0, 0.0)
	_course(b, 10.7, 12.9, 0.1, 0.6, 36, 0.05, 0.0, 0.5)
	_course(b, 8.6, 11.0, 0.55, SILL, 30, 0.05, 0.0, 0.0)
	for k: int in 12:  # the forecourt's floor: long slabs round the drum
		b.add("concrete", Geo.stone(4.4, 8.75, 0.9, SILL - 0.004, 15.0, 0.03, 0.0, 3), Geo.pol(k * 30.0))
	_course(b, 7.9, 9.5, SILL - 0.1, 1.85, 24, 0.05, 36.0, 0.0)
	# A line of light under the terraces' lips, in short lengths.
	for k: int in 24:
		b.add("trim:warm", _strip(10.98, 0.5, 5.0), Geo.pol(k * 15.0 + 7.5), 0.5, 0.0)
	# The drum: five courses leaning in, every second one broken half a stone over.
	var y: float = 1.8
	for c: int in 5:
		var h: float = [1.02, 0.96, 0.92, 0.88, 0.62][c]
		_course(b, 6.6, 8.25 - 0.1 * c, y, y + h, 22, 0.045, 40.5, 0.5 * (c % 2), 0.09)
		y += h
	# Corner piers where the round drum meets the flat front, and blocks that end the third terrace.
	for sx: float in [-1.0, 1.0]:
		y = SILL
		for c: int in 6:
			var h: float = [0.62, 1.0, 0.96, 0.92, 0.88, 0.6][c]
			b.box("stone", Vector3(0.98 if c % 2 == 0 else 0.86, h - 0.015, 1.9), KitMesh.xf(Vector3(sx * 5.62, y + h * 0.5, 5.6)), 0.05)
			y += h
		b.box("concrete", Vector3(1.1, 0.47, 2.0), KitMesh.xf(Vector3(sx * 5.64, 6.375, 5.6)), 0.06)
		b.box("stone", Vector3(0.62, 0.86, 1.75), Geo.pol(sx * 36.0) * KitMesh.xf(Vector3(0, SILL + 0.36, 8.72)), 0.05)
		b.box("concrete", Vector3(0.7, 0.1, 1.83), Geo.pol(sx * 36.0) * KitMesh.xf(Vector3(0, SILL + 0.83, 8.72)), 0.03)
	# The cornice and the roof walk behind its rail.
	for k: int in 20:
		var a: float = lerpf(41.0, 319.0, (k + 0.5) / 20.0)
		b.add("concrete", Geo.stone(5.0, 8.3, 6.15, ROOF, 6.95, 0.06, 0.0, 2), Geo.pol(a))
	b.ring("concrete", PackedVector3Array([Vector3(8.0, ROOF - 0.02, 0), Vector3(1.75, ROOF - 0.02, 0)]), 40.0, 320.0, 28)
	b.ring("concrete", PackedVector3Array([Vector3(5.9, ROOF - 0.02, 0), Vector3(1.75, ROOF - 0.02, 0)]), -40.0, 40.0, 6)
	_arc_rail(b, 7.95, ROOF, 42.0, 318.0, 22 if low else 34, 1.0)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(-5.32, ROOF, 5.91), Vector3(5.32, ROOF, 5.91), 1.0)
	# Six piers carry the ribs down to the terrace; the two in front stand on the portal.
	var pier := Geo.new(5, b.palette, b.state)
	var py: float = SILL
	for c: int in 6:
		var h: float = [0.95, 0.95, 0.95, 0.95, 0.95, 0.72][c]
		var z1: float = 10.0 - 0.34 * c
		pier.box("stone", Vector3(1.7 - 0.07 * c, h - 0.02, z1 - 7.2), KitMesh.xf(Vector3(0, py + h * 0.5, (z1 + 7.2) * 0.5)), 0.05)
		py += h
	pier.box("concrete", Vector3(1.55, 0.3, 3.3), KitMesh.xf(Vector3(0, py + 0.1, 6.75), Vector3(9, 0, 0)), 0.05)
	pier.box("trim:warm", Vector3(0.5, 0.05, 0.05), KitMesh.xf(Vector3(0, SILL + 0.62, 10.03)))
	for i: int in range(1, 7):
		b.stamp(pier, Geo.pol(i * FACE + 22.5))
	_portal(b, low)
	_hall(b, low)
	_steps(b)
	# What people left about: planters on the lower terrace, a cable trench, a switch box.
	for a: float in [62.0, 118.0, 180.0, 242.0, 298.0]:
		var t: Transform3D = Geo.pol(a) * KitMesh.xf(Vector3(0, 0.6, 12.0))
		b.box("stone", Vector3(2.5, 0.42, 0.85), t * KitMesh.xf(Vector3(0, 0.2, 0)), 0.05)
		b.box("dirt", Vector3(2.24, 0.1, 0.6), t * KitMesh.xf(Vector3(0, 0.4, 0)))
		for k: int in 3:
			b.add("paint:" + ["#6f7f58", "#7f8a5e", "#66785a"][k], _agave(k), t * Transform3D(Basis(Vector3.UP, k * 1.9 + a), Vector3((k - 1) * 0.74, 0.43, 0.05 * (k - 1))))
	for a: float in [150.0, 210.0]:
		var t: Transform3D = Geo.pol(a) * KitMesh.xf(Vector3(0, SILL + 0.62, 8.75))
		b.box("paint:main", Vector3(1.5, 1.25, 0.6), t * KitMesh.xf(Vector3(0, 0.66, 0)), 0.04)
		b.box("dark_steel", Vector3(1.36, 1.05, 0.03), t * KitMesh.xf(Vector3(0, 0.68, 0.31)))
		for sx: float in [-0.35, 0.35]:
			b.box("paint:main", Vector3(0.64, 0.98, 0.04), t * KitMesh.xf(Vector3(sx, 0.68, 0.325)))
			b.box("steel", Vector3(0.03, 0.2, 0.04), t * KitMesh.xf(Vector3(sx * 0.35, 0.7, 0.36)))
		b.decal("power", Vector2(0.32, 0.32), t * KitMesh.xf(Vector3(-0.36, 0.95, 0.35)))
	# Ladder up to the roof walk at the back.
	KitProps.ladder(b, Geo.pol(202.5 - 11.0) * KitMesh.xf(Vector3(0, 1.85, 8.1), Vector3(-3.0, 0, 0)), 4.9)


static func _course(b: Geo, r0: float, r1: float, y0: float, y1: float, n: int, ch: float, gap: float, shift: float, lean: float = 0.0) -> void:
	var step: float = (360.0 - gap * 2.0) / n
	for k: int in n:
		var a: float = gap + (k + 0.5 + (shift if gap == 0.0 else 0.0)) * step
		if gap > 0.0 and shift > 0.0:  # half stones at both ends
			if k == 0:
				b.add("stone", Geo.stone(r0, r1, y0, y1, step * 0.25, ch, lean), Geo.pol(gap + step * 0.25))
				b.add("stone", Geo.stone(r0, r1, y0, y1, step * 0.25, ch, lean), Geo.pol(360.0 - gap - step * 0.25))
				continue
			a = gap + k * step
		b.add("stone", Geo.stone(r0, r1, y0, y1, step * 0.5, ch, lean, 2), Geo.pol(a))


## A desert rosette: stiff grey-green leaves, folded along the middle.
static func _agave(k: int) -> Array:
	return KitMesh._prim("ns_agave:%d" % k, func() -> Array:
		var g := Geo.Grid.new()
		for i: int in 15:
			var up: float = lerpf(0.25, 1.35, i / 14.0)
			var l: float = lerpf(0.52, 0.42, i / 14.0) * (1.0 + 0.16 * (k - 1))
			var o := Vector3(sin(i * 2.4), 0, cos(i * 2.4))
			var side := Vector3(o.z, 0, -o.x)
			var mid: Vector3 = (o * cos(up) + Vector3(0, sin(up), 0)) * l * 0.5
			var tip: Vector3 = mid + (o * cos(up + 0.25) + Vector3(0, sin(up + 0.25), 0)) * l * 0.55
			for sx: float in [-1.0, 1.0]:
				for f: float in [1.0, -1.0]:
					var n: Vector3 = (Vector3(0, cos(up), 0) - o * sin(up) - side * sx * 0.5).normalized() * f
					var e: Vector3 = side * sx * 0.085 + Vector3(0, 0.03, 0)
					g.quad(Vector3.ZERO, mid, mid + e, e * 0.5, n)
					g.quad(mid, tip, tip, mid + e, n)
		return g.flat())


static func _strip(r: float, y: float, half: float) -> Array:
	return Geo.stone(r - 0.06, r + 0.03, y - 0.035, y + 0.035, half, 0.012)


static func _arc_rail(b: Geo, r: float, y: float, a0: float, a1: float, n: int, h: float) -> void:
	for f: float in [h, h * 0.55]:
		var pts := PackedVector3Array()
		for k: int in n + 1:
			pts.append(Geo.at(lerpf(a0, a1, float(k) / n), r, y + f))
		b.tube("paint:rail", pts, 0.035 if f == h else 0.022, 5)
	for k: int in n + 1:
		var p: Vector3 = Geo.at(lerpf(a0, a1, float(k) / n), r, y)
		b.bar("paint:rail", p, p + Vector3(0, h, 0), 0.028, 5)


## The door arch: a flat stone front at z = 6 with a round-headed opening 3.4 m wide.
static func _portal(b: Geo, low: bool) -> void:
	var half: float = 1.7
	var spring: float = SILL + 2.7
	var y: float = SILL
	for c: int in 6:  # the two piers, in courses
		var h: float = [0.62, 0.98, 0.96, 0.92, 0.88, 0.6][c]
		var inner: float = 2.3 if c < 4 else 3.0
		for sx: float in [-1.0, 1.0]:
			var w: float = 5.35 - inner
			var cut: float = w * (0.58 if c % 2 == 0 else 0.36)
			b.box("stone", Vector3(cut - 0.015, h - 0.015, 1.5), KitMesh.xf(Vector3(sx * (inner + cut * 0.5), y + h * 0.5, 5.22)), 0.045)
			b.box("stone", Vector3(w - cut - 0.015, h - 0.015, 1.46), KitMesh.xf(Vector3(sx * (inner + cut + (w - cut) * 0.5), y + h * 0.5, 5.22)), 0.045)
		y += h
	# The field over the arch, a hand back from the front, and the arch stones standing proud.
	var n: int = 10 if low else 18
	var g := Geo.Grid.new()
	for k: int in n:
		var a0: float = PI * k / n
		var a1: float = PI * (k + 1) / n
		var p0 := Vector3(cos(a0) * 2.2, spring + sin(a0) * 2.2, 5.86)
		var p1 := Vector3(cos(a1) * 2.2, spring + sin(a1) * 2.2, 5.86)
		g.quad(p0, p1, Vector3(p1.x, 6.2, 5.86), Vector3(p0.x, 6.2, 5.86), Vector3.BACK)
	g.quad(Vector3(2.2, spring, 5.86), Vector3(3.2, spring, 5.86), Vector3(3.2, 6.2, 5.86), Vector3(2.2, 6.2, 5.86), Vector3.BACK)
	g.quad(Vector3(-3.2, spring, 5.86), Vector3(-2.2, spring, 5.86), Vector3(-2.2, 6.2, 5.86), Vector3(-3.2, 6.2, 5.86), Vector3.BACK)
	b.add("stone", g.flat())
	for k: int in 13:
		var a: float = lerpf(-90.0, 90.0, (k + 0.5) / 13.0)
		var key: bool = k == 6
		var t := Transform3D(Basis(Vector3.BACK, deg_to_rad(-a)), Vector3(0, spring, 0))
		b.box("concrete" if key else "stone", Vector3(0.5 if key else 0.455, 0.9 if key else 0.66, 1.66 if key else 1.58), t * KitMesh.xf(Vector3(0, half + (0.45 if key else 0.33), 5.2)), 0.04)
	for sx: float in [-1.0, 1.0]:
		for c: int in 3:
			b.box("stone", Vector3(0.62, 0.885, 1.58), KitMesh.xf(Vector3(sx * (half + 0.3), SILL + 0.9 * (c + 0.5), 5.2)), 0.04)
		# Jamb lamps: slim glass in a bronze holder.
		var l := Vector3(sx * 2.75, SILL + 2.3, 6.02)
		b.box("paint:frame", Vector3(0.26, 1.1, 0.1), KitMesh.xf(l), 0.02)
		b.box("trim:warm", Vector3(0.12, 0.86, 0.08), KitMesh.xf(l + Vector3(0, 0, 0.04)))
	b.box("concrete", Vector3(10.7, 0.45, 1.8), KitMesh.xf(Vector3(0, 6.375, 5.08)), 0.06)
	# The passage's vault and the glazed screen doors, standing open.
	b.ring("concrete", PackedVector3Array([Vector3(half, 0, 0), Vector3(half, 1.7, 0)]), -90.0, 90.0, n, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, spring, 4.4)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), true)
	for sx: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.UP, sx * deg_to_rad(82.0)), Vector3(sx * (half - 0.06), SILL, 4.75))
		var off: float = -sx * 0.72
		for e: Array in [[Vector3(0, 0.06, 0), Vector3(1.4, 0.12, 0.07)], [Vector3(0, 2.62, 0), Vector3(1.4, 0.12, 0.07)], [Vector3(0, 1.0, 0), Vector3(1.4, 0.08, 0.06)], [Vector3(-0.67, 1.34, 0), Vector3(0.09, 2.6, 0.07)], [Vector3(0.67, 1.34, 0), Vector3(0.09, 2.6, 0.07)]]:
			b.cube("paint:frame", e[1], t * KitMesh.xf((e[0] as Vector3) + Vector3(off, 0, 0)))
		b.cube("pane", Vector3(1.28, 2.5, 0.02), t * KitMesh.xf(Vector3(off, 1.34, 0)))


## The round hall inside: a lift in the middle behind glass, light in slots round the wall.
static func _hall(b: Geo, low: bool) -> void:
	b.ring("stone", PackedVector3Array([Vector3(4.9, SILL, 0), Vector3(4.9, 6.1, 0)]), 20.3, 339.7, 20 if low else 40, Transform3D.IDENTITY, true)
	b.ring("concrete", PackedVector3Array([Vector3(1.7, 6.05, 0), Vector3(4.95, 6.05, 0)]), 0.0, 360.0, 24)
	b.ring("paint:frame", PackedVector3Array([Vector3(4.86, SILL, 0), Vector3(4.86, SILL + 0.22, 1), Vector3(4.92, SILL + 0.24, 1)]), 20.5, 339.5, 24, Transform3D.IDENTITY, true)
	for k: int in 8:  # the floor's inlay
		b.add("stone", Geo.stone(1.75, 4.3, SILL - 0.1, SILL + 0.012, 22.0, 0.012, 0.0, 4), Geo.pol(k * 45.0))
	for k: int in 7:
		var t: Transform3D = Geo.pol(k * 45.0 + 45.0) * KitMesh.xf(Vector3(0, SILL + 2.4, 4.82), Vector3(0, 180, 0))
		b.box("paint:frame", Vector3(0.5, 3.3, 0.1), t, 0.03)
		b.cube("trim:warm", Vector3(0.14, 3.0, 0.06), t * KitMesh.xf(Vector3(0, 0, 0.04)))
	lift_house(b, SILL, 2.6)


## The lift's landing: a glass drum with a door towards +Z, standing on y.
static func lift_house(b: Geo, y: float, h: float) -> void:
	var r: float = LIFT_R + 0.12
	for f: float in [0.06, h - 0.1]:
		b.ring("paint:frame", PackedVector3Array([Vector3(r - 0.1, y + f - 0.08, 0), Vector3(r + 0.05, y + f - 0.08, 1), Vector3(r + 0.05, y + f + 0.1, 1), Vector3(r - 0.1, y + f + 0.1, 0)]), 0.0, 360.0, 24)
	for k: int in 8:
		var a: float = k * 45.0 + 22.5
		b.beam("paint:frame", Geo.at(a, r, y), Geo.at(a, r, y + h), 0.09, 0.09, Geo.at(a, 1, 0))
	b.ring("pane", PackedVector3Array([Vector3(r - 0.02, y + 0.15, 0), Vector3(r - 0.02, y + h - 0.15, 0)]), 22.5, 337.5, 14)
	# Sliding doors, two leaves with a bar each.
	var z: float = r * cos(deg_to_rad(22.5)) + 0.02
	for sx: float in [-1.0, 1.0]:
		b.cube("paint:main", Vector3(0.56, h - 0.34, 0.05), KitMesh.xf(Vector3(sx * 0.29, y + h * 0.5, z)))
		b.cube("pane", Vector3(0.36, h - 0.9, 0.02), KitMesh.xf(Vector3(sx * 0.29, y + h * 0.56, z + 0.04)))
		b.cube("dark_steel", Vector3(0.03, 0.7, 0.05), KitMesh.xf(Vector3(sx * 0.07, y + 1.1, z + 0.05)))
	b.cube("paint:frame", Vector3(1.3, 0.2, 0.16), KitMesh.xf(Vector3(0, y + h - 0.08, z + 0.02)))
	b.cube("trim:warm", Vector3(0.5, 0.06, 0.05), KitMesh.xf(Vector3(0, y + h - 0.08, z + 0.12)))


## Broad steps from the ground to the forecourt, with lamps on their cheeks.
static func _steps(b: Geo) -> void:
	for k: int in 7:  # up to the first terrace; the lowest lie buried where the ground is high
		var y: float = 0.6 - 0.15 * k
		b.box("concrete", Vector3(7.0, 0.5, 0.62), KitMesh.xf(Vector3(0, y - 0.25 - 0.004, 12.85 + 0.42 * k)), 0.025)
	for k: int in 4:
		b.box("concrete", Vector3(7.0, 0.4, 0.62), KitMesh.xf(Vector3(0, SILL - 0.15 * k - 0.2 - 0.006, 10.75 + 0.42 * k)), 0.025)
	for sx: float in [-1.0, 1.0]:
		b.box("stone", Vector3(0.7, 2.2, 2.3), KitMesh.xf(Vector3(sx * 3.85, -0.2, 13.9)), 0.06)
		b.box("stone", Vector3(0.7, 0.75, 1.7), KitMesh.xf(Vector3(sx * 3.85, 0.95, 11.6)), 0.06)
		b.box("paint:frame", Vector3(0.34, 0.9, 0.34), KitMesh.xf(Vector3(sx * 3.85, 1.33, 14.6)), 0.03)
		b.box("trim:warm", Vector3(0.26, 0.42, 0.37), KitMesh.xf(Vector3(sx * 3.85, 1.4, 14.6)), 0.02)
		b.box("trim:warm", Vector3(0.37, 0.42, 0.26), KitMesh.xf(Vector3(sx * 3.85, 1.4, 14.6)), 0.02)
		b.box("paint:frame", Vector3(0.44, 0.08, 0.44), KitMesh.xf(Vector3(sx * 3.85, 1.8, 14.6)), 0.02)


# --- The shaft -------------------------------------------------------------------------------------------

## The shaft from level k0 to k1: eight ribs, and between them glass in bands that climb round the
## tower, one face in four at the foot and three in four at the top; the rest is open bracing.
static func shaft(b: Geo, k0: int, k1: int, low: bool) -> void:
	# One rib with its joints.
	var rib := Geo.new(11, b.palette, b.state)
	var web := PackedVector4Array()
	var outer := PackedVector4Array()
	var inner := PackedVector4Array()
	var sub: int = 1 if low else 2
	for k: int in (k1 - k0) * sub + 1:
		var y: float = LEVELS[k1]
		if k < (k1 - k0) * sub:
			@warning_ignore("integer_division")
			var i: int = k0 + k / sub
			y = lerpf(LEVELS[i], LEVELS[i + 1], float(k % sub) / sub)
		var s: float = _slim(y)
		var r: float = rad(y)
		web.append(Vector4(r, y, 0.16 * s, 0.6 * s))
		outer.append(Vector4(r, y, 0.46 * s, 0.09))
		inner.append(Vector4(r, y, 0.34 * s, 0.08))
	rib.curve_bar("paint:main", web, 0.0, 0.004)
	rib.curve_bar("paint:main", outer, 0.33, 0.025)
	rib.curve_bar("paint:main", inner, -0.31, 0.02)
	for k: int in range(k0, k1 + 1):
		var y: float = LEVELS[k]
		if k == k0 and k0 > 0:
			continue
		var s: float = _slim(y)
		var t := _rib_xf(y)
		if k == 0:  # the shoe on its anchor bolts
			rib.box("dark_steel", Vector3(1.0, 0.1, 1.05), KitMesh.xf(Vector3(0, ROOF + 0.05, rad(y))), 0.02)
			rib.box("concrete", Vector3(1.12, 0.2, 1.2), KitMesh.xf(Vector3(0, ROOF - 0.06, rad(y) - 0.12)), 0.04)
			for sx: float in [-1.0, 1.0]:
				rib.cube("paint:main", Vector3(0.3, 0.5, 0.05), KitMesh.xf(Vector3(sx * 0.3, ROOF + 0.3, rad(y))))
		else:  # the splice: cover plates over the joint
			rib.cube("paint:accent" if k in DECKS else "paint:frame", Vector3(0.52 * s, 0.7, 0.05), t * KitMesh.xf(Vector3(0, 0, 0.385)))
			for sx: float in [-1.0, 1.0]:
				rib.cube("dark_steel", Vector3(0.05, 0.62, 0.46 * s), t * KitMesh.xf(Vector3(sx * 0.105 * s, 0, 0)))
	for i: int in 8:
		b.stamp(rib, Geo.pol(i * FACE + 22.5))
	# The faces.
	for k: int in range(k0, k1):
		var pane := Geo.new(20 + k, b.palette, b.state)
		var open := Geo.new(60 + k, b.palette, b.state)
		_glass_cell(pane, k, low)
		_open_cell(open, k, low)
		for i: int in 8:
			b.stamp(pane if glazed(k, i) else open, Geo.pol(i * FACE))
		var hoop := Geo.new(90 + k, b.palette, b.state)
		_hoop(hoop, k + 1)
		for i: int in 8:
			b.stamp(hoop, Geo.pol(i * FACE))
	for k: int in DECKS:
		if k > k0 and k <= k1:
			_walk(b, k, low)
	_services(b, k0, k1, low)
	_stair_rail(b, LEVELS[k0], LEVELS[k1] - (0.0 if k1 == LEVELS.size() - 1 else 0.6), low)


static func glazed(k: int, face: int) -> bool:
	var many: int = 1 if k < 4 else (2 if k < 9 else 3)
	return posmod(face - k, 4) < many


static func _slim(y: float) -> float:
	return lerpf(1.0, 0.68, clampf((y - 6.0) / 38.0, 0.0, 1.0))


static func _rib_xf(y: float) -> Transform3D:
	var d := Vector3(0, 0.4, rad(y + 0.2) - rad(y - 0.2)).normalized()
	return Transform3D(Basis(Vector3.RIGHT, d, Vector3.RIGHT.cross(d)), Vector3(0, y, rad(y)))


## A point of level cell k's face: u from -1 to 1 across, v from 0 to 1 up, `inset` metres kept from the
## ribs, `out` metres in front of the face.
static func _p(k: int, u: float, v: float, inset: float = 0.0, out: float = 0.0) -> Vector3:
	var s: float = sin(deg_to_rad(22.5))
	var c: float = cos(deg_to_rad(22.5))
	var r0: float = rad(LEVELS[k])
	var r1: float = rad(LEVELS[k + 1])
	var r: float = lerpf(r0, r1, v)
	var y: float = lerpf(LEVELS[k], LEVELS[k + 1], v)
	var n := Vector3(0, (r0 - r1) * c, LEVELS[k + 1] - LEVELS[k]).normalized()
	return Vector3(u * (r * s - inset), y, r * c) + n * out


static func _glass_cell(b: Geo, k: int, low: bool) -> void:
	var n: Vector3 = (_p(k, 1, 0) - _p(k, -1, 0)).cross(_p(k, -1, 1) - _p(k, -1, 0)).normalized()
	var ins: float = 0.27 * _slim(LEVELS[k])
	var w: float = rad(LEVELS[k]) * sin(deg_to_rad(22.5)) * 2.0
	var h: float = LEVELS[k + 1] - LEVELS[k]
	var v0: float = 0.2 / h
	var v1: float = 1.0 - 0.2 / h
	var cols: int = 3 if w > 3.0 else 2
	var rows: int = maxi(2, roundi(h / 1.25))
	b.add("sunglass", Geo.sheet(_p(k, -1, v0, ins, 0.06), _p(k, 1, v0, ins, 0.06), _p(k, 1, v1, ins, 0.06), _p(k, -1, v1, ins, 0.06), n))
	for c: int in cols + 1:
		var u: float = -1.0 + 2.0 * c / cols
		var edge: bool = c == 0 or c == cols
		b.beam("paint:frame", _p(k, u, v0, ins, 0.08), _p(k, u, v1, ins, 0.08), 0.1 if edge else 0.055, 0.2 if edge else 0.14, n)
	for r: int in rows + 1:
		var v: float = lerpf(v0, v1, float(r) / rows)
		var edge: bool = r == 0 or r == rows
		b.beam("paint:frame", _p(k, -1, v, ins, 0.08), _p(k, 1, v, ins, 0.08), 0.1 if edge else 0.05, 0.22 if edge else 0.12, n)
	if not low:  # clips that hold the frame to the ribs
		for u: float in [-1.0, 1.0]:
			for v: float in [0.25, 0.75]:
				b.beam("steel", _p(k, u, v, ins, 0.1), _p(k, u, v, 0.06, 0.1), 0.12, 0.05, n)


static func _open_cell(b: Geo, k: int, low: bool) -> void:
	var n: Vector3 = (_p(k, 1, 0) - _p(k, -1, 0)).cross(_p(k, -1, 1) - _p(k, -1, 0)).normalized()
	var r: float = 0.085 * _slim(LEVELS[k])
	var h: float = LEVELS[k + 1] - LEVELS[k]
	var e0: float = 0.24 / h
	for sx: float in [-1.0, 1.0]:
		b.bar("paint:brace", _p(k, -sx, e0, 0.12, 0.03 * sx), _p(k, sx, 1.0 - e0, 0.12, 0.03 * sx), r, 4 if low else 6)
	# Plates where they cross and where they meet the ribs.
	var r0: float = rad(LEVELS[k])
	var r1: float = rad(LEVELS[k + 1])
	var mid: Vector3 = _p(k, 0, r0 / (r0 + r1))
	var bs := Basis(Vector3.RIGHT, n.cross(Vector3.RIGHT).normalized(), n)
	b.cube("dark_steel", Vector3(0.42, 0.42, 0.1), Transform3D(bs * Basis(Vector3.BACK, PI * 0.25), mid))
	for u: float in [-1.0, 1.0]:
		for v: float in [e0 * 1.5, 1.0 - e0 * 1.5]:
			b.cube("dark_steel", Vector3(0.44, 0.5, 0.05), Transform3D(bs, _p(k, u, v, 0.26)))


## The ring between two bays: a deep channel with a light tie under it.
static func _hoop(b: Geo, k: int) -> void:
	var c: float = cos(deg_to_rad(22.5))
	var s: float = sin(deg_to_rad(22.5))
	var y: float = LEVELS[k]
	var r: float = rad(y)
	var d: float = 0.3 * _slim(y)
	b.cube("paint:main", Vector3(r * s * 2.0 - 0.12, d, 0.2), KitMesh.xf(Vector3(0, y, r * c)))
	b.cube("paint:frame", Vector3(r * s * 2.0 - 0.5, d * 0.5, 0.03), KitMesh.xf(Vector3(0, y, r * c + 0.11)))


## A walkway round the shaft at level k: grating on brackets, with a rail.
static func _walk(b: Geo, k: int, low: bool) -> void:
	var y: float = LEVELS[k] + 0.2
	var r: float = rad(LEVELS[k])
	var out: float = r + 1.0
	b.ring("dark_steel", PackedVector3Array([Vector3(r - 0.55, y - 0.08, 0), Vector3(out, y - 0.08, 0), Vector3(out, y, 0), Vector3(r - 0.55, y, 0)]), 0.0, 360.0, 24 if low else 40)
	b.ring("paint:main", PackedVector3Array([Vector3(out - 0.04, y - 0.2, 0), Vector3(out + 0.05, y - 0.2, 1), Vector3(out + 0.05, y + 0.1, 1), Vector3(out - 0.02, y + 0.1, 1), Vector3(out - 0.02, y, 0)]), 0.0, 360.0, 24 if low else 40)
	var arm := Geo.new(3, b.palette, b.state)
	arm.curve_bar("paint:main", PackedVector4Array([Vector4(r + 0.25, y - 1.15, 0.12, 0.1), Vector4(r + 0.55, y - 0.62, 0.12, 0.14), Vector4(out - 0.05, y - 0.16, 0.12, 0.1)]), 0.0, 0.01)
	arm.cube("dark_steel", Vector3(0.1, 0.12, 1.1), KitMesh.xf(Vector3(0, y - 0.13, r + 0.55)))
	arm.cube("trim:warm", Vector3(0.12, 0.05, 0.2), KitMesh.xf(Vector3(0, y - 0.21, out - 0.24)))
	for i: int in 8:
		b.stamp(arm, Geo.pol(i * FACE + 22.5))
	_arc_rail(b, out - 0.02, y, 0.0, 360.0, 16 if low else 24, 1.0)


## Cables, a riser pipe and their boxes, up the back rib.
static func _services(b: Geo, k0: int, k1: int, low: bool) -> void:
	for c: int in (3 if low else 5):
		var pts := PackedVector3Array()
		for k: int in range(k0, k1 + 1):
			pts.append(Geo.at(180.0 + 22.5, rad(LEVELS[k]) + 0.02, LEVELS[k]) + Geo.at(112.5, 0.24 + 0.075 * c, 0.0))
		b.tube("rubber" if c < 4 else "paint:accent", pts, 0.028 if c < 4 else 0.075, 5)
	for k: int in range(k0, k1):
		for f: float in ([0.3] if low else [0.15, 0.5, 0.85]):
			var y: float = lerpf(LEVELS[k], LEVELS[k + 1], f)
			var t: Transform3D = Geo.pol(202.5) * KitMesh.xf(Vector3(-0.36, y, rad(y) + 0.0))
			b.cube("steel", Vector3(0.5, 0.05, 0.16), t)
		if k % 3 == 1:
			var y: float = LEVELS[k] + 1.3
			b.box("paint:frame", Vector3(0.5, 0.7, 0.26), Geo.pol(202.5) * KitMesh.xf(Vector3(-0.42, y, rad(y) + 0.14)), 0.02)


# --- The winding stair inside, round the lift ---------------------------------------------------------------

const STEP_H: float = 0.22
const STEP_A: float = 17.0
const STAIR_R: Vector2 = Vector2(1.68, 2.42)


static func stair_angle(y: float) -> float:
	return 180.0 + (y - ROOF) / STEP_H * STEP_A


static func _stair_rail(b: Geo, y0: float, y1: float, low: bool) -> void:
	for r: float in [STAIR_R.y, STAIR_R.x]:
		var rail := PackedVector3Array()
		var string := PackedVector3Array()
		var y: float = y0
		while y <= y1:
			rail.append(Geo.at(stair_angle(y), r, y + 0.98))
			string.append(Geo.at(stair_angle(y), r, y - 0.06))
			y += STEP_H * (2.0 if low else 1.5)
		if r == STAIR_R.y:
			b.tube("paint:rail", rail, 0.03, 4)
		b.tube("dark_steel", string, 0.07, 4)


static func stair_steps(y0: float, y1: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var k: int = ceili((y0 - ROOF) / STEP_H - 0.01)
	while ROOF + k * STEP_H < y1:
		var y: float = ROOF + k * STEP_H
		out.append(Geo.pol(stair_angle(y), y))
		k += 1
	return out


static func step_mesh() -> ArrayMesh:
	return KitMesh.cached("night_sun:step", func() -> Resource:
		var b := Geo.new(1, {})
		b.add("dark_steel", Geo.stone(STAIR_R.x, STAIR_R.y, -0.05, 0.0, STEP_A * 0.55, 0.008))
		b.bar("dark_steel", Geo.at(0, STAIR_R.y, 0), Geo.at(0, STAIR_R.y, 1.0), 0.016, 4)
		var m: ArrayMesh = b.commit()
		m.surface_set_material(0, KitMat.for_key("dark_steel", "restored"))
		return m) as ArrayMesh


# --- Bolts ---------------------------------------------------------------------------------------------------

## Bolt heads at the ribs' feet and joints, from level k0 to k1 (one MultiMesh).
static func bolts(k0: int, k1: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in 8:
		var turn: Transform3D = Geo.pol(i * FACE + 22.5)
		for k: int in range(k0, k1 + 1):
			if k == 0:
				for sx: float in [-0.43, 0.43]:
					for sz: float in [-0.44, 0.0, 0.44]:
						out.append(turn * Transform3D(Basis().scaled(Vector3.ONE * 1.6), Vector3(sx, ROOF + 0.1, rad(ROOF) + sz)))
			else:
				var t: Transform3D = turn * _rib_xf(LEVELS[k])
				var w: float = 0.17 * _slim(LEVELS[k])
				for sx: float in [-w, w]:
					for q: int in 2:
						out.append(t * KitMesh.xf(Vector3(sx, (q - 0.5) * 0.42, 0.41), Vector3(90, 0, 0)))
	return out


static func bolt_mesh() -> ArrayMesh:
	return KitMesh.cached("night_sun:bolt", func() -> Resource:
		var b := Geo.new(1, {})
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.05, 0.04, 1), Vector3(0, 0.045, 0)]), 5))
		var m: ArrayMesh = b.commit()
		m.surface_set_material(0, KitMat.for_key("dark_steel", "restored"))
		return m) as ArrayMesh
