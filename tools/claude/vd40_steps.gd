extends RefCounted
## VD40 (issue #98): the vending machine egg ("The Last Can", data/eggs.json "vending") on Verdance.
## 1. Which hubs hold it: EasterEggs.district_eggs for every hub with the game's own seeds (static).
## 2. Per such hub (a rocket hop with --hop-skip, FORCED travel): the machine's footprint, its can
##    drop point and five pickup approaches (1.3 m from the centre, -60..60 deg off its front) are
##    checked against parked vehicles, posts and other colliders (physics shape queries), the town
##    road (CityLayout.surface_at), TargetReach, and the prompt Lumi would get standing there.
## 3. Every collectible's coordinates at that hub (every egg part, the treasure, the outposts),
##    hub-frame metres, so two revisions can be diffed.
## 4. --vd40-press: Lumi is put at the front approach (FORCED placement), presses E for real, the
##    flag egg_vending is read, the game is saved (with --save-dir). --vd40-load reports after Continue.
## Lines: [vd40] ...

const TAG: String = "[vd40]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var faults: Array[String] = []
var space: PhysicsDirectSpaceState3D


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null and so.hub_frame != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	space = (w.get("patch") as Node3D).get_world_3d().direct_space_state
	var rev: String = "?"
	var head := FileAccess.get_file_as_string("res://.git") if FileAccess.file_exists("res://.git") else ""
	print("%s start; planet %s, hubs %d, field seed %d, flag egg_vending %s %s" % [TAG, PlanetCfg.current_or(), so.globe.sites.size(),
		(w.field as SphereField).seed_value, str(EasterEggs.is_found("vending")), head.strip_edges()])
	var hubs: Array[int] = _vending_hubs()
	if args.has("vd40-hubs"):
		hubs.clear()
		for s: String in str(args["vd40-hubs"]).split(",", false):
			hubs.append(int(s))
	if args.has("vd40-load"):
		await _load_report()
		_finish()
		return
	for h: int in hubs:
		await _audit_hub(h)
	if args.has("vd40-press") and not hubs.is_empty():
		await _press_run(hubs[0])
	_finish()


