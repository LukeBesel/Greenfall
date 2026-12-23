extends RefCounted
## [late works] The Palm House's building: stone, iron and glass (palm_house.gd puts the parts together).
## House space: metres, +Y up, floor at y = 0, the door in the wall at z = 14, the round end about (0, -8).
## The plan is a U: `k` counts bays along it, 0..8 the right side from the door back, 8..22 round the
## end, 22..30 the left side forward again. `uf(k)` stands on the middle line looking outwards (+X).

const Geo := preload("res://planet/late/ochre/palm_house_geo.gd")

const Z_FRONT := 14.0
const Z_ROUND := -8.0
const BAY := 2.75
const K_END := 30.0
const R_OUT := 12.4
const R_NAVE := 6.0
const EAVES := 7.45
const NAVE_FOOT := 9.0
const LANTERN := 15.3
const DOOR_HALF := 2.0
const SPRING := 3.6
const ARCH_OUT := 2.95
const DECK := 2.6                  ## the gallery's floor
const RAMP_K := 4.6                ## the ramps start here (and at 30 - this)
const GALLERY := Vector2(7.72, 10.2)

const CREAM := Color("#879a8c")            ## the frame: a calm sage
const VERD := Color("#3f7568")             ## gutters, doors, roofs: a deeper verdigris
const BRONZE := Color("#4a4238")
const WOOD := Color("#9a6a43")

const POOL := Vector3(1.6, 8.2, -8.0)  ## half width, front, back


static func uf(k: float, y: float = 0.0) -> Transform3D:
	if k <= 8.0:
		return Transform3D(Basis.IDENTITY, Vector3(0, y, Z_FRONT - BAY * k))
	if k >= 22.0:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, y, Z_ROUND + BAY * (k - 22.0)))
	return Transform3D(Basis(Vector3.UP, (k - 8.0) / 14.0 * PI), Vector3(0, y, Z_ROUND))


static func at(k: float, r: float, y: float = 0.0) -> Vector3:
	return uf(k) * Vector3(r, y, 0)


static func k_of(z: float) -> float:
	return (Z_FRONT - z) / BAY


## The bays from k0 to k1: one step along a straight side, `fine` a bay round the end.
static func ks(k0: float, k1: float, fine: int = 2) -> PackedFloat32Array:
	var out := PackedFloat32Array([k0])
	for i: int in 14 * fine + 1:
		var k: float = 8.0 + float(i) / fine
		if k > k0 + 0.01 and k < k1 - 0.01:
			out.append(k)
	out.append(k1)
	return out


static func frames(k0: float = 0.0, k1: float = K_END, fine: int = 2) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k: float in ks(k0, k1, fine):
		out.append(uf(k))
	return out


static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func aisle(steps: int = 9) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(R_OUT, 1.1), Vector2(R_OUT, 2.4)])
	for i: int in steps + 1:
		var a: float = PI * 0.5 * i / steps
		out.append(Vector2(R_NAVE + (R_OUT - R_NAVE) * cos(a), 3.4 + (EAVES - 3.4) * sin(a)))
	return out


## The nave's roof: full at the shoulder, then drawn in and up to the lantern.
static func nave(steps: int = 3) -> PackedVector2Array:
	var p: Array[Vector2] = [Vector2(5.95, 8.2), Vector2(6.0, NAVE_FOOT), Vector2(6.12, 10.0), Vector2(5.72, 11.3), Vector2(4.75, 12.45),
		Vector2(3.35, 13.3), Vector2(2.05, 13.95), Vector2(1.2, 14.6), Vector2(0.8, LANTERN), Vector2(0.75, 16.0)]
	var out := PackedVector2Array([p[1]])
	for i: int in range(1, p.size() - 2):
		for j: int in range(1, steps + 1):
			out.append(p[i].cubic_interpolate(p[i + 1], p[i - 1], p[i + 2], float(j) / steps))
	return out


## Height of the roof over x in the front wall.
static func roof_at(x: float) -> float:
	x = absf(x)
	var line: PackedVector2Array = aisle() if x > R_NAVE else nave()
	for i: int in line.size() - 1:
		if line[i].x >= x and line[i + 1].x <= x and line[i].x > line[i + 1].x:
			return lerpf(line[i].y, line[i + 1].y, (line[i].x - x) / (line[i].x - line[i + 1].x))
	return line[line.size() - 1].y if x < 1.0 else NAVE_FOOT


## Frames along a rib: x out of the house, y along the house.
static func rib_frames(line: PackedVector2Array) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in line.size():
		var t: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		out.append(Transform3D(Basis(Vector3(t.y, -t.x, 0), Vector3(0, 0, -1), Vector3(t.x, t.y, 0)), Vector3(line[i].x, line[i].y, 0)))
	return out


static func iron() -> RefCounted:
	var g: RefCounted = Geo.new()
	g.painted = true
	g.paint = Color(CREAM, 0.0)
	g.col = Color(0, 1, 0.5, 1)
	return g


## A square bar from a to b; `out` is the way its thickness d points, w its width.
static func bar(g: RefCounted, a: Vector3, b: Vector3, out: Vector3, w: float, d: float, ends: bool = false) -> void:
	var t: Vector3 = (b - a).normalized()
	var x: Vector3 = (out - t * out.dot(t)).normalized()
	var bs := Basis(x, t.cross(x), t)
	var f: Array[Transform3D] = [Transform3D(bs, a), Transform3D(bs, b)]
	g.sweep(f, rect(-d * 0.5, -w * 0.5, d * 0.5, w * 0.5), true, PackedFloat32Array(), ends)


# --- Iron -------------------------------------------------------------------------------------

