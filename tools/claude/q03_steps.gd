extends RefCounted
## Q03 (issue #98): on each chosen hub, restored (level 5, prefab state 5 / 1.0, the yard's
## machines built), Lumi walks a ring round every station's E spot at several yaws. At each sample:
##  (a) the interact prompt: Patch.prompt is set; the HUD's prompt label is shown, on screen and not
##      under another HUD control drawn above it; the station's 3D anchor is in the camera's view and
##      a ray camera -> anchor meets nothing solid (WORLD | PROP) first, short of the station itself.
##  (b) the camera: its eye inside a WORLD or PROP collider; a WORLD collider between the eye and
##      Lumi (the arm's hard rule); a PROP between them further out than SphereCam.PROP_NEAR (the arm
##      should have come in front of it).
## Census mode (--q03-census) restores each hub and counts stations, colliders and meshes round it.
## Lines: [q03] ...; the end prints a summary and every fault.

const TAG: String = "[q03]"
const CENSUS_R: float = 30.0

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var faults: Array[String] = []
var notes: Dictionary = {}  # kind -> count
var samples: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	# Money enough that every build / upgrade prompt shows (a station whose prompt needs a price
	# met says nothing otherwise, e.g. the home bin's upgrade).
	for cur: String in ["cubes", "parts"]:
		GameState.currencies[cur] = BigNum.from_float(1.0e9)
		EventBus.currency_changed.emit(cur, GameState.currencies[cur])
	var sm: SiteManager = so.sites.sm
	var planet: String = so.sites.sm.planet_id
	var hubs: Array[int] = []
	var want: String = str(args.get("q03-hubs", "0"))
	if want == "all":
		for i: int in sm.sites.size():
			hubs.append(i)
	else:
		for s: String in want.split(","):
			hubs.append(int(s))
	print("%s planet %s, %d hubs on it, checking %s" % [TAG, planet, sm.sites.size(), str(hubs)])
	for i: int in hubs:
		if i < 0 or i >= sm.sites.size():
			continue
		var ok: bool = await _go_to(i)
		if not ok:
			print("%s hub %d: could not get there, skipped" % [TAG, i])
			continue
		await _restore(i)
		_census(i)
		if not args.has("q03-census"):
			await _loop(i)
	print("%s ---- %d samples, %d faults" % [TAG, samples, faults.size()])
	for k: String in notes:
		print("%s note-count %s: %d" % [TAG, k, int(notes[k])])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "DONE" if args.has("q03-census") else ("PASS" if faults.is_empty() else "FAIL")])
	tree.quit(0)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _here() -> int:
	var sm: SiteManager = so.sites.sm
	return sm.nearest


func _go_to(i: int) -> bool:
	var p: Patch = w.get("patch") as Patch
	var sm: SiteManager = so.sites.sm
	if i == _here() and p.global_position.distance_to(sm.pad_xf(i).origin) < 60.0:
		return true
	var ok: bool = await so.sites.hop_to(i)
	for k: int in 80:
		if not so.sites.hop.flying and sm.prefab(i) != null and sm.prefab(i).is_built:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	return ok and sm.prefab(i) != null


func _restore(i: int) -> void:
	var sm: SiteManager = so.sites.sm
	var fy: FarYard = FarYard.of(w)
	if i == 0 or HubPlan.is_home(sm.planet_id, i):
		for id: String in YardBuilds.IDS:
			if not YardBuilds.built(id):
				YardBuilds.mark_built(id)
				YardBuilds.events.built.emit(id)
	else:
		var hp: HubPurpose = so.sites.purpose
		if hp:
			hp.wake(i, true)
		for k: int in 40:
			if fy and fy.site() == i:
				break
			await tree.create_timer(0.5).timeout
		if fy and fy.site() == i:
			for id: String in FarYard.ORDER:
				fy.build(i, id, true)
	sm.set_level(i, 5)
	var pf: SitePrefab = sm.prefab(i)
	if pf:
		pf.set_state(5, 1.0)
	# The rebuild, the machines rising (0.5 s tweens), the toasts fading.
	for k: int in 60:
		await tree.create_timer(0.5).timeout
		if (pf == null or pf.is_built) and not BuildBudget.active() and k >= 16:
			break
	for k: int in 8:
		await tree.physics_frame


