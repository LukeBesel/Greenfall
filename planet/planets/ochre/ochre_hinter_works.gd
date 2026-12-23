class_name OchreHinterWorks
extends RefCounted
## [ochre-land] The mine's big works between Ochre's bases, tall enough to show over the near horizon:
## a shaft headframe with its winder house, a walking dragline, an ore bin with its feed conveyor, a
## spoil heap; and the smaller wrecks that keep the roadside from repeating itself: a dragline's
## bucket, a dump body off its truck, an old steam boiler. OchreHinterProps asks for each by kind.
## Same rules as there: +Y up, the front on +Z, `r` is the ruined look.

const RIG: String = "paint:#d99a1c"
const TIN_A: String = "tin:b3a283"
const TIN_B: String = "tin:9c6d53"
const TIN_ROOF: String = "tin:8f9292"
const TIMBER: String = "wood:#7a6044"
const DARK: String = "bone:17130f"


static func build(kind: String, b: KitMesh.Builder, r: bool) -> bool:
	match kind:
		"headframe": _headframe(b, r)
		"dragline": _dragline(b, r)
		"ore_bin": _ore_bin(b, r)
		"spoil": _spoil(b)
		"bucket": _bucket(b, r)
		"dump_body": _dump_body(b, r)
		"boiler": _boiler(b, r)
		_: return false
	return true


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## A round bar without the kit's bevels (these works have a couple of hundred each).
static func _bar(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, radius: float, sides: int = 6) -> void:
	if OchreHinterProps.far:
		b.rod(key, a, c, radius, sides)
	else:
		var l: float = a.distance_to(c)
		b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(radius, 0, 0.4), Vector3(radius, l, 0.4), Vector3(0, l, 0)]), sides), KitMesh.look_y(a, c - a))


## A square lattice from a to c: four chords, a frame at every bay, one diagonal a side.
static func _truss(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, w0: float, w1: float, bays: int, leg: float, brace: float, side: Vector3 = Vector3.RIGHT) -> void:
	var d: Vector3 = (c - a).normalized()
	var u: Vector3 = (side - d * side.dot(d)).normalized()
	var w: Vector3 = d.cross(u)
	var at := func(k: int, t: float) -> Vector3:
		var h: float = lerpf(w0, w1, t) * 0.5
		return a.lerp(c, t) + u * h * (-1.0 if k == 0 or k == 3 else 1.0) + w * h * (-1.0 if k < 2 else 1.0)
	for k: int in 4:
		_bar(b, key, at.call(k, 0.0), at.call(k, 1.0), leg, 6)
	for n: int in bays:
		var t0: float = float(n) / bays
		var t1: float = float(n + 1) / bays
		for k: int in 4:
			var o: int = (k + 1) % 4
			_bar(b, key, at.call(k, t1), at.call(o, t1), brace, 5)
			if (n + k) % 2 == 0:
				_bar(b, key, at.call(k, t0), at.call(o, t1), brace, 5)
			else:
				_bar(b, key, at.call(o, t0), at.call(k, t1), brace, 5)


## A tin wall from a to c, `h` high at a and h1 at c, its foot at a.y. Sheets lap; ruined, a few are gone.
static func tin_wall(b: KitMesh.Builder, a: Vector3, c: Vector3, h: float, h1: float, r: bool, miss: float = 0.1, key: String = TIN_A) -> void:
	var d: Vector3 = c - a
	var n: int = maxi(1, int(round(d.length() / 0.85)))
	var yaw: float = rad_to_deg(atan2(-d.z, d.x))
	for i: int in n:
		var roll: float = b.rng.randf()
		if r and roll < miss:
			continue
		var t: float = (i + 0.5) / n
		var hh: float = lerpf(h, h1, t)
		var k: String = TIN_B if roll > 0.8 else key
		b.box(k, Vector3(d.length() / n + 0.05, hh, 0.035 + 0.012 * (i % 2)), X(a + d * t + Vector3(0, hh * 0.5, 0), Vector3(0, yaw, (roll - 0.9) * 22.0 if r and roll > 0.86 else 0.0)), 0.008)


## A gable roof along Z over a w x l plan, eaves at y, `rise` high.
static func gable(b: KitMesh.Builder, at: Vector3, w: float, l: float, rise: float, r: bool, miss: float = 0.12) -> void:
	var run: float = Vector2(w * 0.5 + 0.3, rise).length()
	var pitch: float = rad_to_deg(atan2(rise, w * 0.5 + 0.3))
	var n: int = maxi(2, int(round(l / 0.9)))
	for sg: float in [-1.0, 1.0]:
		for i: int in n:
			var roll: float = b.rng.randf()
			if r and roll < miss:
				continue
			b.box(TIN_ROOF if roll < 0.8 else TIN_B, Vector3(run, 0.035, l / n + 0.06), X(at + Vector3(sg * (w * 0.5 + 0.3) * 0.5, rise * 0.5 + 0.012 * (i % 2), -l * 0.5 + l * (i + 0.5) / n), Vector3(0, 0, -sg * pitch)), 0.008)
	b.box("dark_steel", Vector3(0.24, 0.07, l + 0.2), X(at + Vector3(0, rise + 0.03, 0)), 0.015)
	for ez: float in [-l * 0.5 + 0.06, l * 0.5 - 0.06]:  # the gable ends, stepped sheets
		for i: int in 4:
			var x: float = (i - 1.5) * w / 4.0
			var h: float = rise * (1.0 - absf(x) / (w * 0.5)) + 0.05
			b.box(TIN_A, Vector3(w / 4.0 + 0.03, h, 0.035), X(at + Vector3(x, h * 0.5 - 0.03, ez)), 0.006)