## One half arch: aisle rib, column, clerestory post, nave rib. Stands at uf(k).
## `column`: false for the three over the cascade, which rest on the long beam.
static func half_rib(low: bool, column: bool = true) -> RefCounted:
	var g: RefCounted = iron()
	var a: Array[Transform3D] = rib_frames(aisle(6 if low else 9))
	var nv: Array[Transform3D] = rib_frames(nave(1 if low else 2))
	for f: Array[Transform3D] in [a, nv]:
		# Sides 0 and 2 of a section are its flanks, 1 the outer face, 3 the inner.
		if low:
			g.sweep(f, rect(-0.28, -0.05, 0.07, 0.05))
		else:
			g.sweep(f, rect(0.0, -0.07, 0.07, 0.07), true, PackedFloat32Array(), false, PackedInt32Array([3]))
			g.sweep(f, rect(-0.27, -0.02, 0.0, 0.02), true, PackedFloat32Array(), false, PackedInt32Array([1, 3]))
			g.sweep(f, rect(-0.31, -0.06, -0.265, 0.06), true, PackedFloat32Array(), false, PackedInt32Array([1]))
	# The post of the clerestory, between the aisle's roof and the nave's.
	bar(g, Vector3(R_NAVE - 0.1, EAVES - 0.15, 0), Vector3(R_NAVE - 0.1, NAVE_FOOT + 0.05, 0), Vector3.RIGHT, 0.12, 0.26)
	if not column:
		return g
	# The column.
	var s: int = 5
	var x := KitMesh.xf(Vector3(R_NAVE - 0.1, 0, 0))
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.115, 0.7, 0), Vector3(0.095, 6.2, 0)]), s), x)
	g.paint = Color(VERD, 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0.0, 0), Vector3(0.24, 0.5, 0), Vector3(0.15, 0.58, 0), Vector3(0.17, 0.64, 0), Vector3(0.1, 0.74, 0)]), s), x)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.09, 6.15, 0), Vector3(0.14, 6.22, 0), Vector3(0.105, 6.34, 0), Vector3(0.12, 6.7, 0), Vector3(0.24, 7.0, 0), Vector3(0.24, 7.1, 0)]), s), x)
	g.paint = Color(CREAM, 0.0)
	bar(g, Vector3(R_NAVE - 0.1, 7.05, 0), Vector3(R_NAVE - 0.1, EAVES + 0.02, 0), Vector3.RIGHT, 0.2, 0.22)
	if low:
		return g
	# Curved brackets: into the aisle, up to the nave's rib and along the row of columns.
	for dir: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var line: Array[Transform3D] = []
		var reach: float = 1.15 if dir == Vector3.RIGHT else 0.56
		var rise: float = 1.05 if dir == Vector3.RIGHT else 0.62
		for i: int in 4:
			var t: float = PI * 0.5 * i / 3.0
			var p: Vector3 = Vector3(R_NAVE - 0.1, EAVES - 0.2 - rise, 0) + dir * (0.1 + reach * (1.0 - cos(t))) + Vector3.UP * rise * sin(t)
			var tan: Vector3 = (dir * sin(t) + Vector3.UP * cos(t)).normalized()
			var o: Vector3 = dir.cross(Vector3.UP)
			line.append(Transform3D(Basis(tan.cross(o), o, tan), p))
		g.sweep(line, rect(-0.03, -0.025, 0.03, 0.025), true, PackedFloat32Array(), false, PackedInt32Array([1]))
	# Bolted foot of the rib on the wall, and a shoe where the nave's rib lands.
	g.box(Vector3(0.34, 0.12, 0.3), KitMesh.xf(Vector3(R_OUT - 0.1, 1.14, 0)), 0.02)
	return g


## The glazing bars you can touch: every second one of those the glass shader draws.
static func aisle_bar() -> RefCounted:
	var g: RefCounted = iron()
	g.sweep(rib_frames(aisle(5)), rect(-0.05, -0.016, 0.03, 0.016), true, PackedFloat32Array(), false, PackedInt32Array([3]))
	return g


## Everything of the frame that runs along the house, the front wall's iron, the crown and the door.
static func iron_work(low: bool) -> RefCounted:
	var g: RefCounted = iron()
	var u: Array[Transform3D] = frames(0, K_END, 1 if low else 2)
	g.sweep(u, rect(R_OUT - 0.14, 1.09, R_OUT + 0.1, 1.2))                      # sill
	g.sweep(u, rect(R_OUT - 0.09, 3.33, R_OUT + 0.06, 3.43))                    # rail at the bend
	var a: PackedVector2Array = aisle(9)
	for i: int in [5, 8]:
		g.sweep(u, rect(a[i].x - 0.11, a[i].y - 0.09, a[i].x + 0.03, a[i].y + 0.01), true, PackedFloat32Array(), false, PackedInt32Array([1]))
	g.sweep(u, rect(R_NAVE - 0.22, EAVES - 0.2, R_NAVE + 0.04, EAVES + 0.06))   # the long beam over the columns
	g.sweep(u, rect(R_NAVE - 0.2, 6.86, R_NAVE - 0.12, 6.94), true, PackedFloat32Array(), false, PackedInt32Array([2]))
	var nv: PackedVector2Array = nave(3)
	for i: int in [6, 11, 16]:
		if i < nv.size():
			g.sweep(u, rect(nv[i].x - 0.12, nv[i].y - 0.1, nv[i].x + 0.03, nv[i].y), true, PackedFloat32Array(), false, PackedInt32Array([1]))
	g.sweep(u, rect(0.62, LANTERN - 0.12, 0.92, LANTERN + 0.06))
	# Posts of the long beam's lattice.
	if not low:
		for i: int in 8 * 6 + 1:
			for side: float in [1.0, -1.0]:
				var z: float = Z_FRONT - i * BAY / 6.0
				bar(g, Vector3(side * (R_NAVE - 0.16), 6.9, z), Vector3(side * (R_NAVE - 0.16), EAVES - 0.18, z - (BAY / 6.0 if i % 2 == 0 else -BAY / 6.0) * (0.0 if i == 0 or i == 48 else 1.0)), Vector3.RIGHT, 0.028, 0.028)
	g.paint = Color(VERD, 0.0)
	# Gutters, half round, with their pipes.
	var gut := PackedVector2Array()
	for i: int in 5:
		var t: float = PI + PI * i / 4.0
		gut.append(Vector2(R_NAVE + 0.17 + cos(t) * 0.14, NAVE_FOOT + 0.05 + sin(t) * 0.14))
	gut.append(Vector2(R_NAVE + 0.27, NAVE_FOOT + 0.05))
	gut.append(Vector2(R_NAVE + 0.07, NAVE_FOOT + 0.05))
	g.sweep(u, gut)
	for k: int in range(1, 30, 2):
		var f: Transform3D = uf(k)
		g.rod(f * Vector3(R_NAVE + 0.14, NAVE_FOOT, 0.14), f * Vector3(R_NAVE + 0.14, EAVES + 0.02, 0.14), 0.035, 6)
	_lantern(g, low)
	_front(g, low)
	if not low:
		_vents(g)
	return g


