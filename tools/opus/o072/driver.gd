extends Node
## [O072] Broken Wend Bridge during a distant goal, Lumi on both banks.
## Added by tools/opus/o072/launch.gd once the fresh world has built. For each bridge state
## (down, up, down again, up again) and each objective state it stands Lumi at fixed points on
## both banks and records what every direction channel aims at:
##   beam   Objectives.waypoint_target()        (the purple beacon)
##   juno   Objectives.guide_target() and Juno's first floor mark (GlimRoute.guide / road_turn, as
##          systems/glim/glim_projection.gd builds it)
##   route  Waypoint.walk_heading(here, beam)    (route badge / compass route needle)
##   home   Waypoint.compass_turn(here, home)    (home badge / compass house)
##   walk   GlimRoute.road_turn(here, Garden Row pad) (the distant walk's bearing, hub_fly_2)
## A first-step aim (route, juno mark, walk, home) is ILLEGAL when the straight line from Lumi to it
## crosses water (Bellford._dry_line). A far target (beam) is noted as ACROSS when it stands on the
## other bank while the bridge is down. Restoration: the up/down/up passes must give equal aims.

var _out := ""
var _w: Node
var _ob: Objectives
var _p: Patch
var _wp: Waypoint
var _route: RefCounted
var _rows: Array = []
var _notes: Array[String] = []
var done := false
var _only: Array = []
var _walk := false
var _limit := 4500.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o072-out="):
			_out = a.trim_prefix("--o072-out=")
		elif a.begins_with("--o072-limit="):
			_limit = float(a.trim_prefix("--o072-limit="))
		elif a == "--o072-walk":
			_walk = true
		elif a.begins_with("--o072-only="):
			_only = Array(a.trim_prefix("--o072-only=").split(","))
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	for k: int in 1200:
		_w = get_tree().current_scene
		if _w and not bool(_w.get("building")) and _w.get("objectives") != null and _w.get("patch") != null and Bellford.active():
			break
		await _wait(0.5)
	await _wait(4.0)
	_ob = _w.get("objectives") as Objectives
	_p = _w.get("patch") as Patch
	_wp = _ob.waypoint
	var town: Bellford = Bellford.inst
	print("[o072] world up: inland=%s crossing_due=%s fixed=%s shore_v=%d" % [town.inland(), Bellford.crossing_due(), Bellford.bridge_fixed(), town.so.globe.shore_v])
	if not town.inland():
		_finish("not an inland Wend map; nothing to test")
		get_tree().quit(1)
		return
	# As tools/beam_audit.gd _part_start: tutorial over, bench built, Juno found, card revealed.
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
	YardBuilds.state()["bench"] = true
	Glim.set_found(true)
	_ob.revealed = true
	var idx: int = _ob.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("hub_fly_2")
	_ob.step = idx
	GameState.flags["objective_step"] = idx
	_ob.changed.emit(idx)
	_route = (load("res://systems/glim/glim_route.gd") as Script).new()
	_route.call("setup", _w)
	var spots := _spots(town)
	var walk_def: Dictionary = _ob.chain[idx]
	var pad: Variant = _ob.walk_point(walk_def)
	print("[o072] Garden Row pad %s, home %s, repair spot %s" % [_v(pad), _v(_home()), _v(Bellford.repair_spot())])
	if _walk:
		await _walks(spots)
		_finish("walk")
		get_tree().quit(0)
		return
	for phase: String in ["down", "up", "down2", "up2"]:
		_set_bridge(phase.begins_with("up"))
		var states: Array = ["approach", "repair_broke", "repair_rich", "chest_full", "bale"] if phase.begins_with("down") \
				else ["east_task", "chest_full", "bale"]
		for st: String in states:
			for name: String in spots:
				if not _only.is_empty() and not (phase + "|" + st) in _only:
					continue
				await _sample(phase, st, name, spots[name], pad)
	_compare()
	_finish("")
	get_tree().quit(0)


func _set_bridge(on: bool) -> void:
	var town: Bellford = Bellford.inst
	GameState.flags[Bellford.FLAG_FIXED] = on
	town.bridge.set_fixed(on, false)
	town._measure()