## A wheel for a hoisting rope, its axle along X.
static func _sheave(b: KitMesh.Builder, t: Transform3D, rad: float, key: String) -> void:
	var lay: Transform3D = t * X(Vector3.ZERO, Vector3(0, 0, 90))
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(rad - 0.16, -0.05, 0.3), Vector3(rad, -0.11, 1), Vector3(rad, -0.07, 1), Vector3(rad - 0.08, 0, 0), Vector3(rad, 0.07, 1), Vector3(rad, 0.11, 1), Vector3(rad - 0.16, 0.05, 0.3), Vector3(rad - 0.16, -0.05, 0.3)]), 12 if OchreHinterProps.far else 26), lay)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		_bar(b, key, t.origin, t * Vector3(0, cos(a) * (rad - 0.12), sin(a) * (rad - 0.12)), 0.045, 5)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.2, 0.3, 0.03, 10), lay * X(Vector3(0, -0.15, 0)))


## The headframe of a shaft, 19 m: a lattice tower over the collar house, two raking legs back to the
## winder house, a deck with two rope wheels under a little roof. Ruined: one wheel lies at the foot,
## its rope slack, and half the tin has gone.
static func _headframe(b: KitMesh.Builder, r: bool) -> void:
	var sh := Vector3(0, 0, 3.4)   # the shaft
	var deck: float = 14.6
	var steel: String = "paint:#8e5a3c" if r else RIG
	for k: int in 4:
		b.box("concrete", Vector3(0.9, 2.4, 0.9), X(sh + Vector3(-1.7 if k % 2 == 0 else 1.7, -0.75, -1.7 if k < 2 else 1.7)), 0.05)
	_truss(b, steel, sh, sh + Vector3(0, deck, 0), 3.4, 2.5, 5, 0.13, 0.06)
	for sx: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(1.0, 2.2, 1.2), X(Vector3(sx * 1.9, -0.65, -3.6)), 0.05)
		_bar(b, steel, Vector3(sx * 1.9, 0.3, -3.6), sh + Vector3(sx * 1.1, deck - 0.2, -1.2), 0.17, 8)
	for t: float in [0.2, 0.4, 0.6, 0.8]:
		var pa: Vector3 = Vector3(1.9, 0.3, -3.6).lerp(sh + Vector3(1.1, deck - 0.2, -1.2), t)
		_bar(b, steel, pa, Vector3(-pa.x, pa.y, pa.z), 0.07, 6)
		var pb: Vector3 = Vector3(1.9, 0.3, -3.6).lerp(sh + Vector3(1.1, deck - 0.2, -1.2), t - 0.2)
		_bar(b, steel, pa, Vector3(-pb.x, pb.y, pb.z), 0.04, 5)
	# The deck, its rail and the wheels.
	b.box("dark_steel", Vector3(3.7, 0.16, 3.9), X(sh + Vector3(0, deck + 0.05, 0)), 0.03)
	for sx: float in [-1.0, 1.0]:
		b.box(steel, Vector3(0.22, 0.4, 4.1), X(sh + Vector3(sx * 1.05, deck + 0.3, 0)), 0.03)
		_bar(b, steel, sh + Vector3(sx * 1.8, deck + 1.1, -1.9), sh + Vector3(sx * 1.8, deck + 1.1, 1.9), 0.035, 5)
		for z: float in [-1.9, -0.6, 0.6, 1.9]:
			_bar(b, steel, sh + Vector3(sx * 1.8, deck, z), sh + Vector3(sx * 1.8, deck + 1.1, z), 0.035, 5)
		for z: float in [-1.5, 1.5]:
			_bar(b, steel, sh + Vector3(sx * 1.5, deck, z), sh + Vector3(sx * 1.5, deck + 3.5, z), 0.07, 6)
	var hub: Vector3 = sh + Vector3(0, deck + 1.75, 0)
	_bar(b, "dark_steel", hub - Vector3(1.3, 0, 0), hub + Vector3(1.3, 0, 0), 0.1, 8)
	for sx: float in [-1.0, 1.0]:
		_bar(b, steel, sh + Vector3(sx * 1.05, deck + 0.4, -0.9), hub + Vector3(sx * 1.05, 0, 0), 0.09, 6)
		_bar(b, steel, sh + Vector3(sx * 1.05, deck + 0.4, 0.9), hub + Vector3(sx * 1.05, 0, 0), 0.09, 6)
	_sheave(b, X(hub + Vector3(-0.5, 0, 0)), 1.5, "paint:#7c4a34" if r else "paint:accent")
	if r:
		_sheave(b, X(Vector3(2.3, 1.15, 0.2), Vector3(0, 24, 27)), 1.5, "paint:#7c4a34")
	else:
		_sheave(b, X(hub + Vector3(0.5, 0, 0)), 1.5, "paint:accent")
	gable(b, sh + Vector3(0, deck + 3.5, 0), 3.4, 3.8, 0.8, r, 0.3)
	# Ropes: over the wheel, back to the winder.
	var drum := Vector3(0, 2.1, -4.6)
	_bar(b, "dark_steel", hub + Vector3(-0.5, 1.4, -0.5), drum + Vector3(-0.5, 0, 0), 0.034, 4)
	_bar(b, "dark_steel", hub + Vector3(-0.5, 0, 1.45), sh + Vector3(-0.5, 3.0, 1.45), 0.034, 4)
	if not r:
		_bar(b, "dark_steel", hub + Vector3(0.5, 1.4, -0.5), drum + Vector3(0.5, 0, 0), 0.034, 4)
	else:
		b.tube("rubber", PackedVector3Array([Vector3(2.2, 2.4, 0.4), Vector3(1.6, 0.5, -0.8), Vector3(1.2, 0.08, -1.9), Vector3(0.5, 0.06, -2.6)]), 0.036, 5)
	# The collar house round the shaft's mouth, open on the front, rails running out of it.
	var w: float = 2.5
	tin_wall(b, sh + Vector3(-w, -0.6, w - 0.4), sh + Vector3(-w, -0.6, -w), 3.8, 3.8, r, 0.2)
	tin_wall(b, sh + Vector3(w, -0.6, -w), sh + Vector3(w, -0.6, w - 0.4), 3.8, 3.8, r, 0.2)
	tin_wall(b, sh + Vector3(-w, -0.6, -w), sh + Vector3(w, -0.6, -w), 3.8, 3.8, r)
	b.box(DARK, Vector3(4.6, 2.9, 0.05), X(sh + Vector3(0, 1.45, -w + 0.3)), 0.0)
	b.box("paint:#d8d2c4", Vector3(2.6, 0.75, 0.05), X(sh + Vector3(0, 3.6, w - 0.35)), 0.01)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(0.6, 0.6), X(sh + Vector3(-0.7, 3.6, w - 0.32)))
	b.decal("warn", Vector2(0.55, 0.55), X(sh + Vector3(0.75, 3.6, w - 0.32)))
	b.box("hazard", Vector3(5.1, 0.24, 0.12), X(sh + Vector3(0, 3.05, w - 0.35)), 0.02)
	for sx: float in [-0.45, 0.45]:
		b.box("steel", Vector3(0.07, 0.1, 3.2), X(sh + Vector3(sx, 0.1, 1.5)), 0.01)
	# The winder house.
	var h0 := Vector3(0, 0, -5.0)
	b.box("concrete", Vector3(4.8, 1.6, 3.8), X(h0 + Vector3(0, -0.6, 0)), 0.05)
	tin_wall(b, h0 + Vector3(-2.2, 0.2, 1.7), h0 + Vector3(2.2, 0.2, 1.7), 2.6, 2.6, r, 0.16)
	tin_wall(b, h0 + Vector3(2.2, 0.2, -1.7), h0 + Vector3(-2.2, 0.2, -1.7), 2.6, 2.6, r)
	tin_wall(b, h0 + Vector3(2.2, 0.2, 1.7), h0 + Vector3(2.2, 0.2, -1.7), 2.6, 2.6, r)
	tin_wall(b, h0 + Vector3(-2.2, 0.2, -1.7), h0 + Vector3(-2.2, 0.2, 1.7), 2.6, 2.6, r)
	b.box(DARK, Vector3(4.2, 2.3, 3.2), X(h0 + Vector3(0, 1.4, 0)), 0.0)
	gable(b, h0 + Vector3(0, 2.8, 0), 4.6, 3.9, 0.95, r)
	b.box("paint:#2f7f7c", Vector3(0.95, 2.0, 0.06), X(h0 + Vector3(2.24, 1.2, 0.4), Vector3(0, 90, 0)), 0.012)


