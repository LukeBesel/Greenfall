extends Node
## O145 driver (see arrive_probe.gd). On each planet of the route, for up to HUBS unseen hubs (main
## and optional alternating), one of three cleanup histories, then a real rocket hop (OrbitSites.hop_to):
##   FULL     the whole region is cleaned by the crew write (SphereWork.write_cell) before Lumi lands
##   ONE      every dirty land hex but one is cleaned before Lumi lands
##   RETURN   Lumi lands first (the base is recorded), hops home, the crew finishes the region, Lumi returns
## After the landing, sampled every 0.25 s for 8 s: the town's step list (HubPurpose.current_step),
## the local card (purpose.card_text), the story card, the beam (Objectives.waypoint_target and what it
## stands on). The first required action is the first local step not done. FAIL when the game asks to
## clean a spotless region, a cleanup count disagrees with the dirty hexes left, the beam outlines a
## hex when none is left, or no actionable instruction appears within 8 s.
## Lines: [o145] ...

const HUBS := 4

var _route: Array[int] = []
var _modes: Array = ["FULL", "ONE", "RETURN"]
var _leg := 0
var _fails := 0
var _cases := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o145-route="):
			for s: String in a.trim_prefix("--o145-route=").split(","):
				_route.append(int(s))
		elif a.begins_with("--o145-modes="):
			_modes = Array(a.trim_prefix("--o145-modes=").split(","))
	_run.call_deferred()


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null and s.get("objectives") != null else null


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _settled() -> bool:
	var w := _world()
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight"))


