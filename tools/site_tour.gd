extends SceneTree
## Dev tool: every base of a planet in the real game, one rendered run: its landmark up close and the
## whole base from above. For judging how the places look next to each other.
##   flock -o /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 960x540 -s tools/site_tour.gd -- \
##     --fresh --quality=2 --orbit --no-intro --no-hud --open-planets --planet-start=ochre --orbit-planet=ochre --tour-out=/tmp/tour/ochre
##   --tour-sites=1,4     site indices (default all)
##   --tour-level=1       base level while photographed (1 broken, 2 repaired, 5 restored)
##   --tour-views=NAME:BACK:YAW:UP;...   camera BACK m from the landmark, turned YAW degrees from the pad's side, UP m high
##   --tour-settle=S      wall seconds before each frame (default 4)
## No game class names in this file: a -s script compiles before the autoloads exist.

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
		if r:
			return r
	return null


func _wall(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _run() -> void:
	for k: int in 3:
		await process_frame
	_hooks = root.get_node("DevHooks")
	var so: Node = null
	while so == null or so.sites == null or so.sites.sm == null or so.sites.purpose == null or so.w.get("patch") == null or so.sites.sm.prefab(0) == null or not so.sites.sm.prefab(0).is_built:
		await process_frame
		if so == null:
			so = _find(root)
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"):
		await process_frame
	await _wall(6.0)
	var eye := Camera3D.new()  # a free camera: the play camera is pushed in by walls behind it
	eye.far = 6000.0
	eye.fov = 55.0
	so.w.add_child(eye)
	var sm: Object = so.sites.sm
	var hp: Object = so.sites.purpose
	var patch: Node3D = so.w.get("patch") as Node3D
	var reach: Script = load("res://planet/sites/target_reach.gd")
	var out: String = _arg("tour-out", "screenshots/tour/a")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var ids: PackedStringArray = _arg("tour-sites", "").split(",", false)
	if ids.is_empty():
		for i: int in sm.sites.size():
			ids.append(str(i))
	for id: String in ids:
		var i: int = int(id)
		var pad: Vector3 = sm.pad_xf(i).origin
		patch.call("place_on_sphere", so.globe.terrain.ground(pad.normalized()), Vector3.FORWARD)
		if sm.prefab(i) == null:
			sm.build_hub(i)
		var t0: int = Time.get_ticks_msec()
		while (sm.prefab(i) == null or not sm.prefab(i).is_built or hp.landmark(i).is_empty()) and Time.get_ticks_msec() - t0 < 60000:
			await process_frame
		sm.set_level(i, int(_arg("tour-level", "1")))
		var lmd: Dictionary = hp.landmark(i)
		var lp: Vector3 = lmd["pos"] if not lmd.is_empty() else pad
		var up: Vector3 = lp.normalized()
		var away: Vector3 = pad - lp
		away = (away - up * away.dot(up)).normalized()
		if away.length() < 0.5:
			away = up.cross(Vector3.UP).normalized()
		if hp.get("_layer") != null:
			(hp.get("_layer") as CanvasLayer).visible = false
		if so.w.get("sky_director"):
			so.w.get("sky_director").frozen = true
		var tall: float = clampf((lmd["top"] as Vector3).length() - lp.length(), 4.0, 40.0) if not lmd.is_empty() else 8.0
		var stand: Vector3 = so.globe.terrain.ground((lp + away * 9.0).normalized())
		stand = so.globe.terrain.ground((reach.call("beacon_point", so.w, stand) as Vector3).normalized())
		patch.call("place_on_sphere", stand, -away)
		var sky: Object = so.w.get("sky_director")
		if sky:
			sky.time_of_day = 0.42
			sky.spin = sky.call("phase_for", 0.42, stand)
		for vw: String in _arg("tour-views", "near:18:20:3;wide:52:-30:26;side:20:110:5").split(";", false):
			var v: PackedStringArray = vw.split(":")
			var back: float = float(v[1]) + (tall * 0.7 if v[0] != "wide" else 0.0)
			var from: Vector3 = so.globe.terrain.ground((lp + away.rotated(up, deg_to_rad(float(v[2]))) * back).normalized())
			eye.global_position = from + from.normalized() * float(v[3])
			eye.look_at(lp + up * (tall * 0.42 if v[0] != "wide" else 2.0), up)
			eye.current = true
			await _wall(float(_arg("tour-settle", "4")))
			for l: Node in root.find_children("*", "CanvasLayer", true, false):
				(l as CanvasLayer).visible = false
			await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				_hooks.call("save_viewport", "%s_%02d_%s.png" % [out, i, v[0]])
			print("[tour] %d %s: %.0f m tall, %.0f m from the pad" % [i, v[0], tall, lp.distance_to(pad)])
	print("[tour] done")
	quit(0)
	await _wall(3.0)
	OS.kill(OS.get_process_id())
