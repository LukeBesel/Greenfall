extends Node
## O144 driver (see guide_probe.gd). States (Bellford story on Verdance):
##   S1 bridge broken, card "Clean the west bank" (wend_approach), nothing cleaned
##   S2 bridge broken, west at the repair quota and the Parts paid in: "Repair the Wend Bridge"
##   S3 bridge fixed, west at its goal: "Clean the east bank"
##   S4 bridge fixed, legacy route, east at its goal, west at the repair quota: "Clean the west bank"
##   S5 bridge fixed, both banks done: "Walk to Garden Row"
## For each start point (site grid around the bridge, both banks, land only) Lumi is moved in 4 m steps
## along what the player is shown (Objectives.waypoint_target, the route badge's Waypoint.walk_heading,
## Waypoint.compass_turn), sliding up to 75 degrees along a shore. Ends: arrived (within 6 m of the guide's
## target), stuck, no target, or 3.8 km walked. The walked length is compared with the shortest
## traversable path (land hexes, plus the deck when repaired) to where the guide ended.
## Lines: [o144] ...

const STEP := 4.0
const MAX_STEPS := 950

var _state := "S1"
var _phase := "make"
var _fails := 0
var _trav := {}
var _within := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o144-state="):
			_state = a.trim_prefix("--o144-state=")
		elif a.begins_with("--o144-phase="):
			_phase = a.trim_prefix("--o144-phase=")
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
	var t := 0.0
	while _world() == null or Bellford.inst == null or Homeward.current_planet() != 0:
		await _wait(0.5)
		t += 0.5
		if t > 600.0:
			print("[o144] FAIL no Verdance world with Bellford after 600 s")
			get_tree().quit(1)
			return
	var w := _world()
	if bool(w.get("building")):
		await w.built
	await Loader.wait_done()
	await _wait(4.0)
	var ob := w.get("objectives") as Objectives
	var bf := Bellford.inst
	var tut := w.get("tutorial") as Tutorial
	if _phase == "make":
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
		if tut:
			tut.step = Tutorial.STEPS.size()
		WalkTravel._set_story(ob, "hub_fly_2")
		match _state:
			"S2":
				_stage(bf, "west", bf.west_needed())
				GameState.add_currency("parts", BigNum.from_float(float(bf.cost().get("parts", 25))))
			"S3":
				_stage(bf, "west", bf.bank_goal())
				bf._fix(true)
			"S4":
				GameState.flags.erase("wend_local_route")
				bf._measure()
				_stage(bf, "west", bf.west_needed())
				bf._fix(true)
				_stage(bf, "east", bf.bank_goal())
			"S5":
				_stage(bf, "west", bf.bank_goal())
				bf._fix(true)
				_stage(bf, "east", bf.bank_goal())
		await _wait(1.5)
		var ok: bool = get_tree().root.get_node("SaveManager").call("save_game")
		Homeward.save()
		await _wait(1.0)
		print("[o144] %s make: saved %s" % [_state, str(ok)])
	elif tut and not tut.done():
		print("[o144] %s load: restart checklist not done after Continue (step %d)" % [_state, tut.step])
	var card := str(ob.current().get("id", "<none>"))
	print("[o144] %s %s: bridge %s, local route %s, banks west %d/%d east %d/%d, card %s '%s'" % [_state, _phase, "fixed" if Bellford.bridge_fixed() else "broken",
		str(bf.local_route()), bf.totals.west.x, bf.totals.west.y, bf.totals.east.x, bf.totals.east.y, card, tr(str(ob.current().get("text", "")))])
	_graph(bf)
	var p := w.get("patch") as Patch
	var N: Vector2 = bf.geo["N"]
	var T: Vector2 = bf.geo["T"]
	var idx := 0
	var stats := {"arrived": 0, "stuck": 0, "no target": 0, "too long": 0, "detour": 0}
	for u: float in [-120.0, -40.0, 40.0, 120.0, 150.0, 255.0, 300.0, 360.0, 440.0]:
		for v: float in [-240.0, -120.0, 0.0, 120.0, 240.0]:
			var start: Vector3 = bf.world_at(N * u + T * v)
			var c: int = bf.so.globe.grid.cell_at_exact(start)
			if not _trav.has(c) or Bellford.deck_at(start):
				continue
			idx += 1
			var r: Dictionary = _follow(w, ob, p, bf, start)
			var end_c: int = bf.so.globe.grid.cell_at_exact(r.goal)
			var best: float = _shortest(bf, c, end_c)
			var ratio: float = float(r.length) / maxf(best, 1.0) if best < INF else INF
			if r.how != "arrived" and best == INF:
				r.what = str(r.what) + " (no walkable path to that point at all)"
			var bad := ""
			if r.how != "arrived":
				bad = r.how
			elif best == INF:
				bad = "no traversable path to the guide's end"
			elif ratio > 1.5 and float(r.length) - best > 100.0:
				bad = "detour"
			stats[r.how if r.how != "arrived" or bad == "" else bad] = int(stats.get(r.how if r.how != "arrived" or bad == "" else bad, 0)) + 1
			print("[o144] %s %s start %02d (u %.0f v %.0f, %s bank): %s at (u %.0f v %.0f) %s, walked %.0f m (%d slides), shortest %s, ratio %.2f%s" % [_state, _phase, idx, u, v,
				"east" if Bellford.on_east(start) else "west", r.how, _u(bf, r.end_pos), _v(bf, r.end_pos), r.what, r.length, r.slides,
				("%.0f m" % best) if best < INF else "none", ratio, (" FLAG " + bad) if bad != "" else ""])
	print("[o144] %s %s summary: %d starts, %s" % [_state, _phase, idx, str(stats)])
	print("[o144] DONE")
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


