class_name StreetWakes
extends Node3D
## "The street wakes up": seven small one-time moments spread over the long job of cleaning Bellford's
## west bank (data/street_wakes.json): pigeons take the traffic light, a hydrant sneezes, the light
## starts again and a Scoopie waits for it, an old tune plays behind a window, washing runs out between
## two houses, a cat takes a doorstep, a shop opens. Each waits until enough blocks are clean, then for
## a block cleaned near Lumi with a fitting spot in his view, so he sees it. It plays by itself, takes
## no control and leaves its trace on the street (planet/bellford/street_scene.gd).
## Made by Bellford in the start town's frame (metres, +Y up). Saved: GameState.flags.street_wakes
## {id: [x, y, z] where it happened}; a moment counts from its first second, and a load only puts the
## traces back. What was missed may still come while Lumi cleans on in town; a save already past the
## bank without any gets none.
## Dev: --street-wakes[=id+id] plays them in turn with Lumi put in front; --street-report lists the spots.

const FLAG: String = "street_wakes"
const POLL_S: float = 0.5
const NEAR_M: float = 34.0
const CROWN_M: float = 1.7
const ON_A_WALL: Array[String] = ["tune", "washing", "shutter"]
const MOST_SHUTTERS: int = 8

static var _cfg: Dictionary = {}

var so: SliceOrbit
var town: VerdanceSite
var scenes: Dictionary[String, StreetScene] = {}
## Closed shops: where a shutter hangs from the start.
var shops: Array[Dictionary] = []

var _spots: Dictionary[String, Array] = {}
var _shut: MultiMesh
var _t: float = 0.0
var _open: float = 0.0
var _gap: float = 0.0
var _clean_at := Vector3.ZERO
var _line: Dictionary = {}
var _line_in: float = 0.0
var _dev: PackedStringArray = []
var _dev_wait: float = 6.0


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/street_wakes.json")
	return _cfg


static func attach(bellford: Bellford) -> StreetWakes:
	if bellford.so == null or bellford.so.globe.sites.is_empty():
		return null
	var s := StreetWakes.new()
	s.name = "StreetWakes"
	s.so = bellford.so
	bellford.add_child(s)
	s.global_transform = bellford.so.globe.sites[0]["transform"]
	return s


static func played() -> Dictionary:
	var d: Variant = GameState.flags.get(FLAG)
	return d if d is Dictionary else {}


## The bank is done: a game that has seen some may still get the rest, an older save has none.
static func over() -> bool:
	return bool(GameState.flags.get(Bellford.FLAG_BANKS, false)) and played().is_empty()


## The moments due at this many clean blocks and not played yet, the oldest first.
static func due(clean: int, done: Dictionary) -> Array:
	return (cfg().get("moments", []) as Array).filter(func(m: Dictionary) -> bool: return int(m["at"]) <= clean and not done.has(m["id"]))


func _ready() -> void:
	EventBus.hex_cleaned.connect(_on_cleaned)
	if DevHooks.has("street-wakes"):
		var want: String = DevHooks.get_s("street-wakes", "")
		_dev = want.split("+", false) if want not in ["", "1", "true"] else PackedStringArray((cfg()["moments"] as Array).map(func(m: Dictionary) -> String: return m["id"]))


func _lumi() -> Patch:
	return so.w.get("patch") as Patch


func _on_cleaned(_hex: int, at: Vector3, _bonus: BigNum) -> void:
	var lumi := _lumi()
	if lumi and lumi.global_position.distance_to(at) < float(cfg().get("near_m", 26.0)):
		_clean_at = to_local(at)
		_open = float(cfg().get("open_s", 25.0))


