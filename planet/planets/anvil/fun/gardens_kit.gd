extends RefCounted
## What the late gardens look like (gardens.gd): twenty things the foundry left behind with something
## growing in them, what is carried to them, and the chalkboard, shelf and bench that come of it.
## y = 0 is the ground, +Z looks at the pad. The plants are the game's own (plants/flora_kit.gd).
##
## make(site, done) gives {node, parts: [{node, poses, beds}], beds}: a part stands in poses[steps
## taken], and what grows in it moves with it; beds: [mesh, foot, height, opens] (opens: a flower that waits for the kindness).

const Props := preload("res://planet/planets/anvil/foundry_job_props.gd")
const PETALS: Shader = preload("res://planet/planets/anvil/fun/gardens_petals.gdshader")
const WISP: Shader = preload("res://planet/planets/anvil/fun/gardens_wisp.gdshader")
const IRON := "paint:#4a4744"
const DARK := "paint:#33312f"
const RED := "paint:#93432f"
const RUST := "paint:#74482f"  # the kit's own "rusty" is far too orange on faces this big
const GREEN := "paint:#4f6b58"
const BLUE := "paint:#4c6f80"
const YELLOW := "paint:#a87a2c"
const CREAM := "paint:#e6dcc4"
const SOIL := "paint:#3d2b20"
const CLAY := "paint:#b9643c"
const LEATHER: Array[String] = ["paint:#4b3527", "paint:#5b4030", "paint:#3c3029"]
const WOOD := "wood:#8a6a4a"
const WOOD_DARK := "wood:#6a4f38"
const SLATE := "paint:#2b302e"
const SEE_M: float = 150.0
const PETAL_N: int = 16
const DAISY := "flower_daisy"
const POPPY := "flower_poppy"
const UMBEL := "flower_umbel"
const LUPIN := "flower_lupin"
const ASTER := "flower_aster"
static var _clear_mat: StandardMaterial3D


static func builder(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(8800 + seed_, {}, "repaired")


static func at(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## The builder's mesh as a node.
static func done_with(b: KitMesh.Builder) -> Node3D:
	var root := Node3D.new()
	Props._commit(root, b)
	for mesh: MeshInstance3D in root.get_children():
		mesh.visibility_range_end = SEE_M
		for k: int in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_name(k) == "glass":
				mesh.set_surface_override_material(k, _clear())
	return root


## Water and loose panes. The kit's own glass is a lit window: by night it glows like one.
static func _clear() -> StandardMaterial3D:
	if _clear_mat == null:
		_clear_mat = StandardMaterial3D.new()
		_clear_mat.albedo_color = Color(0.66, 0.8, 0.84, 0.42)
		_clear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear_mat.roughness = 0.12
		_clear_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _clear_mat


static func _part(b: KitMesh.Builder, poses: Array) -> Dictionary:
	return {"node": done_with(b), "poses": poses, "beds": []}


static func make(site: int, done: bool) -> Dictionary:
	var b: KitMesh.Builder = builder(site)
	var out: Dictionary = {"parts": [], "beds": []}
	match site:
		0: _boots(b, out)
		1: _drum(b, out, done)
		2: _tub(b, out, done)
		3: _wagon(b, out)
		4: _slag_pot(b, out)
		5: _gearbox(b, out, done)
		6: _boat(b, out, done)
		7: _ladle(b, out)
		8: _window(b, out, done)
		9: _cabinet(b, out)
		10: _post(b, out)
		11: _umbrella(b, out)
		12: _jar(b, out)
		13: _digger(b, out, done)
		14: _engine(b, out, done)
		15: _ribbon(b, out)
		16: _glass(b, out)
		17: _wheel(b, out, done)
		18: _organ(b, out)
		19: _lantern(b, out)
	out["node"] = done_with(b)
	return out


## Solid boxes [centre, size], so that nobody walks through the iron.
static func solids(site: int) -> Array:
	match site:
		0: return [[Vector3(0, 0.35, 0), Vector3(2.9, 0.7, 0.5)]]
		1: return [[Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 1.6)]]
		2: return [[Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 1.0)]]
		3: return []  # it rolls
		4: return [[Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.2)]]
		5: return [[Vector3(0, 0.55, 0), Vector3(1.9, 1.1, 1.0)]]
		6: return [[Vector3(0, 0.35, 0), Vector3(2.9, 0.7, 0.9)]]
		7: return [[Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4)]]
		8: return [[Vector3(0, 0.3, 0), Vector3(1.9, 0.6, 1.2)]]
		9: return [[Vector3(0, 0.7, -0.1), Vector3(0.8, 1.4, 0.7)]]
		10: return [[Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5)]]
		11: return [[Vector3(0, 0.35, 0), Vector3(1.2, 0.7, 1.2)]]
		12: return [[Vector3(0, 0.7, 0), Vector3(1.4, 1.4, 1.4)]]
		13: return [[Vector3(0, 0.6, -0.1), Vector3(1.7, 1.2, 1.4)]]
		14: return [[Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 1.0)]]
		15: return [[Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8)]]
		16: return [[Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4)]]
		17: return [[Vector3(0, 0.25, 0), Vector3(1.6, 0.5, 1.6)]]
		18: return [[Vector3(0, 0.5, -0.1), Vector3(2.3, 1.0, 0.7)]]
	return [[Vector3(0, 0.7, 0), Vector3(1.3, 1.4, 1.3)]]


# --- Small helpers -------------------------------------------------------------------------------

static func _soil(b: KitMesh.Builder, centre: Vector3, rx: float, rz: float, n: int = 7) -> void:
	b.add(SOIL, KitMesh.bevel_cylinder(1.0, 0.1, 0.03, 18), Transform3D(Basis.from_scale(Vector3(rx, 1.0, rz)), centre - Vector3(0, 0.08, 0)))
	for k: int in n:
		var a: float = k * 2.4
		var r: float = 0.25 + 0.55 * fmod(k * 0.37, 1.0)
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.2 * rx + 0.05, 0.05, 0.18 * rz + 0.05)), centre + Vector3(cos(a) * r * rx, 0.0, sin(a) * r * rz)))


## Moss and small stones where the thing has stood for years, so that it sits in the ground.
static func _foot(b: KitMesh.Builder, rx: float, rz: float) -> void:
	for k: int in 11:
		var a: float = TAU * k / 11.0 + 0.4 * sin(k * 5.0)
		var r: float = 1.0 + 0.12 * sin(k * 3.1)
		b.add(["paint:#5d6b3a", SOIL, "paint:#6b4a38"][k % 3], KitMesh.pebble(k % 4),
			Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3(0.2 + 0.08 * (k % 3), 0.07, 0.17)), Vector3(cos(a) * r * rx, 0.02, sin(a) * r * rz)))


