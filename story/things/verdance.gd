extends RefCounted
## Nell's things on Verdance and the night ferry's kit: small models built from plain shapes in the game's palette. The
## origin is on the ground, the front faces +z.
## They are drawn in units of 10 cm and scaled down at the root: the worn paint's chips and the
## textures are then as small as they should be on a thing you hold. The mesh helpers at the end are
## used by trinkets_a.gd too.

const TP := preload("res://story/treasure_props.gd")

const CREAM := Color(0.80, 0.76, 0.67)
const INK := Color(0.13, 0.12, 0.12)
const STEEL := Color(0.62, 0.63, 0.63)
const HIDE := Color(0.27, 0.17, 0.10)

static var _skins: Dictionary = {}
static var _maps: Dictionary = {}


## Builds `kind` into `b`. False if it is not made here.
static func build(kind: String, b: Node3D) -> bool:
	match kind:
		"tin_rocket": _tin_rocket(tenth(b))
		"seed_tin": _seed_tin(tenth(b))
		"work_whistle": _work_whistle(tenth(b))
		"hand_radio": _hand_radio(tenth(b))
		"ride_token": _ride_token(tenth(b))
		"harmonica": _harmonica(tenth(b))
		_: return false
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	match kind:
		"tin_rocket": return 0.5
		"hand_radio": return 0.42
		"seed_tin": return 0.2
		"ride_token": return 0.16
		"work_whistle": return 0.1
		"harmonica": return 0.08
	return 0.0


## A wind-up tin rocket on three fins. Three marks by the key: wind it three times. The tape round
## its waist is from the fourth.
static func _tin_rocket(g: Node3D) -> void:
	var white: Material = paint(TP.WHITE.darkened(0.08), 0.60, 0.45, 11.0)
	var dark: Material = paint(TP.GRAPHITE, 0.62, 0.15, 5.0)
	var orange: Material = paint(TP.ORANGE.darkened(0.12), 0.60, 0.3, 8.0)
	var brass: Material = metal(TP.BRASS, 0.38)
	var hull: Array = [Vector2(0.52, 0.62), Vector2(0.60, 0.95), Vector2(0.70, 1.5), Vector2(0.755, 2.1), Vector2(0.76, 2.6), Vector2(0.715, 3.1), Vector2(0.63, 3.55), Vector2(0.60, 3.68)]
	put(g, lathe(hull, 28), white)
	put(g, lathe(_band(hull, 2.26, 2.74, 0.012), 28), orange)
	put(g, lathe(_band(hull, 2.14, 2.18, 0.010), 28), dark)
	put(g, lathe(_band(hull, 2.82, 2.86, 0.010), 28), dark)
	# The rolled edges where the pressed parts meet, and the bell under it.
	put(g, lathe([Vector2(0.60, 3.62), Vector2(0.65, 3.65), Vector2(0.65, 3.71), Vector2(0.60, 3.74)], 28), metal(STEEL, 0.4))
	put(g, lathe([Vector2(0.60, 3.72), Vector2(0.56, 3.95), Vector2(0.44, 4.35), Vector2(0.25, 4.72), Vector2(0.12, 4.86), Vector2(0.0, 4.88)], 24), dark)
	put(g, lathe([Vector2(0.05, 4.82), Vector2(0.10, 4.86), Vector2(0.115, 4.93), Vector2(0.07, 5.0), Vector2(0.0, 5.02)], 12), brass)
	put(g, lathe([Vector2(0.0, 0.44), Vector2(0.30, 0.42), Vector2(0.44, 0.30), Vector2(0.48, 0.30), Vector2(0.43, 0.5), Vector2(0.36, 0.6), Vector2(0.52, 0.64), Vector2(0.55, 0.70), Vector2(0.53, 0.76)], 24), dark)
	# Swept fins, folded over at the edge, each with a rubber foot.
	var fin := PackedVector2Array([Vector2(0.50, 0.80), Vector2(0.72, 0.62), Vector2(1.02, 0.10), Vector2(1.20, 0.10), Vector2(1.24, 0.36), Vector2(1.14, 0.86), Vector2(0.96, 1.28), Vector2(0.68, 1.68), Vector2(0.60, 1.72)])
	var tip := PackedVector2Array([Vector2(1.03, 0.13), Vector2(1.205, 0.09), Vector2(1.25, 0.36), Vector2(1.20, 0.60), Vector2(0.875, 0.46)])
	for k: int in 3:
		var a: float = 30.0 + 120.0 * k
		var turn := Vector3(0, a, 0)
		put(g, slab(fin, 0.075, 0.03), white, Vector3.ZERO, turn)
		put(g, slab(tip, 0.088, 0.03), orange, Vector3.ZERO, turn)
		put(g, lathe([Vector2(0, 0), Vector2(0.10, 0.0), Vector2(0.125, 0.04), Vector2(0.10, 0.13), Vector2(0, 0.14)], 12), dark, turned(Vector3(1.11, 0, 0), a))
		var tabs: Array = []
		for y: float in [0.92, 1.42]:
			tabs.append(ProcMesh.part(dome(0.035), at(_hr(hull, y), y, 90.0 + a + 9.0)))
			tabs.append(ProcMesh.part(dome(0.035), at(_hr(hull, y), y, 90.0 + a - 9.0)))
		put(g, ProcMesh.merge(tabs), brass)
	# The porthole.
	var eye := Node3D.new()
	eye.transform = at(0.70, 3.12, 14.0, -9.0)
	g.add_child(eye)
	put(eye, lathe([Vector2(0.17, -0.06), Vector2(0.27, -0.05), Vector2(0.27, 0.05), Vector2(0.235, 0.085), Vector2(0.19, 0.07), Vector2(0.18, 0.02)], 24), brass, Vector3.ZERO, Vector3(90, 0, 0))
	put(eye, lathe([Vector2(0.19, 0.02), Vector2(0.12, 0.05), Vector2(0.0, 0.062)], 20), TP.mat(Color(0.12, 0.20, 0.25), 0.08, 0.3), Vector3.ZERO, Vector3(90, 0, 0))
	put(eye, ring_of(dome(0.022), 6, 0.232, 0.07), metal(STEEL, 0.35))
	# The key, in its collar on the left.
	var key := Node3D.new()
	key.transform = at(_hr(hull, 1.85), 1.85, -68.0)
	g.add_child(key)
	put(key, lathe([Vector2(0.16, -0.05), Vector2(0.16, 0.03), Vector2(0.10, 0.06), Vector2(0.075, 0.10), Vector2(0.0, 0.10)], 14), metal(STEEL, 0.4), Vector3.ZERO, Vector3(90, 0, 0))
	put(key, ProcMesh.cyl(0.05, 0.05, 0.42, 10), brass, Vector3(0, 0, 0.2), Vector3(90, 0, 0))
	var bow: PackedVector2Array = []
	for p: Vector2 in ngon(14, 0.21):
		bow.append(p * Vector2(1.0, 0.86))
	var hole: PackedVector2Array = ngon(14, 0.10)
	for s: float in [-1.0, 1.0]:
		put(key, pierced(bow, hole, 0.06), brass, Vector3(0, s * 0.19, 0.52), Vector3(0, 90, 22))
		(key.get_child(-1) as Node3D).position = Basis(Vector3.BACK, deg_to_rad(22.0)) * Vector3(0, s * 0.19, 0.54)
	# Three marks and the tape.
	var wrap := func(p: Vector2) -> Vector3:
		var r: float = _hr(hull, p.y) + 0.012
		return Vector3(sin(p.x / 0.75) * r, p.y, cos(p.x / 0.75) * r)
	var lines: Array = []
	for i: int in 3:
		lines.append(PackedVector2Array([Vector2(-0.46 + i * 0.09, 1.70), Vector2(-0.455 + i * 0.09, 1.84), Vector2(-0.44 + i * 0.09, 1.97)]))
	put(g, ink(lines, 0.032, wrap), TP.mat(Color(0.16, 0.22, 0.34), 0.8))
	var tape := func(u: float, v: float) -> Vector3:
		var y: float = lerpf(1.17, 1.41, v) + (u - 0.5) * 0.22 + sin(u * 23.0) * 0.006
		var a: float = lerpf(-0.42, 0.98, u)
		var r: float = _hr(hull, y) + 0.022
		return Vector3(sin(a) * r, y, cos(a) * r)
	put(g, sheet(18, 3, tape, 0.018), cloth(Color(0.70, 0.56, 0.38)))
	var under := func(u: float, v: float) -> Vector3:
		var y: float = lerpf(1.02, 1.24, v) - (u - 0.5) * 0.26
		var a: float = lerpf(0.02, 0.86, u)
		var r: float = _hr(hull, y) + 0.036
		return Vector3(sin(a) * r, y, cos(a) * r)
	put(g, sheet(12, 3, under, 0.018), cloth(Color(0.64, 0.50, 0.33)))
	# The seam up the back, bent over in little tabs.
	var seam: Array = []
	for i: int in 9:
		var y: float = 0.85 + i * 0.32
		seam.append(ProcMesh.part(ProcMesh.box(Vector3(0.07, 0.24, 0.025)), at(_hr(hull, y), y, 176.0)))
	put(g, ProcMesh.merge(seam), white)