func _process(delta: float) -> void:
	if not _line.is_empty():
		_say(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = POLL_S
	_open -= POLL_S
	_gap -= POLL_S
	if town == null and not _find_town():
		return
	var lumi := _lumi()
	if lumi == null:
		return
	var at: Vector3 = to_local(lumi.global_position)
	var juno := _juno()
	var busy: bool = false
	for id: String in scenes:
		var s: StreetScene = scenes[id]
		busy = busy or s.playing
		s.lumi = s.transform.affine_inverse() * at
		if juno:
			s.juno = s.to_local(juno.global_position)
		var on: bool = s.position.distance_to(at) < NEAR_M
		if on != s.near:
			s.set_near(on)
	if busy:
		return
	if not _dev.is_empty():
		_dev_next(lumi)
		return
	if _open <= 0.0 or _gap > 0.0 or over():
		return
	var list: Array = due(int((Bellford.inst.totals["west"] as Vector2i).x) if Bellford.active() else 0, played())
	if list.is_empty() or not _free():
		return
	for m: Dictionary in list:
		var spot: Dictionary = pick(m["id"], at)
		if not spot.is_empty():
			start(m, spot)
			return


func _free() -> bool:
	var b := so.w.get_node_or_null("Banter") as Banter
	return b != null and b.scene_free()


func _juno() -> GlimBot:
	var b := so.w.get_node_or_null("Banter") as Banter
	return b._juno() if b and Glim.is_found() else null


# --- The town's spots ---------------------------------------------------------------------------

func _find_town() -> bool:
	var sm: SiteManager = so.globe.site_manager
	var p: SitePrefab = sm.prefab(0) if sm else null
	if p == null or p.content == null or not is_instance_valid(p.content):
		return false
	for c: Node in p.content.get_children():
		if c is VerdanceSite and (c as VerdanceSite)._made:
			town = c
			_find_spots(town)
			_hang_shutters()
			_restore()
			if DevHooks.has("street-report"):
				report()
			return true
	return false


## A window or door of CityView.fronts: the frame in the middle of the opening, its size in `box`.
static func front_spot(f: Dictionary) -> Dictionary:
	var bb: AABB = (f["mesh"] as Mesh).get_aabb()
	var xf: Transform3D = f["xf"]
	var x: float = bb.get_center().x
	return {"xf": xf * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), "box": Rect2(-bb.size.x * 0.5, bb.position.y, bb.size.x, bb.size.y), "mesh": f["mesh"], "x": x}


func _find_spots(site: VerdanceSite) -> void:
	_spots = {"pigeons": [], "light": [], "hydrant": [], "tune": [], "washing": [], "cat": [], "shutter": []}
	if site.furniture:
		for l: Dictionary in site.furniture.lights:
			_spots["pigeons"].append(l)
			_spots["light"].append(l)
		for b: Transform3D in site.furniture.benches:
			_spots["cat"].append({"xf": b, "bench": true})
	if site.city == null:
		return
	for h: Transform3D in site.city.hydrants:
		_spots["hydrant"].append({"xf": h})
	var up: Array[Dictionary] = []
	var lets_light: Dictionary = {}  # window mesh -> it has panes (some are bricked up)
	for f: Dictionary in site.city.fronts:
		var piece: String = f["piece"]
		var o: Vector3 = (f["xf"] as Transform3D).origin
		if o.y > 1.0:
			up.append(f)
			if piece.begins_with("window_") and not _escape_at(site, f) and _glazed(f["mesh"], lets_light):
				_spots["tune"].append(front_spot(f))
		elif piece.begins_with("door_centered") or piece.begins_with("door_offset"):
			_spots["cat"].append(front_spot(f))
		elif piece.begins_with("window_") and (f["mesh"] as Mesh).get_aabb().size.x > 1.3 and _glazed(f["mesh"], lets_light):
			var shop: Dictionary = front_spot(f)
			var box: Rect2 = shop["box"]
			box.size = Vector2(minf(box.size.x, 2.3), minf(box.end.y, 2.6) - box.position.y)  # a tall one keeps its top panes
			shop["box"] = box
			_spots["shutter"].append(shop)
	# Between two houses in a row, else between two bays of one.
	for a: Dictionary in up:
		for b: Dictionary in up:
			var xa: Transform3D = a["xf"]
			var off: Vector3 = xa.affine_inverse() * (b["xf"] as Transform3D).origin
			if off.distance_to(Vector3(3, 0, 0)) < 0.1 and not _escape_at(site, a) and not _escape_at(site, b):
				_spots["washing"].append({"xf": Transform3D(xa.basis, Vector3(xa.origin.x, 0, xa.origin.z))})
	# Some shops have been shut for a long time.
	shops.assign(_spots["shutter"].slice(0, MOST_SHUTTERS))
	_spots["shutter"] = shops


