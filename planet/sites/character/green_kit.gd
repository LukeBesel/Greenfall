extends RefCounted
## Shared pieces for the green suburbs (Garden Row, Tank Hill, Lake Light): pitched-roof cottages
## and sheds, glasshouses, fruit trees, picket fences, hedges, water butts, a timber boardwalk on
## piles, and a scan for the nearest shore. All built into KitMesh.Builders with the kit's named
## surfaces, so KitMat gives them the base's state (rust and fade when broken, clean when restored).
## Plants come in three builders that a base shows or hides by state: dead (bare branches, dry
## weeds) while broken, green (leaves, crops) from repaired, bloom (blossom, fruit, flowers) when
## restored.

const Town := preload("res://planet/sites/character/town_look.gd")
const LAWN := "garden_lawn"
const STRAW := "garden_straw"
const TIMBER: String = "wood:#6b4c34"
const TIMBER_DARK: String = "wood:#4a3526"
const BRICK := "garden_brick"
const ROOF: String = "paint:#3f3a37"
const ROOF_TILE := "garden_roof"
const FRAME: String = "paint:#d9d4c6"
const PICKET: String = "wood:#cfc6b2"
const BUTT: String = "paint:#34483a"
const DEAD_HEDGE: String = "dead_hedge"  # what is left of a hedge: a brown thicket and bare twigs
const DEAD_TWIGS: String = "dead_twigs"
const POT: String = "paint:#a65a3a"
const BARK: String = "wood:#1f1812"

## Wall colours for a cottage row: brick, cream render, sage, rose render, pale blue-grey.
const WALLS: Array[String] = [BRICK, "paint:#d4c4a0", "paint:#8d9a78", "paint:#c49a84", "paint:#9aa4a8"]


static var _mats: Dictionary = {}


## The kit's leaf material toned down for gardens: a deep, natural green (the kit's is lime at
## noon), straw-dry while broken.
static func garden_leaves(state: String) -> Material:
	if _mats.has(state):
		return _mats[state]
	var m: StandardMaterial3D = (KitMat.leaves(state) as StandardMaterial3D).duplicate()
	m.albedo_color = Color(0.46, 0.6, 0.3) if state != "broken" else Color(0.42, 0.36, 0.22)  # dead hedges: dark twigs, not the desert's khaki
	m.uv1_scale = Vector3.ONE * 0.52
	m.roughness = 0.9
	_mats[state] = m
	return m


## Use metre-scale mapping on the assembled block so neighbouring walls
## and the triangular ends above them share the same brick courses.
static func finish(key: String, state: String) -> Material:
	var cache_key := key + ":" + state
	if not _mats.has(cache_key):
		var id := "sparse_grass"
		var scale_m := 0.22
		var tint := Color(0.66, 0.79, 0.72)
		match key:
			STRAW:
				id = "withered_grass"
				tint = Color(0.76, 0.67, 0.53)
			BRICK:
				id = "red_brick"
				scale_m = 0.38
				tint = Color(0.86, 0.77, 0.70)
			ROOF_TILE:
				id = "corrugated_iron"
				scale_m = 0.36
				tint = Color(0.75, 0.40, 0.27)
			DEAD_HEDGE:
				id = "dry_decay_leaves"
				scale_m = 0.7
				tint = Color(0.38, 0.43, 0.38)
		if state == "broken":
			tint = tint.darkened(0.21)
		_mats[cache_key] = AssetLib.pbr_material(id, scale_m, tint, true)
	return _mats[cache_key]


## Clipped hedges and beds stay opaque. The orchard shares the street trees' cutout atlas.
static func apply(mi: MeshInstance3D, state: String, powered: bool) -> void:
	KitMat.apply(mi, state, powered)
	var am: ArrayMesh = mi.mesh as ArrayMesh
	if am == null:
		return
	for i: int in am.get_surface_count():
		var key := am.surface_get_name(i)
		if key in [LAWN, STRAW, BRICK, ROOF_TILE, DEAD_HEDGE]:
			mi.set_surface_override_material(i, finish(key, state))
		elif key == DEAD_TWIGS:
			mi.set_surface_override_material(i, twig_material())
		elif key == "leaves":
			mi.set_surface_override_material(i, garden_leaves(state))
		elif key == "hedge_leaf":
			mi.set_surface_override_material(i, FloraKit.material())
		elif key == "foliage":
			mi.set_surface_override_material(i, FloraKit.material_near_fade())
	KitMat.open_up(mi)  # a bare tree's boughs and a fence stand on the way to him too


