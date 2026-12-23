extends RefCounted
## What a cleaned block gets back on top of its lawns (planet/sites/town_lawns.gd): kitchen beds, fruit
## trees, flower corners with a bench and a stone water basin on the empty lots, tables and chairs in
## front of the cafe, and planting along the edge of the flat works roofs. One mesh a block, in the art
## kit's own surfaces, so a block costs two or three draws. Made of nothing that a dirty block has.

const Green := preload("res://planet/sites/character/green_kit.gd")
const Town := preload("res://planet/sites/character/town_look.gd")

const VIEW_M := 105.0
const VIEW_LOW_M := 62.0
const ROOF_FLOORS := 5  # taller roofs are not seen from the street
const ROOF_RING := 2
const PARASOLS: Array[String] = ["paint:awn_red", "paint:awn_teal"]
## Rose, cream, marigold, violet, poppy: the colours of the town's own flower tubs.
const PETAL: Array[Color] = [Color(0.80, 0.24, 0.42), Color(0.90, 0.86, 0.74), Color(0.92, 0.50, 0.07), Color(0.38, 0.27, 0.72), Color(0.74, 0.10, 0.06)]
const PETALS := 3  # lots a town with leaves in the wind

enum { KITCHEN, ORCHARD, FLOWERS, BASIN }


## What stands on lawn `i` of an empty lot: every lot has all four, turned from lot to lot.
static func kind_of(key: Vector2i, i: int) -> int:
	return posmod(i + key.x * 3 + key.y + 1, 4)


## A lot that has room for a garden: nothing is built on it.
static func is_lot(block: Dictionary) -> bool:
	return not block.is_empty() and (block.get("buildings", []) as Array).is_empty() and not bool(block.get("character", false))


## The gardens of one block, or null when it gets none. `beds` are its lawns, `top` their height.
static func build(vs: VerdanceSite, key: Vector2i, beds: Array[Rect2], top: float, ctx: Dictionary, with_petals: bool) -> Node3D:
	var block: Dictionary = vs.layout.blocks.get(key, {})
	if key == Vector2i.ZERO or block.is_empty():
		return null
	var b := KitMesh.Builder.new(vs.seed_value + key.x * 577 + key.y * 1291, Town.PALETTE, "restored")
	var root := Node3D.new()
	root.name = "Garden_%d_%d" % [key.x, key.y]
	var body: StaticBody3D = PropColliders.body(root)
	var centre := Vector2(key) * CityLayout.PITCH
	var orchard := Vector2.INF
	var lamps: Array[Vector3] = []
	_heads = {}
	for i: int in beds.size():
		var bed: Rect2 = beds[i]
		if minf(bed.size.x, bed.size.y) < 4.0:
			continue
		_hedge(b, bed, centre, top)
		var kind: int = kind_of(key, i)
		match kind:
			KITCHEN: _kitchen(b, body, bed, top)
			ORCHARD: _orchard(b, body, bed, top)
			FLOWERS: _flowers(b, body, bed, centre, top)
			BASIN: _basin(b, body, bed, top)
		if kind == ORCHARD:
			orchard = bed.get_center()
		if i % 2 == 0:  # a lantern at the corner by the crossing of the paths
			var inner: Vector2 = bed.get_center() - (bed.get_center() - centre).sign() * (bed.size * 0.5 - Vector2.ONE * 0.75)
			_lantern(b, body, _at(inner, top))
			lamps.append(Vector3(inner.x, top + 0.02, inner.y))
	if not is_lot(block):
		if maxi(absi(key.x), absi(key.y)) <= ROOF_RING:
			for bd: Dictionary in block["buildings"]:
				if roof_fits(bd):
					_roof(b, bd)
		for shop: Dictionary in (vs.dressing.terraces if vs.dressing else []):
			if vs.layout.block_key_at(shop["c"].x + shop["face"].x * -1.0, shop["c"].y + shop["face"].y * -1.0) == key:
				if _terrace(b, body, vs, shop, beds, ctx):
					var by: Vector2 = (shop["c"] as Vector2) + (shop["face"] as Vector2) * 1.6
					lamps.append(Vector3(by.x, 0.045, by.y))
	if b.tri_count() == 0:
		root.free()
		return null
	var mi: MeshInstance3D = KitMesh.instance(b, "restored", true)
	mi.name = "Planting"
	for i: int in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(i) == "hedge_leaf":
			mi.set_surface_override_material(i, FloraKit.material())
		elif (mi.mesh as ArrayMesh).surface_get_name(i) == "glass":  # still water, not a lit window
			mi.set_surface_override_material(i, KitMat.glass(false, "restored"))
	mi.visibility_range_end = VIEW_LOW_M if _low() else VIEW_M
	mi.visibility_range_end_margin = 6.0
	mi.set_meta("no_collide", true)
	root.add_child(mi)
	for kind: String in _heads:
		root.add_child(_flower_heads(kind, _heads[kind]))
	_heads = {}
	if not lamps.is_empty():
		root.add_child(_pools(lamps))
	if with_petals and orchard != Vector2.INF:
		root.add_child(_petals(orchard, top))
	return root


