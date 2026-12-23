class_name HinterLandmarks
extends RefCounted
## What stands alone in the open junk fields between Verdance's towns (planet/sites/hinterland.gd), so
## there is always something on the horizon to walk towards: a barn, a water tower on legs, two grain
## silos, a dead power pylon and a filling station. Drawn with the town's wall shader, one MultiMesh
## each. The front looks along +Z; feet go 2.6 m down for uneven ground.

const B := preload("res://planet/building_detail.gd")
## name -> [width, depth, height, [solid parts: Rect2 (x, z metres), height]].
const KINDS: Dictionary = {
	"barn": [12.0, 9.0, 7.6, [[Rect2(-5.6, -4.1, 11.2, 8.2), 7.0]]],
	"water_tower": [5.8, 5.8, 14.6, [[Rect2(-2.6, -2.6, 0.5, 0.5), 9.0], [Rect2(2.1, -2.6, 0.5, 0.5), 9.0], [Rect2(-2.6, 2.1, 0.5, 0.5), 9.0], [Rect2(2.1, 2.1, 0.5, 0.5), 9.0], [Rect2(-0.2, -0.2, 0.4, 0.4), 9.0]]],
	"silos": [8.6, 4.8, 11.6, [[Rect2(-4.1, -2.1, 4.1, 4.1), 10.0], [Rect2(0.5, -1.8, 3.6, 3.6), 8.0]]],
	"pylon": [5.4, 5.4, 25.0, [[Rect2(-2.6, -2.6, 0.5, 0.5), 12.0], [Rect2(2.1, -2.6, 0.5, 0.5), 12.0], [Rect2(-2.6, 2.1, 0.5, 0.5), 12.0], [Rect2(2.1, 2.1, 0.5, 0.5), 12.0]]],
	"station": [12.6, 9.0, 6.4, [[Rect2(-5.9, -4.2, 5.4, 3.4), 3.4], [Rect2(1.5, -0.3, 3.6, 1.0), 1.7], [Rect2(5.6, 3.4, 0.4, 0.4), 6.0]]],
}


static func build(g: BuildingDetail.Geo, what: String) -> void:
	match what:
		"barn":
			_barn(g)
		"water_tower":
			_water_tower(g)
		"silos":
			_silos(g)
		"pylon":
			_pylon(g)
		"station":
			_station(g)