static func x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


## A plain box (12 triangles, no bevel) for the many small parts: pickets, planks, rails, rows.
static func plain_box() -> Array:
	return KitMesh._prim("green:plainbox", func() -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var faces: Array = [[Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
			[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
			[Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]
		for f: Array in faces:
			var nn: Vector3 = f[0]
			var u: Vector3 = f[1]
			var w: Vector3 = f[2]
			var base: int = v.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = (nn + u * q.x + w * q.y) * 0.5
				v.append(p)
				n.append(nn)
				c.append(Color(0.0, lerpf(0.55, 1.0, p.y + 0.5), 0.0))
				uv.append(Vector2(q.x * 0.5 + 0.5, q.y * 0.5 + 0.5))
			# wind so the face's front is along nn
			if u.cross(w).dot(nn) > 0.0:
				idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
			else:
				idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		return [v, n, c, uv, idx])


static func bx(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D) -> void:
	b.add(key, plain_box(), t * Transform3D(Basis().scaled(size), Vector3.ZERO))


## A box: bevelled (the kit's worn edges) when it is big enough to show them, else plain.
static func box(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D, bevel: float = -1.0, seg: int = 1) -> void:
	if bevel == 0.0 or minf(size.x, minf(size.y, size.z)) < 0.5 or size.length() < 2.5:
		bx(b, key, size, t)
	else:
		b.box(key, size, t, bevel, seg)


## Bearing (rad, atan2(z, x) in site metres) and distance of the nearest water from the centre,
## scanning out to r_max. {"a": bearing, "r": distance} or {} when there is none (the preview).
static func nearest_water(c: BaseCharacter, r_min: float = 30.0, r_max: float = 700.0, steps: int = 48) -> Dictionary:
	var best: Dictionary = {}
	for k: int in steps:
		var a: float = TAU * float(k) / steps
		var r: float = r_min
		while r <= r_max:
			if c.wet(cos(a) * r, sin(a) * r):
				if best.is_empty() or r < float(best["r"]):
					best = {"a": a, "r": r}
				break
			r += 8.0
	return best


## First wet distance along bearing a (step 1.5 m) between r0 and r1, or -1.
static func shore_r(c: BaseCharacter, a: float, r0: float, r1: float) -> float:
	var r: float = r0
	while r <= r1:
		if c.wet(cos(a) * r, sin(a) * r):
			return r
		r += 1.5
	return -1.0


## A small house: walls w (x) by d (z) by h, a 45-degree gable roof with the ridge along x, a door
## and two windows on the +z face, a chimney. t at the ground centre.
static func cottage(b: KitMesh.Builder, t: Transform3D, w: float, d: float, h: float, wall: String, roof: String = ROOF, chimney: bool = true) -> void:
	box(b, wall, Vector3(w, h, d), t * x(Vector3(0, h * 0.5, 0)), 0.05)
	box(b, "concrete", Vector3(w + 0.2, 0.3, d + 0.2), t * x(Vector3(0, 0.15, 0)), 0.04)
	# gable fill: a diamond whose lower half hides in the walls
	var s: float = d / sqrt(2.0)
	box(b, wall, Vector3(w - 0.04, s, s), t * x(Vector3(0, h, 0), Vector3(45, 0, 0)), 0.02)
	var sl: float = d * 0.5 * sqrt(2.0) + 0.45
	for sd: float in [-1.0, 1.0]:
		box(b, roof, Vector3(w + 0.5, 0.14, sl), t * x(Vector3(0, h + d * 0.25 + 0.08, sd * d * 0.25), Vector3(sd * 45.0, 0, 0)), 0.03)
	box(b, roof, Vector3(w + 0.55, 0.16, 0.22), t * x(Vector3(0, h + d * 0.5 + 0.12, 0)), 0.03)
	# front: door, windows with sills
	box(b, TIMBER_DARK, Vector3(0.95, 2.05, 0.08), t * x(Vector3(-w * 0.2, 1.05 + 0.3, d * 0.5 + 0.03)), 0.02)
	box(b, "concrete", Vector3(1.3, 0.18, 0.6), t * x(Vector3(-w * 0.2, 0.09, d * 0.5 + 0.3)), 0.03)
	for wx: float in [w * 0.22]:
		box(b, "glass", Vector3(1.1, 1.0, 0.06), t * x(Vector3(wx, 1.75, d * 0.5 + 0.02)), 0.01)
		box(b, FRAME, Vector3(1.25, 0.08, 0.16), t * x(Vector3(wx, 1.22, d * 0.5 + 0.06)), 0.01)
	box(b, "glass", Vector3(0.9, 0.9, 0.06), t * x(Vector3(0, 1.8, -d * 0.5 - 0.02)), 0.01)
	if chimney:
		box(b, BRICK, Vector3(0.55, 1.6, 0.55), t * x(Vector3(w * 0.32, h + d * 0.35 + 0.3, -d * 0.12)), 0.03)


## Timber shed w x d, mono-pitch roof falling to -z, door on +z. Height h at the front.
static func shed(b: KitMesh.Builder, t: Transform3D, w: float, d: float, h: float, wall: String = TIMBER, roof: String = ROOF) -> void:
	box(b, wall, Vector3(w, h, d), t * x(Vector3(0, h * 0.5, 0)), 0.03)
	box(b, roof, Vector3(w + 0.4, 0.1, d + 0.5), t * x(Vector3(0, h + 0.05, 0), Vector3(-10, 0, 0)), 0.02)
	box(b, TIMBER_DARK, Vector3(0.85, 1.85, 0.06), t * x(Vector3(w * 0.2, 0.95, d * 0.5 + 0.02)), 0.01)
	box(b, "glass", Vector3(0.7, 0.5, 0.05), t * x(Vector3(-w * 0.25, 1.4, d * 0.5 + 0.02)), 0.01)
	# vertical boards read as timber
	var n: int = int(w / 0.5)
	for k: int in n:
		box(b, TIMBER_DARK, Vector3(0.04, h - 0.1, 0.03), t * x(Vector3(-w * 0.5 + (k + 0.5) * w / n, h * 0.5, -d * 0.5 - 0.015)), 0.0)


## A glasshouse w (x) by d (z): low brick base, white frame, glass walls and a pitched glass roof,
## staging benches with pots inside. green: builder for the plants on the benches.
static func glasshouse(b: KitMesh.Builder, green: KitMesh.Builder, t: Transform3D, w: float, d: float, broken: bool) -> void:
	var h: float = 2.1
	box(b, BRICK, Vector3(w, 0.55, d), t * x(Vector3(0, 0.275, 0)), 0.03)
	var rise: float = d * 0.5 * tan(deg_to_rad(32.0))
	# frame: posts every ~1.2 m on the long sides, rafters, ridge
	var n: int = maxi(2, int(w / 1.2))
	for k: int in n + 1:
		var px: float = -w * 0.5 + w * float(k) / n
		for sd: float in [-1.0, 1.0]:
			b.rod(FRAME, t * Vector3(px, 0.55, sd * d * 0.5), t * Vector3(px, h, sd * d * 0.5), 0.035, 4)
			b.rod(FRAME, t * Vector3(px, h, sd * d * 0.5), t * Vector3(px, h + rise, 0), 0.03, 4)
	for sd: float in [-1.0, 1.0]:
		b.rod(FRAME, t * Vector3(-w * 0.5, h, sd * d * 0.5), t * Vector3(w * 0.5, h, sd * d * 0.5), 0.035, 4)
		b.rod(FRAME, t * Vector3(sd * w * 0.5, 0.55, -d * 0.5), t * Vector3(sd * w * 0.5, 0.55, d * 0.5), 0.03, 4)
		b.rod(FRAME, t * Vector3(sd * w * 0.5, h, -d * 0.5), t * Vector3(sd * w * 0.5, h, d * 0.5), 0.03, 4)
		b.rod(FRAME, t * Vector3(sd * w * 0.5, 0.55, -d * 0.25), t * Vector3(sd * w * 0.5, h + rise * 0.5, -d * 0.25), 0.03, 4)
		b.rod(FRAME, t * Vector3(sd * w * 0.5, 0.55, d * 0.25), t * Vector3(sd * w * 0.5, h + rise * 0.5, d * 0.25), 0.03, 4)
	b.rod(FRAME, t * Vector3(-w * 0.5, h + rise, 0), t * Vector3(w * 0.5, h + rise, 0), 0.04, 4)
	# glass: long walls in panes (a few gone when broken), ends, roof
	for k: int in n:
		var cx: float = -w * 0.5 + w * (k + 0.5) / n
		for sd: float in [-1.0, 1.0]:
			if broken and b.rng.randf() < 0.3:
				continue
			box(b, "glasshouse", Vector3(w / n - 0.06, h - 0.6, 0.02), t * x(Vector3(cx, 0.55 + (h - 0.55) * 0.5, sd * d * 0.5)), 0.0)
			if broken and b.rng.randf() < 0.3:
				continue
			var sl: float = d * 0.5 / cos(deg_to_rad(32.0))
			box(b, "glasshouse", Vector3(w / n - 0.06, 0.02, sl), t * x(Vector3(cx, h + rise * 0.5, sd * d * 0.25), Vector3(sd * 32.0, 0, 0)), 0.0)
	for sd: float in [-1.0, 1.0]:
		box(b, "glasshouse", Vector3(0.02, h - 0.55, d - 0.06), t * x(Vector3(sd * w * 0.5, 0.55 + (h - 0.55) * 0.5, 0)), 0.0)
	box(b, TIMBER_DARK, Vector3(0.05, 1.9, 0.8), t * x(Vector3(w * 0.5 + 0.03, 1.0, 0)), 0.01)
	# staging benches with pots; plants go in the green builder
	for sd: float in [-1.0, 1.0]:
		box(b, TIMBER, Vector3(w - 1.0, 0.06, 0.7), t * x(Vector3(0, 0.85, sd * (d * 0.5 - 0.55))), 0.01)
		var m: int = int((w - 1.2) / 0.5)
		for k: int in m:
			var p := Vector3(-w * 0.5 + 0.8 + k * 0.5, 0.88, sd * (d * 0.5 - 0.55))
			b.cyl(POT, 0.13, 0.2, t * x(p), 0.02, 6)
			if green:
				green.add("leaves", KitMesh.pebble(k % 4), t * x(p + Vector3(0, 0.2, 0)) * Transform3D(Basis().scaled(Vector3(0.2, 0.26, 0.2)), Vector3.ZERO), -1.0, 0.6)


## A fruit tree: trunk and bare branches into `wood` (always there), a canopy into `green`, blossom
## and fruit into `bloom`. s scales the tree (1 = about 4 m).
static func fruit_tree(wood: KitMesh.Builder, green: KitMesh.Builder, bloom: KitMesh.Builder, t: Transform3D, s: float = 1.0) -> void:
	var rng: RandomNumberGenerator = wood.rng
	var top := Vector3(0, 1.5 * s, 0)
	wood.rod(BARK, t * Vector3.ZERO, t * top, 0.13 * s, 6)
	var tips: Array[Vector3] = []
	var twigs: Array[Vector3] = []
	for k: int in 5:
		var a: float = TAU * k / 5.0 + rng.randf() * 0.6
		var tip: Vector3 = top + Vector3(cos(a) * 1.2 * s, rng.randf_range(0.9, 1.7) * s, sin(a) * 1.2 * s)
		wood.rod(BARK, t * top, t * tip, 0.06 * s, 5)
		var tw: Vector3 = tip + Vector3(cos(a + 0.8) * 0.5 * s, 0.5 * s, sin(a + 0.8) * 0.5 * s)
		wood.rod(BARK, t * tip, t * tw, 0.03 * s, 4)
		tips.append(tip)
		twigs.append(tw)
	if green:
		# Dark inner leaves, broad sprays at the forks and lighter, smaller shoots at
		# the ends. Keep the old four bushes' three size and eight phase/turn draws
		# so later trees and fruit still land in the same places after Continue.
		for k: int in tips.size():
			var phase := green.rng.randf()
			var turn := Basis(Vector3.UP, phase * TAU)
			var fork := turn.scaled(Vector3(1.34, 1.02, 1.34) * s)
			green.add("foliage", Town._crown(k % 4), t * Transform3D(fork, tips[k]), phase, 0.86)
			var shoot := turn.rotated(Vector3.UP, 1.75).scaled(Vector3(0.93, 0.76, 0.93) * s)
			green.add("foliage", Town._crown((k + 1) % 4), t * Transform3D(shoot, twigs[k]), 1.0 - phase, 0.42)
		for k: int in 3:
			var size := rng.randf_range(0.85, 1.05) * s
			var phase := green.rng.randf()
			var center := top.lerp(tips[k * 2], 0.36) + Vector3.UP * (0.82 + 0.15 * k) * s
			var spread := Basis(Vector3.UP, phase * TAU).scaled(Vector3(1.26, 1.12, 1.26) * size)
			green.add("foliage", Town._crown(k), t * Transform3D(spread, center), phase)
	if bloom:
		for k: int in 9:
			var tip2: Vector3 = tips[k % tips.size()]
			var o := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.8, 0.8)) * s
			var key: String = "paint:#f2c4cc" if k % 3 != 0 else "paint:#d0582c"
			bloom.add(key, KitMesh.pebble(k % 4), t * x(tip2 + o + Vector3(0, 0.15 * s, 0)) * Transform3D(Basis().scaled(Vector3.ONE * 0.12 * s), Vector3.ZERO), -1.0, 0.0)


## Picket fence from a to c (site metres, y = 0): posts, two rails, pickets every 0.16 m.
## gate: leave a gap of this width in the middle. pickets false: posts and rails only.
static func picket(b: KitMesh.Builder, a: Vector3, c: Vector3, h: float = 0.9, gate: float = 0.0, broken: bool = false, key: String = PICKET, pickets: bool = true) -> void:
	var l: float = a.distance_to(c)
	var dir: Vector3 = (c - a) / l
	var yaw: float = atan2(-dir.z, dir.x)
	var segs: Array[Vector2] = [Vector2(0, l)]
	if gate > 0.0:
		segs = [Vector2(0, l * 0.5 - gate * 0.5), Vector2(l * 0.5 + gate * 0.5, l)]
	for sg: Vector2 in segs:
		var p0: Vector3 = a + dir * sg.x
		var len: float = sg.y - sg.x
		if len < 0.3:
			continue
		var mid: Vector3 = p0 + dir * len * 0.5
		for ry: float in [0.3, h - 0.18]:
			if broken and b.rng.randf() < 0.3:
				continue
			box(b, key, Vector3(len, 0.07, 0.03), Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0, ry, 0)), 0.0)
		var np: int = int(len / 1.8) + 1
		for k: int in np + 1:
			var pp: Vector3 = p0 + dir * len * float(k) / np
			box(b, TIMBER_DARK, Vector3(0.09, h + 0.05, 0.09), Transform3D(Basis(Vector3.UP, yaw), pp + Vector3(0, (h + 0.05) * 0.5, 0)), 0.0)
		var nk: int = int(len / 0.2) if pickets else 0
		for k: int in nk:
			if broken and b.rng.randf() < 0.22:
				continue
			var q: Vector3 = p0 + dir * (k + 0.5) * len / nk
			var tilt: float = b.rng.randf_range(-14.0, 14.0) if broken else 0.0
			box(b, key, Vector3(0.07, h - 0.06, 0.02), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), deg_to_rad(tilt)), q + Vector3(0, (h - 0.06) * 0.5, 0.02)), 0.0)


