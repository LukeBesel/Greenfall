class_name AnvilLandmarks
extends RefCounted
## [anvil-ways] The big and the wild things of Anvil's foundry land (AnvilOutskirts builds them like its
## own pieces, anvil_outskirts_field.gd stands them round every base and along the ways). The ground
## bends away about 110 m off at eye level, so only what is tall is seen from a distance: these are
## what there is to walk towards.
##   viaduct        five brick piers of the old ore line, four arches, one of them fallen
##   gasholder      the guide frame of a gasholder with its sunken bell
##   tall_stack     a brick stack (34 m, or a shorter broken one) and its boiler house without a roof
##   headframe      a pit's winding frame with its wheels, stayed to the engine house
##   ore_bunker     a concrete bunker on legs with a sheeted conveyor up to it
##   ropeway        two towers of the aerial ropeway, buckets on the rope and one on the ground
##   coke_ovens     a bank of beehive ovens with the charging track on top
##   steam_shovel   a steam shovel, its bucket on the ground
##   basalt_crag    six-sided basalt columns
##   lava_ridge     crust the old flows pushed up and broke
##   boulders       a few broken rocks
## Same rules as AnvilOutskirts: +Y up, long side along X, front +Z, one mesh, plain boxes to stand
## against with gaps of at least GAP_M.

const PIECES: Array[String] = ["viaduct", "gasholder", "tall_stack", "headframe", "ore_bunker", "ropeway", "coke_ovens",
	"steam_shovel", "basalt_crag", "lava_ridge", "boulders"]
## (Footprints and triangle ceilings: AnvilOutskirts.SIZE and BUDGET.)
## Seen from further off than the rest (AnvilOutskirtsField.TALL_VIEW_M).
const TALL: Array[String] = ["viaduct", "gasholder", "tall_stack", "headframe", "ore_bunker", "ropeway"]
const WILD: Array[String] = ["basalt_crag", "lava_ridge", "boulders"]
const WORKS: Array[String] = ["coke_ovens", "steam_shovel"]
## Two of each, not four: they are big, and no two of a kind stand near each other.
const VARIANTS: int = 2


static func build(piece: String, c: AnvilOutskirts.Ctx) -> void:
	match piece:
		"viaduct": _viaduct(c)
		"gasholder": _gasholder(c)
		"tall_stack": _tall_stack(c)
		"headframe": _headframe(c)
		"ore_bunker": _ore_bunker(c)
		"ropeway": _ropeway(c)
		"coke_ovens": _coke_ovens(c)
		"steam_shovel": _steam_shovel(c)
		"basalt_crag": _basalt_crag(c)
		"lava_ridge": _lava_ridge(c)
		"boulders": _boulders(c)


static func x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


static func _sc(pos: Vector3, size: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), pos)


## Leaves on a wall or a roof (restored only; near copies).
static func _green(c: AnvilOutskirts.Ctx, size: Vector3, t: Transform3D) -> void:
	if not c.restored or c.far:
		return
	if size.y < 0.9:  # a bed on a roof
		AnvilKit.planting(c.b, size, t)
		return
	# Creeper: up from the ground, or hanging where it starts high; round all four sides of a leg.
	var foot: Transform3D = t * x(Vector3(0, -size.y * 0.5, 0))
	var hang: bool = foot.origin.y > 1.6
	if not hang and t.basis.is_equal_approx(Basis.IDENTITY):
		foot = x(Vector3(0, -minf(foot.origin.y, 0.6), 0)) * foot
	var vi: int = c.rng.randi() % 4
	if size.z > 0.8:
		for f: int in 4:
			var h: float = size.y * [1.0, 0.7, 0.85, 0.6][(f + vi) % 4]
			c.b.add("planting", AnvilLandKit.ivy(size.x, h, false, vi + f), foot * Transform3D(Basis(Vector3.UP, PI * 0.5 * f), Vector3.ZERO) * x(Vector3(0, 0, size.z * 0.36)))
		return
	if t.basis.is_equal_approx(Basis.IDENTITY) and t.origin.z < 0.0:
		foot = foot * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	c.b.add("planting", AnvilLandKit.ivy(size.x * 1.35, size.y * 1.3, hang, vi), foot * x(Vector3(0, -size.y * 0.3 if hang else 0.0, -size.z * 0.4)))


## A lattice leg or girder from a to e: four corner bars and a zigzag on each face. w0, w1: how wide
## at each end; `out`: the direction one pair of faces looks.
static func _lattice(c: AnvilOutskirts.Ctx, key: String, a: Vector3, e: Vector3, w0: float, w1: float, panels: int, out: Vector3, bar: float = 0.06) -> void:
	var up: Vector3 = (e - a).normalized()
	var u: Vector3 = up.cross(out).normalized()
	var v: Vector3 = u.cross(up).normalized()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			c.rod(key, a + (u * sx + v * sz) * w0 * 0.5, e + (u * sx + v * sz) * w1 * 0.5, bar, 5)
	if c.far:
		return
	for k: int in panels:
		var f0: float = float(k) / panels
		var f1: float = float(k + 1) / panels
		var p0: Vector3 = a.lerp(e, f0)
		var p1: Vector3 = a.lerp(e, f1)
		var r0: float = lerpf(w0, w1, f0) * 0.5
		var r1: float = lerpf(w0, w1, f1) * 0.5
		var s: float = 1.0 if k % 2 == 0 else -1.0
		for q: Array in [[u, v], [v, u]]:
			var m: Vector3 = q[0]
			var o: Vector3 = q[1]
			for side: float in [-1.0, 1.0]:
				c.rod(key, p0 + m * r0 * s * side + o * r0 * side, p1 - m * r1 * s * side + o * r1 * side, bar * 0.6, 3)


static func _heap(c: AnvilOutskirts.Ctx, vi: int) -> Array:
	return AnvilLandKit.mound(vi) if c.far else AnvilOutskirts.heap_prim(vi)


## Broken stone and brick lying about a spot.
static func _spill(c: AnvilOutskirts.Ctx, at: Vector3, r: Vector2, n: int, key: String, lo: float, hi: float) -> void:
	for k: int in (n / 3 if c.far else n):
		var a: float = c.rng.randf() * TAU
		var d: float = sqrt(c.rng.randf())
		var s: float = c.rng.randf_range(lo, hi) * (1.0 - d * 0.4)
		c.b.add(key, AnvilLandKit.boulder(c.rng.randi() % 6), _sc(at + Vector3(cos(a) * d * r.x, -0.08 * s, sin(a) * d * r.y), Vector3(s, s * 0.8, s * c.rng.randf_range(0.7, 1.1)), c.rng.randf() * TAU))


# --- The old ore line's viaduct ---------------------------------------------------------------