## Fixed points on dry land, in the river's own frame (N across the Wend, T along it).
func _spots(town: Bellford) -> Dictionary:
	var br: Dictionary = town.geo["bridge"]
	var n: Vector2 = town.geo["N"]
	var t: Vector2 = town.geo["T"]
	var a := float(br.a)
	var b := float(br.b)
	var want := {
		"W_near": n * (a - 30.0), "W_far": n * (a - 140.0) + t * 90.0, "W_side": n * (a - 25.0) - t * 120.0,
		"E_near": n * (b + 25.0), "E_far": n * (b + 140.0) + t * 90.0, "E_side": n * (b + 25.0) - t * 120.0,
	}
	var out := {}
	var cells := town.so.globe.cells
	var grid := town.so.globe.grid
	for k: String in want:
		var p: Vector2 = want[k]
		# Nudge away from the river until the cell is dry.
		var dir := -n if k.begins_with("W") else n
		for i: int in 30:
			var pos := town.world_at(p)
			if cells.state[grid.cell_at_exact(pos)] != 5:
				break
			p += dir * 6.0
		out[k] = town.world_at(p)
	return out


func _home() -> Vector3:
	return Waypoint.home_site(_w.get("orbit") as SliceOrbit)


func _state(st: String) -> void:
	var town: Bellford = Bellford.inst
	_empty()
	var rich := st == "repair_rich"
	var amount := 5.0e7 if rich else 0.0
	GameState.currencies["cubes"] = BigNum.from_float(amount)
	GameState.currencies["parts"] = BigNum.from_float(amount / 100.0)
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])
	if st.begins_with("repair"):
		town.shares["west"] = 1.0
	if st == "chest_full":
		_p.compartment.add("plastic", _p.capacity() * 0.995)
		EventBus.compartment_changed.emit(_p.compartment.fill, _p.capacity())
	elif st == "bale":
		var info: Dictionary = Economy.evaluate_cube({"plastic": _p.capacity() * 0.8}, _p.capacity())
		var cube: JunkCube = JunkCube.create(info["value"], info)
		_w.call("add_cube", cube)
		cube.global_position = _p.global_position + _p.up() * 1.5
		_p.pick_up(cube)


func _empty() -> void:
	if _p.compartment and not _p.compartment.is_empty():
		_p.compartment.take_all()
		EventBus.compartment_changed.emit(0.0, _p.capacity())
	while not _p.carried.is_empty():
		var c: JunkCube = _p.pop_carried_cube()
		if c:
			c.queue_free()


func _sample(phase: String, st: String, spot: String, at: Vector3, pad: Variant) -> void:
	var town: Bellford = Bellford.inst
	var g: Vector3 = town.so.globe.terrain.ground(at.normalized())
	var face := town.repair_spot() - g
	face = (face - g.normalized() * face.dot(g.normalized())).normalized()
	_p.place_on_sphere(g + g.normalized() * 0.5, face)
	_p.velocity = Vector3.ZERO
	await _wait(0.2)
	_state(st)
	# Two card refreshes (0.25 s each) so target_hex and the situation line settle.
	for i: int in 3:
		await _wait(0.3)
		if st.begins_with("repair"):
			town.shares["west"] = 1.0
	if st.begins_with("repair"):
		town.shares["west"] = 1.0
	var here := _p.global_position
	var cur := _ob.current()
	var row := {"phase": phase, "state": st, "spot": spot, "east": Bellford.on_east(here), "here": _v(here),
		"card": str(cur.get("id", "")), "bank": str(cur.get("bank", "")), "situation": _ob.situation, "sit_to": _ob.situation_to}
	var stt := _ob.step_target(cur)
	row["to"] = str(stt.get("to", ""))
	var beam: Variant = _ob.waypoint_target()
	var juno: Variant = _ob.guide_target()
	row["beam"] = _aim(here, beam, false)
	row["juno"] = _aim(here, juno, false)
	if juno is Vector3:
		row["juno_mark"] = _aim(here, _juno_mark(here, juno), true)
	if beam is Vector3 and _wp:
		row["route"] = _aim(here, _wp.walk_heading(here, beam), true)
		row["route_compass"] = _aim(here, Waypoint.compass_turn(here, beam), true)
	row["home"] = _aim(here, Waypoint.compass_turn(here, _home()), true)
	if pad is Vector3:
		var bend: Vector3 = _route.call("road_turn", here, pad)
		row["walk"] = _aim(here, bend if bend != Vector3.ZERO else pad, true)
	_rows.append(row)
	var bad: Array[String] = []
	for k: String in ["beam", "juno", "juno_mark", "route", "route_compass", "home", "walk"]:
		if row.has(k) and row[k] is Dictionary and str(row[k].get("flag", "")) != "":
			bad.append("%s:%s" % [k, row[k].flag])
	print("[o072] %-5s %-12s %-6s card=%-13s to=%-5s sit=%-5s beam=%s juno=%s route=%s home=%s walk=%s  %s" % [phase, st, spot, row.card, row.to, row.sit_to,
		_short(row.get("beam")), _short(row.get("juno_mark", row.get("juno"))), _short(row.get("route")), _short(row.get("home")), _short(row.get("walk")),
		("FLAG " + ",".join(bad)) if not bad.is_empty() else ""])
	_empty()