## Every station Lumi can press E at round hub i: the Interactables registry (enabled, shown, not
## "low") and the workbench (asked by distance in the slice, not registered).
func _stations(i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm: SiteManager = so.sites.sm
	var pad: Vector3 = sm.pad_xf(i).origin
	var ia: Interactables = w.get("interactables") as Interactables
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or not n.is_visible_in_tree() or bool(e.get("low", false)):
			continue
		if n.global_position.distance_to(pad) > 45.0 or str(n.get_parent().name) in ["EasterEggs", "Treasures"]:
			continue  # finds, not stations
		var en: Callable = e["enabled"]
		if en.is_valid() and not bool(en.call()):
			continue
		var pr: Variant = e["prompt"]
		var what: String = (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges()
		var nm: String = str(n.get_parent().name) + "/" + str(n.name) if n.get_parent() else str(n.name)
		var own: Array = [_own_root(n)]
		if str(n.name) == "RocketSpot":  # the rocket's E point is the parked ship itself
			own.append(w.get_node_or_null("HubHop/ParkedShip"))
		out.append({"pos": n.global_position, "r": float(e["r"]), "node": n, "name": nm, "what": what, "own": own, "entry": e})
	if so.has_method("bench_position"):
		var bp: Vector3 = so.bench_position()
		if bp.distance_to(pad) < 45.0:
			out.append({"pos": bp, "r": SliceOrbit.BENCH_RANGE, "node": null, "name": "Workbench", "what": "workbench", "own": [], "bench": true})
	return out


## The node whose colliders count as the station itself (the ray may end on them).
func _own_root(n: Node3D) -> Node:
	var p: Node = n.get_parent()
	if p and str(p.name).begins_with("Spot_"):
		return p
	if p and p.get_parent() and p is Node3D and (p as Node3D).global_position.distance_to(n.global_position) < 6.0:
		return p
	return p


func _census(i: int) -> void:
	var sm: SiteManager = so.sites.sm
	var c: Vector3 = sm.pad_xf(i).origin
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = CENSUS_R
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis(), c)
	q.collision_mask = PhysLayers.WORLD
	var n_world: int = _unique(space.intersect_shape(q, 65536))
	q.collision_mask = PhysLayers.PROP
	var n_prop: int = _unique(space.intersect_shape(q, 65536))
	var meshes: int = 0
	var inst: int = 0
	var stack: Array[Node] = [w]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and not (n as Node3D).visible:
			continue
		if n is MeshInstance3D:
			if (n as Node3D).global_position.distance_to(c) < CENSUS_R:
				meshes += 1
		elif n is MultiMeshInstance3D:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if mm:
				var gx: Transform3D = (n as Node3D).global_transform
				var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				for k: int in cnt:
					if (gx * mm.get_instance_transform(k).origin).distance_to(c) < CENSUS_R:
						inst += 1
		for ch: Node in n.get_children():
			stack.append(ch)
	var st: Array[Dictionary] = _stations(i)
	var robots: int = 0
	if so.sites.purpose:
		robots = int(so.sites.purpose.crew_summary(i).get("robots", 0))
	print("%s census hub %d '%s' (%s): stations %d [%s], WORLD colliders %d, PROP colliders %d, meshes %d, multimesh instances %d, robots %d (r %.0f m round the pad)" % [TAG, i,
		HubPlan.hub_name(sm.planet_id, i), sm.planet_id, st.size(), ", ".join(st.map(func(d: Dictionary) -> String: return str(d["name"]))), n_world, n_prop, meshes, inst, robots, CENSUS_R])


func _loop(i: int) -> void:
	var sm: SiteManager = so.sites.sm
	var p: Patch = w.get("patch") as Patch
	var globe: OrbitPlanet = so.globe
	var reach: TargetReach = TargetReach.for_world(w, true, p)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var angles: int = int(args.get("q03-angles", "8"))
	var yaws: int = int(args.get("q03-yaws", "4"))
	var hub_nm: String = "%s hub %d %s" % [sm.planet_id, i, HubPlan.hub_name(sm.planet_id, i)]
	var inv: Transform3D = sm.pad_xf(i).affine_inverse()
	var ia: Interactables = w.get("interactables") as Interactables
	var only: String = str(args.get("q03-only", ""))
	for st: Dictionary in _stations(i):
		if only != "" and not Array(only.split(",")).any(func(o: String) -> bool: return str(st["name"]).contains(o)):
			continue
		var a: Vector3 = st["pos"]
		var up: Vector3 = a.normalized()
		var north: Vector3 = -SphereGrid.frame(up).z
		var r: float = float(st["r"])
		var n_ok: int = 0
		var n_try: int = 0
		var n_other: int = 0
		for frac: float in [0.45, 0.85]:
			for k: int in angles:
				var dir: Vector3 = north.rotated(up, TAU * k / angles + (0.0 if frac < 0.5 else PI / angles))
				var gp: Vector3 = globe.terrain.ground((a + dir * r * frac).normalized())
				if reach.reach(gp) != "":
					continue
				var gu: Vector3 = gp.normalized()
				var to_st: Vector3 = (a - gp) - gu * (a - gp).dot(gu)
				to_st = to_st.normalized() if to_st.length() > 0.05 else -SphereGrid.frame(gu).z
				for y: int in yaws:
					if not _wanted(str(st["name"]), frac, k, y):
						continue
					var fwd: Vector3 = to_st.rotated(gu, TAU * y / yaws)
					p.place_on_sphere(gp, fwd)
					so.cam.reset_frame(fwd)
					so.cam.snap()
					var last: Vector3 = Vector3.INF
					for f: int in 90:
						await tree.physics_frame
						await tree.process_frame
						var e: Vector3 = so.cam.camera.global_position
						if f >= 8 and e.distance_to(last) < 0.002:
							break
						last = e
					await tree.create_timer(0.3).timeout  # the prompt's fade in
					if p.global_position.distance_to(gp) > 0.6:
						continue
					n_try += 1
					samples += 1
					var lp: Vector3 = inv * p.global_position
					var where: String = "%s | %s | Lumi at pad-local (%.1f, %.1f), %.1f m from its E point, ring %d deg, yaw %d deg off facing it" % [hub_nm, str(st["name"]), lp.x, lp.z,
						(p.global_position - a - up * (p.global_position - a).dot(up)).length(), roundi(360.0 * k / angles), roundi(360.0 * y / yaws)]
					var bad: Array[String] = []
					# (a) the prompt
					var prm: String = str(p.prompt)
					var mine: bool = so.near_bench() if st.has("bench") else (ia.nearest(p.global_position).get("node") == st["node"])
					var own_prm: String = "workbench"
					if st.has("entry"):
						var pv: Variant = (st["entry"] as Dictionary)["prompt"]
						own_prm = str((pv as Callable).call()) if pv is Callable else str(pv)
					if prm.strip_edges() == "" and own_prm.strip_edges() == "":
						_note("%s offers no prompt now (by its own rule)" % str(st["name"]))
					elif prm.strip_edges() == "":
						bad.append("no prompt in reach (the station's own prompt is '%s')" % own_prm.left(40))
					elif not mine:
						_note("another thing takes E (%s)" % prm.left(30))
						n_other += 1
					else:
						var hv: String = _hud_prompt_issue()
						if hv != "":
							bad.append(hv)
					var tgt: Vector3 = a + up * 0.6
					var eye: Vector3 = so.cam.camera.global_position
					# The prompt through a wall: something solid between Lumi and the station he is offered.
					if prm.strip_edges() != "" and mine:
						var hw: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + gu * 0.6, tgt, PhysLayers.WORLD | PhysLayers.PROP))
						if not hw.is_empty() and (hw["position"] as Vector3).distance_to(tgt) > 1.2 and not _is_own(hw["collider"], st["own"]):
							if _thin(hw):
								_note("thin post between Lumi and the station")
							else:
								bad.append("prompt offered through %s (%s) between Lumi and the station" % [_nm(hw["collider"]), _layer(hw["collider"])])
					if so.cam.camera.is_position_behind(tgt) or not _on_screen(so.cam.camera.unproject_position(tgt)):
						_note("station anchor out of frame (camera faces away)")
					else:
						var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, tgt, PhysLayers.WORLD | PhysLayers.PROP))
						if not hit.is_empty() and (hit["position"] as Vector3).distance_to(tgt) > 1.2 and not _is_own(hit["collider"], st["own"]) and _thin(hit):
							_note("thin post between the camera and the station")
						elif not hit.is_empty() and (hit["position"] as Vector3).distance_to(tgt) > 1.2 and not _is_own(hit["collider"], st["own"]):
							var msg: String = "anchor hidden from the camera by %s (%s, %.1f m from the eye)" % [_nm(hit["collider"]), _layer(hit["collider"]), eye.distance_to(hit["position"])]
							if prm.strip_edges() != "" and mine:
								bad.append(msg)
							else:
								_note("anchor hidden (no prompt of its own anyway)")
					# (b) the camera
					var head: Vector3 = p.global_position + gu * 1.1  # the arm's own focus (SphereCam._focus)
					var ball := SphereShape3D.new()
					ball.radius = 0.12
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = ball
					q.transform = Transform3D(Basis(), eye)
					q.collision_mask = PhysLayers.WORLD | PhysLayers.PROP
					var ins: Array[Dictionary] = space.intersect_shape(q, 4)
					for d: Dictionary in ins:
						bad.append("camera eye inside %s%s (%s)" % ["a thin post " if _thin(d) else "", _nm(d["collider"]), _layer(d["collider"])])
						break
					var h2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, head, PhysLayers.WORLD))
					if not h2.is_empty():
						bad.append("WORLD %s between the camera and Lumi" % _nm(h2["collider"]))
					else:
						var h3: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, head, PhysLayers.PROP))
						if not h3.is_empty():
							var from_lumi: float = (h3["position"] as Vector3).distance_to(head)
							if from_lumi > SphereCam.PROP_NEAR + 0.4:
								# What the arm itself makes of it: its prop sweep along this line, and whether it calls the prop thin (looked past).
								var adir: Vector3 = (eye - head).normalized()
								var want: float = so.cam.distance
								var swept: float = float(so.cam.call("_collide", head, adir, want, true))
								var thin: bool = bool(so.cam.call("_thin_block", adir, want, eye.distance_to(head), true))
								var start_in: bool = not bool(so.cam.call("_free_at", head + adir * SphereCam.PROP_NEAR, 0.3, PhysLayers.PROP))
								bad.append("PROP %s between the camera and Lumi, %.1f m from him (the arm's prop sweep: %.1f m of %.1f, %s%s)" % [_nm(h3["collider"]), from_lumi, swept, want,
									"called thin and looked past" if thin else "not called thin", "; the sweep starts inside the prop" if start_in else ""])
							else:
								_note("prop right by Lumi in the view line (looked past by design)")
					if so.cam.hides_target():
						_note("camera so close Lumi's model is hidden")
					if bad.is_empty():
						n_ok += 1
					else:
						var line: String = "%s: %s (arm %.1f m, cam dbg %s, prop cut %.2f)" % [where, "; ".join(bad), eye.distance_to(head), str(so.cam.dbg), float(so.cam.get("_prop_cut"))]
						faults.append(line)
						print("%s FAULT %s" % [TAG, line])
						await _shot("%s_%s_r%d_y%d" % [str(st["name"]).get_file().validate_filename(), "in" if frac < 0.5 else "out", k, y])
		print("%s %s | %s ('%s', reach %.1f m): %d samples, %d clean, %d where another thing took E" % [TAG, hub_nm, str(st["name"]), str(st["what"]).left(40), r, n_try, n_ok, n_other])


