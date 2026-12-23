extends RefCounted
## The first half of the trinkets in data/events.json: small models built from plain shapes in the game's palette. The
## origin is on the ground, the front faces +z. Units, materials and mesh helpers: verdance.gd.

const TP := preload("res://story/treasure_props.gd")
const V := preload("res://story/things/verdance.gd")

const NIGHT := Color(0.17, 0.18, 0.19)
const RED := Color(0.52, 0.17, 0.12)
const FLAT := Vector3(-90, 0, 0)  # turns a shape that faces +z to face up
const OUT := Vector3(90, 0, 0)    # turns a lathe's +y to +z


## Builds `kind` into `b`. False if it is not made here.
static func build(kind: String, b: Node3D) -> bool:
	match kind:
		"brass_compass": _brass_compass(V.tenth(b))
		"tin_robot": _tin_robot(V.tenth(b))
		"seed_locket": _seed_locket(V.tenth(b))
		"snow_globe": _snow_globe(V.tenth(b))
		"crate_stencil": _crate_stencil(V.tenth(b))
		"golden_bolt": _golden_bolt(V.tenth(b))
		"glow_shard": _glow_shard(V.tenth(b))
		"rain_jar": _rain_jar(V.tenth(b))
		"paper_boat": _paper_boat(V.tenth(b))
		"lucky_spanner": _lucky_spanner(V.tenth(b))
		"hiccup_tape": _hiccup_tape(V.tenth(b))
		"crumb_bag": _crumb_bag(V.tenth(b))
		"maker_badge": _maker_badge(V.tenth(b))
		"signal_crystal": _signal_crystal(V.tenth(b))
		"streak_medal": _streak_medal(V.tenth(b))
		"lumi_lens_cap": _lumi_lens_cap(V.tenth(b))
		"lumi_seed_pin": _lumi_seed_pin(V.tenth(b))
		_: return false
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float({"brass_compass": 0.3, "tin_robot": 0.31, "seed_locket": 0.15, "snow_globe": 0.24, "crate_stencil": 0.17, "golden_bolt": 0.24,
		"glow_shard": 0.22, "rain_jar": 0.18, "paper_boat": 0.17, "lucky_spanner": 0.29, "hiccup_tape": 0.13, "crumb_bag": 0.17,
		"maker_badge": 0.2, "signal_crystal": 0.25, "streak_medal": 0.22, "lumi_lens_cap": 0.19, "lumi_seed_pin": 0.2}.get(kind, 0.0))


## An open pocket compass on the sock it came in. The needle and the N do not quite agree.
static func _brass_compass(g: Node3D) -> void:
	var brass: Material = V.metal(TP.BRASS, 0.34)
	var way: Array = V._curve([Vector3(-1.45, 0.2, -0.62), Vector3(-0.7, 0.24, -0.35), Vector3(0.1, 0.24, 0.05), Vector3(0.75, 0.24, 0.40), Vector3(1.12, 0.22, 0.10), Vector3(1.40, 0.2, -0.45)], 6)
	var n: int = way.size() - 1
	var bit := func(from: float, to: float, more: float) -> ArrayMesh:
		return V.sheet_closed(20, 14, func(u: float, v: float) -> Vector3:
			var t: float = lerpf(from, to, v)
			var i: int = clampi(int(t * n), 0, n - 1)
			var c: Vector3 = (way[i] as Vector3).lerp(way[i + 1], t * n - i)
			var d: Vector3 = ((way[i + 1] as Vector3) - (way[i] as Vector3)).normalized()
			var side: Vector3 = d.cross(Vector3.UP).normalized()
			var w: float = (0.52 + 0.05 * sin(t * 17.0) + more) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.86) / 0.14), 2.0)))
			var h: float = (0.19 + 0.02 * sin(t * 26.0) + more) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.9) / 0.1), 2.0)))
			return Vector3(c.x, maxf(0.23 + sin(u * TAU) * h, 0.0), c.z) - side * cos(u * TAU) * w)
	var wool: Material = V.cloth(Color(0.36, 0.37, 0.38))
	var rust: Material = V.cloth(TP.ORANGE.darkened(0.32))
	V.put(g, bit.call(0.0, 1.0, 0.0), wool)
	V.put(g, bit.call(0.86, 0.998, 0.012), rust)
	V.put(g, bit.call(0.0, 0.13, 0.025), rust)
	for t: float in [0.17, 0.21, 0.76, 0.80]:
		V.put(g, bit.call(t, t + 0.018, 0.012), V.cloth(V.CREAM))
	var c := Node3D.new()
	c.transform = ProcMesh.xf(Vector3(-0.05, 0.56, 0.12), Vector3(20, 6, 0))
	g.add_child(c)
	V.put(c, V.lathe([Vector2(0, -0.06), Vector2(0.70, -0.06), Vector2(0.86, 0.0), Vector2(0.90, 0.08), Vector2(0.90, 0.20), Vector2(0.94, 0.22), Vector2(0.94, 0.27), Vector2(0.90, 0.30), Vector2(0.83, 0.30), Vector2(0.80, 0.22), Vector2(0.80, 0.17)], 40), brass)
	V.put(c, ProcMesh.cyl(0.81, 0.81, 0.02, 36), V.paper(V.CREAM.lightened(0.15)), Vector3(0, 0.17, 0))
	# The dial: a ring of marks, a star, an arrow head for north.
	var marks: Array = []
	for i: int in 36:
		var d := Vector2.from_angle(TAU * i / 36.0)
		marks.append(PackedVector2Array([d * (0.60 if i % 9 == 0 else 0.68), d * 0.76]))
	V.put(c, V.ink(marks, 0.014), TP.mat(V.INK, 0.9), Vector3(0, 0.186, 0), FLAT)
	var star := PackedVector2Array()
	for i: int in 16:
		star.append(Vector2.from_angle(TAU * i / 16.0) * ([0.55, 0.13, 0.33, 0.13][i % 4] as float))
	V.put(c, V.slab(star, 0.012, 0.004), TP.mat(Color(0.42, 0.36, 0.26), 0.8), Vector3(0, 0.186, 0), FLAT)
	V.put(c, V.slab(PackedVector2Array([Vector2(-0.07, 0.60), Vector2(0.07, 0.60), Vector2(0, 0.76)]), 0.012, 0.003), TP.mat(RED, 0.7), Vector3(0, 0.187, 0), FLAT)
	var needle := Vector3(-90, 17, 0)
	V.put(c, V.slab(PackedVector2Array([Vector2(-0.065, 0), Vector2(0.065, 0), Vector2(0, 0.62)]), 0.022, 0.009), TP.mat(RED, 0.35, 0.2), Vector3(0, 0.225, 0), needle)
	V.put(c, V.slab(PackedVector2Array([Vector2(0.065, 0), Vector2(-0.065, 0), Vector2(0, -0.62)]), 0.022, 0.009), V.metal(V.STEEL, 0.3), Vector3(0, 0.225, 0), needle)
	V.put(c, V.lathe([Vector2(0.07, 0.17), Vector2(0.07, 0.24), Vector2(0.04, 0.265), Vector2(0, 0.27)], 14), brass)
	V.put(c, ProcMesh.cyl(0.81, 0.81, 0.008, 36), V.glass(Color(0.75, 0.85, 0.88, 0.10)), Vector3(0, 0.275, 0))
	# The lid, thrown back on its hinge, a dent in it.
	V.put(c, ProcMesh.cyl(0.055, 0.055, 0.42, 12), brass, Vector3(0, 0.27, -0.95), Vector3(0, 0, 90))
	var lid := Node3D.new()
	lid.transform = ProcMesh.xf(Vector3(0, 0.27, -0.97), Vector3(-98, 0, 0))
	c.add_child(lid)
	V.put(lid, V.lathe([Vector2(0.80, -0.02), Vector2(0.92, -0.02), Vector2(0.93, 0.05), Vector2(0.88, 0.12), Vector2(0.55, 0.17), Vector2(0, 0.18)], 40), brass, Vector3(0, 0.0, 0.94))
	V.put(lid, V.lathe([Vector2(0.82, -0.02), Vector2(0.80, 0.05), Vector2(0.50, 0.09), Vector2(0, 0.10)], 36, 0, 0.0, true), V.metal(TP.BRASS.lightened(0.1), 0.22), Vector3(0, 0, 0.94))
	# The crown and its bow.
	V.put(c, V.lathe([Vector2(0.09, 0), Vector2(0.09, 0.10), Vector2(0.125, 0.12), Vector2(0.125, 0.22), Vector2(0.09, 0.25), Vector2(0, 0.25)], 36, 12, 0.05), brass, Vector3(0, 0.12, 0.86), OUT)
	V.put(c, ProcMesh.torus(0.13, 0.175, 22, 8), V.metal(V.STEEL, 0.35), Vector3(0, 0.10, 1.20), Vector3(8, 0, 0))


