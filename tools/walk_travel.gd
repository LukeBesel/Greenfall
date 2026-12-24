class_name WalkTravel
extends RefCounted
## [v9c] Goal audit (owner, 2026-11-13: "all goals ... need to work ... visual and easy to
## understand"): the travel steps played the way a player does, with real input events (the keys
## and mouse buttons the input map binds, and mouse clicks on the real buttons), on the real globe.
##   station 2 (hub_fly_2, hub_wake_2): the rocket marked; E at the rocket opens its list; a click on
##     Fly by NEXT STOP flies (E skips); control comes back on landing, the title says why we came,
##     the card turns to "Wake station 2", the hex to clean is outlined; real scooping there counts;
##     junk back on a cleaned hex keeps the count; E at the landmark without the price is refused
##     with a line, with it wakes the station (reward, next step, nothing left on the landmark);
##     with no cubes at all the rocket still flies home.
##   station 6 (rocket_tier_3, hub_fly_6, hub_wake_6, home_drive_5): the far station is locked in
##     the rocket's list (Fly off, a reason) until Mk III; E at the bench opens on the rocket's row
##     and a click upgrades it; the flight, the wake as above; with six stations awake the rocket's
##     wake is the ending (owner, 8 Dec: one planet; _ending): WREN calls Lumi home, the card says
##     "Go home" with the beam on the rocket, the rocket's list offers no Other planets and no drive
##     is sold; a click flies home; at the home base the finale plays, the credits are skipped by a
##     key, the end card comes, E closes it and the goals go on.
## --walk-travel-ending: the ending alone, from a fresh game with the six stations woken free (the
##     long walk above ends with the same steps); it saves, and a second run with --walk-travel-end
##     (same --save-dir, no --fresh) checks the save after the ending.
## How the start states are made (dev, a state a player is really in; checked against an autoplay
## run's steps): the card set to the step, the price the step asks for given (as the autoplay bot had
## it at that step), stations 2-5 woken free for the late part, and the hexes past the first real
## scoop cleared by the crews' own cell clean (the cleaning itself is the hex audit's to prove;
## --hex-audit-hubs shows each far pad has its four finishable hexes).
## --walk-travel[=S] (after S s, default 8): prints [walk-travel] lines, exit 1 on a failure.
## --walk-travel-back: [v10base] the owner's trip of playtest 3 (there, Continue, back, Continue): the
## start yard still stands and works, and the ship flies nose first (_there_and_back).
## --walk-travel-midflight: the pause key in the middle of a hop (the flight waits under the menu,
## closing it gives no control in the air), then Quit and Continue mid-flight and during the landing:
## Lumi stands on the ground by the rocket's pad each time (_midflight).
## --walk-travel-save: saves at station 2 after starting its crew and cleaning two hexes. A second run
## with --walk-travel-resume (same --save-dir, no --fresh) checks the station came back and finishes it.
## tools/check_exit.sh runs all three.

## The player on arriving, from autoplay runs stopped there (--autoplay --time-scale=8
## --stop-at=landed_N_s, then --walk-travel-state): station 2 at 18.5 game min, station 6 at 97 game min (time-scale 8).
const S2: Dictionary = {"cubes": 1531.0, "parts": 191.0, "upgrades": {"baler": 1, "compartment_size": 1, "lift_strength": 2, "multi_lock": 1, "scoop_speed": 1}}
const S6: Dictionary = {"cubes": 413910.0, "parts": 101.0, "upgrades": {"auto_compactor": 1, "baler": 1, "compartment_size": 12, "lift_strength": 2, "multi_lock": 4, "scoop_speed": 11, "scoop_width": 10, "laser_reach": 7, "magnet_arm": 3, "tread_speed": 12, "hover_jets": 1, "detector_range": 6}}

static var _toasts: Array[String] = []
static var purse_at_quit: Array = []  # [cubes, parts] at the last click on Quit (the walks compare a load with it)
static var _wren: Array[String] = []  # every line WREN started since the walk began (the ending checks one said before it looks)
static var _fails: Array[String] = []
const TAG: String = "[walk-travel]"


static var _live: bool = false
static var _reborn: SliceOrbit = null


static func run_dev(so: SliceOrbit) -> void:
	if _live:  # [v10base] a Continue built a new world: the walk already running picks it up (_reload)
		_reborn = so
		return
	_live = true
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-travel", 8.0)).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("objectives") != null and so.sites != null and so.sites.purpose != null:
			break
		await tree.create_timer(0.5).timeout
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
	var wr0: Wren = w.get("wren") as Wren
	if wr0:
		wr0.line_started.connect(func(t: String, _st: int) -> void: _wren.append(t))
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.stage_bin(w)
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		# [v9a] and tell the card, as the checklist's last step does: the card kept the first step
		# ("Fix the Settlers' old bench") as its line at station 2 and hid the outpost's price.
		tut.call("_announce")
	if DevHooks.has("walk-travel-state"):  # print the loaded save's player state (an autoplay stop) and quit
		var ups: Dictionary = {}
		for k: String in GameState.upgrades:
			if int(GameState.upgrades[k]) > 0:
				ups[k] = GameState.upgrades[k]
		var ob0: Objectives = w.get("objectives") as Objectives
		print("%s state: step '%s', at site %d, lift_class %d, cubes %.0f, parts %.0f, upgrades %s, robots %s" % [TAG, str(ob0.current().get("id", "")),
			so.sites.sm.nearest, Pace.lift_class(), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(), JSON.stringify(ups),
			str((w.get("fleet") as Fleet).robot_total()) if w.get("fleet") is Fleet else "?"])
		tree.quit(0)
		return
	if DevHooks.has("fresh") and not Hub.rocket_built():
		WalkBellford.stage_route()
	if DevHooks.has("walk-travel-returns"):
		await Loader.wait_done()
		await WalkBases.returns(so)
	elif DevHooks.has("walk-travel-planet"):  # [v14travel] off Verdance and back (tools/walk_bases.gd)
		await WalkBases.planet_trip(so)
	elif DevHooks.has("walk-travel-all"):  # [v14travel] every base, both ways, a reload at each (tools/walk_bases.gd)
		await WalkBases.run(so)
	elif DevHooks.has("walk-travel-resume"):
		await _resume(so)
	elif DevHooks.has("walk-travel-end"):
		await _after_end(so)
	elif DevHooks.has("walk-travel-ending"):
		await _ending_alone(so)
	elif DevHooks.has("walk-travel-back"):
		await _there_and_back(so)
	elif DevHooks.has("walk-travel-midflight"):
		await _midflight(so)
	else:
		await _station_two(so)
		if not DevHooks.has("walk-travel-save"):
			await _late(so)
	_end(tree)


static func _end(tree: SceneTree) -> void:
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if _fails.is_empty() else 1)


# --- Station 2 ---------------------------------------------------------------------------------

static func _station_two(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var p: Patch = w.get("patch") as Patch
	# The state the card reaches hub_fly_2 in: three robots, ten hexes, and the
	# shuttle built by the player ([v10pace]: no rocket stands before; tools/walk_home.gd plays the build).
	_check(not os_.rocket_unlocked() and not os_.rocket_spot.visible, "no rocket stands on the pad before the shuttle is built")
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	_set_story(ob, "hub_fly_2")
	YardBuilds.state()["bench"] = true  # the workbench was fixed in the first minutes
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0)), 3.0)
	var site: int = HubPlan.next_site(hp.planet)
	_check(site == 9, "the next station is Garden Row (site %d)" % site)
	_apply_state(S2)
	var cost: Dictionary = HubPlan.wake_cost(hp.planet)
	# 1. Short of the base's wake price: a short wallet still flies, so the beam stands on the rocket all the
	# same and the fly step shows no price (play-tester: "cubes 61K / 200K" on "Fly to the next base"
	# read as the flight's price; the wake step carries it, where it is paid).
	_set_money(float(cost.get("cubes", 0)) * 0.5, 0.0)
	await _wait(tree, 1.6)
	_check(os_.rocket_spot.visible, "the rocket stands on the pad once the shuttle is built")
	var tgt: Dictionary = ob.step_target(ob.current())
	_check(str(ob.current().get("id", "")) == "hub_fly_2" and tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0
		and ob.step_price().is_empty() and not ob.situation_price,
		"short of the wake price: the fly step has no price and the beam stands on the rocket (situation '%s')" % ob.situation)
	# 2. Enough for the station: the beam stands on the rocket.
	_set_money(float(S2["cubes"]), float(S2["parts"]))
	await _wait(tree, 1.6)
	tgt = ob.step_target(ob.current())
	_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0
		and ob.waypoint_target() is Vector3, "with the price: the beam stands on the rocket (%s, card '%s')" % [str(tgt), str(ob.current().get("id", ""))])
	_stand(so, p, os_.sm.pad_xf(0) * Vector3(9.0, 0, 7.0), os_.rocket_spot.global_position)
	await _shot(tree, "1_rocket_beam")
	var yard: Dictionary = _yard(so)  # [v10base] what stands in the yard on leaving (checked on the way home)
	var yard_shown: Dictionary = _yard_shown(yard)
	var yard_had: Dictionary = {}
	for k: String in yard:
		if yard[k] != null:
			yard_had[k] = true
	# 3. E at the rocket opens its list; a click on Fly by NEXT STOP flies there.
	await _fly_by_click(so, site, true)
	_check(GameState.stats.get("hubs_seen", 0) >= 1 and str(ob.current().get("id", "")) == "hub_wake_2",
		"landed: hubs_seen 1, the card says '%s'" % ob.texts(ob.current())[0])
	# 3b. The base is empty: its trash bin comes first.
	await _bin_spot(so, site)
	# 4. The station's first clean step, with the hex outlined.
	for k: int in 12:  # the card's next-step beat first
		await _wait(tree, 0.5)
		if ob.target_hex >= 0:
			break
	var st: Dictionary = hp.current_step(site)
	_check(st.get("do", "") == "clean" and int(st["have"]) == 0 and hp.card_text.contains(hp.step_text(site, st)),
		"the station's card: '%s'" % hp.card_text)
	tgt = ob.step_target(ob.current())
	_check(str(tgt.get("to", "")) == "hex" and ob.target_hex >= 0 and _in_region(os_, site, ob.target_hex),
		"the hex to clean is outlined, in the station's ground (hex %d)" % ob.target_hex)
	_count_hexes(so, ob, p, site)
	await _wait(tree, 4.0)
	await _shot(tree, "2_station_card")
	var stop_at: int = 2 if DevHooks.has("walk-travel-save") else 0
	if not await _prepare_station(so, site, true, stop_at):
		return
	if stop_at > 0:
		_check(int(hp.crew_summary(site).get("robots", 0)) >= 1, "the local crew is working before the save")
		print("%s saved mid-chain at site %d: %s" % [TAG, site, str(SaveManager.save_game())])
		return
	if DevHooks.has("walk-travel-pad"):  # the controller pass: the wake by A, then stop
		await _finish_station(so, site, false)
		return
	await _finish_station(so, site, true)
	if HubPlan.woken(site) and not FarYard.is_built(site, "locker"):  # awake is base level 2: its Locker can be built
		await _build_spot(so, site, "locker", false)
	# 6. Stranded? No cubes at all: the rocket still flies home.
	_set_money(0.0, 0.0)
	await _fly_by_click(so, 0, false)
	_check(hp.site == 0 or os_.sm.nearest == 0, "with no cubes the rocket flies home (at site %d)" % os_.sm.nearest)
	await _home_check(so, yard_had, yard_shown, "home from station 2")


## Follow the card through cleanup, machines and the first local robot. The cleanup targets
## on either side of building the crew are both totals since arrival, including on Continue.
static func _prepare_station(so: SliceOrbit, site: int, real_clean: bool, stop_at: int = 0, must_sell: bool = false) -> bool:
	var hp: HubPurpose = so.sites.purpose
	var tree: SceneTree = so.w.get_tree()
	var sold: bool = false
	for k: int in HubPlan.chain(hp.planet, site).size() + 1:
		var st: Dictionary = hp.current_step(site)
		match str(st.get("do", "")):
			"clean":
				var target: int = int(st["need"])
				if stop_at > 0:
					target = mini(target, stop_at)
				if real_clean:
					var parts0: float = GameState.get_currency("parts").to_float()
					await _clean_real(so, site, target, 900.0)
					print("%s   Parts found while cleaning here: %+.0f" % [TAG, GameState.get_currency("parts").to_float() - parts0])
				else:
					# A resumed save can have fewer clean hexes on the ground than its best.
					_clean_cells(so.sites, site, target - hp.cleaned_here(site))
				await _wait(tree, 1.2)
				var count: int = _station_cleaned(hp, site)
				_check(count >= target, "site %d has %d / %d clean hexes since arrival ('%s')" % [site, count, target, hp.card_text])
				if count < target:
					return false
				if stop_at > 0 and target == stop_at:
					return true
			"build" when str(st["id"]) == FarYard.BIN:
				await _bin_spot(so, site)
				await _wait(tree, 1.2)
			"build":
				if not sold:
					await _far_sell(so, site, real_clean or must_sell)
					sold = true
				var id: String = str(st["id"])
				await _build_spot(so, site, id)
				await _wait(tree, 1.2)
			"robot":
				await _robot_step(so, site)
			"job":  # the base's own work: tools/tw_jobs_preview.gd walks it
				HubPlan.finish_job(site, st["step"])
			_:
				if stop_at > 0:
					var reached: bool = _station_cleaned(hp, site) >= stop_at
					_check(reached, "the station reached the save milestone")
					return reached
				return true
		if hp.current_step(site) == st:
			_check(false, "site %d stalled on %s" % [site, str(st)])
			return false
	_check(false, "site %d did not finish its setup" % site)
	return false