static func _glazed(m: Mesh, seen: Dictionary) -> bool:
	if not seen.has(m):
		seen[m] = false
		for i: int in m.get_surface_count():
			seen[m] = seen[m] or "glass" in m.surface_get_material(i).resource_name
	return seen[m]


func _escape_at(site: VerdanceSite, f: Dictionary) -> bool:
	var xf: Transform3D = f["xf"]
	var mid: Vector3 = xf * Vector3(-1.5, 0, 0)
	return site.city.escapes.any(func(e: Vector2) -> bool: return e.distance_to(Vector2(mid.x, mid.z)) < 3.4)


func _hang_shutters() -> void:
	if shops.is_empty():
		return
	_shut = MultiMesh.new()
	_shut.transform_format = MultiMesh.TRANSFORM_3D
	_shut.mesh = StreetScene.slats()
	_shut.instance_count = shops.size()
	var parts: Array = []
	for i: int in shops.size():
		var xf: Transform3D = shops[i]["xf"]
		_shut.set_instance_transform(i, xf * StreetScene.shutter_xf(shops[i]["box"]))
		parts.append(ProcMesh.part(StreetScene.shutter_box(shops[i]["box"]), xf))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Shutters"
	mi.multimesh = _shut
	mi.material_override = EggProps.vc(0.55, 0.3)
	mi.visibility_range_end = 140.0
	add_child(mi)


# --- Choosing -----------------------------------------------------------------------------------

## The spot for a moment that Lumi (town-local) can see right now, on clean ground ({} = none here).
func pick(id: String, at: Vector3) -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var reach: Array = cfg().get("reach_m", [4.0, 27.0])
	var best: Dictionary = {}
	var best_d: float = INF
	for s: Dictionary in _spots.get(id, []):
		var p: Vector3 = (s["xf"] as Transform3D) * StreetScene.focus(id)
		var d: float = Vector2(p.x - at.x, p.z - at.z).length()
		if d < float(reach[0]) or d > float(reach[1]) or not _fits(id, s, p):
			continue
		if not _clean(p):
			d += 12.0  # rather one over a clean pavement
		if d >= best_d or not _seen(cam, to_global(p)):
			continue
		best = s
		best_d = d
	return best


## What stands on the street needs its block clean. What hangs on a wall shows over the junk below it.
func _fits(id: String, s: Dictionary, p: Vector3) -> bool:
	return (id in ON_A_WALL or _clean(p)) and not _taken(id, (s["xf"] as Transform3D).origin)


func _taken(id: String, at: Vector3) -> bool:
	for other: String in scenes:
		var s: StreetScene = scenes[other]
		# The pigeons and the light may share a pole; two things on one house front may not.
		if s.position.distance_to(at) < (0.0 if id in ["pigeons", "light"] else 6.0):
			return true
	return false


func _clean(p: Vector3) -> bool:
	var c: int = so.globe.grid.cell_at_exact(to_global(Vector3(p.x, 0, p.z)))
	return c >= 0 and not so.globe.cells.is_dirty(c)


func _seen(cam: Camera3D, p: Vector3) -> bool:
	var to: Vector3 = p - cam.global_position
	if not cam.is_position_in_frustum(p) or to.normalized().dot(-cam.global_basis.z) < 0.76:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.is_empty() or (hit["position"] as Vector3).distance_to(p) < 1.2) and not _behind_tree(to_local(cam.global_position), to_local(p))