## A walking dragline: a house on a round tub with a shoe at each side, a gantry and a 21 m boom,
## the bucket hanging under its head. Ruined: the boom has sunk, the tin has opened.
static func _dragline(b: KitMesh.Builder, r: bool) -> void:
	var body: String = "paint:#b98a35" if r else RIG
	b.cyl("dark_steel", 2.7, 1.6, X(Vector3(0, -0.9, 0)), 0.08, 22)
	b.cyl("dark_steel", 2.2, 0.35, X(Vector3(0, 0.65, 0)), 0.03, 20)
	for sx: float in [-1.0, 1.0]:  # the walking shoes and the cranks that lift them
		b.box("dark_steel", Vector3(1.15, 1.0, 7.0), X(Vector3(sx * 3.55, -0.08 + (0.0 if r else 0.3), -0.2)), 0.06)
		for z: float in [-2.8, -1.4, 0.0, 1.4, 2.6]:
			b.box("dark_steel", Vector3(1.05, 0.2, 0.16), X(Vector3(sx * 3.55, 0.5 + (0.0 if r else 0.3), z - 0.2)), 0.02)
		b.add(body, KitMesh.bevel_cylinder(0.75, 0.5, 0.05, 14), X(Vector3(sx * 3.05 + 0.25, 1.75, -0.2), Vector3(0, 0, 90)))
		b.box(body, Vector3(0.34, 1.5, 0.6), X(Vector3(sx * 3.4, 1.15, -0.2), Vector3(10, 0, 0)), 0.05)
	# The house: deck, frame, sheets between posts, louvres, a roof with vents.
	b.box(body, Vector3(5.6, 0.4, 9.0), X(Vector3(0, 1.2, -0.7)), 0.05)
	var hx: float = 2.65
	var z0: float = -5.0
	var z1: float = 2.6
	var y0: float = 1.4
	var hh: float = 3.3
	b.box(DARK, Vector3(hx * 2.0 - 0.2, hh - 0.1, z1 - z0 - 0.2), X(Vector3(0, y0 + hh * 0.5, (z0 + z1) * 0.5)), 0.0)
	for sx: float in [-1.0, 1.0]:
		for k: int in 6:
			var z: float = lerpf(z0, z1, k / 5.0)
			b.box(body, Vector3(0.16, hh, 0.16), X(Vector3(sx * hx, y0 + hh * 0.5, z)), 0.02)
			if k == 5:
				continue
			var zm: float = z + (z1 - z0) * 0.1
			if k == 1 or k == 3:  # louvres
				for l: int in 6:
					b.box("dark_steel", Vector3(0.1, 0.2, 1.36), X(Vector3(sx * hx, y0 + 0.75 + l * 0.32, zm), Vector3(0, 0, sx * 32.0)), 0.01)
				b.box(body, Vector3(0.05, 0.6, 1.4), X(Vector3(sx * hx, y0 + 0.3, zm)), 0.01)
				b.box(body, Vector3(0.05, 0.75, 1.4), X(Vector3(sx * hx, y0 + hh - 0.38, zm)), 0.01)
			elif not (r and k == 2 and sx > 0.0):
				b.box(body, Vector3(0.05, hh - 0.1, 1.4), X(Vector3(sx * hx, y0 + hh * 0.5, zm)), 0.01)
				for l: int in 2:
					b.box(body, Vector3(0.1, 0.06, 1.4), X(Vector3(sx * hx, y0 + 1.0 + l * 1.2, zm)), 0.01)
		b.box("dark_steel", Vector3(0.7, 0.07, 8.4), X(Vector3(sx * 3.05, 1.45, -1.0)), 0.01)  # the catwalk
		_bar(b, body, Vector3(sx * 3.35, 2.45, -5.1), Vector3(sx * 3.35, 2.45, 3.1), 0.03, 5)
		for k: int in 6:
			_bar(b, body, Vector3(sx * 3.35, 1.45, -5.1 + k * 1.64), Vector3(sx * 3.35, 2.45, -5.1 + k * 1.64), 0.026, 5)
	for zz: float in [z0, z1]:
		b.box(body, Vector3(hx * 2.0, hh, 0.06), X(Vector3(0, y0 + hh * 0.5, zz)), 0.01)
	b.box("dark_steel", Vector3(hx * 2.0 + 0.4, 0.14, z1 - z0 + 0.4), X(Vector3(0, y0 + hh + 0.07, (z0 + z1) * 0.5)), 0.02)
	for z: float in [-4.0, -2.2]:
		b.box("dark_steel", Vector3(1.6, 0.5, 1.0), X(Vector3(-0.5, y0 + hh + 0.35, z)), 0.06)
	b.cyl("dark_steel", 0.16, 1.7, X(Vector3(1.6, y0 + hh, -3.6), Vector3(0, 0, 7.0 if r else 0.0)), 0.02, 10)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(1.7, 1.7), X(Vector3(0.0, y0 + 1.8, z0 - 0.04), Vector3(0, 180, 0)))
	b.decal("warn", Vector2(0.9, 0.9), X(Vector3(hx + 0.04, y0 + 1.75, 1.85), Vector3(0, 90, 0)))
	# The cab, out at the front corner.
	var cab := Vector3(1.75, 0, 3.7)
	b.box(body, Vector3(1.7, 0.9, 2.0), X(cab + Vector3(0, y0 + 0.45, 0)), 0.04)
	b.box("glass" if r else "windscreen", Vector3(1.6, 1.1, 1.9), X(cab + Vector3(0, y0 + 1.4, 0)), 0.02)
	for sx: float in [-0.8, 0.8]:
		for sz: float in [-0.95, 0.95]:
			b.box(body, Vector3(0.12, 1.2, 0.12), X(cab + Vector3(sx, y0 + 1.45, sz)), 0.015)
	b.box(body, Vector3(1.9, 0.14, 2.3), X(cab + Vector3(0, y0 + 2.05, 0.05)), 0.03)
	# The gantry, the boom and its ropes.
	var g := Vector3(0, 9.4, -0.6)
	for sx: float in [-1.0, 1.0]:
		_bar(b, body, Vector3(sx * 1.9, 4.8, 2.0), g + Vector3(sx * 0.5, 0, 0), 0.13, 7)
		_bar(b, body, Vector3(sx * 1.9, 4.8, -4.4), g + Vector3(sx * 0.5, 0, 0), 0.1, 7)
		_bar(b, body, Vector3(sx * 1.32, 6.7, 0.92), Vector3(sx * 1.32, 6.7, -2.8), 0.06, 6)
	_bar(b, body, Vector3(-1.32, 6.7, 0.92), Vector3(1.32, 6.7, 0.92), 0.06, 6)
	_bar(b, "dark_steel", g - Vector3(0.8, 0, 0), g + Vector3(0.8, 0, 0), 0.2, 9)
	var ang: float = deg_to_rad(24.0 if r else 38.0)
	var foot := Vector3(-0.5, 1.9, 3.2)
	var tip: Vector3 = foot + Vector3(0, sin(ang), cos(ang)) * 21.0
	var knee: Vector3 = foot.lerp(tip, 0.2)
	_truss(b, body, knee, tip, 1.5, 0.75, 8, 0.085, 0.042)
	for sx: float in [-1.0, 1.0]:
		_bar(b, body, foot + Vector3(sx * 0.95, 0, 0), knee + Vector3(sx * 0.75, 0.5, 0), 0.1, 6)
		_bar(b, body, foot + Vector3(sx * 0.95, 0, 0), knee + Vector3(sx * 0.75, -0.5, 0.2), 0.1, 6)
		_bar(b, "dark_steel", g + Vector3(sx * 0.5, 0.1, 0), tip + Vector3(sx * 0.3, 0.4, 0), 0.036, 4)
		_bar(b, "dark_steel", g + Vector3(sx * 0.35, 0.1, 0), foot.lerp(tip, 0.6) + Vector3(sx * 0.4, 0.5, 0), 0.036, 4)
	_sheave(b, X(tip + Vector3(0, 0.1, 0.3)), 0.7, "dark_steel")
	var hang: Vector3 = tip + Vector3(0, -4.4 if not r else -3.6, 0.9)
	_bar(b, "dark_steel", tip + Vector3(0, 0, 0.9), hang + Vector3(0, 1.9, 0), 0.034, 4)
	_bar(b, "dark_steel", hang + Vector3(0, 0.3, -1.2), foot + Vector3(0, 0.6, 0.6), 0.034, 4)
	_scoop(b, X(hang, Vector3(12, 0, 5.0 if r else 0.0)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3.ZERO), r)
	if r:
		OchreHinterProps._drift(b, Vector3(-3.4, 0, -1.6), Vector3(3.6, 1.3, 7.0), 0, 8)
		OchreHinterProps._drift(b, Vector3(1.5, 0, -4.8), Vector3(7.0, 1.0, 3.6), 0, 9)