## A round seed tin with an olive paper band, the lid not quite on. The label is Gran's drawing: rain
## first, then the bean. A few of the beans got out.
static func _seed_tin(g: Node3D) -> void:
	var tin: Material = metal(TP.TIN, 0.42)
	put(g, lathe([Vector2(0, 0.03), Vector2(0.90, 0.03), Vector2(0.94, 0.0), Vector2(1.03, 0.01), Vector2(1.045, 0.05), Vector2(1.03, 0.09), Vector2(1.0, 0.11), Vector2(1.0, 0.22), Vector2(1.022, 0.25), Vector2(1.0, 0.28), Vector2(1.0, 1.36), Vector2(1.022, 1.39), Vector2(1.0, 1.42), Vector2(1.0, 1.60), Vector2(1.03, 1.62), Vector2(1.02, 1.655), Vector2(0.96, 1.65), Vector2(0.96, 1.25), Vector2(0, 1.25)], 36), tin)
	# The paper band: its edges are nibbled and one end has come up.
	var olive: Material = paper(TP.SEED_GREEN.darkened(0.12))
	var band := func(u: float, v: float) -> Vector3:
		var a: float = lerpf(-1.1, TAU - 1.26, u)
		var edge: float = sin(u * 91.0) * 0.012 + sin(u * 37.0) * 0.016
		var y: float = lerpf(0.31 + edge, 1.33 + edge * 0.7, v)
		var r: float = 1.018 + 0.16 * pow(clampf((0.045 - u) / 0.045, 0.0, 1.0), 1.6) * (0.5 + v * 0.5)
		return Vector3(sin(a) * r, y, cos(a) * r)
	put(g, sheet(52, 2, band, 0.012), olive)
	var round_ := func(p: Vector2) -> Vector3:
		return Vector3(sin(p.x) * 1.046, p.y, cos(p.x) * 1.046)
	var card := func(u: float, v: float) -> Vector3:
		return round_.call(Vector2(lerpf(-0.36, 0.80, u), lerpf(0.42 + sin(u * 40.0) * 0.006, 1.23, v)))
	put(g, sheet(16, 2, card, 0.012), paper(TP.WHITE))
	var frame: Array = [_line([Vector2(-0.31, 0.47), Vector2(0.75, 0.47), Vector2(0.75, 1.18), Vector2(-0.31, 1.18), Vector2(-0.31, 0.47)], 8)]
	var draw := func(p: Vector2) -> Vector3:
		return Vector3(sin(p.x) * 1.052, p.y, cos(p.x) * 1.052)
	put(g, ink(frame, 0.018, draw), TP.mat(TP.SEED_GREEN.darkened(0.2), 0.9))
	# Drops, then a bean climbing its pole.
	var blue: Array = []
	for d: Vector2 in [Vector2(-0.17, 1.02), Vector2(-0.02, 0.92), Vector2(-0.19, 0.80), Vector2(0.0, 0.69)]:
		blue.append(PackedVector2Array([d + Vector2(0.0, 0.08), d + Vector2(0.034, 0.0), d + Vector2(0.018, -0.034), d + Vector2(-0.018, -0.034), d + Vector2(-0.034, 0.0), d + Vector2(0.0, 0.08)]))
	put(g, ink(blue, 0.018, draw), TP.mat(Color(0.24, 0.38, 0.48), 0.9))
	var vine: PackedVector2Array = []
	for i: int in 25:
		vine.append(Vector2(0.42 + sin(i * 0.75) * 0.055, 0.56 + i * 0.022))
	put(g, ink([_line([Vector2(0.42, 0.52), Vector2(0.42, 1.14)], 4), _line([Vector2(0.18, 0.545), Vector2(0.68, 0.53)], 5)], 0.018, draw), TP.mat(HIDE, 0.9))
	put(g, ink([vine], 0.02, draw), TP.mat(Color(0.27, 0.36, 0.17), 0.9))
	var leaves: Array = []
	for l: Array in [[Vector2(0.55, 0.98), 25.0], [Vector2(0.28, 0.90), 160.0], [Vector2(0.56, 0.74), -20.0], [Vector2(0.29, 0.69), 205.0]]:
		leaves.append(_leaf(l[0], 0.075, l[1]))
	put(g, ink(leaves, 0.075, draw, true), TP.mat(Color(0.30, 0.39, 0.19), 0.9))
	put(g, ink([arc(Vector2(0.27, 0.79), 0.33, 24.0, -20.0), arc(Vector2(0.57, 0.74), 0.33, 157.0, 199.0)], 0.05, draw, true), TP.mat(Color(0.55, 0.22, 0.16), 0.9))
	# The lid, resting on a bean.
	var lid := Node3D.new()
	lid.transform = ProcMesh.xf(Vector3(0.04, 1.60, -0.02), Vector3(9, 0, -5))
	g.add_child(lid)
	put(lid, lathe([Vector2(1.035, -0.10), Vector2(1.075, -0.09), Vector2(1.075, -0.04), Vector2(1.055, -0.02), Vector2(1.055, 0.14), Vector2(1.02, 0.185), Vector2(0.93, 0.19), Vector2(0.90, 0.16), Vector2(0.72, 0.16), Vector2(0.69, 0.185), Vector2(0.60, 0.185), Vector2(0.57, 0.16), Vector2(0, 0.17)], 36), tin)
	put(lid, lathe([Vector2(1.03, -0.09), Vector2(1.0, -0.09), Vector2(0.99, 0.1), Vector2(0, 0.1)], 24, 0, 0.0, true), tin)
	# String, tied once round and over.
	var twine: Material = cloth(Color(0.60, 0.47, 0.30))
	var hoop: Array = []
	for i: int in 28:
		var a: float = TAU * i / 28.0
		hoop.append(Vector3(sin(a) * 1.055, 0.335 + sin(a * 2.0) * 0.012, cos(a) * 1.055))
	put(g, tube(hoop, 0.022, 6, true), twine)
	put(g, tube(_curve([Vector3(-0.30, 0.34, 1.05), Vector3(-0.46, 0.38, 1.16), Vector3(-0.60, 0.26, 1.12), Vector3(-0.42, 0.24, 1.10), Vector3(-0.30, 0.34, 1.07), Vector3(-0.16, 0.38, 1.16), Vector3(-0.02, 0.25, 1.16), Vector3(-0.18, 0.24, 1.12), Vector3(-0.30, 0.34, 1.07)], 4), 0.020, 6), twine)
	put(g, tube(_curve([Vector3(-0.30, 0.34, 1.07), Vector3(-0.38, 0.14, 1.12), Vector3(-0.42, 0.03, 1.24), Vector3(-0.58, 0.025, 1.34)], 4), 0.018, 6), twine)
	put(g, ProcMesh.sphere(0.045, 8, 5), twine, Vector3(-0.30, 0.34, 1.07))
	# Runner beans: pink, blotched with black.
	var pink: Array = []
	var spots: Array = []
	for t: Array in [[Vector3(0.52, 0.09, 1.38), 20.0, 0.0], [Vector3(0.86, 0.09, 1.20), -48.0, 0.0], [Vector3(1.22, 0.09, 0.66), 70.0, 0.0], [Vector3(0.24, 1.54, 0.90), 12.0, 12.0]]:
		var x := ProcMesh.xf(t[0], Vector3(t[2], t[1], 0))
		pink.append(ProcMesh.part(_bean(), x))
		for i: int in 5:
			var a: float = i * 2.4 + float(t[1])
			var p := Vector3(cos(a) * 0.11, 0.066 - 0.012 * (i % 2), sin(a) * 0.045 - 0.01)
			spots.append(ProcMesh.part(ProcMesh.sphere(0.020, 6, 4), x * ProcMesh.xf(p, Vector3(0, i * 40.0, 0), Vector3(2.0, 0.6, 0.7))))
	put(g, ProcMesh.merge(pink), TP.mat(Color(0.42, 0.26, 0.29), 0.38))
	put(g, ProcMesh.merge(spots), TP.mat(Color(0.12, 0.07, 0.10), 0.35))