## Keep a low, shaded interior in every season. The repaired garden
## adds wind-driven sprays over it, including shoots at pavement level.
static func hedge(b: KitMesh.Builder, green: KitMesh.Builder, a: Vector3, c: Vector3, h: float = 1.1, w: float = 0.8, dead: bool = false) -> void:
	var l := a.distance_to(c)
	if l < 0.5:
		return
	var dir := (c - a) / l
	var bs := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	var core := DEAD_HEDGE if dead else "leaves"
	bx(b, core, Vector3(l, h * (0.2 if dead else 0.46), w * (0.46 if dead else 0.58)), Transform3D(bs, (a + c) * 0.5 + Vector3.UP * h * (0.1 if dead else 0.23)))
	if dead:
		_dead_twigs(b, a, dir, bs, l, h, w)
	# Preserve the two original seed draws per group and leave the green
	# builder's random stream alone so trees stay put across save versions.
	var n := int(l / 2.5)
	for k in n:
		var phase := b.rng.randf()
		var seed_value := b.rng.randf()
		var p := a + dir * (k + 0.5) * l / n
		var size := Vector3(l / n * 0.64, h * (0.4 if dead else 0.66), w * (0.5 if dead else 0.58))
		b.add(core, KitMesh.pebble(k % 4), Transform3D(bs * Basis.from_scale(size), p + Vector3.UP * h * (0.1 if dead else 0.22)), seed_value)
		var count := ceili(l / n / 0.56)
		for j in count:
			var along := (k + (j + 0.5) / count) * l / n
			var turn := phase * TAU + j * 2.4
			var tip := a + dir * along + Vector3.UP * h * (0.57 + 0.12 * sin(turn))
			var fork := bs * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(w, h * 0.66, w))
			green.add("hedge_leaf", Town._crown(j % 4), Transform3D(fork, tip), phase, 0.95)
			for side: float in [-1.0, 1.0]:
				var foot := a + dir * along + bs.z * w * side * (0.39 + 0.07 * cos(turn))
				var reach := 0.67 + 0.14 * sin(turn + side)
				var tuft := bs * Basis(Vector3.UP, 0.35 * sin(turn)) * Basis.from_scale(Vector3(0.86, reach, 0.47))
				green.add("hedge_leaf", _verge(), Transform3D(tuft, foot), seed_value)


