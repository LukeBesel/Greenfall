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
