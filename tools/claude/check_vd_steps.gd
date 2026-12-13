extends RefCounted
## CHECK-verdance-<site>-<state> (issue #98): one Verdance far base, one state, headless.
## States (--check-state):
##   sleeping  the base as the rocket leaves it (no chain filled, not woken)
##   live      the chain filled (HubWalk._fill_chain), the wake price granted, then E pressed at the
##             console (the real Interactables.try_use path); the console traces run during the wake
##   restored  woken as in live, then SiteManager.set_level(i, 5)
##   save      restored, then the game saved (SaveManager.save_game) and quit; with --save-dir
##   load      (no --fresh, same --save-dir, --check-hub=N) Continue: the traces on the loaded base
## Traced at every station (the bin, the Workbench / Locker / Bot Bay E points, the wake console,
## the rocket pad): TargetReach's verdict and whether open ground leads out, how far the nearest
## open ground is, the prompt Lumi gets standing there, and the play camera (SphereCam, reset
## behind Lumi facing the station, as tools/claude/q04_steps.gd stood him): the arm length, any
## collider between Lumi's head and the eye, and every VISIBLE mesh / instanced prop the line from
## the eye to Lumi's chest passes through, named with the node path and the script that made it.
## Then the robot lane: one Scoopie and one Haul Bug spawned at the hub (SphereCrew.spawn, as the
## Bot Bay does) are watched for --check-robots s (default 120 game s at --time-scale) and their
## log (junk, bales, hauled, stall_s, unstuck) and the hub's cash are printed.
## Lines: [check] ...; "[check] RESULT PASS|FAIL (n)".

