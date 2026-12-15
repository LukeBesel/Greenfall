extends RefCounted
## Q04 (issue #98): the existing restart of one Verdance base (c11b84d9: the wake at the landmark's
## console swaps the landmark from broken to repaired and lit, the town's character dressing from
## level 1 to 2, plays the wake sting, a 0.25 screen shake and one story toast) seen from the real
## play camera (SphereCam at its normal distance; Lumi placed with Patch.place_on_sphere, the
## camera reset behind him with SphereCam.reset_frame, exactly as BaseRestartShots on
## art/base-restarts does). Three views, each at the same fixed local time (--q04-tod, default
## 0.62, mid afternoon) so the bases compare:
##   console: Lumi at the wake console, facing the landmark (where the player is when they press E)
##   pad:     Lumi 12 m off the rocket pad towards the landmark, facing it (where he lands)
##   piece:   Lumi ~16 m from the town's showpiece (BaseCharacter.showpiece_world), facing it
## Frames: each view before the wake; console at +0.3, +2, +5 s after the wake (the toast, the
## shake, spinning parts starting); each view settled (+9 s); a restored frame (level 5) from the
## pad view and a dusk frame (tod 0.80) of the settled console view. The wake goes through the real
## E path (Interactables.try_use at the console) when the chain allows it, else HubPurpose.wake.
## The chain is filled by HubWalk._fill_chain and a "robot" step by one Scoopie spawned at the hub.
## Writes OUT/<base>_<n>_<view>_<label>.png and [q04] lines (card, toast, distances, level, lights).

