extends SceneTree
## Dev tool: every base of a planet in the real game, one rendered run: its landmark up close and the
## whole base from above. For judging how the places look next to each other.
##   flock -o /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 960x540 -s tools/site_tour.gd -- \
##     --fresh --quality=2 --orbit --no-intro --no-hud --open-planets --planet-start=ochre --orbit-planet=ochre --tour-out=/tmp/tour/ochre
##   --tour-sites=1,4     site indices (default all)
##   --tour-level=1       base level while photographed (1 broken, 2 repaired, 5 restored)
##   --tour-views=NAME:BACK:YAW:UP;...   camera BACK m from the landmark, turned YAW degrees from the pad's side, UP m high
##                        A view that would stand in or behind a wall turns to the nearest free side. A NAME starting
##                        with "eye" stands on the pad instead, BACK m off its middle, and looks out towards YAW
##   --tour-cars          instead: the street of the first site with the most parked cars, and what they cost to draw
##   --tour-ways="0>9:110;4@200:6"   instead: the land between the places, at eye level. A>B:STEP stops every STEP metres
##                        on the straight way between two pads, SITE@M:N stops at N places M metres round one pad. Each
##                        stop looks ahead, right, back and left (--tour-look=ahead,left for fewer)
##   --tour-clean=RINGS   cleans the ground RINGS hexes round each stop first, and lets it grow back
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
	if _hooks.call("has", "tour-cars"):
		await _cars(so, sm, patch, eye, out)
		quit(0)
		return
	if _hooks.call("has", "tour-ways"):
		await _ways(so, sm, hp, patch, eye, out)
		quit(0)
		await _wall(3.0)
		OS.kill(OS.get_process_id())
		return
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
		if id == ids[0]:  # the first town after the start is still putting up its walls
			await _wall(25.0)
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
			if v[0].begins_with("eye"):
				var out_way: Vector3 = (-away).rotated(up, deg_to_rad(float(v[2])))
				var stood: Vector3 = so.globe.terrain.ground((pad + out_way * float(v[1])).normalized())
				eye.global_position = stood + stood.normalized() * float(v[3])
				eye.look_at(eye.global_position + out_way * 20.0 + up * 1.5, up)
			else:
				var aim: Vector3 = lp + up * (tall * 0.42 if v[0] != "wide" else 2.0)
				for turn: float in [0.0, 20.0, -20.0, 40.0, -40.0, 65.0, -65.0, 90.0, -90.0, 130.0, -130.0, 180.0]:
					var from: Vector3 = so.globe.terrain.ground((lp + away.rotated(up, deg_to_rad(float(v[2]) + turn)) * back).normalized())
					eye.global_position = from + from.normalized() * float(v[3])
					if _free(eye, aim):
						if turn != 0.0:
							print("[tour] %d %s: turned %.0f degrees, a wall was in the way" % [i, v[0], turn])
						break
				eye.look_at(aim, up)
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


## The land between the places, from Lumi's height.
func _ways(so: Node, sm: Object, hp: Object, patch: Node3D, eye: Camera3D, out: String) -> void:
	var r: float = so.globe.terrain.R
	var stops: Array = []  # [name, direction from the globe's middle, way ahead]
	for part: String in _arg("tour-ways", "").split(";", false):
		var p: PackedStringArray = part.split(":")
		if ">" in p[0]:
			var ends: PackedStringArray = p[0].split(">")
			var a: Vector3 = (sm.pad_xf(int(ends[0])).origin as Vector3).normalized()
			var b: Vector3 = (sm.pad_xf(int(ends[1])).origin as Vector3).normalized()
			var way: float = a.angle_to(b) * r
			var step: float = float(p[1])
			for k: int in range(1, int(way / step) + 1):
				var d: Vector3 = a.slerp(b, k * step / way).normalized()
				stops.append(["%s-%s_%04d" % [ends[0], ends[1], int(k * step)], d, (b - d * b.dot(d)).normalized()])
		else:
			var ring: PackedStringArray = p[0].split("@")
			var pad: Vector3 = (sm.pad_xf(int(ring[0])).origin as Vector3).normalized()
			var north: Vector3 = pad.cross(Vector3.RIGHT).normalized()
			for k: int in int(p[1]):
				var out_way: Vector3 = north.rotated(pad, TAU * k / float(p[1]))
				var d: Vector3 = (pad + out_way * tan(float(ring[1]) / r)).normalized()
				stops.append(["%s@%s_%d" % [ring[0], ring[1], k], d, (out_way - d * out_way.dot(d)).normalized()])
	var only: PackedStringArray = _arg("tour-stops", "").split(",", false)
	var looks: PackedStringArray = _arg("tour-look", "ahead,right,back,left").split(",", false)
	var turns: Dictionary = {"ahead": 0.0, "right": -90.0, "back": 180.0, "left": 90.0}
	var sky: Object = so.w.get("sky_director")
	if hp.get("_layer") != null:
		(hp.get("_layer") as CanvasLayer).visible = false
	var first: bool = true
	for st: Array in stops:
		if not only.is_empty() and not st[0] in only:
			continue
		var up: Vector3 = st[1]
		var at: Vector3 = so.globe.terrain.ground(up)
		patch.call("place_on_sphere", at, st[2])
		if sky:
			sky.frozen = true
			sky.weather_frozen = true
			sky.time_of_day = 0.42
			sky.spin = sky.call("phase_for", 0.42, at)
		if _hooks.call("has", "tour-clean"):
			var dev: Script = load("res://planet/sites/life_dev.gd")
			dev.call("clean_cells", so, so.globe.grid.cells_around(so.globe.cell_at(at), int(_arg("tour-clean", "8"))), 5)
		eye.global_position = at + up * 1.7
		eye.look_at(eye.global_position + (st[2] as Vector3) * 20.0, up)
		eye.current = true
		await _settle(so, sm, hp, at, 25.0 if first else 0.0)
		first = false
		patch.visible = false
		for look: String in looks:
			var to: Vector3 = (st[2] as Vector3).rotated(up, deg_to_rad(turns[look]))
			eye.look_at(eye.global_position + to * 20.0 + up * 0.6, up)
			await _wall(float(_arg("tour-settle", "4")))
			while load("res://tools/light_tour.gd").call("_skip_films", root):  # cleaning ground starts some
				await _wall(1.0)
			eye.current = true
			for l: Node in root.find_children("*", "CanvasLayer", true, false):
				(l as CanvasLayer).visible = false
			await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				_hooks.call("save_viewport", "%s_%s_%s.png" % [out, st[0], look])
		print("[tour] %s" % st[0])
	print("[tour] done")


