extends RefCounted
## Issue 98 V07: Lake Light (site 6) from the real play camera, in the real game. Flies there, stands
## Lumi on the shore path by the jetty (--v07-view=jetty: looking out along it; boat: at the swamped boat; cottages: on the
## shore looking back at the cottage row; side: along the shore at the jetty and the boats), saves a
## frame asleep, wakes the base through HubPurpose.wake (the function E at the console calls), saves
## frames as the wake plays (--v07-at), one settled, one at level 5 (restored). Headless it logs only.
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 -s res://tools/claude/v07_probe.gd \
##     -- --fresh --orbit --no-intro --orbit-hop=6 --hop-skip --quality=0 --v07-shots=/abs/dir \
##     [--v07-view=jetty|cottages|side] [--v07-back=8] [--v07-at=2,4,6] [--orbit-time=0.9 for night]
## --v07-save-at=S --v07-save-quit (with --save-dir=NAME): save mid-wake and quit (a reload check).
## --v07-check: after a Continue, reports the wake's state at Lake Light (exit 1 if it replays).
## --v07-hopback: after the restored frame flies home and back (must be settled, not replaying).

const HUB: int = 6
var tree: SceneTree


func run(t: SceneTree) -> void:
	tree = t
	print("[v07] probe running")
	var dir: String = DevHooks.get_s("v07-shots", "")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var hp: HubPurpose = null
	var waited: float = 0.0
	while waited < 600.0:
		var so0: SliceOrbit = _find(tree.root, func(x: Node) -> bool: return x is SliceOrbit)
		if so0 and so0.sites:
			hp = so0.sites.purpose
		if hp and not hp.sites.hop.flying and hp.site == HUB and not hp.landmark(HUB).is_empty():
			break
		await tree.create_timer(0.5).timeout
		waited += 0.5
	if hp == null or hp.site != HUB:
		print("[v07] FAIL: never reached Lake Light")
		tree.quit(1)
		return
	var c: BaseCharacter = null
	while c == null and waited < 700.0:
		c = _find(tree.root, func(x: Node) -> bool: return x is BaseCharacter and (x as BaseCharacter).hub_id == "lake_light")
		await tree.create_timer(0.5).timeout
		waited += 0.5
	var b: Object = c.get("_builder")
	var wake: Node3D = b.get("wake") if b.get("wake") != null else null
	var so: SliceOrbit = hp.so
	if DevHooks.has("v07-check"):
		for k: int in 20:
			await tree.process_frame
		var woke: bool = HubPlan.woken(HUB)
		var good: bool = wake == null or (not bool(wake.get("playing")) and (float(wake.get("t")) == float(wake.get("DURATION")) if woke else float(wake.get("t")) == 0.0))
		print("[v07] check: woken %s level %d, wake t %s playing %s played %s -> %s" % [str(woke), int(hp.sm.levels[HUB]), str(wake.get("t") if wake else "-"), str(wake.get("playing") if wake else "-"), str(wake.get("played") if wake else "-"), "PASS" if good else "FAIL"])
		tree.quit(0 if good else 1)
		return
	var patch: Node3D = so.w.get("patch")
	var cam: SphereCam = so.cam
	var base: Vector3 = b.get("jetty_base")
	var out: Vector3 = b.get("jetty_dir")
	var side := Vector3(-out.z, 0, out.x)
	var view: String = DevHooks.get_s("v07-view", "jetty")
	var back: float = DevHooks.get_f("v07-back", 8.0)
	var stand_l: Vector3
	var aim_l: Vector3
	match view:
		"cottages":
			stand_l = base - side * 3.0
			aim_l = base - out * 30.0
		"boat":  # on the shore by the jetty's foot, looking at the swamped boat's mooring
			stand_l = base - out * 1.5 + side * back
			aim_l = base + out * 10.0 + side * 2.7
		"side":
			stand_l = base - out * 1.0 + side * back
			aim_l = base + out * 10.0 - side * 2.0
		_:
			stand_l = base - out * back
			aim_l = base + out * 18.0
	var st_w: Vector3 = c.global_transform * stand_l
	var aim_w: Vector3 = c.global_transform * aim_l
	var tr_: TargetReach = TargetReach.for_world(so.w, true)
	var stand: Vector3 = tr_.open_spot(st_w) if tr_ else st_w
	var up2: Vector3 = stand.normalized()
	var face: Vector3 = aim_w - stand
	face = (face - up2 * face.dot(up2)).normalized().rotated(up2, deg_to_rad(DevHooks.get_f("v07-yaw", 0.0)))
	(patch as Patch).place_on_sphere(stand, face)
	cam.reset_frame(face)
	cam.snap()
	print("[v07] %s view: Lumi %.1f m from the jetty's foot (asked %.1f m), level %d, wake %s" % [view, HubWalk._ground_d(stand, c.global_transform * base), stand_l.distance_to(base), int(hp.sm.levels[HUB]), "none" if wake == null else "t %.1f" % float(wake.get("t"))])
	await DevHooks.wait_wall_for(DevHooks.get_f("v07-wait", 30.0))
	var n: int = 0
	_shot(dir, n, view + "_asleep")
	n += 1
	HubWalk._fill_chain(hp, HUB)
	var ok: bool = hp.wake(HUB, true)
	print("[v07] woken %s: wake %s" % [str(ok), "none" if wake == null else "playing %s played %s" % [str(wake.get("playing")), str(wake.get("played"))]])
	var save_at: float = DevHooks.get_f("v07-save-at", -1.0)
	for s: String in DevHooks.get_s("v07-at", "2,4,6").split(",", false):
		var at: float = float(s)
		var g: int = 0
		while wake and float(wake.get("t")) < at and bool(wake.get("playing")) and g < 20000:
			await tree.process_frame
			g += 1
			if save_at >= 0.0 and float(wake.get("t")) >= save_at:
				save_at = -1.0
				SaveManager.save_game()
				print("[v07] saved at t %.1f" % float(wake.get("t")))
				if DevHooks.has("v07-save-quit"):
					await tree.create_timer(1.0).timeout
					tree.quit(0)
					return
		if wake == null:
			await tree.create_timer(at).timeout
		_shot(dir, n, view + "_t%04.1f" % (float(wake.get("t")) if wake else at))
		n += 1
	var g2: int = 0
	while wake and bool(wake.get("playing")) and g2 < 20000:
		await tree.process_frame
		g2 += 1
	for k: int in 10:
		await tree.process_frame
	print("[v07] settled: %s" % ("-" if wake == null else "t %.1f playing %s processing %s" % [float(wake.get("t")), str(wake.get("playing")), str(wake.is_processing())]))
	_shot(dir, n, view + "_repaired")
	n += 1
	hp.sm.set_level(HUB, 5)
	for k: int in 10:
		await tree.process_frame
	print("[v07] level 5: wake %s" % ("-" if wake == null else "playing %s played %s" % [str(wake.get("playing")), str(wake.get("played"))]))
	_shot(dir, n, view + "_restored")
	if DevHooks.has("v07-hopback"):
		var ok1: bool = await so.sites.hop_to(0)
		await tree.create_timer(3.0).timeout
		var ok2: bool = await so.sites.hop_to(HUB)
		var c2: BaseCharacter = null
		var w2: float = 0.0
		while (c2 == null or c2 == c) and w2 < 120.0:
			var f: Node = _find(tree.root, func(x: Node) -> bool: return x is BaseCharacter and (x as BaseCharacter).hub_id == "lake_light" and x != c)
			c2 = f
			await tree.create_timer(0.5).timeout
			w2 += 0.5
		for k: int in 20:
			await tree.process_frame
		var wk2: Node3D = c2.get("_builder").get("wake") if c2 else null
		var good: bool = c2 != null and (wk2 == null or (not bool(wk2.get("playing")) and int(wk2.get("played")) == 0 and float(wk2.get("t")) == float(wk2.get("DURATION"))))
		print("[v07] hopback (%s, %s): new layer %s, wake %s -> %s" % [str(ok1), str(ok2), str(c2 != null), "-" if wk2 == null else "t %.1f playing %s played %s" % [float(wk2.get("t")), str(wk2.get("playing")), str(wk2.get("played"))], "PASS" if good else "FAIL"])
	await tree.create_timer(1.0).timeout
	tree.quit(0)


func _shot(dir: String, n: int, label: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	DevHooks.save_viewport("%s/v07_%d_%s.png" % [dir, n, label])


static func _find(n: Node, ok: Callable) -> Node:
	if ok.call(n):
		return n
	for ch: Node in n.get_children():
		var r: Node = _find(ch, ok)
		if r:
			return r
	return null