## Leaves have no collider: a street tree (plants/town_green.gd) that has grown between two places.
func _behind_tree(from: Vector3, to: Vector3) -> bool:
	var green := town.get_node_or_null("TownGreen") as TownGreen
	if green == null:
		return false
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for bl: TownGreen.Block in green._blocks:
		if not bl.ready or bl.c.distance_to(b) > 60.0:
			continue
		for i: int in bl.woody:
			if bl.cls[i] == TownGreen.S_TREE and bl.sz[i] > 0.0:
				var t := Vector2(bl.p[i].x, bl.p[i].z)
				var on: Vector2 = Geometry2D.get_closest_point_to_segment(t, a, b)
				var y: float = lerpf(from.y, to.y, a.distance_to(on) / maxf(a.distance_to(b), 0.1))
				if on.distance_to(t) < CROWN_M and y > 1.6 and y < 6.5:
					return true
	return false


# --- Playing ------------------------------------------------------------------------------------

func _place(id: String, spot: Dictionary) -> StreetScene:
	var s := StreetScene.make(id, spot)
	scenes[id] = s
	add_child(s)
	if id == "shutter" and _shut:
		for i: int in shops.size():
			if shops[i] == spot:
				_shut.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), (spot["xf"] as Transform3D).origin))
	return s


func start(m: Dictionary, spot: Dictionary) -> void:
	var id: String = m["id"]
	var o: Vector3 = (spot["xf"] as Transform3D).origin
	var done: Dictionary = played().duplicate()
	done[id] = [snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01)]
	GameState.flags[FLAG] = done
	print("[street] %s at %s" % [id, str(o.snapped(Vector3.ONE * 0.1))])
	var s := _place(id, spot)
	s.lumi = s.to_local(_lumi().global_position)
	var juno := _juno()
	s.juno = s.to_local(juno.global_position) if juno else s.lumi + Vector3.UP * 1.2
	if id == "light":
		s.waiting = _scoopie(s.to_global(Vector3(0, 0, -StreetScene.ARM_M)))
		s.release_ok = _mine
	s.near = true
	s.play()
	_open = 0.0
	_gap = float(cfg().get("gap_s", 45.0))
	var words: Dictionary = m.get("alone", m) if id == "light" and s.waiting == null else m
	var who: String = "juno" if juno and words.has("juno") else ("lumi" if words.has("lumi") else "")
	_line = {"id": "street_" + id, "beats": [{who: words[who]}]} if who != "" else {}
	_line_in = float(m.get("line_s", 4.0))


## The nearest Scoopie by the junction that is on its way somewhere.
func _scoopie(at: Vector3) -> Robot:
	var fleet := so.w.get("fleet") as Fleet
	var best: Robot = null
	var best_d: float = 16.0
	if fleet:
		for r: Robot in fleet.robots():
			var d: float = r.global_position.distance_to(at)
			if d < best_d and r.is_visible_in_tree() and r.is_physics_processing() and r.role() == "clean":
				best = r
				best_d = d
	return best


## A hiccup that caught the waiting robot meanwhile keeps it.
func _mine(r: Robot) -> bool:
	var ev := so.w.get("events") as WorldEvents
	return ev == null or ev.active.get("robot") != r


## The line comes when it fits the scene and nobody else speaks, or not at all.
func _say(delta: float) -> void:
	_line_in -= delta
	if _line_in > 0.0:
		return
	var b := so.w.get_node_or_null("Banter") as Banter
	if b == null or b.aside(_line) or _line_in < -4.0:
		_line = {}


func _restore() -> void:
	var done: Dictionary = played()
	for id: String in done:
		if not scenes.has(id) and _spots.has(id) and done[id] is Array and (done[id] as Array).size() == 3:
			var a: Array = done[id]
			var o := Vector3(float(a[0]), float(a[1]), float(a[2]))
			var best: Dictionary = {}
			for s: Dictionary in _spots[id]:  # the same one, or the nearest if an update moved it
				if best.is_empty() or (s["xf"] as Transform3D).origin.distance_to(o) < (best["xf"] as Transform3D).origin.distance_to(o):
					best = s
			if not best.is_empty():
				_place(id, best)