## A wind-up robot of printed tin. The dent and the plaster on its head are from the fourth step.
static func _tin_robot(g: Node3D) -> void:
	var tin: Material = V.paint(Color(0.40, 0.46, 0.48), 0.62, 0.3, 2.0)
	var red: Material = V.paint(RED, 0.60, 0.25, 5.0)
	var dark: Material = V.paint(TP.GRAPHITE, 0.64, 0.2, 7.0)
	var steel: Material = V.metal(V.STEEL, 0.36)
	var brass: Material = V.metal(TP.BRASS, 0.36)
	for s: float in [-1.0, 1.0]:
		var fwd: float = 0.14 if s > 0.0 else -0.08  # mid step
		V.put(g, ProcMesh.rounded_box(Vector3(0.44, 0.22, 0.78), 0.07, 2), red, Vector3(s * 0.29, 0.11, 0.10 + fwd))
		V.put(g, ProcMesh.rounded_box(Vector3(0.45, 0.05, 0.79), 0.02, 1), dark, Vector3(s * 0.29, 0.03, 0.10 + fwd))
		V.put(g, ProcMesh.rounded_box(Vector3(0.32, 0.66, 0.36), 0.05, 2), tin, Vector3(s * 0.29, 0.50, fwd * 0.6), Vector3(-fwd * 50.0, 0, 0))
		var knee: Array = []
		for y: float in [0.40, 0.47, 0.54]:
			knee.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.35, 0.03, 0.39), 0.012, 1), ProcMesh.xf(Vector3(s * 0.29, y, fwd * 0.6))))
		V.put(g, ProcMesh.merge(knee), dark)
	# The body: two pressed halves with a seam, a dial, buttons and a row of printed vents.
	V.put(g, ProcMesh.rounded_box(Vector3(1.16, 1.22, 0.76), 0.10, 3), tin, Vector3(0, 1.40, 0))
	V.put(g, ProcMesh.rounded_box(Vector3(1.19, 1.25, 0.03), 0.014, 2), steel, Vector3(0, 1.40, -0.05))
	V.put(g, ProcMesh.rounded_box(Vector3(1.18, 0.12, 0.78), 0.03, 2), red, Vector3(0, 0.88, 0))
	V.put(g, V.slab(V.round_rect(0.90, 0.88, 0.08), 0.03, 0.012), V.paint(V.CREAM, 0.62, 0.2, 9.0), Vector3(0, 1.44, 0.385))
	V.put(g, V.lathe([Vector2(0.23, 0), Vector2(0.23, 0.05), Vector2(0.20, 0.07), Vector2(0.18, 0.04), Vector2(0, 0.04)], 26), brass, Vector3(-0.17, 1.60, 0.39), OUT)
	V.put(g, ProcMesh.cyl(0.18, 0.18, 0.01, 22), V.paper(TP.WHITE), Vector3(-0.17, 1.60, 0.436), OUT)
	var ticks: Array = []
	for i: int in 7:
		var d := Vector2.from_angle(deg_to_rad(200.0 - i * 36.0))
		ticks.append(PackedVector2Array([d * 0.115, d * 0.16]))
	V.put(g, V.ink(ticks, 0.016), TP.mat(V.INK, 0.9), Vector3(-0.17, 1.60, 0.443))
	V.put(g, V.ink([PackedVector2Array([Vector2(0.03, -0.02), Vector2(-0.12, 0.06)])], 0.022), TP.mat(RED, 0.6), Vector3(-0.17, 1.60, 0.447))
	for i: int in 3:
		V.put(g, V.lathe([Vector2(0.06, 0), Vector2(0.06, 0.03), Vector2(0.045, 0.05), Vector2(0, 0.055)], 12), [red, V.metal(TP.BRASS, 0.3), dark][i], Vector3(0.24, 1.75 - i * 0.16, 0.40), OUT)
	var vents: Array = []
	for i: int in 6:
		vents.append(PackedVector2Array([Vector2(-0.33 + i * 0.09, 1.10), Vector2(-0.29 + i * 0.09, 1.26)]))
	V.put(g, V.ink(vents, 0.035), TP.mat(V.INK, 0.9), Vector3(0, 0, 0.403))
	for p: Vector2 in [Vector2(-0.40, 1.05), Vector2(0.40, 1.05), Vector2(-0.40, 1.83), Vector2(0.40, 1.83)]:
		V.put(g, V.dome(0.028), steel, Vector3(p.x, p.y, 0.40))
	# Arms on rivets, ending in tin grips.
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.transform = ProcMesh.xf(Vector3(s * 0.68, 1.78, 0), Vector3(-34.0 if s < 0.0 else 22.0, 0, s * 5.0))
		g.add_child(arm)
		V.put(arm, V.lathe([Vector2(0.17, -0.10), Vector2(0.17, 0.08), Vector2(0.12, 0.12), Vector2(0, 0.13)], 18), red, Vector3.ZERO, Vector3(0, 0, -90.0 * s))
		V.put(arm, ProcMesh.rounded_box(Vector3(0.17, 0.78, 0.22), 0.05, 2), tin, Vector3(s * 0.03, -0.42, 0))
		V.put(arm, ProcMesh.rounded_box(Vector3(0.21, 0.10, 0.26), 0.03, 1), red, Vector3(s * 0.03, -0.80, 0))
		var claw := PackedVector2Array()
		for i: int in 11:
			claw.append(Vector2.from_angle(deg_to_rad(-50.0 + 28.0 * i)) * 0.165)
		for i: int in 11:
			claw.append(Vector2.from_angle(deg_to_rad(230.0 - 28.0 * i)) * 0.095)
		V.put(arm, V.slab(claw, 0.12, 0.02), steel, Vector3(s * 0.03, -0.98, 0), Vector3(0, 90, 180))
	# The head, a little to one side since the fall.
	V.put(g, V.lathe([Vector2(0.22, 1.98), Vector2(0.22, 2.04), Vector2(0.17, 2.06), Vector2(0.17, 2.14)], 20), steel)
	var head := Node3D.new()
	head.transform = ProcMesh.xf(Vector3(0, 2.44, 0), Vector3(2, 12, -5))
	g.add_child(head)
	V.put(head, ProcMesh.rounded_box(Vector3(0.84, 0.66, 0.68), 0.10, 3), red)
	V.put(head, V.slab(V.round_rect(0.64, 0.24, 0.08), 0.03, 0.01), dark, Vector3(0, 0.06, 0.34))
	for s: float in [-1.0, 1.0]:
		V.put(head, V.lathe([Vector2(0.095, 0), Vector2(0.095, 0.04), Vector2(0.075, 0.05), Vector2(0.06, 0.03), Vector2(0, 0.045)], 18), V.paint(V.CREAM, 0.8, 0.1, 3.0), Vector3(s * 0.16, 0.06, 0.35), OUT)
		V.put(head, V.dome(0.034), TP.mat(V.INK, 0.4), Vector3(s * 0.16, 0.06, 0.385))
		V.put(head, V.lathe([Vector2(0.13, 0), Vector2(0.13, 0.05), Vector2(0.08, 0.08), Vector2(0.05, 0.14), Vector2(0, 0.15)], 16), steel, Vector3(s * 0.42, 0.02, 0), Vector3(0, 0, -90.0 * s))
	var grin: Array = []
	for i: int in 6:
		grin.append(PackedVector2Array([Vector2(-0.18 + i * 0.072, -0.21), Vector2(-0.18 + i * 0.072, -0.13)]))
	grin.append(PackedVector2Array([Vector2(-0.21, -0.17), Vector2(0.21, -0.17)]))
	V.put(head, V.ink(grin, 0.018), TP.mat(V.CREAM, 0.8), Vector3(0, 0, 0.345))
	var coil: Array = []
	for i: int in 41:
		coil.append(Vector3(cos(i * 0.9) * 0.05, 0.33 + i * 0.008, sin(i * 0.9) * 0.05))
	V.put(head, V.tube(coil, 0.012, 5), steel)
	V.put(head, ProcMesh.sphere(0.075, 12, 8), V.paint(TP.ORANGE, 0.7, 0.1, 3.0), Vector3(0, 0.71, 0))
	for t: float in [32.0, -48.0]:
		V.put(head, V.slab(V.round_rect(0.32, 0.095, 0.045), 0.012, 0.004), V.cloth(Color(0.74, 0.58, 0.42)), Vector3(0.27, 0.23, 0.346 + t * 0.0001), Vector3(0, 0, t))
	# The key in its back.
	V.put(g, ProcMesh.cyl(0.05, 0.05, 0.40, 10), brass, Vector3(0.26, 1.45, -0.52), OUT)
	for s: float in [-1.0, 1.0]:
		V.put(g, V.pierced(V.ngon(14, 0.20), V.ngon(14, 0.095), 0.06), brass, Vector3(0.26 + s * 0.19, 1.45 + s * 0.05, -0.74), Vector3(0, 0, 0))


## A locket lying open: a leaf cut in one half, and in the other, where a photo should be, a seed.
static func _seed_locket(g: Node3D) -> void:
	var brass: Material = V.metal(TP.BRASS, 0.32)
	V.put(g, ProcMesh.rounded_box(Vector3(3.0, 0.20, 1.70), 0.08, 3), V.cloth(Color(0.17, 0.20, 0.23)), Vector3(0, 0.10, 0.05))
	var piping: Array = []
	for p: Vector2 in V.round_rect(3.0, 1.70, 0.12):
		piping.append(Vector3(p.x, 0.10, 0.05 + p.y))
	V.put(g, V.tube(piping, 0.028, 6, true), V.cloth(Color(0.42, 0.36, 0.25)))
	for s: float in [-1.0, 1.0]:
		var h := Node3D.new()
		h.transform = ProcMesh.xf(Vector3(s * 0.70, 0.83, -0.08), Vector3(-24, -s * 17.0, 0))
		g.add_child(h)
		V.put(h, V.lathe([Vector2(0, -0.17), Vector2(0.30, -0.155), Vector2(0.52, -0.09), Vector2(0.64, 0.0), Vector2(0.67, 0.02), Vector2(0.67, 0.06), Vector2(0.64, 0.085), Vector2(0.58, 0.085), Vector2(0.55, 0.05), Vector2(0.54, 0.0), Vector2(0, -0.01)], 40), brass, Vector3.ZERO, OUT)
		V.put(h, ProcMesh.torus(0.525, 0.56, 36, 6), V.metal(TP.BRASS.lightened(0.15), 0.25), Vector3(0, 0, 0.03), OUT)
		if s < 0.0:
			V.put(h, ProcMesh.cyl(0.53, 0.53, 0.02, 32), V.cloth(V.CREAM), Vector3(0, 0, 0.0), OUT)
			# A striped seed, held by two stitches.
			var seed_ := func(u: float, v: float) -> Vector3:
				var r: float = 0.155 * sin(PI * pow(v, 0.72))
				return Vector3(cos(u * TAU) * r, lerpf(-0.25, 0.27, v), -sin(u * TAU) * r * 0.62)
			V.put(h, V.sheet_closed(18, 12, seed_), TP.mat(Color(0.13, 0.10, 0.08), 0.5), Vector3(0, 0, 0.09), Vector3(0, 0, -22))
			var stripes: Array = []
			for k: int in 5:
				var line: Array = []
				for i: int in 9:
					line.append(seed_.call(0.75 + (k - 2) * 0.075, 0.08 + i * 0.105) * 1.015)
				stripes.append(ProcMesh.part(V.tube(line, 0.007, 4)))
			V.put(h, ProcMesh.merge(stripes), TP.mat(V.CREAM, 0.7), Vector3(0, 0, 0.09), Vector3(0, 0, -22))
			for y: float in [-0.10, 0.11]:
				V.put(h, V.tube([Vector3(-0.19, y, 0.02), Vector3(-0.13, y, 0.13), Vector3(0, y, 0.20), Vector3(0.13, y, 0.13), Vector3(0.19, y, 0.02)], 0.010, 5), V.cloth(Color(0.42, 0.52, 0.32)), Vector3(0, 0, 0), Vector3(0, 0, -22))
		else:
			var stem: Array = [V._line([Vector2(-0.10, -0.38), Vector2(-0.02, -0.10), Vector2(0.0, 0.14), Vector2(0.06, 0.38)], 4)]
			V.put(h, V.ink(stem, 0.022), TP.mat(Color(0.23, 0.17, 0.08), 0.7), Vector3(0, 0, 0.012))
			var leaves: Array = []
			for l: Array in [[Vector2(-0.16, -0.10), 140.0], [Vector2(0.14, -0.04), 35.0], [Vector2(-0.12, 0.14), 130.0], [Vector2(0.17, 0.18), 40.0], [Vector2(0.09, 0.40), 72.0]]:
				leaves.append(V._leaf(l[0], 0.13 if l != null else 0.1, l[1]))
			V.put(h, V.ink(leaves, 0.10, Callable(), true), TP.mat(Color(0.30, 0.22, 0.10), 0.65, 0.2), Vector3(0, 0, 0.012))
	# The hinge, the loop and its chain.
	V.put(g, ProcMesh.cyl(0.05, 0.05, 0.50, 10), brass, Vector3(0, 0.82, 0.02), Vector3(-24, 0, 0))
	V.put(g, ProcMesh.torus(0.075, 0.115, 16, 6), brass, Vector3(-0.70, 1.50, -0.42), Vector3(50, 0, 0))
	var way: Array = V._curve([Vector3(-0.72, 1.56, -0.48), Vector3(-1.12, 1.02, -0.62), Vector3(-1.36, 0.36, -0.42), Vector3(-1.34, 0.23, 0.10), Vector3(-0.90, 0.23, 0.56), Vector3(-0.20, 0.23, 0.62), Vector3(0.35, 0.23, 0.46), Vector3(0.90, 0.23, 0.62), Vector3(1.24, 0.23, 0.40)], 6)
	V.put(g, chain(way, 0.062), brass)
	V.put(g, ProcMesh.torus(0.05, 0.075, 14, 6), brass, Vector3(1.29, 0.23, 0.36))


