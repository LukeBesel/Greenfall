extends Node3D
## Bellford's streets look lived in where they are clean. When the last trash of a block of the home
## town is gone, its houses get
##   curtains behind the glass of the upstairs windows,
##   flower boxes under some of them, one after another,
##   and there is a chalk drawing on its pavement the next time Lumi looks that way.
## A dirty block has none of it, so a new game starts with bare streets.
## Nothing is saved: like planet/sites/town_life.gd it follows from the clean cells, so a loaded game
## shows at once what was earned. The windows are read from the facades that stand there
## (their "inst_xf", CityView), so nothing hangs where no window is.
## Cost: four draw calls for the whole town and no shadows. Between two repairs nothing runs, except
## one look a second while a drawing still waits.
## Dev: --home-touches-off, --home-touches-report (prints where to look).

const Kit := preload("res://art/kit/home_kit.gd")
const Lawns := preload("res://planet/sites/town_lawns.gd")

const HOME: String = "start_yard"
const FAR_M: float = 150.0        # measured from the middle of the town
const CURTAIN_SHARE: float = 0.7  # of the upstairs windows
const BOX_SHARE: float = 0.45     # of the windows that have room for one
const BOXES: int = 8              # at most, a block
const BOXES_LOW: int = 4
const BOX_FLOORS: int = 3         # higher up nobody sees them
const BOX_EVERY_S: float = 0.35
const BOX_GROW_S: float = 0.6
const BOX_AIR: float = 0.01        # between a box and the sill or wall behind it
const SETTLED_S: float = 1000.0   # a block that has had its flowers for a while
const CHALK_Y: float = 0.035      # over the pavement, under the kerb stones
const CHALK_IN: float = 11.85     # from the block's middle: between the house walls and the trees at the kerb
const CHALK_RINGS: int = 2
const LOOK_S: float = 1.0
const UNSEEN_M: float = 40.0      # from here a drawing on the ground is a pixel or two

const CLOTH: Array[String] = ["ddd3c0", "c9b48c", "b98d84", "8f9fac", "98a48b", "d8c7b4"]
const PETALS: Array[String] = ["b9483c", "efe8da", "d48c95", "9a8cba", "d79b42"]
const TIMBER: Array[Color] = [Color.WHITE, Color(0.82, 0.9, 0.93), Color(1.12, 0.98, 0.88)]

var site: VerdanceSite
var life: TownLife
var chalk_spots: Dictionary[Vector2i, Dictionary] = {}  # drawn: block -> spot
var _homes: Dictionary[Vector2i, Dictionary] = {}       # block -> {curtains, boxes}
var _age: Dictionary[Vector2i, float] = {}              # block -> seconds since its people came
var _coming: Dictionary[Vector2i, int] = {}             # block whose walls are being mended -> frames past half
var _pending: Dictionary[Vector2i, Dictionary] = {}     # drawings that wait until nobody looks
var _ctx: Dictionary = {}
var _boards: Array[Vector3] = []
var _glass: Dictionary[Mesh, Dictionary] = {}           # window model -> {glass, sill}
var _look: float = 0.0
var _curtains: MultiMeshInstance3D
var _boxes: MultiMeshInstance3D
var _blooms: MultiMeshInstance3D
var _chalk: MeshInstance3D


static func attach(vs: VerdanceSite, tl: TownLife) -> Node3D:
	var old := vs.get_node_or_null(^"HomeTouches")
	if old:
		old.free()
	if tl == null or vs.site_id != HOME or vs.layout == null or vs.layout.wild or DevHooks.has("home-touches-off"):
		return null
	var node: Node3D = new()
	node.name = "HomeTouches"
	node.site = vs
	node.life = tl
	vs.add_child(node)
	return node