## The rest of a station's chain from wherever it stands, then the wake by E.
static func _finish_station(so: SliceOrbit, site: int, redirty: bool) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var p: Patch = w.get("patch") as Patch
	var step_id: String = str(ob.current().get("id", ""))
	# The one beam is the card's (owner's rule: one beam, only for the card's step). At a base off the
	# card's road (the card is on another step) the base shows its own card and the landmark's mark,
	# and draws no beam of its own.
	var on_road: bool = str(ob.current().get("key", "")) == "hubs_woken"
	if not await _prepare_station(so, site, false):
		return
	var st: Dictionary = hp.current_step(site)
	if str(st.get("do", "")) == "outposts":
		var op: Variant = hp.outpost_target()
		var wt: Variant = ob.waypoint_target()
		_check(op is Vector3 and wt is Vector3 and (wt as Vector3).distance_to(op) < 1.0, "the outpost step: the beam stands on the ruined outpost")
		var ops: Outposts = w.get("outposts") as Outposts
		if op is Vector3 and ops and ops.hub_index == site:
			# Its hex cleared (the crews' cell clean), then E by it with the price: repaired.
			var k: int = -1
			for i: int in ops.items.size():
				var oa: Node3D = ops.items[i].anchor if ops.items[i].anchor else ops.items[i]
				if oa.global_position.distance_to(op) < 0.5:
					k = i
			var oc: Variant = os_.so.get("crews")
			(oc as Object).call("work_cell", int(ops.spots[k]["hex"]), 0.0)
			var rc: Dictionary = ops.repair_cost(k)
			_set_money(float(rc.get("cubes", 0)) + 10.0, float(rc.get("parts", 0)) + 2.0)
			var o3: Vector3 = op
			_stand(so, p, o3 + SphereGrid.frame(o3.normalized()).x * 1.2, o3)
			await _frames(tree, 6)
			print("%s   by the outpost: '%s'" % [TAG, so.interact_prompt(p)])
			await _tap(tree, "interact")
			await _wait(tree, 4.0)
			_check(ops.repaired_count() >= 1, "E by the cleared outpost with the price repairs it")
		else:
			HubPlan.state(site)["outposts"] = int(st.get("need", 1))
		await _wait(tree, 1.2)
		st = hp.current_step(site)
	_check(str(st.get("do", "")) == "wake", "the chain is done: the card asks to wake the landmark ('%s')" % hp.card_text)
	if redirty:  # junk back on a cleaned hex here: the count stays done
		var c: int = _a_clean_cell(os_, site)
		if c >= 0:
			os_.sm.cells.set_junk(c, 1.0)
			await _wait(tree, 1.2)
			_check(hp.can_wake(site), "junk back on a cleaned hex keeps the station ready (step '%s')" % str(hp.current_step(site).get("do", "")))
			os_.sm.cells.set_junk(c, 0.0)
	var lm: Dictionary = hp.landmark(site)
	_check(not lm.is_empty(), "the landmark stands")
	if lm.is_empty():
		return
	var tgt: Dictionary = ob.step_target(ob.current())
	# [beam] On the landmark once the wake can be paid; short of it, out to earn (E there only says no).
	if not on_road:
		_check(_off_road_guide(so, lm["pos"]), "off the card's road (card '%s'): the base's card names the step ('%s'), the landmark is marked, no beam stands on it" % [step_id, hp.card_text])
	elif GameState.can_afford_all(ob.step_price()):
		_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(lm["pos"]) < 1.0, "the beam stands on the landmark")
	else:
		_check(str(tgt.get("to", "")) == "hex", "short of the wake's price (%s) the beam goes out to earn (%s)" % [str(ob.step_price()), str(tgt)])
	var tr_: TargetReach = TargetReach.for_world(w, true)
	var open_at: Vector3 = tr_.open_spot(lm["pos"]) if tr_ else lm["pos"]
	_stand(so, p, open_at, lm["pos"])
	await _frames(tree, 6)
	var ia: Interactables = w.get("interactables") as Interactables
	var seen: String = ia.prompt(p.global_position) if ia else ""
	_check(seen.begins_with("E") and seen == hp.landmark_prompt(), "by the landmark the prompt says '%s'" % seen)
	if not seen.begins_with("E") and ia:  # what holds E there
		print("%s   Lumi %s, landmark %s (%.1f m), open spot %.1f m from it" % [TAG, str(p.global_position), str(lm["pos"]), p.global_position.distance_to(lm["pos"]), open_at.distance_to(lm["pos"])])
		for e: Dictionary in ia._items:
			var n: Node3D = e["node"] as Node3D
			if is_instance_valid(n) and n.is_inside_tree() and n.global_position.distance_to(p.global_position) < 12.0:
				print("%s     E entry %s at %.1f m (reach %.1f, shown %s, prompt '%s')" % [TAG, str(n.get_path()), n.global_position.distance_to(p.global_position), float(e["r"]), n.is_visible_in_tree(), str((e["prompt"] as Callable).call()) if e["prompt"] is Callable else str(e["prompt"])])
	await _shot(tree, "landmark_%d" % site)
	# Short of the price: E is refused with a line.
	var cost: Dictionary = HubPlan.wake_cost(hp.planet)
	_set_money(float(cost.get("cubes", 0)) * 0.5, float(cost.get("parts", 0)))
	var hold_w: Callable = _hold_short(float(cost.get("cubes", 0)) * 0.5)
	_toasts.clear()
	await _wait_input(tree, p)  # [v13goals] a story moment (the Bloom Core's 25% memory) may hold Lumi: a player waits it out too
	print("%s   before E: woken %s, cubes %s, afford %s, prompt '%s'" % [TAG, HubPlan.woken(site), GameState.get_currency("cubes").to_float(), GameState.can_afford_all(cost), ia.prompt(p.global_position)])
	await _tap(tree, "interact")
	await _frames(tree, 4)
	_check(not HubPlan.woken(site) and _said("needs"), "E without the price: not woken, a line why (%s)" % _quote("needs"))
	EventBus.currency_changed.disconnect(hold_w)
	_set_money(float(cost.get("cubes", 0)) + 50.0, float(cost.get("parts", 0)) + 2.0)
	tgt = ob.step_target(ob.current())  # [beam] with the price: the beam on the landmark
	if on_road:
		_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(lm["pos"]) < 1.0, "with the price the beam stands on the landmark (card price %s, wake %s)" % [str(ob.step_price()), str(cost)])
	else:
		_check(_off_road_guide(so, lm["pos"]), "off the card's road, with the price: still the base's card ('%s') and the landmark's mark, no beam on it" % hp.card_text)
	var hs0: int = HubPlan.restored_main(hp.planet)
	_toasts.clear()
	await _wait_input(tree, p)
	await _tap(tree, "interact")
	await _frames(tree, 4)
	_check(HubPlan.woken(site) and HubPlan.restored_main(hp.planet) == hs0 + 1 and _said("awake"),
		"E with the price wakes it: bases %d, a line (%s)" % [HubPlan.restored_main(hp.planet), _quote("awake")])
	await _wait(tree, 5.0)
	var nid: String = str(ob.current().get("id", ""))
	if on_road:
		_check(nid != step_id, "the card moves on: '%s' -> '%s'" % [step_id, nid])
	else:
		_check(nid == step_id, "off the card's road the wake leaves the card on its own step ('%s' -> '%s')" % [step_id, nid])
	var wt: Variant = ob.waypoint_target()
	_check(not (wt is Vector3 and (wt as Vector3).distance_to(lm["pos"]) < 1.0), "nothing points at the woken landmark")
	_check(hp.bench_point() is Vector3, "this base's workbench stands on its spot")


# --- A far base's own yard (planet/sites/far_yard.gd) -------------------------------------------