## The warm pools under the lanterns, in the street lamps' own shader: one draw a block, none by day.
static func _pools(at: Array[Vector3]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = StreetPower._pool_mesh()
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(POOL_M, 1.0, POOL_M)), at[i]))
	if _pool_mat == null:
		_pool_mat = ShaderMaterial.new()
		_pool_mat.shader = preload("res://art/shaders/lamp_pool.gdshader")
		_pool_mat.set_shader_parameter("power", 1.0)
		_pool_mat.set_shader_parameter("night", _night)
	var mi := MultiMeshInstance3D.new()
	mi.name = "LanternPools"
	mi.multimesh = mm
	mi.material_override = _pool_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 80.0
	mi.visible = _night > 0.01
	mi.add_to_group(&"garden_pools")
	return mi


const POOL_M: float = 7.0
static var _pool_mat: ShaderMaterial
static var _night: float = 0.0


## TownLife's twice-a-second look at the sky, passed on.
static func set_night(tree: SceneTree, night: float) -> void:
	if is_equal_approx(night, _night):
		return
	_night = night
	if _pool_mat:
		_pool_mat.set_shader_parameter("night", night)
	tree.set_group(&"garden_pools", "visible", night > 0.01)


# --- The empty lots -------------------------------------------------------------------------------

static func _low() -> bool:
	return Settings.quality == Settings.Quality.LOW


## An upright round part standing on t: bevelled, on Low a plain one without its underside.
static func _cyl(b: KitMesh.Builder, key: String, r: float, h: float, t: Transform3D, bevel: float, sides: int) -> void:
	if _low():
		b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r, h, 1), Vector3(0, h, 0)]), ceili(sides * 0.7)), t)
	else:
		b.cyl(key, r, h, t, bevel, sides)


static func _at(p: Vector2, y: float, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y))


## A low iron lantern for the gardens after dark.
static func _lantern(b: KitMesh.Builder, body: StaticBody3D, t: Transform3D) -> void:
	_cyl(b, "paint:iron", 0.11, 0.16, t, 0.02, 8)
	b.rod("paint:iron", t * Vector3.ZERO, t * Vector3(0, 2.15, 0), 0.035, 6)
	_cyl(b, "trim:warm", 0.085, 0.24, t * Transform3D(Basis(), Vector3(0, 2.17, 0)), 0.02, 8)
	b.add("paint:iron", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 2.4, 0), Vector3(0.15, 2.44, 0.3), Vector3(0, 2.58, 1)]), 8), t)
	PropColliders.add_cyl(body, t.origin, 0.09, 2.3)


## Loose sprays over a shaded core along the two outer sides of a lawn, low enough to look over.
static func _hedge(b: KitMesh.Builder, bed: Rect2, centre: Vector2, top: float) -> void:
	var out: Vector2 = (bed.get_center() - centre).sign()
	var inset: Rect2 = bed.grow(-0.55)
	var x: float = inset.end.x if out.x > 0.0 else inset.position.x
	var z: float = inset.end.y if out.y > 0.0 else inset.position.y
	_row(b, Vector3(inset.position.x + 0.8, top, z), Vector3(inset.end.x - 0.8, top, z), 0.62)
	if Settings.quality > Settings.Quality.LOW:
		_row(b, Vector3(x, top, inset.position.y + 0.8), Vector3(x, top, inset.end.y - 0.8), 0.62)