const TAG: String = "[check]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var hp: HubPurpose
var args: Dictionary = {}
var state: String = "sleeping"
var i: int = 1
var base: String = ""
var bad: Array[String] = []
var t_game: Array = [0.0]
var toasts: Array[String] = []
var cash_log: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	state = str(args.get("check-state", "sleeping"))
	i = int(str(args.get("check-hub", args.get("orbit-hop", "1"))).split(",")[-1])
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		_end("no SliceOrbit")
		return
	w = so.w
	tree.process_frame.connect(func() -> void: t_game[0] += tree.root.get_process_delta_time())
	if state == "load" or args.has("check-cash-log"):  # every cubes change from the first frame after the load, and who made it
		var last: Array = [GameState.get_currency("cubes").to_float()]
		print("%s cubes at the first look after the load: %.2f" % [TAG, last[0]])
		EventBus.currency_changed.connect(func(cur: String, amt: BigNum) -> void:
			if cur != "cubes" or cash_log >= 40:
				return
			var v: float = amt.to_float()
			var st: PackedStringArray = []
			for fr: Dictionary in get_stack().slice(1, 6):
				st.append("%s:%d %s" % [str(fr["source"]).get_file(), int(fr["line"]), fr["function"]])
			cash_log += 1
			print("%s cash t %.1f cubes %.2f -> %.2f (%+.2f) via %s" % [TAG, t_game[0], last[0], v, v - last[0], " < ".join(st)])
			last[0] = v)
	EventBus.toast.connect(func(msg: String, kind: String = "") -> void:
		toasts.append("t %.1f [%s] %s" % [t_game[0], kind, msg.replace("\n", " / ")]))
	for k: int in 1200:
		for nd: Node in tree.root.find_children("*", "HubPurpose", true, false):
			hp = nd as HubPurpose
		if hp != null and not hp.sites.hop.flying and hp.site == i and not hp.landmark(i).is_empty() and not bool(w.get("building")):
			break
		await tree.create_timer(0.5).timeout
	if hp == null or hp.site != i:
		_end("never reached hub %d" % i)
		return
	base = str(HubPlan.entry(hp.planet, i).get("id", "hub%d" % i))
	await _wait(6.0)
	var fy: FarYard = FarYard.of(w)
	print("%s %s hub %d state %s: woken %s, level %d, yard %s" % [TAG, base, i, state, HubPlan.woken(i), hp.sm.levels[i], "yes" if fy and fy.depot(i) else "NO"])
	if state in ["live", "restored", "save"]:
		HubWalk._fill_chain(hp, i)
		var crew0: SphereCrew = so.crews.crew if so.crews else null
		var pad0: Vector3 = hp.sm.pad_xf(i).origin
		for st_: Dictionary in HubPlan.chain(hp.planet, i):
			if str(st_["do"]) == "robot" and crew0:  # (SIMULATED, as q04_steps.gd: the chain's robot step)
				for k: int in int(st_.get("count", 1)):
					crew0.spawn("scoopie", 0, crew0.grid.cell_at(crew0.surface.up_at(pad0)), int(hp.sm.sites[i]["cell"]))
				print("%s %s chain step 'robot': %d Scoopie(s) spawned at the hub (SIMULATED)" % [TAG, base, int(st_.get("count", 1))])
		GameState.add_all(HubPlan.wake_cost(hp.planet))
		hp._refresh()
		await _wait(2.0)
	var pts: Dictionary = _points(fy)
	if state == "live":
		await _stand_at("console", pts["console"])
		var ia: Interactables = w.get("interactables") as Interactables
		var seen: String = ia.prompt((w.get("patch") as Node3D).global_position) if ia else ""
		var used: bool = ia != null and ia.try_use((w.get("patch") as Node3D).global_position) and HubPlan.woken(i)
		print("%s %s E at the console: prompt '%s', woke %s, level %d" % [TAG, base, seen, used, hp.sm.levels[i]])
		if not used:
			bad.append("E at the console did not wake the base (prompt '%s')" % seen)
		var tw: float = t_game[0]
		for at: float in [0.3, 2.0, 5.0]:
			await _wait(tw + at - t_game[0])
			await _trace("console+%.1fs" % at, pts["console"], true)
	elif state in ["restored", "save"]:
		hp.wake(i, true)
		await _wait(3.0)
		hp.sm.set_level(i, 5)
		await _wait(6.0)
		print("%s %s woken %s, level %d" % [TAG, base, HubPlan.woken(i), hp.sm.levels[i]])
	_census("now")
	if state == "load":
		print("%s %s loaded: woken %s, level %d" % [TAG, base, HubPlan.woken(i), hp.sm.levels[i]])
		for id: String in FarYard.ORDER:
			print("%s %s loaded: %s built %s" % [TAG, base, id, FarYard.is_built(i, id)])
	pts = _points(fy)  # the machines may have moved or been built
	for nm: String in pts:
		await _trace(nm, pts[nm], false)
	await _robots(fy)
	if state == "save":
		var p: Patch = w.get("patch") as Patch
		var st: Vector3 = _open(pts["console"][0])
		p.place_on_sphere(st, _flat((pts["console"][1] as Vector3) - st, st.normalized()))
		await _wait(3.0)
		GameState.flags["check_vd_hub"] = i
		_census("at the save")
		var ok: bool = SaveManager.save_game(true, false)
		print("%s %s saved: %s (%s)" % [TAG, base, ok, ProjectSettings.globalize_path(SaveManager.slot_path())])
		await _wait(1.0)
		_end("" if ok else "save failed")
		return
	for t: String in toasts:
		print("%s %s toast %s" % [TAG, base, t])
	_end("")


