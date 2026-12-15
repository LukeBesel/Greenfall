extends GutTest
## F062: personal upgrades before the Wend bridge. Report: docs/fable/F062.md.

const Gates := preload("res://systems/fable/f062/upgrade_gates.gd")
const Search := preload("res://systems/fable/f062/repurchase_search.gd")

var _keep: Dictionary


func before_each() -> void:
	_keep = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_keep)


func test_print_tables() -> void:
	gut.p("first level, everything it needs on a fresh save:")
	for row: Dictionary in Gates.before_bridge(1e9, 1e9):
		gut.p("  %-18s %-9s %7.0f cubes %4.0f parts  base %d  research %s  via %s" % [row.id, Gates.axis(row.id), row.cubes, row.parts,
			row.base_level, str(row.research), str(row.steps)])
	for id: String in ["scoop_speed", "multi_lock", "compartment_size", "carry_stack", "detector_range", "tread_speed", "scoop_width", "laser_reach", "compactor_pressure"]:
		var line := "  %-18s" % id
		for r: Dictionary in Gates.ladder(id, 5):
			line += "  L%d %.0fc %+.0f%% (%.1f c/%%)" % [r.level, r.cost, r.gain_pct, r.cubes_per_pct]
		gut.p(line)
	for r: Dictionary in Gates.juno_rows():
		gut.p("  juno %-6s tier %d  %5.0f cubes %3.0f parts  %s  needs %s" % [r.id, r.tier, r.cubes, r.parts, str(r.values), str(r.needs)])
	gut.p("bridge: %s" % str(Gates.bridge_cost()))
	pass_test("tables printed")


## Fresh-save prices: what a first level really takes, not only the row's own price.
func test_entry_costs_follow_the_live_tables() -> void:
	assert_eq(Gates.entry("scoop_speed").cubes, 45.0)
	assert_eq(Gates.entry("carry_stack").cubes, 88.0, "the 8-cube row needs the 80-cube Baler")
	var hover := Gates.entry("hover_jets")
	assert_eq(hover.cubes, 3060.0, "1,500 for the jets, 60 for Tread Speed, 1,500 for base level 2")
	assert_eq(hover.parts, 80.0)
	var magnet := Gates.entry("magnet_arm")
	assert_eq(magnet.base_level, 2)
	assert_eq(magnet.parts, 80.0)
	var auto := Gates.entry("auto_compactor")
	assert_gt(auto.cubes, 15000.0, "Auto Bale sits behind six research projects and the desk")
	assert_true("auto_baler" in (auto.research as Array))
	# A level already owned is never counted again.
	assert_eq(Gates.entry("carry_stack", 1, {"baler": 1}).cubes, 8.0)
	assert_eq(Gates.entry("magnet_arm", 1, {"lift_strength": 2, "scoop_width": 3}).cubes, 750.0 + 1500.0)


## Three gated rows cost more Parts than the bridge itself, so they cannot be "before the bridge"
## purchases for a player who is short of the bridge's 25 Parts.
func test_what_fits_before_the_bridge() -> void:
	var bridge := float(Gates.bridge_cost().get("parts", 0.0))
	assert_eq(bridge, 25.0)
	var fits := {}
	# 2,150 cubes: what a first-driver player holds 20 minutes after the second Scoopie (F013).
	for row: Dictionary in Gates.before_bridge(2150.0, 65.0):
		fits[row.id] = row.fits
	for id: String in ["scoop_speed", "multi_lock", "compartment_size", "carry_stack", "compactor_pressure", "lift_strength",
			"scoop_width", "tread_speed", "detector_range", "laser_reach", "signal_finder", "baler"]:
		assert_true(fits[id], id + " can be reached before the bridge")
	for id: String in ["hover_jets", "magnet_arm", "auto_compactor"]:
		assert_false(fits[id], id + " cannot")
	# Juno's wider scan (ring 1) costs 12 Parts, half a bridge; ring 2 costs 57 in all.
	assert_eq(Gates.juno_entry("scan", 2).parts, 12.0)
	assert_eq(Gates.juno_entry("scan", 3).parts, 57.0)
	assert_eq(Gates.juno_entry("magnet", 1).parts, 80.0)


## The search for a forced repurchase. Fresh saves and old (pre slow-start) saves.
func test_no_purchase_order_makes_an_early_buyer_pay_twice() -> void:
	var s: RefCounted = Search.new()
	var total := 0
	var faults: Array = []
	for sd: int in 300:
		var r: Dictionary = s.run(6200 + sd, 250, sd % 3 == 0)
		total += 250 if int(r.index) < 0 else int(r.index) + 1
		if int(r.index) >= 0 and faults.size() < 5:
			faults.append("seed %d op %d (%s): %s" % [6200 + sd, int(r.index), r.op, r.fault])
	gut.p("%d steps over 300 walks, %d upgrade goals watched, paths: %s" % [total, (s.steps as Array).size(), str(s.seen)])
	for f: String in faults:
		gut.p("  " + f)
	assert_eq(faults.size(), 0, "no walk breaks R1-R6")
	assert_gt((s.steps as Array).size(), 1, "the goal chain's upgrade steps were found")
	for op: String in ["buy", "juno", "save_load", "other_yard", "home_yard", "research", "find_juno"]:
		assert_gt(int(s.seen.get(op, 0)), 100, "really exercised: " + op)
	s.free_nodes()


