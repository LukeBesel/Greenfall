extends RefCounted
## [late] The Winter Wheel's turning part (around the origin; the main file sets it on its spindle): the double
## rim truss, the spokes, the snow star of icicle-glass; and the drives that turn it.

const Geo := preload("winter_wheel_geo.gd")
const Frame := preload("winter_wheel_frame.gd")

const CABINS: int = 18
const STEP: float = 360.0 / CABINS
const R_OUT: float = 23.6
const R_IN: float = 21.3
const R_PIVOT: float = 26.3
const RIM_Z: float = 2.4
const RAIL_R: float = 22.95
const TYRE_R: float = 1.2
const DRIVE_A: float = 18.0            # where the drives stand, in degrees from the bottom

const DARK: String = "paint:#1d242d"
const WEB: String = "paint:#8fa3b5"
const PALE: String = "paint:#c3d0dc"


static func rim(b: Geo, low: bool) -> void:
	var s := Geo.new(5, {}, "restored")
	var segs: int = 4
	var da: float = STEP / segs
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * RIM_Z
		for k: int in segs:
			var a: float = -STEP * 0.5 + k * da
			var mid: Vector3 = Geo.wp(a + da * 0.5, 1.0, 0.0)
			s.beam(DARK, Geo.wp(a - 0.06, R_OUT, z), Geo.wp(a + da + 0.06, R_OUT, z), 0.44, 0.4, mid)
			s.beam(DARK, Geo.wp(a - 0.06, R_IN, z), Geo.wp(a + da + 0.06, R_IN, z), 0.4, 0.34, mid)
			s.beam("paint:#3a444f", Geo.wp(a - 0.03, RAIL_R, z + sz * 0.27), Geo.wp(a + da + 0.03, RAIL_R, z + sz * 0.27), 0.16, 0.5, mid)
			var out: float = R_OUT - 0.15
			var in_: float = R_IN + 0.15
			var up: bool = k % 2 == 0
			s.beam(WEB, Geo.wp(a, in_ if up else out, z), Geo.wp(a + da, out if up else in_, z), 0.2, 0.2, Vector3.BACK)
			s.beam(WEB, Geo.wp(a, in_, z), Geo.wp(a, out, z), 0.16, 0.2, Vector3.BACK)
			if not low:
				s.cube(DARK, Vector3(0.62, 0.42, 0.24), Geo.turn(a) * KitMesh.xf(Vector3(0, R_IN + 0.24, z)))
		# The fork that carries a cabin.
		for t: float in [-2.9, 2.9]:
			s.girder(DARK, Geo.wp(t, R_OUT, z), Geo.wp(0.0, R_PIVOT, z), 0.3, 0.26, Vector3.BACK)
		s.beam(WEB, Geo.wp(0, R_OUT, z), Geo.wp(0, R_PIVOT, z), 0.16, 0.18, Vector3.BACK)
		s.drum(Frame.STEEL, 0.4, minf(z - 0.2, z + 0.2), maxf(z - 0.2, z + 0.2), 12, Geo.wp(0, R_PIVOT, 0))
	# Between the two rims.
	var h: float = STEP * 0.5
	var w: float = RIM_Z
	s.girder(DARK, Geo.wp(-h, R_OUT, -w), Geo.wp(-h, R_OUT, w), 0.3, 0.3, Geo.wp(-h, 1, 0))
	for a: float in [-h, 0.0]:
		var o: Vector3 = Geo.wp(a + h * 0.5, 1, 0)
		s.beam(DARK, Geo.wp(a, R_IN, -w), Geo.wp(a, R_IN, w), 0.26, 0.26, o)
		s.beam(WEB, Geo.wp(a, R_IN, -w), Geo.wp(a + h, R_IN, w), 0.14, 0.14, o)
		s.beam(WEB, Geo.wp(a, R_IN, w), Geo.wp(a + h, R_IN, -w), 0.14, 0.14, o)
	# Spokes: a stout one to every cabin, crossed rods between.
	for sz: float in [-1.0, 1.0]:
		s.bar(PALE, Geo.wp(0, 2.8, sz * 2.75), Geo.wp(0, R_IN, sz * RIM_Z), 0.105, 6)
		s.bar(DARK, Geo.wp(0, 3.0, sz * 2.75), Geo.wp(0, 4.6, sz * 2.72), 0.17, 6)
		s.bar(DARK, Geo.wp(0, R_IN - 1.5, sz * RIM_Z), Geo.wp(0, R_IN - 0.1, sz * RIM_Z), 0.17, 6)
		for q: float in [-1.0, 1.0]:
			s.bar(WEB, Geo.wp(h - q * 38.0, 2.3, sz * 2.6), Geo.wp(h, R_IN, sz * (RIM_Z - 0.1)), 0.05, 4 if low else 5)
	for i: int in CABINS:
		b.stamp(s, Geo.turn(i * STEP))


