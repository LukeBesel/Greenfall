extends RefCounted
## [late] The Winter Wheel's stage 3: a round closed cabin (its pivot at the origin) and the two boarding decks.

const Geo := preload("winter_wheel_geo.gd")
const Frame := preload("winter_wheel_frame.gd")

const DECK_Y: float = 2.6
const DECK := Vector3(5.4, 2.45, 6.2)     # half width, near edge, far edge
const RUN: float = 2.8                    # the stairs' length
const TINT: String = "paint:#ff00ff"      # takes the cabin's own colour
const TRIM: String = "paint:#e4ebf0"
const DARK: String = "paint:#262d36"
const COLOURS: PackedStringArray = ["#c4481a", "#e9e2d2", "#1f5f7d"]


static func cabin(b: Geo, low: bool) -> void:
	var n: int = 12 if low else 18
	b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, -2.75, 0), Vector3(0.95, -2.72, 0), Vector3(1.45, -2.55, 0), Vector3(1.72, -2.36, 1)]), n))
	b.add(TINT, KitMesh.lathe(PackedVector3Array([Vector3(1.72, -2.36, 1), Vector3(1.86, -2.12, 0), Vector3(1.95, -1.8, 0), Vector3(1.97, -1.5, 0)]), n))
	b.add(TRIM, KitMesh.lathe(PackedVector3Array([Vector3(1.97, -1.52, 0), Vector3(2.04, -1.5, 1), Vector3(2.04, -1.4, 1), Vector3(1.93, -1.37, 0)]), n))
	b.add("window", KitMesh.lathe(PackedVector3Array([Vector3(1.93, -1.38, 0), Vector3(1.9, -0.7, 0), Vector3(1.83, -0.02, 0)]), n))
	b.add(TRIM, KitMesh.lathe(PackedVector3Array([Vector3(1.84, -0.05, 0), Vector3(1.97, -0.02, 1), Vector3(1.99, 0.12, 1), Vector3(1.86, 0.17, 0)]), n))
	b.add(TINT, KitMesh.lathe(PackedVector3Array([Vector3(1.88, 0.15, 0), Vector3(1.68, 0.42, 0), Vector3(1.3, 0.68, 0), Vector3(0.7, 0.88, 0), Vector3(0.3, 0.93, 0)]), n))
	b.add("snow", KitMesh.lathe(PackedVector3Array([Vector3(1.6, 0.46, 0), Vector3(1.57, 0.62, 0), Vector3(1.25, 0.86, 0), Vector3(0.7, 1.04, 0), Vector3(0, 1.1, 0)]), n))
	b.cyl(DARK, 0.16, 0.42, KitMesh.xf(Vector3(0, 0.95, 0)), 0.03, 8)
	for k: int in 12:     # window posts
		var a: float = k * 30.0 + 15.0
		b.beam(TRIM, Geo.at(a, 1.95, -1.4), Geo.at(a, 1.86, 0.0), 0.1, 0.1, Geo.at(a, 1.0, 0.0))
	for sz: float in [0.0, 180.0]:   # a door to either deck, and the pin above it
		var t: Transform3D = Geo.pol(sz)
		b.add("window", Geo._ring(PackedVector3Array([Vector3(1.99, -2.0, 0), Vector3(2.0, -1.42, 0)]), -18.0, 18.0, 4, false), t)
		for s: float in [-1.0, 1.0]:
			b.beam(TRIM, t * Geo.at(s * 20.0, 1.97, -2.3), t * Geo.at(s * 20.0, 1.9, 0.0), 0.13, 0.16, t.basis * Geo.at(s * 20.0, 1.0, 0.0))
			b.beam(DARK, t * Geo.at(s * 5.0, 2.05, -1.55), t * Geo.at(s * 5.0, 2.0, -0.75), 0.05, 0.08, t.basis * Vector3.BACK)
		b.beam(TRIM, t * Geo.at(0.0, 1.98, -2.0), t * Geo.at(0.0, 1.89, 0.0), 0.08, 0.12, t.basis * Vector3.BACK)
		b.box(TRIM, Vector3(1.44, 0.16, 0.2), t * KitMesh.xf(Vector3(0, -2.08, 1.9)), 0.03)
		b.box(DARK, Vector3(0.8, 0.5, 0.36), t * KitMesh.xf(Vector3(0, 0.02, 1.95)), 0.05)
		b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 0), Vector3(0.2, 0.75, 0)]), 10), t * KitMesh.xf(Vector3(0, 0, 1.9), Vector3(90, 0, 0)))


static func decks(b: Geo, low: bool) -> void:
	for sz: float in [-1.0, 1.0]:
		var t: Transform3D = Geo.pol(0.0 if sz > 0.0 else 180.0)
		_deck(b, t, sz > 0.0, low)