## A post or a pole (the camera arm looks past those by design): the hit box shape is under 0.35 m across.
func _thin(hit: Dictionary) -> bool:
	var c: Object = hit["collider"]
	if not (c is CollisionObject3D):
		return false
	var co: CollisionObject3D = c
	var owner_id: int = co.shape_find_owner(int(hit["shape"]))
	if owner_id < 0:
		return false
	var sh: Shape3D = co.shape_owner_get_shape(owner_id, 0)
	if sh is BoxShape3D:
		var sz: Vector3 = (sh as BoxShape3D).size
		var dims: Array = [sz.x, sz.y, sz.z]
		dims.sort()
		return float(dims[1]) < 0.35  # two sides thin: a post (a wall is thin one way only)
	if sh is CylinderShape3D:
		return (sh as CylinderShape3D).radius < 0.18
	if sh is CapsuleShape3D:
		return (sh as CapsuleShape3D).radius < 0.18
	return false


## Bodies (not shapes): a junk field's one body holds thousands of shapes.
func _unique(hits: Array[Dictionary]) -> int:
	var seen: Dictionary = {}
	for h: Dictionary in hits:
		seen[int(h["collider_id"])] = true
	return seen.size()


## Rendered runs only: --q03-shots=DIR saves the frame of each fault (at most --q03-shots-max, 12).
func _shot(nm: String) -> void:
	var dir: String = str(args.get("q03-shots", ""))
	if dir == "" or DisplayServer.get_name() == "headless" or int(notes.get("_shots", 0)) >= int(args.get("q03-shots-max", "12")):
		return
	for f: int in 6:
		await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/%s.png" % [dir, nm])
	notes["_shots"] = int(notes.get("_shots", 0)) + 1
	print("%s shot %s/%s.png" % [TAG, dir, nm])