## A snow globe: a town with its lights on, and nothing lying in its streets but snow.
static func _snow_globe(g: Node3D) -> void:
	V.put(g, V.lathe([Vector2(0, 0), Vector2(0.98, 0), Vector2(1.04, 0.04), Vector2(1.04, 0.13), Vector2(0.98, 0.18), Vector2(0.95, 0.22), Vector2(0.86, 0.38), Vector2(0.80, 0.48), Vector2(0.80, 0.52), Vector2(0.84, 0.55), Vector2(0.84, 0.61), Vector2(0.78, 0.65), Vector2(0, 0.65)], 40), V.wood(Color(0.30, 0.17, 0.10), Vector3(0.6, 2.4, 0.6)))
	V.put(g, V.lathe([Vector2(0.80, 0.62), Vector2(0.80, 0.69), Vector2(0.74, 0.73), Vector2(0.70, 0.73)], 40), V.metal(TP.BRASS, 0.32))
	var plate := func(u: float, v: float) -> Vector3:
		var a: float = lerpf(-0.36, 0.36, u)
		var r: float = lerpf(0.965, 0.885, v)
		return Vector3(sin(a) * r, lerpf(0.23, 0.38, v), cos(a) * r)
	V.put(g, V.sheet(10, 1, plate, 0.02), V.metal(TP.BRASS, 0.3))
	# A leaf cut into the plate.
	V.put(g, V.ink([V._line([Vector2(-0.10, 0), Vector2(0.10, 0)], 6)], 0.075, func(p: Vector2) -> Vector3: return plate.call(0.5 + p.x / 0.68, 0.5 + p.y / 0.17) + Vector3(0, 0.004, 0.008), true), TP.mat(Color(0.20, 0.14, 0.07), 0.8))
	var snow: Material = V.skin(Color(0.80, 0.84, 0.88), 0.95, 0.0, "smudge", Vector3.ONE * 1.4, 0.4)
	V.put(g, V.lathe([Vector2(0.72, 0.74), Vector2(0.80, 0.86), Vector2(0.835, 0.96), Vector2(0.60, 1.02), Vector2(0.30, 1.10), Vector2(0, 1.12)], 32), snow)
	# The town.
	var walls: Array = []
	var roofs: Array = []
	var lit: Array = []
	var caps: Array = []
	for t: Array in [[-0.38, 0.10, 0.20, 0.52, 0.18], [-0.12, -0.10, 0.22, 0.98, 0.20], [0.15, 0.04, 0.19, 0.70, 0.19], [0.40, -0.12, 0.20, 0.46, 0.20], [0.36, 0.26, 0.21, 0.26, 0.18], [-0.12, 0.36, 0.24, 0.22, 0.18], [-0.46, -0.22, 0.18, 0.36, 0.18], [0.12, -0.34, 0.20, 0.56, 0.18]]:
		var base: float = 1.13 - 0.16 * (absf(t[0]) + absf(t[1]))
		walls.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(t[2], t[3], t[4]), 0.012, 1), ProcMesh.xf(Vector3(t[0], base + t[3] * 0.5 - 0.06, t[1]))))
		var top: float = base + t[3] - 0.06
		if t[3] < 0.3:
			var gable := PackedVector2Array([Vector2(-t[2] * 0.62, 0), Vector2(t[2] * 0.62, 0), Vector2(0, 0.15)])
			roofs.append(ProcMesh.part(V.slab(gable, t[4] * 1.15, 0.01), ProcMesh.xf(Vector3(t[0], top, t[1]))))
		else:
			caps.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(t[2] * 1.06, 0.04, t[4] * 1.06), 0.018, 1), ProcMesh.xf(Vector3(t[0], top + 0.012, t[1]))))
		for r: int in int(t[3] / 0.105):
			for k: int in 2:
				if (r * 3 + k + int(absf(t[0]) * 20.0)) % 3 != 0:
					lit.append(ProcMesh.part(ProcMesh.box(Vector3(0.045, 0.05, t[4] + 0.008)), ProcMesh.xf(Vector3(t[0] - 0.045 + k * 0.09, base + 0.05 + r * 0.10, t[1]))))
	V.put(g, ProcMesh.merge(walls), V.paper(Color(0.60, 0.57, 0.51)))
	V.put(g, ProcMesh.merge(roofs), TP.mat(TP.ORANGE.darkened(0.25), 0.8))
	V.put(g, ProcMesh.merge(caps), snow)
	V.put(g, ProcMesh.merge(lit), V.glow(Color(0.95, 0.56, 0.20), 0.5))
	V.put(g, V.tube([Vector3(-0.12, 1.98, -0.10), Vector3(-0.12, 2.18, -0.10)], [0.02, 0.006], 6), TP.mat(TP.GRAPHITE, 0.6))
	var trees: Array = []
	for t: Vector2 in [Vector2(0.12, 0.44), Vector2(-0.44, 0.38), Vector2(0.58, 0.10), Vector2(0.02, 0.56)]:
		for k: int in 3:
			trees.append(ProcMesh.part(ProcMesh.cyl(0.0, 0.085 - k * 0.018, 0.12, 9), ProcMesh.xf(Vector3(t.x, 1.06 + k * 0.065, t.y))))
	V.put(g, ProcMesh.merge(trees), TP.mat(Color(0.18, 0.28, 0.19), 0.9))
	var flakes: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 60:
		var y: float = rng.randf_range(-0.25, 0.80)
		var r: float = sqrt(maxf(0.0, 0.80 - y * y)) * sqrt(rng.randf())
		flakes.append(ProcMesh.part(ProcMesh.sphere(0.014 + 0.005 * (i % 3), 5, 2), ProcMesh.xf(Vector3(cos(i * 2.4) * r, 1.42 + y, sin(i * 2.4) * r))))
	V.put(g, ProcMesh.merge(flakes), TP.mat(Color(0.92, 0.94, 0.96), 0.9))
	var globe: Array = []
	for i: int in 17:
		var a: float = lerpf(-0.80, PI * 0.5, i / 16.0)
		globe.append(Vector2(cos(a) * 0.98, 1.42 + sin(a) * 0.98))
	V.put(g, V.lathe(globe, 36), V.glass(Color(0.70, 0.84, 0.90, 0.14), 0.03))
	# Light caught along the glass.
	var shine := func(p: Vector2) -> Vector3:
		return Vector3(0, 1.42, 0) + Vector3(sin(p.x) * cos(p.y), sin(p.y), cos(p.x) * cos(p.y)) * 0.99
	V.put(g, V.ink([V.arc(Vector2(0.18, 0.12), 0.78, 182.0, 112.0, 20), V.arc(Vector2(0.18, 0.12), 0.78, 200.0, 190.0, 5)], 0.055, shine, true), V.glass(Color(1, 1, 1, 0.42), 0.2))


## The stencil that marked every supply crate, propped on a piece of one. WREN's note is still tied to
## it: a small bird and a question mark.
static func _crate_stencil(g: Node3D) -> void:
	V.put(g, ProcMesh.rounded_box(Vector3(2.5, 0.46, 0.42), 0.03, 2), V.wood(Color(0.40, 0.28, 0.17), Vector3(0.25, 2.2, 2.2)), Vector3(0.04, 0.23, -0.40))
	V.put(g, ProcMesh.rounded_box(Vector3(2.44, 0.44, 0.40), 0.03, 2), V.wood(Color(0.35, 0.24, 0.15), Vector3(0.25, 2.2, 2.2)), Vector3(0.0, 0.69, -0.42), Vector3(0, -2, 0))
	for x: float in [-1.02, 1.02]:
		for y: float in [0.23, 0.69]:
			V.screw(g, Vector3(x, y, -0.19), 0.05, x * 60.0 + y * 80.0)
	var s := Node3D.new()
	s.transform = ProcMesh.xf(Vector3(0, 0.0, 0.20), Vector3(-15, 0, 0))
	g.add_child(s)
	var plate: Material = V.metal(Color(0.46, 0.48, 0.48), 0.5)
	var arrow := PackedVector2Array([Vector2(0, 0.27), Vector2(-0.24, 0.02), Vector2(-0.09, 0.02), Vector2(-0.09, -0.26), Vector2(0.09, -0.26), Vector2(0.09, 0.02), Vector2(0.24, 0.02)])
	var drop := PackedVector2Array()
	for i: int in 14:
		var a: float = TAU * i / 14.0
		drop.append(Vector2(sin(a) * 0.17, -0.07 + cos(a) * 0.17) if i != 0 else Vector2(0, 0.27))
	var leaf := PackedVector2Array()
	for i: int in 14:
		var a: float = TAU * i / 14.0
		leaf.append(Vector2(cos(a) * 0.27, sin(a) * 0.14 * (1.0 - 0.25 * cos(a))).rotated(0.7))
	var bar := PackedVector2Array([Vector2(-0.26, -0.07), Vector2(0.26, -0.07), Vector2(0.26, 0.07), Vector2(-0.26, 0.07)])
	var cell := PackedVector2Array([Vector2(-0.36, -0.36), Vector2(0.36, -0.36), Vector2(0.36, 0.36), Vector2(-0.36, 0.36)])
	var solid: Array = []
	var spray: Array = []
	var holes: Array = [arrow, V.ngon(6, 0.26, 30.0), drop, bar, leaf, bar]
	for i: int in 6:
		var at := Transform3D(Basis.IDENTITY, Vector3((i % 3 - 1) * 0.72, 1.20 if i < 3 else 0.48, 0))
		solid.append(ProcMesh.part(V.pierced(cell, holes[i], 0.03), at))
		# Orange paint left round each opening, uneven.
		var wide: PackedVector2Array = Geometry2D.offset_polygon(holes[i], 0.055, Geometry2D.JOIN_ROUND)[0]
		var soft := PackedVector2Array()
		for k: int in 72:
			var a: float = TAU * k / 72.0
			soft.append((V._reach(wide, a) * (1.0 + 0.045 * sin(k * 0.55 + i) + 0.02 * sin(k * 1.4))).clamp(Vector2.ONE * -0.355, Vector2.ONE * 0.355))
		spray.append(ProcMesh.part(V.pierced(soft, holes[i], 0.036), at))
	for x: float in [-1.0, 1.0]:
		solid.append(ProcMesh.part(ProcMesh.box(Vector3(0.12, 1.68, 0.03)), ProcMesh.xf(Vector3(x * 1.14, 0.84, 0))))
	for y: float in [0.06, 1.62]:
		solid.append(ProcMesh.part(ProcMesh.box(Vector3(2.16, 0.12, 0.03)), ProcMesh.xf(Vector3(0, y, 0))))
	V.put(s, ProcMesh.merge(solid), plate)
	V.put(s, ProcMesh.merge(spray), V.paint(TP.ORANGE.darkened(0.12), 0.66, 0.1, 4.0))
	# The bridge that keeps the middle of the hexagon in.
	V.put(s, V.slab(V.ngon(6, 0.13, 30.0), 0.03, 0.004), plate, Vector3(0, 1.20, 0))
	V.put(s, ProcMesh.box(Vector3(0.05, 0.50, 0.03)), plate, Vector3(0, 1.20, 0))
	# A folded lip along the top, and the note.
	V.put(s, ProcMesh.rounded_box(Vector3(2.40, 0.05, 0.10), 0.02, 1), plate, Vector3(0, 1.69, -0.03))
	V.put(s, V.lathe([Vector2(0.03, 0), Vector2(0.065, 0), Vector2(0.06, 0.03), Vector2(0.03, 0.03)], 14), V.metal(TP.BRASS, 0.35), Vector3(1.06, 1.60, 0.012), OUT)
	V.put(s, V.tube([Vector3(1.06, 1.60, 0.05), Vector3(1.10, 1.42, 0.09), Vector3(1.03, 1.24, 0.08), Vector3(1.05, 1.16, 0.07)], 0.013, 5), V.cloth(Color(0.55, 0.42, 0.28)))
	var note := Node3D.new()
	note.transform = ProcMesh.xf(Vector3(1.04, 0.88, 0.075), Vector3(4, -4, -7))
	s.add_child(note)
	V.put(note, V.slab(PackedVector2Array([Vector2(-0.23, -0.32), Vector2(0.23, -0.32), Vector2(0.23, 0.20), Vector2(0.12, 0.32), Vector2(-0.12, 0.32), Vector2(-0.23, 0.20)]), 0.02, 0.005), V.paper(V.CREAM))
	V.put(note, V.ink([V.arc(Vector2(-0.075, 0.075), 0.085, 165.0, 25.0), V.arc(Vector2(0.075, 0.075), 0.085, 155.0, 15.0), V.arc(Vector2(0.0, -0.055), 0.062, 170.0, -70.0), PackedVector2Array([Vector2(0.021, -0.113), Vector2(0.0, -0.14), Vector2(0.0, -0.175)]), PackedVector2Array([Vector2(0.0, -0.21), Vector2(0.0, -0.245)])], 0.026), TP.mat(Color(0.14, 0.20, 0.32), 0.9), Vector3(0, 0, 0.012))


## A golden bolt on its head. A small nut and a large one have been tried. It has singed the paper.
static func _golden_bolt(g: Node3D) -> void:
	var gold: Material = V.metal(Color(0.78, 0.54, 0.17), 0.28)
	var steel: Material = V.metal(Color(0.44, 0.45, 0.46), 0.42)
	var scrap := func(u: float, v: float) -> Vector3:
		var x: float = lerpf(-1.05, 1.85, u)
		var z: float = lerpf(1.05, -0.95, v)
		return Vector3(x + 0.04 * sin(v * 23.0), 0.03 + 0.15 * pow(maxf(0.0, u * 0.6 + v - 1.12) / 0.48, 2.0), z + 0.03 * sin(u * 19.0))
	V.put(g, V.sheet(20, 14, scrap, 0.02), V.paper(V.CREAM), Vector3.ZERO, Vector3(0, 8, 0))
	for r: Array in [[0.80, 0.036, Color(0.50, 0.36, 0.21)], [0.72, 0.040, Color(0.30, 0.20, 0.13)]]:
		var burn: PackedVector2Array = []
		for i: int in 40:
			burn.append(Vector2.from_angle(TAU * i / 40.0) * (float(r[0]) + 0.03 * sin(i * 1.7) + 0.02 * sin(i * 3.1)))
		V.put(g, V.slab(burn, 0.004, 0.001), TP.mat(r[2], 0.95), Vector3(0, r[1], 0), FLAT)
	V.put(g, V.slab(V.ngon(6, 0.64, 12.0), 0.40, 0.045), gold, Vector3(0, 0.25, 0), FLAT)
	V.put(g, V.lathe([Vector2(0.50, 0.44), Vector2(0.50, 0.48), Vector2(0.37, 0.50), Vector2(0.325, 0.54), Vector2(0.32, 0.78), Vector2(0.29, 0.80)], 32), gold)
	var screw_ := func(u: float, v: float) -> Vector3:
		var y: float = lerpf(0.78, 2.12, v)
		var t: float = fposmod((y - 0.78) / 0.145 - u, 1.0)
		var r: float = 0.265 + 0.065 * (1.0 - absf(t * 2.0 - 1.0))
		r = minf(r, 0.27 + maxf(0.0, (2.12 - y) * 0.8))
		return Vector3(sin(u * TAU) * r, y, cos(u * TAU) * r)
	V.put(g, V.sheet_closed(20, 66, screw_), gold)
	V.put(g, V.lathe([Vector2(0.27, 2.11), Vector2(0.22, 2.16), Vector2(0, 2.17)], 24), gold)
	# A nut that is too small, left where it stopped.
	V.put(g, V.pierced(V.ngon(6, 0.30), V.ngon(16, 0.15), 0.18), steel, Vector3(0.02, 2.27, 0.01), Vector3(-86, 20, 5))
	V.put(g, V.lathe([Vector2(0.15, -0.09), Vector2(0.135, -0.05), Vector2(0.15, -0.02), Vector2(0.135, 0.01), Vector2(0.15, 0.04), Vector2(0.15, 0.09)], 16, 0, 0.0, true), TP.mat(Color(0.12, 0.12, 0.12), 0.7), Vector3(0.02, 2.27, 0.01), Vector3(4, 0, 5))
	# And one that is much too big.
	V.put(g, V.pierced(V.ngon(6, 0.62, 8.0), V.ngon(20, 0.40), 0.30), V.paint(Color(0.34, 0.33, 0.32), 0.45, 0.8, 6.0), Vector3(1.28, 0.20, 0.35), FLAT)
	V.put(g, V.lathe([Vector2(0.405, -0.14), Vector2(0.37, -0.09), Vector2(0.405, -0.04), Vector2(0.37, 0.01), Vector2(0.405, 0.06), Vector2(0.40, 0.14)], 22, 0, 0.0, true), TP.mat(Color(0.16, 0.13, 0.11), 0.7), Vector3(1.28, 0.20, 0.35))


