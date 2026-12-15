extends BaseLook
## Shared pieces for the town bases (Landing Yard, Fairground, Bus Depot, Signal Heights), in the
## art kit's one material language. Every piece is added to a Batch: one KitMesh.Builder per
## level group, so a whole feature is a handful of draw calls, and set_state() only swaps
## materials and shows or hides groups (no rebuild, no per-frame script).
##   "all"    every level (structure, bare trunks, planter boxes)
##   "broken" level 1 only (torn awnings and bunting, dead stalks)
##   "alive"  level 2+ (tree crowns, green planters, whole awnings and bunting, goods)
##   "bloom"  level 4+ (flowers, fruit, the second bunting line)
##   "ivy"    every level, always drawn green (ivy thrives on the ruins)

const GROUPS: Dictionary = {"all": [1, 5, ""], "broken": [1, 1, ""], "alive": [2, 5, ""], "bloom": [4, 5, ""], "ivy": [1, 5, "restored"]}

## The town's few colours: brick, cast iron, timber, four faded fabric stripes, fruit and flowers.
const PALETTE: Dictionary = {
	"iron": "#2d3a34", "bark": "#4a3a2c", "wood": "#7b5d40", "brick": "#874632", "stone": "#9d9484",
	"awn_red": "#a8432e", "awn_cream": "#e4d6b4", "awn_teal": "#2f6b6e", "awn_ochre": "#c4913a", "awn_green": "#4f6b3a",
	"fruit_a": "#c4562a", "fruit_b": "#d8ac3a", "fruit_c": "#6f8e38", "flower_a": "#d0566e", "flower_b": "#efe2c2",
	"flower_c": "#e0a23a", "clock": "#ebe2c9", "dome": "#52765f", "main": "cream", "accent": "#2f6b6e", "pole": "#2d3a34",
	"moss": "#3d5a2a", "olive": "#5c7a3a", "straw": "#b58439", "russet": "#874829",
	"earth": "#463b2d", "brass": "#b6884e",
}
const BUNTING: PackedStringArray = ["paint:awn_red", "paint:awn_cream", "paint:awn_teal", "paint:awn_ochre"]
enum Habit { UPRIGHT, PEAR, SWEPT }
enum Wood { TRUNK, BOUGH, TIP, ELBOW, TWIG }
const ELBOW := Vector3(1.65, 0.52, 0.0)
const BLOSSOM := 7

## [MeshInstance3D, lo, hi, fixed state, index of the foliage surface]
var _parts: Array = []
var _staged: Array = []  # [todo-qa] [CollisionShape3D, from level, to level]: solids of one group only


class Batch:
	extends RefCounted
	var builders: Dictionary = {}
	var seed_: int = 1

	func _init(s: int) -> void:
		seed_ = s

	func g(group: String) -> KitMesh.Builder:
		if not builders.has(group):
			builders[group] = KitMesh.Builder.new(seed_ + builders.size() * 31, PALETTE)
		return builders[group]


func set_state(_c: BaseCharacter, state: String, level: int) -> void:
	for sd: Array in _staged:
		if is_instance_valid(sd[0]):
			(sd[0] as CollisionShape3D).set_deferred("disabled", level < int(sd[1]) or level > int(sd[2]))
	for p: Array in _parts:
		var mi: MeshInstance3D = p[0]
		if not is_instance_valid(mi):
			continue
		mi.visible = level >= int(p[1]) and level <= int(p[2])
		var fixed: String = p[3]
		KitMat.apply(mi, fixed if fixed != "" else state, level >= 2)
		if p[4] >= 0:
			mi.set_surface_override_material(p[4], FloraKit.material())