static func _deck(b: Geo, t: Transform3D, front: bool, low: bool) -> void:
	var y: float = DECK_Y
	var d: float = DECK.z - DECK.y
	var zc: float = (DECK.y + DECK.z) * 0.5
	b.box("stone", Vector3(DECK.x * 2.0 - 0.5, 1.4, d - 0.4), t * KitMesh.xf(Vector3(0, Frame.TOP + 0.6, zc)), 0.06)
	b.box(DARK, Vector3(DECK.x * 2.0, 0.26, d), t * KitMesh.xf(Vector3(0, y - 0.19, zc)), 0.04)
	var n: int = 9
	for k: int in n:    # planks
		b.cube("wood:#8a6a4c", Vector3(DECK.x * 2.0 - 0.04, 0.07, d / n - 0.02), t * KitMesh.xf(Vector3(0, y - 0.035, DECK.y + (k + 0.5) * d / n)))
	b.box("hazard", Vector3(DECK.x * 2.0, 0.09, 0.22), t * KitMesh.xf(Vector3(0, y - 0.03, DECK.y + 0.1)))
	b.box(DARK, Vector3(2.4, 0.08, 0.4), t * KitMesh.xf(Vector3(0, y - 0.04, DECK.y - 0.15)))
	# Stairs down to the plaza, with walls to lean on.
	var steps: int = 8
	for k: int in steps:
		var h: float = (y - Frame.TOP) * (steps - k) / (steps + 0.0)
		b.box("stone", Vector3(4.0, h + 0.3, RUN / steps + 0.03), t * KitMesh.xf(Vector3(0, Frame.TOP - 0.3 + (h + 0.3) * 0.5 - (y - Frame.TOP) / steps, DECK.z + (k + 0.5) * RUN / steps)), 0.03)
	for s: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(s * 2.15, y, DECK.z)
		var foot: Vector3 = Vector3(s * 2.15, Frame.TOP, DECK.z + RUN)
		_rail(b, t, top, foot, 3)
		_rail(b, t, Vector3(s * 2.15, y, DECK.z - 0.08), Vector3(s * (DECK.x - 0.08), y, DECK.z - 0.08), 3)
		_rail(b, t, Vector3(s * (DECK.x - 0.08), y, DECK.z - 0.08), Vector3(s * (DECK.x - 0.08), y, DECK.y + 0.1), 3)
		_rail(b, t, Vector3(s * 1.9, y, DECK.y + 0.1), Vector3(s * (DECK.x - 0.08), y, DECK.y + 0.1), 3)
		# A lamp on a post at each side of the way in.
		var p: Vector3 = Vector3(s * 2.15, y, DECK.z - 0.08)
		b.bar(DARK, t * p, t * (p + Vector3(0, 2.6, 0)), 0.075, 6)
		lantern(b, t * KitMesh.xf(p + Vector3(0, 2.55, 0)), 0.85, low)
	if front:
		_hut(b, KitMesh.xf(Vector3(4.15, y, 4.9)), low)


static func _rail(b: Geo, t: Transform3D, a: Vector3, c: Vector3, n: int) -> void:
	for h: float in [0.38, 0.72, 1.06]:
		b.beam(Frame.RIG if h > 1.0 else Frame.STEEL, t * (a + Vector3(0, h, 0)), t * (c + Vector3(0, h, 0)), 0.09 if h > 1.0 else 0.05, 0.09 if h > 1.0 else 0.05, Vector3.UP)
	for k: int in n + 1:
		var p: Vector3 = a.lerp(c, float(k) / n)
		b.beam(Frame.STEEL, t * p, t * (p + Vector3(0, 1.06, 0)), 0.08, 0.08, Vector3.BACK)


## The wheel keeper's hut, a window to every side.
static func _hut(b: Geo, t: Transform3D, _low: bool) -> void:
	b.box("paint:#c4481a", Vector3(1.9, 0.95, 1.7), t * KitMesh.xf(Vector3(0, 0.5, 0)), 0.05)
	b.box(TRIM, Vector3(2.0, 0.1, 1.8), t * KitMesh.xf(Vector3(0, 1.0, 0)), 0.02)
	b.box("lit", Vector3(1.74, 0.95, 1.54), t * KitMesh.xf(Vector3(0, 1.5, 0)), 0.02)
	for x: float in [-0.87, 0.87]:
		for z: float in [-0.77, 0.77]:
			b.box(TRIM, Vector3(0.14, 1.1, 0.14), t * KitMesh.xf(Vector3(x, 1.5, z)), 0.02)
	b.box(TRIM, Vector3(0.08, 0.95, 1.62), t * KitMesh.xf(Vector3(0, 1.5, 0)))
	b.box(DARK, Vector3(2.3, 0.18, 2.1), t * KitMesh.xf(Vector3(0, 2.08, 0)), 0.04)
	b.drift(Vector3(2.25, 0.34, 2.05), t * KitMesh.xf(Vector3(0, 2.14, 0)))
	b.bar(DARK, t * Vector3(0.6, 2.1, -0.5), t * Vector3(0.6, 2.95, -0.5), 0.09, 8)
	b.bar(DARK, t * Vector3(0.6, 2.9, -0.5), t * Vector3(0.6, 3.02, -0.5), 0.14, 8)


## A six-sided lantern with a snowy hat; t is its foot.
static func lantern(b: Geo, t: Transform3D, k: float, low: bool) -> void:
	b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.08, 0, 0), Vector3(0.24, 0.08, 1), Vector3(0.24, 0.14, 1), Vector3(0, 0.14, 0)]), 6), t.scaled_local(Vector3.ONE * k))
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0.14, 0), Vector3(0.24, 0.62, 0)]), 6), t.scaled_local(Vector3.ONE * k))
	b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.6, 0), Vector3(0.36, 0.62, 1), Vector3(0.34, 0.68, 1), Vector3(0.1, 0.88, 0), Vector3(0, 0.9, 0)]), 6), t.scaled_local(Vector3.ONE * k))
	if not low:
		b.add("snow", KitMesh.lathe(PackedVector3Array([Vector3(0.35, 0.67, 0), Vector3(0.33, 0.76, 0), Vector3(0.16, 0.93, 0), Vector3(0, 0.98, 0)]), 8), t.scaled_local(Vector3.ONE * k))
		for q: int in 6:
			var a: float = q * 60.0 + 90.0
			b.beam(DARK, t * (Geo.at(a, 0.18, 0.14) * k), t * (Geo.at(a, 0.25, 0.62) * k), 0.035, 0.035, t.basis * Geo.at(a, 1.0, 0.0))
