extends RefCounted
## VD41 (issue #98): the play camera (SphereCam) at Stack Works, Verdance hub 4.
## 1. console: Lumi stands on open ground at the wake console facing it (FORCED placement, camera reset
##    behind him as a player who walked up), the camera settles; arm, eye, occluders are traced.
## 2. shelter: the nearest bus shelter (StreetFurniture._bus_stop, found from its back wall's solid):
##    Lumi is put 3 m in front of its open side facing in (FORCED placement), the camera is reset and
##    settles, then he holds W (real key) and presses Space (real key, a hop) until he is under the
##    roof, and stands there 2.5 s.
## 3. back away: S held (real key) for --vd41-back=2.5 s, released, 5 s standing.
## Every frame: the arm (eye to Lumi's head), SphereCam's _arm and _prop_cut, whether the eye is
## inside a solid or within 0.15 m of one (the near plane is 0.05 m: a clipped view), whether the
## roof slab lies between the eye and Lumi's chest. At the end of each step every visible mesh on
## the eye -> chest line is listed. A stuck arm: after backing away and standing still the arm is
## shorter than a fresh camera reset gives on the same spot (by more than 0.3 m).
## Lines: [vd41] ...

const TAG: String = "[vd41]"
const HUB: int = 4

var tree: SceneTree
var so: SliceOrbit
var w: Node
var hp: HubPurpose
var p: Patch
var args: Dictionary = {}
var faults: Array[String] = []
var space: PhysicsDirectSpaceState3D
var S: Transform3D  # the shelter's own frame (+Z its open side, y up, origin on the ground at its middle)
var have_shelter: bool = false
var t0_ms: float = 0.0
var gt: Array = [0.0]  # game seconds (process deltas): a slow rendered run keeps the same timeline
var held: Array[String] = []


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	tree.process_frame.connect(func() -> void: gt[0] += tree.root.get_process_delta_time())
	for k: int in 1200:
		for nd: Node in tree.root.find_children("*", "HubPurpose", true, false):
			hp = nd as HubPurpose
		if hp != null and not hp.sites.hop.flying and hp.site == HUB and not hp.landmark(HUB).is_empty() and not bool(w.get("building")) and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	if hp == null or hp.site != HUB:
		faults.append("never reached hub %d" % HUB)
		_finish()
		return
	await tree.create_timer(6.0).timeout
	p = w.get("patch") as Patch
	space = p.get_world_3d().direct_space_state
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	print("%s hub %d is %s, woken %s, level %d; camera distance %.2f, near %.3f, fov %.0f" % [TAG, HUB, str(HubPlan.entry(hp.planet, HUB).get("id", "?")),
		str(HubPlan.woken(HUB)), hp.sm.levels[HUB], so.cam.distance, so.cam.camera.near, so.cam.camera.fov])
	# 1. The console.
	var lm: Dictionary = hp.landmark(HUB)
	var top: Vector3 = lm["top"]
	var lm_up: Vector3 = lm["up"]
	var foot: Vector3 = top - lm_up * (top - (lm["pos"] as Vector3)).dot(lm_up)
	var spot: Node3D = hp.get("_spot") as Node3D
	var console: Vector3 = spot.global_position if spot else (lm["pos"] as Vector3)
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var st: Vector3 = tr_.open_spot(console)
	await _place(st, foot - st)
	var ia: Interactables = w.get("interactables") as Interactables
	print("%s console: E point %s, Lumi on open ground %.2f m from it, prompt '%s'" % [TAG, _v(console), OrbitUp.ground_dist(st, console), ia.prompt(p.global_position) if ia else ""])
	await _report("console (settled)")
	# 2. The nearest shelter.
	if not _find_shelter(p.global_position):
		_finish()
		return
	var only: String = str(args.get("vd41-only", "AB"))
	if "A" in only:
		await _shelter_run("A facing in", true)
	if "B" in only:
		await _shelter_run("B backing in", false)
	_finish()