static func _ring(r: float, y: float = 0.0, n: int = 24, squash: float = 1.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for k: int in n + 1:
		var a: float = TAU * k / n
		pts.append(Vector3(cos(a) * r, y, sin(a) * r * squash))
	return pts


static func _hand_wheel(b: KitMesh.Builder, r: float, key: String = RED) -> void:
	b.tube(key, _ring(r, 0.0, 16), r * 0.12, 7)
	for k: int in 3:
		var a: float = PI * k / 3.0
		b.rod(key, Vector3(cos(a), 0, sin(a)) * -r, Vector3(cos(a), 0, sin(a)) * r, r * 0.07, 6)
	b.cyl("steel", r * 0.2, r * 0.3, at(Vector3(0, -r * 0.15, 0)), 0.01, 10)


## A flower bed scattered over an ellipse: every third plant is in flower before anyone comes.
static func _scatter(out: Dictionary, meshes: Array, n: int, centre: Vector3, rx: float, rz: float, tall: float, greens: String = "weed") -> void:
	for k: int in n:
		var a: float = k * 2.39996
		var r: float = sqrt((k + 0.5) / n) * 0.86
		var foot: Vector3 = centre + Vector3(cos(a) * r * rx, 0.0, sin(a) * r * rz)
		(out["beds"] as Array).append([meshes[k % meshes.size()], foot, tall * (0.85 + 0.3 * fmod(k * 0.61, 1.0)), k % 3 != 0])
	for k: int in maxi(5, n * 2 / 3):
		var a: float = k * 2.1 + 0.7
		var r: float = 0.35 + 0.4 * (k % 2)
		(out["beds"] as Array).append([[greens, "grass_b"][k % 2], centre + Vector3(cos(a) * rx * r, 0.0, sin(a) * rz * r), tall * (0.85 if k % 2 == 0 else 0.6), false])


# --- The twenty ------------------------------------------------------------------------------------

static func _boot(b: KitMesh.Builder, t: Transform3D, k: int) -> void:
	var skin: String = LEATHER[k % 3]
	b.box(DARK, Vector3(0.2, 0.05, 0.5), t * at(Vector3(0, 0.025, 0.07)), 0.015)
	b.box(DARK, Vector3(0.19, 0.05, 0.14), t * at(Vector3(0, 0.05, -0.1)), 0.01)
	b.add(skin, KitMesh.pebble(1), t * Transform3D(Basis.from_scale(Vector3(0.115, 0.12, 0.19)), Vector3(0, 0.12, 0.15)))
	b.box(skin, Vector3(0.18, 0.16, 0.26), t * at(Vector3(0, 0.12, -0.03)), 0.05)
	var shaft := PackedVector3Array([Vector3(0.1, 0, 1), Vector3(0.1, 0.2, 0), Vector3(0.125, 0.4, 1), Vector3(0.14, 0.42, 1), Vector3(0.12, 0.42, 1), Vector3(0.105, 0.36, 1), Vector3(0, 0.36, 0)])
	b.add(skin, KitMesh.lathe(shaft, 14), t * at(Vector3(0, 0.12, -0.06)))
	b.cyl(SOIL, 0.105, 0.03, t * at(Vector3(0, 0.47, -0.06)), 0.005, 12)
	for y: float in [0.2, 0.27, 0.34]:
		b.rod(CREAM, t * Vector3(-0.05, y, 0.055), t * Vector3(0.05, y + 0.02, 0.06), 0.009, 5)


## Seven miners' boots in a row on a plank. One has tipped off the end.
static func _boots(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 1.6, 0.45)
	b.box(WOOD, Vector3(3.0, 0.07, 0.62), at(Vector3(0, 0.42, 0)), 0.012)
	for x: float in [-1.05, 1.05]:
		b.box(WOOD_DARK, Vector3(0.09, 0.4, 0.5), at(Vector3(x, 0.2, 0)), 0.01)
	b.box(WOOD_DARK, Vector3(2.1, 0.09, 0.05), at(Vector3(0, 0.2, -0.12)), 0.01)
	for k: int in 6:
		var x: float = -1.28 + k * 0.43
		_boot(b, at(Vector3(x, 0.455, 0.02 * sin(k * 2.0)), Vector3(0, 8.0 * sin(k * 3.3), 0)), k)
		(out["beds"] as Array).append([[DAISY, POPPY, ASTER, LUPIN][k % 4], Vector3(x, 0.93, -0.05), 0.42 + 0.08 * (k % 3), k % 2 == 1])
	var last: KitMesh.Builder = builder(100)
	_boot(last, Transform3D.IDENTITY, 1)
	(out["parts"] as Array).append(_part(last, [at(Vector3(1.75, 0.1, 0.5), Vector3(0, 55, 88)), at(Vector3(1.3, 0.455, 0), Vector3(0, -6, 0))]))
	(out["beds"] as Array).append([POPPY, Vector3(1.3, 0.93, -0.05), 0.5, true])


## A cable drum on its side with the garden in its hub.
static func _drum(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.05, 1.05)
	for y: float in [0.05, 0.78]:
		b.cyl(WOOD, 1.0, 0.09, at(Vector3(0, y, 0)), 0.015, 28)
		b.tube(IRON, _ring(1.0, y + 0.045, 28), 0.03, 6)
		for k: int in 6:
			b.box(WOOD_DARK, Vector3(1.9, 0.012, 0.012), at(Vector3(0, y + 0.092, -0.75 + k * 0.3)) * Transform3D(Basis.from_scale(Vector3(sqrt(maxf(0.1, 1.0 - pow(-0.75 + k * 0.3, 2.0))), 1, 1)), Vector3.ZERO), 0.002)
	for k: int in 6:
		b.tube("rubber", _ring(0.7 + 0.02 * (k % 2), 0.2 + k * 0.1, 22), 0.055, 7)
	b.cyl(IRON, 0.62, 0.12, at(Vector3(0, 0.84, 0)), 0.02, 22)
	_soil(b, Vector3(0, 0.99, 0), 0.56, 0.56)
	b.tube("rubber", PackedVector3Array([Vector3(0.7, 0.3, 0.1), Vector3(1.1, 0.12, 0.35), Vector3(1.45, 0.05, 0.2), Vector3(1.7, 0.05, 0.5)]), 0.05, 7)
	_scatter(out, [LUPIN, ASTER], 11, Vector3(0, 0.98, 0), 0.6, 0.6, 0.6)
	if done:
		_door(b, at(Vector3(-1.3, 0, 0), Vector3(0, 90, -4)))
		for z: float in [-0.52, 0.52]:
			b.rod(IRON, Vector3(-1.22, 0, z), Vector3(-1.16, 1.25, z), 0.03, 6)


static func _door(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box(GREEN, Vector3(0.95, 1.95, 0.06), t * at(Vector3(0, 0.98, 0)), 0.01)
	for y: float in [0.5, 1.42]:
		for side: float in [-0.036, 0.036]:
			b.box("paint:#5f7d68", Vector3(0.68, 0.72, 0.012), t * at(Vector3(0, y, side)), 0.004)
	b.cyl("steel", 0.035, 0.16, t * at(Vector3(0.38, 0.98, -0.08), Vector3(90, 0, 0)), 0.01, 10)
	b.box(CREAM, Vector3(0.34, 0.12, 0.08), t * at(Vector3(0, 1.68, 0)), 0.004)


## The bathtub of the shift room, with its tap and its duck.
static func _tub(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.15, 0.7)
	var side := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.62, 0, 1), Vector3(0.78, 0.1, 0), Vector3(0.93, 0.58, 0), Vector3(1.0, 0.64, 1), Vector3(1.03, 0.67, 1), Vector3(1.0, 0.7, 1), Vector3(0.92, 0.68, 1), Vector3(0.86, 0.5, 1), Vector3(0, 0.5, 0)])
	b.add(CREAM, KitMesh.lathe(side, 28), Transform3D(Basis.from_scale(Vector3(1.08, 1.0, 0.6)), Vector3(0, 0.16, 0)))
	for k: int in 4:
		var foot := Vector3(0.62 * (1 if k % 2 else -1), 0.1, 0.32 * (1 if k < 2 else -1))
		b.add(YELLOW, KitMesh.pebble(k), Transform3D(Basis.from_scale(Vector3(0.1, 0.14, 0.1)), foot))
	_soil(b, Vector3(0, 0.72, 0), 0.9, 0.5)
	b.rod("steel", Vector3(-1.2, 0, 0), Vector3(-1.2, 1.32, 0), 0.035, 8)
	b.tube("steel", PackedVector3Array([Vector3(-1.2, 1.3, 0), Vector3(-1.12, 1.42, 0), Vector3(-0.95, 1.42, 0), Vector3(-0.86, 1.34, 0), Vector3(-0.85, 1.24, 0)]), 0.04, 8)
	if done:
		b.rod("glass", Vector3(-0.85, 1.24, 0), Vector3(-0.85, 0.74, 0), 0.014, 6)
		b.add("glass", KitMesh.bevel_cylinder(0.16, 0.02, 0.005, 14), at(Vector3(-0.8, 0.73, 0)))
	b.add("paint:#e8b830", KitMesh.pebble(0), Transform3D(Basis.from_scale(Vector3(0.13, 0.09, 0.1)), Vector3(0.72, 0.83, 0.2)))
	b.add("paint:#e8b830", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.07, 0.07, 0.07)), Vector3(0.8, 0.94, 0.22)))
	b.box("paint:#d9682c", Vector3(0.07, 0.02, 0.05), at(Vector3(0.89, 0.93, 0.24), Vector3(0, -15, 0)), 0.005)
	var tap: KitMesh.Builder = builder(102)
	_hand_wheel(tap, 0.15)
	var up := Vector3(-1.2, 0.95, 0.09)
	var turns: Array = []
	for k: int in 4:
		turns.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 1.3 * k), up))
	(out["parts"] as Array).append(_part(tap, turns))
	_scatter(out, [DAISY, UMBEL, ASTER], 15, Vector3(0.05, 0.71, 0), 0.8, 0.42, 0.5)


## A tipping wagon full of poppies, rolled out from under the platform roof that shades it.
static func _wagon(b: KitMesh.Builder, out: Dictionary) -> void:
	for k: int in 8:
		b.box(WOOD_DARK, Vector3(0.24, 0.12, 1.5), at(Vector3(-2.6 + k * 0.75, 0.06, 0), Vector3(0, 3.0 * sin(k * 4.0), 0)), 0.02)
	for z: float in [-0.45, 0.45]:
		b.box(RUST, Vector3(5.7, 0.1, 0.07), at(Vector3(0, 0.17, z)), 0.01)
	b.box(DARK, Vector3(0.2, 0.4, 1.2), at(Vector3(2.72, 0.3, 0)), 0.03)
	for x: float in [-2.7, -0.45]:
		for z: float in [-0.95, 0.95]:
			b.rod(IRON, Vector3(x, 0, z), Vector3(x, 2.35 + 0.18 * signf(-z), z), 0.05, 8)
		b.rod(IRON, Vector3(x, 2.5, -1.0), Vector3(x, 2.14, 1.0), 0.045, 7)
	for k: int in 9:
		b.box([RUST, "paint:#5f3b2a"][k % 2], Vector3(0.31, 0.035, 2.5), at(Vector3(-2.85 + k * 0.31, 2.4, 0), Vector3(10, 0, 0)), 0.008)
	var w: KitMesh.Builder = builder(103)
	w.box(DARK, Vector3(1.5, 0.14, 0.66), at(Vector3(0, 0.48, 0)), 0.02)
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.45, 0.45]:
			w.cyl(RUST, 0.21, 0.08, at(Vector3(x, 0.42, z - 0.04 * signf(z) - 0.04), Vector3(90, 0, 0)), 0.015, 18)
			w.cyl(IRON, 0.07, 0.12, at(Vector3(x, 0.42, z - 0.06), Vector3(90, 0, 0)), 0.01, 10)
		w.box(IRON, Vector3(0.09, 0.42, 0.5), at(Vector3(x * 1.35, 0.72, 0)), 0.015)
	# the tub: a V with two end plates
	for side: float in [-1.0, 1.0]:
		w.box(BLUE, Vector3(1.42, 0.78, 0.05), at(Vector3(0, 0.98, 0.37 * side), Vector3(32.0 * side, 0, 0)), 0.012)
		w.box("steel", Vector3(1.5, 0.06, 0.08), at(Vector3(0, 1.31, 0.58 * side)), 0.012)
		var plate := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.36, 0, 1), Vector3(0.36, 0.04, 1), Vector3(0, 0.04, 0)])
		w.add(BLUE, KitMesh.lathe(plate, 3), Transform3D(Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI).scaled(Vector3(1.75, 1.0, 1.75)), Vector3(0.69 * side - 0.02, 1.02, 0)))
		w.cyl(DARK, 0.09, 0.14, at(Vector3(0.75 * side + (0.0 if side > 0.0 else 0.14), 0.52, 0), Vector3(0, 0, 90)), 0.02, 12)
	_soil(w, Vector3(0, 1.24, 0), 0.68, 0.5)
	var rolls: Array = []
	for k: int in 4:
		rolls.append(at(Vector3([-1.55, -0.85, 0.35, 1.6][k], 0, 0)))
	(out["parts"] as Array).append(_part(w, rolls))
	_scatter(out["parts"][0], [POPPY], 15, Vector3(0, 1.23, 0), 0.62, 0.46, 0.62)