static func _barn(g: BuildingDetail.Geo) -> void:
	var hx: float = 5.4
	var hz: float = 3.9
	g.mat(B.K_PLAIN, Color(0.42, 0.4, 0.37), B.T_CONCRETE, B.F_HOUSE)
	g.abox(Vector3(-hx - 0.08, -2.6, -hz - 0.08), Vector3(hx * 2.0 + 0.16, 2.95, hz * 2.0 + 0.16))
	# Upright boards; on the long sides a few have come off.
	var eave: float = 3.7
	var knee := Vector2(hz * 0.62, 5.75)
	var top: float = 7.1
	g.mat(B.K_DARK, Color(0.035, 0.032, 0.03))
	g.abox(Vector3(-hx + 0.03, 0.35, -hz + 0.03), Vector3(hx * 2.0 - 0.06, eave - 0.35, hz * 2.0 - 0.06), -2)
	var n: int = 34
	for side: float in [-1.0, 1.0]:
		for k: int in n:
			var x: float = lerpf(-hx, hx, (k + 0.5) / n)
			var off: bool = (k * 11 + (3 if side > 0.0 else 7)) % 17 == 0
			var tone: float = 0.16 * absf(sin(k * 2.7 + side))
			g.mat(B.K_TIMBER, Color(0.5, 0.24, 0.17).darkened(tone), 0, B.F_NEW if off else 0)
			g.box(Transform3D(Basis(), Vector3(x, (eave + 0.35) * 0.5, side * hz)), Vector3(hx * 2.0 / n - 0.012, eave - 0.35, 0.05))
	for side: float in [-1.0, 1.0]:
		g.mat(B.K_TIMBER, Color(0.5, 0.24, 0.17))
		var out := Vector3(side, 0, 0)
		var m: int = 26
		for k: int in m:
			var z0: float = lerpf(-hz, hz, float(k) / m)
			var z1: float = lerpf(-hz, hz, float(k + 1) / m) - 0.012
			var h0: float = _gambrel(absf(z0), hz, eave, knee, top)
			var h1: float = _gambrel(absf(z1), hz, eave, knee, top)
			g.mat(B.K_TIMBER, Color(0.5, 0.24, 0.17).darkened(0.16 * absf(sin(k * 3.1 + side))))
			g.quad(Vector3(side * hx, 0.35, z0), Vector3(side * hx, 0.35, z1), Vector3(side * hx, h1, z1), Vector3(side * hx, h0, z0), out)
		# The big doors and the hay door over them, framed and crossed in faded white.
		g.mat(B.K_TIMBER, Color(0.4, 0.2, 0.15))
		g.box(Transform3D(Basis(), Vector3(side * (hx + 0.05), 1.75, 0)), Vector3(0.08, 2.8, 3.4))
		g.box(Transform3D(Basis(), Vector3(side * (hx + 0.05), 4.85, 0)), Vector3(0.08, 1.3, 1.3))
		g.mat(B.K_FLAT, Color(0.62, 0.59, 0.52), 0, B.F_PAINT)
		for z: float in [-1.7, 0.0, 1.7]:
			g.box(Transform3D(Basis(), Vector3(side * (hx + 0.1), 1.75, z)), Vector3(0.05, 2.9, 0.14))
		for y: float in [0.45, 3.15]:
			g.box(Transform3D(Basis(), Vector3(side * (hx + 0.1), y, 0)), Vector3(0.05, 0.14, 3.5), -1, true)
		for z: float in [-0.85, 0.85]:
			for s: float in [-1.0, 1.0]:
				g.rod(Vector3(side * (hx + 0.1), 0.5, z - 0.78 * s), Vector3(side * (hx + 0.1), 3.1, z + 0.78 * s), 0.05)
		for y: float in [4.2, 5.5]:
			g.box(Transform3D(Basis(), Vector3(side * (hx + 0.1), y, 0)), Vector3(0.05, 0.12, 1.5), -1, true)
		for z: float in [-0.68, 0.68]:
			g.box(Transform3D(Basis(), Vector3(side * (hx + 0.1), 4.85, z)), Vector3(0.05, 1.3, 0.12))
	# Rusting sheet on both slopes of the roof, a sheet missing on the front.
	var ov: float = hx + 0.45
	for side: float in [-1.0, 1.0]:
		for part: Array in [[Vector2(hz + 0.35, eave - 0.3), knee], [knee, Vector2(0.0, top)]]:
			var a: Vector2 = part[0]
			var b: Vector2 = part[1]
			var nrm := Vector3(0, a.x - b.x, side * (b.y - a.y)).normalized()
			g.mat(B.K_TIMBER, Color(0.3, 0.23, 0.18))
			g.quad(Vector3(-ov, a.y - 0.05, side * a.x), Vector3(ov, a.y - 0.05, side * a.x), Vector3(ov, b.y - 0.05, side * b.x), Vector3(-ov, b.y - 0.05, side * b.x), -nrm)
			g.mat(B.K_DARK, Color(0.05, 0.045, 0.04))
			g.quad(Vector3(-ov, a.y, side * a.x), Vector3(ov, a.y, side * a.x), Vector3(ov, b.y, side * b.x), Vector3(-ov, b.y, side * b.x), nrm)
			for k: int in 12:
				var x0: float = lerpf(-ov, ov, k / 12.0)
				var x1: float = lerpf(-ov, ov, (k + 1) / 12.0)
				var gone: bool = side > 0.0 and k in ([7, 8] if a.x > 3.0 else [3])
				g.mat(B.K_METAL, Color(0.47, 0.46, 0.44).darkened(0.16 * absf(sin(k * 1.9 + a.x))), 0, B.F_RUST | (B.F_NEW if gone else 0))
				g.quad(Vector3(x0, a.y, side * a.x) + nrm * 0.03, Vector3(x1, a.y, side * a.x) + nrm * 0.03, Vector3(x1, b.y, side * b.x) + nrm * 0.03, Vector3(x0, b.y, side * b.x) + nrm * 0.03, nrm)
				g.rod(Vector3(x1, a.y, side * a.x) + nrm * 0.045, Vector3(x1, b.y, side * b.x) + nrm * 0.045, 0.025)
	g.mat(B.K_METAL, Color(0.4, 0.37, 0.34), 0, B.F_RUST)
	g.box(Transform3D(Basis(), Vector3(0, top + 0.06, 0)), Vector3(ov * 2.0, 0.08, 0.4), -1, true)
	g.box(Transform3D(Basis(), Vector3(-1.6, top + 0.4, 0)), Vector3(0.7, 0.7, 0.7))
	g.cyl(Transform3D(Basis(), Vector3(-1.6, top + 0.95, 0)), 0.02, 0.62, 0.45, 8)