## The glazed ridge: a small roof, and a crest of spears along it.
static func _lantern(g: RefCounted, low: bool) -> void:
	var line: Array[Transform3D] = []
	for z: float in [Z_FRONT + 0.25, Z_ROUND]:
		line.append(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
	g.paint = Color(VERD, 0.0)
	var cap := PackedVector2Array([Vector2(-0.95, 15.98), Vector2(-0.95, 15.92), Vector2(0.95, 15.92), Vector2(0.95, 15.98),
		Vector2(0.6, 16.12), Vector2(0.28, 16.36), Vector2(0.09, 16.62), Vector2(-0.09, 16.62), Vector2(-0.28, 16.36), Vector2(-0.6, 16.12)])
	g.sweep(line, cap, true, PackedFloat32Array(), true)
	var spear: Array = KitMesh.lathe(PackedVector3Array([Vector3(0.022, 0, 0), Vector3(0.018, 0.2, 0), Vector3(0.05, 0.25, 0), Vector3(0.0, 0.52, 0)]), 5)
	var n: int = 10 if low else 18
	for i: int in n:
		g.prim(spear, KitMesh.xf(Vector3(0, 16.6, lerpf(Z_FRONT + 0.1, -5.6, float(i) / (n - 1)))))
	bar(g, Vector3(0, 16.72, Z_FRONT + 0.1), Vector3(0, 16.72, -5.7), Vector3.UP, 0.03, 0.03)
	g.paint = Color(CREAM, 0.0)
	for i: int in 9:
		for side: float in [-1.0, 1.0]:
			var z: float = Z_FRONT - i * BAY
			bar(g, Vector3(side * 0.78, LANTERN, z), Vector3(side * 0.78, 15.95, z), Vector3(side, 0, 0), 0.08, 0.08)


## Stage 1 closes the round end with a small copper cap.
static func cap(low: bool) -> RefCounted:
	var g: RefCounted = iron()
	g.paint = Color(VERD, 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.7, 15.86, 0), Vector3(1.06, 15.9, 0), Vector3(1.06, 15.98, 0), Vector3(0.7, 16.22, 0), Vector3(0.32, 16.55, 0), Vector3(0.12, 16.8, 0), Vector3(0.16, 16.92, 0), Vector3(0.05, 17.02, 0), Vector3(0.0, 17.6, 0)]), 10 if low else 18), KitMesh.xf(Vector3(0, 0, Z_ROUND)))
	return g


const DOME_R := 3.2
const DOME_BARS := 16
## The dome's glass above the drum: radius, height.
const DOME: PackedVector2Array = [Vector2(3.26, 17.2), Vector2(3.34, 17.9), Vector2(3.2, 18.7), Vector2(2.82, 19.5), Vector2(2.2, 20.25), Vector2(1.4, 20.9), Vector2(1.0, 21.15)]


## Stage 2, over the round end: the lantern dome. A tall glazed drum, a copper cornice, a dome of ribs and glass and
## a copper cap with a long spire. By night it is lit from inside.
static func dome_iron(low: bool) -> RefCounted:
	var g: RefCounted = iron()
	var t := KitMesh.xf(Vector3(0, 0, Z_ROUND))
	var o := Vector3(0, 0, Z_ROUND)
	var sides: int = 16 if low else 24
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(3.5, 12.95, 0), Vector3(3.62, 13.1, 0), Vector3(3.62, 13.4, 0), Vector3(3.42, 13.5, 0), Vector3(3.36, 13.72, 0), Vector3(3.08, 13.72, 0), Vector3(3.08, 13.3, 0)]), sides), t)
	for i: int in DOME_BARS:
		var a: float = TAU * i / DOME_BARS
		var d := Vector3(cos(a), 0, sin(a))
		bar(g, o + d * (DOME_R + 0.05) + Vector3(0, 13.7, 0), o + d * (DOME_R + 0.05) + Vector3(0, 16.95, 0), d, 0.13, 0.17)
		var fr: Array[Transform3D] = rib_frames(DOME)
		var turn := t * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		for j: int in fr.size():
			fr[j] = turn * fr[j]
		g.sweep(fr, rect(-0.08, -0.045, 0.06, 0.045))
	var ring := func(r: float, y: float, w: float) -> void:
		g.prim(KitMesh.lathe(PackedVector3Array([Vector3(r - w, y - w, 0), Vector3(r + w, y - w, 0), Vector3(r + w, y + w, 0), Vector3(r - w, y + w, 0)]), sides), t)
	ring.call(DOME_R + 0.04, 15.75, 0.05)
	ring.call(3.2, 18.72, 0.05)
	ring.call(2.2, 20.26, 0.05)
	g.paint = Color(VERD, 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(3.08, 16.85, 0), Vector3(3.36, 16.88, 0), Vector3(3.5, 17.0, 0), Vector3(3.84, 17.08, 0), Vector3(3.88, 17.2, 0), Vector3(3.6, 17.28, 0), Vector3(3.3, 17.34, 0), Vector3(3.2, 17.34, 0)]), sides), t)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.95, 21.05, 0), Vector3(1.26, 21.06, 0), Vector3(1.28, 21.2, 0), Vector3(1.02, 21.34, 0), Vector3(0.86, 21.7, 0), Vector3(0.5, 22.15, 0), Vector3(0.27, 22.7, 0), Vector3(0.15, 23.3, 0),
		Vector3(0.28, 23.42, 0), Vector3(0.32, 23.58, 0), Vector3(0.24, 23.76, 0), Vector3(0.07, 23.86, 0), Vector3(0.055, 24.4, 0), Vector3(0.12, 24.5, 0), Vector3(0.05, 24.6, 0), Vector3(0.0, 25.8, 0)]), 10 if low else 18), t)
	return g


