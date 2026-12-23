extends RefCounted
## [anvil-bases2] Dev: --anvil-tour=DIR (an Anvil globe run, with --hop-skip). Anvil's bases as
## the game builds them on the globe, in one run: flies to each base of --anvil-tour-hubs (site
## numbers, default 10..19), sets it to each stage of --anvil-tour-stages (default 1,5) and saves
##   DIR/<id>_s<stage>_air.png     the flying view (55 m up, 85 m back, the landmark beyond the pad)
##   DIR/<id>_s<stage>_ground.png  from Lumi's height on the pad, looking at the landmark
## Rendered run: add --no-hud. Headless: no pictures; with --anvil-tour-wake=N,N the base's
## landmark is woken the way the player does it (the spot can be reached, the chain done, the
## price given, Lumi by the spot sees the prompt, E wakes it: HubWalk's checks, which itself only
## knows Verdance's town landmarks) and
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
		if not await hp.sites.hop_to(i):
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
		var core: Vector3 = pad * sm.prefab(i).yard_frame.origin  # [anvil-old] the yard's middle: three bases keep it off the site's
		var foot: Vector3 = lm["pos"]
		var top: Vector3 = lm["top"]
		var to_lm: Vector3 = (foot - core).slide(up).normalized()
		print("[anvil-tour] %s (site %d): built in %d s, landmark %.1f m from the pad, %.1f m tall" % [id, i,
			(Time.get_ticks_msec() - t0) / 1000, (foot - core).slide(up).length(), (top - foot).dot(up)])
		if s in wake:
			var bad: Array[String] = await _wake(hp, i, lm)
			fails += 1 if not bad.is_empty() else 0
			print("[anvil-tour] wake %s: %s" % [id, "PASS (the %s woke by E at its spot)" % HubPlan.landmark_name(hp.planet, i) if bad.is_empty() else "FAIL " + str(bad)])
		if not shots:
			await DevHooks.wait_wall_for(wait)  # the yard's own checks (--faryard-reach) run a few seconds after landing
			continue
		if sky:
			var lt: float = DevHooks.tool("light_tour").local_time_for("noon", sky.sky_frame.transposed() * core) - 0.1
			sky.time_of_day = lt
			sky.spin = sky.phase_for(lt, core)
			sky.frozen = true
			sky.weather_frozen = true
		DevHooks.tool("light_tour")._hud(w, false)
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


## Wakes base i's landmark as the player does. Returns what failed ([] when all is well).
static func _wake(hp: HubPurpose, i: int, lm: Dictionary) -> Array[String]:
	var tree: SceneTree = hp.get_tree()
	var bad: Array[String] = []
	for k: int in 4:
		await tree.physics_frame
	var foot: Vector3 = lm["pos"]
	var tr_: TargetReach = TargetReach.for_world(hp.so.w, true)
	var why: String = tr_.reach(foot) if tr_ else "no TargetReach"
	var open_at: Vector3 = tr_.open_spot(foot) if tr_ else foot
	var open_d: float = HubWalk._ground_d(open_at, foot)
	if why != "" and (not (tr_ and tr_.escapes(open_at.normalized())) or open_d < 0.01):
		bad.append("reach: landmark spot cut off (%s), no open ground near it" % why)
	if open_d > HubPurpose.LANDMARK_REACH_M - 1.0:
		bad.append("reach: nearest open ground %.1f m from the spot, prompt radius %.0f m" % [open_d, HubPurpose.LANDMARK_REACH_M])
	hp._refresh()
	var asleep: String = hp.landmark_prompt()
	HubWalk._fill_chain(hp, i)
	GameState.add_all(HubPlan.wake_cost(hp.planet))
	hp._refresh()
	if not hp.can_wake(i):
		bad.append("chain: still on step '%s' after the chain was filled" % str(hp.current_step(i).get("do", "")))
	var patch: Node3D = hp.so.w.get("patch")
	var ia: Variant = hp.so.w.get("interactables")
	patch.global_position = open_at + open_at.normalized() * 0.3
	for k: int in 3:
		await tree.physics_frame
	await tree.process_frame
	var seen: String = (ia as Interactables).prompt(patch.global_position) if ia is Interactables else ""
	var want: String = hp.landmark_prompt()
	if seen != want or not want.begins_with("E"):
		bad.append("prompt: Lumi by the spot sees '%s', the landmark says '%s'" % [seen, want])
	var used: bool = (ia as Interactables).try_use(patch.global_position) if ia is Interactables and seen == want else false
	if not used or not HubPlan.woken(i):
		bad.append("wake: E by the spot did not wake it (used %s)" % used)
	print("[anvil-tour] wake site %d: spot %s, open ground %.1f m off; asleep prompt '%s'; prompt '%s'; woken %s, level %d" % [i,
		"free" if why == "" else why, open_d, asleep, seen, HubPlan.woken(i), hp.sm.levels[i]])
	return bad