## face_in: Lumi faces the shelter, walks in with W and backs out with S (the camera stays on the street
## side). Otherwise he faces the street, backs in with S (the camera behind him swings over the
## shelter) and walks away with W.
func _shelter_run(label: String, face_in: bool) -> void:
	var k_in: String = "move_forward" if face_in else "move_back"
	var k_out: String = "move_back" if face_in else "move_forward"
	print("%s ===== run %s: in with %s + Space, out with %s" % [TAG, label, k_in, k_out])
	var mouth: Vector3 = _sw(Vector3(0, 0, 3.0))
	await _place(mouth, (_sw(Vector3(0, 0, 0)) - mouth) * (1.0 if face_in else -1.0))
	var arm_mouth: float = _arm()
	await _report(label + ": shelter mouth (settled, 3 m in front)")
	t0_ms = float(gt[0])
	var log_in: Array[Dictionary] = []
	_key(k_in, true)
	var hopped: bool = false
	var shot_in: Array = [false]
	var inside_at: float = -1.0
	for k: int in 4000:
		await tree.process_frame
		var s: Dictionary = _sample()
		log_in.append(s)
		if bool(s["in"]) and args.has("vd41-shots") and not shot_in[0]:
			shot_in[0] = true
			await _shot(label + " eye in the wall")
		if not hopped and float(s["t"]) > 0.25:
			await _tap("jump")
			hopped = true
		if inside_at < 0.0 and float(s["lz"]) < 0.15:
			inside_at = float(s["t"])
			_key(k_in, false)
		if inside_at >= 0.0 and float(s["t"]) > inside_at + 2.5:
			break
		if float(s["t"]) > 6.0:
			break
	_key(k_in, false)
	_phase(label + ": hop in (key held, Space at 0.25 s; under the roof at %.2f s)" % inside_at, log_in)
	if inside_at < 0.0:
		faults.append(label + (": Lumi did not get under the shelter roof in 6 s (last local z %.2f)" % float(log_in[-1]["lz"])))
	await _report(label + ": under the roof (standing)")
	# 3. Back away.
	var back_s: float = float(args.get("vd41-back", "2.5"))
	var log_out: Array[Dictionary] = []
	var t_start: float = _now()
	_key(k_out, true)
	var released: bool = false
	var out_at: float = -1.0
	var full_at: float = -1.0
	for k: int in 12000:
		await tree.process_frame
		var s2: Dictionary = _sample()
		log_out.append(s2)
		if not released and float(s2["t"]) > t_start + back_s:
			_key(k_out, false)
			released = true
		if out_at < 0.0 and not bool(s2["under"]):
			out_at = float(s2["t"])
		if out_at >= 0.0 and full_at < 0.0 and float(s2["arm"]) >= arm_mouth - 0.3:
			full_at = float(s2["t"])
		if released and float(s2["t"]) > t_start + back_s + 5.0:
			break
	_key(k_out, false)
	_phase(label + ": back away (key held %.1f s, then 5 s still)" % back_s, log_out)
	var arm_live: float = _arm()
	print(("%s " + label + ": back away: left the roof's footprint at %s, arm back to the mouth's %.2f m (-0.3) at %s; arm now %.2f m") % [TAG,
		("%.2f s" % (out_at - t_start)) if out_at >= 0.0 else "never", arm_mouth, ("%.2f s after leaving" % (full_at - out_at)) if full_at >= 0.0 else "never", arm_live])
	await _report(label + ": backed away (standing, live camera)")
	# A fresh camera on the same spot, the same way: what the arm should be.
	var here: Vector3 = p.global_position
	var fwd: Vector3 = -so.cam.view_frame().z if so.cam.has_method("view_frame") else -so.cam.frame.z
	so.cam.reset_frame(fwd)
	await _settle()
	var arm_fresh: float = _arm()
	print(("%s " + label + ": backed away: live arm %.2f m, a fresh reset on the same spot %.2f m (Lumi moved %.2f m)") % [TAG, arm_live, arm_fresh, here.distance_to(p.global_position)])
	if arm_live < arm_fresh - 0.3:
		faults.append(label + (": stuck short arm: %.2f m after backing away and 5 s still, %.2f m after a fresh reset there" % [arm_live, arm_fresh]))
	await _report(label + ": backed away (fresh reset)")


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