## name -> [E point (world), what Lumi faces (world)]
func _points(fy: FarYard) -> Dictionary:
	var r: Dictionary = {}
	var lm: Dictionary = hp.landmark(i)
	var top: Vector3 = lm["top"]
	var lm_up: Vector3 = lm["up"]
	var foot: Vector3 = top - lm_up * (top - (lm["pos"] as Vector3)).dot(lm_up)
	var spot: Node3D = hp.get("_spot") as Node3D
	var console: Vector3 = spot.global_position if spot else (lm["pos"] as Vector3)
	r["console"] = [console, foot]
	if fy and fy.depot(i):
		var d: Depot = fy.depot(i)
		r["bin"] = [d.bin_world(), d.bin_world()]
		for id: String in FarYard.ORDER:
			var e: Variant = fy.spot_point(i, id)
			var sn: Node3D = fy.spot_node(i, id)
			if e == null:
				bad.append("%s: no E point" % id)
				continue
			var mdl: Node3D = (fy.get("_models") as Dictionary).get("%d:%s" % [i, id]) as Node3D
			var m: Vector3 = (sn.get_parent() as Node3D).global_position if sn and sn.get_parent() is Node3D else (e as Vector3)
			if mdl and mdl.is_inside_tree() and HubWalk._ground_d(mdl.global_position, e) > 0.5:
				m = mdl.global_position  # face the machine itself
			elif HubWalk._ground_d(m, e) < 0.5:
				print("%s %s %s: no machine or spot centre apart from the E point to face" % [TAG, base, id])
			r[id] = [e, m]
	else:
		bad.append("no far yard / depot at hub %d" % i)
	var pad: Vector3 = hp.sm.pad_xf(i).origin
	r["pad"] = [pad + _flat(foot - pad, pad.normalized()) * 4.0, pad]
	r["pad_view"] = [pad + _flat(foot - pad, pad.normalized()) * 12.0, foot]  # Q04's pad view: 12 m off the pad towards the landmark, facing it
	return r


func _open(p: Vector3) -> Vector3:
	var tr_: TargetReach = TargetReach.for_world(w, true, w.get("patch"))
	return tr_.open_spot(p) if tr_ else p


func _stand_at(_nm: String, pt: Array) -> void:
	var p: Patch = w.get("patch") as Patch
	var st: Vector3 = _open(pt[0])
	var face: Vector3 = _flat((pt[1] as Vector3) - st, st.normalized())
	p.place_on_sphere(st, face)
	so.cam.reset_frame(face)
	so.cam.snap()
	await _wait(2.0)
	so.cam.reset_frame(face)
	so.cam.snap()
	var last: Vector3 = Vector3.INF
	for k: int in 90:  # until the arm rests (cam_wall.gd's loop)
		await tree.physics_frame
		await tree.process_frame
		var e: Vector3 = so.cam.camera.global_position
		if k >= 8 and e.distance_to(last) < 0.002:
			break
		last = e