## [todo-qa] A solid box that stands only while its group (GROUPS) is shown.
func staged(c: BaseCharacter, group: String, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var gd: Array = GROUPS.get(group, [1, 5, ""])
	var cs: CollisionShape3D = c.staged_solid(at, size, yaw)
	cs.disabled = c.level < int(gd[0]) or c.level > int(gd[1])
	_staged.append([cs, gd[0], gd[1]])


## Commits a batch's groups under c.
func flush(c: BaseCharacter, bt: Batch, label: String = "") -> void:
	for gname: String in bt.builders:
		var b: KitMesh.Builder = bt.builders[gname]
		if b.tri_count() == 0:
			continue
		var gd: Array = GROUPS.get(gname, [1, 5, ""])
		var mi: MeshInstance3D = c.add_kit(b, Transform3D.IDENTITY, gd[2] if str(gd[2]) != "" else "")
		mi.name = "%s_%s" % [label, gname] if label != "" else gname
		var leaves := (mi.mesh as ArrayMesh).surface_find_by_name("leaves" if gname == "alive" else "foliage")
		if leaves >= 0:
			mi.set_surface_override_material(leaves, FloraKit.material())
		_parts.append([mi, gd[0], gd[1], gd[2], leaves])
	bt.builders.clear()


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _yaw(y: float) -> Basis:
	return Basis(Vector3.UP, y)


# --- Pieces ------------------------------------------------------------------------------------

## The same atlas as the canopy has bark in tile 6. Supply stationary wood
## weights and unwrap the lathe around that strip. A trunk on the kit's
## paint surface picked up the lantern posts' exposed metal and rust.
static func _bark(kind: int) -> Array:
	return KitMesh._prim("avenue_bark:%d" % kind, func() -> Array:
		var profile := PackedVector3Array([Vector3.RIGHT, Vector3(0.58 if kind == Wood.BOUGH else 0.0, 1, 0)])
		var sides := 5
		if kind == Wood.TRUNK:
			sides = 8
			profile = PackedVector3Array([Vector3.ZERO, Vector3(0.27, 0, 0), Vector3(0.18, 0.056, 0),
				Vector3(0.146, 0.21, 0), Vector3(0.13, 0.42, 0), Vector3(0.14, 0.5, 0),
				Vector3(0.09, 0.62, 0), Vector3(0, 0.64, 0)])
		elif kind == Wood.ELBOW:
			sides = 3
			profile = PackedVector3Array([Vector3.RIGHT, Vector3(0.56, ELBOW.y, 0), Vector3.UP])
		elif kind == Wood.TWIG:
			sides = 3
		var shape := KitMesh.lathe(profile, sides).duplicate()
		var verts: PackedVector3Array = shape[0]
		var col: PackedColorArray = shape[2]
		var uv: PackedVector2Array = shape[3]
		for i: int in verts.size():
			var p := verts[i]
			var radius := maxf(0.05, Vector2(p.x, p.z).length())
			var s := uv[i].x / (TAU * radius)
			var h := p.y
			if kind == Wood.TRUNK:
				# Fluted roots and a gentle crook. Keep the offsets smaller than
				# the stem radius so every branch still starts inside the trunk.
				var flare := 1.0 + 0.21 * cos(s * TAU * 3.0) * (1.0 - smoothstep(0.0, 0.18, h))
				verts[i] = Vector3(p.x * flare + 0.061 * sin(h * 10.0), h, p.z * flare - 0.036 * sin(h * 14.0))
				# Mirror the bark strip at actual rings. One pass up a 5 m
				# trunk stretched its fine furrows into long vertical stripes.
				s += sin(h * 12.0) * 0.05
				h = 1.0 - absf(fposmod(h / 0.21, 2.0) - 1.0)
			elif kind == Wood.ELBOW and is_equal_approx(h, ELBOW.y):
				verts[i].x += ELBOW.x
			uv[i] = Vector2(0.593 + s * 0.064, 0.49 - 0.225 * h)
			col[i] = Color(0.0, col[i].g * (0.93 + 0.07 * sin(s * TAU * 3.0)), 0.5, 0.0)
		shape[0] = verts
		shape[2] = col
		shape[3] = uv
		return shape)


## Use the same bend for the bark and the twig that grows out of it.
static func _limb(b: KitMesh.Builder, a: Vector3, tip: Vector3, radius: float, kind: int, sd: float = -1.0) -> Vector3:
	var d := tip - a
	var xf := KitMesh.look_y(a, d).scaled_local(Vector3(radius, d.length(), radius))
	b.add("foliage", _bark(kind), xf, sd, 0.43)
	return xf * ELBOW if kind == Wood.ELBOW else tip


## A pair of spreading fern fronds from tile 4, rooted at y = 0.
static func _fronds() -> Array:
	return KitMesh._prim("avenue_fronds", func() -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var col := PackedColorArray()
		var uv := PackedVector2Array()
		for sign_: float in [-1.0, 1.0]:
			var axis := Vector3(0.4 * sign_, 0.84 + 0.16 * sign_, 0.72)
			var across := Vector3(0.73, 0.0, -0.4 * sign_)
			for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				v.append(axis * q.y + across * (q.x - 0.5))
				n.append((Vector3.UP + Vector3(0.38 * sign_, 0, -0.44)).normalized())
				col.append(Color(0.015 * q.y, 0.26 + 0.61 * q.y, 0.5, 0.5))
				uv.append(Vector2(0.005 + q.x * 0.24, 0.495 - q.y * 0.24))
		return [v, n, col, uv, PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])])


## A few wind-bent sprays cling to the shelter side of a crown. They are
## part of the existing trunk surface, under the full canopy after repair.
static func _spray(b: KitMesh.Builder, t: Transform3D, tip: Vector3, stem: Vector3, lift: float, green: bool) -> void:
	var size := 0.78 + 0.10 * sin(tip.x * 3.0 + tip.z * 2.0)
	var xf := KitMesh.look_y(tip - stem * 0.18, stem + Vector3.UP * lift)
	# Shorter pear trees branch over the footpath. Reserve two metres even
	# when a drooping outer card points straight down in a gust.
	size = minf(size, (xf.origin.y - 2.08) / 1.58)
	if size <= 0.12:
		return
	xf.basis *= _yaw(2.8 * sin(tip.y * 1.35 + tip.x - tip.z * 2.1))
	xf = xf.scaled_local(Vector3(size, size * 0.91, size))
	b.add("foliage", _crown(5 if green else 6), t * xf, 0.44 + lift, 1.0)


## Each branch ends in a loose spray of atlas leaves, as on the town's
## naturally regrown street trees. Offset the planes, arch them outwards
## and puff the normals so there are no hard planes of shade under a crown.
static func _crown(variant: int) -> Array:
	return KitMesh._prim("street_crown:%d" % variant, func() -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var col := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var sparse := variant == 5 or variant == 6
		for j: int in (6 if variant == 4 else (3 if sparse else 4)):
			var a := j * (1.72 if sparse else 2.39996) + variant * 1.49
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3.UP.cross(out)
			var center := out * 0.31 + Vector3.UP * (0.26 + 0.2 * sin(a * 2.31))
			var rise := (Vector3.UP + out * (0.72 + 0.82 * cos(a))).normalized()
			var tile := Vector2(3, 0) if (variant + j) % 3 == 0 else Vector2.ZERO
			var width := 1.26
			var height := 1.42
			var shade := 0.48
			if variant == BLOSSOM and j != 2:
				tile = Vector2(2, 3)  # pale blossom among whole sprays of green
			elif sparse:
				# A dark inner cluster against the bough, a brighter side spray,
				# then a fine birch tip with daylight between its leaves. The
				# birch tile's twig starts at the bottom, the others at centre.
				var oak := 0 if variant == 5 else 1
				tile = Vector2(1, 0) if j == 2 else Vector2(0 if j == oak else 3, 0)
				var pitch := 1.13 if j == 0 else (1.87 if j == 1 else 0.69)
				rise = (out + Vector3.UP * pitch).normalized()
				center = rise * (0.62 if j == 2 else 0.11) + Vector3.UP * (j * 0.08)
				width = 1.21 + 0.09 * j
				height = 1.32
				shade = 0.32 + 0.22 * j
			elif variant == 4:
				# Tall shoots among lower, outward-arching sprays on the boxes.
				var reach := 0.56 + 0.42 * sin(a * 1.7)
				rise = (Vector3.UP * (1.16 - reach) + out * reach).normalized()
				center = rise * 0.46 + out * 0.18 - Vector3.UP * 0.05
				height = 1.28 + 0.35 * cos(a * 2.3)
				shade = 0.57 - 0.32 * reach
			for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var p := center + side * (q.x - 0.5) * width + rise * (q.y - 0.5) * height
				if sparse or variant == 4:
					# Curl the two outside corners away from the diagonal so
					# the branch never reads as a thin strip viewed edge on.
					var roll := absf(q.x - q.y) - (0.5 if sparse and j == 2 else 0.0)
					p += side.cross(rise) * (0.31 * roll)
				v.append(p)
				n.append((p + Vector3.UP * 0.49 + out * 0.5).normalized())
				var sway := (0.028 if sparse or variant == 4 else 0.11) * q.y
				col.append(Color(sway, lerpf(shade, 0.96, q.y * (0.35 if sparse else 1.0)), 0.5, 0.5))
				uv.append((tile + Vector2(0.012 + q.x * 0.976, 0.988 - q.y * 0.976)) * 0.25)
			for i: int in [0, 1, 2, 0, 2, 3]:
				idx.append(j * 4 + i)
		return [v, n, col, uv, idx])


