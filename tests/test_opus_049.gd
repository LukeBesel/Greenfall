extends GutTest
## [O049] Stuck-in-sand/mud rescue (SphereCrew._check_rescue) as it stands on 6762a034: every way a
## call can end gives the robot back without a chore, and only reaching it pays the stat. The last
## test runs the bounded Bellford simulation (tools/opus/o049/rescue_probe.gd) for two crew hours.

const Probe := preload("res://tools/opus/o049/rescue_probe.gd")

var _g: SphereGrid
var _t: SphereTerrain
var _flags: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func _world() -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi}


## A cleaner working a sand cell 30-50 m from Lumi, a second cleaner at the base, the call made.
func _called(w: Dictionary, names: int = 1) -> Array:
	var crew: SphereCrew = w.crew
	var c := -1
	for candidate: int in _g.cells_around(100, 6):
		if _g.distance_m(100, candidate) > 30 and _g.distance_m(100, candidate) < 50:
			c = candidate
			break
	(w.cells as SphereCells).state[_g.neighbors(c)[0]] = 5
	var out: Array = []
	for i: int in names:
		var u: Dictionary = crew.spawn("scoopie", 0, c, 100)
		u.mode = "work"
		u.job = c
		out.append(u)
	crew.spawn("scoopie", 0, 100, 100)
	crew._t = 600
	crew._check_rescue()
	return [c, out]


func _toasts() -> Array:
	var list: Array = []
	EventBus.toast.connect(func(text: String, _k: String = "") -> void: list.append(text))
	return list


func test_ignored_call_ends_at_240_s_and_the_robot_works_again() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _called(w)
	var u: Dictionary = r[1][0]
	assert_true(is_same(crew.rescue, u), "the call is made")
	assert_eq(int(u.job), -1, "its tile is let go, not held")
	assert_false(crew._claimed.has(int(r[0])))
	var rescued := float(GameState.stats.get("robots_rescued", 0))
	crew._t += 239
	crew._check_rescue()
	assert_true(is_same(crew.rescue, u), "still waiting before 240 s")
	crew._t += 2
	crew._check_rescue()
	assert_true(crew.rescue.is_empty(), "nobody came: the call ends by itself")
	assert_eq(float(GameState.stats.get("robots_rescued", 0)), rescued, "no credit without Lumi")
	assert_almost_eq(crew.rescue_due, crew._t + 1200.0, 0.01, "the next call waits 20 minutes")
	for i: int in 20:
		crew.tick(0.5)
	assert_true(int(u.job) >= 0 or str(u.mode) == "go", "back to work within seconds")


func test_lumi_leaving_ends_the_call_at_once_without_credit_or_message() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _called(w)
	var u: Dictionary = r[1][0]
	var toasts := _toasts()
	var rescued := float(GameState.stats.get("robots_rescued", 0))
	(w.lumi as Node3D).global_position = (w.surface as SphereSurface).ground(_g.centers[_g.cells_around(100, 14)[-1]])
	assert_gt(crew._focus_dist(crew.unit_dir(u)), 180.0)
	crew._t += 1
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	assert_eq(float(GameState.stats.get("robots_rescued", 0)), rescued)
	assert_eq(toasts.size(), 0, "base: the call just stops, nothing tells the player")


func test_sold_robot_or_short_crew_ends_the_call_quietly() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _called(w)
	var u: Dictionary = r[1][0]
	crew.units.erase(u)
	crew._t += 1
	crew._check_rescue()
	assert_true(crew.rescue.is_empty(), "a robot that is gone cannot keep the call open")
	var w2 := _world()
	var crew2: SphereCrew = w2.crew
	_called(w2)
	assert_false(crew2.rescue.is_empty())
	for other: Dictionary in crew2.units.duplicate():
		if not is_same(other, crew2.rescue):
			crew2.units.erase(other)
	crew2._t += 1
	crew2._check_rescue()
	assert_true(crew2.rescue.is_empty(), "a lone cleaner is never kept waiting")


func test_orders_skip_the_stuck_robot_and_the_first_in_roster_is_always_the_one_called() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _called(w, 2)
	var first: Dictionary = r[1][0]
	assert_true(is_same(crew.rescue, first), "roster order: the earliest hire on a shore job")
	var other := int(_g.neighbors(100)[0])
	crew.order(first, other)
	assert_eq(int(first.job), -1, "an order cannot pull it out of the mud")
	crew._t += 241
	crew._check_rescue()
	var second: Dictionary = r[1][1]
	for u: Dictionary in r[1]:
		u.mode = "work"
		u.job = int(r[0])
	crew._t += 1201
	crew._check_rescue()
	assert_true(is_same(crew.rescue, first), "the same robot again while it stands on a shore job")
	assert_false(is_same(crew.rescue, second))


func test_bounded_bellford_run_every_call_ends_and_nothing_is_left_claimed() -> void:
	for pol: String in ["help", "ignore"]:
		var p := Probe.new()
		p.build(self, 2, pol)
		p.run(7200.0)
		var row := p.row()
		assert_gt(int(row.calls), 0, "%s: shore work near Lumi raises a call" % pol)
		assert_eq(int(row.orphans), 0, "%s: no claim without an owner" % pol)
		assert_lt(float(row.worst_resume), 30.0, "%s: freed robots go back to work" % pol)
		for k: Dictionary in p.calls:
			assert_true(str(k.end) in ["freed", "expired"], "%s: %s" % [pol, JSON.stringify(k)])
			assert_lte(float(k.dur), 240.0)
		if pol == "help":
			assert_eq(int((row.ends as Dictionary).get("freed", 0)), int(row.calls), "she reaches every call she walks to")
		p.finish()
