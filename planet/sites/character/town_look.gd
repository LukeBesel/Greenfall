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
}
const BUNTING: PackedStringArray = ["paint:awn_red", "paint:awn_cream", "paint:awn_teal", "paint:awn_ochre"]

## [MeshInstance3D, lo, hi, fixed state]
var _parts: Array = []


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
	for p: Array in _parts:
		var mi: MeshInstance3D = p[0]
		if not is_instance_valid(mi):
			continue
		mi.visible = level >= int(p[1]) and level <= int(p[2])
		var fixed: String = p[3]
		KitMat.apply(mi, fixed if fixed != "" else state, level >= 2)


## Commits a batch's groups under c.
func flush(c: BaseCharacter, bt: Batch, label: String = "") -> void:
	for gname: String in bt.builders:
		var b: KitMesh.Builder = bt.builders[gname]
		if b.tri_count() == 0:
			continue
		var gd: Array = GROUPS.get(gname, [1, 5, ""])
		var mi: MeshInstance3D = c.add_kit(b, Transform3D.IDENTITY, gd[2] if str(gd[2]) != "" else "")
		mi.name = "%s_%s" % [label, gname] if label != "" else gname
		_parts.append([mi, gd[0], gd[1], gd[2]])
	bt.builders.clear()


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _yaw(y: float) -> Basis:
	return Basis(Vector3.UP, y)


# --- Pieces ------------------------------------------------------------------------------------

## A street tree in an iron grate: trunk and bare branches always, a leafy crown from level 2.
func tree(c: BaseCharacter, bt: Batch, p: Vector2, h: float = 7.0) -> void:
	var b: KitMesh.Builder = bt.g("all")
	var t := Transform3D(_yaw(c.rng.randf() * TAU), Vector3(p.x, 0, p.y))
	# grate and soil
	for k: int in 4:
		var a: float = PI * 0.5 * k
		b.box("dark_steel", Vector3(1.5, 0.06, 0.1), t * Transform3D(_yaw(a), Vector3(0, 0.03, 0)) * _x(Vector3(0, 0, 0.7)), 0.01)
	b.box("dirt", Vector3(1.32, 0.04, 1.32), t * _x(Vector3(0, 0.02, 0)), 0.01)
	var trunk := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.22, 0, 1), Vector3(0.17, 0.4, 0), Vector3(0.13, h * 0.5, 0), Vector3(0.09, h * 0.62, 0), Vector3(0, h * 0.64, 0)])
	b.add("paint:bark", KitMesh.lathe(trunk, 8), t)
	var tips: Array[Vector3] = []
	var nb: int = 5
	for k: int in nb:
		var a: float = TAU * k / nb + c.rng.randf_range(-0.3, 0.3)
		var y0: float = h * c.rng.randf_range(0.42, 0.6)
		var dir := Vector3(cos(a), c.rng.randf_range(0.9, 1.4), sin(a)).normalized()
		var l: float = h * c.rng.randf_range(0.3, 0.42)
		var p0 := Vector3(0, y0, 0)
		var p1: Vector3 = p0 + dir * l
		b.rod("paint:bark", t * p0, t * p1, 0.07, 6)
		for j: int in 2:
			var a2: float = a + (0.6 if j == 0 else -0.6)
			var d2 := Vector3(cos(a2), c.rng.randf_range(0.8, 1.6), sin(a2)).normalized()
			var q0: Vector3 = p0.lerp(p1, 0.6)
			var q1: Vector3 = q0 + d2 * l * 0.55
			b.rod("paint:bark", t * q0, t * q1, 0.035, 5)
			tips.append(q1)
		tips.append(p1)
	# the crown: many small clumps round the branch ends and the top, not one lollipop
	var g: KitMesh.Builder = bt.g("alive")
	for k: int in tips.size():
		var q: Vector3 = tips[k]
		for j: int in 2:
			var o := Vector3(c.rng.randf_range(-0.6, 0.6), c.rng.randf_range(-0.7, 0.2), c.rng.randf_range(-0.6, 0.6))
			g.add("leaves", KitMesh.pebble(c.rng.randi() % 4), t * Transform3D(Basis(Vector3.UP, c.rng.randf() * TAU).scaled(Vector3(1.0, 0.8, 1.0) * c.rng.randf_range(0.75, 1.05)), q + o), -1.0, 0.5)
	for j: int in 4:
		var a: float = TAU * j / 4.0
		g.add("leaves", KitMesh.pebble(j), t * Transform3D(Basis(Vector3.UP, a).scaled(Vector3(1.1, 0.85, 1.1)), Vector3(cos(a) * 0.7, h * 0.74 + (j % 2) * 0.5, sin(a) * 0.7)), -1.0, 0.5)
	c.solid(Vector3(p.x, 0, p.y), Vector3(0.6, 3.0, 0.6))