func _now() -> float:
	return float(gt[0]) - t0_ms


func _v(x: Vector3) -> String:
	var l: Vector3 = (hp.sm.pad_xf(HUB)).affine_inverse() * x
	return "pad-local (%.2f, %.2f, %.2f)" % [l.x, l.y, l.z]


func _key(action: String, down: bool) -> void:
	var ev: InputEventKey = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			ev = (e as InputEventKey).duplicate()
			break
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	if down and action not in held:
		held.append(action)
	elif not down:
		held.erase(action)


func _tap(action: String) -> void:
	_key(action, true)
	for k: int in 3:
		await tree.process_frame
		await tree.physics_frame
	_key(action, false)


func _place(at: Vector3, face: Vector3) -> void:
	var u: Vector3 = at.normalized()
	var f: Vector3 = (face - u * face.dot(u)).normalized()
	p.place_on_sphere(at, f)
	so.cam.reset_frame(f)
	await tree.create_timer(1.5).timeout
	so.cam.reset_frame(f)
	await _settle()


func _settle() -> void:
	var last: Vector3 = Vector3.INF
	for k: int in 120:
		await tree.physics_frame
		await tree.process_frame
		var e: Vector3 = so.cam.camera.global_position
		if k >= 10 and e.distance_to(last) < 0.002:
			break
		last = e


func _head() -> Vector3:
	return p.global_position + p.global_position.normalized() * 1.2


func _arm() -> float:
	return so.cam.camera.global_position.distance_to(_head())


func _find_shelter(near: Vector3) -> bool:
	var best: float = INF
	var n_found: int = 0
	for vs_: Node in tree.root.find_children("*", "VerdanceSite", true, false):
		var vs: VerdanceSite = vs_
		if vs.furniture == null or not vs.is_inside_tree():
			continue
		for b: Node in vs.furniture.find_children("*", "StaticBody3D", true, false):
			for cs: Node in b.get_children():
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
					var sz: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
					if absf(sz.x - 3.4) < 0.01 and absf(sz.y - 2.45) < 0.01 and absf(sz.z - 0.25) < 0.01:
						n_found += 1
						var g: Transform3D = (cs as Node3D).global_transform.orthonormalized()
						var o: Transform3D = g * Transform3D(Basis(), Vector3(0, -1.225, 0.6))
						var d: float = OrbitUp.ground_dist(o.origin, near)
						if d < best:
							best = d
							S = o
	if best == INF:
		faults.append("no bus shelter found")
		return false
	have_shelter = true
	var roofs: int = 0
	for hit: Dictionary in _point_hits(_sw(Vector3(0, 2.5, 0.08))):
		roofs += 1
	print("%s shelter: %d in the loaded towns; the nearest is %.1f m from Lumi at %s, open side facing %s; solid at the roof's middle: %s" % [TAG, n_found, best,
		_v(S.origin), _v(S.origin + S.basis.z), "yes" if roofs > 0 else "NONE"])
	return true


func _sw(l: Vector3) -> Vector3:
	return S * l


func _point_hits(x: Vector3) -> Array[Dictionary]:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = x
	q.collide_with_areas = false
	q.exclude = [p.get_rid()]
	var out: Array[Dictionary] = []
	for h: Dictionary in space.intersect_point(q, 8):
		var c: Object = h.get("collider")
		# The globe's ground is one closed body: a point above it still counts as inside it.
		if c is Node and _is_ground(c as Node):
			continue
		out.append(h)
	return out


func _is_ground(n: Node) -> bool:
	if n is CollisionObject3D:
		for o: int in (n as CollisionObject3D).get_shape_owners():
			for k: int in (n as CollisionObject3D).shape_owner_get_shape_count(o):
				var sh: Shape3D = (n as CollisionObject3D).shape_owner_get_shape(o, k)
				if sh is ConcavePolygonShape3D or sh is HeightMapShape3D or sh is WorldBoundaryShape3D:
					return true
	return false