static func _row(b: KitMesh.Builder, a: Vector3, c: Vector3, h: float) -> void:
	var l: float = a.distance_to(c)
	var dir: Vector3 = (c - a) / l
	var n: int = ceili(l / 0.62)
	for i: int in n:
		var p: Vector3 = a + dir * (i + 0.5) * l / n
		var turn: float = b.rng.randf() * TAU
		var s: float = b.rng.randf_range(0.86, 1.12)
		b.add("hedge_leaf", Town._crown(i % 4), Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(0.74, h * 1.1, 0.74) * s), p + Vector3.UP * h * 0.32), -1.0, 0.95)


## The kit's own flowers, gathered while a garden is laid out: mesh name -> [[place, colour]].
static var _heads: Dictionary = {}


## `n` flowers of one colour within `r` m of `at`, their heads about `h` m up.
static func _blooms(b: KitMesh.Builder, at: Vector3, r: float, n: int, h: float, colour: int, kind: String = "flower_aster") -> void:
	for i: int in n:
		var a: float = i * 2.4 + b.rng.randf()
		var d: float = r * sqrt((i + 0.5) / n)
		var s: float = h * b.rng.randf_range(0.85, 1.15)
		if not _heads.has(kind):
			_heads[kind] = []
		var tint: Color = PETAL[colour % PETAL.size()]
		(_heads[kind] as Array).append([Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU).scaled(Vector3.ONE * s), at + Vector3(cos(a) * d, 0.0, sin(a) * d)),
			Color(tint.r, tint.g, tint.b, b.rng.randf())])


static func _flower_heads(kind: String, list: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # Compatibility renderer needs colours to read custom data
	mm.use_custom_data = true
	mm.mesh = FloraKit.mesh(kind)
	mm.instance_count = list.size()
	for i: int in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Heads_" + kind
	mi.multimesh = mm
	mi.material_override = FloraKit.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	return mi


## Two raised timber beds with rows of leaves, and a rain barrel.
static func _kitchen(b: KitMesh.Builder, body: StaticBody3D, bed: Rect2, top: float) -> void:
	var c: Vector2 = bed.get_center()
	var w: float = minf(bed.size.x - 3.0, 4.4)
	for k: int in 2:
		var p := Vector2(c.x, c.y - 1.15 + k * 2.3)
		var t: Transform3D = _at(p, top)
		for sd: float in [-1.0, 1.0]:
			Green.bx(b, "wood:#6b4c34", Vector3(w, 0.3, 0.07), t * Transform3D(Basis(), Vector3(0, 0.15, sd * 0.62)))
			Green.bx(b, "wood:#6b4c34", Vector3(0.07, 0.3, 1.24), t * Transform3D(Basis(), Vector3(sd * w * 0.5, 0.15, 0)))
		Green.bx(b, "paint:earth", Vector3(w - 0.08, 0.2, 1.2), t * Transform3D(Basis(), Vector3(0, 0.14, 0)))
		for row: float in [-0.3, 0.3]:
			var n: int = int(w / 0.5)
			for i: int in n:
				var at := Vector3(-w * 0.5 + (i + 0.5) * w / n, 0.27, row)
				var tall: float = 0.62 if k == 0 else 0.34
				b.add("hedge_leaf", Town._crown(i % 4), t * Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU).scaled(Vector3(0.36, tall, 0.36)), at), -1.0, 0.8)
		PropColliders.add_box(body, t * Transform3D(Basis(), Vector3(0, 0.15, 0)), Vector3(w, 0.3, 1.3))
	var q := Vector2(c.x + w * 0.5 + 0.7, c.y)
	_cyl(b, "wood:#5d4632", 0.33, 0.85, _at(q, top), 0.03, 10)
	b.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(0.29, 0.862, 0), Vector3(0, 0.862, 1)]), 10), _at(q, top), -1.0, 0.0)
	PropColliders.add_cyl(body, Vector3(q.x, top, q.y), 0.33, 0.85)


