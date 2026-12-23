extends RefCounted
## Walks Lumi with held keys past those who stand by the road to Garden Row (planet/sites/road_folk.gd):
## `-- --fresh --orbit --no-intro --road-folk=all --road-folk-walk[=/abs/PREFIX]` ([road-folk] lines, exit
## 1 on a failure; a rendered run with --fixed-fps 12 saves every frame as PREFIX_ID_NNNN.png).
## --road-folk=ID or a+b: only those. --road-folk-walk-s=S seconds each (7), --road-folk-walk-settle=S (6).
## The gnome is taken along with E and gets off at Garden Row at the end. Loading the same save again
## with --road-folk-kept checks that all of it was kept and nothing is said twice.

const TAG: String = "[road-folk]"
static var _bad: int = 0


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	_bad += 0 if ok else 1


static func run(folk: Node) -> void:
	var so: SliceOrbit = folk.orbit
	var w: Node = so.w
	var tree := w.get_tree()
	var p := w.get("patch") as Patch
	var ob := w.get("objectives") as Objectives
	if DevHooks.has("road-folk-kept"):
		await _kept(folk, tree)
		return
	YardBuilds.state()["bench"] = true
	GameState.flags["signal_tower"] = maxi(SignalTower.tier(), 1)
	WalkBellford.stage_route()
	WalkTravel._set_story(ob, "hub_fly_2")
	var ids: Array = folk.KIN if DevHooks.get_s("road-folk", "all") == "all" else Array(DevHooks.get_s("road-folk", "").split("+"))
	for id: String in ids:
		var m: float = folk.by_road(folk._where(id)).x
		await _go(folk, p, id, m - 15.0, id == "gnome")
		_check(folk.met(id), "%s was met; %s" % [id, str(folk.st())])
	if "gnome" in ids:
		await _go(folk, p, "home", folk.length - 26.0, false)
		for k: int in 240:  # Lumi was set down here: the town may still be building round him
			if int(folk.st()["gnome"]) == 2:
				break
			await WalkTravel._wait(tree, 0.25)
		if folk.live.has("gnome"):
			folk.orbit.cam.reset_frame(WalkJourney._flat(p, (folk.live["gnome"]["node"] as Node3D).global_position - p.global_position).normalized())
			folk.orbit.cam.snap()
		for k: int in 30:
			await _frame(tree, DevHooks.get_s("road-folk-walk", "1"), "home", 900 + k)
		_check(int(folk.st()["gnome"]) == 2 and folk.live.has("gnome"), "the gnome got off at Garden Row")
	SaveManager.save_game()
	print("%s %s" % [TAG, "PASS" if _bad == 0 else "FAIL"])
	tree.quit(0 if _bad == 0 else 1)


static func _go(folk: Node, p: Patch, id: String, m: float, press: bool) -> void:
	var tree := p.get_tree()
	WalkTravel._stand(folk.orbit, p, folk.terrain.ground(folk.dir_at(m, 0.0)), folk.terrain.ground(folk.dir_at(m + 60.0, 0.0)))
	folk.orbit.cam.reset_frame(folk.ahead(m))
	folk.orbit.cam.snap()
	await WalkTravel._wait(tree, DevHooks.get_f("road-folk-walk-settle", 6.0))
	var pre := DevHooks.get_s("road-folk-walk", "1")
	var t: float = 0.0
	var f: int = 0
	var from_x: float = -1000.0
	var tick: float = 0.0
	while t < DevHooks.get_f("road-folk-walk-s", 7.0):
		var at: Vector2 = folk.by_road(p.global_position)
		var to: Vector3 = folk.terrain.ground(folk.dir_at(at.x + 6.0, 0.0))
		WalkJourney._keys(p, WalkJourney._steer(p, WalkJourney._flat(p, to - p.global_position).normalized(), 1.6, 1))
		tick += tree.root.get_process_delta_time()
		if tick > 0.5:  # held by a piece of trash: hop onto it, as a player does
			WalkTravel._send("jump", at.x - from_x < 0.7)
			from_x = at.x
			tick = 0.0
		if press and folk.live.has(id) and at.x > float(folk.live[id]["m"]) - 1.5:
			press = false
			var n: Node3D = folk.live[id]["node"]
			var hold: Vector3 = p.global_position
			WalkJourney._release()
			while p.global_position.distance_to(n.global_position) > 2.4 and t < 9.0:  # over to him
				WalkJourney._keys(p, WalkJourney._flat(p, n.global_position - p.global_position).normalized())
				t += tree.root.get_process_delta_time()
				f = await _frame(tree, pre, id, f)
			WalkJourney._release()
			var said := str(folk.orbit.w.interact_prompt(p))
			_check(said == TranslationServer.translate(str(folk.def("gnome")["prompt"])), "by the gnome the prompt says '%s'" % said)
			for k: int in 8:
				f = await _frame(tree, pre, id, f)
			await WalkTravel._tap(tree, "interact")
			_check(int(folk.st()["gnome"]) == 1, "E takes the gnome along (%.1f m off the road)" % hold.distance_to(p.global_position))
			t = maxf(t, DevHooks.get_f("road-folk-walk-s", 7.0) - 2.5)
		t += tree.root.get_process_delta_time()
		f = await _frame(tree, pre, id, f)
	WalkJourney._release()
	WalkTravel._send("jump", false)
	print("%s   %s: %d frames, Lumi from %.1f to %s" % [TAG, id, f, m, str(folk.by_road(p.global_position))])


static func _frame(tree: SceneTree, pre: String, id: String, f: int) -> int:
	if pre.begins_with("/"):
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%s_%04d.png" % [pre, id, f])
	else:
		await tree.process_frame
	return f + 1


static func _kept(folk: Node, tree: SceneTree) -> void:
	var s: Dictionary = folk.st()
	_check((s["met"] as Array).size() == folk.KIN.size(), "after a load all are met: %s" % str(s))
	_check(int(s["gnome"]) == 2 and absf(float(s["trolley"][1])) > 5.0 and float(s["robot"]) > 0.0, "the gnome is home, the trolley and the robot moved")
	var p := folk.orbit.w.get("patch") as Patch
	for id: String in folk.KIN:
		if id == "gnome":
			continue
		await _go(folk, p, id, folk.by_road(folk._where(id)).x - 15.0, false)
		_check(folk.line.is_empty() and folk.live.has(id), "%s is there and has nothing to say" % id)
	await _go(folk, p, "gnome", folk.length - 26.0, false)
	_check(folk.live.has("gnome"), "the gnome stands at Garden Row")
	tree.quit(0 if _bad == 0 else 1)