## Follow the beam 1.5 m at a time (teleported, no physics) from each east start with the bridge
## down, until Lumi stands by the repair controls; then repair and follow the east-bank card back
## over the deck. Every step must be on a dry cell or on the open deck.
func _walks(spots: Dictionary) -> void:
	var town: Bellford = Bellford.inst
	for start: String in ["E_near", "E_far", "E_side", "W_far"]:
		for st: String in ["approach", "chest_full"]:
			_set_bridge(false)
			await _follow("down", st, start, spots[start], func() -> bool: return _p.global_position.distance_to(Bellford.repair_spot()) < 4.0)
	# After the repair: from the west bank to the east card, and back home with a full chest.
	_set_bridge(true)
	await _follow("up", "east_task", "W_near", spots["W_near"], func() -> bool: return Bellford.on_east(_p.global_position) and not Bellford.deck_at(_p.global_position))
	await _follow("up", "chest_full", "E_far", spots["E_far"], func() -> bool: return not Bellford.on_east(_p.global_position))


func _follow(phase: String, st: String, name: String, start: Vector3, arrived: Callable) -> void:
	var town: Bellford = Bellford.inst
	var terrain = town.so.globe.terrain
	var grid := town.so.globe.grid
	var cells := town.so.globe.cells
	var g: Vector3 = terrain.ground(start.normalized())
	_p.place_on_sphere(g + g.normalized() * 0.5, Vector3.UP.slide(g.normalized()).normalized())
	await _wait(0.2)
	_state(st)
	await _wait(0.8)
	var walked := 0.0
	var wet := 0
	var worst_us := 0
	var sum_us := 0
	var n := 0
	var ok := false
	var stall := 0
	var last := _p.global_position
	var at := _p.global_position
	while walked < _limit:
		if arrived.call():
			ok = true
			break
		var t0 := Time.get_ticks_usec()
		var aim: Variant = _ob.waypoint_target()
		var home := Waypoint.compass_turn(at, _home())
		var us := Time.get_ticks_usec() - t0
		worst_us = maxi(worst_us, us)
		sum_us += us
		n += 1
		if not aim is Vector3:
			# The beam hides beside the outlined block: Lumi is at the work.
			var f := _w.get("field") as HexField
			var hex_m := at.distance_to(f.hex_center(_ob.target_hex)) if _ob.target_hex >= 0 else INF
			ok = hex_m < 60.0 and Bellford.on_east(at) == (st == "east_task")
			print("[o072] walk %s %s %s: beam hidden after %.0f m, %.0f m from the outlined block (bank %s)" % [phase, st, name, walked, hex_m, "E" if Bellford.on_east(at) else "W"])
			break
		var d: Vector3 = (aim as Vector3) - at
		d = d.slide(at.normalized())
		if d.length() < 0.5:
			stall += 1
			if stall > 40:
				print("[o072] walk %s %s %s: stalled at %s (aim %s)" % [phase, st, name, _v(at), _v(aim)])
				break
		else:
			stall = 0
		var nxt: Vector3 = terrain.ground((at + d.normalized() * minf(1.5, d.length())).normalized())
		var c := grid.cell_at_exact(nxt)
		if cells.state[c] == 5 and not Bellford.deck_at(nxt):
			wet += 1
			if wet <= 3:
				print("[o072]   wet step %d at %.0f m: from %s (cell %d state %d) to %s, aim %s (%.0f m, bank %s), panel %.0f m" % [wet, walked, _v(at),
					grid.cell_at_exact(at), cells.state[grid.cell_at_exact(at)], _v(nxt), _v(aim), at.distance_to(aim), "E" if Bellford.on_east(aim) else "W",
					at.distance_to(Bellford.repair_spot())])
		walked += at.distance_to(nxt)
		at = nxt
		_p.place_on_sphere(at + at.normalized() * 0.5, d.normalized())
		_p.velocity = Vector3.ZERO
		await get_tree().process_frame
	print("[o072] walk %-4s %-10s from %-6s: %s after %.0f m, wet steps %d, beam+home cost avg %d us max %d us" % [phase, st, name,
		"ARRIVED" if ok else "NOT ARRIVED", walked, wet, sum_us / maxi(1, n), worst_us])
	_rows.append({"walk": true, "phase": phase, "state": st, "spot": name, "ok": ok, "m": walked, "wet": wet, "avg_us": sum_us / maxi(1, n), "max_us": worst_us})
	_empty()


