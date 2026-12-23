extends RefCounted
## [late] The glider of The Kite Flight (kite_flight.gd): ash spars, two skids, a slatted seat and a sewn sail.
## Its origin is the seat's floor, where Lumi's feet are; it flies towards -Z. The skids are SKID under that.

const Cloth := preload("kite_flight_cloth.gd")

const SKID: float = 0.6
const GAUGE: float = 0.46      # the skids, each side of the middle
const ROOT_X: float = 0.62
const SPAN: float = 3.8        # half
const ASH := "wood:#b98a55"
const DARK := "wood:#7a5636"
const RIBS: int = 5


## The wing's surface: u from root to tip, w from the leading edge back.
static func wing(side: float, u: float, w: float) -> Vector3:
	var chord: float = lerpf(2.35, 0.62, pow(u, 0.9))
	var cell: float = fposmod(u * RIBS, 1.0)
	var cut: float = 0.15 * 4.0 * cell * (1.0 - cell) * w * w
	return Vector3(side * lerpf(ROOT_X, SPAN, u), 0.3 + 0.62 * pow(u, 1.25) + chord * 0.32 * w * (1.0 - w) * (1.45 - 0.9 * w), -0.42 + 1.35 * pow(u, 1.6) + (chord - cut) * w)


## Tail: two fins that lean outwards, one on each boom.
static func fin(side: float, u: float, w: float) -> Vector3:
	return Vector3(side * (0.58 + 0.95 * u), 0.32 + 0.72 * u, 2.75 + 0.5 * u + (1.0 - 0.42 * u) * w)


static func sails(pattern: int, low: bool) -> ArrayMesh:
	var c := Cloth.new()
	var rows: Array[Vector2] = [Vector2(0, 0.24), Vector2(0.24, 0.72), Vector2(0.72, 1.0)]
	var nu: int = 2 if low else 4
	for side: float in [-1.0, 1.0]:
		for i: int in RIBS:
			for r: int in 3:
				var col: Color
				if pattern == 0:  # cream with a coral shoulder and teal tips
					col = Cloth.TEAL if i == RIBS - 1 else (Cloth.CORAL if r == 0 or (i == 1 and r > 0) else Cloth.CREAM)
				else:  # sea blue with a yellow shoulder, one pale panel in each wing and pale tips
					col = Cloth.FOAM if i == RIBS - 1 or (i == 2 and r > 0) else (Cloth.SUN if r == 0 else (Cloth.TEAL if i == 3 or i == 1 else Cloth.NAVY))
				var q: Vector2 = rows[r]
				c.sheet(func(u: float, w: float) -> Vector3: return wing(side, minf((i + u) / RIBS, 0.9999 if i == RIBS - 1 else (i + 0.999) / RIBS), lerpf(q.x, q.y, w)), nu, 3, col, 0.05 if r == 2 else 0.0, i * 0.8)
		var tail: Array = [Cloth.CORAL, Cloth.CREAM] if pattern == 0 else [Cloth.SUN, Cloth.NAVY]
		for r: int in 2:
			c.sheet(func(u: float, w: float) -> Vector3: return fin(side, (r + u) * 0.5, w), 2, 2, tail[1 - r], 0.03, 2.0)
		# A short ribbon from each fin: it shows the wind of the flight.
		var tip: Vector3 = fin(side, 1.0, 0.95)
		c.streamer(tip, Vector3(side * 0.06, 0.02, 1.25), 0.16, tail[0], tail[1], side, 0.35)
	return c.commit()