## Snow on the upper side of the wheel while it stands still.
static func rim_snow(b: Geo) -> void:
	for i: int in range(-11, 12):
		var a: float = i * 5.0 + 2.5
		if absi(i) > 6 and b.rng.randf() < 0.25:
			continue
		for sz: float in [-1.0, 1.0]:
			var k: float = cos(deg_to_rad(a))
			b.drift(Vector3(2.05, 0.1 + 0.26 * k * k, 0.5), Geo.turn(a) * KitMesh.xf(Vector3(0, R_OUT + 0.16, sz * RIM_Z)))
			if absi(i) < 9:
				b.drift(Vector3(1.6, 0.08 + 0.2 * k * k, 0.42), Geo.turn(a) * KitMesh.xf(Vector3(0, R_IN + 0.13, sz * RIM_Z)))


## The snow star: six arms of glass on every third spoke, short icicles between them.
static func star(b: Geo, low: bool) -> void:
	for sz: float in ([1.0] if low else [-1.0, 1.0]):
		var z: float = sz * 2.78
		for i: int in CABINS:
			var a: float = i * STEP
			if i % 3 == 0:
				var t: Transform3D = Geo.turn(a)
				b.crystal(t * Vector3(0, 20.9, z), t * Vector3(0, 13.4, z), 0.42)
				b.crystal(t * Vector3(0, 4.9, z), t * Vector3(0, 12.9, z), 0.36)
				for q: Array in [[7.0, 2.5, 0.24], [10.2, 3.6, 0.3], [13.6, 4.6, 0.34], [17.0, 3.4, 0.3]]:
					for s: float in [-1.0, 1.0]:
						var p := Vector3(s * 0.12, q[0], z)
						b.crystal(t * p, t * (p + Vector3(s * sin(PI / 3.0), cos(PI / 3.0), 0) * float(q[1])), q[2])
			else:
				for j: int in 3:
					var g: float = a + (j - 1) * 4.6
					var ln: float = 3.0 if j == 1 else 1.7
					b.crystal(Geo.wp(g, R_IN - 0.15, z - sz * 0.2), Geo.wp(g, R_IN - ln, z - sz * 0.2), 0.27 if j == 1 else 0.2)
		for i: int in 6:       # a small star round the hub, turned by half a step
			var a2: float = i * 60.0 + 30.0
			b.crystal(Geo.wp(a2, 3.2, z + sz * 0.1), Geo.wp(a2, 6.4, z + sz * 0.1), 0.34)


## The lamps along the other spokes (points of the wheel).
static func lamps(low: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	for sz: float in [-1.0, 1.0]:
		for i: int in CABINS:
			if i % 3 != 0:
				for k: int in (4 if low else 6):
					out.append(Geo.wp(i * STEP, lerpf(5.4, 17.2, k / (3.0 if low else 5.0)), sz * 2.86))
	return out


static func tyre_xf(i: int, spin: float) -> Transform3D:
	var side: float = 1.0 if i % 2 == 0 else -1.0
	@warning_ignore("integer_division")
	var sz: float = 1.0 if (i / 2) % 2 == 0 else -1.0
	var a: float = 180.0 + side * DRIVE_A + (3.2 if i >= 4 else -3.2)
	var c := Vector3(0, Frame.HUB_Y, 0) + Geo.wp(a, RAIL_R, sz * (RIM_Z + 0.35 + TYRE_R))
	return Transform3D(Basis(Vector3.BACK, -deg_to_rad(a - 180.0)) * Basis(Vector3.UP, spin * sz), c)


## A pair of tyres on one hub, so that the pale hub shows between them.
static func tyre(b: Geo) -> void:
	for y: float in [-0.23, 0.23]:
		b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(0.6, y - 0.19, 0), Vector3(TYRE_R - 0.1, y - 0.19, 0), Vector3(TYRE_R, y - 0.1, 0), Vector3(TYRE_R, y + 0.1, 0), Vector3(TYRE_R - 0.1, y + 0.19, 0), Vector3(0.6, y + 0.19, 0)]), 18))
	b.add(PALE, KitMesh.lathe(PackedVector3Array([Vector3(TYRE_R - 0.07, -0.05, 0), Vector3(TYRE_R - 0.07, 0.05, 0)]), 18))
	b.add(Frame.RIG, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.6, -0.36, 1), Vector3(0.62, 0.36, 1), Vector3(0.25, 0.3, 0), Vector3(0.25, 0.55, 1), Vector3(0, 0.55, 0)]), 12))
	for k: int in 5:
		b.cube(DARK, Vector3(0.12, 0.5, 0.12), Geo.pol(k * 72.0) * KitMesh.xf(Vector3(0, 0, 0.42), Vector3(90, 0, 0)))


