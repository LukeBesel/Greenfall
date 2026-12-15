extends GutTest
## [F091] The curiosity planner in steps (systems/fable/f091/spot_plan.gd) against the game's own
## one-call planner (EasterEggs.plan_spots_cells) on a real globe field with building footprints
## (fixture as tests/test_target_reach.gd). The plan must not depend on where the steps fall.
## docs/fable/F091.md.

const SpotPlan := preload("res://systems/fable/f091/spot_plan.gd")

var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _field: SphereField
var _ko: YardKeepOut
var _frame: Node3D
var _region: PackedInt32Array
var _defs: Dictionary = {}
var _ids: Array[String] = []
var _avoid: Array[Vector3] = [Vector3.ZERO, Vector3(12, 0, 4), Vector3(-9, 0, 15)]


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)
	_cells = SphereCells.new(_grid.cell_count())
	_field = SphereField.new(_grid, _terrain, _cells, 4471)
	_ko = YardKeepOut.new()
	_ko.radius = _terrain.R
	_field.keep_out = _ko.blocks
	var t: TargetReach = TargetReach.for_field(_field)
	var dir: Vector3 = Vector3(0.3, 0.8, 0.2).normalized()
	for k: int in 200:
		var d: Vector3 = (dir + Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)) * 0.01 * k).normalized()
		if t.why(d) == "" and t.reach(d) == "":
			dir = d
			break
	var fr := Transform3D(SphereGrid.frame(dir), _terrain.ground(dir))
	var lots: Array = []
	for ix: int in range(-3, 4):
		for iz: int in range(-3, 4):
			lots.append([fr, Rect2(ix * 22.0 - 7.0, iz * 17.0 - 4.5, 14.0, 9.0)])
	_ko.add_world("town", lots)
	_frame = Node3D.new()
	add_child(_frame)
	_frame.global_transform = fr
	_region = _grid.cells_within(dir, 140.0)
	# Curiosities of every shape the data has: single, in parts, with a final piece, kept far out.
	_defs = {
		"duck": {}, "gnomes": {"parts": 5}, "tapes": {"parts": 3, "final": "deck"},
		"far": {"min_spawn_dist": 60.0}, "sign": {"parts": 2, "min_spawn_dist": 30.0},
		"cans": {"parts": 8}, "lamp": {"final": "bulb"},
	}
	_ids = ["duck", "gnomes", "tapes", "far", "sign", "cans", "lamp"]


func after_all() -> void:
	_frame.free()


func _text(plan: Array[Dictionary]) -> String:
	var rows: PackedStringArray = []
	for p: Dictionary in plan:
		rows.append("%s/%d/%s/%d/%s/%s" % [p["id"], int(p["part"]), str(p["final"]), int(p["hex"]), var_to_str(p["pos"]), var_to_str(float(p["yaw"]))])
	return "\n".join(rows)


func _game(seed_v: int, cells: PackedInt32Array = _region) -> String:
	return _text(EasterEggs.plan_spots_cells(_frame, _field, cells, _ids, _defs, _avoid, seed_v))


func _stepped(seed_v: int, budget: Callable, cells: PackedInt32Array = _region) -> SpotPlan:
	var sp := SpotPlan.new()
	sp.start(_frame, _field, cells, _ids, _defs, _avoid, seed_v)
	var guard: int = 0
	while not sp.step(int(budget.call())) and guard < 100000:
		guard += 1
	return sp


func test_fixture_gives_the_planner_real_work() -> void:
	var plan: Array[Dictionary] = EasterEggs.plan_spots_cells(_frame, _field, _region, _ids, _defs, _avoid, 7)
	assert_gt(_region.size(), 200, "a region of hundreds of cells")
	assert_gt(plan.size(), 15, "most of the 23 spots found a place")
	var sp: SpotPlan = _stepped(7, func() -> int: return 0)
	assert_gt(sp.attempts, plan.size(), "some attempts were turned down (buildings, spacing, reach)")
	gut.p("[f091] region %d cells, %d spots, %d attempts" % [_region.size(), plan.size(), sp.attempts])


func test_one_go_equals_the_game_planner() -> void:
	var bad: int = 0
	for s: int in 12:
		var sp: SpotPlan = _stepped(1000 + s * 77, func() -> int: return 0)
		if _text(sp.out) != _game(1000 + s * 77):
			bad += 1
		assert_eq(sp.steps, 1, "budget 0 is one step")
	assert_eq(bad, 0, "12 seeds, entry for entry (id, part, final, hex, position, yaw)")


func test_a_stop_after_every_attempt_changes_nothing() -> void:
	var bad: int = 0
	var stops: int = 0
	for s: int in 12:
		var sp: SpotPlan = _stepped(1000 + s * 77, func() -> int: return 1)
		stops += sp.steps
		if _text(sp.out) != _game(1000 + s * 77):
			bad += 1
	assert_eq(bad, 0, "12 seeds, stopped after every attempt")
	assert_gt(stops, 12 * 20, "and it did stop: %d steps" % stops)