## Bare stems standing out of a dead hedge: crossed cards of twigs. Their own random stream, and the
## builder's put back: the hedge's draws stay as they were.
static func _dead_twigs(b: KitMesh.Builder, a: Vector3, dir: Vector3, bs: Basis, l: float, h: float, w: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a.snapped(Vector3.ONE * 0.01))
	var n := ceili(l / 0.42)
	for i: int in n:
		for row: float in [-0.2, 0.2]:
			var foot := a + dir * (i + rng.randf()) * l / n + bs.z * w * row
			var tall := h * rng.randf_range(0.72, 1.0)
			var turn := rng.randf_range(-0.7, 0.7) + (PI if rng.randf() < 0.5 else 0.0)
			b.add(DEAD_TWIGS, _twig_card(), Transform3D(bs * Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(rng.randf_range(0.8, 1.15), tall, 1.0)), foot), 0.5)
	for i: int in int(l / 0.8):  # across the hedge, so it has a depth from the end
		var at := a + dir * (i + 0.5) * 0.8
		b.add(DEAD_TWIGS, _twig_card(), Transform3D(bs * Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(w, h * rng.randf_range(0.7, 0.95), 1.0)), at), 0.5)


static func _twig_card() -> Array:
	return KitMesh._prim("green:twigcard", func() -> Array:
		var v := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uv := PackedVector2Array()
		for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			v.append(Vector3(q.x - 0.5, q.y, 0.0))
			normals.append(Vector3(0.0, 0.6, 0.8))
			colors.append(Color(0.0, 1.0, 0.0))
			uv.append(Vector2(q.x, 1.0 - q.y))
		return [v, normals, colors, uv, PackedInt32Array([0, 1, 2, 0, 2, 3])])