# --- Dev ----------------------------------------------------------------------------------------

## Every spot, and from how many of the clean blocks near the yard Lumi could see one.
func report() -> void:
	var cells: Array[Vector3] = []
	for c: int in so.globe.grid.cells_within(global_position, 60.0):
		if not so.globe.cells.is_dirty(c) and (so.globe.cells.flags[c] & SphereCells.F_HUB) == 0:
			cells.append(to_local(so.globe.terrain.ground(so.globe.grid.centers[c])))
	var reach: Array = cfg().get("reach_m", [4.0, 27.0])
	for id: String in _spots:
		var near: Array = _spots[id].map(func(s: Dictionary) -> int: return roundi((s["xf"] as Transform3D).origin.length()))
		near.sort()
		var ready: Array = _spots[id].map(func(s: Dictionary) -> Vector3: return (s["xf"] as Transform3D) * StreetScene.focus(id) if _fits(id, s, (s["xf"] as Transform3D) * StreetScene.focus(id)) else Vector3.INF).filter(func(p: Vector3) -> bool: return p.is_finite())
		var good: int = cells.filter(func(c: Vector3) -> bool: return ready.any(func(p: Vector3) -> bool:
			var d: float = Vector2(p.x - c.x, p.z - c.z).length()
			return d >= float(reach[0]) and d <= float(reach[1]))).size()
		print("[street] %s: %d spots, %d ready, in reach of %d of %d clean blocks, metres from the yard %s" % [id, near.size(), ready.size(), good, cells.size(), str(near.slice(0, 10))])
	print("[street] played: %s" % str(played()))


func _dev_next(lumi: Patch) -> void:
	_dev_wait -= POLL_S
	if _dev_wait > 0.0 or Loader.active:
		return
	var tut := so.w.get("tutorial") as Tutorial
	if tut and not tut.done():
		tut.skip()
	var id: String = _dev[0]
	_dev.remove_at(0)
	_dev_wait = DevHooks.get_f("street-gap", 3.0)
	var list: Array = _spots.get(id, []).filter(func(s: Dictionary) -> bool: return (s["xf"] as Transform3D).origin.length() > 14.0 and not _taken(id, (s["xf"] as Transform3D).origin))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["xf"] as Transform3D).origin.length() < (b["xf"] as Transform3D).origin.length())
	if list.is_empty():
		print("[street] no spot for %s" % id)
		return
	var spot: Dictionary = {}
	var f := Vector3.ZERO
	var stand := Vector3.ZERO
	for s: Dictionary in list:  # the first with no tree in the way
		var xf: Transform3D = s["xf"]
		f = xf * StreetScene.focus(id)
		var out: Vector3 = ((xf.basis.x if id in ["pigeons", "light"] else xf.basis.z.rotated(Vector3.UP, 0.35)) * Vector3(1, 0, 1)).normalized()
		stand = f + out * DevHooks.get_f("street-dist", 7.0)
		spot = s
		if not _behind_tree(stand + out * 8.0 + Vector3.UP * 4.0, f):
			break
	for c: int in so.globe.grid.cells_within(to_global(Vector3(f.x, 0, f.z)), 14.0):
		so.globe.cells.set_junk(c, 0.0)
	var here: Vector3 = so.globe.terrain.ground(to_global(Vector3(stand.x, 0, stand.z)).normalized())
	var way: Vector3 = to_global(Vector3(f.x, 0, f.z)) - to_global(Vector3(stand.x, 0, stand.z))
	lumi.place_on_sphere(here, way.normalized())
	if so.w.get("cam") is SphereCam:
		(so.w.cam as SphereCam).reset_frame(way.normalized())
	for m: Dictionary in cfg()["moments"]:
		if m["id"] == id:
			start(m, spot)