static func _bean() -> Mesh:
	return sheet_closed(10, 6, func(u: float, v: float) -> Vector3:
		var t: float = v * PI
		var r: float = sin(t) * 0.09
		var x: float = -cos(t) * 0.17
		return Vector3(x, sin(u * TAU) * r, cos(u * TAU) * r * 1.05 + x * x * 2.0 - 0.02))


## A brass works whistle on a cord. Scratched along it, how to blow home time: short, short, long.
static func _work_whistle(g: Node3D) -> void:
	var brass: Material = metal(TP.BRASS, 0.34)
	var worn: Material = metal(TP.BRASS.darkened(0.25), 0.5)
	var body := Node3D.new()
	body.transform = ProcMesh.xf(Vector3(0.05, 0.40, 0), Vector3(0, 0, -90))  # its own +y runs to +x
	body.transform.basis = body.transform.basis * Basis(Vector3.UP, deg_to_rad(38.0))
	g.add_child(body)
	# The barrel, with a window cut in it, is two arcs and a floor.
	put(body, lathe([Vector2(0.0, -1.06), Vector2(0.26, -1.06), Vector2(0.33, -1.03), Vector2(0.37, -0.96), Vector2(0.37, -0.90), Vector2(0.35, -0.87), Vector2(0.35, 0.10)], 28), brass)
	put(body, lathe([Vector2(0.35, 0.10), Vector2(0.35, 0.44)], 22, 0, 0.0, false, -47.0, 223.0), brass)
	put(body, lathe([Vector2(0.35, 0.44), Vector2(0.35, 0.86), Vector2(0.40, 0.89), Vector2(0.40, 0.97), Vector2(0.35, 1.0), Vector2(0.30, 1.04)], 28), brass)
	put(body, lathe([Vector2(0.37, -0.55), Vector2(0.385, -0.53), Vector2(0.385, -0.47), Vector2(0.37, -0.45)], 28), worn)
	put(body, ProcMesh.cyl(0.30, 0.30, 0.5, 18), TP.mat(Color(0.07, 0.055, 0.04), 0.9), Vector3(0, 0.28, 0))
	# The flat lip the air splits on.
	put(body, ProcMesh.rounded_box(Vector3(0.03, 0.20, 0.50), 0.012, 1), brass, Vector3(-0.275, 0.19, 0.0), Vector3(0, 0, -16))
	# The mouthpiece: round where it leaves the barrel, flat where teeth have been.
	var mouth := func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var y: float = lerpf(1.0, 1.86, v)
		var rx: float = lerpf(0.30, 0.105, smoothstep(0.0, 0.8, v)) + (0.015 if v > 0.93 else 0.0)
		var rz: float = lerpf(0.30, 0.25, v) + (0.015 if v > 0.93 else 0.0)
		return Vector3(sin(a) * rx, y, cos(a) * rz)
	put(body, sheet_closed(24, 14, mouth), brass)
	put(body, ProcMesh.rounded_box(Vector3(0.22, 0.02, 0.50), 0.009, 2), brass, Vector3(0, 1.86, 0))
	put(body, ProcMesh.rounded_box(Vector3(0.09, 0.02, 0.36), 0.009, 1), TP.mat(Color(0.06, 0.05, 0.04), 0.9), Vector3(0, 1.866, 0))
	# Scratches: two short, one long. They sit on the side that faces up and forward.
	var skin_ := func(p: Vector2) -> Vector3:
		var a: float = deg_to_rad(-62.0) - p.y / 0.35
		return Vector3(sin(a) * 0.354, p.x, cos(a) * 0.354)
	put(body, ink([_line([Vector2(-0.40, 0), Vector2(-0.32, 0.006)], 1), _line([Vector2(-0.26, 0.006), Vector2(-0.18, -0.004)], 1), _line([Vector2(-0.12, 0.0), Vector2(-0.03, 0.008), Vector2(0.07, 0.0)], 2)], 0.045, skin_), TP.mat(Color(0.20, 0.14, 0.07), 0.8))
	put(body, ink([_line([Vector2(-0.80, 0.10), Vector2(-0.62, 0.02)], 1), _line([Vector2(-0.84, -0.05), Vector2(-0.72, -0.09)], 1), _line([Vector2(0.52, 0.16), Vector2(0.74, 0.05)], 1), _line([Vector2(0.56, -0.12), Vector2(0.66, -0.06)], 1)], 0.010, skin_), TP.mat(Color(0.86, 0.74, 0.50), 0.4, 0.4))
	# The eye at the end, a split ring and the cord.
	put(g, ProcMesh.rounded_box(Vector3(0.20, 0.22, 0.09), 0.04, 2), brass, Vector3(-1.08, 0.40, 0))
	put(g, ProcMesh.torus(0.15, 0.20, 20, 8), metal(STEEL, 0.35), Vector3(-1.29, 0.33, 0), Vector3(78, 0, 28))
	put(g, ProcMesh.torus(0.15, 0.19, 20, 8), metal(STEEL, 0.35), Vector3(-1.31, 0.34, 0.03), Vector3(74, 0, 28))
	var way: Array = _curve([Vector3(-1.38, 0.19, 0.05), Vector3(-1.46, 0.07, 0.30), Vector3(-1.20, 0.055, 0.72), Vector3(-0.50, 0.055, 0.86), Vector3(0.20, 0.055, 0.70), Vector3(0.86, 0.055, 0.86), Vector3(1.10, 0.055, 1.16), Vector3(0.70, 0.055, 1.34), Vector3(-0.10, 0.055, 1.16), Vector3(-0.62, 0.13, 0.92), Vector3(-0.98, 0.055, 0.98), Vector3(-1.46, 0.055, 0.86), Vector3(-1.68, 0.07, 0.42), Vector3(-1.44, 0.21, 0.02)], 5)
	put(g, braid(way, 0.034), cloth(TP.ORANGE.darkened(0.22)))
	put(g, lathe([Vector2(0.0, -0.13), Vector2(0.085, -0.13), Vector2(0.10, -0.10), Vector2(0.10, 0.10), Vector2(0.085, 0.13), Vector2(0, 0.13)], 14), hide(HIDE), Vector3(-1.40, 0.10, 0.50), Vector3(90, 14, 0))


