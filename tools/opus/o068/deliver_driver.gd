extends Node
## O068 driver (deliver_probe.gd adds it after boot). Anvil's Stillwater Towers (site 5), Barge Cut
## (6) and The Pour (7), with a full backpack: Lumi's chest full and his stack at carry_cap().
##
## --o068-mode=run (fresh Anvil profile), per site in 5, 6, 7:
##   A conversion: fill the chest to capacity (Compartment.add, one junk type), press with the real
##     "cube" key, compare the bale with Economy.evaluate_cube on the same contents, pick it up with
##     a real E; repeat to a full stack, then fill the chest again (full backpack).
##   B delivery: real move keys onto this base's FarYard scale; every sale is matched to its bale
##     (EventBus.cube_cashed), paid = value x Depot.sell_factor(), a ledger before/after; then the
##     chest is pressed on the plate (the bale must sell there too).
##   C interrupted repair: the six-hex step marked done (HubPlan clean_best, a fixture) and the wake
##     price topped up; with a full stack at the landmark E must not wake; the stack is dropped with
##     the real drop key, E wakes (production use_landmark), and in that same frame the rocket hops
##     on (OrbitSites.hop_to): the yard's rebuild and the dropped bales are checked on return.
## Then at site 5: D a hop away mid-sale (2 bales paid), the rest sold at site 6, each bale once.
## Finally at 7: E save mid-sale (2 paid) and quit; --o068-mode=resume (Continue) checks the slot:
## the 2 stay paid, the rest come back carried and sell once.
## Prints [o068] lines; exit 1 on any failed check.

const TAG := "[o068]"
var _mode := "run"
var _fails: Array[String] = []
var _w: Node
var _os: OrbitSites
var _p: Patch
var _receipts: Dictionary = {}  # o068 id -> [amount, site, value]
var _site_now := -1
var _next_id := 1
var _junk := ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o068-mode="):
			_mode = a.trim_prefix("--o068-mode=")
	EventBus.cube_cashed.connect(_on_cashed)  # from the first frame: Continue can sell before the world is up
	_main.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> bool:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
	return ok


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var o := OrbitSites.of(s)
	return s if o != null and o.sm != null and s.get("patch") != null else null


func _main() -> void:
	var t := 0.0
	while t < 900.0:
		_w = _world()
		if _w and not bool(_w.get("launching")) and not OrbitSites.of(_w).hop.flying and not SaveManager.in_flight():
			break
		await _secs(1.0)
		t += 1.0
	if _w == null:
		print("%s FAIL world never came up" % TAG)
		get_tree().quit(2)
		return
	await _secs(8.0)
	_os = OrbitSites.of(_w)
	_p = _w.get("patch") as Patch
	Settings.reduced_motion = false
	_junk = "metal" if Economy.junk_types.has("metal") else str(Economy.junk_ids[0])
	print("%s up: planet %s mode %s, rocket_site %d, carry_cap %d, capacity %.2f, junk '%s' value %s, baler %s, dump_allowed %s, %s" % [TAG,
		_os.sm.planet_id, _mode, _os.rocket_site(), _p.carry_cap(), _p.capacity(), _junk, str(Economy.junk_types[_junk].get("value", "?")),
		Pace.baler_unlocked(), Pace.dump_allowed(), _ledger_s()])
	GameState.orbit["rocket_owned"] = true
	if _mode == "run":
		# fixture: a mid-game kit (the dev --planet-start arrival has no Baler and a one-bale stack)
		Pace.grant_early_unlocks()
		GameState.upgrades["carry_stack"] = maxi(4, GameState.level_of("carry_stack"))
		GameState.flags["rocket_tier"] = RocketTiers.max_tier()
		print("%s fixture kit: rocket tier %d (hub limit %d), baler %d, lift %d, carry_stack +%d -> carry_cap %d" % [TAG, RocketTiers.tier(), RocketTiers.hub_limit(), GameState.level_of("baler"), GameState.level_of("lift_strength"), GameState.level_of("carry_stack"), _p.carry_cap()])
	_last_cubes = GameState.get_currency("cubes").to_float()
	EventBus.currency_changed.connect(_on_currency)
	if _mode == "resume":
		await _resume()
	else:
		await _run()
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