## Planters and baskets share the live canopy's single atlas surface.
static func _shrub(b: KitMesh.Builder, t: Transform3D, r: float) -> void:
	var xf := Transform3D(_yaw(b.rng.randf() * TAU).scaled(Vector3(1.23, 1.04, 1.23) * r), Vector3.UP * r * 0.52)
	b.add("leaves", _crown(4), t * xf, -1.0, 0.87)


## A street tree in an iron grate, with a full leafy crown from level 2.
func tree(c: BaseCharacter, bt: Batch, p: Vector2, h: float = 7.0) -> void:
	var b: KitMesh.Builder = bt.g("all")
	var t := Transform3D(_yaw(c.rng.randf() * TAU), Vector3(p.x, 0, p.y))
	# The grate's continuous folded lip and radial slats share one surface.
	var rim := PackedVector3Array([Vector3(0.75, 0, 0), Vector3(0.75, 0.04, 0), Vector3(0.73, 0.06, 1), Vector3(0.66, 0.06, 1), Vector3(0.65, 0.04, 0), Vector3(0.65, 0, 0)])
	var square := t * Transform3D(_yaw(PI * 0.25).scaled(Vector3(sqrt(2.0), 1, sqrt(2.0))), Vector3.ZERO)
	b.add("dark_steel", KitMesh.lathe(rim, 4), square)
	b.add("paint:earth", KitMesh.lathe(PackedVector3Array([Vector3(0.66, 0.04, 0), Vector3(0, 0.04, 0)]), 4), square)
	for k: int in 4:
		var xf := t * Transform3D(_yaw(PI * 0.5 * k), Vector3.ZERO)
		for sign_: float in [-1.0, 1.0]:
			b.rod("dark_steel", xf * Vector3(sign_ * 0.23, 0.04, 0.66), xf * Vector3(sign_ * 0.116, 0.04, 0.28), 0.027, 4)
	# Mix narrow upright trees, old spreading pears and a few swept
	# crowns. Pick the habit by position without advancing the layout RNG.
	var habit := posmod(roundi(p.x + p.y * 2.13), 3)
	var upright := habit == Habit.UPRIGHT
	var pear := habit == Habit.PEAR
	var spread := 0.62 if upright else (1.13 if pear else 0.94)
	var rise := 1.24 if upright else (0.74 if pear else 1.0)
	var growth := Vector3(spread, rise, spread)
	var wind := sin(p.x * 0.51 + p.y * 1.16)
	var sweep := Vector3(0.88, 0, 0.31) if habit == Habit.SWEPT else Vector3.ZERO
	var axis := Vector3(0.044 * wind, 1, 0.026 * cos(p.y)) + sweep * 0.105
	var trunk_h := h * (1.12 if upright else (0.9 if pear else 1.0))
	b.add("foliage", _bark(Wood.TRUNK), t * Transform3D(Basis(Vector3.RIGHT, axis * trunk_h, Vector3.BACK), Vector3.ZERO))
	# Fronds rooted in the damp side of the grate. Six atlas quads in place
	# of 108 triangles of moss stones pay for the crook and branch forks.
	for i: int in 3:
		var a: float = 1.9 + i * 1.13
		var base := Vector3(cos(a), 0, sin(a)) * 0.29 + Vector3.UP * 0.04
		var skirt := _yaw(PI * 0.5 - a).scaled_local(Vector3(0.27, 0.22 + i * 0.071, 0.23))
		b.add("foliage", _fronds(), t * Transform3D(skirt, base), 0.42 + i * 0.19)
	var tips: Array[Vector3] = []
	var nb: int = 5
	for k: int in nb:
		var a: float = TAU * k / nb + c.rng.randf_range(-0.3, 0.3)
		var y0: float = trunk_h * c.rng.randf_range(0.42, 0.6)
		var dir := Vector3(cos(a) + wind * 0.18, c.rng.randf_range(0.54, 1.76), sin(a)).normalized() * growth + sweep * 0.29
		var l: float = h * c.rng.randf_range(0.3, 0.42)
		var p0 := axis * y0
		var p1: Vector3 = p0 + dir * l
		var side := Vector3(-dir.z, 0, dir.x)
		var bend: float = sin(a * 3.1 + p.x * 0.53 + p.y)
		var fork := p0.lerp(p1, 0.54 + 0.07 * bend) + l * (side * bend * 0.31 - Vector3.UP * (0.1 + 0.06 * bend))
		if pear:
			fork.y += 0.17 * l
		_limb(b, t * p0, t * fork, 0.103, Wood.BOUGH)
		_limb(b, t * fork, t * p1, 0.064, Wood.TIP, 0.27)
		if k % 2 == 0:
			_spray(b, t, fork, (fork - p0).normalized(), 0.14 * bend, true)
		if bend > -0.3:
			_spray(b, t, p1, (p1 - fork).normalized(), 0.17 * wind, true)
		for j: int in 2:
			var a2: float = a + (0.87 if j == 0 else -0.58) + 0.29 * bend
			var d2 := Vector3(cos(a2), c.rng.randf_range(0.51, 1.65), sin(a2)).normalized() * growth + sweep * 0.34
			var q0 := fork.lerp(p1, 0.29 * j)
			var q1: Vector3 = q0 + d2 * l * (0.56 + 0.14 * bend)
			var twig := _limb(b, t * q0, t * q1, 0.051, Wood.ELBOW)
			var spur := t.basis * (dir + Vector3.UP * bend + side * 0.54) * 0.39
			_limb(b, twig, twig + spur, 0.021, Wood.TWIG, 0.63)
			if bend > -0.42 or j == 1:
				_spray(b, t, q1, d2.normalized(), 0.27 * bend, j == 0 or bend > 0.53)
			tips.append(q1)
		tips.append(p1)
	# Follow the new forks, with blossom concentrated at the outer tips.
	var g: KitMesh.Builder = bt.g("alive")
	var shape := Vector3(0.72, 1.08, 0.72) if upright else Vector3(1.0, 0.8, 1.0)
	for k: int in tips.size():
		var q: Vector3 = tips[k]
		for j: int in 2:
			var o := Vector3(c.rng.randf_range(-0.46, 0.46), c.rng.randf_range(-0.47, 0.08), c.rng.randf_range(-0.46, 0.46))
			var variant := c.rng.randi() % 4
			if pear and j == 1 and k % 3 != 2:
				variant = BLOSSOM
			var turn := _yaw(c.rng.randf() * TAU).scaled(shape * c.rng.randf_range(0.95, 1.3))
			g.add("leaves", _crown(variant), t * Transform3D(turn, q + o * shape), -1.0, 0.5)
	for j: int in 4:
		var a: float = TAU * j / 4.0
		var center := axis * (trunk_h * 0.74) + sweep * 0.38
		center += Vector3(cos(a) * 0.8, (j % 2) * 0.5, sin(a) * 0.8) * growth
		g.add("leaves", _crown(j), t * Transform3D(_yaw(a).scaled(shape * 1.32), center), -1.0, 0.5)
	c.solid(Vector3(p.x, 0, p.y), Vector3(0.6, 3.0, 0.6))