## A slag pot tipped over on its cradle, and a sheet of roof that came down on it.
static func _slag_pot(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 1.0, 0.95)
	for x: float in [-0.95, 0.95]:
		b.box(IRON, Vector3(0.14, 0.9, 0.2), at(Vector3(x, 0.45, -0.2)), 0.02)
		b.box(IRON, Vector3(0.18, 0.12, 1.5), at(Vector3(x, 0.07, 0)), 0.02)
		b.rod(IRON, Vector3(x, 0.12, 0.6), Vector3(x, 0.8, -0.15), 0.05, 7)
		b.cyl("steel", 0.11, 0.3, at(Vector3(x + 0.15, 0.85, -0.2), Vector3(0, 0, 90)), 0.02, 14)
	var pot := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0.03, 0), Vector3(0.6, 0.25, 0), Vector3(0.76, 0.65, 0), Vector3(0.8, 1.0, 1), Vector3(0.87, 1.02, 1), Vector3(0.87, 1.12, 1), Vector3(0.74, 1.12, 1), Vector3(0.7, 0.9, 1), Vector3(0, 0.9, 0)])
	var t: Transform3D = at(Vector3(0, 0.85, -0.2), Vector3(38, 0, 0)) * at(Vector3(0, -0.62, 0))
	b.add(RUST, KitMesh.lathe(pot, 26), t)
	b.add(SOIL, KitMesh.bevel_cylinder(0.72, 0.08, 0.03, 20), t * at(Vector3(0, 0.92, 0)))
	for k: int in 6:
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k).scaled(Vector3(0.3, 0.12, 0.22)), Vector3(-0.5 + k * 0.2, 0.05, 0.75 + 0.12 * sin(k * 2.0))))
	var sheet: KitMesh.Builder = builder(104)
	for k: int in 11:
		sheet.box(RUST if k % 3 else "paint:#5f3b2a", Vector3(0.17, 0.03 + 0.03 * (k % 2), 1.55), at(Vector3(-0.8 + k * 0.16, 0, 0)), 0.01)
	(out["parts"] as Array).append(_part(sheet, [at(Vector3(0.1, 1.42, 0.4), Vector3(32, 8, 5)), at(Vector3(1.45, 0.72, -0.35), Vector3(66, 90, 0))]))
	for k: int in 20:
		var a: float = k * 2.4
		var r: float = sqrt((k + 0.5) / 20.0) * 0.62
		(out["beds"] as Array).append([[POPPY, DAISY, "weed", DAISY][k % 4], t * Vector3(cos(a) * r, 0.94, sin(a) * r), 0.55, k % 4 != 2 and k % 5 != 0])
	for k: int in 5:
		(out["beds"] as Array).append([["fern", "weed"][k % 2], Vector3(-0.6 + k * 0.3, 0.02, 0.78), 0.34, false])


static func _cog(b: KitMesh.Builder, t: Transform3D, r: float, teeth: int, key: String) -> void:
	b.cyl(key, r, 0.12, t, 0.015, 24)
	b.cyl("steel", r * 0.28, 0.2, t * at(Vector3(0, -0.04, 0)), 0.02, 14)
	for k: int in teeth:
		var a: float = TAU * k / teeth
		b.box(key, Vector3(0.09, 0.11, 0.07), t * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (r + 0.03), 0.06, sin(a) * (r + 0.03))), 0.012)


## A gearbox as big as a piano, its lid up, and the foot pump that waters it.
static func _gearbox(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.2, 0.75)
	b.box(IRON, Vector3(2.0, 0.14, 1.12), at(Vector3(0, 0.07, 0)), 0.03)
	for z: float in [-0.47, 0.47]:
		b.box(GREEN, Vector3(1.86, 0.82, 0.1), at(Vector3(0, 0.55, z)), 0.03)
		for x: float in [-0.55, 0.4]:
			b.cyl(IRON, 0.2, 0.1, at(Vector3(x, 0.58, z + (0.03 if z > 0.0 else -0.13)), Vector3(90, 0, 0)), 0.02, 18)
			b.cyl("steel", 0.08, 0.2, at(Vector3(x, 0.58, z + (0.0 if z > 0.0 else -0.2)), Vector3(90, 0, 0)), 0.02, 12)
	for x: float in [-0.88, 0.88]:
		b.box(GREEN, Vector3(0.1, 0.82, 0.9), at(Vector3(x, 0.55, 0)), 0.03)
	for k: int in 9:
		b.cyl("steel", 0.03, 0.05, at(Vector3(-0.84 + k * 0.21, 0.95, 0.47)), 0.006, 6)
	b.box(GREEN, Vector3(1.9, 0.08, 1.04), at(Vector3(0, 1.4, -0.72), Vector3(-68, 0, 0)), 0.025)
	b.rod("steel", Vector3(-0.7, 0.95, -0.4), Vector3(-0.7, 1.45, -0.62), 0.025, 6)
	_soil(b, Vector3(0, 0.84, 0), 0.8, 0.42)
	_cog(b, at(Vector3(-0.42, 0.86, 0.02), Vector3(90, 0, 8)), 0.42, 18, RUST)
	_cog(b, at(Vector3(0.28, 0.84, -0.12), Vector3(90, 0, 0)), 0.27, 12, "steel")
	# the pump: a column with a spout, and its pedal
	b.cyl(IRON, 0.13, 0.9, at(Vector3(1.4, 0, 0.1)), 0.02, 14)
	b.add(RED, KitMesh.pebble(0), Transform3D(Basis.from_scale(Vector3(0.17, 0.14, 0.17)), Vector3(1.4, 0.95, 0.1)))
	b.tube(IRON, PackedVector3Array([Vector3(1.4, 0.82, 0.1), Vector3(1.2, 1.1, 0.08), Vector3(0.95, 1.16, 0.05), Vector3(0.78, 1.05, 0.02)]), 0.05, 8)
	if done:
		b.rod("glass", Vector3(0.78, 1.04, 0.02), Vector3(0.74, 0.86, 0.02), 0.022, 6)
	b.box(IRON, Vector3(0.95, 0.05, 0.75), at(Vector3(1.75, 0.03, 0.95)), 0.01)
	var pedal: KitMesh.Builder = builder(105)
	pedal.box("hazard", Vector3(0.8, 0.06, 0.62), Transform3D.IDENTITY, 0.012)
	pedal.rod("steel", Vector3(-0.3, 0, -0.25), Vector3(-0.42, 0.5, -0.75), 0.03, 6)
	var dips: Array = []
	for k: int in 4:
		dips.append(at(Vector3(1.75, 0.2 - 0.035 * k, 0.95), Vector3(-7 + 2.0 * k, 0, 0)))
	(out["parts"] as Array).append(_part(pedal, dips))
	_scatter(out, [ASTER, UMBEL], 9, Vector3(0.1, 0.83, 0.12), 0.75, 0.3, 0.46, "fern")


## Pulls an ellipse of a hull to a point at both ends.
static func _pointed(prim: Array) -> Array:
	var out: Array = prim.duplicate()
	var v: PackedVector3Array = (prim[0] as PackedVector3Array).duplicate()
	for k: int in v.size():
		var p: Vector3 = v[k]
		p.y += 0.2 * pow(absf(p.x), 3.0) * clampf(p.y * 2.0, 0.0, 1.0)
		p.z *= 1.0 - 0.45 * pow(absf(p.x), 2.0)
		v[k] = p
	out[0] = v
	return out


## A rowing boat from the barges, planted to the thwarts, under a gutter that drips.
static func _boat(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.55, 0.6)
	var hull := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.45, 0.02, 0), Vector3(0.8, 0.2, 0), Vector3(0.97, 0.5, 0), Vector3(1.0, 0.56, 1), Vector3(1.03, 0.6, 1), Vector3(0.95, 0.6, 1), Vector3(0.88, 0.4, 1), Vector3(0, 0.4, 0)])
	var t := Transform3D(Basis(Vector3.RIGHT, 0.06).scaled(Vector3(1.6, 1.0, 1.6)) * Basis.from_scale(Vector3(1.0, 1.0, 0.42)), Vector3(0, 0.03, 0))
	b.add(BLUE, _pointed(KitMesh.lathe(hull, 32)), t)
	var band := PackedVector3Array([Vector3(1.0, 0.52, 1), Vector3(1.05, 0.54, 1), Vector3(1.05, 0.62, 1), Vector3(0.95, 0.63, 1)])
	b.add(CREAM, _pointed(KitMesh.lathe(band, 32)), t)
	for x: float in [-0.75, 0.55]:
		b.box(WOOD, Vector3(0.24, 0.05, 1.08 - 0.25 * absf(x)), at(Vector3(x, 0.55, 0)), 0.01)
	_soil(b, Vector3(0, 0.47, 0), 1.25, 0.45)
	b.rod(WOOD, Vector3(-0.2, 0.62, 0.75), Vector3(1.75, 0.12, 0.95), 0.03, 7)
	b.box(WOOD, Vector3(0.5, 0.03, 0.17), at(Vector3(1.95, 0.08, 0.97), Vector3(0, -6, -14)), 0.01)
	# the gutter on its post
	b.rod(IRON, Vector3(-1.75, 0, -0.75), Vector3(-1.75, 1.95, -0.75), 0.045, 8)
	b.rod(RUST, Vector3(-2.2, 2.02, -1.1), Vector3(-0.75, 1.82, 0.02), 0.07, 9)
	b.rod("glass", Vector3(-0.75, 1.76, 0.02), Vector3(-0.75, 1.0 if done else 1.5, 0.02), 0.012, 5)
	var pail: KitMesh.Builder = builder(106)
	var side := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.15, 0, 1), Vector3(0.21, 0.32, 1), Vector3(0.225, 0.33, 1), Vector3(0.2, 0.33, 1), Vector3(0.145, 0.03, 1), Vector3(0, 0.03, 0)])
	pail.add("steel", KitMesh.lathe(side, 18), at(Vector3(0, -0.16, 0)))
	pail.tube(IRON, PackedVector3Array([Vector3(-0.21, 0.13, 0), Vector3(-0.16, 0.05, 0.2), Vector3(0, 0.0, 0.27), Vector3(0.16, 0.05, 0.2), Vector3(0.21, 0.13, 0)]), 0.012, 5)
	(out["parts"] as Array).append(_part(pail, [at(Vector3(-0.75, 0.75, 0.02), Vector3(180, 20, 0)), at(Vector3(-0.75, 0.745, 0.02), Vector3(0, 200, 5))]))
	_scatter(out, [ASTER, DAISY, LUPIN], 14, Vector3(0.15, 0.46, 0), 1.0, 0.36, 0.5)