func _ready() -> void:
	# Songbirds and walkers look for posts and obstacles by name (fauna/fauna_space.gd): these are none.
	_curtains = _many("Decal_curtains", Kit.curtains(), 0.92)
	_boxes = _many("Garden_window_boxes", Kit.flower_box(), 0.85)
	_blooms = _many("Garden_window_blooms", Kit.blossoms(), 0.85)
	_chalk = MeshInstance3D.new()
	_dress(_chalk, "Decal_chalk")
	life.settled.connect(_restore)
	life.repair_changed.connect(_changed)
	Settings.changed.connect(_write_boxes)
	windows(site, _glass)  # reads the window models now: in play that would hold up the frame a block is finished in
	_restore()  # the town may have settled before its decor was built again


func _many(nm: String, mesh: Mesh, rough: float) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = MultiMesh.new()
	mmi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mmi.multimesh.use_colors = true
	mmi.multimesh.mesh = mesh
	mmi.material_override = EggProps.vc(rough)
	_dress(mmi, nm)
	return mmi


func _dress(node: GeometryInstance3D, nm: String) -> void:
	node.name = nm
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = FAR_M
	node.visibility_range_end_margin = 10.0
	node.set_meta("no_collide", true)
	add_child(node)


# --- Blocks come and go --------------------------------------------------------------------------

func _restore() -> void:
	var found := {}
	for key: Vector2i in site.layout.blocks:
		if life.is_repaired(key) and not _age.has(key):
			if found.is_empty():
				found = windows(site, _glass)
			_move_in(key, SETTLED_S, found)
	_write_curtains()
	_write_boxes()
	_draw_chalk(true)
	if DevHooks.has("home-touches-report"):
		report()


func _changed(key: Vector2i, repaired: bool) -> void:
	if repaired:
		if not _age.has(key):
			_coming[key] = 0
			set_process(true)
		return
	_coming.erase(key)
	_pending.erase(key)
	_homes.erase(key)
	_age.erase(key)
	chalk_spots.erase(key)
	_write_curtains()
	_write_boxes()
	_write_chalk()


func _move_in(key: Vector2i, age: float, found: Dictionary) -> void:
	if _boards.is_empty():
		_boards = signs(site)
	_homes[key] = home_of(site, found.get(key, []), _boards)
	_age[key] = age
	if _ctx.is_empty():
		_ctx = TownGreen.context_of(site)
	var spot := chalk_spot(site, key, _ctx)
	if not spot.is_empty():
		_pending[key] = spot


func _process(delta: float) -> void:
	var here: Array[Vector2i] = []
	for key: Vector2i in _coming:
		# The walls get their missing windows halfway through the repair (CityView), a frame later at most.
		if life.repair_mix(key) >= 0.5:
			_coming[key] += 1
			if _coming[key] > 2:
				here.append(key)
	if not here.is_empty():
		var found := windows(site, _glass)
		for key: Vector2i in here:
			_coming.erase(key)
			_move_in(key, SETTLED_S if Settings.reduced_motion else 0.0, found)
		_write_curtains()
		_write_boxes()
	var growing := false
	for key: Vector2i in _age:
		if _age[key] < BOXES * BOX_EVERY_S + BOX_GROW_S:
			_age[key] += delta
			growing = true
	if growing:
		_write_boxes()
	if not _pending.is_empty():
		_look -= delta
		if _look <= 0.0:
			_look = LOOK_S
			_draw_chalk(false)
	set_process(growing or not _coming.is_empty() or not _pending.is_empty())


# --- Windows -------------------------------------------------------------------------------------

