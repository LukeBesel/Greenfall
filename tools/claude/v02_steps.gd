extends RefCounted
## V02 (issue #98): frames of Bus Depot's bay restart from the real play camera (tools/claude/v02_probe.gd).
## Waits for the hop to the depot (--orbit-hop=5 --hop-skip), stands Lumi on open ground in front of
## the repaired bay (apron view) or at the Last Bus's console facing the bay (console view), saves a
## frame, wakes the base (E at the landmark in the console view, the real Interactables path; else
## HubPurpose.wake, the function E calls), saves frames as the door plays and once it has settled.
## Prints [v02] lines; quits 0, or 1 when something is missing.

const TAG: String = "[v02]"

var tree: SceneTree


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	var dir: String = DevHooks.get_s("v02-shots", "")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var hp: HubPurpose = null
	var bay: BusDepotBay = null
	var waited: float = 0.0
	while waited < 600.0:
		for n: Node in tree.root.find_children("*", "HubPurpose", true, false):
			hp = n
		if hp != null and not hp.sites.hop.flying and hp.site == 5 and not hp.landmark(5).is_empty():
			for n2: Node in tree.root.find_children("RepairedBay", "", true, false):
				if n2 is BusDepotBay and (n2 as Node3D).is_inside_tree():
					bay = n2
			if bay != null:
				break
		await tree.create_timer(0.5).timeout
		waited += 0.5
	if bay == null:
		print("%s FAIL no Bus Depot bay after %.0f s (hub purpose %s)" % [TAG, waited, str(hp)])
		tree.quit(1)
		return
	var i: int = 5
	if DevHooks.has("v02-load"):  # Continue from a save made mid-wake: settled at once, no replay
		for k: int in 30:
			await tree.process_frame
		var ok: bool = bay.played == 0 and not bay.playing and bay.t >= BusDepotBay.DURATION and bay.lamp_flags() == [true, true, true]
		print("%s loaded: woken %s, level %d, bay t %.1f playing %s played %d lamps %s bottom %.2f -> %s" % [TAG, str(HubPlan.woken(i)),
			int(hp.sm.levels[i]), bay.t, str(bay.playing), bay.played, str(bay.lamp_flags()), bay.curtain_bottom(), "PASS" if ok else "FAIL"])
		tree.quit(0 if ok else 1)
		return
	var so: SliceOrbit = hp.so
	var patch: Node3D = so.w.get("patch")
	var cam: SphereCam = so.cam
	var foot: Vector3 = hp.landmark(i)["pos"]
	var focus: Vector3 = bay.focus_point()
	var from: String = DevHooks.get_s("v02-from", "apron")
	var tr_: TargetReach = TargetReach.for_world(so.w, true)
	var stand: Vector3
	var up: Vector3 = focus.normalized()
	if from == "console":
		stand = tr_.open_spot(foot) if tr_ else foot
	else:
		# straight out of the bay along its own +z (towards the yard), on open ground
		var out: Vector3 = bay.global_transform.basis.z
		out = (out - up * out.dot(up)).normalized()
		var want: Vector3 = focus + out * DevHooks.get_f("v02-dist", 18.0)
		stand = tr_.open_spot(want) if tr_ else want
	var up2: Vector3 = stand.normalized()
	var face: Vector3 = focus - stand
	face = (face - up2 * face.dot(up2)).normalized().rotated(up2, deg_to_rad(DevHooks.get_f("v02-yaw", 0.0)))
	(patch as Patch).place_on_sphere(stand, face)
	cam.reset_frame(face)
	cam.snap()
	HubWalk._fill_chain(hp, i)
	GameState.add_all(HubPlan.wake_cost(hp.planet))
	hp._refresh()
	print("%s Lumi %.1f m from the bay, %.1f m from the Last Bus (%s view); bay t %.1f, playing %s" % [
		TAG, HubWalk._ground_d(stand, focus), HubWalk._ground_d(stand, foot), from, bay.t, str(bay.playing)])
	print("%s asleep: bar %s, lamps %s" % [TAG, str(bay.bar_at(bay.t)), str(bay.lamp_flags())])
	await DevHooks.wait_wall_for(DevHooks.get_f("v02-wait", 30.0))  # the arrival title fades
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
	if DevHooks.has("v02-save-mid"):  # save mid-wake (the door half up), then quit: --v02-load checks it
		while bay.t < 4.5 and bay.playing:
			await tree.process_frame
		var saved: bool = SaveManager.save_game(true, false)
		print("%s saved mid-wake at bay t %.1f: %s" % [TAG, bay.t, str(saved)])
		await tree.create_timer(0.5).timeout
		tree.quit(0 if saved else 1)
		return
	for s: String in DevHooks.get_s("v02-at", "1.2,4.5,8.3").split(",", false):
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
	print("%s settled: t %.1f, played %d, lamps %s, bottom %.2f m" % [TAG, bay.t, bay.played, str(bay.lamp_flags()), bay.curtain_bottom()])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if bay.played == 1 and bay.t >= BusDepotBay.DURATION else 1)


func _shot(dir: String, from: String, n: int, label: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	var path: String = "%s/bus_depot_%s_%d_%s.png" % [dir, from, n, label]
	DevHooks.save_viewport(path)
	print("%s %s" % [TAG, path])