func _names(hits: Array[Dictionary]) -> String:
	var names: PackedStringArray = []
	for h: Dictionary in hits:
		var c: Object = h.get("collider")
		names.append(((c as Node).get_parent().name + "/" + (c as Node).name) if c is Node and (c as Node).get_parent() else str(c))
	return ",".join(names)


func _near_solid(x: Vector3, r: float) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	q.shape = sh
	q.transform = Transform3D(Basis(), x)
	q.exclude = [p.get_rid()]
	var hits: Array[Dictionary] = space.intersect_shape(q, 8)
	var names: PackedStringArray = []
	for h: Dictionary in hits:
		var c: Object = h.get("collider")
		if c is Node and _is_ground(c as Node):
			continue
		var nm: String = (c as Node).name if c is Node else "?"
		if c is Node and (c as Node).get_parent():
			nm = (c as Node).get_parent().name + "/" + nm
		if nm not in names:
			names.append(nm)
	return ",".join(names)


## Does the segment a..b cross the roof slab (shelter-local x +-1.8, y 2.45..2.55, z -0.745..0.905)?
func _roof_between(a: Vector3, b: Vector3) -> bool:
	if not have_shelter:
		return false
	var inv: Transform3D = S.affine_inverse()
	var ab := AABB(Vector3(-1.8, 2.45, -0.745), Vector3(3.6, 0.1, 1.65))
	return ab.intersects_segment(inv * a, inv * b) != null


func _sample() -> Dictionary:
	var eye: Vector3 = so.cam.camera.global_position
	var l: Vector3 = S.affine_inverse() * p.global_position
	var le: Vector3 = S.affine_inverse() * eye
	var chest: Vector3 = p.global_position + p.global_position.normalized() * 0.6
	var s: Dictionary = {
		"t": _now(), "lx": l.x, "lz": l.z, "ly": l.y, "arm": _arm(), "carm": float(so.cam.get("_arm")), "cut": float(so.cam.get("_prop_cut")),
		"in": _point_hits(eye).size() > 0, "near": _near_solid(eye, 0.15), "roof": _roof_between(eye, chest),
		"under": absf(l.x) < 1.8 and l.z > -0.745 and l.z < 0.905, "eye_y": le.y, "eye_over": absf(le.x) < 1.8 and le.z > -0.745 and le.z < 0.905 and le.y > 2.45,
		"pitch": so.cam.pitch, "air": bool(p.model.get("air")) if p.model else false}
	return s


func _phase(name: String, log_: Array[Dictionary]) -> void:
	var mn: float = INF
	var mx: float = 0.0
	var n_in: int = 0
	var n_near: int = 0
	var n_roof: int = 0
	var n_over: int = 0
	var last_print: float = -1.0
	var t_in: float = 0.0
	var t_prev: float = float(log_[0]["t"]) if not log_.is_empty() else 0.0
	for s: Dictionary in log_:
		var dt: float = float(s["t"]) - t_prev
		t_prev = float(s["t"])
		t_in += dt if bool(s["in"]) else 0.0
		mn = minf(mn, float(s["arm"]))
		mx = maxf(mx, float(s["arm"]))
		n_in += 1 if bool(s["in"]) else 0
		n_near += 1 if str(s["near"]) != "" else 0
		n_roof += 1 if bool(s["roof"]) else 0
		n_over += 1 if bool(s["eye_over"]) else 0
		if float(s["t"]) - last_print >= 0.2 or bool(s["in"]):
			last_print = float(s["t"])
			print("%s   t %5.2f Lumi local (%.2f, %.2f) y %.2f%s | arm %.2f (cam _arm %.2f, prop cut %.2f) pitch %.2f | eye y %.2f%s%s%s%s" % [TAG, float(s["t"]), float(s["lx"]), float(s["lz"]),
				float(s["ly"]), " AIR" if bool(s["air"]) else "", float(s["arm"]), float(s["carm"]), float(s["cut"]), float(s["pitch"]), float(s["eye_y"]),
				" UNDER" if bool(s["under"]) else "", " EYE-IN-SOLID" if bool(s["in"]) else "", (" eye<0.15m:" + str(s["near"])) if str(s["near"]) != "" else "",
				" ROOF-BETWEEN" if bool(s["roof"]) else ""])
	print("%s %s: %d frames, arm %.2f..%.2f m; eye in a solid for %.2f game s (%d frames), eye within 0.15 m of a solid %d, roof between eye and Lumi %d, eye over the roof %d" % [TAG, name, log_.size(),
		mn, mx, t_in, n_in, n_near, n_roof, n_over])
	if n_in > 0:
		faults.append("%s: the camera's eye was inside a solid for %.2f game s (%d frames)" % [name, t_in, n_in])