func _trace(nm: String, pt: Array, quick: bool) -> void:
	var p: Patch = w.get("patch") as Patch
	var e: Vector3 = pt[0]
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var d: Vector3 = e.normalized()
	var why: String = tr_.why(d) if tr_ else "?"
	var esc: bool = tr_.escapes(d) if tr_ else false
	var st: Vector3 = tr_.open_spot(e) if tr_ else e
	var off: float = st.distance_to(so.globe.terrain.ground(d))
	if not quick:
		await _stand_at(nm, pt)
	var ia: Interactables = w.get("interactables") as Interactables
	var pr: String = ia.prompt(p.global_position) if ia else ""
	var moved: float = p.global_position.distance_to(st)
	var up: Vector3 = p.global_position.normalized()
	var eye: Vector3 = so.cam.camera.global_position
	var head: Vector3 = p.global_position + up * 1.2
	var chest: Vector3 = p.global_position + up * 0.6
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(head, eye, 0xFFFFFFFF, [p.get_rid()]))
	var occ: Array[String] = _occluders(eye, chest, p)
	var ex: Array[RID] = [p.get_rid()]
	for k: int in 6:
		var h2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(head, eye, 0xFFFFFFFF, ex))
		if h2.is_empty():
			break
		ex.append(h2["rid"])
		print("%s %s %s:   collider on the head -> eye line: %s layer %d, shape %s, hit %.2f m from the head%s" % [TAG, base, nm, _name(h2["collider"]),
			(h2["collider"] as CollisionObject3D).collision_layer if h2["collider"] is CollisionObject3D else -1, _shape(h2["collider"], int(h2["shape"])),
			head.distance_to(h2["position"]), _where(h2["collider"] as Node, h2["position"])])
	var lm_n: Node3D = null
	for nd: Node in tree.root.find_children("*", "HubLandmarkNode", true, false):
		if (nd as Node3D).is_visible_in_tree() and (nd as Node3D).global_position.distance_to(p.global_position) < 40.0:
			lm_n = nd
	if nm == "console" and lm_n:
		_dress_report(lm_n, e, p.global_position, eye)
	if nm in ["console", "pad_view"] or nm.begins_with("console+"):
		_frame_report(nm)
	var ok_reach: bool = (why == "" and esc) or off <= 2.5
	print("%s %s %s: E point why='%s' escapes=%s, open ground %.1f m off, Lumi stood %.1f m from it (%.1f m from the E point), prompt '%s', camera arm %.1f m%s" % [
		TAG, base, nm, why, esc, off, moved, p.global_position.distance_to(e), pr, eye.distance_to(head),
		(", collider between head and eye: %s" % _name(hit["collider"])) if not hit.is_empty() else ""])
	for o: String in occ:
		print("%s %s %s:   in the view (eye -> Lumi's chest): %s" % [TAG, base, nm, o])
	if not occ.is_empty():  # which side the camera is on: nearer the thing Lumi faces than he is = behind it
		var tgt: Vector3 = pt[1]
		print("%s %s %s:   Lumi %.2f m from what he faces, the eye %.2f m (ground distance)" % [TAG, base, nm,
			HubWalk._ground_d(p.global_position, tgt), HubWalk._ground_d(eye, tgt)])
	if not ok_reach:
		bad.append("%s: E point not on open ground that leads out (why '%s', escapes %s, open %.1f m off)" % [nm, why, esc, off])
	if nm == "bench" and FarYard.is_built(i, "bench"):  # a built field bench opens by SliceOrbit.near_bench (no Interactables entry)
		var nb: bool = bool(so.call("near_bench"))
		print("%s %s bench: built, SliceOrbit.near_bench() %s (bench_position %.1f m from Lumi)" % [TAG, base, nb, (so.call("bench_position") as Vector3).distance_to(p.global_position)])
		if not nb:
			bad.append("bench: built but not near_bench where Lumi stands")
		pr = "(near_bench)"
	if why == "building":
		_why_building(e)
	if why == "solid":
		_why_solid(e)
	if nm == "console" and HubPlan.woken(i):  # (HubPurpose.landmark_prompt is "" once woken, by design)
		pr = "(woken)"
	if nm != "pad" and nm != "pad_view" and nm != "bin" and pr == "" and not nm.begins_with("console+"):  # (the bin has no prompt by design: camp.gd bin_prompt, owner item 41)
		bad.append("%s: no prompt where Lumi stands" % nm)
	if not occ.is_empty():
		bad.append("%s: %d visible mesh(es) between the play camera and Lumi (first: %s)" % [nm, occ.size(), occ[0]])