## Five cupped petals, visible from both the path and the raised camera.
static func _petals() -> Array:
	return KitMesh._prim("avenue_petals", func() -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var col := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for face: float in [1.0, -1.0]:
			var center := v.size()
			v.append(Vector3.ZERO)
			n.append(Vector3.UP * face)
			for j: int in 5:
				var a := TAU * j / 5.0
				var axis := Vector3(cos(a), 0, sin(a))
				var side := Vector3.UP.cross(axis) * 0.029 * face
				var mid := axis * 0.044 + Vector3.UP * 0.007
				var tip := axis * 0.074 + Vector3.UP * (0.024 + 0.008 * sin(a * 2.0))
				var k := v.size()
				v.append_array([mid + side, tip, mid - side])
				for i: int in 3:
					n.append((Vector3.UP - axis * 0.32).normalized() * face)
				idx.append_array([center, k, k + 1, center, k + 1, k + 2])
		col.resize(v.size())
		col.fill(Color(0, 1, 0.5, 1))
		uv.resize(v.size())
		return [v, n, col, uv, idx])


## Keep the old flower positions and colour stream. Stem, petals and
## centre all fit in the same paint batch as the rest of the market.
static func _flower(b: KitMesh.Builder, t: Transform3D, root: Vector3, head: Vector3, key: String, yaw: float) -> void:
	var d := head - root
	var stem := KitMesh._prim("avenue_stem", func() -> Array:
		return KitMesh.lathe(PackedVector3Array([Vector3(0.009, 0, 0), Vector3(0.006, 1, 0)]), 3))
	b.add("paint:olive", stem, t * KitMesh.look_y(root, d).scaled_local(Vector3(1, d.length(), 1)), 0.56)
	var pose := t * Transform3D(_yaw(yaw) * Basis(Vector3.RIGHT, 0.72 + 0.35 * cos(yaw)), head)
	b.add(key, _petals(), pose)
	var center := KitMesh._prim("avenue_pollen", func() -> Array:
		return KitMesh.lathe(PackedVector3Array([Vector3(0.021, 0.001, 0), Vector3(0, 0.018, 0)]), 5))
	b.add("paint:fruit_b", center, pose, 0.48)