static func _viaduct(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var pitch: float = 9.0
	var len_w: float = 37.8
	var top: float = 11.3
	var gone: int = 3 if c.variant % 2 == 0 else 1  # the span that fell
	var holes: Array = []
	for s: int in 4:
		holes.append([-13.5 + s * pitch, -1.3, 7.2, 6.2, 3.6])
	# One long wall with the arches cut out of it; over the fallen span only its springings are left.
	var n: int = 63
	var cell: float = len_w / n
	var tops := PackedFloat32Array()
	var g0: float = -13.5 + gone * pitch - 3.6
	var g1: float = g0 + 7.2
	for k: int in n:
		var px: float = -len_w * 0.5 + (k + 0.5) * cell
		var h: float = top
		if px > g0 and px < g1:
			var inside: float = minf(px - g0, g1 - px)
			h = top - 0.7 * floorf(inside / cell) - (0.4 if k % 2 == 0 else 0.0) if inside < cell * (3.0 if px < g0 + 3.0 else 2.0) else -1.3
		tops.append(h)
	b.add("brick", AnvilLandKit.wall(len_w, 4.0, -1.3, tops, holes, 4 if c.far else 12), Transform3D.IDENTITY, 0.45)
	for p: int in 5:
		var px2: float = -18.0 + p * pitch
		# Each pier on a stone foot, with a pilaster up both faces to the string course.
		c.bx("cast", Vector3(2.5, 1.9, 4.9), x(Vector3(px2, -0.35, 0)))
		c.bx("cast", Vector3(2.2, 0.3, 4.4), x(Vector3(px2, 6.15, 0)))
		for sz: float in [-1.0, 1.0]:
			c.bx("brick", Vector3(1.15, 10.0, 0.4), x(Vector3(px2, 5.3, sz * 2.1)))
			if not c.far:
				c.bx("cast", Vector3(1.4, 0.35, 0.55), x(Vector3(px2, 10.35, sz * 2.12)))
		c.box(px2, 0.0, 2.5, 5.0, 11.0)
	for s2: int in 4:
		var cx: float = -13.5 + s2 * pitch
		if s2 != gone:
			for sz2: float in [-1.0, 1.0]:
				b.add("brick", AnvilLandKit.arch_ring(7.2, 3.6, 0.55, 0.14, 6 if c.far else 12), x(Vector3(cx, 6.2, sz2 * 2.03)), 0.95)
				c.bx("cast", Vector3(pitch, 0.24, 0.5), x(Vector3(cx, top - 0.65, sz2 * 2.05)))
				# The parapet, its top course gone in places while derelict.
				var pt: PackedFloat32Array = AnvilLandKit.ragged(c.rng, 14, 0.2, 1.1) if c.derelict else PackedFloat32Array([1.1])
				b.add("brick", AnvilLandKit.wall(pitch, 0.4, 0.0, pt), x(Vector3(cx, top, sz2 * 1.85)), 0.5)
				if not c.derelict and not c.far:
					c.bx("cast", Vector3(pitch, 0.14, 0.56), x(Vector3(cx, top + 1.15, sz2 * 1.85)))
			c.bx("ballast", Vector3(pitch, 0.16, 3.2), x(Vector3(cx, top + 0.06, 0)))
			AnvilOutskirts._track(c, Vector3(cx - pitch * 0.5, top + 0.12, 0), Vector3(cx + pitch * 0.5, top + 0.12, 0))
	# The gap: the rails still hang across it; mended, a steel truss carries the line again.
	var y: float = top + 0.34
	if c.derelict:
		for sz3: float in [-0.62, 0.62]:
			var sag: float = 1.5 if sz3 > 0.0 else 2.3
			var pts := PackedVector3Array()
			for k2: int in 9:
				var f: float = k2 / 8.0
				pts.append(Vector3(lerpf(g0 - 1.0, g1 + 1.0, f), y - sag * 4.0 * f * (1.0 - f), sz3 + 0.3 * sin(f * PI)))
			b.tube("steel", pts, 0.06, 5)
			if c.far:
				continue
			for k3: int in 3:
				var f2: float = 0.25 + k3 * 0.22
				c.bx("concrete", Vector3(0.3, 0.16, 2.0), x(Vector3(lerpf(g0 - 1.0, g1 + 1.0, f2), y - 1.9 * 4.0 * f2 * (1.0 - f2) - 0.15, 0.1), Vector3(24 - k3 * 11, 8, (0.5 - f2) * -50)))
				if sz3 > 0.0:
					break
	else:
		for sz4: float in [-1.5, 1.5]:
			for ly: float in [top - 0.4, top + 1.6]:
				c.rod("paint:accent", Vector3(g0 - 0.6, ly, sz4), Vector3(g1 + 0.6, ly, sz4), 0.12, 6)
			for k4: int in 6:
				var xa: float = lerpf(g0 - 0.6, g1 + 0.6, k4 / 6.0)
				var xb: float = lerpf(g0 - 0.6, g1 + 0.6, (k4 + 1) / 6.0)
				c.rod("paint:accent", Vector3(xa, top - 0.4 if k4 % 2 == 0 else top + 1.6, sz4), Vector3(xb, top + 1.6 if k4 % 2 == 0 else top - 0.4, sz4), 0.07, 5)
		c.bx("dark_steel", Vector3(8.6, 0.14, 3.0), x(Vector3((g0 + g1) * 0.5, top - 0.1, 0)))
		AnvilOutskirts._track(c, Vector3(g0 - 0.7, top - 0.02, 0), Vector3(g1 + 0.7, top - 0.02, 0))
	# What came down lies between the two piers, closed off by its own bulk.
	var gx: float = (g0 + g1) * 0.5
	b.add("slag", _heap(c, c.variant % 3), _sc(Vector3(gx, -0.3, 0), Vector3(3.9, 1.9 if c.derelict else 1.2, 3.0), 0.5), 0.5, 0.0)
	var blocks: int = [9, 6, 5][c.band] if not c.far else 3
	for k5: int in blocks:
		var s3: float = c.rng.randf_range(0.8, 1.7)
		c.bx("brick", Vector3(s3 * 1.3, s3 * 0.8, s3), x(Vector3(gx + c.rng.randf_range(-2.5, 2.5), c.rng.randf_range(0.5, 1.2), c.rng.randf_range(-1.9, 1.9)), Vector3(c.rng.randf_range(-35, 35), c.rng.randf() * 360.0, c.rng.randf_range(-35, 35))))
	c.box(gx, 0.0, 6.6, 5.0, 2.0)
	if c.restored:
		AnvilOutskirts._scrub(c, x(Vector3(gx, 1.0, 1.8)), 1.8, 9, 0.6)
		AnvilOutskirts._scrub(c, x(Vector3(gx, 1.0, -1.8)), 1.8, 7, 0.6)
		for p3: int in 5:
			if p3 % 2 == c.variant % 2:
				_green(c, Vector3(2.3, 4.6 + p3 * 0.5, 0.4), x(Vector3(-18.0 + p3 * pitch, 2.7 + p3 * 0.25, 2.3)))
		for s4: int in 4:
			if s4 != gone:
				_green(c, Vector3(3.2, 1.7, 0.45), x(Vector3(-14.4 + s4 * pitch, top + 0.2, 2.1)))
				AnvilOutskirts._line(c, x(Vector3(-13.5 + s4 * pitch, top - 0.82, 2.32)), 8.6)
		b.lights.append({"pos": Vector3(-13.5 + (0 if gone != 0 else 1) * pitch, 5.0, 0)})


# --- The gasholder ------------------------------------------------------------------------------

static func _gasholder(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var n: int = 10
	var r: float = 10.0
	var h: float = 18.6 if c.variant % 2 == 0 else 15.4
	var iron: String = "paint:main" if not c.derelict else "iron"
	var foot: Callable = func(k: int) -> Vector3: return Vector3(cos(TAU * k / n) * r, 0.0, sin(TAU * k / n) * r)
	# The columns: an outer and an inner standard laced together, on stone blocks.
	var bent: int = 3 + c.variant  # this one has given way (derelict)
	var heads: Array[Vector3] = []
	for k: int in n:
		var at: Vector3 = foot.call(k)
		var d: Vector3 = at.normalized()
		var head: Vector3 = at + Vector3.UP * h
		if c.derelict and k == bent:
			head = at * 0.86 + Vector3.UP * (h * 0.62) + d.cross(Vector3.UP) * 2.2
		heads.append(head)
		c.bx("cast", Vector3(1.9, 2.3, 1.2), Transform3D(Basis(Vector3.UP, -TAU * k / n), at + Vector3(0, 0.05, 0)))
		_lattice(c, iron, at + Vector3.UP * 1.0, head, 0.75, 0.5, 9, d, 0.07)
		if not c.far:
			c.bx(iron, Vector3(0.9, 0.16, 0.9), Transform3D(Basis(Vector3.UP, -TAU * k / n), head))
			c.cyl(iron, 0.16, 0.5, x(head), 0.0, 8)
	# Three rings of girders between them, and thin crossed ties.
	for lv: int in 3:
		var f: float = [0.36, 0.68, 0.985][lv]
		for k2: int in n:
			var q: int = (k2 + 1) % n
			if c.derelict and (k2 == bent or q == bent) and lv > 0:
				continue
			if c.derelict and lv == 2 and k2 == (bent + 5) % n:
				continue
			var p0: Vector3 = (foot.call(k2) as Vector3).lerp(heads[k2], f) + Vector3.UP * (1.0 - f)
			var p1: Vector3 = (foot.call(q) as Vector3).lerp(heads[q], f) + Vector3.UP * (1.0 - f)
			for dy: float in [-0.35, 0.35]:
				c.rod(iron, p0 + Vector3.UP * dy, p1 + Vector3.UP * dy, 0.075, 5)
			if c.far:
				continue
			for m: int in 6:
				var a0: Vector3 = p0.lerp(p1, m / 6.0) + Vector3.UP * (0.35 if m % 2 == 0 else -0.35)
				var a1: Vector3 = p0.lerp(p1, (m + 1) / 6.0) + Vector3.UP * (-0.35 if m % 2 == 0 else 0.35)
				c.rod(iron, a0, a1, 0.04, 3)
			if lv > 0 and not (c.derelict and (k2 + lv) % 3 == 0):
				var fl: float = [0.36, 0.68, 0.985][lv - 1]
				var l0: Vector3 = (foot.call(k2) as Vector3).lerp(heads[k2], fl) + Vector3.UP * (1.4 - fl)
				var l1: Vector3 = (foot.call(q) as Vector3).lerp(heads[q], fl) + Vector3.UP * (1.4 - fl)
				c.rod("dark_steel", l0, p1 - Vector3.UP * 0.35, 0.022, 3)
				c.rod("dark_steel", l1, p0 - Vector3.UP * 0.35, 0.022, 3)
	if c.derelict:
		# A length of the top ring stands against the bell where it fell.
		var a2: Vector3 = (foot.call(bent + 5) as Vector3) * 0.93 + Vector3(0, 0.3, 0)
		_lattice(c, iron, a2, a2 * 0.55 + Vector3(0, 7.4, 0), 0.7, 0.7, 6, Vector3.UP, 0.075)
	# The tank's brick kerb and the bell that sank into it. Restored it rides high again.
	b.add("brick", AnvilLandKit.tower(PackedVector2Array([Vector2(9.35, -1.3), Vector2(9.35, 1.25)]), 20, PackedFloat32Array(), 0.55, 1.0), Transform3D.IDENTITY, 0.4)
	b.add("cast", AnvilLandKit.tower(PackedVector2Array([Vector2(9.5, 1.2), Vector2(9.5, 1.42)]), 20, PackedFloat32Array(), 0.85, 0.2), Transform3D.IDENTITY)
	var lift: float = [2.9, 4.2, 6.8][c.band]
	var bell: Transform3D = x(Vector3(0, 0, 0), Vector3(3.2, 0, -4.0) if c.derelict else Vector3.ZERO)
	var shell: String = "iron" if c.derelict else ("paint:#4f6a63" if c.restored else "paint:main")
	var prof := PackedVector3Array([Vector3(8.4, 0.0, 0), Vector3(8.4, lift, 1), Vector3(8.1, lift + 0.3, 1)])
	for k3: int in 5:
		var a4: float = (k3 + 1) / 5.0
		prof.append(Vector3(8.1 * (1.0 - a4), lift + 0.3 + 1.3 * (1.0 - pow(1.0 - a4, 1.8)), 0))
	b.add(shell, KitMesh.lathe(prof, 14 if c.far else 30), bell)
	if not c.far:
		for yb: float in [lift * 0.45, lift - 0.08]:
			b.add("dark_steel" if not c.derelict else "iron", AnvilHubs.ring(8.35, 8.5, yb - 0.09, yb + 0.09, 30), bell)
		for k4: int in n * 2:
			var a5: float = TAU * (k4 + 0.5) / (n * 2)
			c.bx("dark_steel" if not c.derelict else "iron", Vector3(0.14, lift, 0.2), bell * Transform3D(Basis(Vector3.UP, -a5), Vector3(cos(a5) * 8.45, lift * 0.5, sin(a5) * 8.45)))
		# The way up: a ladder against the bell, a rail round a small landing.
		AnvilOutskirts._ladder(c, bell * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.4, 1.2, 0.0)), lift - 1.2)
	if c.restored:
		b.decal("num_0%d" % (3 + c.variant), Vector2(2.2, 2.2), x(Vector3(0, lift * 0.62, 8.47)))
		AnvilOutskirts._lichen(c, x(Vector3(0, 1.44, 9.0)), 3.0, 4)
		for k5: int in 5:
			var a6: float = TAU * (k5 + 0.35) / 5.0
			_green(c, Vector3(3.4, 1.5 + 0.3 * (k5 % 3), 0.5), Transform3D(Basis(Vector3.UP, PI * 0.5 - a6), Vector3(cos(a6) * 9.6, 0.75, sin(a6) * 9.6)))
		b.lights.append({"pos": Vector3(0, 3.0, 11.2)})
		AnvilOutskirts._line(c, x(Vector3(0, 1.5, 9.35)), 3.2)
	else:
		for k6: int in 4:
			var a7: float = TAU * (k6 + 0.2 * c.variant) / 4.0
			_spill(c, Vector3(cos(a7) * 9.9, 0, sin(a7) * 9.9), Vector2(1.1, 1.1), 6, "slag", 0.3, 0.9)
	for k7: int in 4:
		c.box(0.0, 0.0, 21.6, 8.9, 5.0, PI * 0.25 * k7)


# --- The tall stack and its boiler house ----------------------------------------------------------