## Two fruit trees with daffodil-yellow flowers round their feet.
static func _orchard(b: KitMesh.Builder, body: StaticBody3D, bed: Rect2, top: float) -> void:
	var c: Vector2 = bed.get_center()
	for k: int in 2:
		var p: Vector2 = c + Vector2(-1.45, 1.05) * (1.0 if k == 0 else -1.0)
		var s: float = 0.98 if k == 0 else 0.84
		_fruit_tree(b, _at(p, top, k * 1.9), s)
		PropColliders.add_cyl(body, Vector3(p.x, top, p.y), 0.16, 1.6)
		for i: int in 5:
			var a: float = i * TAU / 5.0 + k
			var foot := Vector3(p.x + cos(a) * 0.62, top, p.y + sin(a) * 0.62)
			b.add("hedge_leaf", Green._verge(), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.5, 0.32, 0.5)), foot))
			_blooms(b, foot, 0.2, 2, 0.4, 1)


## The kit's fruit tree with all of its parts on the street trees' leaf surface.
static func _fruit_tree(b: KitMesh.Builder, t: Transform3D, s: float) -> void:
	var fork := Vector3(0, 1.4 * s, 0)
	b.rod("wood:#33271c", t * Vector3.ZERO, t * fork, 0.11 * s, 6)
	for k: int in 5:
		var a: float = TAU * k / 5.0 + b.rng.randf() * 0.6
		var tip: Vector3 = fork + Vector3(cos(a) * 0.95, b.rng.randf_range(0.6, 1.25), sin(a) * 0.95) * s
		b.rod("wood:#33271c", t * fork, t * tip, 0.05 * s, 4)
		b.add("hedge_leaf", Town._crown(k % 4), t * Transform3D(Basis(Vector3.UP, a).scaled(Vector3(1.25, 1.0, 1.25) * s), tip), -1.0, 0.8)
		b.add("hedge_leaf", Town._crown(Town.BLOSSOM if k % 2 == 0 else 1), t * Transform3D(Basis(Vector3.UP, a + 1.7).scaled(Vector3(0.95, 0.85, 0.95) * s), tip.lerp(fork + Vector3.UP * 1.5 * s, 0.5) + Vector3.UP * 0.3 * s), -1.0, 0.5)


## A bench that looks over a round bed of flowers towards the middle of the lot.
static func _flowers(b: KitMesh.Builder, body: StaticBody3D, bed: Rect2, centre: Vector2, top: float) -> void:
	var c: Vector2 = bed.get_center()
	b.add("paint:earth", KitMesh.lathe(PackedVector3Array([Vector3(1.62, 0.0, 0), Vector3(1.35, 0.13, 0.5), Vector3(0, 0.2, 1)]), 14), _at(c, top))
	var n: int = 13
	for i: int in n:
		var a: float = i * 2.39996
		var d: float = 1.3 * sqrt((i + 0.4) / n)
		var p := Vector3(c.x + cos(a) * d, top + 0.12, c.y + sin(a) * d)
		b.add("hedge_leaf", Town._crown(i % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.4, 0.34, 0.4)), p), -1.0, 0.8)
		_blooms(b, p, 0.28, 2 if _low() else 4, 0.62, 2 if d < 0.6 else (3 if d < 1.0 else 4), "flower_poppy" if i % 2 == 0 else "flower_aster")
	var back: Vector2 = (c - centre).normalized()
	var seat: Vector2 = c + back * 2.35
	if bed.grow(-0.9).has_point(seat):
		_bench(b, body, _at(seat, top, atan2(-back.x, -back.y)))


