extends GutTest
## Robots that help and robots with manners (robots/sphere/scenes/helping_hand.gd, after_you.gd): only
## free robots leave their place, nobody at work is moved or held up, and all is put back at the end.

const Helping := preload("res://robots/sphere/scenes/helping_hand.gd")
const AfterYou := preload("res://robots/sphere/scenes/after_you.gd")
const DT: float = 0.05

var _grid: SphereGrid
var _reduced: bool
var _crew: SphereCrew
var _stage: CrewScenes
var _lumi: Node3D


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	seed(5)
	var sf := SphereSurface.new(_grid.radius_m)
	sf.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	sf.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	_lumi = Node3D.new()
	add_child_autofree(_lumi)
	_crew = SphereCrew.new()
	add_child_autofree(_crew)
	_crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, sf, SphereSwarm.new(sf))
	_crew.focus = _lumi
	_crew.hub_cell = 100
	_crew.depot_cell = 100
	_crew.set_process(false)
	_stage = _crew.get_node("Scenes")
	_stage.set_process(false)
	_stage._wait.fill(999.0)  # only what a test casts
	_lumi.global_position = _p(0.0, 14.0)


func after_each() -> void:
	Settings.reduced_motion = _reduced


## Metres right and forward of the middle of the yard.
func _dir(x: float, z: float) -> Vector3:
	var up: Vector3 = _grid.centers[100]
	var a := SphereMath.any_perpendicular(up)
	return (up + (a * z + a.cross(up) * x) / _crew.surface.radius).normalized()


func _p(x: float, z: float) -> Vector3:
	return _crew.surface.ground(_dir(x, z))


func _robot(type_id: String, x: float, z: float, mode: String = "idle") -> Dictionary:
	var u := _crew.spawn(type_id, 0, 100)
	if u.bot == null:
		_crew._promote(u)
	var b: SphereBot = u.bot
	b.set_process(false)
	(b.get_node("Life") as Node).set_process(false)
	b.dir = _dir(x, z)
	b.heading = SphereMath.any_perpendicular(b.dir)
	b._apply_transform(0.0)
	u["mode"] = mode
	u["idle"] = "zone clean" if mode == "idle" else ""
	if mode == "work":
		u["job"] = 100
		b.working = true
		b.speed = 0.3
		b.go_to_point(_p(x, z + 12.0))
	return u


## The swarm keeps its list of who is near for the frame it was made in.
func _clear_yard() -> void:
	for u: Dictionary in _crew.units:
		_crew.swarm.remove(u.bot)
		(u.bot as Node).free()
	_crew.units.clear()
	_crew._near_list.clear()
	await get_tree().process_frame


func _cast(kind: GDScript) -> CrewScene:
	var s: CrewScene = kind.new()
	s.stage = _stage
	s.who = s.cast(_crew.near_units(), _lumi.global_position)
	if s.who.is_empty():
		return null
	_stage.on.append(s)
	s.begin()
	return s


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / DT):
		for u: Dictionary in _crew.units:
			(u.bot as SphereBot).step(DT)
		_stage._process(DT)
		if each.is_valid():
			each.call()


func _visual(u: Dictionary) -> RobotVisual:
	return (u.bot as SphereBot).visual as RobotVisual


func _put_back(u: Dictionary) -> void:
	var rv := _visual(u)
	assert_eq((u.bot as SphereBot).look_turn, 0.0)
	assert_eq(rv.attend, Vector3.ZERO)
	assert_eq(rv.salute, 0.0)
	assert_eq(rv.heave, 0.0)
	assert_false(rv.act_work)
	assert_false(rv.heed)
	assert_false((u.bot.get_node("Badge") as BotBadge).up)


func test_only_a_free_robot_helps_and_only_one_at_work() -> void:
	var u := _robot("scoopie", 6.0, -1.0)
	var w := _robot("scoopie", 0.0, 0.0, "work")
	for change: Dictionary in [{"mode": "go"}, {"job": 3}, {"idle": ""}, {"carry": [1.0]}]:
		var was: Dictionary = u.duplicate()
		u.merge(change, true)
		assert_null(_cast(Helping), str(change))
		u.merge(was, true)
	_crew.rescue = u
	assert_null(_cast(Helping), "the stuck one waits for Lumi")
	_crew.rescue = {}
	w["mode"] = "go"
	assert_null(_cast(Helping), "nobody at work")
	w["mode"] = "work"
	var s := _cast(Helping)
	assert_not_null(s)
	assert_true(is_same(s.who[0], u))


func test_it_does_not_cross_in_front_of_the_worker() -> void:
	_robot("scoopie", 0.5, 7.0)
	_robot("scoopie", 0.0, 0.0, "work")
	assert_null(_cast(Helping))