## A casting ladle full of flowers that open at night, in the glare of a work lamp.
static func _ladle(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.95, 0.95)
	b.cyl("concrete", 0.85, 0.16, Transform3D.IDENTITY, 0.03, 20)
	var cup := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.58, 0, 1), Vector3(0.7, 1.0, 1), Vector3(0.78, 1.02, 1), Vector3(0.78, 1.12, 1), Vector3(0.62, 1.12, 1), Vector3(0.58, 0.95, 1), Vector3(0, 0.95, 0)])
	b.add(DARK, KitMesh.lathe(cup, 26), at(Vector3(0, 0.16, 0)))
	for y: float in [0.45, 0.95]:
		b.add(RUST, KitMesh.bevel_cylinder(0.635 + 0.11 * (y - 0.3), 0.1, 0.02, 26), at(Vector3(0, y, 0)))
	b.box(DARK, Vector3(0.3, 0.16, 0.32), at(Vector3(0, 1.2, 0.78), Vector3(-24, 0, 0)), 0.03)
	for x: float in [-1.0, 1.0]:
		b.cyl("steel", 0.1, 0.26, at(Vector3(0.88 * x + 0.13, 0.82, 0), Vector3(0, 0, 90)), 0.02, 14)
		b.box(YELLOW, Vector3(0.09, 1.5, 0.16), at(Vector3(0.93 * x, 1.4, -0.2), Vector3(-16, 0, 0)), 0.02)
	b.box(YELLOW, Vector3(1.98, 0.16, 0.18), at(Vector3(0, 2.14, -0.42), Vector3(-16, 0, 0)), 0.03)
	b.cyl("steel", 0.12, 0.1, at(Vector3(0, 2.28, -0.46), Vector3(74, 0, 0)), 0.02, 14)
	_soil(b, Vector3(0, 1.2, 0), 0.6, 0.6)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		b.rod(YELLOW, Vector3(1.75, 1.42, 0.75), Vector3(1.75 + cos(a) * 0.5, 0, 0.75 + sin(a) * 0.5), 0.026, 6)
	var head: KitMesh.Builder = builder(107)
	var bowl := PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0.12, -0.2, 1), Vector3(0.24, 0.05, 1), Vector3(0.27, 0.05, 1), Vector3(0.27, 0.09, 1), Vector3(0.22, 0.09, 1)])
	head.add(YELLOW, KitMesh.lathe(bowl, 20), at(Vector3.ZERO, Vector3(90, 0, 0)))
	head.add("trim:#ffe2a8", KitMesh.bevel_cylinder(0.215, 0.03, 0.01, 18), at(Vector3(0, 0, 0.04), Vector3(90, 0, 0)))
	head.rod(DARK, Vector3(-0.29, 0, 0), Vector3(-0.29, -0.2, -0.03), 0.018, 5)
	head.rod(DARK, Vector3(0.29, 0, 0), Vector3(0.29, -0.2, -0.03), 0.018, 5)
	head.rod(DARK, Vector3(-0.29, -0.2, -0.03), Vector3(0.29, -0.2, -0.03), 0.018, 5)
	(out["parts"] as Array).append(_part(head, [at(Vector3(1.75, 1.62, 0.75), Vector3(6, -113, 0)), at(Vector3(1.75, 1.62, 0.75), Vector3(52, 60, 0))]))
	_scatter(out, [DAISY, POPPY], 13, Vector3(0, 1.19, 0), 0.52, 0.52, 0.72)


## A window of the smelter hall laid on bricks: a cold frame, shut.
static func _window(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.15, 0.8)
	for k: int in 26:
		var row: int = k / 13
		var i: int = k % 13
		var p := Vector3(-0.78 + i * 0.31 + 0.15 * row, 0, 0.58) if i < 6 else (Vector3(-0.78 + (i - 6) * 0.31 + 0.15 * row, 0, -0.58) if i < 12 else Vector3(0.95, 0, 0))
		b.box([CLAY, "paint:#8f4a2d", "paint:#a9552f"][k % 3], Vector3(0.29, 0.15, 0.15), at(p + Vector3(0, 0.08 + row * 0.155, 0)), 0.012)
	for x: float in [-0.96, 0.96]:
		for k: int in 6:
			b.box([CLAY, "paint:#8f4a2d"][k % 2], Vector3(0.15, 0.15, 0.37), at(Vector3(x, 0.08 + (k / 3) * 0.155, -0.38 + (k % 3) * 0.38)), 0.012)
	_soil(b, Vector3(0, 0.2, 0), 0.85, 0.48)
	if done:
		b.rod(WOOD, Vector3(0.72, 0.3, 0.5), Vector3(0.74, 0.98, 0.42), 0.022, 6)
	var sash: KitMesh.Builder = builder(108)  # hinged at its back edge
	for x: float in [-0.98, -0.33, 0.33, 0.98]:
		sash.box(IRON, Vector3(0.06, 0.06, 1.34), at(Vector3(x, 0, 0.64)), 0.01)
	for z: float in [0.0, 0.64, 1.28]:
		sash.box(IRON, Vector3(2.02, 0.055, 0.06), at(Vector3(0, 0, z)), 0.01)
	for k: int in 6:
		if k != 4:  # one pane went long ago
			sash.box("glass", Vector3(0.6, 0.012, 0.58), at(Vector3(-0.655 + (k % 3) * 0.655, 0, 0.32 + (k / 3) * 0.64)), 0.003)
	(out["parts"] as Array).append(_part(sash, [at(Vector3(0, 0.345, -0.64)), at(Vector3(0, 0.345, -0.64), Vector3(-33, 0, 0))]))
	_scatter(out, [ASTER, DAISY], 15, Vector3(0, 0.19, 0.03), 0.75, 0.4, 0.34, "fern")


## A filing cabinet from the head office; what is in the drawers has not been filed.
static func _cabinet(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.6, 0.6)
	var t: Transform3D = at(Vector3(0, -0.03, 0), Vector3(-3, 0, 2.5))
	b.box(GREEN, Vector3(0.78, 0.06, 0.72), t * at(Vector3(0, 1.45, -0.12)), 0.012)
	b.box(GREEN, Vector3(0.78, 0.07, 0.72), t * at(Vector3(0, 0.04, -0.12)), 0.012)
	for x: float in [-0.375, 0.375]:
		b.box(GREEN, Vector3(0.03, 1.4, 0.72), t * at(Vector3(x, 0.74, -0.12)), 0.008)
	b.box(GREEN, Vector3(0.76, 1.4, 0.03), t * at(Vector3(0, 0.74, -0.47)), 0.008)
	b.box(DARK, Vector3(0.7, 1.36, 0.02), t * at(Vector3(0, 0.74, 0.0)), 0.004)
	var front := func(d: KitMesh.Builder, z: float) -> void:
		d.box("paint:#5a7763", Vector3(0.71, 0.42, 0.035), at(Vector3(0, 0, z)), 0.01)
		d.box("steel", Vector3(0.2, 0.03, 0.05), at(Vector3(0, -0.06, z + 0.035)), 0.008)
		d.box(CREAM, Vector3(0.18, 0.08, 0.02), at(Vector3(0, 0.08, z + 0.015)), 0.004)
	for k: int in 3:
		var d: KitMesh.Builder = builder(109 + k)
		front.call(d, 0.0)
		for x: float in [-0.33, 0.33]:
			d.box(IRON, Vector3(0.02, 0.24, 0.6), at(Vector3(x, -0.05, -0.32)), 0.004)
		d.box(SOIL, Vector3(0.63, 0.2, 0.58), at(Vector3(0, -0.06, -0.32)), 0.03)
		var y: float = 0.29 + k * 0.45
		var pull: float = [0.62, 0.42, 0.24][k]
		var poses: Array = []
		for s: int in 4:
			poses.append(t * at(Vector3(0, y, 0.26 + (pull if s > k else 0.0))))
		(out["parts"] as Array).append(_part(d, poses))
		for q: int in 5:
			(out["parts"][k]["beds"] as Array).append([[DAISY, LUPIN, ASTER][(k + q) % 3], Vector3(-0.24 + q * 0.12, 0.04, -0.08 - 0.1 * (q % 2)), 0.34 + 0.06 * k, true])
	_soil(b, t * Vector3(0, 1.52, -0.12), 0.32, 0.28, 5)
	for q: int in 6:
		(out["beds"] as Array).append([[UMBEL, ASTER, "fern"][q % 3], t * Vector3(-0.22 + 0.09 * q, 1.5, -0.12 + 0.12 * sin(q * 2.0)), 0.4, false])


## A short signal post and the climber that has slid off it.
static func _post(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.6, 0.6)
	b.cyl("concrete", 0.42, 0.24, Transform3D.IDENTITY, 0.03, 16)
	b.box(CREAM, Vector3(0.17, 2.7, 0.17), at(Vector3(0, 1.5, 0)), 0.02)
	for y: float in [0.6, 1.4, 2.2]:
		b.box(DARK, Vector3(0.19, 0.12, 0.19), at(Vector3(0, y, 0)), 0.015)
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.14, 0, 1), Vector3(0.05, 0.2, 1), Vector3(0, 0.3, 0)]), 10), at(Vector3(0, 2.84, 0)))
	b.box(RED, Vector3(1.15, 0.24, 0.05), at(Vector3(-0.6, 2.72, 0.13), Vector3(0, 0, -34)), 0.012)
	b.box(CREAM, Vector3(0.12, 0.25, 0.055), at(Vector3(-0.84, 2.88, 0.13), Vector3(0, 0, -34)), 0.006)
	b.cyl(DARK, 0.1, 0.16, at(Vector3(0.18, 2.5, 0.02), Vector3(90, 0, 0)), 0.02, 14)
	for k: int in 7:
		b.box(IRON, Vector3(0.44, 0.03, 0.03), at(Vector3(0, 0.55 + k * 0.3, -0.11)), 0.006)
	_soil(b, Vector3(0.1, 0.27, 0.12), 0.36, 0.34)
	var stem: KitMesh.Builder = builder(110)
	var pts := PackedVector3Array()
	for k: int in 25:
		var h: float = k * 0.095
		pts.append(Vector3(sin(h * 4.4) * 0.17, h, cos(h * 4.4) * 0.15))
	stem.tube("paint:#6b7a3c", pts, 0.028, 6)
	for k: int in 30:
		var p: Vector3 = pts[mini(24, 1 + k * 23 / 30)]
		var a: float = k * 2.4
		stem.add(["paint:#5f7f3a", "paint:#6f8f42", "paint:#4f7238"][k % 3], KitMesh.pebble(k % 4),
			Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.6).scaled(Vector3(0.12, 0.03, 0.15)), p + Vector3(cos(a), 0.1, sin(a)) * 0.11))
	(out["parts"] as Array).append(_part(stem, [at(Vector3(0.2, 0.26, 0.2), Vector3(84, 35, 0)), at(Vector3(0, 0.26, 0))]))
	for k: int in 14:
		var p: Vector3 = pts[mini(24, 4 + k * 20 / 14)]
		(out["beds"] as Array).append([ASTER, Vector3(p.x * 1.25, p.y + 0.12, p.z * 1.25), 0.34, true])
	for k: int in 5:
		(out["beds"] as Array).append([["weed", "fern"][k % 2], Vector3(cos(k * 1.3) * 0.3, 0.24, sin(k * 1.3) * 0.3), 0.36, false])


