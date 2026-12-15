class_name WalkCrash
extends RefCounted
## [flow] The failed first rocket, played with real input (owner, 8 Dec 17:25Z: "clearing both sides
## gives Parts for a short rocket that FAILS and crash-lands you in another town"; 17:38Z: gravity is
## stronger than he expected). Headless: `godot --headless --path . -- --fresh --orbit --no-intro
## --walk-crash --save-dir=walk_crash` ([walk-crash] lines, exit 1 on a failure):
##  1. The card on "Launch the rocket" (the rocket built at home): no price, the beam on the rocket,
##     the prompt by it says Launch.
##  2. E at the rocket: no list of bases, the ship lifts off in crash mode and is NOT skipped; it
##     comes down at base 2 (Garden Row) with WREN's air lines said on the way.
##  3. The wreck: flag rocket_crashed, the wreck look, the card on the wake with its crash lines; E by
##     the wreck before the parts are found does nothing but say why. A Continue keeps all of it.
##  4. The station woken (WalkTravel._finish_station): its parts are found, the card says Repair;
##     with the price in hand E patches it (the patched look, flag rocket_repaired), the card moves
##     on, and E at the rocket now opens the usual list of bases.
## WalkTravel's helpers do the standing, the keys and the reloads.

const TAG: String = "[walk-crash]"
static var _live: bool = false


static func run_dev(so: SliceOrbit) -> void:
	if _live:
		WalkTravel._reborn = so
		return
	_live = true
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-crash", 8.0)).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("objectives") != null and so.sites != null and so.sites.purpose != null:
			break
		await tree.create_timer(0.5).timeout
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkTravel._toasts.append(t))
	var wren_said: Array[String] = []
	var wr0: Wren = w.get("wren") as Wren
	if wr0:
		wr0.line_started.connect(func(t: String, _st: int) -> void: wren_said.append(t))
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		tut.call("_announce")
	so = await _play(so, wren_said)
	var fails: Array[String] = WalkTravel._fails
	print("%s %s" % [TAG, "PASS" if fails.is_empty() else "FAIL: " + "; ".join(fails)])
	await tree.create_timer(1.0).timeout
	so.w.get_tree().quit(0 if fails.is_empty() else 1)


## --crash-clip (a rendered run, with --hop-frames=PREFIX and --fixed-fps): the failing flight
## alone, from the home pad to the wreck at base 2, then quit.
static func run_clip(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("crash-clip", 6.0)).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("objectives") != null and so.sites != null and so.sites.purpose != null:
			break
		await tree.create_timer(0.5).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	GameState.flags["wren_awake"] = true
	GameState.flags["bellford_bridge_fixed"] = true
	GameState.flags["bellford_banks_clean"] = true
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	YardBuilds.state()["bench"] = true
	WalkTravel._set_story(w.get("objectives") as Objectives, "hub_fly_2")
	await tree.create_timer(4.0).timeout
	await WalkTravel._stand_at_rocket(so)
	await tree.create_timer(1.0).timeout
	so.sites.launch_crash()
	await tree.create_timer(1.0).timeout
	for k: int in 400:
		if not so.sites.hop.flying:
			break
		await tree.create_timer(0.1).timeout
	await tree.create_timer(1.5).timeout
	tree.quit(0)