## Four towers whose tyres press on the rails of the rim, front and back.
static func drives(b: Geo, low: bool) -> void:
	for side: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a: float = 180.0 + side * DRIVE_A
			var c := Vector3(0, Frame.HUB_Y, 0) + Geo.wp(a, RAIL_R, sz * (RIM_Z + 0.35 + TYRE_R))
			var t := Transform3D(Basis(Vector3.BACK, -deg_to_rad(side * DRIVE_A)), c)
			# The cradle: a deck under the tyres, the axles, the gear case and the motors.
			b.box(DARK, Vector3(4.6, 0.3, 2.1), t * KitMesh.xf(Vector3(0, -0.8, sz * 0.25)), 0.05)
			b.box("hazard", Vector3(4.64, 0.2, 0.08), t * KitMesh.xf(Vector3(0, -0.8, sz * 1.33)))
			b.box(Frame.RIG, Vector3(4.0, 0.24, 0.8), t * KitMesh.xf(Vector3(0, 0.68, sz * 0.35)), 0.05)
			b.box(Frame.RIG, Vector3(0.4, 1.5, 0.4), t * KitMesh.xf(Vector3(0, -0.05, sz * 0.8)), 0.05)
			b.drift(Vector3(3.9, 0.18, 0.75), t * KitMesh.xf(Vector3(0, 0.79, sz * 0.35)))
			for s: float in [-1.0, 1.0]:
				b.cyl("paint:#d8e2ea", 0.36, 0.95, t * KitMesh.xf(Vector3(s * 1.28, -1.9, sz * 0.1)), 0.05, 12)
				b.cyl(DARK, 0.27, 0.2, t * KitMesh.xf(Vector3(s * 1.28, -2.07, sz * 0.1)), 0.04, 12)
			# The tower.
			var foot := Vector3(c.x, Frame.TOP, sz * 4.35)
			b.box("stone", Vector3(3.4, 1.0, 2.9), KitMesh.xf(foot + Vector3(0, 0.2, 0)), 0.07)
			var hs: Array[Vector3] = [Vector3(-1.3, 0, -1.05), Vector3(1.3, 0, -1.05), Vector3(1.3, 0, 1.05), Vector3(-1.3, 0, 1.05)]
			var hi: Array[Vector3] = []
			for q: Vector3 in hs:
				var up: Vector3 = t * Vector3(q.x * 1.15, -0.95, sz * 0.2 + q.z * 0.72)
				hi.append(up)
				b.girder(DARK, foot + q + Vector3(0, 0.6, 0), up, 0.34, 0.34, Vector3.BACK)
			for k: int in 4:
				var p0: Vector3 = foot + hs[k] + Vector3(0, 0.7, 0)
				var p1: Vector3 = foot + hs[(k + 1) % 4] + Vector3(0, 0.7, 0)
				var out: Vector3 = Vector3.BACK if k % 2 == 0 else Vector3.RIGHT
				for e: int in 2:
					var k0: float = e * 0.5
					var k1: float = k0 + 0.5
					b.beam(Frame.STEEL, p0.lerp(hi[k], k0), p1.lerp(hi[(k + 1) % 4], k1), 0.15, 0.14, out)
					b.beam(Frame.STEEL, p1.lerp(hi[(k + 1) % 4], k0), p0.lerp(hi[k], k1), 0.15, 0.14, out)
					b.beam(Frame.RIG, p0.lerp(hi[k], k1), p1.lerp(hi[(k + 1) % 4], k1), 0.2, 0.18, out)
			# The switch box at its foot.
			b.box("paint:#d8e2ea", Vector3(0.9, 1.2, 0.5), KitMesh.xf(foot + Vector3(0, 1.45, sz * 1.15)), 0.05)
			b.box("trim:warm", Vector3(0.5, 0.1, 0.05), KitMesh.xf(foot + Vector3(0, 1.8, sz * 1.42)))
			if not low:
				b.drift(Vector3(1.0, 0.14, 0.6), KitMesh.xf(foot + Vector3(0, 2.04, sz * 1.15)))