static func _tall_stack(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var sx: float = -8.6
	var tall: bool = c.variant % 2 == 0
	var h: float = 34.0 if tall else 23.0
	var lean: Transform3D = x(Vector3(sx, 0, 0), Vector3(0.8, 22.5, 1.3 if c.derelict else 0.0))
	var r1: float = 1.35 if tall else 1.62
	c.bx("brick", Vector3(5.2, 4.8, 5.2), x(Vector3(sx, 1.1, 0)))
	c.bx("cast", Vector3(5.6, 0.35, 5.6), x(Vector3(sx, 3.6, 0)))
	var body := PackedVector2Array([Vector2(2.42, 3.6), Vector2(2.3, 5.2), Vector2(r1, h - 1.6)])
	if tall:  # the corbelled head
		body.append_array(PackedVector2Array([Vector2(r1 + 0.18, h - 1.3), Vector2(r1 + 0.18, h - 0.9), Vector2(r1 + 0.42, h - 0.6), Vector2(r1 + 0.42, h)]))
	else:
		body.append(Vector2(r1 - 0.02, h))
	var jag := PackedFloat32Array([0.9, 0.35, 0.0, 0.0, 0.5, 1.1, 0.0, 0.25]) if tall else PackedFloat32Array([2.6, 1.8, 0.7, 0.0, 0.0, 0.5, 1.6, 2.9])
	if not c.derelict and tall:
		jag = PackedFloat32Array()
	b.add("brick", AnvilLandKit.tower(body, 8, jag, 0.45, 3.0), lean, 0.3)
	var bands: int = int((h - 6.0) / 3.4)
	for k: int in bands:
		var y: float = 6.4 + k * 3.4
		if c.derelict and k == bands - 2:
			continue  # one has rusted through
		var rr: float = lerpf(2.3, r1, (y - 5.2) / (h - 6.8)) + 0.05
		b.add(c.pk("paint:main"), AnvilLandKit.tower(PackedVector2Array([Vector2(rr, y), Vector2(rr, y + 0.2)]), 8, PackedFloat32Array(), 0.1, 0.1), lean)
	if not c.far:
		# Climbing irons up the side that faces the yard, and the lightning rod's cable.
		for k2: int in int((h - 5.0) / 0.5):
			var y2: float = 4.6 + k2 * 0.5
			if c.derelict and (k2 * 7) % 11 == 0:
				continue
			var r2: float = lerpf(2.3, r1, clampf((y2 - 5.2) / (h - 6.8), 0.0, 1.0)) * cos(PI / 8.0) + 0.1
			c.bx("iron" if c.derelict else "dark_steel", Vector3(0.42, 0.035, 0.12), lean * Transform3D(Basis(Vector3.UP, deg_to_rad(67.5)), Vector3(sin(deg_to_rad(67.5)) * r2, y2, cos(deg_to_rad(67.5)) * r2)))
	if c.restored and tall:
		b.add("trim:warm", AnvilHubs.ring(r1 + 0.42, r1 + 0.5, h - 0.35, h - 0.25, 8), lean)
	# The boiler house: arched windows, a wide arched door, gables; the roof went long ago.
	var hx: float = 3.9
	var w: float = 15.0
	var d: float = 9.0
	var wall_h: float = 6.3
	var win: Array = []
	for k3: int in 4:
		win.append([-5.4 + k3 * 3.6, 1.5, 1.7, 3.9, 0.85])
	var front: Array = win.duplicate(true)
	front[2] = [1.8, 0.0, 2.7, 2.7, 1.15]
	var arc: int = 4 if c.far else 8
	for sz: float in [1.0, -1.0]:
		var tops := PackedFloat32Array([wall_h])
		if c.derelict:
			tops = AnvilLandKit.ragged(c.rng, 24, 4.8 if sz > 0.0 else 2.8, wall_h)
		b.add("brick", AnvilLandKit.wall(w, 0.5, -1.3, tops, front if sz > 0.0 else win, arc), x(Vector3(hx, 0, sz * (d * 0.5 - 0.25))), 0.5)
		if sz < 0.0:
			c.bx("cast", Vector3(w + 0.2, 1.75, 0.66), x(Vector3(hx, -0.45, sz * (d * 0.5 - 0.25))))
		if c.far:
			continue
		for o: Array in (front if sz > 0.0 else win):
			var at := Vector3(hx + float(o[0]), float(o[3]), sz * (d * 0.5 + 0.01))
			b.add("brick", AnvilLandKit.arch_ring(o[2], o[4], 0.3, 0.12, 8), x(at), 0.95)
			if float(o[1]) > 0.0:
				c.bx("cast", Vector3(float(o[2]) + 0.4, 0.18, 0.7), x(Vector3(at.x, float(o[1]) - 0.05, sz * (d * 0.5 - 0.15))))
				# Cast window frames: bars in the opening, glass once the place is looked after.
				var fz: float = sz * (d * 0.5 - 0.3)
				for bx: float in [-0.42, 0.0, 0.42]:
					if c.derelict and c.rng.randf() < 0.3:
						continue
					c.rod("iron" if c.derelict else "paint:main", Vector3(at.x + bx, o[1], fz), Vector3(at.x + bx, float(o[3]) + float(o[4]) * sqrt(maxf(1.0 - pow(bx / (float(o[2]) * 0.5), 2.0), 0.0)), fz), 0.035, 4)
				for by: float in [2.3, 3.1, 3.9]:
					c.rod("iron" if c.derelict else "paint:main", Vector3(at.x - float(o[2]) * 0.5, by, fz), Vector3(at.x + float(o[2]) * 0.5, by, fz), 0.03, 4)
				if not c.derelict:
					b.add("sash", KitMesh.quad(Vector2(float(o[2]), 2.9)), x(Vector3(at.x, 2.95, fz - sz * 0.02), Vector3(0, 0 if sz > 0.0 else 180, 0)))
	for ex: float in [-1.0, 1.0]:
		# Stepped gables.
		var gt := PackedFloat32Array()
		for k4: int in 18:
			var gh: float = wall_h + 3.0 * (1.0 - absf((k4 + 0.5) / 9.0 - 1.0))
			if c.derelict and ex > 0.0 and k4 > 9:
				gh = minf(gh, 7.4 - (k4 - 9) * 0.45)
			gt.append(roundf(gh / 0.23) * 0.23)
		b.add("brick", AnvilLandKit.wall(d - 0.02, 0.5, -1.3, gt, [[0.0, 5.6, 1.5, 6.4, 0.75]], arc), x(Vector3(hx + ex * (w * 0.5 - 0.25), 0, 0), Vector3(0, 90, 0)), 0.55)
	# The door: a sheet leaf across the opening. Boilers and the flue inside.
	c.bx("sheet", Vector3(2.7, 3.2, 0.08), x(Vector3(hx + 1.8 - (0.25 if c.derelict else 0.0), 1.45, d * 0.5 - 0.42), Vector3(0, 0, 4.0 if c.derelict else 0.0)))
	c.bx("slag", Vector3(w - 1.0, 0.5, d - 1.0), x(Vector3(hx, 0.05, 0)))
	for bz: float in [-1.7, 1.7]:
		b.add(c.pk("paint:accent"), KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(1.3, 0, 1), Vector3(1.4, 0.15, 1), Vector3(1.4, 9.2, 1), Vector3(1.3, 9.35, 1), Vector3(0, 9.35, 0)]), 8 if c.far else 18), x(Vector3(hx + 5.0, 1.75, bz), Vector3(0, 0, 90)))
	c.bx("brick", Vector3(3.2, 2.7, 2.0), x(Vector3(-5.0, 1.0, 0)))
	c.bx("cast", Vector3(3.2, 0.2, 2.3), x(Vector3(-5.0, 2.4, 0)))
	# The roof: bare trusses while derelict, sheeted over half when mended, whole when restored.
	var rise: float = 2.75
	for k5: int in 5:
		var tx: float = hx - 6.0 + k5 * 3.0
		if c.derelict and k5 == 3:
			continue
		var ty: float = wall_h - 0.1
		var tilt: float = -1.7 if c.derelict and k5 == 2 else 0.0  # one end has slipped off its wall
		c.rod("iron", Vector3(tx, ty + tilt, -d * 0.5 + 0.3), Vector3(tx, ty, d * 0.5 - 0.3), 0.07, 5)
		for s2: float in [-1.0, 1.0]:
			c.rod("iron", Vector3(tx, ty + (tilt if s2 < 0.0 else 0.0), s2 * (d * 0.5 - 0.3)), Vector3(tx, ty + rise + tilt * 0.5, 0), 0.08, 5)
			if not c.far:
				c.rod("iron", Vector3(tx, ty + tilt * 0.5, 0), Vector3(tx, ty + rise * 0.5 + tilt * 0.5, s2 * d * 0.24), 0.045, 4)
	var sheets: Array = []
	if not c.derelict:
		sheets = [[hx, w - 1.2]] if c.restored else [[hx - 3.4, 6.4]]
	for sh: Array in sheets:
		for s3: float in [-1.0, 1.0]:
			var ang: float = atan2(rise + 0.15, d * 0.5)
			var l: float = Vector2(rise + 0.15, d * 0.5).length() - 0.1
			c.bx("slate", Vector3(sh[1], 0.12, l), Transform3D(Basis(Vector3.RIGHT, s3 * ang), Vector3(sh[0], wall_h + rise * 0.5 + 0.1, s3 * d * 0.25)))
	if c.restored:
		c.bx("dark_steel", Vector3(8.0, 0.5, 1.0), x(Vector3(hx, wall_h + rise + 0.35, 0)))
		c.bx("slate", Vector3(8.4, 0.12, 1.5), x(Vector3(hx, wall_h + rise + 0.65, 0)))
		_green(c, Vector3(4.2, 4.8, 0.4), x(Vector3(hx + 5.6, 2.6, d * 0.5 + 0.15)))
		_green(c, Vector3(4.6, 2.6, 0.45), x(Vector3(sx, 1.9, 2.75)))
		_green(c, Vector3(5.0, 3.6, 0.4), x(Vector3(hx - 3.0, 2.2, -d * 0.5 - 0.15)))
		AnvilOutskirts._wall_lamp(c, x(Vector3(hx + 3.7, 4.4, d * 0.5 + 0.02)))
	else:
		_spill(c, Vector3(hx + 4.5, 0, -d * 0.5 - 0.3), Vector2(3.0, 0.7), 12, "slag", 0.3, 0.9)
		AnvilOutskirts._rubble(c, x(Vector3(hx, 0, d * 0.5 + 0.2)), w)
	AnvilOutskirts._scrub(c, x(Vector3(hx - 2.0, 0, d * 0.5 + 0.7)), 1.1, 5, 0.5)
	AnvilOutskirts._scrub(c, x(Vector3(hx + 4.4, 0, d * 0.5 + 0.7)), 1.1, 4, 0.5)
	c.box(sx, 0.0, 5.7, 5.7, 12.0)
	c.box(2.85, 0.0, 17.3, 9.5, 6.6)


# --- The winding frame ----------------------------------------------------------------------------

