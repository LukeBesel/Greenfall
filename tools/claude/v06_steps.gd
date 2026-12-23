extends RefCounted
## V06 (issue #98): frames of Crane Court's installed section from the real play camera (tools/claude/v02_probe.gd).
## Waits for the hop to the depot (--orbit-hop=1 --hop-skip), stands Lumi on open ground in front of
## the installed section (apron view) or at the Tower Crane's console facing the bay (console view), saves a
## frame, wakes the base (E at the landmark in the console view, the real Interactables path; else
## HubPurpose.wake, the function E calls), saves frames as the unit is jacked home and once it has settled.
## Prints [v06] lines; quits 0, or 1 when something is missing.

const TAG: String = "[v06]"

var tree: SceneTree


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	var dir: String = DevHooks.get_s("v06-shots", "")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var hp: HubPurpose = null
	var bay: CraneCourtSection = null
	var waited: float = 0.0
	while waited < 600.0:
		for n: Node in tree.root.find_children("*", "HubPurpose", true, false):
			hp = n
		if hp != null and not hp.sites.hop.flying and hp.site == 1 and not hp.landmark(1).is_empty():
			for n2: Node in tree.root.find_children("InstalledSection", "", true, false):
				if n2 is CraneCourtSection and (n2 as Node3D).is_inside_tree():
					bay = n2
			if bay != null:
				break
		await tree.create_timer(0.5).timeout
		waited += 0.5
	if bay == null:
		print("%s FAIL no Crane Court section after %.0f s (hub purpose %s)" % [TAG, waited, str(hp)])
		tree.quit(1)
		return
	var i: int = 1
	if DevHooks.has("v06-load"):  # Continue from a save made mid-wake: settled at once, no replay
		for k: int in 30:
			await tree.process_frame
		var ok: bool = bay.played == 0 and not bay.playing and bay.t >= CraneCourtSection.DURATION and bay.lamp_flags() == [true, true]
		print("%s loaded: woken %s, level %d, bay t %.1f playing %s played %d lamps %s hang %s -> %s" % [TAG, str(HubPlan.woken(i)),
			int(hp.sm.levels[i]), bay.t, str(bay.playing), bay.played, str(bay.lamp_flags()), str(bay.hang_at(bay.t)), "PASS" if ok else "FAIL"])
		tree.quit(0 if ok else 1)
		return
	var so: SliceOrbit = hp.so
	var patch: Node3D = so.w.get("patch")
	var cam: SphereCam = so.cam
	var foot: Vector3 = hp.landmark(i)["pos"]
	var focus: Vector3 = bay.focus_point()
	var from: String = DevHooks.get_s("v06-from", "apron")
	var tr_: TargetReach = TargetReach.for_world(so.w, true)
	var stand: Vector3
	var up: Vector3 = focus.normalized()
	if from == "console":
		stand = tr_.open_spot(foot) if tr_ else foot
	else:
		# straight out of the section along its own +z (towards the street and the yard), on open ground
		var out: Vector3 = bay.global_transform.basis.z
		out = (out - up * out.dot(up)).normalized()
		var want: Vector3 = focus + out * DevHooks.get_f("v06-dist", 24.0)
		stand = tr_.open_spot(want) if tr_ else want
	var up2: Vector3 = stand.normalized()
	var face: Vector3 = focus - stand
	face = (face - up2 * face.dot(up2)).normalized().rotated(up2, deg_to_rad(DevHooks.get_f("v06-yaw", 0.0)))
	(patch as Patch).place_on_sphere(stand, face)
	cam.reset_frame(face)
	cam.snap()
	HubWalk._fill_chain(hp, i)
	GameState.add_all(HubPlan.wake_cost(hp.planet))
	hp._refresh()
	print("%s Lumi %.1f m from the section, %.1f m from the Tower Crane (%s view); bay t %.1f, playing %s" % [
		TAG, HubWalk._ground_d(stand, focus), HubWalk._ground_d(stand, foot), from, bay.t, str(bay.playing)])
	print("%s asleep: hang %s, lamps %s" % [TAG, str(bay.hang_at(bay.t)), str(bay.lamp_flags())])
	await DevHooks.wait_wall_for(DevHooks.get_f("v06-wait", 30.0))  # the arrival title fades
	var n: int = 0
	_shot(dir, from, n, "before")
	n += 1
	var ia: Variant = so.w.get("interactables")
	var used: bool = false
	var seen: String = ""
	if from == "console" and ia is Interactables:
		seen = (ia as Interactables).prompt(patch.global_position)
		used = (ia as Interactables).try_use(patch.global_position) and HubPlan.woken(i)
	if not used:
		hp.wake(i, true)
	print("%s woken (%s; prompt '%s'); bay playing %s played %d" % [TAG, "E at the landmark" if used else "HubPurpose.wake", seen, str(bay.playing), bay.played])
	if DevHooks.has("v06-save-mid"):  # save mid-wake (the unit half jacked), then quit: --v06-load checks it
		while bay.t < 2.2 and bay.playing:
			await tree.process_frame
		var saved: bool = SaveManager.save_game(true, false)
		print("%s saved mid-wake at bay t %.1f: %s" % [TAG, bay.t, str(saved)])
		await tree.create_timer(0.5).timeout
		tree.quit(0 if saved else 1)
		return
	for s: String in DevHooks.get_s("v06-at", "2.0,4.4,6.3").split(",", false):
		var at: float = float(s)
		var g: int = 0
		while bay.t < at and bay.playing and g < 6000:
			await tree.process_frame
			g += 1
		_shot(dir, from, n, "t%04.1f" % bay.t)
		n += 1
	var g2: int = 0
	while bay.playing and g2 < 6000:
		await tree.process_frame
		g2 += 1
	for k: int in 10:
		await tree.process_frame
	_shot(dir, from, n, "settled")
	print("%s settled: t %.1f, played %d, lamps %s, hang %s" % [TAG, bay.t, bay.played, str(bay.lamp_flags()), str(bay.hang_at(bay.t))])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if bay.played == 1 and bay.t >= CraneCourtSection.DURATION else 1)


func _shot(dir: String, from: String, n: int, label: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	var path: String = "%s/crane_court_%s_%d_%s.png" % [dir, from, n, label]
	DevHooks.save_viewport(path)
	print("%s %s" % [TAG, path])