func _finish() -> void:
	print("%s %s (%d faults)" % [TAG, "PASS" if faults.is_empty() else "FAIL", faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	tree.quit(0 if faults.is_empty() else 1)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _egg_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/eggs.json"))


## The game's own pick, as EasterEggs._setup_globe makes it (both revisions use these arguments).
func _vending_hubs() -> Array[int]:
	var eg: EasterEggs = so.hub_frame.node("EasterEggs") as EasterEggs
	var f: SphereField = w.field
	var data: Dictionary = _egg_data()
	var out: Array[int] = []
	for h: int in so.globe.sites.size():
		var ids: Array[String] = EasterEggs.district_eggs(eg.order, eg.defs, h, f.seed_value + h * 977, int(data.get("per_district", 9)),
			h != 0, "", int(data.get("wild_per_district", 4)))
		print("%s hub %d picks: %s" % [TAG, h, ",".join(ids)])
		if "vending" in ids:
			out.append(h)
	print("%s hubs with the vending machine: %s" % [TAG, str(out)])
	return out


func _wait_hub(h: int) -> EasterEggs:
	if so.hub_frame.hub != h:
		var t0: int = Time.get_ticks_msec()
		var ok: bool = await so.sites.hop_to(h)
		print("%s hop to hub %d: %s in %d ms (FORCED travel)" % [TAG, h, str(ok), Time.get_ticks_msec() - t0])
	var last: int = -1
	var same: int = 0
	for k: int in 400:
		await tree.create_timer(0.5).timeout
		if so.hub_frame.hub != h or BuildBudget.active():
			continue
		var eg: EasterEggs = so.hub_frame.node("EasterEggs") as EasterEggs
		if eg == null:
			continue
		if eg.placed.size() == last and last > 0:
			same += 1
			if same >= 4:
				return eg
		else:
			same = 0
		last = eg.placed.size()
	return so.hub_frame.node("EasterEggs") as EasterEggs


func _town(h: int) -> Node3D:
	var sp: SitePrefab = so.sites.sm.prefab(h)
	if sp == null or sp.content == null:
		return null
	var found: Array = sp.content.find_children("*", "VerdanceSite", true, false)
	return found[0] if not found.is_empty() else null


func _audit_hub(h: int) -> void:
	var eg: EasterEggs = await _wait_hub(h)
	var frame: Node3D = so.hub_frame
	var town: Node3D = _town(h)
	if eg == null:
		faults.append("hub %d: no EasterEggs" % h)
		return
	var off: String = "no town"
	if town:
		off = "%.3f m, basis diff %.4f" % [frame.global_position.distance_to(town.global_position),
			(frame.global_basis.orthonormalized().x - town.global_basis.orthonormalized().x).length()]
	print("%s === hub %d: %d egg parts placed; town frame vs hub frame: %s; town_r %s" % [TAG, h, eg.placed.size(), off, str(town.get("town_r")) if town else "-"])
	_replan(h, eg)
	_dump_collectibles(h, eg, frame)
	if args.has("vd40-replan-again"):
		await tree.create_timer(20.0).timeout
		_replan(h, eg)
	for e: Dictionary in eg.placed:
		if str(e["id"]) == "vending":
			_audit_vending(h, e, frame, town)


## The game's plan again, without the revision's later moves: same ids, avoid list and seed as
## EasterEggs._setup_globe. Every placed find is compared with it.
func _replan(h: int, eg: EasterEggs) -> void:
	var f: SphereField = w.field
	var data: Dictionary = _egg_data()
	var ids: Array[String] = []
	if eg.has_method("globe_eggs"):
		ids.assign(eg.call("globe_eggs", data, PlanetCfg.current_or(), f.seed_value))
	else:
		ids = EasterEggs.district_eggs(eg.order, eg.defs, h, f.seed_value + h * 977, int(data.get("per_district", 9)), h != 0, "", int(data.get("wild_per_district", 4)))
	var avoid: Array[Vector3] = [Vector3.ZERO]
	for nm: String in ["bench", "depot", "bin", "pod", "signal_tower", "telescope", "radio", "locker", "nursery", "rocket_pad", "stations", "bot_bay"]:
		avoid.append(eg.to_local(so.call("yard_point", nm)))
	for s: Dictionary in Outposts.plan_cells(eg, f, eg.frame_cells, {}, h):
		avoid.append(s["pos"] as Vector3)
	var plan: Array[Dictionary] = EasterEggs.plan_spots_cells(eg, f, eg.frame_cells, ids, eg.defs, avoid, f.seed_value + 9091 + h * 31)
	var same: int = 0
	var moved: Array[String] = []
	for p: Dictionary in plan:
		var key: String = "%s#%d" % [p["id"], int(p["part"])]
		var got: Dictionary = {}
		for e: Dictionary in eg.placed:
			if str(e["id"]) == str(p["id"]) and int(e["part"]) == int(p["part"]):
				got = e
		if got.is_empty():
			moved.append("%s planned at %s but not placed" % [key, str(p["pos"])])
		elif (got["pos"] as Vector3).distance_to(p["pos"]) < 0.001 and is_equal_approx(float(got["yaw"]), float(p["yaw"])) and int(got.get("hex", -1)) == int(p["hex"]):
			same += 1
		else:
			var a: Vector3 = p["pos"]
			var b: Vector3 = got["pos"]
			moved.append("%s moved from (%.2f, %.2f) yaw %.3f hex %d to (%.2f, %.2f) yaw %.3f hex %d, %.2f m" % [key, a.x, a.z, float(p["yaw"]), int(p["hex"]),
				b.x, b.z, float(got["yaw"]), int(got.get("hex", -1)), Vector2(a.x - b.x, a.z - b.z).length()])
	print("%s replan hub %d: %d planned, %d placed, %d exactly as planned%s" % [TAG, h, plan.size(), eg.placed.size(), same, "" if moved.is_empty() else ", " + str(moved.size()) + " differ"])
	for m: String in moved:
		print("%s replan hub %d: %s" % [TAG, h, m])
		if not m.begins_with("vending#"):
			faults.append("hub %d: a find other than the vending machine left its planned spot: %s" % [h, m])


func _l(frame: Node3D, p: Vector3) -> String:
	var l: Vector3 = frame.to_local(p)
	return "(%.2f, %.2f, %.2f)" % [l.x, l.y, l.z]


func _dump_collectibles(h: int, eg: EasterEggs, frame: Node3D) -> void:
	for e: Dictionary in eg.placed:
		var p: Vector3 = e["pos"]
		var n: Node3D = e["node"]
		print("%s coll hub %d egg %s#%d pos (%.3f, %.3f, %.3f) yaw %.3f hex %d node %s found %s" % [TAG, h, e["id"], int(e["part"]), p.x, p.y, p.z,
			float(e["yaw"]), int(e.get("hex", -1)), _l(frame, n.global_position), str(EasterEggs.is_found(str(e["id"])))])
	var tre: Node = so.hub_frame.node("Treasures")
	if tre and tre.get("placed") is Array:
		for t: Dictionary in tre.get("placed"):
			var tn: Node3D = t.get("node")
			print("%s coll hub %d treasure %s at %s hex %d" % [TAG, h, str(t.get("id", "?")), _l(frame, tn.global_position) if tn else "-", int(t.get("hex", -1))])
	var op: Node = so.hub_frame.node("Outposts")
	if op and op.get("items") is Array:
		var i: int = 0
		for o: Node3D in op.get("items"):
			print("%s coll hub %d outpost %d at %s" % [TAG, h, i, _l(frame, o.global_position)])
			i += 1


## A point in the machine's own metres (+Z its front, as EasterEggs._dispense_can uses) in the world.
func _mw(n: Node3D, x: float, z: float) -> Vector3:
	var p: Vector3 = n.global_transform * Vector3(x, 0.0, z)
	return so.globe.terrain.ground(p.normalized())


func _shape_desc(hit: Dictionary) -> Dictionary:
	var col: Object = hit.get("collider")
	var idx: int = int(hit.get("shape", 0))
	var out: Dictionary = {"kind": "other", "what": "?", "cs": null}
	if col == null or not (col is CollisionObject3D):
		return out
	var co: CollisionObject3D = col
	var owner_id: int = co.shape_find_owner(idx)
	var cs: Object = co.shape_owner_get_owner(owner_id) if owner_id >= 0 else null
	var path: String = "%s/%s" % [co.get_parent().name if co.get_parent() else "", co.name]
	out["what"] = path
	if cs is CollisionShape3D:
		out["cs"] = cs
		var sh: Shape3D = (cs as CollisionShape3D).shape
		if sh is BoxShape3D:
			var s: Vector3 = (sh as BoxShape3D).size
			var h1: float = maxf(s.x, s.z)
			var h2: float = minf(s.x, s.z)
			out["size"] = "box %.2fx%.2fx%.2f" % [s.x, s.y, s.z]
			if h1 >= 3.3 and h2 >= 1.6 and h2 <= 2.4 and s.y <= 2.6:
				out["kind"] = "vehicle"
			elif h1 <= 0.35 and s.y >= 0.8:
				out["kind"] = "post"
		elif sh is CylinderShape3D:
			var c: CylinderShape3D = sh
			out["size"] = "cyl r%.2f h%.2f" % [c.radius, c.height]
			if c.radius <= 0.2 and c.height >= 0.8:
				out["kind"] = "post"
		else:
			out["size"] = sh.get_class()
			out["kind"] = "ground" if sh is ConcavePolygonShape3D or sh is HeightMapShape3D else "other"
	return out


func _own_rids(n: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	for c: Node in n.find_children("*", "CollisionObject3D", true, false):
		out.append((c as CollisionObject3D).get_rid())
	if w.get("patch") is CollisionObject3D:
		out.append((w.get("patch") as CollisionObject3D).get_rid())
	return out


func _query(shape: Shape3D, xf: Transform3D, excl: Array[RID]) -> Array[Dictionary]:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf
	q.exclude = excl
	q.collide_with_areas = false
	var out: Array[Dictionary] = []
	for hit: Dictionary in space.intersect_shape(q, 64):
		var d: Dictionary = _shape_desc(hit)
		if d["kind"] != "ground":
			out.append(d)
	return out


func _hits_str(hits: Array[Dictionary]) -> String:
	if hits.is_empty():
		return "clear"
	var bits: PackedStringArray = []
	for d: Dictionary in hits:
		bits.append("%s %s (%s)" % [d["kind"], d.get("size", ""), d["what"]])
	return "; ".join(bits)


## Distance on the ground (machine-local XZ) from a rectangle [x0,x1]x[z0,z1] to a box collider's footprint.
func _rect_gap(n: Node3D, x0: float, x1: float, z0: float, z1: float, cs: CollisionShape3D) -> float:
	var inv: Transform3D = n.global_transform.affine_inverse()
	var bx: Transform3D = inv * cs.global_transform
	var half := Vector2(0.15, 0.15)
	if cs.shape is BoxShape3D:
		var s: Vector3 = (cs.shape as BoxShape3D).size
		half = Vector2(s.x, s.z) * 0.5
	elif cs.shape is CylinderShape3D:
		var r: float = (cs.shape as CylinderShape3D).radius
		half = Vector2(r, r)
	var c2 := Vector2(bx.origin.x, bx.origin.z)
	var ax := Vector2(bx.basis.x.x, bx.basis.x.z).normalized()
	var az := Vector2(bx.basis.z.x, bx.basis.z.z).normalized()
	var best: float = INF
	# Points of the rectangle against the box, and points of the box against the rectangle.
	for i: int in 41:
		var t: float = float(i) / 40.0
		for p: Vector2 in [Vector2(lerpf(x0, x1, t), z0), Vector2(lerpf(x0, x1, t), z1), Vector2(x0, lerpf(z0, z1, t)), Vector2(x1, lerpf(z0, z1, t))]:
			var d: Vector2 = p - c2
			var lx: float = maxf(absf(d.dot(ax)) - half.x, 0.0)
			var lz: float = maxf(absf(d.dot(az)) - half.y, 0.0)
			best = minf(best, Vector2(lx, lz).length())
		for q: Vector2 in [Vector2(lerpf(-half.x, half.x, t), -half.y), Vector2(lerpf(-half.x, half.x, t), half.y), Vector2(-half.x, lerpf(-half.y, half.y, t)), Vector2(half.x, lerpf(-half.y, half.y, t))]:
			var p2: Vector2 = c2 + ax * q.x + az * q.y
			var ddx: float = maxf(maxf(x0 - p2.x, p2.x - x1), 0.0)
			var ddz: float = maxf(maxf(z0 - p2.y, p2.y - z1), 0.0)
			best = minf(best, Vector2(ddx, ddz).length())
	# Inside each other: the centre test.
	var cl := Vector2(clampf(c2.x, x0, x1), clampf(c2.y, z0, z1))
	if cl.is_equal_approx(c2):
		best = 0.0
	return best


func _surface(town: Node3D, p: Vector3) -> String:
	if town == null:
		return "-"
	var lay: CityLayout = town.get("layout")
	if lay == null:
		return "-"
	var l: Vector3 = town.to_local(p)
	var s: String = ["LOT", "ROAD", "SIDEWALK", "BUILDING", "YARD"][lay.surface_at(l.x, l.z)]
	# The asphalt mesh (VerdanceSite._roads) stops at the layout's extent and town_r + 10 m; past it the
	# grid's street bands are outskirts junk ground ("no road mesh", TownOutskirts).
	var e: float = lay.extent + CityLayout.PITCH * 0.5
	if s == "ROAD" and (Vector2(l.x, l.z).length() > float(town.get("town_r")) + 10.0 or absf(l.x) > e or absf(l.z) > e):
		return "OUTSKIRT-STREET"
	return s


func _audit_vending(h: int, e: Dictionary, frame: Node3D, town: Node3D) -> void:
	var n: Node3D = e["node"]
	var excl: Array[RID] = _own_rids(n)
	var up: Vector3 = n.global_position.normalized()
	var basis: Basis = n.global_basis.orthonormalized()
	var tl: Vector3 = town.to_local(n.global_position) if town else frame.to_local(n.global_position)
	print("%s VENDING hub %d at frame %s town (%.2f, %.2f), %.1f m from the hub centre, yaw %.3f, hex %d" % [TAG, h, _l(frame, n.global_position),
		tl.x, tl.z, Vector2(tl.x, tl.z).length(), float(e["yaw"]), int(e.get("hex", -1))])
	var road_bits: PackedStringArray = []
	var on_road: int = 0
	for c: Array in [["centre", 0.0, 0.0], ["c-l-back", -0.475, -0.4], ["c-r-back", 0.475, -0.4], ["c-l-front", -0.475, 0.4], ["c-r-front", 0.475, 0.4], ["can", 0.3, 1.2]]:
		var s: String = _surface(town, _mw(n, c[1], c[2]))
		road_bits.append("%s %s" % [c[0], s])
		if s == "ROAD":
			on_road += 1
	print("%s   surface: %s" % [TAG, ", ".join(road_bits)])
	# The cabinet itself (0.95 x 1.95 x 0.8, a little shrunk), 0.25 m off the ground.
	var foot := BoxShape3D.new()
	foot.size = Vector3(0.9, 1.5, 0.75)
	var fh: Array[Dictionary] = _query(foot, Transform3D(basis, n.global_position + up * 1.0), excl)
	print("%s   cabinet overlaps: %s" % [TAG, _hits_str(fh)])
	# The can's landing spot: a 0.3 m box.
	var canb := BoxShape3D.new()
	canb.size = Vector3(0.3, 0.3, 0.3)
	var ch: Array[Dictionary] = _query(canb, Transform3D(basis, _mw(n, 0.3, 1.2) + up * 0.25), excl)
	print("%s   can drop overlaps: %s" % [TAG, _hits_str(ch)])
	# Nearby vehicles and posts: gaps to the cabinet and to the approach strip (x -0.6..0.6, z 0.4..2.0).
	var sph := SphereShape3D.new()
	sph.radius = 9.0
	var near: Array[Dictionary] = _query(sph, Transform3D(basis, n.global_position + up * 1.0), excl)
	var best: Dictionary = {"vehicle": [INF, INF, ""], "post": [INF, INF, ""], "other": [INF, INF, ""]}
	for d: Dictionary in near:
		if d["cs"] == null:
			continue
		var g_cab: float = _rect_gap(n, -0.475, 0.475, -0.4, 0.4, d["cs"])
		var g_app: float = _rect_gap(n, -0.6, 0.6, 0.4, 2.0, d["cs"])
		var k: String = d["kind"]
		var b: Array = best[k]
		if g_app < b[1] or (is_equal_approx(g_app, b[1]) and g_cab < b[0]):
			best[k] = [g_cab, g_app, "%s %s at %s" % [d.get("size", ""), d["what"], _l(frame, (d["cs"] as Node3D).global_position)]]
	for k: String in ["vehicle", "post", "other"]:
		var b2: Array = best[k]
		if b2[2] == "":
			print("%s   nearest %s: none within 9 m" % [TAG, k])
		else:
			print("%s   nearest %s: cabinet gap %.2f m, approach-strip gap %.2f m: %s" % [TAG, k, b2[0], b2[1], b2[2]])
	# Five pickup approaches: Lumi's 0.4 m column 1.3 m from the centre.
	var tr_: TargetReach = TargetReach.for_world(w, true, w.get("patch"))
	var it: Node = w.get("interactables")
	var good: int = 0
	var lumi := CylinderShape3D.new()
	lumi.radius = 0.4
	lumi.height = 1.2
	for deg: float in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		var a: float = deg_to_rad(deg)
		var p: Vector3 = _mw(n, sin(a) * 1.3, cos(a) * 1.3)
		var hits: Array[Dictionary] = _query(lumi, Transform3D(Basis(Quaternion(Vector3.UP, up)) , p + up * 0.85), excl)
		var surf: String = _surface(town, p)
		var why: String = tr_.why(p.normalized())
		var reach: String = tr_.reach(p) if why == "" else "-"
		var pr: String = ""
		var mine: bool = false
		if it:
			var ne: Dictionary = it.call("nearest", p)
			mine = not ne.is_empty() and ne.get("node") == n
			pr = str(it.call("prompt", p))
		var ok: bool = hits.is_empty() and surf != "ROAD" and why == "" and reach == "" and mine
		if ok:
			good += 1
		print("%s   approach %+3.0f deg: surface %s, colliders %s, why '%s', reach '%s', prompt '%s'%s -> %s" % [TAG, deg, surf, _hits_str(hits), why, reach,
			pr.replace("\n", " "), "" if mine else " (NOT the machine's)", "ok" if ok else "BAD"])
	print("%s   hub %d vending summary: on-road points %d/6, cabinet overlaps %d, can overlaps %d, good approaches %d/5" % [TAG, h, on_road, fh.size(), ch.size(), good])
	if on_road > 0:
		faults.append("hub %d: the vending machine or its can lies on the road (%d of 6 points)" % [h, on_road])
	if not fh.is_empty():
		faults.append("hub %d: the cabinet overlaps %s" % [h, _hits_str(fh)])
	if not ch.is_empty():
		faults.append("hub %d: the can drops into %s" % [h, _hits_str(ch)])
	if good < 3:
		faults.append("hub %d: only %d of 5 approaches are clear" % [h, good])


func _press(action: String) -> void:
	var ev: InputEvent = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			ev = e.duplicate()
			break
	(ev as InputEventKey).pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	for k: int in 4:  # held over several idle frames: a slow frame can hold many physics ticks
		await tree.process_frame
		await tree.physics_frame
	var u: InputEventKey = ev.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	Input.flush_buffered_events()


func _press_run(h: int) -> void:
	var eg: EasterEggs = await _wait_hub(h)
	var n: Node3D = null
	for e: Dictionary in eg.placed:
		if str(e["id"]) == "vending":
			n = e["node"]
	if n == null:
		faults.append("press: no vending at hub %d" % h)
		return
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var patch: Node3D = w.get("patch")
	var stand: Vector3 = _mw(n, 0.0, 1.3)
	patch.call("place_on_sphere", stand, (n.global_position - stand).normalized())
	for k: int in 30:
		await tree.physics_frame
	var c0: float = (GameState.currencies.get("cubes", BigNum.from_float(0.0)) as BigNum).to_float()
	var f0: bool = EasterEggs.is_found("vending")
	print("%s press: Lumi at %.2f m from the machine (FORCED placement), prompt '%s', flag before %s" % [TAG, OrbitUp.ground_dist(patch.global_position, n.global_position),
		str(w.get("interactables").call("prompt", patch.global_position)), str(f0)])
	for press_n: int in 3:  # E takes a bale or a buried part first (Patch._handle_interact): press again
		var cube: Object = patch.call("nearest_loose_cube")
		var det: Object = patch.get("detector")
		var parts0: float = (GameState.currencies.get("parts", BigNum.from_float(0.0)) as BigNum).to_float()
		print("%s press %d: before E: loose bale in reach %s, buried part diggable %s, carried %d" % [TAG, press_n + 1, str(cube != null),
			str(det.call("can_dig") if det else "-"), (patch.get("carried") as Array).size()])
		await _press("interact")
		for k: int in 180:
			await tree.physics_frame
		var c1: float = (GameState.currencies.get("cubes", BigNum.from_float(0.0)) as BigNum).to_float()
		var parts1: float = (GameState.currencies.get("parts", BigNum.from_float(0.0)) as BigNum).to_float()
		print("%s press %d: real E -> flag egg_vending %s, eggs_found %s, cubes %+.2f, parts %+.2f" % [TAG, press_n + 1, str(EasterEggs.is_found("vending")),
			str(GameState.flags.get("eggs_found", [])), c1 - c0, parts1 - parts0])
		if EasterEggs.is_found("vending"):
			break
	if not EasterEggs.is_found("vending"):
		faults.append("press: E at the front did not find the machine")
	print("%s press: machine at frame %s, hub %d" % [TAG, _l(so.hub_frame, n.global_position), h])
	if args.has("save-dir"):
		var ok: bool = SaveManager.save_game(true, false)
		print("%s saved: %s" % [TAG, str(ok)])


func _load_report() -> void:
	var h: int = so.hub_frame.hub
	var eg: EasterEggs = await _wait_hub(h)
	print("%s load: hub %d, flag egg_vending %s, eggs_found %s" % [TAG, h, str(EasterEggs.is_found("vending")), str(GameState.flags.get("eggs_found", []))])
	_dump_collectibles(h, eg, so.hub_frame)
	for e: Dictionary in eg.placed:
		if str(e["id"]) == "vending":
			var n: Node3D = e["node"]
			var sold: Node = n.get_node_or_null("Shelf")
			print("%s load: vending at frame %s; prompt from the front '%s'" % [TAG, _l(so.hub_frame, n.global_position),
				str(w.get("interactables").call("prompt", _mw(n, 0.0, 1.3)))])
			_audit_vending(h, e, so.hub_frame, _town(h))
	if not EasterEggs.is_found("vending"):
		faults.append("load: the saved discovery flag is gone")