## A foreman's umbrella, open and upside down: it caught the rain and then everything else.
static func _umbrella(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.75, 0.75)
	for k: int in 6:
		b.add("paint:#6b4a38", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k).scaled(Vector3(0.26, 0.2, 0.24)), Vector3(cos(k * 1.05) * 0.5, 0.08, sin(k * 1.05) * 0.5)))
	var t: Transform3D = at(Vector3(0, 0.12, 0), Vector3(7, 0, -9))
	var cloth := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.4, 0.06, 0), Vector3(0.8, 0.27, 0), Vector3(1.08, 0.6, 1), Vector3(1.06, 0.6, 1), Vector3(0.78, 0.3, 0), Vector3(0.4, 0.1, 0), Vector3(0, 0.05, 0)])
	b.add("paint:#7a2f2a", KitMesh.lathe(cloth, 8), t)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var out_way := Vector3(cos(a), 0, sin(a))
		b.tube("steel", PackedVector3Array([t * Vector3(0, 0.08, 0), t * (out_way * 0.42 + Vector3(0, 0.12, 0)), t * (out_way * 0.8 + Vector3(0, 0.32, 0)), t * (out_way * 1.1 + Vector3(0, 0.63, 0))]), 0.014, 5)
		b.add(YELLOW, KitMesh.pebble(k % 4), t * Transform3D(Basis.from_scale(Vector3.ONE * 0.03), out_way * 1.1 + Vector3(0, 0.63, 0)))
	b.rod("steel", t * Vector3.ZERO, t * Vector3(0, 1.25, 0), 0.022, 7)
	var hook := PackedVector3Array()
	for k: int in 9:
		var a: float = PI * k / 8.0
		hook.append(t * Vector3(-0.1 + cos(a) * 0.1, 1.42 + sin(a) * 0.1, 0))
	hook.insert(0, t * Vector3(0, 1.2, 0))
	b.tube(WOOD_DARK, hook, 0.03, 7)
	b.add(SOIL, KitMesh.bevel_cylinder(0.66, 0.08, 0.03, 18), t * at(Vector3(0, 0.18, 0)))
	_scatter(out, [DAISY, UMBEL], 14, Vector3(0.02, 0.32, 0.02), 0.62, 0.62, 0.52)


## A potter's jar as tall as Lumi, with a piece out of its side.
static func _jar(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.95, 0.95)
	var side := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.48, 0, 1), Vector3(0.68, 0.25, 0), Vector3(0.8, 0.6, 0), Vector3(0.74, 0.98, 0), Vector3(0.58, 1.2, 0), Vector3(0.6, 1.28, 1), Vector3(0.68, 1.32, 1), Vector3(0.66, 1.38, 1), Vector3(0.52, 1.36, 1), Vector3(0.5, 1.2, 1), Vector3(0, 1.2, 0)])
	b.add(CLAY, KitMesh.lathe(side, 26), Transform3D.IDENTITY)
	for y: float in [0.62, 0.7]:
		b.tube("paint:#e0c9a0", _ring(0.802, y, 26), 0.014, 5)
	# the gap, looking at the pad: dark soil behind a broken edge
	for k: int in 7:
		var a: float = TAU * k / 7.0
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis.from_scale(Vector3(0.17, 0.16, 0.08)), Vector3(cos(a) * 0.17, 0.38 + sin(a) * 0.19, 0.72)))
		b.add("paint:#8f4a2d", KitMesh.pebble((k + 1) % 4), Transform3D(Basis(Vector3.BACK, a).scaled(Vector3(0.09, 0.05, 0.05)), Vector3(cos(a) * 0.3, 0.38 + sin(a) * 0.31, 0.75 - 0.08 * absf(cos(a)))))
	for k: int in 8:
		b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k).scaled(Vector3(0.24, 0.12, 0.2)), Vector3(-0.35 + 0.1 * k, 0.04, 0.95 + 0.14 * sin(k * 2.2))))
	b.add(CLAY, KitMesh.lathe(PackedVector3Array([Vector3(0.62, 0, 1), Vector3(0.68, 0.34, 1), Vector3(0.64, 0.34, 1), Vector3(0.58, 0, 1)]), 8, 50.0), at(Vector3(0.6, 0.06, 0.55), Vector3(-84, 20, 0)))
	for k: int in 2:  # half the wall for each armful
		var wall: KitMesh.Builder = builder(130 + k)
		_brick_wall(wall, k * 6)
		var up: Transform3D = at(Vector3(0, k * 0.31, 0))
		var flat: Transform3D = up * Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3(0, 0, 0.9))
		(out["parts"] as Array).append(_part(wall, [flat, up if k == 0 else flat, up]))
	_soil(b, Vector3(0, 1.24, 0), 0.5, 0.5)
	_scatter(out, [POPPY, UMBEL, DAISY], 11, Vector3(0, 1.23, 0), 0.46, 0.46, 0.66)


## Two rows of bricks; salt: which ones.
static func _brick_wall(b: KitMesh.Builder, salt: int) -> void:
	for k: int in 6:
		var row: int = k / 3
		b.box([CLAY, "paint:#8f4a2d", "paint:#a9552f"][(k * 2 + row + salt) % 3], Vector3(0.29, 0.15, 0.18), at(Vector3(-0.3 + (k % 3) * 0.3 + 0.07 * (row % 2), 0.08 + row * 0.155, 0.93), Vector3(0, 4.0 * sin((k + salt) * 3.0), 0)), 0.014)


## One bucket of the great wheel, planted, at the end of a gutter that has silted up.
static func _digger(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.1, 0.95)
	var t := Transform3D(Basis(Vector3.RIGHT, -0.12).scaled(Vector3.ONE * 1.75), Vector3(0, 0.02, 0))
	Props._bucket(b, t)
	_soil(b, Vector3(0, 0.78, 0.02), 0.72, 0.52)
	# half pipes on low trestles, from the drain to the bucket
	for k: int in 4:
		var x: float = 1.55 + k * 1.3
		var gutter := PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.17, 1.3, 1), Vector3(0.14, 1.3, 1), Vector3(0.14, 0, 1)])
		b.add(RUST, KitMesh.lathe(gutter, 10, 180.0), Transform3D(Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI * 0.5), Vector3(x - 0.65, 0.2, 0)))
		if done:
			b.box("glass", Vector3(1.3, 0.02, 0.22), at(Vector3(x, 0.13, 0)), 0.004)
	b.cyl(IRON, 0.2, 0.75, at(Vector3(6.3, 0, 0)), 0.03, 14)
	b.tube(IRON, PackedVector3Array([Vector3(6.3, 0.6, 0), Vector3(6.05, 0.62, 0), Vector3(5.95, 0.5, 0), Vector3(5.94, 0.36, 0)]), 0.06, 8)
	b.rod("glass", Vector3(5.94, 0.36, 0), Vector3(5.94, 0.14, 0), 0.02, 6)
	_scatter(out, [POPPY, DAISY], 14, Vector3(0, 0.77, 0.02), 0.66, 0.46, 0.58)


## A clot of stones in the gutter (13), and where it lies.
static func clot(k: int) -> Node3D:
	var b: KitMesh.Builder = builder(120 + k)
	for q: int in 5:
		b.add(["paint:#6b4a38", SOIL, "paint:#8a6a58"][q % 3], KitMesh.pebble(q % 4),
			Transform3D(Basis(Vector3.UP, q * 1.4).scaled(Vector3(0.17, 0.13, 0.15)), Vector3(cos(q * 1.3) * 0.13, 0.05 + 0.03 * (q % 2), sin(q * 1.3) * 0.1)))
	return done_with(b)


static func clot_at(k: int) -> Vector3:
	return Vector3(1.7 + k * 1.2, 0.16, 0)


## An engine block, a flower to a cylinder.
static func _engine(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	for z: float in [-0.42, 0.42]:
		b.box(WOOD_DARK, Vector3(2.3, 0.16, 0.2), at(Vector3(0, 0.08, z)), 0.02)
	b.box(IRON, Vector3(1.75, 0.3, 0.6), at(Vector3(0, 0.32, 0)), 0.05)
	b.box(RED, Vector3(2.0, 0.5, 0.86), at(Vector3(0, 0.68, 0)), 0.06)
	for side: float in [-1.0, 1.0]:
		var bank: Transform3D = at(Vector3(0, 0.98, 0.3 * side), Vector3(30.0 * side, 0, 0))
		b.box(RED, Vector3(2.0, 0.36, 0.46), bank, 0.04)
		b.box("steel", Vector3(1.96, 0.03, 0.42), bank * at(Vector3(0, 0.19, 0)), 0.006)
		for k: int in 4:
			var hole: Vector3 = Vector3(-0.72 + k * 0.48, 0.2, 0)
			b.cyl(DARK, 0.165, 0.02, bank * at(hole), 0.004, 18)
			b.cyl(SOIL, 0.14, 0.03, bank * at(hole), 0.004, 14)
			(out["beds"] as Array).append([[LUPIN, POPPY, ASTER][(k + int(side)) % 3], bank * hole, 0.55, (k + int(side + 1.0)) % 3 != 0])
		for k: int in 5:
			b.cyl("steel", 0.03, 0.06, bank * at(Vector3(-0.96 + k * 0.48, 0.2, 0.17)), 0.005, 6)
	b.cyl("steel", 0.3, 0.09, at(Vector3(1.12, 0.6, 0), Vector3(0, 0, 90)), 0.02, 22)
	b.cyl(DARK, 0.1, 0.14, at(Vector3(1.15, 0.6, 0), Vector3(0, 0, 90)), 0.02, 12)
	b.box(CREAM, Vector3(0.36, 0.13, 0.02), at(Vector3(0.5, 0.7, 0.435)), 0.005)
	for k: int in 5:
		(out["beds"] as Array).append([["fern", "weed"][k % 2], Vector3(-1.1 + k * 0.5, 0.0, 0.68 + 0.1 * sin(k * 2.0)), 0.4, false])
	b.rod(IRON, Vector3(-1.45, 0, 0.15), Vector3(-1.45, 1.95, 0.15), 0.035, 8)
	b.tube(IRON, PackedVector3Array([Vector3(-1.45, 1.93, 0.15), Vector3(-1.35, 2.05, 0.15), Vector3(-1.12, 2.05, 0.15), Vector3(-1.02, 1.95, 0.15)]), 0.025, 7)
	if done:
		_storm_lamp(b, at(Vector3(-1.02, 1.5, 0.15)))


static func _storm_lamp(b: KitMesh.Builder, t: Transform3D) -> void:
	b.cyl(DARK, 0.13, 0.08, t, 0.015, 14)
	b.cyl("trim:#ffb45a", 0.085, 0.2, t * at(Vector3(0, 0.08, 0)), 0.02, 12)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.4
		b.rod(DARK, t * Vector3(cos(a) * 0.12, 0.06, sin(a) * 0.12), t * Vector3(cos(a) * 0.1, 0.3, sin(a) * 0.1), 0.012, 5)
	b.add(DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.14, 0, 1), Vector3(0.05, 0.1, 1), Vector3(0, 0.12, 0)]), 14), t * at(Vector3(0, 0.29, 0)))
	b.tube("steel", PackedVector3Array([t * Vector3(-0.1, 0.3, 0), t * Vector3(-0.08, 0.44, 0), t * Vector3(0, 0.5, 0), t * Vector3(0.08, 0.44, 0), t * Vector3(0.1, 0.3, 0)]), 0.01, 5)