func test_random_stop_points_change_nothing() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 91
	var bad: int = 0
	for s: int in 20:
		var sp: SpotPlan = _stepped(5 + s * 131, func() -> int: return [1, 300, 1500, 4000, 20000][r.randi() % 5])
		if _text(sp.out) != _game(5 + s * 131):
			bad += 1
	assert_eq(bad, 0, "20 seeds with budgets drawn from 0.001 to 20 ms per step")


func test_two_plans_in_turns_do_not_disturb_each_other() -> void:
	var a := SpotPlan.new()
	var b := SpotPlan.new()
	a.start(_frame, _field, _region, _ids, _defs, _avoid, 31)
	b.start(_frame, _field, _region, _ids, _defs, _avoid, 32)
	var guard: int = 0
	while (not a.done or not b.done) and guard < 100000:
		a.step(1)
		b.step(1)
		guard += 1
	assert_eq(_text(a.out), _game(31))
	assert_eq(_text(b.out), _game(32))


func test_wreck_landmarks_are_kept_clear_the_same_way() -> void:
	var free: Array[Dictionary] = EasterEggs.plan_spots_cells(_frame, _field, _region, _ids, _defs, _avoid, 7)
	var saved: Array[Dictionary] = _field.landmarks.duplicate()
	for i: int in mini(6, free.size()):  # wrecks right where curiosities would have gone
		_field.landmarks.append({"id": "wreck", "pos": _frame.to_global(free[i]["pos"])})
	var with_lm: String = _game(7)
	var sp: SpotPlan = _stepped(7, func() -> int: return 1)
	_field.landmarks = saved
	assert_ne(with_lm, _text(free), "the wrecks moved the plan")
	assert_eq(_text(sp.out), with_lm, "and the stepped plan moved with it")


func test_no_land_no_plan_and_a_planner_can_start_again() -> void:
	var sp := SpotPlan.new()
	sp.start(_frame, _field, PackedInt32Array(), _ids, _defs, _avoid, 7)
	assert_true(sp.done)
	assert_true(sp.step(1))
	assert_eq(sp.out.size(), 0)
	assert_eq(_game(7, PackedInt32Array()), "")
	sp.start(_frame, _field, _region, _ids, _defs, _avoid, 7)
	sp.step(1)  # left half way
	sp.start(_frame, _field, _region, _ids, _defs, _avoid, 8)
	while not sp.step(2000):
		pass
	assert_eq(_text(sp.out), _game(8), "a restart forgets the half-made plan")


func test_a_step_overruns_its_budget_by_one_attempt_at_most() -> void:
	var sp := SpotPlan.new()
	sp.start(_frame, _field, _region, _ids, _defs, _avoid, 7)
	var worst: int = 0
	while true:
		var t: int = Time.get_ticks_usec()
		var fin: bool = sp.step(2000)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		if fin:
			break
	gut.p("[f091] 2 ms budget: %d steps, longest step %.1f ms, longest attempt %.1f ms" % [sp.steps, worst / 1000.0, sp.longest_us / 1000.0])
	assert_lt(worst, 2000 + sp.longest_us + 1500, "budget plus one attempt (and 1.5 ms of slack for a busy box)")
	assert_gt(sp.steps, 3)


## A patch too small for what is asked of it: parts run out of attempts (all 120, the looser
## spacing after 70 included) and are left out, in the game's planner and here alike.
func test_a_crowded_patch_gives_up_on_the_same_parts() -> void:
	var small: PackedInt32Array = _grid.cells_within(_frame.global_position.normalized(), 38.0)
	var ids: Array[String] = ["crowd", "duck"]
	var defs: Dictionary = {"crowd": {"parts": 40, "final": "last"}, "duck": {}}
	var bad: int = 0
	var left_out: int = 0
	var most: int = 0
	for s: int in 6:
		var want: Array[Dictionary] = EasterEggs.plan_spots_cells(_frame, _field, small, ids, defs, _avoid, 400 + s)
		left_out += 42 - want.size()
		var sp := SpotPlan.new()
		sp.start(_frame, _field, small, ids, defs, _avoid, 400 + s)
		while not sp.step(1 if s % 2 == 0 else 700):
			pass
		most = maxi(most, sp.attempts)
		if _text(sp.out) != _text(want):
			bad += 1
	gut.p("[f091] crowded patch: %d cells, %d parts left out over 6 seeds, up to %d attempts" % [small.size(), left_out, most])
	assert_gt(left_out, 0, "some parts found no room")
	assert_gt(most, 240, "so whole runs of 120 attempts were used up")
	assert_eq(bad, 0, "6 seeds: the same parts placed and left out")