## Waits until the places near a stop, the land between them and the junk on it all stand.
func _settle(so: Node, sm: Object, hp: Object, at: Vector3, extra: float) -> void:
	var t0: int = Time.get_ticks_msec()
	for i: int in sm.sites.size():
		if (sm.pad_xf(i).origin as Vector3).distance_to(at) > 900.0:
			continue
		if sm.prefab(i) == null:
			sm.build_hub(i)
		while (sm.prefab(i) == null or not sm.prefab(i).is_built or hp.landmark(i).is_empty()) and Time.get_ticks_msec() - t0 < 90000:
			await process_frame
	var land: Object = so.sites.get("hinterland")
	while land != null and not land.call("is_settled") and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	for k: int in int(_arg("tour-frames", "45")):
		await process_frame
	await _wall(float(_arg("tour-arrive", "8")) + extra)


## Nothing around the camera, and nothing close in front of it towards what it looks at.
func _free(eye: Camera3D, aim: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = eye.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = eye.global_position
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position, eye.global_position.lerp(aim, 0.6))
	ray.hit_back_faces = true
	return space.intersect_ray(ray).is_empty()


## Looks along the row with the most parked cars, and prints the frame's triangles and draw calls
## with the cars and without them.
func _cars(so: Node, sm: Object, patch: Node3D, eye: Camera3D, out: String) -> void:
	var site: int = int(_arg("tour-sites", "0"))
	if sm.prefab(site) == null:
		sm.build_hub(site)
	var street: Node3D = null
	while street == null or (street.get("_parking").cars as Array).is_empty() or street.get_node_or_null("Wheels") == null:
		await process_frame
		street = null
		for n: Node in root.find_children("*", "Node3D", true, false):
			if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("/street_furniture.gd"):
				if street == null or sm.pad_xf(site).origin.distance_to((n as Node3D).global_position) < sm.pad_xf(site).origin.distance_to(street.global_position):
					street = n
	var cars: Array = street.get("_parking").cars
	var best: int = -1
	var from := Vector3.ZERO
	var dir := Vector3.ZERO
	for c: Dictionary in cars:
		var at: Vector3 = (c.upright as Transform3D).origin
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var n: int = 0
			for o: Dictionary in cars:
				var to: Vector3 = (o.upright as Transform3D).origin - at
				if to.length() < 90.0 and to.normalized().dot(d) > 0.85:
					n += 1
			if n > best:
				best = n
				from = at - d * 7.0 + Vector3.UP * 3.6
				dir = d
	var spot: Transform3D = street.global_transform
	patch.call("place_on_sphere", so.globe.terrain.ground((spot * from).normalized()), spot.basis * dir)
	eye.global_position = spot * from
	eye.look_at(spot * (from + dir * 20.0 - Vector3.UP * 3.0), spot.basis.y)
	eye.current = true
	await _wall(float(_arg("tour-settle", "4")) + 6.0)
	for l: Node in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	var views: Array[Node] = []
	for nm: String in ["Saloons", "Hatches", "Vans", "Wheels", "Brakes", "SaloonsFar", "HatchesFar", "VansFar", "WheelsFar", "BrakesFar"]:
		var v: Node = street.get_node_or_null(nm)
		if v:
			views.append(v)
			var mm: MultiMesh = (v as MultiMeshInstance3D).multimesh
			var t: int = (mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			print("[cars] %s: %d drawn, %d triangles each" % [nm, mm.visible_instance_count, t])
	print("[cars] site %d: %d cars, %d in view within 90 m" % [site, cars.size(), best])
	# On, off, on again: the rest of the town keeps moving, so the two "on" frames show the noise.
	for on: bool in [true, false, true]:
		for v: Node in views:
			(v as Node3D).visible = on
		for k: int in 4:
			await RenderingServer.frame_post_draw
		print("[cars] frame %s cars: %d triangles, %d draw calls" % ["with" if on else "without",
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	_hooks.call("save_viewport", "%s_cars.png" % out)
	await _wall(1.0)
	print("[tour] done")
	OS.kill(OS.get_process_id())