## A sliver of a street lamp's globe, still in its iron collar and still lit.
static func _glow_shard(g: Node3D) -> void:
	var iron: Material = V.paint(Color(0.17, 0.22, 0.20), 0.56, 0.7, 4.0)
	V.put(g, V.lathe([Vector2(0, 0), Vector2(0.96, 0), Vector2(1.0, 0.03), Vector2(1.0, 0.14), Vector2(0.95, 0.18), Vector2(0.72, 0.20), Vector2(0.64, 0.26), Vector2(0.62, 0.44), Vector2(0.70, 0.48), Vector2(0.72, 0.52), Vector2(0.72, 0.60), Vector2(0.67, 0.64), Vector2(0.58, 0.64), Vector2(0.55, 0.60), Vector2(0.55, 0.40), Vector2(0, 0.38)], 36), iron)
	for i: int in 6:
		var a: float = TAU * i / 6.0 + 0.2
		V.put(g, V.slab(V.ngon(6, 0.085, i * 17.0), 0.09, 0.015), V.paint(Color(0.34, 0.26, 0.20), 0.45, 0.9, 2.0), Vector3(sin(a) * 0.84, 0.22, cos(a) * 0.84), FLAT)
	for i: int in 3:  # the grub screws that held the globe
		var a: float = TAU * i / 3.0 + 0.35
		var n := Node3D.new()
		n.transform = V.at(0.73, 0.56, rad_to_deg(a))
		g.add_child(n)
		V.put(n, ProcMesh.cyl(0.035, 0.035, 0.16, 8), V.metal(TP.BRASS, 0.4), Vector3(0, 0, 0.04), OUT)
		V.put(n, V.lathe([Vector2(0.065, 0.08), Vector2(0.065, 0.13), Vector2(0, 0.14)], 20, 10, 0.06), V.metal(TP.BRASS, 0.4), Vector3.ZERO, OUT)
	# The glass: a tall broken piece of a ball, a hand's breadth across.
	var edge_l: Array = [-0.44, -0.50, -0.53, -0.54, -0.53, -0.36, -0.31, -0.27, 0.02]
	var edge_r: Array = [0.44, 0.49, 0.52, 0.53, 0.40, 0.42, 0.41, 0.38, 0.35]
	var shard := func(u: float, v: float) -> Vector3:
		var k: float = v * 8.0
		var i: int = mini(int(k), 7)
		var x: float = lerpf(lerpf(edge_l[i], edge_l[i + 1], k - i), lerpf(edge_r[i], edge_r[i + 1], k - i), u)
		return Vector3(x, 0.42 + v * 1.72, 0.26 - x * x * 0.95 - pow(v - 0.25, 2.0) * 0.55)
	var warm := Color(0.72, 0.36, 0.10)
	var lit: StandardMaterial3D = V.glow(warm, 0.5)
	# Brightest low in the middle, where the lamp was nearest: the shade is in the mesh.
	var amber := StandardMaterial3D.new()
	amber.vertex_color_use_as_albedo = true
	amber.vertex_color_is_srgb = true
	amber.roughness = 0.08
	amber.emission_enabled = true
	amber.emission = Color(0.62, 0.27, 0.06)
	amber.emission_energy_multiplier = 0.45
	var sliver := Node3D.new()
	sliver.rotation_degrees = Vector3(0, 14, 0)
	g.add_child(sliver)
	V.put(sliver, _shaded(V.sheet(12, 24, shard, 0.075), func(p: Vector3) -> Color:
		var far: float = Vector2(p.x / 0.50, (p.y - 0.95) / 0.95).length()
		return Color(1.0, 0.86, 0.58).lerp(Color(0.80, 0.38, 0.10), smoothstep(0.05, 1.05, far))), amber)
	var rim: Array = []
	for i: int in 25:
		rim.append(shard.call(0.0, i / 24.0) + Vector3(0, 0, -0.034))
	for i: int in range(24, -1, -1):
		rim.append(shard.call(1.0, i / 24.0) + Vector3(0, 0, -0.034))
	V.put(sliver, V.tube(rim, 0.017, 5), V.glow(Color(1.0, 0.74, 0.40), 0.7))
	# One crack that has not let go yet.
	var on := func(p: Vector2) -> Vector3: return shard.call(p.x, p.y) + Vector3(0, 0, 0.005)
	V.put(sliver, V.ink([V._line([Vector2(0.99, 0.40), Vector2(0.80, 0.47), Vector2(0.70, 0.45), Vector2(0.48, 0.60), Vector2(0.44, 0.70)], 5), V._line([Vector2(0.70, 0.45), Vector2(0.60, 0.40)], 3)], 0.010, on), TP.mat(Color(0.95, 0.80, 0.58), 0.3))
	for t: Array in [[Vector3(0.66, 0.03, 1.12), 20.0, 0.17], [Vector3(1.10, 0.03, 0.72), 70.0, 0.11]]:
		V.put(g, V.slab(PackedVector2Array([Vector2(-1, -0.5), Vector2(0.7, -0.7), Vector2(1.1, 0.3), Vector2(-0.2, 0.9)].map(func(p: Vector2) -> Vector2: return p * float(t[2]))), 0.05, 0.012), lit, t[0], Vector3(-90, t[1], 0))


## A jar of rain with the lid taped down and waxed. The tag says: no lifting the lid.
static func _rain_jar(g: Node3D) -> void:
	var water := func(r: float, y: float) -> Vector2: return Vector2(r, y)
	V.put(g, V.lathe([water.call(0, 0.07), water.call(0.56, 0.07), water.call(0.61, 0.14), water.call(0.61, 0.92), water.call(0.59, 0.95), water.call(0, 0.945)], 32), V.glass(Color(0.27, 0.36, 0.38, 0.62), 0.05))
	var jar: StandardMaterial3D = V.glass(Color(0.66, 0.80, 0.82, 0.20), 0.04)
	jar.render_priority = 1  # drawn over the water
	V.put(g, V.lathe([Vector2(0, 0.0), Vector2(0.56, 0.0), Vector2(0.66, 0.05), Vector2(0.68, 0.14), Vector2(0.68, 1.02), Vector2(0.64, 1.16), Vector2(0.55, 1.24), Vector2(0.55, 1.36)], 36), jar)
	for y: float in [0.10, 1.05]:  # moulded rings in the glass
		V.put(g, ProcMesh.torus(0.665, 0.705, 36, 6), jar, Vector3(0, y, 0))
	# A leaf that came down with it, and grit on the bottom.
	V.put(g, V.sheet(8, 3, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.40, 0.955 + 0.04 * pow(u - 0.5, 2.0), -(v - 0.5) * 0.20 * sin(PI * lerpf(0.04, 0.96, u))), 0.008), TP.mat(Color(0.46, 0.33, 0.14), 0.7), Vector3(0.12, 0, 0.12), Vector3(0, 35, 0))
	var grit: Array = []
	for i: int in 16:
		grit.append(ProcMesh.part(ProcMesh.sphere(0.014 + 0.006 * (i % 3), 5, 3), ProcMesh.xf(Vector3(cos(i * 2.4) * 0.12 * sqrt(i), 0.085, sin(i * 2.4) * 0.12 * sqrt(i)))))
	V.put(g, ProcMesh.merge(grit), TP.mat(Color(0.25, 0.21, 0.17), 0.9))
	# The lid, ridged at the side, with wax run down from under it.
	V.put(g, V.lathe([Vector2(0.62, 1.26), Vector2(0.64, 1.28), Vector2(0.64, 1.50), Vector2(0.60, 1.545), Vector2(0.52, 1.55), Vector2(0.49, 1.53), Vector2(0, 1.535)], 80, 40, 0.012), V.paint(Color(0.40, 0.42, 0.40), 0.58, 0.5, 3.0))
	var wax := func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var run: float = 0.03 + 0.07 * pow(absf(sin(a * 4.5 + 0.4)), 6.0) + 0.17 * pow(absf(sin(a * 2.5 + 1.0)), 40.0)
		var y: float = lerpf(1.24 - run, 1.31, v)
		var glass: float = 0.56 + 0.09 * smoothstep(1.24, 1.15, y) + 0.035 * smoothstep(1.16, 1.04, y)
		return Vector3(sin(a) * (glass + 0.02 + 0.075 * v * (1.0 if y > 1.22 else 0.0) + 0.012 * sin(v * PI)), y, cos(a) * (glass + 0.02 + 0.075 * v * (1.0 if y > 1.22 else 0.0) + 0.012 * sin(v * PI)))
	V.put(g, V.sheet_closed(90, 8, wax), TP.mat(RED.darkened(0.05), 0.38))
	# Tape right over the top and down both sides.
	var path: Array = V._curve([Vector3(-0.72, 0.86, 0), Vector3(-0.715, 1.04, 0), Vector3(-0.70, 1.20, 0), Vector3(-0.675, 1.36, 0), Vector3(-0.665, 1.50, 0), Vector3(-0.58, 1.565, 0), Vector3(-0.3, 1.565, 0), Vector3(0.3, 1.565, 0), Vector3(0.58, 1.565, 0), Vector3(0.665, 1.50, 0), Vector3(0.675, 1.36, 0), Vector3(0.70, 1.20, 0), Vector3(0.715, 1.04, 0), Vector3(0.72, 0.80, 0)], 2)
	V.put(g, V.strap(path, 0.24, 0.012, Vector3(0, 0, -1)), V.cloth(V.CREAM), Vector3.ZERO, Vector3(0, -38, 0))
	# The label: a cloud and its first drops.
	var on := func(p: Vector2) -> Vector3: return Vector3(sin(p.x) * 0.70, p.y, cos(p.x) * 0.70)
	V.put(g, V.sheet(14, 2, func(u: float, v: float) -> Vector3: return on.call(Vector2(lerpf(-0.30, 0.86, u), lerpf(0.26, 0.86, v) + 0.008 * sin(u * 30.0))), 0.012), V.paper(V.CREAM))
	var pic := func(p: Vector2) -> Vector3: return Vector3(sin(p.x) * 0.706, p.y, cos(p.x) * 0.706)
	var cloud: Array = [V._line([Vector2(0.02, 0.61), Vector2(-0.02, 0.67), Vector2(0.06, 0.72), Vector2(0.14, 0.71), Vector2(0.22, 0.79), Vector2(0.36, 0.78), Vector2(0.41, 0.71), Vector2(0.52, 0.72), Vector2(0.56, 0.65), Vector2(0.52, 0.61), Vector2(0.02, 0.61)], 2)]
	V.put(g, V.ink(cloud, 0.022, pic), TP.mat(V.INK, 0.9))
	var rain: Array = []
	for i: int in 5:
		rain.append(V._line([Vector2(0.10 + i * 0.095, 0.53 - 0.06 * (i % 2)), Vector2(0.075 + i * 0.095, 0.41 - 0.06 * (i % 2))], 4))
	V.put(g, V.ink(rain, 0.045, pic, true), TP.mat(Color(0.20, 0.36, 0.47), 0.9))
	# The tag on a string round the neck: a lid going up, crossed out.
	var hoop: Array = []
	for i: int in 24:
		var a: float = TAU * i / 24.0
		hoop.append(Vector3(sin(a) * 0.66, 1.185 + 0.01 * sin(a * 3.0), cos(a) * 0.66))
	V.put(g, V.tube(hoop, 0.018, 5, true), V.cloth(Color(0.55, 0.42, 0.28)))
	V.put(g, V.tube([Vector3(-0.38, 1.18, 0.56), Vector3(-0.55, 1.05, 0.72), Vector3(-0.62, 0.82, 0.80)], 0.014, 5), V.cloth(Color(0.55, 0.42, 0.28)))
	var tag := Node3D.new()
	tag.transform = ProcMesh.xf(Vector3(-0.66, 0.54, 0.80), Vector3(-9, -20, 8))
	g.add_child(tag)
	V.put(tag, V.slab(PackedVector2Array([Vector2(-0.20, -0.30), Vector2(0.20, -0.30), Vector2(0.20, 0.20), Vector2(0.10, 0.31), Vector2(-0.10, 0.31), Vector2(-0.20, 0.20)]), 0.018, 0.005), V.paper(Color(0.66, 0.54, 0.37)))
	V.put(tag, V.ink([PackedVector2Array([Vector2(-0.10, -0.19), Vector2(-0.10, 0.0)]), PackedVector2Array([Vector2(-0.10, -0.19), Vector2(0.10, -0.19), Vector2(0.10, 0.0)]), PackedVector2Array([Vector2(-0.12, 0.05), Vector2(0.11, 0.13)])], 0.024), TP.mat(V.INK, 0.9), Vector3(0, 0, 0.012))
	V.put(tag, V.ink([PackedVector2Array([Vector2(-0.15, -0.23), Vector2(0.15, 0.16)]), PackedVector2Array([Vector2(-0.15, 0.16), Vector2(0.15, -0.23)])], 0.034), TP.mat(RED, 0.8), Vector3(0, 0, 0.015))