static func twig_material() -> StandardMaterial3D:
	if not _mats.has(DEAD_TWIGS):
		var m := StandardMaterial3D.new()
		m.albedo_texture = preload("res://art/flora/dead_twigs.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.33
		m.albedo_color = Color(0.5, 0.48, 0.45)
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.95
		_mats[DEAD_TWIGS] = m
	return _mats[DEAD_TWIGS]


## The leaf spray tile has a cutout silhouette. Root it slightly inside
## the soil and bend the tips outwards to hide the straight lawn seam.
static func _verge() -> Array:
	return KitMesh._prim("garden_verge", func() -> Array:
		var v := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uv := PackedVector2Array()
		for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			v.append(Vector3(q.x - 0.5, q.y - 0.055, (q.x - 0.5) * q.y))
			normals.append(Vector3(q.x - 0.5, 1.0, 0.0).normalized())
			colors.append(Color(0.035 * q.y, lerpf(0.32, 0.88, q.y), 0.5, 0.5))
			uv.append(Vector2(1.012 + q.x * 0.976, 0.988 - q.y * 0.976) * 0.25)
		return [v, normals, colors, uv, PackedInt32Array([0, 1, 2, 0, 2, 3])])


## Water butt (rain barrel) with a lid and a tap.
static func water_butt(b: KitMesh.Builder, t: Transform3D) -> void:
	b.cyl(BUTT, 0.38, 1.05, t, 0.04, 10)
	b.cyl(BUTT, 0.41, 0.06, t * x(Vector3(0, 1.05, 0)), 0.02, 10)
	box(b, "steel", Vector3(0.06, 0.06, 0.16), t * x(Vector3(0, 0.25, 0.42)), 0.0)
	box(b, "concrete", Vector3(0.9, 0.2, 0.9), t * x(Vector3(0, -0.1, 0)), 0.03)


## A raised bed (timber edge, soil) w x d with crop rows along x into `green`, dry weeds into `dead`.
static func bed(b: KitMesh.Builder, green: KitMesh.Builder, dead: KitMesh.Builder, bloom: KitMesh.Builder, t: Transform3D, w: float, d: float, crop: int) -> void:
	bx(b, TIMBER, Vector3(w, 0.26, d), t * x(Vector3(0, 0.13, 0)))
	box(b, "dirt", Vector3(w - 0.16, 0.06, d - 0.16), t * x(Vector3(0, 0.26, 0)), 0.01)
	var rows: int = maxi(2, int(d / 0.75))
	var rng: RandomNumberGenerator = b.rng
	for r: int in rows:
		var z: float = -d * 0.5 + (r + 0.5) * d / rows
		if green:
			match crop % 4:
				0:  # cabbages: round heads in a row
					var n: int = int(w / 0.55)
					for k: int in n:
						bx(green, "leaves", Vector3(0.36, 0.28, 0.36), t * x(Vector3(-w * 0.5 + (k + 0.5) * w / n, 0.4, z), Vector3(0, 45.0 + k * 17.0, 0)))
				1:  # a hedge-like row (beans, potatoes)
					box(green, "leaves", Vector3(w - 0.4, 0.38, 0.36), t * x(Vector3(0, 0.45, z)), 0.15, 1)
				2:  # canes with runner beans
					for k: int in int(w / 0.9):
						var px: float = -w * 0.5 + 0.45 + k * 0.9
						b.rod(TIMBER_DARK, t * Vector3(px, 0.26, z - 0.12), t * Vector3(px, 1.9, z), 0.015, 3)
						b.rod(TIMBER_DARK, t * Vector3(px, 0.26, z + 0.12), t * Vector3(px, 1.9, z), 0.015, 3)
					box(green, "leaves", Vector3(w - 0.4, 1.1, 0.3), t * x(Vector3(0, 1.0, z)), 0.12, 1)
				_:  # low leafy row with flowers when restored
					box(green, "leaves", Vector3(w - 0.4, 0.22, 0.42), t * x(Vector3(0, 0.36, z)), 0.1, 1)
					if bloom:
						for k: int in int(w / 0.5):
							var fk: String = ["paint:flower_a", "paint:flower_b", "paint:yellow"][(k + r) % 3]
							bloom.add(fk, KitMesh.pebble(k % 4), t * x(Vector3(-w * 0.5 + 0.3 + k * 0.5, 0.5, z + rng.randf_range(-0.12, 0.12))) * Transform3D(Basis().scaled(Vector3.ONE * 0.08), Vector3.ZERO), -1.0, 0.0)
		if dead and rng.randf() < 0.7:
			box(dead, "paint:#6d5a3a", Vector3(w * rng.randf_range(0.3, 0.8), 0.14, 0.3), t * x(Vector3(rng.randf_range(-0.5, 0.5), 0.33, z), Vector3(0, rng.randf_range(-6, 6), 0)), 0.06, 1)


## Timber boardwalk along the polyline pts (site metres, y = deck height): planks w wide on piles
## that go down to y = pile_y, a rail on the `rail_side` (+1 right of travel, -1 left, 0 none).
static func boardwalk(b: KitMesh.Builder, pts: PackedVector3Array, w: float, pile_y: float, rail_side: float, broken: bool) -> void:
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var l: float = Vector2(c.x - a.x, c.z - a.z).length()
		if l < 0.1:
			continue
		var dir: Vector3 = (c - a).normalized()
		var yaw: float = atan2(-dir.z, dir.x)
		var bs := Basis(Vector3.UP, yaw)
		var side: Vector3 = Vector3(-dir.z, 0, dir.x)
		# deck planks across the walk
		var np: int = int(l / 0.32)
		for k: int in np:
			if broken and b.rng.randf() < 0.06:
				continue
			var p: Vector3 = a + (c - a) * (k + 0.5) / np
			box(b, TIMBER if k % 3 else TIMBER_DARK, Vector3(0.28, 0.08, w), Transform3D(bs, p + Vector3(0, -0.04, 0)), 0.0)
		# bearers and piles
		for sd: float in [-0.45, 0.45]:
			box(b, TIMBER_DARK, Vector3(l + 0.2, 0.22, 0.16), Transform3D(bs, (a + c) * 0.5 + side * sd * w + Vector3(0, -0.2, 0)), 0.0)
		var nk: int = maxi(1, int(l / 3.0))
		for k: int in nk + 1:
			var p2: Vector3 = a + (c - a) * float(k) / nk
			for sd: float in [-0.5, 0.5]:
				var pp: Vector3 = p2 + side * sd * w
				var ptop: float = pp.y + (1.1 if rail_side * sd > 0.0 else -0.1)
				bx(b, TIMBER_DARK, Vector3(0.24, ptop - pile_y, 0.24), x(Vector3(pp.x, (ptop + pile_y) * 0.5, pp.z), Vector3(0, yaw * 57.3, 0)))
		if rail_side != 0.0:
			var ra: Vector3 = a + side * rail_side * w * 0.5
			var rc: Vector3 = c + side * rail_side * w * 0.5
			if not (broken and b.rng.randf() < 0.3):
				b.rod("paint:rail", ra + Vector3(0, 1.0, 0), rc + Vector3(0, 1.0, 0), 0.035, 6)
			b.rod("paint:rail", ra + Vector3(0, 0.55, 0), rc + Vector3(0, 0.55, 0), 0.025, 6)


## A mooring post (dolphin): a cluster of three timber piles bound with a steel band, from y0 up.
static func dolphin(b: KitMesh.Builder, p: Vector3, y0: float, top: float) -> void:
	for k: int in 3:
		var a: float = TAU * k / 3.0
		var q: Vector3 = p + Vector3(cos(a) * 0.22, 0, sin(a) * 0.22)
		b.rod(TIMBER_DARK, Vector3(q.x, y0, q.z), Vector3(q.x, top - k * 0.15, q.z), 0.16, 6)
	b.cyl("rusty", 0.42, 0.18, x(Vector3(p.x, top - 0.7, p.z)), 0.02, 10)


## A small rowing boat (length along local z), hull in `paint`, thwarts in timber.
static func boat(b: KitMesh.Builder, t: Transform3D, l: float, paint: String) -> void:
	var p := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.45, 0.05, 1), Vector3(0.62, 0.45, 1), Vector3(0.66, 0.55, 0), Vector3(0, 0.55, 0)])
	var hull: Array = KitMesh.lathe(p, 10)
	b.add(paint, hull, t * Transform3D(Basis().scaled(Vector3(1.0, 1.0, l / 1.32)), Vector3.ZERO))
	box(b, "paint:#2c2a28", Vector3(0.95, 0.08, l * 0.7), t * x(Vector3(0, 0.42, 0)), 0.02)
	for z: float in [-l * 0.18, l * 0.15]:
		box(b, TIMBER, Vector3(1.05, 0.06, 0.22), t * x(Vector3(0, 0.5, z)), 0.01)


## Lights from a builder's lamp requests as warm OmniLights under parent (hidden until shown).
static func lamps(parent: Node3D, b: KitMesh.Builder, xf: Transform3D, max_n: int = 6) -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for d: Dictionary in b.lights:
		if out.size() >= max_n:
			break
		var l := OmniLight3D.new()
		l.position = xf * (d["pos"] as Vector3)
		l.light_color = KitMat.GLOW["warm"]
		l.omni_range = 9.0
		l.light_energy = 1.4
		l.shadow_enabled = false
		l.visible = false
		parent.add_child(l)
		out.append(l)
	return out


## A plain ladder up local +y on t: two rails and a rung every 0.35 m (cheap: rods and plain boxes).
static func ladder(b: KitMesh.Builder, t: Transform3D, height: float, key: String = "paint:rail") -> void:
	for sx: float in [-0.22, 0.22]:
		b.rod(key, t * Vector3(sx, 0, 0), t * Vector3(sx, height + 0.9, 0), 0.03, 4)
	var n: int = int(height / 0.35)
	for k: int in n:
		bx(b, key, Vector3(0.44, 0.03, 0.03), t * x(Vector3(0, 0.3 + k * 0.35, 0)))
