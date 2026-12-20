extends Node
## O089 driver (see cargo_probe.gd). Production calls only for the transitions:
## Patch._physics_process fall-through net, Patch._rescue, OrbitSites.hop_to,
## HomewardDirector.launch_planet (twice, a round trip). The cargo is made with
## production calls too: Patch.pick_up, Patch.place_top_cube, Patch._take_piece,
## Patch._take_local_salvage, Patch.start_cube. Fixture-only: test bales are
## JunkCube.create with unique values (900001+) so each identity can be counted,
## and the press scenario seeds its chest with Compartment.add.
## An independent ledger is taken before each transition and after it settles.

const TEST_MIN := 900000.0

var _fails: Array[String] = []
var _only: Array[String] = []
var _next_val := 900001
var _log: Array[String] = []
var _sold: Dictionary = {}  # bale id -> true once a depot claimed it (a sale, not a loss)
var _clearing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o089-only="):
			for s: String in a.trim_prefix("--o089-only=").split(","):
				_only.append(s)
	_run()


var _seen: Dictionary = {}  # test id -> [crew value if a record, else bale value]
var _cash_prev := -1.0
var _hauled: Dictionary = {}
var _extra: Dictionary = {}  # a pressed bale's exact value -> the id it is tracked under


func _id_of(v: float) -> int:
	if v >= TEST_MIN:
		return roundi(v)
	return int(_extra.get(v, -1))


## Every frame: a test bale that disappears from both the tree and the crew records must
## have been paid for in the same frame (a depot or a crew sale), else it is reported LOST.
func _physics_process(_dt: float) -> void:
	if Loader.active or get_tree().current_scene == null or get_tree().current_scene.process_mode == Node.PROCESS_MODE_DISABLED:
		_seen.clear()
		_cash_prev = -1.0
		return
	var cash := GameState.get_currency("cubes").to_float()
	var now: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c and not c.is_queued_for_deletion() and _id_of(c.value.to_float()) >= 0:
			now[_id_of(c.value.to_float())] = c.value.to_float()
	for b: Dictionary in _crew_bales():
		var raw := float(b.get("raw", 0.0))
		if _id_of(raw) >= 0:
			now[_id_of(raw)] = float(b.get("value", raw))
	# A Haul Bug's load keeps only values. Match a vanished record to one.
	var c := _crew()
	var loads: Array = []
	if c:
		for u: Dictionary in c.get("units"):
			loads.append_array(u.get("carry", []))
	for id: int in _seen:
		if not now.has(id):
			for k: int in loads.size():
				if absf(float(loads[k]) - float(_seen[id])) <= 1e-6 * absf(float(_seen[id])) + 0.01:
					now[id] = _seen[id]
					loads.remove_at(k)
					if not _hauled.has(id):
						_hauled[id] = true
						_say("bale %d is now a Haul Bug's load (value %.0f)" % [id, float(_seen[id])])
					break
	if _cash_prev >= 0.0 and not _clearing:
		var gone_value := 0.0
		var gone: Array = []
		for id: int in _seen:
			if not now.has(id):
				gone.append(id)
				gone_value += float(_seen[id])
		if not gone.is_empty():
			var paid := cash - _cash_prev
			if paid + 1.0 >= gone_value * 0.999 or gone.all(func(i: int) -> bool: return _sold.has(i)):
				for id: int in gone:
					_sold[id] = true
				_say("bales %s sold (paid %.0f for %.0f of value)" % [str(gone), paid, gone_value])
			else:
				_fail("bales %s LOST: left the world and the crew records with %.0f paid for %.0f" % [str(gone), paid, gone_value])
	_seen = now
	_cash_prev = cash


func _want(s: String) -> bool:
	return _only.is_empty() or s in _only


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or not is_instance_valid(s):
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _sleep(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _wait_world(settle: float) -> Node:
	var start := Time.get_ticks_msec()
	while true:
		var w := _world()
		if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying \
				and not SaveManager.in_flight() and not Loader.active and not get_tree().paused:
			break
		if Time.get_ticks_msec() - start > 600000:
			_fail("timed out waiting for a world")
			return null
		await get_tree().process_frame
	await _sleep(settle)
	return _world()


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o089] FAIL " + s)