## A chunky hand radio. The dial says 4, and the tape over the channel buttons keeps it there.
static func _hand_radio(g: Node3D) -> void:
	var case_: Material = paint(TP.GRAPHITE.lightened(0.03), 0.62, 0.1, 2.0)
	var dark: Material = TP.mat(Color(0.07, 0.07, 0.075), 0.8)
	var steel: Material = metal(STEEL, 0.36)
	var orange: Material = paint(TP.ORANGE, 0.76, 0.15, 4.0)
	put(g, ProcMesh.rounded_box(Vector3(1.46, 2.62, 0.72), 0.14, 3), case_, Vector3(0, 1.31, 0))
	put(g, ProcMesh.rounded_box(Vector3(1.50, 0.34, 0.76), 0.13, 3), TP.mat(Color(0.09, 0.09, 0.095), 0.85), Vector3(0, 0.17, 0))
	put(g, ProcMesh.rounded_box(Vector3(1.475, 0.035, 0.735), 0.015, 1), dark, Vector3(0, 0.80, 0))  # the battery's seam
	# The face plate, let in with four screws.
	put(g, slab(round_rect(1.18, 1.60, 0.10), 0.06, 0.02), paint(TP.WHITE.darkened(0.08), 0.62, 0.3, 6.0), Vector3(0, 1.70, 0.365))
	put(g, slab(round_rect(0.92, 0.60, 0.08), 0.02, 0.005), dark, Vector3(0, 1.29, 0.392))
	var bars: Array = []
	for i: int in 6:
		bars.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.88, 0.045, 0.05), 0.02, 1), ProcMesh.xf(Vector3(0, 1.05 + i * 0.096, 0.405))))
	for x: float in [-0.2, 0.2]:
		bars.append(ProcMesh.part(ProcMesh.box(Vector3(0.03, 0.56, 0.03)), ProcMesh.xf(Vector3(x, 1.29, 0.40))))
	put(g, ProcMesh.merge(bars), TP.mat(Color(0.26, 0.265, 0.275), 0.55, 0.3))
	for p: Vector2 in [Vector2(-0.51, 0.98), Vector2(0.51, 0.98), Vector2(-0.51, 2.42), Vector2(0.51, 2.42)]:
		screw(g, Vector3(p.x, p.y, 0.395), 0.045, p.x * 130.0 + p.y * 40.0)
	# The channel window, lit.
	put(g, slab(round_rect(0.50, 0.44, 0.06), 0.05, 0.015), dark, Vector3(0.22, 2.13, 0.40))
	put(g, slab(round_rect(0.42, 0.36, 0.04), 0.02, 0.004), glow(Color(0.92, 0.50, 0.14), 0.45), Vector3(0.22, 2.13, 0.424))
	put(g, ink([PackedVector2Array([Vector2(0.05, -0.13), Vector2(0.05, 0.13), Vector2(-0.09, -0.04), Vector2(0.11, -0.04)])], 0.045), TP.mat(Color(0.12, 0.06, 0.02), 0.9), Vector3(0.22, 2.13, 0.44))
	# Two channel buttons under a strip of cloth tape, one corner lifting.
	for y: float in [2.03, 2.23]:
		put(g, ProcMesh.rounded_box(Vector3(0.24, 0.13, 0.09), 0.03, 2), TP.mat(Color(0.3, 0.3, 0.31), 0.6), Vector3(-0.29, y, 0.40))
	var tape := func(u: float, v: float) -> Vector3:
		var p := Vector2(lerpf(-0.50, -0.09, u), lerpf(1.86, 2.40, v) + sin(u * 31.0) * 0.012)
		var over: float = maxf(0.0, 1.0 - pow(absf(p.x + 0.29) / 0.17, 4.0)) * maxf(maxf(0.0, 1.0 - pow(absf(p.y - 2.03) / 0.10, 4.0)), maxf(0.0, 1.0 - pow(absf(p.y - 2.23) / 0.10, 4.0)))
		return Vector3(p.x, p.y, 0.415 + over * 0.045 + 0.12 * pow(maxf(0.0, u + v - 1.6) / 0.4, 2.0))
	put(g, sheet(12, 14, tape, 0.012), cloth(CREAM))
	put(g, ink([PackedVector2Array([Vector2(-0.10, -0.10), Vector2(0.10, 0.10)]), PackedVector2Array([Vector2(-0.10, 0.11), Vector2(0.09, -0.09)])], 0.03), TP.mat(Color(0.15, 0.2, 0.32), 0.85), Vector3(-0.29, 2.13, 0.475))
	# Push to talk, ribbed, rubbed pale by a thumb.
	put(g, ProcMesh.rounded_box(Vector3(0.14, 0.72, 0.42), 0.05, 2), orange, Vector3(-0.76, 1.62, 0))
	var ribs: Array = []
	for i: int in 5:
		ribs.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.05, 0.05, 0.34), 0.02, 1), ProcMesh.xf(Vector3(-0.83, 1.42 + i * 0.10, 0))))
	put(g, ProcMesh.merge(ribs), orange)
	# On top: a ridged knob, a stub and the aerial, bent once and bent back.
	put(g, lathe([Vector2(0.17, 0), Vector2(0.17, 0.05), Vector2(0.15, 0.06), Vector2(0.15, 0.24), Vector2(0.13, 0.27), Vector2(0, 0.275)], 32, 16, 0.05), TP.mat(Color(0.12, 0.12, 0.125), 0.6), Vector3(0.40, 2.60, 0.02))
	put(g, ProcMesh.rounded_box(Vector3(0.025, 0.02, 0.12), 0.008, 1), TP.mat(TP.WHITE, 0.6), Vector3(0.40, 2.878, 0.08))
	put(g, lathe([Vector2(0.19, 0), Vector2(0.19, 0.08), Vector2(0.14, 0.13), Vector2(0.12, 0.34), Vector2(0.09, 0.38), Vector2(0, 0.38)], 18), TP.mat(Color(0.08, 0.08, 0.085), 0.8), Vector3(-0.42, 2.60, 0))
	put(g, tube([Vector3(-0.42, 2.92, 0), Vector3(-0.42, 3.42, 0)], 0.052, 10), steel)
	put(g, tube([Vector3(-0.42, 3.40, 0), Vector3(-0.425, 3.78, 0), Vector3(-0.44, 3.86, 0)], 0.038, 10), steel)
	put(g, tube([Vector3(-0.44, 3.84, 0), Vector3(-0.475, 4.12, 0)], 0.025, 8), steel)
	put(g, ProcMesh.sphere(0.055, 12, 8), steel, Vector3(-0.48, 4.15, 0))
	put(g, lathe([Vector2(0.057, 0), Vector2(0.065, 0.02), Vector2(0.057, 0.05)], 12), steel, Vector3(-0.42, 3.36, 0))
	# A wrist loop off the side, and the belt clip.
	put(g, ProcMesh.rounded_box(Vector3(0.08, 0.16, 0.16), 0.03, 1), steel, Vector3(0.74, 2.32, 0))
	put(g, strap(_curve([Vector3(0.78, 2.32, 0.02), Vector3(0.96, 2.16, 0.05), Vector3(1.04, 1.50, 0.08), Vector3(1.05, 0.70, 0.12), Vector3(1.12, 0.12, 0.22), Vector3(1.38, 0.05, 0.42), Vector3(1.52, 0.22, 0.30), Vector3(1.32, 0.72, 0.06), Vector3(1.14, 1.50, -0.02), Vector3(1.0, 2.20, -0.02), Vector3(0.78, 2.34, -0.02)], 4), 0.13, 0.022, Vector3(0, 0, 1)), cloth(TP.ORANGE.darkened(0.35)))
	put(g, ProcMesh.rounded_box(Vector3(0.46, 1.3, 0.05), 0.02, 2), steel, Vector3(0, 1.75, -0.45), Vector3(-3, 0, 0))
	put(g, ProcMesh.rounded_box(Vector3(0.46, 0.2, 0.14), 0.03, 2), steel, Vector3(0, 2.32, -0.40))