static func dome_glass(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var n: int = DOME_BARS if low else DOME_BARS * 2
	var line := PackedVector2Array([Vector2(DOME_R, 13.7), Vector2(DOME_R, 16.95)])
	line.append_array(DOME)
	var y: float = 0.0
	for i: int in line.size() - 1:
		var step: Vector2 = line[i + 1] - line[i]
		if i != 1:  # the cornice covers the step from drum to dome
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			var nn := PackedVector3Array()
			var ua := PackedVector2Array()
			var ub := PackedVector2Array()
			for k: int in n + 1:
				var d := Vector3(cos(TAU * k / n), 0, sin(TAU * k / n))
				a.append(d * line[i].x + Vector3(0, line[i].y, Z_ROUND))
				b.append(d * line[i + 1].x + Vector3(0, line[i + 1].y, Z_ROUND))
				nn.append((d * step.y - Vector3.UP * step.x).normalized())
				ua.append(Vector2(k * 32.0 / n, y))
				ub.append(Vector2(k * 32.0 / n, y + step.length()))
			g.block = Vector2(TAU * (line[i].x + line[i + 1].x) * 0.5 / 32.0, 1.05)
			g.strip(a, b, nn, nn, ua, ub, AQUA if i == 0 else CLEAR, AQUA if i == 0 else CLEAR)
		y += step.length()
	return g


## The front wall: mullions, the fan over the door, the beam under it and a spire on the gable.
static func _front(g: RefCounted, low: bool) -> void:
	var z: float = Z_FRONT
	g.paint = Color(CREAM, 0.0)
	for side: float in [-1.0, 1.0]:
		bar(g, Vector3(side * 3.0, 1.14, z), Vector3(side * (R_OUT + 0.05), 1.14, z), Vector3.UP, 0.24, 0.11)
		bar(g, Vector3(side * 3.0, SPRING, z), Vector3(side * (R_OUT - 0.02), SPRING, z), Vector3.UP, 0.16, 0.1)
		for x: float in [4.15, 7.83, 9.66, 11.5]:
			var top: float = NAVE_FOOT if x < R_NAVE else roof_at(x)
			bar(g, Vector3(side * x, 1.15, z), Vector3(side * x, top, z), Vector3.BACK, 0.07, 0.15)
		if not low:
			for i: int in range(7, 27):
				var x: float = i * BAY / 6.0
				if i % 2 == 1 or absf(x - 4.15) < 0.3 or absf(x - 7.83) < 0.3 or absf(x - 9.66) < 0.3 or absf(x - 11.5) < 0.3:
					continue
				bar(g, Vector3(side * x, 1.15, z), Vector3(side * x, minf(roof_at(x), NAVE_FOOT if x < R_NAVE else 99.0), z), Vector3.BACK, 0.03, 0.08)
		bar(g, Vector3(side * R_NAVE, EAVES, z), Vector3(side * 2.2, EAVES, z), Vector3.UP, 0.14, 0.1)
	bar(g, Vector3(-R_NAVE - 0.1, NAVE_FOOT, z), Vector3(R_NAVE + 0.1, NAVE_FOOT, z), Vector3.UP, 0.34, 0.3, true)
	g.paint = Color(VERD, 0.0)
	bar(g, Vector3(-R_NAVE - 0.2, NAVE_FOOT + 0.2, z + 0.03), Vector3(R_NAVE + 0.2, NAVE_FOOT + 0.2, z + 0.03), Vector3.UP, 0.44, 0.09, true)
	bar(g, Vector3(-R_NAVE - 0.1, NAVE_FOOT - 0.18, z + 0.03), Vector3(R_NAVE + 0.1, NAVE_FOOT - 0.18, z + 0.03), Vector3.UP, 0.4, 0.06, true)
	g.paint = Color(CREAM, 0.0)
	# Two arcs of the fan and its spokes.
	var ring := func(r: float, w: float) -> void:
		var fr: Array[Transform3D] = []
		for i: int in 21:
			var a: float = PI * i / 20.0
			fr.append(Transform3D(Basis(Vector3(cos(a), sin(a), 0), Vector3.BACK, Vector3(-sin(a), cos(a), 0)), Vector3(0, NAVE_FOOT + 0.05, z)))
		g.sweep(fr, rect(r - w, -0.09, r + w, 0.09))
	ring.call(1.5, 0.06)
	ring.call(3.3, 0.05)
	for i: int in range(1, 12):
		var a: float = PI * i / 12.0
		var d := Vector3(cos(a), sin(a), 0)
		var o := Vector3(0, NAVE_FOOT + 0.05, z)
		bar(g, o + d * 1.5, o + d * (fan_reach(a) - 0.03), Vector3.BACK, 0.05 if i % 2 == 0 else 0.035, 0.13)
	# Gable spire.
	g.paint = Color(VERD, 0.0)
	g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0.16, 16.5, 0), Vector3(0.1, 16.8, 0), Vector3(0.2, 16.95, 0), Vector3(0.22, 17.05, 0), Vector3(0.14, 17.2, 0), Vector3(0.045, 17.3, 0), Vector3(0.0, 18.5, 0)]), 10), KitMesh.xf(Vector3(0, 0, z + 0.16)))
	_door(g)


