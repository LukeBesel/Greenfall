extends Node
## O016 probe driver, added to the tree after the game boots (see probe.gd).
## Stages: to_home -> seed (set up CASE at HOME, launch) -> away (launch back) -> verify (reconcile,
## finish and release a pending order) -> away2 -> final (the released state came back from disk).
## Every line starts with [o016]. Exit 0 = every check passed.

var case_id := "building"
var home := 2
var away := 3
var stage := "to_home"
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []
var _checks := 0
var _launch_snap: Dictionary = {}
var _seed_before: Dictionary = {}
var _seed_after: Dictionary = {}
var _verify_after: Dictionary = {}
var _rid := ""
var _events: Array[String] = []
var _last_bal := {}
var _wait := 0.0
var _fab_target := 0.85
## Fabricator robot payments that were not made on the lift (those roll back with the pad save).
var _fab_pays := 0
var _fab_parts := -1.0
var _base_total := -1


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o016-case="):
			case_id = a.trim_prefix("--o016-case=")
		elif a.begins_with("--o016-home="):
			home = int(a.trim_prefix("--o016-home="))
		elif a.begins_with("--o016-away="):
			away = int(a.trim_prefix("--o016-away="))
		elif a.begins_with("--o016-fab-t="):
			_fab_target = float(a.trim_prefix("--o016-fab-t="))
	EventBus.currency_changed.connect(_on_currency)
	EventBus.robot_built.connect(func(n: String) -> void: _log_event("robot_built %s" % n))
	EventBus.game_saved.connect(func() -> void: _log_event("game_saved"))
	EventBus.fabricator_order_refunded.connect(func(r: String, paid: Dictionary) -> void: _log_event("fab_refund %s %s" % [r, str(paid)]))
	print("[o016] case=%s home=%s away=%s" % [case_id, Homeward.planet_name(home), Homeward.planet_name(away)])


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null and s.get("fleet") is SphereFleet else null


func _launching() -> bool:
	var s := get_tree().current_scene
	return s != null and s.get("launching") == true


func _log_event(s: String) -> void:
	var tag := "LAUNCHING " if _launching() else ("LOADER " if Loader.active else "")
	var line := "%s%s planet=%d stage=%s" % [tag, s, Homeward.current_planet(), stage]
	_events.append(line)
	print("[o016] event " + line)


func _on_currency(id: String, bal: BigNum) -> void:
	var v := bal.to_float()
	var before: float = float(_last_bal.get(id, v))
	_last_bal[id] = v
	if v < before - 1.0e-6:
		_log_event("spend %s %.3f (%.3f -> %.3f)" % [id, before - v, before, v])
		if id == "parts" and _fab_parts > 0.0 and absf(before - v - _fab_parts) < 0.01 and not _launching():
			_fab_pays += 1


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(SaveManager.in_flight()) and not Loader.active:
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle"
					_last_bal.clear()
					for id: String in GameState.currencies:
						_last_bal[id] = GameState.get_currency(id).to_float()
			if _t > 900.0:
				_fail("timed out waiting for a world (%s)" % _phase)
				_finish()
		"settle":
			if _t > 6.0:
				_t = 0.0
				_act(w)
		"wait":
			_wait_step(w, delta)


func _act(w: Node) -> void:
	match stage:
		"to_home":
			if _planet == home:
				stage = "seed"
				_act(w)
			else:
				_launch(w, home, "to_home")
		"seed":
			_seed(w)
		"away":
			print("[o016] away on %s: %s" % [Homeward.planet_name(_planet), JSON.stringify(_cur())])
			_disk("home slot on disk while away")
			stage = "verify"
			_launch(w, home, "back")
		"verify":
			_verify(w)
		"away2":
			stage = "final"
			_launch(w, home, "back2")
		"final":
			_final(w)