static func _gambrel(z: float, hz: float, eave: float, knee: Vector2, top: float) -> float:
	return lerpf(knee.y, eave, (z - knee.x) / (hz - knee.x)) if z > knee.x else lerpf(top, knee.y, z / knee.x)


static func _water_tower(g: BuildingDetail.Geo) -> void:
	var feet: float = 2.35
	var head: float = 1.55
	var deck: float = 9.2
	g.mat(B.K_METAL, Color(0.36, 0.33, 0.31), 0, B.F_RUST)
	var legs: Array[Vector3] = []
	for a: int in 4:
		var s := Vector3(-1.0 if a in [0, 3] else 1.0, 0, -1.0 if a < 2 else 1.0)
		legs.append(s)
		var lo: Vector3 = s * (feet + (feet - head) * 2.6 / deck) - Vector3(0, 2.6, 0)
		g.rod(lo, s * head + Vector3(0, deck, 0), 0.13)
	for lv: int in 3:
		var y0: float = 0.4 + lv * 2.95
		var y1: float = y0 + 2.8
		for a: int in 4:
			var p: Vector3 = legs[a]
			var q: Vector3 = legs[(a + 1) % 4]
			var r0: float = lerpf(feet, head, y0 / deck)
			var r1: float = lerpf(feet, head, y1 / deck)
			g.rod(p * r1 + Vector3(0, y1, 0), q * r1 + Vector3(0, y1, 0), 0.07)
			g.rod(p * r0 + Vector3(0, y0, 0), q * r1 + Vector3(0, y1, 0), 0.03)
			g.rod(q * r0 + Vector3(0, y0, 0), p * r1 + Vector3(0, y1, 0), 0.03)
	g.cyl(Transform3D(Basis(), Vector3(0, deck * 0.5 - 1.3, 0)), 0.14, 0.14, deck + 2.6, 8, false)
	g.mat(B.K_TIMBER, Color(0.42, 0.35, 0.28))
	g.cyl(Transform3D(Basis(), Vector3(0, deck + 0.1, 0)), 2.85, 2.85, 0.16, 16)
	g.quad(Vector3(-2.0, deck, -2.0), Vector3(2.0, deck, -2.0), Vector3(2.0, deck, 2.0), Vector3(-2.0, deck, 2.0), Vector3.DOWN)
	# Staves, hoops and a boarded cone.
	var segs: int = 28
	for k: int in segs:
		var a0: float = TAU * k / segs
		var a1: float = TAU * (k + 0.94) / segs
		var p0 := Vector3(cos(a0), 0, sin(a0)) * 2.3
		var p1 := Vector3(cos(a1), 0, sin(a1)) * 2.3
		var up := Vector3(0, 3.5, 0)
		var base := Vector3(0, deck + 0.18, 0)
		g.mat(B.K_TIMBER, Color(0.47, 0.36, 0.27).darkened(0.2 * absf(sin(k * 2.3))))
		g.quad(base + p0, base + p1, base + p1 * 0.96 + up, base + p0 * 0.96 + up, (p0 + p1).normalized())
	g.mat(B.K_METAL, Color(0.3, 0.27, 0.25), 0, B.F_RUST)
	for y: float in [0.35, 0.95, 1.7, 2.6, 3.3]:
		g.cyl(Transform3D(Basis(), Vector3(0, deck + 0.18 + y, 0)), 2.33 - 0.026 * y, 2.33 - 0.026 * y, 0.09, 28, false)
	g.mat(B.K_METAL, Color(0.42, 0.4, 0.38), 0, B.F_RUST)
	g.cyl(Transform3D(Basis(), Vector3(0, deck + 4.35, 0)), 0.12, 2.55, 1.35, 16, false)
	g.cyl(Transform3D(Basis(), Vector3(0, deck + 5.1, 0)), 0.02, 0.16, 0.5, 8)
	g.mat(B.K_DARK, Color(0.05, 0.045, 0.04))
	g.quad(Vector3(-1.75, deck + 3.68, -1.75), Vector3(1.75, deck + 3.68, -1.75), Vector3(1.75, deck + 3.68, 1.75), Vector3(-1.75, deck + 3.68, 1.75), Vector3.DOWN)
	# Ladder up the front.
	g.mat(B.K_METAL, Color(0.34, 0.31, 0.29), 0, B.F_RUST)
	for x: float in [-0.22, 0.22]:
		g.rod(Vector3(x, 0.1, 2.72), Vector3(x, deck + 3.6, 2.55), 0.022)
	for k: int in 36:
		if k in [5, 6, 17]:
			continue
		var y: float = 0.5 + k * 0.34
		var z: float = lerpf(2.72, 2.55, y / (deck + 3.6))
		g.rod(Vector3(-0.22, y, z), Vector3(0.22, y, z), 0.014)