## A brass token with the Big Wheel struck on it, leaning on a stone. It hangs on a string: someone
## wore it so as not to spend it.
static func _ride_token(g: Node3D) -> void:
	var brass: Material = metal(TP.BRASS, 0.34)
	var low: Material = metal(TP.BRASS.darkened(0.38), 0.55)
	put(g, pebble(Vector3(1.05, 0.50, 0.46), 5), AssetLib.pbr_material("dry_ground_rocks", 0.5, Color(0.62, 0.61, 0.60), true), Vector3(0.22, 0.40, -0.55), Vector3(0, 12, 0))
	var coin := Node3D.new()
	var tilt: float = 50.0
	coin.transform = ProcMesh.xf(Vector3(0, 0.90 * cos(deg_to_rad(tilt)) + 0.05, 0.14), Vector3(-tilt, 0, 0))
	g.add_child(coin)
	var flat := Vector3(90, 0, 0)
	put(coin, lathe([Vector2(0.11, -0.05), Vector2(0.78, -0.05), Vector2(0.80, -0.075), Vector2(0.88, -0.075), Vector2(0.90, -0.05), Vector2(0.90, 0.05), Vector2(0.88, 0.075), Vector2(0.80, 0.075)], 96, 48, 0.0035), brass, Vector3.ZERO, flat)
	put(coin, lathe([Vector2(0.80, 0.075), Vector2(0.775, 0.045), Vector2(0.13, 0.045)], 40), low, Vector3.ZERO, flat)
	# The hole, with its raised edge.
	put(coin, lathe([Vector2(0.17, 0.04), Vector2(0.165, 0.075), Vector2(0.12, 0.075), Vector2(0.105, 0.05), Vector2(0.105, -0.05)], 20), brass, Vector3.ZERO, flat)
	# The wheel: two rims, eight spokes, eight cars that hang straight down, and its legs.
	put(coin, ProcMesh.torus(0.535, 0.58, 40, 6), brass, Vector3(0, 0.06, 0.055), flat)
	put(coin, ProcMesh.torus(0.40, 0.425, 32, 5), brass, Vector3(0, 0.06, 0.052), flat)
	var bits: Array = []
	for i: int in 8:
		var a: float = TAU * (i + 0.5) / 8.0
		var d := Vector3(sin(a), cos(a), 0)
		bits.append(ProcMesh.part(ProcMesh.cyl(0.018, 0.018, 0.42, 6), Transform3D(Basis(Vector3.BACK, -a), d * 0.37 + Vector3(0, 0.03, 0.055))))
		bits.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.115, 0.085, 0.06), 0.025, 1), Transform3D(Basis.IDENTITY, d * 0.56 + Vector3(0, 0.02, 0.065))))
		bits.append(ProcMesh.part(ProcMesh.box(Vector3(0.14, 0.018, 0.05)), Transform3D(Basis.IDENTITY, d * 0.56 + Vector3(0, 0.085, 0.065))))
	for s: float in [-1.0, 1.0]:
		bits.append(ProcMesh.part(slab(PackedVector2Array([Vector2(-0.022, 0), Vector2(0.022, 0), Vector2(0.022, 0.62), Vector2(-0.022, 0.62)]), 0.06, 0.012), ProcMesh.xf(Vector3(s * 0.29, -0.66, 0.06), Vector3(0, 0, s * 25.0))))
	bits.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.74, 0.035, 0.05), 0.012, 1), ProcMesh.xf(Vector3(0, -0.655, 0.06))))
	for i: int in 40:  # beads round the edge
		var a: float = TAU * i / 40.0
		bits.append(ProcMesh.part(ProcMesh.sphere(0.016, 5, 3), Transform3D(Basis.IDENTITY, Vector3(sin(a) * 0.725, cos(a) * 0.725, 0.05))))
	put(coin, ProcMesh.merge(bits), brass)
	# The string, through the hole and round to its knot.
	var c: Transform3D = coin.transform
	var way: Array = _curve([c * Vector3(0.0, 0.05, -0.16), c * Vector3(0.0, 0.0, 0.10), c * Vector3(0.20, -0.08, 0.13), c * Vector3(0.55, -0.26, 0.12), c * Vector3(0.90, -0.42, 0.10), Vector3(1.10, 0.10, 0.80), Vector3(1.32, 0.03, 0.92), Vector3(1.36, 0.03, 0.62), Vector3(1.20, 0.03, 0.12), Vector3(1.04, 0.03, -0.30), Vector3(1.26, 0.03, -0.66)], 4)
	var twine: Material = cloth(Color(0.55, 0.20, 0.15))
	put(g, braid(way, 0.022), twine)
	put(g, braid(_curve([Vector3(1.34, 0.03, 0.50), Vector3(1.48, 0.03, 0.20), Vector3(1.38, 0.03, -0.16), Vector3(1.52, 0.03, -0.44)], 5), 0.022), twine)
	put(g, ProcMesh.sphere(0.062, 9, 6), twine, Vector3(1.36, 0.055, 0.56))


## A harmonica: pressed tin covers over a wooden comb. The painted dots are the one song she knows.
static func _harmonica(g: Node3D) -> void:
	var tin: Material = metal(TP.TIN.lightened(0.08), 0.32)
	var plate: Material = metal(TP.BRASS, 0.42)
	put(g, ProcMesh.rounded_box(Vector3(2.74, 0.24, 0.80), 0.05, 2), wood(TP.WOOD, Vector3(0.25, 2.4, 2.4)), Vector3(0, 0.36, 0))
	for y: float in [0.225, 0.495]:
		put(g, ProcMesh.rounded_box(Vector3(2.76, 0.035, 0.81), 0.014, 1), plate, Vector3(0, y, 0))
	# The covers: a lip along the front, a swell, and open at the back.
	for s: float in [1.0, -1.0]:
		var cover := func(u: float, v: float) -> Vector3:
			var x: float = lerpf(-1.36, 1.36, u)
			var end: float = smoothstep(0.0, 0.075, u) * smoothstep(0.0, 0.075, 1.0 - u)
			var z: float = lerpf(0.385, -0.37, v)
			var h: float = 0.012 + 0.185 * smoothstep(0.10, 0.42, v) * (1.0 - 0.18 * smoothstep(0.6, 1.0, v)) * end
			h -= 0.03 * exp(-pow((x - 0.86) / 0.13, 2.0) - pow((z + 0.02) / 0.14, 2.0)) * (1.0 if s > 0.0 else 0.0)  # a dent
			return Vector3(x * s, 0.36 + s * (0.155 + h), z)
		put(g, sheet(32, 11, cover, 0.022), tin)
	# Holes, square and dark, with the comb's teeth between.
	var holes: Array = []
	for i: int in 10:
		holes.append(ProcMesh.part(ProcMesh.box(Vector3(0.15, 0.17, 0.03)), ProcMesh.xf(Vector3(-1.08 + i * 0.24, 0.36, 0.392))))
	put(g, ProcMesh.merge(holes), TP.mat(Color(0.05, 0.035, 0.03), 0.95))
	# The orange paint along the top, most of it still there, pressed lines beside it.
	var top := func(p: Vector2) -> Vector3:
		return Vector3(p.x, 0.515 + 0.012 + 0.185 * smoothstep(0.10, 0.42, (0.385 + p.y) / 0.755) * (1.0 - 0.18 * smoothstep(0.6, 1.0, (0.385 + p.y) / 0.755)) + 0.006, -p.y)
	put(g, ink([_line([Vector2(-0.92, 0.05), Vector2(0.62, 0.05)], 12)], 0.17, top), paint(TP.ORANGE.darkened(0.25), 0.60, 0.0, 9.0))
	put(g, ink([_line([Vector2(-0.98, 0.175), Vector2(0.68, 0.175)], 6), _line([Vector2(-0.98, -0.075), Vector2(0.68, -0.075)], 6)], 0.018, top), TP.mat(Color(0.24, 0.24, 0.24), 0.6, 0.4))
	# Her notes: which hole, in order, dabbed on the lip in nail varnish.
	var dabs: Array = []
	for d: Vector2 in [Vector2(3, 0.345), Vector2(4, 0.345), Vector2(4, 0.295), Vector2(5, 0.345), Vector2(6, 0.345), Vector2(6, 0.295), Vector2(6, 0.245)]:
		dabs.append(ProcMesh.part(ProcMesh.sphere(0.028, 8, 4), Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), top.call(Vector2(-1.08 + d.x * 0.24, -d.y)))))
	put(g, ProcMesh.merge(dabs), TP.mat(Color(0.60, 0.13, 0.12), 0.25))
	for x: float in [-1.27, 1.27]:
		screw(g, Vector3(x, 0.555, 0.0), 0.055, 40.0 * x, Vector3(-90, 0, 0))
	# A folded handkerchief under it.
	var rag := func(u: float, v: float) -> Vector3:
		var x: float = lerpf(-1.55, 1.62, u)
		var z: float = lerpf(0.78, -0.62, v)
		return Vector3(x + z * 0.10 + sin(v * 9.0) * 0.02, 0.06 + 0.022 * sin(x * 4.1 + z * 3.0) * smoothstep(0.36, 0.7, absf(z)) + 0.05 * smoothstep(1.45, 1.62, x), z - x * 0.05 + sin(u * 11.0) * 0.02)
	put(g, sheet(22, 10, rag, 0.03), cloth(Color(0.30, 0.37, 0.42)))
	put(g, ink([_line([Vector2(-1.42, 0.66), Vector2(1.46, 0.66)], 20)], 0.05, func(p: Vector2) -> Vector3: return rag.call((p.x + 1.55) / 3.17, (0.78 - p.y) / 1.40) + Vector3(0, 0.008, 0)), TP.mat(TP.WHITE, 0.95))


static func _hr(prof: Array, y: float) -> float:
	for i: int in prof.size() - 1:
		if y <= (prof[i + 1] as Vector2).y:
			var a: Vector2 = prof[i]
			var b: Vector2 = prof[i + 1]
			return lerpf(a.x, b.x, clampf((y - a.y) / maxf(b.y - a.y, 0.001), 0.0, 1.0))
	return (prof[-1] as Vector2).x


## The part of a lathe profile between two heights, pushed out a little: a painted band.
static func _band(prof: Array, y0: float, y1: float, out: float) -> Array:
	var ys: Array = [y0]
	for p: Vector2 in prof:
		if p.y > y0 and p.y < y1:
			ys.append(p.y)
	ys.append(y1)
	return ys.map(func(y: float) -> Vector2: return Vector2(_hr(prof, y) + out, y))


