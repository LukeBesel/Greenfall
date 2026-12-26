class_name Decor
extends Node3D
## [late] Garden Mode decorations in this district (data/decor.json). Pure helpers are static
## (footprints, costs, charm); the live node builds the placed items and saves them in
## GameState.world["decor"] = {"items": [{t, x, z, r}]} (x, z = grid cell of the footprint's
## corner, r = quarter turns). Charm (the sum of every item's charm) is cached in
## GameState.world["decor_charm"] and gives this district a small plant-growth bonus through
## CradleMode.stat_mod -> Decor.stat_mult.
##
## Wildlife hook (no dependency either way): every placed item is a Node3D in group "decor" with
##   meta "decor_type" (String) and meta "decor_wildlife" (Array of animal kinds that like it,
##   e.g. "cat", "bird", "deer"), plus group "decor_<type>". `Decor.liked_by(tree, kind)` lists them.

const PATH: String = "res://data/decor.json"

static var _cfg: Dictionary = {}

var world: Node
var items: Array = []           # [{t, x, z, r}]
var nodes: Array[Node3D] = []   # parallel to items
var _occupied: Dictionary = {}  # Vector2i cell -> item index
var _retired: Array = []       # saved records with no current catalogue entry


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func types() -> Array:
	return cfg().get("types", [])


static func type_ids() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in types():
		out.append(str(t["id"]))
	return out


static func def(id: String) -> Dictionary:
	for t: Dictionary in types():
		if str(t["id"]) == id:
			return t
	return {}


static func grid() -> float:
	return float(cfg().get("grid", 1.0))


## Cells a decoration covers (pure). Odd quarter turns swap width and depth.
static func footprint(type_id: String, cell: Vector2i, rot: int) -> Array[Vector2i]:
	var sz: Array = def(type_id).get("size", [1, 1])
	var w: int = int(sz[0])
	var d: int = int(sz[1])
	if rot % 2 == 1:
		var tmp: int = w
		w = d
		d = tmp
	var out: Array[Vector2i] = []
	for i: int in w:
		for j: int in d:
			out.append(cell + Vector2i(i, j))
	return out


## World position of a footprint's centre (y = 0).
static func center_of(type_id: String, cell: Vector2i, rot: int) -> Vector3:
	var cells: Array[Vector2i] = footprint(type_id, cell, rot)
	var s := Vector2.ZERO
	for c: Vector2i in cells:
		s += Vector2(c) + Vector2(0.5, 0.5)
	s /= float(cells.size())
	return Vector3(s.x, 0.0, s.y) * grid()


static func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / grid())), int(floor(p.z / grid())))


static func charm_of(item_list: Array) -> float:
	var c: float = 0.0
	for it: Dictionary in item_list:
		c += float(def(str(it.get("t", ""))).get("charm", 0.0))
	return c


## Plant-growth bonus from a charm score (pure): charm_growth per point, capped.
static func charm_bonus(charm: float) -> float:
	return minf(charm * float(cfg().get("charm_growth", 0.004)), float(cfg().get("charm_cap", 0.08)))


## Economy.stat hook (via CradleMode.stat_mod): this district's charm speeds its plants up a little.
static func stat_mult(stat_id: String) -> float:
	if stat_id != "plant_growth":
		return 1.0
	return 1.0 + charm_bonus(float(GameState.world.get("decor_charm", 0.0)))


## What it costs, as {currency: amount}.
static func cost(type_id: String) -> Dictionary:
	return def(type_id).get("cost", {})


static func cost_text(type_id: String) -> String:
	return Currencies.cost_text(cost(type_id))  # [money]


## Why it can't be bought ("" = it can).
static func buy_block_reason(type_id: String) -> String:
	var d: Dictionary = def(type_id)
	if d.is_empty():
		return "unknown"
	var finds: int = int(d.get("needs_finds", 0))
	if finds > 0 and Collection.count() < finds:
		return TranslationServer.translate("Needs %d Collection finds (%d so far)") % [finds, Collection.count()]
	if not GameState.can_afford_all(cost(type_id)):  # [money]
		return TranslationServer.translate("Needs %s") % cost_text(type_id)
	return ""


## Garden Mode is open in this district: after any Cradle finale, or with the base at level 5.
static func unlocked() -> bool:
	return CradleMode.unlocked() or int(GameState.world.get("hub_level", 1)) >= int(cfg().get("unlock_hub_level", 5)) or DevHooks.has("garden")