## A paper boat folded from a coupon: the dotted line to cut along runs up its side. The hull is dark
## where the puddle came to.
static func _paper_boat(g: Node3D) -> void:
	var card: Material = V.paper(Color(0.84, 0.79, 0.67))
	var side := func(u: float, v: float, z: float, out: float) -> Vector3:
		var e: float = absf(u * 2.0 - 1.0)
		var x: float = lerpf(-1.0, 1.0, u) * lerpf(0.88, 1.55, v)
		var y: float = v * (0.60 + 0.42 * pow(e, 1.5)) + 0.03
		var w: float = (0.22 + 0.30 * v) * (1.0 - pow(e, 1.7)) + out
		return Vector3(x, y, w * z)
	V.put(g, V.sheet(20, 6, func(u: float, v: float) -> Vector3: return side.call(u, v, 1.0, 0.012), 0.022), card)
	V.put(g, V.sheet(20, 6, func(u: float, v: float) -> Vector3: return side.call(1.0 - u, v, -1.0, 0.012), 0.022), card)
	V.put(g, V.sheet(20, 2, func(u: float, v: float) -> Vector3: return side.call(u, 0.0, 1.0 - 2.0 * v, 0.0) + Vector3(0, 0.012, 0), 0.02), card)
	# The turned-up brim, folded down once on the outside.
	V.put(g, V.sheet(20, 2, func(u: float, v: float) -> Vector3: return side.call(u, lerpf(0.70, 1.0, v), 1.0, 0.034), 0.016), V.paper(Color(0.88, 0.83, 0.71)))
	V.put(g, V.sheet(20, 2, func(u: float, v: float) -> Vector3: return side.call(1.0 - u, lerpf(0.70, 1.0, v), -1.0, 0.034), 0.016), V.paper(Color(0.88, 0.83, 0.71)))
	# The wet part.
	for z: float in [1.0, -1.0]:
		V.put(g, V.sheet(24, 1, func(u: float, v: float) -> Vector3: return side.call(u if z > 0.0 else 1.0 - u, v * (0.24 + 0.03 * sin(u * 21.0) + 0.02 * sin(u * 47.0)), z, 0.018), 0.004), V.paper(Color(0.56, 0.49, 0.37)))
	# The sail, two leaves of the same fold.
	for z: float in [1.0, -1.0]:
		V.put(g, V.sheet(8, 8, func(u: float, v: float) -> Vector3:
			var x: float = (u * 2.0 - 1.0) * z * 0.80 * (1.0 - v)
			return Vector3(x, 0.30 + v * 1.36, z * (0.16 * (1.0 - v) * (1.0 - 0.6 * absf(u * 2.0 - 1.0)) + 0.016)), 0.018), card)
	# What was printed on it: a thick orange stripe, a price struck through, bars, and the dotted line.
	var hull := func(p: Vector2) -> Vector3: return side.call(p.x, p.y, 1.0, 0.018)
	var sail := func(p: Vector2) -> Vector3:
		return Vector3(p.x, p.y, 0.16 * (1.0 - (p.y - 0.30) / 1.36) * (1.0 - 0.6 * minf(1.0, absf(p.x) / maxf(0.80 * (1.0 - (p.y - 0.30) / 1.36), 0.01))) + 0.024)
	V.put(g, V.ink([V._line([Vector2(-0.52, 0.72), Vector2(0.52, 0.72)], 12)], 0.12, sail), TP.mat(TP.ORANGE.darkened(0.2), 0.9))
	V.put(g, V.ink([V._line([Vector2(-0.12, 0.89), Vector2(0.12, 1.15)], 4), V._line([Vector2(-0.10, 1.11), Vector2(-0.04, 1.11), Vector2(-0.04, 1.05), Vector2(-0.10, 1.05), Vector2(-0.10, 1.11)], 1), V._line([Vector2(0.05, 0.97), Vector2(0.11, 0.97), Vector2(0.11, 0.91), Vector2(0.05, 0.91), Vector2(0.05, 0.97)], 1)], 0.032, sail), TP.mat(V.INK, 0.9))
	var bars: Array = []
	for i: int in 12:
		if i % 5 != 3:
			bars.append(PackedVector2Array([Vector2(0.60 + i * 0.016, 0.33), Vector2(0.60 + i * 0.016, 0.60)]))
	V.put(g, V.ink(bars, 0.0075, hull), TP.mat(V.INK, 0.9))
	var dots: Array = []
	for i: int in 11:
		dots.append(PackedVector2Array([Vector2(0.10 + i * 0.04, 0.50), Vector2(0.124 + i * 0.04, 0.50)]))
	V.put(g, V.ink(dots, 0.024, hull), TP.mat(V.INK, 0.9))
	V.put(g, V.ink([V._line([Vector2(0.255, 0.36), Vector2(0.29, 0.44)], 2), V._line([Vector2(0.285, 0.36), Vector2(0.25, 0.44)], 2)], 0.022, hull), TP.mat(V.INK, 0.9))
	# What is left of the puddle.
	V.put(g, V.sheet_closed(36, 4, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = (1.0 - v) * (1.0 + 0.12 * sin(a * 2.0 + 0.6) + 0.06 * sin(a * 5.0))
		return Vector3(sin(a) * r * 1.75, 0.014 * (1.0 - pow(1.0 - v, 6.0)) + 0.002, cos(a) * r * 0.86)), V.glass(Color(0.16, 0.22, 0.24, 0.72), 0.03), Vector3(0.05, 0, 0.08))


## A combination spanner propped on a block. Tape for a grip, and on the left of its jaw the paint of
## every machine it has hit.
static func _lucky_spanner(g: Node3D) -> void:
	V.put(g, ProcMesh.rounded_box(Vector3(1.50, 0.98, 0.62), 0.035, 2), V.wood(Color(0.36, 0.25, 0.16), Vector3(0.3, 2.2, 2.2)), Vector3(-0.10, 0.49, -0.36), Vector3(0, 7, 0))
	V.put(g, V.lathe([Vector2(0.0, 0), Vector2(0.10, 0.0), Vector2(0.10, 0.02), Vector2(0, 0.03)], 14), V.metal(V.STEEL, 0.5), Vector3(-0.60, 0.30, -0.12), OUT)  # an old nail
	var s := Node3D.new()
	s.transform = ProcMesh.xf(Vector3(0.22, 0.43, 0.40), Vector3(-21, 0, 10))
	g.add_child(s)
	var steel: Material = V.metal(Color(0.58, 0.60, 0.61), 0.3)
	# The shank, waisted, with a sunk panel down each side.
	var shank := PackedVector2Array([Vector2(-0.20, 0.28), Vector2(0.20, 0.28), Vector2(0.155, 0.48), Vector2(0.145, 1.0), Vector2(0.155, 1.66), Vector2(0.23, 1.90), Vector2(-0.23, 1.90), Vector2(-0.155, 1.66), Vector2(-0.145, 1.0), Vector2(-0.155, 0.48)])
	V.put(s, V.slab(shank, 0.17, 0.045), steel)
	V.put(s, V.slab(V.round_rect(0.13, 0.50, 0.06), 0.02, 0.006), V.metal(Color(0.30, 0.31, 0.32), 0.6), Vector3(0, 1.52, 0.078))
	# The ring, twelve-sided inside.
	var star := PackedVector2Array()
	for i: int in 24:
		star.append(Vector2.from_angle(TAU * i / 24.0) * (0.235 if i % 2 == 0 else 0.205))
	V.put(s, V.pierced(V.ngon(32, 0.37), star, 0.22), steel)
	for z: float in [0.11, -0.11]:
		V.put(s, ProcMesh.torus(0.25, 0.36, 32, 8), steel, Vector3(0, 0, z), OUT, Vector3(1, 0.45, 1))
	# The jaw, set at an angle.
	var jaw := PackedVector2Array()
	for i: int in 21:
		jaw.append(Vector2.from_angle(deg_to_rad(90.0 + 34.0 + i * (292.0 / 20.0))) * Vector2(0.47, 0.50))
	jaw.append_array([Vector2(0.165, 0.42), Vector2(0.165, 0.02), Vector2(0.09, -0.07), Vector2(-0.09, -0.07), Vector2(-0.165, 0.02), Vector2(-0.165, 0.42)])
	V.put(s, V.slab(jaw, 0.23, 0.03), steel, Vector3(0, 2.14, 0), Vector3(0, 0, 15))
	# Scrapes of other people's paint on the left side, and a few dings.
	var jaw_side := Node3D.new()
	jaw_side.transform = ProcMesh.xf(Vector3(0, 2.14, 0.117), Vector3(0, 0, 15))
	s.add_child(jaw_side)
	V.put(jaw_side, V.ink([V._line([Vector2(-0.40, 0.10), Vector2(-0.30, -0.04)], 5), V._line([Vector2(-0.38, 0.24), Vector2(-0.28, 0.13)], 5)], 0.07, Callable(), true), TP.mat(TP.ORANGE.darkened(0.1), 0.6))
	V.put(jaw_side, V.ink([V._line([Vector2(-0.39, -0.02), Vector2(-0.27, -0.18)], 5)], 0.055, Callable(), true), TP.mat(Color(0.22, 0.38, 0.42), 0.6))
	V.put(jaw_side, V.ink([V._line([Vector2(-0.36, 0.02), Vector2(-0.24, -0.10)], 5), V._line([Vector2(-0.30, 0.30), Vector2(-0.25, 0.22)], 4)], 0.03, Callable(), true), TP.mat(V.CREAM, 0.6))
	V.put(jaw_side, V.ink([PackedVector2Array([Vector2(-0.33, -0.22), Vector2(-0.22, -0.30)]), PackedVector2Array([Vector2(0.10, -0.24), Vector2(0.24, -0.16)]), PackedVector2Array([Vector2(0.28, 0.05), Vector2(0.36, 0.20)])], 0.014), TP.mat(Color(0.16, 0.16, 0.16), 0.7))
	# Cloth tape wound round the grip.
	var wound := func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var y: float = lerpf(0.50, 1.18, v) - u * 0.0
		var step: float = 0.012 * fposmod((y - 0.5) / 0.115 - u, 1.0)
		var c := Vector2(sin(a), cos(a))
		return Vector3(signf(c.x) * pow(absf(c.x), 0.55) * (0.178 + step), y, signf(c.y) * pow(absf(c.y), 0.55) * (0.108 + step))
	V.put(s, V.sheet_closed(24, 30, wound), V.cloth(TP.ORANGE.darkened(0.34)))
	V.put(s, V.sheet(4, 2, func(u: float, v: float) -> Vector3: return Vector3(lerpf(0.02, 0.27, u), lerpf(1.08, 1.19, v) - u * 0.05, 0.128 + 0.07 * u * u), 0.012), V.cloth(TP.ORANGE.darkened(0.34)))