func _say(s: String) -> void:
	print("[o089] " + s)


func _test_values() -> Array:
	var out: Array = []
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c and not c.is_queued_for_deletion() and c.value.to_float() >= TEST_MIN:
			out.append(roundi(c.value.to_float()))
	# A loose bale the crew adopted is a record (a hauler's job) once Lumi is away.
	for b: Dictionary in _crew_bales():
		var raw := float(b.get("raw", b.get("value", 0.0)))
		if raw >= TEST_MIN and not _rec_shown(int(b["id"])):
			out.append(roundi(raw))
	out.sort()
	return out


func _crew() -> Object:
	var s := get_tree().current_scene
	var so: Variant = s.get("orbit") if s else null
	var oc: Variant = so.get("crews") if so is Object else null
	return oc.get("crew") if oc is Object else null


func _crew_bales() -> Array:
	var c := _crew()
	return c.get("bales") if c else []


## A near record also has a cube (counted from the tree already).
func _rec_shown(id: int) -> bool:
	var c := _crew()
	var view: Variant = c.get("bale_view") if c and "bale_view" in c else null
	if view is SphereBales:
		return (view as SphereBales).cube_of(id) != null
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		if n.get_parent() is SphereBales and (n.get_parent() as SphereBales).cube_of(id) == n:
			return true
	return false


func _cube_count() -> int:
	var k := 0
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		if not n.is_queued_for_deletion():
			k += 1
	return k


func _ledger(w: Node) -> Dictionary:
	var p: Patch = w.get("patch")
	var carried: Array = []
	for c: JunkCube in p.carried:
		carried.append(roundi(c.value.to_float()) if c.value.to_float() >= TEST_MIN else -1)
	var inc := 0.0
	for b: Array in p._incoming.values():
		inc += float(b[1])
	var junk := 0.0
	for v: Variant in (GameState.stats.get("junk_removed", {}) as Dictionary).values():
		junk += float(v)
	var swept: Dictionary = GameState.flags.get("verdance_quay_swept", {})
	return {
		"planet": Homeward.current_planet(),
		"carried": carried,
		"test": _test_values(),
		"cubes": _cube_count(),
		"fill": p.compartment.fill,
		"pending": p.compartment.pending,
		"incoming": inc,
		"incoming_n": p._incoming.size(),
		"held": p._held_bites.size(),
		"contents": p.compartment.contents.duplicate(),
		"parts": GameState.get_currency("parts").to_float(),
		"junk": junk,
		"xp": int(LumiLevel.state().get("total", 0)),
		"swept": swept.size(),
		"deck": _deck_left(),
		"money": _money(),
	}


func _money() -> String:
	var out: Array[String] = []
	for k: String in GameState.currencies:
		out.append("%s=%.2f" % [k, GameState.get_currency(k).to_float()])
	return ",".join(out)


## Stand Lumi beside the junk piece nearest the start pad, so real field bites exist
## and the loose test bales are far from the depot's pad.
func _stand_by_junk(w: Node) -> void:
	var p: Patch = w.get("patch")
	var field: HexField = w.get("field")
	var pad: Vector3 = OrbitSites.of(w).sm.pad_xf(OrbitSites.of(w).sm.nearest).origin
	var best := -1
	var bd := INF
	for pid: int in field.piece_alive.size():
		if field.piece_alive[pid] == 0:
			continue
		var d := field.piece_pos[pid].distance_to(pad)
		if d > 40.0 and d < bd:
			bd = d
			best = pid
	if best < 0:
		_say("no junk piece found")
		return
	var at: Vector3 = field.piece_pos[best]
	var up := at.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	p.place_on_sphere(at + side * 1.6, -side)
	await _sleep(0.6)
	_say("Lumi stands %.1f m from piece %d, %.0f m from the pad" % [p.global_position.distance_to(at), best, at.distance_to(pad)])


func _deck_left() -> int:
	var q := get_tree().get_first_node_in_group("local_salvage")
	if q == null:
		var s := get_tree().current_scene
		q = s.find_child("QuaySalvage", true, false) if s else null
	if q == null:
		return -1
	return (q.get("_pieces") as Dictionary).size()