## A rose of the rolling mill: a bush that has steel ribbon round it, and the spindle it belongs on.
static func _ribbon(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.7, 0.7)
	b.cyl(RUST, 0.5, 0.34, Transform3D.IDENTITY, 0.03, 22)
	_soil(b, Vector3(0, 0.36, 0), 0.45, 0.45)
	b.cyl(IRON, 0.42, 0.1, at(Vector3(1.75, 0, -0.5)), 0.02, 18)
	b.cyl("steel", 0.1, 1.15, at(Vector3(1.75, 0.1, -0.5)), 0.02, 12)
	for k: int in 3:
		var ring: KitMesh.Builder = builder(140 + k)
		var pts := PackedVector3Array()
		for q: int in 27:
			var a: float = TAU * q / 24.0
			pts.append(Vector3(cos(a) * (1.0 + 0.05 * sin(q * 1.7)), 0.09 * sin(a * 2.0 + k), sin(a) * (1.0 + 0.05 * cos(q * 2.3))))
		for q: int in 26:
			var mid: Vector3 = (pts[q] + pts[q + 1]) * 0.5
			var way: Vector3 = pts[q + 1] - pts[q]
			ring.box("steel" if q % 5 else BLUE, Vector3(way.length() + 0.02, 0.12, 0.012), Transform3D(Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP)), mid), 0.003)
		var from: Transform3D = at(Vector3(0, 0.55 + 0.32 * k, 0), Vector3([14, -20, 17][k], 50 * k, [-12, 9, 15][k]))
		var to := Transform3D(Basis.from_scale(Vector3(0.24 + 0.03 * k, 0.9, 0.24 + 0.03 * k)), Vector3(1.75, 0.26 + 0.15 * k, -0.5))
		var poses: Array = []
		for s: int in 4:
			poses.append(to if s > 2 - k else from)  # the top one comes off first
		(out["parts"] as Array).append(_part(ring, poses))
	(out["beds"] as Array).append(["bush_a", Vector3(0, 0.3, 0), 0.62, false])
	for k: int in 15:
		var a: float = k * 2.4
		(out["beds"] as Array).append([[POPPY, ASTER][k % 2], Vector3(cos(a) * 0.42, 0.42 + 0.035 * k, sin(a) * 0.42), 0.4, k % 5 != 0])


## Slag glass in the shape of a bed, and a mirror that can bring it some sun.
static func _glass(b: KitMesh.Builder, out: Dictionary) -> void:
	for k: int in 13:
		var a: float = TAU * k / 13.0
		b.add(["paint:#1f2b30", "paint:#26383c", "paint:#18211f"][k % 3], KitMesh.pebble(k % 4),
			Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.25).scaled(Vector3(0.24, 0.26 + 0.1 * (k % 3), 0.3)), Vector3(cos(a) * 0.78, 0.14, sin(a) * 0.78)))
	_soil(b, Vector3(0, 0.24, 0), 0.72, 0.72)
	b.cyl(IRON, 0.32, 0.08, at(Vector3(-1.75, 0, 0.5)), 0.02, 16)
	b.rod(IRON, Vector3(-1.75, 0.06, 0.5), Vector3(-1.75, 0.75, 0.5), 0.045, 8)
	var mirror: KitMesh.Builder = builder(150)
	mirror.tube(YELLOW, PackedVector3Array([Vector3(-0.5, 0.42, 0), Vector3(-0.5, 0.05, 0), Vector3(0, -0.08, 0), Vector3(0.5, 0.05, 0), Vector3(0.5, 0.42, 0)]), 0.03, 7)
	mirror.cyl(DARK, 0.46, 0.05, at(Vector3(0, 0.45, -0.03), Vector3(76, 0, 0)), 0.012, 26)
	mirror.cyl("steel", 0.4, 0.06, at(Vector3(0, 0.45, -0.02), Vector3(76, 0, 0)), 0.01, 26)
	mirror.cyl("paint:#dfe9ea", 0.38, 0.012, at(Vector3(0, 0.465, 0.04), Vector3(76, 0, 0)), 0.003, 26)
	var turns: Array = []
	for k: int in 4:
		turns.append(Transform3D(Basis(Vector3.UP, deg_to_rad([-40.0, 10.0, 60.0, 106.0][k])), Vector3(-1.75, 0.8, 0.5)))
	(out["parts"] as Array).append(_part(mirror, turns))
	# the patch of light it throws, coming round to the bed
	var patch := Node3D.new()
	patch.add_child(_light_patch())
	var falls: Array = []
	for k: int in 4:
		falls.append(at([Vector3(-2.7, 0.03, 1.75), Vector3(-1.45, 0.03, 2.1), Vector3(-0.3, 0.03, 1.5), Vector3(0, 0.36, 0.1)][k]))
	(out["parts"] as Array).append({"node": patch, "poses": falls, "beds": []})
	_scatter(out, [ASTER, LUPIN, UMBEL], 15, Vector3(0, 0.24, 0), 0.62, 0.62, 0.46, "fern")


## What a mirror throws on the ground: a soft round of light, added to what is there.
static func _light_patch() -> MeshInstance3D:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	fade.gradient.colors = PackedColorArray([Color(0.3, 0.27, 0.18), Color(0.22, 0.19, 0.12), Color.BLACK])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true  # added light: thick air would show its whole card
	mat.albedo_texture = fade
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.3, 1.3)
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEE_M
	return mi


## An engine's driving wheel lying flat: a bed between every two spokes.
static func _wheel(b: KitMesh.Builder, out: Dictionary, done: bool) -> void:
	_foot(b, 1.15, 1.15)
	if done:  # watered, and the can stays with it
		_can(b, at(Vector3(1.55, 0, 0.5), Vector3(0, 140, 0)))
	b.cyl("paint:#291c15" if done else "paint:#5a4030", 1.0, 0.26, Transform3D.IDENTITY, 0.03, 26)
	var rim := PackedVector3Array([Vector3(1.12, 0, 1), Vector3(1.12, 0.32, 1), Vector3(1.18, 0.33, 1), Vector3(1.18, 0.4, 1), Vector3(0.96, 0.4, 1), Vector3(0.96, 0.1, 1)])
	b.add(RUST, KitMesh.lathe(rim, 32), Transform3D.IDENTITY)
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.965, 0.405, 1), Vector3(1.05, 0.41, 1), Vector3(1.05, 0.4, 1)]), 32), Transform3D.IDENTITY)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		b.box(RED, Vector3(0.8, 0.12, 0.09), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.58, 0.32, sin(a) * 0.58)), 0.025)
		var m: float = a + TAU / 20.0
		(out["beds"] as Array).append([[POPPY, DAISY, ASTER, UMBEL][k % 4], Vector3(cos(m) * 0.7, 0.26, sin(m) * 0.7), 0.5, k % 3 != 0])
		(out["beds"] as Array).append([["weed", "fern"][k % 2], Vector3(cos(m) * 0.45, 0.26, sin(m) * 0.45), 0.28, false])
	b.cyl(RED, 0.24, 0.34, at(Vector3(0, 0.14, 0)), 0.03, 18)
	b.cyl("steel", 0.11, 0.12, at(Vector3(0, 0.42, 0)), 0.02, 14)
	b.box(RED, Vector3(0.5, 0.14, 0.62), at(Vector3(-0.72, 0.36, 0)), 0.05)


## Seven pipes in a row with sweet peas in their mouths, and one valve that has never been shut.
static func _organ(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 1.4, 0.55)
	b.box("paint:#6f4a3a", Vector3(2.5, 0.42, 0.75), at(Vector3(0, 0.21, 0)), 0.03)
	b.box("concrete", Vector3(2.62, 0.09, 0.86), at(Vector3(0, 0.45, 0)), 0.02)
	for k: int in 7:
		var x: float = -1.02 + k * 0.34
		var h: float = [1.0, 1.35, 1.7, 1.95, 1.6, 1.25, 0.9][k]
		var r: float = 0.13 + 0.012 * (3 - absi(k - 3))
		var tube := PackedVector3Array([Vector3(r, 0, 1), Vector3(r, h, 1), Vector3(r + 0.035, h, 1), Vector3(r + 0.035, h + 0.07, 1), Vector3(r - 0.03, h + 0.07, 1), Vector3(r - 0.03, h - 0.05, 1), Vector3(0, h - 0.05, 0)])
		b.add(["paint:#b9763a", RUST, GREEN][k % 3], KitMesh.lathe(tube, 16), at(Vector3(x, 0.48, -0.12)))
		b.box(DARK, Vector3(r * 1.1, 0.16, 0.05), at(Vector3(x, 0.8, -0.12 + r)), 0.02)
		for q: int in 2:
			(out["beds"] as Array).append([[LUPIN, ASTER, UMBEL][(k + q) % 3], Vector3(x + 0.05 * (q * 2 - 1), 0.48 + h, -0.12 + 0.04 * q), 0.48, q == 1 or k % 3 == 1])
	for k: int in 5:
		(out["beds"] as Array).append([["fern", "weed"][k % 2], Vector3(-1.0 + k * 0.5, 0.48, 0.2), 0.32, false])
	b.rod(IRON, Vector3(1.45, 0, 0.2), Vector3(1.45, 0.92, 0.2), 0.06, 9)
	b.rod(IRON, Vector3(1.45, 0.72, 0.2), Vector3(1.1, 0.72, 0.2), 0.05, 9)
	var valve: KitMesh.Builder = builder(160)
	_hand_wheel(valve, 0.2, YELLOW)
	(out["parts"] as Array).append(_part(valve, [at(Vector3(1.45, 1.0, 0.2)), at(Vector3(1.45, 0.98, 0.2), Vector3(0, 80, 0)), at(Vector3(1.45, 0.96, 0.2), Vector3(0, 160, 0))]))
	var jet: KitMesh.Builder = builder(161)
	for k: int in 5:
		var pts := PackedVector3Array()
		var way: float = -0.5 + k * 0.25
		for q: int in 7:
			var s: float = q / 6.0
			pts.append(Vector3(-0.2 * s + way * 0.3 * s, 0.75 * s - 1.4 * s * s, (0.45 + 0.12 * (k % 2)) * s))
		jet.tube("glass", pts, 0.02, 5)
	(out["parts"] as Array).append(_part(jet, [at(Vector3(1.1, 0.75, 0.24)), Transform3D(Basis.from_scale(Vector3(0.8, 0.5, 0.55)), Vector3(1.1, 0.75, 0.24)), Transform3D(Basis.from_scale(Vector3(0.2, 0.25, 0.12)), Vector3(1.1, 0.75, 0.24))]))


