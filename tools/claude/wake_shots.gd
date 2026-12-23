class_name WakeShots
extends RefCounted
## Dev (issue 98, V04/V05; a copy of art/base-restarts' tools/base_restart_shots.gd with its own
## flag names): frames of a base's wake from the real play camera, in the real game.
## Fly to the base, stand Lumi on open ground, save a frame, wake the base (by E at its landmark,
## the real Interactables path, or straight through HubPurpose.wake), then save frames as the wake
## plays and once it has settled. Rendered (software GL here: label the frames).
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --fixed-fps 10 -- --fresh --orbit --no-intro --orbit-hop=2 --hop-skip --quality=0 \
##     --wake-shots=/abs/dir [--wake-shots-from=console|works] [--wake-shots-at=3,6,9]
## --wake-shots-from: console (default): Lumi at the landmark's wake console, facing the wake;
##   works: Lumi on open ground --wake-shots-dist m (16) from it, on the pad's side, facing it.
## --wake-shots-aim=move|landmark, --wake-shots-yaw=DEG, --wake-shots-wait=S (35),
## --wake-shots-around=DEG (works view: swing the stand point round the focus).
## Writes DIR/<base>_<from>_<n>_<label>.png and [wake-shots] lines; quits when done.
## Started by the wake helpers (fairground_wake.gd ...) when the flag is given.

static var started: bool = false


static func maybe_start(helper: Node3D, c: BaseCharacter) -> void:
	if started or not DevHooks.has("wake-shots") or c == null:
		return
	started = true
	_run.call_deferred(helper, c)


static func _run(helper: Node3D, c: BaseCharacter) -> void:
	var tree: SceneTree = helper.get_tree()
	var dir: String = DevHooks.get_s("wake-shots", "/tmp/restart")
	DirAccess.make_dir_recursive_absolute(dir)
	var from: String = DevHooks.get_s("wake-shots-from", "console")
	var i: int = c.hub_index
	var hp: HubPurpose = null
	for n: Node in tree.root.find_children("*", "HubPurpose", true, false):
		hp = n
	if hp == null:
		print("[wake-shots] no HubPurpose")
		tree.quit(1)
		return
	# Wait for the landing and the town.
	var waited: float = 0.0
	while (hp.sites.hop.flying or hp.site != i or hp.landmark(i).is_empty()) and waited < 400.0:
		await tree.create_timer(0.5).timeout
		waited += 0.5
		if int(waited * 2.0) % 40 == 0:
			print("[wake-shots] waiting for the landing: %.0f s (flying %s, site %d)" % [waited, str(hp.sites.hop.flying), hp.site])
	if not is_instance_valid(helper):
		print("[wake-shots] the base was unloaded")
		tree.quit(1)
		return
	if helper.get("attached") != null:  # the pump waits for its landmark
		while not bool(helper.get("attached")) and waited < 500.0:
			await tree.create_timer(0.5).timeout
			waited += 0.5
	var base: String = c.hub_id
	var so: SliceOrbit = hp.so
	var patch: Node3D = so.w.get("patch")
	var cam: SphereCam = so.cam
	var lm: Dictionary = hp.landmark(i)
	var foot: Vector3 = lm["pos"]
	var focus: Vector3 = helper.call("focus_point")
	var tr_: TargetReach = TargetReach.for_world(so.w, true)
	var stand: Vector3
	var aim: Vector3
	if from == "works":
		var pad: Vector3 = hp.sm.pad_xf(i).origin
		var up: Vector3 = focus.normalized()
		var to_pad: Vector3 = pad - focus
		to_pad = (to_pad - up * to_pad.dot(up)).normalized()
		# --wake-shots-around=DEG: swing the stand point round the focus (from the pad's side).
		to_pad = to_pad.rotated(up, deg_to_rad(DevHooks.get_f("wake-shots-around", 0.0)))
		var want: Vector3 = focus + to_pad * DevHooks.get_f("wake-shots-dist", 16.0)
		stand = tr_.open_spot(want) if tr_ else want
		var ax: Vector3 = helper.global_transform.basis.z
		ax = (ax - up * ax.dot(up)).normalized()
		print("[wake-shots] stand %.1f m off where asked; the view is %.0f deg off the helper's +z" % [stand.distance_to(want), rad_to_deg(ax.signed_angle_to(-to_pad, up))])
		aim = focus
	else:
		stand = tr_.open_spot(foot) if tr_ else foot
		# Facing the move (the player turns to the sound); --wake-shots-aim=landmark faces the console.
		aim = focus if DevHooks.get_s("wake-shots-aim", "move") == "move" else foot
	var up2: Vector3 = stand.normalized()
	var face: Vector3 = aim - stand
	face = (face - up2 * face.dot(up2)).normalized().rotated(up2, deg_to_rad(DevHooks.get_f("wake-shots-yaw", 0.0)))
	(patch as Patch).place_on_sphere(stand, face)
	cam.reset_frame(face)
	cam.snap()
	HubWalk._fill_chain(hp, i)
	GameState.add_all(HubPlan.wake_cost(hp.planet))
	hp._refresh()
	print("[wake-shots] %s: Lumi at %.1f m from the landmark, %.1f m from the restart (%s view), the move %s" % [
		base, HubWalk._ground_d(stand, foot), HubWalk._ground_d(stand, focus), from, str(helper.get("t"))])
	await DevHooks.wait_wall_for(DevHooks.get_f("wake-shots-wait", 35.0))  # the arrival title fades
	var n: int = 0
	_shot(dir, base, from, n, "before")
	n += 1
	# Wake.
	var ia: Variant = so.w.get("interactables")
	var used: bool = false
	var seen: String = ""
	if from == "console" and ia is Interactables:
		seen = (ia as Interactables).prompt(patch.global_position)
		used = (ia as Interactables).try_use(patch.global_position) and HubPlan.woken(i)
	if not used:
		hp.wake(i, true)
	print("[wake-shots] %s: woken (%s; prompt seen '%s', card '%s')" % [base, "E at the landmark" if used else "HubPurpose.wake", seen, hp.card_text])
	var times: Array[float] = []
	for s: String in DevHooks.get_s("wake-shots-at", "2,4.5,7,9.5").split(",", false):
		times.append(float(s))
	var total: float = float(helper.get_script().get_script_constant_map().get("DURATION", 0.0))
	for at: float in times:
		var g: float = 0.0
		while float(helper.get("t")) < at and bool(helper.get("playing")) and g < 600.0:
			await tree.process_frame
			g += 0.01
		_shot(dir, base, from, n, "t%04.1f" % float(helper.get("t")))
		n += 1
	var g2: float = 0.0
	while bool(helper.get("playing")) and g2 < 600.0:
		await tree.process_frame
		g2 += 0.01
	for k: int in 15:  # a beat after it settles (the residual sway is gone)
		await tree.process_frame
	_shot(dir, base, from, n, "settled")
	print("[wake-shots] %s: done (move %.1f s, played %s times)" % [base, total, str(helper.get("played"))])
	await tree.create_timer(1.0).timeout
	tree.quit(0)


static func _shot(dir: String, base: String, from: String, n: int, label: String) -> void:
	var path: String = "%s/%s_%s_%d_%s.png" % [dir, base, from, n, label]
	DevHooks.save_viewport(path)
	print("[wake-shots] %s" % path)