## A timber planter (len along the local x): dead stalks at level 1, shrubs from 2, flowers from 4.
func planter(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float, length: float = 2.4) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	# Two side bands leave room for four timber rails framing the recessed
	# bed. The old top and the soil shared a plane at 0.55 m.
	b.box("paint:wood", Vector3(length, 0.51, 0.8), t * _x(Vector3(0, 0.255, 0)), 0.018)
	for k: int in 2:
		b.box("paint:bark", Vector3(length + 0.02, 0.05, 0.82), t * _x(Vector3(0, 0.14 + k * 0.18, 0)), 0.01)
	var rim_seed := b.rng.randf()  # keep the wear sequence of the old third band
	var side := KitMesh.bevel_box(Vector3(length, 0.1, 0.075), 0.009)
	var end := KitMesh.bevel_box(Vector3(0.075, 0.1, 0.66), 0.009)
	for s: float in [-1.0, 1.0]:
		b.add("paint:wood", side, t * _x(Vector3(0, 0.55, s * 0.365)), rim_seed)
		b.add("paint:wood", end, t * _x(Vector3(s * (length * 0.5 - 0.035), 0.55, 0)), rim_seed)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:iron", Vector3(0.1, 0.62, 0.1), t * _x(Vector3(sx * (length * 0.5 - 0.02), 0.31, sz * 0.38)), 0.02)
	b.add("paint:earth", KitMesh.quad(Vector2(length - 0.12, 0.67)), t * _x(Vector3(0, 0.55, 0), Vector3(-90, 0, 0)))
	var d: KitMesh.Builder = bt.g("broken")
	var n: int = int(length / 0.3)
	for k: int in n:
		var x: float = -length * 0.5 + (k + 0.5) * length / n
		var base := Vector3(x, 0.54, c.rng.randf_range(-0.2, 0.2))
		var top: Vector3 = base + Vector3(c.rng.randf_range(-0.25, 0.25), c.rng.randf_range(0.25, 0.6), c.rng.randf_range(-0.2, 0.2))
		d.rod("paint:bark", t * base, t * top, 0.012, 4)
	var g: KitMesh.Builder = bt.g("alive")
	var nbush: int = maxi(2, int(length / 0.55))
	for k: int in nbush:
		var x: float = -length * 0.5 + (k + 0.5) * length / nbush
		_shrub(g, t * _x(Vector3(x, 0.5, c.rng.randf_range(-0.1, 0.1))), c.rng.randf_range(0.26, 0.36))
	var f: KitMesh.Builder = bt.g("bloom")
	var fk: String = ["paint:flower_a", "paint:flower_b", "paint:flower_c"][c.rng.randi() % 3]
	for k: int in int(length * 6):
		var q := Vector3(c.rng.randf_range(-length * 0.45, length * 0.45), c.rng.randf_range(0.82, 1.02), c.rng.randf_range(-0.28, 0.28))
		var key: String = fk if c.rng.randf() < 0.7 else "paint:flower_b"
		_flower(f, t, Vector3(q.x * 0.91, 0.545, q.z * 0.5), q, key, k * 2.4)
	c.solid(Vector3(p.x, 0, p.y), Vector3(length, 0.6, 0.8), yaw)


## A cast-iron lantern post with a bunting hook at `h` and a hanging flower basket.
## Returns the hook point (site space).
func lantern(c: BaseCharacter, bt: Batch, p: Vector2, h: float = 6.0, yaw: float = 0.0) -> Vector3:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	var post := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.218, 0, 1), Vector3(0.218, 0.13, 1), Vector3(0.179, 0.18, 0), Vector3(0.16, 0.63, 1), Vector3(0.11, 0.83, 0), Vector3(0.096, 1.3, 0), Vector3(0.079, h - 1.11, 0), Vector3(0.13, h - 0.98, 1), Vector3(0.19, h - 0.87, 0)])
	b.add("paint:iron", KitMesh.lathe(post, 10), t)
	# A flared six-pane lantern, brass bands, a rolled lip and finial.
	# The panes share the original powered surface through every level.
	var foot := PackedVector3Array([Vector3(0.12, -0.95, 0), Vector3(0.25, -0.86, 1), Vector3(0.25, -0.8, 1), Vector3(0.17, -0.8, 0)])
	var panes := PackedVector3Array([Vector3(0.18, -0.83, 0), Vector3(0.278, -0.19, 0)])
	var cap := PackedVector3Array([Vector3(0, -0.21, 0), Vector3(0.35, -0.21, 1), Vector3(0.35, -0.15, 1), Vector3(0.25, -0.09, 0), Vector3(0.17, 0.045, 0), Vector3(0.05, 0.095, 1), Vector3(0.05, 0.19, 0), Vector3(0, 0.19, 0)])
	var head := t * _x(Vector3(0, h, 0))
	b.add("paint:brass", KitMesh.lathe(foot, 6), head)
	# The trim shader adds a white core. Tint the frosted panes amber so the
	# tall basket lamps still read warm against the sky when the base powers up.
	b.add("trim:#e35108", KitMesh.lathe(panes, 6), head)
	for i: int in 6:
		var rail := head * Transform3D(_yaw(i * TAU / 6.0), Vector3.ZERO)
		b.rod("paint:iron", rail * Vector3(0.179, -0.83, 0), rail * Vector3(0.28, -0.19, 0), 0.024, 4)
	b.add("paint:iron", KitMesh.lathe(cap, 6), head)
	var finial := PackedVector3Array([Vector3(0.038, 0.13, 0), Vector3(0.076, 0.2, 1), Vector3(0, 0.326, 0)])
	b.add("paint:brass", KitMesh.lathe(finial, 8), head)
	var band := PackedVector3Array([Vector3(0.09, 0, 0), Vector3(0.132, 0.026, 1), Vector3(0.132, 0.092, 1), Vector3(0.088, 0.115, 0)])
	for y: float in [1.19, h - 1.56]:
		b.add("paint:brass", KitMesh.lathe(band, 8), t * _x(Vector3(0, y, 0)))
	# arm with the basket and the bunting hook
	var arm_y: float = h - 1.5
	b.rod("paint:iron", t * Vector3(0, arm_y, 0), t * Vector3(0.79, arm_y, 0), 0.039, 6)
	var brace := PackedVector3Array()
	for i: int in 5:
		var a := i * PI / 8.0
		brace.append(Vector3(0.05 + 0.49 * (1.0 - cos(a)), arm_y - 0.46 * (1.0 - sin(a)), 0.0))
	b.add("paint:iron", KitMesh.sweep(brace, 0.029, 5), t)
	for sign_: float in [-1.0, 1.0]:
		b.rod("dark_steel", t * Vector3(0.7, arm_y, 0), t * Vector3(0.7 + sign_ * 0.193, arm_y - 0.45, 0), 0.015, 4)
	var bowl := PackedVector3Array([Vector3(0, arm_y - 0.75, 0), Vector3(0.22, arm_y - 0.68, 1), Vector3(0.3, arm_y - 0.42, 1), Vector3(0, arm_y - 0.4, 0)])
	b.add("dark_steel", KitMesh.lathe(bowl, 8), t * _x(Vector3(0.7, 0, 0)))
	_shrub(bt.g("alive"), t * _x(Vector3(0.7, arm_y - 0.62, 0)), 0.3)
	var f: KitMesh.Builder = bt.g("bloom")
	for k: int in 9:
		var a: float = TAU * k / 9.0
		var bloom := Vector3(0.7 + cos(a) * 0.28, arm_y - 0.32 + (k % 2) * 0.12, sin(a) * 0.28)
		_flower(f, t, Vector3(0.7, arm_y - 0.45, 0), bloom, "paint:flower_a" if k % 3 else "paint:flower_c", PI * 0.5 - a)
	c.solid(Vector3(p.x, 0, p.y), Vector3(0.45, 3.0, 0.45))
	return t * Vector3(0, h - 1.05, 0)


