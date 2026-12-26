extends GutTest
## A painted cleaning order that touches trash no robot can reach (an island, a closed bridge)
## finishes once the reachable part is clean. The rest keeps its paint, asks nobody to come, and
## is work again when a way opens.

const HUB := 100

var _g: SphereGrid
var _finished: Array[int] = []


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)


## All dirty ground with a ring of water `out` rings from the base round one or two dirty hexes.
## Returns {crew, shore (4 hexes), water (the painted one), island}.
func _pond(out: int, two: bool = true) -> Dictionary:
	seed(178)
	_finished.clear()
	var cells := SphereCells.new(_g.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, SphereSurface.new(_g.radius_m))
	crew.rings = 14
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: _finished.append(n))
	var ring := _g.cells_around(HUB, out)
	var island: Array[int] = [ring[-1]]
	if two:
		island.append(_g.neighbors(island[0])[0])
	var water: Array[int] = []
	for c: int in island:
		for nb: int in _g.neighbors(c):
			if nb not in island and nb not in water:
				water.append(nb)
	for w: int in water:
		cells.set_junk(w, 0.0)
		cells.set_state(w, 5)
	var ford := water[0]
	for w: int in water:
		if island[0] in _g.neighbors(w):
			ford = w
			break
	var shore: Array[int] = []
	var k := 0
	var from: Array[int] = [ford]
	while shore.size() < 4:
		for nb: int in _g.neighbors(from[k]):
			if nb not in water and nb not in island and nb not in shore and shore.size() < 4:
				shore.append(nb)
				from.append(nb)
		k += 1
	return {"crew": crew, "shore": shore, "water": ford, "island": island}


func _paint(crew: SphereCrew, list: Array) -> void:
	for c: int in list:
		crew.set_zone_cell("clean", c, true)


func _run(crew: SphereCrew, seconds: float) -> void:
	for k: int in int(seconds / 0.25):
		crew.tick(0.25)


func _paint_left(crew: SphereCrew) -> Array:
	return (crew.zones.get("clean", {}) as Dictionary).keys()


func _stroke(p: Dictionary) -> Array:
	return p.shore + [p.water] + p.island


func test_an_order_that_touches_an_island_finishes_and_leaves_only_the_island_painted() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	_paint(crew, _stroke(p))
	for k: int in 2:
		crew.spawn("scoopie", 0, p.shore[k], HUB)
	_run(crew, 900.0)
	for c: int in p.shore:
		assert_false(crew.cells.is_dirty(c), "the shore is clean")
	assert_eq(_finished, [5] as Array[int], "one finished cue, for the four shore hexes and the water one")
	var left := _paint_left(crew)
	left.sort()
	var want: Array = p.island.duplicate()
	want.sort()
	assert_eq(left, want, "only the island keeps its paint")
	assert_false(crew._open_paint(crew.zone_for("clean", HUB)), "and nobody is asked to go there")
	for u: Dictionary in crew.units:
		assert_false(crew.is_called(u), "a waiting island calls no robot off its work")


func test_the_island_is_work_again_when_a_way_opens() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	_paint(crew, _stroke(p))
	crew.spawn("scoopie", 0, p.shore[0], HUB)
	_run(crew, 900.0)
	assert_eq(_paint_left(crew).size(), 2)
	crew.cells.set_state(p.water, 1)
	crew._forget_roads(HUB)
	assert_true(crew._open_paint(crew.zone_for("clean", HUB)), "open again at once")
	_run(crew, 900.0)
	assert_eq(_paint_left(crew), [])
	assert_eq(_finished.size(), 2, "a second cue for the island")
	for c: int in p.island:
		assert_false(crew.cells.is_dirty(c))


func test_lumi_cleaning_the_island_clears_its_paint() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	_paint(crew, _stroke(p))
	crew.spawn("scoopie", 0, p.shore[0], HUB)
	_run(crew, 900.0)
	for c: int in p.island:
		crew.cells.set_junk(c, 0.0)
		crew.cells.set_state(c, 1)
	_run(crew, 3.0)
	assert_eq(_paint_left(crew), [])


## Past the yard's own radius a lone hex in a lake was handed out though no road led there.
func test_nobody_is_sent_to_a_lone_hex_in_a_lake_past_the_yard() -> void:
	var p := _pond(15, false)
	var crew: SphereCrew = p.crew
	_paint(crew, _stroke(p))
	crew.spawn("scoopie", 0, p.shore[0], HUB)
	var sent := 0
	for k: int in 3600:
		crew.tick(0.25)
		if str(crew.units[0]["idle"]) == "no path":
			sent += 1
	assert_eq(sent, 0, "no route was tried to a hex nobody can reach")
	assert_eq(_paint_left(crew), p.island)