## The head of an old court lantern, set down without its glass.
static func _lantern(b: KitMesh.Builder, out: Dictionary) -> void:
	_foot(b, 0.95, 0.95)
	b.cyl(IRON, 0.86, 0.22, Transform3D.IDENTITY, 0.03, 6)
	_soil(b, Vector3(0, 0.27, 0), 0.62, 0.62)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		var n: float = TAU * (k + 1) / 6.0
		b.rod(IRON, Vector3(cos(a) * 0.76, 0.2, sin(a) * 0.76), Vector3(cos(a) * 0.86, 1.55, sin(a) * 0.86), 0.04, 7)
		b.rod(IRON, Vector3(cos(a) * 0.86, 1.53, sin(a) * 0.86), Vector3(cos(n) * 0.86, 1.53, sin(n) * 0.86), 0.035, 6)
		b.rod(IRON, Vector3(cos(a) * 0.8, 0.8, sin(a) * 0.8), Vector3(cos(n) * 0.8, 0.8, sin(n) * 0.8), 0.018, 5)
	b.box("glass", Vector3(0.7, 0.66, 0.012), Transform3D(Basis(Vector3.UP, PI / 3.0), Vector3(0.62, 1.15, 0.36)), 0.003)  # one pane left
	b.add("paint:#8a3329", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(1.05, 0, 1), Vector3(0.98, 0.1, 1), Vector3(0.3, 0.5, 1), Vector3(0.18, 0.55, 1), Vector3(0.16, 0.68, 1), Vector3(0, 0.7, 0)]), 6), at(Vector3(0, 1.57, 0)))
	b.tube(YELLOW, PackedVector3Array([Vector3(-0.13, 2.22, 0), Vector3(-0.12, 2.38, 0), Vector3(0, 2.46, 0), Vector3(0.12, 2.38, 0), Vector3(0.13, 2.22, 0)]), 0.025, 7)
	_scatter(out, [UMBEL, DAISY, LUPIN], 15, Vector3(0, 0.26, 0), 0.56, 0.56, 0.62, "fern")


# --- What is carried --------------------------------------------------------------------------------

## The thing where it lies; taken: what is left there while it is over Lumi's head.
static func thing(site: int, taken: bool, trips_left: int) -> Node3D:
	var b: KitMesh.Builder = builder(200 + site)
	match site:
		1:
			for k: int in 5:
				b.box([CLAY, "paint:#8f4a2d"][k % 2], Vector3(0.3, 0.14, 0.18), at(Vector3(-0.35 + 0.2 * k, 0.07, 0.75 + 0.1 * sin(k * 2.0)), Vector3(0, k * 37.0, 0)), 0.012)
			if not taken:
				_door(b, at(Vector3(0, 0.16, 0.85), Vector3(-83, 0, 0)))
		12:
			b.box(WOOD_DARK, Vector3(1.1, 0.08, 0.8), at(Vector3(0, 0.06, 0)), 0.012)
			for k: int in trips_left * 9:
				b.box([CLAY, "paint:#8f4a2d", "paint:#a9552f"][k % 3], Vector3(0.29, 0.14, 0.17), at(Vector3(-0.32 + (k % 3) * 0.32, 0.18 + (k / 9) * 0.15, -0.22 + ((k / 3) % 3) * 0.22), Vector3(0, 5.0 * sin(k * 2.7), 0)), 0.012)
		14:
			b.box(WOOD, Vector3(0.75, 0.42, 0.55), at(Vector3(0, 0.21, 0), Vector3(0, 12, 0)), 0.02)
			for z: float in [-0.2, 0.2]:
				b.box(WOOD_DARK, Vector3(0.78, 0.06, 0.03), at(Vector3(0, 0.2, z * 1.4), Vector3(0, 12, 0)), 0.006)
			if not taken:
				_storm_lamp(b, at(Vector3(0.05, 0.43, 0)))
		17:
			b.cyl("concrete", 0.5, 0.12, Transform3D.IDENTITY, 0.03, 18)
			b.rod(IRON, Vector3(-0.15, 0.1, -0.15), Vector3(-0.15, 1.25, -0.15), 0.06, 9)
			b.tube(IRON, PackedVector3Array([Vector3(-0.15, 1.2, -0.15), Vector3(-0.12, 1.34, -0.1), Vector3(0.0, 1.36, 0.02), Vector3(0.08, 1.24, 0.1), Vector3(0.09, 1.1, 0.11)]), 0.04, 8)
			b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0, 1), Vector3(0.08, 0.05, 1), Vector3(0, 0.06, 0)]), 6), at(Vector3(-0.15, 1.36, -0.15)))
			if not taken:
				_can(b, at(Vector3(0.12, 0.12, 0.14)))
	return done_with(b)


static func _can(b: KitMesh.Builder, t: Transform3D) -> void:
	b.add(GREEN, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0, 1), Vector3(0.2, 0.26, 1), Vector3(0.12, 0.36, 1), Vector3(0.07, 0.38, 1), Vector3(0.07, 0.44, 1), Vector3(0, 0.44, 0)]), 18), t)
	b.rod("steel", t * Vector3(0.14, 0.12, 0), t * Vector3(0.52, 0.48, 0), 0.022, 7)
	b.tube(DARK, PackedVector3Array([t * Vector3(-0.19, 0.06, 0), t * Vector3(-0.34, 0.14, 0), t * Vector3(-0.32, 0.32, 0), t * Vector3(-0.12, 0.36, 0)]), 0.018, 6)


## Over Lumi's head.
static func load_of(site: int) -> Node3D:
	var b: KitMesh.Builder = builder(230 + site)
	match site:
		1:
			_door(b, at(Vector3(0.95, 0.05, 0), Vector3(-90, 0, 90)))
		12:
			for k: int in 9:
				b.box([CLAY, "paint:#8f4a2d", "paint:#a9552f"][k % 3], Vector3(0.29, 0.14, 0.17), at(Vector3(-0.3 + (k % 3) * 0.3, 0.08 + (k / 6) * 0.15, -0.1 + ((k / 3) % 2) * 0.19)), 0.012)
		14:
			_storm_lamp(b, at(Vector3(0, 0.02, 0)))
		17:
			_can(b, at(Vector3(0, 0.02, 0)))
	return done_with(b)


# --- What comes of it ------------------------------------------------------------------------------

## The little slate with the garden's number.
static func plate(number: int) -> Node3D:
	var b: KitMesh.Builder = builder(300)
	b.rod(WOOD_DARK, Vector3(0, -0.1, -0.02), Vector3(0, 0.6, -0.02), 0.022, 6)
	b.box(SLATE, Vector3(0.42, 0.26, 0.03), at(Vector3(0, 0.6, 0.02), Vector3(-10, 0, 0)), 0.006)
	b.box(WOOD, Vector3(0.46, 0.03, 0.045), at(Vector3(0, 0.735, 0), Vector3(-10, 0, 0)), 0.006)
	b.box(WOOD, Vector3(0.46, 0.03, 0.045), at(Vector3(0, 0.465, 0.045), Vector3(-10, 0, 0)), 0.006)
	var root: Node3D = done_with(b)
	root.add_child(chalk(str(number), 0.17, at(Vector3(0, 0.6, 0.04), Vector3(-10, 0, 0)), 40.0))
	return root


