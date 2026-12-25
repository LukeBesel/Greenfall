class_name BaseTour
extends RefCounted
## Dev: --base-tour=PREFIX (a rendered run, add --hop-skip): visits every base on the planet in one
## run and saves what each looks like, so the bases can be judged side by side.
## Per base i: PREFIX_b<i>_play.png (Lumi on the pad, play camera, looking at the town),
## PREFIX_b<i>_back.png (the other way), PREFIX_b<i>_air.png (oblique, 150 m out and 170 m up),
## PREFIX_b<i>_high.png (the land round it from 420 m), and with --base-tour-restored also
## PREFIX_b<i>_air5.png (the same oblique view with the base woken to level 5).
##   --base-tour-hubs=0,9,7   which bases (SiteManager index; default all)
##   --base-tour-views=play,air   only these views
##   --base-tour-wait=S       wall seconds before the first base (default 115: the loader fades)
## --base-tour-arrive: the arrival instead, as the player gets it: a real rocket hop to each base
## in the list (the last one may be home: hop away first), and the play camera exactly as HubHop
## leaves it at touchdown. PREFIX_b<i>_arrive.png 1.2 s after touchdown (the town's title up) and
## PREFIX_b<i>_arrive_clean.png a few seconds on (the same view, the title gone, the junk streamed
## in). A `[base-tour] arrive` line per base: Lumi's heading, the landmark's and the showpiece's
## bearings from the camera (deg, + right) and whether each is inside the frame.
## --base-tour-seats instead (headless is fine, with --bird-seats): no pictures; at each base the animals look for
## places to sit from the pad and from 60 m to each side, at base levels 1, 3 and 5 (for tools/bird_seats.py).
##   --base-tour-time=T   the local time of day at each base as it lands (0..1, the sun held there),
##                        so the bases are compared in the same light (default: the globe's clock)

const AIR: Array = [Vector3(0, 170, 150), 0.0]
const HIGH: Array = [Vector3(0, 420, 300), 0.0]


static func run(os: OrbitSites) -> void:
	var pre: String = DevHooks.get_s("base-tour", "screenshots/bases/t")
	var sm: SiteManager = os.sm
	var so: SliceOrbit = os.so
	var tree: SceneTree = os.get_tree()
	await DevHooks.wait_wall(DevHooks.get_f("base-tour-wait", 115.0))
	var hubs: Array[int] = []
	var hs: String = DevHooks.get_s("base-tour-hubs", "")
	if hs == "":
		for i: int in sm.sites.size():
			hubs.append(i)
	else:
		for s: String in hs.split(",", false):
			hubs.append(int(s))
	if DevHooks.has("base-tour-arrive"):
		await _arrive_tour(os, pre, hubs)
		print("[base-tour] done")
		tree.quit()
		return
	var views: PackedStringArray = DevHooks.get_s("base-tour-views", "play,back,air,high").split(",", false)
	var cam := Camera3D.new()
	cam.name = "BaseTourCam"
	cam.far = 6000.0
	cam.fov = 55.0
	so.w.add_child(cam)
	for i: int in hubs:
		if i != (sm.nearest if sm.nearest >= 0 else 0):
			var ok: bool = await os.hop_to(i)
			if not ok:
				print("[base-tour] base %d: hop refused" % i)
				continue
		var t0: int = Time.get_ticks_msec()
		while sm.prefab(i) == null or not sm.prefab(i).is_built:
			await tree.process_frame
			if Time.get_ticks_msec() - t0 > 240000:
				break
		await DevHooks.wait_wall_for(6.0)
		var entry: Dictionary = HubPlan.entry("verdance", i)
		var vs: VerdanceSite = _site_of(sm.prefab(i))
		print("[base-tour] base %d %s: town %s, built in %d ms" % [i, str(entry.get("name", "?")), vs.kind if vs else "?", Time.get_ticks_msec() - t0])
		var pad: Transform3D = sm.pad_xf(i)
		var p: Patch = so.w.get("patch") as Patch
		if DevHooks.has("base-tour-seats"):
			await _seats(os, i, p, pad)
			continue
		var to_town: Vector3 = _town_dir(pad, vs)
		if "play" in views:
			_stand(os, p, pad.origin + to_town * -6.0, pad.origin + to_town * 40.0)
			await _shot(tree, "%s_b%d_play.png" % [pre, i])
		if "back" in views:
			_stand(os, p, pad.origin + to_town * 6.0, pad.origin - to_town * 40.0)
			await _shot(tree, "%s_b%d_back.png" % [pre, i])
		for v: Array in [["air", AIR], ["high", HIGH]]:
			if not v[0] in views:
				continue
			_aim(cam, pad, (v[1] as Array)[0])
			cam.make_current()
			await _shot(tree, "%s_b%d_%s.png" % [pre, i, v[0]])
		if DevHooks.has("base-tour-restored"):
			sm.set_level(i, 5)
			await DevHooks.wait_wall_for(10.0)
			_aim(cam, pad, AIR[0])
			cam.make_current()
			await _shot(tree, "%s_b%d_air5.png" % [pre, i])
		if so.cam:
			so.cam.camera.make_current()
	print("[base-tour] done")
	tree.quit()