## A dragline's bucket (mouth to +Z), its arch, its teeth, the chains on its hoist. Origin at its floor's middle.
static func _scoop(b: KitMesh.Builder, t: Transform3D, r: bool) -> void:
	var col: String = "paint:#8a5a3a" if r else "paint:#b9862a"
	b.box(col, Vector3(3.1, 0.14, 3.3), t * X(Vector3(0, 0.1, 0)), 0.03)
	for k: int in 4:  # the back, curved
		var a: float = k * 24.0
		b.box(col, Vector3(3.1, 0.62, 0.13), t * X(Vector3(0, 0.3 + k * 0.52 - k * k * 0.02, -1.72 - sin(deg_to_rad(a)) * 0.24 + k * k * 0.05), Vector3(-34.0 + a, 0, 0)), 0.03)
	for sx: float in [-1.0, 1.0]:
		b.box(col, Vector3(0.13, 1.95, 2.9), t * X(Vector3(sx * 1.52, 1.05, -0.3)), 0.03)
		b.box(col, Vector3(0.15, 1.3, 0.9), t * X(Vector3(sx * 1.52, 0.72, 1.35), Vector3(24, 0, 0)), 0.03)
		b.box("dark_steel", Vector3(0.2, 0.22, 3.0), t * X(Vector3(sx * 1.53, 2.0, -0.25)), 0.03)  # the lip
		for z: float in [-1.1, -0.2, 0.7]:
			b.box(col, Vector3(0.12, 1.5, 0.12), t * X(Vector3(sx * 1.62, 1.0, z)), 0.02)
		b.box(col, Vector3(0.24, 0.95, 0.4), t * X(Vector3(sx * 1.42, 2.45, 0.85), Vector3(0, 0, sx * 16.0)), 0.04)
	b.box(col, Vector3(2.7, 0.3, 0.42), t * X(Vector3(0, 2.86, 0.85)), 0.06)  # the arch
	b.box("dark_steel", Vector3(3.2, 0.2, 0.36), t * X(Vector3(0, 0.12, 1.75)), 0.03)
	for k: int in 5:
		if r and k == 3:
			continue
		b.box("steel", Vector3(0.24, 0.17, 0.75), t * X(Vector3(-1.24 + 0.62 * k, 0.16, 2.15), Vector3(-7, 0, 0)), 0.035)
	_bar(b, "dark_steel", t * Vector3(-1.55, 1.9, -0.6), t * Vector3(-0.4, 3.2 if not r else 2.2, -0.3), 0.05, 5)
	_bar(b, "dark_steel", t * Vector3(1.55, 1.9, -0.6), t * Vector3(0.4, 3.2 if not r else 2.2, -0.3), 0.05, 5)