func _run() -> void:
	var t := 0.0
	while not _settled():
		await _wait(0.5)
		t += 0.5
		if t > 600.0:
			print("[o145] FAIL no world")
			get_tree().quit(1)
			return
	await _wait(4.0)
	for to: int in _route:
		if Homeward.current_planet() != to:
			var w := _world()
			var why := SystemMap.launch_blocker(w, to)
			if why != "":
				print("[o145] FAIL launch to %s blocked: %s" % [Homeward.planet_name(to), why])
				continue
			HomewardDirector.launch_planet(w, to)
			await _wait(3.0)
			t = 0.0
			while not (_settled() and Homeward.current_planet() == to):
				await _wait(0.5)
				t += 0.5
				if t > 600.0:
					print("[o145] FAIL no landing on %s" % Homeward.planet_name(to))
					get_tree().quit(1)
					return
			await _wait(6.0)
		await _planet()
	print("[o145] DONE cases=%d fails=%d" % [_cases, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _planet() -> void:
	var w := _world()
	var os_ := OrbitSites.of(w)
	var p := os_.purpose.planet
	var main: Array[int] = []
	var opt: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if HubPlan.is_home(p, s) or HubPlan.seen(s) or HubPlan.woken(s):
			continue
		(main if HubPlan.is_main(p, s) else opt).append(s)
	var picks: Array[int] = []
	while picks.size() < HUBS and (not main.is_empty() or not opt.is_empty()):
		if not main.is_empty():
			picks.append(main.pop_front())
		if picks.size() < HUBS and not opt.is_empty():
			picks.append(opt.pop_front())
	print("[o145] %s: unseen hubs tried %s" % [p, str(picks.map(func(s: int) -> String: return "%s (%s)" % [HubPlan.hub_name(p, s), "main" if HubPlan.is_main(p, s) else "optional"]))])
	for k: int in picks.size():
		await _case(p, picks[k], str(_modes[k % _modes.size()]))


var _left_cell := -1


func _clean_region(i: int, leave: int) -> int:
	var w := _world()
	var sm := OrbitSites.of(w).sm
	var g: OrbitPlanet = OrbitSites.of(w).so.globe
	var dirty: Array[int] = []
	for c: int in sm.regions[i]:
		if g.cells.state[c] != 5 and not g.cells.has_flag(c, SphereCells.F_HUB) and g.cells.is_dirty(c):
			dirty.append(c)
	# ONE: keep the hex farthest from the pad, the hardest one to find.
	var pad: Vector3 = sm.pad_xf(i).origin
	dirty.sort_custom(func(a: int, b: int) -> bool: return g.grid.centers[a].distance_to(pad.normalized()) < g.grid.centers[b].distance_to(pad.normalized()))
	_left_cell = dirty[dirty.size() - 1] if leave > 0 and not dirty.is_empty() else -1
	var n := 0
	for k: int in dirty.size() - leave:
		var crew: SphereCrew = SphereCrew.active
		if crew != null:
			crew.work_cell(dirty[k], 0.0)
		else:
			SphereWork.write_cell(g.cells, g.field, dirty[k], 0.0)
		n += 1
	return n


func _hop(i: int) -> bool:
	var os_ := OrbitSites.of(_world())
	var ok := false
	for attempt: int in 5:
		ok = await os_.hop_to(i)
		if ok:
			break
		await _wait(2.0)
	var t := 0.0
	while not _settled() and t < 120.0:
		await _wait(0.25)
		t += 0.25
	return ok and os_.sm.nearest == i


func _case(p: String, i: int, mode: String) -> void:
	_cases += 1
	var os_ := OrbitSites.of(_world())
	var name := HubPlan.hub_name(p, i)
	var chain: Array = HubPlan.chain(p, i).map(func(s: Dictionary) -> String: return str(s["do"]))
	if mode == "RETURN":
		if not await _hop(i):
			_fail("%s %s: first hop refused" % [p, name])
			return
		await _wait(2.0)
		var before := os_.purpose.current_step(i)
		print("[o145] %s %s RETURN first visit: step %s, card '%s'" % [p, name, _step(before), os_.purpose.card_text.replace("\n", " / ")])
		if not await _hop(0):
			_fail("%s: hop home refused" % p)
			return
		await _wait(2.0)
	_left_cell = -1
	var cleaned := _clean_region(i, 1 if mode == "ONE" else 0)
	var counts: Vector2i = os_.sm.region_counts(i)
	print("[o145] %s %s (%s, chain %s) %s: crew cleaned %d hexes before the landing, region %d/%d clean" % [p, name, "main" if HubPlan.is_main(p, i) else "optional",
		str(chain), mode, cleaned, counts.x, counts.y])
	if not await _hop(i):
		_fail("%s %s: hop refused" % [p, name])
		return
	var ob := _world().get("objectives") as Objectives
	var first_ok := -1.0
	var last := ""
	var bad := ""
	var tt := 0.0
	while tt <= 15.0:
		var st := os_.purpose.current_step(i)
		var dirty_left: int = os_.sm.region_counts(i).y - os_.sm.region_counts(i).x
		var card := os_.purpose.card_text.replace("\n", " / ")
		var story: Dictionary = ob.current()
		var aim: Variant = ob.waypoint_target()
		var stt: Dictionary = ob.step_target(story)
		var aim_txt := "none"
		if aim is Vector3:
			aim_txt = "%.0f m (%s%s)" % [(aim as Vector3).distance_to((_world().get("patch") as Patch).global_position), str(stt.get("to", "")),
				", outlined hex" if ob.target_hex >= 0 else ""]
		var lumi: Vector3 = (_world().get("patch") as Patch).global_position
		var hex_txt := ""
		if _left_cell >= 0 and dirty_left > 0:
			var hc: Vector3 = (_world().get("field") as HexField).hex_center(_left_cell)
			hex_txt = " | last dirty hex %.0f m away, beam %s it, outlined %s" % [hc.distance_to(lumi), "at" if aim is Vector3 and (aim as Vector3).distance_to(hc) < 12.0 else "not at",
				str(ob.target_hex == _left_cell)] + ", finishable with Lumi's Lift %s (lift %d; laid %s, clearable at lift %d %s, at large %s), %d rings out" % [str(ob._hex_ok(_left_cell)), Pace.lift_class(),
				str(_laid(_left_cell)), Pace.lift_class(), str(Pace.hex_clearable(_world().get("field") as HexField, _left_cell, -1)),
				str(Pace.hex_clearable(_world().get("field") as HexField, _left_cell, Pace.SIZE_LARGE)),
				int(round(hc.distance_to(lumi) / ((_world().get("field") as HexField).hex_size * 1.732)))]
		var g2: OrbitPlanet = os_.so.globe
		var th := ob.target_hex
		var th_txt := "none"
		if th >= 0:
			th_txt = "%d %s region, %s, %.0f m" % [th, "in" if os_.sm.regions[i].has(th) else "OUTSIDE", "dirty" if g2.cells.is_dirty(th) else "clean",
				(_world().get("field") as HexField).hex_center(th).distance_to(lumi)]
		hex_txt += " | target_hex %s | situation '%s' to %s kind %s" % [th_txt, ob.situation.replace("\n", " / "), ob.situation_to, ob.situation_kind]
		var sig := "step %s | card '%s' | story %s '%s' | beam %s%s" % [_step(st), card, str(story.get("id", "")), tr(str(story.get("desc", story.get("text", "")))).replace("\n", " / "), aim_txt, hex_txt]
		if sig != last:
			print("[o145]   +%.2f s dirty hexes left %d: %s" % [tt, dirty_left, sig])
			last = sig
		var doing := str(st.get("do", ""))
		if doing == "clean" and dirty_left == 0:
			bad = "asks to clean a spotless region (%s)" % _step(st)
		elif doing == "clean" and int(st["need"]) - int(st["have"]) > dirty_left:
			bad = "asks for %d more hexes with %d dirty left" % [int(st["need"]) - int(st["have"]), dirty_left]
		if dirty_left == 0 and ob.target_hex >= 0 and os_.sm.regions[i].has(ob.target_hex):
			bad = "outlines hex %d in a spotless region" % ob.target_hex
		if first_ok < 0.0 and card != "" and (doing == "" or card.contains(os_.purpose.step_text(i, st))):
			first_ok = tt
		await _wait(0.25)
		tt += 0.25
	var st_end := os_.purpose.current_step(i)
	print("[o145] %s %s %s result: first required action '%s' shown after %s; can wake %s" % [p, name, mode, os_.purpose.step_text(i, st_end), ("%.2f s" % first_ok) if first_ok >= 0.0 else "never",
		str(os_.purpose.can_wake(i))])
	if bad != "":
		_fail("%s %s %s: %s" % [p, name, mode, bad])
	elif first_ok < 0.0:
		_fail("%s %s %s: no local instruction within 8 s" % [p, name, mode])
	if not await _hop(0):
		_fail("%s: hop home refused" % p)
	await _wait(1.0)


func _laid(h: int) -> bool:
	var mz: Variant = (_world().get("field") as HexField).get("materialized")
	return not (mz is PackedByteArray) or (mz as PackedByteArray)[h] != 0


func _step(d: Dictionary) -> String:
	if d.is_empty():
		return "{} (woken)"
	return "%s %s/%s" % [str(d.get("do", "")), str(d.get("have", "")), str(d.get("need", ""))]


func _fail(msg: String) -> void:
	_fails += 1
	print("[o145] FAIL " + msg)
