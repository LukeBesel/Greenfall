extends RefCounted
## [claude Q17] The steps of tools/claude/q17_probe.gd (kept apart: a -s script cannot name autoloads).

var _fails: int = 0
var _so: SliceOrbit
var t: SceneTree


func _say(ok: Variant, what: String) -> void:
	var tag: String = "INFO" if ok == null else ("PASS" if ok else "FAIL")
	print("[q17] %s %s" % [tag, what])
	if ok != null and not ok:
		_fails += 1


func _find_so() -> SliceOrbit:
	var stack: Array[Node] = [t.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SliceOrbit:
			return n
		stack.append_array(n.get_children())
	return null


func _ready_world() -> bool:
	for k: int in 600:
		_so = _find_so()
		if _so != null and _so.w != null and not bool(_so.w.get("building")) and _so.w.get("objectives") != null \
				and _so.sites != null and _so.sites.purpose != null and _so.sites.hop != null:
			return true
		await t.create_timer(0.5).timeout
	return false


func run(tree: SceneTree) -> void:
	t = tree
	if not await _ready_world():
		_say(false, "the world never came up")
		t.quit(1)
		return
	await t.create_timer(4.0).timeout
	var w: Node = _so.w
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = _so.sites.purpose
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	WalkTravel._set_story(ob, "hub_fly_2")
	GameState.flags["seeds_unlocked"] = true
	YardBuilds.state()["bench"] = true
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0)), 3.0)
	WalkTravel._apply_state(WalkTravel.S2)
	await t.create_timer(2.0).timeout
	var site: int = HubPlan.next_site(hp.planet)
	var os_: OrbitSites = _so.sites
	var hop: HubHop = os_.hop
	var p: Patch = w.get("patch") as Patch

	# 1 + 2: hold W and E from the click on Fly; pause during the run-up.
	await WalkTravel._stand_at_rocket(_so)
	await WalkTravel._tap(t, "interact")
	await WalkTravel._frames(t, 4)
	var b: Button = WalkTravel._fly_button(os_.picker, HubPlan.hub_name(hp.planet, site)) if os_.picker.is_open else null
	_say(b != null and not b.disabled, "E at the rocket: Fly for %s" % HubPlan.hub_name(hp.planet, site))
	if b == null or b.disabled:
		t.quit(1)
		return
	var returns: Array[int] = [0]
	var hopped_n: Array[int] = [0]
	hop.hopped.connect(func(_h: int) -> void: hopped_n[0] += 1)
	var last_mode: Array[int] = [p.process_mode]
	var watch := func() -> void:
		if p.process_mode != last_mode[0]:
			if p.process_mode != Node.PROCESS_MODE_DISABLED and last_mode[0] == Node.PROCESS_MODE_DISABLED:
				returns[0] += 1
			last_mode[0] = p.process_mode
	t.process_frame.connect(watch)
	await WalkTravel._click(t, b)
	await WalkTravel._frames(t, 2)
	_say(hop.flying, "the click on Fly lifts off")
	WalkTravel._send("move_forward", true)
	WalkTravel._send("interact", true)
	await t.create_timer(0.6).timeout
	await WalkTravel._tap(t, "pause")
	var lift0: float = hop.ship.lift if hop.ship else -1.0
	var pr0: float = hop.progress
	var board0: float = hop._board_u
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	_say(pm != null and pm.is_open, "the pause key during the run-up opens the pause menu")
	await t.create_timer(2.0).timeout
	var lift1: float = hop.ship.lift if hop.ship else -1.0
	var pr1: float = hop.progress
	_say(is_equal_approx(hop._board_u, board0) and absf(lift1 - lift0) < 0.02 and absf(pr1 - pr0) < 0.01,
		"the run-up waits under the pause menu (ship lift %.3f -> %.3f, progress %.3f -> %.3f)" % [lift0, lift1, pr0, pr1])
	await WalkTravel._tap(t, "pause")
	await WalkTravel._frames(t, 3)
	var t0: int = Time.get_ticks_msec()
	while hop.flying and Time.get_ticks_msec() - t0 < 240000:
		await t.create_timer(0.1).timeout
	var flight_s: float = (Time.get_ticks_msec() - t0) / 1000.0
	_say(not hop.flying, "landed with W and E held (%.1f s after the pause)" % flight_s)
	_say(not hop._skipped, "a held E skipped no leg (skip flag %s)" % hop._skipped)
	await t.create_timer(3.0).timeout
	_say(hopped_n[0] == 1, "the landing happened once (hopped x%d)" % hopped_n[0])
	_say(returns[0] == 1, "Lumi got control back once (%d returns)" % returns[0])
	_say(not os_.picker.is_open, "the held E did not reopen the rocket's list on landing")
	var at: Vector3 = p.global_position
	await t.create_timer(3.0).timeout
	_say(null, "with W still held after landing: Lumi moved %.1f m in 3 s" % p.global_position.distance_to(at))
	WalkTravel._send("move_forward", false)
	WalkTravel._send("interact", false)
	await WalkTravel._frames(t, 4)

	# 3: home again, E tapped on the landing leg.
	await t.create_timer(2.0).timeout
	await WalkTravel._stand_at_rocket(_so)
	await WalkTravel._tap(t, "interact")
	await WalkTravel._frames(t, 4)
	var home: int = 0
	b = WalkTravel._fly_button(os_.picker, HubPlan.hub_name(hp.planet, home)) if os_.picker.is_open else null
	_say(b != null and not b.disabled, "E at the rocket: Fly home")
	if b == null or b.disabled:
		t.quit(1)
		return
	hopped_n[0] = 0
	returns[0] = 0
	await WalkTravel._click(t, b)
	t0 = Time.get_ticks_msec()
	while hop.flying and hop.progress < 0.6 and Time.get_ticks_msec() - t0 < 240000:
		await t.process_frame
	_say(hop.flying and hop.progress < 0.95, "on the landing leg at progress %.2f" % hop.progress)
	_say(null, "E pressed at progress %.2f" % hop.progress)
	var seen: Array[bool] = [false]  # (a lambda captures a bool by value)
	var spy := func() -> void:
		seen[0] = seen[0] or hop._skipped
	t.process_frame.connect(spy)
	await t.physics_frame
	WalkTravel._send("interact", true)
	for k: int in 6:
		await t.process_frame
	WalkTravel._send("interact", false)
	var tp: int = Time.get_ticks_msec()
	while hop.flying and Time.get_ticks_msec() - t0 < 240000:
		await t.create_timer(0.1).timeout
	t.process_frame.disconnect(spy)
	var skip_seen: bool = seen[0]
	_say(skip_seen, "E on the landing leg skips it (flag set while flying: %s; landed %.1f s after E, leg %.1f s)" % [skip_seen, (Time.get_ticks_msec() - tp) / 1000.0, HubHop.leg_s()])
	await t.create_timer(3.0).timeout
	_say(hopped_n[0] == 1 and returns[0] == 1, "a skipped landing lands once and gives control once (hopped x%d, returns %d)" % [hopped_n[0], returns[0]])
	t.process_frame.disconnect(watch)

	# Check the next launch itself. The boarded ship clears a previous input
	# before spool, so the spent skip can still be present between flights.
	var departing: bool = await hop.depart_with(os_.sm, p, _so.cam, _so.globe.terrain, home)
	_say(departing and not hop._skipped and hop.progress > 0.4,
		"the next interplanetary launch plays the climb (progress %.3f)" % hop.progress)
	if departing:
		hop.cancel_departure(os_.sm, p, _so.cam, _so.globe.terrain, home)
		await t.create_timer(2.0).timeout
		_say(not hop.flying and p.visible and (p.input as PlayerInput).enabled,
			"cancelling a planet change gives control back on the pad")

	# 4: Quit and Continue.
	var stock: Array = WalkTravel._stock()
	var so2: SliceOrbit = await WalkTravel._reload(_so, "q17 quit after a skipped landing")
	if so2 == null:
		_say(false, "Continue did not bring the world back")
	else:
		var p2: Patch = so2.w.get("patch") as Patch
		var now: Array = WalkTravel._stock()
		_say(absf(now[0] - stock[0]) < 0.5, "Continue: cubes as they were (%.0f -> %.0f)" % [stock[0], now[0]])
		_say(absf(now[1] - stock[1]) < 0.5, "Continue preserved Parts (%.0f -> %.0f)" % [stock[1], now[1]])
		_say(p2.visible and (p2.input as PlayerInput).enabled and not so2.sites.hop.flying and not so2.sites.hop._skipped,
			"Continue: Lumi shown, in control, not flying, skip flag clear")
	_say(WalkTravel._fails.is_empty(), "all travel helper assertions passed")
	print("[q17] %s (%d failed)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	t.quit(0 if _fails == 0 else 1)