## --q03-at=NAME:in|out:RING:YAW[;...] visits only those samples (a rendered rerun of faults found headless).
func _wanted(st_name: String, frac: float, k: int, y: int) -> bool:
	var at: String = str(args.get("q03-at", ""))
	if at == "":
		return true
	for one: String in at.split(";"):
		var f: PackedStringArray = one.split(":")
		if f.size() == 4 and st_name.contains(f[0]) and f[1] == ("in" if frac < 0.5 else "out") and int(f[2]) == k and int(f[3]) == y:
			return true
	return false


func _note(k: String) -> void:
	notes[k] = int(notes.get(k, 0)) + 1


func _on_screen(v: Vector2) -> bool:
	var vr: Rect2 = tree.root.get_visible_rect()
	return vr.has_point(v)


func _is_own(c: Object, own: Array) -> bool:
	for o: Variant in own:
		if o == null or not is_instance_valid(o) or not (o is Node) or not (c is Node):
			continue
		if o == c or (o as Node).is_ancestor_of(c as Node):
			return true
	return false


func _nm(c: Object) -> String:
	if c is Node:
		return str((c as Node).get_path()).right(80)
	return str(c)


func _layer(c: Object) -> String:
	if c is CollisionObject3D:
		var l: int = (c as CollisionObject3D).collision_layer
		return "WORLD" if l & PhysLayers.WORLD else ("PROP" if l & PhysLayers.PROP else "layer %d" % l)
	return "?"


