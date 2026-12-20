extends Node
## O225 driver. Fresh Verdance, the story card put on "Walk to Garden Row" (hub_fly_2, walk_to 2;
## staged: Objectives.step set, tutorial marked done). Lumi starts 20 m out of home towards Garden
## Row and holds the stick (world space, FeelProbe.FeelInput) along the great circle THROUGH Garden
## Row's pad to a point `past` metres beyond it, walking or on the production HoverSled at tier 1-3,
## boost held or not. The objective trigger is real: HubFrame enters a hub within WAKE_M (220 m) once
## its prefab is built, HubPurpose._enter (0.5 s poll) marks it seen and counts hubs_seen.
## Recorded every physics frame: distance to the pad, HubFrame.hub, prefab built, seen, the card, and
## the beam (Objectives.waypoint_target) against the direction of travel. A route reversal = the beam
## turning from ahead (cos > 0.3) to behind (cos < -0.3) while Lumi moves. Lines: [o225] ...

var _mode := "sled3"
var _boost := true
var _past := 700.0
var _offset := 0.0
var so: Node
var w: Node
var p: Patch
var inp: FeelProbe.FeelInput


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o225-mode="):
			_mode = a.trim_prefix("--o225-mode=")
		elif a.begins_with("--o225-boost="):
			_boost = a.trim_prefix("--o225-boost=") != "0"
		elif a.begins_with("--o225-offset="):
			_offset = float(a.trim_prefix("--o225-offset="))
		elif a.begins_with("--o225-past="):
			_past = float(a.trim_prefix("--o225-past="))
	_run.call_deferred()