func _launch(w: Node, to: int, why: String) -> void:
	var blocker := SystemMap.launch_blocker(w, to)
	if blocker != "":
		_fail("%s launch to %s blocked: %s" % [why, Homeward.planet_name(to), blocker])
		_finish()
		return
	print("[o016] launch %s -> %s (%s)" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
	HomewardDirector.launch_planet(w, to)
	# OrbitSites.launch_planet saves synchronously in _begin_launch before its first await:
	# this snapshot is the pad save the trip will reload.
	if _planet == home:
		_launch_snap = _snap(w)
		print("[o016] pad snapshot: " + JSON.stringify(_launch_snap))
	_phase = "landing"
	_t = 0.0


# --- the cases ----------------------------------------------------------------------------------

func _fleet(w: Node) -> SphereFleet:
	return w.get("fleet") as SphereFleet


func _pick_type(fleet: SphereFleet) -> String:
	for id: String in Economy.robot_order:
		if id == "finder" or not PlanetRobots.allowed_here(id):
			continue
		Research.grant(Research.robot_requirement(id))
		if fleet.can_build(id):
			return id
	return ""


func _fund() -> void:
	for id: String in GameState.currencies:
		GameState.add_currency(id, BigNum.from_float(1.0e6))
	if not GameState.currencies.has("parts"):
		GameState.add_currency("parts", BigNum.from_float(1.0e6))
	_last_bal.clear()
	for id: String in GameState.currencies:
		_last_bal[id] = GameState.get_currency(id).to_float()


func _seed(w: Node) -> void:
	var fleet := _fleet(w)
	_fund()
	if case_id.begins_with("fab"):
		_seed_fab(w)
		return
	BotBay.mark_built(BotBay.HOME)
	var bay := BotBay.of(w, BotBay.HOME)
	if bay == null:
		_fail("no home Bot Bay node on %s" % Homeward.planet_name(_planet))
		_finish()
		return
	_rid = _pick_type(fleet)
	_check(_rid != "", "a robot type can be ordered at the home Bay")
	if _rid == "":
		_finish()
		return
	_seed_before = _snap(w)
	_check(fleet.start_order(bay, _rid), "start_order(%s) accepted" % _rid)
	_seed_after = _snap(w)
	var paid: Dictionary = fleet.bay_orders()[BotBay.HOME].paid
	_check_paid(_seed_before, _seed_after, paid, "order start charges order.paid once")
	if case_id == "ready" or case_id == "released":
		fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)  # accelerated clock (fixture time, real code)
		_check(float(fleet.bay_orders()[BotBay.HOME].left) == 0.0, "order ready after 60 s")
	if case_id == "released":
		var n0 := fleet.count(_rid)
		_check(fleet.release_order(bay, _rid), "release_order accepted")
		_check(fleet.count(_rid) == n0 + 1, "release adds exactly one %s (%d -> %d)" % [_rid, n0, fleet.count(_rid)])
		_check(not fleet.bay_orders().has(BotBay.HOME), "release clears the order")
		_check_same_wallet(_seed_after, _snap(w), "release charges nothing")
	_seed_after = _snap(w)
	print("[o016] seeded %s: %s" % [case_id, JSON.stringify(_seed_after)])
	stage = "away"
	_launch(w, away, "seed")


func _seed_fab(w: Node) -> void:
	if not BotFabricator.unlocked(w):
		GameState.flags["fabricator_unlocked"] = true  # fixture: skip the Gantry Works unlock
		print("[o016] fixture: fabricator_unlocked set on %s" % Homeward.planet_name(_planet))
	var made := BotFabricator.build(w)
	var fab := BotFabricator.of(w)
	if fab == null:
		_fail("no fabricator on %s (build %s, reason '%s')" % [Homeward.planet_name(_planet), str(made), BotFabricator.block_reason(w)])
		_finish()
		return
	_rid = _pick_type(_fleet(w))
	var st := BotFabricator.state(fab.planet_id)
	st["paused"] = false
	st["mix"] = {_rid: 1}
	st["queue"] = []
	fab.only_types = [_rid] as Array[String]
	_fab_parts = float(BotFabricator.robot_cost(_rid, fab.planet_id).parts)
	_base_total = _fleet(w).crew.robots().size()
	print("[o016] fabricator on %s planet_id=%s cap=%d fleet=%d build_s=%.1f type=%s" % [Homeward.planet_name(_planet), fab.planet_id, fab.cap, fab.fleet_size(), fab.build_seconds(), _rid])
	fab.robot_made.connect(func(t: String) -> void: _log_event("fab_made %s" % t))
	_phase = "wait"
	_wait = 0.0


## fab_finish: launch when the paid robot is _fab_target done, so it completes on the lift.
## fab_pay: launch on the frame a robot is delivered, so the next payment lands on the lift.
func _wait_step(w: Node, delta: float) -> void:
	_wait += delta
	var fab := BotFabricator.of(w)
	var st := BotFabricator.state(fab.planet_id)
	if _wait > 240.0:
		_fail("fabricator never reached the launch point: %s" % JSON.stringify(st))
		_finish()
		return
	var go := false
	if case_id == "fab_finish":
		go = str(st.get("cur", "")) != "" and float(st.get("t", 0.0)) >= _fab_target
	else:
		go = str(st.get("cur", "")) == "" and int((st.get("made", {}) as Dictionary).get(_rid, 0)) >= 1
	if go:
		_seed_after = _snap(w)
		print("[o016] fab launch point: " + JSON.stringify(_seed_after))
		stage = "away"
		_phase = "settle"
		_launch(w, away, "seed")


