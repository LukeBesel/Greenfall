extends SceneTree
var _hooks: Node
func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_run()
func _arg(k: String, d: String) -> String:
	return str(_hooks.call("get_s", k, d)) if _hooks.call("has", k) else d
func _find(n: Node) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("/slice_orbit.gd"):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c)
		if r: return r
	return null
func _wall(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
## --h2-plan="hub 1;level 1;time 0.5;view name:fwd:side:up:yaw:pitch;..." metres from the hub pad's frame. yaw 0 = -Z of the pad.
## "mid a b f" = go to a fraction between two hubs. "shore" = nearest shoreline from here. "wait s"
func _run() -> void:
	for k: int in 3: await process_frame
	_hooks = root.get_node("DevHooks")
	var so: Node = null
	while so == null or so.sites == null or so.sites.sm == null or so.sites.purpose == null or so.w.get("patch") == null or so.sites.sm.prefab(0) == null or not so.sites.sm.prefab(0).is_built:
		await process_frame
		if so == null: so = _find(root)
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"): await process_frame
	await _wall(5.0)
	print("[h2] loaded %d ms" % Time.get_ticks_msec())
	var eye := Camera3D.new()
	eye.far = 6000.0
	eye.fov = float(_arg("h2-fov", "65"))
	so.w.add_child(eye)
	var sm: Object = so.sites.sm
	var hp: Object = so.sites.purpose
	var patch: Node3D = so.w.get("patch")
	var sky: Object = so.w.get("sky_director")
	sky.frozen = true
	sky.eye_fn = func() -> Vector3: return eye.global_position if eye.current else patch.global_position
	var T: Object = so.globe.terrain
	var out: String = _arg("h2-out", "")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var base := Transform3D.IDENTITY
	var tag := "x"
	var lvl := "1"
	var tim := 0.45
	var settle := 1.5
	for step: String in _arg("h2-plan", "").split(";", false):
		var p: PackedStringArray = step.strip_edges().split(" ", false)
		match p[0]:
			"hub":
				var i: int = int(p[1])
				base = (sm.pad_xf(i) as Transform3D).orthonormalized()
				patch.call("place_on_sphere", T.ground(base.origin.normalized()), -base.basis.z)
				tag = "b%d" % i
				if sm.prefab(i) == null: sm.build_hub(i)
				var t0: int = Time.get_ticks_msec()
				while (sm.prefab(i) == null or not sm.prefab(i).is_built or hp.landmark(i).is_empty()) and Time.get_ticks_msec() - t0 < 40000:
					await process_frame
				await _wall(5.0)
				print("[h2] hub %d ready in %d ms, now %d" % [i, Time.get_ticks_msec() - t0, Time.get_ticks_msec()])
			"level":
				sm.set_level(int(tag.substr(1)), int(p[1]))
				lvl = p[1]
				await _wall(3.0)
			"clean":
				sm.prefab(int(tag.substr(1))).set_restoration(float(p[1]))
				lvl += "c"
				await _wall(6.0)
			"wipe":
				var n: int = 0
				for c: int in so.globe.grid.cells_within(base.origin.normalized(), float(p[1])):
					if so.globe.cells.state[c] == 0:
						sm.call("_clear_cell", c)
						n += 1
				print("[h2] wiped %d" % n)
				lvl = "w"
				await _wall(4.0)
			"shader":
				var sh: Shader = load("res://tools/h2_old.gdshader" if p[1] == "old" else "res://planet/sphere/sphere_ground.gdshader")
				so.globe.streamer.material.shader = sh
				lvl = lvl.trim_suffix("_old") + ("_old" if p[1] == "old" else "")
				await _wall(1.0)
			"list":  # every visible drawn thing whose box holds the point in the middle of the picture, or is near the pad
				var seen: Dictionary = {}
				for q: Node in root.find_children("*", "GeometryInstance3D", true, false):
					var gi := q as GeometryInstance3D
					if not gi.is_visible_in_tree(): continue
					var bx: AABB = gi.global_transform * gi.get_aabb()
					if bx.grow(1.0).has_point(base.origin) or bx.get_center().distance_to(base.origin) < 110.0:
						var key: String = str(q.get_path()).rstrip("0123456789@_").right(110)
						seen[key] = int(seen.get(key, 0)) + 1
				for k: String in seen: print("[h2] near %4d %s" % [seen[k], k])
			"lift":
				sky.planet_sky["light"]["fog_lift"] = float(p[1])
				await _wall(0.5)
			"tag":
				lvl = p[1]
			"hide":
				var hid: Array = root.find_children(p[1], "Node3D", true, false)
				for q: Node in hid: (q as Node3D).visible = false
				print("[h2] hid %d of %s" % [hid.size(), p[1]])
			"gpu":
				var vp: RID = root.get_viewport_rid()
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				Engine.max_fps = 0
				root.scaling_3d_scale = 2.0
				paused = true
				await _wall(2.0)
				var res: Dictionary = {"old": [], "new": [], "v1": [], "v2": [], "v3": [], "v4": []}
				for k: int in 24:
					var nm: String = res.keys()[k % 6]
					so.globe.streamer.material.shader = load("res://planet/sphere/sphere_ground.gdshader" if nm == "new" else "res://tools/h2_%s.gdshader" % nm)
					await _wall(0.4)
					var one: Array = []
					var last: int = Time.get_ticks_usec()
					for j: int in 60:
						await process_frame
						var now: int = Time.get_ticks_usec()
						one.append((now - last) / 1000.0)
						last = now
					one.sort()
					res[nm].append(one[30])
				for nm: String in res: print("[h2] frame %s %s medians ms %s" % [tag, nm, str(res[nm])])
				paused = false
				root.scaling_3d_scale = 1.0
			"time":
				tim = float(p[1])
				sky.time_of_day = tim
				sky.spin = sky.call("phase_for", tim, base.origin)
				await _wall(1.0)
			"settle": settle = float(p[1])
			"wait": await _wall(float(p[1]))
			"mid":
				var a: Vector3 = sm.pad_xf(int(p[1])).origin.normalized()
				var b: Vector3 = sm.pad_xf(int(p[2])).origin.normalized()
				var d: Vector3 = a.slerp(b, float(p[3]))
				_base_at(T, d, b, patch)
				base = _frame(T, d, b)
				tag = "m%s%s_%s" % [p[1], p[2], p[3].trim_prefix("0.")]
				await _wall(7.0)
			"open":  # open hub m : dry ground clear of buildings about m metres from the pad
				var h2: Transform3D = (sm.pad_xf(int(p[1])) as Transform3D).orthonormalized()
				var sp2: PhysicsDirectSpaceState3D = eye.get_world_3d().direct_space_state
				var best: Vector3 = Vector3.ZERO
				var best_n: int = 9999
				for yk: int in 36:
					var w2: Vector3 = (-h2.basis.z).rotated(h2.basis.y, deg_to_rad(yk * 10.0))
					var q2: Vector3 = (h2.origin + w2 * float(p[2])).normalized()
					var bad: int = 0
					for c: int in so.globe.grid.cells_within(q2, 60.0):
						if so.globe.cells.state[c] == 5: bad += 1
					for ox: int in 7:
						var g2: Vector3 = T.ground((h2.origin + w2 * (float(p[2]) - 10.0 * ox)).normalized())
						var u2: Vector3 = g2.normalized()
						var rr := PhysicsRayQueryParameters3D.create(g2 + u2 * 60.0, g2 + u2 * 1.5)
						if not sp2.intersect_ray(rr).is_empty(): bad += 6
					if bad < best_n:
						best_n = bad
						best = q2
				_base_at(T, best, h2.origin.normalized(), patch)
				base = _frame(T, best, h2.origin.normalized())
				tag = "p%s_%s" % [p[1], p[2]]
				lvl = "1"
				print("[h2] open %s badness %d" % [tag, best_n])
				await _wall(7.0)
			"off":  # off hub yaw m : a spot m metres from the pad
				var h: Transform3D = (sm.pad_xf(int(p[1])) as Transform3D).orthonormalized()
				var w: Vector3 = (-h.basis.z).rotated(h.basis.y, deg_to_rad(float(p[2])))
				var q: Vector3 = (h.origin + w * float(p[3])).normalized()
				_base_at(T, q, h.origin.normalized(), patch)
				base = _frame(T, q, h.origin.normalized())
				tag = "o%s_%s_%s" % [p[1], p[2], p[3]]
				await _wall(7.0)
			"view":
				var v: PackedStringArray = p[1].split(":")
				var at: Vector3 = base.origin - base.basis.z * float(v[1]) + base.basis.x * float(v[2])
				var g: Vector3 = T.ground(at.normalized())
				var up: Vector3 = g.normalized()
				if float(v[3]) < 6.0:  # stand clear of walls
					var sp: PhysicsDirectSpaceState3D = eye.get_world_3d().direct_space_state
					var r := PhysicsRayQueryParameters3D.create(g + up * 14.0, g - up * 1.0)
					var hit: Dictionary = sp.intersect_ray(r)
					if not hit.is_empty(): print("[h2] %s_%s stands under/in %s at %.1f m" % [tag, v[0], hit.collider, (hit.position - g).dot(up)])
				eye.global_position = g + up * float(v[3])
				var fw: Vector3 = (-base.basis.z).rotated(base.basis.y, deg_to_rad(float(v[4])))
				fw = (fw - up * fw.dot(up)).normalized()
				fw = fw.rotated(fw.cross(up).normalized(), deg_to_rad(float(v[5])))
				eye.look_at(eye.global_position + fw * 20.0, up)
				eye.current = true
				await _wall(settle)
				for l: Node in root.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
				await process_frame
				await RenderingServer.frame_post_draw
				_hooks.call("save_viewport", "%s_%s_L%s_t%02d_%s.png" % [out, tag, lvl, int(tim * 100), v[0]])
	print("[h2] done %d" % Time.get_ticks_msec())
	await _wall(1.0)
	OS.kill(OS.get_process_id())
func _frame(T: Object, d: Vector3, to: Vector3) -> Transform3D:
	var g: Vector3 = T.ground(d)
	var z: Vector3 = -(to - d * to.dot(d)).normalized()
	return Transform3D(Basis(d.cross(z).normalized(), d, z).orthonormalized(), g)
func _base_at(T: Object, d: Vector3, to: Vector3, patch: Node3D) -> void:
	patch.call("place_on_sphere", T.ground(d), (to - d * to.dot(d)).normalized())