## The checklist's "Buy a workbench upgrade" must not ask an early buyer for another one.
func test_checklist_credits_an_upgrade_bought_early() -> void:
	for early: String in ["compartment_size", "scoop_speed", "lift_strength", "glim_scan"]:
		GameState.new_game()
		GameState.add_currency("cubes", BigNum.from_float(500.0))
		if early == "glim_scan":
			Glim.set_found(true)
			assert_true(Glim.buy("scan"))
		else:
			assert_eq(Economy.buy_upgrade(early, 1), 1)
		GameState.flags["tutorial_step"] = 3
		var t := Tutorial.new()
		t.world = self  # any node: the step only reads GameState
		add_child_autofree(t)
		assert_eq(t.step_id(), "upgrade")
		t._process(0.1)
		assert_true(t.done(), "bought %s before the step: the step is already done" % early)


## Selling order: a player who buys the rows the bench shows first is never locked out of a
## cheaper prerequisite later (each gate only ever asks for more of what is already owned).
func test_gates_only_ask_for_levels_of_cheaper_rows() -> void:
	for id: String in Gates.personal_ids():
		var req: Dictionary = Economy.upgrade_defs[id].get("requires", {})
		for rid: String in req:
			assert_lte(int(req[rid]), Economy.upgrade_max(rid), "%s needs %s %d, which exists" % [id, rid, int(req[rid])])
			assert_false((Economy.upgrade_defs[rid].get("requires", {}) as Dictionary).has(id), "%s and %s do not need each other" % [id, rid])


## The search has to be able to fail: two planted faults must be caught.
func test_search_catches_planted_faults() -> void:
	var s: RefCounted = Search.new()
	s.tamper = func(op: String) -> void:
		if op == "save_load":
			for id: String in GameState.upgrades:
				if GameState.level_of(id) > 0:
					GameState.upgrades[id] = GameState.level_of(id) - 1  # a load that forgets a level
					return
	var r: Dictionary = s.run(6200, 250)
	assert_string_starts_with(str(r.fault), "R1 ")
	s.tamper = func(op: String) -> void:
		if op == "other_yard":
			GameState.spend("cubes", BigNum.from_float(5.0))  # a fee on arrival
	r = s.run(6201, 250)
	assert_string_starts_with(str(r.fault), "R4 money moved")
	s.free_nodes()


## An old save near the top of a row goes past the row's maximum in the migration grant.
## Not a repurchase (nothing is charged), recorded so the number is known.
func test_old_save_grant_can_pass_the_maximum() -> void:
	GameState.upgrades["scoop_speed"] = 12
	var d: Dictionary = GameState.to_dict()
	d["version"] = 2
	GameState.from_dict(SaveManager.migrate(JSON.parse_string(JSON.stringify(d))))
	gut.p("scoop_speed after the old-save grant: %d of %d, maxed %s, buy returns %d" % [GameState.level_of("scoop_speed"),
		Economy.upgrade_max("scoop_speed"), str(Economy.is_maxed("scoop_speed")), Economy.buy_upgrade("scoop_speed", 1)])
	assert_gte(GameState.level_of("scoop_speed"), 12, "nothing the player had is taken away")
	assert_true(Economy.is_maxed("scoop_speed"), "and the row reads as finished, so nothing more is sold")


## Hover Jets and the Wend. On the real Bellford survey: is the river a full wall for a Lumi
## who cannot float, and how far is the way round if it is not?
func test_the_river_without_the_bridge() -> void:
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var p := PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	p.generate()
	var home: int = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	var east := -1
	var core := BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo))
	var best := INF
	for c: int in grid.cell_count():
		if p.state[c] != 5 and core.angle_to(grid.centers[c]) < best:
			best = core.angle_to(grid.centers[c])
			east = c
	var direct := grid.distance_m(home, east)
	# Shortest way over dry cells only (what a Lumi without Hover Jets can walk).
	var from := {home: -1}
	var queue: Array[int] = [home]
	var head := 0
	while head < queue.size() and not from.has(east):
		var c := queue[head]
		head += 1
		for n: int in grid.neighbors(c):
			if p.state[n] != 5 and not from.has(n):
				from[n] = c
				queue.append(n)
	assert_true(from.has(east), "a dry way round the river exists on the survey")
	var metres := 0.0
	var hops := 0
	var at := east
	while from.has(at) and int(from[at]) >= 0:
		metres += grid.distance_m(at, int(from[at]))
		at = int(from[at])
		hops += 1
	var walk_min := metres / Economy.base_stat("move_speed") / 60.0
	gut.p("east-bank town centre: %.0f m in a straight line; dry way round the river: %d hexes, %.0f m, %.1f min at Lumi's base speed" % [
		direct, hops, metres, walk_min])
	assert_gt(metres, direct * 4.0, "the way round is far longer than the bridge")