static func _bucket(b: KitMesh.Builder, r: bool) -> void:
	_scoop(b, X(Vector3(0, -0.18 if r else 0.0, 0), Vector3(-7.0 if r else 0.0, 0, 5.0 if r else 0.0)), r)
	b.tube("dark_steel", PackedVector3Array([Vector3(1.1, 0.6, 2.2), Vector3(1.3, 0.12, 2.8), Vector3(0.6, 0.08, 3.2), Vector3(-0.4, 0.08, 3.0), Vector3(-1.2, 0.1, 2.7)]), 0.07, 6)
	OchreHinterProps._drift(b, Vector3(0.2, 0.1 if r else 0.0, -0.4), Vector3(2.6, 1.0 if r else 0.5, 2.6), 0, 8)
	if r:
		OchreHinterProps._drift(b, Vector3(-1.4, 0, -1.4), Vector3(3.8, 0.8, 3.2), 20, 9)


## The dump body of a haul truck, set down without its truck: a V floor, high sides with ribs, the
## canopy that shaded the cab.
static func _dump_body(b: KitMesh.Builder, r: bool) -> void:
	var col: String = "paint:#c08c34" if r else RIG
	var t: Transform3D = X(Vector3(0, 0.55 if not r else 0.35, 0), Vector3(-4.0 if r else 0.0, 0, 9.0 if r else 0.0))
	for sx: float in [-1.0, 1.0]:
		b.box(col, Vector3(2.0, 0.14, 5.6), t * X(Vector3(sx * 0.95, 0.42, -0.4), Vector3(0, 0, sx * 14.0)), 0.03)
		b.box(col, Vector3(0.14, 1.75, 5.7), t * X(Vector3(sx * 2.05, 1.45, -0.4), Vector3(0, 0, -sx * 9.0)), 0.03)
		b.box(col, Vector3(0.3, 0.2, 5.8), t * X(Vector3(sx * 2.24, 2.34, -0.4)), 0.04)
		for z: float in [-2.8, -1.7, -0.6, 0.5, 1.6]:
			b.box(col, Vector3(0.18, 1.7, 0.2), t * X(Vector3(sx * 2.19, 1.4, z), Vector3(0, 0, -sx * 9.0)), 0.03)
			b.box(col, Vector3(1.9, 0.22, 0.2), t * X(Vector3(sx * 0.95, 0.26, z), Vector3(0, 0, sx * 14.0)), 0.03)
		b.box(TIMBER, Vector3(0.35, 0.55, 0.5), X(Vector3(sx * 0.8, 0.22, -2.0)), 0.03)
		b.box(TIMBER, Vector3(0.35, 0.55, 0.5), X(Vector3(sx * 0.8, 0.22, 1.4)), 0.03)
	b.box(col, Vector3(4.2, 1.9, 0.14), t * X(Vector3(0, 1.5, 2.5), Vector3(18, 0, 0)), 0.03)  # the headboard
	b.box(col, Vector3(4.6, 0.14, 1.9), t * X(Vector3(0, 2.5, 3.6), Vector3(-6, 0, 0)), 0.03)     # the canopy
	for x: float in [-1.7, 0.0, 1.7]:
		b.box(col, Vector3(0.16, 0.2, 1.9), t * X(Vector3(x, 2.62, 3.6), Vector3(-6, 0, 0)), 0.03)
	b.box("hazard", Vector3(4.5, 0.2, 0.08), t * X(Vector3(0, 2.6, 4.56)), 0.02)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(1.0, 1.0), t * X(Vector3(2.32, 1.5, 1.05), Vector3(0, 90, 0)))
	OchreHinterProps._drift(b, Vector3(0.1, 0.55, -0.9), Vector3(3.0, 0.9 if r else 0.35, 4.4), 0, 9)
	if r:
		OchreHinterProps._drift(b, Vector3(2.0, 0, -0.6), Vector3(2.6, 1.0, 6.0), 0, 8)