static func _headframe(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var fx: float = -6.6
	var h: float = 16.5 if c.variant % 2 == 0 else 13.5
	var leg: String = "paint:accent" if not c.derelict else "iron"
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			AnvilOutskirts._footing(c, Vector3(fx + sx * 3.2, 0, sz * 3.0), 1.3, 0.5)
			_lattice(c, leg, Vector3(fx + sx * 3.2, 0.3, sz * 3.0), Vector3(fx + sx * 1.5, h, sz * 1.7), 0.7, 0.45, 9, Vector3.RIGHT, 0.075)
	for lv: int in 4:
		var f0: float = [0.28, 0.52, 0.76, 1.0][lv]
		var wx: float = lerpf(3.2, 1.5, f0)
		var wz: float = lerpf(3.0, 1.7, f0)
		var y: float = lerpf(0.3, h, f0)
		var fp: float = [0.0, 0.28, 0.52, 0.76][lv]
		var px: float = lerpf(3.2, 1.5, fp)
		var pz: float = lerpf(3.0, 1.7, fp)
		var yp: float = lerpf(0.3, h, fp)
		for s: float in [-1.0, 1.0]:
			c.rod(leg, Vector3(fx - wx, y, s * wz), Vector3(fx + wx, y, s * wz), 0.1, 5)
			c.rod(leg, Vector3(fx + s * wx, y, -wz), Vector3(fx + s * wx, y, wz), 0.1, 5)
			if lv > 0 and not c.far:
				c.rod(leg, Vector3(fx - px, yp, s * pz), Vector3(fx + wx, y, s * wz), 0.05, 4)
				c.rod(leg, Vector3(fx + px, yp, s * pz), Vector3(fx - wx, y, s * wz), 0.05, 4)
				c.rod(leg, Vector3(fx + s * px, yp, -pz), Vector3(fx + s * wx, y, wz), 0.05, 4)
				c.rod(leg, Vector3(fx + s * px, yp, pz), Vector3(fx + s * wx, y, -wz), 0.05, 4)
	# The deck with its rail, and two spoked wheels over it. Derelict, one lies against the foot.
	c.bx("dark_steel", Vector3(4.4, 0.18, 4.6), x(Vector3(fx, h + 0.05, 0)))
	if not c.far:
		for f: int in 4:
			var t: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 * f), Vector3(fx, h + 0.12, 0))
			if c.derelict and f == 1:
				continue
			for ry: float in [0.5, 1.0]:
				c.rod("paint:rail", t * Vector3(-2.15, ry, 2.2), t * Vector3(2.15, ry, 2.2), 0.03, 4)
			for k: int in 4:
				c.rod("paint:rail", t * Vector3(-2.15 + k * 1.43, 0, 2.2), t * Vector3(-2.15 + k * 1.43, 1.0, 2.2), 0.03, 4)
	var wr: float = 2.1
	var wy: float = h + wr + 0.3
	for sz2: float in [-1.0, 1.0]:
		var wt: Transform3D = x(Vector3(fx, wy, sz2 * 0.75), Vector3(0, 90, 0))
		if c.derelict and sz2 > 0.0:
			wt = Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, -0.34) * Basis(Vector3.UP, 0.0), Vector3(fx + 4.4, wr - 0.1, 2.3))
		_wheel(c, wt, wr, leg)
		for dx: float in [-1.2, 1.2]:
			c.rod("dark_steel", Vector3(fx + dx, h, sz2 * 1.2), Vector3(fx, wy, sz2 * 1.2), 0.09, 5)
	if not c.derelict:
		b.add("roofing", AnvilHubs.prism(PackedVector2Array([Vector2(-2.6, 0), Vector2(2.6, 0), Vector2(0, 0.9)]), 4.2), x(Vector3(fx, wy + wr + 0.5, 0)))
		for ex: float in [-1.9, 1.9]:
			for ez: float in [-1.8, 1.8]:
				c.rod(leg, Vector3(fx + ex, h, ez), Vector3(fx + ex, wy + wr + 0.5, ez), 0.08, 5)
	# The collar of the shaft and the cage that never went down again.
	c.bx("brick", Vector3(3.6, 2.2, 3.2), x(Vector3(fx, -0.1, 0)))
	c.bx("cast", Vector3(3.9, 0.22, 3.5), x(Vector3(fx, 1.05, 0)))
	c.bx("sheet", Vector3(1.7, 2.5, 1.5), x(Vector3(fx, 2.45 + (0.0 if c.derelict else 0.6), 0), Vector3(0, 0, 5 if c.derelict else 0)))
	c.rod("steel", Vector3(fx, 3.7, 0), Vector3(fx, wy - wr, -0.75), 0.035, 4)
	# The engine house: tall and narrow, arched windows, the ropes going in through a slot under the gable.
	var hx: float = 7.3
	var w: float = 9.0
	var d: float = 8.0
	var hh: float = 7.6
	var wins: Array = [[-2.5, 1.4, 1.35, 4.7, 0.68], [0.0, 1.4, 1.35, 4.7, 0.68], [2.5, 1.4, 1.35, 4.7, 0.68]]
	var arc: int = 4 if c.far else 8
	for sz3: float in [1.0, -1.0]:
		var hz: float = sz3 * (d * 0.5 - 0.25)
		b.add("brick", AnvilLandKit.wall(w, 0.5, -1.3, PackedFloat32Array([hh]), wins, arc), x(Vector3(hx, 0, hz)), 0.6)
		if c.far:
			continue
		for o: Array in wins:
			var at := Vector3(hx + float(o[0]), float(o[3]), sz3 * (d * 0.5 + 0.01))
			b.add("brick", AnvilLandKit.arch_ring(o[2], o[4], 0.28, 0.12, 8), x(at), 0.95)
			c.bx("cast", Vector3(1.8, 0.16, 0.7), x(Vector3(at.x, 1.35, sz3 * (d * 0.5 - 0.15))))
			var fz: float = sz3 * (d * 0.5 - 0.3)
			c.bx("soot" if c.derelict else "sash", Vector3(1.35, 3.95, 0.03), x(Vector3(at.x, 3.35, fz - sz3 * 0.05)))
			for by: float in [2.2, 3.0, 3.8, 4.6]:
				if not (c.derelict and c.rng.randf() < 0.25):
					c.rod("iron" if c.derelict else "paint:main", Vector3(at.x - 0.68, by, fz), Vector3(at.x + 0.68, by, fz), 0.03, 4)
			c.rod("iron" if c.derelict else "paint:main", Vector3(at.x, 1.4, fz), Vector3(at.x, 5.35, fz), 0.035, 4)
	for ex2: float in [-1.0, 1.0]:
		var gt := PackedFloat32Array()
		for k2: int in 16:
			gt.append(roundf((hh + 2.6 * (1.0 - absf((k2 + 0.5) / 8.0 - 1.0))) / 0.23) * 0.23)
		var gh: Array = [[0.0, 7.0, 1.6, 8.3, 0.4]] if ex2 < 0.0 else [[0.0, 6.9, 1.3, 7.7, 0.65]]
		b.add("brick", AnvilLandKit.wall(d - 0.02, 0.5, -1.3, gt, gh, arc), x(Vector3(hx + ex2 * (w * 0.5 - 0.25), 0, 0), Vector3(0, 90, 0)), 0.65)
	_pitched(c, Transform3D.IDENTITY, Vector3(hx, hh, 0), w - 0.9, d + 0.7, 2.7, "slate", c.derelict)
	c.bx("cast", Vector3(w + 0.3, 1.9, d + 0.3), x(Vector3(hx, -0.55, 0)))
	c.bx("soot", Vector3(w - 1.2, 0.1, d - 1.2), x(Vector3(hx, 6.6, 0)))
	# A door on the yard side, and the ropes.
	c.bx("iron" if c.derelict else "paint:#2f4f5a", Vector3(0.12, 2.6, 2.0), x(Vector3(hx - w * 0.5 - 0.03, 1.7, 2.2)))
	c.bx("cast", Vector3(0.3, 0.3, 2.5), x(Vector3(hx - w * 0.5 - 0.05, 3.15, 2.2)))
	for sz4: float in [-0.75, 0.75]:
		if c.derelict and sz4 > 0.0:
			KitProps.cable(b, Transform3D.IDENTITY, Vector3(hx - w * 0.5, 7.9, sz4), Vector3(1.0, 0.05, 2.6), 0.5, 0.035)
			continue
		KitProps.cable(b, Transform3D.IDENTITY, Vector3(fx + 0.9, wy + wr * 0.9, sz4), Vector3(hx - w * 0.5, 7.9, sz4), 0.5, 0.035)
	# Two raking stays from the frame's head to the foot of the house.
	for sz5: float in [-1.0, 1.0]:
		AnvilOutskirts._footing(c, Vector3(2.4, 0, sz5 * 3.0), 1.1, 0.5)
		_lattice(c, leg, Vector3(2.4, 0.3, sz5 * 3.0), Vector3(fx + 1.5, h - 0.4, sz5 * 1.6), 0.6, 0.4, 10, Vector3.BACK, 0.07)
	if c.restored:
		AnvilOutskirts._line(c, x(Vector3(fx, h - 0.1, 2.34)), 4.2)
		_green(c, Vector3(3.0, 5.4, 0.4), x(Vector3(hx + 1.3, 3.0, d * 0.5 + 0.18)))
		_green(c, Vector3(1.1, 6.0, 1.1), x(Vector3(fx + 2.9, 3.4, 2.7)))
		_green(c, Vector3(1.0, 4.4, 1.0), x(Vector3(fx - 3.0, 2.6, -2.8)))
		AnvilOutskirts._wall_lamp(c, x(Vector3(hx - w * 0.5 - 0.02, 3.7, 2.2), Vector3(0, -90, 0)))
	else:
		AnvilOutskirts._rubble(c, x(Vector3(hx, 0, d * 0.5 + 0.3)), w)
		_spill(c, Vector3(hx, 0, -d * 0.5 - 0.2), Vector2(4.0, 0.6), 9, "slag", 0.3, 0.8)
	AnvilOutskirts._scrub(c, x(Vector3(fx, 0, 3.0)), 2.6, 8, 0.5)
	c.box(fx + 0.6, 0.0, 9.0, 7.6, 12.0)
	c.box(hx - 0.4, 0.0, 10.4, 8.6, 8.0)


static func _wheel(c: AnvilOutskirts.Ctx, t: Transform3D, r: float, key: String) -> void:
	# (Axle along t's X, the wheel in its Y-Z plane.)
	var wt: Transform3D = t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)
	c.b.add(c.pk(key), AnvilHubs.ring(r - 0.22, r, -0.13, 0.13, 12 if c.far else 28), wt)
	c.cyl("dark_steel", 0.24, 0.9, wt * x(Vector3(0, -0.45, 0)), 0.0, 8)
	for k: int in 4 if c.far else 8:
		var a: float = TAU * k / (4 if c.far else 8)
		c.rod(key, t * Vector3(0, cos(a) * 0.2, sin(a) * 0.2), t * Vector3(0, cos(a) * (r - 0.15), sin(a) * (r - 0.15)), 0.05, 4)