const TAG: String = "[q04]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var hp: HubPurpose
var args: Dictionary = {}
var out: String = "/tmp/q04"
var base: String = ""
var n: int = 0
var toasts: Array[String] = []
var t_game: Array = [0.0]


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = str(args.get("q04-out", "/tmp/q04"))
	DirAccess.make_dir_recursive_absolute(out)
	var i: int = int(str(args.get("orbit-hop", "1")).split(",")[-1])
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(1)
		return
	w = so.w
	tree.process_frame.connect(func() -> void: t_game[0] += tree.root.get_process_delta_time())
	EventBus.toast.connect(func(msg: String, kind: String = "") -> void:
		toasts.append("t %.1f [%s] %s" % [t_game[0], kind, msg.replace("\n", " / ")]))
	for k: int in 1200:
		for nd: Node in tree.root.find_children("*", "HubPurpose", true, false):
			hp = nd as HubPurpose
		if hp != null and not hp.sites.hop.flying and hp.site == i and not hp.landmark(i).is_empty() and not bool(w.get("building")):
			break
		await tree.create_timer(0.5).timeout
	if hp == null or hp.site != i:
		print("%s FAIL never reached hub %d" % [TAG, i])
		tree.quit(1)
		return
	base = str(HubPlan.entry(hp.planet, i).get("id", "hub%d" % i))
	var sm: SiteManager = hp.sm
	var patch: Patch = w.get("patch") as Patch
	var cam: SphereCam = so.cam
	var lm: Dictionary = hp.landmark(i)
	var top: Vector3 = lm["top"]
	var lm_up: Vector3 = lm["up"]
	# lm["pos"] is the E spot just in front of the console; the landmark's own centre is under its top.
	var foot: Vector3 = top - lm_up * (top - (lm["pos"] as Vector3)).dot(lm_up)
	var pad: Vector3 = sm.pad_xf(i).origin
	var spot: Node3D = hp.get("_spot") as Node3D
	var console: Vector3 = spot.global_position if spot else (lm["pos"] as Vector3)
	var bc: BaseCharacter = null
	for nd: Node in tree.root.find_children("*", "BaseCharacter", true, false):
		if (nd as BaseCharacter).hub_index == i and (nd as Node3D).is_inside_tree():
			bc = nd
	var piece: Variant = bc.showpiece_world() if bc else null
	var tr_: TargetReach = TargetReach.for_world(w, true)
	# The same light at every base.
	var tod: float = float(args.get("q04-tod", "0.62"))
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	_set_tod(sky, tod, pad)
	# The chain filled (hexes, outposts, the yard machines, one robot), the wake paid for.
	HubWalk._fill_chain(hp, i)
	var crew: SphereCrew = so.crews.crew if so.crews else null
	for s: Dictionary in HubPlan.chain(hp.planet, i):
		if str(s["do"]) == "robot" and crew:
			for k: int in int(s.get("count", 1)):
				crew.spawn("scoopie", 0, crew.grid.cell_at(crew.surface.up_at(pad)), int(sm.sites[i]["cell"]))
	GameState.add_all(HubPlan.wake_cost(hp.planet))
	hp._refresh()
	await _wait(8.0)  # the arrival title (in 0.5 + hold 4 + out 0.9 s) is gone
	# Stand spots.
	var views: Dictionary = {}
	var st_c: Vector3 = tr_.open_spot(console) if tr_ else console
	views["console"] = [st_c, _flat(foot - st_c, st_c.normalized())]
	var to_lm: Vector3 = _flat(foot - pad, pad.normalized())
	var st_p: Vector3 = pad + to_lm * 12.0  # clear of the rocket: the camera sits ~6 m behind Lumi
	st_p = tr_.open_spot(st_p) if tr_ else st_p
	views["pad"] = [st_p, _flat(foot - st_p, st_p.normalized())]
	if piece is Vector3:
		var pv: Vector3 = piece
		var away: Vector3 = _flat(pad - pv, pv.normalized())
		var st_s: Vector3 = pv + away * 16.0
		st_s = tr_.open_spot(st_s) if tr_ else st_s
		views["piece"] = [st_s, _flat(pv - st_s, st_s.normalized())]
	print("%s %s hub %d: landmark %s, E spot %.1f m from the landmark's centre, pad %.1f m from the landmark, showpiece %s (%s), level %d, tod %.2f" % [
		TAG, base, i, str(HubPlan.entry(hp.planet, i).get("landmark", {}).get("kind", "")),
		HubWalk._ground_d(console, foot), HubWalk._ground_d(pad, foot),
		("%.1f m from the landmark" % HubWalk._ground_d(piece, foot)) if piece is Vector3 else "none",
		str(bc.get_script().resource_path.get_file()) if bc and bc._builder else "no builder", sm.levels[i], tod])
	for v: String in views:
		var st: Vector3 = views[v][0]
		print("%s %s view %s: Lumi %.1f m from the landmark's centre, %.1f m from the showpiece, landmark top %.1f m up" % [
			TAG, base, v, HubWalk._ground_d(st, foot), HubWalk._ground_d(st, piece) if piece is Vector3 else -1.0,
			(top - foot).length()])
	# Before.
	for v: String in views:
		await _stand(patch, cam, views[v][0], views[v][1])
		_shot(v, "before")
	# Wake from the console.
	await _stand(patch, cam, views["console"][0], views["console"][1])
	var ia: Variant = w.get("interactables")
	var seen: String = ""
	var used: bool = false
	print("%s %s card before the wake: '%s'" % [TAG, base, hp.card_text.replace("\n", " / ")])
	if ia is Interactables:
		seen = (ia as Interactables).prompt(patch.global_position)
		used = (ia as Interactables).try_use(patch.global_position) and HubPlan.woken(i)
	if not used:
		hp.wake(i, true)
	print("%s %s woken by %s (prompt seen '%s'), level %d" % [TAG, base, "E at the console" if used else "HubPurpose.wake (E did not wake it)", seen, sm.levels[i]])
	var t0: float = t_game[0]
	for at: float in [0.3, 2.0, 5.0]:
		while t_game[0] - t0 < at:
			await tree.process_frame
		_shot("console", "t%.1f" % (t_game[0] - t0))
	while t_game[0] - t0 < 9.0:
		await tree.process_frame
	print("%s %s card after the wake: '%s'" % [TAG, base, hp.card_text.replace("\n", " / ")])
	for v: String in views:
		await _stand(patch, cam, views[v][0], views[v][1])
		_shot(v, "settled")
	# Restored (level 5) from the pad.
	sm.set_level(i, 5)
	await _stand(patch, cam, views["pad"][0], views["pad"][1], 4.0)
	_shot("pad", "restored_l5")
	sm.set_level(i, 2)
	await _wait(3.0)
	_set_tod(sky, 0.80, pad)
	await _stand(patch, cam, views["console"][0], views["console"][1], 3.0)
	_shot("console", "settled_dusk")
	for t: String in toasts:
		print("%s %s toast %s" % [TAG, base, t])
	print("%s %s done, %d frames" % [TAG, base, n])
	await tree.create_timer(1.0).timeout
	tree.quit(0)


func _set_tod(sky: SkyDirector, tod: float, at: Vector3) -> void:
	if sky == null:
		return
	sky.weather_frozen = true
	sky.time_of_day = tod
	sky.spin = SkyDirector.spin_for_local_time(tod, at)
	sky.frozen = true


func _stand(patch: Patch, cam: SphereCam, at: Vector3, face: Vector3, settle: float = 2.0) -> void:
	patch.place_on_sphere(at, face)
	cam.reset_frame(face)
	cam.snap()
	await _wait(settle)
	cam.reset_frame(face)  # the camera eases after a teleport: put it straight again
	cam.snap()
	for k: int in 3:
		await tree.process_frame


func _wait(s: float) -> void:
	var t1: float = t_game[0] + s
	while t_game[0] < t1:
		await tree.process_frame


func _shot(view: String, label: String) -> void:
	var path: String = "%s/%s_%02d_%s_%s.png" % [out, base, n, view, label]
	n += 1
	DevHooks.save_viewport(path)
	print("%s shot %s (card '%s')" % [TAG, path, hp.card_text.replace("\n", " / ").left(80)])


static func _flat(v: Vector3, up: Vector3) -> Vector3:
	var u: Vector3 = up.normalized()
	var f: Vector3 = v - u * v.dot(u)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func _find_so(nd: Node) -> SliceOrbit:
	if nd is SliceOrbit:
		return nd
	for c: Node in nd.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null