# --- Placing ------------------------------------------------------------------------------------

static func tenth(b: Node3D) -> Node3D:
	var g := Node3D.new()
	g.name = "Tenth"
	g.scale = Vector3.ONE * 0.1
	b.add_child(g)
	return g


static func put(parent: Node3D, m: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = TP._part(parent, m, material, pos, rot)
	mi.scale = scl
	return mi


static func turned(p: Vector3, yaw: float) -> Vector3:
	return p.rotated(Vector3.UP, deg_to_rad(yaw))


## A place on a round thing, facing out: `deg` round from the front, towards +x.
static func at(r: float, y: float, deg: float, pitch: float = 0.0) -> Transform3D:
	var a: float = deg_to_rad(deg)
	return Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(pitch)), Vector3(sin(a) * r, y, cos(a) * r))


## A slotted screw head facing +z (or turned by `face`).
static func screw(g: Node3D, pos: Vector3, r: float, turn: float, face: Vector3 = Vector3.ZERO) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = face
	g.add_child(n)
	put(n, lathe([Vector2(r, -r * 0.3), Vector2(r, r * 0.25), Vector2(r * 0.75, r * 0.5), Vector2(0, r * 0.55)], 12), metal(STEEL, 0.4), Vector3.ZERO, Vector3(90, 0, 0))
	put(n, ProcMesh.box(Vector3(r * 1.7, r * 0.28, r * 0.12)), TP.mat(Color(0.08, 0.075, 0.07), 0.9), Vector3(0, 0, r * 0.52), Vector3(0, 0, turn))


# --- Materials ---------------------------------------------------------------------------------

## The game's chipped paint over metal, scaled for a thing in the hand.
static func paint(col: Color, coverage: float = 0.72, rust: float = 0.3, seed_: float = 1.0) -> ShaderMaterial:
	var key: String = "paint_%s_%.2f_%.2f_%.1f" % [col.to_html(), coverage, rust, seed_]
	if not _skins.has(key):
		var m: ShaderMaterial = Mats.worn_paint(col, coverage, rust, seed_, 0.28)
		m.set_shader_parameter("tex_scale", 0.45)
		m.set_shader_parameter("dust", 0.12)
		m.set_shader_parameter("fade", 0.15)
		m.set_shader_parameter("grime_height", 0.7)
		m.set_shader_parameter("paint_roughness", 0.42)
		m.set_shader_parameter("metallic_bare", 0.6)
		_skins[key] = m
	return _skins[key]


## A plain material with a fine uneven surface: "smudge", "scuff"
## (rubbed metal), "grain" (wood), "weave" or "pebble".
static func skin(col: Color, rough: float, metallic: float, kind: String, scale: Vector3, bump: float) -> StandardMaterial3D:
	var key: String = "%s_%s_%.2f_%.2f_%s_%.2f" % [kind, col.to_html(), rough, metallic, scale, bump]
	if not _skins.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metallic
		m.albedo_texture = _map(kind)[0]
		m.normal_enabled = true
		m.normal_texture = _map(kind)[1]
		m.normal_scale = bump
		m.uv1_triplanar = true
		m.uv1_scale = scale
		_skins[key] = m
	return _skins[key]


static func metal(col: Color, rough: float = 0.4) -> StandardMaterial3D:
	return skin(col.lerp(Color(0.5, 0.5, 0.5), 0.10), rough, 0.58, "scuff", Vector3.ONE * 0.85, 0.10)


static func wood(col: Color, scale: Vector3 = Vector3(2.4, 0.25, 2.4)) -> StandardMaterial3D:
	return skin(col, 0.6, 0.0, "grain", scale, 0.5)


static func cloth(col: Color) -> StandardMaterial3D:
	return skin(col.darkened(0.12), 0.95, 0.0, "weave", Vector3.ONE * 4.0, 0.6)


static func paper(col: Color) -> StandardMaterial3D:
	return skin(col.darkened(0.12), 0.9, 0.0, "smudge", Vector3.ONE * 0.7, 0.35)


static func hide(col: Color) -> StandardMaterial3D:
	return skin(col, 0.62, 0.0, "pebble", Vector3.ONE * 1.6, 0.6)


static func glow(col: Color, energy: float = 1.0) -> StandardMaterial3D:
	var key: String = "glow_%s_%.2f" % [col.to_html(), energy]
	if not _skins.has(key):
		_skins[key] = Mats.lamp(col, energy)
	return _skins[key]


static func glass(col: Color, rough: float = 0.06) -> StandardMaterial3D:
	var key: String = "glass_%s_%.2f" % [col.to_html(), rough]
	if not _skins.has(key):
		_skins[key] = Mats.glass(col, rough)
	return _skins[key]


## [shade, normals] of a small repeating surface, made once.
static func _map(kind: String) -> Array:
	if _maps.has(kind):
		return _maps[kind]
	var n: int = 128
	var img: Image
	var low: float = 0.72
	if kind == "weave":
		img = Image.create(n, n, false, Image.FORMAT_L8)
		for y: int in n:
			for x: int in n:
				var over: bool = (x / 8 + y / 8) % 2 == 0
				var h: float = absf(sin(PI * (y if over else x) / 8.0)) * (0.75 + 0.25 * absf(sin(PI * (x if over else y) / 8.0)))
				img.set_pixel(x, y, Color(h, h, h))
		low = 0.66
	else:
		var f := FastNoiseLite.new()
		f.seed = 7
		f.fractal_octaves = 4
		f.frequency = 0.03
		if kind == "pebble":
			f.noise_type = FastNoiseLite.TYPE_CELLULAR
			f.frequency = 0.09
			f.fractal_octaves = 1
		elif kind == "grain":
			f.frequency = 0.045
			low = 0.5
		img = f.get_seamless_image(n, n)
		img.convert(Image.FORMAT_L8)
		if kind == "scuff":
			_scuff(img)
			low = 0.62
	var bump: Image = img.duplicate()
	bump.bump_map_to_normal_map(2.0)
	bump.generate_mipmaps()
	var bytes: PackedByteArray = img.get_data()
	for i: int in bytes.size():
		bytes[i] = int(lerpf(low * 255.0, 255.0, bytes[i] / 255.0))
	img = Image.create_from_data(n, n, false, Image.FORMAT_L8, bytes)
	img.generate_mipmaps()
	_maps[kind] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(bump)]
	return _maps[kind]


## Fine crossing scratches over faint clouds.
static func _scuff(img: Image) -> void:
	var n: int = img.get_width()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y: int in n:
		for x: int in n:
			var h: float = 0.62 + img.get_pixel(x, y).r * 0.24
			img.set_pixel(x, y, Color(h, h, h))
	for k: int in 34:
		var at_ := Vector2(rng.randf() * n, rng.randf() * n)
		var d := Vector2.from_angle(rng.randf() * TAU)
		var h: float = 1.0 if k % 3 > 0 else 0.45
		for i: int in rng.randi_range(8, 46):
			var q: Vector2 = at_ + d * i
			img.set_pixel(posmod(int(q.x), n), posmod(int(q.y), n), Color(h, h, h))


# --- Meshes ------------------------------------------------------------------------------------