# --- ledger --------------------------------------------------------------------------------------

func _ledger() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"cashed": float(GameState.stats.get("cubes_cashed", 0.0)), "made": float(GameState.stats.get("cubes_made", 0.0)),
		"earned": BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float() if GameState.stats.get("cubes_earned_total") is Array else float(GameState.stats.get("cubes_earned_total", 0.0)),
		"carried": _p.carried.size(), "chest": _p.compartment.fill}


func _ledger_s() -> String:
	var l := _ledger()
	return "cubes %.3f parts %.1f cashed %d made %d carried %d chest %.2f" % [l.cubes, l.parts, int(l.cashed), int(l.made), l.carried, l.chest]


func _on_cashed(amount: BigNum, _at: Vector3) -> void:
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c and c.claimed and c.has_meta("o068") and not _receipts.has(int(c.get_meta("o068"))):
			var id := int(c.get_meta("o068"))
			_receipts[id] = [amount.to_float(), _site_now, c.value.to_float()]
			if _trigger_ids.has(id):
				_trigger_left -= 1
				if _trigger_left == 0 and _trigger.is_valid():
					_trigger.call_deferred()
			return
	_untagged.append([amount.to_float(), Time.get_ticks_msec(), _world() != null])
	print("%s receipt %.4f at site %d for a bale without an o068 id (t %d ms, world up %s)" % [TAG, amount.to_float(), _site_now, Time.get_ticks_msec(), str(_world() != null)])


var _untagged: Array = []
var _trigger_ids: Array = []
var _trigger_left := 0
var _trigger: Callable
var _last_cubes := 0.0
var _other: Dictionary = {}  # caller chain -> income not from an o068 sale
var _in_cash := false


func _on_currency(id: String, bal: BigNum) -> void:
	if id != "cubes":
		return
	var v := bal.to_float()
	var d := v - _last_cubes
	_last_cubes = v
	var st: Array = get_stack()
	var key := ""
	var depot_sale := false
	for f: Dictionary in st.slice(1, 7):
		var src: String = str(f.get("source", "")).get_file()
		if src in ["GameState.gd", "big_num.gd", "deliver_driver.gd"]:
			continue
		if str(f.get("function", "")) == "_cash" and src == "depot.gd":
			depot_sale = true
		key += "%s:%s<" % [src, str(f.get("function", ""))]
	if depot_sale or key == "":
		return
	_other[key.left(160)] = float(_other.get(key.left(160), 0.0)) + d


func _other_s() -> String:
	var parts: Array[String] = []
	for k: String in _other:
		parts.append("%+.2f %s" % [float(_other[k]), k])
	return "; ".join(parts) if not parts.is_empty() else "none"


func _other_sum() -> float:
	var s := 0.0
	for k: String in _other:
		s += float(_other[k])
	return s


func _tag(c: JunkCube) -> int:
	var id := _next_id
	_next_id += 1
	c.set_meta("o068", id)
	return id


# --- helpers -------------------------------------------------------------------------------------

func _hop(site: int) -> bool:
	if _os.rocket_site() == site:
		return true
	var ok: bool = await _os.hop_to(site)
	for k: int in 60:
		var pf: SitePrefab = _os.sm.prefab(site)
		if pf and pf.is_built and FarYard.of(_w) and FarYard.of(_w).depot(site) != null:
			break
		await _secs(0.5)
	await _secs(4.0)
	_site_now = site
	_os.so.on_modal_closed()
	return ok


func _depot(site: int) -> Depot:
	var fy := FarYard.of(_w)
	return fy.depot(site) if fy else null