func _graph(bf: Bellford) -> void:
	var g := bf.so.globe
	_trav.clear()
	_within.clear()
	for c: int in g.grid.cells_within(bf.geo["c0"], 3200.0):
		_within[c] = true
		var at: Vector3 = g.terrain.ground(g.grid.centers[c])
		if g.cells.state[c] != 5 or Bellford.deck_at(at):
			_trav[c] = true
	# The deck is 7 m wide and can miss hex centres: add every hex it passes over, sampled every 2 m.
	if Bellford.bridge_fixed():
		var a := float(bf.geo["bridge"]["a"])
		var b := float(bf.geo["bridge"]["b"])
		var s := a
		while s <= b:
			_trav[g.grid.cell_at_exact(bf.world_at(bf.geo["N"] * s))] = true
			s += 2.0


func _shortest(bf: Bellford, from: int, to: int) -> float:
	if from == to:
		return 0.0
	var grid := bf.so.globe.grid
	var dist := {from: 0.0}
	var open: Array = [[0.0, from]]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i: int in open.size():
			if float(open[i][0]) < float(open[bi][0]):
				bi = i
		var cur: Array = open[bi]
		open.remove_at(bi)
		var c: int = cur[1]
		if done.has(c):
			continue
		done[c] = true
		if c == to:
			return float(cur[0])
		for nb: int in grid.neighbors(c):
			if nb < 0 or not _trav.has(nb) or done.has(nb):
				continue
			var nd: float = float(cur[0]) + grid.distance_m(c, nb)
			if nd < float(dist.get(nb, INF)):
				dist[nb] = nd
				open.append([nd, nb])
	return INF


func _follow(w: Node, ob: Objectives, p: Patch, bf: Bellford, start: Vector3) -> Dictionary:
	var g := bf.so.globe
	var pos := start
	var length := 0.0
	var slides := 0
	var aim: Variant = null
	var closest := INF
	for i: int in MAX_STEPS:
		var up: Vector3 = pos.normalized()
		p.global_position = pos + up * 0.6
		if i % 3 == 0:
			ob._refresh()
		aim = ob.waypoint_target()
		if not (aim is Vector3):
			# No beam: the outlined hex is on screen (the outline guides), or Lumi stands in work.
			if ob.target_hex >= 0:
				aim = (w.get("field") as HexField).hex_center(ob.target_hex)
			elif str(ob.step_target(ob.current()).get("to", "")) == "hex":
				return {"how": "arrived", "end_pos": pos, "length": length, "slides": slides, "what": "%s/work here" % str(ob.current().get("id", "")), "goal": pos}
			else:
				return {"how": "no target", "end_pos": pos, "length": length, "slides": slides, "what": str(ob.current().get("id", "")), "goal": pos}
		var goal: Vector3 = aim
		if pos.distance_to(goal) < 6.0:
			return {"how": "arrived", "end_pos": pos, "length": length, "slides": slides, "what": _what(ob, goal), "goal": goal}
		var head: Vector3 = Waypoint.compass_turn(pos, ob.waypoint.walk_heading(pos, goal))
		var d: Vector3 = head - pos
		d -= up * d.dot(up)
		if d.length() < 0.01:
			d = goal - pos
			d -= up * d.dot(up)
		d = d.normalized()
		var moved := false
		for ang: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0]:
			var dd: Vector3 = d.rotated(up, deg_to_rad(ang))
			var np: Vector3 = g.terrain.ground((pos + dd * STEP).normalized())
			var nc: int = g.grid.cell_at_exact(np)
			if g.cells.state[nc] != 5 or Bellford.deck_at(np):
				pos = np
				length += STEP
				moved = true
				if ang != 0.0:
					slides += 1
				break
		if not moved:
			return {"how": "stuck", "end_pos": pos, "length": length, "slides": slides, "what": "at water, guide to (u %.0f v %.0f) %s" % [_u(bf, goal), _v(bf, goal), _what(ob, goal)], "goal": goal}
		closest = minf(closest, pos.distance_to(goal))
	return {"how": "too long", "end_pos": pos, "length": length, "slides": slides, "goal": aim if aim is Vector3 else pos,
		"what": "guide to (u %.0f v %.0f) %s, came within %.1f m" % [_u(bf, aim), _v(bf, aim), _what(ob, aim), closest] if aim is Vector3 else ""}


func _what(ob: Objectives, goal: Vector3) -> String:
	var st: Dictionary = ob.step_target(ob.current())
	return "%s/%s" % [str(ob.current().get("id", "")), str(st.get("to", ""))]


func _u(bf: Bellford, pos: Vector3) -> float:
	return BellfordRiver.to_site(bf.geo, pos.normalized()).dot(bf.geo["N"])


func _v(bf: Bellford, pos: Vector3) -> float:
	return BellfordRiver.to_site(bf.geo, pos.normalized()).dot(bf.geo["T"])
