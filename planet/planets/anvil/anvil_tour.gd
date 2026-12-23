extends RefCounted
## [anvil-bases2] Dev: --anvil-tour=DIR (an Anvil globe run, with --hop-skip). Anvil's bases as
## the game builds them on the globe, in one run: flies to each base of --anvil-tour-hubs (site
## numbers, default 10..19), sets it to each stage of --anvil-tour-stages (default 1,5) and saves
##   DIR/<id>_s<stage>_air.png     the flying view (55 m up, 85 m back, the landmark beyond the pad)
##   DIR/<id>_s<stage>_ground.png  from Lumi's height on the pad, looking at the landmark
## Rendered run: add --no-hud. Headless: no pictures; with --anvil-tour-wake=N,N the base's
## landmark is woken the way the player does it (HubWalk's visit: reach, prompt, E, flags) and
## the result printed. A [anvil-tour] line per base; quits when done.
##   --anvil-tour-start=S  wall seconds before the first flight (default 30 after the loader)
##   --anvil-tour-wait=S   wall seconds a base settles before its pictures (default 6)
## Started from AnvilSites.build_async, the first time a site is built with the flag on.

static var _started: bool = false


static func maybe_start(site_root: Node) -> void:
	if _started or not DevHooks.has("anvil-tour") or site_root == null or not site_root.is_inside_tree():
		return
	_started = true
	run(site_root.get_tree())


static func run(tree: SceneTree) -> void:
	var dir: String = DevHooks.get_s("anvil-tour", "")
	var wait: float = DevHooks.get_f("anvil-tour-wait", 6.0)
	var shots: bool = DisplayServer.get_name() != "headless" and dir != ""
	if shots:
		DirAccess.make_dir_recursive_absolute(dir)
	while Loader.active:
		await tree.process_frame
	await DevHooks.wait_wall_for(DevHooks.get_f("anvil-tour-start", 30.0))
	var hp: HubPurpose = null
	for n: Node in tree.root.find_children("*", "", true, false):
		if n is HubPurpose:
			hp = n
			break
	if hp == null:
		print("[anvil-tour] FAIL: no HubPurpose in the scene")
		tree.quit(1)
		return
	var w: Node = hp.so.w
	var sm: SiteManager = hp.sm
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	if not DevHooks.has("rocket-tier"):
		DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	DevHooks.args["hop-skip"] = "1"
	var stages: PackedStringArray = DevHooks.get_s("anvil-tour-stages", "1,5").split(",", false)
	var wake: PackedStringArray = DevHooks.get_s("anvil-tour-wake", "").split(",", false)
	var fails: int = 0
	var cam := Camera3D.new()
	cam.name = "AnvilTourCam"
	cam.far = 4000.0
	cam.fov = 55.0
	w.add_child(cam)
	for s: String in DevHooks.get_s("anvil-tour-hubs", "10,11,12,13,14,15,16,17,18,19").split(",", false):
		var i: int = int(s)
		var e: Dictionary = HubPlan.entry(hp.planet, i)
		var id: String = str(e.get("id", i))
		if s in wake:
			var errs := HubWalk.ErrCount.new()
			OS.add_logger(errs)
			var bad: Array[String] = await HubWalk._visit(hp, e, errs)
			OS.remove_logger(errs)
			fails += 1 if not bad.is_empty() else 0
			print("[anvil-tour] wake %s: %s" % [id, "PASS" if bad.is_empty() else "FAIL " + str(bad)])
		elif not await hp.sites.hop_to(i):
			print("[anvil-tour] %s: hop refused" % id)
			fails += 1
			continue
		var t0: int = Time.get_ticks_msec()
		while (sm.prefab(i) == null or not sm.prefab(i).is_built or hp.landmark(i).is_empty()) and Time.get_ticks_msec() - t0 < 240000:
			await tree.process_frame
		var lm: Dictionary = hp.landmark(i)
		if lm.is_empty():
			print("[anvil-tour] %s: FAIL no landmark after %d s" % [id, (Time.get_ticks_msec() - t0) / 1000])
			fails += 1
			continue
		var pad: Transform3D = sm.sites[i]["transform"]
		var up: Vector3 = pad.basis.y.normalized()
		var core: Vector3 = pad.origin
		var foot: Vector3 = lm["pos"]
		var top: Vector3 = lm["top"]
		var to_lm: Vector3 = (foot - core).slide(up).normalized()
		print("[anvil-tour] %s (site %d): built in %d s, landmark %.1f m from the pad, %.1f m tall" % [id, i,
			(Time.get_ticks_msec() - t0) / 1000, (foot - core).slide(up).length(), (top - foot).dot(up)])
		if not shots:
			continue
		if sky:
			var lt: float = LightTour.local_time_for("noon", sky.sky_frame.transposed() * core) - 0.1
			sky.time_of_day = lt
			sky.spin = sky.phase_for(lt, core)
			sky.frozen = true
			sky.weather_frozen = true
		LightTour._hud(w, false)
		for st: String in stages:
			sm.set_level(i, int(st))
			await DevHooks.wait_wall_for(wait)
			cam.make_current()
			cam.fov = 55.0
			cam.look_at_from_position(core + up * 55.0 - to_lm * 85.0, core + to_lm * 5.0, up)
			for k: int in 4:
				await tree.process_frame
			DevHooks.save_viewport("%s/%s_s%s_air.png" % [dir, id, st])
			cam.fov = 62.0
			cam.look_at_from_position(core + up * 1.9 - to_lm * 9.0, foot.lerp(top, 0.45), up)
			for k: int in 4:
				await tree.process_frame
			DevHooks.save_viewport("%s/%s_s%s_ground.png" % [dir, id, st])
			print("[anvil-tour] %s stage %s: saved, frame draw calls %d, primitives %d" % [id, st,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("[anvil-tour] %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	await tree.create_timer(1.0).timeout
	tree.quit(0 if fails == 0 else 1)