## How far the fan reaches at an angle, from its middle to the nave's roof.
static func fan_reach(a: float) -> float:
	var o := Vector2(0, NAVE_FOOT + 0.05)
	var d := Vector2(absf(cos(a)), sin(a))
	var line: PackedVector2Array = nave()
	line.append(Vector2(0, line[line.size() - 1].y))
	for i: int in line.size() - 1:
		var hit: Variant = Geometry2D.segment_intersects_segment(o, o + d * 20.0, line[i], line[i + 1])
		if hit != null:
			return o.distance_to(hit)
	return R_NAVE


## The height of a door leaf `u` metres from its hinges.
static func _leaf_top(u: float) -> float:
	return SPRING - 0.06 + sqrt(maxf(0.0, 3.76 - pow(1.94 - u, 2.0)))


static func _leaf(side: float) -> Transform3D:
	var a: float = deg_to_rad(80.0)
	var x := Vector3(side * cos(a), 0, sin(a))
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(side * 2.04, 0.03, 15.4))


static func _door(g: RefCounted) -> void:
	for side: float in [-1.0, 1.0]:
		var t: Transform3D = _leaf(side)
		var B := func(a: Vector3, b: Vector3, w: float, d: float) -> void:
			bar(g, t * a, t * b, t.basis.z, w, d)
		g.paint = Color(VERD, 0.0)
		B.call(Vector3(0.05, 0, 0), Vector3(0.05, _leaf_top(0.05), 0), 0.1, 0.09)
		B.call(Vector3(1.88, 0, 0), Vector3(1.88, _leaf_top(1.88), 0), 0.1, 0.09)
		for y: float in [0.09, 1.12, 2.4, 3.55]:
			B.call(Vector3(0.05, y, 0), Vector3(1.9, y, 0), 0.13 if y < 2.0 else 0.08, 0.085)
		var last := Vector3(0.02, _leaf_top(0.02), 0)
		for i: int in range(1, 9):
			var u: float = 1.92 * i / 8.0
			var p := Vector3(u, _leaf_top(u), 0)
			B.call(last, p, 0.1, 0.088)
			last = p
		g.box(Vector3(1.74, 0.9, 0.035), t * KitMesh.xf(Vector3(0.96, 0.6, 0)), 0.012)
		g.paint = Color(CREAM, 0.0)
		for f: float in [-1.0, 1.0]:
			g.box(Vector3(1.36, 0.6, 0.02), t * KitMesh.xf(Vector3(0.96, 0.6, f * 0.022)), 0.008)
		for u: float in [0.66, 1.28]:
			B.call(Vector3(u, 1.15, 0), Vector3(u, _leaf_top(u), 0), 0.03, 0.05)
		g.paint = Color(BRONZE, 0.0)
		for y: float in [0.5, 2.0, 3.3]:
			g.prim(KitMesh.lathe(PackedVector3Array([Vector3(0, -0.13, 0), Vector3(0.036, -0.12, 0), Vector3(0.036, 0.12, 0), Vector3(0, 0.15, 0)]), 8), t * KitMesh.xf(Vector3(-0.02, y, -0.02)))
			for f: float in [-1.0, 1.0]:
				g.box(Vector3(0.5, 0.055, 0.012), t * KitMesh.xf(Vector3(0.24, y, f * 0.05)), 0.004)
		for f: float in [-1.0, 1.0]:
			g.rod(t * Vector3(1.88, 1.35, f * 0.1), t * Vector3(1.88, 1.95, f * 0.1), 0.018, 6)
			for y: float in [1.4, 1.9]:
				g.rod(t * Vector3(1.88, y, f * 0.03), t * Vector3(1.88, y, f * 0.1), 0.012, 5)


## Top-hung sashes in the clerestory, standing open a hand's breadth.
static func _vents(g: RefCounted) -> void:
	g.paint = Color(CREAM, 0.0)
	for i: int in 8:
		for side: float in [-1.0, 1.0]:
			var z: float = Z_FRONT - (i + 0.5) * BAY
			var o := Vector3(side, 0, 0)
			var top := Vector3(side * (R_NAVE + 0.05), NAVE_FOOT - 0.14, z)
			var foot := Vector3(side * (R_NAVE + 0.42), EAVES + 0.34, z)
			for q: float in [-0.9, 0.0, 0.9]:
				bar(g, top + Vector3(0, 0, q), foot + Vector3(0, 0, q), o, 0.045, 0.05)
			for p: Vector3 in [top, foot]:
				bar(g, p + Vector3(0, 0, -0.92), p + Vector3(0, 0, 0.92), o, 0.05, 0.05)
			for q: float in [-0.7, 0.7]:
				g.rod(Vector3(side * (R_NAVE - 0.02), EAVES + 0.5, z + q), foot + Vector3(0, 0.05, q), 0.012, 4)


# --- Glass ------------------------------------------------------------------------------------

## A wall of panes along the plan. `bars`: panes a bay on the straight sides and round the end.
static func _panes(g: RefCounted, line: PackedVector2Array, bars: Vector2, lap: float, tint: Color, fine: int) -> void:
	var kk: PackedFloat32Array = ks(0, K_END, fine)
	var y: float = 0.0
	var ns := PackedVector2Array()
	for i: int in line.size():
		var t: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		ns.append(Vector2(t.y, -t.x))
	for i: int in line.size() - 1:
		var rows: Array = []
		for j: int in 2:
			var p: Vector2 = line[i + j]
			var pts := PackedVector3Array()
			var nn := PackedVector3Array()
			var uu := PackedVector2Array()
			var u2 := PackedVector2Array()
			var yy: float = y + (line[i].distance_to(line[i + 1]) if j == 1 else 0.0)
			for k: float in kk:
				var f: Transform3D = uf(k)
				pts.append(f * Vector3(p.x, p.y, 0))
				nn.append(f.basis * Vector3(ns[i + j].x, ns[i + j].y, 0))
				uu.append(Vector2(minf(k, 8.0) * bars.x + clampf(k - 8.0, 0.0, 14.0) * bars.y + maxf(k - 22.0, 0.0) * bars.x, yy))
				u2.append(Vector2(BAY / bars.x if k < 8.0 or k > 22.0 else PI * p.x / 14.0 / bars.y, lap))
			rows.append([pts, nn, uu, u2])
		var base: int = g.uv2.size()
		g.strip(rows[0][0], rows[1][0], rows[0][1], rows[1][1], rows[0][2], rows[1][2], tint, tint)
		for j: int in kk.size():
			g.uv2[base + j] = rows[0][3][j]
			g.uv2[base + kk.size() + j] = rows[1][3][j]
		y += line[i].distance_to(line[i + 1])