## Chalk writing, tall_m high.
static func chalk(text: String, tall_m: float, t: Transform3D, see_m: float = 60.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = tall_m / 64.0
	l.modulate = Color(0.9, 0.9, 0.84, 0.92)
	l.shaded = true
	l.double_sided = false
	l.transform = t
	l.visibility_range_end = see_m
	return l


## The chalkboard at Cinder Gate. rows: what is written in each line, in two columns of ten.
static func board(header: String, rows: PackedStringArray, foot: String) -> Node3D:
	var b: KitMesh.Builder = builder(301)
	for x: float in [-1.5, 1.5]:
		b.box(WOOD_DARK, Vector3(0.1, 2.35, 0.1), at(Vector3(x, 1.17, 0)), 0.015)
		b.rod(WOOD_DARK, Vector3(x, 1.7, -0.03), Vector3(x, 0, -0.75), 0.035, 7)
		b.box(WOOD_DARK, Vector3(0.12, 0.08, 1.0), at(Vector3(x, 0.04, -0.2)), 0.015)
	b.box(SLATE, Vector3(2.95, 1.55, 0.05), at(Vector3(0, 1.45, 0)), 0.008)
	for y: float in [0.65, 2.25]:
		b.box(WOOD, Vector3(3.1, 0.08, 0.09), at(Vector3(0, y, 0.01)), 0.012)
	b.box(WOOD, Vector3(2.2, 0.03, 0.14), at(Vector3(0, 0.7, 0.09)), 0.008)
	for k: int in 3:
		b.rod(CREAM, Vector3(-0.8 + k * 0.17, 0.73, 0.08 + 0.02 * k), Vector3(-0.7 + k * 0.17, 0.73, 0.1), 0.012, 6)
	b.box("paint:#5a4a3c", Vector3(0.22, 0.07, 0.09), at(Vector3(0.75, 0.75, 0.09)), 0.015)
	for x: float in [0.0]:
		b.box("paint:#59605c", Vector3(0.008, 1.12, 0.004), at(Vector3(x, 1.37, 0.027)), 0.001)
	b.box("paint:#7d857f", Vector3(2.7, 0.008, 0.004), at(Vector3(0, 1.98, 0.027)), 0.001)
	var root: Node3D = done_with(b)
	root.add_child(chalk(header, 0.16, at(Vector3(0, 2.1, 0.032))))
	for col: int in 2:
		var text: String = "\n".join(rows.slice(col * 10, col * 10 + 10))
		if text == "":
			continue
		var l: Label3D = chalk(text, 0.085, at(Vector3(-1.4 + col * 1.44, 1.94, 0.032)), 30.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		root.add_child(l)
	if foot != "":
		root.add_child(chalk(foot, 0.08, at(Vector3(0, 0.84, 0.032)), 30.0))
	return root


## Lantern Court's stepped shelf: a numbered pot for each garden, and the broom of whoever set it up.
## pots: the garden of each (its colours), at most twenty.
static func shelf(pots: Array, data: Dictionary) -> Node3D:
	var b: KitMesh.Builder = builder(302)
	var out: Dictionary = {"beds": []}
	for step: int in 3:
		var y: float = 0.3 + step * 0.42
		var z: float = 0.42 - step * 0.42
		b.box(WOOD, Vector3(3.6, 0.06, 0.42), at(Vector3(0, y, z)), 0.01)
		for x: float in [-1.7, 0.0, 1.7]:
			b.box(IRON, Vector3(0.06, y, 0.34), at(Vector3(x, y * 0.5, z)), 0.01)
	var tints: Array[Color] = []
	for k: int in pots.size():
		var step: int = 0 if k < 7 else (1 if k < 14 else 2)
		var i: int = k - step * 7
		var p := Vector3(-1.53 + i * 0.51, 0.33 + step * 0.42, 0.42 - step * 0.42)
		b.add(CLAY if k % 3 else "paint:#8f4a2d", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0, 1), Vector3(0.145, 0.2, 1), Vector3(0.165, 0.2, 1), Vector3(0.165, 0.25, 1), Vector3(0.13, 0.25, 1), Vector3(0, 0.23, 0)]), 14), at(p))
		b.cyl(SOIL, 0.13, 0.02, at(p + Vector3(0, 0.22, 0)), 0.004, 12)
		b.box(CREAM, Vector3(0.15, 0.09, 0.012), at(p + Vector3(0, 0.12, 0.135), Vector3(-12, 0, 0)), 0.003)
		(out["beds"] as Array).append([[DAISY, POPPY, ASTER, LUPIN, UMBEL][k % 5], p + Vector3(0, 0.23, 0), 0.4, true])
		var bloom: Array = data["gardens"][str(pots[k])]["bloom"]
		tints.append(Color(str(bloom[0])))
	b.rod(WOOD, Vector3(2.05, 0.1, 0.1), Vector3(1.92, 1.55, -0.25), 0.02, 6)
	b.box("paint:#b08a4a", Vector3(0.36, 0.2, 0.09), at(Vector3(2.06, 0.1, 0.1), Vector3(14, 0, 4)), 0.02)
	_storm_lamp(b, at(Vector3(1.5, 1.17, -0.42)))
	var root: Node3D = done_with(b)
	for k: int in pots.size():
		var bed: Array = out["beds"][k]
		root.add_child(chalk(str(int(data["counted"]) + 1 + k), 0.07, at((bed[1] as Vector3) + Vector3(0, -0.11, 0.146), Vector3(-12, 0, 0)), 18.0))
		(root.get_child(root.get_child_count() - 1) as Label3D).modulate = Color(0.16, 0.13, 0.11)
	var grown: Node3D = plants(out["beds"], tints)
	root.add_child(grown)
	grow(grown, 1.0)
	var light: OmniLight3D = Props._light(Vector3(1.4, 1.6, 0.0), Props.LAMP_GLOW)
	light.light_energy = 0.7
	light.omni_range = 4.0
	root.add_child(light)
	return root


## The bench at the pipe organ: two places. In one lie a cap and a clipboard.
static func bench(note: String) -> Node3D:
	var b: KitMesh.Builder = builder(303)
	for x: float in [-1.05, 1.05]:
		b.box(IRON, Vector3(0.09, 0.42, 0.5), at(Vector3(x, 0.21, 0)), 0.02)
		b.box(IRON, Vector3(0.07, 0.75, 0.07), at(Vector3(x, 0.72, -0.31), Vector3(-10, 0, 0)), 0.015)
		b.tube(IRON, PackedVector3Array([Vector3(x, 0.72, -0.3), Vector3(x, 0.74, -0.05), Vector3(x, 0.7, 0.2), Vector3(x, 0.45, 0.24)]), 0.028, 7)
	for k: int in 4:
		b.box(WOOD, Vector3(2.4, 0.05, 0.12), at(Vector3(0, 0.44, -0.2 + k * 0.135)), 0.012)
	for k: int in 2:
		b.box(WOOD, Vector3(2.4, 0.14, 0.04), at(Vector3(0, 0.72 + k * 0.22, -0.3 - k * 0.04), Vector3(-10, 0, 0)), 0.012)
	# his cap
	var cap: Transform3D = at(Vector3(-0.78, 0.47, 0.02), Vector3(0, 25, 0))
	b.add("paint:#2f3b46", KitMesh.lathe(PackedVector3Array([Vector3(0.15, 0, 1), Vector3(0.155, 0.07, 1), Vector3(0.2, 0.12, 0), Vector3(0.18, 0.15, 0), Vector3(0, 0.16, 0)]), 20), cap)
	b.tube(YELLOW, PackedVector3Array(Array(_ring(0.157, 0.035, 18)).map(func(p: Vector3) -> Vector3: return cap * p)), 0.01, 5)
	b.add(DARK, KitMesh.bevel_cylinder(1.0, 0.1, 0.02, 16), cap * Transform3D(Basis(Vector3.RIGHT, 0.2).scaled(Vector3(0.13, 0.12, 0.09)), Vector3(0, 0.005, 0.16)))
	b.box("steel", Vector3(0.07, 0.05, 0.015), cap * at(Vector3(0, 0.08, 0.165)), 0.006)
	# his clipboard, face up toward whoever comes
	var clip: Transform3D = at(Vector3(-0.36, 0.49, 0.0), Vector3(-74, -8, 0))
	b.box(WOOD_DARK, Vector3(0.3, 0.42, 0.014), clip, 0.004)
	b.box(CREAM, Vector3(0.26, 0.35, 0.006), clip * at(Vector3(0, -0.02, 0.01)), 0.001)
	b.box("steel", Vector3(0.12, 0.045, 0.03), clip * at(Vector3(0, 0.185, 0.01)), 0.006)
	var root: Node3D = done_with(b)
	var l: Label3D = chalk(note, 0.05, clip * at(Vector3(0, 0, 0.016)), 14.0)
	l.modulate = Color(0.18, 0.15, 0.14)
	root.add_child(l)
	return root


# --- Plants, petals, light ---------------------------------------------------------------------------

## One MultiMesh for each kind of plant in beds. grow() sets how far they have come.
static func plants(beds: Array, tints: Array[Color]) -> Node3D:
	var root := Node3D.new()
	root.name = "Plants"
	var kinds: Dictionary = {}
	for k: int in beds.size():
		var kind: String = beds[k][0]
		if not kinds.has(kind):
			kinds[kind] = []
		(kinds[kind] as Array).append(beds[k] + [tints[k % tints.size()], fmod(k * 0.618, 1.0)])
	for kind: String in kinds:
		var list: Array = kinds[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true  # white: without it the plain renderer reads the petals' colour wrong
		mm.use_custom_data = true
		mm.mesh = FloraKit.mesh(kind)
		mm.instance_count = list.size()
		for k: int in list.size():
			mm.set_instance_color(k, Color.WHITE)
			var c: Color = list[k][4]
			mm.set_instance_custom_data(k, Color(c.r, c.g, c.b, minf(float(list[k][5]), 0.99)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = FloraKit.material()
		mi.visibility_range_end = SEE_M
		mi.set_meta("beds", list)
		root.add_child(mi)
	return root


## k 0: as it was found (small, most of it still shut), 1: in bloom.
static func grow(root: Node3D, k: float) -> void:
	for mi: Node in root.get_children():
		var list: Array = mi.get_meta("beds")
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		for n: int in list.size():
			var late: float = float(list[n][5]) * 0.45  # not all at once
			var own: float = smoothstep(late, late + 0.55, k)
			var size: float = float(list[n][2]) * lerpf(0.22 if list[n][3] else 0.62, 1.0, own)
			mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, float(list[n][5]) * TAU).scaled(Vector3.ONE * size), list[n][1]))


static func petals(tint: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.17)
	mm.mesh = quad
	mm.instance_count = PETAL_N
	for k: int in PETAL_N:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
		mm.set_instance_custom_data(k, Color((k + 0.5) / PETAL_N, fmod(k * 0.37, 1.0), fmod(k * 0.618, 1.0), 0.0))
	var mat := ShaderMaterial.new()
	mat.shader = PETALS
	mat.set_shader_parameter("tint", tint)
	return _drawn(mm, mat, AABB(Vector3(-2, -1, -4), Vector3(18, 7, 8)))


static func wisp() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 1.3)
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = WISP
	mat.set_shader_parameter("amount", 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 14, 12))
	mi.visibility_range_end = SEE_M
	mi.visible = false
	return mi


## Butterflies by day or fireflies by night over a garden that is looked after (plants/flutter.gd's own).
static func guests(night: bool, n: int, tints: Array[Color]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	if night:
		mm.mesh = quad
	else:
		mm.mesh = Flutter._wing_mesh()
	mm.instance_count = n
	for k: int in n:
		mm.set_instance_transform(k, at(Vector3(0, 0.6, 0)))
		mm.set_instance_color(k, tints[k % tints.size()])
		mm.set_instance_custom_data(k, Color((k + 0.5) / n, fmod(k * 0.43, 1.0), fmod(k * 0.31, 0.5), 0.0))
	var shader := Shader.new()
	shader.code = Flutter.FIREFLY if night else Flutter.BUTTERFLY
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return _drawn(mm, mat, AABB(Vector3(-4, -1, -4), Vector3(8, 5, 8)))


static func _drawn(mm: MultiMesh, mat: ShaderMaterial, box: AABB) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = box
	mi.visibility_range_end = SEE_M
	return mi
