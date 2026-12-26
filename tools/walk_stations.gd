class_name WalkStations
extends RefCounted
## Every base's own setup, built and put to work (owner, 8 Dec: "Make sure each station in the game
## has a full correct setup you build and start to create robot workers").
## With base 1's crew full, the rocket takes Lumi to each far base in turn. There: nothing
## stands; the bin is built free, then the Workbench and Bot Bay are paid for on their marked spots (the Locker's waits for the wake, the Sled Post's for a hover-sled); the Bot Bay gives
## the robot plans; two Scoopies and a Haul Bug are built at the bay although base 1's crew is full;
## they belong to this base, unload at this base's scale, stand in no machine, and within the watch
## time clean this base's hexes and sell bales here.
## Run: godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --walk-stations[=9,7,...]
##      [--station-diversion] exercises Garden Row to Gantry Works with no skips.
##   --walk-stations=flight continues a scratch --walk-journey save. First
##   run checks Gantry through the picker, second run checks Continue and
##   the return trip. Add --hop-skip to exercise the same save on a skip.
##      [--walk-stations-watch=S game seconds per base, 150] [--time-scale=4]
## `[walk-stations]` lines, exit 1 on a failure. Default bases: Garden Row and Gantry Works; =all
## plays every far base of the planet.

const TAG: String = "[walk-stations]"

static var _fails: PackedStringArray = []


static func run_dev(so: SliceOrbit) -> void:
	_run.call_deferred(so)