## A flag triangle (w x hgt), double-sided, hanging down from its top edge.
static func _flag(w: float, hgt: float) -> Array:
	var v := PackedVector3Array([Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), Vector3(0, -hgt, 0), Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), Vector3(0, -hgt, 0)])
	var n := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	var col := PackedColorArray([Color(0, 1, 0.5), Color(0, 1, 0.5), Color(0, 1, 0.5), Color(0, 1, 0.5), Color(0, 1, 0.5), Color(0, 1, 0.5)])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)])
	var idx := PackedInt32Array()
	KitMesh._emit_tri(idx, 0, 1, 2, v[0], v[1], v[2], Vector3.BACK)
	KitMesh._emit_tri(idx, 3, 4, 5, v[3], v[4], v[5], Vector3.FORWARD)
	return [v, n, col, uv, idx]


## A flat triangle in the local xy plane, double-sided (gables, pennants).
static func _tri(p0: Vector2, p1: Vector2, p2: Vector2) -> Array:
	var a := Vector3(p0.x, p0.y, 0)
	var b := Vector3(p1.x, p1.y, 0)
	var d := Vector3(p2.x, p2.y, 0)
	var v := PackedVector3Array([a, b, d, a, b, d])
	var n := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	var col := PackedColorArray()
	for k: int in 6:
		col.append(Color(0, 1, 0.5))
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	var idx := PackedInt32Array()
	KitMesh._emit_tri(idx, 0, 1, 2, v[0], v[1], v[2], Vector3.BACK)
	KitMesh._emit_tri(idx, 3, 4, 5, v[3], v[4], v[5], Vector3.FORWARD)
	return [v, n, col, uv, idx]


## Bunting from a to b (site space) sagging `sag` m: whole from level 2, torn at level 1, and a
## second, denser line when restored. Keep both ends and the sag above 4.5 m over a street.
func bunting(c: BaseCharacter, bt: Batch, a: Vector3, b: Vector3, sag: float = 0.6) -> void:
	var l: float = a.distance_to(b)
	if l < 1.0:
		return
	var seg: int = maxi(4, int(l / 1.5))
	var pts: Array[Vector3] = []
	for k: int in seg + 1:
		var f: float = float(k) / seg
		pts.append(a.lerp(b, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0))
	var along: Vector3 = (b - a)
	along.y = 0.0
	var yaw: float = atan2(-along.z, along.x)
	var nflags: int = int(l / 0.6)
	var flag: Array = _flag(0.42, 0.55)
	for grp: String in ["alive", "broken"]:
		var w: KitMesh.Builder = bt.g(grp)
		for k: int in seg:
			if grp == "broken" and k == seg - 1 and l > 8.0:
				w.rod("dark_steel", pts[k], pts[k] + Vector3(0, -2.2, 0.3), 0.024, 4)  # snapped: the end hangs
				break
			w.rod("dark_steel", pts[k], pts[k + 1], 0.024, 4)
		for k: int in nflags:
			var f: float = (k + 0.5) / nflags
			if grp == "broken" and (c.rng.randf() < 0.45 or f > 1.0 - 1.0 / seg):
				continue
			var q: Vector3 = a.lerp(b, f) - Vector3(0, sag * 4.0 * f * (1.0 - f) + 0.01, 0)
			var tilt: float = 0.0 if grp == "alive" else c.rng.randf_range(-0.5, 0.5)
			w.add(BUNTING[k % BUNTING.size()], flag, Transform3D(_yaw(yaw) * Basis(Vector3.RIGHT, c.rng.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, tilt), q), -1.0, 0.0)