## The upstairs windows that have their glass now: block -> [{xf (the bay's start, +z out of the
## wall), glass (AABB in the bay), sill (how far it stands out), floor, bay, factory}]. `known`: the
## models read so far.
static func windows(vs: VerdanceSite, known: Dictionary = {}) -> Dictionary:
	var out := {}
	if vs.city == null:
		return out
	for node: Node in vs.city.get_children():
		var batch := node as MultiMeshInstance3D
		if batch == null or not batch.has_meta(LowMerge.META) or batch.multimesh == null or batch.multimesh.mesh == null:
			continue
		var glass := AABB()
		var sill := 0.0
		var looked := false
		for xf: Transform3D in batch.get_meta(LowMerge.META):
			if xf.origin.y < CityView.FLOOR_H - 0.1:
				continue
			if not looked:
				looked = true
				if not known.has(batch.multimesh.mesh):
					var panes := _glass_of(batch.multimesh.mesh)
					known[batch.multimesh.mesh] = {"glass": panes, "sill": sill_of(batch.multimesh.mesh, panes)}
				glass = known[batch.multimesh.mesh]["glass"]
				sill = known[batch.multimesh.mesh]["sill"]
			if glass.size.x < 0.5 or glass.size.y < 0.7:
				break  # a wall, a cornice, a lantern, a slit under a ceiling
			var key := vs.layout.block_key_at(xf.origin.x, xf.origin.z)
			var bay := _bay_of(vs, key, xf)
			if bay.is_empty():
				continue
			bay.merge({"xf": xf, "glass": glass, "sill": sill, "floor": roundi(xf.origin.y / CityView.FLOOR_H)})
			(out.get_or_add(key, []) as Array).append(bay)
	return out


static func _glass_of(mesh: Mesh) -> AABB:
	var box := AABB()
	for s: int in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		if mat == null or mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var points: PackedVector3Array = MeshData.arrays(mesh, s)[Mesh.ARRAY_VERTEX]
		if points.is_empty():
			continue
		box = AABB(points[0], Vector3.ZERO)
		for p: Vector3 in points:
			box = box.expand(p)
	return box


## How far a window model stands out of the wall where its boxes would hang. Read from the model that
## is drawn: the town's light copies (AssetLib.lite) have lost some of the sills their originals have.
static func sill_of(mesh: Mesh, glass: AABB) -> float:
	if glass.size.x < 0.5:
		return 0.0
	var corners := PackedVector3Array()  # not mesh.generate_triangle_mesh(): that reads from the graphics card
	for s: int in mesh.get_surface_count():
		var a := MeshData.plain(mesh, s)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_INDEX] == null:
			corners.append_array(points)
			continue
		for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			corners.append(points[i])
	var faces := TriangleMesh.new()
	if corners.is_empty() or not faces.create_from_faces(corners):
		return 0.0
	var out := 0.0
	for at: Vector3 in box_places(glass, 0.0):
		for i: int in 9:
			for k: int in 17:
				var p := Vector3(at.x + Kit.BOX.x * (i - 4) / 8.4, at.y - Kit.BOX.y * (k + 0.5) / 17.0, 0)
				var hit := faces.intersect_segment(p + Vector3.BACK, p)
				if not hit.is_empty():
					out = maxf(out, (hit["position"] as Vector3).z)
	return out


## Which house a facade piece belongs to: {bay, factory}, {} for a piece on no street front.
static func _bay_of(vs: VerdanceSite, key: Vector2i, xf: Transform3D) -> Dictionary:
	for house: Dictionary in vs.layout.blocks.get(key, {}).get("buildings", []):
		var frame: Array = BuildingDetail.facade_frame(house["rect"], house["face"])
		var off: Vector2 = Vector2(xf.origin.x, xf.origin.z) - (frame[0] as Vector2)
		var bay: float = off.dot(frame[1]) / CityView.BAY
		if absf(off.dot(house["face"])) < 0.05 and bay > -0.1 and bay < float(house["bays"]) - 0.9:
			return {"bay": roundi(bay), "factory": house["style"] == "factory"}
	return {}


