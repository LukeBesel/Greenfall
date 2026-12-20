extends Node
## [O223] A timed local job (a WorldEvents event, systems/events.gd) that runs out while Lumi is in
## transit. Real game (--fresh --orbit, Verdance), production calls only:
##   WorldEvents.start(id, true) / _process, OrbitSites.hop_to (HubHop.hop_with, the rocket hop:
##   the fast travel inside a planet), HoverSled.mount() + boost (the physical return).
## Cases (--o223-case=):
##   hop    start the event, hop home -> pad K, hop back K -> home (fast travel out and back)
##   ride   start the event, ride the sled home -> pad K and back to the event (physical)
##   spawn  no event; the scheduler is due as the hop starts: where does the new event start?
## Prints "[o223] ..." lines.

var so: Node
var w: Node
var p: Patch
var ev: Node
var sled: HoverSled
var inp: FeelProbe.FeelInput
var kase: String = "hop"
var event_id: String = "supply_drop"
var target: int = -1
var game_t: float = 0.0
var ended: Array = []
var started: Array = []


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o223-case="):
			kase = a.split("=")[1]
		elif a.begins_with("--o223-event="):
			event_id = a.split("=")[1]
		elif a.begins_with("--o223-pad="):
			target = int(a.split("=")[1])
	_run.call_deferred()


func _process(delta: float) -> void:
	game_t += delta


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


func _left() -> float:
	var a: Dictionary = ev.get("active")
	return float(a.get("left", -1.0)) if not a.is_empty() else -1.0


func _ev_pos() -> Variant:
	var a: Dictionary = ev.get("active")
	return a.get("pos") if not a.is_empty() else null


