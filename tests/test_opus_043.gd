extends GutTest
## [O043] Broken bridge, goal changes on both banks, the repair. Real Bellford ground.
## 1. A seeded goal script while the bridge is down and after the repair: no robot changes bank
##    while it is down, none holds an east job, none crosses without the deck, all work finishes.
## 2. The stale waypoint clock: after the far ramp a visible robot drops its first ordinary
##    waypoint in the same tick and drives straight for the next one (base), unless the clock
##    is reset for each new goal (systems/opus/o043/o043_crew.gd). In a copy with the proposed
##    diff applied the base test fails by design (the drop is gone).

const Fuzz := preload("res://tools/opus/o043/bridge_fuzz.gd")
const Fixture := preload("res://tools/opus/o043/bank_fixture.gd")

const GOALS := {"paint_w": 3.0, "paint_e": 3.0, "one_w": 1.5, "one_e": 1.5, "erase": 1.5, "erase_all": 0.5, "count": 1.0, "shares": 1.0,
	"hire": 1.0, "lumi": 1.0, "reload": 1.5}


func test_goal_changes_on_both_banks_never_cross_and_finish() -> void:
	for s: int in [3, 7]:
		var f := Fuzz.new()
		f.build(self, s, 3, 1, 1, false)
		f.plan(14, 260.0, 400.0, GOALS)
		f.run(6000.0)
		var r := f.row()
		assert_eq(int(r["cross_broken"]), 0, "seed %d: no robot changes bank while the bridge is down %s" % [s, str(f.crossings_broken)])
		assert_eq(int(r["cross_wet"]), 0, "seed %d: every crossing after the repair uses the deck %s" % [s, str(f.crossings_wet)])
		assert_gt(int(r["cross_deck"]), 0, "seed %d: the crew does cross once the bridge is repaired" % s)
		assert_eq(int(r["east_jobs"]), 0, "seed %d: no east job is held while the bridge is down" % s)
		assert_eq(float(r["nopath_after"]), 0.0, "seed %d: nobody waits on 'no path' after the repair" % s)
		assert_false(bool(r["stalled"]), "seed %d: no permanent idle %s" % [s, str(f.notes)])
		assert_eq(int(r["left"]), 0, "seed %d: both banks finished" % s)
		f.finish(self)


## One visible cleaner, the bridge repaired, one dirty tile on the east bank whose route leaves
## the far ramp with at least two more waypoints. Returns the waypoints after the deck that the
## body was given as a goal, and whether it came within the crew's pass distance of each.
func _drive_over(kind: GDScript) -> Dictionary:
	var flags := GameState.flags
	GameState.flags = {Bellford.FLAG_FIXED: true}
	var fx := Fixture.new()
	fx.build(self)
	fx.town.bridge.set_fixed(true, false)
	var crew: SphereCrew = fx.crew(self, kind)
	var yard := Fuzz.Yard.new()
	add_child(yard)
	yard.add_child(yard._cubes_root)
	crew.visuals = true
	crew.world = yard
	crew.add_cube_fn = Callable(yard, "add_cube")
	crew.set_process(false)
	var lumi := Node3D.new()
	yard.add_child(lumi)
	lumi.global_position = crew.surface.ground(crew.grid.centers[crew.crossing.west_end])
	crew.focus = lumi
	# A tile far enough along the east bank that the route leaves the far ramp with several
	# waypoints (more than pull_path's ten-cell look-ahead).
	var job := -1
	for c: int in fx.bank_cells(true):
		if crew.route(crew.crossing.east_end, c).size() >= 14:
			job = c
			break
	for c: int in crew.grid.cells_around(fx.home, 40):
		if c != job:
			crew.cells.set_junk(c, 0.0)
	crew.cells.set_junk(job, 0.6)
	var u := crew.spawn("scoopie", 1, fx.home, fx.home, "", "clean")
	var seen: Array = []  # [goal, closest m]
	var planned: Array = []  # the ordinary waypoints after the lane, as the body holds them on the deck
	var after_deck := false
	var wet := 0.0
	var t := 0.0
	while t < 900.0 and crew.cells.is_dirty(job):
		for x: Dictionary in crew.units:
			if x["bot"] != null:
				(x["bot"] as SphereBot).set_process(false)
				(x["bot"] as SphereBot).step(1.0 / 20.0)
		crew.tick(1.0 / 20.0)
		t += 1.0 / 20.0
		var b: SphereBot = u["bot"]
		if b == null:
			continue
		if crew.crossing.on_deck(b.dir) and crew.crossing.ramps.has(b.goal):
			# Still in the lane: what it holds now is the route after the far ramp.
			after_deck = true
			seen.clear()
			planned = b.path.filter(func(p: Vector3) -> bool: return not crew.crossing.ramps.has(p))
			continue
		var cell := crew.grid.cell_at(b.dir)
		if after_deck and crew.cells.state[cell] == 5:
			wet += 1.0 / 20.0
		if after_deck and b.has_goal() and not crew.crossing.ramps.has(b.goal):
			if seen.is_empty() or seen[-1][0] != b.goal:
				seen.append([b.goal, INF])
			seen[-1][1] = minf(float(seen[-1][1]), b.dir.angle_to(b.goal) * crew.surface.radius)
	var out := {"planned": planned, "seen": seen, "wet": wet, "done": not crew.cells.is_dirty(job), "crossed": after_deck}
	crew.free()
	yard.free()
	fx.free_all()
	GameState.flags = flags
	return out


## Planned waypoints after the deck that the body never drove toward, or left far from it.
func _skipped(r: Dictionary) -> int:
	var n := 0
	for p: Vector3 in r["planned"]:
		var got := false
		for g: Array in r["seen"]:
			if g[0] == p and float(g[1]) <= SphereCrew.PASS_M + 0.5:
				got = true
		if not got:
			n += 1
	return n


func test_base_drops_the_first_waypoint_after_the_far_ramp() -> void:
	var r := _drive_over(SphereCrew)
	assert_true(bool(r["crossed"]) and bool(r["done"]), "the cleaner crossed and finished the tile")
	assert_gt((r["planned"] as Array).size(), 1, "the route leaves the far ramp with more than one waypoint")
	assert_gt(_skipped(r), 0, "base: a waypoint after the deck is dropped unvisited %s / %s" % [str(r["planned"]), str(r["seen"])])


func test_reset_clock_keeps_every_waypoint_after_the_far_ramp() -> void:
	var r := _drive_over(O043Crew)
	assert_true(bool(r["crossed"]) and bool(r["done"]), "the cleaner crossed and finished the tile")
	assert_gt((r["planned"] as Array).size(), 1, "the route leaves the far ramp with more than one waypoint")
	assert_eq(_skipped(r), 0, "fixed: every waypoint after the deck is reached %s / %s" % [str(r["planned"]), str(r["seen"])])
	assert_lt(float(r["wet"]), 1.0, "fixed: no long run over water (%.1f s)" % float(r["wet"]))