static func _play(so: SliceOrbit, wren_said: Array[String]) -> SliceOrbit:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	var ia: Interactables = w.get("interactables") as Interactables
	if not Bellford.active():
		_check(false, "a new game has the river city (Bellford)")
		return so
	# 1. The state the card reaches the launch in: both banks clean, the rocket built at home.
	GameState.flags["bellford_bridge_fixed"] = true
	GameState.flags["bellford_banks_clean"] = true
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	YardBuilds.state()["bench"] = true
	WalkTravel._set_story(ob, "hub_fly_2")
	WalkTravel._apply_state(WalkTravel.S2)
	await WalkTravel._wait(tree, 1.6)
	var site: int = CrashRocket.crash_site(PlanetCfg.current_or("verdance"))
	_check(site > 0, "the crash has a town to come down in (site %d)" % site)
	_check(CrashRocket.pending(w), "the card's flight is the one that fails")
	_check(ob.texts(ob.current())[0] == "Launch the rocket", "the card says Launch the rocket ('%s')" % ob.texts(ob.current())[0])
	_check(ob.step_price().is_empty(), "the launch has no price (%s)" % str(ob.step_price()))
	var tgt: Dictionary = ob.step_target(ob.current())
	_check(tgt.get("pos", null) is Vector3 and os_.rocket_spot.visible and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0,
		"the beam stands on the rocket (%s)" % str(tgt))
	await WalkTravel._stand_at_rocket(so)
	var seen: String = ia.prompt(p.global_position) if ia else ""
	_check(seen == os_.rocket_prompt() and seen.contains(TranslationServer.translate("Launch the rocket")), "by the rocket the prompt says Launch ('%s')" % seen)
	await WalkTravel._shot(tree, "crash_1_launch")
	# 2. E: lift off, no list. The flight is watched, not skipped.
	var said0: int = wren_said.size()
	await WalkTravel._tap(tree, "interact")
	await WalkTravel._frames(tree, 4)
	_check(not os_.picker.is_open, "E at the rocket does not open the list of bases: it just goes")
	_check(os_.hop.flying and os_.hop.crash, "the rocket lifts off on the failing flight (flying %s, crash %s)" % [os_.hop.flying, os_.hop.crash])
	for k: int in 240:
		if not os_.hop.flying:
			break
		await tree.create_timer(0.25).timeout
	await WalkTravel._wait(tree, 2.5)
	_check(not os_.hop.flying, "the flight ends")
	_check(bool(GameState.flags.get("rocket_crashed", false)), "flag rocket_crashed")
	_check(os_.sm.nearest == site and os_.rocket_site() == site, "it came down at site %d (Lumi at %d, the rocket at %d)" % [site, os_.sm.nearest, os_.rocket_site()])
	var air: Array = (CrashRocket.cfg().get("flight", {}) as Dictionary).get("lines", [])
	var heard: int = 0
	for l: Variant in air:
		if wren_said.slice(said0).has(TranslationServer.translate(str(l))):
			heard += 1
	_check(heard >= 1, "WREN speaks in the air (%d of %d lines heard: %s)" % [heard, air.size(), str(wren_said.slice(said0))])
	# 3. The wreck.
	_check(CrashRocket.wrecked() and int(CrashRocket.look()[1]) == ShipModel.COND_WRECK, "the rocket is a wreck (look %s)" % str(CrashRocket.look()))
	_check(str(ob.current().get("id", "")) == "hub_wake_2", "the card is on the town's wake (%s)" % str(ob.current().get("id", "")))
	await WalkTravel._shot(tree, "crash_2_wreck")
	WalkTravel._set_money(0.0, 0.0)
	await WalkTravel._stand_at_rocket(so)
	seen = ia.prompt(p.global_position) if ia else ""
	_check(seen == os_.rocket_prompt() and not seen.begins_with("E"), "by the wreck before its parts are found the prompt says why ('%s')" % seen)
	await WalkTravel._tap(tree, "interact")
	await WalkTravel._frames(tree, 6)
	_check(CrashRocket.wrecked() and not os_.hop.flying and not os_.picker.is_open, "E at the wreck then does nothing")
	so = await WalkTravel._reload(so, "at the wreck")
	w = so.w
	tree = w.get_tree()
	ob = w.get("objectives") as Objectives
	os_ = so.sites
	p = w.get("patch") as Patch
	ia = w.get("interactables") as Interactables
	await WalkTravel._wait(tree, 1.5)
	_check(CrashRocket.wrecked() and os_.rocket_site() == site and str(ob.current().get("id", "")) == "hub_wake_2",
		"Continue: still the wreck at site %d, still the wake card (rocket at %d, card %s)" % [site, os_.rocket_site(), str(ob.current().get("id", ""))])
	# 4. The town woken: its sheds give the repair parts.
	await WalkTravel._finish_station(so, site, false)
	await WalkTravel._wait(tree, 1.5)
	_check(CrashRocket.parts_found(), "waking the town finds the repair parts")
	_check(str(ob.current().get("id", "")) == "repair", "the card says Repair the rocket (%s)" % str(ob.current().get("id", "")))
	var rc: Dictionary = CrashRocket.repair_cost()
	WalkTravel._set_money(float(rc.get("cubes", 0.0)), float(rc.get("parts", 0.0)))
	await WalkTravel._wait(tree, 1.2)
	tgt = ob.step_target(ob.current())
	_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.5, "with the price the beam stands on the wreck (%s)" % str(tgt))
	await WalkTravel._stand_at_rocket(so)
	seen = ia.prompt(p.global_position) if ia else ""
	_check(seen.contains(TranslationServer.translate("Patch the rocket")), "by the wreck the prompt says Patch ('%s')" % seen)
	await WalkTravel._tap(tree, "interact")
	await WalkTravel._wait(tree, 1.5)
	_check(not CrashRocket.wrecked() and bool(GameState.flags.get("rocket_repaired", false)) and int(CrashRocket.look()[1]) == ShipModel.COND_PATCHED,
		"E patches it (look %s)" % str(CrashRocket.look()))
	_check(GameState.get_currency("parts").to_float() < 0.5, "the patch took its Parts")
	await WalkTravel._wait(tree, 2.0)
	_check(str(ob.current().get("id", "")) != "repair", "the card moves on (%s)" % str(ob.current().get("id", "")))
	await WalkTravel._shot(tree, "crash_3_patched")
	await WalkTravel._stand_at_rocket(so)
	await WalkTravel._tap(tree, "interact")
	await WalkTravel._frames(tree, 4)
	_check(os_.picker.is_open, "now E at the rocket opens the list of bases")
	if os_.picker.is_open:
		os_.picker.close()
	return so


static func _check(ok: bool, what: String) -> void:
	WalkTravel._check(ok, what)