## A roll of printout. On five ruled lines a robot's hiccups come out as notes.
static func _hiccup_tape(g: Node3D) -> void:
	var paper: Material = V.paper(Color(0.84, 0.80, 0.70))
	var roll := Node3D.new()
	roll.position = Vector3(-1.15, 0.62, 0)
	g.add_child(roll)
	V.put(roll, V.lathe([Vector2(0.17, -0.45), Vector2(0.60, -0.45), Vector2(0.615, -0.43), Vector2(0.615, 0.43), Vector2(0.60, 0.45), Vector2(0.17, 0.45)], 40), paper, Vector3.ZERO, OUT)
	var spiral: Array = []
	for i: int in 121:
		spiral.append(Vector2.from_angle(-i * 0.3) * (0.20 + i * 0.0033))
	V.put(roll, V.ink([PackedVector2Array(spiral)], 0.010), TP.mat(Color(0.52, 0.47, 0.38), 0.9), Vector3(0, 0, 0.455))
	V.put(roll, V.lathe([Vector2(0.11, 0.45), Vector2(0.115, 0.49), Vector2(0.17, 0.49), Vector2(0.175, 0.44)], 22), V.paint(TP.GRAPHITE, 0.7, 0.1, 2.0), Vector3.ZERO, OUT)
	V.put(roll, V.lathe([Vector2(0.115, 0.49), Vector2(0.11, -0.4)], 18, 0, 0.0, true), TP.mat(Color(0.09, 0.08, 0.08), 0.9), Vector3.ZERO, OUT)
	# The tail leaves the roll underneath, waves along the ground and curls up at the end.
	var run: Array = V._curve([Vector3(-1.15, 0.024, 0), Vector3(-0.75, 0.024, 0), Vector3(-0.30, 0.16, 0), Vector3(0.20, 0.20, 0), Vector3(0.70, 0.06, 0), Vector3(1.10, 0.03, 0), Vector3(1.55, 0.12, 0), Vector3(1.92, 0.36, 0), Vector3(2.02, 0.68, 0), Vector3(1.86, 0.92, 0), Vector3(1.62, 0.90, 0)], 5)
	var n: int = run.size() - 1
	var tail := func(u: float, v: float) -> Vector3:
		var i: int = clampi(int(u * n), 0, n - 1)
		var p: Vector3 = (run[i] as Vector3).lerp(run[i + 1], u * n - i)
		return p + Vector3(0, 0, lerpf(0.45, -0.45, v) + 0.12 * sin(u * 2.6))
	V.put(g, V.sheet(n, 2, tail, 0.018), paper)
	var on := func(q: Vector2) -> Vector3:
		var p := Vector2(q.x / 4.4, q.y / 0.9)  # drawn in true sizes along the tail
		var e: float = 0.01
		var a: Vector3 = tail.call(p.x, p.y)
		var t: Vector3 = (tail.call(minf(p.x + e, 1.0), p.y) - tail.call(maxf(p.x - e, 0.0), p.y)).normalized()
		return a + Vector3(-t.y, t.x, 0).normalized() * 0.008
	var rules: Array = []
	for i: int in 5:
		rules.append(V._line([Vector2(0.44, 0.234 + i * 0.108), Vector2(4.33, 0.234 + i * 0.108)], 46))
	V.put(g, V.ink(rules, 0.012, on), TP.mat(Color(0.34, 0.42, 0.45), 0.9))
	# One steady line, and the hiccups: a jump, then a blot.
	var trace: Array = [Vector2(0.10, 0.38)]
	var heads: Array = []
	for t: Array in [[0.20, 0.50], [0.27, 0.62], [0.34, 0.50], [0.44, 0.74], [0.50, 0.62], [0.56, 0.38], [0.65, 0.50], [0.71, 0.62], [0.77, 0.74]]:
		trace.append_array([Vector2(t[0] - 0.012, 0.38), Vector2(t[0], minf(t[1] + 0.20, 0.93)), Vector2(t[0] + 0.012, 0.30), Vector2(t[0] + 0.022, 0.38)])
		heads.append(V._line([Vector2(t[0] * 4.4 - 0.125, t[1] * 0.9 - 0.03), Vector2(t[0] * 4.4 + 0.01, t[1] * 0.9 + 0.03)], 8))
	trace.append(Vector2(0.97, 0.38))
	V.put(g, V.ink([V._line(trace.map(func(p: Vector2) -> Vector2: return p * Vector2(4.4, 0.9)), 3)], 0.020, on), TP.mat(RED, 0.8))
	V.put(g, V.ink(heads, 0.105, on, true), TP.mat(RED.darkened(0.25), 0.8))
	# Holes along both edges for the sprockets.
	var holes: Array = []
	for i: int in 30:
		for v: float in [0.07, 0.93]:
			holes.append(PackedVector2Array([Vector2(0.44 + i * 0.13, v * 0.9), Vector2(0.48 + i * 0.13, v * 0.9)]))
	V.put(g, V.ink(holes, 0.04, on), TP.mat(Color(0.20, 0.18, 0.16), 0.9))


## A paper bag of crumbs, soft from being opened. Something with three toes has walked up it.
static func _crumb_bag(g: Node3D) -> void:
	var f := FastNoiseLite.new()
	f.seed = 3
	f.frequency = 1.1
	var kraft := Color(0.43, 0.33, 0.22)
	var wall := func(u: float, v: float, inset: float) -> Vector3:
		var a: float = u * TAU
		var c := Vector2(sin(a), cos(a))
		var p := Vector2(signf(c.x) * pow(absf(c.x), 0.32), signf(c.y) * pow(absf(c.y), 0.32))
		var open: float = smoothstep(0.55, 1.0, v)
		var y: float = v * (1.62 + 0.10 * sin(a * 2.0 + 1.0) * open)
		var w: float = 0.66 - 0.05 * sin(v * PI) + 0.05 * open
		var d: float = 0.40 + 0.07 * sin(v * PI) + 0.05 * open
		d -= 0.10 * smoothstep(0.65, 1.0, absf(p.x)) * smoothstep(0.2, 0.9, v)  # the side folds pull in
		var q := Vector3(p.x * (w - inset), y, p.y * (d - inset))
		var crush: float = f.get_noise_3dv(q * 1.6) * 0.07 + (0.12 - absf(f.get_noise_3dv(q * 1.9 + Vector3.ONE * 5.0))) * 0.17
		return q + Vector3(p.x, 0.0, p.y).normalized() * crush * smoothstep(0.0, 0.25, v)
	var bag: Material = V.skin(kraft, 0.92, 0.0, "smudge", Vector3.ONE * 0.9, 0.6)
	# The lip is cut in small teeth, and the inside is darker.
	V.put(g, V.sheet_closed(72, 20, func(u: float, v: float) -> Vector3: return wall.call(u, v, 0.0) + Vector3(0, 0.035 * absf(fposmod(u * 36.0, 1.0) * 2.0 - 1.0) * (1.0 if v > 0.99 else 0.0), 0)), bag)
	V.put(g, V.sheet_closed(40, 8, func(u: float, v: float) -> Vector3: return wall.call(-u, lerpf(0.60, 1.0, v), 0.02)), V.skin(kraft.darkened(0.35), 0.95, 0.0, "smudge", Vector3.ONE * 0.9, 0.6))
	V.put(g, ProcMesh.rounded_box(Vector3(1.22, 0.05, 0.72), 0.02, 1), bag, Vector3(0, 0.026, 0))
	# What is in it, and what is round it.
	var crumbs: Array = []
	for i: int in 26:
		var a: float = i * 2.4
		crumbs.append(ProcMesh.part(V.pebble(Vector3(0.09, 0.06, 0.08) * (0.7 + 0.25 * (i % 3)), i % 5, 8), ProcMesh.xf(Vector3(cos(a) * 0.10 * sqrt(i), 1.12 + 0.05 * (i % 3), sin(a) * 0.055 * sqrt(i)) + Vector3(0, 0.16, 0), Vector3(i * 30.0, i * 70.0, 0))) if i < 14 else
			ProcMesh.part(V.pebble(Vector3(0.075, 0.045, 0.06) * (0.45 + 0.3 * (i % 3)), i % 5, 8), ProcMesh.xf(Vector3(0.45 + 0.13 * (i % 5) + 0.05 * sin(i * 3.0), 0.04, 0.55 + 0.11 * ((i * 3) % 5)), Vector3(0, i * 50.0, 0))))
	V.put(g, ProcMesh.merge(crumbs), V.skin(Color(0.45, 0.33, 0.20), 0.95, 0.0, "pebble", Vector3.ONE * 3.0, 0.8))
	V.put(g, V.sheet(10, 4, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.60, 0.60, u), 1.22, lerpf(0.34, -0.34, v)), 0.02), V.skin(Color(0.46, 0.32, 0.17), 0.95, 0.0, "pebble", Vector3.ONE * 3.0, 0.8))
	var husks: Array = []
	for i: int in 9:
		var p := Vector3(0.10 + 0.17 * i - 0.1 * (i % 3), 0.02, 0.86 + 0.13 * sin(i * 2.1))
		husks.append(ProcMesh.part(V.sheet(5, 2, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.17, 0.035 * sin(u * PI), -(v - 0.5) * 0.09 * sin(PI * lerpf(0.05, 0.95, u))), 0.008), ProcMesh.xf(p, Vector3(0, i * 67.0, 0))))
	V.put(g, ProcMesh.merge(husks), TP.mat(Color(0.24, 0.20, 0.16), 0.7))
	# Bird prints, up the front.
	var face := func(p: Vector2) -> Vector3:
		var u: float = asin(clampf(signf(p.x) * pow(absf(p.x) / 0.66, 1.0 / 0.32), -1.0, 1.0)) / TAU
		return wall.call(u, p.y / 1.62, 0.0) + Vector3(0, 0, 0.04)
	var toes: Array = []
	for t: Array in [[Vector2(-0.34, 0.30), 12.0], [Vector2(-0.10, 0.46), 24.0], [Vector2(-0.22, 0.72), 6.0], [Vector2(0.05, 0.88), 20.0]]:
		for d: float in [-38.0, 0.0, 38.0, 180.0]:
			var dir := Vector2.UP.rotated(PI).rotated(deg_to_rad(-float(t[1]) + d))
			toes.append(V._line([t[0], (t[0] as Vector2) + dir * (0.13 if d != 180.0 else 0.06)], 8))
	V.put(g, V.ink(toes, 0.024, face), TP.mat(Color(0.20, 0.13, 0.08), 0.95))
	# A feather, left as change.
	var vane := func(u: float, v: float) -> Vector3:
		var w: float = 0.13 * sin(PI * pow(lerpf(0.03, 0.97, u), 0.7)) * (1.0 + 0.10 * sin(u * 60.0))
		return Vector3(lerpf(0.0, 0.95, u), 0.035 + 0.10 * u * u + 0.02 * absf(v - 0.5), -(v - 0.5) * 2.0 * w + 0.10 * u * u)
	V.put(g, V.sheet(26, 4, vane, 0.008), V.paper(Color(0.33, 0.35, 0.38)), Vector3(-1.10, 0, 0.78), Vector3(0, 12, 0))
	var quill: Array = []
	for i: int in 9:
		quill.append(vane.call(i / 8.0, 0.5) + Vector3(0, 0.008, 0))
	quill.push_front(Vector3(-0.22, 0.03, 0))
	V.put(g, V.tube(quill, [0.012, 0.016, 0.014, 0.013, 0.012, 0.011, 0.010, 0.008, 0.006, 0.004], 5), TP.mat(V.CREAM.darkened(0.3), 0.6), Vector3(-1.10, 0, 0.78), Vector3(0, 12, 0))


## A Settler's badge on the hatch it was pinned behind. The enamel cracked once; three staples hold it.
static func _maker_badge(g: Node3D) -> void:
	var s := Node3D.new()
	s.transform = ProcMesh.xf(Vector3(0, 0.02, 0.28), Vector3(-15, 0, 0))
	g.add_child(s)
	var hull: Material = V.paint(Color(0.20, 0.23, 0.25), 0.58, 0.25, 6.0)
	var brass: Material = V.metal(TP.BRASS, 0.32)
	V.put(s, V.slab(V.round_rect(2.2, 2.0, 0.22), 0.16, 0.04), hull, Vector3(0, 1.0, 0))
	V.put(s, V.slab(V.round_rect(1.96, 1.76, 0.16), 0.03, 0.012), V.paint(Color(0.26, 0.29, 0.31), 0.58, 0.25, 2.0), Vector3(0, 1.0, 0.085))
	for p: Vector2 in [Vector2(-0.82, 0.28), Vector2(0.82, 0.28), Vector2(-0.82, 1.72), Vector2(0.82, 1.72)]:
		V.screw(s, Vector3(p.x, p.y, 0.105), 0.075, p.x * 90.0 + p.y * 33.0)
	V.put(g, ProcMesh.rounded_box(Vector3(1.3, 1.1, 0.10), 0.03, 1), hull, Vector3(0, 0.53, -0.40), Vector3(16, 0, 0))
	var b := Node3D.new()
	b.transform = ProcMesh.xf(Vector3(0, 1.0, 0.11), Vector3(0, 0, -6))
	s.add_child(b)
	V.put(b, V.lathe([Vector2(0.70, 0), Vector2(0.76, 0.02), Vector2(0.78, 0.06), Vector2(0.76, 0.11), Vector2(0.71, 0.125), Vector2(0.67, 0.09)], 48), brass, Vector3.ZERO, OUT)
	V.put(b, V.lathe([Vector2(0.68, 0.08), Vector2(0.60, 0.105), Vector2(0.52, 0.11)], 40), TP.mat(Color(0.74, 0.70, 0.60), 0.22), Vector3.ZERO, OUT)
	V.put(b, ProcMesh.torus(0.495, 0.535, 40, 6), brass, Vector3(0, 0, 0.11), OUT)
	V.put(b, V.lathe([Vector2(0.51, 0.095), Vector2(0.30, 0.125), Vector2(0, 0.135)], 36), TP.mat(TP.ORANGE.darkened(0.16), 0.2), Vector3.ZERO, OUT)
	var beads: Array = []
	for i: int in 12:
		var a: float = TAU * i / 12.0
		beads.append(ProcMesh.part(V.dome(0.026), ProcMesh.xf(Vector3(cos(a) * 0.60, sin(a) * 0.60, 0.11))))
	V.put(b, ProcMesh.merge(beads), brass)
	# Its sign: an open spanner with a leaf growing off it.
	var tool := PackedVector2Array()
	for i: int in 13:
		tool.append(Vector2(0, 0.20) + Vector2.from_angle(deg_to_rad(128.0 + i * (284.0 / 12.0))) * 0.155)
	tool.append_array([Vector2(0.07, 0.30), Vector2(0.07, 0.20), Vector2(-0.07, 0.20), Vector2(-0.07, 0.30)])
	V.put(b, V.slab(tool, 0.045, 0.012), brass, Vector3(0, 0, 0.14))
	V.put(b, V.slab(PackedVector2Array([Vector2(-0.05, -0.36), Vector2(0.05, -0.36), Vector2(0.045, 0.10), Vector2(-0.045, 0.10)]), 0.045, 0.012), brass, Vector3(0, 0, 0.14))
	for t: Array in [[Vector3(0.14, -0.08, 0.145), 35.0], [Vector3(-0.13, -0.18, 0.145), 145.0]]:
		V.put(b, V.slab(leaf_shape(0.17, 0.065), 0.035, 0.010), brass, t[0], Vector3(0, 0, t[1]))
	# The crack, and the staples.
	var crack: Array = [Vector2(-0.68, 0.16), Vector2(-0.52, 0.22), Vector2(-0.44, 0.18), Vector2(-0.31, 0.32), Vector2(-0.24, 0.31), Vector2(-0.14, 0.45), Vector2(-0.10, 0.68)]
	var bowl := func(p: Vector2) -> Vector3:
		return Vector3(p.x, p.y, 0.114 + 0.024 * (1.0 - smoothstep(0.0, 0.5, p.length())))
	V.put(b, V.ink([V._line(crack, 2)], 0.016, bowl), TP.mat(V.INK, 0.95))
	for t: Array in [[Vector2(-0.60, 0.19), 115.0], [Vector2(-0.375, 0.25), 132.0], [Vector2(-0.12, 0.57), -8.0]]:
		var m: Vector2 = t[0]
		V.put(b, ProcMesh.rounded_box(Vector3(0.19, 0.036, 0.034), 0.015, 2), V.metal(V.STEEL, 0.3), Vector3(m.x, m.y, 0.14), Vector3(0, 0, t[1]))