static func _silos(g: BuildingDetail.Geo) -> void:
	for s: Array in [[-2.05, 2.0, 9.4], [2.3, 1.72, 7.4]]:
		var at := Vector3(s[0], 0, 0)
		var r: float = s[1]
		var h: float = s[2]
		g.mat(B.K_PLAIN, Color(0.5, 0.48, 0.44), B.T_CONCRETE)
		g.cyl(Transform3D(Basis(), at + Vector3(0, -1.15, 0)), r + 0.12, r + 0.12, 2.9, 20)
		var rings: int = int(h / 1.05)
		g.uv = Vector2(0, 50)  # galvanised: no rust creeping up from a wall's foot
		for k: int in rings:
			g.mat(B.K_METAL, Color(0.56, 0.56, 0.55).darkened(0.16 * absf(sin(k * 2.1 + r * 9.0))))
			g.cyl(Transform3D(Basis(), at + Vector3(0, 0.3 + (k + 0.5) * h / rings, 0)), r, r + 0.012, h / rings, 24, false)
			g.cyl(Transform3D(Basis(), at + Vector3(0, 0.3 + (k + 1.0) * h / rings, 0)), r + 0.045, r + 0.045, 0.07, 24, false)
		g.mat(B.K_METAL, Color(0.5, 0.49, 0.47))
		g.cyl(Transform3D(Basis(), at + Vector3(0, 0.3 + h + 0.5, 0)), 0.3, r + 0.1, 1.0, 24)
		g.cyl(Transform3D(Basis(), at + Vector3(0, 0.3 + h + 1.12, 0)), 0.34, 0.34, 0.26, 10)
		g.uv = Vector2.ZERO
		# A hatch low down and a caged ladder.
		g.mat(B.K_METAL, Color(0.3, 0.29, 0.28), 0, B.F_RUST)
		g.box(Transform3D(Basis(), at + Vector3(0, 1.25, r)), Vector3(0.8, 1.3, 0.12), -1, true)
		for x: float in [0.72, 1.12]:
			var z: float = sqrt(r * r - x * x) + 0.14
			g.rod(at + Vector3(x, 0.6, z), at + Vector3(x, h + 0.4, z), 0.02)
		for k: int in int(h / 0.36):
			g.rod(at + Vector3(0.72, 0.7 + k * 0.36, sqrt(r * r - 0.5184) + 0.14), at + Vector3(1.12, 0.7 + k * 0.36, sqrt(r * r - 1.2544) + 0.14), 0.013)
	# The auger from the ground over to the tall one, and the bridge between them.
	g.mat(B.K_METAL, Color(0.52, 0.42, 0.2), 0, B.F_RUST)
	g.rod(Vector3(3.9, 0.5, 2.1), Vector3(-1.9, 10.75, 0.0), 0.14)
	g.rod(Vector3(2.3, 8.9, 0), Vector3(-1.9, 10.9, 0), 0.1)
	g.mat(B.K_METAL, Color(0.34, 0.32, 0.3), 0, B.F_RUST)
	g.box(Transform3D(Basis(), Vector3(3.9, 0.45, 2.1)), Vector3(0.7, 0.7, 0.6), -1, true)