## A steam boiler that ran the first winder: riveted rings on two stone saddles, a smokebox with its
## door, a stack, a dome, a gauge.
static func _boiler(b: KitMesh.Builder, r: bool) -> void:
	var col: String = "paint:#5b4a40" if r else "paint:#44504e"
	var lay: Transform3D = X(Vector3(0, 1.62, -2.7), Vector3(90, 0, 2.0))
	b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.95, 0, 0), Vector3(1.05, 0.08, 1), Vector3(1.05, 4.3, 0), Vector3(1.12, 4.3, 1), Vector3(1.12, 5.3, 1), Vector3(1.0, 5.42, 1), Vector3(0, 5.42, 0)]), 10 if OchreHinterProps.far else 26), lay)
	for y: float in [0.3, 1.3, 2.3, 3.3, 4.2]:
		b.add(col, KitMesh.bevel_cylinder(1.09, 0.14, 0.02, 10 if OchreHinterProps.far else 26), lay * X(Vector3(0, y, 0)))
		if OchreHinterProps.far:
			continue
		for k: int in 18:
			var a: float = TAU * k / 18.0
			b.add(col, KitMesh.bolt(0.03, 0.03), lay * Transform3D(KitMesh.look_y(Vector3.ZERO, Vector3(cos(a), 0, sin(a))).basis, Vector3(cos(a) * 1.085, y + 0.07, sin(a) * 1.085)))
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.8, 0, 1), Vector3(0.8, 0.07, 1), Vector3(0.3, 0.16, 0), Vector3(0, 0.17, 0)]), 20), X(Vector3(0.35 if r else 0.0, 1.6, 2.74), Vector3(90, 34.0 if r else 0.0, 0)))
	b.cyl(col, 0.36, 0.7, X(Vector3(0, 2.5, -0.6)), 0.12, 16)
	if r:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 0), Vector3(0.24, 2.3, 0), Vector3(0.34, 2.4, 1), Vector3(0.3, 2.6, 1), Vector3(0.2, 2.5, 0)]), 14), X(Vector3(1.7, 0.2, 1.6), Vector3(84, 24, 0)))
		b.cyl("dark_steel", 0.27, 0.5, X(Vector3(0, 2.6, 2.1)), 0.03, 14)
	else:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 0), Vector3(0.24, 2.3, 0), Vector3(0.34, 2.4, 1), Vector3(0.3, 2.6, 1), Vector3(0.2, 2.5, 0)]), 14), X(Vector3(0, 2.6, 2.1)))
	_bar(b, "steel", Vector3(-1.02, 2.0, -1.8), Vector3(-1.02, 2.0, 1.8), 0.04, 6)
	b.cyl("paint:#d8d2c4", 0.17, 0.06, X(Vector3(0.45, 2.15, -2.74), Vector3(-90, 0, 0)), 0.01, 12)
	for z: float in [-1.7, 1.5]:
		b.box("concrete", Vector3(2.0, 1.4, 0.7), X(Vector3(0, 0.0, z)), 0.05)
	if r:
		OchreHinterProps._drift(b, Vector3(-1.0, 0, -0.5), Vector3(3.0, 1.0, 5.4), 0, 8)