## The crystal that was pinging, in the holder it was found in: brass claws, a copper coil and one
## wire that goes nowhere.
static func _signal_crystal(g: Node3D) -> void:
	var brass: Material = V.metal(TP.BRASS, 0.34)
	var copper: Material = V.metal(Color(0.60, 0.33, 0.20), 0.32)
	V.put(g, V.lathe([Vector2(0, 0), Vector2(0.92, 0), Vector2(0.96, 0.04), Vector2(0.96, 0.16), Vector2(0.90, 0.22), Vector2(0.62, 0.24), Vector2(0.60, 0.27), Vector2(0, 0.27)], 40), V.paint(TP.GRAPHITE, 0.62, 0.15, 3.0))
	for r: float in [0.70, 0.79]:  # rings cut in the lid, like the pings
		V.put(g, ProcMesh.torus(r - 0.012, r + 0.012, 40, 4), brass, Vector3(0, 0.232, 0))
	var coil: Array = []
	for i: int in 113:
		var a: float = i * TAU / 14.0
		coil.append(Vector3(sin(a) * 0.42, 0.30 + i * 0.0031, cos(a) * 0.42))
	V.put(g, V.tube(coil, 0.022, 5), copper)
	V.put(g, ProcMesh.cyl(0.40, 0.40, 0.42, 24), TP.mat(Color(0.20, 0.13, 0.09), 0.7), Vector3(0, 0.47, 0))
	V.put(g, V.lathe([Vector2(0.40, 0.66), Vector2(0.50, 0.67), Vector2(0.50, 0.73), Vector2(0.38, 0.76), Vector2(0.30, 0.76)], 32), brass)
	# The crystal: six sides, a point, a chip off one corner.
	var ice: StandardMaterial3D = V.glass(Color(0.50, 0.72, 0.80, 0.66), 0.05)
	V.put(g, facets([Vector2(0.16, 0.72), Vector2(0.33, 0.92), Vector2(0.40, 1.50), Vector2(0.36, 1.86), Vector2(0.0, 2.42)], 6, 14.0), ice)
	V.put(g, facets([Vector2(0.0, 0.84), Vector2(0.15, 1.0), Vector2(0.19, 1.55), Vector2(0.0, 2.10)], 6, 44.0), V.glow(Color(0.62, 0.90, 0.95), 0.9))
	V.put(g, facets([Vector2(0.10, 0.0), Vector2(0.13, 0.10), Vector2(0.12, 0.38), Vector2(0.0, 0.58)], 6, 0.0), ice, Vector3(0.30, 0.70, 0.24), Vector3(12, 0, -16))
	V.put(g, facets([Vector2(0.08, 0.0), Vector2(0.10, 0.08), Vector2(0.09, 0.26), Vector2(0.0, 0.42)], 6, 0.0), ice, Vector3(-0.32, 0.70, 0.20), Vector3(8, 0, 20))
	var edges: Array = []
	for k: int in 6:
		var a: float = deg_to_rad(14.0 + k * 60.0)
		var e := func(r: float, y: float) -> Vector3: return Vector3(sin(a) * r, y, cos(a) * r)
		edges.append(ProcMesh.part(V.tube([e.call(0.33, 0.92), e.call(0.40, 1.50), e.call(0.36, 1.86), e.call(0.0, 2.42)], 0.007, 4)))
	V.put(g, ProcMesh.merge(edges), TP.mat(Color(0.80, 0.90, 0.93), 0.2))
	# Four claws.
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.5
		var e := func(r: float, y: float) -> Vector3: return Vector3(sin(a) * r, y, cos(a) * r)
		V.put(g, V.tube(V._curve([e.call(0.47, 0.68), e.call(0.56, 0.90), e.call(0.52, 1.16), e.call(0.42, 1.30), e.call(0.41, 1.36)], 3), [0.04, 0.04, 0.04, 0.038, 0.036, 0.034, 0.032, 0.03, 0.028, 0.026, 0.024, 0.022, 0.02], 7), brass)
	# Terminals: one with its wire wound on, one with a loose end.
	for x: float in [-0.52, 0.52]:
		V.put(g, V.lathe([Vector2(0.10, 0), Vector2(0.10, 0.05), Vector2(0.05, 0.06), Vector2(0.05, 0.13), Vector2(0.085, 0.14), Vector2(0.085, 0.22), Vector2(0, 0.24)], 24, 8, 0.05), brass, Vector3(x, 0.22, 0.62))
	V.put(g, V.tube(V._curve([Vector3(-0.40, 0.34, 0.14), Vector3(-0.52, 0.42, 0.40), Vector3(-0.50, 0.33, 0.55), Vector3(-0.44, 0.31, 0.64), Vector3(-0.56, 0.31, 0.68)], 4), 0.016, 5), copper)
	V.put(g, V.tube(V._curve([Vector3(0.46, 0.32, 0.64), Vector3(0.70, 0.36, 0.72), Vector3(1.02, 0.20, 0.82), Vector3(1.18, 0.04, 1.00), Vector3(1.42, 0.035, 0.96)], 5), 0.034, 7), V.cloth(RED))
	V.put(g, V.tube([Vector3(1.40, 0.035, 0.963), Vector3(1.50, 0.035, 0.93), Vector3(1.57, 0.05, 0.92)], 0.014, 5), copper)


## A medal cut from the lid of a can, for picking up a great deal without stopping: three scoops.
static func _streak_medal(g: Node3D) -> void:
	var brass: Material = V.metal(TP.BRASS, 0.33)
	var s := Node3D.new()
	s.transform = ProcMesh.xf(Vector3(0, 0.03, 0.35), Vector3(-16, 0, 0))
	g.add_child(s)
	V.put(s, V.slab(V.round_rect(1.80, 2.40, 0.08), 0.12, 0.03), V.wood(Color(0.24, 0.16, 0.11), Vector3(2.2, 0.25, 2.2)), Vector3(0, 1.20, -0.07))
	V.put(s, V.slab(V.round_rect(1.56, 2.16, 0.05), 0.03, 0.01), V.cloth(Color(0.17, 0.21, 0.24)), Vector3(0, 1.20, -0.005))
	V.put(g, ProcMesh.rounded_box(Vector3(0.5, 1.3, 0.08), 0.03, 1), V.wood(Color(0.24, 0.16, 0.11)), Vector3(0, 0.63, -0.46), Vector3(19, 0, 0))
	# The bar and two ribbons crossed under it, one end frayed.
	V.put(s, ProcMesh.rounded_box(Vector3(0.86, 0.13, 0.08), 0.03, 2), brass, Vector3(0, 2.02, 0.06))
	for x: float in [-0.36, 0.36]:
		V.put(s, V.dome(0.035), V.metal(V.STEEL, 0.3), Vector3(x, 2.02, 0.10))
	for k: int in 2:
		var x: float = 1.0 if k == 0 else -1.0
		var band := func(u: float, v: float, w: float, o: float) -> Vector3:
			var y: float = lerpf(1.16, 2.0, v)
			return Vector3(x * lerpf(-0.10, 0.20, v) + (u - 0.5) * w + o, y, 0.045 + 0.024 * k + 0.02 * sin(v * 7.0))
		V.put(s, V.sheet(4, 10, func(u: float, v: float) -> Vector3: return band.call(u, v, 0.34, 0.0), 0.014), V.cloth(TP.ORANGE.darkened(0.16)))
		V.put(s, V.sheet(2, 10, func(u: float, v: float) -> Vector3: return band.call(u, v, 0.09, 0.0) + Vector3(0, 0, 0.004), 0.004), V.cloth(TP.WHITE))
	V.put(s, ProcMesh.torus(0.07, 0.105, 18, 7), V.metal(V.STEEL, 0.32), Vector3(0, 1.20, 0.10), Vector3(90, 0, 0))
	# The lid: a crimped edge, two pressed rings.
	var m := Node3D.new()
	m.transform = ProcMesh.xf(Vector3(0, 0.70, 0.05), Vector3(0, 0, 4))
	s.add_child(m)
	V.put(m, V.lathe([Vector2(0.46, 0.0), Vector2(0.50, 0.01), Vector2(0.515, 0.05), Vector2(0.50, 0.09), Vector2(0.46, 0.105), Vector2(0.43, 0.08)], 108, 27, 0.022), brass, Vector3.ZERO, OUT)
	V.put(m, V.lathe([Vector2(0.445, 0.07), Vector2(0.40, 0.065), Vector2(0.385, 0.085), Vector2(0.36, 0.085), Vector2(0.345, 0.062), Vector2(0, 0.062)], 40), V.metal(TP.BRASS.lightened(0.05), 0.4), Vector3.ZERO, OUT)
	V.put(m, V.pierced(V.ngon(14, 0.085), V.ngon(12, 0.045), 0.03), brass, Vector3(0, 0.50, 0.05))
	# Three scoops, one behind the other.
	for i: int in 3:
		var bowl := PackedVector2Array()
		for k: int in 9:
			bowl.append(Vector2.from_angle(deg_to_rad(180.0 + k * 22.5)) * Vector2(0.115, 0.13))
		bowl.append_array([Vector2(0.115, 0.03), Vector2(-0.115, 0.03)])
		var hand := Node3D.new()
		hand.transform = ProcMesh.xf(Vector3(-0.17 + i * 0.17, -0.09 + i * 0.03, 0.08 + 0.012 * i), Vector3(0, 0, -28))
		m.add_child(hand)
		V.put(hand, V.slab(bowl, 0.035, 0.012), V.metal(TP.BRASS.lightened(0.22), 0.28))
		V.put(hand, V.tube([Vector3(0, 0.02, 0), Vector3(0, 0.23, 0)], 0.017, 6), V.metal(TP.BRASS.lightened(0.22), 0.28))
		V.put(hand, V.tube([Vector3(-0.045, 0.23, 0), Vector3(0.045, 0.23, 0)], 0.019, 6), V.metal(TP.BRASS.lightened(0.22), 0.28))