## A flat piece of the front wall over the points xs, from y0(x) to y1(x).
static func _sheet(g: RefCounted, xs: PackedFloat32Array, y0: Callable, y1: Callable, tint: Color, lap: float = 0.9) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var nn := PackedVector3Array()
	var ua := PackedVector2Array()
	var ub := PackedVector2Array()
	for x: float in xs:
		a.append(Vector3(x, y0.call(x), Z_FRONT))
		b.append(Vector3(x, maxf(y1.call(x), y0.call(x)), Z_FRONT))
		nn.append(Vector3.BACK)
		ua.append(Vector2(x / (BAY / 6.0), a[a.size() - 1].y))
		ub.append(Vector2(x / (BAY / 6.0), b[b.size() - 1].y))
	g.block = Vector2(BAY / 6.0, lap)
	g.strip(a, b, nn, nn, ua, ub, tint, tint)


const CLEAR := Color(0.8, 0.93, 0.92, 0.0)
const AQUA := Color(0.45, 0.8, 0.76, 0.32)
const AMBER := Color(0.98, 0.7, 0.32, 0.8)
const ROSE := Color(0.92, 0.55, 0.42, 0.45)


## The panes low enough to walk into: solid.
static func glass_low() -> RefCounted:
	var g: RefCounted = Geo.new()
	_panes(g, PackedVector2Array([Vector2(R_OUT, 1.15), Vector2(R_OUT, 3.4)]), Vector2(6, 6), 1.12, CLEAR, 1)
	for side: float in [-1.0, 1.0]:
		_sheet(g, PackedFloat32Array([side * 2.95, side * R_OUT]), func(_x: float) -> float: return 1.15, func(_x: float) -> float: return SPRING, CLEAR, 1.2)
	return g


static func glass_high(low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	var fine: int = 1 if low else 2
	_panes(g, aisle(6 if low else 9).slice(2), Vector2(6, 6), 0.8, CLEAR, fine)
	_panes(g, PackedVector2Array([Vector2(R_NAVE, EAVES + 0.05), Vector2(R_NAVE, NAVE_FOOT)]), Vector2(6, 4), 0.78, AQUA, fine)
	_panes(g, nave(2), Vector2(6, 4), 0.8, CLEAR, fine)
	_panes(g, PackedVector2Array([Vector2(0.78, LANTERN), Vector2(0.78, 15.95)]), Vector2(6, 1), 0.7, AQUA, 1)
	# The front, between door, beam and roof.
	for side: float in [-1.0, 1.0]:
		var xs := PackedFloat32Array()
		for i: int in 17:
			xs.append(side * lerpf(R_NAVE + 0.001, R_OUT, sin(PI * 0.5 * i / 16.0)))
		_sheet(g, xs, func(_x: float) -> float: return SPRING, func(x: float) -> float: return roof_at(x), CLEAR)
		_sheet(g, PackedFloat32Array([side * ARCH_OUT, side * R_NAVE]), func(_x: float) -> float: return SPRING, func(_x: float) -> float: return EAVES, CLEAR)
	var mid := PackedFloat32Array()
	for i: int in 17:
		mid.append(-ARCH_OUT * cos(PI * i / 16.0))
	_sheet(g, mid, func(x: float) -> float: return SPRING + sqrt(maxf(0.0, ARCH_OUT * ARCH_OUT - x * x)), func(_x: float) -> float: return EAVES, CLEAR)
	_sheet(g, PackedFloat32Array([-R_NAVE, R_NAVE]), func(_x: float) -> float: return EAVES, func(_x: float) -> float: return NAVE_FOOT, AQUA, 0.78)
	# The fan over the door: a half sun of amber glass, a rose ring, then clear rays to the roof.
	var n: int = 48
	for ring: int in 3:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var nn := PackedVector3Array()
		var ua := PackedVector2Array()
		var ub := PackedVector2Array()
		var r0: float = [0.02, 1.5, 3.3][ring]
		for i: int in n + 1:
			var ang: float = PI * i / n
			var d := Vector3(cos(ang), sin(ang), 0)
			var o := Vector3(0, NAVE_FOOT + 0.05, Z_FRONT)
			var r1: float = [1.5, 3.3, maxf(fan_reach(ang), 3.31)][ring]
			a.append(o + d * r0)
			b.append(o + d * r1)
			nn.append(Vector3.BACK)
			var ph: float = i / float(n) * [12.0, 24.0, 24.0][ring]
			ua.append(Vector2(ph, r0))
			ub.append(Vector2(ph, r1))
		g.block = Vector2([PI * 1.0 / 12.0, PI * 2.4 / 24.0, PI * 4.6 / 24.0][ring], [0.75, 0.9, 1.1][ring])
		var tone: Color = [AMBER, ROSE, CLEAR][ring]
		g.strip(a, b, nn, nn, ua, ub, tone, tone)
	# Door leaves.
	for side: float in [-1.0, 1.0]:
		var t: Transform3D = _leaf(side)
		var la := PackedVector3Array()
		var lb := PackedVector3Array()
		var ln := PackedVector3Array()
		var lu := PackedVector2Array()
		var lw := PackedVector2Array()
		for i: int in 9:
			var u: float = 0.05 + 1.83 * i / 8.0
			la.append(t * Vector3(u, 1.15, 0))
			lb.append(t * Vector3(u, _leaf_top(u), 0))
			ln.append(t.basis.z)
			lu.append(Vector2(u / 0.62 - 0.065, 1.15))
			lw.append(Vector2(u / 0.62 - 0.065, _leaf_top(u)))
		g.block = Vector2(0.62, 1.2)
		g.strip(la, lb, ln, ln, lu, lw, CLEAR, CLEAR)
	return g


# --- Stone ------------------------------------------------------------------------------------

const WALL: PackedVector2Array = [Vector2(-0.24, -2.2), Vector2(0.5, -2.2), Vector2(0.5, -0.3), Vector2(0.34, -0.16), Vector2(0.34, 0.92), Vector2(0.43, 0.97),
	Vector2(0.43, 1.09), Vector2(-0.32, 1.09), Vector2(-0.32, 0.97), Vector2(-0.24, 0.92)]


static func _off(s: PackedVector2Array, x: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in s:
		out.append(p + Vector2(x, 0))
	return out


static func stone(stage: int, low: bool) -> RefCounted:
	var g: RefCounted = Geo.new()
	g.col = Color(0, 1, 1, 1)
	g.block = Vector2(0.92, 0.42)
	g.sweep(frames(0, K_END, 1 if low else 2), _off(WALL, R_OUT))
	for side: float in [-1.0, 1.0]:
		var f: Array[Transform3D] = []
		for x: float in ([3.0, R_OUT + 0.3] if side > 0.0 else [-R_OUT - 0.3, -3.0]):
			f.append(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0, Z_FRONT)))
		g.sweep(f, WALL)
	g.block = Vector2.ZERO
	# A pier under every rib.
	for k: int in 31:
		var t: Transform3D = uf(k)
		if k == 0 or k == 30:
			t.origin.z += 0.05
		var wide: float = 0.98 if k == 0 or k == 30 else 0.62
		g.box(Vector3(0.86, 3.3, wide), t * KitMesh.xf(Vector3(R_OUT + 0.16, -0.58, 0)), 0.05)
		if not low:
			g.box(Vector3(1.0, 0.14, wide + 0.14), t * KitMesh.xf(Vector3(R_OUT + 0.17, 1.12, 0)), 0.04)
	_portal(g)
	_floor(g, stage)
	_beds(g, stage)
	return g