## A pitched roof with thickness: two slopes on rafters, a ridge, bargeboards. `holed`: slates gone in
## two places, the laths showing.
static func _pitched(c: AnvilOutskirts.Ctx, base: Transform3D, eave: Vector3, w: float, d: float, rise: float, key: String, holed: bool) -> void:
	var ang: float = atan2(rise, d * 0.5)
	var l: float = Vector2(rise, d * 0.5).length()
	for s: float in [-1.0, 1.0]:
		var t: Transform3D = base * Transform3D(Basis(Vector3.RIGHT, s * ang), eave + Vector3(0, rise * 0.5, s * d * 0.25))
		if not holed or c.far:
			c.bx(key, Vector3(w, 0.13, l), t)
		else:
			# Strips across the slope; in the holed ones a bite is missing.
			var n: int = 5
			var hole: float = -w * 0.18 if s > 0.0 else w * 0.2
			for k: int in n:
				var z: float = (-0.5 + (k + 0.5) / n) * l
				var bite: float = [0.0, 1.3, 2.1, 1.5, 0.0][k]
				if bite <= 0.0:
					c.bx(key, Vector3(w, 0.13, l / n), t * x(Vector3(0, 0, z)))
					continue
				var a: float = hole - bite * 0.5 - c.rng.randf() * 0.3
				var e: float = hole + bite * 0.5 + c.rng.randf() * 0.3
				c.bx(key, Vector3(a + w * 0.5, 0.13, l / n), t * x(Vector3((a - w * 0.5) * 0.5, 0, z)))
				c.bx(key, Vector3(w * 0.5 - e, 0.13, l / n), t * x(Vector3((e + w * 0.5) * 0.5, 0, z)))
			for q: int in 3:
				c.rod("iron", t * Vector3(hole - 0.9 + q * 0.9, -0.12, -l * 0.42), t * Vector3(hole - 0.9 + q * 0.9, -0.12, l * 0.42), 0.05, 4)
		if not c.far:
			c.rod("iron" if c.derelict else "dark_steel", t * Vector3(-w * 0.5, -0.12, s * l * 0.5 + s * 0.04), t * Vector3(w * 0.5, -0.12, s * l * 0.5 + s * 0.04), 0.09, 6)
	c.bx("cast", Vector3(w + 0.04, 0.16, 0.34), base * x(eave + Vector3(0, rise + 0.1, 0)))


# --- The ore bunker -------------------------------------------------------------------------------

static func _ore_bunker(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var x0: float = -14.6
	var pitch: float = 5.0
	var bottom: float = 6.2
	var top: float = 12.6
	var cx: float = x0 + pitch * 1.5
	for k: int in 4:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(x0 + k * pitch, 0, sz * 2.9)
			c.bx("cast", Vector3(1.6, 1.8, 1.6), x(Vector3(p.x, -0.45, p.z)))
			c.bx("cast", Vector3(0.95, bottom, 0.95), x(Vector3(p.x, bottom * 0.5, p.z)))
			# Haunches where the leg meets the beam.
			for hx: float in [-1.0, 1.0]:
				if c.far or (k == 0 and hx < 0.0) or (k == 3 and hx > 0.0):
					continue
				b.add("cast", AnvilHubs.prism(PackedVector2Array([Vector2(0, 0), Vector2(0, -1.3), Vector2(hx * 1.3, 0)]), 0.8), x(Vector3(p.x + hx * 0.47, bottom, p.z)))
			c.box(p.x, p.z, 1.7, 1.7, 6.0)
	# Three bins: panelled walls, a hopper under each, a worn lip all round.
	var len_b: float = pitch * 3.0 + 1.4
	c.bx("cast", Vector3(len_b, 0.8, 7.0), x(Vector3(cx, bottom + 0.35, 0)))
	var broken: bool = c.derelict
	for sz2: float in [-1.0, 1.0]:
		var tops := PackedFloat32Array([top])
		if broken:
			tops = AnvilLandKit.ragged(c.rng, 26, top - 0.5, top)
			if sz2 > 0.0:
				var bite: int = 17 if c.variant % 2 == 0 else 6
				for q: int in 5:
					tops[bite + q] = top - [0.9, 2.3, 3.1, 1.8, 0.7][q]
		b.add("cast", AnvilLandKit.wall(len_b, 0.4, bottom + 0.6, tops), x(Vector3(cx, 0, sz2 * 3.2)), 0.5)
		for k2: int in 4:
			c.bx("cast", Vector3(0.55, top - bottom - 0.5, 0.35), x(Vector3(x0 + k2 * pitch, (top + bottom) * 0.5 + 0.2, sz2 * 3.5)))
		if not c.far:
			for k3: int in 3:
				# The shutter marks of each pour, and rust that ran from the ties.
				for ly: float in [8.4, 10.4]:
					c.bx("cast", Vector3(4.4, 0.07, 0.06), x(Vector3(x0 + (k3 + 0.5) * pitch, ly, sz2 * 3.42)))
		if broken and sz2 > 0.0 and not c.far:
			var gx: float = cx + ((17 if c.variant % 2 == 0 else 6) + 2.5) / 26.0 * len_b - len_b * 0.5
			for r: int in 7:
				c.rod("iron", Vector3(gx - 1.2 + r * 0.4, top - 3.2 + absf(r - 3) * 0.6, 3.2), Vector3(gx - 1.3 + r * 0.43 + c.rng.randf_range(-0.2, 0.2), top - 1.7 + absf(r - 3) * 0.5, 3.2 + c.rng.randf_range(-0.1, 0.5)), 0.025, 4)
	for ex: float in [-1.0, 1.0]:
		b.add("cast", AnvilLandKit.wall(6.0, 0.4, bottom + 0.6, PackedFloat32Array([top])), x(Vector3(cx + ex * (len_b * 0.5 - 0.2), 0, 0), Vector3(0, 90, 0)), 0.55)
	c.bx("slag", Vector3(len_b - 0.8, 0.3, 6.0), x(Vector3(cx, top - (3.4 if broken else 1.0), 0)))
	for k4: int in 3:
		var hx2: float = x0 + (k4 + 0.5) * pitch
		# The hopper: a steel funnel with a gate, ore under the ones that leaked.
		b.add(c.pk("paint:main"), KitMesh.lathe(PackedVector3Array([Vector3(0, -2.3, 0), Vector3(0.55, -2.3, 1), Vector3(0.6, -1.7, 1), Vector3(2.5, 0.0, 1)]), 4), x(Vector3(hx2, bottom, 0), Vector3(0, 45, 0)))
		if not c.far:
			c.bx("dark_steel", Vector3(1.3, 0.3, 1.1), x(Vector3(hx2, bottom - 2.35, 0)))
			c.rod("iron", Vector3(hx2 + 0.6, bottom - 2.35, 0.3), Vector3(hx2 + 1.5, bottom - 2.75, 0.3), 0.04, 4)
		if k4 != 1 and c.band < 2:
			b.add("slag", AnvilLandKit.mound(k4), _sc(Vector3(hx2, -0.12, 0), Vector3(1.7, 0.8, 1.5), k4), 0.4, 0.0)
	# The house on top where the conveyor tips.
	var cab: Transform3D = x(Vector3(x0 + pitch * 2.75, top + 0.1, 0))
	c.bx("sheet", Vector3(4.6, 3.0, 4.2), cab * x(Vector3(0, 1.5, 0)))
	c.bx("roofing" if not broken else "sheet", Vector3(5.1, 0.12, 4.9), cab * x(Vector3(0, 3.15, 0), Vector3(6, 0, 0)))
	if not c.far:
		AnvilOutskirts._window(c, cab * x(Vector3(-0.6, 1.8, 2.1)), Vector2(1.6, 1.0), broken)
		AnvilOutskirts._window(c, cab * x(Vector3(-2.3, 1.8, 0.4), Vector3(0, -90, 0)), Vector2(1.4, 1.0), broken)
		AnvilOutskirts._ladder(c, x(Vector3(x0 - 0.55, 0.4, 2.9), Vector3(0, -90, 0)), top - 0.6)
		b.decal("num_0%d" % (1 + c.variant), Vector2(2.0, 2.0), x(Vector3(x0 + 0.5 * pitch, 9.6, 3.43)))
	# The conveyor: a lattice gallery in sheets, half of them gone, down to the loading pit.
	var a := Vector3(x0 + pitch * 2.75 + 2.2, top + 1.2, 0)
	var e := Vector3(15.6, 1.5, 0)
	for sz3: float in [-1.0, 1.0]:
		for dy: float in [-1.1, 1.1]:
			c.rod("paint:main", a + Vector3(0, dy, sz3), e + Vector3(0, dy, sz3), 0.08, 5)
		for k5: int in 10:
			var p0: Vector3 = a.lerp(e, k5 / 10.0)
			var p1: Vector3 = a.lerp(e, (k5 + 1) / 10.0)
			if not c.far:
				c.rod("paint:main", p0 + Vector3(0, -1.1, sz3), p1 + Vector3(0, 1.1, sz3), 0.045, 4)
				c.rod("paint:main", p1 + Vector3(0, -1.1, sz3), p1 + Vector3(0, 1.1, sz3), 0.045, 4)
			if broken and c.rng.randf() < 0.5:
				continue
			var sl: float = rad_to_deg(atan2(e.y - a.y, e.x - a.x))
			c.bx("sheet", Vector3((p1 - p0).length() - 0.04, 1.9, 0.05), x((p0 + p1) * 0.5 + Vector3(0, 0, sz3 * 1.07), Vector3(0, 0, sl)) * x(Vector3.ZERO, Vector3(c.rng.randf_range(-5, 9) * sz3 if broken else 0.0, 0, 0)))
	var slope: float = rad_to_deg(atan2(e.y - a.y, e.x - a.x))
	var run: float = (e - a).length()
	c.bx("dark_steel", Vector3(run, 0.1, 1.9), x((a + e) * 0.5 - Vector3(0, 1.05, 0), Vector3(0, 0, slope)))
	c.bx("rubber", Vector3(run, 0.06, 0.9), x((a + e) * 0.5 - Vector3(0, 0.55, 0), Vector3(0, 0, slope)))
	for k6: int in 5:
		if broken and k6 == 2:
			continue
		var f0: float = k6 / 5.0
		c.bx("sheet", Vector3(run / 5.0 - 0.03, 0.05, 2.5), x(a.lerp(e, f0 + 0.1) + Vector3(0, 1.18, 0), Vector3(0, 0, slope)))
	# Its trestle, half way, and the pit.
	var tx: float = 8.2
	var ty: float = lerpf(a.y, e.y, (tx - a.x) / (e.x - a.x)) - 1.2
	for sz4: float in [-1.0, 1.0]:
		AnvilOutskirts._footing(c, Vector3(tx, 0, sz4 * 1.7), 0.9, 0.4)
		c.rod("paint:main", Vector3(tx, 0.2, sz4 * 1.7), Vector3(tx, ty, sz4 * 0.95), 0.13, 6)
	c.rod("paint:main", Vector3(tx, 1.0, -1.6), Vector3(tx, ty - 0.5, 0.95), 0.06, 4)
	c.rod("paint:main", Vector3(tx, 1.0, 1.6), Vector3(tx, ty - 0.5, -0.95), 0.06, 4)
	c.bx("cast", Vector3(4.6, 2.2, 3.4), x(Vector3(15.4, -0.25, 0)))
	c.bx("soot", Vector3(3.0, 0.06, 2.4), x(Vector3(15.9, 0.86, 0)))
	c.box(tx, 0.0, 1.2, 4.6, 6.0)
	c.box(15.0, 0.0, 5.6, 3.8, 3.0)
	if c.restored:
		_green(c, Vector3(4.4, 3.4, 0.45), x(Vector3(x0 + 2.4 * pitch, top - 1.2, 3.6)))
		_green(c, Vector3(4.2, 2.6, 0.45), x(Vector3(x0 + 0.6 * pitch, bottom + 1.1, -3.6)))
		_green(c, Vector3(1.4, 4.6, 1.4), x(Vector3(x0 + pitch, 2.5, 2.9)))
		_green(c, Vector3(1.4, 3.4, 1.4), x(Vector3(x0 + pitch * 3.0, 1.9, -2.9)))
		AnvilOutskirts._line(c, x(Vector3(cx, bottom + 0.85, 3.52)), len_b)
		b.lights.append({"pos": Vector3(cx, bottom - 1.6, 1.6)})
	AnvilOutskirts._scrub(c, x(Vector3(cx - 4.0, 0, 0.3)), 3.4, 6, 0.5)
	AnvilOutskirts._scrub(c, x(Vector3(cx + 4.0, 0, 0.3)), 3.4, 6, 0.5)


# --- The aerial ropeway -----------------------------------------------------------------------------

static func _ropeway(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var h: float = 15.0
	var iron: String = "paint:main" if not c.derelict else "iron"
	var px: float = 13.5
	var heads: Array[Transform3D] = []
	for sx: float in [-1.0, 1.0]:
		var lean: float = 5.0 if c.derelict and sx > 0.0 else 0.0
		var t: Transform3D = x(Vector3(sx * px, 0, 0), Vector3(lean * 0.4, 0, -lean))
		for fx: float in [-1.0, 1.0]:
			for fz: float in [-1.0, 1.0]:
				AnvilOutskirts._footing(c, Vector3(sx * px + fx * 1.5, 0, fz * 1.5), 0.9, 0.45)
				c.rod(iron, t * Vector3(fx * 1.5, 0.3, fz * 1.5), t * Vector3(fx * 0.45, h, fz * 0.6), 0.1, 5)
		for lv: int in 5:
			var y0: float = lerpf(0.5, h, lv / 5.0)
			var y1: float = lerpf(0.5, h, (lv + 1) / 5.0)
			for f: int in 4:
				var bs := Basis(Vector3.UP, PI * 0.5 * f)
				var r0: float = lerpf(1.5, 0.52, lv / 5.0)
				var r1: float = lerpf(1.5, 0.52, (lv + 1) / 5.0)
				if not c.far:
					c.rod(iron, t * (bs * Vector3(-r0, y0, r0)), t * (bs * Vector3(r1, y1, r1)), 0.045, 4)
					c.rod(iron, t * (bs * Vector3(r0, y0, r0)), t * (bs * Vector3(-r1, y1, r1)), 0.045, 4)
				if not c.far or lv % 2 == 0:
					c.rod(iron, t * (bs * Vector3(-r1, y1, r1)), t * (bs * Vector3(r1, y1, r1)), 0.06, 4)
		# The cross head, braced, with a pair of grooved wheels at each end.
		c.bx(iron, Vector3(0.5, 0.35, 5.6), t * x(Vector3(0, h + 0.15, 0)))
		for sz: float in [-1.0, 1.0]:
			c.rod(iron, t * Vector3(0, h - 1.8, sz * 0.6), t * Vector3(0, h, sz * 2.5), 0.06, 4)
			for dx: float in [-0.42, 0.42]:
				c.b.add("dark_steel", AnvilHubs.ring(0.1, 0.36, -0.06, 0.06, 8 if c.far else 14), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(dx, h + 0.68, sz * 2.4)))
		if not c.far:
			AnvilOutskirts._ladder(c, t * x(Vector3(-1.05, 0.6, 0), Vector3(0, -90, 0)), h - 1.0)
			c.bx("dark_steel", Vector3(1.6, 0.08, 1.9), t * x(Vector3(0, h - 1.7, 0)))
		if c.restored:
			c.cyl("trim:warm", 0.1, 0.16, t * x(Vector3(0, h + 0.35, 0)), 0.0, 8)
		heads.append(t)
		c.box(sx * px, 0.0, 4.4, 4.4, 12.0)
	# Two ropes between the towers; outside them they run down to their anchor blocks.
	for sz2: float in [-1.0, 1.0]:
		var pa: Vector3 = heads[0] * Vector3(0, h + 1.04, sz2 * 2.4)
		var pb: Vector3 = heads[1] * Vector3(0, h + 1.04, sz2 * 2.4)
		var sag: float = 1.7
		if c.derelict and sz2 > 0.0:
			# This rope came off its wheel: it lies from the one tower's head to the other's foot.
			KitProps.cable(b, Transform3D.IDENTITY, pa, Vector3(7.2, 0.08, 2.6), 1.4, 0.04)
			b.tube("rubber", PackedVector3Array([Vector3(7.2, 0.08, 2.6), Vector3(9.0, 0.06, 3.0), Vector3(10.6, 0.06, 2.6)]), 0.04, 5)
		else:
			KitProps.cable(b, Transform3D.IDENTITY, pa, pb, sag, 0.04)
			for k: int in 3 if not c.far else 2:
				var f2: float = [0.22, 0.52, 0.8][k]
				_bucket(c, Transform3D(Basis(Vector3.UP, 0.0), pa.lerp(pb, f2) - Vector3(0, sag * 4.0 * f2 * (1.0 - f2), 0)), k == 1)
		if not c.derelict and sz2 > 0.0:
			_bucket(c, Transform3D(Basis(), pa.lerp(pb, 0.36) - Vector3(0, sag * 0.92, 0)), false)
		for sx2: float in [-1.0, 1.0]:
			var from: Vector3 = pa if sx2 < 0.0 else pb
			if c.derelict and sz2 > 0.0:
				continue
			KitProps.cable(b, Transform3D.IDENTITY, from, Vector3(sx2 * 20.4, 0.6, sz2 * 1.2), 0.25, 0.04)
	for sx3: float in [-1.0, 1.0]:
		c.bx("cast", Vector3(1.5, 2.1, 3.6), x(Vector3(sx3 * 20.5, -0.15, 0)))
		c.box(sx3 * 20.5, 0.0, 1.9, 4.0, 1.2)
	# The bucket that fell.
	var bt: Transform3D = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 1.25), Vector3(-2.0, 1.3, -1.1)) if c.derelict else x(Vector3(-2.0, 2.62, 0.4), Vector3(0, 28, 0))
	_bucket(c, bt, false)
	b.add("slag", AnvilLandKit.mound(1), _sc(Vector3(-1.2, -0.12, -0.6), Vector3(1.7, 0.7, 1.3), 0.6), 0.5, 0.0)
	c.box(-1.8, 0.0, 4.0, 3.6, 1.6)
	if c.restored:
		AnvilOutskirts._scrub(c, x(Vector3(-2.0, 1.2, 0.4)), 0.6, 5, 0.5)
		b.lights.append({"pos": Vector3(-px, 3.6, 2.2)})
	AnvilOutskirts._scrub(c, x(Vector3(px, 0, 0)), 2.0, 7, 0.5)
	AnvilOutskirts._scrub(c, x(Vector3(-px, 0, 0)), 2.0, 7, 0.5)


