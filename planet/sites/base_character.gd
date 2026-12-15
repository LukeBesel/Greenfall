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
##
## [arrival] The base's showpiece: the biggest thing its builder placed (showpiece_local()). A
## builder may name it (c.showpiece = site point, y at the height to look at); otherwise it is the
## heaviest group of the solids it placed (box volume; boxes within LINK_M of each other are one
## piece, so a crane's legs and its plate stacks count together). The rocket's touchdown turns
## Lumi and the play camera so the landmark and the showpiece are in the arrival frame with the
## rocket beside them (arrival_heading(), HubHop).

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
## [arrival] Set by a builder to name its showpiece (site-local; y = the height to frame). INF: worked out.
var showpiece: Vector3 = Vector3.INF
## [arrival] Every solid() box: [site centre of its base, size, yaw]. Read by showpiece_local().
var solids: Array = []
var _show_cache: Vector3 = Vector3.INF
var _show_n: int = -1
## [arrival] Solids closer than this (m, footprint to footprint) are parts of one piece.
const LINK_M: float = 3.0

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(DATA, FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			_data = v if v is Dictionary else {"_bad": true}
	return _data


## [perf] Every base's builder script, loaded behind the loading screen and held for the session.
## Loaded (parsed and compiled) on the first visit it was 60-100 ms inside the first frame of a
## town's build: the jolt walking up to Garden Row or Crane Court ("site:town layout").
static var _held: Array[Resource] = []


static func prewarm() -> void:
	if not _held.is_empty():
		return
	var seen: Dictionary = {}
	for v: Variant in (data().get("bases", {}) as Dictionary).values():
		var bname: String = str((v as Dictionary).get("builder", "")) if v is Dictionary else ""
		var path: String = "res://planet/sites/character/%s.gd" % bname
		if bname == "" or seen.has(path) or not ResourceLoader.exists(path):
			continue
		seen[path] = true
		var r: Resource = await BuildBudget.fetch(path)
		if r == null:
			r = load(path)
		if r:
			_held.append(r)
		await BuildBudget.check("base looks")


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
	solids.append([at, size, yaw])  # [arrival]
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


## [todo-qa] GF-061: a box for a piece shown only at some levels (a tipped crate at level 1). Not a
## footprint (foot) or a showpiece part; the builder turns it on and off with its group.
func staged_solid(at: Vector3, size: Vector3, yaw: float = 0.0) -> CollisionShape3D:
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
	return cs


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


# --- [arrival] The showpiece and the arrival frame ----------------------------------------------

## The base's showpiece (site-local; y = the height to frame), or Vector3.INF when the builder
## placed nothing solid. See the header.
func showpiece_local() -> Vector3:
	if showpiece != Vector3.INF:
		return showpiece
	if _show_n == solids.size():
		return _show_cache
	_show_n = solids.size()
	_show_cache = BaseCharacter.heaviest_group(solids)
	return _show_cache


## The showpiece in world space, or null.
func showpiece_world() -> Variant:
	var p: Vector3 = showpiece_local()
	if p == Vector3.INF or not is_inside_tree():
		return null
	return global_transform * p


## The heaviest group of solid boxes ([centre of base, size, yaw] each): its volume-weighted centre
## on the ground, raised to half the group's height (the point to frame). INF for none.
static func heaviest_group(boxes: Array) -> Vector3:
	var n: int = boxes.size()
	if n == 0:
		return Vector3.INF
	var rects: Array[Rect2] = []
	for b: Array in boxes:
		var sz: Vector3 = b[1]
		var yaw: float = float(b[2])
		var ext := Vector2(sz.x * absf(cos(yaw)) + sz.z * absf(sin(yaw)), sz.x * absf(sin(yaw)) + sz.z * absf(cos(yaw)))
		var at: Vector3 = b[0]
		rects.append(Rect2(Vector2(at.x, at.z) - ext * 0.5, ext).grow(LINK_M * 0.5))
	var root: Array[int] = []  # union-find parents (an Array: the lambda below sees its changes)
	root.resize(n)
	for i: int in n:
		root[i] = i
	var find := func(i: int) -> int:
		var r: int = i
		while root[r] != r:
			r = root[r]
		return r
	for i: int in n:
		for j: int in range(i + 1, n):
			if rects[i].intersects(rects[j]):
				var a: int = find.call(i)
				var b2: int = find.call(j)
				if a != b2:
					root[b2] = a
	var vol: Dictionary = {}   # root -> total volume
	var sum: Dictionary = {}   # root -> volume-weighted centre
	var top: Dictionary = {}   # root -> highest top
	for i: int in n:
		var r: int = find.call(i)
		var sz: Vector3 = boxes[i][1]
		var at: Vector3 = boxes[i][0]
		var v: float = maxf(sz.x * sz.y * sz.z, 0.001)
		vol[r] = float(vol.get(r, 0.0)) + v
		sum[r] = (sum.get(r, Vector3.ZERO) as Vector3) + Vector3(at.x, 0.0, at.z) * v
		top[r] = maxf(float(top.get(r, 0.0)), at.y + sz.y)
	var best: int = -1
	for r: int in vol:
		if best < 0 or float(vol[r]) > float(vol[best]):
			best = r
	var c: Vector3 = (sum[best] as Vector3) / float(vol[best])
	return Vector3(c.x, float(top[best]) * 0.5, c.z)


## The character layer and the landmark of a built site prefab, in world space:
## {"character": BaseCharacter or null, "landmark": Vector3 (mid-height) or absent, "showpiece": Vector3 or absent}.
static func arrival_points(p: SitePrefab) -> Dictionary:
	var out: Dictionary = {"character": null}
	if p == null or not p.is_built or p.content == null or not p.is_inside_tree():
		return out
	for n: Node in p.content.get_children():
		var dr: Variant = n.get("dressing")
		if dr is StreetDressing and (dr as StreetDressing).is_inside_tree() and not out.has("landmark"):
			var info: Dictionary = (dr as StreetDressing).landmark_info()
			if str(info["kind"]) != "":
				var xf: Transform3D = (dr as StreetDressing).global_transform
				var foot: Vector3 = info["pos"]
				var tp: Vector3 = info["top"]
				var h: float = tp.y - foot.y if tp != Vector3.ZERO else 14.0
				out["landmark"] = xf * Vector3(foot.x, foot.y + maxf(h, 4.0) * 0.45, foot.z)
		var c: Variant = n.get("character")
		if c is BaseCharacter and is_instance_valid(c) and out["character"] == null:
			out["character"] = c
			var sp: Variant = (c as BaseCharacter).showpiece_world()
			if sp is Vector3:
				out["showpiece"] = sp
	return out


## [arrival] Lumi's heading as the rocket sets her down at `at` (world, on the ground) beside the
## rocket at `rocket`: the one, of 72 round the local up, whose play-camera view frames the points
## of interest best. `aims`: world points that should be in the frame and near its middle
## ([point, weight] each: the showpiece, the landmark); the rocket should be in the frame off to
## one side, never in front of an aim. `fallback`: the old heading (a mild tie-break toward it).
## cam_dist / pitch / vfov_deg / aspect: the play camera (SphereCam: arm, pitch, Camera3D.fov).
static func frame_heading(at: Vector3, rocket: Vector3, aims: Array, fallback: Vector3, cam_dist: float = 6.2, pitch: float = -0.32, vfov_deg: float = 70.0, aspect: float = 16.0 / 9.0) -> Vector3:
	var up: Vector3 = at.normalized()
	var f0: Vector3 = (fallback - up * fallback.dot(up)).normalized()
	if f0.length() < 0.5:
		f0 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	if aims.is_empty():
		return f0
	var half_v: float = deg_to_rad(vfov_deg) * 0.5
	var half_h: float = atan(tan(half_v) * aspect)
	var best: Vector3 = f0
	var best_s: float = -INF
	for k: int in 72:
		var f: Vector3 = f0.rotated(up, TAU * k / 72.0)
		var s: float = frame_score(at, up, f, rocket, aims, cam_dist, pitch, half_h) + 0.05 * f.dot(f0)
		if s > best_s + 0.0001:
			best_s = s
			best = f
	return best


## How well heading f frames the aims and the rocket (higher is better). See frame_heading.
static func frame_score(at: Vector3, up: Vector3, f: Vector3, rocket: Vector3, aims: Array, cam_dist: float, pitch: float, half_h: float) -> float:
	var focus: Vector3 = at + up * 1.1
	var cam: Vector3 = focus + (-f * cos(pitch) - up * sin(pitch)) * cam_dist
	var look: Vector3 = (focus - cam).normalized()
	var right: Vector3 = look.cross(up).normalized()
	var edge: float = half_h * 0.78  # inside the frame, clear of its edges
	var bear := func(x: Vector3) -> float:
		var v: Vector3 = x - cam
		var z: float = v.dot(look)
		var xr: float = v.dot(right)
		return atan2(xr, z)
	var s: float = 0.0
	var rb: float = bear.call(rocket + up * 1.6)
	var rd: float = (rocket - cam).length()
	var r_half: float = atan2(4.2, maxf(rd, 1.0))  # the rocket's half width as seen from the camera
	var w_top: float = 0.0
	for a0: Array in aims:
		w_top = maxf(w_top, float(a0[1]))
	for a: Array in aims:
		var x: Vector3 = a[0]
		var w: float = float(a[1])
		var b: float = bear.call(x)
		if absf(b) <= edge:
			s += w * (1.0 - 0.55 * pow(absf(b) / edge, 2.0))
		else:
			# [first-hour] Out of frame is out of frame: capped, so when two aims cannot share a frame the
			# heading keeps the heaviest aim (the showpiece) in frame instead of half-facing both.
			s -= w * (1.0 + (absf(b) - edge) / half_h) if w >= w_top else w * minf((absf(b) - edge) / half_h, 0.35)
		if absf(b - rb) < r_half and (x - cam).length() > rd:
			s -= w * 0.6 * (1.0 - absf(b - rb) / r_half)  # the rocket stands in front of it
	# The rocket: in the frame and off to one side (a foreground piece, not the subject).
	var ar: float = absf(rb)
	if ar <= edge:
		s += 0.5 * clampf(ar / (half_h * 0.3), 0.3, 1.0)
	else:
		s -= 0.5 * minf((ar - edge) / half_h, 1.0)
	return s


## [arrival] The heading for Lumi's touchdown at site i (world, at `at` on the ground), from the
## site's landmark and showpiece; `fallback` when the base has neither (or is not built).
static func arrival_heading(sm: SiteManager, i: int, at: Vector3, fallback: Vector3, cam: SphereCam = null) -> Vector3:
	if sm == null or DevHooks.has("arrive-north"):  # dev: the old touchdown heading (before/after frames)
		return fallback
	var pts: Dictionary = BaseCharacter.arrival_points(sm.prefab(i))
	var aims: Array = []
	if pts.has("showpiece"):
		aims.append([pts["showpiece"], 1.2])
	if pts.has("landmark"):
		aims.append([pts["landmark"], 1.0])
	if aims.is_empty():
		return fallback
	var dist: float = cam.distance if cam else 6.2
	var pitch: float = cam.pitch if cam else -0.32
	var vfov: float = cam.camera.fov if cam and cam.camera else 70.0
	var aspect: float = 16.0 / 9.0
	if cam and cam.is_inside_tree():
		var vs: Vector2 = cam.get_viewport().get_visible_rect().size
		if vs.y > 1.0:
			aspect = vs.x / vs.y
	return BaseCharacter.frame_heading(at, sm.pad_xf(i).origin, aims, fallback, dist, pitch, vfov, aspect)