func test_reachable_paint_is_never_dropped_and_a_save_keeps_the_waiting_paint() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	_paint(crew, _stroke(p))
	crew.spawn("scoopie", 0, p.shore[0], HUB)
	var lost := 0
	for k: int in 900:
		_run(crew, 1.0)
		for c: int in p.shore:
			if crew.cells.is_dirty(c) and c not in _paint_left(crew):
				lost += 1
	assert_eq(lost, 0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	var left := _paint_left(crew)
	assert_eq(left.size(), 2)
	_run(crew, 30.0)
	assert_eq(_paint_left(crew).size(), 2, "still waiting after Continue")
	crew.cells.set_state(p.water, 1)
	crew._forget_roads(HUB)
	_run(crew, 900.0)
	assert_eq(_paint_left(crew), [])
	assert_eq(_finished.size(), 2)


## The real case: one stroke over the Wend while its bridge is down.
func test_a_stroke_over_the_river_waits_for_the_bridge() -> void:
	seed(178)
	var yard := WendYard.new()
	yard.build(self)
	var crew := yard.crew(false)
	add_child(crew)
	_finished.clear()
	crew.area_finished.connect(func(n: int) -> void: _finished.append(n))
	# A straight painted line of hexes from the west bank to the east one.
	var g := crew.grid
	var a: int = crew.crossing.west_end
	var b: int = crew.crossing.east_end
	var line: Array[int] = [a]
	while line[-1] != b:
		var next := line[-1]
		for nb: int in g.neighbors(line[-1]):
			if g.distance_m(nb, b) < g.distance_m(next, b):
				next = nb
		line.append(next)
	for c: int in [a, b]:
		crew.cells.set_state(c, 0)
		crew.cells.set_junk(c, 1.0)
	_paint(crew, line)
	crew.spawn("scoopie", 0, a, yard.home)
	_run(crew, 600.0)
	assert_eq(_finished.size(), 1, "the west side finishes with the bridge down")
	assert_eq(_paint_left(crew), [b])
	yard.set_bridge(true)
	_run(crew, 900.0)
	assert_eq(_paint_left(crew), [], "the repaired bridge makes the rest work")
	assert_eq(_finished.size(), 2)
	remove_child(crew)
	crew.free()
	yard.free_all()


func test_continue_keeps_one_robots_dispatch_ahead_of_its_zone() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	var target: int = p.shore[0]
	_paint(crew, [p.shore[1]])
	crew.spawn("scoopie", 0, HUB, HUB)
	var chosen := crew.spawn("scoopie", 0, HUB, HUB)
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.grid = _g
	assert_true(is_same(cmd.order_nearest(target, chosen), chosen))
	crew.run_far(1.0, 0.5)
	var en_route := crew.unit_dir(chosen)
	assert_gt(en_route.distance_to(_g.centers[HUB]), 0.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	var same := crew.units[1]
	assert_eq(int(same.get("ordered", -1)), target)
	assert_eq(crew._claimed.get(target), same.name)
	assert_lt(crew.unit_dir(same).distance_to(en_route), 0.00001, "no jump to either end")
	assert_true(crew._has_goal(same))
	crew.tick(0.25)
	assert_eq(int(same.job), target, "a call to the painted zone waits for the direct order")
	assert_eq(_paint_left(crew), [p.shore[1]])
	assert_false(crew.to_dict()["robots"][0].has("ordered"), "an automatic assignment stays automatic")
	saved["robots"][1].erase("ordered")
	crew.from_dict(saved)
	assert_eq(int(crew.units[1].job), -1, "old saves leave dispatch to the next tick")
	assert_false(crew.is_claimed(target))


func test_continue_rechecks_work_routes_and_claims_before_dispatch() -> void:
	var p := _pond(5)
	var crew: SphereCrew = p.crew
	var target: int = p.shore[0]
	crew.order(crew.spawn("scoopie", 0, HUB, HUB), target)
	crew.spawn("scoopie", 0, HUB, HUB)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	saved["robots"][1]["ordered"] = target
	crew.from_dict(saved)
	assert_eq(int(crew.units[0].job), target)
	assert_eq(int(crew.units[1].job), -1, "only one cleaner can claim the same work")
	crew.cells.set_junk(target, 0.0)
	crew.cells.set_state(target, 1)
	for stale: Variant in [target, p.island[0], -1, _g.cell_count(), 0.5, "broken", null]:
		saved["robots"][1]["ordered"] = stale
		crew.from_dict(saved)
		assert_true(crew._claimed.is_empty(), "completed, unreachable or invalid work stays unclaimed")
		assert_eq(int(crew.units[1].job), -1)