## The cap that covered Lumi's lens on the ark. Every scrape is still there, and so is the cord that
## kept it from getting lost.
static func _lumi_lens_cap(g: Node3D) -> void:
	var black: Material = V.skin(Color(0.13, 0.135, 0.145), 0.62, 0.0, "scuff", Vector3.ONE * 0.6, 0.5)
	V.put(g, ProcMesh.rounded_box(Vector3(1.20, 0.86, 0.10), 0.03, 2), V.metal(Color(0.42, 0.44, 0.45), 0.45), Vector3(0.0, 0.43, -0.42), Vector3(14, 0, 0))
	V.put(g, ProcMesh.rounded_box(Vector3(1.20, 0.07, 0.80), 0.03, 2), V.metal(Color(0.42, 0.44, 0.45), 0.45), Vector3(0.0, 0.036, -0.05))
	V.put(g, ProcMesh.rounded_box(Vector3(1.20, 0.16, 0.06), 0.025, 1), V.metal(Color(0.42, 0.44, 0.45), 0.45), Vector3(0.0, 0.10, 0.36))
	var c := Node3D.new()
	c.transform = ProcMesh.xf(Vector3(0, 0.99, 0.06), Vector3(-17, 0, -9))
	g.add_child(c)
	V.put(c, V.lathe([Vector2(0.80, -0.20), Vector2(0.90, -0.20), Vector2(0.93, -0.17), Vector2(0.93, 0.05), Vector2(0.90, 0.10)], 180, 60, 0.012), black, Vector3.ZERO, OUT)
	V.put(c, V.lathe([Vector2(0.905, 0.08), Vector2(0.88, 0.13), Vector2(0.80, 0.15), Vector2(0.74, 0.15), Vector2(0.72, 0.12), Vector2(0.50, 0.12), Vector2(0.48, 0.09), Vector2(0, 0.075)], 48), black, Vector3.ZERO, OUT)
	V.put(c, V.lathe([Vector2(0.72, 0.115), Vector2(0.71, 0.135), Vector2(0.52, 0.135), Vector2(0.50, 0.115)], 48), V.skin(TP.WHITE.darkened(0.25), 0.5, 0.0, "scuff", Vector3.ONE * 0.6, 0.15), Vector3.ZERO, OUT)
	V.put(c, ProcMesh.cyl(0.88, 0.88, 0.02, 32), black, Vector3(0, 0, -0.10), OUT)
	# The two catches you pinch.
	for s: float in [-1.0, 1.0]:
		V.put(c, ProcMesh.rounded_box(Vector3(0.17, 0.36, 0.16), 0.04, 2), V.skin(TP.ORANGE.darkened(0.22), 0.5, 0.0, "scuff", Vector3.ONE * 0.8, 0.15), Vector3(s * 0.93, 0, 0.0))
		var ribs: Array = []
		for y: float in [-0.09, 0.0, 0.09]:
			ribs.append(ProcMesh.part(ProcMesh.rounded_box(Vector3(0.05, 0.035, 0.15), 0.014, 1), ProcMesh.xf(Vector3(s * 1.015, y, 0.0))))
		V.put(c, ProcMesh.merge(ribs), V.skin(TP.ORANGE.darkened(0.22), 0.5, 0.0, "scuff", Vector3.ONE * 0.8, 0.15))
	# Scuffs: long ones across the middle, short ones at the edge.
	var dish := func(p: Vector2) -> Vector3:
		var r: float = p.length()
		return Vector3(p.x, p.y, (0.154 if r > 0.735 else (0.140 if r > 0.50 else 0.075 + 0.015 * r / 0.48 + 0.005)))
	var pale: Array = []
	for t: Array in [[Vector2(-0.30, 0.22), Vector2(0.18, -0.10)], [Vector2(-0.22, 0.28), Vector2(0.26, -0.02)], [Vector2(-0.05, 0.30), Vector2(0.10, 0.20)], [Vector2(0.02, -0.20), Vector2(0.30, -0.33)], [Vector2(-0.38, -0.05), Vector2(-0.20, -0.18)], [Vector2(-0.10, -0.28), Vector2(0.06, -0.38)]]:
		pale.append(V._line(t, 6))
	V.put(c, V.ink(pale, 0.026, dish, true), TP.mat(Color(0.40, 0.41, 0.42), 0.7))
	var nicks: Array = []
	for i: int in 9:
		var a: float = 0.4 + i * 0.63 + 0.2 * sin(i * 4.0)
		nicks.append(V._line([Vector2.from_angle(a) * 0.755, Vector2.from_angle(a + 0.05 + 0.03 * (i % 3)) * 0.79], 3))
	V.put(c, V.ink(nicks, 0.03, dish, true), TP.mat(Color(0.46, 0.46, 0.46), 0.7))
	V.put(c, V.ink([V._line([Vector2(0.56, 0.18), Vector2(0.68, 0.10)], 3), V._line([Vector2(-0.60, -0.22), Vector2(-0.52, -0.36)], 3), V._line([Vector2(0.10, 0.60), Vector2(0.24, 0.64)], 3)], 0.028, dish, true), TP.mat(Color(0.20, 0.20, 0.21), 0.8))
	# A small rocket, scratched in the middle by hand.
	V.put(c, V.ink([PackedVector2Array([Vector2(-0.05, -0.10), Vector2(-0.055, 0.05), Vector2(0.0, 0.15), Vector2(0.05, 0.05), Vector2(0.05, -0.10), Vector2(-0.05, -0.10)]), PackedVector2Array([Vector2(-0.05, -0.03), Vector2(-0.11, -0.13), Vector2(-0.05, -0.10)]), PackedVector2Array([Vector2(0.05, -0.03), Vector2(0.11, -0.12), Vector2(0.05, -0.10)]), PackedVector2Array([Vector2(-0.02, -0.13), Vector2(-0.03, -0.20)]), PackedVector2Array([Vector2(0.02, -0.13), Vector2(0.025, -0.18)])], 0.017), TP.mat(Color(0.62, 0.60, 0.55), 0.7), Vector3(0.0, 0.03, 0.092), Vector3(0, 0, -14))
	# Its cord, looped on the ground.
	V.put(c, ProcMesh.torus(0.045, 0.08, 14, 6), V.metal(V.STEEL, 0.35), Vector3(0.62, -0.72, 0.0), Vector3(90, 0, 0))
	V.put(g, V.braid(V._curve([Vector3(0.46, 0.22, 0.24), Vector3(0.74, 0.12, 0.44), Vector3(1.10, 0.04, 0.72), Vector3(0.80, 0.04, 1.14), Vector3(0.05, 0.04, 1.02), Vector3(-0.60, 0.04, 0.84), Vector3(-1.05, 0.04, 1.02), Vector3(-0.90, 0.04, 1.36), Vector3(-0.35, 0.04, 1.32), Vector3(0.15, 0.09, 1.04), Vector3(0.45, 0.04, 0.80)], 6), 0.030), V.cloth(TP.ORANGE.darkened(0.35)))


## An enamel sprout pinned to the patch it was worn on. The thread round the patch has been cut, not torn.
static func _lumi_seed_pin(g: Node3D) -> void:
	var brass: Material = V.metal(TP.BRASS, 0.3)
	var s := Node3D.new()
	s.transform = ProcMesh.xf(Vector3(0, 0.025, 0.30), Vector3(-17, 0, 0))
	g.add_child(s)
	V.put(s, V.slab(V.round_rect(1.90, 2.10, 0.06), 0.09, 0.025), V.wood(Color(0.42, 0.30, 0.19), Vector3(2.2, 0.25, 2.2)), Vector3(0, 1.05, -0.05))
	V.put(g, ProcMesh.rounded_box(Vector3(0.5, 1.15, 0.08), 0.03, 1), V.wood(Color(0.42, 0.30, 0.19)), Vector3(0, 0.555, -0.42), Vector3(20, 0, 0))
	var felt := func(u: float, v: float) -> Vector3:
		return Vector3(lerpf(-0.78, 0.78, u) + 0.012 * sin(v * 31.0), lerpf(0.18, 1.92, v) + 0.012 * sin(u * 27.0), 0.035 + 0.010 * sin(u * 7.0 + v * 4.0) + 0.16 * pow(maxf(0.0, u + v - 1.62) / 0.38, 2.0))
	V.put(s, V.sheet(16, 16, felt, 0.035), V.cloth(Color(0.22, 0.27, 0.30)))
	# Stitches round the edge, and two ends that hang.
	var stitches: Array = []
	for i: int in 13:
		for t: Array in [[Vector2(0.07, 0.05 + i * 0.07), Vector2(0.07, 0.085 + i * 0.07)], [Vector2(0.93, 0.05 + i * 0.07), Vector2(0.93, 0.085 + i * 0.07)], [Vector2(0.09 + i * 0.066, 0.06), Vector2(0.125 + i * 0.066, 0.06)], [Vector2(0.09 + i * 0.066, 0.94), Vector2(0.125 + i * 0.066, 0.94)]]:
			if (t[1] as Vector2).x + (t[1] as Vector2).y < 1.70:
				var a: Vector3 = felt.call(t[0].x, t[0].y)
				var b: Vector3 = felt.call(t[1].x, t[1].y)
				stitches.append(ProcMesh.part(V.tube([a, (a + b) * 0.5 + Vector3(0, 0, 0.016), b], 0.013, 4)))
	V.put(s, ProcMesh.merge(stitches), V.cloth(TP.ORANGE.darkened(0.1)))
	V.put(s, V.tube([Vector3(0.67, 1.42, 0.05), Vector3(0.74, 1.36, 0.11), Vector3(0.73, 1.22, 0.10), Vector3(0.79, 1.10, 0.09)], 0.012, 4), V.cloth(TP.ORANGE.darkened(0.1)))
	# The pin: brass walls with enamel poured between them.
	var p := Node3D.new()
	p.transform = ProcMesh.xf(Vector3(-0.02, 0.98, 0.09), Vector3(0, 0, 5))
	s.add_child(p)
	var light := TP.mat(Color(0.27, 0.36, 0.17), 0.18)
	var deep := TP.mat(Color(0.17, 0.26, 0.14), 0.18)
	for t: Array in [[Vector3(-0.27, 0.36, 0.0), 148.0, 0.33], [Vector3(0.29, 0.44, 0.012), 38.0, 0.36]]:
		var n := Node3D.new()
		n.transform = ProcMesh.xf(t[0], Vector3(0, 0, t[1]))
		p.add_child(n)
		var l: float = t[2]
		V.put(n, V.slab(leaf_shape(l, l * 0.52), 0.07, 0.022), brass)
		for h: float in [1.0, -1.0]:  # each half its own green
			var half := PackedVector2Array()
			for i: int in 9:
				var u: float = i / 8.0
				half.append(Vector2(lerpf(-0.82, 0.82, u) * l, h * (0.014 + 0.40 * l * sin(PI * pow(u, 0.85)))))
			V.put(n, V.slab(half, 0.03, 0.006), light if h > 0.0 else deep, Vector3(0, 0, 0.030))
	V.put(p, V.tube(V._curve([Vector3(0.02, -0.46, 0.0), Vector3(-0.03, -0.20, 0.01), Vector3(0.0, 0.05, 0.02), Vector3(0.03, 0.24, 0.01)], 4), 0.042, 9), brass)
	# The seed it came from, in brown enamel, split along the top.
	V.put(p, V.slab(oval(0.23, 0.155), 0.09, 0.03), brass, Vector3(0.02, -0.52, 0.0))
	V.put(p, V.slab(oval(0.185, 0.11), 0.03, 0.010), TP.mat(Color(0.36, 0.20, 0.11), 0.2), Vector3(0.02, -0.52, 0.042))


## The same mesh with a colour at each point.
static func _shaded(m: ArrayMesh, shade: Callable) -> ArrayMesh:
	var a: Array = m.surface_get_arrays(0)
	var cols := PackedColorArray()
	for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
		cols.append(shade.call(p))
	a[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


# --- Shapes ------------------------------------------------------------------------------------

## A pointed leaf along x, `l` from the middle to each end.
static func leaf_shape(l: float, w: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 9:
		out.append(Vector2(lerpf(-l, l, i / 8.0), -w * sin(PI * pow(i / 8.0, 0.85))))
	for i: int in range(7, 0, -1):
		out.append(Vector2(lerpf(-l, l, i / 8.0), w * sin(PI * pow(i / 8.0, 0.85))))
	return out


static func oval(a: float, b: float) -> PackedVector2Array:
	var out: PackedVector2Array = V.ngon(22, 1.0)
	for i: int in out.size():
		out[i] *= Vector2(a, b)
	return out


## A turned shape with few sides and flat faces: a cut stone.
static func facets(prof: Array, sides: int, turn: float) -> ArrayMesh:
	var parts: Array = []
	for k: int in sides:
		var a: float = deg_to_rad(turn) + TAU * k / sides
		var b: float = a + TAU / sides
		for i: int in prof.size() - 1:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			var v := PackedVector3Array([Vector3(sin(a) * p.x, p.y, cos(a) * p.x), Vector3(sin(a) * q.x, q.y, cos(a) * q.x), Vector3(sin(b) * q.x, q.y, cos(b) * q.x), Vector3(sin(b) * p.x, p.y, cos(b) * p.x)])
			var n: Vector3 = (v[2] - v[0]).cross(v[1] - v[3]).normalized()
			parts.append([v, PackedVector3Array([n, n, n, n]), PackedInt32Array([0, 1, 2, 0, 2, 3])])
	return V._mesh(parts)


## Links along points, every other one on edge.
static func chain(pts: Array, r: float) -> ArrayMesh:
	var parts: Array = []
	var link: Mesh = ProcMesh.torus(r * 0.55, r, 7, 3)
	var gap: float = r * 1.5
	var left: float = 0.0
	var k: int = 0
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d: Vector3 = b - a
		while left < d.length():
			var t: Vector3 = d.normalized()
			var up: Vector3 = (Vector3.UP - t * t.dot(Vector3.UP)).normalized()
			var side: Vector3 = up.cross(t)
			var turn: float = 0.5 if k % 2 == 0 else -0.5
			var u: Vector3 = up * cos(turn) + side * sin(turn)
			parts.append(ProcMesh.part(link, Transform3D(Basis(u.cross(t), u, t * 1.35), a + t * left)))
			left += gap
			k += 1
		left -= d.length()
	return ProcMesh.merge(parts)