## A surface of rows of points; u runs right and v up when you look at its front.
static func _skinned(rows: Array, norms: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var w: int = (rows[0] as Array).size()
	for j: int in rows.size():
		for i: int in w:
			v.append(rows[j][i])
			n.append(norms[j][i])
	for j: int in rows.size() - 1:
		for i: int in w - 1:
			var a: int = j * w + i
			idx.append_array([a, a + w, a + w + 1, a, a + w + 1, a + 1])
	return [v, n, idx]


static func _mesh(parts: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for p: Array in parts:
		var base: int = v.size()
		v.append_array(p[0])
		n.append_array(p[1])
		for i: int in p[2]:
			idx.append(base + i)
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _grid(nu: int, nv: int, f: Callable, ring: bool) -> Array:
	var rows: Array = []
	for j: int in nv + 1:
		var row: Array = []
		for i: int in nu + 1:
			row.append(f.call(float(i) / nu, float(j) / nv))
		rows.append(row)
	var norms: Array = []
	for j: int in nv + 1:
		var row: Array = []
		for i: int in nu + 1:
			var l: int = i - 1 if i > 0 else (nu - 1 if ring else 0)
			var r: int = i + 1 if i < nu else (1 if ring else nu)
			# At a pole a whole row is one point: look one row further in.
			var k: int = clampi(j, 1, nv - 1) if ring and nv > 1 else j
			var du: Vector3 = rows[k][r] - rows[k][l]
			var dv: Vector3 = rows[mini(j + 1, nv)][i] - rows[maxi(j - 1, 0)][i]
			row.append(du.cross(dv).normalized())
		norms.append(row)
	return [rows, norms]


## A thin bent sheet with a back and edges: f(u, v) -> Vector3.
static func sheet(nu: int, nv: int, f: Callable, thick: float) -> ArrayMesh:
	var g: Array = _grid(nu, nv, f, false)
	var back: Array = []
	var away: Array = []
	for j: int in nv + 1:
		var row: Array = []
		var nr: Array = []
		for i: int in range(nu, -1, -1):
			row.append(g[0][j][i] - g[1][j][i] * thick)
			nr.append(-g[1][j][i])
		back.append(row)
		away.append(nr)
	var parts: Array = [_skinned(g[0], g[1]), _skinned(back, away)]
	var rim: Array = []
	for i: int in nu:
		rim.append([0, i])
	for j: int in nv:
		rim.append([j, nu])
	for i: int in range(nu, 0, -1):
		rim.append([nv, i])
	for j: int in range(nv, 0, -1):
		rim.append([j, 0])
	for k: int in rim.size():
		var p: Array = rim[k]
		var q: Array = rim[(k + 1) % rim.size()]
		var a: Vector3 = g[0][p[0]][p[1]]
		var b: Vector3 = g[0][q[0]][q[1]]
		var a2: Vector3 = a - g[1][p[0]][p[1]] * thick
		var b2: Vector3 = b - g[1][q[0]][q[1]] * thick
		var n: Vector3 = (b - a).cross(a - a2).normalized()
		parts.append([PackedVector3Array([a2, a, b, b2]), PackedVector3Array([n, n, n, n]), PackedInt32Array([0, 1, 2, 0, 2, 3])])
	return _mesh(parts)


## A closed skin: u goes once round, v from one end to the other.
static func sheet_closed(nu: int, nv: int, f: Callable) -> ArrayMesh:
	var g: Array = _grid(nu, nv, f, true)
	return _mesh([_skinned(g[0], g[1])])


## Turns a profile of Vector2(radius, y) round +y, from the bottom up. Corners sharper than about
## 40 degrees stay sharp. ribs/deep: a ridged edge; inside: seen from within; from/to: part of a turn.
static func lathe(prof: Array, sides: int = 24, ribs: int = 0, deep: float = 0.0, inside: bool = false, from: float = 0.0, to: float = 360.0) -> ArrayMesh:
	if inside:
		prof = prof.duplicate()
		prof.reverse()
	var parts: Array = []
	var out: Array[Vector2] = []
	for i: int in prof.size() - 1:
		var d: Vector2 = ((prof[i + 1] as Vector2) - (prof[i] as Vector2)).normalized()
		out.append(Vector2(d.y, -d.x))
	for i: int in prof.size() - 1:
		var n0: Vector2 = out[i]
		var n1: Vector2 = out[i]
		if i > 0 and out[i - 1].dot(out[i]) > 0.76:
			n0 = (out[i - 1] + out[i]).normalized()
		if i < out.size() - 1 and out[i + 1].dot(out[i]) > 0.76:
			n1 = (out[i + 1] + out[i]).normalized()
		var rows: Array = [[], []]
		var norms: Array = [[], []]
		for k: int in sides + 1:
			var a: float = deg_to_rad(lerpf(from, to, float(k) / sides))
			var s: float = 1.0 + (deep * cos(a * ribs) if ribs > 0 else 0.0)
			for e: int in 2:
				var p: Vector2 = prof[i + e]
				var n: Vector2 = n0 if e == 0 else n1
				rows[e].append(Vector3(sin(a) * p.x * s, p.y, cos(a) * p.x * s))
				var side := Vector3(sin(a), 0, cos(a))
				if ribs > 0:
					side = (side + Vector3(cos(a), 0, -sin(a)) * deep * ribs * sin(a * ribs)).normalized()
				norms[e].append((side * n.x + Vector3.UP * n.y).normalized())
		parts.append(_skinned(rows, norms))
	return _mesh(parts)


## A round bar along points. r may be one radius or one for each point.
static func tube(pts: Array, r: Variant, sides: int = 8, closed: bool = false) -> ArrayMesh:
	var n: int = pts.size()
	var rows: Array = []
	var norms: Array = []
	var side := Vector3.ZERO
	for i: int in n + (1 if closed else 0):
		var c: Vector3 = pts[i % n]
		var a: Vector3 = pts[(i - 1 + n) % n] if closed or i > 0 else c
		var b: Vector3 = pts[(i + 1) % n] if closed or i < n - 1 else c
		var t: Vector3 = (b - a).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - t * side.dot(t)).normalized()
		var up: Vector3 = t.cross(side)
		var rad: float = r if not r is Array else r[i % n]
		var row: Array = []
		var nr: Array = []
		for k: int in sides + 1:
			var d: Vector3 = side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			row.append(c + d * rad)
			nr.append(d)
		rows.append(row)
		norms.append(nr)
	var parts: Array = [_skinned(rows, norms)]
	if not closed:
		for e: int in [0, n - 1]:
			var t: Vector3 = ((pts[1] - pts[0]) * -1.0 if e == 0 else pts[n - 1] - pts[n - 2]).normalized()
			var v := PackedVector3Array([pts[e]])
			var nn := PackedVector3Array([t])
			var idx := PackedInt32Array()
			for k: int in sides + 1:
				v.append(rows[e][k])
				nn.append(t)
			for k: int in sides:
				idx.append_array([0, k + 1, k + 2] if e == 0 else [0, k + 2, k + 1])
			parts.append([v, nn, idx])
	return _mesh(parts)


## Two strands twisted round each other.
static func braid(pts: Array, r: float) -> ArrayMesh:
	var parts: Array = []
	for s: int in 2:
		var way: Array = []
		var turn: float = PI * s
		for i: int in pts.size():
			var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var side: Vector3 = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
			way.append(pts[i] + (side * cos(turn) + t.cross(side) * sin(turn)) * r * 0.62)
			turn += 0.95
		parts.append(ProcMesh.part(tube(way, r, 5)))
	return ProcMesh.merge(parts)


## A flat strap along points, `wide` across the axis `across`.
static func strap(pts: Array, wide: float, thick: float, across: Vector3) -> ArrayMesh:
	var n: int = pts.size() - 1
	return sheet(n, 1, func(u: float, v: float) -> Vector3: return pts[roundi(u * n)] + across * (v - 0.5) * wide, thick)


## Smooth points through the given ones.
static func _curve(pts: Array, steps: int) -> Array:
	var out: Array = []
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k: int in steps:
			out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], a, d, float(k) / steps))
	out.append(pts[-1])
	return out


## A line cut into short pieces, so it can lie on something round.
static func _line(pts: Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in pts.size() - 1:
		for k: int in steps:
			out.append((pts[i] as Vector2).lerp(pts[i + 1], float(k) / steps))
	out.append(pts[-1])
	return out


static func arc(c: Vector2, r: float, from: float, to: float, steps: int = 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in steps + 1:
		out.append(c + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / steps))) * r)
	return out


static func _leaf(c: Vector2, l: float, deg: float) -> PackedVector2Array:
	var d := Vector2.from_angle(deg_to_rad(deg)) * l
	return _line([c - d, c + d], 6)