## A slatted timber bench, its back to -z.
static func _bench(b: KitMesh.Builder, body: StaticBody3D, t: Transform3D) -> void:
	for x: float in [-0.65, 0.65]:
		Green.bx(b, "paint:iron", Vector3(0.06, 0.42, 0.42), t * Transform3D(Basis(), Vector3(x, 0.21, 0.0)))
		Green.bx(b, "paint:iron", Vector3(0.05, 0.46, 0.05), t * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(x, 0.64, -0.24)))
	for k: int in 3:
		Green.bx(b, "wood:#8a6845", Vector3(1.6, 0.035, 0.13), t * Transform3D(Basis(), Vector3(0, 0.44, -0.15 + k * 0.15)))
	for k: int in 2:
		Green.bx(b, "wood:#8a6845", Vector3(1.6, 0.13, 0.03), t * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.62 + k * 0.18, -0.22 - k * 0.035)))
	PropColliders.add_box(body, t * Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(1.6, 0.6, 0.5))


## A round stone basin with still water, a low rim to look over and leaves round its foot.
static func _basin(b: KitMesh.Builder, body: StaticBody3D, bed: Rect2, top: float) -> void:
	var c: Vector2 = bed.get_center()
	var t: Transform3D = _at(c, top)
	b.add("paint:#6c6659", KitMesh.lathe(PackedVector3Array([Vector3(1.6, 0, 0), Vector3(1.55, 0.42, 1), Vector3(1.62, 0.44, 0), Vector3(1.62, 0.54, 1), Vector3(1.28, 0.54, 0), Vector3(1.26, 0.3, 1)]), 18), t)
	b.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(1.3, 0.4, 0), Vector3(0, 0.4, 1)]), 18), t, -1.0, 0.0)
	b.add("paint:#6c6659", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0.3, 0), Vector3(0.15, 0.5, 0.4), Vector3(0.14, 0.86, 0.6), Vector3(0.5, 1.0, 1), Vector3(0.52, 1.06, 0), Vector3(0.44, 1.05, 1)]), 10), t)
	b.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(0.46, 1.03, 0), Vector3(0, 1.03, 1)]), 10), t, -1.0, 0.0)
	PropColliders.add_cyl(body, Vector3(c.x, top, c.y), 1.6, 0.54)
	for i: int in 9:
		var a: float = i * TAU / 9.0 + 0.2
		if i % 3 == 0:
			continue  # places to step up to the water
		var p := Vector3(c.x + cos(a) * 1.9, top, c.y + sin(a) * 1.9)
		b.add("hedge_leaf", Town._crown(i % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.55, 0.46, 0.55)), p + Vector3.UP * 0.1), -1.0, 0.95)
		_blooms(b, p, 0.35, 2, 0.6, i % 5)
	for i: int in 5:
		var a2: float = i * 2.4
		b.add("paint:moss", _pad(), t * Transform3D(Basis(Vector3.UP, a2), Vector3(cos(a2) * 0.92, 0.408, sin(a2) * 0.92)), -1.0, 0.0)


static func _pad() -> Array:
	return KitMesh._prim("town_garden:pad", func() -> Array:
		return KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0.0, 0), Vector3(0.0, 0.004, 1)]), 7, 330.0))


# --- Shops and roofs ------------------------------------------------------------------------------

## A flat works roof with a parapet all round, low enough for its edge to be seen from the street.
static func roof_fits(bd: Dictionary) -> bool:
	return bd.get("style", "") == "factory" and not bool(bd.get("ruined", false)) and int(bd["floors"]) <= ROOF_FLOORS \
		and not bd.has("loft") and not bool(bd.get("river", false)) and not bool(bd.get("roofed", false)) and not bool(bd.get("clock", false))