func test_it_does_not_stand_in_a_heap() -> void:
	_robot("scoopie", 6.0, -1.0)
	_robot("scoopie", 0.0, 0.0, "work")
	var field := SphereField.new(_grid, SphereTerrain.new(_grid, 4471), _crew.cells)
	_crew.field = field
	var s: CrewScene = Helping.new()
	s.stage = _stage
	var spot := _p(2.7, 0.4)
	var cell := _grid.cell_at(_dir(2.7, 0.4))
	var ctr := _grid.centers[cell]
	var off := (spot.normalized() - ctr) * _grid.radius_m
	var f := SphereGrid.frame(ctr)
	field.hex_piles[cell] = [Vector4(off.dot(f.x), off.dot(f.z), 1.5, 1.2)]
	assert_true(s.in_heap(_dir(2.7, 0.4), cell, 1.0))
	assert_null(_cast(Helping))
	field.hex_piles[cell] = []
	assert_not_null(_cast(Helping))


func test_it_helps_beside_the_worker_goes_home_and_the_worker_never_feels_it() -> void:
	var w := _robot("scoopie", 0.0, 0.0, "work")
	var alone: Array[Vector3] = []
	_run(30.0, func() -> void: alone.append((w.bot as SphereBot).dir))
	await _clear_yard()
	w = _robot("scoopie", 0.0, 0.0, "work")
	var u := _robot("scoopie", 6.0, -1.0)
	var home := (u.bot as SphereBot).global_position
	assert_not_null(_cast(Helping))
	var with_help: Array[Vector3] = []
	var seen: Dictionary = {"dug": 0.0, "nearest": INF, "heed": false}
	_run(30.0, func() -> void:
		with_help.append((w.bot as SphereBot).dir)
		seen.dug += DT if _visual(u).act_work else 0.0
		seen.heed = seen.heed or _visual(w).heed
		seen.nearest = minf(seen.nearest, (u.bot as SphereBot).global_position.distance_to((w.bot as SphereBot).global_position)))
	assert_eq(with_help, alone, "the worker's way is the same to the last digit")
	assert_gt(float(seen.dug), 4.0, "it works along")
	assert_true(bool(seen.heed), "and is thanked")
	assert_between(float(seen.nearest), 2.0, 3.6)
	assert_eq(_stage.on.size(), 0, "it ends by itself")
	assert_lt((u.bot as SphereBot).global_position.distance_to(home), 1.0)
	assert_eq(float(u.hopper), 0.0)
	assert_eq(str(u.mode), "idle")
	_put_back(u)
	_put_back(w)


func test_a_haul_bug_lifts_with_its_fork() -> void:
	_robot("scoopie", 0.0, 0.0, "work")
	var u := _robot("haulbug", 6.0, -1.0)
	assert_not_null(_cast(Helping))
	var most: Array[float] = [0.0]
	_run(30.0, func() -> void:
		assert_false(_visual(u).act_work)
		most[0] = maxf(most[0], _visual(u)._arm_a))
	assert_between(most[0], 0.25, 0.36)
	assert_lt(_visual(u)._arm_a, 0.05, "down again")
	_put_back(u)


func test_work_takes_the_helper_at_once_and_it_keeps_its_new_way() -> void:
	var w := _robot("scoopie", 0.0, 0.0, "work")
	var u := _robot("scoopie", 6.0, -1.0)
	assert_not_null(_cast(Helping))
	var b: SphereBot = u.bot
	var badge: BotBadge = b.get_node("Badge")
	badge.set_state(CrewTalk.IDLE)
	assert_false(badge._glyph.visible, "no z over a robot that helps")
	_run(8.0)
	assert_true(_visual(u).act_work)
	var before := b.global_position
	u["mode"] = "go"
	u["job"] = 200
	b.go_to_point(_p(20.0, 0.0))
	var goal := b.goal
	_stage._process(DT)
	assert_eq(_stage.on.size(), 0)
	assert_almost_eq(_stage._wait[_stage._kinds.find(Helping)], CrewScenes.AGAIN_S, 0.1, "nothing seen yet: again soon")
	assert_eq(b.goal, goal)
	assert_eq(b.global_position, before, "no jump")
	assert_true(badge._glyph.visible)
	_put_back(u)
	_put_back(w)


func test_the_worker_finishing_is_no_accident() -> void:
	var w := _robot("scoopie", 0.0, 0.0, "work")
	var u := _robot("scoopie", 6.0, -1.0)
	var home := (u.bot as SphereBot).global_position
	assert_not_null(_cast(Helping))
	_run(8.0)
	w["mode"] = "go"
	_run(18.0)
	assert_eq(_stage.on.size(), 0)
	assert_lt((u.bot as SphereBot).global_position.distance_to(home), 1.0)
	_put_back(u)
	_put_back(w)