func _bale(w: Node, at: Vector3) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(float(_next_val)), {"fill": 1.0, "contents": {"metal": 1.0}})
	_next_val += 1
	w.call("add_cube", c)
	c.global_position = at
	_watch(c)
	return c


func _watch(c: JunkCube) -> void:
	var id := roundi(c.value.to_float())
	c.tree_exiting.connect(func() -> void:
		if _clearing or not c.is_queued_for_deletion():
			return  # a reparent (pickup, a crew hauler), or our own cleanup
		if c.claimed:
			_sold[id] = true
			_say("bale %d sold at a depot (money now %s)" % [id, _money()])
		elif Loader.active or (get_tree().current_scene and get_tree().current_scene.process_mode == Node.PROCESS_MODE_DISABLED):
			pass  # the whole world is leaving (a planet change)
		else:
			_say("bale %d freed unclaimed (carried=%s; a crew record or a loss, see ledger)" % [id, str(c.carried)]))


## Field pieces nearest Lumi (production _take_piece), at most n, within r metres.
func _take_bites(w: Node, n: int, r: float) -> float:
	var p: Patch = w.get("patch")
	var field: HexField = w.get("field")
	var found: Array = []
	for pid: int in field.piece_alive.size():
		if field.piece_alive[pid] == 0:
			continue
		var d := field.piece_pos[pid].distance_to(p.global_position)
		if d < r:
			found.append([d, pid])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var before := p.compartment.pending
	for k: int in mini(n, found.size()):
		p._take_piece(int(found[k][1]))
	return p.compartment.pending - before


## The stack: one seated bale, one still lifting, one being put down (tween, DROP_POSE),
## and two field bites in flight. Returns the expected identities and volume.
func _load(w: Node, label: String) -> Dictionary:
	var p: Patch = w.get("patch")
	var cap := p.carry_cap()
	var fwd := p.forward()
	var at := p.global_position + p.up() * 0.4 + fwd * 0.7
	var a := _bale(w, at)
	p.pick_up(a)
	await _sleep(0.5)  # seated
	var b := _bale(w, p.global_position + p.up() * 0.4 + fwd * 0.7)
	if cap >= 2:
		p.pick_up(b)  # still lifting at the transition
	var c := _bale(w, p.global_position + p.up() * 0.4 - fwd * 0.7)
	if cap >= 3:
		p.pick_up(c)
		p.place_top_cube()  # leaves the stack now, lands 0.2 s later
	var d := _bale(w, p.global_position + p.up() * 0.5 - fwd * 2.5)  # loose on the ground
	var vol := _take_bites(w, 2, 30.0)
	_say("%s load: cap=%d carried=%d lifting=%d drop_pose=%s bites=%.3f m3 in flight (incoming %d)" % [
		label, cap, p.carried.size(), p._lifts.size(), str(c.has_meta(Patch.DROP_POSE)), vol, p._incoming.size()])
	return {"vol": vol, "ids": [roundi(a.value.to_float()), roundi(b.value.to_float()), roundi(c.value.to_float()), roundi(d.value.to_float())],
		"carried": p.carried.map(func(x: JunkCube) -> int: return roundi(x.value.to_float()))}


func _check_same_scene(label: String, before: Dictionary, after: Dictionary, expect: Dictionary) -> void:
	var ok := true
	var want_test: Array = before["test"].duplicate()
	for id: int in expect["ids"]:
		if id not in want_test and not _sold.has(id):
			want_test.append(id)
	want_test.sort()
	if after["test"] != want_test:
		_fail("%s: bale identities %s, expected %s" % [label, str(after["test"]), str(want_test)])
		ok = false
	if after["carried"] != expect["carried"]:
		_fail("%s: carried %s, expected %s" % [label, str(after["carried"]), str(expect["carried"])])
		ok = false
	var v0: float = before["fill"] + before["pending"]
	var v1: float = after["fill"] + after["pending"]
	if absf(v1 - (v0 + float(expect["vol"]))) > 0.001 or after["pending"] > 0.0001 or after["incoming_n"] != 0 or after["held"] != 0:
		_fail("%s: chest %.4f (+pending %.4f, incoming %d, held %d), expected %.4f" % [label, after["fill"], after["pending"], after["incoming_n"], after["held"], v0 + float(expect["vol"])])
		ok = false
	if absf(after["junk"] - before["junk"] - float(expect["vol"])) > 0.001:
		_fail("%s: junk_removed +%.4f, expected +%.4f" % [label, after["junk"] - before["junk"], expect["vol"]])
		ok = false
	_say("%s ledger %s: before %s | after %s | parts +%.3f xp +%d" % [label, "OK" if ok else "MISMATCH", _short(before), _short(after),
		after["parts"] - before["parts"], after["xp"] - before["xp"]])