## A ropeway bucket hanging from its wheels at t's origin (2.6 m down to its foot).
static func _bucket(c: AnvilOutskirts.Ctx, t: Transform3D, full: bool) -> void:
	var tub := PackedVector2Array([Vector2(-0.55, 0), Vector2(0.55, 0), Vector2(0.85, 1.15), Vector2(-0.85, 1.15)])
	c.b.add(c.pk("paint:accent"), AnvilHubs.prism(tub, 1.25), t * x(Vector3(0, -2.62, 0)))
	if c.far:
		c.rod("dark_steel", t * Vector3(0, -1.5, 0), t * Vector3.ZERO, 0.05, 4)
		return
	c.bx("iron", Vector3(1.78, 0.1, 1.33), t * x(Vector3(0, -1.5, 0)))
	c.bx("soot", Vector3(1.6, 0.02, 1.1), t * x(Vector3(0, -1.44, 0)))
	for sz: float in [-1.0, 1.0]:
		c.rod("dark_steel", t * Vector3(0, -2.0, sz * 0.7), t * Vector3(0, -0.9, sz * 0.66), 0.045, 4)
		c.rod("dark_steel", t * Vector3(0, -0.9, sz * 0.66), t * Vector3(0, -0.6, 0), 0.045, 4)
	c.rod("dark_steel", t * Vector3(0, -0.6, 0), t * Vector3(0, 0.1, 0), 0.05, 4)
	for dx: float in [-0.22, 0.22]:
		c.b.add("dark_steel", AnvilHubs.ring(0.05, 0.17, -0.04, 0.04, 8), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(dx, 0.17, 0)))
	if full:
		c.b.add("slag", AnvilLandKit.boulder(2), t * _sc(Vector3(0, -1.75, 0), Vector3(1.6, 0.8, 1.1)))


# --- The coke ovens -----------------------------------------------------------------------------------