## Shrubs behind the front parapet, with shoots that hang over it.
static func _roof(b: KitMesh.Builder, bd: Dictionary) -> void:
	var frame: Array = BuildingDetail.facade_frame(bd["rect"], bd["face"])
	var a: Vector2 = frame[0]
	var along: Vector2 = frame[1]
	var face: Vector2 = bd["face"]
	var r: Rect2 = bd["rect"]
	var l: float = r.size.x if absf(face.y) > 0.5 else r.size.y
	var y: float = float(bd["floors"]) * CityView.FLOOR_H + 0.86
	var out := Vector3(face.x, 0.0, face.y)
	var n: int = ceili(l / 1.05)
	for i: int in n:
		var s: float = (i + 0.5) / n * l
		if fposmod(sin(i * 1.7 + r.position.x) * 3.1, 1.0) < 0.2:
			continue  # bare places: it was planted, not poured
		var p: Vector2 = a + along * s - face * 0.45
		var size: float = b.rng.randf_range(0.75, 1.15)
		b.add("hedge_leaf", Town._crown(i % 4), Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU).scaled(Vector3(1.0, 0.95, 1.0) * size), Vector3(p.x, y - 0.05, p.y)), -1.0, 0.8)
		if i % 2 == 0:
			var hang: float = b.rng.randf_range(0.9, 2.0)
			var q: Vector2 = a + along * s + face * 0.4
			var down := Basis(Vector3.UP.cross(out).normalized(), Vector3.DOWN, -out)
			b.add("hedge_leaf", Green._verge(), Transform3D(down.scaled_local(Vector3(1.25, hang, 0.6)), Vector3(q.x, y + 0.18, q.y)), -1.0, 0.7)


## Tables in front of a cafe: a pair by the window under the awning and, where the front is deep
## enough, two more with parasols.
static func _terrace(b: KitMesh.Builder, body: StaticBody3D, vs: VerdanceSite, shop: Dictionary, beds: Array[Rect2], ctx: Dictionary) -> bool:
	var doors: Array = ShopBay.doors(vs.layout)
	var c: Vector2 = shop["c"]
	var face: Vector2 = shop["face"]
	var along: Vector2 = shop["along"]
	var width: float = shop["width"]
	var parasols: int = 0
	var set_out: bool = false
	for deep: float in [1.0, 5.2, 7.4]:
		# By the wall between two bays: a bay's door or window is in its middle.
		var bays: int = roundi(width / CityView.BAY)
		var seams: Array = [0.0, CityView.BAY] if bays % 2 == 0 else [-CityView.BAY * 0.5, CityView.BAY * 0.5]
		for at_m: float in seams if deep < 2.0 else [-width * 0.45, width * 0.45]:
			var p: Vector2 = c + along * at_m + face * deep
			if not seat_free(vs, p, beds, ctx, doors, 0.95 if deep < 2.0 else 1.35):
				continue
			if deep > 2.0 and parasols >= 2:
				continue
			_table(b, body, _at(p, 0.022, atan2(along.y, along.x)), PARASOLS[parasols % PARASOLS.size()] if deep > 2.0 else "")
			parasols += 1 if deep > 2.0 else 0
			set_out = true
	return set_out


## Room for a table at p: on this side of the kerb, off the lawns, clear of doors, posts and stalls.
static func seat_free(vs: VerdanceSite, p: Vector2, beds: Array[Rect2], ctx: Dictionary, doors: Array, room: float) -> bool:
	if vs.layout.surface_at(p.x, p.y) == CityLayout.Surface.ROAD:
		return false
	var key: Vector2i = vs.layout.block_key_at(p.x, p.y)
	var lot: Rect2 = (vs.layout.blocks[key]["rect"] as Rect2).grow(CityLayout.WALK_W - 0.5) if vs.layout.blocks.has(key) else Rect2()
	if not lot.has_point(p):
		return false
	for bed: Rect2 in beds:
		if bed.grow(room * 0.6).has_point(p):
			return false
	for bd: Dictionary in vs.layout.blocks[key]["buildings"]:
		if (bd["rect"] as Rect2).grow(0.6).has_point(p):
			return false
	for o: Vector2 in ctx.get("obstacles", []):
		if o.distance_to(p) < room + 0.3:
			return false
	for r: Rect2 in vs.prop_rects() + (vs.character.foot if vs.character else []):
		if r.grow(room * 0.75).has_point(p):
			return false
	for pot: Transform3D in (ctx.get("pots", {}) as Dictionary).get(key, []):
		if Vector2(pot.origin.x, pot.origin.z).distance_to(p) < room * 0.8:
			return false
	for d: Array in doors:
		var off: Vector2 = p - (d[0] as Vector2)
		if absf(off.dot(d[1])) < 1.6 and off.length() < 3.0:
			return false
	return true


