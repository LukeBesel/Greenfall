extends Node
## O143 driver (see bridge_probe.gd). Cases:
##   A  new profile (local route): west bank done, east bank one block short; the crew finishes the
##      farthest east block while Lumi is in the middle of the deck walking east. Expect both banks done,
##      the card on the Garden Row walk, and the beam turning Lumi toward Garden Row.
##   B  legacy route (no wend_local_route): west at the repair quota only; same east finish mid-deck.
##      Expect "Clean the west bank" and the beam turning Lumi back west.
##   C  as A, but the crew finishes while Lumi is just off the east ramp.
##   D  as A, but the crew finishes the very block the card has outlined for Lumi on the east bank.
## Lines: [o143] ...; FAIL lines and exit 1 on a failure.

var _case := "A"
var _fails: Array[String] = []
var _toasts: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o143-case="):
			_case = a.trim_prefix("--o143-case=")
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
	_run.call_deferred()


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null and s.get("objectives") != null else null


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	var tree := get_tree()
	var t := 0.0
	while _world() == null or Bellford.inst == null:
		await _wait(0.5)
		t += 0.5
		if t > 600.0:
			_fail("no world with Bellford after 600 s")
			_end()
			return
	var w := _world()
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	if bool(w.get("building")):
		await w.built
	await Loader.wait_done()
	await _wait(4.0)
	# The fixture starts past the Workshop: the restart checklist is done (it reads its flag at load).
	var tut := w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
	if _case == "B":
		GameState.flags.erase("wend_local_route")
	var ob := w.get("objectives") as Objectives
	var p := w.get("patch") as Patch
	var bf := Bellford.inst
	WalkTravel._set_story(ob, "hub_fly_2")
	var crew: SphereCrew = SphereCrew.active
	print("[o143] case %s: local route %s, crew %s, banks west %d/%d east %d/%d, goal %.2f, west_needed %.3f" % [_case, str(bf.local_route()),
		"live" if crew != null else "none", bf.totals.west.x, bf.totals.west.y, bf.totals.east.x, bf.totals.east.y, bf.bank_goal(), bf.west_needed()])
	_stage(bf, "west", bf.west_needed() if _case == "B" else bf.bank_goal(), -1)
	bf._fix(true)
	# East: exactly one block short of the bank goal.
	var need: int = bf._blocks_needed(bf.totals.east.y, bf.bank_goal())
	var cells := bf.so.globe.cells
	var short: int = need - 1 - int(bf.totals.east.x)
	var east_end := bf.world_at(bf.geo["N"] * (float(bf.geo["bridge"]["b"]) + 12.0))
	var ramp_cell := bf.so.globe.grid.cell_at_exact(east_end)
	var dirty: Array[int] = []
	for c: int in bf.east_cells:
		if cells.is_dirty(c) and not cells.has_flag(c, SphereCells.F_HUB) and cells.state[c] != 5:
			dirty.append(c)
	dirty.sort_custom(func(a: int, b: int) -> bool: return bf.so.globe.grid.distance_m(ramp_cell, a) < bf.so.globe.grid.distance_m(ramp_cell, b))
	for i: int in short:
		SphereWork.write_cell(cells, bf.so.globe.field, dirty[i], 0.0)
	bf._measure()
	var remote: int = dirty[dirty.size() - 1]
	await _wait(1.2)
	var card0: String = _card(ob)
	print("[o143] staged: banks west %d/%d east %d/%d (need %d), bridge fixed %s, card %s; remote block %d at %.0f m from the east ramp" % [bf.totals.west.x, bf.totals.west.y,
		bf.totals.east.x, bf.totals.east.y, need, str(Bellford.bridge_fixed()), card0, remote, bf.so.globe.grid.distance_m(ramp_cell, remote)])
	if str(ob.current().get("id", "")) != "wend_east":
		_fail("staging: card is not wend_east (%s)" % card0)
		_end()
		return
	var gr: int = ob.plan_site(2)
	var gr_pos: Vector3 = OrbitSites.of(w).sm.pad_xf(gr).origin
	var gr_east := Bellford.on_east(gr_pos)
	print("[o143] Garden Row (%s) is on the %s bank, %.0f m from the bridge middle" % [HubPlan.hub_name("verdance", gr), "east" if gr_east else "west",
		gr_pos.distance_to(bf.world_at(bf.geo["N"] * 0.5 * (float(bf.geo["bridge"]["a"]) + float(bf.geo["bridge"]["b"]))))])
	# Walk the deck east with real keys.
	var N: Vector2 = bf.geo["N"]
	var a := float(bf.geo["bridge"]["a"])
	var b := float(bf.geo["bridge"]["b"])
	var west_end := bf.world_at(N * (a - 5.0))
	p.place_on_sphere(west_end + west_end.normalized() * 0.4, east_end - west_end)
	await _wait(0.5)
	var fired := false
	var t0 := 0.0
	var clock := 0.0
	var target_cell := remote
	while clock < 60.0 and not fired:
		var s: float = _along(bf, p.global_position)
		var go := east_end
		if _case == "D":
			var st: Dictionary = ob.step_target(ob.current())
			if st.get("to") == "place":
				go = st.pos
			elif ob.target_hex >= 0 and not Bellford.deck_at(p.global_position) and Bellford.on_east(p.global_position):
				target_cell = ob.target_hex
				var hc: Vector3 = (w.get("field") as HexField).hex_center(target_cell)
				if p.global_position.distance_to(hc) < 25.0 or clock > 40.0:
					fired = true
				go = hc
		elif _case == "C":
			fired = s > b + 3.0 and not Bellford.deck_at(p.global_position)
		else:
			fired = Bellford.deck_at(p.global_position) and s > 0.5 * (a + b)
		if fired:
			break
		_steer(p, go)
		await _wait(0.1)
		clock += 0.1
	if not fired:
		_fail("never reached the trigger point (along %.1f m, deck %s)" % [_along(bf, p.global_position), str(Bellford.deck_at(p.global_position))])
		WalkJourney._release()
		_end()
		return
	var lumi_at: float = _along(bf, p.global_position)
	var gone := -1.0
	if crew != null:
		gone = crew.work_cell(target_cell, 0.0)
	else:
		SphereWork.write_cell(cells, bf.so.globe.field, target_cell, 0.0)
	print("[o143] crew finished block %d (%s) with Lumi at %.1f m along the bridge axis (deck %s, deck spans %.1f..%.1f), still walking east; card %s; toasts so far %d" % [target_cell,
		"crew.work_cell" if crew != null else "SphereWork.write_cell", lumi_at, str(Bellford.deck_at(p.global_position)), a, b, _card(ob), _toasts.size()])
	bf._measure()
	print("[o143] block %d: in east bank %s, ramp cell %s, dirty after the crew write %s (junk %.3f, state %d), east now %d/%d" % [target_cell, str(bf.east_cells.has(target_cell)),
		str(bf._ramp_cells.has(target_cell)), str(cells.is_dirty(target_cell)), cells.junk[target_cell], cells.state[target_cell], bf.totals.east.x, bf.totals.east.y])
	var toasts0 := _toasts.size()
	var step0 := ob.step
	var want := "wend_west" if _case == "B" else "hub_fly_2"
	var want_east := false if _case == "B" else gr_east
	var changed_at := -1.0
	var turned_at := -1.0
	var last := ""
	var tt := 0.0
	# 1 s more of walking east (the player has not reacted), then follow the beam for 69 s.
	while tt < 70.0:
		var card: String = _card(ob)
		var aim: Variant = ob.waypoint_target()
		var aim_s: float = _along(bf, aim) if aim is Vector3 else NAN
		var lumi_s: float = _along(bf, p.global_position)
		var toward := "?"
		if aim is Vector3:
			toward = "east" if aim_s > lumi_s + 0.5 else ("west" if aim_s < lumi_s - 0.5 else "here")
		var stt: Dictionary = ob.step_target(ob.current())
		var stp: Variant = stt.get("pos", null)
		var sit := "%s/%s" % [ob.situation, ob.situation_to]
		var sig := "%s | beam %s | %s | %s" % [card, toward, sit, str(stt.get("to", ""))]
		if sig != last:
			print("[o143] +%.2f s Lumi %.1f m (deck %s, %s bank): %s, beam at %.1f m (situation '%s', step target %s %s); banks flag %s; toasts %s" % [tt, lumi_s, str(Bellford.deck_at(p.global_position)),
				"east" if Bellford.on_east(p.global_position) else "west", card, aim_s, sit, str(stt.get("to", "")), ("%.1f m" % _along(bf, stp)) if stp is Vector3 else "-",
				str(GameState.flags.get(Bellford.FLAG_BANKS, false)), str(_toasts.slice(toasts0))])
			last = sig
		if changed_at < 0.0 and str(ob.current().get("id", "")) == want:
			changed_at = tt
		if changed_at >= 0.0 and turned_at < 0.0 and toward == ("east" if want_east else "west"):
			turned_at = tt
		if ob.step < step0:
			_fail("card step went back %d -> %d" % [step0, ob.step])
		if tt < 1.0:
			_steer(p, east_end)
		elif aim is Vector3:
			# What the HUD shows the player: the route badge's road heading (Waypoint.walk_heading,
			# walks over 150 m) bent by the compass across the Wend (Waypoint.compass_turn).
			var road: Vector3 = ob.waypoint.walk_heading(p.global_position, aim)
			var head: Vector3 = Waypoint.compass_turn(p.global_position, road)
			if fmod(tt, 5.0) < 0.1:
				print("[o143]   +%.1f s Lumi %.1f m %s bank: route badge heads to %.1f m, compass to %.1f m" % [tt, lumi_s, "east" if Bellford.on_east(p.global_position) else "west",
					_along(bf, road), _along(bf, head)])
			_steer(p, head)
		else:
			WalkJourney._release()
		await _wait(0.1)
		tt += 0.1
	WalkJourney._release()
	await _wait(0.5)
	var end_s: float = _along(bf, p.global_position)
	var banks_toasts: Array[String] = _toasts.filter(func(s: String) -> bool: return s == tr("Rocket parts recovered from both banks."))
	print("[o143] end: card %s, Lumi %.1f m (%s bank, deck %s, water %s), changed after %.2f s, beam turned after %.2f s, both-banks toasts %d, step %d -> %d" % [_card(ob), end_s,
		"east" if Bellford.on_east(p.global_position) else "west", str(Bellford.deck_at(p.global_position)), str(p.call("_water_at", p.global_position)), changed_at, turned_at,
		banks_toasts.size(), step0, ob.step])
	if changed_at < 0.0:
		_fail("card never became %s" % want)
	elif changed_at > 3.5:
		_fail("card took %.2f s to become %s" % [changed_at, want])
	if turned_at < 0.0:
		_fail("beam never turned %s" % ("east" if want_east else "west"))
	elif turned_at > 4.0:
		_fail("beam took %.2f s to turn" % turned_at)
	if banks_toasts.size() != (0 if _case == "B" else 1):
		_fail("both-banks toast %d times" % banks_toasts.size())
	if Bellford.deck_at(p.global_position) or bool(p.call("_water_at", p.global_position)):
		_fail("Lumi ends on the deck or in water")
	if _case != "B" and Bellford.on_east(p.global_position) != gr_east:
		_fail("Lumi did not come off the bridge toward Garden Row")
	if _case == "B" and Bellford.on_east(p.global_position):
		_fail("Lumi is still on the east bank with the west bank card")
	_end()


## Stage a bank's cleanup with SphereWork.write_cell (SphereCells and the SphereField ledger, as
## the crews write it; WalkBellford.clear_for_test sets SphereCells only, which leaves the ledger
## dirty and lets the card outline an already counted block).
func _stage(bf: Bellford, bank: String, threshold: float, _skip: int) -> void:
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


func _steer(p: Patch, to: Vector3) -> void:
	var u: Vector3 = p.global_position.normalized()
	var d: Vector3 = to - p.global_position
	d -= u * d.dot(u)
	if d.length() < 1.5:
		WalkJourney._release()
		return
	WalkJourney._keys(p, d.normalized())


func _along(bf: Bellford, pos: Vector3) -> float:
	return BellfordRiver.to_site(bf.geo, pos.normalized()).dot(bf.geo["N"])


func _card(ob: Objectives) -> String:
	var d: Dictionary = ob.current()
	var pr: Array = ob.progress(false, d)
	return "%s '%s' %s" % [str(d.get("id", "<none>")), tr(str(d.get("text", ""))), str(pr[1]) if pr.size() > 1 else ""]


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[o143] FAIL " + msg)


func _end() -> void:
	print("[o143] DONE case %s fails=%d" % [_case, _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
