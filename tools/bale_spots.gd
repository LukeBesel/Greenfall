class_name BaleSpots
extends RefCounted
## [v15qa] A bale lying where Lumi stands to use a station must still be a bale he can pick up.
## (Robots track, 9 Dec: a bale within the workbench's E reach that E cannot pick up.)
## --bale-spots[=N] (headless, `-- --fresh --orbit --no-intro --hop-skip --bale-spots`): on the
## first N bases (default 3; the far ones by the rocket's own hop) Lumi is stood at the E spot of
## every thing he can use there (workbench, bin, scale, Bot Bay, Locker, rocket, tower, build
## spots, landmark: the Interactables registry), a bale is put down beside him within his reach,
## and the E key is pressed for real. Flagged: the bale is in reach and E does not pick it up
## (what the prompt said and what E did instead are printed). A bale the station itself takes
## (the scale sells it) is noted, not flagged.
## Prints [bale-spot] lines, exit 1 if any spot is flagged.

const TAG: String = "[bale-spot]"


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	# A fixed-rate headless walk can cover every home station while the
	# loader still owns input. Wait for the playable slice before placing
	# Lumi, the station anchors or any test cargo.
	await Loader.wait_done()
	await tree.create_timer(1.0).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.stage_bin(w)
	var hubs: int = int(DevHooks.get_f("bale-spots", 3.0))
	for id: String in YardBuilds.IDS:  # the whole home yard stands: every machine a player gets there
		if not YardBuilds.built(id):
			YardBuilds.mark_built(id)
			YardBuilds.events.built.emit(id)
	await tree.create_timer(2.0).timeout
	var flagged: Array[String] = []
	var tried: int = 0
	for i: int in hubs:
		if i > 0:
			var ok: bool = await so.sites.hop_to(i)
			await tree.create_timer(3.0).timeout
			if not ok:
				print("%s hub %d: the hop was refused, not checked" % [TAG, i])
				continue
		var r: Array = await _hub(so, i)
		tried += int(r[0])
		flagged.append_array(r[1])
	print("%s %d spots on %d bases, %d where a bale in reach cannot be picked up" % [TAG, tried, hubs, flagged.size()])
	for f: String in flagged:
		print("%s FLAG %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if flagged.is_empty() and tried > 0 else "FAIL"])
	SaveManager.finish_write()
	tree.unload_current_scene()
	for frame: int in 3:
		await tree.process_frame
	tree.quit(0 if flagged.is_empty() and tried > 0 else 1)


static func _hub(so: SliceOrbit, hub: int) -> Array:
	var tree: SceneTree = so.w.get_tree()
	var w: Node = so.w
	var p: Patch = w.get("patch") as Patch
	var ia: Interactables = w.get("interactables") as Interactables
	var pad: Vector3 = so.globe.site_manager.pad_xf(hub).origin
	var reach: TargetReach = TargetReach.for_world(w, true, p)
	var flagged: Array[String] = []
	var tried: int = 0
	var seen: Array = []
	var entries: Array = ia._items.duplicate()
	# The workbench is not in the registry (the slice asks near_bench): its own entry here.
	if w.has_method("bench_pos") and (w.call("bench_pos") as Vector3).distance_to(pad) < 80.0:
		var bn := Node3D.new()
		bn.name = "Workbench"
		w.add_child(bn)
		bn.global_position = w.call("bench_pos")
		entries.append({"node": bn, "r": 2.4, "prompt": "workbench", "use": Callable(), "enabled": Callable(), "bench": true})  # last: its E may start a build that holds input
	for e: Dictionary in entries:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv) or not (nv as Node3D).is_inside_tree() or not (nv as Node3D).is_visible_in_tree():
			continue
		var n: Node3D = nv
		if n.global_position.distance_to(pad) > 80.0 or bool(e.get("low", false)) or n in seen:
			continue
		var en: Callable = e["enabled"]
		if en.is_valid() and not bool(en.call()):
			continue
		seen.append(n)
		var pr: Variant = e["prompt"]
		var what: String = (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges()
		if what == "":
			what = str(n.name)
		# A place to stand in this thing's reach, where it is the one E would use.
		var up: Vector3 = n.global_position.normalized()
		var to_pad: Vector3 = pad - n.global_position
		to_pad = (to_pad - up * to_pad.dot(up))
		to_pad = to_pad.normalized() if to_pad.length() > 0.5 else SphereGrid.frame(up).z
		var d: float = clampf(float(e["r"]) * 0.6, 0.8, maxf(float(e["r"]) - 0.25, 0.8))
		var stood: bool = false
		for k: int in 8:
			var dir: Vector3 = to_pad.rotated(up, TAU * k / 8.0 * (1.0 if k % 2 == 0 else -1.0))
			var gp: Vector3 = so.globe.terrain.ground((n.global_position + dir * d).normalized())
			if reach.reach(gp) != "":
				continue
			p.place_on_sphere(gp, -dir)
			for f: int in 12:
				await tree.physics_frame
			if p.global_position.distance_to(gp) > 0.5:
				continue
			if e.has("bench"):
				if not bool(w.call("near_bench")):
					continue
			elif ia.nearest(p.global_position).get("node") != n:
				continue
			stood = true
			break
		if not stood:
			print("%s hub %d %s: no place to stand in its reach where it is the nearest thing to use: left out" % [TAG, hub, what])
			continue
		while not p.carried.is_empty():  # empty hands
			var held: JunkCube = p.carried[p.carried.size() - 1]
			p.place_top_cube()
			held.queue_free()
		await tree.physics_frame
		# The bale: beside him, in reach, not on the thing itself.
		var info: Dictionary = Economy.evaluate_cube({"plastic": 6.0, "metal": 2.0, "paper": 1.5}, 10.0)
		var c: JunkCube = JunkCube.create(info["value"], info)
		w.call("add_cube", c)
		var side: Vector3 = p.global_basis.x.normalized()
		c.global_position = p.global_position - p.forward() * 0.2 + side * 0.95 + p.up() * 0.6
		for f: int in 40:
			await tree.physics_frame
		tried += 1
		var loc: Vector3 = so.globe.site_manager.prefab(hub).global_transform.affine_inverse() * p.global_position if so.globe.site_manager.prefab(hub) else Vector3.ZERO
		var where: String = "hub %d %s at site (%.1f, %.1f)" % [hub, what, loc.x, loc.z]
		if not is_instance_valid(c) or c.is_queued_for_deletion() or c.carried or c.claimed:
			print("%s %s: the station took the bale itself (sold, on the scale or claimed): noted" % [TAG, where])
			if is_instance_valid(c) and not c.carried:
				c.queue_free()
			continue
		if p.nearest_loose_cube() != c:
			print("%s %s: the bale came to rest out of his reach (%.1f m): noted" % [TAG, where, c.global_position.distance_to(p.global_position)])
			c.queue_free()
			continue
		# E is only a fair test while the game takes input (no film, no build in progress, no screen).
		var t_in: int = Time.get_ticks_msec()
		while not _input_on(w, p) and Time.get_ticks_msec() - t_in < 20000:
			await tree.process_frame
		if not _input_on(w, p):
			print("%s %s: the game took no input for 20 s (%s): not judged" % [TAG, where, _input_why(w, p)])
			c.queue_free()
			continue
		for f: int in 6:
			await tree.physics_frame
		var prompt: String = str(p.prompt)
		var builds: bool = p._at_build_spot()  # the middle of a build he can pay for: E builds, and the bale is next
		await _tap(tree, "interact")
		for f: int in 20:
			await tree.physics_frame
		var took: bool = is_instance_valid(c) and c in p.carried
		var modal: bool = w.has_method("any_modal_open") and bool(w.call("any_modal_open"))
		if took:
			print("%s ok   %s: prompt '%s', E picked the bale up" % [TAG, where, prompt])
		elif builds and en.is_valid() and not bool(en.call()):
			print("%s ok   %s: prompt '%s', E built it; the next E is the bale's" % [TAG, where, prompt])
		else:
			var did: String = "a screen opened" if modal else ("input went off (%s)" % _input_why(w, p)) if not _input_on(w, p) else ("the bale is gone" if not is_instance_valid(c) or c.is_queued_for_deletion() else "nothing was picked up")
			flagged.append("%s: a bale %.1f m from Lumi, prompt '%s', E: %s" % [where, c.global_position.distance_to(p.global_position) if is_instance_valid(c) else -1.0, prompt, did])
			print("%s FLAG %s" % [TAG, flagged[flagged.size() - 1]])
		if modal:  # close what E opened
			for act: String in ["ui_cancel", "pause"]:
				if w.has_method("any_modal_open") and bool(w.call("any_modal_open")):
					await _tap(tree, act)
					for f: int in 20:
						await tree.process_frame
		while not p.carried.is_empty():
			var h2: JunkCube = p.carried[p.carried.size() - 1]
			p.place_top_cube()
			h2.queue_free()
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			c.queue_free()
		for f: int in 4:
			await tree.physics_frame
		if e.has("bench"):
			n.queue_free()
	return [tried, flagged]


static func _input_on(w: Node, p: Patch) -> bool:
	return _input_why(w, p) == ""


static func _input_why(w: Node, p: Patch) -> String:
	if Loader.active:
		return "loading"
	if not (p.input is PlayerInput) or not (p.input as PlayerInput).enabled:
		return "player input off"
	if bool(p.get("cine_hold")):
		return "a film holds Lumi"
	if w.has_method("any_modal_open") and bool(w.call("any_modal_open")):
		return "a screen is open"
	if float(p.get("_cubing")) > 0.0:
		return "pressing a bale"
	return ""


static func _tap(tree: SceneTree, action: String) -> void:
	await tree.physics_frame
	for down: bool in [true, false]:
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var e: InputEventKey = ev.duplicate()
				e.pressed = down
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				break
		for f: int in 6:
			await tree.process_frame