func _walk_to(to: Vector3, secs: float, stop_m: float, until: Callable = Callable()) -> float:
	var t := 0.0
	while t < secs:
		if until.is_valid() and bool(until.call()):
			break
		var u: Vector3 = _p.global_position.normalized()
		var d: Vector3 = to - _p.global_position
		d -= u * d.dot(u)
		if d.length() < stop_m:
			break
		WalkJourney._keys(_p, WalkJourney._steer(_p, d.normalized(), 1.4, 1))
		await _secs(0.1)
		t += 0.1
	WalkJourney._release()
	await _secs(0.2)
	return t


func _place_near(to: Vector3, back_m: float) -> void:
	var up: Vector3 = to.normalized()
	var from: Vector3 = _p.global_position
	var dv: Vector3 = from - to
	dv -= up * dv.dot(up)
	if dv.length() < 0.5:
		dv = SphereGrid.frame(up).x
	var at: Vector3 = to + dv.normalized() * back_m
	_p.place_on_sphere(_os.so.globe.terrain.ground(at.normalized()), -dv.normalized())
	await _secs(0.4)


func _tap(action: String) -> void:
	WalkGoals._send(action, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	WalkGoals._send(action, false)
	await get_tree().physics_frame


func _fill_chest() -> Dictionary:
	var cap: float = _p.capacity()
	var need: float = cap - _p.compartment.fill
	if need > 0.0:
		_p.compartment.add(_junk, need)
		_p._show_chest(cap)
		EventBus.compartment_changed.emit(_p.compartment.fill, cap)
	return _p.compartment.contents.duplicate()


## One real press of a full chest; returns the bale (or null).
func _press() -> JunkCube:
	var contents := _fill_chest()
	var expect: Dictionary = Economy.evaluate_cube(contents, _p.capacity())
	var made0: float = float(GameState.stats.get("cubes_made", 0.0))
	await _tap("cube")
	for k: int in 40:
		if float(GameState.stats.get("cubes_made", 0.0)) > made0:
			break
		await _secs(0.1)
	var c: JunkCube = _p._ejected_bale
	if not _check(c != null and float(GameState.stats.get("cubes_made", 0.0)) == made0 + 1.0, "press: the cube key made one bale from a full chest (%s)" % _junk):
		return null
	_tag(c)
	# a streak bonus may ride on top (WorldEvents); compare the base value
	var base_ok: bool = absf(c.value.to_float() - (expect["value"] as BigNum).to_float()) < 0.0001 or float(c.info.get("streak_bonus", 0.0)) > 0.0
	_check(base_ok and _p.compartment.is_empty(), "press: bale value %.4f = evaluate_cube %.4f (perfect %s, streak %.2f), chest empty" % [c.value.to_float(),
		(expect["value"] as BigNum).to_float(), str(c.info.get("perfect", false)), float(c.info.get("streak_bonus", 0.0))])
	await _secs(1.2)
	return c


func _stack_by_press(n: int) -> Array[JunkCube]:
	var out: Array[JunkCube] = []
	for k: int in n:
		var c := await _press()
		if c == null:
			break
		var before := _p.carried.size()
		await _tap("interact")
		await _secs(0.6)
		if _p.carried.size() == before + 1:
			out.append(c)
		else:
			_check(false, "pickup: a real E took the freshly pressed bale (carried %d -> %d, target %s)" % [before, _p.carried.size(), str(_p.pickup_target())])
			if is_instance_valid(c) and not c.carried:
				_p.pick_up(c)
				out.append(c)
	return out


func _stack_fixture(n: int, value: float) -> Array[JunkCube]:
	var out: Array[JunkCube] = []
	for k: int in n:
		var c := JunkCube.create(BigNum.from_float(value + k), {"volume": _p.capacity(), "dominant": _junk})
		_w.add_cube(c)
		c.global_position = _p.global_position + _p.global_position.normalized() * 1.0
		_tag(c)
		_p.pick_up(c)
		out.append(c)
	return out


## Real keys onto the scale until `paid` sales are matched (or the stack is empty); returns secs.
func _onto_scale(site: int, paid_target: int, secs: float = 25.0) -> float:
	var dep := _depot(site)
	var start := _receipts.size()
	await _place_near(dep.global_position, 7.0)
	var tt: float = await _walk_to(dep.global_position, secs, 0.4, func() -> bool:
		return _receipts.size() - start >= paid_target or _p.carried.is_empty() or (_trigger_left == 0 and not _trigger_ids.is_empty()))
	var u: Vector3 = dep.global_position.normalized()
	var dv: Vector3 = dep.global_position - _p.global_position
	dv -= u * dv.dot(u)
	if _p.carried.size() > 0 and _receipts.size() - start < paid_target and paid_target < 99:
		print("%s onto scale %d: %.1f s, Lumi %.2f m from the scale, carried %d, pad_contains %s, on plate %s" % [TAG, site, tt, dv.length(), _p.carried.size(),
			str(dep.pad_contains(_p.global_position)), str(dep._over_plate(dep._local(_p.global_position)))])
	return tt


# --- the run -------------------------------------------------------------------------------------

func _run() -> void:
	var sites: Array[int] = [5, 6, 7]
	var dropped: Dictionary = {}  # site -> [ids]
	for si: int in sites.size():
		var site := sites[si]
		if not _check(await _hop(site), "hop to site %d" % site):
			continue
		var dep := _depot(site)
		var nm: String = HubPlan.hub_name(_os.sm.planet_id, site)
		print("%s --- site %d %s: depot %s, sell_factor %.4f, Hub.trade_mult %.4f, far restored %d, %s" % [TAG, site, nm, str(dep != null),
			dep.sell_factor() if dep else 0.0, Hub.trade_mult(), Hub.far_restored(), _ledger_s()])
		if dep == null:
			_check(false, "site %d has a FarYard scale" % site)
			continue
		# A + B
		await _clear_stack()
		var cap := _p.carry_cap()
		var stack := await _stack_by_press(cap)
		_fill_chest()
		var l0 := _ledger()
		var ids: Array[int] = []
		var sum_v := 0.0
		for c: JunkCube in stack:
			ids.append(int(c.get_meta("o068")))
			sum_v += c.value.to_float()
		var factor: float = dep.sell_factor()
		_other.clear()
		print("%s site %d full backpack: stack %d/%d (value %.4f), chest %.2f/%.2f, %s" % [TAG, site, _p.carried.size(), cap, sum_v, _p.compartment.fill, _p.capacity(), _ledger_s()])
		var ts: float = await _onto_scale(site, stack.size())
		await _secs(1.5)
		var l1 := _ledger()
		var got := 0.0
		var n_paid := 0
		for id: int in ids:
			if _receipts.has(id):
				got += float(_receipts[id][0])
				n_paid += 1
		_check(n_paid == stack.size() and _p.carried.is_empty(), "site %d delivery: %d/%d bales sold walking on in %.1f s" % [site, n_paid, stack.size(), ts])
		print("%s site %d other income during the delivery: %s" % [TAG, site, _other_s()])
		_check(absf((l1.cubes - l0.cubes - _other_sum()) - got) < 0.001 and absf(got - sum_v * factor) < 0.001 * maxf(1.0, got) and int(l1.cashed - l0.cashed) == n_paid,
			"site %d ledger: wallet +%.4f, receipts %.4f, value x factor %.4f x %.4f = %.4f, cashed +%d" % [site, l1.cubes - l0.cubes, got, sum_v, factor, sum_v * factor, int(l1.cashed - l0.cashed)])
		_check(absf(l1.chest - l0.chest) < 0.0001, "site %d: the full chest is not taken by the scale or bin after the Baler (chest %.2f -> %.2f, dump_allowed %s)" % [site, l0.chest, l1.chest, Pace.dump_allowed()])
		# conversion on the plate
		var l2 := _ledger()
		var c2 := await _press()
		await _secs(2.5)
		var l3 := _ledger()
		if c2 != null:
			var id2 := int(c2.get_meta("o068"))
			var paid2: bool = _receipts.has(id2)
			_check(paid2 and absf((l3.cubes - l2.cubes) - c2.value.to_float() * factor) < 0.001 * maxf(1.0, l3.cubes - l2.cubes),
				"site %d: a press on the scale plate sells its bale (%s, wallet +%.4f vs %.4f)" % [site, str(paid2), l3.cubes - l2.cubes, c2.value.to_float() * factor])
		# C interrupted repair
		var next: int = sites[(si + 1) % sites.size()]
		dropped[site] = await _repair(site, next)
	# back at 5: the repair and the dropped bales after an interrupted rebuild
	for site: int in sites:
		if site != _os.rocket_site():
			await _hop(site)
		await _verify_site(site, dropped.get(site, []))
		if site == 5:
			await _hop_mid_sale(5, 6)
	# E: save mid-sale at 7 (in the frame after the 2nd sale) and stop
	await _hop(7)
	await _clear_stack()
	var stack2 := _stack_fixture(_p.carry_cap(), 3000.0)
	var ids2: Array = stack2.map(func(c: JunkCube) -> int: return int(c.get_meta("o068")))
	_fill_chest()
	var snap := {}
	_trigger_ids = ids2
	_trigger_left = 2
	_trigger = func() -> void:
		var paid: Array = ids2.filter(func(i: int) -> bool: return _receipts.has(i))
		var saved: bool = SaveManager.save_game()
		snap = {"saved": saved, "paid": paid, "carried": _p.carried.size(), "l": _ledger(), "vals": _p.carried.map(func(c: JunkCube) -> float: return c.value.to_float())}
		print("%s E save mid-sale at 7: saved %s, paid %s, still carried %d; RESUME-EXPECT cubes %.4f carried %d values %s chest %.2f" % [TAG, str(saved), str(paid),
			_p.carried.size(), float(snap.l.cubes), _p.carried.size(), str(snap.vals), _p.compartment.fill])
		get_tree().quit(0 if _fails.is_empty() else 1)
	await _onto_scale(7, 99)
	_check(false, "E: the save trigger never fired")


func _clear_stack() -> void:
	# leftover cargo from an earlier step is sold first, so each step starts empty-handed
	if _p.carried.is_empty():
		return
	var site := _os.rocket_site()
	var n := _p.carried.size()
	await _onto_scale(site, n)
	await _secs(1.0)
	print("%s cleared %d leftover bales at site %d (%d left)" % [TAG, n, site, _p.carried.size()])


func _repair(site: int, next: int) -> Array:
	var pu: HubPurpose = _os.purpose
	var need_step: Dictionary = pu.current_step(site)
	var chain_need := 0
	for d: Dictionary in pu.steps(site):
		if str(d["do"]) == "clean":
			chain_need = int(d["need"])
	HubPlan.state(site)["clean_best"] = chain_need  # fixture: the six local hexes counted as cleaned
	HubPlan.state(site)["seen"] = true
	var cost: Dictionary = HubPlan.wake_cost(_os.sm.planet_id)
	var topped := {}
	for k: String in cost:
		var have: float = GameState.get_currency(k).to_float()
		if have < float(cost[k]):
			topped[k] = float(cost[k]) - have
			GameState.add_currency(k, BigNum.from_float(float(cost[k]) - have))
	pu._refresh()
	print("%s site %d repair: step was %s, now %s; wake cost %s, topped up %s (fixture), %s" % [TAG, site, str(need_step.get("do", "")), str(pu.current_step(site).get("do", "")),
		str(cost), str(topped), _ledger_s()])
	var lm: Dictionary = pu.landmark(site)
	if not _check(not lm.is_empty() and pu.can_wake(site), "site %d: the landmark is ready to wake" % site):
		return []
	var stack := _stack_fixture(_p.carry_cap(), 2000.0 + site * 10.0)
	await _place_near(lm["pos"] as Vector3, 6.0)
	await _walk_to(lm["pos"] as Vector3, 8.0, 0.5, func() -> bool: return _w.call("interact_prompt", _p) != "" and str(_w.call("interact_prompt", _p)).contains("Wake"))
	await _secs(0.3)
	var world_prompt: String = _w.call("interact_prompt", _p)
	var lumi_prompt: String = _p.prompt
	var l0 := _ledger()
	await _tap("interact")
	await _secs(0.5)
	var l1 := _ledger()
	_check(not HubPlan.woken(site) and absf(l1.cubes - l0.cubes) < 0.001, "site %d full stack at the landmark: E does not wake (Lumi's prompt '%s', world prompt '%s'; carried %d -> %d)" % [site,
		lumi_prompt, world_prompt, int(l0.carried), int(l1.carried)])
	var ids: Array = []
	for c: JunkCube in stack:
		ids.append(int(c.get_meta("o068")))
	# turn away from the landmark: 2 s of real keys, then put the stack down there
	var away: Vector3 = _p.global_position + (_p.global_position - (lm["pos"] as Vector3)).normalized() * 6.0
	await _walk_to(away, 2.5, 0.5)
	for k: int in 12:
		if _p.carried.is_empty():
			break
		await _tap("drop")
		await _secs(0.35)
	_check(_p.carried.is_empty(), "site %d: the drop key put the whole stack down (%d left)" % [site, _p.carried.size()])
	await _secs(0.4)
	var lp0: String = _p.prompt
	await _walk_to(lm["pos"] as Vector3, 12.0, 0.3, func() -> bool: return _p.prompt.contains("Wake"))
	var lp: String = _p.prompt
	print("%s site %d after dropping the stack Lumi's prompt was '%s'; walked on to '%s'" % [TAG, site, lp0, lp])
	_other.clear()
	var l2 := _ledger()
	var lv0: int = int(_os.sm.levels[site])
	await _tap("interact")
	# the same frame the wake lands: hop on (the yard's rebuild and the bales on the ground interrupted)
	var woke: bool = HubPlan.woken(site)
	var l3 := _ledger()
	var gift: Dictionary = HubPlan.entry(_os.sm.planet_id, site).get("gift", {})
	print("%s site %d wake by E (prompt '%s'): woken %s, level %d -> %d, wallet %+.1f parts %+.1f (cost %s, gift %s)" % [TAG, site, lp, str(woke), lv0, int(_os.sm.levels[site]),
		l3.cubes - l2.cubes, l3.parts - l2.parts, str(cost), str(gift)])
	_check(woke and absf((l3.cubes - l2.cubes) - (float(gift.get("cubes", 0.0)) - float(cost.get("cubes", 0.0)))) < 0.5
		and absf((l3.parts - l2.parts) - (float(gift.get("parts", 0.0)) - float(cost.get("parts", 0.0)))) < 0.01,
		"site %d wake ledger: paid the price once and got the gift once" % site)
	var ok: bool = await _os.hop_to(next)
	_check(ok, "site %d: hop to %d in the wake's frame" % [site, next])
	await _secs(4.0)
	_site_now = next
	_os.so.on_modal_closed()
	return ids


func _verify_site(site: int, dropped: Array) -> void:
	var pf: SitePrefab = _os.sm.prefab(site)
	var found := 0
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c and c.has_meta("o068") and int(c.get_meta("o068")) in dropped and not c.claimed:
			found += 1
	_check(HubPlan.woken(site) and pf != null and pf.is_built and int(_os.sm.levels[site]) >= 2 and _os.sm.built[site] != 0,
		"site %d after the interrupted wake: woken %s, built %s, level %d, landmark spot hidden %s" % [site, str(HubPlan.woken(site)), str(pf.is_built if pf else false),
		int(_os.sm.levels[site]), str(not _os.purpose._spot.visible)])
	_check(found == dropped.size(), "site %d: the %d bales dropped before the wake are still on the ground (%d found)" % [site, dropped.size(), found])
	# they still sell here
	if found > 0:
		var dep := _depot(site)
		var got0 := _receipts.size()
		for n: Node in get_tree().get_nodes_in_group("junk_cube"):
			var c := n as JunkCube
			if c and c.has_meta("o068") and int(c.get_meta("o068")) in dropped and not c.claimed and _p.carried.size() < _p.carry_cap():
				_p.pick_up(c)
		await _onto_scale(site, found)
		await _secs(1.0)
		_check(_receipts.size() - got0 == found and _p.carried.is_empty(), "site %d: the dropped bales sold once each (%d)" % [site, _receipts.size() - got0])


func _hop_mid_sale(site: int, to: int) -> void:
	var stack := _stack_fixture(_p.carry_cap(), 1000.0)
	var ids: Array = stack.map(func(c: JunkCube) -> int: return int(c.get_meta("o068")))
	var sum_v := 0.0
	for c: JunkCube in stack:
		sum_v += c.value.to_float()
	var l0 := _ledger()
	_other.clear()
	var paid_here := 0
	var ok := false
	var hopped := [false]
	_trigger_ids = ids
	_trigger_left = 2
	_trigger = func() -> void:
		hopped[0] = true
	await _onto_scale(site, 99, 25.0)
	_trigger_ids = []
	# the walk loop stops on the 2nd sale's deferred trigger at the latest one tick later
	for id: int in ids:
		paid_here += 1 if _receipts.has(id) else 0
	ok = await _os.hop_to(to)  # leaves with the rest of the stack
	_site_now = to
	await _secs(4.0)
	_os.so.on_modal_closed()
	var carried_after := _p.carried.size()
	await _onto_scale(to, carried_after)
	await _secs(1.5)
	var l1 := _ledger()
	var paid := 0
	var got := 0.0
	var at: Dictionary = {}
	for id: int in ids:
		if _receipts.has(id):
			paid += 1
			got += float(_receipts[id][0])
			at[int(_receipts[id][1])] = int(at.get(int(_receipts[id][1]), 0)) + 1
	print("%s D hop mid-sale %d -> %d: %d paid before the hop, %d carried on arrival, by site %s; other income %s" % [TAG, site, to, paid_here, carried_after, str(at), _other_s()])
	_check(ok and paid == ids.size() and paid_here + carried_after == ids.size() and absf((l1.cubes - l0.cubes - _other_sum()) - got) < 0.001 and int(l1.cashed - l0.cashed) == ids.size(),
		"D: every bale of the interrupted sale paid exactly once (%d/%d, wallet +%.4f = receipts %.4f, cashed +%d)" % [paid, ids.size(), l1.cubes - l0.cubes, got, int(l1.cashed - l0.cashed)])


func _resume() -> void:
	_site_now = _os.rocket_site()
	var dep := _depot(_site_now)
	var pre: float = 0.0
	for r: Array in _untagged:
		pre += float(r[0])
	print("%s RESUME sales before the driver's first look (Continue sold them as Lumi loaded on the plate): %d, %s, total %.4f" % [TAG, _untagged.size(), str(_untagged), pre])
	var l0 := _ledger()
	_other.clear()
	var vals: Array = _p.carried.map(func(c: JunkCube) -> float: return c.value.to_float())
	print("%s RESUME at site %d: %s, carried values %s, sell_factor %.4f" % [TAG, _site_now, _ledger_s(), str(vals), dep.sell_factor() if dep else 0.0])
	for c: JunkCube in _p.carried:
		_tag(c)
	var sum_v := 0.0
	for v: float in vals:
		sum_v += v
	var n := _p.carried.size()
	await _onto_scale(_site_now, n)
	await _secs(1.5)
	var l1 := _ledger()
	print("%s RESUME other income %s" % [TAG, _other_s()])
	_check(_p.carried.is_empty() and _receipts.size() == n and absf((l1.cubes - l0.cubes - _other_sum()) - sum_v * dep.sell_factor()) < 0.001 * maxf(1.0, l1.cubes - l0.cubes),
		"RESUME: the %d restored bales sold once each: wallet +%.4f vs value x factor %.4f" % [n, l1.cubes - l0.cubes, sum_v * dep.sell_factor()])