static func _portal(g: RefCounted) -> void:
	var f: Array[Transform3D] = []
	for y: float in [-2.2, SPRING]:
		f.append(Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP), Vector3(0, y, 0)))
	for i: int in range(1, 25):
		var a: float = PI * i / 24.0
		f.append(Transform3D(Basis(Vector3(cos(a), sin(a), 0), Vector3.BACK, Vector3(-sin(a), cos(a), 0)), Vector3(0, SPRING, 0)))
	f.append(Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.DOWN), Vector3(0, -2.2, 0)))
	g.block = Vector2(0.62, 30.0)
	g.sweep(f, PackedVector2Array([Vector2(DOOR_HALF, 13.55), Vector2(ARCH_OUT, 13.55), Vector2(ARCH_OUT, 15.2), Vector2(2.78, 15.2), Vector2(2.78, 15.32), Vector2(2.22, 15.32), Vector2(2.22, 15.24), Vector2(DOOR_HALF, 15.24)]))
	# An outer moulding, proud of the arch.
	g.block = Vector2.ZERO
	var arc: Array[Transform3D] = f.slice(1, f.size() - 1)
	arc.append(Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.DOWN), Vector3(0, SPRING, 0)))
	g.sweep(arc, PackedVector2Array([Vector2(2.86, 13.9), Vector2(3.12, 13.9), Vector2(3.12, 15.3), Vector2(3.06, 15.42), Vector2(2.93, 15.42), Vector2(2.86, 15.3)]))
	for side: float in [-1.0, 1.0]:
		g.box(Vector3(1.24, 0.2, 1.9), KitMesh.xf(Vector3(side * 2.54, SPRING, 14.5)), 0.04)
		g.box(Vector3(1.12, 0.1, 1.8), KitMesh.xf(Vector3(side * 2.53, SPRING - 0.15, 14.5)), 0.03)
		g.box(Vector3(1.18, 2.62, 1.94), KitMesh.xf(Vector3(side * 2.62, -0.86, 14.5)), 0.05)
	# Keystone.
	var key := PackedVector2Array([Vector2(-0.22, 5.52), Vector2(0.22, 5.52), Vector2(0.4, 6.95), Vector2(-0.4, 6.95)])
	var kf: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0, 0, 13.8)), Transform3D(Basis.IDENTITY, Vector3(0, 0, 15.52))]
	g.sweep(kf, key, true, PackedFloat32Array(), true)
	g.box(Vector3(1.0, 0.14, 1.95), KitMesh.xf(Vector3(0, 7.0, 14.65)), 0.03)
	# The ramp up to the door, with kerbs.
	var ramp: Array[Transform3D] = []
	var one := PackedFloat32Array()
	for p: Vector2 in [Vector2(14.0, 0.0), Vector2(15.6, 0.0), Vector2(21.4, -1.02)]:
		ramp.append(Transform3D(Basis.IDENTITY, Vector3(0, p.y, p.x)))
		one.append(1.0)
	g.block = Vector2(0.8, 1.3)
	g.sweep(ramp, rect(-2.5, -1.4, 2.5, 0.0), true, one, true)
	g.block = Vector2(1.1, 5.0)
	for side: float in [-1.0, 1.0]:
		g.sweep(ramp.slice(1), rect(side * 2.65 - 0.17, -1.4, side * 2.65 + 0.17, 0.2), true, one.slice(1), true)