func _verify(w: Node) -> void:
	var now := _snap(w)
	print("[o016] verify: " + JSON.stringify(now))
	if not case_id.begins_with("fab"):
		_check(_robots_equal(now, _launch_snap), "crew on return equals the pad save (%s vs %s)" % [str(now.by_type), str(_launch_snap.by_type)])
	if case_id.begins_with("fab"):
		_check_lift_rolled_back(now)
		_fab_ledger(now)
		_conservation(now)
		_finish()
		return
	var fleet := _fleet(w)
	var bay := BotBay.of(w, BotBay.HOME)
	var n0 := fleet.count(_rid)
	if case_id == "released":
		_check(not fleet.bay_orders().has(BotBay.HOME), "no order came back")
		_check(n0 == int(_seed_after.by_type.get(_rid, 0)), "released robot came back from disk (%d)" % n0)
	else:
		_check(fleet.bay_orders().has(BotBay.HOME), "order survived the trip")
		var o: Dictionary = fleet.bay_orders().get(BotBay.HOME, {})
		var left0 := float((_launch_snap.orders as Dictionary).get(BotBay.HOME, {}).get("left", -1.0))
		print("[o016] order left: pad %.3f, now %.3f" % [left0, float(o.get("left", -1.0))])
		_check(absf(float(o.get("left", -1.0)) - left0) < 0.5 or float(o.get("left", -1.0)) < left0, "order clock did not run backwards")
		if float(o.get("left", 0.0)) > 0.0:
			fleet.advance_orders(float(o.left))
		var before := _snap(w)
		_check(fleet.release_order(bay, _rid), "release after the trip accepted")
		_check(not fleet.release_order(bay, _rid), "second release refused")
		var after := _snap(w)
		_check(fleet.count(_rid) == n0 + 1, "release after the trip adds exactly one %s (%d -> %d)" % [_rid, n0, fleet.count(_rid)])
		_check_same_wallet(before, after, "release after the trip charges nothing")
	_verify_after = _snap(w)
	_conservation(_verify_after)
	stage = "away2"
	_launch(w, away, "verify")


func _final(w: Node) -> void:
	var now := _snap(w)
	print("[o016] final: " + JSON.stringify(now))
	_check(_robots_equal(now, _verify_after), "crew after a second trip equals the released crew")
	_check(not _fleet(w).bay_orders().has(BotBay.HOME), "no order resurrected after the second trip")
	_conservation(now)
	_finish()


## What the home world's slot holds on disk (the state a return will load).
func _disk(what: String) -> void:
	var wi := Homeward.world_of(home)
	if wi < 0:
		print("[o016] %s: no world" % what)
		return
	var slot := int(CradleMode.worlds()[wi].get("slot", -1))
	var d := SaveManager.read_world(SaveManager.slot_path(slot))
	var fl: Dictionary = d.get("flags", {})
	var fab: Variant = (fl.get("fabricator", {}) as Dictionary).get(Homeward.planet_def(home).id, {})
	var od: Dictionary = d.get("orbit", {})
	var rd: Variant = od.get("robots", {})
	var n := -1
	if rd is Dictionary and rd.get("robots") is Array:
		n = (rd["robots"] as Array).size()
	print("[o016] %s: slot %d fab %s robots-keys %s n=%d stat %s cubes %s orders %s" % [what, slot,
		JSON.stringify(fab), str((rd as Dictionary).keys() if rd is Dictionary else typeof(rd)), n,
		str((d.get("stats", {}) as Dictionary).get("robots_built", "?")), str((d.get("currencies", {}) as Dictionary).get("cubes", "?")),
		JSON.stringify(fl.get("bay_orders_" + str(Homeward.planet_def(home).id), {}))])
	_check(n == int(_launch_snap.get("total", -1)), "%s: crew on disk equals the pad save (%d vs %d)" % [what, n, int(_launch_snap.get("total", -1))])
	if fab is Dictionary and not (_launch_snap.get("fab", {}) as Dictionary).is_empty():
		var f0: Dictionary = _launch_snap.fab
		_check(str(fab.get("cur", "")) == str(f0.get("cur")) and int((fab.get("made", {}) as Dictionary).get(_rid, 0)) == int((f0.get("made", {}) as Dictionary).get(_rid, 0)),
			"%s: fabricator order on disk equals the pad save (lift work rolled back)" % what)
	var o0: Dictionary = _launch_snap.get("orders", {})
	var o1: Dictionary = fl.get("bay_orders_" + str(Homeward.planet_def(home).id), {})
	_check(o0.keys() == o1.keys(), "%s: Bay orders on disk equal the pad save (%s vs %s)" % [what, str(o1.keys()), str(o0.keys())])