func _short(l: Dictionary) -> String:
	return "money[%s] planet=%d carried=%s test=%s cubes=%d fill=%.3f pend=%.3f inc=%d held=%d junk=%.3f parts=%.3f xp=%d swept=%d deck=%d" % [
		l["money"], l["planet"], str(l["carried"]), str(l["test"]), l["cubes"], l["fill"], l["pending"], l["incoming_n"], l["held"], l["junk"], l["parts"], l["xp"], l["swept"], l["deck"]]


func _clear_stack(w: Node) -> void:
	_clearing = true
	var p: Patch = w.get("patch")
	while not p.carried.is_empty():
		var c := p.pop_carried_cube()
		c.set_carried(false)
		c.queue_free()
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c and c.value.to_float() >= TEST_MIN:
			c.queue_free()
	await _sleep(0.6)
	_seen.clear()
	_clearing = false


func _run() -> void:
	var w := await _wait_world(8.0)
	if w == null:
		return _finish()
	_say("start on planet %d (%s), hub %d of %d" % [Homeward.current_planet(), Homeward.planet_name(Homeward.current_planet()),
		OrbitSites.of(w).sm.nearest, OrbitSites.of(w).sm.sites.size()])
	if Homeward.current_planet() != 0 and SystemMap.launch_blocker(w, 0) == "":
		_say("flying to Verdance first")
		HomewardDirector.launch_planet(w, 0)
		await _sleep(2.0)
		w = await _wait_world(10.0)
	var p: Patch = w.get("patch")
	GameState.upgrades["baler"] = maxi(1, int(GameState.upgrades.get("baler", 0)))  # fixture: purchased upgrades
	GameState.upgrades["carry_stack"] = maxi(2, int(GameState.upgrades.get("carry_stack", 0)))
	_say("on %s hub %d; baler=%s carry_cap=%d" % [Homeward.planet_name(Homeward.current_planet()), OrbitSites.of(w).sm.nearest, str(Pace.baler_unlocked()), p.carry_cap()])

	if _want("fall"):
		await _stand_by_junk(w)
		var l0 := _ledger(w)
		var e := await _load(w, "fall")
		var sphere: SphereSurface = p.sphere
		var under := p.global_position - p.up() * 5.0
		p.global_position = under
		_say("fall: altitude now %.2f m" % sphere.altitude(p.global_position))
		await _sleep(2.0)
		_say("fall: recovered altitude %.2f m, fell_through=%d" % [sphere.altitude(p.global_position), int(GameState.stats.get("fell_through", 0))])
		if sphere.altitude(p.global_position) < -1.0:
			_fail("fall: Lumi not recovered")
		_check_same_scene("fall", l0, _ledger(w), e)
		await _clear_stack(w)

	if _want("rescue"):
		await _stand_by_junk(w)
		var l0 := _ledger(w)
		var e := await _load(w, "rescue")
		var from := p.global_position
		var r0 := p.rescues
		p._rescue()
		_say("rescue: moved %.2f m (rescues +%d)" % [p.global_position.distance_to(from), p.rescues - r0])
		await _sleep(2.0)
		_check_same_scene("rescue", l0, _ledger(w), e)
		await _clear_stack(w)

	if _want("hop"):
		var os_ := OrbitSites.of(w)
		var from_i: int = os_.sm.nearest
		var to_i := 1 if from_i != 1 else 0
		var l0 := _ledger(w)
		var e := await _load(w, "hop")
		os_.hop_to(to_i)
		await _sleep(0.2)
		_say("hop: flying=%s lumi process_mode=%d incoming=%d held=%d" % [str(os_.hop.flying), p.process_mode, p._incoming.size(), p._held_bites.size()])
		w = await _wait_world(3.0)
		var l1 := _ledger(w)
		_say("hop: landed at hub %d (wanted %d): %s" % [os_.sm.nearest, to_i, _short(l1)])
		if l1["carried"] != e["carried"]:
			_fail("hop: carried %s, expected %s" % [str(l1["carried"]), str(e["carried"])])
		# Loose bales stayed at the old hub; count them after flying back.
		os_.hop_to(from_i)
		await _sleep(0.2)
		w = await _wait_world(3.0)
		_check_same_scene("hop", l0, _ledger(w), e)
		await _clear_stack(w)

	if _want("press") and Pace.baler_unlocked():
		var os_ := OrbitSites.of(w)
		var from_i: int = os_.sm.nearest
		var to_i := 1 if from_i != 1 else 0
		var n0 := _cube_count()
		p.compartment.add("metal", p.capacity() * 0.9)  # fixture: a loaded chest
		var l0 := _ledger(w)
		p.start_cube()
		while not p._cube_spawned:
			await get_tree().physics_frame
		var bale := p._ejected_bale
		var bale_v := bale.value.to_float()
		_extra[bale_v] = 800001
		var depot: Variant = w.get("depot")
		_say("press: depot sell_factor %.3f, trade_mult %.3f" % [float(depot.call("sell_factor")) if depot else -1.0, Hub.trade_mult()])
		bale.tree_exiting.connect(func() -> void:
			if bale.is_queued_for_deletion():
				_say("press bale freed: claimed=%s carried=%s money %s" % [str(bale.claimed), str(bale.carried), _money()])
			else:
				_say("press bale reparented to %s" % str(bale.get_parent().get_path()) if bale.get_parent() else "?"))
		_say("press: bale ejected (value %.1f, vel %.2f m/s); hopping in the same frame" % [bale_v, bale.linear_velocity.length()])
		os_.hop_to(to_i)
		await _sleep(0.2)
		w = await _wait_world(3.0)
		var l1 := _ledger(w)
		await _sleep(0.5)
		var where := "a cube" if is_instance_valid(bale) else ("sold" if _sold.has(800001) else ("a crew record or load" if _seen.has(800001) else "MISSING"))
		_say("press-hop: the ejected bale is %s" % where)
		var bales_ok := where != "MISSING"
		_say("press-hop: cubes %d -> %d, bale valid=%s at %.1f m from Lumi, chest %.3f -> %.3f" % [n0, l1["cubes"], str(is_instance_valid(bale)),
			bale.global_position.distance_to(p.global_position) if is_instance_valid(bale) else -1.0, l0["fill"], l1["fill"]])
		if not bales_ok or l1["fill"] > 0.0001:
			_fail("press-hop: bale or chest not conserved")
		if is_instance_valid(bale):
			bale.queue_free()
		os_.hop_to(from_i)
		await _sleep(0.2)
		w = await _wait_world(3.0)

	if _want("launch"):
		await _launch_round_trip(w)
	_finish()