## Drawn lines, flat and facing +z, or laid on a surface by map(Vector2) -> Vector3.
## leafy: each line is widest in the middle and ends in points.
static func ink(lines: Array, w: float, map: Callable = Callable(), leafy: bool = false) -> ArrayMesh:
	var parts: Array = []
	for l: PackedVector2Array in lines:
		var left: Array = []
		var right: Array = []
		var n: int = l.size()
		var loop: bool = n > 2 and l[0].is_equal_approx(l[n - 1])
		for i: int in n:
			var a: Vector2 = l[i - 1] if i > 0 else (l[n - 2] if loop else l[0])
			var b: Vector2 = l[i + 1] if i < n - 1 else (l[1] if loop else l[n - 1])
			var t0: Vector2 = (l[i] - a).normalized()
			var t1: Vector2 = (b - l[i]).normalized()
			var t: Vector2 = (t0 + t1).normalized()
			if t == Vector2.ZERO:
				t = t1 if t1 != Vector2.ZERO else t0
			var s: Vector2 = Vector2(-t.y, t.x) * w * 0.5 / maxf(0.55, t.dot(t1 if t1 != Vector2.ZERO else t0))
			if leafy:
				s *= sin(PI * lerpf(0.02, 0.98, float(i) / (n - 1)))
			left.append(_on(l[i] + s, map))
			right.append(_on(l[i] - s, map))
		for i: int in n - 1:
			var nn: Vector3 = ((right[i + 1] as Vector3) - (right[i] as Vector3)).cross((left[i] as Vector3) - (right[i] as Vector3)).normalized()
			parts.append([PackedVector3Array([right[i], left[i], left[i + 1], right[i + 1]]), PackedVector3Array([nn, nn, nn, nn]), PackedInt32Array([0, 1, 2, 0, 2, 3])])
	return _mesh(parts)


static func _on(p: Vector2, map: Callable) -> Vector3:
	return map.call(p) if map.is_valid() else Vector3(p.x, p.y, 0)


static func ngon(n: int, r: float, turn: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in n:
		out.append(Vector2.from_angle(TAU * i / n + deg_to_rad(turn)) * r)
	return out


static func round_rect(w: float, h: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Array in [[Vector2(1, 1), 0.0], [Vector2(-1, 1), 90.0], [Vector2(-1, -1), 180.0], [Vector2(1, -1), 270.0]]:
		for k: int in 4:
			out.append((c[0] as Vector2) * Vector2(w * 0.5 - r, h * 0.5 - r) + Vector2.from_angle(deg_to_rad(c[1] + k * 30.0)) * r)
	return out


## A flat shape in x and y, `depth` thick, its edges bevelled. Curves are shaded round.
static func slab(poly: PackedVector2Array, depth: float, bevel: float) -> ArrayMesh:
	if Geometry2D.is_polygon_clockwise(poly):  # its "clockwise" has y down
		poly = poly.duplicate()
		poly.reverse()
	var n: int = poly.size()
	var sides: Array[Vector2] = []
	for i: int in n:
		var d: Vector2 = (poly[(i + 1) % n] - poly[i]).normalized()
		sides.append(Vector2(d.y, -d.x))
	var inner := PackedVector2Array()
	for i: int in n:
		var a: Vector2 = sides[(i - 1 + n) % n]
		var b: Vector2 = sides[i]
		inner.append(poly[i] - (a + b).normalized() * bevel / maxf(0.45, (a + b).normalized().dot(b)))
	var parts: Array = []
	var h: float = depth * 0.5
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(inner)
	for s: float in [1.0, -1.0]:
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var idx := PackedInt32Array()
		for p: Vector2 in inner:
			v.append(Vector3(p.x, p.y, h * s))
			nn.append(Vector3(0, 0, s))
		for k: int in range(0, tri.size(), 3):
			var a: Vector2 = inner[tri[k]]
			var left: bool = (inner[tri[k + 1]] - a).cross(inner[tri[k + 2]] - a) > 0.0
			idx.append_array([tri[k], tri[k + 2], tri[k + 1]] if left == (s > 0.0) else [tri[k], tri[k + 1], tri[k + 2]])
		parts.append([v, nn, idx])
	for i: int in n:
		var j: int = (i + 1) % n
		var e: Vector2 = sides[i]
		var ea: Vector2 = (sides[(i - 1 + n) % n] + e).normalized() if sides[(i - 1 + n) % n].dot(e) > 0.7 else e
		var eb: Vector2 = (sides[j] + e).normalized() if sides[j].dot(e) > 0.7 else e
		var z: float = h - bevel
		# Three strips: the back bevel, the side, the front bevel.
		for q: Array in [[inner, -h, poly, -z, -0.7], [poly, -z, poly, z, 0.0], [poly, z, inner, h, 0.7]]:
			var na := Vector3(ea.x, ea.y, q[4] * 1.4).normalized()
			var nb := Vector3(eb.x, eb.y, q[4] * 1.4).normalized()
			var p0: PackedVector2Array = q[0]
			var p1: PackedVector2Array = q[2]
			parts.append([PackedVector3Array([Vector3(p0[i].x, p0[i].y, q[1]), Vector3(p1[i].x, p1[i].y, q[3]), Vector3(p1[j].x, p1[j].y, q[3]), Vector3(p0[j].x, p0[j].y, q[1])]),
				PackedVector3Array([na, na, nb, nb]), PackedInt32Array([0, 1, 2, 0, 2, 3])])
	return _mesh(parts)


## A plate with a hole through it. Both outlines must be seen whole from the middle.
static func pierced(outer: PackedVector2Array, hole: PackedVector2Array, depth: float) -> ArrayMesh:
	var angles: Array = []
	for p: Vector2 in outer + hole:
		angles.append(fposmod(p.angle(), TAU))
	angles.sort()
	var turns: Array = []
	for a: float in angles:
		if turns.is_empty() or a - float(turns[-1]) > 0.0005:
			turns.append(a)
	var h: float = depth * 0.5
	var n: int = turns.size()
	var o: Array[Vector2] = []
	var c: Array[Vector2] = []
	for a: float in turns:
		o.append(_reach(outer, a))
		c.append(_reach(hole, a))
	var parts: Array = []
	for i: int in n:
		var j: int = (i + 1) % n
		var quad := func(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
			var nn: Vector3 = (b - a).cross(e - a)
			if nn.length_squared() < 1e-12:
				nn = (d - b).cross(e - b)
			nn = nn.normalized()
			parts.append([PackedVector3Array([a, b, d, e]), PackedVector3Array([nn, nn, nn, nn]), PackedInt32Array([0, 2, 1, 0, 3, 2])])
		quad.call(Vector3(c[i].x, c[i].y, h), Vector3(o[i].x, o[i].y, h), Vector3(o[j].x, o[j].y, h), Vector3(c[j].x, c[j].y, h))
		quad.call(Vector3(o[i].x, o[i].y, -h), Vector3(c[i].x, c[i].y, -h), Vector3(c[j].x, c[j].y, -h), Vector3(o[j].x, o[j].y, -h))
		quad.call(Vector3(o[i].x, o[i].y, -h), Vector3(o[j].x, o[j].y, -h), Vector3(o[j].x, o[j].y, h), Vector3(o[i].x, o[i].y, h))
		quad.call(Vector3(c[j].x, c[j].y, -h), Vector3(c[i].x, c[i].y, -h), Vector3(c[i].x, c[i].y, h), Vector3(c[j].x, c[j].y, h))
	return _mesh(parts)


static func _reach(poly: PackedVector2Array, a: float) -> Vector2:
	var far: Vector2 = Vector2.from_angle(a) * 100.0
	for i: int in poly.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, far, poly[i], poly[(i + 1) % poly.size()])
		if hit != null:
			return hit
	var best: Vector2 = poly[0]  # the ray runs through a corner
	for p: Vector2 in poly:
		if absf(angle_difference(p.angle(), a)) < absf(angle_difference(best.angle(), a)):
			best = p
	return best


static func dome(r: float) -> Mesh:
	return ProcMesh.sphere(r, 8, 5)


## Copies of a mesh in a ring that faces +z.
static func ring_of(m: Mesh, n: int, r: float, z: float) -> ArrayMesh:
	var parts: Array = []
	for i: int in n:
		var a: float = TAU * i / n
		parts.append(ProcMesh.part(m, Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a) * r, sin(a) * r, z))))
	return ProcMesh.merge(parts)


## A stone: a ball pushed about, a little flat underneath.
static func pebble(half: Vector3, seed_: int, segs: int = 18) -> ArrayMesh:
	var f := FastNoiseLite.new()
	f.seed = seed_
	f.frequency = 0.9
	return sheet_closed(segs, segs / 2 + 1, func(u: float, v: float) -> Vector3:
		var t: float = v * PI
		var d := Vector3(sin(u * TAU) * sin(t), -cos(t), cos(u * TAU) * sin(t))
		var p: Vector3 = d * half * (1.0 + 0.55 * f.get_noise_3dv(d))
		p.y = maxf(p.y, -half.y * 0.8)
		return p)