## Every visible mesh or instanced prop that the segment a..b passes through (its triangles, not
## only its box): "path | mesh | made by <script> | t" (t = 0 at the eye, 1 at Lumi).
func _occluders(a: Vector3, b: Vector3, p: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in tree.root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or p.is_ancestor_of(mi) or so.cam.is_ancestor_of(mi):
			continue
		var t: float = _seg_hit(mi.global_transform, mi.mesh, a, b)
		if t >= 0.0:
			out.append("mesh %s | %s | made by %s | at %.2f of the way%s" % [_name(mi), _res(mi.mesh), _maker(mi), t, _where(mi, a.lerp(b, t))])
	for n: Node in tree.root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMeshInstance3D = n
		if mm.multimesh == null or mm.multimesh.mesh == null or not mm.is_visible_in_tree():
			continue
		var mesh: Mesh = mm.multimesh.mesh
		# Headless (dummy renderer) a MultiMesh can't be read back: the game's own CPU copy
		# ("inst_xf", kept for tools/collider_audit.gd) is used; without it the MMI is skipped.
		var xfs: Array = mm.get_meta("inst_xf", [])
		for k: int in xfs.size():
			var xf: Transform3D = mm.global_transform * (xfs[k] as Transform3D)
			var t: float = _seg_hit(xf, mesh, a, b)
			if t >= 0.0:
				out.append("inst %s #%d | %s | made by %s | at %.2f of the way%s" % [_name(mm), k, _res(mesh), _maker(mm), t, _where(mm, a.lerp(b, t))])
	return out


func _seg_hit(xf: Transform3D, mesh: Mesh, a: Vector3, b: Vector3) -> float:
	var li: Transform3D = xf.affine_inverse()
	var la: Vector3 = li * a
	var lb: Vector3 = li * b
	var ab: AABB = mesh.get_aabb()
	if ab.size.length() > 400.0:
		return -1.0
	if not ab.grow(0.01).intersects_segment(la, lb):
		return -1.0
	var tm: TriangleMesh = mesh.generate_triangle_mesh()
	if tm == null:
		return -1.0
	var h: Dictionary = tm.intersect_segment(la, lb)
	if h.is_empty():
		return -1.0
	return a.distance_to(xf * (h["position"] as Vector3)) / maxf(a.distance_to(b), 0.001)


## Where a world point is in the frame of n's nearest StreetDressing / HubLandmarkNode (metres:
## x, z on the ground plane, y up), for finding which builder put a thing there.
func _where(n: Node, wp: Vector3) -> String:
	var c: Node = n
	while c != null and not (c is StreetDressing or c is HubLandmarkNode or c is VerdanceSite):
		c = c.get_parent()
	if c == null:
		return ""
	var l: Vector3 = (c as Node3D).global_transform.affine_inverse() * wp
	var extra: String = ""
	var vs: VerdanceSite = c as VerdanceSite
	if vs and vs.furniture and vs.furniture.is_ancestor_of(n):  # what furniture solid stands there
		var finv: Transform3D = vs.furniture.global_transform.affine_inverse()
		var fl: Vector3 = finv * wp
		for b: Node in vs.furniture.find_children("*", "StaticBody3D", true, false):
			for cs: Node in b.get_children():
				if cs is CollisionShape3D:
					var q: Vector3 = (cs as Node3D).position
					if Vector2(q.x - fl.x, q.z - fl.z).length() < 3.0:
						var sh: Shape3D = (cs as CollisionShape3D).shape
						extra += "; furniture solid %s at (%.2f, %.2f, %.2f) yaw %.0f" % [("box %s" % str((sh as BoxShape3D).size)) if sh is BoxShape3D else (("cyl r %.2f h %.2f" % [(sh as CylinderShape3D).radius, (sh as CylinderShape3D).height]) if sh is CylinderShape3D else "?"),
							q.x, q.z, q.y, rad_to_deg((cs as Node3D).basis.get_euler().y)]
	return " [%s-local (%.2f, %.2f, %.2f)%s]" % [c.name, l.x, l.y, l.z, extra]


## Which footprint makes TargetReach say "building" at e: the hub's VerdanceSite footprints (town
## buildings _foot, furniture prop_rects, the base character's foot), grown as YardKeepOut does.
func _why_building(e: Vector3) -> void:
	for vs_: Node in tree.root.find_children("*", "VerdanceSite", true, false):
		var vs: VerdanceSite = vs_
		if vs.hub_index != i or not vs.is_inside_tree():
			continue
		var l: Vector3 = vs.global_transform.affine_inverse() * e
		var q := Vector2(l.x, l.z)
		var lists: Dictionary = {"town building (_foot)": vs._foot, "furniture prop_rects": vs.furniture.prop_rects if vs.furniture else [],
			"base character foot": vs.character.foot if vs.character else []}
		var hit: int = 0
		for k: String in lists:
			for r: Rect2 in lists[k]:
				if r.grow(YardKeepOut.FOOT_GROW_M).has_point(q):
					hit += 1
					print("%s %s   'building' at site-local (%.2f, %.2f): %s rect %s (grown %.1f m)" % [TAG, base, q.x, q.y, k, str(r), YardKeepOut.FOOT_GROW_M])
		if hit == 0:
			print("%s %s   'building' at site-local (%.2f, %.2f): none of the site's own footprints (another hub's / outskirts' keep-out)" % [TAG, base, q.x, q.y])


## Which colliders make TargetReach say "solid" at e: its own probe box (TargetReach.PROBE at
## PROBE_Y over the ground, mask PhysLayers.SOLID), each hit named with its layer and shape.
func _why_solid(e: Vector3) -> void:
	var d: Vector3 = e.normalized()
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = TargetReach.PROBE
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(SphereGrid.frame(d), so.globe.terrain.ground(d) + d * TargetReach.PROBE_Y)
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	for h: Dictionary in space.intersect_shape(q, 8):
		var co: Object = h["collider"]
		if co is Node and (co as Node).is_in_group("ground"):
			continue
		print("%s %s   'solid' at the E point: %s layer %d, shape %s%s" % [TAG, base, _name(co),
			(co as CollisionObject3D).collision_layer if co is CollisionObject3D else -1, _shape(co, int(h["shape"])), _where(co as Node, e) if co is Node else ""])


## The hub's StreetDressing round the wake console: the kit landmark (centre, footprint radius,
## the E point) and every solid shape of the dressing's bodies within 10 m of the E point, in
## Dressing-local metres, with its distance to the landmark's centre and to the E point.
func _dress_report(lm_n: Node3D, e: Vector3, lumi: Vector3, eye: Vector3) -> void:
	var sd: StreetDressing = lm_n.get_parent().get_parent() as StreetDressing
	if sd == null:
		print("%s %s dressing: the landmark's grandparent is not a StreetDressing (%s)" % [TAG, base, _name(lm_n)])
		return
	var inv: Transform3D = sd.global_transform.affine_inverse()
	var c: Vector3 = lm_n.position if lm_n.get_parent() != sd else lm_n.position
	c = inv * lm_n.global_position
	var kind: String = str(sd.get("_lm_kind"))
	var foot: float = HubLandmarks.foot(kind, HubPlan.active_planet)
	var el: Vector3 = inv * e
	print("%s %s dressing: landmark %s centre (%.2f, %.2f), foot radius %.2f, E point (%.2f, %.2f) %.2f m from the centre; Lumi (%.2f, %.2f), eye (%.2f, %.2f, %.2f up)" % [
		TAG, base, kind, c.x, c.z, foot, el.x, el.z, Vector2(el.x - c.x, el.z - c.z).length(), (inv * lumi).x, (inv * lumi).z, (inv * eye).x, (inv * eye).z, (inv * eye).y])
	for b: Node in sd.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = b
		if not body.is_visible_in_tree() and body.collision_layer == 0:
			continue
		for cs: Node in body.get_children():
			if not (cs is CollisionShape3D):
				continue
			var l: Vector3 = inv * (cs as Node3D).global_position
			var de: float = Vector2(l.x - el.x, l.z - el.z).length()
			if de > 10.0:
				continue
			var sh: Shape3D = (cs as CollisionShape3D).shape
			var sz: String = ("box %s" % str((sh as BoxShape3D).size)) if sh is BoxShape3D else (("cyl r %.2f h %.2f" % [(sh as CylinderShape3D).radius, (sh as CylinderShape3D).height]) if sh is CylinderShape3D else str(sh))
			print("%s %s dressing:   solid %s/%s %s at (%.2f, %.2f, %.2f): %.2f m from the landmark's centre, %.2f m from the E point, layer %d" % [
				TAG, base, body.get_parent().name, body.name, sz, l.x, l.z, l.y, Vector2(l.x - c.x, l.z - c.z).length(), de, body.collision_layer])


## Where the landmark lands on screen from the play camera (headless: the camera's projection
## maths; the viewport is the project's window size): its foot, middle, top and the wake console,
## each in frame or not and under the hub card or not (HubPurpose._card, when it shows).
func _frame_report(nm: String) -> void:
	var cam: Camera3D = so.cam.camera
	var vp: Rect2 = cam.get_viewport().get_visible_rect()
	var lm: Dictionary = hp.landmark(i)
	var top: Vector3 = lm["top"]
	var up: Vector3 = lm["up"]
	var foot: Vector3 = top - up * (top - (lm["pos"] as Vector3)).dot(up)
	var card: Control = hp.get("_card") as Control
	var card_r: Rect2 = card.get_global_rect() if card and card.is_visible_in_tree() else Rect2()
	var parts: PackedStringArray = []
	for k: Array in [["foot", foot], ["middle", foot.lerp(top, 0.5)], ["top", top], ["console", lm["pos"]]]:
		var wp: Vector3 = k[1]
		if cam.is_position_behind(wp):
			parts.append("%s behind the camera" % k[0])
			continue
		var sp: Vector2 = cam.unproject_position(wp)
		var where: String = ("in frame" if vp.has_point(sp) else ("above the frame" if sp.y < vp.position.y else "out of frame")) + " at %.2f of the height" % (sp.y / vp.size.y)
		if card_r.size != Vector2.ZERO and card_r.has_point(sp):
			where += ", UNDER THE HUB CARD"
		parts.append("%s (%.0f, %.0f) %s" % [k[0], sp.x, sp.y, where])
	var hide: Array[String] = _occluders(cam.global_position, foot + up * 3.0, w.get("patch") as Node)
	for hname: String in hide.slice(0, 4):
		print("%s %s %s:   between the eye and the landmark 3 m up its foot: %s" % [TAG, base, nm, hname])
	print("%s %s %s: screen %dx%d, landmark %.1f m tall: %s; hub card %s" % [TAG, base, nm, int(vp.size.x), int(vp.size.y), (top - foot).length(),
		", ".join(parts), ("at %s" % str(card_r)) if card_r.size != Vector2.ZERO else "hidden"])


func _shape(o: Object, idx: int) -> String:
	if not (o is CollisionObject3D):
		return "?"
	var co: CollisionObject3D = o
	var ow: int = co.shape_find_owner(idx)
	var on: Object = co.shape_owner_get_owner(ow)
	var sh: Shape3D = co.shape_owner_get_shape(ow, 0) if co.shape_owner_get_shape_count(ow) > 0 else null
	var xf: Transform3D = co.shape_owner_get_transform(ow)
	var sz: String = ""
	if sh is BoxShape3D:
		sz = "box %s" % str((sh as BoxShape3D).size)
	elif sh is CylinderShape3D:
		sz = "cyl r %.2f h %.2f" % [(sh as CylinderShape3D).radius, (sh as CylinderShape3D).height]
	elif sh:
		sz = sh.get_class()
	return "#%d %s %s at body-local %s" % [idx, on.name if on is Node else "", sz, str(xf.origin)]


func _name(o: Object) -> String:
	if o is Node:
		return str((o as Node).get_path()).replace("/root/", "").right(110)
	return str(o)


func _res(m: Resource) -> String:
	return (m.resource_path if m.resource_path != "" else m.resource_name if m.resource_name != "" else m.get_class())


func _maker(n: Node) -> String:
	var c: Node = n
	var chain: PackedStringArray = []
	while c != null and chain.size() < 4:
		var s: Script = c.get_script() as Script
		if s and s.resource_path != "":
			chain.append("%s (%s)" % [s.resource_path.get_file(), c.name])
		c = c.get_parent()
	var meta: PackedStringArray = []
	for k: StringName in n.get_meta_list():
		meta.append("%s=%s" % [k, str(n.get_meta(k)).left(40)])
	return ", ".join(chain) + ((" meta{%s}" % ", ".join(meta)) if not meta.is_empty() else "")


func _robots(fy: FarYard) -> void:
	var crew: SphereCrew = so.crews.crew if so.crews else null
	var secs: float = float(args.get("check-robots", "120"))
	if crew == null or secs <= 0.0:
		print("%s %s robots: no crew (%s)" % [TAG, base, "skipped" if secs <= 0.0 else "no SphereCrew"])
		return
	var pad: Vector3 = hp.sm.pad_xf(i).origin
	var hub_cell: int = int(hp.sm.sites[i]["cell"])
	var at: int = crew.grid.cell_at(crew.surface.up_at(pad))
	var mine: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if int(u["hub"]) == hub_cell:
			mine.append(u)
	for ty: String in ["scoopie", "haulbug"]:  # one of each working here (SIMULATED: spawned as the Bot Bay does)
		if mine.filter(func(u: Dictionary) -> bool: return u["type"] == ty).is_empty():
			mine.append(crew.spawn(ty, 0, at, hub_cell))
			print("%s %s robots: spawned a %s at the pad cell %d (hub cell %d, depot cell %s)" % [TAG, base, ty, at, hub_cell, str(crew.depot_of(hub_cell))])
	var cash0: float = crew.cashed
	var start: Dictionary = {}
	for u: Dictionary in mine:
		start[u["name"]] = crew.unit_dir(u)
	var p: Patch = w.get("patch") as Patch
	p.place_on_sphere(_open(pad + _flat((hp.sm.pad_xf(i).basis.z), pad.normalized()) * 6.0), _flat(hp.sm.pad_xf(i).basis.x, pad.normalized()))
	var t0: float = t_game[0]
	while t_game[0] - t0 < secs:
		await tree.create_timer(1.0).timeout
	for u: Dictionary in mine:
		var lg: Dictionary = u["log"]
		var dir: Vector3 = crew.unit_dir(u)
		print("%s %s robot %s (%s) near %s mode %s: junk %.1f bales %d hauled %d cells %d stall %.1f s unstuck %d idle %.1f s, %.1f m from the pad, moved %.1f m" % [
			TAG, base, u["name"], u["type"], crew.is_near(u), u["mode"], float(lg["junk"]), int(lg["bales"]), int(lg["hauled"]), int(lg["cells"]),
			float(lg["stall_s"]), int(lg["unstuck"]), float(lg["idle_s"]), dir.normalized().angle_to(pad.normalized()) * pad.length(),
			dir.normalized().angle_to((start[u["name"]] as Vector3).normalized()) * pad.length()])
	print("%s %s robots: crew cashed +%.2f in %.0f game s" % [TAG, base, crew.cashed - cash0, t_game[0] - t0])
	var cleaned: bool = false
	var sold: bool = crew.cashed - cash0 > 0.0
	for u: Dictionary in mine:
		cleaned = cleaned or float((u["log"] as Dictionary)["junk"]) > 0.0 or int((u["log"] as Dictionary)["cells"]) > 0
	if not cleaned:
		bad.append("robots: the Scoopie cleaned nothing in %.0f s" % secs)
	if not sold:
		bad.append("robots: nothing sold in %.0f s" % secs)


## What the base holds (compared between the save run and the load run).
func _census(when: String) -> void:
	var crew: SphereCrew = so.crews.crew if so.crews else null
	var hub_cell: int = int(hp.sm.sites[i]["cell"])
	var bots: PackedStringArray = []
	if crew:
		for u: Dictionary in crew.units:
			if int(u["hub"]) == hub_cell:
				bots.append("%s %s t%d %s" % [u["name"], u["type"], int(u["tier"]), u["mode"]])
	var built: PackedStringArray = []
	for id: String in FarYard.ORDER:
		if FarYard.is_built(i, id):
			built.append(id)
	print("%s %s census %s: woken %s, level %d, built %s, robots %d [%s], cubes %s, parts %s" % [TAG, base, when, HubPlan.woken(i), hp.sm.levels[i],
		",".join(built), bots.size(), "; ".join(bots), "%.2f" % GameState.get_currency("cubes").to_float(),
		"%.2f" % GameState.get_currency("parts").to_float()])


func _wait(s: float) -> void:
	var t1: float = t_game[0] + s
	while t_game[0] < t1:
		await tree.process_frame


func _end(fail: String) -> void:
	if fail != "":
		bad.append(fail)
	for b: String in bad:
		print("%s FAIL %s" % [TAG, b])
	print("%s RESULT %s %s %s" % [TAG, base, state, "PASS" if bad.is_empty() else "FAIL (%d)" % bad.size()])
	tree.quit(0 if bad.is_empty() else 1)


static func _flat(v: Vector3, up: Vector3) -> Vector3:
	var u: Vector3 = up.normalized()
	var f: Vector3 = v - u * v.dot(u)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func _find_so(nd: Node) -> SliceOrbit:
	if nd is SliceOrbit:
		return nd
	for c: Node in nd.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null