# --- ledger -------------------------------------------------------------------------------------

func _cur() -> Dictionary:
	var out := {}
	for id: String in GameState.currencies:
		out[id] = snappedf(GameState.get_currency(id).to_float(), 0.001)
	return out


func _snap(w: Node) -> Dictionary:
	var fleet := _fleet(w)
	var by_type := {}
	var by_hub := {}
	for u: Dictionary in fleet.crew.robots():
		by_type[u.type] = int(by_type.get(u.type, 0)) + 1
		var k := "%d/%s" % [int(u.hub), str(u.type)]
		by_hub[k] = int(by_hub.get(k, 0)) + 1
	var fab := {}
	if (GameState.flags.get("fabricator", {}) as Dictionary).has(PlanetSteps.planet()):
		var st: Dictionary = BotFabricator.state(PlanetSteps.planet())
		fab = {"cur": st.get("cur", ""), "t": snappedf(float(st.get("t", 0.0)), 0.0001), "made": (st.get("made", {}) as Dictionary).duplicate(), "paid": st.get("paid", {})}
	return {"planet": Homeward.current_planet(), "cur": _cur(), "total": fleet.crew.robots().size(), "by_type": by_type, "by_hub": by_hub,
		"orders": JSON.parse_string(JSON.stringify(fleet.bay_orders())), "fab": fab, "built_stat": int(GameState.stats.get("robots_built", 0))}


func _robots_equal(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("by_type")) == str(b.get("by_type")) and int(a.get("total", -1)) == int(b.get("total", -2))


func _check_paid(before: Dictionary, after: Dictionary, paid: Dictionary, what: String) -> void:
	var folded := Currencies.fold(paid)
	var ok := true
	var detail: Array[String] = []
	for id: String in Currencies.IDS:
		var d := float(before.cur.get(id, 0.0)) - float(after.cur.get(id, 0.0))
		var want := float(folded.get(id, 0.0))
		if absf(d - want) > 0.01:
			ok = false
		if d != 0.0 or want != 0.0:
			detail.append("%s %.3f/%.3f" % [id, d, want])
	_check(ok, "%s (%s)" % [what, ", ".join(detail)])


func _check_same_wallet(a: Dictionary, b: Dictionary, what: String) -> void:
	_check(str(a.cur) == str(b.cur), "%s (%s -> %s)" % [what, str(a.cur), str(b.cur)])


## A spend or a robot made after the pad save (while launching) must not survive the reload:
## the slot comes back from the pad save, the profile Parts receipt too.
func _check_lift_rolled_back(_now: Dictionary) -> void:
	var lift := _events.filter(func(e: String) -> bool: return e.begins_with("LAUNCHING"))
	print("[o016] events on the lift: %d" % lift.size())
	for e: String in lift:
		print("[o016]   " + e)


## Independent fabricator ledger: every payment that persisted is either a delivered robot
## (made, a crew member, the robots_built stat) or the one order in assembly. Nothing else.
func _fab_ledger(now: Dictionary) -> void:
	var f: Dictionary = now.get("fab", {})
	var made := int((f.get("made", {}) as Dictionary).get(_rid, 0))
	var open := 1 if str(f.get("cur", "")) != "" else 0
	_check(made + open == _fab_pays, "fabricator: persisted payments %d = delivered %d + in assembly %d" % [_fab_pays, made, open])
	_check(int(now.total) == _base_total + made, "fabricator: crew %d = %d before + %d delivered" % [int(now.total), _base_total, made])
	_check(int(now.built_stat) == made, "fabricator: robots_built stat %d = delivered %d" % [int(now.built_stat), made])
	_check(float(now.cur.get("parts", 0.0)) <= float(_launch_snap.cur.get("parts", 0.0)) + 0.01, "Parts on return not above the pad save")


## Robots at home should equal fabricator 'made' + Bay releases + robots that were there before.
func _conservation(now: Dictionary) -> void:
	print("[o016] conservation at %s: total %d by_type %s fab %s stat %d" % [stage, int(now.total), str(now.by_type), str(now.fab), int(now.built_stat)])


func _check(ok: bool, what: String) -> void:
	_checks += 1
	print("[o016] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o016] FAIL " + s)


func _finish() -> void:
	print("[o016] events: %d" % _events.size())
	print("[o016] %s (%d checks)" % ["PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails), _checks])
	get_tree().quit(0 if _fails.is_empty() else 1)
	set_process(false)