static func frame(b: KitMesh.Builder, low: bool) -> void:
	var sd: int = 6 if low else 8
	for side: float in [-1.0, 1.0]:
		var gx: float = side * GAUGE
		# The skid, turned up in front.
		b.tube(ASH, PackedVector3Array([Vector3(gx, -SKID + 0.34, -1.12), Vector3(gx, -SKID + 0.13, -0.95), Vector3(gx, -SKID + 0.05, -0.7), Vector3(gx, -SKID + 0.05, 1.7), Vector3(gx, -SKID + 0.12, 1.95)]), 0.05, sd)
		for z: float in [-0.5, 0.55, 1.5]:
			b.tube(DARK, PackedVector3Array([Vector3(gx, -SKID + 0.05, z), Vector3(side * 0.5, -0.05, z)]), 0.034, 6)
		# The boom from the seat to the fin.
		b.tube(ASH, PackedVector3Array([Vector3(side * 0.56, -0.02, -0.62), Vector3(side * 0.56, 0.1, 0.8), Vector3(side * 0.58, 0.3, 2.6), Vector3(side * 0.58, 0.33, 3.8)]), 0.05, sd)
		# Leading edge, a second spar, ribs.
		var le := PackedVector3Array()
		var sp := PackedVector3Array()
		for k: int in 9:
			var u: float = k / 8.0
			le.append(wing(side, u, 0.0))
			sp.append(wing(side, u, 0.55) - Vector3(0, 0.045, 0))
		le.insert(0, Vector3(side * 0.45, 0.2, -0.42))
		b.tube(ASH, le, 0.05, sd)
		b.tube(DARK, sp, 0.034, 6)
		for i: int in RIBS + 1:
			var rib := PackedVector3Array()
			var u: float = clampf(float(i) / RIBS, 0.0005, 0.9995)
			for k: int in 6:
				rib.append(wing(side, u, k / 5.0) - Vector3(0, 0.022, 0))
			b.tube(DARK, rib, 0.02, 5)
		# Struts from the skid to the wing, and a wire.
		b.tube(ASH, PackedVector3Array([Vector3(gx, -SKID + 0.08, -0.35), wing(side, 0.52, 0.02) - Vector3(0, 0.05, 0)]), 0.034, 6)
		b.tube(ASH, PackedVector3Array([Vector3(gx, -SKID + 0.08, 1.0), wing(side, 0.52, 0.55) - Vector3(0, 0.05, 0)]), 0.034, 6)
		b.tube("steel", PackedVector3Array([Vector3(gx, -SKID + 0.1, 0.2), wing(side, 0.97, 0.3)]), 0.01, 4)
		# The fin's own frame.
		b.tube(ASH, PackedVector3Array([fin(side, 0, 0), fin(side, 1, 0)]), 0.03, 6)
		b.tube(DARK, PackedVector3Array([fin(side, 1, 0), fin(side, 1, 1)]), 0.022, 5)
		# The side of the seat: a low padded rail.
		b.tube("paint:#b5402a", PackedVector3Array([Vector3(side * 0.5, 0.1, -0.6), Vector3(side * 0.56, 0.3, -0.35), Vector3(side * 0.56, 0.36, 0.35), Vector3(side * 0.56, 0.3, 0.62)]), 0.065, sd)
	# Cross bars, the slatted floor and the plank he steps in over.
	for z: float in [-0.5, 0.55, 1.5]:
		b.tube(DARK, PackedVector3Array([Vector3(-0.56, -0.07, z), Vector3(0.56, -0.07, z)]), 0.036, 6)
	b.tube(ASH, PackedVector3Array([Vector3(-0.56, 0.02, -0.66), Vector3(0.56, 0.02, -0.66)]), 0.04, 6)
	for k: int in 5:
		b.box("wood:#c79d68", Vector3(0.19, 0.035, 2.1), KitMesh.xf(Vector3((k - 2) * 0.21, -0.02, 0.5)), 0.008)
	# A brass lamp under each wing's shoulder.
	for side: float in [-1.0, 1.0]:
		b.box("paint:#c9973a", Vector3(0.1, 0.09, 0.14), KitMesh.xf(Vector3(side * 0.5, -0.12, -0.62)), 0.02)
		b.box("trim:warm", Vector3(0.07, 0.06, 0.03), KitMesh.xf(Vector3(side * 0.5, -0.12, -0.7)), 0.008)


## Stage 2: a line of light along the leading edges, the wings' tips and the fins.
static func edges(b: KitMesh.Builder) -> void:
	for side: float in [-1.0, 1.0]:
		var p := PackedVector3Array()
		for k: int in 10:
			p.append(wing(side, k / 9.0, 0.0) + Vector3(0, 0.03, -0.035))
		for k: int in range(1, 5):
			p.append(wing(side, 1.0, k / 4.0) + Vector3(side * 0.02, 0.02, 0))
		b.tube("trim:#ffcf8a", p, 0.026, 5)
		var q := PackedVector3Array()
		for k: int in 11:
			q.append(wing(side, clampf(k / 10.0, 0.0, 0.9995), 1.0))
		b.tube("trim:#8fe6ee", q, 0.017, 4)
		b.tube("trim:#ffcf8a", PackedVector3Array([fin(side, 0.05, 0.0) - Vector3(0, 0, 0.03), fin(side, 1.0, 0.0) - Vector3(0, 0, 0.03), fin(side, 1.0, 1.0)]), 0.02, 5)