static func _coke_ovens(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var n: int = 7
	var pitch: float = 4.0
	var len_w: float = n * pitch + 1.0
	var h: float = 4.4
	var fz: float = 3.0
	var holes: Array = []
	for k: int in n:
		holes.append([(k - 3) * pitch, 0.35, 2.3, 1.7, 1.15])
	var tops := PackedFloat32Array([h])
	if c.derelict:
		tops = AnvilLandKit.ragged(c.rng, 58, h - 0.7, h)
		var fell: int = 40 if c.variant % 2 == 0 else 14  # one front has slumped
		for q: int in 7:
			tops[fell + q] = h - [0.7, 1.2, 1.4, 1.5, 1.3, 1.0, 0.5][q]
	b.add("brick", AnvilLandKit.wall(len_w, 0.9, -1.3, tops, holes, 4 if c.far else 10), x(Vector3(0, 0, fz - 0.45)), 0.35)
	c.bx("soot", Vector3(len_w - 0.6, 3.6, 0.1), x(Vector3(0, 1.4, fz - 1.5)))
	c.bx("slag", Vector3(len_w - 0.6, 1.6, 0.9), x(Vector3(0, -0.5, fz - 1.1)))
	for k2: int in n + 1:
		var bx: float = (k2 - 3.5) * pitch
		b.add("brick", AnvilHubs.prism(PackedVector2Array([Vector2(0, -1.3), Vector2(0.95, -1.3), Vector2(0.35, h - 0.5), Vector2(0, h - 0.3)]), 0.8), x(Vector3(bx, 0, fz), Vector3(0, -90, 0)))
	for k3: int in n:
		var ox: float = (k3 - 3) * pitch
		if not c.far:
			b.add("cast", AnvilLandKit.arch_ring(2.3, 1.15, 0.34, 0.16, 9), x(Vector3(ox, 1.7, fz + 0.02)))
			c.bx("cast", Vector3(2.9, 0.3, 0.5), x(Vector3(ox, 0.22, fz + 0.08)))
		# Doors: some shut, some ajar, some on the ground.
		var how: int = (k3 * 5 + c.variant * 3) % 4 if c.derelict else (1 if c.restored and k3 % 2 == 0 else 0)
		var door: Transform3D = x(Vector3(ox, 0.4, fz - 0.3))
		if how == 1:
			door = x(Vector3(ox - 1.1, 0.4, fz + 0.05), Vector3(0, -68, 0)) * x(Vector3(1.1, 0, 0))
		elif how == 2:
			door = x(Vector3(ox + 0.3, 0.14, fz + 1.5), Vector3(-86, 12, 0)) * x(Vector3(0, -0.9, 0))
		if how != 3:
			b.add(c.pk("paint:accent"), AnvilLandKit.wall(2.2, 0.12, 0.0, PackedFloat32Array([1.35]), []), door)
			b.add(c.pk("paint:accent"), AnvilLandKit.arch_ring(0.02, 0.02, 1.05, 0.12, 4 if c.far else 8), door * x(Vector3(0, 1.32, 0)))
			if not c.far:
				for by: float in [0.5, 1.2]:
					c.bx("dark_steel", Vector3(2.1, 0.12, 0.06), door * x(Vector3(0, by, 0.09)))
				c.rod("dark_steel", door * Vector3(0.75, 0.75, 0.1), door * Vector3(0.75, 1.0, 0.22), 0.04, 4)
		if c.restored and how == 1:
			# An open oven makes a good sheltered bed.
			_green(c, Vector3(2.1, 1.3, 0.7), x(Vector3(ox + 0.2, 0.9, fz - 0.5)))
	# The bank behind: slag tipped against the ovens, grown over later.
	b.add("slag", AnvilHubs.prism(PackedVector2Array([Vector2(1.4, -1.3), Vector2(1.4, h - 0.12), Vector2(-3.0, h - 0.2), Vector2(-6.0, 1.6), Vector2(-7.6, -1.3)]), len_w - 0.5), x(Vector3(0, 0, 0.7), Vector3(0, -90, 0)), 0.5)
	for k4: int in 5 if not c.far else 2:
		b.add("slag", _heap(c, k4 % 3), _sc(Vector3(-11.5 + k4 * 5.7, -0.4, -3.4), Vector3(3.6, 2.9 + 0.5 * (k4 % 2), 1.75), k4 * 1.7 if k4 % 2 == 0 else 0.0), 0.5, 0.0)
	# On top: charge holes with iron lids and the track of the larry car.
	AnvilOutskirts._track(c, Vector3(-len_w * 0.5 + 0.4, h - 0.1, -0.6), Vector3(len_w * 0.5 - 0.4, h - 0.1, -0.6))
	for k5: int in n:
		c.cyl("iron", 0.55, 0.3, x(Vector3((k5 - 3) * pitch, h - 0.2, 1.45)), 0.0, 10)
		if not c.far and (c.derelict and k5 % 3 != 1):
			c.cyl("iron", 0.6, 0.07, x(Vector3((k5 - 3) * pitch + 0.5, h + 0.1, 1.9), Vector3(14, 0, 9)), 0.0, 10)
	var lx: float = -6.0 + 9.0 * (c.variant % 2)
	c.bx("dark_steel", Vector3(3.2, 0.3, 1.7), x(Vector3(lx, h + 0.75, -0.6)))
	b.add(c.pk("paint:accent"), KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.7, 0, 1), Vector3(1.7, 1.7, 1), Vector3(1.6, 1.7, 1), Vector3(0.6, 0.4, 0), Vector3(0, 0.4, 0)]), 4), x(Vector3(lx, h + 0.95, -0.6), Vector3(0, 45, 4 if c.derelict else 0)))
	for wx: float in [-1.1, 1.1]:
		for wz: float in [-0.62, 0.62]:
			c.cyl("dark_steel", 0.36, 0.14, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lx + wx, h + 0.52, -0.6 + wz - 0.07)), 0.0, 10)
	# Coke raked out in front and left.
	for k6: int in 4 if not c.far else 2:
		var kx: float = -10.5 + k6 * 6.6 + c.variant
		if c.band < 2:
			b.add("slag", AnvilLandKit.mound((k6 + 1) % 3), _sc(Vector3(kx, -0.12, fz + 1.1), Vector3(1.6, 0.75, 0.95), k6 * 0.0), 0.15, 0.0)
	if c.restored:
		AnvilOutskirts._line(c, x(Vector3(0, h - 0.55, fz + 0.06)), len_w - 1.0)
		for k7: int in 4:
			_green(c, Vector3(3.0, 1.3, 0.5), x(Vector3(-11.0 + k7 * 7.3, h - 0.3, fz + 0.1)))
			_green(c, Vector3(5.0, 0.5, 3.0), x(Vector3(-10.6 + k7 * 7.0, 3.1, -3.6), Vector3(-28, 0, 0)))
		AnvilOutskirts._scrub(c, x(Vector3(0, h, 0.5)), 1.2, 6, 0.5)
		AnvilOutskirts._wall_lamp(c, x(Vector3(2.0, 3.5, fz + 0.3)))
	AnvilOutskirts._scrub(c, x(Vector3(-6.0, 0, fz + 1.2)), 1.6, 5, 0.5)
	AnvilOutskirts._scrub(c, x(Vector3(7.0, 0, fz + 1.2)), 1.6, 5, 0.5)
	c.box(0.0, -0.9, len_w + 0.6, 9.0, 4.5)


# --- The steam shovel -----------------------------------------------------------------------------------

static func _steam_shovel(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var cx: float = -4.6
	var paint: String = "paint:accent" if c.variant % 2 == 0 else "paint:pipe"
	# The crawlers: a long loop of plates each side, on rollers.
	for sz: float in [-1.0, 1.0]:
		var loop := PackedVector2Array()
		for k: int in 7:
			var a: float = PI * 0.5 + PI * k / 6.0
			loop.append(Vector2(-2.1 + cos(a) * 0.62, 0.62 + sin(a) * 0.62))
		for k2: int in 7:
			var a2: float = -PI * 0.5 + PI * k2 / 6.0
			loop.append(Vector2(2.1 + cos(a2) * 0.62, 0.62 + sin(a2) * 0.62))
		b.add("iron", AnvilHubs.prism(loop, 0.75), x(Vector3(cx, -0.06, sz * 1.65)))
		if not c.far:
			for k3: int in 11:
				c.bx("dark_steel", Vector3(0.12, 0.09, 0.85), x(Vector3(cx - 2.2 + k3 * 0.44, 1.2, sz * 1.65)))
				c.bx("dark_steel", Vector3(0.12, 0.09, 0.85), x(Vector3(cx - 2.2 + k3 * 0.44, 0.02, sz * 1.65)))
			for k4: int in 5:
				c.cyl("dark_steel", 0.36, 0.86, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(cx - 2.0 + k4, 0.58, sz * 1.65 - 0.43)), 0.0, 10)
	c.bx("dark_steel", Vector3(3.4, 0.5, 3.0), x(Vector3(cx, 1.05, 0)))
	c.cyl("dark_steel", 1.35, 0.35, x(Vector3(cx, 1.25, 0)), 0.0, 10 if c.far else 18)
	# The house turns on it: boarded sides, a curved tin roof, the boiler's stack through it.
	var turn: float = 7.0 - 5.0 * c.variant
	var ht: Transform3D = x(Vector3(cx, 1.6, 0), Vector3(0, turn, 0))
	c.bx("iron", Vector3(6.0, 0.35, 3.5), ht * x(Vector3(-0.4, 0.17, 0)))
	var body: Transform3D = ht * x(Vector3(-0.7, 1.55, 0))
	c.bx(paint, Vector3(5.2, 2.4, 3.2), body)
	if not c.far:
		for k5: int in 7:
			for sz2: float in [-1.0, 1.0]:
				c.bx(paint, Vector3(0.07, 2.4, 0.06), body * x(Vector3(-2.5 + k5 * 0.83, 0, sz2 * 1.62)))
		for sz3: float in [-1.0, 1.0]:
			AnvilOutskirts._window(c, body * x(Vector3(1.6, 0.3, sz3 * 1.6), Vector3(0, 0 if sz3 > 0.0 else 180, 0)), Vector2(1.0, 0.9), c.derelict and sz3 < 0.0)
			# The doorway in the side: dark inside, the door slid half back.
			c.bx("soot", Vector3(1.3, 1.9, 0.05), body * x(Vector3(-0.7, -0.2, sz3 * 1.6)))
			c.bx("iron", Vector3(1.0, 2.0, 0.06), body * x(Vector3(-1.5, -0.18, sz3 * 1.66)))
		AnvilOutskirts._window(c, body * x(Vector3(2.6, 0.3, 0.6), Vector3(0, 90, 0)), Vector2(1.1, 1.0), c.derelict)
	var roof := PackedVector2Array()
	for k6: int in 7:
		var a3: float = lerpf(PI, 0.0, k6 / 6.0)
		roof.append(Vector2(cos(a3) * 1.85, sin(a3) * 0.55))
	b.add("sheet" if c.derelict else "roofing", AnvilHubs.prism(roof, 5.7), body * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.2, 0)))
	c.cyl("iron", 0.3, 1.9, body * x(Vector3(-1.6, 1.5, 0), Vector3(0, 0, 9 if c.derelict else 0)), 0.0, 10)
	b.add("iron", KitMesh.lathe(PackedVector3Array([Vector3(0.3, 0, 1), Vector3(0.52, 0.35, 1), Vector3(0.44, 0.35, 1), Vector3(0.24, 0, 0)]), 8 if c.far else 12), body * x(Vector3(-1.6, 1.5, 0), Vector3(0, 0, 9 if c.derelict else 0)) * x(Vector3(0, 1.85, 0)))
	# The boom, up and out, with its sheave and the ropes back to the gantry on the roof.
	var foot: Vector3 = ht * Vector3(2.4, 0.5, 0)
	var tip: Vector3 = ht * Vector3(9.4, 6.8, 0)
	for sz4: float in [-0.55, 0.55]:
		var o: Vector3 = ht.basis * Vector3(0, 0, sz4)
		for dy: float in [0.0, 0.55]:
			c.rod(paint, foot + o + Vector3(0, dy, 0), tip + o * 0.45 + Vector3(0, dy * 0.5, 0), 0.085, 5)
		if not c.far:
			for k7: int in 9:
				var f0: float = k7 / 9.0
				var f1: float = (k7 + 1) / 9.0
				var lo: bool = k7 % 2 == 0
				c.rod(paint, foot.lerp(tip, f0) + o * lerpf(1.0, 0.45, f0) + Vector3(0, 0.0 if lo else 0.5, 0), foot.lerp(tip, f1) + o * lerpf(1.0, 0.45, f1) + Vector3(0, 0.5 if lo else 0.0, 0), 0.04, 4)
	_wheel(c, Transform3D(ht.basis * Basis(Vector3.UP, PI * 0.5), tip + Vector3(0, 0.15, 0)), 0.55, "dark_steel")
	var gantry: Vector3 = ht * Vector3(-1.0, 4.9, 0)
	for sz5: float in [-1.0, 1.0]:
		c.rod(paint, ht * Vector3(1.4, 0.3, sz5 * 1.3), gantry, 0.07, 5)
		c.rod(paint, ht * Vector3(-3.0, 0.3, sz5 * 1.3), gantry, 0.06, 5)
		if not (c.derelict and sz5 > 0.0):
			KitProps.cable(b, Transform3D.IDENTITY, gantry, tip + Vector3(0, 0.4, sz5 * 0.15), 0.15, 0.025)
	# The dipper: its stick through the boom, the bucket down on the ground.
	var mid: Vector3 = foot.lerp(tip, 0.5) + Vector3(0, 0.3, 0)
	var bucket: Vector3 = ht * Vector3(10.6, -1.0, 0)
	var back: Vector3 = mid + (mid - bucket).normalized() * 1.6
	c.bx(paint if not c.derelict else "iron", Vector3(0.34, (bucket - back).length(), 0.3), KitMesh.look_y(back, bucket - back) * x(Vector3(0, (bucket - back).length() * 0.5, 0)))
	KitProps.cable(b, Transform3D.IDENTITY, tip + Vector3(0, 0.6, 0), bucket + Vector3(0, 0.9, 0), 0.02 if not c.derelict else 0.5, 0.03)
	var kt: Transform3D = Transform3D(ht.basis, Vector3(bucket.x, 0.0, bucket.z))
	b.add("iron", AnvilHubs.prism(PackedVector2Array([Vector2(-0.8, 0.05), Vector2(0.65, 0.0), Vector2(0.95, 1.35), Vector2(-0.75, 1.3)]), 1.6), kt)
	c.bx("soot", Vector3(1.4, 0.03, 1.3), kt * x(Vector3(0.05, 1.33, 0), Vector3(0, 0, 1.6)))
	for k8: int in (0 if c.far else 4):
		c.bx("dark_steel", Vector3(0.5, 0.12, 0.16), kt * x(Vector3(1.1, 1.38, -0.6 + k8 * 0.4), Vector3(0, 0, 24)))
	b.add("slag", AnvilLandKit.mound(2), _sc(Vector3(bucket.x + 0.9, -0.1, bucket.z), Vector3(1.6, 0.8, 1.5), 0.4), 0.5, 0.0)
	if c.restored:
		AnvilOutskirts._scrub(c, kt * x(Vector3(0, 1.32, 0)), 0.5, 5, 0.5)
		_green(c, Vector3(4.4, 0.5, 2.4), body * x(Vector3(0.2, 1.75, 0)))
		AnvilOutskirts._line(c, body * x(Vector3(0, -1.1, 1.66)), 4.8)
		AnvilOutskirts._wall_lamp(c, body * x(Vector3(2.3, 1.0, 1.6)))
	elif c.derelict:
		AnvilOutskirts._litter(c, x(Vector3(cx + 0.5, 0.02, 2.8)), 1.4, 5)
	AnvilOutskirts._scrub(c, x(Vector3(cx, 0, 2.3)), 1.9, 7, 0.5)
	c.box(cx - 0.2, 0.0, 7.2, 4.9, 4.4)
	c.box(clampf(bucket.x + 0.2, 0.0, 7.2), bucket.z, 3.2, 2.6, 1.8)