## What hangs at these windows: {curtains: [[xf, colour]], boxes: [[xf, timber, petals]]}. The same
## window always gets the same things.
static func home_of(vs: VerdanceSite, found: Array, boards: Array[Vector3]) -> Dictionary:
	var curtains: Array = []
	var ranked: Array = []
	var rng := RandomNumberGenerator.new()
	for w: Dictionary in found:
		var xf: Transform3D = w["xf"]
		var glass: AABB = w["glass"]
		var mid := glass.get_center()
		rng.seed = hash((xf * mid * 10.0).round())
		var cloth := Kit.paint(CLOTH[rng.randi() % CLOTH.size()]) * rng.randf_range(0.85, 1.05)
		if rng.randf() < CURTAIN_SHARE:
			# Behind the glass, before the room (BuildingDetail stands it 0.31 m inside the wall).
			var wide := Vector3(glass.size.x * rng.randf_range(1.02, 1.1), glass.size.y * 1.04, 1.0)
			curtains.append([xf * Transform3D(Basis.from_scale(wide), Vector3(mid.x, mid.y, glass.position.z - 0.055)), cloth])
		var rank := rng.randf()
		var timber := TIMBER[rng.randi() % TIMBER.size()]
		var petals := Kit.paint(PETALS[rng.randi() % PETALS.size()])
		if rank < BOX_SHARE and box_fits(vs, w, boards):
			for at: Vector3 in box_places(glass, w["sill"]):
				ranked.append([rank, [xf * Transform3D(Basis.IDENTITY, at), timber, petals]])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return {"curtains": curtains, "boxes": ranked.slice(0, BOXES).map(func(r: Array) -> Array: return r[1])}


## One box under a narrow window, two under a wide one, before its sill or against the bare wall.
static func box_places(glass: AABB, sill: float) -> Array[Vector3]:
	var mid := glass.get_center()
	var at := Vector3(mid.x, glass.position.y - 0.06, sill + BOX_AIR)
	if glass.size.x < 1.5:
		return [at]
	var apart := Vector3(minf(glass.size.x * 0.26, 0.56), 0, 0)
	return [at - apart, at + apart]


static func box_fits(vs: VerdanceSite, w: Dictionary, boards: Array[Vector3]) -> bool:
	if w["floor"] > BOX_FLOORS or (w["bay"] == 0 and w["floor"] == 2 and not w["factory"]):
		return false  # that bay may have an iron balcony (BuildingDetail)
	var xf: Transform3D = w["xf"]
	var at: Vector3 = xf * Vector3((w["glass"] as AABB).get_center().x, 0, 0)
	for e: Vector2 in vs.city.escapes:
		if e.distance_to(Vector2(at.x, at.z)) < 3.4:
			return false
	if w["floor"] == 1:
		for board: Vector3 in boards:
			if Vector2(board.x - at.x, board.z - at.z).length() < 4.0:
				return false
	return true


## The shops' boards and neon reach up to the first windows.
static func signs(vs: VerdanceSite) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if vs.dressing:
		out.append_array(vs.dressing.neon_at)
		for board: Node3D in vs.dressing.find_children("*", "Label3D", true, false):
			out.append(_place_in(vs.dressing, board))
	return out


static func _place_in(root: Node, node: Node3D) -> Vector3:
	var at := Vector3.ZERO
	var up: Node = node
	while up != root and up is Node3D:
		at = (up as Node3D).transform * at
		up = up.get_parent()
	return at


# --- Chalk ---------------------------------------------------------------------------------------