## A loading bin, 13 m: a tin hopper over a steel frame the trucks backed under, fed by a conveyor
## from behind, a stair up one leg.
static func _ore_bin(b: KitMesh.Builder, r: bool) -> void:
	var c := Vector3(0, 0, 3.6)
	var steel: String = "paint:#8e5a3c" if r else RIG
	var y0: float = 5.6
	var y1: float = 9.6
	for k: int in 4:
		var p: Vector3 = c + Vector3(-2.2 if k % 2 == 0 else 2.2, 0, -2.2 if k < 2 else 2.2)
		b.box("concrete", Vector3(0.9, 2.2, 0.9), X(p + Vector3(0, -0.7, 0)), 0.05)
		b.box(steel, Vector3(0.3, y1 - 0.3, 0.3), X(p + Vector3(0, y1 * 0.5 + 0.15, 0)), 0.04)
		var q: Vector3 = c + [Vector3(2.2, 0, -2.2), Vector3(2.2, 0, 2.2), Vector3(-2.2, 0, -2.2), Vector3(-2.2, 0, 2.2)][k]
		b.box(steel, Vector3(0.24, 0.3, 0.24) + (q - p).abs() * 1.0, X((p + q) * 0.5 + Vector3(0, y0 - 0.15, 0)), 0.03)
		_bar(b, steel, p + Vector3(0, 3.6, 0), p.lerp(q, 0.3) + Vector3(0, y0 - 0.3, 0), 0.07, 6)
		if k != 3 and k != 1:
			_bar(b, steel, p + Vector3(0, 0.6, 0), Vector3(p.x, y0 - 0.4, c.z + (2.2 if k < 2 else -2.2)), 0.05, 6)
	for k: int in 4:  # the funnel: four leaning plates
		var a: float = k * 90.0
		b.box("rusty" if r else "paint:#8a8f90", Vector3(3.2, 2.5, 0.07), X(c, Vector3(0, a, 0)) * X(Vector3(0, y0 - 0.95, 1.42), Vector3(38, 0, 0)), 0.01)
	b.box("dark_steel", Vector3(1.4, 0.8, 1.4), X(c + Vector3(0, 3.45, 0)), 0.05)
	b.box(steel, Vector3(1.6, 0.16, 1.9), X(c + Vector3(0, 3.0, 0.35 if r else 0.0), Vector3(6.0 if r else 0.0, 0, 0)), 0.02)
	b.box(DARK, Vector3(4.4, y1 - y0 - 0.1, 4.4), X(c + Vector3(0, (y0 + y1) * 0.5, 0)), 0.0)
	var w: float = 2.42
	for side: Array in [[Vector3(-w, y0, w), Vector3(w, y0, w)], [Vector3(w, y0, w), Vector3(w, y0, -w)], [Vector3(w, y0, -w), Vector3(-w, y0, -w)], [Vector3(-w, y0, -w), Vector3(-w, y0, w)]]:
		tin_wall(b, c + side[0], c + side[1], y1 - y0, y1 - y0, r, 0.14)
		for y: float in [0.25, 2.0, 3.8]:
			_bar(b, steel, c + side[0] * 1.02 + Vector3(0, y, 0), c + side[1] * 1.02 + Vector3(0, y, 0), 0.07, 6)
	gable(b, c + Vector3(0, y1, 0), 5.0, 5.2, 1.5, r, 0.2)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(2.0, 2.0), X(c + Vector3(0, 7.7, w + 0.14)))
	b.box("hazard", Vector3(4.6, 0.3, 0.1), X(c + Vector3(0, y0 - 0.15, 2.4)), 0.02)
	KitProps.ladder(b, X(c + Vector3(2.62, 0, 0.9), Vector3(0, 90, 0)), y1 - 0.4, "dark_steel")
	# The feed: a trussed gallery from the ground up into the gable, one trestle on the way.
	var lo := Vector3(0, 0.7, -6.9)
	var hi: Vector3 = c + Vector3(0, y1 + 0.5, -2.3)
	_truss(b, steel, lo, hi, 1.5, 1.5, 7, 0.075, 0.042)
	var pitch: float = rad_to_deg(atan2(hi.y - lo.y, hi.z - lo.z))
	b.box("rubber", Vector3(1.05, 0.05, lo.distance_to(hi) * (0.62 if r else 1.0)), X(lo.lerp(hi, 0.31 if r else 0.5) + Vector3(0, -0.45, 0), Vector3(-pitch, 0, 0)), 0.01)
	var n: int = 9
	for k: int in n:
		var roll: float = b.rng.randf()
		if r and roll < 0.35:
			continue
		b.box(TIN_ROOF if k % 3 else TIN_B, Vector3(1.8, 0.035, lo.distance_to(hi) / n + 0.05), X(lo.lerp(hi, (k + 0.5) / n) + Vector3(0, 0.92, 0), Vector3(-pitch, 0, 0)), 0.008)
	var mid: Vector3 = lo.lerp(hi, 0.52)
	for sx: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(0.7, 1.8, 0.7), X(Vector3(sx * 1.35, -0.6, mid.z)), 0.04)
		_bar(b, steel, Vector3(sx * 1.35, 0.2, mid.z), Vector3(sx * 0.75, mid.y - 0.7, mid.z), 0.1, 6)
		_bar(b, steel, Vector3(sx * 1.2, 1.5, mid.z), Vector3(-sx * 0.95, mid.y - 1.6, mid.z), 0.04, 5)
	OchreHinterProps._drift(b, Vector3(0.2, 0, -6.6), Vector3(3.6, 0.9, 3.0), 0, 8)
	OchreHinterProps._drift(b, Vector3(0.3, 0, 3.6), Vector3(3.4, 1.3, 3.0), 0, 9)