## Juno's first floor mark, as GlimProjection._sample builds it.
func _juno_mark(at: Vector3, dest: Vector3) -> Vector3:
	_route.set("space", _w.get_world_3d().direct_space_state)
	var bend: Vector3 = _route.call("terrace_turn", at, dest)
	var terrain: Variant = _route.get("terrain")
	if terrain and float(terrain.get("service_clear_m")) > 0.0 and at.distance_to(dest) > 6.0:
		if _ob.walk_point(_ob.current()) == dest:
			bend = _route.call("road_turn", at, dest)
	var marks: Array = _route.call("guide", at, dest, Vector3.ZERO, bend) if bend != Vector3.ZERO else _route.call("guide", at, dest)
	if marks.is_empty():
		return dest
	# The furthest mark is where the drawn route leads within this redraw.
	return (marks[marks.size() - 1] as Transform3D).origin


func _aim(here: Vector3, p: Variant, first_step: bool) -> Variant:
	if not p is Vector3:
		return null
	var town: Bellford = Bellford.inst
	var at: Vector3 = p
	var grid := town.so.globe.grid
	var other := Bellford.on_east(at) != Bellford.on_east(here)
	var dry := town._dry_line(here, at, grid.cell_at_exact(here))
	var flag := ""
	if first_step and not dry:
		flag = "WET"
	elif not first_step and other and not Bellford.bridge_fixed():
		flag = "ACROSS"
	return {"pos": _v(at), "bank": "E" if Bellford.on_east(at) else "W", "m": snappedf(OrbitUp.ground_dist(here, at), 0.1),
		"dry": dry, "deg": snappedf(_bearing(here, at), 1.0), "flag": flag,
		"to_panel": snappedf(at.distance_to(Bellford.repair_spot()), 0.1)}


func _bearing(here: Vector3, at: Vector3) -> float:
	var up := here.normalized()
	var north := Vector3.UP.slide(up).normalized()
	var d := (at - here).slide(up)
	return rad_to_deg(atan2(d.dot(north.cross(up)), d.dot(north)))


func _short(a: Variant) -> String:
	if not a is Dictionary:
		return "-"
	return "%s%.0fm@%.0f%s%s" % [a.bank, a.m, a.deg, "" if a.dry else "~", ("!" + a.flag) if a.flag != "" else ""]


func _v(v: Variant) -> String:
	return str((v as Vector3).snapped(Vector3.ONE * 0.1)) if v is Vector3 else "null"


## Restoration: the second pass in each bridge state must give the same aims as the first.
func _compare() -> void:
	var by := {}
	for r: Dictionary in _rows:
		by["%s|%s|%s" % [r.phase, r.state, r.spot]] = r
	var diffs := 0
	for r: Dictionary in _rows:
		if not str(r.phase).ends_with("2"):
			continue
		var first: Dictionary = by.get("%s|%s|%s" % [str(r.phase).trim_suffix("2"), r.state, r.spot], {})
		for k: String in ["card", "to", "beam", "juno", "juno_mark", "route", "home", "walk"]:
			var x: Variant = first.get(k)
			var y: Variant = r.get(k)
			var xs: String = str(x.pos) if x is Dictionary else str(x)
			var ys: String = str(y.pos) if y is Dictionary else str(y)
			if x is Dictionary and y is Dictionary and (x.pos as String) != (y.pos as String):
				# Positions are snapped to 0.1 m; allow small re-picks of the same hex.
				if float(x.m) > 0.0 and absf(float(x.m) - float(y.m)) < 2.0 and x.bank == y.bank:
					continue
			if xs != ys:
				diffs += 1
				_notes.append("restore %s %s %s %s: %s -> %s" % [r.phase, r.state, r.spot, k, xs, ys])
	print("[o072] restoration differences: %d" % diffs)
	for n: String in _notes:
		print("[o072]   " + n)


func _finish(why: String) -> void:
	var flags := 0
	for r: Dictionary in _rows:
		for k: String in ["beam", "juno", "juno_mark", "route", "route_compass", "home", "walk"]:
			if r.get(k) is Dictionary and str(r[k].flag) != "":
				flags += 1
	print("[o072] done: %d samples, %d flagged aims %s" % [_rows.size(), flags, why])
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"rows": _rows, "notes": _notes, "why": why}, " "))
		f.close()
	done = true