static func _pylon(g: BuildingDetail.Geo) -> void:
	g.mat(B.K_PLAIN, Color(0.5, 0.48, 0.44), B.T_CONCRETE)
	var prof: Array[Vector2] = [Vector2(2.3, 0.0), Vector2(1.55, 6.0), Vector2(0.95, 12.0), Vector2(0.6, 17.0), Vector2(0.45, 22.0), Vector2(0.06, 24.6)]
	var sgn: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	for s: Vector3 in sgn:
		g.box(Transform3D(Basis(), s * 2.34 + Vector3(0, -1.15, 0)), Vector3(0.6, 2.9, 0.6))
	g.mat(B.K_METAL, Color(0.42, 0.42, 0.41), 0, B.F_RUST)
	for k: int in prof.size() - 1:
		var a: Vector2 = prof[k]
		var b: Vector2 = prof[k + 1]
		var steps: int = maxi(1, int(round((b.y - a.y) / 3.0)))
		for i: int in 4:
			g.rod(sgn[i] * a.x + Vector3(0, a.y, 0), sgn[i] * b.x + Vector3(0, b.y, 0), 0.075 if k < 2 else 0.055)
			for j: int in steps:
				var t0: Vector2 = a.lerp(b, float(j) / steps)
				var t1: Vector2 = a.lerp(b, float(j + 1) / steps)
				var q: Vector3 = sgn[(i + 1) % 4]
				g.rod(sgn[i] * t0.x + Vector3(0, t0.y, 0), q * t1.x + Vector3(0, t1.y, 0), 0.03)
				if t0.x > 0.7:
					g.rod(q * t0.x + Vector3(0, t0.y, 0), sgn[i] * t1.x + Vector3(0, t1.y, 0), 0.03)
				g.rod(sgn[i] * t1.x + Vector3(0, t1.y, 0), q * t1.x + Vector3(0, t1.y, 0), 0.03)
	for arm: Array in [[15.2, 4.2], [18.4, 5.0], [21.6, 3.6]]:
		var y: float = arm[0]
		for sx: float in [-1.0, 1.0]:
			var tip := Vector3(sx * float(arm[1]), y + 0.15, 0)
			for sz: float in [-0.5, 0.5]:
				g.rod(Vector3(sx * 0.55, y, sz), tip, 0.045)
				g.rod(Vector3(sx * 0.5, y + 1.0, sz), tip, 0.035)
			g.mat(B.K_FLAT, Color(0.35, 0.24, 0.18))
			for k: int in 5:
				g.cyl(Transform3D(Basis(), tip - Vector3(0, 0.25 + k * 0.17, 0)), 0.05, 0.12, 0.13, 8)
			g.mat(B.K_METAL, Color(0.42, 0.42, 0.41), 0, B.F_RUST)