## A market stall facing +Z of t: counter, timber frame, a striped sloping awning. Whole awning and
## goods from level 2 (fruit when restored); a torn awning and an empty counter at level 1.
func stall(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float, stripes: Array = ["paint:awn_red", "paint:awn_cream"], w: float = 3.0, d: float = 2.0) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("paint:wood", Vector3(w, 0.9, 0.75), t * _x(Vector3(0, 0.45, d * 0.5 - 0.45)), 0.03, 2)
	b.box("paint:bark", Vector3(w + 0.1, 0.06, 0.85), t * _x(Vector3(0, 0.93, d * 0.5 - 0.45)), 0.015)
	b.box("paint:wood", Vector3(w, 0.06, 0.6), t * _x(Vector3(0, 0.25, -d * 0.5 + 0.35)), 0.01)
	var hb: float = 2.75
	var hf: float = 2.3
	for sx: float in [-1.0, 1.0]:
		b.box("paint:bark", Vector3(0.1, hf, 0.1), t * _x(Vector3(sx * w * 0.5, hf * 0.5, d * 0.5 - 0.05)), 0.015)
		b.box("paint:bark", Vector3(0.1, hb, 0.1), t * _x(Vector3(sx * w * 0.5, hb * 0.5, -d * 0.5 + 0.05)), 0.015)
		b.box("paint:bark", Vector3(0.06, 0.06, d), t * _x(Vector3(sx * w * 0.5, 0.15 + hf, 0)), 0.01)
	# awning: back high, over the counter and 0.6 m beyond
	var a0 := Vector3(0, hb + 0.05, -d * 0.5)
	var a1 := Vector3(0, hf - 0.15, d * 0.5 + 0.6)
	var slope: float = atan2(a0.y - a1.y, a1.z - a0.z)
	var depth: float = a0.distance_to(a1)
	var mid: Vector3 = (a0 + a1) * 0.5
	var ns: int = maxi(4, int(w / 0.5))
	var sw: float = w / ns
	for grp: String in ["alive", "broken"]:
		var g: KitMesh.Builder = bt.g(grp)
		for k: int in ns:
			var x: float = -w * 0.5 + (k + 0.5) * sw
			var key: String = stripes[k % stripes.size()]
			if grp == "broken":
				if k % 3 == 1:
					continue
				var droop: float = c.rng.randf_range(0.0, 0.25)
				g.box(key, Vector3(sw, 0.03, depth * c.rng.randf_range(0.55, 0.95)), t * _x(mid + Vector3(x, -droop * 0.5, -0.1), Vector3(rad_to_deg(slope) + droop * 40.0, 0, 0)), 0.005)
			else:
				g.box(key, Vector3(sw + 0.002, 0.03, depth), t * _x(mid + Vector3(x, 0, 0), Vector3(rad_to_deg(slope), 0, 0)), 0.005)
				g.box(key, Vector3(sw + 0.002, 0.28, 0.02), t * _x(a1 + Vector3(x, -0.14, 0.01)), 0.004)
	# goods: crates on the counter and below it
	var gd: KitMesh.Builder = bt.g("alive")
	var fr: KitMesh.Builder = bt.g("bloom")
	var nc: int = int(w / 0.7)
	for k: int in nc:
		var x: float = -w * 0.5 + (k + 0.5) * w / nc
		var ct: Transform3D = t * _x(Vector3(x, 0.96, d * 0.5 - 0.45), Vector3(-12, c.rng.randf_range(-6, 6), 0))
		gd.box("paint:wood", Vector3(0.55, 0.2, 0.5), ct * _x(Vector3(0, 0.1, 0)), 0.01)
		var fk: String = ["paint:fruit_a", "paint:fruit_b", "paint:fruit_c", "paint:flower_a"][(k + int(p.x)) % 4]
		for j: int in 6:
			fr.add(fk, KitMesh.pebble(j % 4), ct * Transform3D(Basis().scaled(Vector3.ONE * 0.1), Vector3((j % 3 - 1) * 0.15, 0.2, (floorf(j / 3.0) - 0.5) * 0.18)), -1.0, 0.0)
	for k: int in 2:
		KitProps.crate(gd, t * _x(Vector3((k - 0.5) * 1.2, 0, -d * 0.5 + 0.4), Vector3(0, c.rng.randf_range(-15, 15), 0)), Vector3(0.6, 0.45, 0.5), "paint:wood")
	KitProps.crate(bt.g("broken"), t * _x(Vector3(w * 0.5 + 0.4, 0.25, d * 0.5 + 0.2), Vector3(0, 30, 80)), Vector3(0.55, 0.4, 0.5), "paint:wood")
	# [todo-qa] GF-061: the tipped crate beside a level-1 stall was walked through (art guard).
	var crate: Vector3 = t * Vector3(w * 0.5 + 0.4, 0.0, d * 0.5 + 0.2)
	staged(c, "broken", crate, Vector3(0.7, 0.6, 0.7), yaw + deg_to_rad(30.0))
	c.solid(Vector3(p.x, 0, p.y), Vector3(w + 0.2, 2.4, d + 0.2), yaw)


## A flower seller's handcart (front +Z): timber bed on two wheels, zinc buckets of shrubs and
## flowers when the base is green, empty (one tipped) at level 1.
func flower_cart(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("paint:awn_teal", Vector3(1.9, 0.22, 1.1), t * _x(Vector3(0, 0.62, 0)), 0.03, 2)
	for s: float in [-1.0, 1.0]:
		b.box("paint:awn_teal", Vector3(1.9, 0.3, 0.05), t * _x(Vector3(0, 0.85, s * 0.53)), 0.01)
		b.cyl("paint:iron", 0.42, 0.07, t * _x(Vector3(0.2, 0.42, s * 0.62), Vector3(90, 0, 0)), 0.01, 14)
		b.rod("paint:wood", t * Vector3(-0.95, 0.7, s * 0.4), t * Vector3(-1.7, 0.85, s * 0.4), 0.03, 5)
	b.rod("paint:iron", t * Vector3(0.2, 0.42, -0.65), t * Vector3(0.2, 0.42, 0.65), 0.025, 5)
	b.rod("paint:wood", t * Vector3(0.9, 0.0, 0.0), t * Vector3(0.9, 0.6, 0.0), 0.04, 5)
	var g: KitMesh.Builder = bt.g("alive")
	var f: KitMesh.Builder = bt.g("bloom")
	var d: KitMesh.Builder = bt.g("broken")
	for k: int in 6:
		var q := Vector3(-0.6 + (k % 3) * 0.6, 0.73, -0.25 + floorf(k / 3.0) * 0.5)
		var pail: Array = KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.15, 0, 1), Vector3(0.19, 0.32, 1), Vector3(0.17, 0.3, 0)]), 10)
		if k == 4:
			d.add("steel", pail, t * _x(q + Vector3(0.1, 0.05, 0.2), Vector3(80, 0, 20)))
		else:
			d.add("steel", pail, t * _x(q))
		g.add("steel", pail, t * _x(q))
		_shrub(g, t * _x(q + Vector3(0, 0.26, 0)), 0.2)
		var fk: String = ["paint:flower_a", "paint:flower_b", "paint:flower_c"][k % 3]
		for j: int in 5:
			var a: float = TAU * j / 5.0
			var head := q + Vector3(cos(a) * 0.13, 0.52 + (j % 2) * 0.06, sin(a) * 0.13)
			_flower(f, t, q + Vector3.UP * 0.26, head, fk, PI * 0.5 - a)
	c.solid(Vector3(p.x, 0, p.y), Vector3(2.0, 1.0, 1.4), yaw)
	# [todo-qa] GF-061: the handles reach 0.7 m past the box (art guard walk-through at the home
	# square). Not a foot: the layout round the cart stays as it was.
	c.staged_solid(t * Vector3(-1.35, 0, 0), Vector3(0.8, 0.95, 0.9), yaw)


