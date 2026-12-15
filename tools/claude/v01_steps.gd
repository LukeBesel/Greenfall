extends RefCounted
## Issue 98 V01: Signal Heights' observatory wake seen from the real play camera, in the real game.
## Flies to Signal Heights (site 8), stands Lumi on open ground between the pad and the observatory
## facing the dome, saves a frame (asleep), wakes the base through HubPurpose.wake (the function E at
## the landmark's console calls), saves frames as the dome turns, opens and aims, one settled, and one
## after the base is set to level 5 (restored). Headless, it only logs the poses ([v01] lines).
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 -s res://tools/claude/v01_probe.gd \
##     -- --fresh --orbit --no-intro --orbit-hop=8 --hop-skip --quality=0 --v01-shots=/abs/dir \
##     [--v01-dist=22] [--v01-yaw=0] [--v01-at=3,7,12,15.5]
## --v01-save=NAME (with --save-dir=NAME): saves mid-move at --v01-save-at s, for a reload check.

var tree: SceneTree


func run(t: SceneTree) -> void:
	tree = t
	print("[v01] probe running")
	var dir: String = DevHooks.get_s("v01-shots", "")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var hp: HubPurpose = null
	var waited: float = 0.0
	while waited < 600.0:
		var so0: SliceOrbit = _find(tree.root, func(x: Node) -> bool: return x is SliceOrbit)
		if so0 and so0.sites:
			hp = so0.sites.purpose
		if hp and not hp.sites.hop.flying and hp.site == 8 and not hp.landmark(8).is_empty():
			break
		await tree.create_timer(0.5).timeout
		waited += 0.5
	if hp == null or hp.site != 8:
		print("[v01] FAIL: never reached Signal Heights")
		tree.quit(1)
		return
	var dome: SignalDome = null
	while dome == null and waited < 700.0:
		dome = _find(tree.root, func(x: Node) -> bool: return x is SignalDome)
		await tree.create_timer(0.5).timeout
		waited += 0.5
	if dome == null:
		print("[v01] FAIL: no SignalDome in the tree")
		tree.quit(1)
		return
	var so: SliceOrbit = hp.so
	if DevHooks.has("v01-check"):
		for k: int in 20:
			await tree.process_frame
		var woke: bool = HubPlan.woken(8)
		var good: bool = not dome.playing and (dome.t == SignalDome.DURATION if woke else dome.t == 0.0)
		print("[v01] check: woken %s level %d, dome t %.1f playing %s played %d az %.1f open %.2f -> %s" % [str(woke), int(hp.sm.levels[8]), dome.t, str(dome.playing), dome.played, rad_to_deg(dome.dome_az()), dome.shutter_open(), "PASS" if good else "FAIL"])
		tree.quit(0 if good else 1)
		return
	var patch: Node3D = so.w.get("patch")
	var cam: SphereCam = so.cam
	var focus: Vector3 = dome.focus_point()
	var pad: Vector3 = hp.sm.pad_xf(8).origin
	var up: Vector3 = focus.normalized()
	var to_pad: Vector3 = pad - focus
	to_pad = (to_pad - up * to_pad.dot(up)).normalized()
	var tr_: TargetReach = TargetReach.for_world(so.w, true)
	to_pad = to_pad.rotated(up, deg_to_rad(DevHooks.get_f("v01-orbit", 0.0)))  # --v01-orbit=DEG: stand round the dome
	var want: Vector3 = focus + to_pad * DevHooks.get_f("v01-dist", 22.0)
	var stand: Vector3 = tr_.open_spot(want) if tr_ else want
	var up2: Vector3 = stand.normalized()
	var face: Vector3 = focus - stand
	face = (face - up2 * face.dot(up2)).normalized().rotated(up2, deg_to_rad(DevHooks.get_f("v01-yaw", 0.0)))
	(patch as Patch).place_on_sphere(stand, face)
	cam.reset_frame(face)
	cam.snap()
	print("[v01] Lumi %.1f m from the dome's slit, level %d, dome t %.1f played %d" % [HubWalk._ground_d(stand, focus), int(hp.sm.levels[8]), dome.t, dome.played])
	await DevHooks.wait_wall_for(DevHooks.get_f("v01-wait", 30.0))
	var n: int = 0
	_shot(dir, n, "asleep")
	n += 1
	HubWalk._fill_chain(hp, 8)
	var ok: bool = hp.wake(8, true)
	print("[v01] woken %s: playing %s, played %d" % [str(ok), str(dome.playing), dome.played])
	var save_at: float = DevHooks.get_f("v01-save-at", -1.0)
	var times: Array[float] = []
	for s: String in DevHooks.get_s("v01-at", "3,7,12,15.5").split(",", false):
		times.append(float(s))
	for at: float in times:
		var g: int = 0
		while dome.t < at and dome.playing and g < 20000:
			await tree.process_frame
			g += 1
			if save_at >= 0.0 and dome.t >= save_at:
				save_at = -1.0
				_save()
				if DevHooks.has("v01-save-quit"):  # quit mid-move: the Continue must show it settled
					print("[v01] quit mid-move at t %.1f" % dome.t)
					await tree.create_timer(1.0).timeout
					tree.quit(0)
					return
		print("[v01] t %.1f az %.1f open %.2f el %.1f" % [dome.t, rad_to_deg(dome.dome_az()), dome.shutter_open(), rad_to_deg(asin(clampf(dome.tube_dir().y, -1.0, 1.0)))])
		_shot(dir, n, "t%04.1f" % dome.t)
		n += 1
	var g2: int = 0
	while dome.playing and g2 < 20000:
		await tree.process_frame
		g2 += 1
	for k: int in 10:
		await tree.process_frame
	print("[v01] settled: t %.1f az %.1f open %.2f el %.1f, processing %s" % [dome.t, rad_to_deg(dome.dome_az()), dome.shutter_open(), rad_to_deg(asin(clampf(dome.tube_dir().y, -1.0, 1.0))), str(dome.is_processing())])
	_shot(dir, n, "repaired")
	n += 1
	hp.sm.set_level(8, 5)
	for k: int in 10:
		await tree.process_frame
	print("[v01] level 5: playing %s, played %d" % [str(dome.playing), dome.played])
	_shot(dir, n, "restored")
	if DevHooks.has("v01-hopback"):
		var ok1: bool = await so.sites.hop_to(0)
		await tree.create_timer(3.0).timeout
		print("[v01] hop to 0: %s, dome still in the tree: %s" % [str(ok1), str(is_instance_valid(dome) and dome.is_inside_tree())])
		var ok2: bool = await so.sites.hop_to(8)
		var d2: SignalDome = null
		var w2: float = 0.0
		while (d2 == null or d2 == dome) and w2 < 120.0:
			var f: Node = _find(tree.root, func(x: Node) -> bool: return x is SignalDome)
			d2 = f if f and f != dome else null
			await tree.create_timer(0.5).timeout
			w2 += 0.5
		if d2 == null:
			print("[v01] hopback FAIL: no dome after the return (%s)" % str(ok2))
			tree.quit(1)
			return
		for k: int in 20:
			await tree.process_frame
		var good: bool = not d2.playing and d2.t == SignalDome.DURATION and d2.played == 0
		print("[v01] hopback: back at 8 (%s), new dome t %.1f playing %s played %d -> %s" % [str(ok2), d2.t, str(d2.playing), d2.played, "PASS" if good else "FAIL"])
		if dir != "":
			await tree.create_timer(4.0).timeout
			_shot(dir, n + 1, "back")
	await tree.create_timer(1.0).timeout
	tree.quit(0)


func _save() -> void:
	SaveManager.save_game()
	print("[v01] saved")


func _shot(dir: String, n: int, label: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	DevHooks.save_viewport("%s/v01_%d_%s.png" % [dir, n, label])


static func _find(n: Node, ok: Callable) -> Node:
	if ok.call(n):
		return n
	for ch: Node in n.get_children():
		var r: Node = _find(ch, ok)
		if r:
			return r
	return null