func _shot(name: String) -> void:
	if not args.has("vd41-shots"):  # rendered runs only: the frame on screen at this moment
		return
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	if img:
		var fn: String = str(args["vd41-shots"]).path_join(name.to_lower().replace(" ", "_").replace(":", "").replace("(", "").replace(")", "").replace(",", "") + ".png")
		img.save_png(fn)
		print("%s shot %s" % [TAG, fn])


func _report(name: String) -> void:
	await _shot(name)
	var eye: Vector3 = so.cam.camera.global_position
	var chest: Vector3 = p.global_position + p.global_position.normalized() * 0.6
	var occ: Array[String] = _occluders(eye, chest)
	var le: Vector3 = S.affine_inverse() * eye if have_shelter else Vector3.ZERO
	print("%s %s: Lumi %s, arm %.2f m (cam _arm %.2f), eye %s%s, eye in solid '%s', within 0.15 m: '%s', roof between %s, %d visible mesh(es) on eye -> chest" % [TAG, name,
		_v(p.global_position), _arm(), float(so.cam.get("_arm")), _v(eye), (" (shelter-local y %.2f)" % le.y) if have_shelter else "",
		_names(_point_hits(eye)), _near_solid(eye, 0.15), str(_roof_between(eye, chest)), occ.size()])
	for o: String in occ:
		print("%s   %s: in the view: %s" % [TAG, name, o])
	if not occ.is_empty():
		faults.append("%s: %d visible mesh(es) between the camera and Lumi (first: %s)" % [name, occ.size(), occ[0]])


## Every visible mesh or instanced prop the segment a..b passes through (its triangles), as
## tools/claude/check_vd_steps.gd (CHECK-verdance-tank_hill-live) traces it.
func _occluders(a: Vector3, b: Vector3) -> Array[String]:
	var out: Array[String] = []
	for n: Node in tree.root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or p.is_ancestor_of(mi) or so.cam.is_ancestor_of(mi):
			continue
		var t: float = _seg_hit(mi.global_transform, mi.mesh, a, b)
		if t >= 0.0:
			out.append("mesh %s/%s at %.2f of the way (eye 0 .. Lumi 1)" % [mi.get_parent().name if mi.get_parent() else "", mi.name, t])
	for n: Node in tree.root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMeshInstance3D = n
		if mm.multimesh == null or mm.multimesh.mesh == null or not mm.is_visible_in_tree():
			continue
		var xfs: Array = mm.get_meta("inst_xf", [])
		for k: int in xfs.size():
			var t2: float = _seg_hit(mm.global_transform * (xfs[k] as Transform3D), mm.multimesh.mesh, a, b)
			if t2 >= 0.0:
				out.append("inst %s #%d at %.2f of the way" % [mm.name, k, t2])
	return out


func _seg_hit(xf: Transform3D, mesh: Mesh, a: Vector3, b: Vector3) -> float:
	var li: Transform3D = xf.affine_inverse()
	var la: Vector3 = li * a
	var lb: Vector3 = li * b
	var ab: AABB = mesh.get_aabb()
	if ab.size.length() > 400.0 or not ab.grow(0.01).intersects_segment(la, lb):
		return -1.0
	var tm: TriangleMesh = mesh.generate_triangle_mesh()
	if tm == null:
		return -1.0
	var h: Dictionary = tm.intersect_segment(la, lb)
	if h.is_empty():
		return -1.0
	return a.distance_to(xf * (h["position"] as Vector3)) / maxf(a.distance_to(b), 0.001)