## The HUD's prompt: shown, on screen, not under a control drawn above it. "" when fine.
func _hud_prompt_issue() -> String:
	var hud: Node = w.get("hud")
	if hud == null:
		return "no HUD"
	var pl: Label = hud.get("_prompt") as Label
	if pl == null:
		return "no prompt label"
	if not pl.is_visible_in_tree():
		return "HUD prompt hidden (prompt set, label not shown)"
	if pl.text.strip_edges() == "":
		return "HUD prompt label empty"
	if not UIAudit._shown(pl):
		return "HUD prompt faded out (alpha)"
	var r: Rect2 = UIAudit.rect_of(pl)
	var view: Rect2 = tree.root.get_visible_rect()
	if not view.grow(1.5).encloses(r):
		return "HUD prompt off screen %s in %s" % [str(r), str(view)]
	var my_layer: int = pl.get_canvas_layer_node().layer if pl.get_canvas_layer_node() else 0
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			continue
		if n is Node3D:
			continue
		if n is Control:
			var c: Control = n
			if not c.visible:
				continue
			if c != pl and not c.is_ancestor_of(pl) and not pl.is_ancestor_of(c) and _covers(c) and UIAudit._shown(c):
				var cr: Rect2 = UIAudit.rect_of(c)
				var x: Rect2 = cr.intersection(r)
				if cr.intersects(r) and x.size.x >= UIAudit.OVERLAP_MIN and x.size.y >= UIAudit.OVERLAP_MIN:
					var cl: int = c.get_canvas_layer_node().layer if c.get_canvas_layer_node() else 0
					if cl > my_layer or (cl == my_layer and c.is_greater_than(pl)):
						return "HUD prompt covered by %s '%s' %s" % [UIAudit.short_path(c), UIAudit.text_of(c).left(30), str(x)]
		for ch: Node in n.get_children():
			stack.append(ch)
	return ""


func _covers(c: Control) -> bool:
	if UIAudit.is_content(c):
		return true
	if c is Panel or c is PanelContainer or c is ColorRect or c is NinePatchRect:
		return c.size.x > 4.0 and c.size.y > 4.0 and (not (c is ColorRect) or (c as ColorRect).color.a > 0.2)
	return false