static func _run(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	await _wait(tree, 4.0)
	if DevHooks.get_s("walk-stations", "") == "flight":
		await Loader.wait_done()
		await _flight(so)
		# The test checks the first frame back in control, while the parked
		# ship is still playing Lumi's climb-out. Release the world cleanly.
		SaveManager.finish_write()
		tree.unload_current_scene()
		for frame: int in 3:
			await tree.process_frame
		_end(tree)
		return
	var crew: SphereCrew = so.crews.crew if so.crews else null
	var fl: SphereFleet = w.get("fleet") as SphereFleet
	var fy: FarYard = FarYard.of(w)
	var hp: HubPurpose = so.sites.purpose
	if crew == null or fl == null or fy == null or hp == null:
		_check(false, "the world has a crew, a fleet, far yards and base steps")
		_end(tree)
		return
	var planet: String = fy.planet
	var want: String = DevHooks.get_s("walk-stations", "")
	var list: Array[int] = []
	if want == "all":
		for e: Dictionary in HubPlan.entries(planet):
			if not HubPlan.is_home(planet, int(e["site"])):
				list.append(int(e["site"]))
	elif want == "" or want == "1":
		list = [9, 7]
	else:
		for s: String in want.split(","):
			list.append(int(s))
	if DevHooks.has("station-diversion"):
		_check(planet == "verdance" and list == [9, 7] and not DevHooks.has("hop-skip"),
			"diversion requires the full Garden Row to Gantry Works route")
		if not _fails.is_empty():
			_end(tree)
			return
	var watch_s: float = DevHooks.get_f("walk-stations-watch", 150.0)
	if DevHooks.has("fresh") and not Hub.rocket_built():
		WalkBellford.stage_route()
	# Base 1's crew is full: its robots must not take the far bases' crew spots.
	var cap: int = fl.crew_cap()
	for k: int in cap:
		crew.spawn("scoopie", 0, crew.depot_of(crew.hub_cell), crew.hub_cell)
	_check(fl.crew_size("clean") >= cap, "base 1's cleaning crew is full (%d / %d)" % [fl.crew_size("clean"), cap])
	for site: int in list:
		await _base(so, site, watch_s)
	_end(tree)


static func _flight(so: SliceOrbit) -> void:
	var os_ := so.sites
	var hop := os_.hop
	var pilot := so.w.get("patch") as Patch
	var tree := so.w.get_tree()
	hop.approaching.connect(func() -> void:
		var command := InputEventAction.new()
		command.action = JunoHub.ask("robots")
		command.pressed = true
		JunoHub.of(so.w)._unhandled_input(command)
		_check(so.cam.view == "follow", "Command cannot steal the camera during the flight"))
	var launch := FarYard.rocket_base("verdance")
	var gantry := 7
	_check(SaveManager.dev_dir != "" and Hub.rocket_built() and HubPlan.woken(launch),
		"starting from a saved Garden Row with the ship built")
	if not _fails.is_empty():
		return
	os_._sync_rocket()
	if HubPlan.seen(gantry):
		_check(os_.rocket_site() == gantry and GameState.flags.get("rocket_frame_bent") == true, "Continue keeps Gantry and the damaged frame")
		_check(os_.hop.parked() != null and os_.hop.parked().condition == ShipModel.COND_WRECK, "the wreck is visible after Continue")
		_check(not HubHop.first_diversion("verdance", launch, gantry), "the diversion is not repeated")
		_check(os_.rocket_prompt() == "~ " + OrbitSites.grounded_text(), "after Continue the wreck says how to repair it")
		os_.open_rocket()
		await tree.process_frame
		_check(not os_.picker.is_open, "the flight list stays closed until the repair")
		_check(not await os_.hop_to(launch) and os_.rocket_site() == gantry, "the wreck cannot fly")
	else:
		if os_.rocket_site() != launch:
			_check(await os_.hop_to(launch), "return to the Garden Row pad")
			await _game_wait(tree, 2.0)
		_check(HubHop.first_diversion("verdance", launch, gantry), "first attempt eligible")
		os_._sync_rocket()
		os_.open_rocket()
		await tree.process_frame
		var fly := WalkTravel._fly_button(os_.picker, HubPlan.hub_name("verdance", gantry))
		_check(fly != null and not fly.disabled, "Gantry Works is available in the rocket's actual list")
		if fly == null or fly.disabled:
			os_.picker.close()
			return
		fly.pressed.emit()
		_check(hop.flying and SaveManager.in_flight(), "the departure protects the ground save")
		_check(not SaveManager.save_game(), "focus loss in flight cannot save Lumi in the sky")
		var prior := SaveManager.read_save(SaveManager.slot_path())
		_check(int(prior.get("orbit", {}).get("rocket_site", -1)) == launch and not prior.get("flags", {}).get("rocket_frame_bent", false),
			"until touchdown the disk still holds the undamaged ship at Garden Row")
		for frame: int in 1800:
			if not hop.flying:
				break
			await tree.process_frame
		_check(hop._divert and hop._skipped == DevHooks.has("hop-skip"), "the intended diversion path played")
		if not hop._skipped:
			_check(hop.nose_dot_min > 0.9 and hop.clear_min >= 0.0 and is_finite(hop.clear_min),
				"heading %.3f, least clearance %.2f m" % [hop.nose_dot_min, hop.clear_min])
	SaveManager.finish_write()  # Inspect the checkpoint without requesting another save.
	var data := SaveManager.read_save(SaveManager.slot_path())
	var orbit: Dictionary = data.get("orbit", {})
	var base: Dictionary = orbit.get("hub_plan", {}).get(str(gantry), {})
	_check(int(orbit.get("rocket_site", -1)) == gantry and bool(base.get("seen", false)) and bool(data.get("flags", {}).get("rocket_frame_bent", false)),
		"the same disk checkpoint holds the visit, parked ship and damage")
	_check(not hop.flying and so.cam.target == pilot and pilot.visible and pilot.can_process() and pilot.input.enabled,
		"Lumi has the camera and controls")
	_check(pilot.global_position.distance_to(os_.sm.pad_xf(gantry).origin) < 12.0, "Lumi stands beside the wreck")


static func _base(so: SliceOrbit, site: int, watch_s: float) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var crew: SphereCrew = so.crews.crew
	var fl: SphereFleet = w.get("fleet") as SphereFleet
	var fy: FarYard = FarYard.of(w)
	var hp: HubPurpose = so.sites.purpose
	var nm: String = HubPlan.hub_name(fy.planet, site)
	# This fixture bypasses the initial walk and funds local machines. Wake
	# Garden Row after its crew check to enable the first orbital attempt.
	var test_flight := DevHooks.has("station-diversion") and site == 7
	if test_flight:
		_check(fy.site() == 9, "departing Garden Row")
		HubPlan.wake(fy.planet, 9)
		_check(HubHop.first_diversion(fy.planet, 9, site), "Garden Row starts its first attempt at orbit")
	var ok: bool = await so.sites.hop_to(site)
	if test_flight:
		var hop := so.sites.hop
		_check(hop._divert and not hop._skipped, "the full diversion played")
		_check(hop.nose_dot_min > 0.9 and hop.clear_min >= 0.0 and is_finite(hop.clear_min),
			"ship flew nose first, clearance %.1f m" % hop.clear_min)
		_check(so.cam.target == w.patch and w.patch.visible and w.patch.can_process(), "camera and controls returned to Lumi")
	var t: float = 0.0
	while fy.site() != site and t < 40.0:
		await _wait(tree, 0.5)
		t += 0.5
	_check(ok and fy.site() == site, "%s: Lumi lands and the base's yard stands" % nm)
	if fy.site() != site:
		return
	var hub: int = int(so.sites.sm.sites[site]["cell"])
	_check(fy.depot(site) == null and fy.bin_waits(site) and FarYard.ORDER.all(func(id: String) -> bool: return not FarYard.is_built(site, id)),
		"%s: nothing stands on landing, the trash bin included" % nm)
	_check(hp.current_step(site).get("id", "") == FarYard.BIN, "%s: the first job is the trash bin" % nm)
	_set_money(0.0, 0.0)
	_check(fy.build(site, FarYard.BIN), "%s: the bin is built with an empty wallet" % nm)
	await _wait(tree, 1.0)
	var dep: Depot = fy.depot(site)
	_check(dep != null and dep.is_inside_tree() and fy.bin_point() is Vector3, "%s: the bin and scale stand" % nm)
	# Clear the starter hex before paying for the machines. Only work done
	# after the crew is deployed is counted by the observers below.
	var diversion: bool = DevHooks.has("station-diversion")
	var first: Dictionary = hp.current_step(site)
	if str(first.get("do", "")) == "clean":
		WalkTravel._clean_cells(so.sites, site, int(first["need"]) - int(first["have"]))
	if diversion:
		_check(int(first.get("need", 0)) == 1 and hp.cleaned_here(site) == 1,
			"%s: one clean hex opens the yard" % nm)
	# The machines, each for its price. The Locker's spot waits for the wake (base level 2).
	for id: String in FarYard.ORDER:
		if id == SledPost.ID:
			_sled_post(fy, site, nm)
			continue
		if FarYard.level_locked(fy.planet, site, id):
			var full: Dictionary = FarYard.cost(fy.planet, id)
			_set_money(float(full.get("cubes", 0)), float(full.get("parts", 0)))
			_check(not fy.build(site, id) and not FarYard.is_built(site, id) and GameState.can_afford_all(full) and fy._prompt(site, id).begins_with("~ "),
				"%s: the %s waits for the wake and takes no money ('%s')" % [nm, FarYard.title(id), fy._prompt(site, id)])
			continue
		if diversion and id != "locker":
			_check(hp.current_step(site).get("id", "") == id, "%s: the next build is %s" % [nm, id])
		var c: Dictionary = FarYard.cost(fy.planet, id)
		_set_money(float(c.get("cubes", 0)), float(c.get("parts", 0)))
		var built: bool = fy.build(site, id)
		_check(built and FarYard.is_built(site, id) and GameState.get_currency("cubes").to_float() < 0.6,
			"%s: the %s is built on its spot for its price (%s)" % [nm, FarYard.title(id), Currencies.cost_text(c)])
	await _wait(tree, 1.0)
	var bay: BotBay = BotBay.of(w, str(site))
	_check(bay != null and bay.is_visible_in_tree(), "%s: the Bot Bay stands" % nm)
	_check(Research.robot_unlocked("scoopie"), "%s: the Bot Bay brings the Scoopie's plans" % nm)
	if bay == null:
		return
	if diversion:
		_check(hp.current_step(site).get("do", "") == "robot", "%s: build the first local robot" % nm)
	# Robots built here although base 1's crew is full.
	var had: int = int(hp.crew_summary(site).get("robots", 0))
	var made: Array[Dictionary] = []
	for type_id: String in ["scoopie", "scoopie", "haulbug"]:
		if not Economy.robots.has(type_id):
			continue
		if not Research.robot_unlocked(type_id):  # a later plan in the story: this walk is about the base, so it joins directly
			made.append(crew.spawn(type_id, 0, crew.grid.cell_at(crew.surface.up_at(bay.build_point())), hub))
			continue
		_set_money(fl.build_cost(type_id).to_float() + 1.0, fl.build_parts(type_id).to_float() + 1.0)
		var why: String = fl.build_block_reason(type_id)
		var n0: int = crew.units.size()
		fl.build(type_id, bay.build_point())
		_check(crew.units.size() == n0 + 1, "%s: a %s is built at this base's Bot Bay%s" % [nm, type_id, "" if why == "" else " ('%s')" % why])
		if crew.units.size() == n0 + 1:
			made.append(crew.units[crew.units.size() - 1])
	var here: int = 0
	for u: Dictionary in made:
		if int(u["hub"]) == hub:
			here += 1
	_check(here == made.size() and int(hp.crew_summary(site).get("robots", 0)) == had + made.size(),
		"%s: the %d robots belong to this base (%d here before, %d now)" % [nm, made.size(), had, int(hp.crew_summary(site).get("robots", 0))])
	if diversion:
		var step: Dictionary = hp.current_step(site)
		_check(step.get("do", "") == "clean" and step.get("have") == 1 and step.get("need") == 4,
			"%s: the first hex counts toward the crew's four" % nm)
	# Haulers unload at this base's scale.
	var drop_m: float = crew.surface.ground(crew.drop_dir(hub)).distance_to(dep.global_position)
	_check(drop_m < 6.0, "%s: Haul Bugs unload at this base's scale (%.1f m from it)" % [nm, drop_m])
	# Work: hexes worked in this base's region, bales sold, nobody inside a machine.
	var worked: Dictionary = {}
	# OrbitCrews clears each nearby hub's away log once a second. Observe
	# actual sale events, filtering out crews left working at other bases.
	var cashed: Array[float] = [0.0]
	var on_cash: Callable = func(sale_hub: int, value: float) -> void:
		if sale_hub == hub:
			cashed[0] += value
	crew.hub_bale_cashed.connect(on_cash)
	var on_cell: Callable = func(c: int) -> void:
		if crew.nearest_hub(crew.grid.centers[c]) == hub:
			worked[c] = true
	crew.cell_worked.connect(on_cell)
	var inside: int = 0
	var idle_all: int = 0
	var ticks: int = 0
	var left: float = watch_s
	while left > 0.0:
		await _game_wait(tree, 10.0)
		left -= 10.0
		ticks += 1
		var busy: int = 0
		for u: Dictionary in made:
			# Site-local metres: the yard is the 21 m pad (a town wall's circle further out is not a yard machine).
			var lp: Vector3 = (so.sites.sm.sites[site]["transform"] as Transform3D).affine_inverse() * crew.surface.ground(crew.unit_dir(u))
			if absf(lp.x) < 11.0 and absf(lp.z) < 11.0 and crew._inside_building(crew.unit_dir(u), 0.0):
				inside += 1
				print("%s %s: %s %s (%s) is inside something at site-local (%.1f, %.1f)" % [TAG, nm, str(u["type"]), str(u["name"]), str(u["mode"]), lp.x, lp.z])
			if str(u["mode"]) != "idle":
				busy += 1
		if busy == 0:
			idle_all += 1
	crew.cell_worked.disconnect(on_cell)
	crew.hub_bale_cashed.disconnect(on_cash)
	var sm: Dictionary = hp.crew_summary(site)
	print("%s %s: %d hexes worked, %.0f cubes from bales, %d bales waiting, robots idle together in %d of %d looks; %s" % [TAG, nm, worked.size(), cashed[0],
		int(sm.get("bales_waiting", 0)), idle_all, ticks, ", ".join(made.map(func(u: Dictionary) -> String: return "%s %s%s" % [str(u["type"]), str(u["mode"]), (" (" + str(u.get("idle", "")) + ")") if str(u.get("idle", "")) != "" else ""]))])
	_check(worked.size() >= 1, "%s: the robots clean this base's hexes (%d worked in %.0f s)" % [nm, worked.size(), watch_s])
	_check(cashed[0] > 0.0, "%s: their bales are sold at this base (%.0f cubes)" % [nm, cashed[0]])
	_check(inside == 0, "%s: no robot stands inside a yard machine (%d looks)" % [nm, inside])
	_check(idle_all * 2 < ticks, "%s: the crew is at work most of the time (all idle in %d of %d looks)" % [nm, idle_all, ticks])
	if diversion:
		var remaining: Dictionary = hp.current_step(site)
		if remaining.get("do", "") == "clean":
			WalkTravel._clean_cells(so.sites, site, int(remaining["need"]) - int(remaining["have"]))
		var next: String = "wake" if site == 9 else "outposts"
		_check(hp.current_step(site).get("do", "") == next, "%s: the next step is %s" % [nm, next])
	elif not FarYard.is_built(site, "locker"):
		HubPlan.state(site)["woken"] = true  # staged: walk_travel and walk_bases do the real wake
		var price: Dictionary = FarYard.cost(fy.planet, "locker")
		_set_money(float(price.get("cubes", 0)), float(price.get("parts", 0)))
		_check(fy.build(site, "locker") and FarYard.is_built(site, "locker") and GameState.get_currency("cubes").to_float() < 0.6,
			"%s: once awake its Locker is built for its price (%s)" % [nm, Currencies.cost_text(price)])


## The Sled Post: not sold while no hover-sled is owned, then for its price.
static func _sled_post(fy: FarYard, site: int, nm: String) -> void:
	if not fy.has_room(site, SledPost.ID):
		print("%s %s: no room for a Sled Post in this yard" % [TAG, nm])
		return
	var ground := TargetReach.for_world(fy.so.w, true, fy.so.w.get("patch") as Node)
	var at: Vector3 = (fy.spot_node(site, SledPost.ID).get_parent() as Node3D).global_position
	var park: Transform3D = fy.sled_park(site)
	var taken: PackedStringArray = []
	for p: Vector3 in [at, park.origin, park * Vector3(0, 0, 0.85), park * Vector3(0, 0, -0.85)]:
		if ground.why(p) != "":
			taken.append(ground.why(p))
	_check(taken.is_empty(), "%s: nothing stands on the Sled Post's ground or where a called sled parks%s" % [nm, "" if taken.is_empty() else " (%s)" % ", ".join(taken)])
	var level: int = int(GameState.upgrades.get(HoverSled.UPGRADE_ID, 0))
	var price: Dictionary = FarYard.cost(fy.planet, SledPost.ID)
	_set_money(float(price.get("cubes", 0)), float(price.get("parts", 0)))
	GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	_check(not fy.build(site, SledPost.ID) and GameState.can_afford_all(price), "%s: no hover-sled owned, no Sled Post sold" % nm)
	GameState.upgrades[HoverSled.UPGRADE_ID] = maxi(level, 1)
	var built: bool = fy.build(site, SledPost.ID)
	var post: Node3D = fy._models.get("%d:%s" % [site, SledPost.ID]) as Node3D
	_check(built and post != null and post.is_visible_in_tree() and GameState.get_currency("cubes").to_float() < 0.6,
		"%s: the Sled Post is built on its spot for its price (%s)" % [nm, Currencies.cost_text(price)])
	if level <= 0:
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)


static func _end(tree: SceneTree) -> void:
	print("%s %s" % [TAG, "ALL PASS" if _fails.is_empty() else "FAILED %d: %s" % [_fails.size(), " | ".join(_fails)]])
	tree.quit(0 if _fails.is_empty() else 1)


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _set_money(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(maxf(cubes, 0.0))
	GameState.currencies["parts"] = BigNum.from_float(maxf(parts, 0.0))
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])
	EventBus.currency_changed.emit("parts", GameState.currencies["parts"])


## Real seconds, whatever the time scale.
static func _wait(tree: SceneTree, s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


## Game seconds (shorter in real time at --time-scale).
static func _game_wait(tree: SceneTree, s: float) -> void:
	await tree.create_timer(s, true, false, false).timeout