func _run() -> void:
	for k: int in 400000:
		await get_tree().process_frame
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null:
				break
	if so == null or w == null:
		print("[o223] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(240)
	p = w.get("patch")
	ev = w.get("events")
	sled = so.get("sites").sled
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	ev.connect("event_ended", func(id: String, handled: bool) -> void:
		ended.append({"id": id, "handled": handled, "t": snappedf(game_t, 0.01), "hop_flying": bool(so.get("sites").hop.flying), "lumi": _fmt(p.global_position)}))
	ev.connect("event_started", func(id: String) -> void:
		started.append({"id": id, "t": snappedf(game_t, 0.01), "hop_flying": bool(so.get("sites").hop.flying), "lumi": _fmt(p.global_position), "pos": _fmt(_ev_pos())}))
	var sm: SiteManager = so.get("sites").sm
	if target < 0:
		var best: float = INF
		for i: int in range(1, sm.sites.size()):
			var d: float = sm.pad_xf(0).origin.distance_to(sm.pad_xf(i).origin)
			if d < best:
				best = d
				target = i
	var pad_d: float = sm.pad_xf(0).origin.distance_to(sm.pad_xf(target).origin)
	print("[o223] case %s event %s, home -> pad %d (%s) %.0f m straight" % [kase, event_id, target, HubPlan.hub_name(PlanetCfg.current_or(), target), pad_d])
	await call("_case_" + kase, sm)
	print("[o223] ended " + JSON.stringify(ended))
	print("[o223] started " + JSON.stringify(started))
	get_tree().quit(0)


func _fmt(v: Variant) -> Variant:
	if v is Vector3:
		var x: Vector3 = v
		return [snappedf(x.x, 0.1), snappedf(x.y, 0.1), snappedf(x.z, 0.1)]
	return v


func _start_event() -> bool:
	var ok: bool = bool(ev.call("start", event_id, true))
	print("[o223] start %s: %s, left %.2f, pos %s, lumi %s" % [event_id, str(ok), _left(), str(_fmt(_ev_pos())), str(_fmt(p.global_position))])
	return ok


func _hop(sm: SiteManager, to: int) -> Dictionary:
	var l0: float = _left()
	var t0: float = game_t
	var ok: bool = await so.get("sites").hop_to(to)
	var r: Dictionary = {"to": to, "ok": ok, "game_s": snappedf(game_t - t0, 0.01), "left_before": snappedf(l0, 0.01), "left_after": snappedf(_left(), 0.01),
		"lumi_to_event_m": roundi(p.global_position.distance_to(_ev_pos())) if _ev_pos() is Vector3 else -1}
	print("[o223] hop " + JSON.stringify(r))
	return r


func _case_hop(sm: SiteManager) -> void:
	if not _start_event():
		return
	await _ticks(60)
	await _hop(sm, target)
	await _ticks(60)
	await _hop(sm, 0)
	print("[o223] back home by hop: game %.2f s since the start, left %.2f, active %s" % [game_t, _left(), str(not (ev.get("active") as Dictionary).is_empty())])


func _drive_to(dest: Vector3, stop_m: float, limit_s: float) -> float:
	var t: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var R: float = dest.length()
	while t < limit_s:
		var pos: Vector3 = p.global_position
		var u: Vector3 = pos.normalized()
		if u.angle_to(dest.normalized()) * R < stop_m:
			return t
		var to: Vector3 = dest - pos
		inp.stick = (to - u * to.dot(u)).normalized()
		inp.boost = true
		await get_tree().physics_frame
		t += dt
	return -1.0


func _case_ride(sm: SiteManager) -> void:
	if not _start_event():
		return
	await _ticks(60)
	var ev_at: Vector3 = _ev_pos() if _ev_pos() is Vector3 else p.global_position
	GameState.upgrades[HoverSled.UPGRADE_ID] = maxi(HoverSled.owned_tier(), 1)
	sled.global_position = p.global_position
	sled.mount()
	var l0: float = _left()
	var t_out: float = await _drive_to(sm.pad_xf(target).origin, 30.0, 400.0)
	print("[o223] ride out: %.2f s, left %.2f -> %.2f" % [t_out, l0, _left()])
	var l1: float = _left()
	var t_back: float = await _drive_to(ev_at, 12.0, 400.0)
	inp.stick = Vector3.ZERO
	print("[o223] ride back to the event: %.2f s, left %.2f -> %.2f, active %s" % [t_back, l1, _left(), str(not (ev.get("active") as Dictionary).is_empty())])


func _case_spawn(sm: SiteManager) -> void:
	if not (ev.get("active") as Dictionary).is_empty():
		ev.call("cancel")
	GameState.stats["hexes_cleaned"] = maxi(int(GameState.stats.get("hexes_cleaned", 0)), 5)
	var st: Dictionary = ev.call("persist_state")
	st["next_in"] = 2.0  # due 2 s into the flight
	print("[o223] spawn: next_in 2.0 s, home pad %s, dest pad %s" % [str(_fmt(sm.pad_xf(0).origin)), str(_fmt(sm.pad_xf(target).origin))])
	await _hop(sm, target)
	var pos: Variant = _ev_pos()
	if pos is Vector3:
		print("[o223] spawn: event %s at %s: %.0f m from the home pad, %.0f m from the destination pad, %.0f m from Lumi now" % [
			str((ev.get("active") as Dictionary).get("id")), str(_fmt(pos)), (pos as Vector3).distance_to(sm.pad_xf(0).origin),
			(pos as Vector3).distance_to(sm.pad_xf(target).origin), (pos as Vector3).distance_to(p.global_position)])
	else:
		print("[o223] spawn: active %s (no position)" % str((ev.get("active") as Dictionary).get("id", "none")))


## The job runs out in the air: 5 s left as the hop starts.
func _case_endhop(sm: SiteManager) -> void:
	if not _start_event():
		return
	await _ticks(30)
	(ev.get("active") as Dictionary)["left"] = 5.0
	var cubes0: float = GameState.get_currency("cubes").to_float()
	var done0: Variant = (ev.call("persist_state") as Dictionary).get("done", {}).duplicate()
	await _hop(sm, target)
	var st: Dictionary = ev.call("persist_state")
	print("[o223] endhop: active %s, next_in %.1f, recent %s, done %s -> %s, cubes %.1f -> %.1f, saved active %s" % [
		str(not (ev.get("active") as Dictionary).is_empty()), float(st.get("next_in", -1)), str(st.get("recent", [])), str(done0), str(st.get("done", {})),
		cubes0, GameState.get_currency("cubes").to_float(), str(st.has("active"))])