func _find_so(n: Node) -> Node:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: Node = _find_so(c)
		if r:
			return r
	return null


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _run() -> void:
	for k: int in 400000:
		await get_tree().process_frame
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null and w.get("objectives") != null:
				break
	if so == null or w == null:
		print("[o225] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(240)
	p = w.get("patch")
	var sites: OrbitSites = so.get("sites")
	var sm: SiteManager = sites.sm
	var ob: Objectives = w.get("objectives")
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	GameState.flags["onboard_brief"] = true
	# Staged as O144's S5: both Wend banks at their goal, the bridge repaired, the card on hub_fly_2.
	var bf := Bellford.inst
	WalkTravel._set_story(ob, "hub_fly_2")
	if bf:
		_stage(bf, "west", bf.bank_goal())
		bf._fix(true)
		_stage(bf, "east", bf.bank_goal())
	await _ticks(120)
	var target: int = ob.plan_site(2)
	var R: float = float(so.get("globe").get("grid").radius_m)
	var home: Vector3 = (sm.sites[0]["transform"] as Transform3D).origin
	var dest: Vector3 = (sm.sites[target]["transform"] as Transform3D).origin
	var axis: Vector3 = home.normalized().cross(dest.normalized()).normalized()
	var gc_home: float = home.normalized().angle_to(dest.normalized()) * R
	var pass_u: Vector3 = (dest.normalized() * R + axis * _offset).normalized()
	var end_u: Vector3 = pass_u.rotated(home.normalized().cross(pass_u).normalized(), _past / R)
	var via := true
	var u0: Vector3 = home.normalized()
	var dir0: Vector3 = (dest - u0 * dest.dot(u0)).normalized()
	p.place_on_sphere(so.get("globe").terrain.ground((home + dir0 * 20.0).normalized()), dir0)
	var sled: HoverSled = sites.sled
	var tier: int = int(_mode.substr(4)) if _mode.begins_with("sled") else 0
	if sled and sled.mounted:
		sled.dismount()
		await _ticks(10)
		p.place_on_sphere(so.get("globe").terrain.ground((home + dir0 * 20.0).normalized()), dir0)
	if tier > 0:
		GameState.upgrades[HoverSled.UPGRADE_ID] = tier
		sled.mount()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	await _ticks(30)
	var hf: HubFrame = so.hub_frame
	print("[o225] offset %.0f m from the pad centre" % _offset)
	print("[o225] mode %s boost %s | target %s (site %d) %.0f m from home, ride on %.0f m past it | card %s '%s'" % [_mode, str(_boost), HubPlan.hub_name("verdance", target), target, gc_home, _past,
		str(ob.current().get("id", "")), tr(str(ob.current().get("text", "")))])
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var t := 0.0
	var prev: Vector3 = p.global_position
	var min_gc := INF
	var seen_t := -1.0
	var seen_gc := -1.0
	var built_t := -1.0
	var built_gc := -1.0
	var hub_t := -1.0
	var max_v := 0.0
	var ahead := false
	var reversals: Array = []
	var step_done_t := -1.0
	var last_sig := ""
	var slow := 0.0
	var stuck := false
	var passed := false
	while t < 300.0:
		var pos: Vector3 = p.global_position
		var u: Vector3 = pos.normalized()
		var gc_end: float = u.angle_to(end_u) * R
		if gc_end < 30.0:
			break
		if via and u.angle_to(pass_u) * R < 25.0:
			via = false
		var to: Vector3 = (pass_u if via else end_u) * R - pos
		inp.stick = (to - u * to.dot(u)).normalized()
		inp.boost = _boost
		await get_tree().physics_frame
		t += dt
		var np: Vector3 = p.global_position
		var v: float = np.distance_to(prev) / dt
		var mv: Vector3 = np - prev
		prev = np
		max_v = maxf(max_v, v)
		slow = slow + dt if v < 0.8 else 0.0
		if slow > 8.0:
			stuck = true
			break
		var gc: float = np.normalized().angle_to(dest.normalized()) * R
		if gc < min_gc:
			min_gc = gc
		elif gc > min_gc + 5.0:
			passed = true
		var pf: SitePrefab = sm.prefab(target)
		if built_t < 0.0 and pf != null and pf.is_built:
			built_t = t
			built_gc = gc
		if hub_t < 0.0 and hf and hf.hub == target:
			hub_t = t
		if seen_t < 0.0 and HubPlan.seen(target):
			seen_t = t
			seen_gc = gc
		if step_done_t < 0.0 and str(ob.current().get("id", "")) != "hub_fly_2":
			step_done_t = t
		var aim: Variant = ob.waypoint_target()
		var cosv := 0.0
		if aim is Vector3 and mv.length() > 0.01:
			var a: Vector3 = (aim as Vector3) - np
			var un: Vector3 = np.normalized()
			var at_: Vector3 = (a - un * a.dot(un))
			var mt: Vector3 = (mv - un * mv.dot(un))
			if at_.length() > 1.0 and mt.length() > 0.001:
				cosv = at_.normalized().dot(mt.normalized())
				if cosv > 0.3:
					ahead = true
				elif cosv < -0.3 and ahead:
					ahead = false
					reversals.append([snappedf(t, 0.01), roundi(gc), "passed" if passed else "before the pad", str(ob.current().get("id", ""))])
		var sig := "card %s | hub %d | prefab %s | seen %s | beam %s" % [str(ob.current().get("id", "")), hf.hub if hf else -9, "built" if pf != null and pf.is_built else ("building" if pf != null else "none"),
			str(HubPlan.seen(target)), ("ahead" if cosv > 0.3 else ("BEHIND" if cosv < -0.3 else "side/none"))]
		if sig != last_sig:
			print("[o225]   +%.2f s, %.0f m from the pad, %.1f m/s: %s" % [t, gc, v, sig])
			last_sig = sig
	inp.stick = Vector3.ZERO
	inp.boost = false
	await _ticks(600)
	var row := {"offset_m": _offset, "mode": _mode, "boost": _boost, "past_m": _past, "t_s": snappedf(t, 0.01), "max_v": snappedf(max_v, 0.1), "closest_m": roundi(min_gc), "stuck": stuck,
		"prefab_built_t": snappedf(built_t, 0.01), "prefab_built_at_m": roundi(built_gc), "hubframe_t": snappedf(hub_t, 0.01), "seen_t": snappedf(seen_t, 0.01), "seen_at_m": roundi(seen_gc),
		"step_done_t": snappedf(step_done_t, 0.01), "seen_after_10s_stop": HubPlan.seen(target), "hubs_seen": int(GameState.stats.get("hubs_seen", 0)),
		"card_end": str(ob.current().get("id", "")), "reversals": reversals, "walk_left_m": roundi(ob.walk_left_m(ob.current())) if ob.current().has("walk_to") else -1}
	print("[o225] result " + JSON.stringify(row))
	get_tree().quit(0)


func _stage(bf: Bellford, bank: String, threshold: float) -> void:
	bf._measure()
	var cells: SphereCells = bf.so.globe.cells
	var counts: Vector2i = bf.totals[bank]
	var left := ceili(threshold * counts.y) - counts.x
	var pool: PackedInt32Array = bf.west_cells if bank == "west" else bf.east_cells
	for c: int in pool:
		if left <= 0:
			break
		if cells.is_dirty(c) and not cells.has_flag(c, SphereCells.F_HUB) and cells.state[c] != 5:
			SphereWork.write_cell(cells, bf.so.globe.field, c, 0.0)
			left -= 1
	bf._measure()