## A street clock on a fluted cast-iron post, two faces along the local z.
func clock_post(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float = 0.0) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("stone", Vector3(0.9, 0.3, 0.9), t * _x(Vector3(0, 0.15, 0)), 0.04, 2)
	var post := PackedVector3Array([Vector3(0, 0.3, 0), Vector3(0.3, 0.3, 1), Vector3(0.3, 0.8, 1), Vector3(0.2, 0.95, 0), Vector3(0.16, 1.1, 1), Vector3(0.14, 3.2, 0), Vector3(0.22, 3.3, 1), Vector3(0.22, 3.45, 1), Vector3(0, 3.46, 0)])
	b.add("paint:iron", KitMesh.lathe(post, 12), t)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.box("paint:iron", Vector3(0.04, 2.0, 0.04), t * _x(Vector3(cos(a) * 0.145, 2.15, sin(a) * 0.145)), 0.01)
	var ht: Transform3D = t * _x(Vector3(0, 3.98, 0), Vector3(90, 0, 0))
	b.cyl("paint:iron", 0.5, 0.34, ht * _x(Vector3(0, -0.17, 0)), 0.06, 20)
	for s: float in [-1.0, 1.0]:
		var ft: Transform3D = t * _x(Vector3(0, 3.98, s * 0.17))
		var fb: Transform3D = ft * _x(Vector3.ZERO, Vector3(90 * s, 0, 0))
		b.cyl("paint:clock", 0.42, 0.02, fb, 0.005, 20)
		for k: int in 12:
			var a: float = TAU * k / 12.0
			b.box("dark_steel", Vector3(0.025, 0.07 if k % 3 else 0.11, 0.01), ft * _x(Vector3(sin(a) * 0.35, cos(a) * 0.35, s * 0.012), Vector3(0, 0, -rad_to_deg(a))), 0.002)
		b.box("dark_steel", Vector3(0.03, 0.22, 0.012), ft * _x(Vector3(0.05, 0.07, s * 0.02), Vector3(0, 0, -40)), 0.003)
		b.box("dark_steel", Vector3(0.022, 0.32, 0.012), ft * _x(Vector3(-0.1, -0.11, s * 0.024), Vector3(0, 0, -137)), 0.003)
	var cap := PackedVector3Array([Vector3(0, 4.46, 0), Vector3(0.18, 4.46, 1), Vector3(0.05, 4.7, 0), Vector3(0.07, 4.78, 1), Vector3(0, 4.95, 0)])
	b.add("paint:iron", KitMesh.lathe(cap, 8), t)
	b.box("trim:warm", Vector3(0.12, 0.12, 0.12), t * _x(Vector3(0, 4.56, 0)), 0.02)
	c.solid(Vector3(p.x, 0, p.y), Vector3(0.9, 3.4, 0.9))


## Ivy over a wall: from (x0, z0) along `along` for `w` m, up to `h` m, leaning off the wall by
## `out` (the wall's outward normal). Flattened leaf clumps in strands, thicker near the ground.
func ivy(c: BaseCharacter, bt: Batch, origin: Vector3, along: Vector3, out: Vector3, w: float, h: float) -> void:
	var g: KitMesh.Builder = bt.g("ivy")
	var strands: int = maxi(2, int(w / 1.3))
	var basis_ := Basis(Vector3.UP.cross(out.normalized()), Vector3.UP, out.normalized())  # right-handed whatever `along` is
	for s: int in strands:
		var x: float = (s + c.rng.randf_range(0.1, 0.9)) * w / strands
		var top: float = h * c.rng.randf_range(0.35, 1.0)
		var y: float = 0.2
		while y < top:
			var r: float = lerpf(0.9, 0.5, y / maxf(h, 0.1)) * c.rng.randf_range(0.8, 1.2)
			var pos: Vector3 = origin + along.normalized() * (x + c.rng.randf_range(-0.35, 0.35)) + Vector3(0, y, 0) + out.normalized() * 0.12
			g.add("leaves", KitMesh.pebble(c.rng.randi() % 4), Transform3D(basis_ * Basis().scaled(Vector3(r * 1.4, r * 1.2, 0.35)), pos), -1.0, 0.3)
			y += r * 0.9


# --- Placement helpers ---------------------------------------------------------------------------

## The first centre of `pts` where a `size` footprint is free (c.is_free), or Vector2.INF.
func first_free(c: BaseCharacter, pts: Array, size: Vector2, margin: float = 0.5) -> Vector2:
	for p: Vector2 in pts:
		if c.is_free(Rect2(p - size * 0.5, size), margin):
			return p
	return Vector2.INF


## Walks from `from` along `dir` to the first building wall: {"p": point just off the wall, "h":
## the building's height}, or {} within max_d m.
func wall_hit(c: BaseCharacter, from: Vector2, dir: Vector2, max_d: float = 20.0) -> Dictionary:
	if c.site == null:
		return {}
	var fps: Array[Rect2] = c.site.footprints()
	var d: float = 0.0
	while d < max_d:
		var q: Vector2 = from + dir * d
		for f: Rect2 in fps:
			if f.has_point(q):
				return {"p": from + dir * maxf(d - 0.3, 0.0), "h": height_at(c, q)}
		d += 0.25
	return {}


## The height (m) of the town building under a site point (9 m when unknown).
func height_at(c: BaseCharacter, q: Vector2) -> float:
	var bl: Dictionary = c.blocks()
	var key := Vector2i(roundi(q.x / CityLayout.PITCH), roundi(q.y / CityLayout.PITCH))
	if bl.has(key):
		for bd: Dictionary in (bl[key] as Dictionary).get("buildings", []):
			if (bd["rect"] as Rect2).has_point(q):
				return float(bd.get("floors", 3)) * 3.0
	return 9.0