static func _floor(g: RefCounted, stage: int) -> void:
	g.block = Vector2(1.15, 0.72)
	var r: float = R_OUT - 0.1
	for side: float in [-1.0, 1.0]:
		g.floor_poly(PackedVector3Array([Vector3(side * POOL.x, 0, POOL.y), Vector3(side * r, 0, POOL.y), Vector3(side * r, 0, POOL.z), Vector3(side * POOL.x, 0, POOL.z)]))
	g.floor_poly(PackedVector3Array([Vector3(-r, 0, Z_FRONT), Vector3(r, 0, Z_FRONT), Vector3(r, 0, POOL.y), Vector3(-r, 0, POOL.y)]))
	var ring := PackedVector3Array()
	for i: int in 25:
		ring.append(at(8.0 + 14.0 * i / 24.0, r))
	g.floor_poly(ring)
	if stage < 2:
		g.floor_poly(PackedVector3Array([Vector3(-POOL.x, 0, POOL.y), Vector3(POOL.x, 0, POOL.y), Vector3(POOL.x, 0, POOL.z), Vector3(-POOL.x, 0, POOL.z)]))


## The beds: [inner line, outer line] on the floor, both running the same way.
static func beds() -> Dictionary:
	var out: Dictionary = {}
	var lane := func(k0: float, k1: float, r0: float, r1: float) -> Array:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for k: float in ks(k0, k1, 2):
			a.append(at(k, r0 + maxf(minf(k, K_END - k) - 8.0, 0.0) * 0.2))
			b.append(at(k, r1))
		return [a, b]
	var ka: float = k_of(8.4)
	var kb: float = k_of(4.0)
	var kc: float = k_of(1.4)
	out["a_r"] = lane.call(ka, kb, 4.15, 7.5)
	out["a_l"] = lane.call(K_END - kb, K_END - ka, 4.15, 7.5)
	out["b_r"] = lane.call(kc, 12.6, 4.15, 7.5)
	out["b_l"] = lane.call(K_END - 12.6, K_END - kc, 4.15, 7.5)
	out["wall"] = lane.call(k_of(11.9), K_END - k_of(11.9), 10.42, 12.1)
	return out


static func kerb(g: RefCounted, line: PackedVector3Array, h: float = 0.5, w: float = 0.2, deep: float = 0.0) -> void:
	var f: Array[Transform3D] = []
	for i: int in line.size():
		var t: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		f.append(Transform3D(Basis(t.cross(Vector3.UP), Vector3.UP, t), line[i]))
	g.sweep(f, PackedVector2Array([Vector2(-w * 0.5, -deep), Vector2(w * 0.5, -deep), Vector2(w * 0.5, h - 0.03), Vector2(w * 0.5 - 0.03, h), Vector2(-w * 0.5 + 0.03, h), Vector2(-w * 0.5, h - 0.03)]))


static func bed_kerbs(g: RefCounted, b: Array, h: float = 0.5, deep: float = 0.0) -> void:
	var a0: PackedVector3Array = b[0]
	var a1: PackedVector3Array = b[1]
	var e: int = a0.size() - 1
	g.block = Vector2(0.86, 4.0)
	for line: PackedVector3Array in [a0, a1, PackedVector3Array([a0[0], a1[0]]), PackedVector3Array([a0[e], a1[e]])]:
		kerb(g, line, h, 0.2, deep)
	g.block = Vector2.ZERO
	for p: Vector3 in [a0[0], a1[0], a0[e], a1[e]]:
		var turn: Vector3 = a1[0] - a0[0] if p == a0[0] or p == a1[0] else a1[e] - a0[e]
		g.box(Vector3(0.34, h + 0.08, 0.34), Transform3D(Basis(Vector3.UP, atan2(-turn.z, turn.x)), p + Vector3(0, (h + 0.08) * 0.5, 0)), 0.03)


## Before the water comes, the pool's place is a bed like the others.
static func middle_bed() -> Array:
	return [PackedVector3Array([Vector3(1.6, 0, 7.6), Vector3(1.6, 0, -7.6)]), PackedVector3Array([Vector3(-1.6, 0, 7.6), Vector3(-1.6, 0, -7.6)])]


static func _beds(g: RefCounted, stage: int) -> void:
	for b: Array in beds().values():
		bed_kerbs(g, b)
	if stage < 2:
		bed_kerbs(g, middle_bed(), 0.34)


## Earth between two lines, a little heaped.
static func earth(g: RefCounted, b: Array, y: float = 0.4, heap: float = 0.1) -> void:
	var a0: PackedVector3Array = b[0]
	var a1: PackedVector3Array = b[1]
	var fine0 := PackedVector3Array()
	var fine1 := PackedVector3Array()
	for i: int in a0.size() - 1:
		var m: int = maxi(1, int(a0[i].distance_to(a0[i + 1]) / 1.1))
		for j: int in m:
			fine0.append(a0[i].lerp(a0[i + 1], float(j) / m))
			fine1.append(a1[i].lerp(a1[i + 1], float(j) / m))
	fine0.append(a0[a0.size() - 1])
	fine1.append(a1[a1.size() - 1])
	var rows: Array[PackedVector3Array] = []
	for j: int in 5:
		var r := PackedVector3Array()
		for i: int in fine0.size():
			var p: Vector3 = fine0[i].lerp(fine1[i], j / 4.0)
			p.y += y + heap * (sin(PI * j / 4.0) * 0.8 + 0.55 * sin(p.x * 3.1 + p.z * 1.7) * cos(p.z * 2.3 - p.x))
			r.append(p)
		rows.append(r)
	var up := PackedVector3Array()
	for i: int in fine0.size():
		up.append(Vector3.UP)
	var ns: Array[PackedVector3Array] = []
	for j: int in 5:
		var nn := PackedVector3Array()
		for i: int in fine0.size():
			var dx: Vector3 = rows[j][mini(i + 1, fine0.size() - 1)] - rows[j][maxi(i - 1, 0)]
			var dz: Vector3 = rows[mini(j + 1, 4)][i] - rows[maxi(j - 1, 0)][i]
			var q: Vector3 = dx.cross(dz).normalized()
			nn.append(q if q.y > 0.0 else -q)
		ns.append(nn)
	var uu := PackedVector2Array()
	uu.resize(fine0.size())
	for j: int in 4:
		g.strip(rows[j], rows[j + 1], ns[j], ns[j + 1], uu, uu, Color.WHITE, Color.WHITE)