static func _seats(os: OrbitSites, i: int, p: Patch, pad: Transform3D) -> void:
	var fauna: Fauna = os.so.w.get("fauna") as Fauna
	if fauna == null or p == null:
		return
	for nm: String in FloraKit.meshes():
		if nm.begins_with("tree_"):
			FaunaSpace.boughs(FloraKit.mesh(nm))
	for lv: int in [1, 3, 5]:
		os.sm.set_level(i, lv)
		await DevHooks.wait_wall_for(6.0)
		for off: Vector3 in [Vector3.ZERO, Vector3(60, 0, 0), Vector3(-60, 0, 0), Vector3(0, 0, 60), Vector3(0, 0, -60)]:
			var at: Vector3 = pad * off
			_stand(os, p, at, at - pad.basis.z)
			await DevHooks.wait_wall_for(1.0)
			var sp := FaunaSpace.new()
			sp.frame = fauna.global_transform.affine_inverse()
			sp.ground_at = fauna._ground_y
			sp.reach = 90.0
			var c: Vector3 = sp.frame * p.global_position
			sp.center = Vector2(c.x, c.z)
			sp.scan(os.so.w, [fauna, p])
	print("[base-tour] base %d: seats read" % i)


static func _site_of(p: SitePrefab) -> VerdanceSite:
	if p == null:
		return null
	var st: Array[Node] = [p]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is VerdanceSite:
			return n
		st.append_array(n.get_children())
	return null


## Unit vector along the ground from the pad towards the town's thickest side (the landmark if any).
static func _town_dir(pad: Transform3D, vs: VerdanceSite) -> Vector3:
	var up: Vector3 = pad.origin.normalized()
	var d: Vector3 = -pad.basis.z
	var lm: Node3D = _find_landmark(vs)
	if lm:
		d = lm.global_position - pad.origin
	d = (d - up * d.dot(up))
	return d.normalized() if d.length() > 0.01 else (-pad.basis.z)


static func _find_landmark(vs: VerdanceSite) -> Node3D:
	if vs == null:
		return null
	var st: Array[Node] = [vs]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is HubLandmarkNode:
			return n
		st.append_array(n.get_children())
	return null


static func _aim(cam: Camera3D, pad: Transform3D, off: Vector3) -> void:
	var at: Vector3 = pad * off
	cam.global_position = at
	cam.look_at(pad.origin, pad.origin.normalized())