## Nothing stands at a base Lumi lands at: the trash bin's marked spot is the first job, and E there
## builds it with an empty wallet.
static func _bin_spot(so: SliceOrbit, site: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	var ob: Objectives = w.get("objectives") as Objectives
	var fy: FarYard = FarYard.of(w)
	for k: int in 40:
		if fy and fy.spot_point(site, FarYard.BIN) is Vector3:
			break
		await _wait(tree, 0.25)
	var at: Variant = fy.spot_point(site, FarYard.BIN) if fy else null
	_check(at is Vector3 and fy.bin_waits(site) and fy.depot(site) == null, "no trash bin or scale stands at this base yet, only its marked spot")
	if not at is Vector3:
		return
	_check(FarYard.ORDER.all(func(id: String) -> bool: return not FarYard.is_built(site, id)), "nor does any other machine")
	await _wait(tree, 1.6)
	if str(ob.current().get("key", "")) == "hubs_woken":
		await _yard_guide(so, site, at, "the bin's spot")
	_stand(so, p, at, so.sites.sm.pad_xf(site).origin)
	await _frames(tree, 6)
	var ia: Interactables = w.get("interactables") as Interactables
	var seen: String = ia.prompt(p.global_position) if ia else ""
	_check(seen.begins_with("E") and seen.contains("Build"), "at the spot the prompt says '%s'" % seen)
	await _shot(tree, "spot_bin_%d" % site)
	var keep: Array[float] = [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
	_set_money(0.0, 0.0)
	await _tap(tree, "interact")
	await _wait(tree, 1.0)
	_check(FarYard.is_built(site, FarYard.BIN) and fy.depot(site) != null, "E builds the trash bin with an empty wallet")
	_set_money(keep[0] + GameState.get_currency("cubes").to_float(), keep[1])
	await _shot(tree, "built_bin_%d" % site)
	# Off the new scale again: it would take the next bale the moment it is pressed.
	var pad: Vector3 = so.sites.sm.pad_xf(site).origin
	_stand(so, p, (at as Vector3) + (pad - (at as Vector3)).normalized() * 9.0, at)


## [v10base] The far base's bin, once built: a bale carried onto its scale sells there (real keys:
## the bale key, or E by a bale lying about, then Lumi stood on the scale plate).
static func _far_sell(so: SliceOrbit, site: int, must: bool) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	var fy: FarYard = FarYard.of(w)
	var dep: Depot = fy.depot(site) if fy else null
	_check(dep != null and dep.is_visible_in_tree(), "this base has its own trash bin and scale on the pad")
	if dep == null:
		return
	var bp: Variant = Objectives.bin_point(w)
	_check(bp is Vector3 and (bp as Vector3).distance_to(dep.global_position) < 8.0, "the card's bin is this base's bin (%.0f m from its scale)" % ((bp as Vector3).distance_to(dep.global_position) if bp is Vector3 else -1.0))
	if DevHooks.has("walk-travel-shots"):
		_stand(so, p, dep.global_position + dep.global_basis.z * 4.0, dep.global_position)
		await _shot(tree, "far_bin_%d" % site)
		return
	if must and p.carried.is_empty() and p.compartment.fill <= 0.0:  # the chest went into this bin while cleaning: scoop a little more
		var jh: int = _junk_hex_near(so, site, p.global_position, dep.global_position)  # out of the bin's reach (it takes a chest)
		_check(jh >= 0, "junk to scoop round this base, out of its bin's reach")
		if jh >= 0:
			await _scoop_real(so, p, jh)
	var press: bool = Pace.baler_unlocked() and not Pace.dump_allowed()
	if not press:  # no Baler yet: the chest itself is emptied into this base's bin
		if p.compartment.fill <= 0.0 and not must:
			print("%s   nothing in the chest here: the sale is played at station 2" % TAG)
			return
		var cc0: float = GameState.get_currency("cubes").to_float()
		var f0: float = p.compartment.fill
		_stand(so, p, dep.bin_world() + (dep.global_position - dep.bin_world()).normalized() * 1.4, dep.bin_world())
		for k: int in 40:
			await _wait(tree, 0.25)
			if p.compartment.fill <= 0.0:
				break
		_check(f0 > 0.0 and p.compartment.fill <= 0.0 and GameState.get_currency("cubes").to_float() > cc0,
			"at this base's bin the chest empties and pays: fill %.1f -> %.1f, cubes %.0f -> %.0f" % [f0, p.compartment.fill, cc0, GameState.get_currency("cubes").to_float()])
		return
	if p.carried.is_empty() and p.compartment.fill > 0.0:
		for k: int in 20:  # what is still flying into the chest lands first (the press waits for it)
			if p.compartment.pending <= 0.0:
				break
			await _wait(tree, 0.2)
		await _tap(tree, "cube")
		for k: int in 15:
			await _wait(tree, 0.2)
			if not p.carried.is_empty():
				break
	if p.carried.is_empty():  # a bale set down while cleaning here: E by it picks it up
		var near: JunkCube = null
		var bd: float = 60.0  # this base's bales only
		for n: Node in tree.get_nodes_in_group("junk_cube"):
			var c: JunkCube = n as JunkCube
			if c == null or c.carried or c.claimed:
				continue
			var d: float = c.global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				near = c
		if near:
			_stand(so, p, near.global_position + SphereGrid.frame(near.global_position.normalized()).x * 0.9, near.global_position)
			await _frames(tree, 6)
			await _tap(tree, "interact")
			await _wait(tree, 0.5)
	if p.carried.is_empty() and not must:  # no cleaning was played at this base: nothing to sell
		print("%s   no bale at hand here: the sale is played at station 2" % TAG)
		return
	_check(not p.carried.is_empty(), "Lumi carries a bale to sell (%d)%s" % [p.carried.size(), "" if not p.carried.is_empty() else
		"; chest %.2f, flying in %.2f, pressing %.2f, held by a scene %s, input %s, press unlocked %s" % [p.compartment.fill, p.compartment.pending, p._cubing, str(p.cine_hold), str(p.input.get("enabled")), str(Pace.baler_unlocked())]])
	if p.carried.is_empty():
		return
	# Play-tester item 4: with a bale in hand the card names this base's scale, and the beam stands on it
	# (it said "Carry your bale home", and the beam went to the rocket).
	var ob: Objectives = w.get("objectives") as Objectives
	_stand(so, p, dep.global_position + dep.global_basis.z * 5.0, dep.global_position)
	for k: int in 16:
		await _wait(tree, 0.25)
		if ob.situation.contains("scale"):
			break
	var bt: Variant = ob.waypoint_target()
	_check(ob.situation == TranslationServer.translate("Carry your bale to the scale by this base's bin.") and bt is Vector3 and (bt as Vector3).distance_to(dep.global_position) < 1.5,
		"carrying a bale here: the card says '%s', the beam stands %s m from this base's scale" % [ob.situation, "%.1f" % (bt as Vector3).distance_to(dep.global_position) if bt is Vector3 else "nowhere,"])
	var c0: float = GameState.get_currency("cubes").to_float()
	var sold0: int = dep.cashed
	_stand(so, p, dep.global_position, dep.bin_world())
	for k: int in 40:
		await _wait(tree, 0.25)
		if p.carried.is_empty() and GameState.get_currency("cubes").to_float() > c0:
			break
	_check(p.carried.is_empty() and GameState.get_currency("cubes").to_float() > c0,
		"on this base's scale the bale sells: cubes %.0f -> %.0f (%d cashed here)" % [c0, GameState.get_currency("cubes").to_float(), dep.cashed - sold0])


## The dirty land hex with junk nearest Lumi round base `site` (within 70 m of its middle), or -1.
static func _junk_hex_near(so: SliceOrbit, site: int, at: Vector3, bin: Vector3) -> int:
	var g: OrbitPlanet = so.globe
	var f: SphereField = g.field
	var c0: int = int(g.sites[site]["cell"])
	var best: int = -1
	var bd: float = INF
	for c: int in g.grid.cells_within(g.grid.centers[c0], 70.0, c0):
		if f.hex_hub[c] == 1 or f.hex_clean[c] == 1 or f.hex_water[c] == 1:
			continue
		if f.hex_center(c).distance_to(bin) < 22.0:
			continue
		var d: float = f.hex_center(c).distance_to(at)
		if d < bd:
			bd = d
			best = c
	return best


## Check the route before moving into interaction range. The Bot Bay may
## have just closed with Lumi still standing at its controls.
static func _yard_guide(so: SliceOrbit, site: int, at: Vector3, job: String) -> void:
	var ob := so.w.get("objectives") as Objectives
	var p := so.w.get("patch") as Patch
	if p.global_position.distance_to(at) < 6.0:
		var pad := so.sites.sm.pad_xf(site)
		var side := -1.0 if (at - pad.origin).dot(pad.basis.x) > 0.0 else 1.0
		_stand(so, p, pad * Vector3(4.5 * side, 0, -3.0), at)
		await _frames(so.w.get_tree(), 6)
	var keep: Array[float] = [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
	var bill := ob.step_price()
	if not bill.is_empty():
		_set_money(0.0, 0.0)
		_check(ob.step_target(ob.current()).get("to") == "hex", "short of the %s price, the guide points to salvage" % job)
		_set_money(float(bill.get("cubes", 0)), float(bill.get("parts", 0)))
	var wt: Variant = ob.waypoint_target()
	var distance := p.global_position.distance_to(at)
	_check(distance >= 6.0 and wt is Vector3 and (wt as Vector3).distance_to(at) < 1.5,
		"with the price, the beam marks %s from %.1f m away" % [job, distance])
	if not bill.is_empty():
		_set_money(keep[0], keep[1])


## The base's build step: the marked spot, its sign, the beam; E short of the price is refused with
## a line; E with the price builds the machine there; it then works (the bench opens by E).
static func _build_spot(so: SliceOrbit, site: int, id: String, chain: bool = true) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	var p: Patch = w.get("patch") as Patch
	var fy: FarYard = FarYard.of(w)
	var at: Variant = fy.spot_point(site, id) if fy else null
	var mark: Node3D = fy.spot_node(site, id) if fy else null
	_check(at is Vector3 and mark != null and mark.is_visible_in_tree() and mark.get_node_or_null("Sign") != null,
		"the %s's build spot is marked on the pad, with its picture sign" % id)
	if not (at is Vector3):
		return
	if chain:  # the base's chain asks for this one (the Locker is optional)
		for k: int in 12:  # the station card refreshes on its own poll
			if hp.card_text.contains("marked spot"):
				break
			await _wait(tree, 0.25)
		_check(hp.card_text.contains("marked spot"), "the base's card: '%s'" % hp.card_text)
		await _wait(tree, 1.6)
		if str(ob.current().get("key", "")) == "hubs_woken":
			await _yard_guide(so, site, at, id + " build spot")
		else:  # off the card's road: the one beam stays the card's; the spot's outline and sign and the base's card say it
			_check(_off_road_guide(so, at), "off the card's road (card '%s'): the base's card names the build ('%s'), no beam stands on the spot" % [str(ob.current().get("id", "")), hp.card_text])
	var a3: Vector3 = at
	var look: Vector3 = mark.global_position
	_stand(so, p, a3, mark.global_position)
	await _frames(tree, 6)
	var ia: Interactables = w.get("interactables") as Interactables
	var seen: String = ia.prompt(p.global_position) if ia else ""
	_check(seen.begins_with("E") and seen.contains("Build"), "at the spot the prompt says '%s'" % seen)
	await _shot(tree, "spot_%s_%d" % [id, site])
	var cost: Dictionary = FarYard.cost(hp.planet, id)
	var keep: Array = [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
	_set_money(float(cost.get("cubes", 0)) * 0.5, 0.0)
	var hold_b: Callable = _hold_short(float(cost.get("cubes", 0)) * 0.5)
	_toasts.clear()
	await _tap(tree, "interact")
	await _frames(tree, 4)
	EventBus.currency_changed.disconnect(hold_b)
	if not _said("needs"):
		_press_report(so, p)
	_check(not FarYard.is_built(site, id) and _said("needs"), "E without the price: not built, a line why (%s)" % _quote("needs"))
	_set_money(maxf(float(keep[0]), float(cost.get("cubes", 0)) + 20.0), maxf(float(keep[1]), float(cost.get("parts", 0)) + 2.0))
	var paid: Array = [0.0]  # the cubes taken in one go (the base's own income keeps coming in)
	var last: Array = [GameState.get_currency("cubes").to_float()]
	var watch := func(cur: String, amt: BigNum) -> void:
		if cur == "cubes":
			paid[0] = maxf(float(paid[0]), float(last[0]) - amt.to_float())
			last[0] = amt.to_float()
	EventBus.currency_changed.connect(watch)
	_toasts.clear()
	var first: bool = not Once.done("far_built")  # only the first build away from home says so
	await _tap(tree, "interact")
	await _wait(tree, 1.5)
	EventBus.currency_changed.disconnect(watch)
	_check(FarYard.is_built(site, id) and absf(float(paid[0]) - float(cost.get("cubes", 0))) < 0.6 and _said("Built") == first,
		"E with the price builds it there and takes the price (%.0f cubes; %s)" % [float(paid[0]), _quote("Built")])
	# The marking looks twice a game second (BuildSpot.CHECK_S). _wait above counts real seconds, in
	# which a slow machine may run only a few frames, so give it up to 3 game seconds more.
	for k: int in 12:
		if not is_instance_valid(mark) or not mark.is_inside_tree():
			break
		await _frames(tree, Engine.physics_ticks_per_second / 4)
	_check(not is_instance_valid(mark) or not mark.is_inside_tree(), "the spot's marking is gone once it is built")
	await _shot(tree, "built_%s_%d" % [id, site])
	if id == "bench":
		var bp: Variant = hp.bench_point()
		_check(bp is Vector3, "the workbench stands on its spot")
		if bp is Vector3:
			_stand(so, p, a3, bp)
			await _frames(tree, 6)
			var pr: String = so.interact_prompt(p)
			await _tap(tree, "interact")
			await _wait(tree, 1.0)
			var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
			if up == null or not up.is_open:
				_press_report(so, p)
			_check(up != null and up.is_open, "E at this base's workbench opens it (prompt '%s')" % pr)
			if up and up.is_open:
				await _tap(tree, "ui_cancel")
				await _wait(tree, 0.6)
	elif id == "locker":  # the built Locker opens by E at its spot, and closes again
		_stand(so, p, a3, look)
		await _frames(tree, 6)
		var lpr: String = ia.prompt(p.global_position) if ia else ""
		await _tap(tree, "interact")
		await _wait(tree, 1.0)
		var lk: LockerCabinet = w.get_node_or_null("LockerCabinet") as LockerCabinet
		var ov: Variant = lk.get("_overlay") if lk else null
		_check(lpr.contains("locker") and ov is Node and is_instance_valid(ov), "E at this base's Locker opens the Locker (prompt '%s')" % lpr)
		await _shot(tree, "locker_open_%d" % site)
		await _tap(tree, "ui_cancel")
		await _wait(tree, 1.0)
		ov = lk.get("_overlay") if lk else null
		_check(not (ov is Node and is_instance_valid(ov)) and (p.input as PlayerInput).enabled, "Esc shuts the Locker and Lumi moves again")
	elif id == "bot_bay":  # the built Bot Bay: E opens its own screen; a robot built there rolls out at this base
		var bay: BotBay = BotBay.of(w, str(site))
		_check(bay != null and bay.is_visible_in_tree(), "this base's Bot Bay stands on its spot")
		if bay == null:
			return
		_stand(so, p, bay.stand_point(), bay.global_position)
		await _frames(tree, 6)
		var bpr: String = ia.prompt(p.global_position) if ia else ""
		await _tap(tree, "interact")
		await _wait(tree, 1.0)
		if not bay.is_open() and bool((w.get("core_charge") as CoreCharge).get("_busy")):
			await _tap(tree, "interact")  # a Bloom Core film began in the same moment and took the key: E again after it
			await _wait(tree, 1.0)
		_check(bpr.contains("Bot Bay") and bay.is_open() and str(bay.screen.get("_tab")) == "bots", "E at this base's Bot Bay opens its own screen (prompt '%s')" % bpr)
		if not bay.is_open():
			return
		await _shot(tree, "botbay_open_%d" % site)
		if chain:  # the base's chain asks for its robot next: played by _robot_step
			await _tap(tree, "ui_cancel")
			await _wait(tree, 0.8)
			_set_money(float(keep[0]), float(keep[1]))
			return
		var fl: Fleet = w.get("fleet") as Fleet
		_set_money(maxf(GameState.get_currency("cubes").to_float(), fl.build_cost("scoopie").to_float() + 20.0), maxf(GameState.get_currency("parts").to_float(), fl.build_parts("scoopie").to_float() + 2.0))
		await _frames(tree, 4)
		var had: int = int(hp.crew_summary(site).get("robots", 0))  # this base's own crew (the globe's robots are crew units)
		var why_not: String = fl.build_block_reason("scoopie")
		var ld: ListDetail = bay.screen.get("_panel") as ListDetail
		var row: Button = (ld.get("_rows") as Dictionary).get("build_scoopie") as Button if ld else null
		if row == null and ld:
			ld.select_id("build_scoopie")
			await _frames(tree, 3)
			row = (ld.get("_rows") as Dictionary).get("build_scoopie") as Button
		_check(row != null, "the Bot Bay's screen has the Scoopie's row")
		if row:
			await _click(tree, (row.get_meta("parts") as Array)[3] as Control)
			await _release_scoopie(tree, bay, fl as SphereFleet, row)
			await _wait(tree, 1.0)
		var now_n: int = int(hp.crew_summary(site).get("robots", 0))
		_check(now_n == had + 1, "a click builds a Scoopie; it joins this base's own crew (%d -> %d robots here%s)" % [had, now_n, "" if why_not == "" else "; '%s'" % why_not])
		if bay.is_open():
			await _tap(tree, "ui_cancel")
			await _wait(tree, 0.8)
		_check(not bay.is_open() and (p.input as PlayerInput).enabled, "the Bot Bay's screen is shut and Lumi moves again")
		await _shot(tree, "botbay_robot_%d" % site)
	_set_money(float(keep[0]), float(keep[1]))


static func _release_scoopie(tree: SceneTree, bay: BotBay, fleet: SphereFleet, row: Button) -> void:
	var order: Dictionary = fleet.bay_orders().get(bay.key, {})
	if order.get("type") != "scoopie":
		_check(false, "the local Bay has no paid Scoopie")
		return
	var speed := Engine.time_scale
	Engine.time_scale = 8.0
	await tree.create_timer(float(order.left) + 1.0).timeout
	Engine.time_scale = speed
	await _wait(tree, 0.5)
	await _click(tree, (row.get_meta("parts") as Array)[3] as Control)
	_check(not fleet.bay_orders().has(bay.key), "released the local Scoopie")


## The base's "Build a robot at the Bot Bay" step: the card says it, the beam stands in front of
## this base's Bot Bay; if the Bot Bay's own check (in _build_spot) has not built one yet, E and a
## click on the Scoopie's row do. Then the chain moves on.
static func _robot_step(so: SliceOrbit, site: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	var p: Patch = w.get("patch") as Patch
	var bay: BotBay = BotBay.of(w, str(site))
	var fl: Fleet = w.get("fleet") as Fleet
	if bay == null or fl == null:
		_check(false, "the robot step: this base's Bot Bay stands")
		return
	var keep: Array[float] = [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
	_check(hp.card_text.contains("Bot Bay"), "the robot step: the card asks for a robot at the Bot Bay ('%s')" % hp.card_text)
	if str(ob.current().get("key", "")) == "hubs_woken":
		await _yard_guide(so, site, bay.stand_point(), "robot at the Bot Bay")
	else:
		_check(_off_road_guide(so, bay.stand_point()), "the base's card points to the Bot Bay while the beam stays on the mission")
	# The price in hand before E, as a player walks up with it: the screen's rows refresh four times a
	# second, so money given 4 frames before the click left the Scoopie's row "short" and the click was
	# refused ("Not enough cubes or parts.") whenever Lumi came short of it (--walk-journey, a fresh game).
	_set_money(maxf(keep[0], fl.build_cost("scoopie").to_float() + 20.0), maxf(keep[1], fl.build_parts("scoopie").to_float() + 2.0))
	_stand(so, p, bay.stand_point(), bay.global_position)
	await _frames(tree, 6)
	await _tap(tree, "interact")
	await _wait(tree, 1.0)
	_check(bay.is_open(), "the robot step: E at the Bot Bay opens its screen")
	await _frames(tree, 4)
	var ld: ListDetail = bay.screen.get("_panel") as ListDetail if bay.is_open() else null
	var row: Button = (ld.get("_rows") as Dictionary).get("build_scoopie") as Button if ld else null
	if row == null and ld:
		ld.select_id("build_scoopie")
		await _frames(tree, 3)
		row = (ld.get("_rows") as Dictionary).get("build_scoopie") as Button
	if row:
		await _click(tree, (row.get_meta("parts") as Array)[3] as Control)
		await _release_scoopie(tree, bay, fl as SphereFleet, row)
		await _wait(tree, 1.0)
	if bay.is_open():
		await _tap(tree, "ui_cancel")
		await _wait(tree, 0.8)
	await _wait(tree, 1.2)
	_check(str(hp.current_step(site).get("do", "")) != "robot" and int(hp.crew_summary(site).get("robots", 0)) >= 1,
		"the robot step: a Scoopie built here finishes it (%d robots here; next '%s')" % [int(hp.crew_summary(site).get("robots", 0)), str(hp.current_step(site).get("do", ""))])
	_set_money(keep[0], keep[1])


# --- Home again: the yard still stands -------------------------------------------------------

## [v10base] Owner playtest 3 #103: "I returned back and there is no workbench anymore." What stands
## in the start yard: name -> node (the things a player uses there).
static func _yard(so: SliceOrbit) -> Dictionary:
	var w: Node = so.w
	var sp: SitePrefab = so.globe.site_manager.prefab(0)
	var d: Dictionary = {"workbench": so.bench, "trash bin": w.get("depot"), "pod": w.get_meta("orbit_pod", null), "camp": w.get("camp"),
		"garden": w.get("garden"), "greenhouse": w.get("first_seed"), "yard models": sp.get_node_or_null("YardSite") if sp else null,
		"signal tower": w.get_node_or_null("SignalTower"), "locker": w.get_node_or_null("LockerCabinet"), "compost press": w.get("composter"),
		"stations": w.get("stations")}
	var ys: Variant = d["yard models"]
	if ys is YardSite:
		for k: String in (ys as YardSite).bits:
			d["yard " + k] = (ys as YardSite).bits[k]
	return d


## "name: gone / off / moved" for everything in `before` that no longer stands as it did.
static func _yard_lost(so: SliceOrbit, before: Dictionary, shown: Dictionary) -> PackedStringArray:
	var lost: PackedStringArray = []
	var now: Dictionary = _yard(so)
	var pad: Vector3 = so.sites.sm.pad_xf(0).origin
	for k: String in before:
		if before[k] == null:
			continue
		var n: Variant = now.get(k)
		if n == null or not is_instance_valid(n) or not (n as Node).is_inside_tree():
			lost.append(k + ": gone")
		elif n is Node3D:
			if bool(shown.get(k, false)) and not (n as Node3D).is_visible_in_tree():
				lost.append(k + ": hidden")
			elif k != "garden" and (n as Node3D).global_position.distance_to(pad) > 160.0:
				lost.append(k + ": %.0f m from the pad" % (n as Node3D).global_position.distance_to(pad))
	return lost


static func _yard_shown(d: Dictionary) -> Dictionary:
	var s: Dictionary = {}
	for k: String in d:
		s[k] = d[k] is Node3D and is_instance_valid(d[k]) and (d[k] as Node3D).is_visible_in_tree()
	return s


## Home at the Landing Yard: everything that stood there still stands, and works with real input
## (E at the bench opens it, the bin and the pod answer).
static func _home_check(so: SliceOrbit, before: Dictionary, shown: Dictionary, what: String) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	await _wait(tree, 2.0)
	var lost: PackedStringArray = _yard_lost(so, before, shown)
	_check(lost.is_empty(), "%s: the yard stands as it was (%d things%s)" % [what, before.size(), "" if lost.is_empty() else "; " + ", ".join(lost)])
	var bench: Node3D = so.bench
	var ok_bench: bool = is_instance_valid(bench) and bench.is_inside_tree() and bench.is_visible_in_tree() and bench.global_position.distance_to(so.bench_position()) < 1.5
	var meshes: int = 0
	if ok_bench:
		for m: Node in bench.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).is_visible_in_tree() and (m as MeshInstance3D).mesh != null:
				meshes += 1
	_check(ok_bench and meshes > 0, "%s: the workbench stands where E opens it (%d meshes shown)" % [what, meshes])
	var bp: Vector3 = so.bench_position()
	_stand(so, p, bp + (bp - so.sites.sm.pad_xf(0).origin).normalized() * 1.6, bp)
	await _frames(tree, 6)
	var seen: String = so.interact_prompt(p)
	await _tap(tree, "interact")
	await _wait(tree, 1.0)
	var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	_check(up != null and up.is_open, "%s: E at the workbench opens it (prompt '%s')" % [what, seen])
	if up and up.is_open:
		await _tap(tree, "ui_cancel")
		await _wait(tree, 0.6)
	var dep: Depot = w.get("depot") as Depot
	if dep and is_instance_valid(dep):
		var ia: Interactables = w.get("interactables") as Interactables
		var bin: Vector3 = so.yard_point("bin")
		_stand(so, p, bin + (so.sites.sm.pad_xf(0).origin - bin).normalized() * 1.4, bin)
		await _frames(tree, 6)
		var bprompt: String = ia.prompt(p.global_position) if ia else ""
		# (Its E prompt is the bin's upgrade offer: it has none when nothing can be offered.)
		_check(dep.is_visible_in_tree() and dep.bin_world().distance_to(bin) < 3.0, "%s: the trash bin stands in its bay (prompt '%s')" % [what, bprompt])


## Where every loose bale lies.
static func _bale_spots(tree: SceneTree) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if c and not c.carried and not c.claimed and c.is_inside_tree():
			out.append(c.global_position)
	return out


## Every bale is still where it lay (within a metre), on the ground, and none came to Lumi or
## onto the home pad.
static func _bales_stayed(so: SliceOrbit, was: Array[Vector3], what: String) -> void:
	var tree: SceneTree = so.w.get_tree()
	var p: Patch = so.w.get("patch") as Patch
	var now: Array[Vector3] = _bale_spots(tree)
	var moved: int = 0
	var worst: float = 0.0
	for a: Vector3 in was:
		var best: float = INF
		for b: Vector3 in now:
			best = minf(best, a.distance_to(b))
		worst = maxf(worst, best)
		moved += 1 if best > 1.0 else 0
	var air: int = 0
	var by_lumi: int = 0
	var pad: Vector3 = so.sites.sm.pad_xf(0).origin
	for b: Vector3 in now:
		var h: float = b.length() - so.globe.terrain.ground(b.normalized()).length()
		air += 1 if h > 1.2 or h < -0.3 else 0
		var was_here: bool = false
		for a: Vector3 in was:
			was_here = was_here or a.distance_to(b) < 1.0
		if not was_here and (b.distance_to(p.global_position) < 15.0 or b.distance_to(pad) < 16.0):
			by_lumi += 1
	_check(now.size() >= was.size() and moved == 0 and air == 0 and by_lumi == 0,
		"%s: the %d bales lie where they were left (%d now; moved over 1 m: %d, farthest %.2f m; in the air or under the ground: %d; turned up by Lumi or on the home pad: %d)" % [what, was.size(), now.size(), moved, worst, air, by_lumi])


## The pause key, a click on Quit, the title, a click on Continue: the world as the save holds it.
## in_air: at once, in the middle of a hop.
## Returns the new world's SliceOrbit (null if it did not come back).
static func _reload(so: SliceOrbit, tag: String, in_air: bool = false) -> SliceOrbit:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	DevHooks.args.erase("fresh")
	DevHooks.args["menu"] = "1"
	_reborn = null
	if not in_air:
		await _wait(tree, 1.0)
	await _tap(tree, "pause")
	if in_air:  # the save is made in the air (_midflight)
		_check(so.sites.hop.flying, "%s: the pause menu opens in the air (progress %.2f)" % [tag, so.sites.hop.progress])
	await tree.create_timer(0.5).timeout
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	var quit: Button = _find_button(pm, "Quit")
	_check(pm != null and pm.is_open and quit != null, "%s: the pause key opens the pause menu with Quit" % tag)
	if quit == null:
		return null
	purse_at_quit = [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]  # what the save must hold (the game is paused under the menu)
	await _click(tree, quit)
	var menu: Node = null
	for k: int in 240:
		var cs: Node = tree.current_scene
		if cs and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_continue") != null and (cs.get("_continue") as Button).is_visible_in_tree():
			menu = cs
			break
		await tree.create_timer(0.5).timeout
	_check(menu != null, "%s: back at the title with Continue" % tag)
	if menu == null:
		return null
	await tree.create_timer(1.5).timeout
	await _click(tree, menu.get("_continue") as Button)
	DevHooks.args.erase("menu")
	for k: int in 600:
		if _reborn != null:
			break
		await tree.create_timer(0.5).timeout
	_check(_reborn != null, "%s: Continue builds the world again" % tag)
	if _reborn == null:
		return null
	var so2: SliceOrbit = _reborn
	var ld: Node = tree.root.get_node_or_null("Loader")
	for k: int in 2400:  # the moment the loading screen lifts: the town Lumi stands in is there
		if ld == null or not bool(ld.get("active")):
			break
		await tree.process_frame
	var sm2: SiteManager = so2.sites.sm if so2.sites else null
	var lp: Vector3 = (so2.w.get("patch") as Node3D).global_position
	var hub: int = -1
	for i: int in (sm2.sites.size() if sm2 else 0):
		if (sm2.sites[i]["transform"] as Transform3D).origin.distance_to(lp) < SiteManager.BUILD_R:
			hub = i
	_check(sm2 != null and hub >= 0 and sm2.prefab(hub) != null and sm2.prefab(hub).is_built,
		"%s: when the loading screen lifts, the town Lumi stands in is built (hub %d)" % [tag, hub])
	for k: int in 480:
		if not bool(so2.w.get("building")) and so2.w.get("objectives") != null and so2.sites != null and so2.sites.purpose != null and so2.w.get("camp") != null:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	# The base Lumi stands at is built in play after the loading screen has gone (the far towns are
	# streamed), and the rocket shows only once it stands. On a busy machine that took longer than
	# the 4 s above ("Continue at station 2: Lumi and the rocket are there" failed once). Wait for
	# the base, and say how long the player looked at a pad without its town and rocket.
	var t0: int = Time.get_ticks_msec()
	for k: int in 240:
		sm2 = so2.sites.sm  # (the walk already holds sm2: a second "var" here stopped every script that names WalkTravel from parsing)
		var pf: SitePrefab = sm2.prefab(sm2.nearest) if sm2 and sm2.nearest >= 0 else null
		if pf != null and pf.is_built and pf.is_inside_tree():
			break
		await tree.create_timer(0.5).timeout
	var late: float = float(Time.get_ticks_msec() - t0) / 1000.0
	if late > 0.6:
		print("%s   %s: the base Lumi stands at was built %.1f s after the 4 s past the loading screen (its town and rocket popped in)" % [TAG, tag, late])
		await tree.create_timer(1.0).timeout  # the rocket's own half-second sync
	_check(late < 110.0, "%s: the base Lumi stands at gets built after Continue (%.0f s)" % [tag, late])
	return so2


## --walk-travel-back: the owner's trip (playtest 3). The Landing Yard, the hop to station 2 watched
## to the end (the nose leads), quit and Continue there, the hop home, quit and Continue at home;
## the yard is checked at home each time.
static func _there_and_back(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	# Under the base-1 order no rocket stands until the shuttle is built.
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	_set_story(ob, "hub_fly_2")
	YardBuilds.state()["bench"] = true
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0)), 3.0)
	_apply_state(S2)
	await _wait(tree, 2.0)
	var site: int = HubPlan.next_site(hp.planet)
	var yard: Dictionary = _yard(so)
	var shown: Dictionary = _yard_shown(yard)
	var before: Dictionary = {}
	var names: PackedStringArray = []
	for k: String in yard:
		if yard[k] != null:
			before[k] = true
			names.append(k + ("" if bool(shown[k]) else " (not shown)"))
	print("%s   in the yard before leaving: %s" % [TAG, ", ".join(names)])
	await _home_check(so, before, shown, "before leaving")
	await _fly_by_click(so, site, true)
	await _wait(tree, 6.0)  # long enough for a far town to be dropped
	await _bin_spot(so, site)  # the card asks for the trash bin before it names a hex
	# [v10base] Bales pressed here stay here (they used to rain onto Lumi after a flight or a Continue).
	var p: Patch = w.get("patch") as Patch
	for k: int in 12:
		if ob.target_hex >= 0:
			break
		await _wait(tree, 0.5)
	for n: int in 2:
		await _scoop_real(so, p)
		await _tap(tree, "cube")
		await _wait(tree, 0.8)
		if not p.carried.is_empty():
			await _tap(tree, "drop")
			await _wait(tree, 0.8)
	await _wait(tree, 2.0)
	var bales: Array[Vector3] = _bale_spots(tree)
	_check(bales.size() >= 1, "bales pressed at station 2 lie there (%d)" % bales.size())
	so = await _reload(so, "at station 2")
	if so == null:
		return
	os_ = so.sites
	_bales_stayed(so, bales, "Continue at station 2")
	_check(os_.sm.nearest == site and os_.rocket_site() == site and os_.rocket_spot.visible, "Continue at station 2: Lumi and the rocket are there (site %d, rocket at %d)" % [os_.sm.nearest, os_.rocket_site()])
	await _fly_by_click(so, 0, false)
	_check(os_.sm.nearest == 0, "flew home (at site %d)" % os_.sm.nearest)
	await _wait(tree, 8.0)
	_bales_stayed(so, bales, "home again")
	await _home_check(so, before, shown, "home again")
	so = await _reload(so, "at home")
	if so == null:
		return
	await _wait(tree, 12.0)
	_bales_stayed(so, bales, "home, after Continue")
	await _home_check(so, before, shown, "home, after Continue")


# --- Pause, quit and Continue in the middle of a hop ---------------------------------------------

## --walk-travel-midflight: E at the rocket and a click on Fly, then in the air: the pause key (the
## flight waits under the menu; closing it gives no control in the air); Quit and Continue on the
## way out; again on the way home during the landing. After each Continue Lumi stands on the
## ground by the pad the rocket stands on, in control, and the rocket is there.
static func _midflight(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	YardBuilds.mark_built("shuttle")
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	_set_story(ob, "hub_fly_2")
	GameState.stats["plants_planted"] = maxf(float(GameState.stats.get("plants_planted", 0)), 1.0)
	GameState.flags["seeds_unlocked"] = true
	YardBuilds.state()["bench"] = true
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0)), 3.0)
	_apply_state(S2)
	await _wait(tree, 2.0)
	var site: int = HubPlan.next_site(hp.planet)
	SaveManager.save_game()
	# The fare is paid at lift-off, after the save, so a quit in the air brings it back.
	var stock: Array = _stock()
	# 1. Out of the pad: the pause key in the air.
	if not await _lift_off(so, site):
		return
	var hop: HubHop = so.sites.hop
	await _airborne(tree, hop)
	var pr0: float = hop.progress
	_check(hop.flying and pr0 > 0.02, "the ship is in the air (progress %.3f)" % pr0)
	await _tap(tree, "pause")
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	_check(pm != null and pm.is_open, "the pause key in the air opens the pause menu")
	await _wait(tree, 2.0)
	var pr1: float = hop.progress
	_check(hop.flying and absf(pr1 - pr0) < 0.03, "the flight waits under the pause menu (progress %.2f -> %.2f)" % [pr0, pr1])
	await _tap(tree, "pause")
	await _frames(tree, 3)
	var p: Patch = w.get("patch") as Patch
	_check(pm != null and not pm.is_open and hop.flying and not p.visible and p.process_mode == Node.PROCESS_MODE_DISABLED,
		"closing the pause menu in the air: the flight goes on, Lumi stays aboard (flying %s, shown %s, mode %d)" % [hop.flying, p.visible, p.process_mode])
	# 2. Quit and Continue on the way out.
	so = await _reload(so, "quit mid-flight", true)
	if so == null:
		return
	await _after_air_reload(so, "Continue after quitting mid-flight", stock)
	# 3. Fly on from wherever that left the rocket, and quit during the landing.
	var os_: OrbitSites = so.sites
	var dest: int = 0 if os_.rocket_site() != 0 else site
	stock = _stock()
	if not await _lift_off(so, dest):
		return
	hop = os_.hop
	for k: int in 1200:  # the far town is built behind the veil first
		if hop.progress >= 0.75 or not hop.flying:
			break
		await tree.create_timer(0.02).timeout
	_check(hop.flying and hop.progress >= 0.75, "the landing is under way (progress %.2f)" % hop.progress)
	so = await _reload(so, "quit during the landing", true)
	if so == null:
		return
	await _after_air_reload(so, "Continue after quitting during the landing", stock)


## A click on Fly to `to_site` from the rocket's list (E at the rocket). True once the ship is up.
static func _lift_off(so: SliceOrbit, to_site: int) -> bool:
	var tree: SceneTree = so.w.get_tree()
	var os_: OrbitSites = so.sites
	await _stand_at_rocket(so)
	await _tap(tree, "interact")
	await _frames(tree, 4)
	var b: Button = _fly_button(os_.picker, HubPlan.hub_name(os_.purpose.planet, to_site)) if os_.picker.is_open else null
	_check(b != null and not b.disabled, "E at the rocket: the list has Fly for %s" % HubPlan.hub_name(os_.purpose.planet, to_site))
	if b == null:
		return false
	await _click(tree, b)
	await _frames(tree, 3)
	_check(os_.hop.flying, "the click on Fly lifts off for %s" % HubPlan.hub_name(os_.purpose.planet, to_site))
	return os_.hop.flying


## Waits until the ship has left the pad (its progress starts after the boarding and the spool-up).
static func _airborne(tree: SceneTree, hop: HubHop) -> void:
	for k: int in 1000:
		if hop.progress > 0.02 or not hop.flying:
			return
		await tree.create_timer(0.02).timeout


## After a Continue from a save made in the air: Lumi on the ground by the rocket's pad, in control.
static func _stock() -> Array:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


static func _after_air_reload(so: SliceOrbit, what: String, stock: Array) -> void:
	var now: Array = _stock()
	_check(absf(now[0] - stock[0]) < 0.5 and absf(now[1] - stock[1]) < 0.5,
		"%s: money and Parts as they were (%s -> %s)" % [what, str(stock), str(now)])
	var os_: OrbitSites = so.sites
	var p: Patch = so.w.get("patch") as Patch
	var at: int = os_.rocket_site()
	var pad: Vector3 = os_.sm.pad_xf(at).origin
	var alt: float = p.global_position.length() - so.globe.terrain.ground(p.global_position.normalized()).length()
	_check(not os_.hop.flying and p.visible and (p.input as PlayerInput).enabled and p.process_mode != Node.PROCESS_MODE_DISABLED,
		"%s: Lumi in control (flying %s, shown %s, input %s)" % [what, os_.hop.flying, p.visible, (p.input as PlayerInput).enabled])
	_check(absf(alt) < 1.5 and p.global_position.distance_to(pad) < 12.0 and os_.sm.nearest == at and os_.rocket_spot.visible,
		"%s: Lumi stands on the ground by the rocket (site %d, rocket at %d, %.1f m from its pad, %.1f m above the ground, rocket shown %s)" % [
			what, os_.sm.nearest, at, p.global_position.distance_to(pad), alt, os_.rocket_spot.visible])


# --- Save mid-station, reload ------------------------------------------------------------------

static func _resume(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var site: int = 9
	for k: int in 120:
		if hp.site == site and not hp.landmark(site).is_empty():
			break
		await tree.create_timer(0.5).timeout
	_check(hp.site == site, "reloaded at Garden Row (at site %d)" % hp.site)
	_check(str(ob.current().get("id", "")) == "hub_wake_2", "the card is still 'Wake station 2' (%s)" % str(ob.current().get("id", "")))
	var cleaned: int = _station_cleaned(hp, site)
	_check(cleaned >= 2, "the count came back: %d / %d" % [cleaned, _station_goal(hp, site)])
	_check(FarYard.is_built(site, "bench") and FarYard.is_built(site, "bot_bay") and int(hp.crew_summary(site).get("robots", 0)) >= 1,
		"the Workbench, Bot Bay and local crew came back")
	_check(os_.rocket_spot.visible and os_.rocket_site() == site, "the rocket waits on this station's pad")
	await _finish_station(so, site, false)


## A save made after the ending (the end card closed), loaded again (Continue): the finale and the
## card do not come back, the ark is still parked over the base, the goals go on, Lumi can move.
static func _after_end(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	await _wait(tree, 20.0)
	var hd: HomewardDirector = HomewardDirector.of(w)
	_check(hd != null and (hd.tbc == null or not hd.tbc.is_open) and not tree.paused, "no end card on load")  # [planets]
	_check(Homeward.drive() >= 5 and HubPlan.restored_main(os_.sm.planet_id) == 6 and Homeward.stored_pct(0) >= Homeward.leave_pct(0), "the drive, the six stations and the 15% are kept")
	var gid: String = str(ob.current().get("id", ""))
	_check(gid != "" and gid != "ending_home" and gid != "home_drive_5", "the card goes on ('%s')" % gid)
	await _wait_beat(tree)  # a Bloom Core film may play after the load (seen once on a busy machine): a player watches it
	var holders: PackedStringArray = []
	for n: Node in w.get_children():
		if n is Cine or n is CreditsRoll or n is VerdanceEnding or n is BloomFinale:
			holders.append(n.get_class() if n.get_script() == null else str((n.get_script() as Script).resource_path.get_file()))
	_check((p.input as PlayerInput).enabled, "Lumi can move (modal %s, paused %s, on screen: %s)" % [so.any_modal_open(), tree.paused, ", ".join(holders) if not holders.is_empty() else "nothing"])


## The ending alone: a fresh game, the far stations of the main path woken free, the card on the
## last wake goal. Then the same steps as the long walk's end (_ending), and a save.
static func _ending_alone(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	_check(not Homeward.ending_open(), "before the six stations: no ending on offer")
	var hub: Hub = w.get("hub") as Hub  # the home base at 5, as the chain has it by now (base_5 comes before the last wake)
	if hub:
		hub.level = 5
		hub.level_changed.emit(5)
	GameState.world["hub_level"] = 5
	_set_goal(ob, "hub_wake_6")
	for i: int in range(1, so.sites.sm.sites.size()):
		if HubPlan.is_main(hp.planet, i) and not HubPlan.is_home(hp.planet, i):
			hp.wake(i, true)
	_check(HubPlan.restored_main(hp.planet) == HubPlan.main_total(hp.planet), "six of six stations awake")
	await _ending(so)


## [end] The ending, played: six stations are awake. WREN's one line, the "Go home" step and its
## beam, nothing about other planets, the flight home if Lumi is away, the finale at the home
## base, the credits skipped, the end card closed by E, the goals going on. Saves at the end.
static func _ending(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var p: Patch = w.get("patch") as Patch
	var hd: HomewardDirector = HomewardDirector.of(w)
	# WREN's lines from the walk's start: after the full flight the sixth wake is calm enough that she
	# calls Lumi home before this part begins (the short ending walk reaches it first).
	var said: Array[String] = _wren
	_check(Homeward.ends_here() and Homeward.ending_open(), "six stations awake: the ending is on offer")
	for k: int in 120:
		if str(ob.current().get("id", "")) == "ending_home":
			break
		await _wait(tree, 0.5)
	var c: Dictionary = Homeward.closed_cfg()
	_check(str(ob.current().get("id", "")) == "ending_home", "the card: '%s'" % (ob.texts(ob.current())[0] if not ob.current().is_empty() else ""))
	_check(ob.texts(ob.current())[0] == str(c["home_step"]["text"]) and ob.texts(ob.current())[1] == str(c["home_step"]["desc"]), "it says '%s' / '%s'" % [ob.texts(ob.current())[0], ob.texts(ob.current())[1]])
	_check(float(ob.progress()[0]) < 0.0, "the step shows no bar or count")
	var line: String = str(c["home_line"])
	for k: int in 240:  # her turn comes after the wake's own lines
		if line in said or _said(line):
			break
		await _wait(tree, 0.5)
	_check(line in said or _said(line), "WREN called Lumi home ('%s')" % line)
	_check(said.count(line) <= 1, "once")
	var heard: String = " | ".join(said) + " | " + " | ".join(_toasts)
	for bad: String in ["Ochre", "fuel", "four more worlds", "star map"]:
		_check(not (bad in heard), "nothing said about '%s'" % bad)
	_check(not Homeward.beat_done(StoryArc.exit_beat(0)) and not Homeward.system_open() and Homeward.next_drive().is_empty(), "no exit beat, no system map, no drive")
	var done: Array = GameState.flags.get("goals_done", [])
	_check("hub_wake_6" in done, "the sixth wake's own goal finished first")
	# The rocket's list: no Other planets. Away from home the beam stands on the rocket, and a click flies home.
	var away: bool = hp.site > 0
	var tgt: Dictionary = ob.step_target(ob.current())
	if away:
		_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0, "away from home the beam stands on the rocket")
	if os_.rocket_spot.visible:
		await _stand_at_rocket(so)
		await _tap(tree, "interact")
		await _frames(tree, 4)
		_check(os_.picker.is_open and _find_button(os_.picker, "Other planets") == null, "the rocket's list offers no Other planets")
		await _tap(tree, "ui_cancel")
		await _frames(tree, 4)
		_check(not os_.picker.is_open, "Esc closes the rocket's list")
	else:
		print("%s   no rocket on the pad yet: its list is not checked" % TAG)
	if away:
		await _fly_by_click(so, 0, false)
	_check(hp.site == 0, "Lumi is at the home base (site %d)" % hp.site)
	var spot: Variant = HomewardDirector.ending_spot(w)
	tgt = ob.step_target(ob.current())
	_check(spot is Vector3 and tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(spot) < 0.5 and (ob.waypoint_target() is Vector3),
		"at home the beam stands on the signal tower")
	if not (spot is Vector3):
		return
	# Far from the tower nothing starts; beside it the ending film does (story/verdance_ending.gd:
	# the Cradle comes home). One film, its own title and credits, no end card after it.
	var up: Vector3 = (spot as Vector3).normalized()
	var side: Vector3 = up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	said.clear()
	if not VerdanceEnding.playing:
		_stand(so, p, (spot as Vector3) + side * (HomewardDirector.HOME_R + 16.0), spot)
		await _wait(tree, HomewardDirector.CHECK_S * 2.0 + 1.0)
		_check(not VerdanceEnding.playing and not VerdanceEnding.seen() and not BloomFinale.playing, "away from the tower (%.0f m) the ending waits" % OrbitUp.ground_dist(p.global_position, spot))
		_stand(so, p, (spot as Vector3) + side * 6.0, spot)
	for k: int in 60:
		if VerdanceEnding.playing:
			break
		await _wait(tree, 0.5)
	_check(VerdanceEnding.playing and not _old_finale_in(w), "beside the tower the ending film starts (and only that one)")
	_check(not (p.input as PlayerInput).enabled, "Lumi stands still for it")
	var hud0: Variant = w.get("hud")
	_check(hud0 is CanvasLayer and not (hud0 as CanvasLayer).visible, "the HUD is out of the picture")
	await _shot(tree, "4_ending")
	Engine.time_scale = 1.0 if Engine.get_write_movie_path() != "" else 4.0  # a recording plays the film at its own pace
	var roll: CreditsRoll = null
	var shown: Dictionary = {}  # every line the subtitle bar showed while the film ran (it speaks there, not through WREN's queue)
	for k: int in 2400:
		if VerdanceEnding.seen():
			break
		if Subtitles.current and is_instance_valid(Subtitles.current) and Subtitles.current.current_text() != "":
			shown[Subtitles.current.current_text()] = true
		await tree.create_timer(0.1, true, false, true).timeout
	Engine.time_scale = 1.0
	_check(VerdanceEnding.seen(), "the ending film plays through")
	var fin: int = 0
	for l: Array in VerdanceEnding.LINES:
		for t: String in shown:
			if TranslationServer.translate(str(l[1])) in t or t in TranslationServer.translate(str(l[1])):
				fin += 1
				break
	_check(fin == VerdanceEnding.LINES.size(), "its %d lines were said (%d heard)" % [VerdanceEnding.LINES.size(), fin])
	_check(w.get_node_or_null("CradleParked") != null, "the Cradle is parked over the base")
	# The credits roll once; a key skips them.
	for k: int in 40:
		for n: Node in w.get_children():
			if n is CreditsRoll:
				roll = n
		if roll:
			break
		await _wait(tree, 0.25)
	_check(roll != null, "the credits roll")
	_check(hd != null and not hd.tbc.is_open, "no end card over the credits")
	if roll:
		await _wait(tree, 1.0)
		await _tap(tree, "ui_accept")
		for k: int in 40:
			if not is_instance_valid(roll):
				break
			await _wait(tree, 0.25)
		_check(not is_instance_valid(roll) and not tree.paused, "a key skips them, the game runs on")
	for k: int in 40:
		if not VerdanceEnding.playing:
			break
		await _wait(tree, 0.25)
	_check(not VerdanceEnding.playing, "the film gives the game back")
	# No end card after the film; the ending is behind us, once.
	var tbc: ToBeContinued = hd.tbc if hd else null
	await _wait(tree, HomewardDirector.CHECK_S * 3.0 + 2.0)
	print("%s   input %s, modal %s, paused %s" % [TAG, (p.input as PlayerInput).enabled, so.any_modal_open(), tree.paused])
	_check(tbc != null and not tbc.is_open and not tree.paused, "no end card comes after the film")
	_check(not VerdanceEnding.playing and not BloomFinale.playing and not Homeward.ending_open() and bool(GameState.flags.get("bloom_finale_seen", false)),
		"the ending does not come twice (and the old finale will not play after it)")
	var hud1: Variant = w.get("hud")
	_check(hud1 is CanvasLayer and (hud1 as CanvasLayer).visible, "the HUD is back")
	var nxt: String = ob.texts(ob.current())[0] if not ob.current().is_empty() else ""
	_check(nxt != "" and str(ob.current().get("id", "")) != "ending_home" and (p.input as PlayerInput).enabled, "a next goal on the card ('%s'), Lumi can move" % nxt)
	var after: String = " | ".join(_toasts)
	for bad: String in ["Seed Ark", "Cradle Mode", "Ark Bridge", "To be continued", "Ochre"]:
		_check(not (bad in after), "no toast about '%s'" % bad)
	print("%s end: %s, save %s" % [TAG, nxt, str(SaveManager.save_game())])


# --- The late stations, then the ending ------------------------------------------------

static func _late(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var p: Patch = w.get("patch") as Patch
	# Station 3 (Gantry Works, with an outpost in its chain), arriving with no Parts for the repair.
	_set_story(ob, "hub_fly_3")
	var c3: Dictionary = HubPlan.wake_cost(hp.planet)
	_set_money(float(c3.get("cubes", 0)) + 2000.0, float(c3.get("parts", 0)) + 6.0)
	await _wait(tree, 1.6)
	await _fly_by_click(so, 7, true)
	await _await_card(tree, ob, "hub_wake_3")
	_check(str(ob.current().get("id", "")) == "hub_wake_3", "landed: the card says '%s'" % ob.texts(ob.current())[0])
	_count_hexes(so, ob, p, 7)
	await _outpost_no_parts(so, 7)
	await _finish_station(so, 7, false)
	await _fly_by_click(so, 0, false)
	# Rocket Mk II, then stations 4 and 5, all by the same steps.
	_set_story(ob, "rocket_tier_2")
	await _bench_upgrade(so, 2)
	for e: Array in [["hub_fly_4", 8, false], ["hub_fly_5", 2, true]]:
		if bool(e[2]):
			_set_goal(ob, str(e[0]))
		else:
			_set_story(ob, str(e[0]))
		var ck: Dictionary = HubPlan.wake_cost(hp.planet)
		_set_money(float(ck.get("cubes", 0)) + 500.0, float(ck.get("parts", 0)) + 10.0)
		await _wait(tree, 1.6)
		_check(str(ob.current().get("id", "")) == str(e[0]), "the card: '%s'" % ob.texts(ob.current())[0])
		await _fly_by_click(so, int(e[1]), true)
		for k: int in 80:  # [merge] the card turns on the next check after the landing counts (a busy box: up to 20 s later)
			if str(ob.current().get("id", "")).begins_with("hub_wake_"):
				break
			await _wait_beat(tree)  # a Bloom Core beat that started after the landing holds the card until it ends
			await _wait(tree, 0.25)
		if not str(ob.current().get("id", "")).begins_with("hub_wake_"):
			print("%s   landed at %d: the card is still '%s' (hubs_seen %d, situation '%s')" % [TAG, int(e[1]), str(ob.current().get("id", "")), int(GameState.stats.get("hubs_seen", 0)), ob.situation])
		_check(str(ob.current().get("id", "")).begins_with("hub_wake_"), "landed: the card says '%s'" % ob.texts(ob.current())[0])
		_count_hexes(so, ob, p, int(e[1]))
		await _finish_station(so, int(e[1]), false)
		await _fly_by_click(so, 0, false)
	# The player at the last station, as an autoplay run had it there (S6), the home base at 5.
	_apply_state(S6)
	var hub: Hub = w.get("hub") as Hub
	if hub:
		hub.level = 5
		hub.level_changed.emit(5)
	GameState.world["hub_level"] = 5
	_set_goal(ob, "rocket_tier_3")
	await _wait(tree, 1.6)
	_check(str(ob.current().get("id", "")) == "rocket_tier_3", "the card: '%s'" % ob.texts(ob.current())[0])
	var site: int = HubPlan.next_site(hp.planet)
	_check(site == 4, "the last station is Stack Works (site %d)" % site)
	await _stand_at_rocket(so)
	await _tap(tree, "interact")
	await _frames(tree, 4)
	var fly: Button = _fly_button(os_.picker, HubPlan.hub_name(hp.planet, site))
	_check(fly != null and fly.disabled and _list_has(os_.picker, "Upgrade the rocket"), "at Mk II the last station's Fly is off, with the reason")
	await _tap(tree, "ui_cancel")
	await _frames(tree, 4)
	_check(not os_.picker.is_open, "Esc closes the rocket's list")
	var tgt: Dictionary = ob.step_target(ob.current())
	# [beam] The bench while the price can be paid; short of it, out to earn (the row stays the rocket's).
	var to_be: String = "bench" if GameState.can_afford_all(ob.step_price()) else "hex"
	_check(str(tgt.get("to", "")) == to_be and (tgt.get("row", []) as Array) == ["patch", "rocket_tier"], "the step points at the bench's rocket row, %s (%s)" % [to_be, str(tgt)])
	await _bench_upgrade(so, 3)
	await _wait(tree, 5.0)
	_set_goal(ob, "hub_fly_6")
	_set_money(float(S6["cubes"]), float(S6["parts"]))
	await _wait(tree, 1.6)
	_check(str(ob.current().get("id", "")) == "hub_fly_6", "the card: '%s'" % ob.texts(ob.current())[0])
	tgt = ob.step_target(ob.current())
	_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0, "the beam stands on the rocket")
	await _fly_by_click(so, site, true)
	await _await_card(tree, ob, "hub_wake_6")
	_check(str(ob.current().get("id", "")) == "hub_wake_6", "landed: the card says '%s'" % ob.texts(ob.current())[0])
	await _bin_spot(so, site)
	for k: int in 12:
		await _wait(tree, 0.5)
		if ob.target_hex >= 0:
			break
	tgt = ob.step_target(ob.current())
	_check(str(tgt.get("to", "")) == "hex" and ob.target_hex >= 0, "the hex to clean is outlined")
	await _wait(tree, 4.0)
	await _shot(tree, "clean_step_%d" % site)
	_count_hexes(so, ob, p, site)
	if not await _prepare_station(so, site, true):
		return
	_check(_station_cleaned(hp, site) >= _station_goal(hp, site), "Stack Works meets its cleanup goal")
	await _outpost_repair(so, site)  # not in its chain: the one more station whose outpost is repaired by E
	await _finish_station(so, site, true)
	_check(HubPlan.restored_main(hp.planet) == HubPlan.main_total(hp.planet), "six of six stations awake")
	# [planets] The way off Verdance is 25% of it clean (the HUD %), not the six stations: held
	# here as a player at this step has it (the pacing runs measure the %; tools/walk_planets.gd
	# plays the gate itself, below and at 25%). [merge] The missions' "Clean Verdance to 17% / 21% /
	# 25%" cards come between the sixth base and the drive: the held 26% meets them.
	_check(not Homeward.system_open() or Homeward.leave_ready(0), "six stations alone don't open the way")
	Homeward.hud_override = Homeward.leave_pct(0)
	await _wait(tree, 1.0)
	_check(Homeward.system_open(), "15% of Verdance opens the way off it")
	# The missions' cards on the way (a robot type to Mk II, the planet % marks) are played elsewhere
	# (walk_goals): this walk goes on at the drive.
	if str(ob.current().get("id", "")) != "home_drive_5":
		_set_goal(ob, "home_drive_5")
	# The drive: from the rocket's list, Other planets, the map comes up on the planet that needs it.
	for k: int in 40:
		if str(ob.current().get("id", "")) == "home_drive_5":
			break
		await _wait(tree, 0.5)
	_check(str(ob.current().get("id", "")) == "home_drive_5", "the card: '%s'" % ob.texts(ob.current())[0])
	var dc: Dictionary = Homeward.next_drive().get("cost", {})
	_set_money(float(dc.get("cubes", 0)) + 1000.0, float(dc.get("parts", 0)) + 10.0)
	await _wait(tree, 1.6)
	tgt = ob.step_target(ob.current())
	_check(tgt.get("pos", null) is Vector3 and (tgt["pos"] as Vector3).distance_to(os_.rocket_spot.global_position) < 1.0, "the drive step: the beam stands on the rocket")
	await _stand_at_rocket(so)
	await _tap(tree, "interact")
	await _frames(tree, 4)
	var ob_btn: Button = _find_button(os_.picker, "Other planets")
	_check(ob_btn != null, "the rocket's list offers Other planets")
	if ob_btn == null:
		return
	await _click(tree, ob_btn)
	await _wait(tree, 1.5)
	var sm_: SystemMap = SystemMap.shared(w)
	var hd: HomewardDirector = HomewardDirector.of(w)
	if hd and hd.map:
		sm_ = hd.map
	_check(sm_.is_open and (sm_.selected == 1 or Homeward.discovered(1) == false), "the system map opens (on %s; Ochre charted %s)" % [Homeward.planet_name(sm_.selected), Homeward.discovered(1)])
	await _shot(tree, "4_system_map")
	var db: Button = _find_button(sm_, "Build the drive")
	_check(db != null and not db.disabled, "Build the drive shows, ready")
	if db:
		await _click(tree, db)
		await _wait(tree, 0.6)
	_check(Homeward.drive() >= 5, "a click builds the drive (Mk %d)" % Homeward.drive())
	await _tap(tree, "ui_cancel")
	await _wait(tree, 1.0)
	_check(not sm_.is_open, "Esc closes the map")
	print("%s   input %s, modal %s, paused %s" % [TAG, (p.input as PlayerInput).enabled, so.any_modal_open(), tree.paused])
	# [planets] No "to be continued" card any more: Ochre is open, WREN says her lines and the card
	# goes on to the flight (tools/walk_planets.gd flies there and back).
	Engine.time_scale = 4.0
	await tree.create_timer(30.0).timeout
	Engine.time_scale = 1.0
	_check(hd == null or hd.tbc == null or not hd.tbc.is_open, "no 'to be continued' card: the next planet is open")
	_check(SystemMap.launch_blocker(w, 1) == "" or SystemMap.launch_blocker(w, 1) == TranslationServer.translate("Rocket not ready"), "Ochre can be flown to ('%s')" % SystemMap.launch_blocker(w, 1))
	await _shot(tree, "5_ochre_open")
	print("%s   input %s, modal %s, paused %s" % [TAG, (p.input as PlayerInput).enabled, so.any_modal_open(), tree.paused])
	await _wait(tree, 5.0)
	var nxt: String = ob.texts(ob.current())[0] if not ob.current().is_empty() else ""
	_check(nxt != "" and (p.input as PlayerInput).enabled, "a next goal on the card ('%s'), Lumi can move" % nxt)
	print("%s end: %s, save %s" % [TAG, ob.texts(ob.current())[0] if not ob.current().is_empty() else "", str(SaveManager.save_game())])


## The crashed rocket: its line is on screen, and E opens nothing.
static func _wreck_stays(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var os_: OrbitSites = so.sites
	await _stand_at_rocket(so)
	await _wait(tree, 1.5)
	var shown: Label = so.w.get("hud").get("_prompt") as Label
	_check(shown != null and shown.text == OrbitSites.grounded_text(), "by the wreck the screen says how to repair it ('%s')" % (shown.text if shown else "-"))
	await _tap(tree, "interact")
	await _frames(tree, 4)
	_check(not os_.picker.is_open and not os_.hop.flying and (so.w.get("patch") as Patch).input.enabled, "E at the wreck opens no flight list")


# --- Steps ---------------------------------------------------------------------------------------

## E at the rocket, a click on the station's Fly button, E skips the flight; checks the landing.
static func _fly_by_click(so: SliceOrbit, to_site: int, first: bool, skip_covered: bool = false) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var os_: OrbitSites = so.sites
	var hp: HubPurpose = os_.purpose
	var p: Patch = w.get("patch") as Patch
	await _stand_at_rocket(so)
	var ia: Interactables = w.get("interactables") as Interactables
	var seen: String = ia.prompt(p.global_position) if ia else ""
	if seen != os_.rocket_prompt() and ia:  # an animal has wandered up: the other side of the ship
		var rx: Transform3D = os_.sm.pad_xf(os_.rocket_site())
		for off: Vector3 in [Vector3(-4.5, 0, 3.0), Vector3(4.5, 0, -3.0), Vector3(-4.5, 0, -3.0)]:
			_stand(so, p, rx * off, rx.origin)
			await _frames(tree, 6)
			seen = ia.prompt(p.global_position)
			if seen == os_.rocket_prompt():
				break
	_check(seen == os_.rocket_prompt(), "by the rocket the prompt says '%s'" % seen)
	if seen != os_.rocket_prompt() and ia:  # what stands nearer
		for e: Dictionary in ia._items:
			var n: Variant = e["node"]
			if is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(p.global_position) < 14.0:
				print("%s   near: %s %.1f m r %.1f visible %s prompt '%s'" % [TAG, (n as Node).get_path(), (n as Node3D).global_position.distance_to(p.global_position), float(e["r"]), (n as Node3D).is_visible_in_tree(),
					str((e["prompt"] as Callable).call()) if e["prompt"] is Callable else str(e["prompt"])])
		print("%s   lumi at %s, rocket spot %s" % [TAG, p.global_position, os_.rocket_spot.global_position])
	# Play-tester item 22: by the rocket the prompt, the base's name and a WREN line sat on one spot.
	var hud: Node = w.get("hud")
	if hud != null and seen == os_.rocket_prompt():
		await _wait(tree, 1.5)
		var pl: Label = hud.get("_prompt") as Label
		var cl: Label = hud.get("_context") as Label
		_check(pl != null and cl != null and pl.text.strip_edges() != "" and (cl.modulate.a < 0.05 or not cl.text.contains("BASE")),
			"by the rocket only the prompt shows, not the base's name under it (prompt '%s', name '%s' at %.2f)" % [pl.text.strip_edges() if pl else "-", cl.text if cl else "-", cl.modulate.a if cl else -1.0])
	# a wandering cat can step between the prompt check and the tap (its "pet the cat" wins): stand again
	for _try in 4:
		if ia == null or ia.prompt(p.global_position) == os_.rocket_prompt():
			break
		print("%s   prompt now '%s' (a cat came by?): stand again" % [TAG, ia.prompt(p.global_position)])
		var rx2: Transform3D = os_.sm.pad_xf(os_.rocket_site())
		var offs: Array = [Vector3(-4.5, 0, 3.0), Vector3(4.5, 0, -3.0), Vector3(-4.5, 0, -3.0), Vector3(4.5, 0, 3.0)]
		_stand(so, p, rx2 * (offs[_try] as Vector3), rx2.origin)
		await _frames(tree, 6)
	var ia_now: Interactables = w.get("interactables") as Interactables
	var at_press: String = ia_now.prompt(p.global_position) if ia_now else "-"
	await _tap(tree, "interact")
	await _frames(tree, 4)
	_check(os_.picker.is_open, "E at the rocket opens its list (the prompt at the press: '%s'; flying %s, modal %s, input %s)" % [at_press, os_.hop.flying, so.any_modal_open(), (p.input as PlayerInput).enabled])
	_check(Subtitles.current == null or Subtitles.current.hushed(), "while the rocket's list is open no WREN line shows through it")
	await _shot(tree, "picker_%d" % to_site)
	# What a flight costs is said before the click.
	var fare: float = HubHop.fare(hp.planet, os_.rocket_site(), to_site)
	var fare_text: String = Settings.fmt(BigNum.from_float(Currencies.display_price(fare))) if fare > 0.0 else TranslationServer.translate("Free")
	_check(_row_has(os_.picker, HubPlan.hub_name(hp.planet, to_site), fare_text), "the row shows what the flight costs: %s" % fare_text)
	for i: int in range(1, os_.sm.sites.size()):
		if not HubPlan.woken(i) and _row_of(os_.picker, HubPlan.hub_name(hp.planet, i)) != null:
			_check(not _row_has(os_.picker, HubPlan.hub_name(hp.planet, i), "No robots"), "the rocket's list, %s (asleep): no line about robots" % HubPlan.hub_name(hp.planet, i))
	# Play-tester item 10: a woken base "keeps cleaning when you fly on"; its row must not say
	# "No robots here yet".
	for i: int in range(1, os_.sm.sites.size()):
		if HubPlan.woken(i) and _row_of(os_.picker, HubPlan.hub_name(hp.planet, i)) != null:
			var own: int = int(hp.crew_summary(i).get("robots", 0))
			_check(not _row_has(os_.picker, HubPlan.hub_name(hp.planet, i), "No robots") and (own > 0 or _row_has(os_.picker, HubPlan.hub_name(hp.planet, i), "Cleans by itself")),
				"the rocket's list, %s (woken, %d robots of its own): its row says how it cleans, never 'No robots here yet'" % [HubPlan.hub_name(hp.planet, i), own])
	var nm: String = HubPlan.hub_name(hp.planet, to_site)
	var b: Button = _fly_button(os_.picker, nm)
	_check(b != null and not b.disabled, "%s has a Fly button%s" % [nm, " by NEXT STOP" if first else ""])
	if first:
		_check(_row_has(os_.picker, nm, "NEXT STOP"), "the station is tagged NEXT STOP")
	if b == null:
		os_.picker.close()
		return
	var stock0: Array = _stock()
	await _click(tree, b)
	await _frames(tree, 3)
	_check(os_.hop.flying, "the click on Fly lifts off")
	os_.hop.nose_dot_min = 1.0
	os_.hop.clear_min = INF
	if DevHooks.has("walk-travel-returns"):
		await WalkBases.watch_cover(so, to_site, skip_covered)
	elif DevHooks.has("walk-travel-back") and first:  # the whole flight, unskipped
		for k: int in 400:
			if not os_.hop.flying:
				break
			await tree.create_timer(0.25).timeout
	await _wait(tree, 1.0)
	_check(os_.hop.nose_dot_min > 0.9, "the ship flies nose first (nose . travel %.2f at worst)" % os_.hop.nose_dot_min)
	var watched: bool = DevHooks.has("walk-travel-back") and first  # the whole flight was flown, unskipped
	if os_.hop.flying:
		await _tap(tree, "interact")  # skip the flight
	for k: int in 240:
		if not os_.hop.flying:
			break
		await tree.create_timer(0.5).timeout
	await _wait(tree, 1.0)
	await _wait_beat(tree)  # a Bloom Core film waits for the landing and may start with it: a player watches it
	# The ship's least clearance over the flight. It is INF until the ship is 8 m off the pad, so a
	# flight skipped after a second says nothing; a flight watched whole must have measured it.
	if watched:
		_check(is_finite(os_.hop.clear_min) and os_.hop.clear_min > 1.0, "the ship never flies through a building (least clearance %.1f m over the whole flight)" % os_.hop.clear_min)
	else:
		_check(not is_finite(os_.hop.clear_min) or os_.hop.clear_min > 1.0, "the ship never flies through a building (least clearance %.1f m)" % os_.hop.clear_min)
	_check(not os_.hop.flying and p.visible and (p.input as PlayerInput).enabled and p.process_mode != Node.PROCESS_MODE_DISABLED,
		"landed at %s: Lumi back in control (flying %s, shown %s, input %s, mode %d)" % [nm, os_.hop.flying, p.visible, (p.input as PlayerInput).enabled, p.process_mode])
	var stock1: Array = _stock()
	_check(stock1[0] >= stock0[0] - fare - 0.5 and stock1[1] >= stock0[1] - 0.5, "the trip cost no more than its fare of %.0f (money and Parts %s -> %s)" % [fare, str(stock0), str(stock1)])
	_check(p.global_position.distance_to(os_.sm.pad_xf(to_site).origin) < 12.0, "Lumi stands by the pad (%.1f m)" % p.global_position.distance_to(os_.sm.pad_xf(to_site).origin))
	if to_site > 0 and first:
		await _shot(tree, "landed_%d" % to_site)
		_check(hp.title_node() != null and hp.title_reason != "", "the arrival title with why we came ('%s')" % hp.title_reason)


static func _stand_at_rocket(so: SliceOrbit) -> void:
	var os_: OrbitSites = so.sites
	var p: Patch = so.w.get("patch") as Patch
	var xf: Transform3D = os_.sm.pad_xf(os_.rocket_site())
	_stand(so, p, xf * Vector3(4.5, 0, 3.0), xf.origin)
	await _frames(so.w.get_tree(), 6)


## A few real scoops at the station: Lumi beside a piece of its junk, facing it, the button held.
static func _scoop_real(so: SliceOrbit, p: Patch, hex: int = -1) -> void:
	var tree: SceneTree = so.w.get_tree()
	var f: SphereField = so.globe.field
	var ob: Objectives = so.w.get("objectives") as Objectives
	var h: int = hex if hex >= 0 else ob.target_hex
	if h < 0:
		_check(false, "no hex to scoop in")
		return
	if InputMap.has_action("tool_scoop"):
		await _tap(tree, "tool_scoop")
	# Walk over first (stand there): a hex's pieces are laid round Lumi only.
	var hc: Vector3 = f.hex_center(h)
	_stand(so, p, hc + SphereGrid.frame(hc.normalized()).x * 2.0, hc)
	for k: int in 20:
		await _wait(tree, 0.5)
		if _alive_in(f, h) > 0:
			break
	var n0: float = float(GameState.stats.get("junk_scooped", 0))
	var r0: float = f.removed_fraction(h)
	for k: int in 6:
		var pid: int = -1
		var best: float = INF
		for q: int in f.hex_pieces[h]:
			if f.piece_alive[q] == 0:
				continue
			var d: float = f.piece_pos[q].distance_to(p.global_position)
			if d < best:
				best = d
				pid = q
		if pid < 0:
			break
		var pp: Vector3 = f.piece_pos[pid]
		var up: Vector3 = pp.normalized()
		var side: Vector3 = SphereGrid.frame(up).x
		_stand(so, p, pp + side * 1.1, pp)
		await _frames(tree, 3)
		if k == 0:
			print("%s   scoop: piece %d %.1f m from Lumi (ground %.2f m off), hex %d pieces %d, tool %d, size %d lift %d" % [TAG, pid, pp.distance_to(p.global_position), pp.length() - so.globe.terrain.ground(up).length(),
				h, f.hex_pieces[h].size(), int(p.tool), Pace.piece_size(f, pid), Pace.lift_class()])
		await _hold(tree, "scoop", 1.2)
	var n1: float = float(GameState.stats.get("junk_scooped", 0))
	_check(n1 > n0 or f.removed_fraction(h) > r0, "real scoops at the station take its junk (%d pieces, hex %.0f%% -> %.0f%%)" % [int(n1 - n0), r0 * 100.0, f.removed_fraction(h) * 100.0])


## Cleanup progress survives regrowth and does not reset when the card switches to a build.
static func _station_cleaned(hp: HubPurpose, site: int) -> int:
	return maxi(hp.cleaned_here(site), int(HubPlan.peek(site).get("clean_best", 0)))


static func _station_goal(hp: HubPurpose, site: int) -> int:
	var total: int = 0
	for step: Dictionary in HubPlan.chain(hp.planet, site):
		if step["do"] == "clean":
			total = maxi(total, int(step.get("hexes", 8)))
	return total


## The station's finishable hexes near the pad (HexAudit.far_hub: with the player's Lift, the
## 95% rule and the leftover rule), at least the chain's count within 100 m.
static func _count_hexes(so: SliceOrbit, ob: Objectives, p: Patch, site: int) -> void:
	var g: OrbitPlanet = so.globe
	var hl: HexLeftovers = HexLeftovers.for_world(so.w)
	var lines: PackedStringArray = []
	var inv: Transform3D = (g.sites[site]["transform"] as Transform3D).affine_inverse()
	var r: Array = HexAudit.far_hub(hl, g, g.field, site, int(g.sites[site]["cell"]), 100.0, Pace.lift_class(), inv, lines)
	var need: int = _station_goal(so.sites.purpose, site)
	_check(int(r[0]) >= need, "%d finishable hexes within 100 m of the pad (of %d dirty land hexes, Lift %d; the step needs %d)" % [r[0], r[1], Pace.lift_class(), need])


static func _alive_in(f: SphereField, h: int) -> int:
	var n: int = 0
	for q: int in f.hex_pieces[h]:
		n += 1 if f.piece_alive[q] != 0 else 0
	return n


static func _clean_cells(os_: OrbitSites, site: int, n: int) -> void:
	var crews: Variant = os_.so.get("crews")
	var f: SphereField = os_.so.globe.field
	var left: int = n
	for c: int in os_.sm.regions[site]:
		if left <= 0:
			break
		if os_.sm.cells.state[c] == 5 or os_.sm.cells.has_flag(c, SphereCells.F_HUB) or f.hex_hub[c] != 0 or not os_.sm.cells.is_dirty(c):
			continue
		(crews as Object).call("work_cell", c, 0.0)
		os_.so.on_hex_clean(c, true)
		left -= 1


static func _a_clean_cell(os_: OrbitSites, site: int) -> int:
	var base: int = int(HubPlan.peek(site).get("base", 0))
	var seen: int = 0
	for c: int in os_.sm.regions[site]:
		if os_.sm.cells.state[c] == 5 or os_.sm.cells.has_flag(c, SphereCells.F_HUB):
			continue
		if not os_.sm.cells.is_dirty(c):
			seen += 1
			if seen > base:
				return c
	return -1


static func _in_region(os_: OrbitSites, site: int, h: int) -> bool:
	return os_.sm.regions[site].has(h)


## Cleans the station's hexes by real scooping: Lumi beside the nearest piece of the outlined hex,
## the scoop held; a full chest pressed into a bale (the cube key) and the bale set down (drop).
## Game time runs x3. Stops at `need` hexes counted on the station card, or after max_s game s.
## A hex that stops moving for 60 tries is reported with what is left in it.
static func _clean_real(so: SliceOrbit, site: int, need: int, max_s: float) -> int:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var f: SphereField = so.globe.field
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	var p: Patch = w.get("patch") as Patch
	if InputMap.has_action("tool_scoop"):
		await _tap(tree, "tool_scoop")
	if DevHooks.has("walk-travel-shots"):  # pictures only: real scooping at 2 fps would take hours
		_clean_cells(so.sites, site, need - hp.cleaned_here(site))
		await _wait(tree, 1.0)
		return _station_cleaned(hp, site)
	var t_end: float = float(GameState.stats.get("time_played", 0.0)) + max_s
	var tries: Dictionary = {}
	var hex_t: Dictionary = {}  # hex -> [tries, best removed]
	var n0: float = float(GameState.stats.get("junk_scooped", 0))
	var bales: int = 0
	var repress: int = 0
	var started: int = Time.get_ticks_msec()
	var old_scale: float = Engine.time_scale
	Engine.time_scale = 3.0
	_send("scoop", true)
	while true:
		var st: Dictionary = hp.current_step(site)
		if st.get("do", "") != "clean" or int(st.get("have", 0)) >= need or float(GameState.stats.get("time_played", 0.0)) > t_end:
			break
		if p.compartment.fill >= p.capacity() * 0.9:
			_send("scoop", false)
			await _tap(tree, "cube")
			await _wait(tree, 0.5)
			if not p.carried.is_empty():
				await _tap(tree, "drop")
				bales += 1
			await _frames(tree, 2)
			_send("scoop", true)
			continue
		if p.input is PlayerInput and not (p.input as PlayerInput).enabled:
			await _frames(tree, 6)  # [v13goals] a story moment holds Lumi (the Bloom Core's 25% memory): no tries counted
			continue
		# The scoop key is down and Lumi does not scoop: the key went down while a film or a screen
		# had the keys (SphereInput blocks such a press until it is let go, so the click that closes a
		# screen scoops nothing). Here the 25% Bloom Core film began in the very tick the walk pressed
		# the key. A player sees him idle, lets go and presses again; so does the walk.
		var pin: PlayerInput = p.input as PlayerInput
		if pin != null and pin.enabled and Input.is_action_pressed("scoop") and not pin.scoop_held():
			for k: int in 4:  # the game reads the key on its physics ticks: a press it has not seen yet is not a blocked one
				await tree.physics_frame
		if pin != null and pin.enabled and Input.is_action_pressed("scoop") and not pin.scoop_held():
			repress += 1
			print("%s   the held scoop key does not scoop (pressed while a film had the keys): let go and pressed again (%d)" % [TAG, repress])
			_send("scoop", false)
			for k: int in 4:
				await tree.physics_frame
			_send("scoop", true)
			for k: int in 4:
				await tree.physics_frame
			_check(pin.scoop_held() or not pin.enabled, "letting go and pressing again gives the scoop back")
			continue
		var h: int = ob.target_hex
		if h < 0:
			await _frames(tree, 6)
			continue
		var ht: Array = hex_t.get(h, [0, 0.0])
		var rf: float = f.removed_fraction(h)
		if rf > float(ht[1]) + 0.001:
			ht = [0, rf]
		ht[0] = int(ht[0]) + 1
		hex_t[h] = ht
		if int(ht[0]) == 60:
			var big: int = 0
			var alive: int = 0
			for q: int in f.hex_pieces[h]:
				if f.piece_alive[q] != 0:
					alive += 1
					big += 1 if Pace.piece_size(f, q) > Pace.lift_class() else 0
			_check(false, "hex %d stopped at %.0f%% (%d pieces left, %d over the lift)" % [h, rf * 100.0, alive, big])
			var pi: PlayerInput = p.input as PlayerInput
			var cc: Variant = w.get("core_charge")
			var md: Node = p.get("model") as Node
			print("%s   stopped: input %s, scoop held %s (key down %s, hold-to-scoop %s), chest %.2f + %.2f flying of %.2f, pressing %.2f, carrying %d, tool %s, time scale %.1f, Lumi mode %d shown %s, modal %s, paused %s, beat busy %s, model under %s" % [TAG,
				pi.enabled if pi else false, pi.scoop_held() if pi else false, Input.is_action_pressed("scoop"), Settings.hold_to_scoop, p.compartment.fill, p.compartment.pending, p.capacity(),
				float(p.get("_cubing")), p.carried.size(), str(p.get("tool")), Engine.time_scale, p.process_mode, p.visible, so.any_modal_open(), tree.paused,
				str(cc.get("_busy")) if cc is CoreCharge else "-", str(md.get_parent().name) if md and md.get_parent() else "-"])
		var pid: int = -1
		var best: float = INF
		for q: int in f.hex_pieces[h]:
			if f.piece_alive[q] == 0 or int(tries.get(q, 0)) >= 4 or not Pace.can_lift(f, q):
				continue
			var d: float = f.piece_pos[q].distance_to(p.global_position)
			if d < best:
				best = d
				pid = q
		if pid < 0:
			await _frames(tree, 6)
			continue
		tries[pid] = int(tries.get(pid, 0)) + 1
		var pp: Vector3 = f.piece_pos[pid]
		var side: Vector3 = SphereGrid.frame(pp.normalized()).x
		_stand(so, p, pp + side * 1.1, pp)
		await _frames(tree, 8)
	_send("scoop", false)
	Engine.time_scale = old_scale
	var got: int = _station_cleaned(hp, site)
	print("%s   real cleaning at site %d: %d hexes, %d pieces, %d bales, %.0f s of wall time" % [TAG, site, got, int(float(GameState.stats.get("junk_scooped", 0)) - n0), bales, (Time.get_ticks_msec() - started) / 1000.0])
	return got


## The player's upgrades and stock on arriving (S2 / S6).
static func _apply_state(st: Dictionary) -> void:
	for k: String in st["upgrades"]:
		GameState.upgrades[k] = int(st["upgrades"][k])
	for k: String in st["upgrades"]:
		EventBus.upgrade_bought.emit(k, int(st["upgrades"][k]))  # systems that size themselves on a purchase (the chest)
	_set_money(float(st["cubes"]), float(st["parts"]))


## The outpost step with no Parts: E refused with a line, what the card says; fly home and back
## (the chain is kept); then the Parts, and E repairs it.
static func _outpost_no_parts(so: SliceOrbit, site: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var hp: HubPurpose = so.sites.purpose
	if not await _prepare_station(so, site, false, 0, true):
		return
	_check(str(hp.current_step(site).get("do", "")) == "outposts", "the chain reaches its outpost step")
	await _wait(tree, 1.0)
	await _shot(tree, "outpost_step_%d" % site)
	var cubes: float = GameState.get_currency("cubes").to_float()
	_set_money(cubes, 0.0)
	var k: int = await _at_outpost(so, site)
	if k < 0:
		return
	var ops: Outposts = w.get("outposts") as Outposts
	_toasts.clear()
	await _tap(tree, "interact")
	await _wait(tree, 1.0)
	_check(ops.level_of(k) == 0 and _said("not enough"), "no Parts: E at the outpost refused with a line (%s)" % _quote("not enough"))
	# [v9a] The card as the player reads it (its hint line and cost chips). This read ob.situation,
	# the one sentence behind the hint, which is the chest line whenever the chest is full ("Your
	# chest is full" on a run that arrived with a full chest); the price then stands in the chips.
	var need_parts: String = str(int(ops.repair_cost(k).get("parts", 0)))
	var p0: Patch = w.get("patch") as Patch
	_check(_card_hint(w).contains(need_parts), "no Parts: the card says how many the outpost needs ('%s', chest %.1f / %.1f)" % [_card_hint(w), p0.compartment.fill, p0.capacity()])
	print("%s   no Parts: what is on screen: %s" % [TAG, _card_state(w, so)])
	var fill0: float = p0.compartment.fill
	p0.compartment.fill = p0.capacity()  # the same with a full chest: the chest line takes the hint, the chips keep the price
	for i: int in int((ObjectiveCard.HINT_HOLD_S + 4.0) * Engine.physics_ticks_per_second):  # game time: the hint's own hold
		if _card_hint(w).contains("chest is full"):
			break
		await tree.physics_frame
	_check(ob.situation.contains("chest is full") and _card_hint(w).contains("chest is full") and _card_hint(w).contains("/ " + need_parts),
		"no Parts, chest full: the card says the chest is full and still shows the outpost's price ('%s')" % _card_hint(w))
	p0.compartment.fill = fill0
	await _wait(tree, 0.6)
	print("%s   no Parts: station card '%s', objective card hint '%s', prompt '%s'" % [TAG, hp.card_text, ob.situation, so.interact_prompt(w.get("patch"))])
	var have0: int = int(hp.current_step(site).get("have", 0))
	var clean0: int = hp.cleaned_here(site)
	if OrbitSites.grounded():
		await _wreck_stays(so)
	else:
		await _fly_by_click(so, 0, false)
		await _fly_by_click(so, site, false)
	await _wait(tree, 1.2)
	_check(str(hp.current_step(site).get("do", "")) == "outposts" and int(hp.current_step(site).get("have", 0)) == have0 and hp.cleaned_here(site) >= clean0,
		"after the rocket (flown home and back, or grounded as a wreck): the chain is where it was (outpost %d, %d hexes)" % [int(hp.current_step(site).get("have", 0)), hp.cleaned_here(site)])
	await _outpost_repair(so, site)
	await _wait(tree, 1.2)
	_check(str(hp.current_step(site).get("do", "")) == "wake", "the outpost counts: the chain moves to the wake")


## Dev: every card on screen at a far base, with what hides or shows each.
static func _card_state(w: Node, so: SliceOrbit) -> String:
	var hud: Node = w.get("hud")
	var gp: GoalsPanel = hud.get("goals") as GoalsPanel if hud else null
	var oc: ObjectiveCard = gp.objective if gp else null
	var hp: HubPurpose = so.sites.purpose
	var sc: Control = hp.get("_card") as Control
	return "objective card visible %s (in tree %s) busy %s substep '%s' reads %s chips %s; base card visible %s '%s'; objectives step '%s' situation '%s' price %s" % [
		str(oc.visible) if oc else "-", str(oc.is_visible_in_tree()) if oc else "-", str(oc.get("_busy")) if oc else "-", str(oc.substep) if oc else "-", str(oc.read()) if oc else "-",
		str((oc.get("_chips") as Control).visible) if oc else "-", str(sc.is_visible_in_tree()) if sc else "-", hp.card_text,
		str((w.get("objectives") as Objectives).current().get("id", "")), (w.get("objectives") as Objectives).situation, str((w.get("objectives") as Objectives).step_price())]


## The objective card's hint line and cost chips, as the player reads them.
static func _card_hint(w: Node) -> String:
	var hud: Node = w.get("hud")
	var gp: GoalsPanel = hud.get("goals") as GoalsPanel if hud else null
	var oc: ObjectiveCard = gp.objective if gp else null
	return oc.read()[2] if oc else ""


## Lumi by the nearest ruined outpost's kiosk, its hex cleared (the crews' cell clean): its index.
static func _at_outpost(so: SliceOrbit, site: int) -> int:
	var w: Node = so.w
	var p: Patch = w.get("patch") as Patch
	var ops: Outposts = w.get("outposts") as Outposts
	if ops == null or ops.hub_index != site:
		_check(false, "no outposts at site %d" % site)
		return -1
	var k: int = -1
	var bd: float = INF
	for i: int in ops.items.size():
		if ops.level_of(i) >= 1:
			continue
		var a: Node3D = ops.items[i].anchor if ops.items[i].anchor else ops.items[i]
		var d: float = a.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			k = i
	if k < 0:
		_check(false, "a ruined outpost at site %d" % site)
		return -1
	(so.get("crews") as Object).call("work_cell", int(ops.spots[k]["hex"]), 0.0)
	var o3: Vector3 = (ops.items[k].anchor if ops.items[k].anchor else ops.items[k]).global_position
	_stand(so, p, o3 + SphereGrid.frame(o3.normalized()).x * 1.2, o3)
	await _frames(w.get_tree(), 6)
	await _wait(w.get_tree(), 0.2)  # his prompt is kept for 0.05 s (Patch.ANSWER_EVERY_S): the last place's would still show
	return k


## E at the nearest ruined outpost with its price: repaired.
static func _outpost_repair(so: SliceOrbit, site: int) -> void:
	var w: Node = so.w
	# [v9a] The real cleaning before this fills the chest: with the auto-compactor a bale is pressed
	# at his feet by the kiosk (E waits out the press, then picks the bale up, as its prompt says).
	# The step here is the repair: an empty chest, as when a player walks up to sell first.
	var pc: Patch = w.get("patch") as Patch
	# [main] A whole press, not 40 frames of one: the prompt is empty while a bale is pressed (the
	# game's own rule), and a press still running here left the repair check reading '' (cubing 1.17).
	for i: int in 900:
		if float(pc.get("_cubing")) <= 0.0:
			break
		await w.get_tree().physics_frame
	pc.compartment.take_all()
	var k: int = await _at_outpost(so, site)
	if k < 0:
		return
	for i: int in 900:
		if float(pc.get("_cubing")) <= 0.0:
			break
		await w.get_tree().physics_frame
	var ops: Outposts = w.get("outposts") as Outposts
	var rc: Dictionary = ops.repair_cost(k)
	_set_money(maxf(GameState.get_currency("cubes").to_float(), float(rc.get("cubes", 0)) + 10.0), maxf(GameState.get_currency("parts").to_float(), float(rc.get("parts", 0)) + 2.0))
	print("%s   by the outpost: '%s'" % [TAG, so.interact_prompt(w.get("patch"))])
	# [v9a] What E meets (a travel run: the prompt named the repair and E left it at level 0).
	var pt: Patch = w.get("patch") as Patch
	var before: String = "block '%s', Lumi's prompt '%s', cine_hold %s, cubing %.2f, carrying %d, levels %s" % [ops.repair_block(k), str(pt.prompt), str(pt.cine_hold),
		float(pt.get("_cubing")), pt.carried.size(), str(ops.levels())]
	_check(str(pt.prompt).contains("Repair outpost"), "by the cleared outpost Lumi's own prompt names the repair (%s)" % str(pt.prompt))
	_toasts.clear()
	await _tap(w.get_tree(), "interact")
	await _wait(w.get_tree(), 4.0)
	_check(ops.level_of(k) >= 1, "E by the cleared outpost at %s with the price repairs it%s" % [HubPlan.hub_name(so.sites.sm.planet_id, site),
		"" if ops.level_of(k) >= 1 else " (outpost %d; before E: %s; after: levels %s, block '%s', carrying %d, toasts %s)" % [k, before, str(ops.levels()), ops.repair_block(k), pt.carried.size(), str(_toasts)]])


## The rocket's next tier at the home bench: E opens it on the rocket's row, a click upgrades.
static func _bench_upgrade(so: SliceOrbit, to_tier: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var p: Patch = w.get("patch") as Patch
	var nd: Dictionary = RocketTiers.next_def()
	var cost: Dictionary = nd.get("cost", {})
	_set_money(maxf(GameState.get_currency("cubes").to_float(), float(cost.get("cubes", 0)) + 100.0), maxf(GameState.get_currency("parts").to_float(), float(cost.get("parts", 0)) + 5.0))
	await _wait(tree, 0.6)
	var tgt: Dictionary = ob.step_target(ob.current())  # [beam] with the price in hand: the bench's rocket row
	_check(str(tgt.get("to", "")) == "bench" and (tgt.get("row", []) as Array) == ["patch", "rocket_tier"], "Mk %d: the step points at the bench's rocket row" % to_tier)
	var bp: Vector3 = so.bench_position()
	_stand(so, p, bp + (bp - so.sites.sm.pad_xf(0).origin).normalized() * 1.6, bp)
	await _frames(tree, 6)
	await _tap(tree, "interact")
	await _wait(tree, 1.0)
	var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	_check(up != null and up.is_open, "E at the bench opens it")
	var ub: Button = _find_button(up, "Upgrade the rocket")
	_check(ub != null and not ub.disabled, "the bench shows the rocket's row with its button")
	if to_tier == 3:
		await _shot(tree, "3_bench_rocket")
	if ub:
		await _click(tree, ub)
		await _wait(tree, 0.6)
	_check(RocketTiers.tier() == to_tier, "a click upgrades the rocket to Mk %d (Mk %d)" % [to_tier, RocketTiers.tier()])
	if up and up.is_open:
		await _tap(tree, "ui_cancel")
		await _wait(tree, 0.6)
	await _wait(tree, 4.0)


# --- State (dev: the start of a step) ------------------------------------------------------------

static func _set_story(ob: Objectives, id: String) -> void:
	var idx: int = ob.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find(id)
	ob.step = idx
	ob.revealed = true
	GameState.flags["objective_step"] = idx


## The card on goal `id`: the story done, every goal before it done.
static func _set_goal(ob: Objectives, id: String) -> void:
	ob.step = ob.chain.size()
	ob.revealed = true
	GameState.flags["objective_step"] = ob.step
	var g: Goals = ob.goals()
	var arr: Array = GameState.flags.get("goals_done", [])
	for i: int in g.chain.size():
		var gid: String = str(g.chain[i]["id"])
		if gid == id:
			break
		if not arr.has(gid):
			arr.append(gid)
	GameState.flags["goals_done"] = arr
	g.load_chain()


static func _set_money(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(maxf(cubes, 0.0))
	GameState.currencies["parts"] = BigNum.from_float(maxf(parts, 0.0))
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])


## Keeps the cubes at `cap` while an "E without the price" check runs: the robots at the woken bases
## sell bales all the time (x500 and more late on), and one sale between setting the money and the
## tap could pay a small price (the workbench's 150 cubes). Returns the Callable to disconnect.
static func _hold_short(cap: float) -> Callable:
	var hold := func(cur: String, amt: BigNum) -> void:
		if cur == "cubes" and amt.to_float() > cap:
			GameState.currencies["cubes"] = BigNum.from_float(cap)
	EventBus.currency_changed.connect(hold)
	return hold


# --- UI ----------------------------------------------------------------------------------------

static func _fly_button(picker: RocketPicker, hub_name: String) -> Button:
	var row: Control = _row_of(picker, hub_name)
	return _find_button(row, "Fly") if row else null


static func _row_of(picker: RocketPicker, hub_name: String) -> Control:
	var row: Control = null  # the innermost panel with the name: the list's own panel holds every row
	for n: Node in picker.find_children("*", "PanelContainer", true, false):
		for l: Node in n.find_children("*", "Label", true, false):
			if (l as Label).text == hub_name:
				row = n as Control
	return row


static func _row_has(picker: RocketPicker, hub_name: String, text: String) -> bool:
	var row: Control = _row_of(picker, hub_name)
	if row == null:
		return false
	for l: Node in row.find_children("*", "Label", true, false):
		if text in (l as Label).text:
			return true
	return false


static func _list_has(root: Node, text: String) -> bool:
	for l: Node in root.find_children("*", "Label", true, false):
		if text in (l as Label).text and (l as Label).is_visible_in_tree():
			return true
	return false


static func _find_button(root: Node, text: String) -> Button:
	if root == null:
		return null
	for b: Node in root.find_children("*", "Button", true, false):
		if text in (b as Button).text and (b as Button).is_visible_in_tree():
			return b as Button
	return null


## A real left click on the control's middle (mouse moved there, pressed, released).
static func _click(tree: SceneTree, c: Control) -> void:
	if DevHooks.has("walk-travel-pad"):  # a controller can't click: move the focus with the d-pad, then A
		for k: int in 14:
			if c.has_focus():
				break
			await _tap(tree, "ui_down")
		_check(c.has_focus(), "the d-pad reaches '%s'" % ((c as Button).text if c is Button else c.name))
		# A list that A opened ignores A until it has rested (ui/tap_guard.gd). On a fast computer
		# this run pressed sooner than a person can read the row, and the press was dropped.
		await tree.create_timer(0.5, true, false, true).timeout
		await _tap(tree, "ui_accept")
		await tree.process_frame
		return
	var vp: Viewport = c.get_viewport()
	# What a player can see: inside the screen and inside every scrolling list it sits in.
	var mid: Vector2 = c.get_global_rect().get_center()
	var shown: bool = vp.get_visible_rect().has_point(c.get_global_transform_with_canvas() * (c.size * 0.5))
	var n: Node = c.get_parent()
	while n != null and n is Control:
		if n is ScrollContainer and not (n as Control).get_global_rect().has_point(mid):
			shown = false
		n = n.get_parent()
	_check(shown, "'%s' is in view when clicked" % (c as Button).text if c is Button else c.name)
	var at: Vector2 = vp.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)
	await tree.process_frame
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await tree.process_frame
	await tree.process_frame


# --- Input and helpers (as the old first-seed walk) ---------------------------------------------------

## --walk-travel-shots=PREFIX (a rendered run): saves PREFIX_<name>.png at the step's moments.
static func _shot(tree: SceneTree, name: String) -> void:
	if not DevHooks.has("walk-travel-shots"):
		return
	await DevHooks.wait_wall_for(2.5)
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport("%s_%s.png" % [DevHooks.get_s("walk-travel-shots", "screenshots/v9/travel"), name])


static func _quote(t: String) -> String:
	for s: String in _toasts:
		if t.to_lower() in s.to_lower():
			return s
	return "nothing said"


static func _said(t: String) -> bool:
	for s: String in _toasts:
		if not s.begins_with("Achievement") and t.to_lower() in s.to_lower():
			return true
	return false


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _wait(tree: SceneTree, s: float) -> void:
	# A rendered run (--walk-travel-shots) draws about 2 frames a second: give each beat more room.
	await tree.create_timer(s * (4.0 if DevHooks.has("walk-travel-shots") else 1.0), true, false, true).timeout


static func _frames(tree: SceneTree, n: int) -> void:
	for k: int in n:
		await tree.physics_frame


static func _event(action: String) -> InputEvent:
	var pad: bool = PadOnly.on or DevHooks.has("walk-travel-pad")  # [controller pass] the joypad events of the same input map
	for ev: InputEvent in InputMap.action_get_events(action):
		if pad and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
			var e: InputEvent = ev.duplicate()
			e.device = PadOnly.device
			return e
		if not pad and (ev is InputEventMouseButton or ev is InputEventKey):
			return ev.duplicate()
	return null


static func _send(action: String, down: bool) -> void:
	var ev: InputEvent = _event(action)
	if ev == null:
		_check(false, "no key or button bound to %s" % action)
		return
	if ev is InputEventMouseButton:
		(ev as InputEventMouseButton).pressed = down
	elif ev is InputEventKey:
		(ev as InputEventKey).pressed = down
	elif ev is InputEventJoypadButton:
		(ev as InputEventJoypadButton).pressed = down
	elif ev is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = ev
		jm.axis_value = (1.0 if jm.axis_value >= 0.0 else -1.0) if down else 0.0
	if PadOnly.on and down:
		PadOnly.count(_event(action))
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## [v13goals] Waits (up to 90 s) while a story moment holds Lumi's input.
## At a base off the card's road: the base's own card is up with its step, and no beam (the card's
## or the base's own) stands on `at`: the one beam belongs to the card's step, which is elsewhere.
static func _off_road_guide(so: SliceOrbit, at: Vector3) -> bool:
	var hp: HubPurpose = so.sites.purpose
	var ob: Objectives = so.w.get("objectives") as Objectives
	var wt: Variant = ob.waypoint_target()
	var own: Variant = hp._way._target if hp._way else null
	return hp.card_text != "" and hp._card.visible and not (wt is Vector3 and (wt as Vector3).distance_to(at) < 1.5) and not (own is Vector3)


## The old finale's film is in the world (its node, not BloomFinale.playing: the ending film raises
## that flag too while it plays, so everything that waits for the ark finale waits for it).
static func _old_finale_in(w: Node) -> bool:
	for n: Node in w.get_children():
		if n is BloomFinale:
			return true
	return false


static func _wait_input(tree: SceneTree, p: Patch) -> void:
	for k: int in 900:
		if p == null or not (p.input is PlayerInput) or (p.input as PlayerInput).enabled:
			break
		await tree.create_timer(0.1, true, false, true).timeout
	await _frames(tree, 4)


## A Bloom Core beat's film (story/core_charge.gd: the 25% memory runs about 20 s) holds Lumi and
## takes the next key as "skip": a press sent into it did nothing in the world (E at a build spot
## built nothing, the bale key pressed no bale). A player watches it; so does the walk, before any
## key meant for the world.
## [green] After a landing the card turns once the landing counts; on a busy runner (frames of
## seconds, a Bloom Core beat that starts with the landing) that is up to 20 s later.
static func _await_card(tree: SceneTree, ob: Objectives, id: String) -> void:
	for k: int in 80:
		if str(ob.current().get("id", "")) == id:
			return
		await _wait_beat(tree)
		await _wait(tree, 0.25)
	print("%s   the card is still '%s', not '%s' (hubs_seen %d, situation '%s')" % [TAG, str(ob.current().get("id", "")), id, int(GameState.stats.get("hubs_seen", 0)), ob.situation])


static func _wait_beat(tree: SceneTree) -> void:
	var cs: Node = tree.current_scene
	var cc: Variant = cs.get("core_charge") if cs else null
	if not (cc is CoreCharge) or not bool((cc as CoreCharge).get("_busy")):
		return
	var t0: int = Time.get_ticks_msec()
	for k: int in 1200:
		if not is_instance_valid(cc) or not bool((cc as CoreCharge).get("_busy")):
			break
		await tree.create_timer(0.1, true, false, true).timeout
	print("%s   a Bloom Core beat was playing: waited %.1f s for it" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0])
	await _frames(tree, 6)


static func _tap(tree: SceneTree, action: String) -> void:
	if not action.begins_with("ui_"):
		await _wait_beat(tree)
	if InputGuard.away:  # another run's window came to the front: come back before the press
		InputGuard.away = false
		await _frames(tree, 6)
	await tree.physics_frame
	_send(action, true)
	await tree.create_timer(0.1, true, false, true).timeout
	_send(action, false)
	await _frames(tree, 2)


## E did nothing: who had the keys, and what was in reach.
static func _press_report(so: SliceOrbit, p: Patch) -> void:
	var inp := p.input as SphereInput
	if inp:
		print("%s   the press did nothing: input %s, given back %d ticks ago, a screen open %s, window away %s, bale press %.2f, prompt '%s', carried %d, toasts %s" % [TAG, inp.enabled,
			Engine.get_physics_frames() - inp._enabled_at, so.any_screen_open(), InputGuard.away, float(p.get("_cubing")), p.prompt, p.carried.size(), str(_toasts)])


static func _hold(tree: SceneTree, action: String, secs: float) -> void:
	await tree.physics_frame
	_send(action, true)
	await tree.create_timer(secs).timeout
	_send(action, false)
	await _frames(tree, 2)


static func _stand(so: SliceOrbit, p: Patch, pos: Vector3, look: Vector3) -> void:
	var gp: Vector3 = so.globe.terrain.ground(pos.normalized())
	var up: Vector3 = gp.normalized()
	var fwd: Vector3 = look - gp
	fwd = (fwd - up * fwd.dot(up)).normalized()
	p.place_on_sphere(gp, fwd)