static func _station(g: BuildingDetail.Geo) -> void:
	# The forecourt slab.
	g.mat(B.K_PLAIN, Color(0.44, 0.43, 0.41), B.T_CONCRETE)
	g.abox(Vector3(-6.2, -2.6, -4.4), Vector3(12.4, 2.68, 8.8))
	# The kiosk: glazed brick up to the sills, a flat roof with a coloured band.
	g.mat(B.K_PLAIN, Color(0.92, 0.84, 0.74), B.T_BRICK)
	g.abox(Vector3(-5.8, 0.08, -4.1), Vector3(5.2, 3.0, 3.2))
	g.mat(B.K_FLAT, Color(0.16, 0.4, 0.38), 0, B.F_PAINT)
	g.abox(Vector3(-6.0, 3.0, -4.3), Vector3(5.6, 0.45, 3.7))
	for w: Array in [[-4.35, 2.1, B.F_NEW, B.F_GONE], [-1.35, 1.0, 0, -1]]:
		var c := Vector3(w[0], 1.62, -0.87)
		var hw: float = float(w[1]) * 0.5
		var lo: float = 0.75 if hw > 0.6 else 1.0
		g.mat(B.K_GLASS, Color(0.3, 0.34, 0.36), 0, w[2])
		g.quad(c + Vector3(-hw, -lo, 0), c + Vector3(hw, -lo, 0), c + Vector3(hw, 0.75, 0), c + Vector3(-hw, 0.75, 0), Vector3.BACK)
		if int(w[3]) > 0:
			g.mat(B.K_DARK, Color(0.03, 0.03, 0.03), 0, B.F_GONE)
			g.quad(c + Vector3(-hw, -lo, 0), c + Vector3(hw, -lo, 0), c + Vector3(hw, 0.75, 0), c + Vector3(-hw, 0.75, 0), Vector3.BACK)
			g.mat(B.K_TIMBER, Color(0.52, 0.42, 0.31), 0, B.F_GONE)
			g.box(Transform3D(Basis(Vector3.BACK, 0.07), c + Vector3(0, 0.3, 0.05)), Vector3(hw * 2.0 + 0.2, 0.24, 0.03), -1, true)
			g.box(Transform3D(Basis(Vector3.BACK, -0.12), c + Vector3(0, -0.25, 0.06)), Vector3(hw * 2.0 + 0.2, 0.24, 0.03), -1, true)
		g.mat(B.K_FLAT, Color(0.6, 0.57, 0.5), 0, B.F_PAINT)
		for sx: float in [-1.0, 1.0]:
			g.box(Transform3D(Basis(), c + Vector3(sx * (hw + 0.05), (0.75 - lo) * 0.5, 0.02)), Vector3(0.1, 0.75 + lo, 0.1))
		for y: float in [-lo, 0.75]:
			g.box(Transform3D(Basis(), c + Vector3(0, y, 0.03)), Vector3(hw * 2.0 + 0.24, 0.1, 0.12), -1, true)
	# The canopy over the pumps, its band faded, two lamps under it.
	g.mat(B.K_FLAT, Color(0.58, 0.55, 0.48), 0, B.F_PAINT)
	g.box(Transform3D(Basis(), Vector3(3.2, 4.55, 0.2)), Vector3(5.6, 0.5, 5.4), -1, true)
	g.mat(B.K_FLAT, Color(0.16, 0.4, 0.38), 0, B.F_PAINT)
	g.box(Transform3D(Basis(), Vector3(3.2, 4.62, 0.2)), Vector3(5.66, 0.22, 5.46))
	g.mat(B.K_METAL, Color(0.5, 0.49, 0.46), 0, B.F_RUST)
	for x: float in [1.6, 4.9]:
		g.cyl(Transform3D(Basis(), Vector3(x, 2.2, 0.2)), 0.13, 0.13, 4.3, 10, false)
	g.mat(B.K_LAMP, Color(1.0, 0.92, 0.75))
	for x: float in [2.4, 4.1]:
		g.box(Transform3D(Basis(), Vector3(x, 4.28, 0.2)), Vector3(1.1, 0.06, 0.24), -1, true)
	g.mat(B.K_PLAIN, Color(0.6, 0.58, 0.54), B.T_CONCRETE)
	g.abox(Vector3(1.4, 0.08, -0.35), Vector3(3.7, 0.18, 1.1))
	for x: float in [2.4, 4.1]:
		g.mat(B.K_FLAT, Color(0.55, 0.2, 0.14), 0, B.F_PAINT)
		g.box(Transform3D(Basis(), Vector3(x, 0.96, 0.2)), Vector3(0.62, 1.4, 0.44))
		g.mat(B.K_FLAT, Color(0.62, 0.59, 0.5), 0, B.F_PAINT)
		g.box(Transform3D(Basis(), Vector3(x, 1.78, 0.2)), Vector3(0.7, 0.3, 0.5), -1, true)
		g.mat(B.K_DARK, Color(0.05, 0.055, 0.06))
		for sz: float in [-1.0, 1.0]:
			g.box(Transform3D(Basis(), Vector3(x, 1.36, 0.2 + sz * 0.225)), Vector3(0.46, 0.3, 0.01), -1, true)
		g.rod(Vector3(x + 0.33, 1.3, 0.2), Vector3(x + 0.42, 0.75, 0.32), 0.022)
		g.rod(Vector3(x + 0.42, 0.75, 0.32), Vector3(x + 0.35, 0.5, 0.3), 0.022)
	# A tall sign by the road: a plain faded drop, no words to translate.
	g.mat(B.K_METAL, Color(0.42, 0.4, 0.38), 0, B.F_RUST)
	g.cyl(Transform3D(Basis(), Vector3(5.8, 2.6, 3.6)), 0.1, 0.13, 5.4, 10, false)
	g.mat(B.K_FLAT, Color(0.6, 0.57, 0.5), 0, B.F_PAINT)
	g.box(Transform3D(Basis(Vector3.FORWARD, 0.05), Vector3(5.8, 5.6, 3.6)), Vector3(1.9, 1.5, 0.16), -1, true)
	g.mat(B.K_FLAT, Color(0.16, 0.4, 0.38), 0, B.F_PAINT)
	for sz: float in [-1.0, 1.0]:
		var f := Transform3D(Basis(Vector3.FORWARD, 0.05), Vector3(5.8, 5.55, 3.6 + sz * 0.09))
		for k: int in 12:
			var a0: float = TAU * k / 12.0
			var a1: float = TAU * (k + 1) / 12.0
			g.tri(f * Vector3(0, -0.12, 0), f * Vector3(cos(a0) * 0.36, sin(a0) * 0.36 - 0.12, 0), f * Vector3(cos(a1) * 0.36, sin(a1) * 0.36 - 0.12, 0), Vector3(0, 0, sz))
		g.tri(f * Vector3(-0.33, 0.02, 0), f * Vector3(0.33, 0.02, 0), f * Vector3(0, 0.6, 0), Vector3(0, 0, sz))