static func _stand(os: OrbitSites, p: Patch, at: Vector3, look: Vector3) -> void:
	if p == null:
		return
	var g: Vector3 = os.so.globe.terrain.ground(at.normalized())
	var up: Vector3 = g.normalized()
	var fwd: Vector3 = look - g
	fwd = (fwd - up * fwd.dot(up)).normalized()
	p.place_on_sphere(g, fwd)
	var cam: Node = p.sphere_cam
	if cam and cam.has_method("reset_frame"):
		cam.call("reset_frame", fwd)
	if os.so.cam:
		os.so.cam.camera.make_current()


static func _shot(tree: SceneTree, path: String) -> void:
	await DevHooks.wait_wall_for(4.0)
	for k: int in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(path)


## --base-tour-arrive: hop to each base and save the touchdown frame (see the header).
static func _arrive_tour(os: OrbitSites, pre: String, hubs: Array[int]) -> void:
	var sm: SiteManager = os.sm
	var so: SliceOrbit = os.so
	var tree: SceneTree = os.get_tree()
	for i: int in hubs:
		if i == (sm.nearest if sm.nearest >= 0 else 0):
			print("[base-tour] base %d: Lumi is here already (no hop, no arrival)" % i)
			continue
		var ok: bool = await os.hop_to(i)
		if not ok:
			print("[base-tour] base %d: hop refused" % i)
			continue
		if DevHooks.has("base-tour-time"):
			_local_time(so, DevHooks.get_f("base-tour-time", 0.42))
		var t0: int = Time.get_ticks_msec()
		var gt0: float = 0.0
		while gt0 < 1.2 and Time.get_ticks_msec() - t0 < 20000:  # game seconds: the title fades in
			await tree.process_frame
			gt0 += tree.root.get_process_delta_time()
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_b%d_arrive.png" % [pre, i])
		_arrive_report(os, i)
		await DevHooks.wait_wall_for(DevHooks.get_f("base-tour-arrive-wait", 14.0))
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_b%d_arrive_clean.png" % [pre, i])


## Holds the sun at local time t over Lumi (as HubPurpose's landmark shots do).
static func _local_time(so: SliceOrbit, t: float) -> void:
	var sky: Variant = so.w.get("sky_director")
	var p: Node3D = so.w.get("patch") as Node3D
	if sky is SkyDirector and p:
		(sky as SkyDirector).time_of_day = t
		(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(t, p.global_position)
		(sky as SkyDirector).frozen = true


## Where the landmark and the base's showpiece sit in the arrival frame.
static func _arrive_report(os: OrbitSites, i: int) -> void:
	var cam: Camera3D = os.so.cam.camera if os.so.cam else null
	var p: Node3D = os.so.w.get("patch") as Node3D
	if cam == null or p == null:
		return
	var entry: Dictionary = HubPlan.entry("verdance", i)
	var parts: Array[String] = []
	var lm: Dictionary = os.purpose.landmark(i) if os.purpose else {}
	var pts: Array = []
	if not lm.is_empty():
		pts.append(["landmark", lm["pos"]])
	var c: BaseCharacter = BaseCharacter.of_prefab(os.sm.prefab(i))
	if c and c.has_method("showpiece_world"):
		var sp: Variant = c.call("showpiece_world")
		if sp is Vector3:
			pts.append(["showpiece", sp])
	pts.append(["rocket", os.sm.pad_xf(i).origin])
	for pt: Array in pts:
		var w: Vector3 = pt[1]
		var on: bool = not cam.is_position_behind(w) and Rect2(Vector2.ZERO, cam.get_viewport().get_visible_rect().size).has_point(cam.unproject_position(w))
		var v: Vector3 = cam.global_basis.inverse() * (w - cam.global_position)
		parts.append("%s %.0f deg %s (%.0f m)" % [pt[0], rad_to_deg(atan2(v.x, -v.z)), "in" if on else "OUT", w.distance_to(p.global_position)])
	print("[base-tour] arrive base %d %s: %s" % [i, str(entry.get("name", "?")), ", ".join(parts)])