## Animals of `kind` can find the decorations they like through this (wildlife hook).
static func liked_by(tree: SceneTree, kind: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in tree.get_nodes_in_group("decor"):
		if n is Node3D and kind in (n.get_meta("decor_wildlife", []) as Array):
			out.append(n)
	return out


# --- Live node ---------------------------------------------------------------------------

func setup(p_world: Node) -> void:
	world = p_world
	name = "Decor"
	add_to_group("persist")
	_globe = world.get("orbit") != null  # [orbB]
	var st: Variant = _state()
	if st is Dictionary:
		for it: Variant in (st as Dictionary).get("items", []):
			if not it is Dictionary:
				continue
			if def(str(it.get("t", ""))).is_empty():
				# Round-trip old placements without a prop, charm or occupied cell.
				_retired.append(it.duplicate(true))
			else:
				_add((it as Dictionary).duplicate(), false)
	_count_kinds()
	_store()
	_block_robots()


func persist_save() -> void:
	_store()


func _store() -> void:
	var saved := {"items": (items + _retired).duplicate(true)}
	if _globe and hub_index != 0:  # [orbB] another hub's garden: its own list in the start site's dict
		if not GameState.world.get("orbit_decor") is Dictionary:
			GameState.world["orbit_decor"] = {}
		(GameState.world["orbit_decor"] as Dictionary)[str(hub_index)] = saved
	else:
		GameState.world["decor"] = saved
	GameState.world["decor_charm"] = charm_of(items)  # (the globe: the charm of the hub Lumi is at)


func charm() -> float:
	return charm_of(items)


## Keep the history in the save, but only count types in the current garden.
func _count_kinds() -> void:
	var kinds: Variant = GameState.flags.get("decor_kinds")
	if kinds is Array:
		var count := 0
		for t: Dictionary in types():
			if t["id"] in kinds:
				count += 1
		GameState.stats["decor_kinds"] = float(count)


## Why a decoration can't go here ("" = it can). Ignores cost.
func place_block_reason(type_id: String, cell: Vector2i, rot: int, ignore_item: int = -1) -> String:
	if def(type_id).is_empty():
		return "unknown"
	if world == null or world.get("field") == null:
		return "no field"
	var f: HexField = world.field
	var yard: float = float(cfg().get("yard_radius", 9.0))
	var lumi: Node3D = world.get("patch") as Node3D
	for c: Vector2i in footprint(type_id, cell, rot):
		var p := Vector3((c.x + 0.5) * grid(), 0.0, (c.y + 0.5) * grid())
		if lumi != null and lumi.is_inside_tree() and _lumi_on(lumi, c):
			return TranslationServer.translate("Something is already here")
		if _globe:  # [orbB] the site's yard has its machines at anchors, and buildings with colliders
			p.y = ground_y(p)
			if _near_anchor(p):
				return TranslationServer.translate("Too close to the base machines")
			if _solid_at(p):
				return TranslationServer.translate("Something is already here")
		elif Vector2(p.x, p.z).length() < yard:
			return TranslationServer.translate("Too close to the base machines")
		var h: int = f.hex_at(to_global(p)) if _globe else f.hex_at(p)
		if h < 0:
			return TranslationServer.translate("Too far from the base")
		if f.is_water(h):
			return TranslationServer.translate("That's water")
		if f.hex_hub[h] == 0 and not f.is_clean(h):
			return TranslationServer.translate("Clean this hex first")
		if f.locked.has(h):
			return TranslationServer.translate("Frozen in")
		if f.layout != null and f.layout.surface_at(p.x, p.z) == CityLayout.Surface.BUILDING:
			return TranslationServer.translate("A building is in the way")
		if _occupied.has(c) and int(_occupied[c]) != ignore_item:
			return TranslationServer.translate("Something is already here")
	if _globe and _robots_block(type_id, cell, rot):
		return TranslationServer.translate("Robots need a way through here")
	return ""


## Lumi's body (a 0.5 m round column) reaches onto cell `c`: nothing is put down on him (the
## solid check below leaves his physics layer out, and a statue stood round him).
func _lumi_on(lumi: Node3D, c: Vector2i) -> bool:
	var l: Vector3 = to_local(lumi.global_position) if is_inside_tree() else lumi.global_position
	var g: float = grid()
	var dx: float = maxf(maxf(c.x * g - l.x, l.x - (c.x + 1) * g), 0.0)
	var dz: float = maxf(maxf(c.y * g - l.z, l.z - (c.y + 1) * g), 0.0)
	return Vector2(dx, dz).length() < Patch.BODY_R


func item_at(cell: Vector2i) -> int:
	return int(_occupied.get(cell, -1))


## Buys and places a decoration. Returns false (nothing spent) if it can't go there.
func place(type_id: String, cell: Vector2i, rot: int, pay: bool = true, fx: bool = true) -> bool:
	if place_block_reason(type_id, cell, rot) != "":
		return false
	if pay:
		if buy_block_reason(type_id) != "":
			return false
		GameState.spend_all(cost(type_id))  # [money]
	_add({"t": type_id, "x": cell.x, "z": cell.y, "r": rot % 4}, fx)
	GameState.inc_stat("decor_placed")
	var kinds: Array = GameState.flags.get("decor_kinds", [])
	if not (type_id in kinds):
		kinds.append(type_id)
	GameState.flags["decor_kinds"] = kinds
	_count_kinds()
	GameState.stats["decor_charm_best"] = maxf(float(GameState.stats.get("decor_charm_best", 0.0)), charm())
	_store()
	_block_robots()
	return true


## Takes a decoration back (everything it cost is returned). Returns its item, or {}.
func remove(index: int, refund: bool = true) -> Dictionary:
	if index < 0 or index >= items.size():
		return {}
	var it: Dictionary = items[index]
	if refund:
		# [O024] A refund, not income: picking an item up must not count as cubes earned (income
		# rate, lifetime and production totals), which requests, events and Lumi levels pay from.
		var c: Dictionary = Currencies.fold(cost(str(it["t"])))
		for id: String in Currencies.IDS:
			if float(c.get(id, 0.0)) > 0.0:
				GameState.refund_currency(id, BigNum.from_float(float(c[id])))
	nodes[index].queue_free()
	items.remove_at(index)
	nodes.remove_at(index)
	_reindex()
	_store()
	_block_robots()
	return it


## A building goes up on `ground` (x, z in this garden's metres): every decoration that reaches onto
## it is picked up, for its price, as if the player had done it.
func make_room(ground: Rect2) -> void:
	var names: Array[String] = []
	for i: int in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		for c: Vector2i in footprint(str(it["t"]), Vector2i(int(it["x"]), int(it["z"])), int(it.get("r", 0))):
			if ground.intersects(Rect2(Vector2(c) * grid(), Vector2.ONE * grid())):
				remove(i)
				var nm: String = tr(str(def(str(it["t"])).get("name", "")))
				if not nm in names:
					names.append(nm)
				break
	if not names.is_empty():
		EventBus.toast.emit(tr("Picked up: %s. Put it down somewhere else, or leave it in storage.") % ", ".join(names), "hint")


func _add(it: Dictionary, fx: bool) -> void:
	var t: String = str(it["t"])
	var cell := Vector2i(int(it["x"]), int(it["z"]))
	var rot: int = int(it.get("r", 0))
	var n: Node3D = DecorProps.build(t)
	n.name = "Decor_%s_%d" % [t, items.size()]
	n.add_to_group("decor")
	n.add_to_group("decor_" + t)
	n.set_meta("decor_type", t)
	n.set_meta("decor_wildlife", (def(t).get("wildlife", []) as Array).duplicate())
	add_child(n)
	var p: Vector3 = center_of(t, cell, rot)
	if world and world.get("layout") != null and world.layout:
		p.y = clampf(world.layout.height_at(p.x, p.z), 0.0, 0.3)
	n.position = p
	n.rotation.y = rot * PI * 0.5
	if _globe:  # [orbB] frame-local, on the ground's own up
		p.y = ground_y(p)
		n.transform = Transform3D(up_basis(p) * Basis(Vector3.UP, rot * PI * 0.5), p)
	items.append({"t": t, "x": cell.x, "z": cell.y, "r": rot})
	nodes.append(n)
	_reindex()
	if fx:
		Vfx.burst("sparkle", n.to_global(Vector3(0, 0.8, 0)), Color(0.75, 1.0, 0.7), 0.8)
		Audio.play("pop", 1.0, -6.0)
		var s0: Vector3 = n.scale
		n.scale = s0 * 0.6
		n.create_tween().tween_property(n, "scale", s0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reindex() -> void:
	_occupied.clear()
	for i: int in items.size():
		var it: Dictionary = items[i]
		for c: Vector2i in footprint(str(it["t"]), Vector2i(int(it["x"]), int(it["z"])), int(it.get("r", 0))):
			_occupied[c] = i


# --- [orbB] The globe: a garden per hub, in the hub frame (planet/orbit/hub_frame.gd) -----------
# Grid cells are hub-frame metres (site-local, +Y up). Hub 0 keeps GameState.world["decor"] (the
# flat key); other hubs keep GameState.world["orbit_decor"][hub].

var hub_index: int = 0  # set by the frame host
var _globe: bool = false


func _state() -> Variant:
	if _globe and hub_index != 0:
		return (GameState.world.get("orbit_decor", {}) as Dictionary).get(str(hub_index))
	return GameState.world.get("decor")


## Frame-local ground height at p (x, z).
func ground_y(p: Vector3) -> float:
	if not _globe:
		return clampf(world.layout.height_at(p.x, p.z), 0.0, 0.3) if world.get("layout") != null and world.layout else 0.0
	return to_local((world.field as SphereField).terrain.ground(to_global(Vector3(p.x, 0.0, p.z)).normalized())).y


## Frame-local basis whose +Y is the ground's own up at p.
func up_basis(p: Vector3) -> Basis:
	if not _globe:
		return Basis.IDENTITY
	var up: Vector3 = (global_basis.inverse() * (world.field as SphereField).up_at(to_global(p))).normalized()
	return Basis(Quaternion(Vector3.UP, up))


const YARD_ANCHORS: Array[String] = ["bench", "depot", "bin", "pod", "signal_tower", "telescope", "radio", "locker", "nursery", "rocket_pad", "stations", "bot_bay"]
## Room kept round a machine's anchor, past a build spot's or the rocket's outline, and round the
## point Lumi stands at to use one (m, to a cell's centre).
const ANCHOR_M: float = 2.2
const SPOT_EDGE_M: float = 0.6
const E_POINT_M: float = 1.0
## The Sled Post's plinth, and the ground the parked hover-sled takes beside it (1.0 x 1.8 m, on
## any heading).
const SLED_POST_SIZE := Vector2(0.7, 0.7)
const SLED_PARK_SIZE := Vector2(1.8, 1.8)
const SCRUBBER_SIZE := Vector2(1.45, 1.6)  # YardSite's body for one Air Scrubber
const FABRICATOR_SIZE := Vector2(4.4, 3.2)  # FabricatorModel's body
const FABRICATOR_AT := Vector3(0, 0, -0.3)  # and its middle, from the anchor
const LAMP_M: float = 1.2  # a yard lamp is only a post
const HAND_PLATE_M: float = 1.3  # round the recycler's hand plate (1.1 m square): Lumi carries bales onto it


## A base's machines, the marked spots they are built on, their E points and the rocket's pad take
## no decoration, at every base: a fountain stood on a far base's Bot Bay spot or under the
## rocket. Placed ones are not checked again: a decoration an old save has there stays where it is
## and can be picked up.
func _near_anchor(p: Vector3) -> bool:
	var so: Node = world.get("orbit")
	if so == null:
		return false
	var orbit := so as SliceOrbit
	var sm: SiteManager = orbit.globe.site_manager if orbit and orbit.globe else null
	if sm and hub_index >= 0 and hub_index < sm.sites.size():  # where the rocket stands and lands
		if _in_spot(sm.pad_xf(hub_index), FarYard.ROCKET_SIZE, p):
			return true
	if hub_index == 0:
		if sm:  # the Sled Post (built or not: its spot is fixed) and where a called sled parks
			var pad: Transform3D = sm.pad_xf(0)
			if _in_spot(pad * Transform3D(Basis(), SledPost.POST), SLED_POST_SIZE, p) or _in_spot(pad * Transform3D(Basis(), SledPost.PARK), SLED_PARK_SIZE, p):
				return true
		for nm: String in YARD_ANCHORS:
			var a: Vector3 = to_local(so.call("yard_point", nm))
			if Vector2(a.x - p.x, a.z - p.z).length() < ANCHOR_M:
				return true
		return orbit != null and _later_machine(orbit, sm, p)
	var fy: FarYard = FarYard.of(world)
	if fy == null:
		return false
	for id: String in FarYard.ORDER:  # the spots as this base's yard has them (a prefab planet's are its own)
		var spot: Node3D = fy.spot_node(hub_index, id)
		if spot and spot.is_inside_tree() and _in_spot((spot.get_parent() as Node3D).global_transform, (FarYard.SPOTS[id] as Array)[2], p):
			return true
		var e: Variant = fy.spot_point(hub_index, id)
		if e is Vector3 and _flat_m(to_local(e), p) < E_POINT_M:
			return true
	var park: Variant = fy.sled_park(hub_index)  # its Sled Post built or not, as at the home base
	if park is Transform3D and _in_spot(park, SLED_PARK_SIZE, p):
		return true
	var dep: Depot = fy.depot_spot(hub_index)
	if dep and dep.is_inside_tree():
		if _flat_m(to_local(dep.global_position), p) < ANCHOR_M or _flat_m(to_local(dep.bin_world()), p) < ANCHOR_M:
			return true
	return false


## Machines of the home yard that can still be bought when Garden Mode is open, on spots nothing
## marks: the next Air Scrubbers, the recycler with its hand plate, the generator, the Bot
## Fabricator, the yard's lamps and, while the player plants by hand, the compost press. They went
## up inside a statue that stood there.
func _later_machine(orbit: SliceOrbit, sm: SiteManager, p: Vector3) -> bool:
	if _flat_m(to_local(orbit.yard_point("generator")), p) < ANCHOR_M:
		return true
	if not AutoGrow.on() and _flat_m(to_local(orbit.yard_point("composter")), p) < ANCHOR_M:
		return true
	for nm: String in YardSite.LAMP_ANCHORS:
		if _flat_m(to_local(orbit.yard_point(nm)), p) < LAMP_M:
			return true
	var fab: Array = orbit.yard_slot("fabricator", Vector3.ZERO)
	var fab_xf: Transform3D = (fab[0] as Node3D).global_transform * (fab[1] as Transform3D)
	if _in_spot(fab_xf * Transform3D(Basis(), FABRICATOR_AT), FABRICATOR_SIZE, p):
		return true
	var st: Stations = Stations.of(world)
	if st:
		if _flat_m(to_local(st.to_global(st.recycler_at)), p) < ANCHOR_M:
			return true
		if _flat_m(to_local(st.to_global(st.recycler_at + Recycler.PAD_LOCAL)), p) < HAND_PLATE_M:
			return true
	var yard: SitePrefab = sm.prefab(0) if sm else null
	var hub := world.get("hub") as Hub
	if yard and hub:
		for i: int in int(hub.scrubber_def().get("max", 0)):
			if _in_spot(yard.global_transform * YardSite.scrubber_xf(i), SCRUBBER_SIZE, p):
				return true
	return false


## p (frame-local) lies on a marked spot (its world transform, x across and z deep), its edge
## strip or where Lumi stands at its front (+Z) to use it.
func _in_spot(xf: Transform3D, size: Vector2, p: Vector3) -> bool:
	var l: Vector3 = xf.affine_inverse() * to_global(p)
	if absf(l.x) < size.x * 0.5 + SPOT_EDGE_M and absf(l.z) < size.y * 0.5 + SPOT_EDGE_M:
		return true
	return Vector2(l.x, l.z - (size.y * 0.5 + 0.9)).length() < E_POINT_M


static func _flat_m(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _solid_at(p: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var sh := CylinderShape3D.new()
	sh.radius = grid() * 0.42
	sh.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(global_basis.orthonormalized(), to_global(p + Vector3(0, 1.15, 0)))
	q.collision_mask = 1 | PhysLayers.PROP  # the static world and props (the site prefabs' structures)
	q.exclude = _own_bodies()
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _own_bodies() -> Array[RID]:
	var out: Array[RID] = []
	for n: Node3D in nodes:
		for sb: Node in n.find_children("*", "StaticBody3D", true, false):
			out.append((sb as StaticBody3D).get_rid())
	return out


# --- Robots and solid decorations -----------------------------------------------------------
# Globe robots never touch physics: they drove through every statue, fountain and bench. Each
# decoration with a collider is given to the crew as ground circles (SphereCrew.set_obstacles,
# one list per hub, as the yard machines are), on load and whenever one is placed or picked up.
# So that a garden can never shut a robot in or out, a placement is refused when a robot stands
# on the spot, or when it would close the last way a robot has into a piece of ground.

## Room a robot needs to a decoration's circle (the widest body is 0.65 m).
const ROBOT_M: float = 0.7
## Decoration colliders are cut into circles about this far apart (a tight fit, low ones too).
const ROBOT_STEP_M: float = 1.2
## The way-through check: its grid, and how far from the new decoration ground counts as open.
const WAY_STEP_M: float = 0.5
const WAY_OPEN_M: float = 20.0

static var _boxes: Dictionary = {}  # type id -> [[Transform3D in the prop, Vector3 size], ...]
var _blocking: bool = false  # this hub's list at the crew is not empty


## The collider boxes of a decoration type, in the prop's own frame ([] = robots and Lumi pass).
static func solid_boxes(type_id: String) -> Array:
	if not _boxes.has(type_id):
		var out: Array = []
		if not def(type_id).is_empty():
			var n: Node3D = DecorProps.build(type_id)
			for sb: Node in n.find_children("*", "StaticBody3D", true, false):
				for c: Node in sb.get_children():
					var cs: CollisionShape3D = c as CollisionShape3D
					if cs != null and cs.shape is BoxShape3D and not cs.disabled:
						var xf: Transform3D = cs.transform
						var up: Node = sb
						while up != n and up is Node3D:
							xf = (up as Node3D).transform * xf
							up = up.get_parent()
						out.append([xf, (cs.shape as BoxShape3D).size])
			n.free()
		_boxes[type_id] = out
	return _boxes[type_id]


func _crew() -> SphereCrew:
	var so: Node = world.get("orbit") if is_instance_valid(world) else null
	var oc: OrbitCrews = so.get("crews") as OrbitCrews if so != null else null
	return oc.crew if oc != null and is_instance_valid(oc.crew) and oc.crew.surface != null else null


## The crew's circles ([[unit direction, radius m], ...]) for one decoration at `cell`.
func _robot_circles(crew: SphereCrew, type_id: String, cell: Vector2i, rot: int) -> Array:
	var out: Array = []
	var boxes: Array = solid_boxes(type_id)
	if boxes.is_empty() or not is_inside_tree():
		return out
	var p: Vector3 = center_of(type_id, cell, rot)
	p.y = ground_y(p)
	var xf: Transform3D = global_transform * Transform3D(up_basis(p) * Basis(Vector3.UP, rot * PI * 0.5), p)
	for b: Array in boxes:
		var size: Vector3 = b[1]
		size.y = maxf(size.y, SphereObstacles.MIN_H + 0.1)  # a bench and a fountain's basin are low: round them too
		out.append_array(SphereObstacles._circles_of(xf * (b[0] as Transform3D), AABB(-size * 0.5, size), crew.surface, ROBOT_STEP_M))
	return out


## Tells the crew where this hub's solid decorations stand.
func _block_robots() -> void:
	var crew: SphereCrew = _crew()
	if not _globe or crew == null or not is_inside_tree():
		return
	var circles: Array = []
	for it: Dictionary in items:
		circles.append_array(_robot_circles(crew, str(it["t"]), Vector2i(int(it["x"]), int(it["z"])), int(it.get("r", 0))))
	if circles.is_empty() and not _blocking:
		return
	_blocking = not circles.is_empty()
	# (They close no hex to the crew's routes: a statue near a hex's middle shut all 17 m of it.)
	crew.set_obstacles("decor%d" % hub_index, circles, false)


## A robot stands where this decoration would go, or it would close ground off from the robots.
func _robots_block(type_id: String, cell: Vector2i, rot: int) -> bool:
	if solid_boxes(type_id).is_empty():
		return false
	var crew: SphereCrew = _crew()
	if crew == null or crew.swarm == null:
		return false
	var fresh: Array = _robot_circles(crew, type_id, cell, rot)
	if fresh.is_empty():
		return false
	var radius: float = crew.surface.radius
	for u: Dictionary in crew.units:
		var d: Vector3 = crew.unit_dir(u)
		for ob: Array in fresh:
			if d.angle_to(ob[0]) * radius < float(ob[1]) + ROBOT_M:
				return true
	return _closes_ground(crew, fresh, center_of(type_id, cell, rot))


## Frame-local ground point (x, z) of a unit direction.
func _flat(crew: SphereCrew, d: Vector3) -> Vector2:
	var l: Vector3 = to_local(crew.surface.ground(d))
	return Vector2(l.x, l.z)


## With the circles `fresh` added to what already stands (buildings, machines, decorations), a
## piece of ground beside them that a robot can drive to now could no longer be reached: a ring
## or a wall with its last gap closed. Checked on a WAY_STEP_M grid in the hub frame, a robot
## needing ROBOT_M to every circle; ground WAY_OPEN_M from the new decoration counts as open.
func _closes_ground(crew: SphereCrew, fresh: Array, ctr3: Vector3) -> bool:
	var ctr := Vector2(ctr3.x, ctr3.z)
	var base: Dictionary = {}   # grid point -> true: no robot fits there now
	var added: Dictionary = {}  # ... nor there with the new decoration
	var at: Vector3 = crew.surface.up_at(to_global(Vector3(ctr3.x, ground_y(ctr3), ctr3.z)))
	for ob: Array in crew.swarm.obstacles_near(at, WAY_OPEN_M + 2.0):
		_stamp(base, _flat(crew, ob[0]), float(ob[1]) + ROBOT_M)
	var seeds: Array[Vector2i] = []
	var seen_seed: Dictionary = {}
	for ob: Array in fresh:
		var c: Vector2 = _flat(crew, ob[0])
		var r: float = float(ob[1]) + ROBOT_M
		_stamp(added, c, r)
		var reach: float = r + WAY_STEP_M * 2.0
		for ix: int in range(floori((c.x - reach) / WAY_STEP_M), ceili((c.x + reach) / WAY_STEP_M) + 1):
			for iz: int in range(floori((c.y - reach) / WAY_STEP_M), ceili((c.y + reach) / WAY_STEP_M) + 1):
				var k := Vector2i(ix, iz)
				if not seen_seed.has(k):
					seen_seed[k] = true
					seeds.append(k)
	var open: Dictionary = {}    # points known to reach open ground with the decoration there
	var pocket: Dictionary = {}  # points shut in with it, and shut in before it too
	for s: Vector2i in seeds:
		if base.has(s) or added.has(s) or open.has(s) or pocket.has(s):
			continue
		var shut: Dictionary = _flood(s, ctr, base, added, open)
		if shut.is_empty():
			continue
		if _flood(s, ctr, base, {}, {}).is_empty():
			return true  # it reached open ground until now
		pocket.merge(shut)
	return false


static func _stamp(into: Dictionary, c: Vector2, r: float) -> void:
	for ix: int in range(ceili((c.x - r) / WAY_STEP_M), floori((c.x + r) / WAY_STEP_M) + 1):
		for iz: int in range(ceili((c.y - r) / WAY_STEP_M), floori((c.y + r) / WAY_STEP_M) + 1):
			if Vector2(ix * WAY_STEP_M - c.x, iz * WAY_STEP_M - c.y).length() < r:
				into[Vector2i(ix, iz)] = true


## The grid points a robot can reach from `from` without leaving them for open ground (more than
## WAY_OPEN_M from `ctr`, or a point of `open`): {} when it gets out (the way out is added to
## `open`), else every point of the shut piece of ground. Outward first, so open ground is quick.
static func _flood(from: Vector2i, ctr: Vector2, wall_a: Dictionary, wall_b: Dictionary, open: Dictionary) -> Dictionary:
	var seen: Dictionary = {from: true}
	var stack: Array[Vector2i] = [from]
	var out_sq: float = WAY_OPEN_M * WAY_OPEN_M
	while not stack.is_empty():
		var cur: Vector2i = stack.pop_back()
		if open.has(cur) or (Vector2(cur) * WAY_STEP_M).distance_squared_to(ctr) > out_sq:
			open.merge(seen)
			return {}
		var next: Array[Vector2i] = []
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + step
			if seen.has(nb) or wall_a.has(nb) or wall_b.has(nb):
				continue
			seen[nb] = true
			next.append(nb)
		# The neighbour farthest from the decoration is looked at first (it is pushed last).
		next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (Vector2(a) * WAY_STEP_M).distance_squared_to(ctr) < (Vector2(b) * WAY_STEP_M).distance_squared_to(ctr))
		stack.append_array(next)
	return seen