## A timber planter (len along the local x): dead stalks at level 1, shrubs from 2, flowers from 4.
func planter(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float, length: float = 2.4) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("paint:wood", Vector3(length, 0.55, 0.8), t * _x(Vector3(0, 0.275, 0)), 0.04, 2)
	for k: int in 3:
		b.box("paint:bark", Vector3(length + 0.02, 0.05, 0.82), t * _x(Vector3(0, 0.12 + k * 0.17, 0)), 0.01)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:iron", Vector3(0.1, 0.62, 0.1), t * _x(Vector3(sx * (length * 0.5 - 0.02), 0.31, sz * 0.38)), 0.02)
	b.box("dirt", Vector3(length - 0.12, 0.04, 0.66), t * _x(Vector3(0, 0.53, 0)), 0.01)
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
		KitProps.bush(g, t * _x(Vector3(x, 0.5, c.rng.randf_range(-0.1, 0.1))), c.rng.randf_range(0.26, 0.36))
	var f: KitMesh.Builder = bt.g("bloom")
	var fk: String = ["paint:flower_a", "paint:flower_b", "paint:flower_c"][c.rng.randi() % 3]
	for k: int in int(length * 6):
		var q := Vector3(c.rng.randf_range(-length * 0.45, length * 0.45), c.rng.randf_range(0.82, 1.02), c.rng.randf_range(-0.28, 0.28))
		var key: String = fk if c.rng.randf() < 0.7 else "paint:flower_b"
		f.add(key, KitMesh.pebble(k % 4), t * Transform3D(Basis().scaled(Vector3.ONE * 0.085), q), -1.0, 0.0)
	c.solid(Vector3(p.x, 0, p.y), Vector3(length, 0.6, 0.8), yaw)


## A cast-iron lantern post with a bunting hook at `h` and a hanging flower basket.
## Returns the hook point (site space).
func lantern(c: BaseCharacter, bt: Batch, p: Vector2, h: float = 6.0, yaw: float = 0.0) -> Vector3:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	var post := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0, 1), Vector3(0.2, 0.45, 1), Vector3(0.13, 0.6, 0), Vector3(0.1, 1.2, 1), Vector3(0.075, 1.3, 0), Vector3(0.06, h - 0.9, 0), Vector3(0.09, h - 0.8, 1), Vector3(0, h - 0.78, 0)])
	b.add("paint:iron", KitMesh.lathe(post, 10), t)
	# lantern: glass box, cap, finial
	b.box("paint:iron", Vector3(0.36, 0.06, 0.36), t * _x(Vector3(0, h - 0.78, 0)), 0.01)
	b.box("trim:warm", Vector3(0.26, 0.5, 0.26), t * _x(Vector3(0, h - 0.47, 0)), 0.01)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:iron", Vector3(0.035, 0.56, 0.035), t * _x(Vector3(sx * 0.14, h - 0.47, sz * 0.14)), 0.005)
	var cap := PackedVector3Array([Vector3(0, h - 0.2, 0), Vector3(0.27, h - 0.2, 1), Vector3(0.05, h + 0.06, 0), Vector3(0.03, h + 0.2, 1), Vector3(0, h + 0.22, 0)])
	b.add("paint:iron", KitMesh.lathe(cap, 8), t)
	# arm with the basket and the bunting hook
	var arm_y: float = h - 1.5
	b.rod("paint:iron", t * Vector3(0, arm_y, 0), t * Vector3(0.75, arm_y, 0), 0.03, 6)
	b.rod("paint:iron", t * Vector3(0, arm_y - 0.35, 0), t * Vector3(0.5, arm_y, 0), 0.02, 5)
	b.rod("dark_steel", t * Vector3(0.7, arm_y, 0), t * Vector3(0.7, arm_y - 0.4, 0), 0.008, 4)
	var bowl := PackedVector3Array([Vector3(0, arm_y - 0.75, 0), Vector3(0.22, arm_y - 0.68, 1), Vector3(0.3, arm_y - 0.42, 1), Vector3(0, arm_y - 0.4, 0)])
	b.add("dark_steel", KitMesh.lathe(bowl, 8), t * _x(Vector3(0.7, 0, 0)))
	KitProps.bush(bt.g("alive"), t * _x(Vector3(0.7, arm_y - 0.62, 0)), 0.3)
	var f: KitMesh.Builder = bt.g("bloom")
	for k: int in 9:
		var a: float = TAU * k / 9.0
		f.add("paint:flower_a" if k % 3 else "paint:flower_c", KitMesh.pebble(k % 4), t * Transform3D(Basis().scaled(Vector3.ONE * 0.08), Vector3(0.7 + cos(a) * 0.26, arm_y - 0.42 + (k % 2) * 0.12, sin(a) * 0.26)), -1.0, 0.0)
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
				w.rod("dark_steel", pts[k], pts[k] + Vector3(0, -2.2, 0.3), 0.012, 4)  # snapped: the end hangs
				break
			w.rod("dark_steel", pts[k], pts[k + 1], 0.012, 4)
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
		KitProps.bush(g, t * _x(q + Vector3(0, 0.26, 0)), 0.2)
		var fk: String = ["paint:flower_a", "paint:flower_b", "paint:flower_c"][k % 3]
		for j: int in 5:
			var a: float = TAU * j / 5.0
			f.add(fk, KitMesh.pebble(j % 4), t * Transform3D(Basis().scaled(Vector3.ONE * 0.075), q + Vector3(cos(a) * 0.13, 0.52 + (j % 2) * 0.06, sin(a) * 0.13)), -1.0, 0.0)
	c.solid(Vector3(p.x, 0, p.y), Vector3(2.0, 1.0, 1.4), yaw)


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
