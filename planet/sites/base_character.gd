class_name BaseCharacter
extends Node3D
## Each base's own character on top of the shared town (owner, 8 Dec: "really analyse all bases on
## the planet and make sure each city or environment looks good"). The town under every base comes
## from the same kit (VerdanceSite: CityView buildings, kit blocks, street furniture, StreetDressing);
## this layer gives a base the things only it has, so Garden Row reads as gardens by the sea and
## Stack Works as a works full of chimneys, from the play camera and from the rocket.
##
## data/base_looks.json names, per hub id, a builder script res://planet/sites/character/<id>.gd
## (a BaseLook subclass). The site calls, in order:
##   plan(c)              after the town layout, before any building is made: a builder may turn
##                        blocks into open ground for its yard, gardens or rides (c.clear_block).
##   build(c)             after the buildings and street furniture, before the outskirts and the
##                        junk: places the base's own pieces. Everything solid goes through
##                        c.solid() / c.keep_off(), so junk keeps off it and Lumi bumps into it.
##   set_state(c, s, l)   the base's level changed: s is VerdanceSite.kit_state(l) (broken 1,
##                        repaired 2-3, restored 4-5). Called once after build and on every level.
## Positions are site-local metres (x east, z south, y = 0 on the flat pad). The pad's flat circle
## is c.town_r; the yard (pad, rocket, bin, build spots) is c.YARD_R round the centre: keep out.

const DATA: String = "res://data/base_looks.json"
const YARD_R: float = 15.0

var site: VerdanceSite
var hub_id: String = ""
var hub_index: int = 0
var look: Dictionary = {}
var level: int = 1
var state: String = "broken"
var town_r: float = 116.0
var rng := RandomNumberGenerator.new()
## Solid footprints this layer added (site-local): the junk keeps off them, the site reports them.
var foot: Array[Rect2] = []
var _builder: BaseLook
var _body: StaticBody3D

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(DATA, FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			_data = v if v is Dictionary else {"_bad": true}
	return _data


## The look entry for a hub id ({} when the base has none).
static func look_for(id: String) -> Dictionary:
	var d: Dictionary = data().get("bases", {})
	var v: Variant = d.get(id, {})
	return v if v is Dictionary else {}


## The layer for a site, or null when its base has no builder. Not yet in the tree.
static func for_site(p_site: VerdanceSite, id: String) -> BaseCharacter:
	var lk: Dictionary = look_for(id)
	var bname: String = str(lk.get("builder", ""))
	if bname == "":
		return null
	var path: String = "res://planet/sites/character/%s.gd" % bname
	if not ResourceLoader.exists(path):
		return null  # a base whose builder is not written yet keeps the shared town
	var scr: Script = load(path)
	var b: Variant = scr.new()
	if not b is BaseLook:
		push_warning("[base-look] %s is not a BaseLook" % path)
		return null
	var c := BaseCharacter.new()
	c.name = "Character"
	c.site = p_site
	c.hub_id = id
	c.hub_index = p_site.hub_index
	c.look = lk
	c.level = p_site.level
	c.state = VerdanceSite.kit_state(p_site.level)
	c.town_r = p_site.town_r
	c.rng.seed = p_site.seed_value + 9049
	c._builder = b
	return c


## The character layer of a built site prefab (null when it has none or is not built).
static func of_prefab(p: SitePrefab) -> BaseCharacter:
	if p == null or not p.is_built or p.content == null:
		return null
	for n: Node in p.content.get_children():
		var c: Variant = n.get("character")
		if c is BaseCharacter and is_instance_valid(c):
			return c
	return null


func plan() -> void:
	_builder.plan(self)


func build() -> void:
	await _builder.build(self)
	_builder.set_state(self, state, level)


func set_level(l: int) -> void:
	level = clampi(l, 1, 5)
	var s: String = VerdanceSite.kit_state(level)
	state = s
	if _builder:
		_builder.set_state(self, s, level)


# --- Helpers for builders --------------------------------------------------------------------

## The town's block grid (CityLayout): key Vector2i -> {type, rect, buildings}.
func blocks() -> Dictionary:
	return site.layout.blocks if site and site.layout else {}


## Block centre (site m) for a block key.
static func block_centre(key: Vector2i) -> Vector2:
	return Vector2(key.x, key.y) * CityLayout.PITCH


## Turns a block into open ground (no buildings) of the given CityLayout.Block type, marked as the
## base's own (no lot wrecks). A type CityLayout does not name (the works use 7) gets no lot dressing. Only in plan().
func clear_block(key: Vector2i, t: int = CityLayout.Block.VACANT) -> void:
	var b: Variant = blocks().get(key)
	if b is Dictionary and int((b as Dictionary)["type"]) != CityLayout.Block.HUB:
		(b as Dictionary)["type"] = t
		(b as Dictionary)["buildings"] = []
		(b as Dictionary)["character"] = true  # street furniture dumps no wrecks on it (planet/street_furniture.gd)


## True when the site point is on a lake or sea cell.
func wet(x: float, z: float) -> bool:
	return site != null and site._wet(x, z)


## True when a site-local rect is free: on the pad, off the yard, dry, and clear of every building,
## street prop and piece this layer placed (grown by `margin` m).
func is_free(r: Rect2, margin: float = 1.0) -> bool:
	var g: Rect2 = r.grow(margin)
	for p: Vector2 in [g.position, g.end, Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y), g.get_center()]:
		if p.length() > town_r - 2.0 or wet(p.x, p.y):
			return false
	if g.intersects(Rect2(-YARD_R, -YARD_R, YARD_R * 2.0, YARD_R * 2.0)):
		return false
	if site:
		for f: Rect2 in site.footprints() + site.prop_rects():
			if g.intersects(f):
				return false
	for f: Rect2 in foot:
		if g.intersects(f):
			return false
	return true


## A free spot (rect centre) for a size x size footprint between r_min and r_max m from the
## centre, or Vector2.INF. Seeded: the same base gets the same spots every load.
func find_spot(size: Vector2, r_min: float, r_max: float, tries: int = 80, margin: float = 1.0) -> Vector2:
	for k: int in tries:
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(r_min, minf(r_max, town_r - 4.0))
		var c := Vector2(cos(a), sin(a)) * r
		if is_free(Rect2(c - size * 0.5, size), margin):
			return c
	return Vector2.INF


## Marks a site rect solid for the junk (no junk under it) without a collider.
func keep_off(r: Rect2) -> void:
	foot.append(r)


## Adds a box collider (world + prop layers) of `size` (m) at site point `at` (base on y = at.y),
## turned `yaw` rad, and keeps the junk off its footprint.
func solid(at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "Solids"
		_body.collision_layer = PhysLayers.WORLD | PhysLayers.PROP
		_body.collision_mask = 0
		add_child(_body)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, size.y * 0.5, 0))
	_body.add_child(cs)
	var c: float = absf(cos(yaw))
	var s: float = absf(sin(yaw))
	var ext := Vector2(size.x * c + size.z * s, size.x * s + size.z * c)
	foot.append(Rect2(Vector2(at.x, at.z) - ext * 0.5, ext))


## A kit mesh (KitMesh.Builder) as a MeshInstance3D under this layer, in the base's state.
func add_kit(b: KitMesh.Builder, xf: Transform3D, p_state: String = "", palette: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	mi.transform = xf
	KitMat.apply(mi, p_state if p_state != "" else state, level >= 2, palette)
	add_child(mi)
	return mi


## Site transform for a point and a yaw (rad) on the pad.
static func at(p: Vector2, yaw: float = 0.0, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y))
