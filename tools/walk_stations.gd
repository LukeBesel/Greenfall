class_name WalkStations
extends RefCounted
## Every base's own setup, built and put to work (owner, 8 Dec: "Make sure each station in the game
## has a full correct setup you build and start to create robot workers").
## With base 1's crew full, the rocket takes Lumi to each far base in turn. There: the bin and scale
## stand; the Workbench, Locker and Bot Bay are paid for on their marked spots; the Bot Bay gives
## the robot plans; two Scoopies and a Haul Bug are built at the bay although base 1's crew is full;
## they belong to this base, unload at this base's scale, stand in no machine, and within the watch
## time clean this base's hexes and sell bales here.
## Run: godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --walk-stations[=9,7,...]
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
	var watch_s: float = DevHooks.get_f("walk-stations-watch", 150.0)
	# Base 1's crew is full: its robots must not take the far bases' crew spots.
	var cap: int = fl.crew_cap()
	for k: int in cap:
		crew.spawn("scoopie", 0, crew.depot_of(crew.hub_cell), crew.hub_cell)
	_check(fl.crew_size("clean") >= cap, "base 1's cleaning crew is full (%d / %d)" % [fl.crew_size("clean"), cap])
	for site: int in list:
		await _base(so, site, watch_s)
	_end(tree)


static func _base(so: SliceOrbit, site: int, watch_s: float) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var crew: SphereCrew = so.crews.crew
	var fl: SphereFleet = w.get("fleet") as SphereFleet
	var fy: FarYard = FarYard.of(w)
	var hp: HubPurpose = so.sites.purpose
	var nm: String = HubPlan.hub_name(fy.planet, site)
	var ok: bool = await so.sites.hop_to(site)
	var t: float = 0.0
	while fy.site() != site and t < 40.0:
		await _wait(tree, 0.5)
		t += 0.5
	_check(ok and fy.site() == site, "%s: Lumi lands and the base's yard stands" % nm)
	if fy.site() != site:
		return
	var hub: int = int(so.sites.sm.sites[site]["cell"])
	var dep: Depot = fy.depot(site)
	_check(dep != null and dep.is_inside_tree() and fy.bin_point() is Vector3, "%s: the bin and scale stand ready" % nm)
	# The three machines, each for its price.
	for id: String in FarYard.ORDER:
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
	# Haulers unload at this base's scale.
	var drop_m: float = crew.surface.ground(crew.drop_dir(hub)).distance_to(dep.global_position)
	_check(drop_m < 6.0, "%s: Haul Bugs unload at this base's scale (%.1f m from it)" % [nm, drop_m])
	# Work: hexes worked in this base's region, bales sold, nobody inside a machine.
	var worked: Dictionary = {}
	var cashed: Array[float] = [0.0]
	var on_cell: Callable = func(c: int) -> void:
		if crew.nearest_hub(crew.grid.centers[c]) == hub:
			worked[c] = true
	var on_cash: Callable = func(v: float) -> void: cashed[0] += v
	crew.cell_worked.connect(on_cell)
	crew.bale_cashed.connect(on_cash)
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
	crew.bale_cashed.disconnect(on_cash)
	var sm: Dictionary = hp.crew_summary(site)
	print("%s %s: %d hexes worked, %.0f cubes from bales, %d bales waiting, robots idle together in %d of %d looks; %s" % [TAG, nm, worked.size(), cashed[0],
		int(sm.get("bales_waiting", 0)), idle_all, ticks, ", ".join(made.map(func(u: Dictionary) -> String: return "%s %s%s" % [str(u["type"]), str(u["mode"]), (" (" + str(u.get("idle", "")) + ")") if str(u.get("idle", "")) != "" else ""]))])
	_check(worked.size() >= 1, "%s: the robots clean this base's hexes (%d worked in %.0f s)" % [nm, worked.size(), watch_s])
	_check(cashed[0] > 0.0, "%s: their bales are sold at this base (%.0f cubes)" % [nm, cashed[0]])
	_check(inside == 0, "%s: no robot stands inside a yard machine (%d looks)" % [nm, inside])
	_check(idle_all * 2 < ticks, "%s: the crew is at work most of the time (all idle in %d of %d looks)" % [nm, idle_all, ticks])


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