## A round table, two chairs across it, a jar with a light, and a parasol when it stands in the open.
static func _table(b: KitMesh.Builder, body: StaticBody3D, t: Transform3D, parasol: String) -> void:
	_cyl(b, "wood:#8a6845", 0.38, 0.035, t * Transform3D(Basis(), Vector3(0, 0.71, 0)), 0.008, 12)
	b.rod("paint:iron", t * Vector3.ZERO, t * Vector3(0, 0.71, 0), 0.028, 5)
	_cyl(b, "paint:iron", 0.22, 0.03, t, 0.008, 10)
	if not _low():
		_cyl(b, "trim:warm", 0.045, 0.1, t * Transform3D(Basis(), Vector3(0.12, 0.745, 0.05)), 0.01, 6)
	PropColliders.add_cyl(body, t.origin, 0.4, 0.75)
	for sd: float in [-1.0, 1.0]:
		var ct: Transform3D = t * Transform3D(Basis(Vector3.UP, sd * PI * 0.5 + b.rng.randf_range(-0.3, 0.3)), Vector3(sd * 0.74, 0, b.rng.randf_range(-0.08, 0.08)))
		for lx: float in [-0.17, 0.17]:
			Green.bx(b, "paint:iron", Vector3(0.028, 0.44, 0.028), ct * Transform3D(Basis(), Vector3(lx, 0.22, -0.17)))
			Green.bx(b, "paint:iron", Vector3(0.028, 0.86, 0.028), ct * Transform3D(Basis(), Vector3(lx, 0.43, 0.17)))
		Green.bx(b, "wood:#8a6845", Vector3(0.4, 0.03, 0.4), ct * Transform3D(Basis(), Vector3(0, 0.45, 0)))
		for h: float in [0.66, 0.8]:
			Green.bx(b, "wood:#8a6845", Vector3(0.38, 0.08, 0.02), ct * Transform3D(Basis(), Vector3(0, h, 0.17)))
	if parasol != "":
		b.rod("wood:#8a6845", t * Vector3(0, 0.7, 0), t * Vector3(0, 2.5, 0), 0.026, 5)
		var cloth := PackedVector3Array([Vector3(1.22, 2.02, 0), Vector3(1.22, 2.14, 0.2), Vector3(0.66, 2.36, 0.7), Vector3(0, 2.52, 1)])
		b.add(parasol, KitMesh.lathe(cloth, 8), t, -1.0, 0.0)
		b.add(parasol, KitMesh.lathe(PackedVector3Array([Vector3(0, 2.48, 0), Vector3(0.66, 2.32, 0.4), Vector3(1.2, 2.1, 1)]), 8), t, -1.0, 0.0)


# --- Leaves in the wind ---------------------------------------------------------------------------

## A few petals and leaves that come off the fruit trees and drift over the lot.
static func _petals(at: Vector2, top: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Petals"
	p.position = Vector3(at.x, top + 2.4, at.y)
	p.amount = 8 if _low() else 18
	p.lifetime = 9.0
	p.preprocess = 6.0
	p.fixed_fps = 20
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.6, 0.7, 2.6)
	p.direction = Vector3(1.0, 0.1, 0.35)
	p.spread = 22.0
	p.gravity = Vector3(0.05, -0.05, 0.02)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.8
	p.particle_flag_rotate_y = true
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -110.0
	p.angular_velocity_max = 110.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#e9c9cc"), Color("#f0e6d2"), Color("#8c9a52")])
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	p.color_initial_ramp = g
	p.mesh = _petal_mesh()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 45.0
	p.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(16, 7, 12))
	return p


## One curled petal: four triangles.
static func _petal_mesh() -> Mesh:
	return KitMesh.cached("town_garden:petal", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v: Array[Vector3] = [Vector3(-0.045, 0.0, 0.0), Vector3(-0.005, 0.012, -0.024), Vector3(0.0, -0.004, 0.0), Vector3(-0.005, 0.012, 0.024), Vector3(0.045, 0.02, 0.0)]
		for i: int in [0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 3]:
			st.set_color(Color.WHITE)
			st.add_vertex(v[i])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.85
		st.set_material(m)
		return st.commit()) as Mesh