# --- What the fires under Anvil left ----------------------------------------------------------------------

static func _basalt_crag(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var step: float = 1.03
	# Blocks that broke apart and sank by different amounts: [centre x, z, height, slope along x, along z].
	# A cliff on one side, terraces and stumps on the other; no block's top is level.
	var blocks: Array = [
		[-3.4, -1.0, 10.2, 0.34, -0.22], [-0.2, 0.6, 7.7, -0.12, 0.2], [2.6, -2.2, 8.6, -0.3, 0.1],
		[4.4, 1.6, 3.4, -0.25, -0.3], [-5.6, 2.8, 2.6, 0.2, -0.35], [7.0, -0.8, 1.7, -0.3, 0.0], [0.8, 4.2, 1.5, 0.1, -0.3]]
	if c.variant % 2 == 1:
		blocks = [
			[5.0, -0.6, 7.4, -0.2, 0.25], [2.2, 0.8, 5.0, 0.24, -0.15], [-1.2, -1.6, 5.9, 0.12, 0.2],
			[-3.8, 1.0, 2.7, 0.28, 0.1], [-6.4, -0.6, 4.3, 0.2, -0.2], [0.4, 4.2, 1.3, 0.0, -0.2], [7.4, 2.6, 1.8, -0.2, -0.2]]
	var nz := FastNoiseLite.new()
	nz.seed = 77 + c.variant * 9
	nz.frequency = 0.16
	var row: int = -7
	while row <= 7:
		for col: int in range(-10, 11):
			var p := Vector2((col + 0.5 * absi(row % 2)) * step, row * step * 0.87)
			var e: float = Vector2(p.x / 8.4, p.y / 5.3).length() + nz.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.22
			if e > 1.0:
				continue
			var h: float = 0.0
			var near: float = INF
			for k0: int in blocks.size():
				var bl: Array = blocks[k0]
				var to := Vector2(p.x - bl[0], p.y - bl[1])
				var d: float = to.length() + nz.get_noise_2d(p.x * 6.0 + 31.0 * k0, p.y * 6.0) * 1.6
				if d < near:
					near = d
					h = bl[2] + to.x * bl[3] + to.y * bl[4]
			h += nz.get_noise_2d(p.x * 5.0 + 40.0, p.y * 5.0) * 0.8 + c.rng.randf_range(-0.16, 0.16)
			# At the rim they have mostly broken short; a few broke off low anywhere.
			if e > 0.86:
				h *= c.rng.randf_range(0.25, 0.8)
			elif c.rng.randf() < 0.08:
				h -= minf(h * 0.4, 1.9)
			h = maxf(h, 0.35)
			var hid: bool = c.far and (row + col) % 2 == 0 and h < 2.0
			if hid:
				continue
			b.add("basalt", AnvilLandKit.column(c.rng.randi() % 8), _sc(Vector3(p.x, -1.3, p.y), Vector3(step * 1.02, h + 1.3, step * 1.02), PI / 6.0))
		row += 1
	# Lengths that toppled, and the stones between.
	for k: int in 7 if not c.far else 3:
		var a: float = c.rng.randf() * TAU
		var q := Vector3(cos(a) * 7.6, 0.42, sin(a) * 4.9)
		b.add("basalt", AnvilLandKit.column(k), Transform3D(Basis(Vector3.UP, c.rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + c.rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(0.95, c.rng.randf_range(1.2, 2.4), 0.95)), q))
	_spill(c, Vector3.ZERO, Vector2(8.8, 5.7), 16, "basalt", 0.5, 1.1)
	if c.restored:
		for k2: int in 5:
			var a2: float = TAU * k2 / 5.0 + c.variant
			AnvilOutskirts._scrub(c, x(Vector3(cos(a2) * 7.0, 0.3, sin(a2) * 5.0)), 1.6, 5, 0.6)
	c.box(0.0, 0.0, 14.6, 8.4, 3.0)
	c.box(0.0, 0.0, 17.4, 5.0, 1.4)
	c.box(0.0, 0.0, 8.0, 11.0, 2.0)


static func _lava_ridge(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	# Crust plates leaning on each other along a crack, the biggest in the middle.
	var n: int = 9
	for k: int in n:
		var f: float = (k + 0.5) / n
		var px: float = lerpf(-8.6, 8.6, f)
		var big: float = 0.55 + 0.75 * sin(f * PI)
		var mz: float = 0.7 * sin(f * 5.0 + c.variant * 2.0)
		for s: float in [-1.0, 1.0]:
			var tilt: float = c.rng.randf_range(38.0, 66.0) * (0.7 + 0.3 * big)
			var sc := Vector3(1.35 * big + 0.25, 1.0 + 0.5 * big, 1.9 * big)
			var up: float = 0.72 * sc.z * sin(deg_to_rad(tilt))
			b.add("basalt", AnvilLandKit.slab(k * 2 + (1 if s > 0.0 else 0) + c.variant), x(Vector3(px + c.rng.randf_range(-0.4, 0.4), up * 0.8 - 0.1, mz + s * 0.72 * sc.z * cos(deg_to_rad(tilt))), Vector3(s * tilt, c.rng.randf_range(-14, 14), c.rng.randf_range(-9, 9))) * Transform3D(Basis.from_scale(sc), Vector3.ZERO))
			# Flatter plates run out from its foot.
			if c.far and k % 2 == 0:
				continue
			var s2: float = c.rng.randf_range(0.7, 1.25) * (0.5 + 0.5 * big)
			b.add("basalt", AnvilLandKit.slab(k + 3), x(Vector3(px + c.rng.randf_range(-0.8, 0.8), 0.22, mz + s * (1.5 * big + 1.25)), Vector3(s * c.rng.randf_range(4, 17), c.rng.randf() * 360.0, c.rng.randf_range(-6, 6))) * Transform3D(Basis.from_scale(Vector3(s2, 0.9, s2)), Vector3.ZERO))
	_spill(c, Vector3.ZERO, Vector2(9.4, 3.4), 26, "basalt", 0.3, 0.95)
	b.add("slag", _heap(c, c.variant % 3), _sc(Vector3(0, -0.3, 0), Vector3(8.6, 1.3, 2.7)), 0.3, 0.0)
	if c.restored:
		AnvilOutskirts._scrub(c, x(Vector3(-4.5, 0.5, 1.8)), 2.2, 9, 0.55)
		AnvilOutskirts._scrub(c, x(Vector3(4.0, 0.5, -1.7)), 2.2, 9, 0.55)
	c.box(0.0, 0.0, 18.8, 5.2, 2.0)


static func _boulders(c: AnvilOutskirts.Ctx) -> void:
	var b: KitMesh.Builder = c.b
	for k: int in 5:
		var p: Vector2 = [Vector2(-0.6, -0.2), Vector2(1.5, 0.5), Vector2(-2.0, 0.9), Vector2(0.6, -1.5), Vector2(-0.6, 1.6)][k]
		var s: float = [3.3, 2.3, 1.9, 1.7, 1.2][k] * (1.0 if c.variant % 2 == 0 or k != 0 else 0.8)
		b.add("basalt", AnvilLandKit.boulder(k + c.variant * 2), _sc(Vector3(p.x, -0.1 * s, p.y), Vector3(s, s * c.rng.randf_range(0.75, 1.0), s * 0.9), c.rng.randf() * TAU))
	_spill(c, Vector3.ZERO, Vector2(3.7, 2.9), 12, "basalt", 0.25, 0.7)
	AnvilOutskirts._scrub(c, x(Vector3(-1.6, 0, 2.0)), 1.3, 6, 0.55)
	AnvilOutskirts._scrub(c, x(Vector3(2.4, 0, -0.9)), 1.1, 5, 0.55)
	c.box(-0.1, 0.0, 5.4, 4.2, 1.5)