func test_reduced_motion_leaves_out_the_digging() -> void:
	Settings.reduced_motion = true
	_robot("scoopie", 0.0, 0.0, "work")
	var u := _robot("scoopie", 6.0, -1.0)
	assert_not_null(_cast(Helping))
	_run(30.0, func() -> void: assert_false(_visual(u).act_work))
	assert_eq(_stage.on.size(), 0)


func _load_comes(x: float) -> Dictionary:
	var h := _robot("haulbug", x, -16.0, "to_depot")
	h["carry"] = [1.0]
	(h.bot as SphereBot).go_to_point(_p(x, 12.0))
	return h


func test_a_free_robot_steps_aside_for_a_load_and_returns() -> void:
	_lumi.global_position = _p(9.0, 2.0)
	var u := _robot("scoopie", 0.4, 0.0)
	var home := (u.bot as SphereBot).global_position
	var h := _load_comes(0.0)
	var s := _cast(AfterYou)
	assert_not_null(s)
	assert_eq(s.act, 0)
	assert_true(is_same(s.who[0], u))
	var nearest: Array[float] = [INF]
	_run(26.0, func() -> void: nearest[0] = minf(nearest[0], (u.bot as SphereBot).global_position.distance_to((h.bot as SphereBot).global_position)))
	assert_gt(nearest[0], 1.8, "the load has room")
	assert_eq(_stage.on.size(), 0)
	assert_lt((u.bot as SphereBot).global_position.distance_to(home), 1.0)
	_put_back(u)
	_put_back(h)


func test_one_out_of_the_way_stays() -> void:
	_robot("scoopie", 5.0, 0.0)
	_load_comes(0.0)
	assert_null(_cast(AfterYou))


func test_two_that_meet_look_and_nod_and_drive_on_as_they_would() -> void:
	_lumi.global_position = _p(9.0, 2.0)
	var ways: Array = []
	for scene: bool in [false, true]:
		await _clear_yard()
		var h := _load_comes(0.0)
		var o := _robot("haulbug", 2.5, 4.0, "to_bale")
		(o.bot as SphereBot).heading *= -1.0
		(o.bot as SphereBot).go_to_point(_p(2.5, -20.0))
		(o.bot as SphereBot).moving_speed = 3.0
		(h.bot as SphereBot).moving_speed = 3.0
		var looked: Array[int] = [0]
		if scene:
			var s := _cast(AfterYou)
			assert_not_null(s)
			assert_eq(s.act, 1)
			assert_true(is_same(s.who[0], o), "the empty one lets the load by")
		var way: Array[Vector3] = []
		_run(9.5, func() -> void:
			looked[0] += 1 if _visual(h).attend != Vector3.ZERO and _visual(o).attend != Vector3.ZERO else 0
			way.append((h.bot as SphereBot).dir)
			way.append((o.bot as SphereBot).dir))
		ways.append(way)
		assert_eq(looked[0] > 10, scene)
		_put_back(h)
		_put_back(o)
	assert_eq(ways[0], ways[1])
	assert_eq(_stage.on.size(), 0)


func test_the_cost_is_small() -> void:
	for i: int in 24:
		_robot(["scoopie", "haulbug"][i % 2], -14.0 + 4.0 * (i % 8), -8.0 + 6.0 * (i / 8), ["idle", "work", "idle"][i % 3])
	for kind: GDScript in [Helping, AfterYou]:
		var s: CrewScene = kind.new()
		s.stage = _stage
		var t0 := Time.get_ticks_usec()
		for i: int in 20:
			s.cast(_crew.near_units(), _lumi.global_position)
		gut.p("%s cast with 24 robots: %.3f ms" % [kind.resource_path.get_file(), (Time.get_ticks_usec() - t0) / 20000.0])
	var s2 := _cast(Helping)
	assert_not_null(s2)
	var us := 0
	var n := 0
	while not _stage.on.is_empty() and n < 900:
		for u: Dictionary in _crew.units:
			(u.bot as SphereBot).step(DT)
		var t1 := Time.get_ticks_usec()
		s2.step(0.0)
		us += Time.get_ticks_usec() - t1
		n += 1
		_stage._process(DT)
	gut.p("helping_hand step: %.4f ms" % (us / 1000.0 / maxi(n, 1)))
	assert_lt(us / 1000.0 / maxi(n, 1), 0.2, "far under a frame, also on a busy machine")