func _quay_take(w: Node) -> bool:
	var p: Patch = w.get("patch")
	var q := get_tree().get_first_node_in_group("local_salvage") as Node3D
	if q == null:
		_say("quay: no local salvage on this world (all swept or not Verdance)")
		return false
	var pieces: Dictionary = q.get("_pieces")
	var best: Vector3 = Vector3.INF
	for piece: Array in pieces.values():
		best = q.to_global((piece[2] as Transform3D).origin)
		break
	var up := p.up()
	var stand := best - (q.global_basis.x).slide(up).normalized() * 0.9
	p.place_on_sphere(stand, (best - stand).slide(up).normalized())
	var ok := p._take_local_salvage()
	_say("quay: took a deck scrap with the real scoop call: %s (deck now %d)" % [str(ok), _deck_left()])
	return ok


func _launch_round_trip(w: Node) -> void:
	var origin := Homeward.current_planet()
	var dest := -1
	for k: int in Homeward.planets().size():
		if k != origin and SystemMap.launch_blocker(w, k) == "":
			dest = k
			break
	if dest < 0:
		_fail("launch: no open destination")
		return
	var p: Patch = w.get("patch")
	await _stand_by_junk(w)
	var l0 := _ledger(w)
	var e := await _load(w, "launch")
	var quay := false
	if _want("quay"):
		quay = await _quay_take(w)
	var at_press := _ledger(w)
	_say("launch: pressing Launch to %s with %s" % [Homeward.planet_name(dest), _short(at_press)])
	HomewardDirector.launch_planet(w, dest)
	await _sleep(0.3)
	if is_instance_valid(p):
		_say("launch: 0.3 s after Launch: process_mode=%d incoming=%d held=%d pending=%.3f fill=%.3f deck=%d swept=%d" % [p.process_mode, p._incoming.size(), p._held_bites.size(), p.compartment.pending, p.compartment.fill, _deck_left(), (GameState.flags.get("verdance_quay_swept", {}) as Dictionary).size()])
	await _sleep(1.5)
	if is_instance_valid(p):
		_say("launch: 1.8 s after Launch (ascent): incoming=%d held=%d pending=%.3f fill=%.3f deck=%d swept=%d parts=%.3f xp=%d" % [p._incoming.size(), p._held_bites.size(), p.compartment.pending, p.compartment.fill, _deck_left(), (GameState.flags.get("verdance_quay_swept", {}) as Dictionary).size(), GameState.get_currency("parts").to_float(), int(LumiLevel.state().get("total", 0))])
	var w2 := await _wait_world(6.0)
	if w2 == null:
		return
	var away := _ledger(w2)
	_say("launch: away on %s: %s" % [Homeward.planet_name(Homeward.current_planet()), _short(away)])
	if not away["test"].is_empty():
		_fail("launch: origin test bales appeared on %s: %s" % [Homeward.planet_name(Homeward.current_planet()), str(away["test"])])
	if SystemMap.launch_blocker(w2, origin) != "":
		_fail("launch: cannot return: %s" % SystemMap.launch_blocker(w2, origin))
		return
	HomewardDirector.launch_planet(w2, origin)
	await _sleep(2.0)
	var w3 := await _wait_world(8.0)
	if w3 == null:
		return
	var back := _ledger(w3)
	_say("launch: back on %s: %s" % [Homeward.planet_name(Homeward.current_planet()), _short(back)])
	var want_test: Array = l0["test"].duplicate()
	want_test.append_array(e["ids"])
	want_test.sort()
	var sold_before_launch: Array = e["ids"].filter(func(x: int) -> bool: return _sold.has(x))
	_say("launch: bales sold (in either world) during the trip: %s" % str(_sold.keys()))
	if back["test"] != want_test:
		_fail("launch: bale identities after the round trip %s, expected %s" % [str(back["test"]), str(want_test)])
	if back["carried"] != e["carried"]:
		_fail("launch: carried %s after the round trip, expected %s" % [str(back["carried"]), str(e["carried"])])
	# The chest at the pad checkpoint plus every bite in flight, delivered once after the landing.
	var quay_vol: float = at_press["pending"] - l0["pending"] - float(e["vol"])
	var deck_back: int = back["deck"]
	var swept_back: int = back["swept"]
	var want_v: float = at_press["fill"] + at_press["pending"] - quay_vol
	var v1: float = back["fill"] + back["pending"]
	_say("launch: chest back %.4f, expected %.4f from the field bites (quay scrap %.4f: deck %d -> %d, swept %d -> %d)" % [
		v1, want_v, quay_vol, at_press["deck"], deck_back, at_press["swept"], swept_back])
	if absf(v1 - want_v) > 0.001 and absf(v1 - want_v - quay_vol) > 0.001:
		_fail("launch: chest volume %.4f, expected %.4f (or +%.4f with the quay scrap)" % [v1, want_v, quay_vol])
	if quay:
		# The scrap must be in exactly one place: on the deck, or swept and in the chest.
		var on_deck := deck_back == int(at_press["deck"]) + 1
		var in_chest := absf(v1 - want_v - quay_vol) < 0.001 and swept_back == int(at_press["swept"]) + 1
		if on_deck == in_chest:
			_fail("launch: quay scrap on deck=%s, in chest=%s" % [str(on_deck), str(in_chest)])
		else:
			_say("launch: quay scrap is %s" % ("back on the deck" if on_deck else "in the chest"))


func _finish() -> void:
	print("[o089] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)