## The place of a block's drawing: {kind, at (middle), n (from the block to its street), box (what it
## covers)}, {} for a block without one. Every block round the yard, every third in the ring after.
static func chalk_spot(vs: VerdanceSite, key: Vector2i, ctx: Dictionary) -> Dictionary:
	var block: Dictionary = vs.layout.blocks.get(key, {})
	var ring := maxi(absi(key.x), absi(key.y))
	if block.is_empty() or ring < 1 or ring > CHALK_RINGS or (ring == 2 and posmod(key.x + key.y * 2, 3) != 0):
		return {}
	if block.get("character", false) or int(block["type"]) == CityLayout.Block.HUB:
		return {}
	var rects: Array[Rect2] = []
	var keep: Array[Vector3] = []
	TownGreen.near_of(key, ctx, rects, keep)
	rects.append_array(Lawns.plan(vs, key, ctx))
	if vs.dressing:
		for cafe: Dictionary in vs.dressing.terraces:  # tables stand there
			var half: Vector2 = (cafe["along"] as Vector2).abs() * float(cafe["width"]) * 0.5 + (cafe["face"] as Vector2).abs() * 1.4
			rects.append(Rect2((cafe["c"] as Vector2) + (cafe["face"] as Vector2) * 1.4 - half, half * 2.0))
	var center := Vector2(key) * CityLayout.PITCH
	var kind := posmod(key.x * 2 + key.y * 3, Kit.DRAWINGS.size())  # no two neighbours the same
	var size: Vector2 = Kit.DRAWINGS[kind]["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([vs.seed_value, key, "chalk"])
	var sides: Array = range(4)
	# Along the streets that lead to the yard first.
	sides.sort_custom(func(a: int, b: int) -> bool: return TownGreen.side_axes(a)[0].dot(Vector2(key)) < TownGreen.side_axes(b)[0].dot(Vector2(key)))
	for side: int in sides:
		var axes := TownGreen.side_axes(side)
		var shift := rng.randf_range(-0.6, 0.6)
		for step: float in [0.0, 2.6, -2.6, 5.2, -5.2, 7.4, -7.4]:
			var at := center + axes[0] * CHALK_IN + axes[1] * (step + shift)
			var half := axes[0].abs() * size.y * 0.5 + axes[1].abs() * size.x * 0.5
			var box := Rect2(at - half, half * 2.0)
			if chalk_fits(vs, box, ctx, rects, keep):
				return {"kind": kind, "at": at, "n": axes[0], "box": box}
	return {}


## Only on dry, open pavement: off walls and kerb, posts, benches, pots, verges, tables and the lane.
static func chalk_fits(vs: VerdanceSite, box: Rect2, ctx: Dictionary, rects: Array[Rect2], keep: Array[Vector3]) -> bool:
	for p: Vector2 in corners(box) + [box.get_center()]:
		if vs.layout.surface_at(p.x, p.y) != CityLayout.Surface.SIDEWALK or vs._wet(p.x, p.y):
			return false
	if vs._street_blocks(box.get_center(), box.size.length() * 0.5):
		return false
	for r: Rect2 in rects:
		if r.grow(0.15).intersects(box):
			return false
	for k: Vector3 in keep:
		if box.grow(k.z).has_point(Vector2(k.x, k.y)):
			return false
	var long := box.size.x > box.size.y
	var n := ceili(maxf(box.size.x, box.size.y) / minf(box.size.x, box.size.y))
	var part := box.size / (Vector2(n, 1) if long else Vector2(1, n))
	for i: int in n:
		var p := box.position + part * 0.5 + (Vector2(part.x, 0) if long else Vector2(0, part.y)) * i
		if TownGreen.near_obstacle(ctx.get("hash", {}), p, part.length() * 0.5 + 0.25):
			return false
	for pots: Array in ctx.get("pots", {}).values():
		for pot: Transform3D in pots:
			if box.grow(0.3).has_point(Vector2(pot.origin.x, pot.origin.z)):
				return false
	return true


static func corners(box: Rect2) -> Array[Vector2]:
	return [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]


## Nobody sees a drawing appear: it is there when Lumi comes by again (`at_once`: a loaded game).
func _draw_chalk(at_once: bool) -> void:
	var before := chalk_spots.size()
	for key: Vector2i in _pending.keys():
		var spot: Dictionary = _pending[key]
		if _clean_under(spot) and (at_once or _unseen(spot)):
			_pending.erase(key)
			chalk_spots[key] = spot
	if chalk_spots.size() != before:
		_write_chalk()
	if not _pending.is_empty():
		set_process(true)


## The next block's trash can still lie over the edge of this one's pavement.
func _clean_under(spot: Dictionary) -> bool:
	if not spot.has("cells"):
		spot["cells"] = corners(spot["box"]).map(func(p: Vector2) -> int: return life.grid.cell_at(site.global_transform * Vector3(p.x, 0, p.y)))
	return spot["cells"].all(func(cell: int) -> bool: return cell >= 0 and not life.cells.is_dirty(cell))


func _unseen(spot: Dictionary) -> bool:
	var world: Node = life.manager.globe.get_parent() if life.manager and life.manager.globe else null
	var lumi: Variant = world.get("patch") if world else null
	if not lumi is Node3D:
		return true
	var at := site.global_transform * Vector3(spot["at"].x, 0, spot["at"].y)
	var cam := get_viewport().get_camera_3d()
	return cam == null or out_of_sight(at, (lumi as Node3D).global_position, cam.global_transform)


## Far from both Lumi and the camera, or behind the camera and not at his feet.
static func out_of_sight(at: Vector3, lumi: Vector3, eye: Transform3D) -> bool:
	var away := at.distance_to(lumi)
	return minf(away, at.distance_to(eye.origin)) > UNSEEN_M or (away > 5.0 and (at - eye.origin).dot(-eye.basis.z) < -2.0)


# --- What is drawn -------------------------------------------------------------------------------

func _write_curtains() -> void:
	var all: Array = []
	for key: Vector2i in _homes:
		all.append_array(_homes[key]["curtains"])
	var mm := _curtains.multimesh
	mm.instance_count = all.size()
	for i: int in all.size():
		mm.set_instance_transform(i, all[i][0])
		mm.set_instance_color(i, all[i][1])
	_curtains.visible = not all.is_empty()


func _write_boxes() -> void:
	var all: Array = []
	for key: Vector2i in _homes:
		var boxes: Array = _homes[key]["boxes"]
		for i: int in mini(boxes.size(), BOXES_LOW if Settings.quality == Settings.Quality.LOW else BOXES):
			var up := smoothstep(0.0, 1.0, (_age[key] - i * BOX_EVERY_S) / BOX_GROW_S)
			if up > 0.0:
				all.append([(boxes[i][0] as Transform3D).scaled_local(Vector3.ONE * up), boxes[i][1], boxes[i][2]])
	for k: int in 2:
		var node: MultiMeshInstance3D = [_boxes, _blooms][k]
		if node.multimesh.instance_count != all.size():
			node.multimesh.instance_count = all.size()
		for i: int in all.size():
			node.multimesh.set_instance_transform(i, all[i][0])
			node.multimesh.set_instance_color(i, all[i][1 + k])
		node.visible = not all.is_empty()


## All drawings in one mesh, upright for whoever stands in the street before the house.
func _write_chalk() -> void:
	_chalk.visible = not chalk_spots.is_empty()
	if chalk_spots.is_empty():
		_chalk.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for key: Vector2i in chalk_spots:
		var spot: Dictionary = chalk_spots[key]
		var drawing: Dictionary = Kit.DRAWINGS[spot["kind"]]
		var size: Vector2 = drawing["size"]
		var px: Rect2 = drawing["px"]
		var n: Vector2 = spot["n"]
		var right := Vector2(n.y, -n.x)
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var p: Vector2 = spot["at"] + right * (c.x - 0.5) * size.x + n * (c.y - 0.5) * size.y
			st.set_normal(Vector3.UP)
			st.set_uv((px.position + px.size * c) / Kit.ATLAS_PX)
			st.add_vertex(Vector3(p.x, CHALK_Y, p.y))
	_chalk.mesh = st.commit()
	_chalk.material_override = Kit.chalk()


## {curtains, boxes, chalk}: how much hangs and lies there now.
func counts() -> Dictionary:
	return {"curtains": _curtains.multimesh.instance_count, "boxes": _boxes.multimesh.instance_count, "chalk": chalk_spots.size()}


func report() -> void:
	print("[home-touches] %s" % counts())
	for key: Vector2i in chalk_spots:
		print("[home-touches] block %s: chalk %s at %s" % [key, Kit.DRAWINGS[chalk_spots[key]["kind"]]["id"], chalk_spots[key]["at"].snapped(Vector2(0.1, 0.1))])
	for key: Vector2i in _homes:
		for box: Array in (_homes[key]["boxes"] as Array).slice(0, 2):
			print("[home-touches] block %s: flower box at %s" % [key, (box[0] as Transform3D).origin.snapped(Vector3.ONE * 0.1)])