## Waste rock tipped in one place for years: a long heap with a flat crest, stones down its sides.
static func _spoil(b: KitMesh.Builder) -> void:
	var far: bool = OchreHinterProps.far
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 1.0
	for m: Array in [[Vector3(-1.5, 0, 0.3), 5.7, 4.1, 1.08], [Vector3(2.9, 0, -0.9), 4.4, 2.8, 1.0]]:
		var pts: Array[PackedVector3Array] = []
		var sides: int = 10 if far else 40
		var rings: int = 4 if far else 9
		var h: float = m[2]
		for k: int in rings:
			var t: float = float(k) / (rings - 1)
			var row := PackedVector3Array()
			for j: int in sides:
				var a: float = TAU * j / sides
				var rad: float = lerpf(float(m[1]) * 1.12, float(m[1]) * 0.2, pow(t, 0.74)) * (1.0 + 0.15 * nz.get_noise_2d(cos(a) * 1.5 + h, sin(a) * 1.5) + 0.05 * nz.get_noise_3d(cos(a) * 2.6, t * 2.0, sin(a) * 2.6))
				if not far:  # rain has cut gullies down it, deepest half way
					rad *= 1.0 - 0.17 * sin(PI * clampf(t * 1.1, 0.0, 1.0)) * smoothstep(0.1, 0.6, absf(nz.get_noise_2d(a * 3.1 + h * 5.0, t * 0.7)) * 2.0)
				row.append((m[0] as Vector3) + Vector3(cos(a) * rad * float(m[3]), lerpf(-1.8, h, t), sin(a) * rad))
			pts.append(row)
		b.add("spoil", OchreHinterRocks._skin(pts, (m[0] as Vector3) + Vector3(0, h + 0.25, 0), -1.0), Transform3D.IDENTITY, 0.5, 0.6)
	OchreHinterRocks._scatter(b, 131, 22, 4.9, 6.2, 0.2, 0.75)
